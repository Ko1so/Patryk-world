"""Checks the plan of all eggs: python eggs/check_briefs.py [--packs]

eggs/briefs.json against the pets the game had before M18 (odds, multipliers, tiers, names, renames, body plans), world
colours against the rarity light, that no two eggs share an idea; eggs/SHOWS.md against the limits of eggs/WORLD_SHOWS.md
section 2, briefs.json, the sound bank and the shared models; eggs/BRIEFS.md and every BRIEF.md against briefs.json.
--packs also compares every pack.json that exists: packs are work in progress for as long as an egg is being built.
Exit code 1 on a problem.
"""
import json
import re
import subprocess
import sys
from collections import Counter
from itertools import combinations
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# The game before M18: the names every save can hold
BASE_COMMIT = "25db3d9"
FOLDERS = dict(
    Common="CloudEgg", Rare="EmeraldSkyEgg", Festive="NorthPoleEgg", Epic="StormVoltEgg", Brainrot="SigmaBrainrotEgg",
    Legendary="SunburstGoldEgg", Creator="CreatorPlayButtonEgg", Mythic="PrismaticMythicEgg", Cosmic="MultiverseCosmicEgg",
    Stellar="SugarCometEgg", Glacial="IceRingEgg", Toxic="ToxicOozeEgg", Neon="ArcadeEgg", Infernal="DragonForgeEgg",
    Abyssal="KrakenPearlEgg", Chrono="TimeRiftEgg", Void="EventHorizonEgg", Divine="HaloEgg", Patrik="GoldenPatrikEgg")
TIERS = ("Common", "Rare", "Legendary", "Secret")
IDEAS = ("journey", "entrance", "motion", "signature", "camera", "eggShape", "title", "theme", "hint", "lastSecond",
         "rareIdea", "legendaryTurn", "secretIdea", "hush", "hit", "wayOut", "veil", "hiddenWorld")
# HatchContext.Arrival; "Own" = the show has its own Reveal
ARRIVALS = ("Jump", "Drop", "Rise", "Slide", "Float", "Grow", "Own")
# Colour distance (CIE Lab). Under about 20 two colours are hard to tell apart in half a second.
APART = 20
# Limits of the house rules in eggs/BRIEFS.md
MOST_DARK, MOST_PROPS, LEAST_JOKES = 2, 6, 5
# The parts of a world, eggs/_base/WORLD_API.md
# No show uses "Fall": the 12 pieces of a sky would look the same in every egg
SKIES, FROM = {"Fade", "Sweep", "Iris"}, {"Top", "Horizon", "Back"}
MOVES, RESTS = {"None", "Flip", "Hop", "Drop"}, {"Flat", "Broken", "Float", "Gone"}
STYLES = {"clear", "clouds", "storm", "nebula", "rays", "aurora", "embers", "waves", "grid"}
SECTION_LINES = (25, 50)
# SHOWS.md, "How to read a section" and "What holds in every show"
OPENING, OPENING_VAULT = [0, 0.28, 0.65, 0.9], [0, 0.3, 0.8, 1.35]
JOKE = (1.2, 3.0)
MOST_MESHES, MOST_SAME_REVEAL, MOST_ROLL = (150, 70), 3, 15
PET_BEGINS = -0.15
# The flat picture of the Arcade Egg is seen from far away with a very long lens
LENS, FLAT = (26, 50), "Neon"
# Names of earlier drafts that never were in the game
DROPPED = ("Pillow Pup", "Spectrum Kitsune")
# Must match EggConfig's NAME_PREFIXES
PREFIXES = ("HUGE ", "Huge ", "Cosmic ", "Dark Matter ", "Prismatic ", "Rainbow ", "Diamond ", "Golden ", "Silver ", "Secret ")
BANNED = re.compile(r"feast|hopnat|showhop|casehop|pewdie|sketchy|jynx|kreek|skibidi|grimace|grinch|chad|rudolph|frosty|"
                    r"tralal|bombard|tung|capuch|cappucc|instinct|polar express|playbutton|youtube|twitch|tiktok", re.I)
