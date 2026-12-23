"""The visitors' corner beside the airlock: the shelf with their presents, and
the crate and the list they leave behind (scripts/station/guest_corner.gd,
scripts/game/guest_list.gd, gift_data.gd).

    bash tools/blender/blender.sh tools/blender/build_gifts.py --
        [--draft folder] [--module Lantern,Chime] [--views "30,18;200,30"] [--size 2048]

One atlas, assets/models/hangar_props/props_gifts.glb. The shelf and the list
are wall pieces (wall plane at z = 0, real heights), the crate stands on the
floor before the wall. A present stands on its board: base centre at the
origin, front to +z. What moves on a present is a mesh of its own with its
origin at the pivot (Lantern + LanternGlow, Scales + ScalesBeam + ScalesPan ...).

The three peoples: Ziravi trades (bronze, cloth, paper), Ubzum builds (carved
stone), Zaleya keeps words (glass, beads, reeds).
"""

import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_hangar_props as P  # noqa: E402
import kit as K  # noqa: E402
from build_hangar_props import X, Y, Z, rx, ry, rz  # noqa: E402
from kit import CREAM, INK, ORANGE  # noqa: E402

TAU = math.tau
W = 1.24                                 # the boards
DEEP = 0.215
BOARDS = (1.30, 1.68, 2.06)              # their top faces
PLUM = "#5b4770"

K.W.KINDS.update({
    "wood_pale": {"c": "b29a86", "r": 0.78, "wood": 1.0},
    "wood_plum": {"c": "6b5361", "r": 0.74, "wood": 1.0},
    "bronze": {"c": "a9804e", "r": 0.4, "m": 0.78},
    "bronze_dark": {"c": "7c6146", "r": 0.46, "m": 0.75},
    "cloth_violet": {"c": "7d66a3", "r": 0.95, "cloth": 1.0},
    "cloth_ochre": {"c": "c59b51", "r": 0.95, "cloth": 1.0},
    "cloth_teal": {"c": "5b8c8a", "r": 0.95, "cloth": 1.0},
    "cloth_rose": {"c": "b87f82", "r": 0.95, "cloth": 1.0},
    "stone_lilac": {"c": "988ea6", "r": 0.86},
    "stone_sand": {"c": "bfa787", "r": 0.86},
    "stone_deep": {"c": "5d586a", "r": 0.84},
    "stone_pale": {"c": "c9c2c4", "r": 0.84},
    "glaze_violet": {"c": "76609c", "r": 0.34},
    "glaze_sand": {"c": "cbb48d", "r": 0.4},
    "water": {"c": "4f9c9d", "r": 0.14},
    "reed": {"c": "c4a06a", "r": 0.66, "wood": 0.7},
    "reed_dark": {"c": "8d6b48", "r": 0.7, "wood": 0.7},
    "glow_lamp": {"c": "f2b765", "r": 0.5, "e": 1.0},
    "glow_line": {"c": "93d3cd", "r": 0.5, "e": 1.0},
})


def hexagon(r, turn=0.0):
    return [(r * math.cos(TAU * i / 6 + turn), r * math.sin(TAU * i / 6 + turn)) for i in range(6)]


# --- what is always there ---------------------------------------------------------------------

def guest_cup(k, p, kind, s=1.0, turn=0.0):
    """The visitors drink from tall cups with a waist and two ears."""
    with k.at(p, yaw=turn, scale=s):
        k.lathe(kind, [(0, 0), (0.026, 0, 0.004), (0.03, 0.018, 0.012), (0.021, 0.045, 0.02), (0.031, 0.098, 0.002), (0.027, 0.099, 0.002), (0.018, 0.05, 0.02), (0, 0.03)], (0, 0, 0), Y, 26, name="Cup")
        k.torus("bronze", 0.0222, 0.0022, (0, 0.045, 0), Y, 22, 6)
        for sx in (-1, 1):
            k.tube(kind, [(sx * 0.027, 0.082, 0), (sx * 0.044, 0.078, 0), (sx * 0.041, 0.056, 0), (sx * 0.0235, 0.05, 0)], 0.0035, 7, 5)


