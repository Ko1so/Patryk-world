"""Painted skies for the domes in pack.json: 12 gores "g01".."g12", counter-clockwise seen from above, g01 at -Z.

  python sky.py <egg folder> [dome ...]        pictures of the domes in its pack.json -> <egg folder>/captures/sky_<dome>.png
  python sky.py --styles [style ...] <out>     pictures of the examples below, all in the folder <out>
Add --check to compare meshes of 2,000, 4,000 and 7,900 triangles with the exact painting.

pack.py calls domes(spec). Recipe in pack.json, next to "pets" and "props":
  "domes": { "dome":       { "radius": 150, "style": "clouds", "stops": [[-1, "#..."], [0, "#..."], [1, "#..."]],
                             "detail": "#fff6e0", "seed": 3 },
             "dome_night": { "style": "nebula", ... } }
stops: height (-1 below, 0 horizon, 1 zenith) and colour, as the player sees it on the screen.

style    detail / detail2 (a second colour, made up when missing)       extra settings with their defaults
clear    soft bands of thin cloud                                       amount 1
clouds   cumulus: lit side / shaded side                                amount 1, clear 0 (degrees kept free behind the stage)
storm    a vortex: rims of the clouds and the eye / lower light         at [0, 90] (middle: yaw, pitch), arms 3, turn 1
nebula   the two colours of the gas                                     at [0, 28], tilt 24 (the band), stars 170
rays     sun and rays / middle of the sun                               at [0, 14], rays 18, size 1 (sun; 0 = none)
aurora   foot of the curtains / their top                               amount 1, stars 130
embers   fire under the clouds / the sparks                             at [0, 0] (the fire), amount 1, sparks 90
waves    seen from under water: net of light / shafts of light          amount 1
grid     lines / the sun                                                lines 24, size 1 (sun; 0 = none), stars 90
all      stars n (small dots and a few big ones in dark skies), stardetail (their colour)
yaw 0 is straight behind the stage, + is to the right on the screen. All angles in degrees.

How it works: every style is a painting, a function direction -> colour. The mesh is a sphere that is divided again and again
where the painting has the largest error; aurora also cuts it along the feet of the curtains. Everything with a round or sharp
outline (puffs of cloud, rays, suns, cells of water, lines, stars) is a smooth piece of its own a little in front of the sphere,
cut exactly at the seams of the gores.
"""
import colorsys
import hashlib
import json
import math
import os
import sys
import tempfile
from pathlib import Path

import numpy as np

# On-screen brightness of Neon against the set value, measured in Studio (see HatchConfig.luau)
NEON_IN = [0, 0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.52]
NEON_OUT = [0, 0.005, 0.047, 0.125, 0.208, 0.306, 0.427, 0.584, 0.753, 0.93, 1.0]
LIMIT = 7900           # triangles of a dome; the limit in pack.py is 8,000
GORES = 12
INSIDE = 0.972         # stars and lines lie this far out, in front of the flat triangles of the sphere
DEGREE = math.pi / 180


# ---- numbers -------------------------------------------------------------------------------------------------------

