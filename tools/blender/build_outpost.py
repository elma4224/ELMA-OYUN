"""What stands round Eklips on its moon: the legs it was set down on, the
stilts of its rooms, the stairs, lamps, markers and the things that fell off
when it came down.

    bash tools/blender/blender.sh tools/blender/build_outpost.py -- [--draft folder]
        [--module Leg,Mast] [--views "30,18"] [--tile 430]

One kit, assets/models/ship/outpost.glb. Every piece stands on the ground at
its origin (y 0), except Stilts (room space, the room's floor at y 0), Stair
(hangar space) and Leg (its foot at the origin, the hip toward -x).
tools/space/build_moon.py says where the loose ones stand and paints their
shadows on the ground: run it again when one of them changes its shape.
"""

import math
import os
import random
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_hangar_props as P  # noqa: E402
import kit as K  # noqa: E402
from build_hangar_props import X, Y, Z  # noqa: E402
from kit import CREAM, INK, ORANGE  # noqa: E402

TAU = math.tau
OUT = (0, 0, -1)
GROUND = -5.6                                    # under the ship, seen from the hall's floor

K.W.KINDS.update({
    "hull_dark": {"c": "2f3845", "r": 0.9},
    "soot": {"c": "4a4440", "r": 0.95},
    "moon_rock": {"c": "7c6a6e", "r": 0.95},
    "crystal": {"c": "8f6bd6", "r": 0.14, "e": 0.34},
    "crystal_tip": {"c": "c9a9ff", "r": 0.10, "e": 0.75},
    "crystal_foot": {"c": "5b3f96", "r": 0.22, "e": 0.16},
    "solar": {"c": "2b3a63", "r": 0.18},
})


def foot(k, r=0.85, h=0.20):
    """A round pad pressed into the dust."""
    k.lathe("slate", [(0, -0.12), (r, -0.12), (r, h * 0.45, 0.03), (r * 0.86, h * 0.72, 0.04), (r * 0.42, h, 0.03), (0, h)], (0, 0, 0), Y, 48, k=4, name="Pad")
    k.torus("orange", r * 0.985, 0.035, (0, h * 0.34, 0), Y, 48, 8)
    for i in range(8):
        a = TAU * (i + 0.5) / 8
        k.box("steel_mid", (r * 0.42, 0.045, 0.05), (math.cos(a) * r * 0.60, h * 0.90, math.sin(a) * r * 0.60), 0.008, 2, rot=Matrix.Rotation(-a, 4, "Y") @ Matrix.Rotation(-0.10, 4, "Z"), name="Rib")


def piston(k, a, b, r, sleeve=0.55, kind="navy", rod="steel_soft", bands=1):
    """A sleeve that starts at a and a bright rod that comes out of it to b."""
    a, b = Vector(a), Vector(b)
    m = a.lerp(b, sleeve)
    n = (b - a).normalized()
    k.tube(kind, [tuple(a), tuple(m)], r, 20, 1, smooth=False, name="Sleeve")
    k.tube(rod, [tuple(m - n * 0.04), tuple(b)], r * 0.62, 16, 1, smooth=False, name="Rod")
    k.lathe("orange", [(0, -0.05), (r * 1.24, -0.05, 0.015), (r * 1.24, 0.05, 0.015), (0, 0.05)], tuple(m), tuple(n), 24, k=3, name="Collar")
    for i in range(bands):
        k.lathe("cream", [(r * 0.98, -0.045), (r * 1.10, -0.04, 0.01), (r * 1.10, 0.04, 0.01), (r * 0.98, 0.045)], tuple(a.lerp(m, 0.30 + 0.28 * i)), tuple(n), 24, k=3, name="Band")


def joint(k, p, r, axis=Z, w=0.30, kind="slate"):
    k.cyl(kind, r, r, w, p, axis, 24, 0.012, 2, name="Joint")
    k.cyl("orange", r * 0.55, r * 0.55, w + 0.05, p, axis, 20, 0.010, 2, name="Pin")