def guest_shelf(k):
    """Three boards. One end of each holds what has always stood there, the
    rest waits for presents."""
    for i, y in enumerate(BOARDS):
        k.rbox("wood", (W, 0.034, DEEP), (0, y - 0.017, DEEP / 2 + 0.004), r=0.018, bevel=0.006)
        k.rbox("wood_dark", (W - 0.02, 0.05, 0.016), (0, y + 0.02, 0.011), r=0.006, axis="z", bevel=0.004)
        for sx in (-1, 1):
            P.bracket(k, sx * 0.5, y - 0.034, DEEP - 0.03)
            k.screw((sx * 0.5, y - 0.21, 0.031), Z)
    # board 1, left: cups for whoever comes, on a cloth
    y = BOARDS[0]
    k.rbox("cloth_ochre", (0.25, 0.004, 0.17), (-0.46, y + 0.002, 0.115), r=0.012, bevel=0.001)
    guest_cup(k, (-0.525, y + 0.004, 0.085), "glaze_violet", 1.0, 20)
    guest_cup(k, (-0.44, y + 0.004, 0.13), "glaze_sand", 0.94, -30)
    guest_cup(k, (-0.375, y + 0.004, 0.075), "glaze_violet", 0.9, 70)
    # board 2, right: a small plant and a round tin
    y = BOARDS[1]
    P.plant_pot(k, (0.5, y, 0.115), 0.05, "terracotta", 8, 11, 1.0)
    k.lathe("navy_soft", [(0, 0), (0.036, 0, 0.004), (0.036, 0.062, 0.003), (0.0385, 0.063, 0.002), (0.0385, 0.08, 0.005), (0, 0.082)], (0.385, y, 0.1), Y, 28)
    k.wrap(k.sheet.draw(200, 80, P.glyphs("nemi", CREAM)), (0.05, 0.022), 0.036, (0.385, y + 0.034, 0.1), Y, (-0.25, 0, 1), "navy_soft")
    # board 3, left: rolled star charts and a box
    y = BOARDS[2]
    k.rbox("orange_soft", (0.17, 0.08, 0.13), (-0.5, y + 0.04, 0.1), r=0.012, bevel=0.006)
    k.rbox("cream", (0.176, 0.026, 0.136), (-0.5, y + 0.082, 0.1), r=0.013, bevel=0.005)
    k.decal(k.sheet.draw(220, 64, K.tape("FİNCAN", like=("FİNCAN",))), (0.09, 0.024), (-0.5, y + 0.036, 0.1652), Z, Y, "orange_soft")
    for j, (dx, dy, dz, kind) in enumerate(((0, 0.018, 0.06, "paper"), (0.045, 0.018, 0.075, "cream_soft"), (0.022, 0.053, 0.068, "paper"))):
        with k.at((-0.35 + dx, y + dy, dz + 0.05), yaw=8 - 7 * j):
            k.lathe(kind, [(0.0175, -0.085), (0.0175, 0.085, 0.001), (0.015, 0.085), (0.0135, 0.07), (0.0135, -0.085)], (0, 0, 0), Z, 18, k=2)
            k.torus(("cloth_orange", "cloth_navy", "cloth_violet")[j], 0.0182, 0.0028, (0, 0, 0.02), Z, 18, 6)
    # the name of the shelf on the lowest board's edge, in both tongues
    k.decal(k.sheet.draw(420, 60, K.tape("KONUK RAFI")), (0.19, 0.024), (-0.1, BOARDS[0] - 0.017, DEEP + 0.0042), Z, Y, "wood")
    k.decal(k.sheet.draw(330, 56, P.glyphs("tavu ba zuva", "#4a3a2c")), (0.15, 0.024), (0.12, BOARDS[0] - 0.017, DEEP + 0.0042), Z, Y, "wood")
    # a peg rail below: a cloth for hands; the middle pegs hold the list, the quilt hangs before the last
    ry_ = 1.215
    k.rbox("wood_dark", (0.94, 0.04, 0.018), (0, ry_, 0.009), r=0.012, axis="z", bevel=0.005)
    for x in (-0.4, -0.13, 0.13, 0.4):
        k.lathe("orange", [(0, -0.002), (0.008, 0.0), (0.0065, 0.036, 0.006), (0.011, 0.05, 0.005), (0, 0.054)], (x, ry_, 0.016), (0, 0.16, 1), 14)
    k.tube("cloth_cream", [(-0.4, ry_ + 0.004, 0.054), (-0.41, ry_ - 0.05, 0.05), (-0.405, ry_ - 0.14, 0.046)], 0.03, 9, 5, rfn=lambda t: 0.35 + 0.9 * t)
    k.tube("cloth_cream", [(-0.398, ry_ + 0.004, 0.058), (-0.375, ry_ - 0.06, 0.056), (-0.372, ry_ - 0.18, 0.05)], 0.03, 9, 5, rfn=lambda t: 0.3 + 0.9 * t)
    k.tube("cloth_orange", [(-0.4, ry_ - 0.118, 0.05), (-0.39, ry_ - 0.121, 0.079)], 0.004, 6, 2)


def guest_crate(k):
    """The visitors' crate: pale slats in a bronze-shod frame, rope ears, a
    padded floor at BED the stones lie on. Its middle is 0.28 m off the wall."""
    w, h, d = 0.7, 0.36, 0.42
    with k.at((0, 0, 0.28)):
        for sx in (-1, 1):
            k.rbox("wood_plum", (0.06, 0.05, d + 0.05), (sx * 0.24, 0.025, 0), r=0.012, axis="x", bevel=0.006)
        k.tub("cloth_violet", (w - 0.05, h - 0.07, d - 0.05), 0.012, 0.02, (0, 0.05, 0), 0.0, 0.02, name="Lining")
        k.blob("cloth_violet", (w - 0.075, 0.06, d - 0.075), (0, 0.196, 0), 0.35, 0.25, 28, 8, tint=0.94, name="Bed")
        for sx in (-1, 1):
            for sz in (-1, 1):
                k.rbox("wood_plum", (0.046, h, 0.046), (sx * (w / 2 - 0.023), h / 2 + 0.045, sz * (d / 2 - 0.023)), r=0.008, bevel=0.005)
                k.rbox("bronze", (0.054, 0.036, 0.054), (sx * (w / 2 - 0.023), h + 0.034, sz * (d / 2 - 0.023)), r=0.01, bevel=0.005)
                k.rbox("bronze_dark", (0.052, 0.026, 0.052), (sx * (w / 2 - 0.023), 0.075, sz * (d / 2 - 0.023)), r=0.009, bevel=0.004)
        rnd = random.Random(4)
        for i in range(3):
            y = 0.115 + i * 0.104
            for s in (-1, 1):
                k.rbox("wood_pale", (w - 0.06, 0.092, 0.016), (0, y + rnd.uniform(-0.002, 0.002), s * (d / 2 - 0.013)), r=0.006, axis="z", bevel=0.005, tint=rnd.uniform(0.9, 1.05))
                k.rbox("wood_pale", (0.016, 0.092, d - 0.06), (s * (w / 2 - 0.013), y + rnd.uniform(-0.002, 0.002), 0), r=0.006, axis="x", bevel=0.005, tint=rnd.uniform(0.9, 1.05))
                for sx in (-1, 1):
                    k.screw((sx * (w / 2 - 0.064), y, s * (d / 2 - 0.005)), (0, 0, s), 0.0055, "bronze_dark")
        # rope ears
        for sx in (-1, 1):
            x = sx * (w / 2 - 0.004)
            k.tube("cloth_ochre", [(x, 0.32, -0.085), (x + sx * 0.03, 0.312, -0.08), (x + sx * 0.05, 0.26, -0.045), (x + sx * 0.053, 0.245, 0), (x + sx * 0.05, 0.26, 0.045), (x + sx * 0.03, 0.312, 0.08), (x, 0.32, 0.085)], 0.0105, 9, 5)
            for sz in (-1, 1):
                k.blob("cloth_ochre", (0.03, 0.034, 0.034), (x + sx * 0.012, 0.32, sz * 0.088), seg=12, rings=8)
        # a slate on the front with their word for it
        k.rbox("stone_deep", (0.25, 0.076, 0.012), (0, 0.22, d / 2 + 0.002), r=0.012, axis="z", bevel=0.004)
        k.decal(k.sheet.draw(360, 104, P.glyphs("tolu vire", "#e7dcc6")), (0.22, 0.06), (0, 0.22, d / 2 + 0.0081), Z, Y, "stone_deep")


