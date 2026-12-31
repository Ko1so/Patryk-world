"""Plays every version of a show without pictures and reports what is wrong. Exit code 1 on a failure.

  python check.py <Egg>/show [--tier Legendary] [--quick]
  python check.py <egg folder>                         the same for an egg folder that holds a show.luau itself
  python check.py eggs/_secrets [--host CloudEgg]      folders without an egg: every pet, in the show of another egg

All tiers with one pet and eight, normal, reduced motion and lowest quality; every other pet in its own tier, one HUGE pet,
and the pets that are not from this egg (the secret ones, or the pet of the sample while there are none). A normal show with one
pet is also played twice and skipped at 0.1 s, 25 %, 50 %, 75 % and just before the pop, the others are skipped once or twice.
A show folder is played with the egg and the pets that the game builds out of parts today, one pet of each tier, and once more
with the finished models of its egg when there are any.
--quick: one pet, normal settings only. --tier: only the shows of one tier.
The second table counts what the camera sees at the heaviest moment, on a computer (quality 3) and on a weak phone (quality 1).
FAIL must be fixed, WARN is worth a look.
"""
import argparse
import os
import re
import sys
import time
from concurrent.futures import ThreadPoolExecutor

import models
import show_run
from common import TOOLS, die, egg_folder, finished_of, guest_folders, is_show, load_spec, play_folder, rel
from pack import has_egg