problems = []


def check(ok, text):
    if not ok:
        problems.append(text)


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (1, 3, 5))


def distance(a, b):
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5


def lab(text):
    r, g, b = (c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (v / 255 for v in rgb(text)))
    x = (0.4124564 * r + 0.3575761 * g + 0.1804375 * b) / 0.95047
    y = 0.2126729 * r + 0.7151522 * g + 0.0721750 * b
    z = (0.0193339 * r + 0.1191920 * g + 0.9503041 * b) / 1.08883
    x, y, z = (v ** (1 / 3) if v > 216 / 24389 else (24389 / 27 * v + 16) / 116 for v in (x, y, z))
    return 116 * y - 16, 500 * (x - y), 200 * (y - z)


def apart(a, b):
    return distance(lab(a), lab(b))


def hatch_config():
    """-> tier -> "#RRGGBB", tier -> (shortest, longest show), tier -> (shortest, longest climb of the odds)"""
    text = (ROOT / "src/shared/Config/HatchConfig.luau").read_text(encoding="utf-8")
    colors, seconds, climb = (re.search(rf"local {name}\b.*?= \{{\n(.*?)\n\}}", text, re.S).group(1) 
                              for name in ("TIER_COLORS", "TIER_SECONDS", "POP_TO_CARD"))
    return ({t: "#%02X%02X%02X" % tuple(map(int, c)) for t, *c in re.findall(r"(\w+) = rgb\((\d+), (\d+), (\d+)\)", colors)},
            *({t: (float(a), float(b)) for t, a, b in re.findall(r"(\w+) = \{ Min = ([\d.]+), Max = ([\d.]+) \}", block)}
              for block in (seconds, climb)))


def check_times(label, t, tier):
    low, high = SECONDS[tier]
    check(low <= t["settle"] <= high, f"{label} lasts {t['settle']}, allowed {low} to {high}")
    low, high = CLIMB[tier]
    climb = round(t["card"] - t["pop"], 2)
    check(low <= climb <= high, f"{label}: {climb} from pop to card, allowed {low} to {high}")
    check(0 < t["pop"] < t["card"] < t["settle"], f"{label}: order of pop, card, settle")


def old_config(name):
    ref = f"{BASE_COMMIT}:src/shared/Config/{name}.luau"
    return subprocess.run(["git", "show", ref], cwd=ROOT, capture_output=True, check=True).stdout.decode("utf-8").replace("\r\n", "\n")


def old_pets():
    """rarity -> pet names before M18, plus the secret and exclusive names"""
    text = old_config("EggConfig")
    out = {}
    for rarity, block in re.findall(r'Rarity = "(\w+)",.*?PetNames = table\.freeze\(\{(.*?)\}\)', text, re.S):
        out[rarity] = re.findall(r'"([^"]+)"', block)
    text = old_config("SpaceEggConfig")
    for area in re.split(r'\n\t\tRarity = "', text)[1:]:
        names = re.search(r'\{ ("[A-Z][^{}]*") \}', area)
        out[area.split('"', 1)[0]] = (re.findall(r'"([^"]+)"', names.group(1)) if names else []) + re.findall(r'\n\t+Name = "([^"]+)"', area)
    text = old_config("PetMutationConfig")
    out["_secrets"] = re.findall(r'"([^"]+)"', re.search(r"SECRET_PET_NAMES[^{]*\{ string \} = table\.freeze\(\{(.*?)\}\)", text, re.S).group(1))
    text = old_config("RewardConfig")
    out["_exclusives"] = re.findall(r'\n\t\tName = "([^"]+)"', text.split("EXCLUSIVE_EGG_ODDS")[0])
    return out