def leg(k):
    """One of the four legs: from its foot up and in to the edge of the belly."""
    hip = (-1.78, 2.72, 0.0)
    foot(k)
    k.blob("steel_mid", (0.40, 0.34, 0.40), (0, 0.27, 0), 1, 1, 22, 12, name="Ball")
    joint(k, (0, 0.40, 0), 0.17)
    piston(k, hip, (0, 0.44, 0), 0.215, 0.60, bands=2)
    for s in (-1, 1):
        piston(k, (-1.62, 2.40, s * 1.35), (-0.04, 0.52, s * 0.10), 0.105, 0.52, "slate", bands=0)
        k.rbox("slate", (0.34, 0.26, 0.34), (-1.68, 2.48, s * 1.36), r=0.06, bevel=0.018, name="Shoe", tint=0.95)
    k.rbox("navy", (0.74, 0.46, 0.86), (-1.86, 2.84, 0), r=0.10, bevel=0.030, segs=3, name="Hip")
    joint(k, hip, 0.24, Z, 0.96)
    k.rbox("cream", (0.05, 0.62, 0.42), (-0.62, 1.62, 0), r=0.06, axis="x", bevel=0.012, name="Shield")       # a cover over the hoses
    with k.at((-0.60, 1.62, 0)):
        k.decal(k.sheet.draw(240, 90, K.hazard()), (0.34, 0.12), (0.0262, -0.18, 0), X, Y, "cream")
    k.tube("rubber", [(-1.70, 2.66, 0.26), (-1.24, 2.42, 0.30), (-0.86, 1.80, 0.25), (-0.44, 1.10, 0.20), (-0.18, 0.62, 0.20)], 0.026, 9, 7, name="Hose")


def stilts(k):
    """Four posts under a room, braced crosswise; they go into the ground."""
    low, high = GROUND - 1.0, -0.92
    ps = [(x, z) for x in (-3.05, 3.05) for z in (-1.95, 1.95)]
    for x, z in ps:
        k.tube("steel_mid", [(x, high, z), (x, low, z)], 0.115, 18, 1, smooth=False, name="Post")
        k.lathe("navy", [(0.10, -0.02), (0.20, -0.02, 0.02), (0.20, 1.05, 0.03), (0.10, 1.08)], (x, high - 1.10, z), Y, 24, k=3, name="Sleeve")
        k.torus("orange", 0.150, 0.036, (x, high - 1.14, z), Y, 24, 8)
        k.rbox("slate", (0.56, 0.12, 0.56), (x, high + 0.01, z), r=0.08, bevel=0.018, name="Plate")
        for a in range(4):
            k.bolt((x + 0.20 * math.cos(TAU * (a + 0.5) / 4), high - 0.05, z + 0.20 * math.sin(TAU * (a + 0.5) / 4)), (0, -1, 0), 0.028, 0.02)
    mid, bottom = high - 1.16, GROUND + 0.62

    def brace(a, b):
        k.tube("steel_soft", [a, b], 0.040, 10, 1, smooth=False, name="Brace")
    for z in (-1.95, 1.95):
        brace((-3.05, mid, z), (3.05, bottom, z))
        brace((3.05, mid, z), (-3.05, bottom, z))
        k.lathe("orange", [(0, -0.05), (0.13, -0.05, 0.01), (0.13, 0.05, 0.01), (0, 0.05)], (0, (mid + bottom) / 2, z), Z, 22, k=3, name="Hub")
        k.tube("steel_soft", [(-3.05, mid, z), (3.05, mid, z)], 0.048, 10, 1, smooth=False, name="Rail")
    for x in (-3.05, 3.05):
        brace((x, mid, -1.95), (x, bottom, 1.95))
        brace((x, mid, 1.95), (x, bottom, -1.95))
    # what a room hangs on: a pipe with its valve, and cables that go down in a bundle
    k.tube("cream_dark", [(-1.1, high, 0.5), (-1.1, GROUND - 0.4, 0.5)], 0.085, 14, 1, smooth=False, name="Pipe")
    k.lathe("slate", [(0.08, -0.12), (0.17, -0.12, 0.02), (0.17, 0.12, 0.02), (0.08, 0.12)], (-1.1, -3.1, 0.5), Y, 22, k=3, name="Valve")
    k.wheel((-1.1, -3.1, 0.24), 0.15, 0.04, (0, 0, 1), "orange", "steel_mid")
    for i, r in enumerate((0.030, 0.026, 0.034)):
        d = (i - 1) * 0.08
        k.tube("rubber", [(1.2 + d, high, 0.3), (1.2 + d * 0.6, -2.2, 0.36), (1.26 + d * 1.5, -4.0, 0.30), (1.2 + d, GROUND - 0.3, 0.34 + d)], r, 8, 6, name="Cable")
    k.box("orange", (0.34, 0.06, 0.10), (1.22, -2.9, 0.34), 0.012, 2, name="Clip")


def pad(k):
    """What one post of the stilts stands on."""
    foot(k, 0.42, 0.16)