BED = 0.226                              # height the stones lie at, for the script


def list_sheet(k):
    """The list itself: a long strip of their paper on a peg, script, and rounds to fill."""
    w, h = 0.27, 0.47

    def art(d, a, b, im):
        d.rectangle((0, 0, a, b), fill="#e9dcc2")
        rnd = random.Random(3)
        for i in range(60):
            x, y = rnd.uniform(0, a), rnd.uniform(0, b)
            d.line((x, y, x + rnd.uniform(-1, 1) * a * 0.03, y + rnd.uniform(4, 16)), fill="#dfcfb0", width=2)
        d.rectangle((a * 0.04, b * 0.02, a * 0.96, b * 0.98), outline=PLUM, width=3)
        K.text_fit(d, (a * 0.1, b * 0.045, a * 0.9, b * 0.135), "tolu ba", "Zuva", PLUM)
        d.line((a * 0.1, b * 0.158, a * 0.9, b * 0.152), fill=PLUM, width=4)
        rows = (("rilu", 3), ("dovo sela", 2), ("mirra", 4), ("urano", 1), ("lume tir", 2))
        for i, (t, n) in enumerate(rows):
            y = b * (0.235 + 0.128 * i)
            K.text_fit(d, (a * 0.1, y - b * 0.032, a * (0.1 + 0.055 * len(t)), y + b * 0.032), t, "Zuva", "#3d3446", "lm")
            for j in range(n):
                x = a * (0.88 - 0.085 * j)
                r = a * 0.03
                d.ellipse((x - r, y - r, x + r, y + r), outline=ORANGE, width=4)
            d.line((a * 0.1, y + b * 0.062, a * 0.9, y + b * 0.06), fill="#c9b690", width=2)
        # the giver's mark: three fingers dipped in violet
        for j, (dx, dy, l) in enumerate(((-0.07, 0.0, 0.05), (0.0, -0.012, 0.06), (0.07, 0.0, 0.05))):
            cx, cy = a * (0.74 + dx), b * (0.905 + dy)
            d.ellipse((cx - a * 0.026, cy - b * l * 0.6, cx + a * 0.026, cy + b * l * 0.6), fill="#8a70b0")
    region = k.sheet.draw(560, 976, art)
    # it hangs a little away from the wall and rolls up at the foot
    import bmesh
    n = 16
    side = []
    for i in range(n + 1):
        t = i / n
        z = 0.052 - 0.022 * t + 0.006 * math.sin(t * 5.0)
        y = -h * t
        if t > 0.86:
            q = (t - 0.86) / 0.14 * 2.6
            y = -h * 0.86 - 0.024 * math.sin(q)
            z = 0.0352 + 0.024 * (1 - math.cos(q))
        side.append((y, z))
    lens = [0.0]
    for a, b in zip(side, side[1:]):
        lens.append(lens[-1] + math.dist(a, b))
    for back in (False, True):
        bm = bmesh.new()
        rows = []
        for (y, z) in side:
            rows.append([bm.verts.new((x, y, z - (0.0012 if back else 0.0))) for x in (-w / 2, -w / 6, w / 6, w / 2)])
        for r0, r1 in zip(rows, rows[1:]):
            for j in range(3):
                f = (r0[j], r1[j], r1[j + 1], r0[j + 1])
                bm.faces.new(tuple(reversed(f)) if back else f)
        x0, y0, x1, y1 = region
        s = float(k.sheet.size)
        ys = [p[0] for p in side]

        def uv(co):
            # the vertex's place along the strip: nearest point of the side line
            i = min(range(len(side)), key=lambda m: (side[m][0] - co.y) ** 2 + (side[m][1] - co.z) ** 2)
            return ((x0 + (x1 - x0) * (co.x / w + 0.5)) / s, 1.0 - (y0 + (y1 - y0) * lens[i] / lens[-1]) / s)
        k.add(bm, "paper", "Print" if not back else "Back", 0.0, print_uv=None if back else uv)
    k.rbox("wood_plum", (w + 0.03, 0.022, 0.016), (0, -0.002, 0.052), r=0.009, axis="z", bevel=0.004)
    k.tube("cloth_violet", [(-w * 0.42, 0.006, 0.052), (-0.07, 0.05, 0.05), (0, 0.062, 0.048), (0.07, 0.05, 0.05), (w * 0.42, 0.006, 0.052)], 0.003, 6, 5)