briefs = json.loads((ROOT / "eggs/briefs.json").read_text(encoding="utf-8"))
today = old_pets()
TIER_COLORS, SECONDS, CLIMB = hatch_config()
del TIER_COLORS["Common"]
check(set(SECONDS) == set(TIERS) and set(TIER_COLORS) == set(TIERS[1:]), "HatchConfig.luau has other tiers")
eggs = {k: v for k, v in briefs.items() if not k.startswith("_")}
print(f"game before M18: {sum(len(v) for k, v in today.items() if k[0] != '_')} egg pets, "
      f"{len(today['_secrets'])} secret, {len(today['_exclusives'])} exclusive")
check(set(eggs) == set(FOLDERS), f"eggs missing or unknown: {set(eggs) ^ set(FOLDERS)}")

print(f"{'egg':11}{'pets':>5}{'sum':>6}{'com':>5}{'rare':>5}{'leg':>5}{'legendary':>11}{'avg cash':>10}")
for key, egg in eggs.items():
    pets = egg["pets"]
    weights = [p["weight"] for p in pets]
    check(egg["folder"] == FOLDERS.get(key), f"{key}: folder {egg['folder']}")
    check((ROOT / "eggs" / egg["folder"] / "BRIEF.md").is_file(), f"{key}: no BRIEF.md")
    check(sum(weights) == 1000, f"{key}: weights sum to {sum(weights)}")
    check(weights == sorted(weights, reverse=True), f"{key}: weights do not fall")
    tiers = Counter()
    for p in pets:
        tier = "Common" if p["weight"] >= 100 else "Rare" if p["weight"] >= 10 else "Legendary"
        tiers[tier] += 1
        check(p["tier"] == tier, f"{key}: {p['name']} is {p['tier']}, weight says {tier}")
        check(1 <= p["multiplier"] <= 6, f"{key}: {p['name']} multiplier {p['multiplier']}")
    cash = [p["multiplier"] for p in pets]
    check(cash == sorted(cash), f"{key}: a rarer pet earns less than a more common one")
    check(tiers["Common"] >= 1 and 1 <= tiers["Rare"] <= 3 and tiers["Legendary"] == 1, f"{key}: tiers {dict(tiers)}")
    check(2 <= min(weights) < 10, f"{key}: rarest weight {min(weights)}")
    average = sum(p["weight"] * p["multiplier"] for p in pets) / 1000
    check(average <= 1.15, f"{key}: average cash {average:.4f} is above 1.15")
    for tier in TIERS:
        check_times(f"{key} {tier}", egg["timing"][tier], tier)
    for tier, color in TIER_COLORS.items():
        check(distance(rgb(egg["core"]), rgb(color)) >= 90, f"{key}: core light looks like the {tier} light before the hint")
        world = [(role, egg["palette"][role]) for role in ("Main", "Accent", "Cover")]
        for role, own in world + [(f"sky at {height}", own) for height, own in egg["dome"]["stops"]]:
            check(apart(own, color) >= APART, f"{key}: {role} {own} hides the {tier} light, distance {apart(own, color):.0f}")
    check(set(egg["arrival"]) == set(TIERS) and set(egg["arrival"].values()) <= set(ARRIVALS), f"{key}: arrival {egg['arrival']}")
    cracks = egg["cracks"]
    low, high = dict(auto=(8, 14), hand=(2, 39)).get(cracks["kind"], (0, 0))
    check(low <= cracks["pieces"] <= high, f"{key}: cracks {cracks}")
    check(cracks["kind"] == "auto" or cracks.get("of"), f"{key}: hand-made cracks do not say what the pieces are")
    check(1 <= len(egg["props"] + egg["secretProps"]) <= MOST_PROPS, f"{key}: more than {MOST_PROPS} props beside the giant")
    check(set(egg["arrival"]) == set(egg["timing"]), f"{key}: tiers of arrival and timing")
    print(f"{key:11}{len(pets):5}{sum(weights):6}{tiers['Common']:5}{tiers['Rare']:5}{tiers['Legendary']:5}"
          f"{'1 in %.0f' % (1000 / min(weights)):>11}{average:10.4f}")