def stair(k):
    """From the airlock down to the ground: a landing, then steps along the stern."""
    z0, z1 = 8.86, 10.36
    zc = (z0 + z1) / 2
    k.rbox("slate", (2.9, 0.12, z1 - z0), (0, -0.08, zc), r=0.05, bevel=0.018, name="Deck")
    P_ = 9
    for i in range(P_):
        k.box("hull_dark", (0.05, 0.02, z1 - z0 - 0.24), (-1.18 + i * 2.36 / (P_ - 1), -0.012, zc), 0.004, 1, name="Grip")
    k.box("orange", (2.9, 0.05, 0.06), (0, -0.06, z1 + 0.01), 0.010, 2, name="Edge")
    x0, y0 = 1.45, -0.08
    run, n = 7.05, 19
    rise = (0.0 - GROUND) / n
    x1, y1 = x0 + run, GROUND
    for s in (z0 + 0.10, z1 - 0.10):                                 # the two cheeks
        k.prism("navy", [(x0 - 0.02, y0 + 0.06), (x0 - 0.02, y0 - 0.24), (x1 - 0.10, y1 - 0.14), (x1 + 0.20, y1 - 0.14), (x1 + 0.20, y1 + 0.10)], s - 0.035, s + 0.035, "z", bevel=0.012, name="Cheek")
    for i in range(n):
        t = (i + 0.5) / n
        x, y = x0 + run * t, y0 - rise * (i + 0.5) + 0.06
        k.rbox("slate", (run / n + 0.05, 0.04, z1 - z0 - 0.26), (x, y, zc), r=0.012, bevel=0.007, name="Step", tint=1.0 if i % 2 else 0.94)
        k.box("orange", (0.035, 0.012, z1 - z0 - 0.34), (x + run / n / 2 - 0.02, y + 0.022, zc), 0.003, 1, name="Nose")
    # rails
    for s in (z0 + 0.10, z1 - 0.10):
        k.tube("orange", [(x0 - 0.05, 0.98, s), (x0 + 0.10, 0.96, s), (x1 - 0.10, y1 + 1.12, s), (x1 + 0.16, y1 + 0.86, s), (x1 + 0.16, y1 - 0.1, s)], 0.030, 10, 4, smooth=False, name="Rail")
        for i in range(6):
            t = i / 5
            x = x0 + 0.10 + (run - 0.35) * t
            k.tube("steel_soft", [(x, y0 - (x - x0) / run * (0.0 - GROUND) + 0.02, s), (x, 0.96 - (x - x0 - 0.10) / (run - 0.20) * (0.96 - y1 - 1.12), s)], 0.021, 8, 1, smooth=False, name="Baluster")
    for a, b in (((-1.40, z1 - 0.06), (1.40, z1 - 0.06)), ((-1.40, z0 + 0.16), (-1.40, z1 - 0.06))):
        k.tube("orange", [(a[0], 0.0, a[1]), (a[0], 0.98, a[1]), (b[0], 0.98, b[1]), (b[0], 0.0, b[1])], 0.030, 10, 1, smooth=False, name="Rail")
        k.tube("steel_soft", [(a[0], 0.50, a[1]), (b[0], 0.50, b[1])], 0.020, 8, 1, smooth=False, name="Rail")
    # posts under the landing
    for x in (-1.25, 1.25):
        for z in (z0 + 0.16, z1 - 0.16):
            k.tube("steel_mid", [(x, -0.12, z), (x, GROUND - 0.8, z)], 0.075, 14, 1, smooth=False, name="Post")
            k.lathe("slate", [(0, -0.05), (0.26, -0.05), (0.26, 0.05, 0.02), (0.10, 0.10, 0.02), (0, 0.10)], (x, GROUND, z), Y, 26, k=3, name="Shoe")
    for z in (z0 + 0.16, z1 - 0.16):
        k.tube("steel_soft", [(-1.25, -0.6, z), (1.25, GROUND + 0.5, z)], 0.032, 8, 1, smooth=False, name="Brace")
        k.tube("steel_soft", [(1.25, -0.6, z), (-1.25, GROUND + 0.5, z)], 0.032, 8, 1, smooth=False, name="Brace")
    # a lamp over the first step
    k.tube("slate", [(1.40, 0.98, z1 - 0.06), (1.40, 2.05, z1 - 0.06), (1.46, 2.25, z1 - 0.10), (1.62, 2.30, z1 - 0.20)], 0.026, 9, 5, name="Neck")
    k.lathe("navy", [(0, 0.10), (0.07, 0.09, 0.02), (0.16, -0.05, 0.02), (0.14, -0.05), (0, 0.04)], (1.66, 2.26, z1 - 0.22), Y, 26, k=3, name="Shade")
    k.lathe("glow_warm", [(0.12, -0.035), (0.08, -0.07, 0.02), (0, -0.08)], (1.66, 2.26, z1 - 0.22), Y, 22, k=3, name="Bulb")