def hex_rgb(text):
    text = text.lstrip("#")
    return np.array([int(text[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def mix(a, b, t):
    t = np.asarray(t, "f8")
    return a + (np.asarray(b) - a) * (t[..., None] if np.ndim(a) and np.shape(a)[-1:] == (3,) and t.ndim else t)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    v = np.asarray(v, "f8")
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def toward(yaw, pitch):
    yaw, pitch = np.broadcast_arrays(np.asarray(yaw) * DEGREE, np.asarray(pitch) * DEGREE)
    return np.stack([-np.sin(yaw) * np.cos(pitch), np.sin(pitch), np.cos(yaw) * np.cos(pitch)], -1)


def yaw_of(d):
    return np.arctan2(-d[:, 0], d[:, 2])


def pitch_of(d):
    return np.arcsin(np.clip(d[:, 1], -1, 1))


def frame(c):
    """-> (right on the screen, up) of the tangent plane at the direction c"""
    pole = (0, 1, 0) if abs(c[1]) < 0.999 else (0, 0, -1)
    right = unit(np.cross(c, pole))
    return right, np.cross(right, c)


def vivid(colour, turn=0.0, light=1.0, rich=1.0):
    h, l, s = colorsys.rgb_to_hls(*colour)
    return np.array(colorsys.hls_to_rgb((h + turn) % 1, min(1, l * light), min(1, s * rich)))


class Noise:
    """Gradient noise, about -1..1"""

    def __init__(self, seed):
        rng = np.random.default_rng(seed)
        self.order = np.tile(rng.permutation(256), 2)
        self.way = unit(rng.normal(size=(256, 3)))

    def __call__(self, p):
        cell = np.floor(p).astype("i8")
        f = p - cell
        s = f * f * f * (f * (f * 6 - 15) + 10)
        total = 0
        for corner in range(8):
            o = np.array([corner & 1, corner >> 1 & 1, corner >> 2])
            i = (cell + o) & 255
            g = self.way[self.order[self.order[self.order[i[:, 0]] + i[:, 1]] + i[:, 2]]]
            w = np.where(o, s, 1 - s).prod(1)
            total = total + w * ((f - o) * g).sum(1)
        return total * 1.7

    def fbm(self, p, octaves=3):
        return sum(self(p * 2.03 ** i + i * 17.3) * 0.5 ** i for i in range(octaves)) / 1.4


# ---- styles: each one fills a Painting ------------------------------------------------------------------------------

class Painting:
    """layers: [(edge, colour)], the front one first. edge(d) > 0 inside the area, about the angle to its edge in radians.
    colour(d) also has to make sense a little outside of the area. back(d): the colour where no area is."""

    def __init__(self, spec, fine=1.0):
        self.spec, self.fine = spec, fine      # fine: corners of the puffs, less when there are many
        self.stops = sorted((h, hex_rgb(c)) for h, c in spec["stops"])
        self.detail = hex_rgb(spec.get("detail", "#ffffff"))
        self.second = hex_rgb(spec["detail2"]) if "detail2" in spec else None
        self.rng, self.noise = np.random.default_rng(spec.get("seed", 1)), Noise(spec.get("seed", 1))
        self.layers, self.back = [], self.base
        self.fans = []         # extra triangles in front of the sphere: (points, set values, triangles)
        self.placed = []       # puffs of the clouds: (direction, radius, level)
        self.zenith = 0.75     # how much the mesh cares about the top of the sky

    def base(self, d):
        y = d[:, 1] if isinstance(d, np.ndarray) and d.ndim == 2 else np.atleast_1d(d)
        heights = [h for h, _ in self.stops]
        return np.stack([np.interp(y, heights, [c[k] for _, c in self.stops]) for k in range(3)], 1)

    def at(self, height):
        return self.base(np.array([float(height)]))[0]

    def region(self, d):
        """Number of the front area at every direction, len(layers) = the back"""
        out = np.full(len(d), len(self.layers))
        rest = np.arange(len(d))
        for k, (edge, _) in enumerate(self.layers):
            hit = edge(d[rest]) > 0
            out[rest[hit]] = k
            rest = rest[~hit]
        return out

    def colour(self, d, region):
        out = np.empty((len(d), 3))
        for k in np.unique(region):
            own = region == k
            out[own] = (self.layers[k][1] if k < len(self.layers) else self.back)(d[own])
        return np.clip(out, 0, 1)

    # -- extras in front of the sphere

    def fan(self, points, colours, triangles, depth=INSIDE):
        """Triangles in front of the sphere. depth: share of the radius, smaller lies in front"""
        self.fans.append((np.asarray(points, "f8") * depth, set_value(np.clip(colours, 0, 1)), np.asarray(triangles)))

    def disc(self, c, right, up, outline, tone, depth, rings=(0.62, 1.0)):
        """Round shape in the tangent plane at c. outline: (n, 2) in radians around its own middle (the first ring point is
        shared by all rings). tone(x, y, share of the way out) -> colours"""
        n = len(outline)
        middle = outline.mean(0)
        flat = np.vstack([middle[None], *(middle + (outline - middle) * r for r in rings)])
        out = np.concatenate([[0], *(np.full(n, r) for r in rings)])
        points = unit(c + flat[:, :1] * right + flat[:, 1:] * up)
        i, j = np.arange(n), (np.arange(n) + 1) % n
        tri = [np.stack([0 * i, 1 + i, 1 + j], 1)]
        for k in range(len(rings) - 1):
            a, b = 1 + k * n, 1 + (k + 1) * n
            tri += [np.stack([a + i, b + i, b + j], 1), np.stack([a + i, b + j, a + j], 1)]
        self.fan(points, tone(flat[:, 0], flat[:, 1], out, points), np.vstack(tri), depth)

    def drop_hidden(self):
        """Leaves out the triangles of clouds that lie completely behind one puff in front of them"""
        for here, rad, level, number, *_ in self.placed:
            points, values, tri = self.fans[number]
            keep = np.ones(len(tri), bool)
            for other in self.placed:
                if other[2] <= level or math.acos(min(1, other[0] @ here)) > other[1] + rad:
                    continue
                _, _, _, _, c, right, up, middle, inner, foot = other
                d = points @ c
                x, y = points @ right / d, points @ up / d
                inside = (np.hypot(x - middle[0], y - middle[1]) < inner * 0.97) & (y > foot) & (d > 0)
                keep &= ~inside[tri].all(1)
            used, index = np.unique(tri[keep], return_inverse=True)
            self.fans[number] = points[used], values[used], index.reshape(-1, 3)

    def cloud(self, yaw, foot, wide, tall, tone, detail=1.0, dense=1.5):
        """Cumulus with a flat foot, made of round puffs, the front ones last. tone(v -1..1 inside a puff, height 0..1 in the
        cloud, directions) -> colours. All sizes in degrees"""
        rng, c = self.rng, toward(yaw, foot)
        right, up = frame(c)
        puffs, n = [], max(4, round(wide / tall * dense))
        lean = rng.uniform(-0.35, 0.35)
        for i in range(n):
            x = -1 + 2 * (i + 0.5) / n + rng.uniform(-0.15, 0.15) / n
            hill = max(0.28, 1 - abs(x - lean) ** 1.8 / (1 + abs(lean)) ** 1.8)
            r = tall * (0.30 + 0.22 * hill) * rng.uniform(0.84, 1.16)
            puffs.append((1, x * wide * 0.42, max(0.10 * tall, tall * hill * rng.uniform(0.9, 1.08) - r), r))
        for i in range(max(3, n - 1)):
            x = -1 + 2 * (i + 0.5) / max(3, n - 1) + rng.uniform(-0.3, 0.3) / n
            puffs.append((0, x * wide * 0.44, tall * rng.uniform(0.06, 0.22), tall * rng.uniform(0.24, 0.36) * (1 - 0.35 * abs(x))))
        # From the back to the front: high ones first
        for _, x, y, r in sorted(puffs, key=lambda q: (-q[0], -(q[1 + 1] - q[3] * 0.4))):
            m = max(13, round((15 + 3.0 * r) * detail * self.fine))
            f = np.arange(m) * 2 * math.pi / m + math.pi / m
            line = np.stack([x + np.cos(f) * r, y + np.sin(f) * r], 1)
            line[:, 1] = np.maximum(line[:, 1], 0.05 * tall * np.sin(line[:, 0] / wide * 9 + yaw))
            here, rad = unit(c + (right * x + up * y) * DEGREE), r * DEGREE
            level = 1 + max((o[2] for o in self.placed if math.acos(min(1, o[0] @ here)) < o[1] + rad), default=0)
            self.placed.append((here, rad, level, len(self.fans), c, right, up, np.array([x, y]) * DEGREE, rad * math.cos(math.pi / m), 0.05 * tall * DEGREE))
            self.disc(c, right, up, line * DEGREE,
                      lambda px, py, out, d, x=x, y=y, r=r: tone(((py / DEGREE - y) - 0.35 * (px / DEGREE - x)) / r, py / DEGREE / tall, d),
                      INSIDE - 0.004 * level, (1.0,))

    def stars(self, count, low=4, big=0.08, colour=None, size=1.0):
        """Small diamonds, some with four long points that fade into the sky"""
        count = int(self.spec.get("stars", count))
        colour = hex_rgb(self.spec["stardetail"]) if "stardetail" in self.spec else (np.ones(3) if colour is None else colour)
        placed = np.zeros((0, 3))
        for _ in range(count * 30):
            if len(placed) == count:
                break
            d = unit(self.rng.normal(size=3))
            is_big = len(placed) < count * big
            if d[1] < math.sin(low * DEGREE) or len(placed) and (placed @ d).max() > math.cos((9 if is_big else 2.6) * DEGREE):
                continue
            right, up = frame(d)
            if is_big:
                r = self.rng.uniform(0.018, 0.034) * size
                f = np.arange(8) * math.pi / 4
                rim = d + (np.cos(f)[:, None] * right + np.sin(f)[:, None] * up) * (r * np.where(np.arange(8) % 2, 0.17, 1.0))[:, None]
            else:
                r = self.rng.choice([0.0019, 0.0026, 0.0036], p=[0.5, 0.35, 0.15]) * size
                rim = d + np.array([right, up * 1.25, -right, -up * 1.25]) * r
            rim = unit(rim)
            if (self.region(np.vstack([d[None], rim])) < len(self.layers)).any():
                continue
            placed = np.vstack([placed, d])
            tone = mix(colour, np.array([[0.72, 0.84, 1.0], [1.0, 0.88, 0.72], [1, 1, 1]][self.rng.integers(3)]), 0.45)
            sky = self.back(rim)
            if is_big:
                near = mix(sky, tone, 0.62)
                self.fan(np.vstack([d[None], rim]), np.vstack([tone[None], np.where((np.arange(8) % 2)[:, None], near, sky)]),
                         [(0, 1 + i, 1 + (i + 1) % 8) for i in range(8)])
            else:
                self.fan(rim, np.tile(mix(sky[0], tone, self.rng.uniform(0.6, 1.0)), (4, 1)), [(0, 1, 2), (0, 2, 3)])

    def strip(self, points, wide, colours, depth=INSIDE):
        """A band along points of the sphere. wide: half the width in radians, per point"""
        points = unit(points)
        along = np.gradient(points, axis=0)
        side = unit(np.cross(points, along)) * np.broadcast_to(wide, len(points))[:, None]
        n = len(points)
        self.fan(unit(np.vstack([points - side, points + side])), np.vstack([colours, colours]),
                 [t for i in range(n - 1) for t in ((i, i + 1, n + i + 1), (i, n + i + 1, n + i))], depth)


def style_clear(p):
    amount = p.spec.get("amount", 1)
    q = np.array([1.1, 6.5, 1.1])

    def back(d):
        lift = p.noise(d * [1.3, 2.2, 1.3] + 5) * 0.05
        band = smooth(0.05, 0.75, p.noise.fbm(d * q + p.noise(d * 1.7)[:, None] * 0.35, 2) + 0.18)
        band *= smooth(-0.02, 0.12, d[:, 1]) * (1 - 0.75 * smooth(0.45, 0.95, d[:, 1]))
        return mix(p.base(d + [0, 1, 0] * lift[:, None] * smooth(0, 0.3, d[:, 1])[:, None]), p.detail, 0.55 * amount * band)
    p.back = back


def style_clouds(p):
    rng, amount, clear = p.rng, p.spec.get("amount", 1), p.spec.get("clear", 0)
    shade = p.second if p.second is not None else mix(mix(p.detail, p.at(0.30), 0.58), p.at(0.05), 0.12)

    def back(d):       # a breath of high cloud, so that the open sky is not empty
        veil = smooth(0.15, 0.9, p.noise.fbm(d * [1.2, 5.5, 1.2] + 3, 2)) * smooth(0.1, 0.35, d[:, 1])
        return mix(p.base(d), p.detail, 0.20 * veil)
    p.back = back
    # (haze, foot, count, width, height), from the back to the front
    for haze, foot, count, wide, tall in ((0.42, 48, 2, (15, 21), (4.0, 5.2)), (0.24, 28, 4, (20, 30), (5.5, 7.5)), (0.60, 4.5, 8, (16, 26), (4.6, 6.8)),
                                          (0.30, 5.5, 6, (24, 36), (8, 11)), (0.0, 1.5, 5, (34, 48), (9, 13))):
        count = max(1, round(count * amount))
        turn = rng.uniform(0, 360)
        for i in range(count):
            yaw = (turn + 360 * (i + rng.uniform(-0.22, 0.22)) / count + 180) % 360 - 180
            w, h = rng.uniform(*wide), rng.uniform(*tall)
            if foot < 20 and abs(yaw) < clear + w * 0.5 * (clear > 0):
                continue

            def tone(v, high, d, haze=haze):
                k = smooth(-0.15, 0.95, 0.40 + 0.38 * v + 0.44 * (high - 0.40))
                return mix(mix(np.tile(shade, (len(d), 1)), p.detail, k), p.base(d), haze * (0.90 + 0.10 * (1 - k)))
            p.cloud(yaw, foot * rng.uniform(0.85, 1.2), w, h, tone, 1.15 if haze < 0.2 else 1, 1.5 if haze < 0.2 else 1.25)


def style_storm(p):
    rng, c = p.rng, toward(*p.spec.get("at", [0, 90]))
    right, up = frame(c)
    arms, turn, eye = p.spec.get("arms", 3), p.spec.get("turn", 1), p.spec.get("eye", 0.115)
    low = p.second if p.second is not None else mix(p.at(0.02), p.detail, 0.35)
    dark = p.at(0.9)
    p.zenith = 1.0

    twist, far = 2.3 * turn, 1.95

    def foot(d):
        return smooth(0.36, 0.0, d[:, 1])

    def back(d):
        s = np.arccos(np.clip(d @ c, -1, 1))
        return mix(mix(mix(p.base(d), dark, 0.62), p.detail, 0.16 * np.exp(-s / 0.4)), low, foot(d) * 0.62)
    p.back = back
    # Rolls of cloud around the eye. The mesh follows the spiral, so every edge is a clean line
    rolls = arms * max(2, round(12 / arms))
    parts = rng.uniform(0.55, 1.45, rolls)
    ends = np.concatenate([[0], np.cumsum(parts)]) / parts.sum() * 2 * math.pi
    rows = np.geomspace(eye * 0.8, far, round(62 * p.fine))
    for k in range(rolls):
        across = np.array([0, 0.18, 0.50, 1.0])
        n, main = len(across), 1.0 if k % (rolls // arms) == 0 else rng.uniform(0.35, 0.8)
        q = np.tile(ends[k] + (ends[k + 1] - ends[k]) * across, len(rows))
        s, x = np.repeat(rows, n), np.tile(across, len(rows))
        around = np.stack([np.cos(q) * 1.3, np.sin(q) * 1.3], 1)
        # Both neighbours of an edge bend the same way, because only the angle counts
        wave = 0.24 * p.noise(np.column_stack([around, np.log(s) * 2.2])) + 0.05 * p.noise(np.column_stack([around * 3, np.log(s) * 6]))
        f = q + wave - twist * np.log(s + 0.14)
        d = unit(np.cos(s)[:, None] * c + np.sin(s)[:, None] * (np.cos(f)[:, None] * right + np.sin(f)[:, None] * up))
        glow = np.exp(-(s / 0.62) ** 1.2)
        patch = 0.72 + 0.45 * p.noise(np.column_stack([around * 2, np.log(s) * 3 + k]))
        light = main * patch * (0.20 + 0.80 * glow) * (1 - x) ** 1.7
        body = mix(mix(p.base(d), dark, 0.30 + 0.60 * smooth(0, 0.75, x)), p.detail, np.clip(0.92 * light + 0.10 * glow, 0, 0.95))
        body = mix(body, low, foot(d) * 0.62)
        body = mix(body, back(d), smooth(1.0, far * 0.99, s))
        a = np.concatenate([np.arange(n - 1) + n * m for m in range(len(rows) - 1)])
        # The shorter diagonal of every quad, or long slanted triangles show as streaks
        short = (np.linalg.norm(d[a] - d[a + n + 1], axis=1) < np.linalg.norm(d[a + 1] - d[a + n], axis=1))[:, None]
        p.fan(d, body, np.vstack([np.where(short, np.stack([a, a + 1, a + n + 1], 1), np.stack([a, a + 1, a + n], 1)),
                                  np.where(short, np.stack([a, a + n + 1, a + n], 1), np.stack([a + 1, a + n + 1, a + n], 1))]))
    f = np.arange(48) * math.pi / 24
    wall = eye * (1 + 0.05 * np.cos((arms + 2) * f + 0.6) + 0.03 * np.cos((arms + 4) * f))
    line = np.stack([np.cos(f), np.sin(f)], 1) * wall[:, None]
    hot = mix(p.detail, np.ones(3), 0.8)
    p.disc(c, right, up, line, lambda x, y, out, d: mix(np.tile(hot, (len(d), 1)), mix(p.detail, p.at(0.4), 0.25), smooth(0.35, 1.0, out)), 0.965, (0.45, 0.8, 1.0))


def style_nebula(p):
    c, tilt = toward(*p.spec.get("at", [0, 28])), p.spec.get("tilt", 24) * DEGREE
    second = p.second if p.second is not None else vivid(p.detail, 0.22)
    right, up = frame(c)
    normal = up * math.cos(tilt) - right * math.sin(tilt)
    along = right * math.cos(tilt) + up * math.sin(tilt)
    p.zenith = 0.9

    def back(d):
        n = p.noise
        warp = np.stack([n(d * 1.5 + 3), n(d * 1.5 + 31), n(d * 1.5 + 57)], 1)
        q = d + 0.42 * warp
        across = d @ normal + 0.20 * n(d * 1.4 + 70)
        band = np.exp(-(across / 0.34) ** 2)
        heart = np.exp(-((1 - d @ c) / 0.045)) * np.exp(-(across / 0.15) ** 2)
        a = smooth(-0.40, 0.95, n.fbm(q * 2.3 + 11, 3) + 0.95 * band - 0.45)
        b = smooth(-0.25, 0.80, n.fbm(q * 2.0 + 47, 3) + 0.80 * np.exp(-((across + 0.22) / 0.34) ** 2) - 0.45 + 0.25 * (d @ along))
        dust = smooth(0.10, 0.62, n.fbm(q * [3.4, 3.4, 3.4] + 83, 2) + 0.7 * np.exp(-((across - 0.06) / 0.10) ** 2) - 0.35)
        out = mix(p.base(d), second, 0.72 * b)
        out = mix(out, p.detail, 0.80 * a)
        out = mix(out, mix(p.detail, np.ones(3), 0.72), np.clip(0.80 * heart * (0.35 + a) + 0.26 * smooth(0.80, 1.0, a) * band, 0, 0.85))
        out = mix(out, mix(p.at(0.9), second, 0.10) * 0.8, 0.80 * dust * (0.35 + 0.65 * band))
        return mix(out, p.base(d), 0.8 * smooth(0.05, -0.12, d[:, 1]))
    p.back = back
    p.stars(170, big=0.10)


def style_rays(p):
    c = toward(*p.spec.get("at", [0, 14]))
    right, up = frame(c)
    count, size = int(p.spec.get("rays", 18)), p.spec.get("size", 1)
    middle = p.second if p.second is not None else mix(p.detail, np.ones(3), 0.72)
    p.zenith = 0.9
    # Every ray and every gap has its own width
    parts = p.rng.uniform(0.62, 1.38, count * 2)
    ends = np.concatenate([[0], np.cumsum(parts)]) / parts.sum() * 2 * math.pi

    def back(d):
        s = np.arccos(np.clip(d @ c, -1, 1))
        return mix(p.base(d), p.detail, 0.62 * np.exp(-s / 0.52))
    p.back = back
    # Thin at the sun, gone behind the viewer: the last row has the colour of the sky
    rows = np.concatenate([np.linspace(0.03 if size > 0 else 0.002, 0.9, 11), np.linspace(1.05, 1.95, 7)])
    for a, b in zip(ends[0:-1:2], ends[1::2]):
        across = np.linspace(a, b, max(2, 1 + math.ceil((b - a) / 0.12)))
        n = len(across)
        d = unit(np.concatenate([math.cos(r) * c + math.sin(r) * (np.cos(across)[:, None] * right + np.sin(across)[:, None] * up) for r in rows]))
        s = np.repeat(rows, n)
        bright = 0.62 * np.exp(-s / 0.95) * smooth(1.95, 1.0, s) + 0.10 * smooth(1.95, 1.3, s)
        quads = [(k * n + i, k * n + i + 1, k * n + n + i + 1, k * n + n + i) for k in range(len(rows) - 1) for i in range(n - 1)]
        p.fan(d, mix(back(d), mix(p.detail, np.ones(3), 0.30), bright), [t for q in quads for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3]))])
    if size > 0:
        r, f = 0.105 * size, np.arange(64) * math.pi / 32
        circle = np.stack([np.cos(f), np.sin(f)], 1)
        halo = mix(p.detail, middle, 0.10)
        for i, (wide, near, rim) in enumerate(((2.05, mix(halo, back(c[None])[0], 0.10), mix(halo, back(c[None])[0], 0.45)),
                                               (1.42, mix(p.detail, middle, 0.75), mix(p.detail, middle, 0.55)), (1.0, mix(middle, np.ones(3), 0.55), middle))):
            p.disc(c, right, up, circle * r * wide, lambda x, y, out, d, near=near, rim=rim: mix(np.tile(near, (len(d), 1)), rim, out ** 2),
                   INSIDE - 0.012 * (i + 1), (0.5, 1.0))
    if "stars" in p.spec:
        p.stars(0)


def style_aurora(p):
    amount = p.spec.get("amount", 1)
    second = p.second if p.second is not None else vivid(p.detail, 0.30)
    rng, curtains = p.rng, []
    for yaw, pitch, half, height, power in ((-14, 11, 74, 21, 1.0), (26, 22, 62, 25, 0.86), (-52, 36, 58, 22, 0.70), (160, 16, 70, 22, 0.8)):
        curtains.append((yaw * DEGREE, pitch * DEGREE, half * DEGREE, height * DEGREE, power * amount, rng.uniform(0, 9), rng.uniform(0.8, 1.2)))

    def part(d, k):
        """-> (angle above the foot of the curtain, its light)"""
        yaw, pitch, half, height, power, seed, wide = curtains[k]
        a = (yaw_of(d) - yaw + math.pi) % (2 * math.pi) - math.pi
        fold = a * 5.2 * wide + seed + 0.9 * np.sin(a * 2.3 + seed)
        foot = pitch + (4.6 * np.sin(fold) + 3.4 * np.sin(a * 2.1 + seed * 2) + 1.2 * np.sin(fold * 2.3 + 1)) * DEGREE - 0.10 * a * a
        over = pitch_of(d) - foot
        streak = 0.72 + 0.28 * np.cos(fold + 0.8) + 0.20 * p.noise(np.stack([a * 13, over * 1.1, 0 * a + seed], 1))
        tall = height * (0.85 + 0.35 * np.sin(fold * 0.7 + 2))
        light = np.exp(-np.maximum(over, 0) / (tall * 0.42)) * smooth(1.25, 0.75, over / tall) * smooth(half, half * 0.55, np.abs(a))
        return np.minimum(over, half - np.abs(a)), over / tall, light * streak * power

    def lit(d, which):
        out = p.base(d)
        for k in which:
            _, high, light = part(d, k)
            tone = mix(mix(np.tile(p.detail, (len(d), 1)), np.ones(3), 0.30 * smooth(0.14, 0.0, high)), second, smooth(0.12, 0.70, high))
            out = 1 - (1 - out) * (1 - tone * np.clip(light, 0, 1)[:, None])
        return out
    groups = [g for g in ((0, 1, 2), (0, 1, 3), (0, 2, 3), (1, 2, 3), (0, 1), (0, 2), (1, 2), (0, 3), (1, 3), (2, 3), (0,), (1,), (2,), (3,))]
    for group in groups:
        p.layers.append((lambda d, g=group: np.min([part(d, k)[0] for k in g], 0), lambda d, g=group: lit(d, g)))
    layers, p.layers = p.layers, []
    p.stars(130)
    p.layers = layers


def plane(d, bend=0.20):
    """The sky as a flat ceiling, gets denser towards the horizon"""
    return np.stack([d[:, 0], d[:, 2]], 1) / (np.maximum(d[:, 1], 0) + bend)[:, None]


def style_embers(p):
    rng, amount = p.rng, p.spec.get("amount", 1)
    fire = toward(*p.spec.get("at", [0, 0]))
    spark = p.second if p.second is not None else mix(p.detail, np.array([1, 0.85, 0.45]), 0.6)
    dark, hot = p.at(0.75), mix(p.detail, np.array([1, 0.9, 0.55]), 0.55)

    def near(d):       # how close to the fire
        return np.exp(-((1 - d @ fire) / 0.34))

    def back(d):
        heat = near(d)
        smoke = smooth(-0.2, 0.7, p.noise.fbm(d * [2.0, 4.6, 2.0] + 9, 2)) * smooth(0.02, 0.25, d[:, 1])
        out = mix(p.base(d), p.detail, np.clip(0.80 * heat * smooth(0.42, 0.02, d[:, 1]), 0, 1))
        out = mix(out, hot, 0.70 * heat * smooth(0.15, 0.0, d[:, 1]) * smooth(-0.25, 0.0, d[:, 1]))
        return mix(out, mix(p.base(d), dark, 0.6), 0.55 * smoke)
    p.back = back
    # A ceiling of smoke: big and near overhead, small and bright towards the fire
    for haze, foot, count, wide, tall in ((0.0, 58, 2, (30, 38), (13, 17)), (0.0, 34, 4, (34, 46), (13, 17)), (0.10, 18, 5, (34, 46), (10.5, 14)),
                                          (0.22, 10, 6, (28, 40), (7, 9.5)), (0.36, 4.5, 8, (22, 32), (4.4, 6.2))):
        count = max(1, round(count * amount))
        turn = rng.uniform(0, 360)
        for i in range(count):
            def tone(v, high, d, haze=haze):
                heat = np.clip(0.36 + 0.95 * near(d), 0, 1)
                belly = smooth(0.62, -0.08, high) * (0.62 + 0.38 * smooth(0.6, -0.8, v))
                body = mix(mix(p.base(d), dark, 0.62), p.base(d) * 1.25, 0.42 * smooth(-0.3, 1.0, v) * (1 - belly))
                out = mix(body, p.detail, np.clip(1.10 * belly * heat, 0, 1))
                out = mix(out, hot, 0.65 * smooth(0.55, 1.0, belly) * heat ** 2)
                return mix(out, back(d), haze)
            p.cloud(turn + 360 * (i + rng.uniform(-0.25, 0.25)) / count, foot * rng.uniform(0.85, 1.15), rng.uniform(*wide), rng.uniform(*tall), tone, 0.95, 1.2)
    for _ in range(int(p.spec.get("sparks", 90))):
        a, r = unit(rng.normal(size=2)), rng.choice([0.0022, 0.003, 0.0046], p=[0.5, 0.33, 0.17])
        d = toward(math.degrees(math.atan2(-fire[0], fire[2])) + rng.normal(0, 62), 3 + 46 * rng.uniform() ** 1.7)
        right, up = frame(d)
        x, y = right * a[0] + up * a[1], up * a[0] - right * a[1]
        p.fan(unit(d + np.array([x * r * rng.uniform(1, 2.6), y * r, -x * r, -y * r])), np.tile(mix(p.detail, spark, rng.uniform()), (4, 1)),
              [(0, 1, 2), (0, 2, 3)], 0.86)


def style_waves(p):
    rng, amount = p.rng, p.spec.get("amount", 1)
    shaft = p.second if p.second is not None else mix(p.detail, p.at(0.6), 0.35)
    p.zenith = 1.0

    def water(d):
        """Shafts of light, without the net"""
        f = yaw_of(d)
        s = p.noise(np.stack([np.cos(f) * 2.1, np.sin(f) * 2.1, 0 * f + 5], 1)) + 0.35 * p.noise(np.stack([np.cos(f) * 4.3, np.sin(f) * 4.3, 0 * f + 9], 1))
        beam = smooth(-0.15, 0.75, s) * smooth(-0.22, 0.42, d[:, 1])
        return mix(p.base(d), shaft, 0.55 * amount * beam * (1 - 0.7 * smooth(0.5, 1, d[:, 1])))

    def net(d):        # how strong the net is
        return smooth(0.17, 0.62, d[:, 1])

    def back(d):       # the net itself; the cells of dark water lie in front of it
        far = smooth(0.35, 0.95, d[:, 1])
        return mix(water(d), mix(p.detail, np.ones(3), 0.35 * far), min(1, amount) * net(d) * (0.55 + 0.42 * far))
    p.back = back
    bend, step, grid = 0.30, 0.62, []
    for i in range(-6, 7):
        for j in range(-6, 7):
            grid.append(((i + 0.5 * (j % 2)) * step + rng.uniform(-0.19, 0.19), j * step * 0.87 + rng.uniform(-0.17, 0.17)))
    grid = np.array(grid)
    for own, middle in enumerate(grid):
        if np.hypot(*middle) > 2.75:
            continue
        cell = [middle + [x, y] for x, y in ((-2, -2), (2, -2), (2, 2), (-2, 2))]
        gap = 0.024 * rng.uniform(0.6, 1.6)
        for other in np.delete(grid, own, 0)[np.argsort(np.linalg.norm(np.delete(grid, own, 0) - middle, axis=1))[:14]]:
            way = unit(other - middle)
            limit = ((other + middle) / 2) @ way - gap
            side = [q @ way - limit for q in cell]
            new = []
            for k, q in enumerate(cell):
                r, a, b = cell[(k + 1) % len(cell)], side[k], side[(k + 1) % len(cell)]
                if a <= 0:
                    new.append(q)
                if a * b < 0:
                    new.append(q + (r - q) * a / (a - b))
            cell = new
        cell = np.array(cell)
        # Corners cut again and again until the outline is round
        for _ in range(3):
            ahead = np.roll(cell, -1, 0)
            share = 0.20 if len(cell) < 12 else 0.27
            cell = np.stack([cell * (1 - share) + ahead * share, cell * share + ahead * (1 - share)], 1).reshape(-1, 2)
        far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(cell, -1, 0) - cell, axis=1))])
        n = round(np.interp(np.hypot(*middle), [0, 1.2, 2.7], [32, 24, 14]))
        cell = np.stack([np.interp(np.arange(n) / n * far[-1], far, np.append(cell[:, k], cell[0, k])) for k in (0, 1)], 1)
        n, heart = len(cell), cell.mean(0)
        flat = np.vstack([heart[None], *(heart + (cell - heart) * r for r in (0.72, 1.0))])
        out = np.concatenate([[0], np.full(n, 0.72), np.ones(n)])
        # The inverse of plane(): y / sqrt(1 - y^2) from the distance to the middle
        away = np.linalg.norm(flat, axis=1)
        y = np.full(len(flat), 0.7)
        for _ in range(40):
            y = y - (np.sqrt(np.maximum(1 - y * y, 1e-9)) - away * (y + bend)) / (-y / np.sqrt(np.maximum(1 - y * y, 1e-9)) - away)
            y = np.clip(y, -0.25, 0.99999)
        d = unit(np.stack([flat[:, 0] * (y + bend), y, flat[:, 1] * (y + bend)], 1))
        rim = 0.40 * np.where(out > 0.99, 1.0, 0.10) * min(1, amount)
        a, b = np.arange(n), (np.arange(n) + 1) % n
        tri = [np.stack([0 * a, 1 + a, 1 + b], 1)]
        for k in (0,):
            tri += [np.stack([1 + k * n + a, 1 + k * n + n + a, 1 + k * n + n + b], 1), np.stack([1 + k * n + a, 1 + k * n + n + b, 1 + k * n + b], 1)]
        p.fan(d, mix(water(d), back(d), rim), np.vstack(tri))
    for _ in range(26):         # specks that float in the light
        d = toward(rng.uniform(-180, 180), rng.uniform(2, 34))
        right, up = frame(d)
        r = rng.uniform(0.0016, 0.0034)
        p.fan(unit(d + np.array([right, up, -right, -up]) * r), np.tile(mix(back(d[None])[0], p.detail, 0.55), (4, 1)), [(0, 1, 2), (0, 2, 3)], 0.96)