everyone, files, plans, renames = Counter(), Counter(), Counter(), {}
for key, group in briefs.items():
    names = today.get(key, [])
    check(len(names) == len(group["pets"]), f"{key}: {len(group['pets'])} pets, the game had {len(names)}")
    inside = Counter(p["bodyPlan"].lower() for p in group["pets"])
    check(max(inside.values()) == 1, f"{key}: same body plan twice {inside.most_common(1)}")
    plans.update(inside)
    for name in names:
        hits = [p for p in group["pets"] if name in (p["name"], p["oldName"])]
        check(len(hits) == 1, f"{key}: old pet {name} is covered {len(hits)} times")
    for p in group["pets"]:
        name = p["name"]
        everyone[name.lower()] += 1
        files[p["file"]] += 1
        check(p["oldName"] != name, f"{name}: old and new name are the same")
        check(name in names or p["oldName"] in names, f"{key}: {name} replaces nothing")
        check(not BANNED.search(name), f"{name}: looks like a real person or brand")
        check(name.isascii() and len(name) <= 26, f"{name}: not ASCII or longer than 26")
        check(p["file"] == "pet_" + re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_"), f"{name}: file {p['file']}")
        if not key.startswith("_"):
            check(not name.startswith(PREFIXES), f"{name}: starts with a gate or fuse prefix")
        if p["oldName"]:
            renames[p["oldName"]] = name
    for color in [*group["palette"].values(), group["core"], *(c for _, c in group["dome"]["stops"])]:
        check(re.fullmatch(r"#[0-9A-F]{6}", color), f"{key}: colour {color}")
    heights = [h for h, _ in group["dome"]["stops"]]
    check(heights == sorted(heights) and heights[0] == -1 and heights[-1] == 1, f"{key}: dome heights {heights}")
for counter, what in ((everyone, "name"), (files, "file"), (plans, "body plan")):
    for text, count in counter.items():
        check(count == 1, f"{what} used {count} times in the game: {text}")
for old in renames:
    check(old.lower() not in everyone, f"old name {old} is used by another pet, saves would be mixed up")

for field in IDEAS:
    values = Counter(egg[field].lower() for egg in eggs.values())
    check(max(values.values()) == 1, f"{field} used twice: {values.most_common(1)}")
for name, count in Counter(p for egg in eggs.values() for p in egg["props"] + egg["secretProps"]).items():
    check(count == 1 and re.fullmatch(r"prop_[a-z_]+", name), f"prop {name}: used {count} times or a bad name")
shapes = Counter()
for key, egg in eggs.items():
    shape = egg["pets"][-1].get("blackShape")
    check(shape, f"{key}: the legendary pet has no blackShape")
    shapes[shape] += 1
    check(sum("blackShape" in p for p in egg["pets"]) == 1, f"{key}: blackShape belongs to the legendary pet only")
check(max(shapes.values()) == 1, f"two legendary pets have the same shape: {shapes.most_common(1)}")
found = [key for key, egg in eggs.items() if egg["darkSecret"]]
check(len(found) <= MOST_DARK, f"darkSecret: {found}, at most {MOST_DARK}")
check(sum(bool(egg["smallJoke"]) for egg in eggs.values()) >= LEAST_JOKES, "too few Legendaries end with a small joke")
pairs = sorted((apart(a["palette"]["Main"], b["palette"]["Main"]), ka, kb) for (ka, a), (kb, b) in combinations(eggs.items(), 2))
for d, a, b in pairs:
    check(d >= APART, f"{a} and {b} have nearly the same main colour, distance {d:.0f}")
print("closest main colours:", ", ".join(f"{a}/{b} {d:.0f}" for d, a, b in pairs[:5]))
near = sorted((apart(own, color), key, role, tier) for key, egg in eggs.items() for role, own in egg["palette"].items()
              if role in ("Main", "Accent") for tier, color in TIER_COLORS.items())
print("closest to a tier colour:", ", ".join(f"{key} {role}/{tier} {d:.0f}" for d, key, role, tier in near[:5]))

overview = (ROOT / "eggs/BRIEFS.md").read_text(encoding="utf-8")
rows = [line.lower() for line in overview.splitlines() if line.startswith("|")]


def in_table(what, *texts):
    check(any(all(str(t).lower() in row for t in texts) for row in rows), f"BRIEFS.md has no row with {what}: {' + '.join(map(str, texts))}")


for key, egg in eggs.items():
    label = f"**{key}**"
    in_table("the colours", label, *(egg["palette"][role] for role in ("Main", "Accent", "Light", "Dark")), egg["core"])
    for field in ("journey", "entrance", "motion", "signature", "camera"):
        in_table(field, f"**{egg['title']}** ({key})", egg[field])
    for field in ("eggShape", "hint", "lastSecond", "rareIdea", "legendaryTurn", "secretIdea"):
        in_table(field, label, egg[field])
    in_table("the length of the shows", f"| {key} |", " / ".join(f"{egg['timing'][tier]['settle']:.2f}" for tier in TIERS))
    in_table("the arrivals", label, " | ".join(egg["arrival"][tier] for tier in TIERS))
    in_table("the models", label, egg["giant"]["file"], *egg["props"], *egg["secretProps"])
    in_table("the cracks", label, f"{egg['cracks']['kind']}, {egg['cracks']['pieces']}")
    in_table("the legendary shape", label, egg["pets"][-1]["name"], egg["pets"][-1]["blackShape"])
for old, new in renames.items():
    in_table("the rename", f"| {old} |", f"**{new}**")
for name in DROPPED:
    check(name.lower() not in everyone and name not in overview, f"{name} is a dropped name")

# ---- eggs/SHOWS.md ----
shows = (ROOT / "eggs/SHOWS.md").read_text(encoding="utf-8")
sections = {int(text.split(".")[0]): text for text in re.split(r"\n## (?=\d+\. )", re.split(r"\n# Comparison", shows)[0])[1:]}
bank = (ROOT / "src/shared/Config/HatchSounds.luau").read_text(encoding="utf-8")
SOUNDS = set(re.findall(r"(?m)^\t([A-Za-z0-9]+) = \{", bank))
MODELS = {p.stem for folder in ("fx", "world") for p in (ROOT / "eggs/_base" / folder).glob("*.sculta")}
MODELS |= set(re.findall(r'"(w_[a-z_]+)"', (ROOT / "eggs/_base/world/pack.json").read_text(encoding="utf-8")))


def table_rows(text, columns):
    rows = [[cell.strip() for cell in line.strip("|").split("|")] for line in text.splitlines() if line.startswith("| ")]
    return [row for row in rows if len(row) == columns][1:]


def check_beats(label, beats, start, end):
    """beats: (time, what happens, camera, sounds)"""
    times = [beat[0] for beat in beats]
    check(times == sorted(set(times)) and times[0] == start and times[-1] <= end, f"{label}: times {times}")
    for time, _, camera, sounds in beats:
        for roll in re.findall(r"(?:rolls?|tilted|leans)\D*(\d+) degrees", camera):
            check(int(roll) <= MOST_ROLL, f"{label} {time}: the picture rolls {roll} degrees")
        for lens in re.findall(r"(?:, |lens |opens to )(\d\d)(?= degrees| at the end|[,;:.]| $|$)", re.sub(r"\([^)]*\)", "", camera)):
            check(LENS[0] <= int(lens) <= LENS[1], f"{label} {time}: lens of {lens} degrees")
        for part in sounds.split(","):
            name = re.match(r"\s*(?:then |\d\.\d+ s later )?([A-Z][A-Za-z0-9]+)", part)
            check(not name or name[1] in SOUNDS, f"{label} {time}: no sound {name and name[1]}")


def check_lines(label, text):
    lines = len([line for line in text.splitlines() if line.strip()])
    check(SECTION_LINES[0] <= lines <= SECTION_LINES[1], f"{label}: {lines} lines")
    for name in set(re.findall(r"`((?:w|fx)_[a-z_]+)`", text)):
        check(name in MODELS, f"{label}: no shared model {name}")


def check_show(number, key, group, show_tiers):
    """show_tiers: name of a tier in the table -> tier whose limits count"""
    text, label = sections[number], f"SHOWS.md {number} {key}"
    check(text.startswith(f"{number}. {'Exclusives' if key[0] == '_' else key}: "), f"{label}: another title")
    check_lines(label, text)
    beats = [(tier, float(time), what, camera, sounds) for tier, time, what, camera, _, sounds in table_rows(text, 6)]
    check({beat[0] for beat in beats} == {"all", *show_tiers}, f"{label}: tiers in the table")
    opening = [beat for beat in beats if beat[0] == "all"]
    check([beat[1] for beat in opening] == (OPENING_VAULT if key[0] == "_" else OPENING), f"{label}: beats of the opening")
    check("Takeover" in opening[-1][2] and not re.search(r"\bnoon\b", text), f"{label}: takeover not last, or noon")
    for name, tier in show_tiers.items():
        t, own = group["timing"][name], f"{label} {name}"
        check_times(own, t, tier)
        check(f"{name} {t['pop']:.2f} / {t['card']:.2f} / {t['settle']:.2f}" in text, f"{own}: other times than briefs.json")
        mine = [beat for beat in beats if beat[0] in ("all", name)]
        check(mine[:len(opening)] == opening, f"{own}: does not begin like the others")
        check_beats(own, [beat[1:] for beat in mine], 0, t["settle"])
        check([beat[1] for beat in mine if "**Pop**" in beat[2]] == [t["pop"]], f"{own}: row of the pop")
        check(sum(beat[2].count("TierHint") for beat in mine) == 1, f"{own}: TierHint must come exactly once")
        check(all(beat[1] <= t["pop"] for beat in mine if "TierHint" in beat[2]), f"{own}: TierHint after the pop")
        if tier == "Legendary":
            check([beat[1] for beat in mine if "**Card.**" in beat[2]] == [t["card"]], f"{own}: row of the card")
            joke = re.findall(r"\*\*Joke ([\d.]+) to ([\d.]+):\*\*", text)
            check(len(joke) == bool(group.get("smallJoke")), f"{own}: joke in SHOWS.md and smallJoke")
            for a, b in joke:
                check(max(t["settle"], t["card"] + JOKE[0] - 0.001) <= float(a) < float(b) <= t["card"] + JOKE[1] + 0.001, f"{own}: joke {a} to {b}")
        if tier == "Common":
            check(sum(bool(re.search(r"\bcut\b", beat[3])) for beat in mine) <= 1, f"{own}: more than one cut")
        if tier == "Secret":
            check(sum("**Hidden world**" in beat[2] for beat in mine) == 1, f"{own}: one hidden world")
            for beat in mine:
                if "**Pop**" in beat[2]:
                    check("only for another pet" in beat[2], f"{own}: the pop is not marked")
                else:
                    check("ImpactBig" not in beat[4], f"{own} {beat[1]}: ImpactBig belongs to the secret pet")
    models = [group["giant"]["file"], *group["props"], *group["secretProps"]]
    listed = set(re.findall(r"`((?:prop|giant)_[a-z_]+)`", re.search(r"\*\*Own models:\*\*(.*?)\*\*Kit", text)[1]))
    check(listed == set(models), f"{label}: other own models than briefs.json {sorted(listed ^ set(models))}")
    domes = re.findall(r"`(dome\w*)` (\w+):", re.search(r"\*\*Domes:\*\* (.*)", text)[1])
    check(sorted(domes) == sorted((d["file"], d["style"]) for d in group["domes"]), f"{label}: other domes than briefs.json {domes}")
    for d in group["domes"]:
        check(d["style"] in STYLES, f"{label}: dome style {d['style']}")
        check(all(c in text for c in d.get("colors", [])), f"{label}: colours of {d['file']}")
    meshes = re.search(r"\*\*Meshes in view at the fullest moment:\*\* quality 3 about (\d+), quality 1 about (\d+)", text)
    check(meshes and [int(n) for n in meshes.groups()] == group["meshes"], f"{label}: meshes in SHOWS.md and briefs.json")
    check(all(n <= most for n, most in zip(group["meshes"], MOST_MESHES)), f"{label}: too many meshes {group['meshes']}")
    world = group["takeover"]
    near = world.get("near")
    check(near in (None, "swirl") or f"`{near}`" in text, f"{label}: near layer {near}")
    check(world["sky"] in SKIES and world["ground"] in MOVES and world["rest"] in RESTS, f"{label}: takeover {world}")
    check((world["sky"] == "Iris") == (world.get("from") in FROM), f"{label}: an iris needs a side, nothing else does")
    check(group["veil"] == "Glass" or group["veil"] in MODELS, f"{label}: no veil {group['veil']}")


numbers = {key: i for i, key in enumerate(eggs, 1)} | {"_exclusives": len(eggs) + 1}
everybody = {**eggs, "_exclusives": briefs["_exclusives"]}
check(sorted(sections) == list(range(1, len(everybody) + len(briefs["_secrets"]["pets"]) + 1)), f"SHOWS.md: sections {sorted(sections)}")
for key, number in numbers.items():
    check_show(number, key, everybody[key], dict(Normal="Rare", Huge="Legendary") if key[0] == "_" else {t: t for t in TIERS})
for number, pet in enumerate(briefs["_secrets"]["pets"], len(everybody) + 1):
    text, label = sections[number], f"SHOWS.md {number} {pet['name']}"
    check(pet["name"] in text.splitlines()[0], f"{label}: another pet")
    check_lines(label, text)
    beats = [(float(time), what, camera, sounds) for time, what, camera, _, sounds in table_rows(text, 5)]
    check_beats(label, beats, PET_BEGINS, 1)
    check(sum("ImpactBig" in beat[3] for beat in beats) == 1, f"{label}: exactly one ImpactBig")
    check("**Card**" in beats[-1][1], f"{label}: does not end with the card")
    check(all(f"`{name}`" in text for name in pet["show"]["props"]), f"{label}: props")
for name, count in Counter(p for g in [*everybody.values(), *(p["show"] for p in briefs["_secrets"]["pets"])]
                           for p in g["props"] + g.get("secretProps", [])).items():
    check(count == 1, f"prop {name} used by {count} shows")

# How two shows may resemble each other: in one of these at most
kinds = {key: dict(sky=(g["takeover"]["sky"], g["takeover"].get("from"), g["takeover"].get("near")), ground=(g["takeover"]["ground"], g["takeover"]["rest"]),
                   dome=g["domes"][[d["file"] for d in g["domes"]].index("dome")]["style"], veil=g["veil"]) for key, g in everybody.items()}
reveals = Counter(g["revealShot"]["kind"] for g in everybody.values())
check(max(reveals.values()) <= MOST_SAME_REVEAL, f"the same reveal shot too often: {reveals.most_common(2)}")
for (a, x), (b, y) in combinations(kinds.items(), 2):
    same = [field for field in x if x[field] == y[field]]
    check(len(same) <= 1, f"{a} and {b} have the same {' and '.join(same)}")
used = [g["takeover"] for g in everybody.values()]
for what, all_of, found in (("sky", SKIES, {t["sky"] for t in used}), ("side of an iris", FROM, {t.get("from") for t in used} - {None}),
                            ("ground", MOVES, {t["ground"] for t in used}), ("rest of the ground", RESTS, {t["rest"] for t in used}),
                            ("dome", STYLES, {d["style"] for g in everybody.values() for d in g["domes"]})):
    check(all_of == found, f"{what} nobody uses, or unknown: {sorted(all_of ^ found)}")
compare = table_rows(shows.split("## All shows side by side")[1].split("\n## ")[0], 11)
check([re.search(r"\((\w+)\)", row[0])[1] for row in compare] == list(everybody), "SHOWS.md: comparison table has other rows")
for row, g in zip(compare, everybody.values()):
    check(row[6].startswith(f"{g['revealShot']['kind']}: "), f"SHOWS.md: {row[0]} has another reveal shot than briefs.json")
rooms = table_rows(shows.split("## Room for the four secret pets")[1], 6)
check([row[0] for row in rooms] == list(eggs) and all(all(row) for row in rooms), "SHOWS.md: table with the room for the secret pets")
for x, y in combinations(compare, 2):
    same = [i for i, (p, q) in enumerate(zip(x, y)) if p.lower() == q.lower()]
    check(len(same) <= 1, f"SHOWS.md: {x[0]} and {y[0]} are alike in columns {same}")

# ---- every BRIEF.md ----
OLD_PARTS = ("World and story", "Stage set", "How the pet arrives", "Signature moment", "Beats", "After the pop", "Camera", "Sound", "Their show")


def behind(key, group):
    """What the BRIEF.md of a folder does not say yet"""
    text = (ROOT / "eggs" / group["folder"] / "BRIEF.md").read_text(encoding="utf-8")
    colors = {*group["palette"].values(), group["core"], *(c for _, c in group["dome"]["stops"])}
    part = re.search(r"\n## Colours\n(.*?)\n## ", text, re.S)
    out = [f"colour {c} missing" for c in sorted(colors) if c not in text]
    out += [f"old colour {c}" for c in sorted(set(re.findall(r"#[0-9A-F]{6}", part.group(1) if part else "")) - colors)]
    for p in group["pets"]:
        out += [f"{p['name']}: {p[field]} missing" for field in ("name", "file", "bodyPlan") if p[field].lower() not in text.lower()]
    known = {*group.get("props", []), *group.get("secretProps", []), *(m for p in group["pets"] for m in p.get("show", {}).get("props", []))}
    out += [f"{name} is not in briefs.json" for name in sorted(set(re.findall(r"\bprop_[a-z_]+", text)) - known)]
    if "cracks" in group and f"{group['cracks']['kind']}, {group['cracks']['pieces']}" not in text:
        out.append("no line with the kind of cracks")
    out += [f"old part \"{name}\"" for name in OLD_PARTS if re.search(rf"(?m)^## {name}", text)]
    pointer = re.search(r"(?m)^## Show\n.*`eggs/SHOWS.md`, sections? (\d+)", text)
    first = numbers.get(key, len(everybody) + 1)
    if not pointer or int(pointer[1]) != first:
        out.append(f"does not point to section {first} of SHOWS.md")
    return out + [f"dropped name {name}" for name in DROPPED if name in text]


def behind_pack(key, group):
    pack = ROOT / "eggs" / group["folder"] / "pack.json"
    if not pack.is_file():
        return []
    spec, out = json.loads(pack.read_text(encoding="utf-8")), []
    known = {p["name"]: p["file"] for p in group["pets"]}
    if spec.get("pets") != known:
        out.append(f"pack.json: other pets {sorted(set(spec.get('pets', {}).items()) ^ set(known.items()))}")
    dome = spec.get("domes", {}).get("dome") or spec.get("dome")
    if dome and [[h, c.upper()] for h, c in dome["stops"]] != group["dome"]["stops"]:
        out.append("pack.json: another sky")
    return out


for key, group in briefs.items():
    for text in behind(key, group) + (behind_pack(key, group) if "--packs" in sys.argv[1:] else []):
        check(False, f"{group['folder']}: {text}")
print(f"{sum(everyone.values())} pets, {len(renames)} renamed, {len(sections)} shows")
for text in problems:
    print("PROBLEM", text)
print("OK" if not problems else f"{len(problems)} problems")
sys.exit(1 if problems else 0)
