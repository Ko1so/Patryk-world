"""Lightning that hits the ground: w_lightning (the bolt) and w_strike (its light on the floor). Few meshes, so a show can have several."""
import math

import numpy as np

import kit
from discs import Net
from kit import mix, seal

HEIGHT = 10.0


def tube(points, wide, sides=5):
    """A closed rod along points -> (points, triangles)"""
    points, n = np.asarray(points, "f8"), len(points)
    way = kit.unit(np.gradient(points, axis=0))
    u = kit.unit(np.cross(way, [0.0, 0.0, 1.0]))
    v = np.cross(way, u)
    a = np.arange(sides) / sides * 2 * math.pi
    ring = points[:, None] + (u[:, None] * np.cos(a)[None, :, None] + v[:, None] * np.sin(a)[None, :, None]) * np.asarray(wide)[:, None, None]
    pos = np.concatenate([ring.reshape(-1, 3), points[:1], points[-1:]])
    tri = []
    for i in range(n - 1):
        for k in range(sides):
            p, q, r, s = i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k
            tri += [(p, q, r), (p, r, s)]
    for k in range(sides):
        tri += [(n * sides, (k + 1) % sides, k), (n * sides + 1, (n - 1) * sides + k, (n - 1) * sides + (k + 1) % sides)]
    return pos, tri


def zigzag(a, b, steps, wild, rng):
    """Long strokes with hard corners, now left, now right"""
    a, b = np.asarray(a, "f8"), np.asarray(b, "f8")
    t = np.linspace(0, 1, steps + 1)
    t[1:-1] += rng.uniform(-0.28, 0.28, steps - 1) / steps
    long = np.linalg.norm(b - a)
    side = np.where(np.arange(steps + 1) % 2, 1, -1) * rng.uniform(0.45, 1.1, steps + 1)
    edge = np.minimum(np.minimum(t, 1 - t) * 5, 1)
    out = a + (b - a) * t[:, None]
    out[:, 0] += side * edge * wild * long
    out[:, 2] += rng.uniform(-0.6, 0.6, steps + 1) * edge * wild * long
    out[:, 1] += rng.uniform(-0.3, 0.3, steps + 1) * edge * wild * long * 0.4
    return out


def lightning():
    """Hits the ground at the origin and is 10 high; the stretch of its height does not make it thicker"""
    rng = np.random.default_rng(12)
    trunk = zigzag((0.5, HEIGHT, 0), (0, 0, 0), 9, 0.075, rng)
    strokes = [(trunk, np.interp(np.arange(10), [0, 1.5, 7, 9], [0.42, 0.34, 0.24, 0.13]))]
    for at, end in ((2, (-2.9, 4.7, 0.6)), (3, (3.0, 3.6, -0.5)), (5, (-1.9, 1.5, -0.6)), (6, (1.7, 0.7, 0.5))):
        fork = zigzag(trunk[at], end, 5, 0.09, rng)
        strokes.append((fork, np.linspace(0.19, 0.03, 6)))
        twig = zigzag(fork[2], fork[2] + (np.asarray(end) - trunk[at]) * [0.15, 0.5, -0.8] * 0.7, 3, 0.1, rng)
        strokes.append((twig, np.linspace(0.09, 0.02, 4)))

    def mesh(grow, extra, kept):
        pos, tri, start = [], [], 0
        for points, wide in kept:
            p, t = tube(points, wide * grow + extra)
            pos.append(p)
            tri += [(a + start, b + start, c + start) for a, b, c in t]
            start += len(p)
        return seal(np.concatenate(pos), tri, 40)
    return {"core__glow": mesh(0.62, 0, strokes[:1]), "glow__glow": mesh(1.35, 0.05, strokes[:1]),
            "forks__glow": mesh(0.62, 0.012, strokes[1:]), "haze__glow": mesh(1.5, 0.04, strokes[1:])}


def strike():
    """Lies on the floor, 11 wide: a white star where it hit, a pool of light (show it half clear), and cracks of light that run out"""
    rng = np.random.default_rng(5)
    pool, seg = Net(), 40
    a = np.arange(seg) / seg * 2 * math.pi
    points, shade = [], []
    for r, tone in ((0, 1.0), (0.9, 1.0), (1.7, 0.92), (2.5, 0.8), (3.2, 0.7)):
        out = r * (1 + 0.12 * np.cos(5 * a + r) + 0.04 * r * np.cos(10 * a))
        points += np.column_stack([out * np.cos(a), out * np.sin(a), np.zeros(seg)]).tolist()
        shade += [[tone] * 3] * seg
    tris = []
    for k in range(4):
        for i in range(seg):
            p, q, r, s = k * seg + i, k * seg + (i + 1) % seg, (k + 1) * seg + (i + 1) % seg, (k + 1) * seg + i
            tris += [(p, r, q)] * (k > 0) + [(p, s, r)]
    pool.add(points, shade, tris)
    veins = Net()

    def vein(start, angle, long, wide, forks):
        n = 6
        t = np.linspace(0, 1, n)
        bend = angle + np.cumsum(rng.uniform(-0.5, 0.5, n)) * 0.8
        step = np.column_stack([np.cos(bend), np.sin(bend)]) * long / (n - 1)
        line = np.vstack([start, start + np.cumsum(step[1:], 0)])
        colours = np.tile(mix(1.0, 0.55, t)[:, None], (1, 3))
        veins.band(line, wide * np.append((1 - t[:-1]) ** 0.7, 0), colours, 0.05 + rng.uniform(0, 0.02), False)
        for i in range(forks):
            at = int(rng.integers(1, 4))
            vein(line[at], bend[at] + rng.choice([-1, 1]) * rng.uniform(0.6, 1.0), long * 0.45, wide * 0.55, 0)
    for i in range(8):
        turn = i / 8 * 2 * math.pi + rng.uniform(-0.2, 0.2)
        vein(np.array([math.cos(turn), math.sin(turn)]) * 0.35, turn, rng.uniform(4.2, 5.8), 0.2, 2)
    star = []
    for i in range(16):
        r = (1.5 if i % 4 == 0 else 1.0) if i % 2 == 0 else 0.45
        star.append((r * math.cos(i / 8 * math.pi), r * math.sin(i / 8 * math.pi), 0.09))
    veins.add([(0, 0, 0.09), *star], np.ones((17, 3)), [(0, i + 1, (i + 1) % 16 + 1) for i in range(16)])
    return {"pool__glow": pool.mesh(), "veins__glow": veins.mesh()}


MODELS = {"w_lightning": lightning, "w_strike": strike}
