"""Glowing flat models: the tear in the sky, the black hole, the spiral galaxy."""
import math

import numpy as np

import kit
from kit import fbm, mix, rgb, smooth, solid


class Net:
    """Collects coloured triangles that lie in one plane; put them into the game with to_xz (flat) or to_xy (upright)"""

    def __init__(self):
        self.pos, self.tri, self.col = [], [], []

    def add(self, points, colours, tris):
        at = len(self.pos)
        self.pos += [tuple(p) for p in points]
        self.col += [tuple(c) for c in colours]
        self.tri += [(at + a, at + b, at + c) for a, b, c in tris]

    def band(self, line, wide, colours, height=0.0, both=True, about=0.0):
        """A strip along a line of 2D points. wide: half width per point. The back is the mirror image at the plane `about`"""
        line, wide = np.asarray(line, "f8"), np.asarray(wide, "f8")
        way = kit.unit(np.gradient(line, axis=0))
        side = np.stack([-way[:, 1], way[:, 0]], 1) * wide[:, None]
        n = len(line)
        a, b = line + side, line - side
        rows = [np.column_stack([a, np.full(n, height)]), np.column_stack([b, np.full(n, height)])]
        tris = []
        for i in range(n - 1):
            tris += [(i, i + 1, n + i + 1), (i, n + i + 1, n + i)]
        points, shade = np.concatenate(rows), np.concatenate([colours, colours])
        # Pointed ends: no triangles without area
        flat = [t for t in tris if not (t[1] == n - 1 and wide[-1] == 0 and t[2] == 2 * n - 1 and t[0] == n - 1)]
        self.add(points, shade, flat)
        if both:
            self.add(points * [1, 1, -1] + [0, 0, 2 * about - 0.004], shade, [t[::-1] for t in flat])

    def mesh(self, upright=False, base=(1, 1, 1)):
        p = np.array(self.pos, "f8")
        tri = np.array(self.tri)
        a, b, c = (p[tri[:, i]] for i in range(3))
        tri = tri[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-7]
        p = np.column_stack([p[:, 0], p[:, 1], -p[:, 2]]) if upright else np.column_stack([p[:, 0], p[:, 2], p[:, 1]])
        m = solid(p, tri[:, ::-1], 180, base)
        up = -m["nrm"][:, 2] if upright else m["nrm"][:, 1]
        # The first half of every pair is meant to look up (or at the viewer)
        if up[m["keep"] == tri[0, 0]].mean() < 0:
            m = solid(p, tri, 180, base)
        m["col"] = np.array(self.col)[m["keep"]]
        return m


def ramp(stops, t):
    xs = [s[0] for s in stops]
    cs = np.array([rgb(s[1]) for s in stops])
    return np.stack([np.interp(t, xs, cs[:, k]) for k in range(3)], -1)


# ---- black hole: lies flat, middle = origin, the ring stands upright and faces the viewer --------------------------

def orbit(r0, r1, count, seed, stops, wide, height, base_dim):
    """One turning disc: a dim sheet of light with ragged edges and brighter streaks above it"""
    net, rng = Net(), np.random.default_rng(seed)
    seg, rows = 60, 3
    a = np.arange(seg) / seg * 2 * math.pi
    ragged = fbm(np.stack([np.cos(a) * 3, np.sin(a) * 3, a * 0 + seed], -1), 2, seed) - 0.5
    radii = [r0 * (1 + 0.05 * ragged), *(np.full(seg, mix(r0, r1, t)) for t in np.linspace(0, 1, rows + 1)[1:-1]), r1 * (1 + 0.22 * ragged)]
    points, colours = [], []
    for k, r in enumerate(radii):
        points += np.column_stack([r * np.cos(a), r * np.sin(a), np.full(seg, height)]).tolist()
        t = k / rows
        streak = fbm(np.stack([np.cos(a) * 2.2, np.sin(a) * 2.2, np.full(seg, k * 1.9 + seed)], -1), 3, seed + 5)
        colours += (ramp(stops, np.full(seg, t)) * (base_dim * mix(1, 0.45, t) * mix(0.55, 1.35, smooth(0.25, 0.75, streak)))[:, None]).tolist()
    tris = []
    for k in range(rows):
        for i in range(seg):
            p, q, r, s = k * seg + i, k * seg + (i + 1) % seg, (k + 1) * seg + (i + 1) % seg, (k + 1) * seg + i
            tris += [(p, s, r), (p, r, q)]
    net.add(points, colours, tris)
    net.add(np.array(points) - [0, 0, 0.02], colours, [t[::-1] for t in tris])
    for i in range(count):
        t = ((i + rng.uniform(0, 1)) / count) ** 0.9
        r, start, span = mix(r0 * 1.01, r1 * 1.04, t), rng.uniform(0, 2 * math.pi), rng.uniform(0.7, 2.1) * mix(1.25, 0.8, t)
        n = max(6, int(span / 0.17))
        u = np.linspace(0, 1, n)
        angle = start + span * u
        out = r * (1 + 0.05 * (u - 0.5) * rng.uniform(-1, 1))
        line = np.column_stack([out * np.cos(angle), out * np.sin(angle)])
        # The head is thick and bright, the tail runs out
        body = np.minimum(u / 0.75, 1) ** 0.8 * np.minimum((1 - u) / 0.08, 1)
        colour = ramp(stops, np.full(n, t * 0.8)) * mix(0.35, 1.0, u ** 0.8)[:, None]
        colour = mix(colour, np.ones(3), (0.55 * u ** 3 * (1 - t * 0.6))[:, None])
        net.band(line, body * wide * rng.uniform(0.5, 1.25), np.clip(colour, 0, 1), height + rng.uniform(0.02, 0.1), about=height)
    return net.mesh()


