"""Models that need exact neighbours: the floor of plates, the glass picture and its cracks, the far ground."""
import math

import numpy as np

import kit
from kit import fbm, mix, smooth, solid, tone

RADIUS = 60.0
THICK = 1.2


def clip(poly, a, b, tag):
    """Cuts a convex polygon with the half plane nearer to a than to b. poly: [(point, tag of the edge to the next)]"""
    mid, way = (a + b) / 2, b - a
    side = [(p - mid) @ way for p, _ in poly]
    out = []
    for i, (p, t) in enumerate(poly):
        q, s, r = poly[(i + 1) % len(poly)][0], side[i], side[(i + 1) % len(poly)]
        if s <= 0:
            out.append((p, t))
            if r > 0:
                out.append((p + (q - p) * s / (s - r), tag))
        elif r <= 0:
            out.append((p + (q - p) * s / (s - r), t))
    return out


def cells(seeds, border):
    """Voronoi cells inside a convex border -> per seed [(point, neighbour or -1)], counter-clockwise like the border"""
    out = []
    for i, seed in enumerate(seeds):
        poly = [(np.array(p, "f8"), -1) for p in border]
        for j in np.argsort(((seeds - seed) ** 2).sum(1)):
            if j != i:
                poly = clip(poly, seed, seeds[j], int(j))
        out.append(poly)
    return out


def rough(p, q, step, amount, rng_seed):
    """Points between p and q (without q), wobbling around the line; the same from both sides"""
    turn = tuple(p) > tuple(q)
    a, b = (q, p) if turn else (p, q)
    way = b - a
    length = np.linalg.norm(way)
    n = max(1, int(round(length / step)))
    if n == 1:
        return [p]
    side = np.array([-way[1], way[0]]) / length
    rng = np.random.default_rng(abs(hash((round(a[0], 3), round(a[1], 3), round(b[0], 3), round(b[1], 3), rng_seed))) % 2 ** 32)
    t = np.arange(1, n) / n + rng.uniform(-0.18, 0.18, n - 1) / n
    out = rng.choice([-1, 1]) * (-1.0) ** np.arange(n - 1) * rng.uniform(0.35, 1, n - 1) * amount * length / n * np.sin(np.pi * t) ** 0.5
    points = [a, *[a + way * u + side * o for u, o in zip(t, out)], b]
    return (points[::-1] if turn else points)[:-1]


def shrink(points, width):
    """Moves an outline inwards (counter-clockwise outline, x/y)"""
    before, after = np.roll(points, 1, 0), np.roll(points, -1, 0)
    d1, d2 = kit.unit(points - before), kit.unit(after - points)
    n1, n2 = np.stack([-d1[:, 1], d1[:, 0]], 1), np.stack([-d2[:, 1], d2[:, 0]], 1)
    m = kit.unit(n1 + n2)
    return points + m * (width / np.maximum((m * n1).sum(1), 0.45))[:, None]


def ground():
    rng = np.random.default_rng(11)
    seeds = [np.zeros(2)]
    for ring, (count, radius) in enumerate(((6, 8.2), (11, 16.0), (16, 28.5), (22, 45.5))):
        shift = rng.uniform(0, 1)
        for i in range(count):
            angle = (i + shift + rng.uniform(-0.23, 0.23)) / count * 2 * math.pi
            r = radius * (1 + rng.uniform(-0.09, 0.09))
            seeds.append(np.array([math.sin(angle), math.cos(angle)]) * r)
    seeds = np.array(seeds)
    border = [(RADIUS * math.sin(-2 * math.pi * i / 72), RADIUS * math.cos(-2 * math.pi * i / 72)) for i in range(72)]
    parts = {}
    plates = cells(seeds, border)
    # Ring by ring, and in a ring counter-clockwise seen from above, beginning in front of the viewer (-Z)
    ring_of = [0] + [1] * 6 + [2] * 11 + [3] * 16 + [4] * 22
    # x, y of the mosaic are x, -z in the game: seen from above, front at the bottom
    order = sorted(range(len(seeds)), key=lambda i: (ring_of[i], math.atan2(seeds[i][0], -seeds[i][1]) % (2 * math.pi)))
    for number, index in enumerate(order, 1):
        poly, outline = plates[index], []
        for k, (p, tag) in enumerate(poly):
            q = poly[(k + 1) % len(poly)][0]
            # Both plates of a joint must get the same step
            outline += [p] if tag < 0 else rough(p, q, mix(2.3, 6.5, round(np.linalg.norm(p + q) / 2 / RADIUS, 4)), 0.17, 5)
        parts[f"p{number:02}__stone"] = plate(np.array(outline), number)
    return parts


