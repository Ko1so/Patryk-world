"""The giant eye and the second hand. Front = -Z, middle of the ball = origin. Lids turn around the line through both corners (X)."""
import math

import numpy as np

import kit
from kit import fbm, light_up, mix, rgb, smooth, solid

R = 5.0


def grid(rows, seg, place, closed=True):
    """rows x seg points of place(row, column) -> positions, triangles (outside = counter-clockwise columns)"""
    pos = [place(j, i) for j in range(rows) for i in range(seg)]
    tri = []
    for j in range(rows - 1):
        for i in range(seg if closed else seg - 1):
            p, q, r, s = j * seg + i, j * seg + (i + 1) % seg, (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i
            tri += [(p, q, r), (p, r, s)]
    return np.array(pos, "f8"), np.array(tri)


def cap(radius, angles, seg, wobble=None):
    """Rings around the axis to the viewer. angles: degrees from the middle outwards"""
    def place(j, i):
        a = 2 * math.pi * i / seg
        t = math.radians(angles[j]) * (wobble(j, a) if wobble else 1)
        return radius(j) * math.sin(t) * math.cos(a), radius(j) * math.sin(t) * math.sin(a), -radius(j) * math.cos(t)
    pos, tri = grid(len(angles), seg, place)
    mesh = solid(pos, tri, 60)
    if (mesh["nrm"] * mesh["pos"]).sum() < 0:
        mesh = solid(pos, tri[:, ::-1], 60)
    # Rings of size 0 have triangles without area
    a, b, c = (mesh["pos"][mesh["tri"][:, i]] for i in range(3))
    mesh["tri"] = mesh["tri"][np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-9]
    return mesh


def polar(mesh):
    p = kit.unit(mesh["pos"])
    return np.degrees(np.arccos(np.clip(-p[:, 2], -1, 1))), np.arctan2(p[:, 1], p[:, 0])


def ball():
    m = cap(lambda j: R, [0, 20, 30, 40, 50, 60, 72, 86, 102, 122, 145, 180], 40)
    t, a = polar(m)
    k = mix(1.0, 0.45, smooth(34, 95, t)) * mix(0.86, 1.0, smooth(-0.9, 0.7, np.sin(a)))
    # Soft veins that come in from the corners
    vein = 1 - np.abs(fbm(np.stack([np.cos(a) * 2.6, np.sin(a) * 2.6, t * 0.02], -1), 3, 8) - 0.5) * 9
    red = np.clip(vein, 0, 1) * smooth(42, 62, t) * 0.5
    m["col"] = np.clip(k, 0, 1)[:, None] * mix(np.array([1.0, 0.985, 0.95]), np.array([1.0, 0.70, 0.66]), red[:, None])
    m["base"] = rgb("#fffaf0")
    return m


IRIS, PUPIL = 35.0, 13.0


def iris():
    angles = [0, 5, 10, PUPIL + 1.5, 17.5, 21, 24.5, 28, 31, 33.2, IRIS]
    m = cap(lambda j: R * mix(1.004, 1.012, math.sin(j / 10 * math.pi)), angles, 72)
    t, a = polar(m)
    u = np.clip((t - PUPIL) / (IRIS - PUPIL), 0, 1)
    fibre = fbm(np.stack([np.cos(a) * 7.5, np.sin(a) * 7.5, u * 0.9], -1), 3, 21)
    ray = np.abs(((a * 72 / (2 * math.pi)) % 2) - 1)
    k = mix(0.42, 0.86, smooth(0.32, 0.7, fibre * 0.75 + ray * 0.25))
    crown = np.exp(-((u - 0.2 - 0.12 * ray) / 0.13) ** 2)   # bright crown around the pupil
    k = np.clip(k + 0.55 * crown, 0, 1) * mix(1, 0.10, smooth(0.80, 1.0, u))
    k *= mix(0.45, 1, smooth(3, PUPIL + 2, t))              # seen when the pupil is narrow
    k *= mix(0.72, 1.12, smooth(0.9, -0.9, np.sin(a)))      # light gathers in the lower half
    warm = np.clip(crown * 1.1, 0, 1)[:, None]
    m["col"] = np.clip(k[:, None] * mix(np.array([0.62, 0.95, 1.0]), np.array([1.0, 0.92, 0.62]), warm), 0, 1)
    return m


def pupil():
    m = cap(lambda j: R * 1.022, [0, 7, PUPIL - 0.8, PUPIL], 40)
    t, _ = polar(m)
    m["col"] = mix(rgb("#05030c"), rgb("#1a0f38"), smooth(8, PUPIL, t)[:, None])
    return m


def shine():
    """Reflection of the light: stays where it is while the eye looks around"""
    items = []
    for x, y, rx, ry in ((0.30, 0.34, 0.115, 0.15), (-0.20, -0.22, 0.055, 0.065)):
        n = 20
        a = 2 * math.pi * np.arange(n) / n
        ring = np.column_stack([x + rx * np.cos(a) * 1.0 - ry * 0.35 * np.sin(a), y + ry * np.sin(a)])
        flat = np.concatenate([[[x, y]], ring])
        z = -np.sqrt(np.maximum(1.05 ** 2 - (flat ** 2).sum(1), 0))
        z[1:] += 0.012
        tri = [(0, 1 + (i + 1) % n, 1 + i) for i in range(n)]
        items.append(solid(np.column_stack([flat, z]) * R, tri, 180))
    return kit.join(items)


OPEN_T, OPEN_B = 46.0, 38.0   # how far the lids stand open in the file, degrees


def lid(sign):
    """A thick shell over the ball from its edge back over the top (or the bottom), with folds and a row of horny lashes"""
    start, end = (OPEN_T, 158.0) if sign > 0 else (OPEN_B, 150.0)
    rows, seg = 13, 33
    steps = np.array([0, 0.018, 0.05, 0.1, 0.16, 0.22, 0.29, 0.37, 0.46, 0.57, 0.7, 0.85, 1.0])

    def skin(j, i, inner):
        u = -1 + 2 * i / (seg - 1)                     # corner to corner
        s = steps[j]
        turn = math.radians(mix(start, end, s))
        side = math.cos(u * math.pi / 2)               # distance from the line through the corners
        across = math.sin(u * math.pi / 2)
        if inner:
            r = R * 1.035
        else:
            roll = 0.30 * math.exp(-((s - 0.045) / 0.05) ** 2) * (0.35 + 0.65 * side)
            fold = -0.20 * math.exp(-((s - 0.16 - 0.03 * u * u) / 0.028) ** 2) + 0.17 * math.exp(-((s - 0.23 - 0.03 * u * u) / 0.05) ** 2)
            fold += -0.15 * math.exp(-((s - 0.33 - 0.05 * u * u) / 0.03) ** 2) + 0.13 * math.exp(-((s - 0.41 - 0.05 * u * u) / 0.06) ** 2)
            brow = 0.55 * math.exp(-((s - 0.62) / 0.2) ** 2) * side ** 0.6 if sign > 0 else 0.25 * math.exp(-((s - 0.55) / 0.2) ** 2) * side
            r = R * 1.065 + 0.12 + roll + fold * side ** 0.5 + brow
            r *= mix(1, 1.0, side)
        # The corners run out into points
        wide = across * r * (1 + 0.13 * max(0, abs(across) - 0.72) / 0.28 * math.exp(-s * 5))
        # The hinge line lies in the middle; the shell keeps some thickness there
        near = max(side, 0.035 if inner else 0.075)
        return wide, sign * near * r * math.sin(turn), -near * r * math.cos(turn)

    outer, tri1 = grid(rows, seg, lambda j, i: skin(j, i, False), False)
    inner, tri2 = grid(rows, seg, lambda j, i: skin(j, i, True), False)
    n = rows * seg
    tri = [*tri1, *(tri2[:, ::-1] + n)]
    for i in range(seg - 1):                           # edge at the opening and at the back
        tri += [(i + 1, i, i + n), (i + 1, i + n, i + 1 + n)]
        a = (rows - 1) * seg + i
        tri += [(a, a + 1, a + 1 + n), (a, a + 1 + n, a + n)]
    for j in range(rows - 1):
        a, b = j * seg, (j + 1) * seg
        tri += [(a, b, b + n), (a, b + n, a + n)]
        a, b = a + seg - 1, b + seg - 1
        tri += [(b, a, a + n), (b, a + n, b + n)]
    pos, tri = np.concatenate([outer, inner]), np.array(tri)
    mesh = solid(pos, tri, 60)
    if kit.volume(mesh) < 0:
        mesh = solid(pos, tri[:, ::-1], 60)
    items = [mesh]
    if sign > 0:            # closes the corners, where both lids turn
        for x in (-1, 1):
            def drop(j, i):
                t, f = math.pi * j / 6, 2 * math.pi * i / 10
                long = 0.95 if math.cos(t) * x > 0 else 0.6
                return x * R * 1.1 + math.cos(t) * long, math.sin(t) * math.sin(f) * 0.62, math.sin(t) * math.cos(f) * 0.62
            p2, t2 = grid(7, 10, drop)
            blob = solid(p2, t2, 60)
            items.append(blob if kit.volume(blob) > 0 else solid(p2, t2[:, ::-1], 60))
            items[-1]["is_blob"] = True
    # Lashes: blunt horns that grow longer towards the middle
    count = 9 if sign > 0 else 7
    for k in range(count):
        u = mix(-0.74, 0.74, k / (count - 1))
        size = mix(0.75, 1.45, 1 - abs(u)) * (1 if sign > 0 else 0.6)
        turn = math.radians(start + 2.0)
        side, across = math.cos(u * math.pi / 2), math.sin(u * math.pi / 2)
        root = np.array([across * R * 1.12, sign * side * R * 1.12 * math.sin(turn), -side * R * 1.12 * math.cos(turn)])
        out = kit.unit(root * [1.25, 1.0, 1.0] + np.array([0, sign * 1.5, 0]))
        up = kit.unit(np.array([across * 0.5, sign * 1.0, 0.45]))
        way = kit.unit(np.cross(out, (1, 0, 0)))
        cross = kit.unit(np.cross(way, out))
        ring, sides = [], 7
        for t, w in ((-0.25, 1.0), (0.3, 0.86), (0.7, 0.5), (1.0, 0.07)):
            mid = root + out * size * t + up * size * 0.55 * max(t, 0) ** 2
            ring += [mid + (cross * math.cos(f) * 1.15 + way * math.sin(f)) * 0.30 * w * size ** 0.5 for f in 2 * math.pi * np.arange(sides) / sides]
        t2 = []
        for j in range(3):
            for i in range(sides):
                p, q, r, s = j * sides + i, j * sides + (i + 1) % sides, (j + 1) * sides + (i + 1) % sides, (j + 1) * sides + i
                t2 += [(p, q, r), (p, r, s)]
        t2 += [(0, i + 1, i) for i in range(1, sides - 1)] + [(3 * sides, 3 * sides + i, 3 * sides + i + 1) for i in range(1, sides - 1)]
        horn = solid(ring, np.array(t2), 50)
        if kit.volume(horn) < 0:
            horn = solid(ring, np.array(t2)[:, ::-1], 50)
        items.append(horn)
    return items


def eye():
    white = ball()
    parts = {"ball__white": white, "iris__glow": iris(), "pupil__glowdark": pupil(), "shine__glowlight": shine()}
    for sign, name in ((1, "lidT"), (-1, "lidB")):
        items = lid(sign)
        for number, m in enumerate(items):
            light_up(m, [items[0], white], foot=0.5 if sign > 0 else 0.42, top=0.92 if sign > 0 else 0.7, up=0.1 * sign, edge=0.2, shade=0.7,
                     reach=2.4, low=-5.8, high=6.5, spots=0.05)
            r = np.linalg.norm(m["pos"], axis=1)
            if m.get("is_blob"):
                m["col"] = m["col"] * 0.8
            elif number:    # horns: dark root, light tip
                base = m["pos"] - m["pos"].mean(0)
                far = smooth(R * 1.12, R * 1.36, r)
                m["col"] = np.clip(m["col"] * mix(0.55, 1.35, far)[:, None], 0, 1)
            else:           # wet, light line right at the edge
                turn = np.degrees(np.arctan2(sign * m["pos"][:, 1], -m["pos"][:, 2]))
                rim = smooth(4.5, 0.5, turn - (OPEN_T if sign > 0 else OPEN_B)) * (np.hypot(m["pos"][:, 1], m["pos"][:, 2]) > 0.8)
                m["col"] = np.clip(mix(m["col"], m["col"] * 0.35 + 0.62, rim[:, None]), 0, 1)
        whole = kit.join(items)
        whole["base"] = rgb("#8e86b8")
        parts[f"{name}__skin"] = whole
    return parts


def hand_r():
    """Mirror image of w_hand"""
    import paint
    parts = paint.paint("w_hand", kit.sculta(kit.HERE / "w_hand.sculta", kit.HERE / "build/.hi/w_hand_r.glb"))
    for m in parts.values():
        m["pos"], m["nrm"], m["tri"] = m["pos"] * [-1, 1, 1], m["nrm"] * [-1, 1, 1], m["tri"][:, ::-1]
    # Joints for pack.py
    rows = ["#@joints only: written by giants.py, mirror image of w_hand (Sculta axes)"]
    for line in (kit.HERE / "w_hand.sculta").read_text(encoding="utf-8").splitlines():
        if line.startswith("#@joint "):
            word, part, x, *rest = line.split()
            rows.append(" ".join([word, part, f"{-float(x):g}", *rest]))
    (kit.HERE / "w_hand_r.sculta").write_text("\n".join(rows) + "\n", encoding="utf-8", newline="\n")
    return parts


MODELS = {"w_eye": eye, "w_hand_r": hand_r}