def style_grid(p):
    lines, size = int(p.spec.get("lines", 24)), p.spec.get("size", 1)
    sun, r = toward(0, 11), 0.20 * size
    hot = p.second if p.second is not None else np.array([1.0, 0.82, 0.36])

    def back(d):
        haze = np.exp(-np.abs(d[:, 1]) / 0.085)
        halo = np.exp(-np.maximum(np.arccos(np.clip(d @ sun, -1, 1)) - r, 0) / 0.16) if size > 0 else 0 * haze
        return mix(p.base(d), p.detail, np.clip(0.34 * haze + 0.42 * halo, 0, 0.8))
    p.back = back
    if size > 0:       # the lower half is cut into stripes that get thinner towards the foot
        right, up = frame(sun)
        bars, y = [], -1.0
        for k in range(6):
            tall = 0.075 + 0.022 * k
            bars.append((y, y + tall))
            y += tall + 0.088 - 0.010 * k
        bars.append((y, 1.0))
        p.disc(sun, right, up, np.stack([np.cos(np.arange(40) * math.pi / 20), np.sin(np.arange(40) * math.pi / 20)], 1) * r,
               lambda x, y, out, d: mix(back(d), p.at(0.3), 0.55), 0.96, (1.0,))
        for low, high in bars:
            rows = np.sin(np.linspace(math.asin(low), math.asin(high), 20)) if high == 1 else np.linspace(low, high, 3)
            half = np.sqrt(np.maximum(1 - rows * rows, 0))
            edge = unit(sun + r * np.concatenate([-half[:, None] * right + rows[:, None] * up, half[:, None] * right + rows[:, None] * up]))
            n = len(rows)
            p.fan(edge, mix(np.tile(p.detail, (2 * n, 1)), hot, np.tile(smooth(-0.7, 0.6, rows), 2)),
                  [t for i in range(n - 1) for t in ((i, i + 1, n + i + 1), (i, n + i + 1, n + i))], 0.955)

    def line(points, wide, power):
        """Bright thread in a wider dim band, like a neon tube"""
        points = unit(points)
        fade = np.exp(-np.maximum(points[:, 1], 0) / 0.55) * power
        sky = back(points)
        p.strip(points, wide * 2.4, mix(sky, p.detail, 0.26 * fade), INSIDE)
        p.strip(points, wide * 0.62, mix(sky, mix(p.detail, np.ones(3), 0.45), 0.95 * fade), 0.968)
    steps = np.array([0, 4, 8, 13, 19, 26, 34, 43, 53, 64, 72.0])
    for i in range(lines):
        line(toward(360 * (i + 0.5) / lines, steps), 0.0030, 1.0)
    for pitch in (0.0, 5.0, 11.0, 18.5, 28.0, 40.0, 55.0, 72.0):
        n = max(16, round(52 * math.cos(pitch * DEGREE)))
        line(toward(np.linspace(-180, 180, n + 1), pitch), 0.0030, 1.0)
    p.stars(90, low=8, big=0.05)


