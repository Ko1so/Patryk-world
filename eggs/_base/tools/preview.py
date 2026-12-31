"""Contact sheet of a hatch show, without Studio. Runs the real hatch modules in Lune and renders in Blender.

  python preview.py <Egg>/show --tier Common|Rare|Legendary|Secret [options]

  --pet "Name"  --count N  --huge     what hatches (default: a pet of that tier, one). Any built pet of any folder works,
                                      also a secret or an exclusive one; a part of the name is enough
  --finished                          with the finished egg and pets of the egg folder, when there are any. Without it: the egg
                                      and the pets that the game builds out of parts today
  --frames 20                         pictures spread over the show (default 20)
  --times=0,0.5,1.2                   exactly these seconds; the way in is before 0, the way out from 1000 on:
                                      --times=-0.25,-0.1,0,1000.05,1000.3
  --strip 2.4 [--step 0.06]           8 pictures around one moment, to judge one beat
  --aspect 16:9 | 9:19 | 19:9         screen shape (computer, phone upright, phone lying)
  --reduced  --quality 1..3           reduced motion setting, graphics quality (default 3)
  --skip-at 1.5                       the player skips at this time
  --width 960                         bigger pictures (default 400, upright 200)
  --fine                              smoother edges and shadows, takes twice as long
  --events                            prints every sound, burst, flash and caption with its time
  --out name                          file name in captures/ (default made from the options)
"""
import argparse
import sys
import time

import blender
import models
import show_run
from common import die, egg_folder, finished_of, is_show, load_spec, owner_of, play_folder, rel, save_image
from pack import has_egg


