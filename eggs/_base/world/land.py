"""Set pieces whose shape is a formula: fir, volcano, wave, moon, planet, and the windows of the tower."""
import math

import numpy as np

import kit
from kit import fbm, light_up, mix, rgb, smooth, solid
from giants import grid


closed = kit.seal


def clean(mesh):
    a, b, c = (mesh["pos"][mesh["tri"][:, i]] for i in range(3))
    mesh["tri"] = mesh["tri"][np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-7]
    return mesh


# ---- fir: skirts of boughs whose tips hang down --------------------------------------------------------------------

def pine():
    items, points = [], 9
    for z, r, h, turn, tilt in ((1.9, 3.05, 3.9, 0.0, 0.03), (3.9, 2.55, 3.6, 0.5, -0.03), (5.9, 2.0, 3.2, 0.2, 0.04), (7.8, 1.42, 3.4, 0.7, 0.0)):
        n = points * 2
        rng = np.random.default_rng(int(z * 10))
        long = 1 + rng.uniform(-0.09, 0.09, n)
        # From below: hollow middle, rim, slope, top
        rows = ((0.10, 0.55, 0.0), (0.62, 0.42, 0.1), (1.0, 0.0, 1.0), (0.97, 0.13, 1.0), (0.66, 0.45, 0.45), (0.36, 0.72, 0.15), (0.05, 1.0, 0.0))

        def place(j, i):
            f = 2 * math.pi * (i + turn * 2) / n
            wide, up, star = rows[j]
            tip = i % 2 == 0
            q = r * wide * (1 + star * ((0.06 if tip else -0.26) + long[i] - 1))
            y = z + h * up - star * (0.34 * r / 3 + 0.12 if tip else -0.10)
            x, d = q * math.sin(f), q * math.cos(f)
            return x, y + x * tilt * 1.5, d
        pos, tri = grid(len(rows), n, place)
        low, high = len(pos), len(pos) + 1
        pos = np.concatenate([pos, [pos[:n].mean(0), pos[-n:].mean(0) + [0, h * 0.05, 0]]])
        tri = np.concatenate([tri, [(low, (i + 1) % n, i) for i in range(n)],
                              [(high, (len(rows) - 1) * n + i, (len(rows) - 1) * n + (i + 1) % n) for i in range(n)]])
        items.append(closed(pos, tri, 34))
    seg = 8
    pos, tri = grid(4, seg, lambda j, i: ((0.78, 0.52, 0.48, 0.4)[j] * math.cos(2 * math.pi * i / seg), (0, 0.5, 1.2, 3.2)[j],
                                          (0.78, 0.52, 0.48, 0.4)[j] * math.sin(2 * math.pi * i / seg)))
    tri = np.concatenate([tri, [(0, i, i + 1) for i in range(1, seg - 1)], [(3 * seg, 3 * seg + i + 1, 3 * seg + i) for i in range(1, seg - 1)]])
    trunk = closed(pos, tri, 40, (0.74, 0.54, 0.42))
    light_up(trunk, [trunk, *items], foot=0.6, top=1, ground=0)
    trunk["col"] = trunk["col"] * 0.62
    for m in items:
        light_up(m, items, foot=0.42, top=0.9, low=1.2, high=11, up=0.18, edge=0.3, shade=0.6, cool=(0.55, 0.84, 0.95), warm=(1, 1, 0.88))
    leaves = kit.join(items)
    leaves["base"] = np.array([0.36, 0.70, 0.46])
    return {"trunk__bark": trunk, "leaves__leaf": leaves}


# ---- volcano -------------------------------------------------------------------------------------------------------

STREAMS = ((-1.62, 1.0), (-0.72, 0.62), (0.55, 0.8), (1.9, 0.9), (3.3, 0.7))   # angle from the viewer, how far down it runs


def slope(t, a):
    """Mountain: t = 0 at the crater rim, 1 at the foot; a = angle. -> radius, height"""
    ridge = 0.5 + 0.5 * math.sin(a * 7 + 1.3 * math.sin(a * 2 + 0.6))
    small = math.sin(a * 15 + t * 5) * 0.5 + 0.5
    r = mix(2.15, 8.6, t ** 1.12) * (1 + 0.16 * t * (ridge - 0.5) + 0.05 * (small - 0.5))
    y = 9.0 * (1 - t) ** 1.45 + 0.5 * (1 - t) * (ridge - 0.5)
    if t < 0.02:
        y += 0.5 * math.sin(a * 5 + 1) + 0.3 * math.sin(a * 11)
    for angle, _ in STREAMS:     # the lava has cut valleys
        d = math.atan2(math.sin(a - angle), math.cos(a - angle)) * r
        y -= 0.42 * math.exp(-(d / 0.75) ** 2) * (1 - t) ** 0.3
    return r, max(y, 0)