STYLES = {name[6:]: f for name, f in list(globals().items()) if name.startswith("style_")}


# ---- mesh -----------------------------------------------------------------------------------------------------------

def shown(value):
    return np.interp(value, NEON_IN, NEON_OUT)


def set_value(colour):
    return np.interp(colour, NEON_OUT, NEON_IN)


def first_mesh():
    """12 gores with rings; the edges between two gores stay edges in all later meshes"""
    pitches = (-55, -22, 0, 21, 44, 67)
    pos = [(0, -1, 0), (0, 1, 0)]
    for pitch in pitches:
        for i in range(GORES):
            a = (i - 0.5) * 2 * math.pi / GORES
            pos.append((-math.sin(a) * math.cos(pitch * DEGREE), math.sin(pitch * DEGREE), -math.cos(a) * math.cos(pitch * DEGREE)))
    tri, at = [], lambda j, i: 2 + j * GORES + i % GORES
    for i in range(GORES):
        tri += [(0, at(0, i), at(0, i + 1)), (1, at(len(pitches) - 1, i + 1), at(len(pitches) - 1, i))]
        for j in range(len(pitches) - 1):
            a, b, c, d = at(j, i), at(j, i + 1), at(j + 1, i + 1), at(j + 1, i)
            tri += [(a, c, b), (a, d, c)] if (i + j) % 2 else [(a, d, b), (d, c, b)]
    return np.array(pos, "f8"), inward(np.array(pos, "f8"), np.array(tri))