def main():
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help"):
        print(__doc__)
        return
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("folder")
    parser.add_argument("--tier", default="Common")
    parser.add_argument("--pet")
    parser.add_argument("--count", type=int, default=1)
    parser.add_argument("--huge", action="store_true")
    parser.add_argument("--finished", action="store_true")
    parser.add_argument("--frames", type=int, default=20)
    parser.add_argument("--times")
    parser.add_argument("--strip", type=float)
    parser.add_argument("--step", type=float, default=0.06)
    parser.add_argument("--aspect", default="16:9")
    parser.add_argument("--reduced", action="store_true")
    parser.add_argument("--quality", type=int, default=3, choices=(1, 2, 3))
    parser.add_argument("--skip-at", type=float)
    parser.add_argument("--width", type=int)
    parser.add_argument("--fine", action="store_true")
    parser.add_argument("--seed", type=int, default=7)
    parser.add_argument("--events", action="store_true")
    parser.add_argument("--out")
    a = parser.parse_args()
    begin = time.time()
    folder = egg_folder(a.folder)
    folder, is_own = play_folder(folder)
    spec = load_spec(folder)
    a.finished |= is_own
    if a.finished and not finished_of(folder, spec):
        die(f"{rel(folder)}: there are no finished models beside it, leave --finished out" if is_show(spec) else "--finished is for a show folder")
    if not is_show(spec) and not has_egg(folder, spec):
        die(f"{rel(folder)} has no egg. Show its pets in another one: preview.py sample --tier Secret --pet \"Name\"")
    tier = next((t for t in show_run.TIERS if t.lower() == a.tier.lower()), None) or die(f"--tier must be one of {', '.join(show_run.TIERS)}")
    try:
        across, down = (float(v) for v in a.aspect.split(":"))
        times = [float(v) for v in a.times.split(",")] if a.times else None
    except ValueError:
        die("--aspect looks like 16:9, --times=0,0.5,1.2")
    if a.strip is not None:
        times = [a.strip + (i - 2) * a.step for i in range(8)]
    if tier not in show_run.tiers_in(folder):
        die(f"the vault opens only for a Normal pet (--tier Rare) or a Huge one (--tier Legendary)")
    aspect = across / down
    width = a.width or (400 if aspect > 1 else 200)
    width, height = width // 2 * 2, round(width / aspect / 2) * 2
    models_of = finished_of(folder, spec) if a.finished else folder
    hero, home = show_run.find_pet(models_of, a.pet) if a.pet else (None, models_of)
    visitors = [home] if home != models_of else []
    pets = show_run.pick_pets(models_of, tier, hero, max(1, min(a.count, 12)))
    asked = a.huge
    if is_show(spec):
        a.huge |= show_run.is_huge(pets[0])
    if visitors:
        a.huge |= show_run.visit(hero, home)[1]   # as the server gives them out
        usual = {"Secrets": "in the game it always gets the Secret show" if tier != "Secret" else "",
                 "Exclusives": "in the game it gets the show of the exclusive pets"}.get(load_spec(home)["rarity"], "in the game it never comes out of this egg")
        print(f"{hero} is from {rel(home)}" + (f"; {usual}" if usual else ""))
    meshes = models.all_packs(folder, show_run.companions(folder, visitors, a.finished))
    screen = show_run.screen(aspect, pets)
    answer = show_run.lune({**show_run.base_job(folder, visitors, a.finished), "mode": "record", "needsShow": True, "tier": tier, "petNames": pets, "huge": a.huge,
                            "screen": screen, "reduced": a.reduced, "quality": a.quality, "seed": a.seed, "aspect": aspect, "skipAt": a.skip_at,
                            **({"times": times} if times else {"frames": max(a.frames, 1)})})
    if answer.get("Error"):
        die(answer["Error"], 1)
    t = answer["Timing"]
    print(f"{answer['Title']} {tier}: {answer['PetLabel']} arrives by {answer['Arrival']}{', has a Stage' if answer['HasStage'] else ''}; "
          f"pop {t['Pop']}, card {t['Card']}, settle {t['Settle']} s; Lune {answer['Seconds']:.1f} s, slowest frame {answer['Slowest'] * 1000:.0f} ms")
    for note in answer["Notes"] or []:
        print("WARN " + note)
    for name in answer["Missing"] or []:
        print(f'PROBLEM no model "{name}" in the packs, shown as a stand-in')
    for name in answer["MissingSounds"] or []:
        print("PROBLEM " + show_run.no_sound(name))
    for text in answer["WrongParts"] or []:
        print("PROBLEM " + text)
    counts = {}
    for event in answer["Events"]:
        counts[event["Kind"]] = counts.get(event["Kind"], 0) + 1
        if a.events:
            print(f"  {event['Time']:6.2f}  {event['Kind']:8} {event['Text']}")
    print("events: " + ", ".join(f"{n} {k}" for k, n in counts.items()))
    answer["Screen"] = screen
    images = show_run.render(answer, meshes, width, height, 24 if a.fine else 8, owner_of(folder), f"preview {tier}", answer.get("Ambient"), answer.get("SunPower"),
                             answer.get("ClockTime"))
    for image, frame in zip(images, answer["Frames"]):
        show_run.draw_screen(image, frame, answer)
    labels = [(f"{f['Time']:.2f} s", f["Beat"]) for f in answer["Frames"]]
    columns = min(len(images), 2 if width > 700 else (4 if aspect > 1 else 8))
    extra = "".join([" finished" if a.finished else "", f" x{a.count}" if a.count > 1 else "", " huge" if asked else "", " reduced" if a.reduced else "",
                     f" quality {a.quality}" if a.quality < 3 else "", f" skip at {a.skip_at}" if a.skip_at is not None else "",
                     f" around {a.strip} s" if a.strip is not None else "", f" {a.aspect}" if a.aspect != "16:9" else ""])
    title = f"{answer['Title']}  {tier}{extra}  {answer['PetLabel']}   pop {t['Pop']}  card {t['Card']}  settle {t['Settle']}"
    name = (a.out or "").removesuffix(".png") or "show_" + (tier + extra).lower().replace(" ", "_").replace(":", "x").replace(".", "_")
    save_image(show_run.sheet(images, labels, columns, title), folder / "captures" / f"{name}.png")
    print(f"{time.time() - begin:.1f} s in total, {blender.run.seconds:.1f} s of it Blender" + blender.waited())


if __name__ == "__main__":
    main()