def hole():
    seg = 72
    a = np.arange(seg + 1) / seg * 2 * math.pi
    ring = Net()
    wobble = fbm(np.stack([np.cos(a) * 1.6, np.sin(a) * 1.6, a * 0], -1), 2, 3)
    for r, w, colour, z in ((2.36, 0.24, "#ff8a4a", 0.0), (2.19, 0.11, "#fff3dc", 0.02)):
        line = np.column_stack([np.cos(a), np.sin(a)]) * (r + (0.1 * (wobble - 0.5) if w > 0.2 else 0))[:, None] if w > 0.2 \
            else np.column_stack([np.cos(a), np.sin(a)]) * r
        shade = rgb(colour) * mix(0.6, 1.0, smooth(0.3, 0.7, wobble))[:, None] if w > 0.2 else np.tile(rgb(colour), (seg + 1, 1))
        ring.band(line, np.full(seg + 1, w) * (mix(0.7, 1.3, wobble) if w > 0.2 else 1), shade, z)
    pos, tri, n, m = [], [], 32, 16
    for j in range(m + 1):
        for i in range(n):
            t, f = math.pi * j / m, 2 * math.pi * i / n
            pos.append((2.08 * math.sin(t) * math.cos(f), 2.08 * math.cos(t), 2.08 * math.sin(t) * math.sin(f)))
    for j in range(m):
        for i in range(n):
            p, q, r, s = j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i
            tri += [(p, q, r)] * (j > 0) + [(p, r, s)] * (j < m - 1)
    ball = solid(pos, tri, 180, (0, 0, 0))
    hot = [(0, "#fff6e2"), (0.5, "#ffd08a"), (1, "#ff9a4e")]
    warm = [(0, "#ffb066"), (0.5, "#ff7a45"), (1, "#e0455c")]
    cold = [(0, "#e8506a"), (0.45, "#a33a96"), (1, "#4a2a8c")]
    return {"ball__glow": ball, "ring__glow": ring.mesh(True), "discA__glow": orbit(2.75, 4.3, 22, 1, hot, 0.075, 0.05, 0.95),
            "discB__glow": orbit(4.35, 6.5, 26, 2, warm, 0.085, 0.0, 0.75), "discC__glow": orbit(6.6, 9.8, 30, 3, cold, 0.1, -0.05, 0.6)}


# ---- galaxy: lies flat, radius 10 ----------------------------------------------------------------------------------

