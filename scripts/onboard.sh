#!/usr/bin/env bash
set -euo pipefail

# Yhden komennon käyttöönotto tiimiläisille (macOS / Linux).
# Asentaa ja varmistaa Roblox-työkaluketjun (Rokit), Antigravity MCP-palvelimet,
# Discord TeamSync -yhteyden sekä Luau-laatuportin (Selene + StyLua).

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -t 1 ]]; then
    C_MAGENTA='\033[1;35m'
    C_CYAN='\033[1;36m'
    C_GREEN='\033[0;32m'
    C_YELLOW='\033[1;33m'
    C_RED='\033[0;31m'
    C_GRAY='\033[0;90m'
    C_WHITE='\033[1;37m'
    C_RESET='\033[0m'
else
    C_MAGENTA='' C_CYAN='' C_GREEN='' C_YELLOW='' C_RED='' C_GRAY='' C_WHITE='' C_RESET=''
fi

write_step() { printf "\n${C_CYAN}==> %s${C_RESET}\n" "$1"; }
write_ok()   { printf "  ${C_GREEN}[OK]${C_RESET}   %s\n" "$1"; }
write_warn() { printf "  ${C_YELLOW}[HUOM]${C_RESET} %s\n" "$1"; }
write_fail() { printf "  ${C_RED}[VIRHE]${C_RESET} %s\n" "$1"; }
write_info() { printf "  ${C_GRAY}[INFO]${C_RESET} %s\n" "$1"; }

add_path_if_exists() {
    local dir="$1"
    if [[ -d "$dir" && ":$PATH:" != *":$dir:"* ]]; then
        export PATH="$dir:$PATH"
    fi
}

printf "${C_MAGENTA}============================================================${C_RESET}\n"
printf "${C_MAGENTA}  Roblox Studio + Antigravity + TeamSync — Tiimiasennus${C_RESET}\n"
printf "${C_MAGENTA}============================================================${C_RESET}\n"
write_info "Projektikansio: $REPO_ROOT"

cd "$REPO_ROOT"
EXIT_CODE=0
SCULTA_MISSING=0
TEAMSYNC_WARNING=0

# ------------------------------------------------------------------
# 1. Esivaatimusten tarkistus
# ------------------------------------------------------------------
write_step "1/6 Tarkistetaan esivaatimukset (git, node, npx, python3, blender)"

MISSING_CRITICAL=()

if command -v git >/dev/null 2>&1; then
    write_ok "git löytyi ($(git --version | head -n 1))"
else
    write_fail "git puuttuu -> https://git-scm.com/downloads"
    MISSING_CRITICAL+=("git (https://git-scm.com/downloads)")
fi

if command -v node >/dev/null 2>&1; then
    write_ok "node löytyi ($(node --version | head -n 1))"
else
    write_fail "node puuttuu -> https://nodejs.org/ (asenna LTS-versio)"
    MISSING_CRITICAL+=("Node.js LTS (https://nodejs.org/)")
fi

if command -v npx >/dev/null 2>&1; then
    write_ok "npx löytyi ($(npx --version | head -n 1))"
else
    write_fail "npx puuttuu (tulee Node.js LTS -asennuksen mukana) -> https://nodejs.org/"
    MISSING_CRITICAL+=("npx / Node.js LTS (https://nodejs.org/)")
fi

PYTHON_CMD=""
if command -v python3 >/dev/null 2>&1; then
    PYTHON_CMD="python3"
    write_ok "python3 löytyi ($(python3 --version 2>&1 | head -n 1))"
elif command -v python >/dev/null 2>&1; then
    PYTHON_CMD="python"
    write_ok "python löytyi ($(python --version 2>&1 | head -n 1))"
else
    write_fail "python3 puuttuu -> https://www.python.org/downloads/"
    MISSING_CRITICAL+=("Python 3 (https://www.python.org/downloads/)")
fi

# Valinnainen Blender
if command -v blender >/dev/null 2>&1; then
    write_ok "blender löytyi ($(blender --version 2>&1 | head -n 1))"
elif [[ -x "/Applications/Blender.app/Contents/MacOS/Blender" ]]; then
    write_ok "blender löytyi (/Applications/Blender.app/Contents/MacOS/Blender)"
else
    write_warn "blender puuttuu (valinnainen, tarvitaan vain 3D-mallien UV/PBR-viimeistelyyn) -> https://www.blender.org/download/"
fi

