"""Step 1 of the memory cards: builds every remembered scene in Blender and
saves what the printing step needs.

    /opt/pyenv/bin/python tools/people/sculpt.py <people folder>
    bash tools/blender/blender.sh tools/ui/memories.py -- --out DIR [--people <people folder>] [--only a,b] [--size 1320]
    python3 tools/ui/print_memories.py DIR

--people is needed once: it makes light copies of the sculpts in DIR/people.blend.
"""
import argparse
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import memory_kit as K  # noqa: E402
from memory_kit import Scene  # noqa: E402

NIGHT = "2b3a57"
SCENES = {}


def scene(f):
    SCENES[f.__name__] = f
    return f


def dress(s, skin="skin", cloth="cloth", second="second", **more):
    """The usual inks of a person: skin, dress, the second colour, eyes, jewels."""
    c = dict(line=0.8)
    a, b = s.ink(cloth, axis=(0.2, 0.1, 1.0)), s.ink(second, axis=(0.5, 0.0, 1.0))
    skin_i = s.ink(skin, axis=(0.15, 0.3, 1.0), **c)
    dark, eye = s.ink("key", "flat"), s.ink("key", "eye")
    a0, b0 = [[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in (s.info["inks"][skin], "243046")]
    s.info["inks"]["lid"] = "".join("%02x" % round(p * 0.70 + q * 0.30) for p, q in zip(a0, b0))
    out = {"": a, "Head": skin_i, "Arm": skin_i, "Lid": s.ink("lid", axis=(0.15, 0.3, 1.0), line=0.0), "Eye": eye, "Small": eye, "Coat": a, "Tunic": a, "Dress": a, "Cape": b, "Collar": b, "Apron": b, "Yoke": b, "Shawl": b, "Scarf": b,
           "Belt": b, "Wrap": b, "Sleeve": a, "Cord": dark, "String": dark, "Stone": s.ink("lamp", "flat"), "Word": s.ink("lamp", "flat"), "Pin": s.ink("lamp", "flat"), "Buckle": s.ink("lamp", "flat"), "Tool": dark}
    out.update(more)
    return out


# --- the good days ---------------------------------------------------------------------------------

@scene
def su_canlari(s):
    """The well with seven bells: grandmother hears which one rings; the child has the wrong jug."""
    s.info["inks"] = {"sky": "e2b25c", "far": "c98a4b", "hill": "7f8f63", "stone": "a88f86", "water": "4f8791", "bell": "d9a441", "skin": "8d6fb8", "cloth": "3f7a80", "second": "c4633b", "wood": "7a4a38", "jug": "bb5a35", "jug2": "3f7a80", "lamp": "e9c46a", "ground": "d8b98a"}
    ground = s.ink("ground", "wrap", axis=(0.05, 1.0, 0.0), lift=0.12)
    s.land(lambda x, y: 0.10 * math.sin(x * 0.9 + 1) + 0.02 * y, (-9, 9), (-4, 14), ground)
    far = s.ink("hill", axis=(0.0, 0.3, 1.0))
    s.land(lambda x, y: -1.0 + 3.6 * math.exp(-((x + 5.5) / 4.2) ** 2) * min(1, max(0, (y - 12) / 4)) + 2.4 * math.exp(-((x - 7.5) / 3.8) ** 2) * min(1, max(0, (y - 12) / 4)), (-22, 22), (11, 24), far)
    wall, dark = s.ink("far", axis=(0, 0, 1)), s.ink("key", "flat")
    for x, y, r, h, seed in ((-7.0, 12.5, 1.3, 1.7, 1), (-4.6, 13.5, 1.0, 1.4, 2), (6.4, 13.0, 1.25, 1.6, 3), (8.8, 14.0, 1.0, 1.3, 4)):
        z = 0.9 if x < 0 else 0.55
        s.house((x, y, z), r, h, wall, dark, windows=[(-14, h * 0.62, 0.17), (30, h * 0.6, 0.15)], seed=seed)
    # the well
    well = s.ink("stone", axis=(0, 0, 1), centre=None)
    s.stones(0.90, 3, (0.26, 0.21), well, (0.25, 1.6, 0.04), n=15)
    s.lathe([(0.82, 0.55), (0.4, 0.53), (1e-4, 0.525)], s.ink("water", "ring", axis=(0, 0, 1), centre=(0.25, 1.6, 0.6)), (0.25, 1.6, 0.0))
    s.lathe([(0.74, 0.63), (1.08, 0.63), (1.10, 0.68), (1.08, 0.72), (0.74, 0.72), (0.72, 0.68), (0.74, 0.63)], well, (0.25, 1.6, 0.04), wob=0.008)
    # the arch with seven bells
    wood = s.ink("wood", axis=(1.0, 0, 0.4))
    n = 24
    arch = [(0.25 + 1.75 * math.cos(math.pi * i / n), 1.6, 0.9 + 2.15 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    s.tube([(arch[0][0] + 0.02, 1.6, -0.1)] + arch + [(arch[-1][0] - 0.02, 1.6, -0.1)], 0.10, wood)
    beam = [(-1.42 + 3.34 * i / 8, 1.6, 2.12 + 0.05 * math.sin(math.pi * i / 8)) for i in range(9)]
    s.tube(beam, 0.055, wood)
    sizes = [0.23, 0.20, 0.175, 0.255, 0.15, 0.21, 0.13]
    for i, r in enumerate(sizes):
        x = -1.02 + i * 0.425
        s.bell(r * 1.0, s.ink("bell", axis=(0, 0, 1)), (x, 1.6, 2.12))
    # grandmother, listening; the child, hopeful, with the wrong jug
    s.person("zab", (-1.36, 0.30), 26, 1.46, {"hips": (4, 0, 0), "chest": (9, 4, -3), "neck": (0, 6, -6), "head": (-7, 6, -13), "arm_l": (-52, 0, -30), "fore_l": (-96, 10, 0), "arm_r": (-8, 0, 6), "fore_r": (-34, -34, 0)},
             dress(s, cloth="cloth", second="second"), shut=1.0)
    s.jug(1.05, s.ink("jug", axis=(0, 0, 1)), (-0.62, -0.22, 0.02), (0, 0, 20), 0)
    s.jug(0.95, s.ink("bell", axis=(0, 0, 1)), (-2.02, -0.25, 0.0), (0, 0, -12), 2)
    kid = s.person("zab", (1.66, 0.10), -30, 1.06, {"chest": (-3, 0, 0), "neck": (-2, -6, 0), "head": (-6, -12, 7), "arm_r": (-30, 0, 12), "fore_r": (-46, -14, 0), "arm_l": (-30, 0, -12), "fore_l": (-46, 14, 0)},
                   dress(s, cloth="second", second="cloth"), head=1.12)
    a, b = s.grip(kid, "hand_l"), s.grip(kid, "hand_r")
    c = (a + b) / 2
    s.jug(0.62, s.ink("jug2", axis=(0, 0, 1)), (c.x, c.y - 0.02, c.z - 0.24), (0, 0, 10), 1)
    s.sun((-0.55, -0.62, 0.62), 3.0)
    s.camera((0.15, -5.3, 1.75), (0.15, 1.2, 1.36), 42)
    s.info["sky"] = {"kind": "rings", "ink": "sky", "centre": s.to_picture((-1.02 + 3 * 0.425, 1.6, 1.72)), "step": 0.052, "reach": 0.52}


@scene
def sari_kapi(s):
    """Mother paints the yellow door again; the child holds the pot."""
    s.info["inks"] = {"wall": "4f8f8c", "door": "ecb52e", "skin": "8d6fb8", "cloth": "b8502f", "second": "2f4a6d", "step": "cdb68e", "pot": "8a4a32", "leaf": "5f7d4d", "lamp": "f2d27a", "rim": "e6d3ac", "wood": "7a4a38", "shade": "2f6a6b"}
    wall = s.ink("wall", axis=(0.06, 0, 1.0), lift=0.05)
    rim = s.ink("rim", axis=(0, 0, 1), line=0.6)
    s.slab([(-5, -0.45), (5, -0.45), (5, 5), (-5, 5)], 0.3, wall, (0, 0.15, 0), holes=[s.arch(1.42, 2.34)])
    # many coats of paint: the door is thick, its edges are rounded steps
    for i, (w, h, y) in enumerate(((1.40, 2.32, 0.02), (1.30, 2.24, -0.035), (1.18, 2.14, -0.085))):
        s.slab(s.arch(w, h), 0.10, s.ink("door", axis=(1.0, 0.0, 0.05), lift=0.08), (0, y, 0.0), bevel=0.028)
    s.slab(s.arch(1.78, 2.56), 0.12, rim, (0, -0.02, 0), holes=[s.arch(1.44, 2.36)], bevel=0.035)
    s.ball(0.062, s.ink("wood", "flat"), (0.42, -0.19, 1.02))
    s.lathe([(1e-5, 0), (0.085, 0.0), (0.085, 0.02), (1e-5, 0.02)], s.ink("wood", "flat"), (0.42, -0.135, 1.02), rot=(90, 0, 0))
    # two steps, a round window, pots, washing
    st = s.ink("step", axis=(0.0, 1.0, 0.1), lift=0.1)
    s.box((2.5, 0.95, 0.18), st, (0, -0.42, -0.09), bevel=0.05)
    s.box((3.3, 1.5, 0.18), st, (0, -0.72, -0.27), bevel=0.05)
    s.box((14, 6, 0.1), st, (0, -3.0, -0.41), bevel=0.0)
    s.hole((0, 0, 0), 0.0, 0, 0, 0.001, s.ink("key", "flat"), rim)
    s.cyl(0.40, 0.06, s.ink("key", "flat"), (2.05, 0.03, 1.72), rot=(90, 0, 0))
    s.tube([(2.05 + 0.43 * math.cos(i * math.tau / 20), -0.06, 1.72 + 0.43 * math.sin(i * math.tau / 20)) for i in range(20)], 0.06, rim, closed=True)
    s.tube([(1.65, -0.06, 1.72), (2.45, -0.06, 1.72)], 0.022, rim)
    s.tube([(2.05, -0.06, 1.32), (2.05, -0.06, 2.12)], 0.022, rim)
    s.box((1.05, 0.28, 0.09), rim, (2.05, -0.14, 1.22), bevel=0.03)
    leaf = s.ink("leaf", axis=(0.3, 0, 1))
    pot = s.ink("pot", axis=(0, 0, 1))
    for x, y, z, k in ((1.80, -0.17, 1.27, 0.42), (2.24, -0.17, 1.27, 0.5), (-1.55, -0.55, 0.0, 1.15), (1.62, -0.62, 0.0, 0.95)):
        s.lathe([(1e-5, 0), (0.13 * k, 0), (0.20 * k, 0.26 * k), (0.22 * k, 0.26 * k), (0.22 * k, 0.32 * k), (0.17 * k, 0.32 * k), (0.16 * k, 0.24 * k)], pot, (x, y, z))
        for i in range(11):
            a = i * 2.4
            r = 0.30 * k * (0.7 + 0.3 * ((i * 5) % 3) / 2)
            s.ball(0.5, leaf, (x + r * 0.62 * math.cos(a), y + r * 0.5 * math.sin(a), z + 0.32 * k + 0.30 * k * (0.7 + 0.5 * ((i * 3) % 4) / 3)), (0.34 * k, 0.20 * k, 0.10 * k), (18 * math.sin(a), -48 * math.cos(a), math.degrees(a)), sub=3)
    # mother with the brush high, child with the pot
    mum = s.person("zib", (-0.86, -1.02), 98, 1.0, {"hips": (0, 0, 0), "chest": (-3, -8, 0), "neck": (-5, -10, 0), "head": (-8, -12, 0), "arm_r": (-122, 0, 16), "fore_r": (-12, 0, 0), "hand_r": (-10, 0, 0), "arm_l": (4, 0, -8), "fore_l": (-24, 30, 0)},
                   dress(s, cloth="cloth", second="second"))
    g = s.grip(mum, "hand_r", (0, -0.10, 0.02))
    s.tube([tuple(g + K.Vector((-0.02, -0.03, -0.10))), tuple(g + K.Vector((0.05, 0.10, 0.12)))], 0.017, s.ink("wood", "flat"))
    s.box((0.15, 0.06, 0.13), s.ink("door", "flat"), tuple(g + K.Vector((0.075, 0.15, 0.20))), (-28, 18, 0), 0.02)
    kid = s.person("zab", (0.98, -1.28), -58, 0.92, {"chest": (-4, 0, 0), "neck": (-6, -4, 0), "head": (-13, -8, 5), "arm_r": (-30, 0, 12), "fore_r": (-52, -16, 0), "arm_l": (-30, 0, -12), "fore_l": (-52, 16, 0)},
                   dress(s, cloth="leaf", second="door"), head=1.12)
    c = (s.grip(kid, "hand_l") + s.grip(kid, "hand_r")) / 2
    s.lathe([(1e-5, 0), (0.105, 0), (0.125, 0.17), (0.105, 0.17), (0.095, 0.12), (1e-5, 0.12)], pot, (c.x, c.y + 0.02, c.z - 0.10))
    s.lathe([(1e-5, 0.13), (0.10, 0.128)], s.ink("door", "flat"), (c.x, c.y + 0.02, c.z - 0.10))
    s.sun((-0.62, -0.60, 0.72), 3.2)
    s.camera((0.42, -6.1, 1.42), (0.28, 0.0, 1.20), 38)


@scene
def goge(s):
    """The last night: every stone that holds a memory is thrown to the sky."""
    s.info["inks"] = {"night": NIGHT, "glow": "f0c25a", "skin": "8d6fb8", "cloth": "3d5573", "second": "5f4a80", "hill": "1f2b43", "lamp": "ffe3a0", "trail": "9a7fc4", "far": "3c4f74"}
    hill = s.ink("hill", axis=(0.1, 0.4, 1.0), line=0.5)
    s.land(lambda x, y: 0.75 * math.exp(-(x / 4.2) ** 2) * math.exp(-((y - 1.5) / 3.0) ** 2) + 0.05 * math.sin(2 * x), (-12, 12), (-5, 12), hill)
    far = s.ink("far", axis=(0, 0, 1), line=0.5)
    s.land(lambda x, y: -1.4 + 1.9 * math.exp(-((x + 7) / 4.0) ** 2) + 1.3 * math.exp(-((x - 8) / 4.5) ** 2) + 0.12 * math.sin(3 * x), (-24, 24), (18, 24), far, (180, 12))
    up = {"arm_l": (-152, 0, -10), "arm_r": (-152, 0, 10), "fore_l": (-16, 0, 0), "fore_r": (-16, 0, 0), "chest": (-10, 0, 0), "neck": (-14, 0, 0), "head": (-26, 0, 0)}
    one = {"arm_r": (-158, 0, 6), "fore_r": (-10, 0, 0), "arm_l": (6, 0, -8), "fore_l": (-34, 30, 0), "chest": (-9, 0, -5), "neck": (-13, 0, 0), "head": (-26, 6, 0)}
    look = {"arm_l": (-30, 0, 4), "arm_r": (-30, 0, -4), "fore_l": (-88, 34, 0), "fore_r": (-88, -34, 0), "chest": (-6, 0, 0), "neck": (-16, 0, 0), "head": (-26, 0, 0)}
    crowd = [("zib", -1.75, 1.2, 172, 1.0, up), ("zab", -1.15, 0.65, 190, 1.0, one), ("zub", 0.42, 1.65, 182, 1.02, up), ("zab", 0.98, 0.75, 165, 0.80, up), ("zib", 1.72, 1.45, 196, 0.97, one), ("zab", 2.62, 1.1, 200, 1.12, look), ("zub", -2.95, 1.5, 160, 0.95, look),
             ("zab", -0.40, 2.6, 180, 1.1, up), ("zib", 0.95, 2.9, 180, 0.98, up), ("zab", -2.2, 2.7, 176, 1.05, one), ("zib", 3.5, 2.6, 200, 0.95, up), ("zab", -3.9, 2.6, 160, 1.0, up)]
    hold = {"arm_l": (-22, 0, 2), "arm_r": (-22, 0, -2), "fore_l": (-46, 26, 0), "fore_r": (-46, -26, 0), "chest": (0, 0, 0), "neck": (0, 0, 0), "head": (-4, -4, 6)}
    kid = s.person("zab", (-0.52, -1.35, 0.42), 10, 1.0, hold, dress(s, cloth="cloth", second="second"), head=1.12)
    c = (s.grip(kid, "hand_l") + s.grip(kid, "hand_r")) / 2
    s.ball(0.062, s.ink("lamp", "flat", emit=6.0), (c.x, c.y - 0.03, c.z + 0.05), (1, 1, 1.2), sub=3)
    s.lamp((c.x, c.y - 0.16, c.z + 0.10), 5.5, 0.05)
    for i, (pid, x, y, f, k, pose) in enumerate(crowd):
        z = 0.75 * math.exp(-(x / 4.2) ** 2) * math.exp(-((y - 1.5) / 3.0) ** 2)
        s.person(pid, (x, y, z - 0.03), f, k, pose, dress(s, cloth="cloth" if i % 2 else "second", second="second" if i % 2 else "cloth"))
    # the stones go up on curved paths
    trails = []
    rnd = s.rnd
    glow = s.ink("lamp", "flat", emit=6.0)
    for i in range(17):
        x0, y0 = crowd[i % 7][1] + rnd.uniform(-0.2, 0.2), crowd[i % 7][2]
        h = rnd.uniform(2.9, 6.6)
        dx = rnd.uniform(-0.5, 0.5) + x0 * 0.25 * (h / 5)
        p = (x0 + dx, y0 + 0.6, 0.6 + h)
        s.ball(0.060 + 0.018 * rnd.random(), glow, p, (1, 1, 1.25), (rnd.uniform(-20, 20), rnd.uniform(-30, 30), 0), 2)
        path = [(x0 + dx * (t ** 1.4), y0 + 0.6 * t, 2.2 + (p[2] - 2.2) * t) for t in [j / 10 for j in range(11)]]
        trails.append([[*q] for q in path])
        if i < 7:
            s.lamp(p, 26, 0.05)
    s.sun((0.25, 0.75, 0.55), 0.35)
    s.lamp((0.2, 0.6, 3.6), 120, 0.5)
    s.camera((0.1, -6.2, 1.35), (0.15, 1.6, 2.85), 46)
    s.info["sky"] = {"kind": "night", "ink": "night", "stars": 150, "seed": 5, "trails": [[s.to_picture(q) for q in t] for t in trails], "trail_ink": "glow"}

# --- the other good days -------------------------------------------------------------------------------

@scene
def teras(s):
    """Lunch on the highest step: little harvest, much view, everybody comes."""
    s.info["inks"] = {"sky": "e8bd6a", "field": "9aa45a", "wall": "7b5a4a", "far": "6f8f86", "farwall": "4f6e70", "skin": "8d6fb8", "cloth": "b9552f", "second": "2f5f73", "wood": "9a5f38", "cloth2": "e6cf9a", "lamp": "f0cf73", "bowl": "3f7a80", "leaf": "55713f", "house": "d59a5c", "bread": "c98a4b"}
    side = s.ink("farwall", axis=(0.0, 0.0, 1.0), line=0.5)
    hills = lambda x, y: -4.2 + 0.19 * (y - 5.0) + 8.2 * math.exp(-((x + 3.0) / 8.0) ** 2 - ((y - 28.0) / 9.5) ** 2) + 6.0 * math.exp(-((x - 13.0) / 6.0) ** 2 - ((y - 25.0) / 8.5) ** 2) + 5.0 * math.exp(-((x + 16.5) / 5.5) ** 2 - ((y - 23.0) / 8.5) ** 2) + 0.35 * math.sin(x * 0.34 + 0.21 * y)
    s.steps(hills, (-26, 26), (5, 30), 0.58, s.ink("far", "wrap", axis=(0.0, 1.0, 0.4), lift=0.14), side, (420, 260))
    dark = s.ink("key", "flat")
    for x, y, r, seed in ((-4.6, 19.5, 0.66, 1), (-2.5, 21.5, 0.56, 2), (2.6, 20.6, 0.62, 3), (9.6, 19.0, 0.66, 4), (-10.5, 18.0, 0.66, 6), (-6.8, 14.2, 0.62, 7), (5.2, 14.8, 0.60, 8)):
        z = (math.floor(hills(x, y) / 0.58)) * 0.58 - 0.08
        s.house((x, y, z), r, r * 1.15, s.ink("house", axis=(0, 0, 1)), dark, windows=[(-10, r * 0.7, 0.13)], seed=seed, chimney=False)
    # the top step, its edge wall, and the long table
    top = s.ink("field", axis=(0.05, 1.0, 0.0), lift=0.10)
    s.box((14, 6.0, 0.4), top, (0, 0.6, -0.2), bevel=0.0)
    for i in range(19):
        s.box((0.70, 0.34, 0.26 + 0.05 * (i % 3)), s.ink("wall", axis=(0.1, 0, 1)), (-6.3 + i * 0.72, 3.55, 0.12), (0, 0, s.rnd.uniform(-5, 5)), 0.06, 2, 0.03)
    s.box((3.7, 0.92, 0.07), s.ink("wood", axis=(0, 1.0, 0.2)), (0, 0.55, 0.62), bevel=0.02)
    s.box((1.5, 1.0, 0.012), s.ink("cloth2", axis=(1, 0, 0), line=0.5), (0.1, 0.55, 0.663), (0, 0, 2), 0.004)
    for sx in (-1.5, 1.5):
        s.box((0.12, 0.7, 0.6), s.ink("wood", axis=(0, 0.2, 1)), (sx, 0.55, 0.30), bevel=0.02)
    bowl = [(1e-5, 0), (0.06, 0), (0.13, 0.055), (0.15, 0.085), (0.14, 0.085), (0.11, 0.05), (1e-5, 0.03)]
    for i, x in enumerate((-1.45, -0.85, -0.2, 0.45, 1.05, 1.55)):
        s.lathe(bowl, s.ink("bowl" if i % 2 else "lamp", axis=(0, 0, 1)), (x, 0.36 + 0.26 * (i % 2), 0.655), 36)
    for x, y in ((-0.5, 0.62), (0.75, 0.35), (-1.15, 0.7)):
        s.ball(0.15, s.ink("bread", axis=(1, 0.3, 0)), (x, y, 0.70), (1.15, 0.9, 0.42), sub=4)
    s.jug(0.62, s.ink("bowl", axis=(0, 0, 1)), (0.10, 0.72, 0.665), kind=0)
    eat = {"arm_l": (-26, 0, -4), "arm_r": (-34, 0, 6), "fore_l": (-34, 26, 0), "fore_r": (-46, -26, 0)}
    who = [("zub", -1.42, 1.28, 8, 0.96, 0.26, {"head": (6, 10, 4)}, "second", "lamp"), ("zab", -0.72, 1.18, -6, 1.02, -0.02, {"head": (-4, -14, -5)}, "cloth", "cloth2"), ("zib", 0.02, 1.30, 4, 0.94, 0.36, {"head": (6, 16, 4)}, "bowl", "cloth"),
           ("zab", 0.72, 1.18, -4, 0.90, -0.06, {"head": (-7, -18, 6)}, "lamp", "second"), ("zib", 1.42, 1.30, -14, 0.96, 0.36, {"head": (4, -20, -4)}, "cloth", "second")]
    for pid, x, y, f, k, sink, more, a, b in who:
        s.person(pid, (x, y, 0), f, k, {**eat, **more}, dress(s, cloth=a, second=b), sink=sink)
    s.person("zub", (-2.22, 0.46, 0), 70, 0.92, {**eat, "arm_l": (-70, 0, -8), "fore_l": (-20, 10, 0), "head": (4, -6, 0)}, dress(s, cloth="bowl", second="cloth2"), sink=0.26)
    s.person("zab", (2.16, 0.32, 0), -66, 0.98, {**eat, "head": (-4, 10, 0)}, dress(s, cloth="leaf", second="lamp"))
    leaf = s.ink("leaf", axis=(0.3, 0, 1))
    s.tree((-2.95, 3.0, 0), 1.30, leaf, s.ink("wall", axis=(0.2, 0, 1)), 4)
    s.sun((0.60, -0.50, 0.66), 3.2)
    s.camera((0.0, -5.6, 2.25), (0.0, 1.7, 1.42), 42)
    s.info["sky"] = {"kind": "rays", "ink": "sky", "centre": [0.79, 0.13], "sun": 0.055, "count": 58}


@scene
def uc_isik(s):
    """The night of three lights: neighbours give back what they borrowed."""
    s.info["inks"] = {"night": "2c3f63", "wall": "4c4470", "rim": "b08a5c", "skin": "9a7cc6", "cloth": "3f7a80", "second": "c4633b", "lamp": "ffdf8f", "bowl": "d9a441", "floor": "6a4a4e", "cloth2": "8a4a5c", "wood": "7a4a38"}
    wall = s.ink("wall", axis=(0, 0, 1), line=0.8)
    c, r = (0.0, 2.0, 1.86), 1.40
    s.slab([(-6, -0.2), (6, -0.2), (6, 5), (-6, 5)], 0.36, wall, (0, 2.0, 0), holes=[[(c[0] + r * math.cos(i * math.tau / 72), c[2] + r * math.sin(i * math.tau / 72)) for i in range(72)]], bevel=0.05)
    rim = s.ink("rim", "wrap", axis=(0.4, 0, 1))
    s.tube([(c[0] + (r + 0.05) * math.cos(i * math.tau / 40), 1.78, c[2] + (r + 0.05) * math.sin(i * math.tau / 40)) for i in range(40)], 0.10, rim, closed=True)
    s.box((3.6, 0.55, 0.12), rim, (0, 1.70, 0.40), bevel=0.04)
    s.box((14, 9, 0.1), s.ink("floor", axis=(0.0, 1.0, 0.0)), (0, -1.0, -0.05), bevel=0)
    # things that go home tonight, on the sill
    glow = s.ink("lamp", "flat", emit=5.0)

    def lantern(x, y, z, k=1.0, e=20):
        for q in range(4):
            a = q * math.tau / 4 + 0.6
            s.tube([(x + 0.085 * k * math.cos(a), y + 0.085 * k * math.sin(a), z + 0.02), (x + 0.085 * k * math.cos(a), y + 0.085 * k * math.sin(a), z + 0.25 * k)], 0.009 * k, s.ink("key", "flat"))
        s.ball(0.072 * k, glow, (x, y, z + 0.125 * k), (1, 1, 1.35), sub=3)
        s.lathe([(1e-5, 0), (0.11 * k, 0), (0.11 * k, 0.02 * k), (1e-5, 0.02 * k)], rim, (x, y, z), 28)
        s.lathe([(0.115 * k, 0.24 * k), (0.03 * k, 0.33 * k), (1e-5, 0.34 * k)], rim, (x, y, z), 28)
        s.lamp((x, y - 0.16, z + 0.22 * k), e, 0.06)
    lantern(-1.30, 1.62, 0.46, 1.0, 16)
    lantern(1.36, 1.62, 0.46, 1.0, 16)
    s.jug(0.55, s.ink("second", axis=(0, 0, 1)), (0.86, 1.62, 0.46), kind=1)
    s.lathe([(1e-5, 0), (0.09, 0), (0.17, 0.07), (0.19, 0.12), (0.17, 0.12), (1e-5, 0.05)], s.ink("bowl", axis=(0, 0, 1)), (-0.82, 1.60, 0.46))
    # two neighbours, a bowl between them; a child counts the moons
    give = {"arm_l": (-46, 0, 2), "arm_r": (-46, 0, -2), "fore_l": (-24, 20, 0), "fore_r": (-24, -20, 0), "chest": (6, 0, 0), "neck": (4, 0, 0)}
    a = s.person("zib", (-1.02, 0.42), 72, 0.98, {**give, "head": (6, -20, -4)}, dress(s, cloth="cloth", second="bowl"))
    s.person("zub", (1.12, 0.46), -70, 1.0, {**give, "head": (0, 20, 4)}, dress(s, cloth="second", second="cloth2"))
    g = (s.grip(a, "hand_l") + s.grip(a, "hand_r")) / 2
    s.lathe([(1e-5, 0), (0.10, 0), (0.20, 0.09), (0.225, 0.15), (0.20, 0.15), (1e-5, 0.07)], s.ink("bowl", axis=(0, 0, 1)), (g.x + 0.03, g.y, g.z + 0.01))
    for i in range(5):
        q = i * math.tau / 5
        s.ball(0.062, s.ink("second", axis=(0, 0, 1)), (g.x + 0.03 + 0.085 * math.cos(q), g.y + 0.085 * math.sin(q), g.z + 0.16), sub=3)
    s.person("zab", (0.20, 1.10), 168, 0.98, {"arm_l": (-128, 0, -34), "fore_l": (-12, 0, 0), "hand_l": (-6, 0, 0), "neck": (-8, 0, 0), "head": (-16, 6, -5)}, dress(s, cloth="cloth2", second="lamp"), head=1.1)
    lantern(-0.10, 0.10, 0.0, 1.25, 46)
    s.lamp((0.0, -2.2, 2.6), 60, 0.6)
    s.camera((0.0, -4.7, 1.62), (0.0, 1.0, 1.42), 42)
    m = [s.to_picture(q) for q in ((-0.62, 2.0, 2.30), (0.24, 2.0, 2.72), (0.70, 2.0, 1.92))]
    s.info["sky"] = {"kind": "night", "ink": "night", "stars": 260, "seed": 3, "pole": [0.5, 0.4], "moons": [[*m[0], 0.082, -0.75, -0.55], [*m[1], 0.047, -0.75, -0.55], [*m[2], 0.062, -0.75, -0.55]]}


@scene
def ekmek_tasi(s):
    """Bread on the hot stone; the hollow of three generations in its middle."""
    s.info["inks"] = {"floor": "a9714c", "stone": "7d6f78", "fire": "e2712e", "lamp": "ffd676", "skin": "8d6fb8", "cloth": "2f5f73", "second": "d9a441", "cloth2": "b9552f", "bread": "d79a52", "cream": "ead9b4", "steam": "f3ead6", "wood": "7a4a38", "bowl": "3f7a80"}
    s.box((24, 34, 0.1), s.ink("floor", "ring", axis=(0, 0, 1), centre=(0, 0.4, 0)), (0, 8.0, -0.05), bevel=0)
    st = s.ink("stone", "ring", axis=(0, 0, 1), centre=(0, 0.4, 0.4), line=0.9)
    # hearth ring, embers, the great flat stone with its hollow
    s.stones(0.94, 1, (0.26, 0.24), s.ink("stone", axis=(0.2, 0, 1)), (0, 0.4, 0), n=15, seed=5, wob=0.03)
    s.lathe([(1e-5, 0.03), (0.84, 0.03)], s.ink("fire", "flat", emit=3.0), (0, 0.4, 0))
    for i in range(46):
        a, q = s.rnd.uniform(0, math.tau), 0.84 * math.sqrt(s.rnd.random())
        s.ball(s.rnd.uniform(0.03, 0.06), s.ink("lamp" if i % 3 == 0 else "key", "flat", emit=3.0 if i % 3 == 0 else 0.0), (q * math.cos(a), 0.4 + q * math.sin(a), 0.05), (1.3, 1, 0.7), sub=2)
    s.lathe([(1e-5, 0.245), (0.10, 0.248), (0.20, 0.275), (0.27, 0.315), (0.40, 0.33), (0.80, 0.33), (0.84, 0.30), (0.82, 0.22), (0.6, 0.20)], st, (0, 0.4, 0.04), 72, wob=0.012)

    def loaf(x, y, z, k, turn=0.0):
        s.lathe([(1e-5, 0.035), (0.05, 0.035), (0.085, 0.075), (0.135, 0.085), (0.175, 0.055), (0.18, 0.02), (0.16, 0.0), (1e-5, 0.0)], s.ink("bread", "ring", axis=(0, 0, 1), centre=(x, y, z)), (x, y, z), 40, (0, 0, turn), k, wob=0.03, seed=int(turn))
    loaf(0.0, 0.40, 0.30, 1.35)
    for i, a in enumerate((25, 95, 160, 215, 330)):
        loaf(0.56 * math.cos(math.radians(a)), 0.4 + 0.56 * math.sin(math.radians(a)), 0.37, 0.92, i * 31)
    for x, y, k in ((-1.62, -0.62, 1.0), (-1.32, -0.80, 0.9), (-1.50, -0.56, 0.95)):
        loaf(x, y, 0.06 + 0.12 * (k < 0.96), k, 40)
    s.lathe([(1e-5, 0), (0.50, 0), (0.54, 0.05), (0.50, 0.05), (1e-5, 0.03)], s.ink("wood", "ring", axis=(0, 0, 1), centre=(-1.48, -0.66, 0)), (-1.48, -0.66, 0.0), 48)
    s.lathe([(1e-5, 0), (0.16, 0), (0.27, 0.13), (0.29, 0.20), (0.26, 0.20), (1e-5, 0.10)], s.ink("bowl", axis=(0, 0, 1)), (1.52, -0.52, 0.0), 44)
    s.ball(0.20, s.ink("cream", axis=(0, 0, 1)), (1.52, -0.52, 0.17), (1.0, 1.0, 0.45))
    # father behind the stone, grandfather and child beside him
    s.person("zub", (0.02, 1.62, 0), 0, 1.06, {"chest": (14, 0, 0), "neck": (-4, 0, 0), "head": (-6, 6, 0), "arm_l": (-46, 0, 4), "arm_r": (-52, 0, 0), "fore_l": (-14, 14, 0), "fore_r": (-10, -14, 0)}, dress(s, cloth="cloth", second="second"), sink=0.44)
    s.person("zub", (-1.44, 0.98, 0), 52, 0.94, {"chest": (16, 0, 0), "neck": (0, 0, 0), "head": (0, -8, -5), "arm_l": (-20, 0, -4), "arm_r": (-48, 0, 6), "fore_l": (-40, 28, 0), "fore_r": (-12, -10, 0)}, dress(s, cloth="cream", second="cloth2"), sink=0.42)
    s.person("zab", (1.36, 0.92, 0), -50, 1.02, {"chest": (12, 0, 0), "neck": (0, 0, 0), "head": (-2, 8, 6), "arm_l": (-66, 0, 4), "arm_r": (-24, 0, 6), "fore_l": (-12, 10, 0), "fore_r": (-44, -26, 0)}, dress(s, cloth="cloth2", second="bowl"), sink=0.14, head=1.08)
    for i, (x, y) in enumerate(((-0.34, 0.12), (0.62, 0.62), (-0.66, 0.66))):
        pts = [(x + 0.09 * math.sin(j * 1.25 + i * 2) * (0.4 + j * 0.16), y, 0.48 + 0.15 * j) for j in range(9)]
        s.tube(pts, 0.026, s.ink("steam", "flat", lift=0.6), taper=[0.3, 0.9, 1.2, 1.1, 1.0, 0.8, 0.6, 0.4, 0.15])
    s.lamp((0.0, 0.0, 1.0), 26, 0.3)
    s.sun((-0.35, -0.45, 0.85), 1.9)
    s.camera((0.0, -3.9, 3.25), (0.0, 0.62, 0.52), 40)


@scene
def okul(s):
    """The stone alphabet: nineteen pupils, a wall of letters, tablets to take home."""
    s.info["inks"] = {"wall": "c07a4a", "slate": "ead9b4", "skin": "8d6fb8", "cloth": "2f5f73", "second": "d9a441", "cloth2": "a8452c", "leaf": "5f7d4d", "floor": "d8b98a", "lamp": "f0cf73", "wood": "7a4a38", "letter": "a8452c"}
    s.slab([(-6, -0.1), (6, -0.1), (6, 5), (-6, 5)], 0.3, s.ink("wall", axis=(0.04, 0, 1)), (0, 2.6, 0), bevel=0.0)
    s.box((14, 9, 0.1), s.ink("floor", axis=(0.0, 1.0, 0.0), lift=0.08), (0, -1.0, -0.05), bevel=0)
    letters = "bdgklmnprstvzaeiou"
    n = 0
    for j in range(3):
        for i in range(7):
            x, z = -2.55 + i * 0.85, 2.88 - j * 0.66
            if (i, j) in ((6, 2), (0, 2), (1, 2)):
                continue
            s.box((0.74, 0.09, 0.56), s.ink("slate", axis=(0.15, 0, 1), lift=0.06, line=0.7), (x, 2.40, z), (0, s.rnd.uniform(-2, 2), 0), 0.05, 3, 0.012)
            s.text(letters[n % len(letters)], 0.44, s.ink("letter", "flat"), (x, 2.345, z), (90, 0, 0), 0.03)
            n += 1
    for x in (-2.55, -1.7):                                      # two letters are still to be set
        s.box((0.70, 0.02, 0.52), s.ink("key", "flat"), (x, 2.45, 1.56), bevel=0.0)
    t = s.person("zab", (1.62, 1.35), -24, 1.62, {"chest": (0, -6, 0), "neck": (0, 0, 0), "head": (6, -6, 4), "arm_l": (-18, 0, -106), "fore_l": (-10, 0, -10), "arm_r": (-24, 0, 4), "fore_r": (-60, -30, 0)}, dress(s, cloth="cloth2", second="second"))
    g = s.grip(t, "hand_l")
    s.tube([tuple(g + K.Vector((0.12, -0.02, -0.05))), tuple(g + K.Vector((-0.62, 0.30, 0.30)))], 0.014, s.ink("wood", "flat"))
    g = s.grip(t, "hand_r")
    s.box((0.36, 0.06, 0.28), s.ink("slate", "wrap", axis=(0.2, 0, 1)), (g.x - 0.06, g.y - 0.07, g.z + 0.06), (-14, -6, -20), 0.03)
    # the class: backs in front, one of them has turned round
    look = {"neck": (-6, 0, 0), "head": (-10, 0, 0), "arm_l": (-24, 0, -2), "arm_r": (-24, 0, 2), "fore_l": (-52, 26, 0), "fore_r": (-52, -26, 0)}
    row = [(-2.35, 0.55, 168, 0.86), (-1.55, 0.35, 172, 0.92), (-0.72, 0.62, 176, 0.84), (0.10, 0.45, 184, 0.90), (-1.95, -0.62, 172, 0.95), (0.55, -0.70, 192, 0.90), (1.42, -0.52, 200, 0.96)]
    dressed = [("cloth", "second"), ("leaf", "slate"), ("second", "cloth"), ("cloth", "cloth2"), ("cloth2", "slate"), ("leaf", "second"), ("cloth", "slate")]
    for i, (x, y, f, k) in enumerate(row):
        s.person("zab" if i != 3 else "zub", (x, y, 0), f, k if i != 3 else 0.62, {**look, "head": (-10, (-8, 10, 4, -6, 12, -10, 6)[i], (4, -5, 2, 0, -4, 5, -3)[i])}, dress(s, cloth=dressed[i][0], second=dressed[i][1]), head=1.1, sink=0.0)
    kid = s.person("zab", (-0.62, -0.92, 0), 14, 0.98, {"neck": (0, 0, 0), "head": (-3, -6, -8), "arm_l": (-24, 0, 2), "arm_r": (-24, 0, -2), "fore_l": (-56, 20, 0), "fore_r": (-56, -20, 0)}, dress(s, cloth="second", second="cloth2"), head=1.1)
    c = (s.grip(kid, "hand_l") + s.grip(kid, "hand_r")) / 2
    s.box((0.40, 0.06, 0.34), s.ink("slate", "wrap", axis=(0.2, 0, 1), lift=0.1), (c.x, c.y - 0.05, c.z + 0.05), (-12, 0, 14), 0.03)
    s.text("z", 0.28, s.ink("letter", "flat"), (c.x + 0.01, c.y - 0.095, c.z + 0.05), (78, 0, 14), 0.02)
    s.sun((-0.55, -0.65, 0.70), 3.1)
    s.camera((0.05, -5.0, 1.95), (0.05, 1.0, 1.35), 42)


# --- the days that ended them ----------------------------------------------------------------------------

def bars(s, x, y, z, w, h, m, seed, rot=(90, 0, 0)):
    """The writing of those who came: hard strokes in a square."""
    r = K.random.Random(seed)
    n = max(3, int(w / h * 2.4))
    cw = w / n
    for i in range(n):
        x0 = x - w / 2 + cw * (i + 0.5)
        kind = r.randrange(4)
        s.box((cw * 0.26, 0.02, h), m, (x0 - cw * 0.22, y, z), bevel=0)
        if kind in (0, 2):
            s.box((cw * 0.26, 0.02, h * 0.45), m, (x0 + cw * 0.18, y, z + h * 0.27), bevel=0)
        if kind in (1, 2):
            s.box((cw * 0.66, 0.02, h * 0.17), m, (x0, y, z - h * 0.41), bevel=0)
        if kind == 3:
            s.box((cw * 0.26, 0.02, h), m, (x0 + cw * 0.18, y, z), bevel=0)


@scene
def tabelalar(s):
    """The streets have other names; the bakery is shut for three days."""
    s.info["inks"] = {"sky": "a9b0b4", "wall": "b59a80", "wall2": "8c8f94", "ground": "9a958c", "skin": "8d6fb8", "cloth": "5a6a7c", "second": "d8cdb8", "sign": "2a3346", "red": "a63a2c", "wood": "6d5648", "old": "d9a441", "paper": "f1e9da", "lamp": "c9b98a"}
    s.box((30, 30, 0.1), s.ink("ground", axis=(0.0, 1.0, 0.0)), (0, 4, -0.05), bevel=0)
    dark = s.ink("key", "flat")
    wall, wall2 = s.ink("wall", axis=(0, 0, 1)), s.ink("wall2", axis=(0, 0, 1))
    s.house((0.35, 3.2, 0), 1.75, 2.5, wall, dark, windows=[], dome=0.45, seed=2)
    s.house((-3.6, 4.4, 0), 1.55, 2.3, wall2, dark, windows=[(12, 1.45, 0.24), (44, 1.45, 0.24)], seed=3)
    s.house((4.1, 4.2, 0), 1.6, 2.4, wall2, dark, windows=[(-28, 1.5, 0.25), (4, 1.5, 0.25)], seed=5)
    # the shut door, boards across, a notice
    s.slab(s.arch(1.36, 2.16), 0.16, wall, (0.35, 1.44, 0), holes=[s.arch(1.08, 1.94)], bevel=0.03)
    s.slab(s.arch(1.10, 1.95), 0.05, s.ink("wood", axis=(1, 0, 0.05)), (0.35, 1.44, 0))
    for r, z in ((24, 1.05), (-22, 1.10)):
        s.box((1.75, 0.06, 0.20), s.ink("second", axis=(0.3, 0, 1)), (0.35, 1.31, z), (0, r, 0), 0.015)
    s.box((0.36, 0.02, 0.46), s.ink("paper", "flat", lift=0.3), (0.42, 1.25, 1.22), (0, -4, 0), 0)
    bars(s, 0.42, 1.235, 1.34, 0.26, 0.09, dark, 3)
    for i in range(4):
        s.box((0.24, 0.01, 0.018), dark, (0.42, 1.235, 1.22 - 0.055 * i), bevel=0)
    # signs of the new masters
    black, red, white = s.ink("sign", axis=(0, 0, 1), line=0.3), s.ink("red", axis=(0, 0, 1), line=0.4), s.ink("paper", "flat", lift=0.3)
    for x, y, z, w, h, rot, seed in ((0.35, 1.22, 2.62, 2.5, 0.52, 0, 1), (-3.35, 2.62, 2.42, 1.9, 0.44, 0, 2), (3.75, 2.40, 2.45, 1.9, 0.44, 0, 4)):
        s.box((w, 0.08, h), black, (x, y, z), bevel=0.01)
        s.box((w, 0.09, 0.07), red, (x, y - 0.003, z - h / 2 - 0.035), bevel=0.0)
        bars(s, x, y - 0.05, z + 0.01, w * 0.86, h * 0.56, white, seed)
    s.box((0.11, 0.11, 3.3), black, (-1.92, 0.35, 1.65), bevel=0.01)
    for z, sx, seed in ((3.02, 1, 7), (2.56, -1, 8), (2.10, 1, 9)):
        o = [(-0.62, -0.17), (0.50, -0.17), (0.72, 0.0), (0.50, 0.17), (-0.62, 0.17)]
        s.slab([(sx * a, b) for a, b in o][::sx], 0.05, red if seed == 8 else black, (-1.92 + sx * 0.34, 0.27, z), bevel=0.004)
        bars(s, -1.92 + sx * 0.30, 0.235, z, 0.78, 0.18, white, seed)
    # the old round sign of the bakery leans on the wall; the baker sits beside it
    s.lathe([(1e-5, 0), (0.36, 0), (0.36, 0.05), (1e-5, 0.05)], s.ink("old", "ring", axis=(0, 0.3, 1), centre=(1.82, 0.95, 0.38)), (1.82, 0.98, 0.36), rot=(74, 0, 8))
    s.lathe([(1e-5, 0.055), (0.05, 0.055), (0.12, 0.10), (0.20, 0.09), (0.22, 0.05)], s.ink("wood", "ring", axis=(0, 0.3, 1), centre=(1.82, 0.95, 0.38)), (1.82, 0.97, 0.36), rot=(74, 0, 8))
    s.box((1.9, 0.62, 0.20), s.ink("wall2", axis=(0, 0, 1)), (0.30, 0.95, 0.10), bevel=0.04)
    s.person("zub", (0.02, 0.62, 0.0), 6, 1.04, {"chest": (22, 0, 0), "neck": (12, 0, 0), "head": (14, 6, 4), "arm_l": (-24, 0, 8), "arm_r": (-24, 0, -8), "fore_l": (-20, 26, 0), "fore_r": (-20, -26, 0)}, dress(s, cloth="cloth", second="second"), sink=0.40)
    s.person("zab", (2.32, 0.30, 0.0), -48, 0.98, {"chest": (4, 0, 0), "neck": (-2, 0, 0), "head": (-8, 6, 0), "arm_l": (0, 0, -4), "arm_r": (0, 0, 4)}, dress(s, cloth="wood", second="cloth"), head=1.08)
    s.sun((-0.72, -0.30, 0.52), 2.9)
    s.camera((0.05, -5.0, 1.35), (0.18, 1.6, 1.62), 48)
    s.info["sky"] = {"kind": "streaks", "ink": "sky", "step": 0.030, "open": 0.16}


@scene
def on_dokuz(s):
    """Nineteen round one table, the curtains drawn."""
    s.info["inks"] = {"floor": "33405f", "wood": "a8643a", "skin": "9a7cc6", "cloth": "3f6f80", "second": "d08a3f", "cloth2": "8f4a4a", "slate": "ead9b4", "lamp": "ffe08a", "curtain": "5a3f5e", "wall": "41476a", "letter": "a8452c"}
    c = (0, 0.6)
    s.box((14, 14, 0.1), s.ink("floor", "ring", axis=(0, 0, 1), centre=(0, 0.6, 0)), (0, 0.6, -0.05), bevel=0)
    s.slab([(-7, -0.1), (7, -0.1), (7, 5), (-7, 5)], 0.2, s.ink("wall", axis=(0, 0, 1)), (0, 4.4, 0), bevel=0)
    for i in range(18):                                              # curtain folds
        s.cyl(0.13, 2.7, s.ink("curtain", axis=(1, 0.6, 0.0)), (-1.45 + i * 0.17, 4.18 + 0.05 * (i % 2), 0.4), n=20)
    s.tube([(-1.8, 4.1, 3.1), (1.8, 4.1, 3.1)], 0.045, s.ink("wood", axis=(1, 0, 0)))
    s.lathe([(1e-5, 0.72), (1.08, 0.72), (1.10, 0.69), (1.08, 0.66), (0.2, 0.64), (0.14, 0.3), (0.3, 0.0), (1e-5, 0)], s.ink("wood", "ring", axis=(0, 0, 1), centre=(0, 0.6, 0.7)), (0, 0.6, 0), 72)
    s.lathe([(1e-5, 0), (0.10, 0), (0.11, 0.03), (0.04, 0.06), (0.05, 0.12), (0.03, 0.14), (1e-5, 0.14)], s.ink("second", axis=(0, 0, 1)), (0, 0.6, 0.72), 32)
    s.ball(0.055, s.ink("lamp", "flat", emit=8.0), (0, 0.6, 0.93), (1, 1, 1.6), sub=3)
    s.lamp((0, 0.6, 1.25), 95, 0.12)
    for i in range(8):
        a = i * math.tau / 8 + 0.3
        x, y = 0.74 * math.cos(a), 0.6 + 0.74 * math.sin(a)
        s.box((0.26, 0.20, 0.03), s.ink("slate", "wrap", axis=(1, 0.2, 0), line=0.5), (x, y, 0.74), (0, 0, math.degrees(a) + 90), 0.008)
        s.text("bdgklmnprstv"[i], 0.17, s.ink("letter", "flat"), (x, y, 0.762), (0, 0, math.degrees(a) + 90), 0.008, bevel=0.0)
    inner, outer = 10, 9
    cloths = [("cloth", "second"), ("cloth2", "slate"), ("second", "cloth"), ("curtain", "second"), ("cloth", "slate"), ("cloth2", "second")]
    k = 0
    for ring, n, r in ((0, inner, 1.42), (1, outer, 2.10)):
        for i in range(n):
            a = math.tau * (i + (0.5 if ring else 0.0)) / n + 0.08
            x, y = r * math.cos(a), 0.6 + r * math.sin(a)
            f = math.degrees(math.atan2(-(x - 0), (y - 0.6)))
            f = math.degrees(math.atan2(0 - x, -(0.6 - y)))
            pid = "zab" if k % 3 else ("zub" if k % 2 else "zib")
            size = {"zab": 1.0, "zub": 0.74, "zib": 0.70}[pid] * (1.0 + 0.16 * ring + 0.05 * ((k * 7) % 3 - 1))
            if y < -0.55:
                size *= 0.86
            cl = cloths[k % len(cloths)]
            s.person(pid, (x, y, 0), f, size, {"chest": (10, 0, 0), "neck": (4, 0, 0), "head": (2, 9 * math.sin(k * 2.1), 7 * math.sin(k * 1.3)), "arm_l": (-26, 0, -2), "arm_r": (-26, 0, 2), "fore_l": (-36, 26, 0), "fore_r": (-36, -26, 0)}, dress(s, cloth=cl[0], second=cl[1]), head=1.06)
            k += 1
    s.lamp((0, -3.0, 5.0), 40, 1.0)
    s.camera((0, -4.9, 4.7), (0, 0.72, 0.72), 40)


@scene
def susan_canlar(s):
    """The well behind a fence, the bells in a cart; grandmother opens her window and listens."""
    s.info["inks"] = {"sky": "9aa7ae", "ground": "a59c8f", "stone": "8a8790", "wood": "5f524e", "bell": "b08d52", "skin": "8d6fb8", "cloth": "3f6f80", "second": "c4633b", "wall": "a9907c", "rim": "d8cdb8", "lamp": "ffd676", "iron": "2a3346", "red": "a63a2c", "paper": "f1e9da"}
    s.box((40, 40, 0.1), s.ink("ground", axis=(0.05, 1.0, 0.0)), (0, 6, -0.05), bevel=0)
    st = s.ink("stone", axis=(0, 0, 1))
    c = (-1.35, 2.0)
    s.stones(0.90, 3, (0.26, 0.21), st, (c[0], c[1], 0), n=15)
    s.lathe([(0.74, 0.63), (1.08, 0.63), (1.10, 0.68), (1.08, 0.72), (0.74, 0.72), (0.72, 0.68), (0.74, 0.63)], st, (c[0], c[1], 0.0), wob=0.008)
    s.lathe([(1e-5, 0.70), (0.78, 0.70), (0.78, 0.76), (1e-5, 0.76)], s.ink("wood", axis=(1, 0, 0)), (c[0], c[1], 0), 48)
    wood = s.ink("wood", axis=(1.0, 0, 0.4))
    n = 24
    arch = [(c[0] + 1.6 * math.cos(math.pi * i / n), c[1], 0.9 + 1.9 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    s.tube([(arch[0][0], c[1], -0.1)] + arch + [(arch[-1][0], c[1], -0.1)], 0.09, wood)
    s.tube([(c[0] - 1.5 + 3.0 * i / 6, c[1], 2.05) for i in range(7)], 0.05, wood)
    for i in range(7):                                               # only the cut strings are left
        x = c[0] - 1.10 + i * 0.37
        s.tube([(x, c[1] - 0.05, 2.03), (x + 0.02, c[1] - 0.06, 1.93), (x + 0.05 * (-1) ** i, c[1] - 0.06, 1.83)], 0.010, s.ink("key", "flat"))
    # the fence with its notice
    iron = s.ink("iron", axis=(0, 0, 1), line=0.3)
    for i in range(17):
        x = -4.3 + i * 0.36
        s.cyl(0.035, 2.15, iron, (x, 0.35, 0), n=10, bevel=0.003)
        s.lathe([(0.055, 2.13), (0.045, 2.20), (1e-5, 2.42)], iron, (x, 0.35, 0), 10)
    for z in (0.32, 1.78):
        s.box((6.0, 0.05, 0.08), iron, (-1.45, 0.35, z), bevel=0.006)
    s.box((1.05, 0.05, 0.62), s.ink("paper", "flat", lift=0.3), (-0.70, 0.26, 1.18), bevel=0.004)
    s.box((1.05, 0.055, 0.13), s.ink("red", "flat"), (-0.70, 0.258, 1.43), bevel=0.0)
    bars(s, -0.70, 0.225, 1.12, 0.84, 0.26, s.ink("key", "flat"), 6)
    # the cart with the bells
    s.box((1.55, 0.86, 0.12), wood, (1.35, 0.10, 0.44), (0, -5, 0), 0.02)
    for y in (-0.32, 0.52):
        s.box((1.55, 0.06, 0.26), wood, (1.35, y, 0.60), (0, -5, 0), 0.02)
    for sx in (0,):
        for y in (-0.42, 0.62):
            s.tube([(1.45 + 0.36 * math.cos(i * math.tau / 20), y, 0.36 + 0.36 * math.sin(i * math.tau / 20)) for i in range(20)], 0.045, wood, closed=True)
            for i in range(4):
                a = i * math.pi / 4
                s.tube([(1.45 - 0.34 * math.cos(a), y, 0.36 - 0.34 * math.sin(a)), (1.45 + 0.34 * math.cos(a), y, 0.36 + 0.34 * math.sin(a))], 0.022, wood)
    s.tube([(0.60, -0.25, 0.40), (0.10, -0.30, 0.22), (-0.25, -0.32, 0.05)], 0.035, wood)
    prof = lambda r: [(1e-5, r * 1.9), (r * 0.30, r * 1.89), (r * 0.46, r * 1.71), (r * 0.54, r * 1.33), (r * 0.60, r * 0.85), (r * 0.72, r * 0.38), (r, 0), (r * 0.90, 0), (r * 0.62, r * 0.38), (r * 0.45, r * 1.1), (1e-5, r * 1.3)]
    be = s.ink("bell", "wrap", axis=(0.3, 0.1, 1))
    for x, y, z, r, rot in ((0.86, 0.10, 0.60, 0.24, (0, 10, 0)), (1.36, -0.24, 0.84, 0.27, (-78, 0, 16)), (1.84, 0.06, 0.62, 0.24, (0, -12, 0)), (1.30, 0.30, 1.02, 0.21, (0, 74, 0)), (1.86, -0.12, 1.12, 0.17, (-70, 0, -38)), (0.98, -0.16, 1.10, 0.14, (-66, 0, 52)), (0.62, 0.20, 0.98, 0.13, (0, -64, 0))):
        s.lathe(prof(r), be, (x, y, z), 40, rot)
        s.lathe([(1e-5, r * 0.22), (r * 0.72, r * 0.22)], s.ink("key", "flat"), (x, y, z), 40, rot)
        q = K.Euler([math.radians(v) for v in rot]).to_matrix() @ K.Vector((0, -r * 0.1, r * 0.14))
        s.ball(r * 0.20, be, (x + q.x, y + q.y, z + q.z), sub=3)
    # her house on the right, the lit round window
    hx, hy = 3.55, 3.1
    s.house((hx, hy, 0), 2.0, 3.0, s.ink("wall", axis=(0, 0, 1)), s.ink("key", "flat"), windows=[], seed=4)
    a = math.radians(-20)
    d = K.Vector((math.sin(a), -math.cos(a), 0))
    p = K.Vector((hx, hy, 2.02)) + d * 2.0
    rim = s.ink("rim", axis=(0, 0, 1), line=0.5)
    s.cyl(0.60, 0.10, s.ink("lamp", "flat", emit=2.5), tuple(p + d * 0.02), rot=(90, 0, -20), bevel=0.002, n=48)
    side = K.Vector((math.cos(a), math.sin(a), 0))
    s.tube([tuple(p + d * 0.10 + side * 0.64 * math.cos(i * math.tau / 28) + K.Vector((0, 0, 0.64 * math.sin(i * math.tau / 28)))) for i in range(28)], 0.075, rim, closed=True)
    for sx in (-1, 1):                                               # shutters stand open
        s.slab([(0.62 * math.cos(q), 0.62 * math.sin(q)) for q in [math.pi / 2 + sx * math.pi * j / 16 for j in range(17)]][::(1 if sx > 0 else -1)], 0.05, s.ink("second", axis=(1, 0, 0)), tuple(p + d * 0.12 - side * sx * 0.72), (90, 0, -20 + sx * 40), bevel=0.01)
    s.person("zab", tuple(p + d * 0.20 + K.Vector((0, 0, -1.30))), -24, 1.36, {"chest": (6, 0, -4), "neck": (2, 0, -5), "head": (-4, 6, -14), "arm_l": (-52, 0, -30), "fore_l": (-94, 8, 0), "arm_r": (-30, 0, 4), "fore_r": (-40, -30, 0)}, dress(s, cloth="cloth", second="second"), skip=("Dress",))
    s.box((1.25, 0.42, 0.10), rim, tuple(p + d * 0.22 + K.Vector((0, 0, -0.62))), (0, 0, -20), 0.03)
    s.lamp(tuple(p + d * 0.9 + K.Vector((0, 0, 0.35))), 18, 0.2)
    s.sun((-0.80, -0.34, 0.42), 2.4)
    s.camera((0.95, -5.1, 1.55), (1.02, 1.6, 1.46), 49)
    s.info["sky"] = {"kind": "streaks", "ink": "sky", "step": 0.034, "open": 0.10}


@scene
def kagit(s):
    """A handful of soil on the clerk's desk: 'This is my paper.'"""
    s.info["inks"] = {"wall": "7f908c", "desk": "5a4a48", "deskt": "8a6a55", "paper": "efe6d4", "uniform": "46525f", "helm": "2a3346", "red": "a63a2c", "skin": "8d6fb8", "cloth": "b07a3f", "second": "4f6f5a", "soil": "7a3f26", "floor": "9c9a90", "lamp": "e8d9a8"}
    s.slab([(-7, -0.1), (7, -0.1), (7, 5), (-7, 5)], 0.2, s.ink("wall", axis=(0, 0, 1)), (0, 3.2, 0), bevel=0)
    s.box((16, 10, 0.1), s.ink("floor", axis=(0, 1, 0)), (0, -1.0, -0.05), bevel=0)
    dark, white, red = s.ink("key", "flat"), s.ink("paper", "flat", lift=0.25), s.ink("red", axis=(0, 0, 1), line=0.4)
    # their emblem behind him
    s.box((3.3, 0.05, 1.02), s.ink("helm", axis=(0, 0, 1), line=0.3), (1.0, 3.04, 3.02), bevel=0)
    s.box((3.3, 0.055, 0.12), red, (1.0, 3.035, 2.45), bevel=0)
    bars(s, 1.0, 3.0, 3.03, 2.9, 0.60, white, 11)
    # the desk, far too big
    s.box((3.5, 1.1, 1.18), s.ink("desk", axis=(0.0, 0.1, 1)), (0.85, 0.55, 0.59), bevel=0.02)
    s.box((3.8, 1.35, 0.10), s.ink("deskt", axis=(0, 1, 0.1), lift=0.06), (0.85, 0.55, 1.23), bevel=0.02)
    for x in (-0.05, 1.0, 2.0):
        s.box((0.86, 0.03, 0.72), s.ink("desk", axis=(1, 0, 0.0)), (x - 0.10, -0.015, 0.62), bevel=0.015)
    # paper towers
    for x, y, n, seed in ((2.18, 0.70, 26, 1), (1.72, 0.92, 17, 2), (2.48, 0.35, 12, 3), (-0.45, 0.98, 14, 4)):
        r = K.random.Random(seed)
        for i in range(n):
            s.box((0.40, 0.30, 0.040), s.ink("paper", "wrap", axis=(0.2, 0, 1), lift=0.12, line=0.5), (x + r.uniform(-0.025, 0.025), y + r.uniform(-0.02, 0.02), 1.30 + 0.042 * i), (0, 0, r.uniform(-7, 7)), 0.004, 1)
    # the clerk: shoulders like a cupboard, a helmet without a face
    u = s.ink("uniform", axis=(0, 0, 1))
    s.box((1.18, 0.52, 1.20), u, (1.0, 1.52, 1.40), bevel=0.10, seg=3)
    for sx in (-1, 1):
        s.box((0.30, 0.56, 0.16), u, (1.0 + sx * 0.62, 1.50, 1.98), (0, sx * 8, 0), 0.05, 3)
        s.box((0.24, 0.12, 0.07), red, (1.0 + sx * 0.62, 1.30, 2.075), (0, sx * 8, 0), 0.01)
        s.tube([(1.0 + sx * 0.66, 1.45, 1.85), (1.0 + sx * 0.80, 1.10, 1.50), (1.0 + sx * 0.42, 0.80, 1.40)], 0.115, u)
        s.ball(0.12, s.ink("helm", axis=(0, 0, 1)), (1.0 + sx * 0.38, 0.74, 1.38), (1.2, 1.0, 0.75))
    s.box((0.46, 0.40, 0.14), red, (1.0, 1.44, 2.07), bevel=0.03)
    s.lathe([(0.20, 0), (0.25, 0.05), (0.27, 0.20), (0.255, 0.38), (0.20, 0.50), (0.11, 0.57), (1e-5, 0.59)], s.ink("helm", "wrap", axis=(0.0, 0.0, 1), lift=0.10), (1.0, 1.44, 2.12), 56)
    s.box((0.36, 0.06, 0.035), s.ink("lamp", "flat", emit=2.0), (1.0, 1.185, 2.36), bevel=0.0)
    s.cyl(0.055, 0.10, dark, (0.62, 0.66, 1.29), n=20)                # his stamp
    s.ball(0.05, dark, (0.62, 0.66, 1.44), sub=3)
    # grandfather gives him the soil
    g = s.person("zub", (-0.82, -0.30, 0), 56, 1.12, {"chest": (6, 6, 0), "neck": (0, 0, 0), "head": (-2, -14, -4), "arm_l": (-66, 0, 2), "arm_r": (-70, 0, -4), "fore_l": (-6, 10, 0), "fore_r": (-4, -8, 0), "hand_l": (4, 0, 0), "hand_r": (4, 0, 0)}, dress(s, cloth="cloth", second="second"))
    c = (s.grip(g, "hand_l") + s.grip(g, "hand_r")) / 2
    s.box((0.46, 0.34, 0.012), s.ink("paper", "flat", lift=0.25), (0.20, 0.42, 1.288), (0, 0, 8), 0)
    so = s.ink("soil", axis=(0.2, 0, 1), line=0.7)
    s.rough(s.dense(s.lathe([(0.20, 0), (0.13, 0.07), (0.05, 0.13), (1e-5, 0.145)], so, (0.18, 0.40, 1.292), 40), 1), 0.05, 0.06, 2)
    for i in range(34):
        t = s.rnd.random()
        s.ball(s.rnd.uniform(0.008, 0.020), so, (c.x + (0.18 - c.x) * t + s.rnd.uniform(-0.05, 0.05), c.y + (0.40 - c.y) * t + s.rnd.uniform(-0.04, 0.04), c.z - 0.02 + (1.36 - c.z) * t), sub=2)
    s.ball(0.085, so, (c.x, c.y, c.z + 0.02), (1.3, 1.0, 0.7), sub=3)
    for i in range(12):
        q = i * 2.4
        s.ball(0.016, so, (0.20 + 0.25 * math.cos(q), 0.42 + 0.17 * math.sin(q), 1.298), (1.4, 1, 0.6), sub=2)
    s.sun((-0.62, -0.62, 0.60), 3.0)
    s.camera((-0.02, -4.1, 1.72), (0.42, 0.8, 1.55), 42)


@scene
def anahtar(s):
    """She locks the door all the same and hangs the key round her neck."""
    s.info["inks"] = {"wall": "3f5a6e", "door": "dba53a", "rim": "c9b691", "skin": "8d6fb8", "cloth": "8a3f33", "second": "2f4a6d", "cloth2": "4f6f5a", "lamp": "f6d37c", "step": "8f8a86", "wood": "6d4a38", "bundle": "cdbb95"}
    s.slab([(-5, -0.45), (5, -0.45), (5, 5), (-5, 5)], 0.3, s.ink("wall", axis=(0.06, 0, 1.0)), (0, 0.15, 0), holes=[s.arch(1.72, 2.62)])
    for i, (w, h, y) in enumerate(((1.70, 2.60, 0.02), (1.60, 2.52, -0.035), (1.48, 2.42, -0.085))):
        s.slab(s.arch(w, h), 0.10, s.ink("door", axis=(1.0, 0.0, 0.05)), (0, y, 0.0), bevel=0.028)
    s.slab(s.arch(2.10, 2.85), 0.12, s.ink("rim", axis=(0, 0, 1), line=0.6), (0, -0.02, 0), holes=[s.arch(1.74, 2.64)], bevel=0.035)
    s.lathe([(1e-5, 0), (0.085, 0.0), (0.085, 0.02), (1e-5, 0.02)], s.ink("wood", "flat"), (-0.52, -0.135, 1.16), rot=(90, 0, 0))
    s.box((0.022, 0.03, 0.07), s.ink("key", "flat"), (-0.52, -0.165, 1.14), bevel=0)
    s.box((14, 6, 0.1), s.ink("step", axis=(0.0, 1.0, 0.1)), (0, -3.0, -0.05), bevel=0.0)
    mum = s.person("zib", (0.10, -1.55), 8, 1.0, {"chest": (3, 0, 0), "neck": (2, -8, 0), "head": (2, -16, -7), "arm_r": (-40, 0, 2), "fore_r": (-78, -44, 0), "arm_l": (-6, 0, -10), "fore_l": (-14, 10, 0)}, dress(s, cloth="cloth", second="second"), skip=("Cord", "Stone"), shut=0.42)
    kid = s.person("zab", (-0.66, -1.95), 20, 1.0, {"chest": (0, 0, 0), "neck": (-4, 6, 0), "head": (-10, 12, 5), "arm_r": (-58, 0, 14), "fore_r": (-22, 0, 0), "arm_l": (-10, 0, -4), "fore_l": (-40, 24, 0)}, dress(s, cloth="cloth2", second="door"), head=1.08)
    # the key on its string
    y, z = -1.80, 1.335
    m = s.ink("lamp", "wrap", axis=(0.2, 0, 1), lift=0.12)
    s.tube([(0.10 - 0.055, -1.62, 1.50), (0.06, -1.72, 1.43), (0.098, y, z + 0.075), (0.15, -1.72, 1.43), (0.10 + 0.075, -1.62, 1.50)], 0.0065, s.ink("key", "flat"))
    s.tube([(0.10 + 0.048 * math.cos(i * math.tau / 18), y, z + 0.030 + 0.048 * math.sin(i * math.tau / 18)) for i in range(18)], 0.013, m, closed=True)
    s.tube([(0.10, y, z - 0.018), (0.10, y, z - 0.215)], 0.013, m)
    for q in (0.150, 0.182, 0.212):
        s.box((0.052, 0.016, 0.018), m, (0.133, y, z - q), bevel=0.003)
    # what fits on two backs
    for x, yy, k in ((0.98, -1.25, 1.0), (1.42, -1.55, 0.76)):
        s.lathe([(1e-5, 0), (0.24, 0.0), (0.33, 0.12), (0.34, 0.28), (0.25, 0.44), (0.09, 0.52), (0.07, 0.57), (0.15, 0.68), (0.10, 0.66), (1e-5, 0.60)], s.ink("bundle", axis=(0.3, 0, 1)), (x, yy, 0), 40, scale=k, wob=0.05, seed=int(k * 9))
        s.tube([(x + 0.085 * k * math.cos(i * math.tau / 12), yy + 0.085 * k * math.sin(i * math.tau / 12), 0.545 * k) for i in range(12)], 0.022 * k, s.ink("cloth", "flat"), closed=True)
    s.jug(0.8, s.ink("cloth", axis=(0, 0, 1)), (-1.42, -1.35, 0), kind=1)
    s.sun((-0.75, -0.42, 0.50), 3.0)
    s.camera((0.02, -5.15, 1.42), (0.0, -0.6, 1.26), 32)



# --- the two endings -----------------------------------------------------------------------------------

@scene
def end_git(s):
    """The gate opens and the station's light lies on their road."""
    s.info["inks"] = {"night": NIGHT, "gate": "6f7f8f", "glow": "f0c25a", "hull": "cbb898", "hull2": "8c93a0", "lamp": "ffe3a0", "skin": "8d6fb8", "cloth": "c4633b", "second": "3f7a80", "suit": "d8cdb8", "orange": "c9551f", "land": "4c5f58", "sea": "2f6f86", "rock": "5b5670"}
    # the ring gate, very big, seen a little from the side
    c = (1.0, 40.0, 5.2)
    st, gl = s.ink("gate", "ring", axis=(0, 1, 0), centre=c), s.ink("glow", "flat", emit=4.0)
    n = 22
    for i in range(n):
        a = math.tau * i / n
        s.box((3.35, 2.2, 1.9 + 0.25 * (i % 2)), st, (c[0] + 11.6 * math.cos(a), c[1], c[2] + 11.6 * math.sin(a)), (0, 90 - math.degrees(a), 0), 0.16, 2, 0.06)
        if i % 2 == 0:
            s.box((0.7, 2.3, 0.34), gl, (c[0] + 10.55 * math.cos(a), c[1] - 0.2, c[2] + 10.55 * math.sin(a)), (0, 90 - math.degrees(a), 0), 0.04)
    # behind it another sky, and Zuva
    pts = [(c[0] + 10.2 * math.cos(math.tau * i / 90), c[2] + 10.2 * math.sin(math.tau * i / 90)) for i in range(90)]
    s.slab(pts, 0.1, s.ink("glow", "ring", axis=(0, 1, 0), centre=(c[0] - 1.5, 43.0, c[2] - 3.0), emit=1.0, line=1.0), (0, 43.0, 0), bevel=0.0)
    zu = s.ball(4.6, s.ink("sea", "wrap", axis=(0.35, 0.0, 1.0)), (c[0] - 1.2, 41.6, c[2] - 1.4), (1, 0.35, 1), sub=5)
    r = K.random.Random(8)
    for i in range(16):
        a, q = r.uniform(0, math.tau), 3.9 * math.sqrt(r.random())
        x, z = q * math.cos(a), q * math.sin(a)
        y = 41.6 - 0.35 * math.sqrt(max(0.0, 4.6 ** 2 - q * q))
        s.ball(r.uniform(0.4, 1.0), s.ink("land", "wrap", axis=(0.3, 0, 1.0)), (c[0] - 1.2 + x, y + 0.05, c[2] - 1.4 + z), (1.5, 0.12, 0.7), (0, r.uniform(-40, 40), 0), sub=3)
    # drifting rocks on both sides
    for x, y, z, k, seed in ((-9.5, 26, 9.5, 1.7, 1), (-7.8, 20, 0.6, 1.1, 2), (12.5, 28, 12.0, 1.5, 3), (9.8, 18, 1.1, 0.9, 4), (-12.5, 30, 3.2, 1.2, 5), (-5.6, 24, 13.6, 0.7, 6), (13.0, 26, 4.5, 0.9, 7)):
        o = s.ball(k, s.ink("rock", axis=(0.3, 0.1, 1)), (x, y, z), (1.25, 1, 0.85), (seed * 40, seed * 70, 0), sub=5)
        s.rough(o, k * 0.75, k * 0.8, seed)
    # inside the dark cabin: the round window, the traveller and Ziravi
    rim = s.ink("hull2", "wrap", axis=(0.4, 0, 1), line=0.7)
    w = (0.0, 1.35, 1.75)
    s.slab([(-7, -1.5), (7, -1.5), (7, 6), (-7, 6)], 0.4, s.ink("key", "flat"), (0, 1.6, 0), holes=[[(w[0] + 1.95 * math.cos(math.tau * i / 80), w[2] + 1.62 * math.sin(math.tau * i / 80)) for i in range(80)]], bevel=0.03)
    s.tube([(w[0] + 2.0 * math.cos(math.tau * i / 40), 1.32, w[2] + 1.67 * math.sin(math.tau * i / 40)) for i in range(40)], 0.10, rim, closed=True)
    s.box((14, 3.0, 0.7), s.ink("key", "flat"), (0, 0.4, -0.52), bevel=0.05)
    s.box((4.4, 0.7, 0.10), rim, (0, 0.95, -0.12), bevel=0.04)
    s.person("zib", (1.12, 0.35, -1.0), 172, 1.06, {"neck": (-2, 0, 0), "head": (-4, 12, 0), "arm_l": (-14, 0, -4), "arm_r": (-14, 0, 4)}, dress(s, cloth="cloth", second="second"))
    traveller(s, (-0.82, 0.30, -0.62), 186, look=-10)
    s.sun((-0.45, -0.85, 0.35), 2.2)
    s.lamp((0, 0.75, 2.9), 9, 0.4)
    s.camera((0.0, -4.0, 1.72), (0.0, 6.0, 1.85), 47)
    s.info["sky"] = {"kind": "night", "ink": "night", "stars": 170, "seed": 12, "pole": s.to_picture(c)}


@scene
def end_kal(s):
    """The station stays: a table for four, a yellow door."""
    s.info["inks"] = {"night": NIGHT, "wall": "c9bda4", "frame": "8c93a0", "door": "ecb52e", "floor": "3f5573", "wood": "9a5f38", "skin": "8d6fb8", "cloth": "c4633b", "second": "3f7a80", "cloth2": "ead9b4", "lamp": "ffdf8f", "bowl": "3f7a80", "bread": "c98a4b", "suit": "d8cdb8", "orange": "c9551f", "leaf": "5f7d4d", "sea": "2f6f86", "land": "7f8f63", "rock": "5b5670"}
    wall = s.ink("wall", axis=(0.0, 0, 1.0), lift=0.05, line=0.8)
    w = (-1.35, 2.18)                                                 # window: middle x, middle z
    hole = rounded(w[0], w[1], 3.5, 1.9, 0.42)
    s.slab([(-6, -0.2), (6, -0.2), (6, 5), (-6, 5)], 0.3, wall, (0, 3.0, 0), holes=[hole, [(x + 2.25, y) for x, y in s.arch(1.16, 2.26)]], bevel=0.03)
    s.slab(rounded(w[0], w[1], 3.86, 2.26, 0.55), 0.16, s.ink("frame", axis=(0, 0, 1), line=0.7), (0, 2.80, 0), holes=[hole], bevel=0.04)
    s.box((14, 9, 0.1), s.ink("floor", axis=(0.0, 1.0, 0.0)), (0, -1.0, -0.05), bevel=0)
    # the station's door, painted yellow by hand
    s.slab(s.arch(1.14, 2.25), 0.12, s.ink("door", axis=(1.0, 0.0, 0.05), lift=0.08), (2.25, 2.95, 0), bevel=0.03)
    s.slab(s.arch(1.46, 2.46), 0.14, s.ink("frame", axis=(0, 0, 1), line=0.7), (2.25, 2.86, 0), holes=[s.arch(1.18, 2.28)], bevel=0.03)
    s.ball(0.05, s.ink("wood", "flat"), (1.86, 2.84, 1.06))
    s.lathe([(1e-5, 0), (0.12, 0), (0.15, 0.20), (0.12, 0.20), (1e-5, 0.15)], s.ink("frame", axis=(0, 0, 1)), (2.98, 2.35, 0))
    s.tube([(2.98, 2.35, 0.18), (3.08, 2.30, 0.42)], 0.02, s.ink("wood", "flat"))
    # Zuva in the window
    s.ball(3.4, s.ink("sea", "wrap", axis=(0.35, 0.0, 1.0)), (-4.0, 16.0, 3.0), sub=5)
    r = K.random.Random(4)
    for i in range(14):
        a, q = r.uniform(0, math.tau), 3.0 * math.sqrt(r.random())
        s.ball(r.uniform(0.35, 0.8), s.ink("land", "wrap", axis=(0.3, 0, 1.0)), (-4.0 + q * math.cos(a), 16.0 - math.sqrt(max(0.0, 3.4 ** 2 - q * q)) + 0.05, 3.0 + q * math.sin(a)), (1.5, 0.25, 0.7), (0, r.uniform(-40, 40), 0), sub=3)
    for x, y, z, k, seed in ((0.9, 14, 5.4, 0.55, 1), (0.1, 12, 2.2, 0.35, 2), (-0.2, 15, 4.4, 0.28, 3)):
        s.rough(s.ball(k, s.ink("rock", axis=(0.3, 0.1, 1)), (x, y, z), (1.25, 1, 0.85), (seed * 40, seed * 70, 0), sub=4), k * 0.7, k * 0.8, seed)
    # the round table for four, lamp above
    t = (0.05, 0.55)
    s.lathe([(1e-5, 0.72), (0.98, 0.72), (1.0, 0.69), (0.98, 0.66), (0.2, 0.64), (0.10, 0.3), (0.34, 0.0), (1e-5, 0)], s.ink("wood", "ring", axis=(0, 0, 1), centre=(t[0], t[1], 0.7)), (t[0], t[1], 0), 72)
    s.tube([(t[0], t[1], 4.6), (t[0], t[1], 2.75)], 0.012, s.ink("key", "flat"))
    s.lathe([(0.34, 2.42), (0.30, 2.50), (0.12, 2.70), (0.05, 2.76), (1e-5, 2.76)], s.ink("cloth", axis=(0, 0, 1)), (t[0], t[1], 0), 48)
    s.ball(0.10, s.ink("lamp", "flat", emit=6.0), (t[0], t[1], 2.42), sub=3)
    s.lamp((t[0], t[1], 2.25), 110, 0.15)
    bowl = [(1e-5, 0), (0.06, 0), (0.13, 0.055), (0.15, 0.085), (0.14, 0.085), (0.11, 0.05), (1e-5, 0.03)]
    for i, (dx, dy) in enumerate(((-0.62, -0.12), (0.62, -0.12), (-0.30, 0.52), (0.36, 0.52))):
        s.lathe(bowl, s.ink("bowl" if i % 2 else "lamp", axis=(0, 0, 1)), (t[0] + dx, t[1] + dy, 0.725), 36)
    for dx, dy in ((-0.20, 0.10), (0.10, 0.24)):
        s.ball(0.14, s.ink("bread", axis=(1, 0.3, 0)), (t[0] + dx, t[1] + dy, 0.77), (1.15, 0.9, 0.42), sub=4)
    kettle(s, (t[0] - 0.10, t[1] - 0.38, 0.725), 1.1)
    eat = {"arm_l": (-26, 0, -4), "arm_r": (-34, 0, 6), "fore_l": (-34, 26, 0), "fore_r": (-46, -26, 0)}
    s.person("zib", (-0.62, 1.72, 0), 22, 0.98, {**eat, "head": (6, 10, 4)}, dress(s, cloth="cloth", second="second"), sink=0.34)
    s.person("zub", (0.72, 1.74, 0), -20, 1.0, {**eat, "head": (4, -10, -4)}, dress(s, cloth="second", second="cloth2"), sink=0.24)
    s.person("zab", (-1.34, 0.42, 0), 78, 1.04, {**eat, "neck": (0, 0, 0), "head": (-6, -14, 5)}, dress(s, cloth="cloth2", second="second"))
    traveller(s, (0.98, -0.78, 0.0), 208, look=8, sit=True)
    s.lathe([(1e-5, 0), (0.19, 0), (0.17, 0.05), (0.15, 0.40), (0.24, 0.44), (0.24, 0.49), (1e-5, 0.49)], s.ink("wood", axis=(0, 0, 1)), (0.98, -0.80, 0), 36)
    s.sun((-0.25, -0.75, 0.75), 1.1)
    s.camera((0.10, -5.2, 2.05), (0.10, 1.2, 1.50), 42)
    s.info["sky"] = {"kind": "night", "ink": "night", "stars": 210, "seed": 7, "pole": [0.4, 0.45]}


def rounded(cx, cz, w, h, r, n=8):
    """Outline of a rectangle with round corners."""
    out = []
    for sx, sz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            out.append((cx + sx * (w / 2 - r) + r * math.cos(a), cz + sz * (h / 2 - r) + r * math.sin(a)))
    return out


def kettle(s, at, k):
    m = s.ink("orange", axis=(0, 0, 1))
    s.lathe([(1e-5, 0), (0.10 * k, 0), (0.135 * k, 0.04 * k), (0.13 * k, 0.11 * k), (0.08 * k, 0.17 * k), (0.05 * k, 0.18 * k), (0.045 * k, 0.20 * k), (1e-5, 0.205 * k)], m, at, 40)
    s.ball(0.018 * k, s.ink("key", "flat"), (at[0], at[1], at[2] + 0.22 * k), sub=2)
    s.tube([(at[0] - 0.09 * k, at[1], at[2] + 0.14 * k), (at[0] - 0.08 * k, at[1], at[2] + 0.27 * k), (at[0] + 0.08 * k, at[1], at[2] + 0.27 * k), (at[0] + 0.09 * k, at[1], at[2] + 0.14 * k)], 0.010 * k, s.ink("key", "flat"))
    s.tube([(at[0] + 0.11 * k, at[1], at[2] + 0.06 * k), (at[0] + 0.19 * k, at[1], at[2] + 0.10 * k), (at[0] + 0.23 * k, at[1], at[2] + 0.18 * k)], 0.018 * k, m)


def traveller(s, at, face, look=0.0, sit=False):
    """The player, in the station's work suit with the hood up: the face stays
    open, since everybody plays somebody else."""
    suit, orange, dark = s.ink("suit", axis=(0.15, 0.1, 1), line=0.8), s.ink("orange", axis=(0.1, 0, 1), line=0.7), s.ink("key", "flat")
    f = math.radians(face)
    e, a = K.Vector((math.cos(f), math.sin(f), 0)), K.Vector((math.sin(f), -math.cos(f), 0))      # to the side, ahead
    o = K.Vector(at)
    low = 0.34 if sit else 0.0

    def p(x, y, z):
        return tuple(o + e * x + a * y + K.Vector((0, 0, z - low)))
    s.lathe([(1e-5, 0.86), (0.17, 0.86), (0.195, 0.95), (0.185, 1.10), (0.215, 1.30), (0.20, 1.42), (0.12, 1.50), (0.075, 1.53), (1e-5, 1.54)], suit, (o.x, o.y, o.z - low), 44)
    s.lathe([(0.200, 0.93), (0.206, 0.95), (0.206, 0.99), (0.200, 1.01)], orange, (o.x, o.y, o.z - low), 44)
    for sx in (-1, 1):
        if sit:
            s.tube([p(sx * 0.10, 0.0, 0.90), p(sx * 0.12, 0.30, 0.88), p(sx * 0.12, 0.46, 0.82), p(sx * 0.12, 0.48, 0.42)], 0.085, suit, taper=[1.1, 1.0, 0.9, 0.7])
            s.tube([p(sx * 0.21, 0.02, 1.38), p(sx * 0.29, 0.10, 1.18), p(sx * 0.20, 0.36, 1.10)], 0.060, suit, taper=[1.15, 1.0, 0.8])
            s.ball(0.055, orange, p(sx * 0.18, 0.40, 1.10), (1, 1, 0.8), sub=3)
        else:
            s.tube([p(sx * 0.09, 0.0, 0.92), p(sx * 0.10, 0.02, 0.50), p(sx * 0.10, 0.0, 0.08)], 0.088, suit, taper=[1.1, 0.95, 0.85])
            s.tube([p(sx * 0.21, 0.0, 1.38), p(sx * 0.28, 0.0, 1.14), p(sx * 0.25, 0.08, 0.90)], 0.060, suit, taper=[1.15, 1.0, 0.8])
            s.ball(0.055, orange, p(sx * 0.245, 0.10, 0.85), (1, 1, 1.1), sub=3)
            s.box((0.14, 0.26, 0.10), dark, p(sx * 0.10, 0.04, 0.05), (0, 0, face), 0.03)
    # the hood: a soft egg, dark inside
    h = o + K.Vector((0, 0, 1.70 - low))
    s.lathe([(0.10, -0.20), (0.150, -0.14), (0.165, 0.0), (0.150, 0.10), (0.09, 0.175), (1e-5, 0.195)], suit, tuple(h), 44)
    t = math.radians(face + look)
    d = K.Vector((math.sin(t), -math.cos(t), 0))
    s.ball(0.122, dark, tuple(h + d * 0.062 + K.Vector((0, 0, -0.005))), (0.92, 0.92, 1.05), sub=4)
    s.lathe([(0.130, -0.02), (0.145, 0.0), (0.130, 0.02), (0.118, 0.0), (0.130, -0.02)], orange, tuple(h + d * 0.105), 36, (90, 0, face + look))
    s.box((0.24, 0.10, 0.34), orange, p(0, -0.22, 1.22), (0, 0, face), 0.04, 3)



def gem(s, at, shell, mineral, k, turn=0.0, tilt=12.0, inks=("rock", "sand", "key"), glow=("gem", "gemlight")):
    """A cracked stone of the workshop, its crystal showing."""
    s.prop("geodes/%s.glb" % shell, "LowerHalf", at, (tilt, 0, turn), k, inks, axis=(0.2, 0.1, 1.0))
    s.prop("minerals/%s.glb" % mineral, None if mineral == "memory_crystal" else mineral, at, (tilt, 0, turn), k, glow, axis=(0.5, 0.2, 1.0))


def ring_gate(s, c, r, light, stone="gate", glow="glow", depth=2.2, open_to=None):
    """The gate of the old road: laid blocks in a ring, lamps between them."""
    st, gl = s.ink(stone, "ring", axis=(0, 1, 0), centre=c), s.ink(glow, "flat", emit=light)
    n = 22
    for i in range(n):
        a = math.tau * i / n
        s.box((r * 0.289, depth, r * (0.164 + 0.02 * (i % 2))), st, (c[0] + r * math.cos(a), c[1], c[2] + r * math.sin(a)), (0, 90 - math.degrees(a), 0), r * 0.014, 2, r * 0.005)
        if i % 2 == 0:
            s.box((r * 0.06, depth * 1.05, r * 0.03), gl, (c[0] + r * 0.91 * math.cos(a), c[1] - depth * 0.1, c[2] + r * 0.91 * math.sin(a)), (0, 90 - math.degrees(a), 0), r * 0.003)
    if open_to:
        s.slab([(c[0] + r * 0.88 * math.cos(math.tau * i / 90), c[2] + r * 0.88 * math.sin(math.tau * i / 90)) for i in range(90)], 0.1, open_to, (0, c[1] + depth, 0), bevel=0.0)


def human(s, at, face, coat, hair, skin="hand", k=1.0, style=0, low=0.0):
    """Someone at home, seen from behind or in the dark: coat, neck, hair."""
    x, y, z = at
    s.lathe([(1e-5, 0.35), (0.21 * k, 0.35), (0.215 * k, 0.62 * k), (0.20 * k, 0.86 * k), (0.225 * k, 1.06 * k), (0.21 * k, 1.17 * k), (0.12 * k, 1.25 * k), (0.066 * k, 1.28 * k), (0.060 * k, 1.36 * k), (1e-5, 1.37 * k)], coat, (x, y, z - low), 40, (0, 0, face))
    f = math.radians(face)
    d = K.Vector((math.sin(f), -math.cos(f), 0))
    h = K.Vector((x, y, z - low + 1.47 * k))
    s.ball(0.105 * k, s.ink(skin, axis=(0, 0.2, 1)), tuple(h + d * 0.022 * k), (0.88, 0.96, 1.12))
    s.ball(0.118 * k, hair, tuple(h - d * 0.016 * k + K.Vector((0, 0, 0.026 * k))), (0.94, 0.98, 1.02))
    if style == 1:
        s.ball(0.062 * k, hair, tuple(h - d * 0.10 * k + K.Vector((0, 0, 0.105 * k))), sub=3)
    elif style == 2:
        s.lathe([(1e-5, -0.24 * k), (0.085 * k, -0.22 * k), (0.112 * k, -0.08 * k), (0.112 * k, 0.03 * k)], hair, tuple(h - d * 0.034 * k), 32)
    side = K.Vector((math.cos(f), math.sin(f), 0))
    for sx in (-1, 1):
        s.tube([tuple(K.Vector((x, y, z - low + 1.12 * k)) + side * sx * 0.215 * k), tuple(K.Vector((x, y, z - low + 0.88 * k)) + side * sx * 0.285 * k - d * 0.02), tuple(K.Vector((x, y, z - low + 0.80 * k)) + side * sx * 0.17 * k + d * 0.25 * k)], 0.056 * k, coat, taper=[1.15, 1.0, 0.8])


@scene
def end_git_1(s):
    """The gate stays open for the length of one breath."""
    s.info["inks"] = {"night": NIGHT, "gate": "6f7f8f", "glow": "f0c25a", "rock": "5b5670", "sea": "2f6f86", "lamp": "fff0c4", "trail": "f6d98f", "hull": "ead9b4", "band": "c9551f"}
    c = (0.0, 30.0, 0.0)
    ring_gate(s, c, 9.0, 5.0)
    # the light has already drawn together: a round heart and torn rings of light about it
    s.slab([(4.1 * math.cos(math.tau * i / 72), 4.1 * math.sin(math.tau * i / 72)) for i in range(72)], 0.1, s.ink("glow", "flat", emit=2.0), (0, 31.5, 0), bevel=0)
    for j, r in enumerate((5.0, 5.9, 6.9)):
        for i in range(5):
            a0 = i * math.tau / 5 + j * 0.8
            s.tube([(r * math.cos(a0 + t * 0.09), 31.4, r * math.sin(a0 + t * 0.09)) for t in range(11)], 0.17 - 0.04 * j, s.ink("glow", "flat", emit=2.0), taper=[0.1] + [1.0] * 9 + [0.1])
    # the little capsule and the way it has come
    p = K.Vector((-2.55, 21.0, -2.75))
    d = K.Vector((0.92, 0.42, 0.98)).normalized()
    quat = d.to_track_quat("Z", "Y")
    turn = tuple(math.degrees(q) for q in quat.to_euler())
    s.lathe([(1e-5, -1.18), (0.80, -1.15), (0.98, -0.55), (0.96, 0.25), (0.78, 0.95), (0.46, 1.45), (0.17, 1.70), (1e-5, 1.74)], s.ink("hull", "ring", axis=tuple(d), centre=tuple(p)), tuple(p), 56, turn)
    for z in (-0.62, 1.00):
        r = 1.00 if z < 0 else 0.80
        s.lathe([(r - 0.05, z - 0.16), (r + 0.03, z - 0.14), (r + 0.02 - 0.03 * (z > 0), z + 0.14), (r - 0.07, z + 0.16)], s.ink("band", "flat"), tuple(p), 56, turn)
    s.lathe([(0.30, -1.10), (0.44, -1.52), (0.36, -1.52), (0.24, -1.12)], s.ink("rock", "flat"), tuple(p), 40, turn)
    side = (K.Vector((0, -1, 0)) - d * -d.y).normalized()
    w = p + d * 0.22 + side * 0.93
    face = tuple(math.degrees(q) for q in side.to_track_quat("Z", "Y").to_euler())
    s.cyl(0.42, 0.16, s.ink("rock", "flat"), tuple(w), rot=face)
    s.cyl(0.30, 0.18, s.ink("glow", "flat", emit=2.0), tuple(w + side * 0.02), rot=face)
    s.ball(0.125, s.ink("key", "flat"), tuple(w + side * 0.10 - K.Vector((0.0, 0, 0.13))), (1, 0.4, 1))         # somebody sits in it
    for a in (20, 140, 260):
        f = quat @ K.Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        s.box((0.62, 0.10, 0.80), s.ink("band", "flat"), tuple(p + d * -1.05 + f * 1.05), tuple(math.degrees(q) for q in (K.Matrix((f, d.cross(f), d)).transposed()).to_euler()), 0.03)
    s.tube([tuple(p - d * 1.55), tuple(p - d * 2.4 + K.Vector((-0.08, 0, -0.02))), tuple(p - d * 3.5 + K.Vector((-0.30, 0, 0.10)))], 0.30, s.ink("trail", "flat", emit=2.0), taper=[1.0, 0.7, 0.05])
    for x, y, z, k, seed in ((-11.5, 26, 6.5, 1.5, 1), (-9.6, 20, -5.8, 1.2, 2), (10.5, 24, 7.4, 1.3, 3), (9.8, 18, -4.4, 1.0, 4), (-13, 30, -1.5, 1.1, 5), (4.0, 17, -6.4, 0.7, 6), (-4.6, 18, 7.6, 0.6, 7)):
        s.rough(s.ball(k, s.ink("rock", axis=(0.3, 0.1, 1)), (x, y, z), (1.25, 1, 0.85), (seed * 40, seed * 70, 0), sub=5), k * 0.75, k * 0.8, seed)
    s.sun((-0.45, -0.75, 0.55), 2.4)
    s.lamp((0, 27.5, 0), 900, 1.0)
    s.camera((0.0, -1.0, 0.6), (0.0, 30.0, 0.0), 45)
    way = [tuple(p - d * 3.4), (-5.9, 18.5, -5.2), (-6.9, 17.0, -5.6), (-9.0, 16.0, -6.0)]
    s.info["sky"] = {"kind": "night", "ink": "night", "stars": 190, "seed": 21, "pole": s.to_picture(c), "trails": [[s.to_picture(q) for q in way[::-1]]]}


@scene
def end_git_2(s):
    """What came along: three stones, a notebook, bread."""
    s.info["inks"] = {"cloth": "3f7a80", "wood": "9a5f38", "wall": "c9bda4", "rock": "8a8790", "sand": "c7b299", "gem": "8d6fb8", "gemlight": "c9b3e6", "gold": "e0a52e", "goldlight": "f4d98a", "bread": "c98a4b", "crust": "8a4f2c", "paper": "f1e9da", "cover": "b8502f", "lamp": "ffdf8f", "rim": "8c93a0", "night": NIGHT, "teal": "4f8f8c", "teallight": "a7d0c8"}
    s.box((9, 5.0, 0.1), s.ink("wood", axis=(0.0, 1.0, 0.0)), (0, 0.6, -0.05), bevel=0)
    s.slab([(-5, -0.2), (5, -0.2), (5, 4), (-5, 4)], 0.2, s.ink("wall", axis=(0, 0, 1)), (0, 1.62, 0), holes=[[(0.62 * math.cos(math.tau * i / 60) - 0.62, 1.12 + 0.62 * math.sin(math.tau * i / 60)) for i in range(60)]], bevel=0.02)
    s.tube([(-0.62 + 0.66 * math.cos(math.tau * i / 36), 1.50, 1.12 + 0.66 * math.sin(math.tau * i / 36)) for i in range(36)], 0.055, s.ink("rim", axis=(0.4, 0, 1)), closed=True)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        s.ball(0.022, s.ink("key", "flat"), (-0.62 + 0.66 * math.cos(a), 1.44, 1.12 + 0.66 * math.sin(a)), sub=2)
    o = s.box((2.3, 1.25, 0.02), s.ink("cloth", axis=(1.0, 0.35, 0)), (0.02, 0.38, 0.012), (0, 0, -7), 0.008)
    s.rough(s.dense(o, 5), 0.035, 0.35, 3)
    gem(s, (-0.62, 0.30, 0.160), "standart_gri", "amethyst", 2.5, 24, 16)
    gem(s, (-0.14, 0.62, 0.150), "kumtasi_kehribar", "citrine", 2.3, -18, 18, glow=("gold", "goldlight"))
    gem(s, (-0.16, 0.06, 0.132), "ani_tasi", "memory_crystal", 2.0, 8, 20, glow=("lamp", "paper"))
    s.prop("hangar_props/props_story.glb", "Bread", (0.70, 0.62, 0.03), (0, 0, 24), 1.9, ("bread", "crust", "paper"), axis=(0.8, 0.4, 0.4))
    # the notebook lies open at the bread
    for sx in (-1, 1):
        s.box((0.40, 0.52, 0.030), s.ink("cover", "flat"), (0.60 + sx * 0.198, 0.02, 0.035), (0, 0, 9), 0.006)
        s.box((0.375, 0.49, 0.045), s.ink("paper", "wrap", axis=(1, 0.16, 0), lift=0.25, line=0.35), (0.60 + sx * 0.190, 0.02 + sx * 0.030, 0.055), (0, -sx * 3, 9), 0.010)
    for j, w in enumerate(("bir tas", "bir kase", "bir gece", "bekle")):
        s.text(w, 0.078, s.ink("key", "flat"), (0.405, 0.145 - 0.092 * j, 0.092), (0, 3, 9), 0.004, bevel=0.0)
    s.lathe([(1e-5, 0), (0.11, 0.0), (0.115, 0.03), (0.06, 0.045), (1e-5, 0.045)], s.ink("bread", "ring", axis=(0, 0, 1), centre=(0.79, 0.12, 0)), (0.79, 0.12, 0.082), 30, (0, 0, 0), 0.9)
    for i in range(3):
        s.box((0.20, 0.012, 0.003), s.ink("key", "flat"), (0.80 + 0.006 * i, 0.00 - 0.052 * i, 0.088), (0, -3, 9), 0)
    s.sun((-0.70, -0.35, 0.66), 3.1)
    s.camera((0.06, -1.72, 1.52), (0.05, 0.42, 0.33), 40)
    s.info["sky"] = {"kind": "night", "ink": "night", "stars": 420, "seed": 5}


@scene
def end_git_3(s):
    """At home: three stones on the sill, one moon."""
    s.info["inks"] = {"night": "34486b", "wall": "8a4a3f", "frame": "ead9b4", "hill": "3f5a5c", "tree": "2c4448", "lamp": "ffdf8f", "rock": "8a8790", "sand": "c7b299", "gem": "9a7cc6", "gemlight": "d9c9ee", "gold": "e0a52e", "goldlight": "f4d98a", "coat": "c58a3a", "coat2": "3f7a80", "hair": "3a2a2e", "hair2": "a9714c", "hand": "d9a07a", "roof": "7a4a48", "curtain": "c9a27a"}
    wall = s.ink("wall", axis=(0.0, 0, 1.0))
    hole = [(-1.15, 1.02), (1.15, 1.02), (1.15, 2.95), (-1.15, 2.95)]
    s.slab([(-5, -0.2), (5, -0.2), (5, 5), (-5, 5)], 0.3, wall, (0, 1.2, 0), holes=[hole], bevel=0.0)
    fr = s.ink("frame", axis=(0.3, 0, 1), line=0.6)
    for x in (-1.15, 0.0, 1.15):
        s.box((0.11 if x else 0.07, 0.14, 1.95), fr, (x, 1.05, 1.98), bevel=0.02)
    for z in (1.02, 2.22, 2.95):
        s.box((2.42, 0.14, 0.11 if z != 2.22 else 0.07), fr, (0, 1.05, z), bevel=0.02)
    s.box((2.9, 0.46, 0.08), fr, (0, 0.86, 0.95), bevel=0.02)
    # curtains
    for sx in (-1, 1):
        for i in range(5):
            s.tube([(sx * (1.24 + i * 0.10), 0.86, 3.2), (sx * (1.22 + i * 0.11), 0.84 + 0.03 * (i % 2), 2.0), (sx * (1.30 + i * 0.10), 0.86, 0.75)], 0.062, s.ink("curtain", axis=(1.0, 0.5, 0.0)))
    # the hill, a tree, a house with a pointed roof
    s.land(lambda x, y: 0.9 + 0.55 * math.exp(-((x - 1.8) / 3.0) ** 2) + 0.10 * math.sin(x), (-9, 9), (8, 16), s.ink("hill", axis=(0.0, 0.2, 1.0), line=0.7), (90, 40))
    tr = s.ink("tree", axis=(0.2, 0, 1), line=0.6)
    s.tube([(-1.45, 8.2, 0.9), (-1.42, 8.2, 1.9), (-1.35, 8.2, 2.5)], 0.09, tr)
    for x, z, k in ((-1.40, 2.9, 0.78), (-1.95, 2.55, 0.52), (-0.88, 2.62, 0.50)):
        s.rough(s.ball(k, tr, (x, 8.2, z), (1, 0.7, 0.85)), 0.30, 0.45, int(k * 10))
    s.box((1.1, 1.0, 0.8), s.ink("roof", axis=(0, 0, 1)), (1.55, 9.0, 1.55), bevel=0.02)
    s.slab([(-0.72, 0), (0.72, 0), (0, 0.72)], 1.2, s.ink("tree", axis=(0, 0, 1)), (1.55, 9.0, 1.93), bevel=0.01)
    s.box((0.24, 0.05, 0.28), s.ink("lamp", "flat", emit=5.0), (1.55, 8.47, 1.58), bevel=0)
    # the stones
    gem(s, (-0.62, 0.84, 1.10), "standart_gri", "amethyst", 1.9, 20, 14)
    gem(s, (-0.10, 0.84, 1.095), "kumtasi_kehribar", "citrine", 1.8, -14, 14, glow=("gold", "goldlight"))
    gem(s, (0.40, 0.82, 1.08), "ani_tasi", "memory_crystal", 1.7, 10, 18, glow=("lamp", "goldlight"))
    s.lamp((0.40, 0.55, 1.30), 5, 0.05)
    # someone tells, someone listens
    human(s, (-1.02, -0.62, 0), 158, s.ink("coat", axis=(0.1, 0, 1)), s.ink("hair", axis=(0.4, 0, 1.0)), k=1.08, style=0)
    human(s, (1.16, -0.52, 0), 205, s.ink("coat2", axis=(0.1, 0, 1)), s.ink("hair2", axis=(0.4, 0, 1.0)), k=1.0, style=2)
    s.sun((-0.35, -0.75, 0.55), 1.5)
    s.lamp((0.1, -2.3, 2.7), 60, 0.5)
    s.camera((0.02, -3.6, 1.72), (0.02, 1.0, 1.80), 42)
    m = s.to_picture((0.55, 20.0, 5.0))
    s.info["sky"] = {"kind": "night", "ink": "night", "stars": 260, "seed": 9, "pole": m, "moons": [[*m, 0.062, 0.75, -0.35]]}


@scene
def end_git_4(s):
    """'I began with the seven bells.'"""
    s.info["inks"] = {"sky": "e2a94e", "bell": "b8502f", "dark": "2f4a6d", "dark2": "3f5573", "hair": "243046", "hair2": "4a3f5e", "wood": "7a4a38", "lamp": "ffe3a0", "hand": "b27a5e", "floor": "3a4a68", "coat": "5a4a6e", "coat3": "35606a"}
    s.box((14, 8, 0.1), s.ink("floor", axis=(0, 1, 0)), (0, 0, -0.05), bevel=0)
    s.tube([(-3.2, 2.4, 3.36), (-1.0, 2.4, 3.42), (1.0, 2.4, 3.40), (3.2, 2.4, 3.36)], 0.045, s.ink("wood", axis=(1, 0, 0.3)))
    for i, r in enumerate((0.27, 0.23, 0.20, 0.30, 0.17, 0.24, 0.15)):
        s.bell(r, s.ink("bell", axis=(0, 0, 1)), (-1.95 + i * 0.65, 2.4, 3.40))
    # the table and those who listen
    s.lathe([(1e-5, 0.72), (1.02, 0.72), (1.04, 0.69), (1.02, 0.66), (0.2, 0.64), (0.10, 0.3), (0.34, 0.0), (1e-5, 0)], s.ink("wood", "ring", axis=(0, 0, 1), centre=(0, 0.9, 0.7)), (0, 0.9, 0), 72)
    s.lathe([(1e-5, 0), (0.09, 0), (0.10, 0.03), (0.035, 0.05), (0.045, 0.12), (1e-5, 0.13)], s.ink("bell", axis=(0, 0, 1)), (0, 0.9, 0.725), 30)
    s.ball(0.060, s.ink("lamp", "flat", emit=8.0), (0, 0.9, 0.92), (1, 1, 1.5), sub=3)
    s.lamp((0, 0.9, 1.22), 55, 0.1)
    who = [(-1.18, 1.22, 74, "dark", "hair", 1.0, 0), (1.20, 1.20, -74, "coat", "hair2", 0.96, 1), (-0.70, 1.98, 24, "coat3", "hair2", 0.92, 2), (0.72, 1.98, -24, "dark2", "hair", 1.02, 0), (-0.98, -0.30, 146, "coat", "hair", 1.0, 2), (0.92, -0.34, 212, "dark", "hair2", 0.74, 1)]
    for x, y, f, a, b, k, st in who:
        human(s, (x, y, 0), f, s.ink(a, axis=(0.1, 0, 1)), s.ink(b, axis=(0.4, 0, 1)), k=k, style=st)
    gem_at = (0.42, 0.62, 0.80)
    s.info["inks"].update({"rock": "8a8790", "sand": "c7b299", "gem": "9a7cc6", "gemlight": "d9c9ee"})
    gem(s, gem_at, "standart_gri", "amethyst", 1.6, 10, 14)
    s.sun((0.2, -0.8, 0.5), 0.5)
    s.camera((0.0, -4.4, 2.15), (0.0, 1.2, 1.86), 42)
    s.info["sky"] = {"kind": "rings", "ink": "sky", "centre": s.to_picture((-1.95 + 3 * 0.65, 2.4, 2.9)), "step": 0.050, "reach": 0.55}


@scene
def end_kal_1(s):
    """The gate is not shut. Its light is turned low."""
    s.info["inks"] = {"night": NIGHT, "gate": "566779", "glow": "c98f3f", "wall": "3a4a68", "frame": "8c93a0", "skin": "8d6fb8", "cloth": "c4633b", "second": "3f7a80", "cloth2": "ead9b4", "suit": "d8cdb8", "orange": "c9551f", "rock": "5b5670", "lamp": "ffdf8f"}
    c = (0.0, 40.0, 8.2)
    ring_gate(s, c, 8.6, 1.2)
    s.slab([(6.6 * math.cos(math.tau * i / 72), 8.2 + 6.6 * math.sin(math.tau * i / 72)) for i in range(72)], 0.1, s.ink("night", "flat"), (0, 40.8, 0), bevel=0)
    # a last thin crescent
    cr = [(6.4 * math.cos(math.radians(a)), 8.2 + 6.4 * math.sin(math.radians(a))) for a in range(-120, 31, 5)]
    cr += [(-1.1 + 6.1 * math.cos(math.radians(a)), 9.0 + 6.1 * math.sin(math.radians(a))) for a in range(24, -124, -5)]
    s.slab(cr, 0.1, s.ink("lamp", "flat", emit=2.0), (0, 40.2, 0), bevel=0)
    w = rounded(0.0, 2.35, 5.0, 2.9, 0.7)
    s.slab([(-8, -0.2), (8, -0.2), (8, 6), (-8, 6)], 0.3, s.ink("wall", axis=(0, 0, 1)), (0, 2.6, 0), holes=[w], bevel=0.03)
    s.slab(rounded(0.0, 2.35, 5.42, 3.32, 0.88), 0.16, s.ink("frame", axis=(0, 0, 1), line=0.7), (0, 2.42, 0), holes=[w], bevel=0.05)
    s.box((14, 9, 0.1), s.ink("wall", axis=(0.0, 1.0, 0.0)), (0, -1.0, -0.05), bevel=0)
    s.box((5.6, 0.7, 0.42), s.ink("frame", axis=(0, 0, 1)), (0, 1.85, 0.21), bevel=0.05)
    s.person("zub", (-1.62, 0.55, 0), 172, 1.0, {"head": (-6, -10, 0)}, dress(s, cloth="second", second="cloth2"))
    s.person("zab", (-0.62, 0.30, 0), 184, 1.04, {"head": (-10, 8, 0), "arm_r": (-10, 0, 20)}, dress(s, cloth="cloth2", second="second"))
    traveller(s, (0.38, 0.42, 0), 178, look=-6)
    s.person("zib", (1.48, 0.62, 0), 190, 1.0, {"head": (-4, 14, 0)}, dress(s, cloth="cloth", second="second"))
    for x, y, z, k, seed in ((-10.5, 30, 13.5, 1.3, 1), (11.5, 28, 5.0, 1.1, 3), (-9.0, 26, 4.2, 0.9, 5)):
        s.rough(s.ball(k, s.ink("rock", axis=(0.3, 0.1, 1)), (x, y, z), (1.25, 1, 0.85), (seed * 40, seed * 70, 0), sub=5), k * 0.75, k * 0.8, seed)
    s.sun((-0.5, -0.8, 0.5), 1.1)
    s.lamp((0.4, 1.3, 3.4), 40, 0.4)
    s.camera((0.0, -5.0, 1.75), (0.0, 2.0, 1.95), 42)
    s.info["sky"] = {"kind": "night", "ink": "night", "stars": 210, "seed": 33, "pole": s.to_picture(c)}


@scene
def end_kal_2(s):
    """The door of the Eklips turns yellow; the old paint stays under it."""
    s.info["inks"] = {"wall": "c9bda4", "frame": "8c93a0", "door": "ecb52e", "old": "b7a68c", "old2": "8f9aa3", "stripe": "c9551f", "floor": "3f5573", "skin": "8d6fb8", "cloth": "3f7a80", "second": "c4633b", "suit": "d8cdb8", "orange": "c9551f", "can": "8c93a0", "wood": "7a4a38", "lamp": "ffdf8f"}
    s.slab([(-6, -0.2), (6, -0.2), (6, 5), (-6, 5)], 0.3, s.ink("wall", axis=(0.0, 0, 1.0), lift=0.05), (0, 1.2, 0), holes=[rounded(0, 1.45, 2.5, 3.0, 0.4)], bevel=0.02)
    s.slab(rounded(0, 1.45, 3.0, 3.5, 0.6), 0.2, s.ink("frame", axis=(0, 0, 1), line=0.7), (0, 1.02, 0), holes=[rounded(0, 1.45, 2.42, 2.92, 0.36)], bevel=0.05)
    for z in (0.35, 1.45, 2.55):
        for sx in (-1, 1):
            s.ball(0.045, s.ink("key", "flat"), (sx * 1.36, 0.88, z), (1, 0.5, 1), sub=2)
    # the leaf: old metal below, a wet yellow edge half way down
    s.slab(rounded(0, 1.45, 2.46, 2.96, 0.38), 0.12, s.ink("old2", axis=(0, 0, 1.0)), (0, 1.16, 0), bevel=0.02)
    s.box((2.44, 0.05, 0.22), s.ink("stripe", axis=(0, 0, 1)), (0, 1.09, 0.72), bevel=0.0)
    rnd = K.random.Random(6)
    edge, x = [], -1.20
    while x < 1.19:                                                        # strokes of a broad brush, side by side
        wide = min(1.20 - x, rnd.uniform(0.15, 0.24))
        if 1.20 - (x + wide) < 0.08:
            wide = 1.20 - x
        low = 1.12 + 0.30 * max(0.0, 0.15 - x) + rnd.uniform(-0.17, 0.15)
        edge += [(x + wide * (0.5 - 0.5 * math.cos(math.pi * i / 8)), low + 0.050 * (1 - math.sin(math.pi * i / 8) ** 0.6)) for i in range(9)]
        x += wide
    top = [(p[0], p[1]) for p in rounded(0, 1.45, 2.40, 2.90, 0.34) if p[1] > 1.6]
    top.sort(key=lambda q: -math.atan2(q[1] - 1.45, q[0]))
    s.slab(edge + [q for q in sorted(top, key=lambda q: math.atan2(q[1] - 1.45, q[0]))], 0.03, s.ink("door", axis=(1.0, 0.0, 0.06), lift=0.08), (0, 1.08, 0), bevel=0.012)
    for x, l in ((-0.72, 0.16), (0.10, 0.22), (0.86, 0.13)):              # drips
        z = min(edge, key=lambda q: abs(q[0] - x))[1]
        s.tube([(x, 1.055, z + 0.05), (x, 1.055, z - l)], 0.018, s.ink("door", "flat"), taper=[0.8, 1.3])
    s.box((14, 9, 0.1), s.ink("floor", axis=(0.0, 1.0, 0.0)), (0, -1.0, -0.05), bevel=0)
    # who paints
    a = s.person("zib", (-1.28, -0.10, 0), 128, 1.0, {"chest": (-2, 6, 0), "neck": (-4, 4, 0), "head": (-10, 0, 0), "arm_r": (-128, 0, 14), "fore_r": (-10, 0, 0), "arm_l": (0, 0, -8), "fore_l": (-20, 26, 0)}, dress(s, cloth="second", second="cloth"))
    g = s.grip(a, "hand_r", (0, -0.10, 0.02))
    s.tube([tuple(g + K.Vector((-0.02, -0.05, -0.12))), tuple(g + K.Vector((0.07, 0.10, 0.12)))], 0.017, s.ink("wood", "flat"))
    s.box((0.16, 0.06, 0.13), s.ink("door", "flat"), tuple(g + K.Vector((0.10, 0.16, 0.19))), (-28, 18, 0), 0.02)
    b = s.person("zab", (1.18, -0.02, 0), 208, 0.98, {"chest": (6, 0, 0), "head": (-6, 10, 0), "arm_l": (-74, 0, -4), "fore_l": (-14, 0, 0), "arm_r": (-6, 0, 6), "fore_r": (-30, -26, 0)}, dress(s, cloth="suit", second="cloth"), head=1.06)
    g = s.grip(b, "hand_l", (0, -0.08, 0.02))
    s.tube([tuple(g + K.Vector((0.02, -0.06, -0.06))), tuple(g + K.Vector((-0.04, 0.14, 0.06)))], 0.014, s.ink("wood", "flat"))
    s.box((0.11, 0.05, 0.09), s.ink("door", "flat"), tuple(g + K.Vector((-0.06, 0.20, 0.10))), (-20, -10, 0), 0.015)
    traveller(s, (0.30, -1.00, 0), 172, look=8)
    for x, y, k in ((-0.62, -0.42, 1.0), (0.72, -0.72, 0.8)):
        s.lathe([(1e-5, 0), (0.13 * k, 0), (0.135 * k, 0.02), (0.135 * k, 0.26 * k), (0.145 * k, 0.28 * k), (0.12 * k, 0.28 * k), (0.12 * k, 0.21 * k), (1e-5, 0.21 * k)], s.ink("can", axis=(0, 0, 1)), (x, y, 0), 36)
        s.lathe([(1e-5, 0.215 * k), (0.119 * k, 0.215 * k)], s.ink("door", "flat"), (x, y, 0), 36)
    s.sun((-0.55, -0.70, 0.65), 2.7)
    s.camera((0.02, -5.2, 1.70), (0.02, 1.0, 1.42), 38)


@scene
def end_kal_3(s):
    """Twenty names on the shelves."""
    s.info["inks"] = {"wall": "3f5a6e", "shelf": "9a5f38", "slate": "ead9b4", "mine": "ecb52e", "letter": "a8452c", "skin": "8d6fb8", "cloth": "3f7a80", "second": "d9a441", "wood": "7a4a38", "lamp": "ffdf8f", "rock": "8a8790", "sand": "c7b299", "gem": "8d6fb8", "gemlight": "c9b3e6", "gold": "e0a52e", "goldlight": "f4d98a", "teal": "4f8f8c", "teallight": "a7d0c8"}
    s.slab([(-6, -0.2), (6, -0.2), (6, 5), (-6, 5)], 0.2, s.ink("wall", axis=(0, 0, 1)), (0, 1.4, 0), bevel=0)
    names = ["mira", "zelan", "dova", "kemi", "abrut", "zinu", "pelo", "saru", "ubet", "zoma", "lira", "banu", "gedo", "tavi", "zeru", "nola", "imbu", "roza", "kade"]
    who = [("standart_gri", "amethyst", ("gem", "gemlight")), ("kumtasi_kehribar", "citrine", ("gold", "goldlight")), ("arduvaz_mavi", "turquoise", ("teal", "teallight")), ("demir_murdum", "quartz", ("sand", "slate")), ("standart_gri", "rose_quartz", ("letter", "slate"))]
    n = 0
    for j in range(4):
        z = 2.62 - j * 0.62
        s.box((4.5, 0.42, 0.05), s.ink("shelf", axis=(0.1, 0.3, 1)), (-0.10, 1.10, z - 0.21), bevel=0.012)
        for i in range(5):
            x = -1.92 + i * 0.88
            last = n == 19
            s.box((0.44, 0.045, 0.20), s.ink("mine" if last else "slate", "wrap", axis=(0.15, 0, 1), lift=0.08, line=0.6), (x - 0.14, 0.93, z - 0.075), (-12, s.rnd.uniform(-2, 2), 0), 0.02)
            if not last:
                s.text(names[n], 0.115, s.ink("letter", "flat"), (x - 0.14, 0.898, z - 0.075), (78, 0, 0), 0.008, bevel=0.0)
            else:
                s.text("z", 0.115, s.ink("letter", "flat"), (x - 0.28, 0.898, z - 0.075), (78, 0, 0), 0.008, bevel=0.0)
            sh, mi, gl = who[(n * 3 + j) % 5]
            gem(s, (x + 0.24, 1.02, z - 0.115), sh, mi, 1.25, 30 * ((n * 7) % 5 - 2), 24, glow=gl)
            n += 1
    s.box((14, 9, 0.1), s.ink("shelf", axis=(0.0, 1.0, 0.0)), (0, -1.0, -0.05), bevel=0)
    a = s.person("zab", (2.02, 0.10, 0), 128 + 90, 1.12, {"chest": (8, 6, 0), "neck": (0, 8, 0), "head": (-2, 12, 5), "arm_l": (-52, 0, -4), "fore_l": (-26, 10, 0), "arm_r": (-14, 0, 6), "fore_r": (-60, -30, 0)}, dress(s))
    g = s.grip(a, "hand_l", (0, -0.08, 0.02))
    s.tube([tuple(g + K.Vector((0.05, -0.05, 0.10))), (1.42, 0.86, 0.70)], 0.011, s.ink("wood", "flat"))
    s.sun((-0.55, -0.65, 0.62), 2.6)
    s.lamp((0.9, -0.2, 2.3), 30, 0.25)
    s.camera((0.80, -3.4, 1.70), (0.80, 1.0, 1.52), 46)


@scene
def end_kal_4(s):
    """Morning: three stones grow warm, the water boils, somebody knocks."""
    s.info["inks"] = {"wall": "c9bda4", "door": "ecb52e", "frame": "8c93a0", "night": NIGHT, "wood": "9a5f38", "orange": "c9551f", "cream": "ead9b4", "rock": "8a8790", "sand": "c7b299", "gem": "8d6fb8", "gemlight": "d9c9ee", "gold": "e0a52e", "goldlight": "f4d98a", "steam": "f3ead6", "skin": "8d6fb8", "cloth": "3f7a80", "second": "c4633b", "lamp": "ffdf8f", "bowl": "3f7a80", "hot": "e2712e", "plate": "46525f"}
    s.slab([(-6, -0.4), (6, -0.4), (6, 5), (-6, 5)], 0.3, s.ink("wall", axis=(0, 0, 1), lift=0.05), (0, 2.4, 0), holes=[rounded(0.62, 1.12, 1.36, 2.5, 0.5)], bevel=0.02)
    hole = [(0.62 + 0.40 * math.cos(math.tau * i / 48), 1.62 + 0.40 * math.sin(math.tau * i / 48)) for i in range(48)]
    s.slab(rounded(0.62, 1.12, 1.34, 2.48, 0.48), 0.12, s.ink("door", axis=(1.0, 0.0, 0.05), lift=0.08), (0, 2.34, 0), holes=[hole], bevel=0.02)
    s.slab(rounded(0.62, 1.12, 1.70, 2.84, 0.66), 0.16, s.ink("frame", axis=(0, 0, 1), line=0.7), (0, 2.18, 0), holes=[rounded(0.62, 1.12, 1.34, 2.48, 0.48)], bevel=0.04)
    s.tube([(0.62 + 0.43 * math.cos(math.tau * i / 28), 2.24, 1.62 + 0.43 * math.sin(math.tau * i / 28)) for i in range(28)], 0.045, s.ink("frame", axis=(0, 0, 1)), closed=True)
    s.person("zib", (0.74, 3.05, -0.45), -10, 1.25, {"head": (4, 4, 7), "arm_l": (-96, 0, 6), "fore_l": (-40, 0, 0)}, dress(s, cloth="cloth", second="second"))
    s.lamp((0.6, 2.62, 2.2), 14, 0.2)
    # the counter
    s.box((7, 1.15, 0.12), s.ink("wood", axis=(0.0, 1.0, 0.1)), (0, 0.45, 0.62), bevel=0.02)
    s.lathe([(1e-5, 0), (0.33, 0), (0.35, 0.03), (0.33, 0.06), (1e-5, 0.06)], s.ink("plate", "ring", axis=(0, 0, 1), centre=(-0.52, 0.42, 0.7)), (-0.52, 0.42, 0.68), 56)
    s.lathe([(0.20, 0.062), (0.235, 0.066), (0.27, 0.062)], s.ink("hot", "flat", emit=3.0), (-0.52, 0.42, 0.68), 56)
    s.prop("hangar_props/props_bench.glb", "Kettle", (-0.52, 0.42, 0.745), (0, 0, 14), 2.7, ("orange", "cream", "frame", "key"), axis=(0.1, 0.0, 1.0))
    for i, (x, y) in enumerate(((-0.26, 0.36), (-0.44, 0.44))):
        pts = [(x + 0.055 * math.sin(j * 1.25 + i * 2) * (0.4 + j * 0.2), y, 1.22 + 0.13 * j) for j in range(9)]
        s.tube(pts, 0.026, s.ink("steam", "flat", lift=0.6), taper=[0.3, 0.9, 1.2, 1.1, 1.0, 0.8, 0.6, 0.4, 0.15])
    gem(s, (0.22, 0.20, 0.785), "standart_gri", "amethyst", 1.9, 20, 16)
    gem(s, (0.56, 0.42, 0.785), "kumtasi_kehribar", "citrine", 1.8, -14, 16, glow=("gold", "goldlight"))
    gem(s, (0.90, 0.18, 0.775), "ani_tasi", "memory_crystal", 1.7, 8, 20, glow=("lamp", "goldlight"))
    s.prop("hangar_props/props_bench.glb", "Mug", (-0.99, 0.10, 0.68), (0, 0, -20), 2.3, ("cream", "orange", "key"))
    s.prop("hangar_props/props_bench.glb", "Mug", (-1.00, 0.66, 0.68), (0, 0, 150), 2.3, ("bowl", "cream", "key"))
    s.sun((-0.68, -0.45, 0.58), 3.0)
    s.camera((0.0, -2.35, 1.52), (0.0, 1.2, 1.24), 42)
    s.info["sky"] = {"kind": "night", "ink": "night", "stars": 80, "seed": 2}



if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--people", default="")
    ap.add_argument("--only", default="")
    ap.add_argument("--size", type=int, default=1320)
    ap.add_argument("--samples", type=int, default=14)
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    os.makedirs(a.out, exist_ok=True)
    K.PEOPLE_BLEND = os.path.join(a.out, "people.blend")
    if a.people:
        K.make_people(a.people, K.PEOPLE_BLEND)
    for n in [x for x in a.only.split(",") if x] or list(SCENES):
        if n == "none":
            continue
        s = Scene(n)
        SCENES[n](s)
        s.shoot(a.out, (a.size, a.size * 10 // 11), samples=a.samples)