def volcano():
    seg, steps = 40, (0, 0.10, 0.22, 0.36, 0.52, 0.70, 0.86, 1.0)

    def outside(j, i):
        a = 2 * math.pi * i / seg
        r, y = slope(steps[j], a)
        return r * math.sin(a), y, -r * math.cos(a)
    pos, tri = grid(len(steps), seg, outside)
    inner, tri2 = grid(2, seg, lambda j, i: ((1.55, 1.1)[j] * math.sin(2 * math.pi * i / seg), (8.0, 7.3)[j], -(1.55, 1.1)[j] * math.cos(2 * math.pi * i / seg)))
    n = len(pos)
    tri = [*tri, *(tri2[:, ::-1] + n)]
    for i in range(seg):
        j = (i + 1) % seg
        tri += [(j, i, n + i), (j, n + i, n + j)]
    last = (len(steps) - 1) * seg
    pos = np.concatenate([pos, inner, [(0, 7.3, 0), (0, 0, 0)]])
    pos[last:last + seg, 1] = 0
    for i in range(seg):
        j = (i + 1) % seg
        tri += [(n + seg + i, n + 2 * seg, n + seg + j), (last + i, n + 2 * seg + 1, last + j)]
    rock = closed(pos, np.array(tri), 30, rgb("#8a7488"))
    light_up(rock, foot=0.30, top=0.82, up=0.10, edge=0.22, shade=0.55, reach=3, spots=0.10, grain=0.8, facet=0.05)
    a = np.arctan2(rock["pos"][:, 0], -rock["pos"][:, 2])
    r = np.hypot(rock["pos"][:, 0], rock["pos"][:, 2])
    fire = np.zeros(len(a))
    for angle, far in STREAMS:
        d = np.arctan2(np.sin(a - angle), np.cos(a - angle)) * r
        fire = np.maximum(fire, np.exp(-(d / 1.0) ** 2) * smooth(8.6 * far + 1, 3, r))
    fire = np.maximum(fire, smooth(2.9, 2.0, r))[:, None]       # the rock beside the lava is lit by it
    rock["col"] = np.clip(mix(rock["col"], rock["col"] * 0.7 + np.array([0.5, 0.2, 0.05]), fire * 0.8), 0, 1)
    pos, tri, col = [], [], []
    for number, (angle, far) in enumerate(STREAMS):
        rng, k = np.random.default_rng(number + 3), 11
        at = len(pos)
        for j in range(k):
            t = mix(0.0, far * 0.93, j / (k - 1))
            bend = angle + 0.07 * math.sin(j * 1.7 + number * 2) * (j / k)
            wide = mix(0.62, 0.34, t) * (1 + 0.35 * math.sin(j * 2.1 + number)) * (1 if j < k - 1 else 0.05) * (1.4 if j == 0 else 1)
            for side, lift in ((-1, 0.10), (0, 0.26), (1, 0.10)):
                r, _ = slope(t, bend)
                b = bend + side * wide / r
                r, y = slope(t, b)
                _, y0 = slope(t, bend)
                y = max(y, y0) + lift
                r += lift * 0.55
                pos.append((r * math.sin(b), max(y, 0.06), -r * math.cos(b)))
                heat = mix(1.0, 0.0, (j / (k - 1)) ** 0.9)
                shade = mix(rgb("#e0341c"), mix(rgb("#ff7a1c"), rgb("#ffd34a"), smooth(0.45, 1, heat)), smooth(0, 0.55, heat))
                col.append(mix(shade * (0.82 if side else 1.0), np.array([1, 0.93, 0.6]), 0.35 * heat * (side == 0)))
        for j in range(k - 1):
            for s in (0, 1):
                p, q = at + j * 3 + s, at + (j + 1) * 3 + s
                tri += [(p, p + 1, q + 1), (p, q + 1, q)]
    at = len(pos)
    pos.append((0, 8.25, 0)); col.append(rgb("#fff0b0"))
    for ring, (r, shade) in enumerate(((0.8, "#ffd34a"), (1.62, "#ff7a1c"))):
        for i in range(20):
            f = 2 * math.pi * i / 20
            pos.append((r * math.sin(f), 8.2 - ring * 0.05 + 0.08 * math.sin(i * 2.3), -r * math.cos(f))); col.append(rgb(shade) * (0.85 + 0.15 * (i % 2)))
    for i in range(20):
        p, q = at + 1 + i, at + 1 + (i + 1) % 20
        tri += [(at, q, p), (p, q, q + 20), (p, q + 20, p + 20)]
    lava = solid(pos, tri, 180)
    if lava["nrm"][:, 1].mean() < 0:
        lava = solid(pos, np.array(tri)[:, ::-1], 180)
    lava["col"] = np.clip(np.array(col)[lava["keep"]], 0, 1)
    return {"rock__rock": rock, "lava__glow": lava}


