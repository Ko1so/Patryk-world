"""Puts a finished show, or finished pets, into the game's source.

  python install.py <Egg>/show [--check] [--skip-show-check]
  python install.py <egg folder> [the same options]

Formats show.luau and pets.luau, runs Selene, the type check and check.py, packs the models, then copies
  show.luau -> src/client/Hatch/Eggs/<Rarity>.luau        pets.luau -> src/client/Hatch/Pets/<Rarity>.luau
A show folder has the pack Show<Rarity>, but its show gets the name of the egg: CloudEgg/show/show.luau ->
Hatch/Eggs/Common.luau. A show folder without show.luau (props of the secret pets) only gets its pack.
Nothing is copied when a step fails. --check runs the same checks and changes no source: it only tells that a file is not
formatted, and writes neither the pack nor the copies (a pack that is older than the models is renewed, as by preview.py). --skip-show-check leaves check.py out.
Works for eggs/_secrets and eggs/_exclusives too: their pets are then checked in the show of the sample.
"""
import re
import sys

import typecheck
from common import ROOT, TOOLS, die, egg_folder, is_show, load_spec, rel, run, target_of
from pack import has_egg

GENERATED = "-- Installed from {}. Edit that file and run eggs/_base/tools/install.py.\n"


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = {a for a in sys.argv[1:] if a.startswith("--")}
    if len(args) != 1 or flags - {"--check", "--skip-show-check"}:
        print(__doc__)
        sys.exit(2)
    folder = egg_folder(args[0])
    spec = load_spec(folder)
    pairs = [(folder / file, ROOT / f"src/client/Hatch/{place}/{target_of(spec)}.luau")
             for file, place in (("show.luau", "Eggs"), ("pets.luau", "Pets")) if (folder / file).exists()]
    if not pairs and not is_show(spec):
        die(f"{rel(folder)} has neither show.luau nor pets.luau")
    failed, is_check = False, "--check" in flags
    for source, _ in pairs:
        text = source.read_text(encoding="utf-8")
        if not text.startswith("--!strict"):
            print(f"FAIL {rel(source)} must start with --!strict")
            failed = True
        done = run(["stylua", *(["--check"] if is_check else []), source])
        if done.returncode and is_check and not done.stderr.strip():
            print(f"note: {rel(source)} is not formatted yet; install.py without --check does it")
        elif done.returncode:
            print("FAIL stylua: " + done.stderr.strip())
            failed = True
    done = run(["selene", "--version"]) if not pairs else run(["selene", "--display-style", "quiet", *[p for p, _ in pairs]])
    if done.returncode:
        lines = [l for l in done.stdout.splitlines() if re.search(r"\b(error|warning)\[", l)]
        print("FAIL selene:\n  " + "\n  ".join(lines or [done.stderr.strip()]))
        failed = True
    errors = typecheck.check([str(folder)]) if pairs else []
    if errors:
        print("FAIL types:\n  " + "\n  ".join(errors))
        failed = True
    done = run([sys.executable, TOOLS / "pack.py", folder, *(["--check"] if is_check else [])])
    for line in (done.stdout + done.stderr).splitlines():
        if line.startswith(("PROBLEM", "WARN", "Trace", "wrote")):
            print("pack: " + line)
    failed |= done.returncode != 0
    if not (folder / "show.luau").exists() and (has_egg(folder, spec) or is_show(spec)):
        print(f"note: {rel(folder)} has no show.luau yet, check.py was left out")
    elif "--skip-show-check" not in flags:
        done = run([sys.executable, TOOLS / "check.py", folder])
        print("\n".join(l for l in done.stdout.splitlines() if l.startswith(("WARN", "FAIL", "ERROR", "note", rel(folder)))))
        if "Traceback" in done.stderr:
            print(done.stderr.strip())
        failed |= done.returncode != 0
    if failed:
        die("not installed", 1)
    if is_check:
        print("everything is fine; nothing formatted or copied (--check)")
        return
    for source, target in pairs:
        target.parent.mkdir(parents=True, exist_ok=True)
        text = source.read_text(encoding="utf-8")
        head, _, rest = text.partition("\n")
        target.write_text(head + "\n" + GENERATED.format(rel(source)) + rest, encoding="utf-8", newline="\n")
        print("installed", rel(target))


if __name__ == "__main__":
    main()