def galaxy():
    parts, stops = {}, [(0, "#fff4d8"), (0.18, "#ffd9e8"), (0.42, "#a9a4ff"), (0.72, "#5b7dff"), (1, "#3a46b8")]
    for number in range(3):
        net, rng = Net(), np.random.default_rng(40 + number)
        for i in range(50):
            is_wide = i < 16
            r0 = mix(0.9, 7.2, (rng.uniform() if not is_wide else i / 16) ** 0.9)
            length = rng.uniform(1.4, 3.4) * (1.35 if is_wide else 1)
            r1 = min(r0 + length * mix(0.6, 1.0, r0 / 8), 10.0 - rng.uniform(0, 0.5))
            n = 10 if is_wide else 8
            u = np.linspace(0, 1, n)
            r = mix(r0, r1, u)
            off = rng.normal(0, 0.20 if is_wide else 0.30)
            angle = number * 2 * math.pi / 3 + 1.55 * np.log(r / 0.9) + off * mix(1.2, 0.8, r / 10)
            line = np.column_stack([r * np.cos(angle), r * np.sin(angle)])
            body = np.sin(np.pi * u) ** 0.7
            body[0] = body[-1] = 0
            wide = (mix(0.22, 0.62, r / 10) if is_wide else rng.uniform(0.03, 0.085)) * body
            colour = ramp(stops, r / 10)
            if is_wide:
                colour = colour * mix(0.62, 0.36, r / 10)[:, None]
            else:
                colour = mix(colour, np.ones(3), 0.35 * rng.uniform(0.2, 1) * np.exp(-abs(off) * 3))
            net.band(line, wide, colour, (0.0 if is_wide else 0.05) + rng.uniform(0, 0.03))
        for i in range(22):
            r = rng.uniform(1.5, 10)
            angle = number * 2 * math.pi / 3 + 1.55 * math.log(r / 0.9) + rng.normal(0, 0.42)
            c, s = np.array([r * math.cos(angle), r * math.sin(angle)]), rng.uniform(0.05, 0.13)
            star = [(*(c + np.array(d) * s), 0.11) for d in ((1, 0), (0, 1), (-1, 0), (0, -1))]
            shade = np.tile(mix(ramp(stops, r / 10), np.ones(3), 0.6), (4, 1))
            net.add(star, shade, [(0, 1, 2), (0, 2, 3)])
            net.add([(x, y, z - 0.015) for x, y, z in star], shade, [(2, 1, 0), (3, 2, 0)])
        parts[f"arm{'ABC'[number]}__glow"] = net.mesh()
    core, seg = Net(), 36
    a = np.arange(seg) / seg * 2 * math.pi
    glow = [(0.0, "#ffffff"), (0.4, "#fff6e0"), (0.75, "#ffd9a8"), (1.05, "#d58fb0"), (1.5, "#6a4aa0"), (2.05, "#2c2468")]
    points, shade = [], []
    for k, (r, colour) in enumerate(glow):
        # The three arms leave the core as three swellings
        out = r * (1 + 0.16 * smooth(0.7, 2, r) * np.cos(3 * (a - 0.55 * r)) + 0.05 * smooth(0.5, 2, r) * np.where(np.arange(seg) % 2, 1, -1))
        points += np.column_stack([out * np.cos(a), out * np.sin(a), np.full(seg, 0.22 * (1 - r / 2.05) ** 2 + 0.03)]).tolist()
        shade += np.tile(rgb(colour), (seg, 1)).tolist()
    tris = []
    for k in range(len(glow) - 1):
        for i in range(seg):
            p, q, r, s = k * seg + i, k * seg + (i + 1) % seg, (k + 1) * seg + (i + 1) % seg, (k + 1) * seg + i
            tris += [(p, r, q)] * (k > 0) + [(p, s, r)]
    core.add(points, shade, tris)
    core.add(np.array(points) * [1, 1, -1], shade, [t[::-1] for t in tris])
    for i in range(18):
        angle, r = i / 18 * 2 * math.pi + rng.uniform(-0.1, 0.1), rng.uniform(1.3, 2.6)
        u = np.linspace(0, 1, 7)
        turn = angle + 0.75 * u
        line = np.column_stack([mix(0.7, r, u) * np.cos(turn), mix(0.7, r, u) * np.sin(turn)])
        core.band(line, 0.05 * np.sin(np.pi * np.clip(u, 0.0, 1)) ** 0.6 * (u > 0) * (u < 1), ramp([(0, "#fff6e0"), (0.5, "#ffc9c0"), (1, "#a487ff")], u), 0.2)
    return {**parts, "core__glow": core.mesh()}


# ---- tear in the sky: stands upright along X, faces the viewer (-Z), middle = origin --------------------------------

HALF, STEPS = 5.0, 25
# Colour of the opening when nobody tints it. The paint itself is grey, so a tint gives exactly the colour that was asked for
INSIDE = "#8a4fe6"


