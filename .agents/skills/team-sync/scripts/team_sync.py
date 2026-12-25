#!/usr/bin/env python3
"""TeamSync CLI — Discord-pohjainen tiimisynkka Antigravity-työtilaan.

Käyttää pelkkää Pythonin standardikirjastoa (ei ulkoisia riippuvuuksia).
Tallentaa käyttäjäkohtaiset tunnukset projektin juuren `.env.local`-tiedostoon,
jota `.gitignore` suojaa, jottei Discord Bot Tokenia tarvitse koskaan kirjoittaa
AI-chättiin tai versiohallintaan.
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import getpass
import json
import mimetypes
import os
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path
from typing import Any

DISCORD_API_BASE = "https://discord.com/api/v10"
USER_AGENT = "DiscordBot (https://github.com/antigravity/team-sync, 1.0)"
DEFAULT_TIMEOUT_SECONDS = 15
DISCORD_MAX_MESSAGE_LEN = 2000

ENV_FILENAME = ".env.local"
GITIGNORE_FILENAME = ".gitignore"
TASKS_REL_PATH = Path("docs") / "tasks.json"
DONE_DIR_REL_PATH = Path("docs") / "done"

MILESTONE_BONUS: dict[str, int] = {
    "M1": 300,
    "M2": 200,
    "M3": 100,
}

TASK_CLAIM_RE = re.compile(r"\[TeamSync\]\[([^\]]+)\]\[CLAIM\]\s+([A-Za-z0-9_-]+)")
TASK_DONE_RE = re.compile(r"\[TeamSync\]\[([^\]]+)\]\[DONE\]\s+([A-Za-z0-9_-]+)")
TASK_RELEASE_RE = re.compile(r"\[TeamSync\]\[([^\]]+)\]\[RELEASE\]\s+([A-Za-z0-9_-]+)")

DISCORD_CHANNEL_URL_RE = re.compile(
    r"^(?:https?://)?(?:(?:ptb|canary|www)\.)?(?:discord\.com|discordapp\.com)"
    r"/channels/(?:@me|\d+)/(\d+)(?:/\d+)?/?(?:[?#].*)?$",
    re.IGNORECASE,
)
DISCORD_MENTION_RE = re.compile(r"^<#(\d+)>$")


def _configure_stdio() -> None:
    """Varmista UTF-8-tulostus Windowsin terminaalissa (mm. emojit ja ääkköset)."""
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            try:
                stream.reconfigure(encoding="utf-8", errors="replace")
            except Exception:
                pass


def get_project_root() -> Path:
    """Palauta projektin juurikansio skriptin sijainnin perusteella."""
    script_path = Path(__file__).resolve()
    # Odotettu sijainti: <root>/.agents/skills/team-sync/scripts/team_sync.py
    if len(script_path.parents) >= 5 and script_path.parents[3].name == ".agents":
        return script_path.parents[4]
    return Path.cwd()


def parse_channel_id(value: str | None) -> str | None:
    """Poimi Discord-kanavan ID joko pelkästä numerosarjasta tai kanavalinkistä.

    Tuetut muodot:
    - Pelkkä ID: "222222222"
    - Kanavamaininta: "<#222222222>"
    - Täysi linkki (myös ptb., canary., www., discordapp.com, lopun '/', viestilinkki):
      "https://discord.com/channels/111111111/222222222"
      "https://ptb.discord.com/channels/111111111/222222222/"
      "https://canary.discord.com/channels/111111111/222222222/333333333"
    """
    if value is None:
        return None

    cleaned = value.strip()
    if len(cleaned) >= 2 and cleaned[0] == cleaned[-1] and cleaned[0] in ("'", '"'):
        cleaned = cleaned[1:-1].strip()

    if not cleaned:
        return None

    if cleaned.isdigit():
        return cleaned

    mention_match = DISCORD_MENTION_RE.fullmatch(cleaned)
    if mention_match:
        return mention_match.group(1)

    url_match = DISCORD_CHANNEL_URL_RE.fullmatch(cleaned)
    if url_match:
        return url_match.group(1)

    return None


def normalize_token(raw_token: str) -> str:
    """Siivoa mahdollinen ympäröivä tyhjä tila, lainausmerkit tai 'Bot '-etuliite."""
    cleaned = raw_token.strip()
    if len(cleaned) >= 2 and cleaned[0] == cleaned[-1] and cleaned[0] in ("'", '"'):
        cleaned = cleaned[1:-1].strip()
    if cleaned.lower().startswith("bot "):
        cleaned = cleaned[4:].strip()
    return cleaned


def load_env_file(env_path: Path) -> dict[str, str]:
    """Lue yksinkertainen .env-tiedosto sanakirjaksi ilman ulkoisia kirjastoja."""
    values: dict[str, str] = {}
    if not env_path.is_file():
        return values

    for raw_line in env_path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("export "):
            line = line[7:].strip()
        if "=" not in line:
            continue
        key, val = line.split("=", 1)
        key = key.strip()
        val = val.strip()
        if len(val) >= 2 and val[0] == val[-1] and val[0] in ("'", '"'):
            val = val[1:-1]
        if key:
            values[key] = val
    return values


def _format_env_value(value: str) -> str:
    """Muotoile .env-arvo turvallisesti (lainausmerkit jos sisältää välilyöntejä/erikoismerkkejä)."""
    if value == "" or any(ch in value for ch in (' ', '\t', '#', '"', "'")):
        escaped = value.replace("\\", "\\\\").replace('"', '\\"')
        return f'"{escaped}"'
    return value


def save_env_values(env_path: Path, updates: dict[str, str]) -> None:
    """Päivitä tai lisää avaimet .env.local-tiedostoon säilyttäen muut olemassa olevat rivit."""
    existing_lines: list[str] = []
    if env_path.is_file():
        existing_lines = env_path.read_text(encoding="utf-8", errors="replace").splitlines()

    remaining = dict(updates)
    new_lines: list[str] = []

    for raw_line in existing_lines:
        stripped = raw_line.strip()
        if stripped and not stripped.startswith("#") and "=" in stripped:
            candidate = stripped[7:].strip() if stripped.startswith("export ") else stripped
            key = candidate.split("=", 1)[0].strip()
            if key in remaining:
                new_lines.append(f"{key}={_format_env_value(remaining.pop(key))}")
                continue
        new_lines.append(raw_line)

    if remaining:
        if new_lines and new_lines[-1].strip() != "":
            new_lines.append("")
        for key, val in remaining.items():
            new_lines.append(f"{key}={_format_env_value(val)}")

    content = "\n".join(new_lines) + "\n"
    env_path.write_text(content, encoding="utf-8")

    # Rajoita tiedoston oikeudet POSIX-ympäristöissä (omistajan luku/kirjoitus)
    if os.name != "nt":
        try:
            os.chmod(env_path, 0o600)
        except OSError:
            pass


def ensure_gitignore_protects_env_local(project_root: Path) -> bool:
    """Varmista että .env.local on suojattu projektin .gitignore-tiedostossa.

    Palauttaa True jos .gitignore-tiedostoa päivitettiin, False jos suojaus oli jo kunnossa.
    """
    gitignore_path = project_root / GITIGNORE_FILENAME
    accepted_entries = {".env.local", "/.env.local", ".env.*"}

    if gitignore_path.is_file():
        existing_text = gitignore_path.read_text(encoding="utf-8", errors="replace")
        for line in existing_text.splitlines():
            cleaned = line.strip()
            if cleaned in accepted_entries:
                return False
        prefix = "" if (not existing_text or existing_text.endswith("\n")) else "\n"
        addition = f"{prefix}\n# Local secrets & environment\n{ENV_FILENAME}\n"
        gitignore_path.write_text(existing_text + addition, encoding="utf-8")
        return True

    gitignore_path.write_text(
        f"# Local secrets & environment\n{ENV_FILENAME}\n",
        encoding="utf-8",
    )
    return True


def load_config(project_root: Path) -> tuple[dict[str, str], list[str]]:
    """Lataa TeamSync-konfiguraatio (.env.local + ympäristömuuttujat) ja validoi kanava-ID.

    Palauttaa (config_dict, errors_list).
    """
    env_path = project_root / ENV_FILENAME
    file_env = load_env_file(env_path)

    def get_setting(*names: str) -> str:
        for name in names:
            env_val = os.environ.get(name)
            if env_val is not None and env_val.strip() != "":
                return env_val.strip()
            file_val = file_env.get(name)
            if file_val is not None and file_val.strip() != "":
                return file_val.strip()
        return ""

    raw_token = get_setting("DISCORD_BOT_TOKEN", "DISCORD_TOKEN")
    raw_channel = get_setting("DISCORD_CHANNEL_ID", "DISCORD_CHANNEL")
    dev_name = get_setting("DEV_NAME")

    token = normalize_token(raw_token) if raw_token else ""
    channel_id = parse_channel_id(raw_channel) if raw_channel else None

    errors: list[str] = []
    if not token:
        errors.append("DISCORD_BOT_TOKEN puuttuu (.env.local).")
    if not raw_channel:
        errors.append("DISCORD_CHANNEL_ID puuttuu (.env.local).")
    elif channel_id is None:
        errors.append(
            f"DISCORD_CHANNEL_ID ('{raw_channel}') ei ole kelvollinen kanava-ID eikä Discord-kanavalinkki."
        )
    if not dev_name:
        errors.append("DEV_NAME puuttuu (.env.local).")

    config = {
        "token": token,
        "channel_id": channel_id or "",
        "dev_name": dev_name,
        "env_path": str(env_path),
    }
    return config, errors


class DiscordAPIError(Exception):
    """Discord REST API v10 -virhe tilakoodilla ja vastausrungolla."""

    def __init__(
        self,
        status: int | None,
        message: str,
        discord_code: int | None = None,
    ) -> None:
        super().__init__(message)
        self.status = status
        self.message = message
        self.discord_code = discord_code


def discord_request(
    method: str,
    path: str,
    token: str,
    payload: dict[str, Any] | None = None,
    timeout: int = DEFAULT_TIMEOUT_SECONDS,
) -> Any:
    """Tee autentikoitu kutsu Discord REST API v10:een."""
    url = f"{DISCORD_API_BASE}{path}"
    data: bytes | None = None
    headers = {
        "Authorization": f"Bot {token}",
        "User-Agent": USER_AGENT,
        "Accept": "application/json",
    }

    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"

    req = urllib.request.Request(url=url, data=data, headers=headers, method=method.upper())

    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw_body = resp.read().decode("utf-8", errors="replace")
            if not raw_body.strip():
                return None
            return json.loads(raw_body)
    except urllib.error.HTTPError as exc:
        body_text = ""
        try:
            body_text = exc.read().decode("utf-8", errors="replace")
        except Exception:
            pass

        discord_code: int | None = None
        detail = exc.reason or f"HTTP {exc.code}"
        if body_text:
            try:
                parsed = json.loads(body_text)
                if isinstance(parsed, dict):
                    if isinstance(parsed.get("code"), int):
                        discord_code = parsed["code"]
                    if parsed.get("message"):
                        detail = str(parsed["message"])
            except json.JSONDecodeError:
                detail = body_text[:200]
        raise DiscordAPIError(exc.code, detail, discord_code) from exc
    except urllib.error.URLError as exc:
        raise DiscordAPIError(None, f"Verkkovirhe: {exc.reason}") from exc
    except TimeoutError as exc:
        raise DiscordAPIError(None, "Yhteys Discord API:iin aikakatkaistiin.") from exc


def format_discord_troubleshooting(err: DiscordAPIError, step_name: str) -> str:
    """Muodosta selkeä suomenkielinen vianmääritysviesti Discord API -virheestä."""
    code_suffix = f" (Discord code {err.discord_code})" if err.discord_code is not None else ""

    if err.status == 401:
        return (
            f"401 Unauthorized ({step_name}): Bot Token on virheellinen tai vanhentunut{code_suffix}. "
            "Tarkista token Discord Developer Portalista (Bot -> Reset Token) ja aja "
            "`python .agents/skills/team-sync/scripts/team_sync.py setup` uudelleen."
        )
    if err.status == 403:
        return (
            f"403 Forbidden ({step_name}): tarkista että botti on kutsuttu oikealle palvelimelle "
            "ja että botilla on `View Channel`, `Send Messages` ja `Read Message History` "
            f"-oikeudet kyseisellä kanavalla{code_suffix}."
        )
    if err.status == 404:
        return (
            f"404 Not Found ({step_name}): kanavaa ei löydy tai botti ei näe sitä{code_suffix}. "
            "Tarkista kanavalinkki / Channel ID ja varmista, että botti on palvelimella ja "
            "sillä on `View Channel` -oikeus kyseiselle kanavalle."
        )
    if err.status == 429:
        return (
            f"429 Too Many Requests ({step_name}): Discord rajoitti pyyntöjä (rate limit). "
            "Odota hetki ja aja testi uudelleen."
        )
    if err.status is None:
        return (
            f"Yhteysvirhe ({step_name}): {err.message}. "
            "Tarkista verkkoyhteys, välityspalvelin ja palomuuri."
        )
    return f"HTTP {err.status} ({step_name}): {err.message}{code_suffix}."


def run_connection_test(token: str, channel_id: str, dev_name: str) -> int:
    """Aja 3-vaiheinen Discord REST API v10 -yhteystesti."""
    print("\n--- Discord-yhteystesti (REST API v10) ---")

    # Vaihe 1: GET /users/@me
    print("[1/3] Tarkistetaan Bot Token (GET /users/@me)...")
    try:
        me = discord_request("GET", "/users/@me", token)
        username = me.get("username", "tuntematon") if isinstance(me, dict) else "tuntematon"
        discriminator = me.get("discriminator") if isinstance(me, dict) else None
        bot_id = me.get("id", "?") if isinstance(me, dict) else "?"
        display_name = (
            f"{username}#{discriminator}"
            if discriminator and discriminator != "0"
            else username
        )
        print(f"  ✓ Token kelpaa! Botti: {display_name} (ID: {bot_id})")
    except DiscordAPIError as err:
        print(f"  ✗ {format_discord_troubleshooting(err, 'GET /users/@me')}", file=sys.stderr)
        return 1

    # Vaihe 2: POST /channels/<id>/messages
    test_message = f"🤖 [TeamSync] {dev_name} yhdisti Antigravity-botin onnistuneesti!"
    print(f"[2/3] Lähetetään testiviesti kanavalle {channel_id}...")
    sent_message_id: str | None = None
    try:
        sent = discord_request(
            "POST",
            f"/channels/{channel_id}/messages",
            token,
            payload={"content": test_message},
        )
        if isinstance(sent, dict) and sent.get("id"):
            sent_message_id = str(sent["id"])
        print(f"  ✓ Kirjoitusoikeus OK! Viesti lähetetty (ID: {sent_message_id or '?'}).")
    except DiscordAPIError as err:
        print(
            f"  ✗ {format_discord_troubleshooting(err, f'POST /channels/{channel_id}/messages')}",
            file=sys.stderr,
        )
        return 1

    # Vaihe 3: GET /channels/<id>/messages?limit=1
    print(f"[3/3] Luetaan viimeisin viesti kanavalta {channel_id} (GET messages?limit=1)...")
    try:
        messages = discord_request(
            "GET",
            f"/channels/{channel_id}/messages?limit=1",
            token,
        )
        if isinstance(messages, list) and messages:
            latest = messages[0]
            latest_id = str(latest.get("id", "?"))
            latest_content = str(latest.get("content", ""))
            preview = latest_content if latest_content else "(tyhjä sisältö)"
            if len(preview) > 80:
                preview = preview[:77] + "..."
            print(f"  ✓ Lukuoikeus OK! Viimeisin viesti (ID: {latest_id}): {preview}")
            if not latest_content:
                print(
                    "  ℹ Huom: viestin tekstisisältö oli tyhjä. Jos haluat lukea muiden "
                    "käyttäjien viestejä, kytke Discord Developer Portalista päälle "
                    "'Message Content Intent' (Bot -> Privileged Gateway Intents)."
                )
        else:
            print("  ✓ Lukuoikeus OK! (Kanava palautti tyhjän viestilistan.)")
    except DiscordAPIError as err:
        print(
            f"  ✗ {format_discord_troubleshooting(err, f'GET /channels/{channel_id}/messages')}",
            file=sys.stderr,
        )
        return 1

    print("\n✅ Kaikki 3 yhteystestin vaihetta onnistuivat! TeamSync on valmis käyttöön.")
    return 0


def cmd_setup(_args: argparse.Namespace) -> int:
    """Interaktiivinen, turvallinen TeamSync-käyttöönotto (.env.local + .gitignore + testi)."""
    project_root = get_project_root()
    env_path = project_root / ENV_FILENAME
    existing = load_env_file(env_path)

    existing_token = normalize_token(
        existing.get("DISCORD_BOT_TOKEN") or existing.get("DISCORD_TOKEN") or ""
    )
    existing_channel_raw = (
        existing.get("DISCORD_CHANNEL_ID") or existing.get("DISCORD_CHANNEL") or ""
    )
    existing_channel_id = parse_channel_id(existing_channel_raw)
    existing_dev_name = (existing.get("DEV_NAME") or "").strip()

    print("=== TeamSync — Discord-botin käyttöönotto ===")
    print(f"Konfiguraatio tallennetaan tiedostoon: {env_path}")
    print("Token syötetään piilotettuna, eikä se koskaan tulostu terminaaliin.\n")

    try:
        # 1. Discord Bot Token (piilotettu syöte)
        while True:
            token_prompt = (
                "1/3 Discord Bot Token (Enter säilyttää nykyisen): "
                if existing_token
                else "1/3 Discord Bot Token: "
            )
            raw_token = getpass.getpass(token_prompt)
            token = normalize_token(raw_token) if raw_token.strip() else existing_token
            if token:
                break
            print("  ✗ Bot Token ei voi olla tyhjä. Liitä token ja paina Enter.")

        # 2. Discord-kanavan linkki tai Channel ID
        while True:
            if existing_channel_id:
                ch_prompt = (
                    f"2/3 Discord-kanavan linkki TAI Channel ID "
                    f"(Enter säilyttää: {existing_channel_id}): "
                )
            else:
                ch_prompt = "2/3 Discord-kanavan linkki TAI Channel ID: "

            raw_channel = input(ch_prompt).strip()
            if not raw_channel and existing_channel_id:
                channel_id = existing_channel_id
            else:
                channel_id = parse_channel_id(raw_channel)

            if channel_id:
                print(f"  ✓ Kanava-ID tunnistettu: {channel_id}")
                break
            print(
                "  ✗ Virheellinen kanava-ID tai linkki. Anna joko pelkkä numerosarja "
                "(esim. 123456789012345678) tai täysi Discord-kanavalinkki "
                "(esim. https://discord.com/channels/111111111/222222222)."
            )

        # 3. Kehittäjän nimi (DEV_NAME)
        while True:
            dev_prompt = (
                f"3/3 Kehittäjän nimi / DEV_NAME (Enter säilyttää: {existing_dev_name}): "
                if existing_dev_name
                else "3/3 Kehittäjän nimi / DEV_NAME (esim. GitHub/Discord-nimimerkki): "
            )
            raw_dev = input(dev_prompt).strip()
            dev_name = raw_dev if raw_dev else existing_dev_name
            if dev_name:
                break
            print("  ✗ Kehittäjän nimi ei voi olla tyhjä.")
    except (KeyboardInterrupt, EOFError):
        print("\nKäyttöönotto keskeytettiin. Mitään ei tallennettu.", file=sys.stderr)
        return 130

    # Varmista .gitignore ENNEN tai yhdessä tallennuksen kanssa
    gitignore_updated = ensure_gitignore_protects_env_local(project_root)
    save_env_values(
        env_path,
        {
            "DISCORD_BOT_TOKEN": token,
            "DISCORD_CHANNEL_ID": channel_id,
            "DEV_NAME": dev_name,
        },
    )

    print(f"\n✓ Asetukset tallennettu tiedostoon {ENV_FILENAME}.")
    if gitignore_updated:
        print(f"✓ Lisätty `{ENV_FILENAME}` tiedostoon `{GITIGNORE_FILENAME}`.")
    else:
        print(f"✓ `{GITIGNORE_FILENAME}` suojaa jo tiedoston `{ENV_FILENAME}`.")

    return run_connection_test(token, channel_id, dev_name)


def cmd_test(_args: argparse.Namespace) -> int:
    """Aja 3-vaiheinen yhteystesti olemassa olevalla .env.local-konfiguraatiolla."""
    project_root = get_project_root()
    config, errors = load_config(project_root)

    if errors:
        print("✗ TeamSync-konfiguraatio on puutteellinen tai virheellinen:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        print(
            "\nAja käyttöönotto komennolla:\n"
            "  python .agents/skills/team-sync/scripts/team_sync.py setup",
            file=sys.stderr,
        )
        return 1

    return run_connection_test(
        config["token"],
        config["channel_id"],
        config["dev_name"],
    )


def _require_valid_config() -> dict[str, str] | None:
    project_root = get_project_root()
    config, errors = load_config(project_root)
    if errors:
        print("✗ TeamSync ei ole vielä määritetty oikein:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        print(
            "Aja ensin: python .agents/skills/team-sync/scripts/team_sync.py setup",
            file=sys.stderr,
        )
        return None
    return config


def _format_post_content(dev_name: str, message: str, tag: str | None, raw: bool) -> str:
    if raw:
        content = message
    else:
        tag_part = f"[{tag.upper()}]" if tag else ""
        content = f"[TeamSync][{dev_name}]{tag_part} {message}"

    if len(content) > DISCORD_MAX_MESSAGE_LEN:
        content = content[: DISCORD_MAX_MESSAGE_LEN - 3] + "..."
    return content


def cmd_send(args: argparse.Namespace) -> int:
    """Lähetä tiimiviesti Discord-kanavalle."""
    config = _require_valid_config()
    if config is None:
        return 1

    message = " ".join(args.message).strip()
    if not message:
        print("✗ Viesti ei voi olla tyhjä.", file=sys.stderr)
        return 1

    content = _format_post_content(config["dev_name"], message, args.tag, args.raw)
    try:
        sent = discord_request(
            "POST",
            f"/channels/{config['channel_id']}/messages",
            config["token"],
            payload={"content": content},
        )
        msg_id = sent.get("id", "?") if isinstance(sent, dict) else "?"
        print(f"✓ Viesti lähetetty kanavalle {config['channel_id']} (ID: {msg_id}).")
        return 0
    except DiscordAPIError as err:
        print(
            f"✗ {format_discord_troubleshooting(err, 'POST message')}",
            file=sys.stderr,
        )
        return 1


def _fetch_messages(config: dict[str, str], limit: int) -> list[dict[str, Any]]:
    clamped = max(1, min(100, limit))
    data = discord_request(
        "GET",
        f"/channels/{config['channel_id']}/messages?limit={clamped}",
        config["token"],
    )
    if not isinstance(data, list):
        return []
    return data


def _print_messages(messages: list[dict[str, Any]], as_json: bool) -> None:
    if as_json:
        compact = [
            {
                "id": msg.get("id"),
                "timestamp": msg.get("timestamp"),
                "author": (msg.get("author") or {}).get("username"),
                "content": msg.get("content", ""),
            }
            for msg in reversed(messages)
        ]
        print(json.dumps(compact, ensure_ascii=False, indent=2))
        return

    if not messages:
        print("(Ei viestejä kanavalla.)")
        return

    # Tulosta kronologisessa järjestyksessä (vanhin -> uusin)
    for msg in reversed(messages):
        ts = str(msg.get("timestamp", ""))[:19].replace("T", " ")
        author = (msg.get("author") or {}).get("username", "tuntematon")
        content = str(msg.get("content", "")).strip() or "(tyhjä sisältö / liite)"
        print(f"[{ts} UTC] {author}: {content}")


def cmd_read(args: argparse.Namespace) -> int:
    """Lue viimeisimmät viestit Discord-kanavalta."""
    config = _require_valid_config()
    if config is None:
        return 1

    try:
        messages = _fetch_messages(config, args.limit)
    except DiscordAPIError as err:
        print(
            f"✗ {format_discord_troubleshooting(err, 'GET messages')}",
            file=sys.stderr,
        )
        return 1

    if args.filter:
        needle = args.filter.lower()
        messages = [
            m for m in messages if needle in str(m.get("content", "")).lower()
        ]

    _print_messages(messages, args.json)
    return 0


def _get_git_summary(project_root: Path) -> str:
    """Hae lyhyt paikallinen Git-yhteenveto (haara + muokattujen tiedostojen määrä)."""
    try:
        branch_res = subprocess.run(
            ["git", "rev-parse", "--abbrev-ref", "HEAD"],
            cwd=project_root,
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
        branch = branch_res.stdout.strip() if branch_res.returncode == 0 else "(ei committeja)"
        status_res = subprocess.run(
            ["git", "status", "--short"],
            cwd=project_root,
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
        changed = len([ln for ln in status_res.stdout.splitlines() if ln.strip()])
        return f"haara={branch}, muutoksia={changed}"
    except Exception:
        return "git ei saatavilla"


def cmd_status(args: argparse.Namespace) -> int:
    """Näytä viimeisimmät tiimiviestit tai julkaise lyhyt tilapäivitys."""
    config = _require_valid_config()
    if config is None:
        return 1

    project_root = get_project_root()

    if args.note:
        git_info = _get_git_summary(project_root)
        body = f"{args.note.strip()} ({git_info})"
        content = _format_post_content(config["dev_name"], body, "STATUS", raw=False)
        try:
            discord_request(
                "POST",
                f"/channels/{config['channel_id']}/messages",
                config["token"],
                payload={"content": content},
            )
            print("✓ Tilapäivitys julkaistu kanavalle.")
        except DiscordAPIError as err:
            print(
                f"✗ {format_discord_troubleshooting(err, 'POST status')}",
                file=sys.stderr,
            )
            return 1

    print(f"Paikallinen Git: {_get_git_summary(project_root)}")
    print(f"Viimeisimmät {args.limit} viestiä kanavalta {config['channel_id']}:")
    try:
        messages = _fetch_messages(config, args.limit)
    except DiscordAPIError as err:
        print(
            f"✗ {format_discord_troubleshooting(err, 'GET messages')}",
            file=sys.stderr,
        )
        return 1

    _print_messages(messages, as_json=False)
    return 0


def discord_upload_file(
    path: str,
    token: str,
    content: str,
    file_path: Path,
    timeout: int = 30,
) -> Any:
    """Lähetä viesti ja tiedostoliite Discord REST API v10:een multipart/form-data-muodossa."""
    boundary = f"----TeamSyncBoundary{uuid.uuid4().hex}"
    filename = file_path.name
    mime_type = mimetypes.guess_type(filename)[0] or "application/octet-stream"
    file_bytes = file_path.read_bytes()
    payload_bytes = json.dumps({"content": content}).encode("utf-8")

    body_parts = [
        f"--{boundary}\r\n".encode("utf-8"),
        b'Content-Disposition: form-data; name="payload_json"\r\n',
        b"Content-Type: application/json\r\n\r\n",
        payload_bytes,
        b"\r\n",
        f"--{boundary}\r\n".encode("utf-8"),
        (
            f'Content-Disposition: form-data; name="files[0]"; filename="{filename}"\r\n'
        ).encode("utf-8"),
        f"Content-Type: {mime_type}\r\n\r\n".encode("utf-8"),
        file_bytes,
        b"\r\n",
        f"--{boundary}--\r\n".encode("utf-8"),
    ]
    body = b"".join(body_parts)

    url = f"{DISCORD_API_BASE}{path}"
    headers = {
        "Authorization": f"Bot {token}",
        "User-Agent": USER_AGENT,
        "Accept": "application/json",
        "Content-Type": f"multipart/form-data; boundary={boundary}",
    }
    req = urllib.request.Request(url=url, data=body, headers=headers, method="POST")

    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw_body = resp.read().decode("utf-8", errors="replace")
            return json.loads(raw_body) if raw_body.strip() else None
    except urllib.error.HTTPError as exc:
        body_text = ""
        try:
            body_text = exc.read().decode("utf-8", errors="replace")
        except Exception:
            pass
        discord_code: int | None = None
        detail = exc.reason or f"HTTP {exc.code}"
        if body_text:
            try:
                parsed = json.loads(body_text)
                if isinstance(parsed, dict):
                    if isinstance(parsed.get("code"), int):
                        discord_code = parsed["code"]
                    if parsed.get("message"):
                        detail = str(parsed["message"])
            except json.JSONDecodeError:
                detail = body_text[:200]
        raise DiscordAPIError(exc.code, detail, discord_code) from exc
    except urllib.error.URLError as exc:
        raise DiscordAPIError(None, f"Verkkovirhe: {exc.reason}") from exc
    except TimeoutError as exc:
        raise DiscordAPIError(None, "Tiedoston lähetys Discord API:iin aikakatkaistiin.") from exc


def cmd_share(args: argparse.Namespace) -> int:
    """Jaa hätä-WIP-tiedosto Discord-kanavalle liitteenä."""
    config = _require_valid_config()
    if config is None:
        return 1

    file_path = Path(args.file).expanduser().resolve()
    if not file_path.is_file():
        print(f"✗ Tiedostoa ei löydy: {file_path}", file=sys.stderr)
        return 1

    lower_name = file_path.name.lower()
    if lower_name == ".env" or lower_name.startswith(".env.") or lower_name.endswith(".env"):
        print(
            "✗ Turvaesto: .env-tiedostoja ei saa jakaa Discordiin!",
            file=sys.stderr,
        )
        return 1

    note = f" — {args.note.strip()}" if args.note else ""
    content = _format_post_content(
        config["dev_name"],
        f"{file_path.name}{note}",
        "WIP-SHARE",
        raw=False,
    )

    try:
        sent = discord_upload_file(
            f"/channels/{config['channel_id']}/messages",
            config["token"],
            content,
            file_path,
        )
        msg_id = sent.get("id", "?") if isinstance(sent, dict) else "?"
        print(f"✓ WIP-tiedosto '{file_path.name}' jaettu kanavalle (viesti-ID: {msg_id}).")
        print(f"  Tiimiläinen voi hakea sen: python .agents/skills/team-sync/scripts/team_sync.py fetch-wip {msg_id}")
        return 0
    except DiscordAPIError as err:
        print(f"✗ {format_discord_troubleshooting(err, 'POST share')}", file=sys.stderr)
        return 1


def cmd_fetch_wip(args: argparse.Namespace) -> int:
    """Hae jaettu WIP-tiedosto Discord-kanavalta paikalliseen .wip_cache/-kansioon."""
    config = _require_valid_config()
    if config is None:
        return 1

    project_root = get_project_root()
    out_dir = Path(args.out) if args.out else (project_root / ".wip_cache")
    if not out_dir.is_absolute():
        out_dir = project_root / out_dir

    target_msg: dict[str, Any] | None = None
    try:
        if args.message_id:
            data = discord_request(
                "GET",
                f"/channels/{config['channel_id']}/messages/{args.message_id}",
                config["token"],
            )
            if isinstance(data, dict):
                target_msg = data
        else:
            messages = _fetch_messages(config, 25)
            for msg in messages:
                attachments = msg.get("attachments") or []
                content = str(msg.get("content", ""))
                if attachments and "[WIP-SHARE]" in content:
                    target_msg = msg
                    break
            if target_msg is None:
                for msg in messages:
                    if msg.get("attachments"):
                        target_msg = msg
                        break
    except DiscordAPIError as err:
        print(f"✗ {format_discord_troubleshooting(err, 'GET fetch-wip')}", file=sys.stderr)
        return 1

    if target_msg is None:
        print("✗ Kanavalta ei löytynyt jaettuja WIP-liitteitä.", file=sys.stderr)
        return 1

    attachments = target_msg.get("attachments") or []
    if not attachments:
        print(f"✗ Viestissä {target_msg.get('id', '?')} ei ole tiedostoliitteitä.", file=sys.stderr)
        return 1

    out_dir.mkdir(parents=True, exist_ok=True)
    downloaded: list[Path] = []
    for att in attachments:
        url = att.get("url")
        raw_name = str(att.get("filename") or "wip_attachment")
        safe_name = Path(raw_name).name
        if not url or not safe_name:
            continue
        dest = out_dir / safe_name
        req = urllib.request.Request(url=url, headers={"User-Agent": USER_AGENT})
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                dest.write_bytes(resp.read())
            downloaded.append(dest)
        except Exception as exc:
            print(f"✗ Tiedoston '{safe_name}' lataus epäonnistui: {exc}", file=sys.stderr)
            return 1

    for path_item in downloaded:
        print(f"✓ Ladattu WIP-tiedosto: {path_item}")
    return 0


def _norm_path(path_str: str) -> str:
    return path_str.replace("\\", "/").strip()


def load_tasks_data(project_root: Path) -> dict[str, Any]:
    """Lue ja perustarkista docs/tasks.json."""
    tasks_path = project_root / TASKS_REL_PATH
    if not tasks_path.is_file():
        raise FileNotFoundError(f"Tehtävätiedostoa ei löydy: {tasks_path}")

    raw = json.loads(tasks_path.read_text(encoding="utf-8"))
    if not isinstance(raw, dict) or not isinstance(raw.get("tasks"), list):
        raise ValueError(f"Virheellinen rakenne tiedostossa {tasks_path}: 'tasks'-lista puuttuu.")
    return raw


def load_local_done_ids(project_root: Path) -> set[str]:
    """Lue valmiit tehtävä-ID:t docs/done/<ID>.txt -tiedostoista."""
    done_dir = project_root / DONE_DIR_REL_PATH
    if not done_dir.is_dir():
        return set()
    return {p.stem for p in done_dir.glob("*.txt") if p.is_file()}


def _get_optional_dev_lane(project_root: Path) -> str | None:
    env_lane = os.environ.get("DEV_LANE")
    if env_lane and env_lane.strip():
        return env_lane.strip()
    file_env = load_env_file(project_root / ENV_FILENAME)
    val = file_env.get("DEV_LANE", "").strip()
    return val or None


def fetch_discord_task_state(
    config: dict[str, str] | None,
    offline: bool,
) -> tuple[dict[str, str], set[str]]:
    """Parsii Discord-kanavan viimeisimmistä 100 viestistä aktiiviset CLAIM- ja DONE-tilat."""
    if offline or config is None:
        return {}, set()

    messages = _fetch_messages(config, 100)
    active_claims: dict[str, str] = {}
    discord_done: set[str] = set()

    # Käsittele kronologisessa järjestyksessä (vanhin -> uusin)
    for msg in reversed(messages):
        content = str(msg.get("content", ""))
        m_claim = TASK_CLAIM_RE.search(content)
        if m_claim:
            dev, task_id = m_claim.group(1), m_claim.group(2)
            active_claims[task_id] = dev
            discord_done.discard(task_id)
            continue

        m_release = TASK_RELEASE_RE.search(content)
        if m_release:
            task_id = m_release.group(2)
            active_claims.pop(task_id, None)
            continue

        m_done = TASK_DONE_RE.search(content)
        if m_done:
            task_id = m_done.group(2)
            active_claims.pop(task_id, None)
            discord_done.add(task_id)

    return active_claims, discord_done


def compute_unblock_counts(tasks: list[dict[str, Any]]) -> dict[str, int]:
    """Laske kuinka monta muuta tehtävää riippuu suoraan kustakin tehtävästä."""
    counts: dict[str, int] = {str(t["id"]): 0 for t in tasks}
    for task in tasks:
        for dep in task.get("depends_on") or []:
            if dep in counts:
                counts[dep] += 1
    return counts


def score_task(
    task: dict[str, Any],
    unblock_counts: dict[str, int],
    preferred_lane: str | None,
) -> int:
    """Laske deterministinen pisteytys `next`-komennolle (suurempi = tärkeämpi)."""
    priority = int(task.get("priority", 50))
    milestone = str(task.get("milestone", "")).upper()
    wave = int(task.get("wave", 99))
    lane = str(task.get("lane", "")).upper()
    task_id = str(task.get("id", ""))

    score = (
        priority * 10
        + MILESTONE_BONUS.get(milestone, 0)
        + unblock_counts.get(task_id, 0) * 40
        - wave * 10
    )
    if preferred_lane and lane == preferred_lane.upper():
        score += 50
    return score


def get_locked_files(
    tasks_by_id: dict[str, dict[str, Any]],
    active_claims: dict[str, str],
) -> dict[str, tuple[str, str]]:
    """Palauta kartta: tiedostopolku -> (task_id, dev_name) kaikista varatuista tehtävistä."""
    locked: dict[str, tuple[str, str]] = {}
    for task_id, dev in active_claims.items():
        task = tasks_by_id.get(task_id)
        if not task:
            continue
        for fpath in task.get("files") or []:
            locked[_norm_path(str(fpath))] = (task_id, dev)
    return locked


def _print_task_detail(task: dict[str, Any], score: int | None = None) -> None:
    score_txt = f" | score={score}" if score is not None else ""
    print(
        f"=== [{task['id']}] {task['title']} "
        f"(Milestone {task.get('milestone', '?')}, Aalto {task.get('wave', '?')}, "
        f"Kaista {task.get('lane', '?')}, prio {task.get('priority', '?')}{score_txt}) ==="
    )
    deps = task.get("depends_on") or []
    print(f"Riippuvuudet : {', '.join(deps) if deps else '(ei riippuvuuksia)'}")
    print(f"Arvio        : ~{task.get('estimated_minutes', 30)} min")
    print("Tiedostot    :")
    for fpath in task.get("files") or []:
        print(f"  - {fpath}")
    print(f"Speksi       :\n  {task.get('spec', '').strip()}")
    if task.get("acceptance"):
        print(f"Hyväksyntä   :\n  {task['acceptance']}")


def cmd_next(args: argparse.Namespace) -> int:
    """Valitse paras vapaa, lukkovapaa tehtävä docs/tasks.json:sta pisteytyslogiikalla."""
    project_root = get_project_root()
    try:
        data = load_tasks_data(project_root)
    except Exception as exc:
        print(f"✗ {exc}", file=sys.stderr)
        return 1

    config: dict[str, str] | None = None
    if not args.offline:
        config = _require_valid_config()
        if config is None:
            return 1

    try:
        active_claims, discord_done = fetch_discord_task_state(config, args.offline)
    except DiscordAPIError as err:
        print(f"✗ {format_discord_troubleshooting(err, 'GET messages')}", file=sys.stderr)
        return 1

    tasks: list[dict[str, Any]] = data["tasks"]
    tasks_by_id = {str(t["id"]): t for t in tasks}
    local_done = load_local_done_ids(project_root)
    unblock_counts = compute_unblock_counts(tasks)
    locked_files = get_locked_files(tasks_by_id, active_claims)
    preferred_lane = args.lane or _get_optional_dev_lane(project_root)

    candidates: list[tuple[int, dict[str, Any]]] = []
    for task in tasks:
        tid = str(task["id"])
        if tid in local_done or tid in discord_done or tid in active_claims:
            continue
        if args.milestone and str(task.get("milestone", "")).upper() != args.milestone.upper():
            continue
        if args.lane and str(task.get("lane", "")).upper() not in (
            args.lane.upper(),
            "SHARED",
        ):
            continue

        deps = [str(d) for d in (task.get("depends_on") or [])]
        if any(dep not in local_done for dep in deps):
            continue

        task_files = [_norm_path(str(f)) for f in (task.get("files") or [])]
        if any(f in locked_files for f in task_files):
            continue

        sc = score_task(task, unblock_counts, preferred_lane)
        candidates.append((sc, task))

    candidates.sort(key=lambda item: (-item[0], int(item[1].get("wave", 99)), str(item[1]["id"])))

    if args.json:
        out = [
            {"score": sc, "task": t}
            for sc, t in candidates[: max(1, args.limit)]
        ]
        print(json.dumps(out, ensure_ascii=False, indent=2))
        return 0

    if not candidates:
        print("ℹ Ei vapaita lukkovapaita tehtäviä tällä hetkellä.")
        if active_claims:
            print("Aktiiviset varaukset:")
            for cid, dev in active_claims.items():
                print(f"  - {cid} ({dev})")
        return 0

    top_score, top_task = candidates[0]
    _print_task_detail(top_task, top_score)

    if args.claim:
        if args.offline or config is None:
            print("✗ --claim ei toimi --offline-tilassa.", file=sys.stderr)
            return 1
        files_csv = ", ".join(str(f) for f in (top_task.get("files") or []))
        msg = f"{top_task['id']} — {top_task['title']} | files: {files_csv}"
        content = _format_post_content(config["dev_name"], msg, "CLAIM", raw=False)
        try:
            discord_request(
                "POST",
                f"/channels/{config['channel_id']}/messages",
                config["token"],
                payload={"content": content},
            )
            print(f"\n✓ Tehtävä {top_task['id']} lukittu Discordissa ({config['dev_name']}).")
        except DiscordAPIError as err:
            print(f"✗ {format_discord_troubleshooting(err, 'POST claim')}", file=sys.stderr)
            return 1
    else:
        print(
            f"\nLukitse tehtävä komennolla:\n"
            f"  python .agents/skills/team-sync/scripts/team_sync.py claim {top_task['id']}"
        )

    if len(candidates) > 1 and args.limit > 1:
        print("\nMuut vapaat tehtävät:")
        for sc, t in candidates[1 : args.limit]:
            print(
                f"  - [{t['id']}] (Aalto {t.get('wave')}, Kaista {t.get('lane')}, score={sc}) {t['title']}"
            )
    return 0


def cmd_claim(args: argparse.Namespace) -> int:
    """Lukitse yksittäinen tehtävä ja sen tiedostot Discord-kanavalla."""
    project_root = get_project_root()
    try:
        data = load_tasks_data(project_root)
    except Exception as exc:
        print(f"✗ {exc}", file=sys.stderr)
        return 1

    config = _require_valid_config()
    if config is None:
        return 1

    tasks_by_id = {str(t["id"]): t for t in data["tasks"]}
    task = tasks_by_id.get(args.task_id)
    if not task:
        print(f"✗ Tuntematon tehtävä-ID: {args.task_id}", file=sys.stderr)
        return 1

    local_done = load_local_done_ids(project_root)
    if args.task_id in local_done and not args.force:
        print(f"✗ Tehtävä {args.task_id} on jo merkitty valmiiksi (docs/done/{args.task_id}.txt).", file=sys.stderr)
        return 1

    missing_deps = [d for d in (task.get("depends_on") or []) if d not in local_done]
    if missing_deps and not args.force:
        print(
            f"✗ Tehtävän {args.task_id} riippuvuudet eivät ole vielä mainissa (docs/done/): {', '.join(missing_deps)}",
            file=sys.stderr,
        )
        return 1

    try:
        active_claims, _ = fetch_discord_task_state(config, offline=False)
    except DiscordAPIError as err:
        print(f"✗ {format_discord_troubleshooting(err, 'GET messages')}", file=sys.stderr)
        return 1

    if args.task_id in active_claims and not args.force:
        print(
            f"✗ Tehtävä {args.task_id} on jo varattu kehittäjälle: {active_claims[args.task_id]}",
            file=sys.stderr,
        )
        return 1

    locked_files = get_locked_files(tasks_by_id, active_claims)
    conflicts = [
        (f, locked_files[_norm_path(f)])
        for f in (task.get("files") or [])
        if _norm_path(f) in locked_files
    ]
    if conflicts and not args.force:
        print(f"✗ Tiedostolukkokonflikti tehtävälle {args.task_id}:", file=sys.stderr)
        for fpath, (other_id, other_dev) in conflicts:
            print(f"  - {fpath} (lukittu tehtävässä {other_id} / {other_dev})", file=sys.stderr)
        return 1

    files_csv = ", ".join(str(f) for f in (task.get("files") or []))
    msg = f"{task['id']} — {task['title']} | files: {files_csv}"
    content = _format_post_content(config["dev_name"], msg, "CLAIM", raw=False)
    try:
        discord_request(
            "POST",
            f"/channels/{config['channel_id']}/messages",
            config["token"],
            payload={"content": content},
        )
    except DiscordAPIError as err:
        print(f"✗ {format_discord_troubleshooting(err, 'POST claim')}", file=sys.stderr)
        return 1

    print(f"✓ Lukittu [{task['id']}] {task['title']} ({config['dev_name']}).")
    _print_task_detail(task)
    return 0


def cmd_release(args: argparse.Namespace) -> int:
    """Vapauta aiemmin varattu tehtävä Discord-kanavalla."""
    config = _require_valid_config()
    if config is None:
        return 1

    reason = f" — {args.reason.strip()}" if args.reason else ""
    content = _format_post_content(config["dev_name"], f"{args.task_id}{reason}", "RELEASE", raw=False)
    try:
        discord_request(
            "POST",
            f"/channels/{config['channel_id']}/messages",
            config["token"],
            payload={"content": content},
        )
        print(f"✓ Tehtävä {args.task_id} vapautettu Discordissa.")
        return 0
    except DiscordAPIError as err:
        print(f"✗ {format_discord_troubleshooting(err, 'POST release')}", file=sys.stderr)
        return 1


def cmd_finish(args: argparse.Namespace) -> int:
    """Merkitse tehtävä valmiiksi (luo docs/done/<ID>.txt ja lähetä [DONE]-viesti Discordiin)."""
    project_root = get_project_root()
    try:
        data = load_tasks_data(project_root)
    except Exception as exc:
        print(f"✗ {exc}", file=sys.stderr)
        return 1

    tasks_by_id = {str(t["id"]): t for t in data["tasks"]}
    task = tasks_by_id.get(args.task_id)
    if not task:
        print(f"✗ Tuntematon tehtävä-ID: {args.task_id}", file=sys.stderr)
        return 1

    config: dict[str, str] | None = None
    dev_name = os.environ.get("DEV_NAME", "").strip()
    if not args.offline:
        config = _require_valid_config()
        if config is None:
            return 1
        dev_name = config["dev_name"]
    elif not dev_name:
        file_env = load_env_file(project_root / ENV_FILENAME)
        dev_name = file_env.get("DEV_NAME", "local-dev")

    done_dir = project_root / DONE_DIR_REL_PATH
    done_dir.mkdir(parents=True, exist_ok=True)
    done_file = done_dir / f"{args.task_id}.txt"
    now_utc = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    git_info = _get_git_summary(project_root)
    note_line = args.note.strip() if args.note else "Valmis ja testattu"

    done_lines = [
        f"task_id: {task['id']}",
        f"title: {task['title']}",
        f"milestone: {task.get('milestone', '')}",
        f"lane: {task.get('lane', '')}",
        f"completed_by: {dev_name}",
        f"completed_at_utc: {now_utc}",
        f"git: {git_info}",
        f"note: {note_line}",
        "files:",
        *[f"  - {f}" for f in (task.get("files") or [])],
    ]
    done_file.write_text("\n".join(done_lines) + "\n", encoding="utf-8")
    print(f"✓ Kirjoitettu valmistumismerkintä: {done_file}")

    if not args.offline and config is not None:
        msg = f"{task['id']} — {task['title']} ({note_line})"
        content = _format_post_content(config["dev_name"], msg, "DONE", raw=False)
        try:
            discord_request(
                "POST",
                f"/channels/{config['channel_id']}/messages",
                config["token"],
                payload={"content": content},
            )
            print(f"✓ [DONE]-ilmoitus lähetetty Discordiin ({task['id']}).")
        except DiscordAPIError as err:
            print(f"✗ {format_discord_troubleshooting(err, 'POST done')}", file=sys.stderr)
            return 1

    print(
        f"ℹ Muista commitoida `docs/done/{task['id']}.txt` PR:ään, jotta riippuvaiset tehtävät "
        "aukeavat tiimille heti mergen jälkeen."
    )
    return 0


def cmd_tasks(args: argparse.Namespace) -> int:
    """Tulosta kaikkien docs/tasks.json-tehtävien nykytila (DONE / CLAIMED / READY / BLOCKED)."""
    project_root = get_project_root()
    try:
        data = load_tasks_data(project_root)
    except Exception as exc:
        print(f"✗ {exc}", file=sys.stderr)
        return 1

    config: dict[str, str] | None = None
    if not args.offline:
        config = _require_valid_config()
        if config is None:
            return 1

    try:
        active_claims, discord_done = fetch_discord_task_state(config, args.offline)
    except DiscordAPIError as err:
        print(f"✗ {format_discord_troubleshooting(err, 'GET messages')}", file=sys.stderr)
        return 1

    tasks: list[dict[str, Any]] = data["tasks"]
    tasks_by_id = {str(t["id"]): t for t in tasks}
    local_done = load_local_done_ids(project_root)
    locked_files = get_locked_files(tasks_by_id, active_claims)

    rows: list[dict[str, Any]] = []
    for task in tasks:
        tid = str(task["id"])
        if args.milestone and str(task.get("milestone", "")).upper() != args.milestone.upper():
            continue
        if args.lane and str(task.get("lane", "")).upper() != args.lane.upper():
            continue

        deps = [str(d) for d in (task.get("depends_on") or [])]
        tfiles = [_norm_path(str(f)) for f in (task.get("files") or [])]
        if tid in local_done:
            state = "DONE"
        elif tid in discord_done:
            state = "DONE(PR)"
        elif tid in active_claims:
            state = f"CLAIMED({active_claims[tid]})"
        elif any(d not in local_done for d in deps):
            state = "BLOCKED"
        elif any(f in locked_files for f in tfiles):
            state = "FILE-LOCKED"
        else:
            state = "READY"

        rows.append(
            {
                "id": tid,
                "milestone": task.get("milestone", ""),
                "wave": task.get("wave", 0),
                "lane": task.get("lane", ""),
                "state": state,
                "title": task.get("title", ""),
                "files_count": len(tfiles),
            }
        )

    if args.json:
        print(json.dumps(rows, ensure_ascii=False, indent=2))
        return 0

    print(f"{'ID':<7} {'MS':<3} {'W':<2} {'KAISTA':<6} {'TILA':<18} {'TIED.':<5} OTSIKKO")
    print("-" * 86)
    for row in rows:
        print(
            f"{row['id']:<7} {row['milestone']:<3} {row['wave']:<2} "
            f"{row['lane']:<6} {row['state']:<18} {row['files_count']:<5} {row['title']}"
        )
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="team_sync.py",
        description="TeamSync — turvallinen Discord-tiimisynkka Antigravity-työtilaan.",
    )
    subparsers = parser.add_subparsers(dest="command", required=True)

    p_setup = subparsers.add_parser(
        "setup",
        help="Interaktiivinen käyttöönotto (.env.local + .gitignore + 3-vaiheinen Discord-testi).",
    )
    p_setup.set_defaults(func=cmd_setup)

    p_test = subparsers.add_parser(
        "test",
        help="Aja 3-vaiheinen Discord-yhteystesti nykyisellä .env.local-tiedostolla.",
    )
    p_test.set_defaults(func=cmd_test)

    p_send = subparsers.add_parser(
        "send",
        help="Lähetä tiimipäivitys Discord-kanavalle.",
    )
    p_send.add_argument(
        "message",
        nargs="+",
        help="Lähetettävä viesti.",
    )
    p_send.add_argument(
        "--tag",
        default=None,
        help="Valinnainen tunniste, esim. WIP, DONE, BLOCKER, CLAIM.",
    )
    p_send.add_argument(
        "--raw",
        action="store_true",
        help="Lähetä viesti sellaisenaan ilman [TeamSync][DEV_NAME]-etuliitettä.",
    )
    p_send.set_defaults(func=cmd_send)

    p_read = subparsers.add_parser(
        "read",
        help="Lue viimeisimmät viestit Discord-kanavalta.",
    )
    p_read.add_argument(
        "-n",
        "--limit",
        type=int,
        default=10,
        help="Luettavien viestien määrä (1–100, oletus: 10).",
    )
    p_read.add_argument(
        "--filter",
        default=None,
        help="Suodata viestit hakusanalla (kirjainkoosta riippumaton).",
    )
    p_read.add_argument(
        "--json",
        action="store_true",
        help="Tulosta viestit JSON-muodossa.",
    )
    p_read.set_defaults(func=cmd_read)

    p_status = subparsers.add_parser(
        "status",
        help="Näytä paikallinen Git-tila ja viimeisimmät kanavaviestit (tai julkaise --note).",
    )
    p_status.add_argument(
        "--note",
        default=None,
        help="Valinnainen tilapäivitys, joka lähetetään samalla Discord-kanavalle.",
    )
    p_status.add_argument(
        "-n",
        "--limit",
        type=int,
        default=5,
        help="Näytettävien viimeisimpien viestien määrä (oletus: 5).",
    )
    p_status.set_defaults(func=cmd_status)

    p_share = subparsers.add_parser(
        "share",
        help="Jaa hätä-WIP-tiedosto Discord-kanavalle liitteenä.",
    )
    p_share.add_argument(
        "file",
        help="Jaettavan tiedoston polku.",
    )
    p_share.add_argument(
        "--note",
        default=None,
        help="Valinnainen saateviesti tiedostolle.",
    )
    p_share.set_defaults(func=cmd_share)

    p_fetch_wip = subparsers.add_parser(
        "fetch-wip",
        help="Hae viimeisin (tai annetun viesti-ID:n) WIP-tiedosto .wip_cache/-kansioon.",
    )
    p_fetch_wip.add_argument(
        "message_id",
        nargs="?",
        default=None,
        help="Valinnainen Discord-viesti-ID (ilman ID:tä haetaan uusin [WIP-SHARE]-liite).",
    )
    p_fetch_wip.add_argument(
        "--out",
        default=None,
        help="Kohdekansio (oletus: .wip_cache).",
    )
    p_fetch_wip.set_defaults(func=cmd_fetch_wip)

    p_next = subparsers.add_parser(
        "next",
        help="Suosittele (ja valinnaisesti lukitse) paras vapaa tehtävä docs/tasks.json:sta.",
    )
    p_next.add_argument("--lane", default=None, help="Suodata/priorisoi työkaista (A, B, C, Shared).")
    p_next.add_argument("--milestone", default=None, help="Suodata virstanpylväs (M1, M2, M3).")
    p_next.add_argument("--claim", action="store_true", help="Lukitse ykkössuositus heti Discordissa.")
    p_next.add_argument("--offline", action="store_true", help="Älä lue Discordia (vain paikallinen docs/done/).")
    p_next.add_argument("--json", action="store_true", help="Tulosta JSON-muodossa.")
    p_next.add_argument("-n", "--limit", type=int, default=3, help="Näytettävien ehdokkaiden määrä (oletus: 3).")
    p_next.set_defaults(func=cmd_next)

    p_claim = subparsers.add_parser(
        "claim",
        help="Lukitse tietty tehtävä ja sen tiedostot Discord-kanavalla.",
    )
    p_claim.add_argument("task_id", help="Tehtävän ID (esim. M1-01).")
    p_claim.add_argument("--force", action="store_true", help="Ohita riippuvuus- tai lukkovaroitukset.")
    p_claim.set_defaults(func=cmd_claim)

    p_release = subparsers.add_parser(
        "release",
        help="Vapauta aiemmin lukitsemasi tehtävä Discord-kanavalla.",
    )
    p_release.add_argument("task_id", help="Tehtävän ID.")
    p_release.add_argument("--reason", default=None, help="Valinnainen syy vapautukselle.")
    p_release.set_defaults(func=cmd_release)

    p_finish = subparsers.add_parser(
        "finish",
        help="Merkitse tehtävä valmiiksi (luo docs/done/<ID>.txt ja lähetä [DONE]-viesti).",
    )
    p_finish.add_argument("task_id", help="Tehtävän ID.")
    p_finish.add_argument("--note", default=None, help="Lyhyt yhteenveto tuloksesta/testeistä.")
    p_finish.add_argument("--offline", action="store_true", help="Kirjoita vain docs/done/<ID>.txt ilman Discord-viestiä.")
    p_finish.set_defaults(func=cmd_finish)

    p_tasks = subparsers.add_parser(
        "tasks",
        help="Listaa kaikki docs/tasks.json-tehtävät ja niiden tilat.",
    )
    p_tasks.add_argument("--lane", default=None, help="Suodata kaista (A, B, C, Shared).")
    p_tasks.add_argument("--milestone", default=None, help="Suodata virstanpylväs (M1, M2, M3).")
    p_tasks.add_argument("--offline", action="store_true", help="Älä lue Discordia.")
    p_tasks.add_argument("--json", action="store_true", help="Tulosta JSON-muodossa.")
    p_tasks.set_defaults(func=cmd_tasks)

    return parser


def main(argv: list[str] | None = None) -> int:
    _configure_stdio()
    parser = build_parser()
    args = parser.parse_args(argv)
    return int(args.func(args))


if __name__ == "__main__":
    raise SystemExit(main())