def mast(k):
    """A lamp on a tall pole that lights the ground before the hatches (they lie toward +x, +z)."""
    for i in range(3):
        a = TAU * i / 3 + 0.5
        c, s = math.cos(a), math.sin(a)
        k.tube("steel_mid", [(c * 1.05, 0.02, s * 1.05), (c * 0.10, 1.50, s * 0.10)], 0.045, 12, 1, smooth=False, name="Leg")
        k.lathe("slate", [(0, -0.06), (0.24, -0.06), (0.24, 0.03, 0.02), (0.08, 0.08, 0.02), (0, 0.08)], (c * 1.05, 0, s * 1.05), Y, 24, k=3, name="Shoe")
        k.tube("steel_soft", [(c * 0.62, 0.70, s * 0.62), (0, 0.55, 0)], 0.022, 8, 1, smooth=False, name="Spoke")
    k.tube("navy", [(0, 0.45, 0), (0, 2.70, 0)], 0.085, 18, 1, smooth=False, name="Pole")
    k.tube("cream", [(0, 2.66, 0), (0, 5.10, 0)], 0.055, 16, 1, smooth=False, name="Pole")
    k.lathe("orange", [(0.05, -0.08), (0.115, -0.08, 0.02), (0.115, 0.08, 0.02), (0.05, 0.08)], (0, 2.68, 0), Y, 24, k=3, name="Collar")
    k.tube("steel_soft", [(0.02, 0.62, 0.10), (0.02, 2.55, 0.10)], 0.012, 7, 1, smooth=False, name="Wire")
    with k.at((0, 5.02, 0), yaw=-55):                                 # looks along its own -z
        k.box("slate", (1.30, 0.09, 0.09), (0, 0, 0), 0.014, 2, name="Bar")
        for s in (-1, 1):
            with k.at((s * 0.46, 0.02, -0.10), pitch=-38, yaw=-s * 7):
                k.rbox("navy", (0.62, 0.40, 0.17), (0, 0, 0), r=0.08, axis="z", bevel=0.026, segs=3, name="Lamp")
                k.rbox("orange", (0.67, 0.45, 0.04), (0, 0, -0.085), r=0.09, axis="z", bevel=0.012, name="Rim")
                k.rbox("glow_warm", (0.52, 0.30, 0.03), (0, 0, -0.102), r=0.05, axis="z", bevel=0.008, name="Face")
                for i in range(4):
                    k.box("hull_dark", (0.44, 0.024, 0.05), (0, -0.11 + i * 0.073, 0.10), 0.004, 1, name="Fin")
    k.lathe("slate", [(0, 0), (0.07, 0, 0.01), (0.06, 0.07, 0.02), (0, 0.07)], (0, 5.10, 0), Y, 20, k=3, name="Socket")
    k.blob("glow_heat", (0.10, 0.13, 0.10), (0, 5.22, 0), 1, 1, 16, 10, name="Beacon")
    # its battery, with a panel that looks up to the sun, and a cable that lies in the dust
    with k.at((-1.55, 0, 0.75), yaw=24):
        k.rbox("cream", (0.78, 0.46, 0.52), (0, 0.25, 0), r=0.07, bevel=0.024, segs=3, name="Case")
        k.rbox("navy", (0.82, 0.10, 0.56), (0, 0.07, 0), r=0.08, bevel=0.018, name="Skirt")
        k.decal(k.sheet.draw(200, 200, K.gauge(0.7)), (0.20, 0.20), (-0.20, 0.30, 0.2607), Z, Y, "cream")
        k.decal(k.sheet.draw(260, 90, K.hazard()), (0.32, 0.11), (0.18, 0.34, 0.2607), Z, Y, "cream")
        with k.at((0, 0.62, -0.02), pitch=34):
            k.rbox("slate", (1.36, 0.035, 0.86), (0, 0, 0), r=0.04, bevel=0.010, name="Frame")
            for i in range(4):
                for j in range(2):
                    k.rbox("solar", (0.30, 0.012, 0.38), (-0.486 + i * 0.324, 0.021, -0.205 + j * 0.41), r=0.02, bevel=0.004, name="Cell", tint=1.0 if (i + j) % 2 else 0.9)
        k.tube("steel_soft", [(0, 0.46, 0), (0, 0.62, -0.02)], 0.035, 10, 1, smooth=False, name="Stalk")
    k.tube("rubber", [(-1.18, 0.12, 0.62), (-0.95, 0.03, 0.40), (-0.62, 0.02, 0.36), (-0.30, 0.03, 0.10), (-0.08, 0.10, 0.02), (-0.03, 0.55, 0.03)], 0.022, 8, 6, name="Cable")


