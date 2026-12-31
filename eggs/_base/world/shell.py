"""The shell of any egg, broken: thick curved pieces with zigzag edges and a ball of light inside (HatchShell.luau).
The pieces are white outside, so the game can paint each of them in the colour that its egg has there."""
import math

import numpy as np

import kit
from kit import solid, unit

HALF_WIDE, HALF_HIGH = 1.35, 1.65
PIECES, THICK, GAP = 26, 0.13, 0.012


def ball(steps):
    """Icosahedron, every triangle split `steps` times -> unit points, triangles"""
    g = (1 + math.sqrt(5)) / 2
    pos = [(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)]
    tri = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
           (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    pos = [tuple(unit(p)) for p in pos]
    for _ in range(steps):
        known, new = {}, []

        def half(a, b):
            key = (min(a, b), max(a, b))
            if key not in known:
                known[key] = len(pos)
                pos.append(tuple(unit(np.add(pos[a], pos[b]))))
            return known[key]
        for a, b, c in tri:
            ab, bc, ca = half(a, b), half(b, c), half(c, a)
            new += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        tri = new
    return np.array(pos), np.array(tri)


def egg(way, shrink=0.0):
    """Unit direction -> point on the egg: full at the bottom, narrower at the top"""
    wide = (HALF_WIDE - shrink) * (1 - 0.13 * way[:, 1] - 0.05 * way[:, 1] ** 2)
    return np.column_stack([way[:, 0] * wide, way[:, 1] * (HALF_HIGH - shrink), way[:, 2] * wide])


def eggshell():
    way, tri = ball(3)
    if (np.cross(way[tri[0, 1]] - way[tri[0, 0]], way[tri[0, 2]] - way[tri[0, 0]]) @ way[tri[0, 0]]) < 0:
        tri = tri[:, ::-1]
    rng = np.random.default_rng(12)
    # Uneven sizes, but no crumbs: spread evenly first, then pushed
    k = np.arange(PIECES) + 0.5
    y, turn = 1 - 2 * k / PIECES, k * math.pi * (3 - math.sqrt(5))
    seeds = np.column_stack([np.sqrt(1 - y * y) * np.cos(turn), y, np.sqrt(1 - y * y) * np.sin(turn)])
    seeds = unit(seeds + rng.normal(0, 0.13, seeds.shape))
    middle = unit(way[tri].mean(1))
    owner = np.argmax(middle @ seeds.T + rng.normal(0, 0.035, (len(tri), PIECES)), 1)
    edges = {}
    for t, row in enumerate(tri):
        for a, b in zip(row, np.roll(row, -1)):
            edges.setdefault((min(a, b), max(a, b)), []).append(t)
    near = [[] for _ in tri]
    for pair in edges.values():
        near[pair[0]].append(pair[1])
        near[pair[1]].append(pair[0])
    for _ in range(4):   # a triangle that hangs on its piece by one edge or none goes to the neighbour
        for t in range(len(tri)):
            same = [owner[n] for n in near[t]]
            best = max(set(same), key=same.count)
            if same.count(best) >= 2:
                owner[t] = best
    # Loose islands join a neighbour
    for piece in range(PIECES):
        left, groups = set(np.flatnonzero(owner == piece)), []
        while left:
            todo = [left.pop()]
            group = set(todo)
            while todo:
                for n in near[todo.pop()]:
                    if n in left:
                        left.remove(n)
                        group.add(n)
                        todo.append(n)
            groups.append(group)
        for group in sorted(groups, key=len)[:-1]:
            for t in group:
                owner[t] = next((owner[n] for n in near[t] if n not in group), owner[t])
    parts = {}
    lift = np.array([0, HALF_HIGH, 0])
    for piece in range(PIECES):
        own = tri[owner == piece]
        if len(own) < 6:
            raise RuntimeError(f"eggshell: piece {piece} has only {len(own)} triangles, take another seed")
        used, index = np.unique(own, return_inverse=True)
        own = index.reshape(-1, 3)
        outer, n = way[used], len(used)
        rim = {}
        for a, b, c in own:
            for p, q in ((a, b), (b, c), (c, a)):
                rim[p, q] = True
        rim = [(p, q) for p, q in rim if (q, p) not in rim]
        # A hair of air between the pieces, else they flicker where they touch
        border, centre = sorted({p for e in rim for p in e}), unit(outer.mean(0))
        shut = outer.copy()
        pull = centre - outer[border]
        shut[border] = unit(outer[border] + unit(pull) * GAP)
        pos = np.concatenate([egg(shut), egg(shut, THICK)]) + lift
        faces = [*map(tuple, own), *[(a + n, c + n, b + n) for a, b, c in own]]
        for p, q in rim:
            faces += [(p, p + n, q + n), (p, q + n, q)]
        mesh = solid(pos, faces, 40)
        inside = mesh["keep"] >= n
        level = (mesh["pos"][:, 1] / (2 * HALF_HIGH))
        out = np.abs((unit(mesh["pos"] - lift) * mesh["nrm"]).sum(1))
        # The outside has the soft shade of a toy, the broken edge is lit, the inside pale
        shade = np.where(out > 0.7, np.where(inside, 0.9, 0.8 + 0.2 * kit.smooth(0, 0.8, level)), 1.0)
        mesh["col"] = np.repeat(shade[:, None], 3, 1)
        parts[f"shard{piece + 1:02}__skin"] = mesh
    core, faces = ball(2)
    if (np.cross(core[faces[0, 1]] - core[faces[0, 0]], core[faces[0, 2]] - core[faces[0, 0]]) @ core[faces[0, 0]]) < 0:
        faces = faces[:, ::-1]
    parts["core__glow"] = solid(egg(core, 0.3) + lift, faces, 180)
    return parts


MODELS = {"w_eggshell": eggshell}
