"""Test pictures of the world kit, see shots.py."""
import numpy as np
from PIL import Image

from shots import DAY, HERE, flat, put, shoot
from common import save_image

SHOW = dict(eye=(0, 5, -16), target=(0, 3, 0), fov=42, size=(1280, 720))


def grid(pictures, columns, name):
    w, h = pictures[0].size
    out = Image.new("RGB", (w * columns, h * -(-len(pictures) // columns)))
    for i, p in enumerate(pictures):
        out.paste(p, (i % columns * w, i // columns * h))
    save_image(out, HERE / "captures" / f"{name}.png")


def floor(tint=None, glow=(1, 0.75, 0.3), gap=0, height=None):
    """The mosaic; height: function (middle of the plate) -> (y, yaw, pitch, roll)"""
    base = put("w_ground", tint=tint)
    if height:
        for item in base:
            y, *angles = height(np.array(item["cf"][:3]))
            from shots import turn
            item["cf"][1] += y
            item["cf"][3:] = turn(*angles).ravel().tolist()
    return base + put("w_under", (0, -1.4, 0), tint=glow) + put("w_far", (0, -0.12, 0), tint=tint)


def scene_ground():
    def wave(p):
        r = np.hypot(p[0], p[2])
        s = np.exp(-((r - 14) / 6) ** 2)
        rng = np.random.default_rng(int(r * 1000))
        return s * rng.uniform(1.2, 3.2), 0, s * p[2] / r * rng.uniform(4, 16), -s * p[0] / r * rng.uniform(4, 16)
    night = dict(ambient=(0.24, 0.22, 0.42), sun=0.8, back=(24, 18, 52))
    shots = [dict(SHOW, name="show", items=floor()), dict(SHOW, name="high", eye=(0, 95, -95), target=(0, 0, -4), items=floor()),
             dict(SHOW, name="top", eye=(0, 170, -0.1), target=(0, 0, 0), items=floor()),
             dict(SHOW, name="wave", items=floor((0.42, 0.38, 0.72), height=wave), **night),
             dict(SHOW, name="wavehigh", eye=(0, 34, -40), target=(0, 0, 0), items=floor((0.42, 0.38, 0.72), height=wave), **night),
             dict(SHOW, name="grass", items=floor((0.45, 0.8, 0.35)))]
    done = shoot(shots, "ground")
    grid([flat(done[s["name"]], s.get("back", DAY["back"])).resize((960, 540), Image.LANCZOS) for s in shots], 2, "ground")


def scene_glass():
    items = put("w_shards")
    lines = put("w_line", tint=(0.5, 0.85, 1))
    apart = put("w_shards")
    for item in apart:
        x, y, _ = item["cf"][:3]
        rng = np.random.default_rng(int(abs(x) * 9999))
        from shots import turn
        item["cf"][:3] = [x * 1.35, y * 1.35, -rng.uniform(0, 0.5)]
        item["cf"][3:] = turn(*rng.uniform(-30, 30, 3)).ravel().tolist()
    cam = dict(eye=(0, 0, -1.7), target=(0, 0, 0), fov=42, size=(960, 540), back=(40, 60, 110))
    for i in items:
        i["alpha"] = 1
    shots = [dict(cam, name="closed", items=items), dict(cam, name="lines", items=items + lines), dict(cam, name="line", items=lines),
             dict(cam, name="apart", items=apart)]
    done = shoot(shots, "glass")
    grid([flat(done[s["name"]], s["back"]) for s in shots], 2, "glass")


NIGHT = dict(ambient=(0.24, 0.22, 0.42), sun=0.9, back=(18, 14, 44))


def scene_glow():
    cam = dict(fov=30, size=(800, 450), target=(0, 0, 0), **NIGHT)
    shots = [dict(cam, name="hole1", eye=(0, 5, -36), items=put("w_hole", pitch=-4)),
             dict(cam, name="hole2", eye=(0, 24, -26), items=put("w_hole")),
             dict(cam, name="hole3", eye=(0, -9, -34), items=put("w_hole", roll=18)),
             dict(cam, name="galaxy1", eye=(0, 34, -8), items=put("w_galaxy")),
             dict(cam, name="galaxy2", eye=(0, 12, -34), items=put("w_galaxy", roll=-14)),
             dict(cam, name="galaxy3", eye=(0, -20, -26), items=put("w_galaxy", tint=(0.4, 1, 0.8), amount=0.8)),
             dict(cam, name="rift1", eye=(0, 0, -20), items=put("w_rift")),
             dict(cam, name="rift2", eye=(-8, 3, -15), items=put("w_rift")),
             dict(cam, name="rift3", eye=(0, 0, -20), items=put("w_rift", pose={"edgeT": (0, -60, 0), "edgeB": (0, 60, 0)}, tint=(1, 0.6, 0.3), amount=0.5))]
    done = shoot(shots, "glow")
    grid([flat(done[s["name"]], s["back"]) for s in shots], 3, "glow")


def scene_rift():
    """The tears with and without a colour for the inside, and how big they are beside a player"""
    cam = dict(fov=30, size=(800, 450), target=(0, 0, 0), **NIGHT)
    wide = {"edgeT": (0, -38, 0), "edgeB": (0, 38, 0)}
    apricot, sea = (1, 0.69, 0.42), (0.2, 0.85, 0.8)
    stage = dict(SHOW, size=(800, 450), eye=(0, 1.7, -17), target=(0, 6, 0), fov=60, **NIGHT)
    ground = floor((0.36, 0.32, 0.6), (0.6, 0.4, 1)) + put("w_dummy", (2.7, 0, -5), yaw=170)
    shots = [dict(cam, name="a", eye=(0, 0, -20), items=put("w_rift", pose=wide)),
             dict(cam, name="b", eye=(0, 0, -20), items=put("w_rift", pose=wide, parts={"inside": apricot, "rim": (1, 0.95, 0.8)})),
             dict(cam, name="c", eye=(-9, 3, -15), items=put("w_rift", pose=wide, parts={"inside": sea})),
             dict(cam, name="d", eye=(0, 0, -26), items=put("w_tear", pose=wide)),
             dict(cam, name="e", eye=(0, 0, -26), items=put("w_tear", pose=wide, parts={"inside": apricot, "rim": (1, 0.95, 0.8)})),
             dict(cam, name="f", eye=(-12, 3, -21), items=put("w_tear", pose=wide, parts={"inside": sea})),
             dict(stage, name="g", items=ground + put("w_rift", (0, 7, 9), scale=2, pose=wide, parts={"inside": apricot})),
             dict(stage, name="h", items=ground + put("w_tear", (0, 14, 22), scale=2.4, pose=wide, parts={"inside": sea})),
             dict(stage, name="i", items=ground + put("w_tear", (0, 9.5, 14), roll=90, scale=1.7, pose=wide, parts={"inside": apricot}))]
    done = shoot(shots, "rift")
    grid([flat(done[s["name"]], s["back"]) for s in shots], 3, "rift")


def scene_storm():
    """Lightning as a show uses it: bolt stretched in height, white middle, coloured rim, its light on the floor"""
    def bolt(at, height, wide=1.0, yaw=0, colour=(0.66, 0.6, 1.0), left=1.0):
        white = (1, 1, 1)
        out = put("w_lightning", at, yaw=yaw, scale=np.array([wide, height / 10, wide]),
                  parts={"core": white, "forks": white, "glow": colour, "haze": colour})
        for item in out:
            if "__glow__" in item["mesh"] or "__haze__" in item["mesh"]:
                item["alpha"] = 0.45 * left
        light = put("w_strike", (at[0], 0.08, at[2]), yaw=yaw * 2, scale=wide, parts={"pool": colour, "veins": white})
        for item in light:
            item["alpha"] = 0.5 if "__pool__" in item["mesh"] else 1
        return out + light
    ground = floor((0.36, 0.32, 0.6), (0.6, 0.5, 1)) + put("w_dummy", (2.7, 0, -5), yaw=170)
    stage = dict(SHOW, size=(960, 540), eye=(0, 1.7, -17), target=(0, 7, 0), fov=60, **NIGHT)
    gold = (1, 0.72, 0.25)
    shots = [dict(stage, name="a", items=ground + bolt((-6, 0, 12), 34, 1.8)),
             dict(stage, name="b", items=ground + bolt((-6, 0, 12), 34, 1.8) + bolt((10, 0, 24), 44, 2.2, 140) + bolt((-20, 0, 34), 50, 2.4, 60)),
             dict(stage, name="c", items=ground + bolt((0, 0, 6), 30, 2.4, 0, gold)),
             dict(stage, name="d", eye=(0, 16, -20), target=(0, 0, 6), items=ground + bolt((-2, 0, 8), 34, 1.8))]
    done = shoot(shots, "storm")
    grid([flat(done[s["name"]], s["back"]) for s in shots], 2, "storm")


def scene_eye():
    cam = dict(fov=30, size=(640, 480), target=(0, 0, 0), **NIGHT)
    dim = dict(cam, ambient=(0.5, 0.5, 0.62), sun=1.6)
    shots = [dict(dim, name="a", eye=(0, 0, -27), items=put("w_eye")),
             dict(dim, name="b", eye=(-14, 6, -23), items=put("w_eye")),
             dict(dim, name="c", eye=(-27, 2, -3), items=put("w_eye")),
             dict(dim, name="look", eye=(0, 0, -27), items=put("w_eye", pose={"ball": (22, -12, 0)}, part_scale={"pupil": (0.35, 1.25, 1)})),
             dict(dim, name="half", eye=(0, 0, -27), items=put("w_eye", pose={"lidT": (0, -30, 0), "lidB": (0, 22, 0)})),
             dict(dim, name="shut", eye=(0, 0, -27), items=put("w_eye", pose={"lidT": (0, -48, 0), "lidB": (0, 38, 0)})),
             dict(cam, name="red", eye=(0, 0, -27), items=put("w_eye", parts={"iris": (1, 0.35, 0.1), "lidT": (0.35, 0.1, 0.14), "lidB": (0.35, 0.1, 0.14)}))]
    done = shoot(shots, "eye")
    grid([flat(done[s["name"]], (70, 66, 100)) for s in shots], 4, "eye")


FIST = {"thumbA": (28, -28, 0), "thumbB": (0, -45, 0), **{f + "A": (0, -72, 0) for f in ("index", "middle", "ring", "little")},
        **{f + "B": (0, -85, 0) for f in ("index", "middle", "ring", "little")}}


def scene_limbs():
    cam = dict(fov=30, size=(480, 640), **dict(DAY, ambient=(0.5, 0.52, 0.64), sun=1.9))
    hand = dict(cam, target=(0.3, 6.3, 0))
    claw = {k: tuple(v * 0.42 for v in a) for k, a in FIST.items()}
    arm = dict(cam, target=(0, 8, 0))
    bent = {f"seg{i}": (0, 0, 9 * (1 if i < 5 else -2.6)) for i in range(2, 9)}
    curl = {f"seg{i}": (0, -4 - i * 3.4, 0) for i in range(2, 9)}
    shots = [dict(hand, name="h1", eye=(0, 7, -29), items=put("w_hand")), dict(hand, name="h2", eye=(-17, 9, -22), items=put("w_hand")),
             dict(hand, name="h3", eye=(8, 11, 27), items=put("w_hand")), dict(hand, name="h4", eye=(-8, 8, -27), items=put("w_hand", pose=claw)),
             dict(hand, name="h5", eye=(-14, 8, -24), items=put("w_hand", pose=FIST)),
             dict(arm, name="t1", eye=(0, 9, -36), items=put("w_tentacle")), dict(arm, name="t2", eye=(-22, 9, -28), items=put("w_tentacle", pose=bent)),
             dict(arm, name="t3", eye=(-30, 9, -18), items=put("w_tentacle", pose=curl)), dict(arm, name="t4", eye=(14, 14, 32), items=put("w_tentacle", pose=bent)),
             dict(arm, name="t5", eye=(0, 9, -36), items=put("w_tentacle", pose=bent, tint=(0.2, 0.55, 0.6), amount=0.85))]
    done = shoot(shots, "limbs")
    grid([flat(done[s["name"]], (120, 140, 175)) for s in shots], 5, "limbs")


def scene_trailer():
    """A whole world as the shows build it, once by day and once at night"""
    def around(names, count, near, far, seed, tints, parts=None, scale=(0.9, 1.5)):
        rng, out = np.random.default_rng(seed), []
        for i in range(count):
            a = np.radians(-62 + 124 * (i + rng.uniform(0.2, 0.8)) / count)
            r = rng.uniform(near, far)
            name = names[int(rng.integers(len(names)))]
            out += put(name, (r * np.sin(a), 0, r * np.cos(a)), yaw=rng.uniform(-30, 30) - np.degrees(a) * 0.5, scale=rng.uniform(*scale),
                       tint=tints and tints[i % len(tints)], amount=0.85, parts=parts)
        return out
    day = floor((0.42, 0.72, 0.36), (1, 0.95, 0.5)) + around(["w_tree_round", "w_tree_pine", "w_rocks", "w_tree_round"], 9, 17, 27, 3, None) \
        + around(["w_grass"], 26, 9, 22, 5, None, scale=(0.7, 1.2)) + around(["w_cloudbank"], 5, 38, 48, 8, None, scale=(1.4, 1.9)) + put("w_dummy", (3.4, 0, -4), yaw=150)
    dark = floor((0.30, 0.25, 0.52), (0.3, 1, 0.95)) + around(["w_crystals", "w_spire", "w_crystals", "w_arch"], 9, 17, 28, 4, [(0.35, 0.9, 1), (0.75, 0.35, 1), (0.3, 0.45, 1)]) \
        + put("w_moon", (-13, 24, 52), scale=1.3) + put("w_planet", (24, 21, 55), scale=1.1) + put("w_dummy", (3.4, 0, -4), yaw=150)
    sea = floor((0.93, 0.80, 0.55), (0.4, 0.9, 1)) + around(["w_palm", "w_rocks", "w_palm"], 7, 14, 20, 6, None) + around(["w_wave"], 5, 28, 34, 9, None, scale=(1.2, 1.7)) \
        + put("w_dummy", (3.4, 0, -4), yaw=150)
    lava = floor((0.34, 0.24, 0.26), (1, 0.45, 0.1)) + put("w_volcano", (-2, 0, 36), scale=1.9) + around(["w_spire", "w_rocks", "w_tree_bare"], 9, 15, 25, 7, [(0.42, 0.25, 0.28), (0.3, 0.2, 0.26)]) \
        + put("w_dummy", (3.4, 0, -4), yaw=150)
    shots = [dict(SHOW, name="day", items=day), dict(SHOW, name="dark", items=dark, **dict(NIGHT, back=(30, 20, 70))),
             dict(SHOW, name="sea", items=sea), dict(SHOW, name="lava", items=lava, ambient=(0.46, 0.34, 0.42), sun=1.5, back=(70, 26, 40))]
    done = shoot(shots, "trailer")
    grid([flat(done[s["name"]], s.get("back", DAY["back"])) for s in shots], 2, "trailer")