if [[ ${#MISSING_CRITICAL[@]} -gt 0 ]]; then
    printf "\n"
    write_fail "Asennus pysäytettiin, koska seuraavat kriittiset työkalut puuttuvat:"
    for item in "${MISSING_CRITICAL[@]}"; do
        printf "    ${C_RED}- %s${C_RESET}\n" "$item"
    done
    printf "  ${C_YELLOW}Asenna puuttuvat työkalut, avaa uusi terminaali ja aja tämä skripti uudelleen.${C_RESET}\n"
    exit 1
fi

# ------------------------------------------------------------------
# 2. Roblox-työkaluketju (Rokit)
# ------------------------------------------------------------------
write_step "2/6 Asennetaan / tarkistetaan Roblox-työkaluketju (Rokit)"

add_path_if_exists "$HOME/.rokit/bin"

if ! command -v rokit >/dev/null 2>&1; then
    write_warn "rokit puuttuu — asennetaan virallisella asennusskriptillä..."
    if ! command -v curl >/dev/null 2>&1; then
        write_fail "curl puuttuu eikä rokitia voida ladata automaattisesti. Asenna curl ja yritä uudelleen."
        exit 1
    fi
    curl -fsSL https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | sh
    add_path_if_exists "$HOME/.rokit/bin"
    if ! command -v rokit >/dev/null 2>&1; then
        write_fail "rokit-asennus ei tullut näkyviin PATHiin. Avaa uusi terminaali ja aja skripti uudelleen."
        exit 1
    fi
    write_ok "rokit asennettu ($(rokit --version | head -n 1))"
else
    write_ok "rokit löytyi ($(rokit --version | head -n 1))"
fi

# Luota rokit.toml-tiedoston työkaluihin ja asenna lukitut versiot
if [[ -f "$REPO_ROOT/rokit.toml" ]]; then
    while IFS= read -r repo_slug; do
        if [[ -n "$repo_slug" ]]; then
            rokit trust "$repo_slug" >/dev/null 2>&1 || true
        fi
    done < <("$PYTHON_CMD" - "$REPO_ROOT/rokit.toml" <<'PY'
import pathlib, re, sys
text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
for match in re.finditer(r'^\s*[A-Za-z0-9_-]+\s*=\s*"([^"@]+)@', text, re.MULTILINE):
    print(match.group(1))
PY
)
fi

write_info "Ajetaan 'rokit install' (rokit.toml-versiot)..."
rokit install
add_path_if_exists "$HOME/.rokit/bin"
write_ok "Rokit-työkalut asennettu (Rojo, Selene, StyLua, Luau-LSP, Asphalt, Pesde)."

# ------------------------------------------------------------------
# 3. Antigravity MCP-palvelimet & Sculta
# ------------------------------------------------------------------
write_step "3/6 Tarkistetaan Antigravity MCP-palvelimet ja Sculta"

AGY_FOUND=0
if command -v agy >/dev/null 2>&1; then
    AGY_FOUND=1
    write_ok "agy CLI löytyi ($(command -v agy))"
else
    write_warn "agy-komentoa ei löytynyt PATHista (normaalia, jos käytät vain Antigravity IDE/Appia)."
fi

GEMINI_DIR="$HOME/.gemini"
MCP_CONFIG_PATH="$GEMINI_DIR/config/mcp_config.json"

if [[ "$AGY_FOUND" -eq 1 || -d "$GEMINI_DIR" ]]; then
    if MERGE_OUT="$("$PYTHON_CMD" - "$MCP_CONFIG_PATH" <<'PY'
import json
import pathlib
import sys

config_path = pathlib.Path(sys.argv[1])
config_path.parent.mkdir(parents=True, exist_ok=True)

if config_path.is_file():
    raw = config_path.read_text(encoding="utf-8").strip()
    if raw:
        try:
            data = json.loads(raw)
        except json.JSONDecodeError as exc:
            print(f"INVALID_JSON:{exc}", file=sys.stderr)
            sys.exit(2)
    else:
        data = {}
else:
    data = {}

if not isinstance(data, dict):
    print("INVALID_ROOT", file=sys.stderr)
    sys.exit(2)

servers = data.setdefault("mcpServers", {})
if not isinstance(servers, dict):
    print("INVALID_MCPSERVERS", file=sys.stderr)
    sys.exit(2)

desired = {
    "context7": {
        "url": "https://mcp.context7.com/mcp",
    },
    "robloxstudio-pro": {
        "command": "npx",
        "args": ["-y", "@chrrxs/robloxstudio-mcp@latest", "--auto-install-plugin"],
    },
}

added = []
kept = []
for name, cfg in desired.items():
    if name in servers:
        kept.append(name)
    else:
        servers[name] = cfg
        added.append(name)

if added or not config_path.is_file():
    config_path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")

if added:
    print("ADDED:" + ", ".join(added))
if kept:
    print("KEPT:" + ", ".join(kept))
PY
)"; then
        while IFS= read -r line; do
            case "$line" in
                ADDED:*) write_ok "Lisätty MCP-palvelimet tiedostoon $MCP_CONFIG_PATH: ${line#ADDED:}" ;;
                KEPT:*)  write_ok "Olemassa olevat MCP-palvelimet säilytetty koskemattomina: ${line#KEPT:}" ;;
            esac
        done <<< "$MERGE_OUT"
    else
        write_warn "MCP-konfiguraatiota ($MCP_CONFIG_PATH) ei voitu yhdistää automaattisesti (tarkista tiedoston JSON-syntaksi)."
    fi