def cable_run(k):
    """Six metres of cable on the ground along +z, clipped down twice."""
    pts = [(0.0, 0.02, 0.0), (0.16, 0.024, 0.8), (-0.10, 0.02, 1.7), (0.12, 0.03, 2.6), (0.05, 0.02, 3.5), (-0.14, 0.024, 4.4), (0.06, 0.02, 5.2), (0.0, 0.02, 6.0)]
    k.tube("rubber", pts, 0.034, 9, 6, name="Cable")
    k.tube("cloth_orange", [(x + 0.075, y - 0.004, z) for x, y, z in pts], 0.022, 8, 6, name="Cable")
    for z, x in ((1.7, -0.06), (4.4, -0.10)):
        k.rbox("slate", (0.30, 0.05, 0.13), (x, 0.045, z), r=0.03, bevel=0.012, name="Clip")
        for s in (-1, 1):
            k.bolt((x + s * 0.11, 0.070, z), Y, 0.016, 0.012)


def marker(k):
    """A post beside the way to the hatch: stripes, a small lamp, a pennant that hangs."""
    k.lathe("slate", [(0, -0.10), (0.20, -0.10), (0.20, 0.05, 0.02), (0.06, 0.11, 0.02), (0, 0.11)], (0, 0, 0), Y, 28, k=3, name="Weight")
    for i in range(5):
        k.tube("orange" if i % 2 else "cream", [(0, 0.10 + i * 0.21, 0), (0, 0.31 + i * 0.21, 0)], 0.034, 14, 1, smooth=False, name="Pole")
    k.lathe("slate", [(0, 0), (0.06, 0, 0.01), (0.06, 0.05, 0.01), (0, 0.05)], (0, 1.15, 0), Y, 20, k=3, name="Cap")
    k.lathe("glow_green", [(0.050, 0.0), (0.050, 0.075, 0.03), (0, 0.10)], (0, 1.20, 0), Y, 20, k=4, name="Lamp")
    k.torus("slate", 0.052, 0.008, (0, 1.24, 0), Y, 20, 6)
    k.prism("cloth_orange", [(0.036, 1.10), (0.036, 0.86), (0.36, 0.955)], -0.005, 0.005, "z", bevel=0.002, segs=1, name="Pennant")


def _case(k, size, y, paint, label, yaw=0.0, at=(0, 0)):
    w, h, d = size
    with k.at((at[0], y, at[1]), yaw=yaw):
        k.rbox(paint, (w, h, d), (0, h / 2, 0), r=0.06, bevel=0.026, segs=3, name="Case")
        k.box("hull_dark", (w + 0.006, 0.022, d + 0.006), (0, h * 0.66, 0), 0.006, 1, name="Seam")
        for sx in (-1, 1):
            for sz in (-1, 1):
                k.rbox("slate", (0.10, h + 0.02, 0.10), (sx * (w / 2 - 0.036), h / 2, sz * (d / 2 - 0.036)), r=0.03, bevel=0.010, name="Corner")
            k.box("orange", (0.07, 0.12, 0.035), (sx * w * 0.24, h * 0.66, d / 2 + 0.012), 0.008, 2, name="Latch")
        k.handle("steel_soft", (-0.12, h * 0.36, d / 2 + 0.004), (0.12, h * 0.36, d / 2 + 0.004), (0, 0, 0.06), 0.012, "slate")
        k.decal(k.sheet.draw(300, 130, K.stencil(label, CREAM if paint == "navy" else INK)), (0.30, 0.13), (-w * 0.22, h * 0.84, d / 2), Z, Y, paint)


def supplies(k):
    """Boxes from the hold on a pallet, a net of straps over them."""
    for z in (-0.44, 0.0, 0.44):
        k.box("wood_dark", (1.70, 0.09, 0.12), (0, 0.045, z), 0.008, 2, name="Beam")
    for i in range(6):
        k.box("wood", (0.24, 0.035, 1.06), (-0.70 + i * 0.28, 0.108, 0), 0.006, 2, name="Board", tint=1.0 if i % 2 else 0.9)
    _case(k, (0.96, 0.56, 0.70), 0.126, "navy", "ALET", 3, (-0.32, -0.06))
    _case(k, (0.56, 0.44, 0.60), 0.126, "cream", "FİLTRE", -8, (0.52, 0.06))
    _case(k, (0.62, 0.36, 0.52), 0.690, "orange_soft", "KABLO", -11, (-0.26, -0.04))
    for x in (0.44, 0.62):                                         # two bottles that lean on the boxes
        with k.at((x, 0.57, -0.10), roll=90, yaw=78):
            k.lathe("cream_dark" if x < 0.5 else "cloth_green", [(0, -0.34), (0.075, -0.33, 0.03), (0.085, -0.28, 0.02), (0.085, 0.20, 0.05), (0.03, 0.30, 0.02), (0.03, 0.34), (0, 0.34)], (0, 0.09, 0), Y, 24, k=4, name="Bottle")


