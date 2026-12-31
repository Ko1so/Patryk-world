"""How every Sculta model of the kit is painted. Recipes: "slot" or "part__slot" -> settings of kit.light_up."""
import numpy as np

import kit
from kit import light_up


def slot_of(name):
    return name.split("__")[-1]


def default(parts, ignore=("glow", "glass"), **how):
    """One light for the whole model: every part throws shadow on every other"""
    solids = [m for n, m in parts.items() if not slot_of(n).startswith(ignore)]
    every = np.concatenate([m["pos"] for m in solids])
    how = {"low": every[:, 1].min(), "high": every[:, 1].max(), **how}
    for name, m in parts.items():
        if slot_of(name).startswith(ignore):
            m["col"] = np.ones((len(m["pos"]), 3))
        else:
            light_up(m, solids, **how)
    return parts


def same_base(parts, main="skin", room=0.80):
    """One base colour for all slots, that of the main slot: a tint in the game then takes over the whole model, and what is
    lighter than the skin (nails, suckers) stays lighter"""
    base = np.minimum(1, next(m["base"] for n, m in parts.items() if slot_of(n) == main) / room)
    for m in parts.values():
        m["col"], m["base"] = np.clip(m["col"] * m["base"] / base, 0, 1), base
    return parts


def tentacle(parts):
    """Every segment alone: the inside of a joint would else show as a dark cut when it bends"""
    for name, m in parts.items():
        own = [p for n, p in parts.items() if n.split("__")[0] == name.split("__")[0]]
        light_up(m, own, foot=0.55, top=0.95, low=0, high=17, up=0.05, edge=0.18, shade=0.5, reach=1.1, spots=0.06, grain=1.2)
        belly = kit.smooth(-0.2, 0.9, -m["nrm"][:, 2])
        k = kit.mix(0.8, 1.12, belly) if slot_of(name) == "skin" else 1.0 + 0.0 * belly
        m["col"] = np.clip(m["col"] * k[:, None], 0, 1)
    return same_base(parts)


RECIPES = {
    "w_dummy": lambda p: default(p, foot=0.72, up=0.06, edge=0.1, shade=0.35, spots=0.0),
    "w_hand": lambda p: same_base(default(p, foot=0.55, top=0.98, up=0.06, edge=0.16, shade=0.45, reach=1.6, spots=0.05)),
    "w_tentacle": tentacle,
    "w_crystals": lambda p: default(p, foot=0.22, top=1.0, up=0.1, edge=0.16, shade=0.35, spots=0.03, facet=0.13, narrow=0.14,
                                    cool=(0.55, 0.66, 1.0), warm=(1.0, 1.0, 1.0), curve=0.7),
    "w_rocks": lambda p: default(p, foot=0.36, top=0.86, up=0.22, edge=0.1, shade=0.6, ground=0, spots=0.05, facet=0.06, narrow=0.13),
    "w_spire": lambda p: default(p, foot=0.28, top=0.92, up=0.2, edge=0.12, shade=0.5, ground=0, spots=0.05, facet=0.09, narrow=0.12),
    "w_grass": lambda p: default(p, foot=0.3, top=1.0, up=0.0, edge=0.0, shade=0.2, spots=0.02, cool=(0.55, 0.85, 0.8),
                                 warm=(1.0, 1.0, 0.8), curve=0.8),
}


def plant(parts, wood=0.62, **how):
    """Leaves in the light, wood darker: so one tint for the whole tree still leaves two tones"""
    how = {"foot": 0.42, "top": 1.0, "up": 0.24, "edge": 0.12, "shade": 0.62, "ground": 0, "spots": 0.06,
           "cool": (0.62, 0.86, 0.95), "warm": (1.0, 0.99, 0.86), **how}
    leaves = [m for n, m in parts.items() if slot_of(n) == "leaf"]
    if leaves:
        low = min(m["pos"][:, 1].min() for m in leaves)
        for m in leaves:
            light_up(m, list(parts.values()), low=low, **how)
    for name, m in parts.items():
        if slot_of(name) != "leaf":
            light_up(m, list(parts.values()), foot=0.6, top=1.0, up=0.08, edge=0.15, shade=0.5, ground=0, spots=0.1)
            m["col"] = m["col"] * wood
    return parts


RECIPES |= {
    "w_tree_round": plant,
    "w_palm": lambda p: plant(p, wood=0.74, foot=0.62, up=0.16, edge=0.2, shade=0.45),
    "w_tree_bare": lambda p: default(p, foot=0.42, top=0.95, up=0.1, edge=0.1, shade=0.45, ground=0, spots=0.1),
    "w_cloudbank": lambda p: default(p, foot=0.46, top=0.98, up=0.30, edge=0.16, shade=0.6, spots=0.03, curve=0.7,
                                     cool=(0.70, 0.80, 1.0), warm=(1.0, 0.99, 0.95)),
    "w_column": lambda p: default(p, foot=0.55, top=0.96, up=0.16, edge=0.12, shade=0.6, ground=0, spots=0.08, facet=0.03, narrow=0.1),
    "w_arch": lambda p: default(p, foot=0.48, top=0.94, up=0.16, edge=0.12, shade=0.6, ground=0, spots=0.08, facet=0.07, narrow=0.14),
}


def tower(parts):
    import land
    return land.windows(default(parts, foot=0.34, top=0.9, up=0.16, edge=0.14, shade=0.5, ground=0, spots=0.03))


RECIPES |= {
    "w_tower": tower,
    "w_gear": lambda p: default(p, foot=0.55, top=1.0, up=0.10, edge=0.16, shade=0.55, reach=2.2, spots=0.05, facet=0.04, narrow=0.2),
    "w_island": lambda p: island(p),
}


def island(parts):
    import land
    parts = {**parts, "grass__grass": land.meadow()}
    solids = list(parts.values())
    light_up(parts["rock__rock"], solids, foot=0.24, top=0.80, up=0.12, edge=0.12, shade=0.5, spots=0.06, facet=0.09, narrow=0.13)
    light_up(parts["grass__grass"], solids, foot=0.42, top=1.0, up=0.10, edge=0.12, shade=0.25, low=-2.0, high=0.0, spots=0.10, grain=1.4,
             cool=(0.55, 0.88, 0.85), warm=(1, 1, 0.84))
    return parts


def paint(name, parts):
    return RECIPES.get(name, default)(parts)