# --- Ziravi: things for the road and the market -----------------------------------------------------

def lantern(k):
    with k.coarse(0.7):
        _lantern(k)


def _lantern(k):
    k.prism("bronze", hexagon(0.074), 0.0, 0.014, "y", bevel=0.004)
    k.prism("bronze_dark", hexagon(0.066), 0.014, 0.026, "y", bevel=0.003)
    for i in range(6):
        a = TAU * i / 6
        c, s = math.cos(a), math.sin(a)
        k.cyl("bronze", 0.0046, 0.0046, 0.166, (0.061 * c, 0.108, 0.061 * s), Y, 10, 0.001)
        k.blob("bronze_dark", (0.014, 0.014, 0.014), (0.061 * c, 0.108, 0.061 * s), seg=10, rings=6)
        # a crossing of two bent wires before every pane
        b = a + TAU / 12
        n = Vector((math.cos(b), 0, math.sin(b)))
        t = Vector((-n.z, 0, n.x))
        for q in (-1, 1):
            pts = [n * 0.0555 + t * (q * 0.027 * math.cos(v * math.pi)) + Vector((0, 0.03 + 0.156 * v, 0)) for v in (0.0, 0.25, 0.5, 0.75, 1.0)]
            k.tube("bronze_dark", pts, 0.0017, 6, 3)
    k.prism("bronze_dark", hexagon(0.069), 0.19, 0.2, "y", bevel=0.003)
    k.prism("bronze", hexagon(0.082), 0.2, 0.211, "y", bevel=0.004)
    k.lathe("bronze", [(0.066, 0.209), (0.058, 0.226, 0.012), (0.03, 0.244, 0.02), (0.024, 0.262, 0.004), (0, 0.264)], (0, 0, 0), Y, 24)
    for i in range(6):
        a = TAU * i / 6 + TAU / 12
        k.cyl("bronze_dark", 0.0055, 0.0055, 0.006, (0.047 * math.cos(a), 0.2275, 0.047 * math.sin(a)), (math.cos(a) * 0.7, 1, math.sin(a) * 0.7), 10, 0.001)
    k.torus("bronze", 0.0225, 0.0035, (0, 0.284, 0), Z, 24, 8)
    # a ribbon from the last road, tied to the ring
    k.tube("cloth_violet", [(0.004, 0.268, 0.008), (0.03, 0.262, 0.02), (0.05, 0.232, 0.034), (0.047, 0.19, 0.05), (0.052, 0.158, 0.058)], 0.0052, 7, 4, rfn=lambda t: 0.8 + 0.35 * math.sin(t * 6))
    k.blob("cloth_violet", (0.018, 0.014, 0.018), (0.002, 0.269, 0.007), seg=10, rings=6)


def lantern_glow(k):
    k.prism("glow_lamp", hexagon(0.0525), 0.027, 0.189, "y", bevel=0.002, name="Glow")


def scales(k):
    k.lathe("wood_plum", [(0, 0), (0.066, 0, 0.004), (0.064, 0.012, 0.008), (0.03, 0.022, 0.014), (0.014, 0.034, 0.006), (0, 0.036)], (0, 0, 0), Y, 30)
    k.torus("bronze", 0.058, 0.003, (0, 0.0115, 0), Y, 30, 6)
    k.lathe("bronze", [(0, 0.03), (0.009, 0.032, 0.002), (0.0065, 0.06, 0.02), (0.0065, 0.2, 0.02), (0.0095, 0.232, 0.004), (0.004, 0.246, 0.004), (0, 0.262)], (0, 0, 0), Y, 18)
    k.torus("bronze_dark", 0.0085, 0.0022, (0, 0.075, 0), Y, 16, 6)
    k.torus("bronze_dark", 0.0085, 0.0022, (0, 0.19, 0), Y, 16, 6)
    # its weights, the biggest one long gone
    for i, (r, h) in enumerate(((0.0095, 0.02), (0.0078, 0.016), (0.0062, 0.012))):
        a = 0.9 + 0.42 * i
        p = Vector((0.044 * math.cos(a), 0.0145, 0.044 * math.sin(a)))
        k.lathe("bronze", [(0, 0), (r, 0, 0.0015), (r * 0.92, h * 0.6, 0.002), (r * 0.35, h * 0.72, 0.002), (r * 0.5, h, 0.002), (0, h * 1.04)], p, Y, 14)


def scales_beam(k):
    """Origin at the pivot, 0.236 up the post, a little before it."""
    k.tube("bronze", [(-0.085, 0.004, 0), (-0.055, 0.011, 0), (0, 0.004, 0), (0.055, 0.011, 0), (0.085, 0.004, 0)], 0.0042, 9, 6, rfn=lambda t: 1.35 - 1.1 * abs(t - 0.5))
    for s in (-1, 1):
        k.torus("bronze_dark", 0.0055, 0.0016, (s * 0.087, -0.0015, 0), Z, 14, 6)
    k.prism("bronze_dark", [(-0.0045, 0.004), (0.0045, 0.004), (0.0, 0.05)], -0.0012, 0.0012, "z", (0, 0, 0.004), 0.0005, 1)
    k.cyl("bronze_dark", 0.0075, 0.0075, 0.016, (0, 0.004, 0), Z, 14, 0.002)