def bottles(k):
    """Gas bottles in a cage, one of them fallen beside it."""
    k.rbox("slate", (1.10, 0.10, 0.62), (0, 0.05, 0), r=0.06, bevel=0.018, name="Tray")
    for i, paint in enumerate(("cream", "orange", "cream")):
        x = -0.34 + i * 0.34
        k.lathe(paint, [(0, 0.10), (0.14, 0.10, 0.03), (0.145, 0.98, 0.09), (0.05, 1.14, 0.03), (0.05, 1.20), (0, 1.20)], (x, 0, 0), Y, 30, k=5, name="Bottle")
        k.lathe("brass", [(0, 0), (0.035, 0, 0.006), (0.035, 0.09, 0.01), (0, 0.10)], (x, 1.19, 0), Y, 18, k=3, name="Valve")
        k.torus("steel_mid", 0.060, 0.012, (x, 1.31, 0), Y, 18, 6)
        k.torus("navy", 0.1455, 0.012, (x, 0.80, 0), Y, 30, 6)
    for y in (0.42, 0.86):
        k.tube("steel_soft", [(-0.53, y, -0.20), (0.53, y, -0.20), (0.53, y, 0.20), (-0.53, y, 0.20)], 0.018, 8, 1, True, smooth=False, name="Hoop")
    for x in (-0.53, 0.53):
        for z in (-0.20, 0.20):
            k.tube("steel_soft", [(x, 0.08, z), (x, 0.95, z)], 0.020, 8, 1, smooth=False, name="Post")
    with k.at((0.95, 0.12, 0.66), yaw=-34, roll=90):
        k.lathe("navy", [(0, -0.50), (0.13, -0.50, 0.03), (0.135, 0.40, 0.09), (0.05, 0.54, 0.03), (0.05, 0.60), (0, 0.60)], (0, 0, 0), Y, 30, k=5, name="Bottle")
        k.torus("cream", 0.1355, 0.014, (0, 0.24, 0), Y, 30, 6)


def _sheet(k, rng, w, h, t, paint, back, nx=16, ny=12, rough=0.12, r=2.6):
    """A plate of the hull, rolled round an upright axis (radius r), torn off on
    three sides. paint(row share) names the colour of its outside."""
    top = [rng.uniform(-rough, rough) for _ in range(nx + 1)]
    left, right = ([rng.uniform(-rough, rough) * 0.7 for _ in range(ny + 1)] for _ in range(2))

    def at(i, j, z):
        s, q = i / nx, j / ny
        x = -w / 2 * (1 + left[j]) * (1 - s) + w / 2 * (1 + right[j]) * s
        y = -h / 2 + q * h * (1 + top[i])
        a = x / r
        return Vector(((r + z) * math.sin(a), y, (r + z) * math.cos(a) - r))
    faces = {}
    for i in range(nx):
        for j in range(ny):
            faces.setdefault(paint((j + 0.5) / ny), []).append([at(i, j, t), at(i + 1, j, t), at(i + 1, j + 1, t), at(i, j + 1, t)])
            faces.setdefault(back, []).append([at(i, j, 0), at(i, j + 1, 0), at(i + 1, j + 1, 0), at(i + 1, j, 0)])
    rim = [(i, 0) for i in range(nx)] + [(nx, j) for j in range(ny)] + [(i, ny) for i in range(nx, 0, -1)] + [(0, j) for j in range(ny, 0, -1)]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        faces.setdefault("steel_soft", []).append([at(*a, 0), at(*b, 0), at(*b, t), at(*a, t)])
    for kind, quads in faces.items():
        bm = bmesh.new()
        seen = {}
        for q in quads:
            vs = []
            for p in q:
                key = tuple(round(c, 4) for c in p)
                if key not in seen:
                    seen[key] = bm.verts.new(p)
                vs.append(seen[key])
            if len(set(vs)) == 4:
                bm.faces.new(vs)
        k.add(bm, kind, "Sheet", 0.0)