else
    write_info "Antigravityn ~/.gemini-kansiota ei vielä löytynyt — avaa Antigravity kerran ja aja skripti tai jatkoprompti."
fi

add_path_if_exists "$HOME/.local/bin"
if command -v sculta >/dev/null 2>&1 && command -v sculta-mcp >/dev/null 2>&1; then
    write_ok "Sculta löytyi ($(sculta --version 2>&1 | head -n 1)) + sculta-mcp ($(command -v sculta-mcp))"
else
    SCULTA_MISSING=1
    write_warn "sculta / sculta-mcp puuttuu — Antigravityn 1-rivin jatkoprompti asentaa Scultan automaattisesti (katso loppuohje)."
fi

# ------------------------------------------------------------------
# 4. Discord TeamSync -kytkentä
# ------------------------------------------------------------------
write_step "4/6 Tarkistetaan Discord TeamSync -yhteys"

TEAM_SYNC_SCRIPT="$REPO_ROOT/.agents/skills/team-sync/scripts/team_sync.py"
ENV_LOCAL_PATH="$REPO_ROOT/.env.local"

if [[ ! -f "$TEAM_SYNC_SCRIPT" ]]; then
    write_warn "TeamSync-skriptiä ei löytynyt polusta $TEAM_SYNC_SCRIPT."
    TEAMSYNC_WARNING=1
elif [[ ! -f "$ENV_LOCAL_PATH" ]]; then
    write_info ".env.local puuttuu — käynnistetään interaktiivinen käyttöönotto (setup)..."
    if "$PYTHON_CMD" "$TEAM_SYNC_SCRIPT" setup; then
        write_ok "Discord TeamSync -käyttöönotto ja yhteystesti onnistuivat."
    else
        TEAMSYNC_WARNING=1
        write_warn "TeamSync setup/testi ei mennyt läpi. Voit ajaa myöhemmin: $PYTHON_CMD .agents/skills/team-sync/scripts/team_sync.py setup"
    fi
else
    write_info ".env.local löytyi — ajetaan live-yhteystesti (test)..."
    if "$PYTHON_CMD" "$TEAM_SYNC_SCRIPT" test; then
        write_ok "Discord TeamSync -yhteystesti läpäisty."
    else
        TEAMSYNC_WARNING=1
        write_warn "TeamSync-yhteystesti epäonnistui. Tarkista asetukset komennolla: $PYTHON_CMD .agents/skills/team-sync/scripts/team_sync.py setup"
    fi
fi

# ------------------------------------------------------------------
# 5. Kuntotarkistus (Selene + StyLua)
# ------------------------------------------------------------------
write_step "5/6 Ajetaan Luau-laatuportti (scripts/check.sh)"

if bash "$REPO_ROOT/scripts/check.sh"; then
    write_ok "Selene ja StyLua toimivat ja koodikanta on puhdas."
else
    EXIT_CODE=$?
    write_fail "scripts/check.sh raportoi virheitä (exit code $EXIT_CODE)."
fi

# ------------------------------------------------------------------
# 6. Loppuohje tiimiläiselle
# ------------------------------------------------------------------
write_step "6/6 Valmis! Klikkaa vielä nämä 3 asiaa käsin"

printf "\n"
printf "  ${C_WHITE}1) Roblox Studio MCP päälle:${C_RESET}\n"
printf "     ${C_CYAN}Assistant -> '...' -> Manage MCP Servers -> Enable Studio as MCP server -> Quick connect: Antigravity${C_RESET}\n\n"

printf "  ${C_WHITE}2) Käynnistä Antigravity uudelleen:${C_RESET}\n"
if [[ "$SCULTA_MISSING" -eq 1 ]]; then
    printf "     ${C_YELLOW}Sculta puuttui vielä — liimaa uudelleenkäynnistyksen jälkeen tämä 1-rivin prompti Antigravityn chattiin:${C_RESET}\n"
    printf "     ${C_GREEN}\"Asenna Sculta https://raw.githubusercontent.com/wrong-nebula/sculta/main/docs/agent-setup.md -ohjeen mukaan ja varmista että Context7, robloxstudio-pro ja team_sync.py test toimivat.\"${C_RESET}\n\n"
else
    printf "     ${C_GRAY}Sculta löytyi jo koneelta. Käynnistä Antigravity uudelleen, jotta kaikki MCP-palvelimet latautuvat.${C_RESET}\n\n"
fi

printf "  ${C_WHITE}3) Käynnistä Rojo-synkka:${C_RESET}\n"
printf "     ${C_CYAN}Aja terminaalissa 'rojo serve' ja yhdistä Rojo-plugin Roblox Studiossa.${C_RESET}\n\n"

if [[ "$TEAMSYNC_WARNING" -eq 1 ]]; then
    write_warn "Huom: viimeistele Discord TeamSync ennen tehtävien aloittamista komennolla:"
    printf "     ${C_YELLOW}%s .agents/skills/team-sync/scripts/team_sync.py setup${C_RESET}\n\n" "$PYTHON_CMD"
fi

exit "$EXIT_CODE"