def plate(outline, number):
    n, middle = len(outline), outline.mean(0)
    far = np.linalg.norm(middle)
    width = mix(0.09, 0.30, smooth(2, 50, far))
    inner = shrink(outline, width)
    half = middle + (inner[::2] - middle) * 0.56
    under = shrink(outline, 0.32)
    rng = np.random.default_rng(number)
    m = len(half)

    def at(points, y):
        return np.stack([points[:, 0], np.broadcast_to(y, len(points)), -points[:, 1]], 1)

    pos = np.concatenate([at(inner, 0), at(half, 0), at(middle[None], 0), at(outline, -width * 0.9),
                          at(under, rng.uniform(-THICK, -THICK + 0.3, n)), at(middle[None], -THICK)])
    top, mid, centre, rim, low, foot = 0, n, n + m, n + m + 1, 2 * n + m + 1, 3 * n + m + 1
    tri = []
    for i in range(n):
        j = (i + 1) % n
        tri += [(rim + i, rim + j, top + j), (rim + i, top + j, top + i), (low + i, low + j, rim + j), (low + i, rim + j, rim + i),
                (foot, low + j, low + i)]
    for i in range(m):
        j, a = (i + 1) % m, 2 * i
        b = (a + 1) % n
        tri.append((centre, mid + i, mid + j))
        tri += [(mid + i, top + a, top + b), (mid + i, top + b, mid + j)]
        if a + 1 < n:
            tri.append((mid + j, top + b, top + (a + 2) % n))
    mesh = solid(pos, tri, 30)
    p, up = mesh["pos"], mesh["nrm"][:, 1]
    kind = np.digitize(mesh["keep"], [rim, low])   # 0 top side, 1 joint, 2 underside
    way, reach = kit.unit(rng.normal(size=2)), np.linalg.norm(outline - middle, axis=1).max()
    lean = (p[:, [0, 2]] - middle * [1, -1]) @ way / reach
    k = 0.885 + rng.uniform(-0.04, 0.04) + lean * 0.035 + (fbm(p * [0.09, 0, 0.09] + 3, 2, 4) - 0.5) * 0.09
    is_slope = (up > 0.2) & (up < 0.97)
    k = np.where(is_slope & (kind == 0), 1.0, k)
    k = np.where(is_slope & (kind == 1), 0.42, k)
    wall = up <= 0.2
    k = np.where(wall & (kind == 1), 0.62, k)
    k = np.where(wall & (kind == 2), 0.34 + 0.1 * fbm(p * 0.6, 2, 9), k)
    # Towards the far ground there is no joint
    k = np.where((up > 0.2) & (np.hypot(p[:, 0], p[:, 2]) > RADIUS * 0.985), 0.88, k)
    mesh["col"] = tone(k)
    return mesh


def disc(rings, seg, thick, shade, is_ring=False):
    """Flat round mesh, closed; rings: radii from the inside out"""
    pos, tri = [], []
    for r in rings:
        pos += [(r * math.sin(2 * math.pi * i / seg), 0, -r * math.cos(2 * math.pi * i / seg)) for i in range(seg)]
    for k in range(len(rings) - 1):
        for i in range(seg):
            a, b, c, d = k * seg + i, k * seg + (i + 1) % seg, (k + 1) * seg + (i + 1) % seg, (k + 1) * seg + i
            tri += [(a, c, b), (a, d, c)]
    top = len(pos)
    for r in (rings[0], rings[-1]):
        pos += [(r * math.sin(2 * math.pi * i / seg), -thick, -r * math.cos(2 * math.pi * i / seg)) for i in range(seg)]
    last = (len(rings) - 1) * seg
    for i in range(seg):
        j = (i + 1) % seg
        tri += [(last + i, top + seg + j, last + j), (last + i, top + seg + i, top + seg + j), (top + i, top + j, top + seg + j),
                (top + i, top + seg + j, top + seg + i), (i, j, top + j), (i, top + j, top + i)]
    if not is_ring:   # the hole in the middle is closed
        first = len(pos)
        pos += [(0, 0, 0), (0, -thick, 0)]
        tri = [t for t in tri if not ({t[0], t[1], t[2]} <= set(range(seg)) | set(range(top, top + seg)))]
        for i in range(seg):
            j = (i + 1) % seg
            tri += [(first, i, j), (first + 1, top + j, top + i)]
    pos = np.array(pos, "f8")
    mesh = solid(pos, np.array(tri)[:, ::-1], 30)
    mesh["col"] = shade(mesh["pos"])
    return mesh