def wreck(k):
    """A plate of the hull that came off, stuck in the ground with its bent
    ribs, and a smaller one beside it."""
    rng = random.Random(5)
    with k.at((0, 0.42, 0), yaw=18, pitch=-24, roll=13):
        _sheet(k, rng, 2.5, 1.9, 0.05, lambda q: "orange" if 0.50 < q < 0.74 else "cream", "hull_dark")
        for x in (-0.78, 0.02, 0.74):
            a = x / 2.6
            p = [((2.6 - 0.05 - 0.10 * t * t) * math.sin(a + 0.05 * t * t), -0.92 + 1.95 * t, (2.6 - 0.05 - 0.10 * t * t) * math.cos(a) - 2.6 - 0.10 * t ** 3) for t in (0, 0.25, 0.5, 0.75, 1.0, 1.18)]
            k.tube("steel_mid", p, 0.045, 8, 3, name="Rib")
        k.tube("rubber", [(0.30, 0.55, -0.08), (0.42, 0.95, -0.02), (0.66, 1.16, 0.18), (0.80, 1.08, 0.40)], 0.020, 8, 6, name="Wire")
        k.tube("cloth_orange", [(0.12, 0.60, -0.08), (0.10, 1.02, 0.04), (0.24, 1.26, 0.22)], 0.016, 8, 6, name="Wire")
        for x in (-0.95, -0.45, 0.10, 0.60, 1.02):
            a = x / 2.65
            for y in (-0.62, 0.86):
                k.bolt((2.65 * math.sin(a), y, 2.65 * math.cos(a) - 2.6), (math.sin(a), 0, math.cos(a)), 0.030, 0.018)
    with k.at((1.75, 0.10, 0.72), yaw=-40, pitch=-74, roll=6):
        _sheet(k, rng, 1.0, 0.74, 0.045, lambda q: "navy", "hull_dark", 8, 6, 0.20, 1.8)


def relay(k):
    """A dish on three legs that listens to the belt, with its box."""
    for i in range(3):
        a = TAU * i / 3 + 0.2
        c, s = math.cos(a), math.sin(a)
        k.tube("steel_mid", [(c * 0.85, 0.02, s * 0.85), (c * 0.08, 1.45, s * 0.08)], 0.034, 10, 1, smooth=False, name="Leg")
        k.lathe("slate", [(0, -0.05), (0.17, -0.05), (0.17, 0.02, 0.015), (0.06, 0.06, 0.02), (0, 0.06)], (c * 0.85, 0, s * 0.85), Y, 20, k=3, name="Shoe")
        k.tube("steel_soft", [(c * 0.45, 0.76, s * 0.45), (math.cos(a + TAU / 3) * 0.45, 0.76, math.sin(a + TAU / 3) * 0.45)], 0.016, 7, 1, smooth=False, name="Tie")
    k.lathe("navy", [(0, 1.36), (0.13, 1.36, 0.02), (0.13, 1.56, 0.03), (0.06, 1.66, 0.02), (0, 1.66)], (0, 0, 0), Y, 28, k=3, name="Head")
    with k.at((0, 1.86, 0), pitch=42):
        k.lathe("cream", [(0, 0.10), (0.20, 0.08, 0.03), (0.60, -0.10, 0.05), (0.84, -0.36, 0.02), (0.80, -0.38), (0.56, -0.15), (0.18, 0.02), (0, 0.03)], (0, 0, 0), Z, 52, k=4, name="Dish")
        k.torus("orange", 0.825, 0.026, (0, 0, -0.37), Z, 52, 7)
        for i in range(3):
            a = TAU * i / 3 + 0.4
            k.tube("steel_soft", [(math.cos(a) * 0.58, math.sin(a) * 0.58, -0.13), (0, 0, -0.66)], 0.014, 7, 1, smooth=False, name="Strut")
        k.lathe("orange", [(0, -0.07), (0.06, -0.07, 0.012), (0.07, 0.05, 0.02), (0, 0.08)], (0, 0, -0.66), Z, 22, k=3, name="Horn")
        k.rbox("slate", (0.24, 0.24, 0.20), (0, 0, 0.17), r=0.05, bevel=0.016, name="Mount")
    with k.at((0.95, 0, 0.75), yaw=-28):
        k.rbox("cream", (0.52, 0.34, 0.36), (0, 0.18, 0), r=0.05, bevel=0.020, segs=3, name="Box")
        k.rbox("navy", (0.56, 0.08, 0.40), (0, 0.05, 0), r=0.06, bevel=0.014, name="Skirt")
        k.lathe("glow_yellow", [(0.026, 0), (0.024, 0.014, 0.006), (0, 0.018)], (0.16, 0.26, 0.180), Z, 16, k=2, name="Lamp")
        k.lathe("glow_green", [(0.026, 0), (0.024, 0.014, 0.006), (0, 0.018)], (0.08, 0.26, 0.180), Z, 16, k=2, name="Lamp")
        k.tube("steel_soft", [(-0.18, 0.34, -0.10), (-0.18, 0.92, -0.10)], 0.008, 6, 1, smooth=False, name="Whip")
    k.tube("rubber", [(0.74, 0.12, 0.62), (0.52, 0.03, 0.46), (0.34, 0.02, 0.24), (0.12, 0.05, 0.12), (0.03, 0.60, 0.04), (0.02, 1.36, 0.02)], 0.018, 8, 6, name="Cable")


