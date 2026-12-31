"""Writes the pets of the plan (eggs/briefs.json) into the game's configs.

  python pets_to_config.py [--check]

  src/shared/Config/CorePetConfig.luau   names, weights and cash multipliers of the nine core eggs
  src/shared/Config/PetRenames.luau      old name -> new name, for pets that players already own

The deep-space eggs keep their own table in SpaceEggConfig.luau: this script only compares it with the plan.
--check writes nothing and reports differences. Without it the two files are written when they differ from the plan.
"""
import json
import re
import sys

from common import ROOT, die

CORE = ["Common", "Rare", "Festive", "Epic", "Brainrot", "Legendary", "Creator", "Mythic", "Cosmic"]
PREFIXES = ["HUGE", "Huge", "Cosmic", "Dark Matter", "Prismatic", "Rainbow", "Diamond", "Golden", "Silver", "Secret"]
CONFIG = ROOT / "src/shared/Config"
HEAD = "--!strict\n-- Written by eggs/_base/tools/pets_to_config.py from eggs/briefs.json. Change the plan, not this file.\n"


def number(value):
    return f"{value:g}"


def main():
    if set(sys.argv[1:]) - {"--check"}:
        print(__doc__)
        sys.exit(2)
    check_only = "--check" in sys.argv[1:]
    plan = json.loads((ROOT / "eggs/briefs.json").read_text(encoding="utf-8"))
    problems, current, renames = [], {}, {}
    for rarity, egg in plan.items():
        for pet in egg["pets"]:
            name = pet["name"]
            if name in current:
                problems.append(f"{name} is in both {current[name]} and {rarity}")
            current[name] = rarity
            if any(name.startswith(p + " ") for p in PREFIXES) and not rarity.startswith("_"):
                problems.append(f"{name} begins with a word the game puts in front of names")
            old = pet.get("oldName")
            if old and old != name:
                if old in renames:
                    problems.append(f"{old} is renamed twice")
                renames[old] = name
    for old, new in renames.items():
        if old in current:
            problems.append(f"{old} is an old name and also a pet of {current[old]}")
        for name in current:
            if name != old and name.endswith(" " + old):
                problems.append(f"{name} ends with the old name {old}")

    lines = [HEAD.rstrip(), "", "export type CorePet = {", "\tName: string,", "\t-- Out of 1,000 for the whole egg",
             "\tWeight: number,", "\tCashMultiplier: number,", "}", "",
             "local CorePetConfig: { [string]: { CorePet } } = {"]
    for rarity in CORE:
        pets = plan[rarity]["pets"]
        total = sum(p["weight"] for p in pets)
        if total != 1000:
            problems.append(f"{rarity}: weights add up to {total}, not 1000")
        lines.append(f"\t{rarity} = {{")
        for p in pets:
            lines.append(f'\t\t{{ Name = "{p["name"]}", Weight = {number(p["weight"])}, '
                         f'CashMultiplier = {number(p["multiplier"])} }},')
        lines.append("\t},")
    lines += ["}", "", "return table.freeze(CorePetConfig)", ""]

    longest_first = sorted(renames)
    names = [HEAD.rstrip(), "-- M18 gave some pets a new name and a new body. Saves keep the old name, so it is changed when a profile loads.",
             "", "local NEW_NAMES: { [string]: string } = {"]
    names += [f'\t["{old}"] = "{renames[old]}",' for old in longest_first]
    names += ["}", "", "local PetRenames = {}", "",
              '-- "Golden Puff Hare" -> "Golden Snooze Pup". Names without a new one come back unchanged.',
              "function PetRenames.Current(petName: string): string",
              "\tif NEW_NAMES[petName] then", "\t\treturn NEW_NAMES[petName]", "\tend",
              '\tlocal from = string.find(petName, " ", 1, true)', "\twhile from do",
              "\t\tlocal new = NEW_NAMES[string.sub(petName, from + 1)]", "\t\tif new then",
              "\t\t\treturn string.sub(petName, 1, from) .. new", "\t\tend",
              '\t\tfrom = string.find(petName, " ", from + 1, true)', "\tend", "\treturn petName", "end", "",
              "PetRenames.NewNames = table.freeze(NEW_NAMES)", "", "return table.freeze(PetRenames)", ""]

    rewards = (CONFIG / "RewardConfig.luau").read_text(encoding="utf-8")
    secrets = (CONFIG / "PetMutationConfig.luau").read_text(encoding="utf-8")
    for pack, text, where in (("_exclusives", rewards, "RewardConfig"), ("_secrets", secrets, "PetMutationConfig")):
        for p in plan[pack]["pets"]:
            if f'"{p["name"]}"' not in text:
                problems.append(f"{pack}: {p['name']} is not in {where}")
    space = (CONFIG / "SpaceEggConfig.luau").read_text(encoding="utf-8")
    eggs = (CONFIG / "EggConfig.luau").read_text(encoding="utf-8")
    for rarity, egg in plan.items():
        if rarity.startswith("_"):
            continue
        text = eggs if rarity in CORE else space
        for label, value in [("egg name", egg["title"]), ("theme tag", egg["theme"])]:
            if f'"{value}"' not in text:
                problems.append(f"{rarity}: {label} \"{value}\" is not in the config")
        if rarity not in CORE:
            for p in egg["pets"]:
                if f'"{p["name"]}"' not in space:
                    problems.append(f"{rarity}: {p['name']} is not in SpaceEggConfig")
            if [p["weight"] for p in egg["pets"]] != [500, 300, 130, 50, 18, 2]:
                problems.append(f"{rarity}: weights differ from SpaceEggConfig")
    for file, text in (("CorePetConfig.luau", "\n".join(lines)), ("PetRenames.luau", "\n".join(names))):
        path = CONFIG / file
        if path.exists() and path.read_text(encoding="utf-8") == text:
            continue
        if check_only:
            problems.append(f"{file} is not up to date")
        else:
            path.write_text(text, encoding="utf-8", newline="\n")
            print(f"wrote src/shared/Config/{file}")
    print(f"{len(current)} pets, {len(renames)} renamed")
    if problems:
        die("\n".join(problems), 1)
    print("everything matches")


if __name__ == "__main__":
    main()
