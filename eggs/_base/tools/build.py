"""Builds the models of one egg. Only what changed since the last run.

  python build.py <egg folder> [names...] [--force] [--no-pack]

egg.sculta            -> build/egg.glb + build/egg_shards.glb (cracked version with a glowing core)
egg_shards.sculta     -> optional: cracks modelled by hand instead of the automatic ones, see README.md
                         "shards": false in pack.json: this egg opens and never breaks, no cracks at all
pet_*.sculta          -> build/pet_*.glb, dense export (HI = 1) made light in Blender
prop_*, giant_*, w_*, fx_* -> build/<name>.glb
then pack.py. Names: egg, pet_comet_fennec or just a part of it (fennec).

Lines the .sculta files may contain (all optional except the joints of pets):
  #@joint <part> <x> <y> <z> [parent]     where a part turns, studs, Sculta axes (front = +Y, up = +Z)
  #@tris <n>                              triangle budget of this model
  #@shade <slot> <#bottom> <#top>         vertical colour gradient on a slot
  #@fade <slot> <#front> ... <#back>      gradient from the front to the back, 2 to 6 colours: flames, tails, tongues
  #@inner <#colour>                       egg only: colour of the inside of the shell
  #@shards <n> / #@seed <n>               egg only: number of pieces (8 to 14), another way to break
  #@soft off                              no painted shadow
  #@coat <slot>                           pet only: the slot that gold and diamond versions recolour (else the biggest one)
  #@include <file.sculta>                 puts that file here, so egg_shards.sculta can use the shapes of the egg
"""
import hashlib
import json
import os
import re
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

import blender
import glb_dev
import models
import pack
from common import TOOLS, die, egg_folder, hex_rgb, load_spec, model_files, owner_of, rel, run

# Raise when a change in the tools must rebuild the models of that kind
VERSION = {"egg": "9", "pet": "8", "prop": "7", "set": "7", "giant": "7", "base": "7", "fx": "6"}
BUDGET = {"pet": 4550, "egg": 3400, "prop": 3000, "set": 1450, "giant": 8800, "base": 5800, "fx": 1200}
WORKERS = 4
# Models per visit to Blender: after that it is the turn of whoever waits
BATCH = 3
SHARDS = "egg_shards"


def kind_of(name, spec):
    return "fx" if name.startswith("fx_") else pack.category_of(spec, name)


def directives(path, text):
    out = {"shade": {}, "fade": {}}
    for number, line in enumerate(text.splitlines(), 1):
        m = re.match(r"\s*#@(\w+)\s*(.*)", line)
        if not m:
            continue
        word, rest = m[1], m[2].split("  ")[0].split()
        try:
            if word == "joint":
                if len(rest) not in (4, 5):
                    raise ValueError("needs: part x y z [parent]")
                [float(v) for v in rest[1:4]]
            elif word in ("tris", "shards", "seed"):
                out[word] = int(rest[0])
            elif word == "shade":
                if len(rest) != 3:
                    raise ValueError("needs: slot #bottom #top")
                slot, bottom, top = rest
                out["shade"][slot] = [hex_rgb(bottom), hex_rgb(top)]
            elif word == "fade":
                if not 3 <= len(rest) <= 7:
                    raise ValueError("needs: slot and 2 to 6 colours, front first")
                out["fade"][rest[0]] = [hex_rgb(c) for c in rest[1:]]
            elif word == "inner":
                out["inner"] = hex_rgb(rest[0])
            elif word == "soft":
                out["soft"] = rest[0] != "off"
            elif word == "coat":
                if len(rest) != 1:
                    raise ValueError("needs: slot")
            elif word != "include":
                raise ValueError("unknown; known are joint, tris, shade, fade, inner, shards, seed, soft, coat, include")
        except (ValueError, IndexError) as err:
            die(f"{rel(path)}:{number}: #@{word}: {err}")
    return out


def read_source(path, seen=()):
    """The text with its #@include files in place -> (text, [(file, line number) per line])"""
    lines, origin = [], []
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        m = re.match(r"\s*#@include\s+(\S+)", line)
        if m:
            other = path.parent / m[1]
            if other in (path, *seen) or not other.is_file():
                die(f"{rel(path)}:{number}: cannot include {m[1]}")
            text, places = read_source(other, (path, *seen))
            lines += text.splitlines()
            origin += places
        else:
            lines.append(line)
            origin.append((path.name, number))
    return "\n".join(lines) + "\n", origin


def named_parts(text):
    """Parts a source exports: names at the start of a line, without a leading _"""
    return sorted(set(re.findall(r"(?m)^([A-Za-z]\w*)\s*=", text)))


def fingerprint(kind, path, *texts):
    digest = hashlib.sha1((VERSION[kind] + "".join(texts)).encode())
    for name in re.findall(r"""load\w*\(\s*["']([^"']+)""", "".join(texts)):
        other = path.parent / name
        if other.exists():
            digest.update(other.read_bytes())
    return digest.hexdigest()