def _shard(k, p, axis, length, r, rng, kind="crystal"):
    """One crystal: six uneven sides and a point off its middle."""
    n = 6
    m = Matrix.Translation(Vector(p)) @ Vector((0, 1, 0)).rotation_difference(Vector(axis).normalized()).to_matrix().to_4x4()
    turn = rng.uniform(0, TAU)
    rs = [r * rng.uniform(0.78, 1.18) for _ in range(n)]
    ring = [(math.cos(turn + TAU * i / n) * rs[i], math.sin(turn + TAU * i / n) * rs[i]) for i in range(n)]
    top = length * rng.uniform(0.70, 0.80)
    tip = (r * rng.uniform(-0.35, 0.35), length, r * rng.uniform(-0.35, 0.35))
    rows = [(0.86, -0.15 * length), (1.0, length * 0.30), (0.92, top)]
    for part, (a, b) in enumerate(((0, 1), (1, 2))):
        bm = bmesh.new()
        lo = [bm.verts.new(m @ Vector((x * rows[a][0], rows[a][1], z * rows[a][0]))) for x, z in ring]
        hi = [bm.verts.new(m @ Vector((x * rows[b][0], rows[b][1] + (rng.uniform(-0.10, 0.10) * r if b == 2 else 0.0), z * rows[b][0]))) for x, z in ring]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((lo[j], lo[i], hi[i], hi[j]))
        if b == 2:
            t = bm.verts.new(m @ Vector(tip))
            for i in range(n):
                bm.faces.new((hi[(i + 1) % n], hi[i], t))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        k.add(bm, "crystal_foot" if part == 0 else kind, "Shard", 0.0, tint=rng.uniform(0.92, 1.06))


def grove(seed, count, tall):
    """Violet crystals that broke out of the moon's ground."""
    def fn(k):
        rng = random.Random(seed)
        for i in range(9):                                            # the crust they lifted
            a, d = TAU * i / 9 + rng.uniform(-0.3, 0.3), tall * rng.uniform(0.34, 0.62)
            s = tall * rng.uniform(0.12, 0.24)
            rot = Matrix.Rotation(rng.uniform(0, TAU), 4, "Y") @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "X")
            k.blob("moon_rock", (s * 1.6, s * 0.9, s * 1.3), (math.cos(a) * d, s * 0.16, math.sin(a) * d), 0.42, 0.52, 12, 8, name="Crust", rot=rot, tint=rng.uniform(0.88, 1.08))
        for i in range(count):
            t = i / (count - 1)
            a = rng.uniform(0, TAU) if i else 0.0
            lean = 0.10 + 0.95 * t ** 0.8 * rng.uniform(0.7, 1.1)
            length = tall * (1.0 - 0.72 * t) * rng.uniform(0.82, 1.12)
            r = length * rng.uniform(0.105, 0.150) + 0.01
            base = (math.cos(a) * tall * 0.22 * t, -0.05 * tall, math.sin(a) * tall * 0.22 * t)
            axis = (math.cos(a) * math.sin(lean), math.cos(lean), math.sin(a) * math.sin(lean))
            _shard(k, base, axis, length, r, rng, "crystal_tip" if i % 4 == 1 else "crystal")
    return fn


LAYOUT = {"Leg": leg, "Stilts": stilts, "Pad": pad, "Stair": stair, "Mast": mast, "CableRun": cable_run, "Marker": marker, "Supplies": supplies,
          "Bottles": bottles, "Wreck": wreck, "Relay": relay, "GroveA": grove(3, 13, 1.9), "GroveB": grove(8, 9, 1.1), "GroveC": grove(21, 7, 0.6)}
KITS = {"outpost": (LAYOUT, 2048, dict(density={"Marker": 1.7, "GroveC": 1.5, "Supplies": 1.3, "Bottles": 1.2, "Relay": 1.2, "Stilts": 0.62, "Stair": 0.8, "Leg": 0.9},
                                       edge_r=0.012, edge=0.20, floor_shade=0.10, ao_distance=0.35, grain=26.0, height=1.2))}


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--out" not in args and "--draft" not in args:
        args += ["--out", os.path.join(K.REPO, "assets", "models", "ship")]
    P.KITS.clear()
    P.KITS.update(KITS)
    P.main(args)