# ---- wave: curls towards the viewer --------------------------------------------------------------------------------

def wave():
    """It breaks from the left to the right: whitewater, barrel, shoulder"""
    # Cross-sections from the back foot over the crest and down the front: z (minus = viewer), height
    curled = np.array([(5.6, 0), (4.2, 1.3), (3.0, 3.2), (1.9, 5.3), (0.5, 7.2), (-1.3, 8.2), (-3.0, 7.9), (-4.1, 6.8),
                       (-3.5, 6.75), (-2.2, 6.7), (-1.0, 5.9), (-0.3, 4.7), (-0.1, 3.4), (-0.5, 2.0), (-1.6, 0.8), (-3.8, 0.0)])
    swell = np.array([(5.6, 0), (4.3, 0.9), (3.1, 2.2), (2.0, 3.7), (1.0, 5.0), (0.2, 5.8), (-0.4, 6.1), (-0.9, 6.0),
                      (-1.1, 5.6), (-1.2, 5.0), (-1.3, 4.2), (-1.45, 3.4), (-1.7, 2.5), (-2.1, 1.6), (-2.8, 0.7), (-3.8, 0.0)])
    columns, lip, n = 21, 7, len(curled)

    def state(i):
        u = -1 + 2 * i / (columns - 1)
        breaks = float(smooth(0.80, 0.0, u) * smooth(-1.25, -0.75, u))
        tall = float(np.interp(u, [-1, -0.75, -0.35, 0.0, 0.5, 1], [0.30, 0.66, 1.0, 0.97, 0.66, 0.24]))
        return u, breaks, tall

    def place(i, j):
        u, breaks, tall = state(i)
        z, y = mix(swell[min(j, n - 1)], curled[min(j, n - 1)], breaks)
        near = max(0, 1 - abs(j - lip) / 3) * breaks
        x = u * 9.5 + 0.10 * y * (1 - abs(u)) + near * 0.5
        return x, max(0, y * tall - 0.35 * near * math.sin(i * 1.7 + 0.6)), z * mix(0.55, 1, tall) - near * 0.4 * math.sin(i * 1.1) + 1.8 * u * u - 0.4
    pos, tri = grid(columns, n, place)      # closed: the foot joins front and back
    first, last = list(range(n)), list(range((columns - 1) * n, columns * n))
    from mosaic import ears
    outline = pos[first][:, [2, 1]]
    fill = ears(outline) if _turns_left(outline) else [tuple(n - 1 - k for k in t) for t in ears(outline[::-1])]
    body = closed(pos, [*tri, *fill, *[tuple(last[k] for k in t) for t in fill]], 60, rgb("#3fb4f0"))
    j, column = body["keep"] % n, body["keep"] // n
    light_up(body, foot=0.46, top=0.9, up=0.05, edge=0.0, shade=0.0, spots=0, low=0, high=8, cool=(0.42, 0.62, 1.0), warm=(0.86, 1.0, 1.0))
    # Streaks run up the front; under the crest the light shines through the thin water
    front = j >= lip
    streak = np.array([1.0, 0.80, 0.94, 0.72])[column % 4]
    body["col"] = body["col"] * np.where(front, 1.0, np.array([1.0, 0.86, 0.95])[column % 3])[:, None]
    lit = np.interp(j, [lip, lip + 1, lip + 3, lip + 5, n - 2, n - 1], [0.86, 0.80, 1.0, 0.92, 0.70, 0.9])
    inside = kit.tone(lit * streak, (0.40, 0.66, 1.0), (0.80, 1.0, 0.98))
    body["col"] = np.clip(np.where(front[:, None], inside, body["col"]), 0, 1)

    rng = np.random.default_rng(12)
    fine, sides = (columns - 1) * 2 + 1, 5
    hang = np.clip(0.45 + 0.4 * np.sin(np.arange(fine) * 0.93) + 0.3 * np.sin(np.arange(fine) * 2.3 + 1) + rng.uniform(-0.2, 0.2, fine), 0, 1.2)

    def crest(i, k):
        """Foam along the lip: thick where the wave breaks, drops hang from it"""
        u, breaks, tall = state(i / 2)
        c = mix(np.array(place(i / 2, lip)), np.array(place(i / 2, lip - 1)), 0.3)
        f = 2 * math.pi * k / sides
        thick = 0.10 + 0.62 * breaks * (0.75 + 0.35 * hang[i])
        y, z = math.sin(f) * thick, math.cos(f) * thick * 1.2
        return c[0], max(c[1] + y - max(0, -math.sin(f)) * hang[i] * 1.3 * breaks, 0), c[2] + z - 0.2 * breaks
    pos, tri = grid(fine, sides, crest)
    top = (fine - 1) * sides
    items = [closed(pos, [*tri, *[(0, k, k + 1) for k in range(1, sides - 1)], *[(top, top + k, top + k + 1) for k in range(1, sides - 1)]], 70)]

    def spill(i, k):
        """Foam that has run out on the ground: ragged tongues, thicker where the wave has broken"""
        u, breaks, tall = state(i / 2)
        a, b = np.array(place(i / 2, n - 1)), np.array(place(i / 2, n - 2))
        far = 0.5 + (1.1 + 1.0 * hang[i]) * mix(0.35, 1, float(smooth(0.7, -0.6, u)))
        climb = 0.18 + 0.75 * hang[(i * 7 + 3) % fine] * mix(0.4, 1, breaks)
        up = mix(a, b, climb)
        return [(a[0], 0.0, a[2] - far), (a[0], 0.20, a[2] - far * 0.75), (a[0], 0.28, a[2] - 0.05), (up[0], up[1] + 0.16, up[2] - 0.16), (a[0], 0.0, a[2] + 0.5)][k]
    pos, tri = grid(fine, 5, spill)
    top = (fine - 1) * 5
    items.append(closed(pos, [*tri, *[(0, k, k + 1) for k in range(1, 4)], *[(top, top + k, top + k + 1) for k in range(1, 4)]], 70))
    for m in items:
        light_up(m, items, foot=0.84, top=1.0, up=0.12, edge=0.05, shade=0.2, spots=0, low=0, high=8)
    foam = kit.join([clean(m) for m in items])
    foam["base"] = rgb("#f6fdff")
    return {"water__water": body, "foam__foam": foam}