def sculpt(folder, name, source, out):
    """Runs Sculta -> (seconds, error text or None)"""
    begin, (text, origin) = time.time(), source
    if name.startswith("pet_"):
        text = re.sub(r"(?m)^HI\s*=\s*0\b", "HI = 1", text)
    out.unlink(missing_ok=True)
    done = run(["sculta", "eval", "--strict", "--scene", "--fs-root", str(folder), "--out", str(out), "-"], cwd=folder, input=text)
    said = (done.stdout + done.stderr).strip()
    problems = []
    for line in said.splitlines():
        if line.startswith("ERR"):
            m = re.search(r"line (\d+): (.*)", line)
            number = int(m[1]) if m else 0
            if 0 < number <= len(origin):
                file, place = origin[number - 1]
                problems.append(f"{file}:{place}: {m[2].split('; accepted:')[0]}\n      {text.splitlines()[number - 1].strip()[:150]}")
            else:
                problems.append(f"{name}.sculta: {line[4:].strip()}")
        elif re.match(r"\s*- ", line) and (re.search(r"WT=(?!ok)", line) or re.search(r"NM=[1-9]|\bB=[1-9]", line)):
            problems.append(f"{name}.sculta: part not watertight: {line.strip()[2:170]}")
    if not problems and (done.returncode != 0 or not out.exists()):
        problems.append(f"{name}.sculta: Sculta failed ({done.returncode}): {said[-400:]}")
    return time.time() - begin, "\n".join(problems) or None


def open_edges(mesh):
    """Edges that do not have exactly two triangles, after joining equal points."""
    _, index = np.unique(np.round(mesh["pos"] * 50000).astype("i8"), axis=0, return_inverse=True)
    tri = index.reshape(-1)[mesh["tri"]]
    tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
    edges = np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), axis=1)
    return int((np.unique(edges, axis=0, return_counts=True)[1] % 2 != 0).sum())


def measure(path, category):
    parts = pack.load(path, category)
    pos = np.concatenate([p[3] for p in parts])
    return dict(tris=sum(len(p[6]) for p in parts), meshes=len(parts), size=(pos.max(0) - pos.min(0)).tolist(),
                open=sum(open_edges(m) for m in glb_dev.meshes(path).values()))