def under():
    return {"disc__glow": disc([32, 64], 48, 0.1, lambda p: np.ones((len(p), 3)))}


def far():
    def shade(p):
        r = np.hypot(p[:, 0], p[:, 2])
        k = mix(0.9, 0.7, smooth(60, 380, r)) + (fbm(p * [0.018, 0, 0.018] + 5, 3, 2) - 0.5) * 0.16 * smooth(58, 80, r)
        return tone(k)
    return {"ring__stone": disc([58, 74, 100, 140, 200, 290, 420], 64, 0.2, shade, True)}


# ---- the picture as a sheet of glass, seen from the front (-Z), so x grows to the left of the screen ----------------

GLASS_W, GLASS_H, GLASS_T = 16 / 9 * 1.3, 1.3, 0.05


def pieces():
    """46 straight-edged pieces around the point of impact -> [outline, counter-clockwise in x/y], cracks [(p, q)]"""
    rng = np.random.default_rng(23)
    hit = np.array([0.03, 0.02])
    counts, reach = (5, 9, 14, 18), ((0.17, 0.14), (0.45, 0.33), (0.80, 0.53))
    spokes = []
    for n in counts:
        angles = np.sort((np.arange(n) + rng.uniform(-0.28, 0.28, n) + rng.uniform()) / n * 2 * math.pi % (2 * math.pi))
        if spokes:   # no slivers: cracks that would nearly meet do meet
            for i, angle in enumerate(angles):
                gap = np.abs((spokes[-1] - angle + math.pi) % (2 * math.pi) - math.pi)
                if gap.min() < 0.13:
                    angles[i] = spokes[-1][gap.argmin()]
        spokes.append(angles)

    def border(angle):
        d = np.array([math.cos(angle), math.sin(angle)])
        room = [((GLASS_W / 2 if d[0] > 0 else -GLASS_W / 2) - hit[0]) / d[0] if abs(d[0]) > 1e-9 else 9,
                ((GLASS_H / 2 if d[1] > 0 else -GLASS_H / 2) - hit[1]) / d[1] if abs(d[1]) > 1e-9 else 9]
        return hit + d * min(room)
    corners = [math.atan2(y * GLASS_H / 2 - hit[1], x * GLASS_W / 2 - hit[0]) % (2 * math.pi) for x in (1, -1) for y in (1, -1)]
    lines = []   # one closed line of nodes per ring border
    for k, r in enumerate(reach):
        nodes = {}
        for i, angle in enumerate(np.unique(np.concatenate([spokes[k], spokes[k + 1]]))):
            wide = 1 / math.hypot(math.cos(angle) / r[0], math.sin(angle) / r[1]) * (1 + (0.12 if i % 2 else -0.08) + rng.uniform(-0.06, 0.06))
            nodes[angle] = hit + np.array([math.cos(angle), math.sin(angle)]) * wide
        lines.append(nodes)
    lines.append({a: border(a) for a in np.unique(np.concatenate([spokes[3], corners]))})

    def between(nodes, a, b):
        """Nodes from angle a to angle b, counter-clockwise, both ends included"""
        span = (b - a) % (2 * math.pi) or 2 * math.pi
        inside = sorted(((x - a) % (2 * math.pi), x) for x in nodes if (x - a) % (2 * math.pi) <= span + 1e-12)
        out = [nodes[x] for _, x in inside]
        return out
    result, cracks = [], []
    for k, spoke in enumerate(spokes):
        for i, a in enumerate(spoke):
            b = spoke[(i + 1) % len(spoke)]
            outer = between(lines[k], a, b)
            inner = [hit] if k == 0 else between(lines[k - 1], a, b)[::-1]
            result.append(np.array(outer + inner))
            cracks.append((inner[-1], outer[0]))
            if k < 3:
                cracks += list(zip(outer[:-1], outer[1:]))
    return result, cracks