def scales_pan(k):
    """Origin where its three strings meet."""
    for i in range(3):
        a = TAU * i / 3 + 0.5
        k.tube("cloth_ochre", [(0, 0, 0), (0.0385 * math.cos(a), -0.12, 0.0385 * math.sin(a))], 0.0012, 5, 1, smooth=False)
    k.lathe("bronze", [(0, -0.134), (0.024, -0.132, 0.02), (0.041, -0.1195, 0.0015), (0.0395, -0.1185, 0.0015), (0.022, -0.1295, 0.02), (0, -0.131)], (0, 0, 0), Y, 24)


def quilt(k):
    """Folded on its board, one end hanging over the edge: every patch from
    another stop."""
    rnd = random.Random(12)
    w = 0.232
    kinds = ["cloth_violet", "cloth_ochre", "cloth_teal", "cloth_cream", "cloth_rose", "cloth_navy", "cloth_orange", "cloth_green"]
    for i in range(3):
        k.rbox(("cloth_violet", "cloth_cream", "cloth_violet")[i], (w - 0.004 * i, 0.021, 0.176 - 0.006 * i), (0.001 * i, 0.011 + 0.021 * i, -0.012), r=0.01, axis="x", bevel=0.008, segs=3)
    # the way of the top layer: over the top, round the front edge, down
    edge = P.K.smooth_path([(0, 0.0665, -0.088), (0, 0.067, 0.0), (0, 0.064, 0.074), (0, 0.045, 0.104), (0, 0.0, 0.113), (0, -0.09, 0.114), (0, -0.185, 0.121)], 6)
    lens = [0.0]
    for a, b in zip(edge, edge[1:]):
        lens.append(lens[-1] + (b - a).length)

    def along(s):
        for a, b, la, lb in zip(edge, edge[1:], lens, lens[1:]):
            if s <= lb or b is edge[-1]:
                return a + (b - a) * ((s - la) / (lb - la)), (b - a).normalized()
    cols, rows = 4, 7
    step = lens[-1] / rows
    last = -1
    for r in range(rows):
        p, t = along((r + 0.5) * step)
        n = Vector((0, t.z, -t.y))
        if n.y < -0.2:
            n = -n
        m = Matrix((Vector((1, 0, 0)), -t, Vector((1, 0, 0)).cross(-t))).transposed().to_4x4()
        for c in range(cols):
            q = rnd.choice([x for x in range(8) if x != last])
            last = q
            x = (c - (cols - 1) / 2) * w / cols
            wave = 0.003 * math.sin(c * 1.9 + r * 0.8) * (1.0 if r > 2 else 0.3)
            k.blob(kinds[q], (w / cols + 0.003, step + 0.004, 0.015), p + n * wave + Vector((x, 0, 0)), 0.32, 0.3, 14, 8, tint=rnd.uniform(0.9, 1.06), name="Patch", rot=m)
    p, t = along(lens[-1])
    k.tube("cloth_navy", [(-w / 2, p.y - 0.004, p.z), (-w / 4, p.y - 0.006, p.z + 0.003), (0, p.y - 0.004, p.z - 0.001), (w / 4, p.y - 0.006, p.z + 0.003), (w / 2, p.y - 0.004, p.z)], 0.0058, 7, 5)
    for i in range(7):
        x = -w / 2 + 0.006 + (w - 0.012) * i / 6
        k.tube("cloth_ochre", [(x, p.y - 0.004, p.z), (x + 0.002, p.y - 0.022, p.z + 0.002), (x - 0.001, p.y - 0.036, p.z)], 0.0034, 6, 3, rfn=lambda t: 0.7 + 0.7 * t)


# --- Ubzum: carved stone ------------------------------------------------------------------------

def bird(k):
    """A stone bird on a stone, wings folded; the head turns (BirdHead)."""
    k.blob("stone_deep", (0.15, 0.034, 0.12), (0, 0.014, 0), 0.5, 0.75, 20, 8, name="Rock", fn=lambda c: Vector((c.x * (1 + 0.05 * math.sin(c.z * 60)), c.y, c.z * (1 + 0.06 * math.sin(c.x * 50 + 1)))))
    for sx in (-1, 1):
        k.tube("bronze", [(sx * 0.016, 0.028, 0.004), (sx * 0.017, 0.05, 0.0), (sx * 0.013, 0.07, -0.004)], 0.0036, 8, 3)
        for a in (-0.5, 0.0, 0.5):
            k.tube("bronze", [(sx * 0.016, 0.032, 0.004), (sx * 0.016 + 0.012 * math.sin(a), 0.0325, 0.004 + 0.015 * math.cos(a)), (sx * 0.016 + 0.02 * math.sin(a), 0.03, 0.004 + 0.022 * math.cos(a))], 0.0023, 6, 2)

    def body(c):
        t = c.z / 0.075                                      # -1 tail .. 1 breast
        s = 1.0 - 0.42 * max(0.0, -t) ** 1.3
        return Vector((c.x * s, c.y * (1.0 - 0.3 * max(0.0, -t)) + 0.018 * max(0.0, t) ** 2 + 0.004 * max(0.0, -t), c.z))
    b = k.blob("stone_lilac", (0.082, 0.082, 0.15), (0, 0.1, -0.004), 0.92, 0.95, 26, 16, name="Body", fn=body)
    del b
    # tail: three long feathers
    for j, a in enumerate((-9, 0, 9)):
        with k.at((0, 0.104, -0.058), yaw=a, pitch=-14):
            k.rbox("stone_lilac", (0.02, 0.009, 0.078), (0, 0.002 * (j == 1), -0.036), r=0.008, bevel=0.003, tint=0.93 + 0.07 * (j == 1))
    # wings: a raised shield on each side, feathers cut into it
    for sx in (-1, 1):
        with k.at((sx * 0.0365, 0.108, -0.012), yaw=sx * 6, roll=sx * -10):
            k.blob("stone_pale", (0.015, 0.056, 0.106), (0, 0, 0), 0.8, 0.8, 18, 10, name="Wing", fn=lambda c: Vector((c.x, c.y * (0.62 + 0.38 * min(1.0, (c.z + 0.06) / 0.08)), c.z)))
            for j in range(3):
                k.tube("stone_deep", [(sx * 0.0072, 0.013 - 0.013 * j, 0.034 - 0.006 * j), (sx * 0.0082, 0.009 - 0.013 * j, 0.0), (sx * 0.006, 0.004 - 0.009 * j, -0.036)], 0.0014, 5, 3)
    k.torus("bronze", 0.0245, 0.0026, (0, 0.142, 0.044), (0, 1, 0.45), 22, 6)