def torn(side, tall, power, seed, is_round):
    """Outline of one lip from the left tip to the right one: jagged like torn cloth"""
    rng = np.random.default_rng(seed + (8 if side > 0 else 15))
    x = np.linspace(-1, 1, STEPS)
    if is_round:   # more corners where the outline turns
        x = np.sin(x * math.pi / 2)
    x[1:-1] += rng.uniform(-0.3, 0.3, STEPS - 2) * 2 / STEPS * (np.cos(np.linspace(-1, 1, STEPS)[1:-1] * math.pi / 2) if is_round else 1)
    y = (1 - np.abs(x) ** 1.8) ** power * tall
    y[1:-1] += np.where(np.arange(STEPS - 2) % 2, 0.2, -0.16) * rng.uniform(0.5, 1.2, STEPS - 2) * np.minimum(y[1:-1], 1.5)
    return np.column_stack([x * HALF, y * side * (0.96 if side > 0 else 1.0)])


def ledges(top, low, depth):
    """Behind the opening: torn layers one behind the other, each brighter than the one before it, with light on their edges"""
    net, loop = Net(), np.concatenate([low, top[-2:0:-1]])
    n = len(loop)
    # share of the opening where a layer begins and ends, brightness there
    for i, (wide, hole, dark, light) in enumerate(((1.0, 0.74, 0.17, 0.42), (0.94, 0.46, 0.36, 0.64), (0.80, 0.20, 0.55, 0.88), (0.5, 0.0, 0.84, 1.0))):
        rng = np.random.default_rng(31 + i)
        rough = 1 + rng.uniform(-0.09, 0.09, n) * (hole > 0)
        rough = (rough + np.roll(rough, 1)) / 2 + np.where(np.arange(n) % 2, 0.035, -0.035) * (hole > 0)
        z = -0.25 - depth * i / 3
        rows, points, shade = [(wide, dark), (mix(wide, hole, 0.55), mix(dark, light, 0.35)), (hole + 0.035 * (hole > 0), light)], [], []
        if hole:
            rows.append((hole, min(1, light * 1.5)))
        for k, (share, tone) in enumerate(rows):
            points += np.column_stack([loop * share * (rough[:, None] if k > 1 else 1), np.full(n, z)]).tolist()
            spots = fbm(np.column_stack([loop * share * 0.8, np.full(n, i * 5.0)]), 2, 6)
            shade += np.tile((tone * mix(0.8, 1.2, spots))[:, None], (1, 3)).clip(0, 1).tolist()
        tris = []
        for k in range(len(rows) - 1):
            for j in range(n):
                p, q, r, s = k * n + j, k * n + (j + 1) % n, (k + 1) * n + (j + 1) % n, (k + 1) * n + j
                tris += [(p, q, r), (p, r, s)]
        net.add(points, shade, tris)
    return net.mesh(True, rgb(INSIDE))


def opening(tall, power=0.85, depth=0.9, seed=0, grow=1.0, stars=34, is_round=False):
    """The whole tear. tall: half its height, grow: how thick the burning edge is"""
    top, low = (torn(side, tall, power, seed, is_round) for side in (1, -1))
    rng = np.random.default_rng(4 + seed)
    # Stars and a few streaks of light in front of the layers: they stay white under every tint
    heart = Net()
    for i in range(stars):
        x = rng.uniform(-0.85, 0.85)
        y = rng.uniform(-0.75, 0.75) * tall * (1 - abs(x) ** 1.8) ** power
        s = rng.uniform(0.025, 0.06) * grow
        heart.add([(x * HALF + dx * s, y + dy * s, -0.2) for dx, dy in ((1, 0), (0, 1.6), (-1, 0), (0, -1.6))],
                  np.ones((4, 3)), [(0, 1, 2), (0, 2, 3)])
    for i in range(7):
        x, y = rng.uniform(-0.5, 0.5) * HALF, rng.uniform(-0.45, 0.45) * tall
        u, long = np.linspace(-1, 1, 7), rng.uniform(0.35, 0.9) * grow
        line = np.column_stack([x + u * long, y + 0.22 * long * np.sin(u * 2 + i) + 0.1 * u])
        heart.band(line, 0.035 * grow * (1 - u ** 2), np.ones((7, 3)), -0.21, False)
    # The burning edge, with cracks that run out into the sky
    rim = Net()
    for line, sign in ((top, 1), (low, -1)):
        middle = np.sin(np.linspace(0, math.pi, STEPS))
        wide = (0.04 + 0.085 * middle * np.random.default_rng(3 + sign).uniform(0.6, 1.3, STEPS)) * grow
        rim.band(line, wide, np.ones((STEPS, 3)), 0.02)
        for i in range(2, STEPS - 2, 3):
            i += (sign < 0)
            start = line[i]
            way = kit.unit(np.array([start[0] / HALF * 0.9 + rng.uniform(-0.35, 0.35), sign * 1.0]))
            side = np.array([-way[1], way[0]])
            length = rng.uniform(0.45, 1.15) * grow
            u = np.linspace(0, 1, 5)
            bent = start + way * (u * length)[:, None] + side * (np.array([0, 0.1, -0.08, 0.09, 0]) * length * rng.choice([-1, 1]))[:, None]
            rim.band(bent, np.array([0.055, 0.042, 0.03, 0.018, 0.0]) * grow, np.ones((5, 3)), 0.03)
    for x, sign in ((-HALF, -1), (HALF, 1)):   # the tips run out as a hairline
        u = np.linspace(0, 1, 6)
        line = np.column_stack([x + sign * u * 1.2 - sign * 0.1, np.array([0, 0.07, -0.05, 0.08, -0.02, 0]) + 0.0])
        rim.band(line, np.array([0.05, 0.045, 0.035, 0.025, 0.015, 0]) * grow, np.ones((6, 3)), 0.02)
    return {"inside__glow": ledges(top, low, depth), "heart__glow": heart.mesh(True), "rim__glow": rim.mesh(True),
            "edgeT__cloth": flaps(top, 1), "edgeB__cloth": flaps(low, -1)}