def read_cache(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {}


def keep(path, name, mark):
    """Another build in the same folder may have written in the meantime: read again, change one line"""
    pack.save(path, json.dumps({**read_cache(path), name: mark}, indent=1).encode())


def find_sources(folder):
    """-> {model name: source file}; egg_shards.sculta belongs to the egg"""
    return {p.stem: p for p in sorted(folder.glob("*.sculta")) if p.stem != SHARDS and re.match(r"(egg$|pet_|prop_|giant_|w_|fx_)", p.stem)}


def plan(folder, name, source, hidden, spec):
    """-> (job for Blender, {file stem: (text, origin)} for Sculta, fingerprint)"""
    kind, build = kind_of(name, spec), folder / "build"
    text = source.read_text(encoding="utf-8")
    orders, texts = directives(source, text), {name: read_source(source)}
    limit = pack.LIMITS["prop" if kind == "fx" else kind]
    budget = orders.get("tris", BUDGET[kind])
    if budget > limit:
        print(f"note: {name}: #@tris {budget} is over the limit, using {limit}")
    job = dict(kind=kind, name=name, src=str(hidden(name)), out=str(hidden(name + ".done")), budget=min(budget, limit), shade=orders["shade"], fade=orders["fade"],
               inner=orders.get("inner"), soft=orders.get("soft", True), files={str(hidden(name + ".done")): str(build / f"{name}.glb")})
    if kind == "egg" and not pack.has_shards(spec):
        if (folder / f"{SHARDS}.sculta").exists():
            print(f'note: pack.json says "shards": false, {SHARDS}.sculta is not used')
    elif kind == "egg":
        done = str(hidden(SHARDS + ".done"))
        job.update(shards=min(max(orders.get("shards", 12), 6), 16), seed=orders.get("seed", 7), shards_out=done, shards_name=SHARDS)
        job["files"][done] = str(build / f"{SHARDS}.glb")
        own = folder / f"{SHARDS}.sculta"
        if own.exists():
            given = own.read_text(encoding="utf-8")
            texts[SHARDS] = read_source(own)
            job.update(shards_src=str(hidden(SHARDS)), shards_shade=directives(own, given)["shade"],
                       # An included egg brings its own parts along
                       shards_ignore=[n for n in named_parts(texts[SHARDS][0]) if n not in named_parts(given)])
    return job, texts, fingerprint(kind, source, *(t for t, _ in texts.values()))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = {a for a in sys.argv[1:] if a.startswith("--")}
    if not args or flags - {"--force", "--no-pack"}:
        print(__doc__)
        sys.exit(2)
    folder, names = egg_folder(args[0]), ["egg" if n.removesuffix(".sculta") == SHARDS else n.removesuffix(".sculta") for n in args[1:]]
    spec = load_spec(folder)
    build = folder / "build"
    (build / ".hi").mkdir(parents=True, exist_ok=True)
    sources = find_sources(folder)
    if not sources:
        die(f"{rel(folder)} has no egg.sculta, pet_*.sculta or prop_*.sculta")
    if not pack.has_shards(spec):
        (build / f"{SHARDS}.glb").unlink(missing_ok=True)
    for _, file, category in model_files(folder, spec):
        source = "egg" if category == "shards" else file
        if source not in sources and not (build / f"{file}.glb").exists():
            print(f"note: pack.json wants {file}, but there is no {source}.sculta")
    if names:
        wanted = [n for n in sources if any(q == n or (q in n and q not in sources) for q in names)]
        if not wanted:
            die(f"no model matches {' '.join(names)}; there are: {', '.join(sources)}")
    else:
        wanted = list(sources)

    def hidden(name):  # own files, so that two builds of the same egg do not disturb each other
        return build / ".hi" / f"{name}.{os.getpid()}.glb"
    cache_file = build / ".cache.json"
    cache, begin = read_cache(cache_file), time.time()
    jobs, texts, marks = {}, {}, {}
    for name in wanted:
        job, source, mark = plan(folder, name, sources[name], hidden, spec)
        if "--force" not in flags and cache.get(name) == mark and all(Path(o).exists() for o in job["files"].values()):
            continue
        jobs[name], texts[name], marks[name] = job, source, mark

    failed, opened = set(), {}
    try:
        if jobs:
            with ThreadPoolExecutor(WORKERS) as pool:
                tasks = {(n, stem): pool.submit(sculpt, folder, stem, text, hidden(stem)) for n in jobs for stem, text in texts[n].items()}
                for (name, stem), task in tasks.items():
                    seconds, error = task.result()
                    if error:
                        print("ERROR " + error)
                        failed.add(name)
                    else:
                        print(f"sculta {stem} {seconds:.1f} s")
            ready = [jobs[n] for n in jobs if n not in failed]
            for i in range(0, len(ready), BATCH):
                part = ready[i:i + BATCH]
                for line in blender.run("bl_build.py", {"models": part}, owner_of(folder), "build " + ", ".join(j["name"] for j in part)):
                    word, rest = line.split(" ", 1)
                    if word == "FAIL":
                        failed.add(rest.split(" ")[0])
                        print("ERROR " + rest)
                    elif word == "OPEN":
                        model, piece, count = rest.rsplit(" ", 2)
                        opened.setdefault(model, []).append(f"{piece} {count}")
                    elif word == "NOTE":
                        print("note: " + rest)
                    elif word == "DONE":
                        name, seconds = rest.split(" ")
                        for source, target in jobs[name]["files"].items():
                            pack.save(Path(target), Path(source).read_bytes())
                        keep(cache_file, name, marks[name])
                        print(f"blender {name} {seconds} s")
    finally:
        for path in (build / ".hi").glob(f"*.{os.getpid()}.glb"):
            path.unlink(missing_ok=True)
    if any((build / f"{name}.glb").exists() for name in wanted):
        print(f"{'model':30}{'tris':>7}{'meshes':>8}{'open':>6}   size (studs, w x h x d)")
    advice = []
    for name in wanted:
        for file, category in ((name, pack.category_of(spec, name)), (f"{name}_shards", "shards")):
            path = build / f"{file}.glb"
            if not path.exists() or (category == "shards" and name != "egg"):
                continue
            m = measure(path, category)
            state = "FAILED, this is the old one" if name in failed else ("built" if name in jobs else "unchanged")
            print(f"{file:30}{m['tris']:7}{m['meshes']:8}{m['open']:6}   " + " x ".join(f"{v:.2f}" for v in m["size"]) + f"   {state}")
            if m["open"] and opened.get(file):
                print(f"{'':30}  open edges in: " + ", ".join(opened[file][:6]))
            model = models.load_file(folder, spec["rarity"], file, category)
            advice += models.advice(model)
            if "--no-pack" in flags:  # pack.py tells them otherwise
                for text in model["problems"]:
                    print("PROBLEM " + text)
    for text in advice:
        print("WARN " + text)
    print(f"{len(jobs) - len(failed)} built, {len(wanted) - len(jobs)} unchanged, {len(failed)} failed, {time.time() - begin:.1f} s"
          + blender.waited())
    if failed:
        sys.exit(1)
    if "--no-pack" not in flags:
        done = run([sys.executable, TOOLS / "pack.py", folder])
        print("\n".join(line for line in (done.stdout + done.stderr).splitlines() if line.startswith(("PROBLEM", "wrote", "Trace"))
                        or done.returncode not in (0, 1)))
        sys.exit(done.returncode)


if __name__ == "__main__":
    main()
