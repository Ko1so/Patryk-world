"""Judges how one pet moves: pictures of its Reveal and of one Idle loop, and 60 seconds of numbers.

  python motion.py <egg folder> "Pet Name"     captures/motion_<pet>.png
  python motion.py <egg folder> --all          every pet of the egg
  --no-picture                                 only the numbers (2 seconds instead of 12)

Reports NaN, parts that leave their joint, feet more than 0.05 studs under the ground, jumps, writes to CF or Scale.
Exit code 1 when something is wrong.
"""
import sys
import time

import numpy as np

import blender
import models
import show_run
from common import die, egg_folder, load_spec, owner_of, save_image

SINK = 0.05


def check(answer, model, name):
    """-> (problems, notes)"""
    problems, notes = [], []
    if answer["Bad"]:
        problems.append(f"not a number in the pose, first at {answer['Bad'][0]} ({len(answer['Bad'])} moments)")
    for field in answer["Wrote"]:
        problems.append(f"the motion writes pet.{field}; use only Pose, PartScale, PartTint, Add and AddScale (CF and Scale belong to the show)")
    for part in answer["Unknown"]:
        problems.append(f'there is no part "{part}"; parts are: {", ".join(sorted(model["parts"]))}')
    if answer["Jumps"]:
        problems.append("the pose jumps at " + ", ".join(answer["Jumps"][:4]) + (" (between Reveal and Idle)" if answer["Jumps"][0] == "Idle 0.00 s" else ""))
    boxes = {}
    for m in model["meshes"]:
        low, high = m["offset"] - m["size"] / 2, m["offset"] + m["size"] / 2
        a, b = boxes.get(m["part"], (low, high))
        boxes[m["part"]] = (np.minimum(a, low), np.maximum(b, high))
    for part, info in (answer["Moved"] or {}).items():
        if part not in boxes:
            continue
        low, high = boxes[part]
        parent = model["parts"][part][1]
        limit = max(0.12, 0.25 * float((high - low).min()))
        if parent and parent in boxes:
            gap = np.maximum(np.maximum(boxes[parent][0] - high, low - boxes[parent][1]), 0).max()
            if gap > 0.03:
                continue  # hovers beside the body on purpose
        elif parent is None and part in ("torso", "body"):
            continue
        if info["Away"] > limit:
            problems.append(f"{part} leaves its joint by {info['Away']:.2f} studs at {info['Kind']} {info['At']:.2f} s (limit {limit:.2f}): turn it instead of moving it")
    rows = np.array(answer["Samples"]).reshape(len(answer["Samples"]), len(model["meshes"]), 15)
    lowest, which = np.full(len(rows), 1e9), np.zeros(len(rows), int)
    for i, m in enumerate(model["meshes"]):
        unit = m["pos"] / np.maximum(m["size"], 1e-6)
        r = rows[:, i]
        y = (r[:, 6:9] * r[:, 12:15]) @ unit.T + r[:, 1:2]
        low = y.min(1)
        which[low < lowest] = i
        lowest = np.minimum(lowest, low)
    deep = int(lowest.argmin())
    if lowest[deep] < -SINK:
        part = model["meshes"][which[deep]]["part"]
        problems.append(f"{part} is {-lowest[deep]:.2f} studs under the ground at {answer['Kinds'][deep]} {answer['Times'][deep]:.2f} s (limit {SINK})")
    notes.append(f"idle loop {answer['Loop']:.2f} s" if answer["Loop"] else "idle does not repeat within 12 s")
    idle = np.array([k == "Idle" for k in answer["Kinds"]])
    notes.append(f"lowest point {lowest.min():.2f}, highest foot lift {lowest[idle].max():.2f}")
    middle = rows[idle][:, :, :3]
    travel = np.linalg.norm(middle.max(0) - middle.min(0), axis=1)
    still = sorted({m["part"] for i, m in enumerate(model["meshes"])} - {m["part"] for i, m in enumerate(model["meshes"])
                   if travel[i] > 0.01 or np.ptp(rows[idle][:, i, 3:], axis=0).max() > 0.02})
    if still:
        notes.append("never moves in Idle: " + ", ".join(still))
    if not answer["HasReveal"]:
        notes.append("no Reveal of its own")
    elif answer["RevealSeconds"] != 1.5:
        notes.append(f"Reveal {answer['RevealSeconds']:g} s")
    if answer["HasStage"]:
        notes.append(f'has a Stage: see it with preview.py --pet "{name}"')
    return problems, notes


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = {a for a in sys.argv[1:] if a.startswith("--")}
    if not args or flags - {"--all", "--no-picture"} or (len(args) < 2 and "--all" not in flags):
        print(__doc__)
        sys.exit(2)
    folder = egg_folder(args[0])
    names = show_run.built_pets(folder)
    if "--all" not in flags:
        name, folder = show_run.find_pet(folder, args[1])
        names = [name] if name in show_run.built_pets(folder) else []
    if not names:
        die("not built yet, run build.py")
    spec, failed = load_spec(folder), False
    meshes = models.all_packs(folder)
    for name in names:
        begin = time.time()
        model = models.load_file(folder, spec["rarity"], spec["pets"][name], "pet")
        answer = show_run.lune({**show_run.base_job(folder), "mode": "motion", "pet": name})
        if answer.get("Error"):
            print(f"FAIL {name}: {answer['Error']}")
            failed = True
            continue
        problems, notes = check(answer, model, name)
        for text in problems:
            print(f"FAIL {name}: {text}")
        failed |= bool(problems)
        print(f"{'ok  ' if not problems else 'bad '} {name}: " + "; ".join(notes))
        if "--no-picture" not in flags:
            images = show_run.render(answer, meshes, 360, 300, 12, owner_of(folder), f"motion {name}")
            labels = [(f"{f['Time']:.2f} s", f["Beat"]) for f in answer["Frames"]]
            title = f"{name}: Reveal ({answer['RevealSeconds']:g} s), then one Idle loop" + (f" of {answer['Loop']:.2f} s" if answer["Loop"] else " (first 4 s)")
            file = spec["pets"][name].removeprefix("pet_")
            save_image(show_run.sheet(images, labels, 5, title), folder / "captures" / f"motion_{file}.png")
        print(f"{time.time() - begin:.1f} s" + blender.waited())
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