def bird_head(k):
    """Origin at the neck, 0.142 up and 0.044 to the front."""
    k.blob("stone_lilac", (0.05, 0.052, 0.054), (0, 0.022, 0.004), seg=20, rings=12)
    k.tube("stone_lilac", [(0, -0.006, -0.002), (0, 0.012, 0.0)], 0.0215, 14, 2)
    k.lathe("bronze", [(0, -0.006), (0.0092, -0.004, 0.002), (0.005, 0.014, 0.008), (0, 0.025)], (0, 0.02, 0.027), (0, -0.22, 1), 14)
    for sx in (-1, 1):
        k.torus("stone_deep", 0.0068, 0.0015, (sx * 0.0212, 0.028, 0.0135), (sx, 0.12, 0.42), 14, 5)
        k.blob("bronze", (0.0085, 0.0085, 0.0085), (sx * 0.0208, 0.028, 0.0133), seg=10, rings=6)
    for j in range(3):
        k.tube("stone_pale", [(0, 0.044 - 0.003 * j, 0.004 - 0.008 * j), (0, 0.06 - 0.004 * j, -0.006 - 0.012 * j)], 0.004, 7, 2, rfn=lambda t: 1.1 - 0.7 * t)


def bowl(k):
    k.torus("cloth_rose", 0.044, 0.0095, (0, 0.0085, 0), Y, 28, 8)
    k.lathe("stone_sand", [(0, 0.012), (0.04, 0.012, 0.006), (0.088, 0.05, 0.03), (0.104, 0.098, 0.003), (0.097, 0.1, 0.003), (0.08, 0.056, 0.03), (0.036, 0.024, 0.012), (0, 0.022)], (0, 0, 0), Y, 56, name="Bowl", k=4, bumps=(14, 0.034))
    k.torus("bronze", 0.1, 0.0028, (0, 0.1, 0), Y, 40, 6)
    # carved band
    for i in range(14):
        a = TAU * i / 14
        c, s = math.cos(a), math.sin(a)
        k.tube("stone_deep", [(0.1035 * c, 0.088, 0.1035 * s), (0.099 * c, 0.068, 0.099 * s), (0.083 * c, 0.043, 0.083 * s)], 0.0024, 6, 3, rfn=lambda t: 1.2 - 0.8 * t)
    # the stick lies across it
    a, b = Vector((-0.118, 0.115, 0.05)), Vector((0.095, 0.107, 0.0))
    k.tube("wood_plum", [a, (a + b) / 2, b], 0.0052, 9, 3)
    d = (b - a).normalized()
    k.blob("cloth_ochre", (0.026, 0.026, 0.04), a + d * 0.012, seg=14, rings=10, rot=K.basis_from(d).to_4x4() @ rx(90))
    k.torus("bronze", 0.0066, 0.0015, a + d * 0.034, d, 14, 5)


def doorstone(k):
    """A stone to hold on the way in: worn hollow by palms, their road cut round it."""
    k.torus("cloth_ochre", 0.05, 0.0155, (0, 0.0145, 0), Y, 30, 9)
    k.torus("cloth_violet", 0.05, 0.0052, (0, 0.0295, 0), Y, 30, 6)

    def worn(c):
        a = math.hypot((c.x + 0.006) / 0.056, c.z / 0.042)
        dent = 0.02 * max(0.0, 1.0 - a * a) ** 1.4 if c.y > 0 else 0.0
        return Vector((c.x * (1 + 0.04 * math.sin(c.z * 38)), c.y - dent, c.z * (1 + 0.03 * math.sin(c.x * 31 + 2))))
    k.blob("stone_deep", (0.176, 0.096, 0.136), (0, 0.07, 0), 0.93, 0.95, 34, 20, name="Stone", fn=worn)


def _road(t):
    """The cut line round the stone (0 .. 1): twice round, up and down."""
    a = TAU * t
    y = 0.07 + 0.013 * math.sin(3 * a)
    r = math.sqrt(max(0.0, 1.0 - ((y - 0.07) / 0.048) ** 2))
    x, z = 0.088 * r * math.cos(a), 0.068 * r * math.sin(a)
    return Vector((x * (1 + 0.04 * math.sin(z * 38)) * 1.004, y, z * (1 + 0.03 * math.sin(x * 31 + 2)) * 1.004))


def doorstone_line(k):
    k.tube("glow_line", [_road(i / 48) for i in range(48)], 0.0021, 6, 1, True, name="Glow", smooth=False)
    for i in range(6):
        p = _road((i + 0.5) / 6)
        k.blob("glow_line", (0.0075, 0.0075, 0.0075), p, seg=8, rings=5, name="Glow")


# --- Zaleya: water, words, wind --------------------------------------------------------------------