def inward(pos, tri):
    a, b, c = (pos[tri[:, i]] for i in range(3))
    wrong = (np.cross(b - a, c - a) * (a + b + c)).sum(1) > 0
    tri = tri.copy()
    tri[wrong] = tri[wrong][:, ::-1]
    return tri


def split(pos, tri, marked):
    """Divides the marked triangles at their longest edge and whatever else has to be divided, so that no gap opens
    -> pos, tri, number of the old triangle"""
    a, b = tri[:, [1, 2, 0]], tri[:, [2, 0, 1]]
    code = np.minimum(a, b) * len(pos) + np.maximum(a, b)
    edges, edge = np.unique(code, return_inverse=True)
    edge = edge.reshape(-1, 3)
    p, q = edges // len(pos), edges % len(pos)
    length = np.round(np.linalg.norm(pos[p] - pos[q], axis=1), 9) + np.arange(len(edges)) * 1e-13      # no two are equal
    row, longest = np.arange(len(tri)), length[edge].argmax(1)
    hit = np.zeros(len(edges), bool)
    hit[edge[marked, longest[marked]]] = True
    while True:
        need = hit[edge].any(1) & ~hit[edge[row, longest]]
        if not need.any():
            break
        hit[edge[need, longest[need]]] = True
    middle = np.full(len(edges), -1)
    middle[hit] = len(pos) + np.arange(hit.sum())
    pos = np.vstack([pos, unit(pos[p[hit]] + pos[q[hit]])])
    order = (longest[:, None] + np.arange(3)) % 3
    v, m = np.take_along_axis(tri, order, 1), middle[np.take_along_axis(edge, order, 1)]
    out, old = [], []

    def add(own, *corners):
        out.append(np.stack([c[own] for c in corners], 1))
        old.append(row[own])
    v0, v1, v2, m0, m1, m2 = *v.T, *m.T
    add(m0 < 0, v0, v1, v2)
    add((m0 >= 0) & (m2 < 0), v0, v1, m0)
    add((m0 >= 0) & (m2 >= 0), v0, m2, m0)
    add((m0 >= 0) & (m2 >= 0), m2, v1, m0)
    add((m0 >= 0) & (m1 < 0), v0, m0, v2)
    add((m0 >= 0) & (m1 >= 0), v0, m0, m1)
    add((m0 >= 0) & (m1 >= 0), m1, m0, v2)
    return pos, np.concatenate(out), np.concatenate(old)