def rift():
    return opening(1.35)


def tear():
    """Round enough for something to look or climb through; turned by 90 degrees it is a gate"""
    return opening(3.1, 0.55, 1.8, 20, 1.45, 52, True)


def flaps(line, sign):
    """The torn cloth of the sky: strips that stand on one lip and curl outwards; pitch closes them"""
    rng, pos, tri, col = np.random.default_rng(71 + sign), [], [], []
    i, rows = 1, 5
    while i < STEPS - 2:
        j = min(i + int(rng.integers(2, 4)), STEPS - 2)
        a, b = line[i], line[j]
        length = np.linalg.norm(b - a) * rng.uniform(0.6, 1.2) * mix(0.5, 1, 1 - abs((a + b)[0] / 2 / HALF))
        lean, curl = rng.uniform(-0.5, 0.5) + (a + b)[0] / 2 / HALF * 0.5, rng.uniform(1.5, 2.6)
        at = len(pos)
        for back in (0, 1):
            for k in range(rows):
                t = k / (rows - 1)
                bend = t * curl
                y, z = sign * length * (1 - math.cos(bend)) / curl, -length * math.sin(bend) / curl
                mid = (a + b) / 2 + np.array([lean * t * length, 0])
                for e in (a, b):
                    p = mid + (e - mid) * max(1 - t ** 1.3, 0.03)
                    # The front looks into the light of the opening
                    pos.append((p[0], p[1] + sign * (0.13 + back * 0.06 * (1 - t * 0.7)) + y, z - 0.02 + back * 0.05 * t))
                    col.append(mix(1.0, 0.62, t ** 0.8) if not back else mix(0.3, 0.5, t))
        n = rows * 2
        for back in (0, 1):
            for k in range(rows - 1):
                p = at + back * n + k * 2
                quad = [(p, p + 1, p + 3), (p, p + 3, p + 2)]
                tri += [t[::-1] for t in quad] if back else quad
        for k in range(rows - 1):
            for s in (0, 1):
                p, q = at + k * 2 + s, at + (k + 1) * 2 + s
                quad = [(p, q, q + n), (p, q + n, p + n)]
                tri += [t[::-1] for t in quad] if s else quad
        p, q = at + (rows - 1) * 2, at
        tri += [(p, p + 1, p + 1 + n), (p, p + 1 + n, p + n), (q + 1, q, q + n), (q + 1, q + n, q + 1 + n)]
        i = j
    tri = np.array(tri)
    mesh = solid(pos, tri, 40)
    if kit.volume(mesh) < 0:
        mesh = solid(pos, tri[:, ::-1], 40)
    mesh["col"] = kit.tone(np.array(col)[mesh["keep"]])
    return mesh


MODELS = {"w_hole": hole, "w_galaxy": galaxy, "w_rift": rift, "w_tear": tear}
