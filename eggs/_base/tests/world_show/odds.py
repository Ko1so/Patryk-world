"""The climbing odds with many real numbers, and without a chance from the server: python odds.py (after run.py check)"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parents[1] / "tools"))
import show_run

STEP, bad = 1 / 30, 0
base = show_run.base_job(HERE, [])
for tier, odds in (("Common", 4), ("Rare", 3.3), ("Rare", 10), ("Rare", 99.5), ("Legendary", 101), ("Legendary", 1000), ("Legendary", 20833.333),
                   ("Secret", 1e6), ("Secret", 35749676036), ("Rare", 0), ("Secret", 0)):
    pets = show_run.pick_pets(HERE, tier)
    times = [i * STEP for i in range(int(14 / STEP))]
    answer = show_run.lune({**base, "mode": "record", "tier": tier, "petNames": pets, "odds": odds, "screen": show_run.screen(16 / 9, pets),
                            "reduced": False, "quality": 3, "seed": 3, "times": times})
    if answer.get("Error"):
        sys.exit(answer["Error"])
    shown = [f["Counter"]["Text"] for f in answer["Frames"] if f.get("Counter")]
    words = list(dict.fromkeys(f["Counter"]["Word"] for f in answer["Frames"] if f.get("Counter")))
    outlined = any(event["Kind"] == "outline" for event in answer["Events"])
    numbers = [float(t[5:].replace(",", "")) for t in shown if "BILLION" not in t]
    is_right = (not shown) if odds == 0 or tier == "Common" else bool(shown) and numbers == sorted(numbers)
    is_right &= outlined == (tier != "Common")
    bad += not is_right
    print(f"{'ok  ' if is_right else 'FAIL'} {tier:10} 1 in {odds:<14} last: {shown[-1] if shown else 'no counter':22} black shape: {outlined}  words: {', '.join(w for w in words if w)}")
sys.exit(1 if bad else 0)