SPOTS = np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1], [0, 0.5, 0.5], [0.5, 0, 0.5], [0.5, 0.5, 0], [1 / 3] * 3, [0.6, 0.2, 0.2], [0.2, 0.6, 0.2], [0.2, 0.2, 0.6]])


def judge(painting, pos, tri):
    """-> (how wrong every triangle looks, does an edge of an area run through it)"""
    corner = pos[tri]
    n, s = len(tri), len(SPOTS)
    spots = unit(np.einsum("sk,nkd->nsd", SPOTS, corner))
    flat = spots.reshape(-1, 3)
    region = painting.region(flat).reshape(n, s)
    front = region.min(1)
    mixed = front != region.max(1)
    size = np.linalg.norm(corner - np.roll(corner, 1, 1), axis=2).max(1)
    wrong = np.zeros(n)
    real = painting.colour(flat, region.ravel()).reshape(n, s, 3)
    # Colour inside of one area
    whole = ~mixed
    if whole.any():
        value = np.einsum("sk,nkc->nsc", SPOTS, set_value(real[whole][:, :3]))
        wrong[whole] = np.abs(shown(value) - real[whole]).max((1, 2)) * 255 / 2.2 * np.sqrt(size[whole] / 0.05)
    # Edges: how far the straight cut lies beside the real edge, in 1/1000 radians
    for k in np.unique(front[mixed]):
        own = np.flatnonzero(mixed & (front == k))
        m = painting.layers[k][0](spots[own].reshape(-1, 3)).reshape(-1, s)
        slope = np.maximum(np.abs(m[:, [0, 1, 2]] - m[:, [1, 2, 0]]).max(1) / size[own], 0.15)
        off = np.abs(m[:, 3:] - m[:, :3] @ SPOTS[3:].T)
        close = np.abs(m[:, 3:]) < size[own, None] * slope[:, None] * 0.5
        # An area smaller than the triangle, missed by its corners
        missed = (np.abs(np.sign(m[:, :3]).sum(1)) == 3) * size[own] * 0.12
        wrong[own] = np.maximum((off * close).max(1) / slope, missed) * 1000 / 2.6 * 1.25
        value = np.einsum("sk,nkc->nsc", SPOTS, set_value(np.stack([painting.colour(corner[own][:, i], np.full(len(own), k)) for i in range(3)], 1)))
        here = region[own] == k
        off = (np.abs(shown(value) - real[own]).max(2) * here).max(1) * 255 / 3 * np.sqrt(size[own] / 0.05)
        wrong[own] = np.maximum(wrong[own], off)
    # Where nobody looks, and at least so fine everywhere
    middle = unit(corner.mean(1))
    care = np.interp(middle[:, 1], [-1, -0.25, -0.08, 0.0, 0.72, 1], [0.05, 0.10, 0.45, 1, 1, painting.zenith]) * np.interp(middle[:, 2], [-0.6, 0.3], [0.72, 1])
    wrong *= care
    limit = np.where(middle[:, 1] > -0.05, 0.20, 0.5)
    return np.where(size > limit, 1000 + size, wrong), mixed


def refine(painting, room):
    pos, tri = first_mesh()
    wrong, mixed = judge(painting, pos, tri)
    while True:
        price = len(tri) + 1.55 * mixed.sum()
        if price >= room or wrong.max() < 0.25:
            return pos, tri
        level = np.quantile(wrong, max(0.5, 1 - max(0.03, (room - price) / 5 / len(tri))))
        marked = wrong >= max(level, 0.25)
        pos, new, old = split(pos, tri, marked)
        fresh = np.bincount(old, minlength=len(tri))[old] > 1
        wrong, mixed, tri = wrong[old], mixed[old], new
        wrong[fresh], mixed[fresh] = judge(painting, pos, tri[fresh])