SKIPS = ["early", 0.25, 0.5, 0.75, "late"]
SAMPLE = TOOLS.parent / "sample"
SETTINGS = [("normal", False, 3), ("reduced motion", True, 3), ("quality 1", False, 1)]
LIMITS, CARD_AFTER_POP = show_run.hatch_config()
# What every other pet of a multi-hatch may add
PER_PET = 4600, 19
# An egg and a pet that the game builds out of parts are not the show's doing, and equal parts cost little: together they
# count as many meshes as a finished egg with its pet
BUILT = 27
SCREENS = {3: 16 / 9, 1: 19.5 / 9}
MOMENTS = 90
WORKERS = max(4, (os.cpu_count() or 8) // 2)
# Counts the whole stage, also what is behind the camera; view_load() knows better
STAGE_COUNT = re.compile(r"^\d+ (triangles|different meshes|meshes) at once, more than")


def show(label, tier, pets, setting=SETTINGS[0], **more):
    """One line of the table"""
    name, reduced, quality = setting
    is_plain = setting == SETTINGS[0]
    skips = (SKIPS if is_plain else [0.25, "late"]) if len(pets) == 1 else ([0.5] if is_plain else [])
    return f"{label} {name}", dict(tier=tier, petNames=pets, screens=[show_run.screen(16 / 9, pets), show_run.screen(9 / 19, pets)],
                                   reduced=reduced, quality=quality, seed=10 + len(pets), twice=is_plain, skips=skips, **more)


def work(job):
    """About how long Lune needs for it: the long ones start first"""
    return (3 + len(job["skips"]) + job["twice"]) * (1 + show_run.TIERS.index(job["tier"])) * (2 + len(job["petNames"]))


def own_shows(folder, tiers, is_quick):
    jobs, heroes = [], set()
    for tier in tiers:
        for count in (1,) if is_quick else (1, 8):
            pets = show_run.pick_pets(folder, tier, None, count)
            heroes.add((tier, pets[0]))
            jobs += [show(f"{tier} x{count}", tier, pets, setting) for setting in (SETTINGS[:1] if is_quick else SETTINGS)]
    if is_quick:
        return jobs
    # Every pet is the best one of a hatch at some time, and brings its own Stage
    tier_of = show_run.tiers_of(folder)
    for pet in show_run.built_pets(folder):
        tier = tier_of.get(pet) or (show_run.visit(pet, folder)[0] if folder in guest_folders() else "Common")
        if tier not in tiers:
            continue
        if (tier, pet) not in heroes:
            jobs.append(show(f"{pet}, {tier}", tier, [pet]))
            jobs += [show(f"{pet}, {tier}", tier, [pet], setting, onlyStage=True) for setting in SETTINGS[1:]]
    if "Legendary" in tiers:
        best = show_run.pick_pets(folder, "Legendary")
        jobs.append(show(f"HUGE {best[0]}", "Legendary", best, huge=True))
    return jobs


def show_jobs(folder, tiers, is_quick):
    """A show folder. The pets that the game builds are all of one kind, so one of each tier is enough"""
    jobs = []
    for tier in tiers:
        for count in (1,) if is_quick else (1, 8):
            pets = show_run.pick_pets(folder, tier, None, count)
            jobs += [show(f"{tier} x{count}", tier, pets, setting, huge=show_run.is_huge(pets[0])) for setting in (SETTINGS[:1] if is_quick else SETTINGS)]
    home = finished_of(folder, load_spec(folder))
    if is_quick:
        return jobs
    if "Legendary" in tiers and not show_run.is_huge(show_run.pick_pets(folder, "Legendary")[0]):
        jobs.append(show("HUGE", "Legendary", show_run.pick_pets(folder, "Legendary"), huge=True))
    if home:
        jobs += [show(f"finished models, {tier}", tier, show_run.pick_pets(home, tier), finished=True) for tier in tiers]
    return jobs


def visiting_shows(folder, tiers):
    """The secret pets, or the pet of the sample for them -> jobs, names of the visitors, their folders"""
    home = next((f for f in guest_folders() if load_spec(f)["rarity"] == "Secrets"), None)
    if home in (None, folder) or not show_run.built_pets(home):
        home = SAMPLE
    pets = show_run.built_pets(home) if home != folder else []
    if "Secret" not in tiers or not pets:
        return [], [], []
    jobs = [show(f"visitor {pet} x1", "Secret", [pet], huge=True) for pet in pets]
    jobs.append(show(f"visitor {pets[0]} x8", "Secret", show_run.pick_pets(folder, "Secret", pets[0], 8), huge=True))
    return jobs, pets, [home]


def hosted_shows(folder, tiers):
    jobs = []
    for pet in show_run.built_pets(folder):
        tier, huge = show_run.visit(pet, folder)
        if tier in tiers:
            jobs += [show(pet, tier, [pet], setting, huge=huge) for setting in SETTINGS]
    return jobs or die(f"{rel(folder)}: no pet is built yet, run build.py")


def view_jobs(folder, tiers, is_quick, host_pets=None):
    """[(tier, number of pets, quality, job)]"""
    out = []
    for tier in tiers:
        for count in (1,) if is_quick or host_pets else (1, 8):
            pets = host_pets[tier] if host_pets else show_run.pick_pets(folder, tier, None, count)
            out += [(tier, count, quality, dict(mode="record", tier=tier, petNames=pets, huge=count == 1 and show_run.is_huge(pets[0]), screen=show_run.screen(SCREENS[quality], pets),
                                                reduced=False, quality=quality, seed=10 + count, frames=MOMENTS)) for quality in SCREENS]
    return out


def view_load(entries, tris, add):
    """Prints the heaviest moment of each show; entries: [(tier, number of pets, quality, answer of Lune)]"""
    rows, parts_seen = {}, 0
    for tier, count, quality, answer in entries:
        if answer.get("Error"):
            continue
        most = [(0, 0, {}), (0, 0, {})]
        for frame in answer["Frames"]:
            seen = show_run.in_view(frame, SCREENS[quality], tris)
            built = sum(v[0] for name, v in seen.items() if name in show_run.PART_TRIS)
            parts_seen = max(parts_seen, built if count == 1 else 0)
            spare = max(0, built - BUILT - PER_PET[1] * (count - 1))
            for i, value in enumerate((sum(v[1] for v in seen.values()), sum(v[0] for v in seen.values()) - spare)):
                if value > most[i][0]:
                    most[i] = value, frame["Time"], seen
        rows.setdefault((tier, count), {})[quality] = most
        for i, word in enumerate(("triangles", "meshes")):
            value, when, seen = most[i]
            limit = LIMITS[quality][i] + PER_PET[i] * (count - 1)
            if value > limit:
                heavy = sorted(seen.items(), key=lambda e: -e[1][1 - i])[:3]
                add(f"{value:,} {word} in view at {when:.2f} s, at most {limit:,} at quality {quality}; most of them: "
                    + ", ".join(f"{name} {parts[1 - i]:,}" for name, parts in heavy), f"{tier} x{count}")
        after = answer["Timing"]["Card"] - answer["Timing"]["Pop"]
        low, high = CARD_AFTER_POP[tier]
        if not low - 0.01 <= after <= high + 0.01:
            add(f"from Pop to Card {after:.2f} s, the {tier} show wants {low} to {high} s", "")
    if rows:
        print(f"\n{'most in view at one moment':34}{'quality 3: triangles':>22}{'meshes':>14}{'quality 1: triangles':>24}{'meshes':>14}")
        for (tier, count), found in rows.items():
            cells = [f"{found[q][i][0]:,} at {found[q][i][1]:.1f} s" if q in found else "-" for q in SCREENS for i in (0, 1)]
            print(f"{f'{tier} x{count}':34}{cells[0]:>22}{cells[1]:>14}{cells[2]:>24}{cells[3]:>14}")
        if parts_seen > BUILT:
            print(f"the {parts_seen} parts of today's egg, its cracks and its pet count as {BUILT} meshes, like a finished egg and pet")
        print(f"{'limit for one pet':34}{LIMITS[3][0]:>14,}{LIMITS[3][1]:>14}{LIMITS[1][0]:>24,}{LIMITS[1][1]:>14}\n")


def main():
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help"):
        print(__doc__)
        sys.exit(2)
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("folder")
    parser.add_argument("--tier")
    parser.add_argument("--quick", action="store_true")
    parser.add_argument("--host", default="sample")
    a = parser.parse_args()
    begin, (folder, _) = time.time(), play_folder(egg_folder(a.folder))
    spec = load_spec(folder)
    tiers = show_run.TIERS
    if a.tier:
        tiers = [t for t in tiers if t.lower() == a.tier.lower()] or die(f"--tier must be one of {', '.join(show_run.TIERS)}")
    is_hosted, visitors, homes = not has_egg(folder, spec), [], []
    is_open = is_show(spec)
    if is_open:
        is_hosted = False
        if not (folder / "show.luau").exists():
            die(f"{rel(folder)} has no show.luau yet. Its models: pack.py {folder.parent.name}/show --check")
        tiers = [t for t in tiers if t in show_run.tiers_in(folder)] or die("the vault has only a Rare and a Legendary show")
    if is_hosted and (folder / "show.luau").exists():
        die(f"{rel(folder)} has a show.luau but no egg.sculta: the game plays a show only for a pack with an egg")
    egg, is_finished = play_folder(egg_folder(a.host)) if is_hosted else (folder, False)
    if is_hosted:
        jobs, homes = hosted_shows(folder, tiers), [folder]
        print(f"{rel(folder)} has no egg: its pets are played in the show of {rel(egg)}")
    elif is_open:
        jobs = show_jobs(folder, tiers, a.quick)
    else:
        jobs = own_shows(folder, tiers, a.quick)
        if not a.quick:
            more, visitors, homes = visiting_shows(folder, tiers)
            jobs += more
    tris = {name: len(m["tri"]) for name, m in models.all_packs(egg, show_run.companions(egg, homes, is_show(load_spec(egg)))).items()} | show_run.PART_TRIS
    base = {**show_run.base_job(egg, homes, is_finished), "mode": "check", "needsShow": True, "isHost": is_hosted, "tris": tris}
    with ThreadPoolExecutor(WORKERS) as pool:
        views = view_jobs(folder, tiers, a.quick, {tier: show_run.pick_pets(egg, tier) for tier in tiers} if is_hosted else None)
        order = sorted(range(len(jobs)), key=lambda i: -work(jobs[i][1]))
        # The show of an open folder with the finished models beside it
        other = {**base, **show_run.base_job(egg, homes, True)} if is_open else base
        tasks = {i: pool.submit(show_run.lune, {**(other if jobs[i][1].get("finished") else base), "runs": [jobs[i][1]]}) for i in order}
        seen = [pool.submit(show_run.lune, {**base, **job}) for *_, job in views if not is_hosted]
        answers, seen = [tasks[i].result() for i in range(len(jobs))], [task.result() for task in seen]

    fails, warns, notes = {}, {}, {}
    missing, sounds, played, listed, has_sounds, shown = set(), set(), set(), set(), False, 0
    width = max(34, *(len(label) + 1 for label, _ in jobs))
    print(f"{'show':{width}}{'tris':>6}{'draws':>6}{'meshes':>7}{'moving':>7}{'chunks':>7}{'particles':>10}{'bursts':>7}{'flashes':>9}")

    def add(found, text, label):
        # What a guest does wrong is the business of its own folder
        if any(label.startswith(f"visitor {pet} ") and (text.startswith("pets.luau of ") or f"Stage of {pet}" in text) for pet in visitors):
            found = notes
        found.setdefault(text, []).extend([label] if label else [])
    for (label, job), answer in zip(jobs, answers):
        if answer.get("Error"):
            shown += 1
            add(fails, answer["Error"], label)
            continue
        result = answer["Results"][0]
        if result.get("IsLeftOut"):
            continue
        shown += 1
        missing |= set(answer["Missing"] or [])
        for text in answer["WrongParts"] or []:
            add(fails, text, label)
        sounds |= set(answer["MissingSounds"] or [])
        played |= set(answer["Played"] or [])
        listed |= set(answer.get("Listed") or [])
        has_sounds |= answer["HasSounds"]
        facts = result.get("Facts")
        if facts:
            print(f"{label:{width}}{facts['Triangles']:6}{facts['Draws']:6}{facts['Meshes']:7}{facts['Moving']:7}{facts['Chunks']:7}{facts['Particles']:10}"
                  f"{facts['Bursts']:7}{facts['Flashes']:6} of {facts['Asked']}")
            most = LIMITS[job["quality"]][2]
            if facts["Chunks"] > most:
                add(warns, f"{facts['Chunks']} flying pieces at once, at most {most} at quality {job['quality']}", label)
        for text in result["Problems"] or []:
            add(fails, text, label)
        for text in result["Warnings"] or []:
            if not STAGE_COUNT.match(text):
                add(warns, text, label)
        for text in answer["Notes"] or []:
            add(warns, text, label)
    view_load([(*view[:3], answer) for view, answer in zip(views, seen)], tris, lambda text, label: add(warns, text, label))
    for name in sorted(missing):
        fails[f'there is no model "{name}" in the pack or in the shared pack'] = []
    for name in sorted(sounds):
        fails[show_run.no_sound(name)] = []
    unused = sorted(listed - played - sounds)
    if unused and not is_hosted and not a.tier and not a.quick and not fails:
        warns[f"Config.Sounds lists {', '.join(unused)}, but no show plays {'it' if len(unused) == 1 else 'them'}"] = []
    if not has_sounds and any(not answer.get("Error") for answer in answers):
        print("note: HatchSounds.luau does not exist yet, sound names were not checked")
    if SAMPLE in homes:
        print("note: no secret pet is built yet, the pet of the sample stood in for them")

    def tell(word, found):
        # The same problem with other numbers is one line
        merged = {}
        for text, where in found.items():
            entry = merged.setdefault(re.sub(r"( no\. \d+)|[\d.]+", "", text), (text, []))
            entry[1].extend(w for w in where if w not in entry[1])
        for text, where in merged.values():
            place = "all shows" if len(where) == shown else ", ".join(where[:3]) + (f" and {len(where) - 3} more" if len(where) > 3 else "")
            print(f"{word} {place + ': ' if where else ''}{text}")
        return len(merged)
    tell("note (not from this egg)", notes)
    warnings, failures = tell("WARN", warns), tell("FAIL", fails)
    print(f"{rel(folder)}: {shown} shows, {failures} failures, {warnings} warnings, {time.time() - begin:.1f} s")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