def chime(k):
    """Three glasses hang in an arch (ChimeA, ChimeB, ChimeC at CHIMES)."""
    k.rbox("wood_plum", (0.236, 0.018, 0.09), (0, 0.009, 0), r=0.03, bevel=0.005)
    k.rbox("wood_pale", (0.2, 0.006, 0.062), (0, 0.0205, 0), r=0.02, bevel=0.002)
    k.tube("wood_plum", [(-0.098, 0.018, 0), (-0.104, 0.1, 0), (-0.09, 0.2, 0), (-0.045, 0.258, 0), (0, 0.27, 0), (0.045, 0.258, 0), (0.09, 0.2, 0), (0.104, 0.1, 0), (0.098, 0.018, 0)], 0.0085, 11, 6, rfn=lambda t: 1.15 - 0.4 * math.sin(math.pi * t))
    k.tube("bronze", [(-0.093, 0.196, 0), (0, 0.2, 0), (0.093, 0.196, 0)], 0.0036, 8, 3)
    for sx in (-1, 1):
        k.torus("bronze", 0.0105, 0.0028, (sx * 0.1, 0.028, 0), Y, 16, 6)
        k.torus("bronze", 0.0104, 0.0028, (sx * 0.0935, 0.195, 0), (sx * 0.35, 1, 0), 16, 6)
    for x in (-0.056, 0.0, 0.056):
        k.torus("bronze_dark", 0.005, 0.0014, (x, 0.198, 0), X, 14, 5)
    k.blob("cloth_teal", (0.02, 0.018, 0.02), (0, 0.27, 0.006), seg=12, rings=8)
    k.tube("cloth_teal", [(0, 0.268, 0.012), (0.008, 0.25, 0.018), (0.006, 0.228, 0.016)], 0.0035, 6, 3)


def chime_glass(fill, r=0.0225, h=0.082):
    """One glass, origin where it hangs; `fill` = how high the water stands."""
    def make(k):
        k.tube("cloth_teal", [(0, 0, 0), (0, -0.02, 0)], 0.0014, 5, 1, smooth=False)
        k.lathe("bronze", [(0, -0.018), (0.006, -0.019, 0.002), (0.0125, -0.026, 0.004), (0.0135, -0.036, 0.002), (0, -0.036)], (0, 0, 0), Y, 20)
        y0 = -0.036 - h
        level = y0 + h * fill
        rr = lambda y: r * (1.0 - 0.42 * max(0.0, (y - (y0 + h * 0.5)) / (h * 0.5)) ** 1.6)  # noqa: E731
        k.lathe("water", [(0, y0), (r * 0.72, y0 + 0.001, 0.008), (r, y0 + h * 0.22, 0.012), (rr(level), level)], (0, 0, 0), Y, 24, name="Water")
        k.torus("glow_line", rr(level) * 0.985, 0.0011, (0, level, 0), Y, 24, 5, name="Glow")
        k.lathe("tint_glass", [(rr(level), level), (rr((level - 0.036) / 2), (level - 0.036) / 2, 0.01), (0.0125, -0.036)], (0, 0, 0), Y, 24, name="Glass")
    return make


def beads(k):
    """The stand of the word string (BeadsString hangs on its arm at 0.262)."""
    k.lathe("wood_pale", [(0, 0), (0.058, 0, 0.004), (0.056, 0.012, 0.008), (0.018, 0.02, 0.012), (0.01, 0.03, 0.004), (0, 0.032)], (0, 0, 0), Y, 28)
    k.torus("cloth_teal", 0.05, 0.0024, (0, 0.0125, 0), Y, 28, 6)
    k.lathe("wood_pale", [(0, 0.025), (0.0085, 0.026, 0.002), (0.0062, 0.05, 0.02), (0.0062, 0.236, 0.02), (0.0098, 0.25, 0.004), (0.0098, 0.262, 0.004), (0.004, 0.276, 0.004), (0, 0.29)], (0, 0, 0), Y, 16)
    k.tube("wood_pale", [(-0.095, 0.268, 0), (-0.05, 0.257, 0), (0, 0.255, 0), (0.05, 0.257, 0), (0.095, 0.268, 0)], 0.0056, 9, 5, rfn=lambda t: 1.2 - 0.8 * abs(t - 0.5))
    for sx in (-1, 1):
        k.blob("wood_plum", (0.017, 0.017, 0.017), (sx * 0.097, 0.2695, 0), seg=12, rings=8)