def ears(points):
    """Triangles of a simple counter-clockwise outline"""
    todo, out = list(range(len(points))), []

    def turn(a, b, c):
        return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    while len(todo) > 3:
        best = None
        for i in range(len(todo)):
            a, b, c = todo[i - 1], todo[i], todo[(i + 1) % len(todo)]
            pa, pb, pc = points[a], points[b], points[c]
            if turn(pa, pb, pc) <= 1e-12:
                continue
            if any(turn(pa, pb, points[k]) >= 0 and turn(pb, pc, points[k]) >= 0 and turn(pc, pa, points[k]) >= 0
                   for k in todo if k not in (a, b, c)):
                continue
            fat = turn(pa, pb, pc) / max(np.sum((pa - pb) ** 2), np.sum((pb - pc) ** 2), np.sum((pc - pa) ** 2))
            if best is None or fat > best[0]:
                best = (fat, i, (a, b, c))
        if best is None:
            raise RuntimeError("outline cannot be filled")
        out.append(best[2])
        del todo[best[1]]
    return out + [tuple(todo)]


def shards():
    parts = {}
    result, _ = pieces()
    result.sort(key=lambda o: np.linalg.norm(o.mean(0) * [0.7, 1]))
    for number, outline in enumerate(result, 1):
        n, edge = len(outline), 0.007
        inner = shrink(outline, edge)
        fill = ears(inner)
        z = GLASS_T / 2
        pos = np.concatenate([np.column_stack([inner, np.full(n, -z)]), np.column_stack([outline, np.full(n, -z + edge)]),
                              np.column_stack([outline, np.full(n, z)])])
        # Seen from -Z the outline runs clockwise
        tri = [(c, b, a) for a, b, c in fill]
        for i in range(n):
            j = (i + 1) % n
            tri += [(i, j, n + j), (i, n + j, n + i), (n + i, n + j, 2 * n + j), (n + i, 2 * n + j, 2 * n + i)]
        tri += [(2 * n + a, 2 * n + b, 2 * n + c) for a, b, c in ears(outline)]
        mesh = solid(pos, tri, 20)
        rng = np.random.default_rng(number)
        p, flat = mesh["pos"], np.abs(mesh["nrm"][:, 2]) > 0.95
        slope = rng.uniform(-1, 1, 2)
        around = p[:, :2] - outline.mean(0)
        k = 0.87 + rng.uniform(-0.05, 0.05) + around @ slope * 0.5 + 0.06 * p[:, 1]
        mesh["col"] = tone(np.where(flat, np.clip(k, 0.72, 0.97), 1.0), (0.82, 0.92, 1.0), (1, 1, 1))
        parts[f"s{number:02}__glass"] = mesh
    return parts


def line():
    _, cracks = pieces()
    pos, tri, col = [], [], []
    for p, q in cracks:
        way = kit.unit(q - p)
        side = np.array([-way[1], way[0]])
        at = len(pos)
        for end, sign in ((p, -1), (q, 1)):
            w = mix(0.0062, 0.0026, smooth(0.05, 1.0, np.linalg.norm(end)))
            e = end + way * sign * w * 0.5
            pos += [(*(e - side * w), 0.0), (*e, -0.006), (*(e + side * w), 0.0)]
        # Roof shape: two slopes that look towards the viewer
        tri += [(at, at + 1, at + 4), (at, at + 4, at + 3), (at + 1, at + 2, at + 5), (at + 1, at + 5, at + 4)]
    pos = np.array(pos)
    pos[:, 2] -= GLASS_T / 2 + 0.002
    mesh = solid(pos, tri, 180)
    if mesh["nrm"][:, 2].mean() > 0:
        mesh = solid(pos, np.array(tri)[:, ::-1], 180)
    return {"line__glow": mesh}


MODELS = {"w_ground": ground, "w_under": under, "w_far": far, "w_shards": shards, "w_line": line}