def meadow():
    """Top of w_island: grass that hangs over the edge in tongues"""
    n, rng = 22, np.random.default_rng(5)
    a = 2 * math.pi * np.arange(n) / n
    r = 6.7 * (1 + 0.10 * np.sin(a * 3 + 1) + 0.06 * np.sin(a * 5 + 2) + rng.uniform(-0.025, 0.025, n))
    long = np.where(np.arange(n) % 2, rng.uniform(1.1, 2.0, n), rng.uniform(0.45, 0.75, n))
    rows = [(0.0, 0 * a, 0), (0.55, 0 * a, 0), (0.93, 0 * a, 0), (1.02, 0 * a - 0.22, 0), (1.045, -0.55 * long, 0), (1.0, -long, 0), (0.93, -0.5 * long - 0.2, 0), (0.6, 0 * a - 0.6, 0)]
    pos, tri = grid(len(rows), n, lambda j, i: (rows[j][0] * r[i] * math.sin(a[i]), rows[j][1][i], -rows[j][0] * r[i] * math.cos(a[i]) * 0.86))
    low = (len(rows) - 1) * n
    tri = [*tri, *[(low, low + i, low + i + 1) for i in range(1, n - 1)]]
    return clean(closed(pos, tri, 45, (0.50, 0.84, 0.36)))