def cut(painting, pos, tri):
    """Cuts the triangles along the edges of the areas -> pos, tri, area of every triangle"""
    pos, tri = [*map(np.array, pos)], [*map(tuple, tri.tolist())]
    count = len(painting.layers)
    region, cuts = [-1] * len(tri), {}
    seams = [np.array([math.cos(a), 0, -math.sin(a)]) for a in ((i - 0.5) * 2 * math.pi / GORES for i in range(GORES // 2))]
    seam = [{k for k, s in enumerate(seams) if abs(p @ s) < 1e-9} for p in pos]
    fixed = set()
    for k, (edge, _) in enumerate(painting.layers):
        alive = [i for i, r in enumerate(region) if r == -1]
        used = sorted({v for i in alive for v in tri[i]})
        spot = np.array([pos[v] for v in used])
        value = dict(zip(used, edge(spot).tolist()))
        if max(value.values()) <= 0:
            continue
        crossing = {}
        for i in alive:
            t = tri[i]
            for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
                a, b = min(a, b), max(a, b)
                if value[a] * value[b] < 0:
                    crossing[a, b] = None
        if crossing:
            pairs = list(crossing)
            crossing = dict(zip(pairs, _roots(edge, np.array([pos[a] for a, _ in pairs]), np.array([pos[b] for _, b in pairs]),
                                              np.array([value[a] for a, _ in pairs]), np.array([value[b] for _, b in pairs]))))
            # Corners close to the edge move onto it: fewer thin triangles
            around = {}
            for i in alive:
                for v in tri[i]:
                    around.setdefault(v, []).append(i)
            wish = {}
            for (a, b), t in crossing.items():
                for v, share in ((a, t), (b, 1 - t)):
                    if share < 0.24 and share < wish.get(v, (9,))[0] and v not in fixed and seam[v] <= seam[a] & seam[b]:
                        wish[v] = (share, unit(pos[a] + (pos[b] - pos[a]) * t))
            moved = set()
            for v, (_, goal) in sorted(wish.items(), key=lambda w: w[1][0]):
                if any(o in moved for i in around[v] for o in tri[i]):
                    continue
                before = pos[v]
                pos[v] = goal
                if all(_area(*(pos[o] for o in tri[i])) < -1e-9 for i in around[v]):
                    moved.add(v)
                    value[v] = 0.0
                else:
                    pos[v] = before
            pairs = [(a, b) for a, b in crossing if value[a] * value[b] < 0]
            crossing = {}
            if pairs:
                share = _roots(edge, np.array([pos[a] for a, _ in pairs]), np.array([pos[b] for _, b in pairs]),
                               np.array([value[a] for a, _ in pairs]), np.array([value[b] for _, b in pairs]))
                for (a, b), t in zip(pairs, share):
                    crossing[a, b] = cuts[a, b] = len(pos)
                    value[len(pos)] = 0.0
                    seam.append(seam[a] & seam[b])
                    pos.append(unit(pos[a] + (pos[b] - pos[a]) * t))
        doubt = []
        for i in alive:
            t = tri[i]
            s = [(value[v] > 0) - (value[v] < 0) for v in t]
            if min(s) >= 0 or max(s) <= 0:
                if max(s) > 0:
                    region[i] = k
                elif s == [0, 0, 0]:
                    doubt.append(i)
                continue
            # Turn it so that the corner that is alone (or on the edge) comes first
            first = s.index(0) if 0 in s else next(j for j in range(3) if s.count(s[j]) == 1)
            a, b, c = t[first], t[(first + 1) % 3], t[(first + 2) % 3]
            if 0 in s:
                m = crossing[min(b, c), max(b, c)]
                pieces = [((a, b, m), value[b]), ((a, m, c), value[c])]
            else:
                m, n = crossing[min(a, b), max(a, b)], crossing[min(a, c), max(a, c)]
                rest = [(m, b, c), (m, c, n)] if np.sum((pos[m] - pos[c]) ** 2) < np.sum((pos[b] - pos[n]) ** 2) else [(m, b, n), (b, c, n)]
                pieces = [((a, m, n), value[a]), *((r, value[b]) for r in rest)]
            tri[i], region[i] = pieces[0][0], k if pieces[0][1] > 0 else -1
            for piece, side in pieces[1:]:
                tri.append(piece)
                region.append(k if side > 0 else -1)
        if doubt:
            for i, v in zip(doubt, edge(unit(np.array([sum(pos[v] for v in tri[i]) for i in doubt])))):
                region[i] = k if v > 0 else -1
        fixed = {v for i, r in enumerate(region) if r >= 0 for v in tri[i]} | {v for a, b in cuts for v in (cuts[a, b],)}
    # Areas that were finished before a later cut ended on their edge
    i = 0
    while i < len(tri):
        a, b, c = tri[i]
        for a, b, c in ((a, b, c), (b, c, a), (c, a, b)):
            m = cuts.get((min(a, b), max(a, b)))
            if m is not None:
                tri[i] = (a, m, c)
                tri.append((m, b, c))
                region.append(region[i])
                break
        else:
            i += 1
    return np.array(pos), np.array(tri), np.array([count if r == -1 else r for r in region])


def _area(a, b, c):
    """Below 0: seen from the inside the right way round"""
    return np.dot(np.cross(b - a, c - a), a)


def _roots(edge, a, b, va, vb):
    """Where the edge of an area crosses the lines a-b, 0..1"""
    low, high = np.zeros(len(a)), np.ones(len(a))
    vl, vh = va.copy(), vb.copy()
    t = va / (va - vb)
    for _ in range(3):
        v = edge(unit(a + (b - a) * t[:, None]))
        left = v * vl > 0
        low, vl = np.where(left, t, low), np.where(left, v, vl)
        high, vh = np.where(left, high, t), np.where(left, vh, v)
        guess = low + (high - low) * vl / np.where(vl == vh, 1, vl - vh)
        t = np.clip(guess, low + (high - low) * 0.08, high - (high - low) * 0.08)
    return t


def in_gores(fans):
    """Cuts the pieces in front of the sphere at the seams -> per gore a list of (points, set values, triangles)"""
    out = [[] for _ in range(GORES)]
    planes = [np.array([math.cos(a), 0, -math.sin(a)]) for a in ((i - 0.5) * 2 * math.pi / GORES for i in range(GORES // 2))]
    for points, values, triangles in fans:
        rows, tri = [*np.hstack([points, values])], [*map(tuple, np.asarray(triangles).tolist())]
        for plane in planes:
            side = [float(r[:3] @ plane) for r in rows]
            side = [0.0 if abs(v) < 1e-7 else v for v in side]
            new, cuts = [], {}
            for t in tri:
                v = [side[k] for k in t]
                if min(v) >= 0 or max(v) <= 0:
                    new.append(t)
                    continue
                for sign in (1, -1):
                    poly = []
                    for k in range(3):
                        a, b = t[k], t[(k + 1) % 3]
                        if side[a] * sign >= 0:
                            poly.append(a)
                        if side[a] * side[b] < 0:
                            key = (min(a, b), max(a, b))
                            if key not in cuts:
                                share = side[key[0]] / (side[key[0]] - side[key[1]])
                                cuts[key] = len(rows)
                                rows.append(rows[key[0]] + (rows[key[1]] - rows[key[0]]) * share)
                            poly.append(cuts[key])
                    new += [(poly[0], poly[k], poly[k + 1]) for k in range(1, len(poly) - 1)]
            tri = new
        if not tri:
            continue
        rows, tri = np.array(rows), np.array(tri)
        m = rows[tri][:, :, :3].sum(1)
        own = np.floor(np.arctan2(-m[:, 0], -m[:, 2]) / (2 * math.pi) * GORES + 0.5).astype(int) % GORES
        for g in np.unique(own):
            used, index = np.unique(tri[own == g], return_inverse=True)
            out[g].append((rows[used, :3], rows[used, 3:], index.reshape(-1, 3)))
    return out


def paint(spec, limit=LIMIT):
    """-> (painting, unit positions, set values, triangles, colour number) of the whole sky"""
    if spec["style"] not in STYLES:
        raise SystemExit(f"ERROR sky style \"{spec['style']}\" does not exist, there are: {', '.join(STYLES)}")
    for fine in (1.0, 0.8, 0.64, 0.5):
        painting = Painting(spec, fine)
        STYLES[spec["style"]](painting)
        painting.drop_hidden()
        painting.fans = in_gores(painting.fans)
        extra = sum(len(f[2]) for own in painting.fans for f in own)
        room = limit - extra
        if room >= 900:
            break
    else:
        raise SystemExit(f"ERROR sky style {spec['style']}: {extra} triangles in front of the sphere, limit {limit - 900}; make amount smaller")
    for _ in range(5):
        pos, tri, region = cut(painting, *refine(painting, room))
        if len(tri) + extra <= limit:
            break
        room *= (limit - extra) / len(tri) * 0.985
    else:
        raise SystemExit(f"ERROR sky style {spec['style']}: {len(tri) + extra} triangles, limit {limit}")
    code, index = np.unique(tri.ravel() * (len(painting.layers) + 1) + np.repeat(region, 3), return_inverse=True)
    vertex, area = code // (len(painting.layers) + 1), code % (len(painting.layers) + 1)
    return painting, pos[vertex], painting.colour(pos[vertex], area), index.reshape(-1, 3)


def make(spec, limit=LIMIT):
    """-> meshes as pack.py keeps them: [(part, "sky", colour, pos, nrm, set values, tri)]"""
    cache = Path(tempfile.gettempdir()) / "m18_sky" / (hashlib.sha1((json.dumps(spec, sort_keys=True) + str(limit)).encode()
                                                                    + Path(__file__).read_bytes()).hexdigest() + ".npz")
    if cache.exists():
        with np.load(cache) as data:
            return [(f"g{g + 1:02}", "sky", np.ones(3), data[f"p{g}"], -unit(data[f"p{g}"]), data[f"c{g}"], data[f"t{g}"]) for g in range(GORES)]
    painting, pos, colour, tri = paint(spec, limit)
    radius, out, arrays = spec.get("radius", 150), [], {}
    middle = pos[tri].sum(1)
    gore = np.floor(np.arctan2(-middle[:, 0], -middle[:, 2]) / (2 * math.pi) * GORES + 0.5).astype(int) % GORES
    for g in range(GORES):
        used, index = np.unique(tri[gore == g], return_inverse=True)
        p, c, t = pos[used], colour[used], index.reshape(-1, 3)
        # A hair over the seam: rounding in the game must not open a gap
        a = g * 2 * math.pi / GORES
        side = np.array([-math.cos(a), 0, math.sin(a)])
        flat = np.hypot(p[:, 0], p[:, 2])
        turn = np.arctan2(p @ side, p @ np.array([-math.sin(a), 0, -math.cos(a)]))
        over = (np.abs(np.abs(turn) - math.pi / GORES) < 1e-6) & (flat > 1e-6)
        p = unit(p + side * (np.sign(turn) * over * 0.00016)[:, None])
        c = set_value(c)
        for points, values, triangles in painting.fans[g]:
            turn = np.arctan2(points @ side, points @ np.array([-math.sin(a), 0, -math.cos(a)]))
            over = np.abs(np.abs(turn) - math.pi / GORES) < 1e-6
            t = np.vstack([t, triangles + len(p)])
            p, c = np.vstack([p, points + side * (np.sign(turn) * over * 0.00016)[:, None]]), np.vstack([c, values])
        p, t = p * radius, inward(p, t)
        arrays |= {f"p{g}": p, f"c{g}": c, f"t{g}": t}
        out.append((f"g{g + 1:02}", "sky", np.ones(3), p, -unit(p), c, t))
    cache.parent.mkdir(exist_ok=True)
    part = cache.with_suffix(f".{os.getpid()}.npz")
    np.savez(part, **arrays)
    try:
        os.replace(part, cache)
    except OSError:      # Windows: another tool is reading the same one
        part.unlink(missing_ok=True)
    return out


def joints(spec):
    """Every gore turns around its own middle, a little above the horizon"""
    radius = spec.get("radius", 150)
    out = {}
    for g in range(GORES):
        a = g * 2 * math.pi / GORES
        out[f"g{g + 1:02}"] = ((-math.sin(a) * radius * 0.94, radius * 0.342, -math.cos(a) * radius * 0.94), None)
    return out


# ---- pictures: exactly what the game shows, without Blender ----------------------------------------------------------

EXAMPLES = {
    "clear": dict(stops=[[-1, "#ffe2c0"], [0, "#ffd9b0"], [0.12, "#ffc3b8"], [0.45, "#b79af0"], [1, "#5b62d8"]], detail="#fff3df", seed=4),
    "clouds": dict(stops=[[-1, "#e8f6ff"], [0, "#d9f1ff"], [0.18, "#93d3fb"], [0.6, "#4aa3f0"], [1, "#2c77dc"]], detail="#fffaf0", seed=3),
    "storm": dict(stops=[[-1, "#2a3a44"], [0, "#5e7f86"], [0.2, "#3d5a68"], [0.6, "#22323f"], [1, "#121b26"]], detail="#d8f5c8", seed=5, at=[0, 58]),
    "nebula": dict(stops=[[-1, "#0b0720"], [0, "#1c1040"], [0.4, "#120a30"], [1, "#07041a"]], detail="#ff5fa8", detail2="#3a7bff", seed=2),
    "rays": dict(stops=[[-1, "#ff9a4a"], [0, "#ff8a5c"], [0.3, "#f2607a"], [0.7, "#b8458c"], [1, "#7a3490"]], detail="#ffd45c", seed=1),
    "aurora": dict(stops=[[-1, "#0a1a30"], [0, "#17385a"], [0.25, "#0d2142"], [1, "#050c22"]], detail="#4dffb0", detail2="#8a5cff", seed=6),
    "embers": dict(stops=[[-1, "#3a0f0a"], [0, "#7a2412"], [0.2, "#3d1514"], [0.6, "#1d0e14"], [1, "#0e080d"]], detail="#ff7a1f", seed=8),
    "waves": dict(stops=[[-1, "#04203f"], [0, "#0a4a78"], [0.35, "#1477a8"], [0.8, "#35b5d4"], [1, "#7be4ea"]], detail="#e8fff4", seed=2),
    "grid": dict(stops=[[-1, "#1a0636"], [0, "#5a1a7a"], [0.2, "#2f1160"], [0.6, "#150a3a"], [1, "#0a0622"]], detail="#ff4fc8", seed=1),
}


def rays_of(eye, fov, size):
    """Directions of all pixels; eye: (yaw, pitch) of the view"""
    w, h = size
    c = toward(*eye)
    right, up = frame(c)
    t = math.tan(fov * DEGREE / 2)
    x = (np.arange(w) + 0.5 - w / 2) / (h / 2) * t
    y = -(np.arange(h) + 0.5 - h / 2) / (h / 2) * t
    return c + x[None, :, None] * right + y[:, None, None] * up


def picture(meshes, eye, fov, size, colours=True):
    """Meshes of make() seen from the middle -> picture 0..1; pixels nothing covers are red"""
    w, h = size
    out = np.zeros((h, w, 3)) + ([1, 0, 0] if colours else [0, 0, 0])
    deep = np.full((h, w), np.inf)
    c = toward(*eye)
    right, up = frame(c)
    t = math.tan(fov * DEGREE / 2)
    for number, (_, _, _, pos, _, col, tri) in enumerate(meshes):
        z = pos @ c
        with np.errstate(divide="ignore", invalid="ignore"):
            x, y = (pos @ right / z / t * h / 2 + w / 2, -pos @ up / z / t * h / 2 + h / 2)
        for a, b, d in tri:
            if min(z[a], z[b], z[d]) < 1e-3:
                continue
            xs, ys = x[[a, b, d]], y[[a, b, d]]
            x0, x1 = max(0, math.ceil(xs.min() - 0.5)), min(w - 1, math.floor(xs.max() - 0.5))
            y0, y1 = max(0, math.ceil(ys.min() - 0.5)), min(h - 1, math.floor(ys.max() - 0.5))
            if x0 > x1 or y0 > y1:
                continue
            area = (xs[1] - xs[0]) * (ys[2] - ys[0]) - (xs[2] - xs[0]) * (ys[1] - ys[0])
            if area >= 0:      # seen from behind: the game does not draw it
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            k = [((xs[(i + 1) % 3] - gx) * (ys[(i + 2) % 3] - gy) - (xs[(i + 2) % 3] - gx) * (ys[(i + 1) % 3] - gy)) / area for i in range(3)]
            hit = (k[0] >= -1e-9) & (k[1] >= -1e-9) & (k[2] >= -1e-9)
            if not hit.any():
                continue
            inverse = [k[i] / z[v] for i, v in enumerate((a, b, d))]
            depth = 1 / sum(inverse)
            hit &= depth < deep[y0:y1 + 1, x0:x1 + 1]
            value = sum(inverse[i][..., None] * col[v] for i, v in enumerate((a, b, d))) * depth[..., None]
            if not colours:
                value = np.broadcast_to([0.25 + 0.5 * (hash((a, b, d)) % 97) / 97, 0.35 + 0.4 * (number % 2), 0.6], value.shape)
            out[y0:y1 + 1, x0:x1 + 1][hit] = value[hit]
            deep[y0:y1 + 1, x0:x1 + 1][hit] = depth[hit]
    if colours:
        empty = ~np.isfinite(deep)
        out = shown(out)
        out[empty] = [1, 0, 0]
    return out


def exact(painting, eye, fov, size):
    d = unit(rays_of(eye, fov, size).reshape(-1, 3))
    return painting.colour(d, painting.region(d)).reshape(size[1], size[0], 3)


def sheet(spec, target, check=False):
    """show camera, low camera, straight up, all around"""
    from PIL import Image
    meshes = make(spec)
    count = sum(len(m[6]) for m in meshes)
    views = [((0, 9), 42, (960, 540)), ((0, 32), 70, (960, 540)), ((0, 89.9), 90, (540, 540)), ((118, 20), 60, (960, 540)), ((-118, 20), 60, (960, 540))]
    images = [Image.fromarray((np.clip(picture(meshes, *v), 0, 1) * 255 + 0.5).astype("u1")) for v in views]
    images.append(Image.fromarray((picture(meshes, *views[1], colours=False) * 255).astype("u1")))
    out = Image.new("RGB", (960 * 2 + 540, 540 * 2 + 0))
    for image, at in zip(images, ((0, 0), (960, 0), (1920, 0), (0, 540), (960, 540))):
        out.paste(image, at)
    out.paste(images[5].resize((540, 304)), (1920, 540 + 118))
    Path(target).parent.mkdir(parents=True, exist_ok=True)
    out.save(target)
    print(f"wrote {target}   {count} triangles, {len(meshes)} meshes")
    if check:
        size, eye, fov = (960, 540), (0, 32), 70
        painting = Painting(spec)
        STYLES[spec["style"]](painting)
        painting.drop_hidden()
        fans, painting.fans = in_gores(painting.fans), []
        want, pictures = exact(painting, eye, fov, size), []
        for limit in (2000, 4000, LIMIT - sum(len(f[2]) for own in fans for f in own)):
            _, pos, colour, tri = paint_plain(spec, limit)
            got = picture([("", "", None, pos, None, set_value(colour), tri)], eye, fov, size)
            off = np.abs(got - want) * 255
            pictures.append(got)
            print(f"   {len(tri):5} triangles: mean difference {off.mean():.2f} of 255, 99 % below {np.quantile(off.max(2), 0.99):.0f}, "
                  f"holes {(got == [1, 0, 0]).all(2).sum()}")
        pictures.append(want)
        out = Image.new("RGB", (1920, 1080))
        for i, image in enumerate(pictures):
            out.paste(Image.fromarray((np.clip(image, 0, 1) * 255 + 0.5).astype("u1")), (i % 2 * 960, i // 2 * 540))
        name = Path(target).with_name(Path(target).stem + "_check.png")
        out.save(name)
        print(f"wrote {name}: 2,000, 4,000, all triangles, exact painting")


def paint_plain(spec, limit):
    """The sphere without stars and lines"""
    painting = Painting(spec)
    STYLES[spec["style"]](painting)
    painting.fans = []
    room = limit
    for _ in range(5):
        pos, tri, region = cut(painting, *refine(painting, room))
        if len(tri) <= limit:
            break
        room *= limit / len(tri) * 0.985
    code, index = np.unique(tri.ravel() * (len(painting.layers) + 1) + np.repeat(region, 3), return_inverse=True)
    vertex, area = code // (len(painting.layers) + 1), code % (len(painting.layers) + 1)
    return painting, pos[vertex], painting.colour(pos[vertex], area), index.reshape(-1, 3)


def main():
    check = "--check" in sys.argv
    words = [w for w in sys.argv[1:] if w != "--check"]
    if len(words) >= 2 and words[0] == "--styles":
        for name in words[1:-1] or EXAMPLES:
            sheet({"style": name, **EXAMPLES[name]}, Path(words[-1]) / f"sky_{name}.png", check)
        return
    if not words or words[0].startswith("-"):
        print(__doc__)
        sys.exit(2)
    from common import egg_folder
    folder = egg_folder(words[0])
    spec = json.loads((folder / "pack.json").read_text(encoding="utf-8"))
    found = {k: d for k, d in {"dome": spec.get("dome"), **spec.get("domes", {})}.items() if d and "style" in d}
    for name in words[1:] or found:
        if name not in found:
            raise SystemExit(f"ERROR no painted sky \"{name}\" in {folder.name}/pack.json, there are: {', '.join(found) or 'none'}")
        sheet(found[name], folder / "captures" / f"sky_{name}.png", check)


if __name__ == "__main__":
    main()