def beads_string(k):
    """Origin at the middle of the arm. A bead is a word: no two neighbours alike."""
    rnd = random.Random(9)
    kinds = ["glaze_violet", "water", "glaze_sand", "stone_pale", "cloth_orange", "bronze", "stone_deep", "glaze_violet", "cloth_navy"]
    for s, (x0, x1, drop, z, n) in enumerate(((-0.078, 0.03, 0.16, 0.009, 17), (-0.036, 0.078, 0.2, 0.013, 21))):
        pts = []
        for i in range(n * 4 + 1):
            t = i / (n * 4)
            u = 2 * t - 1
            pts.append(Vector((x0 + (x1 - x0) * t, 0.004 - drop * (1 - abs(u) ** 3.2), z + 0.002 * math.sin(t * 9))))
        k.tube("cloth_cream", pts[::2], 0.0011, 5, 1, smooth=False)
        lens = [0.0]
        for a, b in zip(pts, pts[1:]):
            lens.append(lens[-1] + (b - a).length)
        last = None
        for i in range(n):
            d = lens[-1] * (i + 0.5) / n
            j = next(q for q in range(1, len(lens)) if lens[q] >= d)
            p = pts[j - 1].lerp(pts[j], (d - lens[j - 1]) / (lens[j] - lens[j - 1]))
            t = (pts[j] - pts[j - 1]).normalized()
            kind = rnd.choice([q for q in kinds if q != last])
            last = kind
            r = 0.0058 + 0.0034 * rnd.random() + (0.003 if i == n // 2 else 0.0)
            rot = K.basis_from(t).to_4x4()
            shape = (i + s) % 4
            if shape == 0:
                k.blob(kind, (r * 2, r * 2, r * 2), p, seg=12, rings=8, name="Bead")
            elif shape == 1:
                k.blob(kind, (r * 1.7, r * 2.7, r * 1.7), p, 0.6, 1.0, 12, 8, name="Bead", rot=rot)
            elif shape == 2:
                k.blob(kind, (r * 2.4, r * 1.2, r * 2.4), p, 0.7, 1.0, 14, 7, name="Bead", rot=rot)
            else:
                k.blob(kind, (r * 1.9, r * 1.9, r * 1.9), p, 0.45, 0.45, 12, 8, name="Bead", rot=rot)


def whistle(k):
    """Its rest (the pipes are WhistlePipes)."""
    k.rbox("stone_pale", (0.15, 0.018, 0.07), (0, 0.009, 0), r=0.022, bevel=0.005)
    for sx in (-1, 1):
        k.tube("bronze", [(sx * 0.046, 0.016, -0.012), (sx * 0.05, 0.045, -0.016), (sx * 0.05, 0.062, -0.008), (sx * 0.05, 0.06, 0.012), (sx * 0.05, 0.072, 0.02)], 0.0034, 8, 4)
        k.torus("bronze", 0.006, 0.002, (sx * 0.046, 0.0185, -0.012), Y, 14, 6)


def whistle_pipes(k):
    """Seven reeds in a bow, longest in the middle of the wind. Origin where they rest."""
    n = 7
    for i in range(n):
        u = i / (n - 1) * 2 - 1
        ln = 0.17 - 0.07 * (i / (n - 1))
        with k.at((u * 0.072, 0.004 + 0.010 * u * u, 0.0), roll=-u * 9, pitch=-22):
            kind = "reed" if i % 2 == 0 else "reed_dark"
            k.lathe(kind, [(0.0072, -ln * 0.42), (0.0112, -ln * 0.42, 0.001), (0.0112, ln * 0.58, 0.002), (0.0078, ln * 0.58, 0.001), (0.0074, ln * 0.58 - 0.02), (0, ln * 0.58 - 0.021)], (0, 0, 0), Y, 18, k=2)
            k.torus("reed_dark" if i % 2 == 0 else "reed", 0.0113, 0.0013, (0, ln * 0.2, 0), Y, 16, 5)
    for y, kind in ((0.018, "cloth_teal"), (0.028, "cloth_violet"), (-0.022, "cloth_teal")):
        for q in (-1, 1):
            k.tube(kind, [(u * 0.082, 0.004 + 0.010 * u * u + y * 0.93, y * -0.4 + q * 0.0128 + 0.0) for u in (-1.0, -0.6, -0.2, 0.2, 0.6, 1.0)], 0.0042, 7, 4)
    # two feathers of thread at the end
    for j, kind in enumerate(("cloth_violet", "cloth_ochre")):
        k.tube(kind, [(0.082, 0.03, 0.002), (0.098, 0.018 - 0.006 * j, 0.012), (0.1 + 0.004 * j, -0.012, 0.018), (0.096 + 0.008 * j, -0.036, 0.016)], 0.0028, 6, 4, rfn=lambda t: 0.6 + 0.9 * t)


MODULES = {
    "GuestShelf": guest_shelf, "GuestCrate": guest_crate, "ListSheet": list_sheet,
    "Lantern": lantern, "LanternGlow": lantern_glow, "Scales": scales, "ScalesBeam": scales_beam, "ScalesPan": scales_pan, "Quilt": quilt,
    "Bird": bird, "BirdHead": bird_head, "Bowl": bowl, "Doorstone": doorstone, "DoorstoneLine": doorstone_line,
    "Chime": chime, "ChimeA": chime_glass(0.72, 0.0245, 0.088), "ChimeB": chime_glass(0.5), "ChimeC": chime_glass(0.3, 0.02, 0.074),
    "Beads": beads, "BeadsString": beads_string, "Whistle": whistle, "WhistlePipes": whistle_pipes,
}
SMALL = 1.75                             # texels for what is held close to the eye


def main(argv):
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--module", default="")
    ap.add_argument("--draft", default="")
    ap.add_argument("--out", default=P.OUT)
    ap.add_argument("--size", type=int, default=2048)
    ap.add_argument("--views", default="28,16")
    ap.add_argument("--tile", type=int, default=430)
    a = ap.parse_args(argv)
    mods = {m: f for m, f in MODULES.items() if not a.module or m in a.module.split(",")}
    K.C.clear_scene()
    if a.draft:
        views = tuple(tuple(float(q) for q in v.split(",")) for v in a.views.split(";"))
        objs = K.draft("props_gifts", mods, os.path.join(a.draft, "gifts" + ("_" + a.module.replace(",", "_")[:40] if a.module else "") + ".png"), a.tile, 16, views, 2048, 4)
    else:
        objs = K.bake_kit("props_gifts", mods, a.size, a.out, density={m: SMALL for m in mods if not m.startswith("Guest")} | {"ListSheet": 1.2},
                          edge_r=0.003, ao_distance=0.06, grain=110.0)
    for o in objs:
        print("PROP", o.name, K.W.tri_count(o))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