def _turns_left(p):
    q = np.roll(p, -1, 0)
    return (p[:, 0] * q[:, 1] - q[:, 0] * p[:, 1]).sum() > 0


# ---- moon and planet: middle = origin ------------------------------------------------------------------------------

def sphere(r, seg, rows, shape):
    def place(j, i):
        t, f = math.pi * j / (rows - 1), 2 * math.pi * (i + 0.5 * (j % 2)) / seg
        d = np.array([math.sin(t) * math.cos(f), math.cos(t), math.sin(t) * math.sin(f)])
        return d * r * shape(d)
    pos, tri = grid(rows, seg, place)
    return clean(closed(pos, tri, 60))


def moon():
    R = 6.0
    m = sphere(R, 22, 15, lambda d: 1.0)
    d = kit.unit(m["pos"])
    k = 0.90 + 0.05 * d[:, 1] + 0.16 * (fbm(d * 1.8 + 7, 2, 9) - 0.5)

    def night(d):
        return mix(0.5, 1, smooth(1.0, -0.2, d[:, 2] + 0.35 * d[:, 0] - 0.35 * d[:, 1]))
    m["col"] = kit.tone(k * night(d), (0.66, 0.76, 1.0), (1, 0.99, 0.94))
    rng = np.random.default_rng(6)
    pits = [((-0.30, 0.36, -0.88), 0.36), ((0.44, -0.10, -0.88), 0.27), ((-0.46, -0.44, -0.77), 0.25), ((0.22, 0.74, -0.64), 0.19),
            ((0.10, -0.62, -0.78), 0.16), ((0.76, 0.42, -0.5), 0.2), ((0.12, 0.10, -1), 0.10), ((-0.02, -0.22, -0.97), 0.07),
            ((-0.9, 0.0, -0.42), 0.17), ((-0.4, 0.3, 0.86), 0.28), ((0.5, -0.4, 0.77), 0.2)]
    items = [m]
    for number, (c, w) in enumerate(pits):
        c = kit.unit(np.array(c, "f8"))
        x = kit.unit(np.cross((0, 1, 0.01), c))
        y = np.cross(c, x)
        seg = 12 if w > 0.15 else 8
        wobble = 1 + rng.uniform(-0.07, 0.07, seg)
        pos, col, tri = [], [], []
        # Bowl (dark, light at its lower edge), then the raised rim (light above, dark below), own points for a crisp edge
        for q, lift, dark in ((0.0, 0.010, 0.64), (0.45, 0.010, 0.62), (0.80, 0.008, 0.60), (0.80, 0.008, 1.0), (0.90, 0.020, 1.0), (1.07, -0.006, 0.86)):
            for i in range(seg):
                f = 2 * math.pi * i / seg
                way = c * math.cos(q * w) + (x * math.cos(f) + y * math.sin(f)) * math.sin(q * w) * wobble[i]
                pos.append(kit.unit(way) * R * (1 + lift))
                light = 0.13 * math.sin(f)
                col.append(dark + (-light if dark < 0.7 and q > 0 else light * 0.6))
        for j in (0, 1, 3, 4):
            for i in range(seg):
                p, q, r, s = j * seg + i, j * seg + (i + 1) % seg, (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i
                tri += ([(p, q, r)] if j else []) + [(p, r, s)]
        pit = solid(pos, tri, 180)
        if (pit["nrm"] * pit["pos"]).sum() < 0:
            pit = solid(pos, np.array(tri)[:, ::-1], 180)
        pit["col"] = kit.tone(np.clip(np.array(col)[pit["keep"]], 0, 1) * night(kit.unit(pit["pos"])), (0.66, 0.76, 1.0), (1, 0.99, 0.94))
        items.append(clean(pit))
    whole = kit.join(items)
    whole["base"] = rgb("#fff6e0")
    return {"moon__moon": whole}


def planet():
    m = sphere(5.0, 24, 19, lambda d: 1.0)
    d = kit.unit(m["pos"])
    h = d[:, 1] + 0.035 * np.sin(np.arctan2(d[:, 0], -d[:, 2]) * 3 + d[:, 1] * 9)
    band = 0.5 + 0.5 * np.sin(h * 13 + 1.2 * np.sin(h * 5))
    k = mix(0.60, 1.0, smooth(0.3, 0.7, band)) * mix(0.8, 1.05, smooth(-0.9, 0.9, d[:, 1]))
    eye = np.exp(-((np.arctan2(d[:, 0], -d[:, 2]) - 0.35) / 0.30) ** 2 - ((d[:, 1] + 0.27) / 0.12) ** 2)     # one big storm
    k = mix(k, 1.05, eye * (1 - 0.9 * np.exp(-((eye - 0.55) / 0.16) ** 2)))
    k *= mix(0.42, 1, smooth(0.9, -0.3, d[:, 2] + 0.4 * d[:, 0] - 0.4 * d[:, 1]))
    m["col"] = kit.tone(k, (0.66, 0.60, 1.0), (1, 0.98, 0.9))
    m["base"] = rgb("#ffb56b")
    seg, radii = 40, (6.3, 7.0, 7.7, 8.55, 9.4)
    pos, tri = grid(len(radii), seg, lambda j, i: (radii[j] * math.cos(2 * math.pi * i / seg), 0.05, radii[j] * math.sin(2 * math.pi * i / seg)))
    n = len(pos)
    tri = np.concatenate([tri, tri[:, ::-1] + n])
    pos = np.concatenate([pos, pos * [1, -1, 1]])
    ring = solid(pos, tri, 60, rgb("#ffe0b0"))
    up = ring["pos"][:, 1] * ring["nrm"][:, 1]
    if up.mean() < 0:
        ring = solid(pos, tri[:, ::-1], 60, rgb("#ffe0b0"))
    r = np.hypot(ring["pos"][:, 0], ring["pos"][:, 2])
    k = np.interp(r, radii, (0.42, 0.72, 1.0, 0.5, 0.78))
    ring["col"] = kit.tone(k, (0.66, 0.60, 1.0), (1, 0.98, 0.9))
    for mesh in (m, ring):     # leaning axis
        mesh["pos"], mesh["nrm"] = kit.turn_z(mesh["pos"], 20), kit.turn_z(mesh["nrm"], 20)
        mesh["pos"], mesh["nrm"] = kit.turn_x(mesh["pos"], -14), kit.turn_x(mesh["nrm"], -14)
    return {"ball__planet": m, "ring__planet": ring}


def windows(parts):
    """Lit windows on the walls of w_tower, some dark, with their own brightness"""
    rng, pos, tri, col = np.random.default_rng(17), [], [], []
    for w, d, x, z, y0, y1, nx, nz in ((6.6, 6.0, 0, 0, 1.35, 6.9, 5, 4), (4.9, 4.5, -0.4, 0.3, 7.75, 13.1, 4, 3), (3.0, 2.8, -0.7, 0.4, 13.95, 16.8, 2, 2)):
        floors = int((y1 - y0) / 1.12)
        for side in range(4):
            wide, deep, count = (w, d, nx) if side % 2 == 0 else (d, w, nz)
            f = side * math.pi / 2
            out, along = np.array([-math.sin(f), 0, -math.cos(f)]), np.array([math.cos(f), 0, -math.sin(f)])
            room = wide - 0.7
            for floor in range(floors):
                for c in range(count):
                    if rng.uniform() < 0.2:
                        continue
                    step = room / count
                    mid = np.array([x, y0 + (floor + 0.5) * (y1 - y0) / floors, z]) + out * (deep / 2 + 0.035) + along * ((c + 0.5) * step - room / 2)
                    a, b = along * step * 0.33, np.array([0, 0.36, 0])
                    at, k = len(pos), rng.choice([1.0, 0.86, 0.62, 0.42], p=[0.45, 0.25, 0.18, 0.12])
                    pos += [mid - a - b, mid + a - b, mid + a + b, mid - a + b]
                    tint = mix(np.array([1.0, 0.86, 0.55]), np.array([1.0, 0.97, 0.85]), rng.uniform())
                    col += [tint * k * q for q in (0.82, 0.82, 1, 1)]
                    tri += [(at, at + 1, at + 2), (at, at + 2, at + 3)]
    m = solid(pos, tri, 180)
    if (m["nrm"] * (m["pos"] * [1, 0, 1])).sum() < 0:
        m = solid(pos, np.array(tri)[:, ::-1], 180)
    m["col"] = np.array(col)[m["keep"]]
    return {**parts, "windows__glow": m}


MODELS = {"w_tree_pine": pine, "w_volcano": volcano, "w_wave": wave, "w_moon": moon, "w_planet": planet}
