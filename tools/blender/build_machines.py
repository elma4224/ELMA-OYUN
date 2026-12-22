"""Machines and story things of the workshop hangar (docs/oyun-plani.md).

    bash tools/blender/blender.sh tools/blender/build_machines.py -- [--only props_air,props_machines,props_story]
        [--draft folder] [--module PowerUnit] [--views "32,22;-60,10"]

    props_air        the air filter in the workshop nook; its tray slides out,
                     the paper in it darkens with dust
    props_machines   the power unit under the porthole (its crystals and needle
                     are meshes of their own), the laser platform with its
                     turning arms, the drone
    props_story      tea tray, the hollow bread, a wrapped stone, a bowl of
                     zerre, and the gate home that the visitors build

Same rules as build_hangar_props.py (axes, origins, atlas per kit).
"""

import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_hangar_props as P  # noqa: E402
import kit as K  # noqa: E402
from build_hangar_props import SLATE, X, Y, Z, rx, ry, rz  # noqa: E402
from kit import CREAM, CYAN, INK, ORANGE, YELLOW  # noqa: E402

K.W.KINDS.update({
    "zuva_stone": {"c": "6f5f86", "r": 0.82},
    "zuva_dark": {"c": "4d4263", "r": 0.86},
    "tea": {"c": "a5452a", "r": 0.12},
    "clear_glass": {"c": "b9c7c4", "r": 0.10},
    "crust": {"c": "b9783f", "r": 0.86},
    "crumb": {"c": "d9b27c", "r": 0.94},
    "cloth_violet": {"c": "7c62a6", "r": 0.95, "cloth": 1.0},
    "quartz_glow": {"c": "dfe9ea", "r": 0.18, "e": 0.55},
    "glow_violet": {"c": "a98ae0", "r": 0.3, "e": 0.9},
    "glow_amber": {"c": "e8b05a", "r": 0.3, "e": 0.9},
    "pleat": {"c": "ddd5c3", "r": 0.94, "cloth": 0.5},
})


# --- crystals --------------------------------------------------------------------------------

def shard(k, kind, p, d, r, h, sides=6, twist=0.0, tint=1.0):
    """A pointed crystal: prism with a six-sided tip, growing from p along d."""
    d = Vector(d).normalized()
    b = K.basis_from(d)
    p = Vector(p)
    import bmesh
    bm = bmesh.new()
    rings = []
    for t, q in ((0.0, 0.92), (0.72, 1.0)):
        rings.append([bm.verts.new(p + d * h * t + b @ Vector((math.cos(twist + math.tau * i / sides) * r * q, 0, math.sin(twist + math.tau * i / sides) * r * q))) for i in range(sides)])
    tip = bm.verts.new(p + d * h + b @ Vector((r * 0.12, 0, -r * 0.08)))
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
        bm.faces.new((rings[1][i], rings[1][j], tip))
    bm.faces.new(rings[0][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return k.add(bm, kind, "Shard", r * 0.05, 1, 20.0, tint)


# --- the power unit -----------------------------------------------------------------------------

UNIT_W, UNIT_H, UNIT_D = 1.10, 0.94, 0.42
WINDOW_AT = (-0.24, 0.53)
DIAL_AT = (0.27, 0.64)


def power_unit(k):
    """Crystal stove under the porthole: a round glass door on the left, the
    dial on the right, a brass hopper on top (wall plane z = 0)."""
    w, h, d = UNIT_W, UNIT_H, UNIT_D
    k.rbox("navy", (w - 0.06, 0.10, d - 0.05), (0, 0.05, d / 2 - 0.02), r=0.05, bevel=0.012)
    k.rbox("cream", (w, h - 0.10, d), (0, 0.10 + (h - 0.10) / 2, d / 2), r=0.10, bevel=0.024, segs=3, k=6, name="Body")
    k.rbox("orange", (w + 0.012, 0.035, d + 0.012), (0, 0.80, d / 2), r=0.105, bevel=0.006, k=6, name="Band")
    # the furnace door
    x, y = WINDOW_AT
    k.lathe("charcoal", [(0.0, 0.0), (0.168, 0.0), (0.168, -0.12), (0.0, -0.12)], (x, y, d + 0.003), Z, 44, name="Pit", k=1)
    k.lathe("steel_soft", [(0.152, 0.0), (0.215, 0.0), (0.22, 0.02, 0.008), (0.205, 0.045, 0.012), (0.168, 0.05, 0.010), (0.155, 0.03, 0.006), (0.152, 0.0)], (x, y, d), Z, 48, name="Rim", k=3)
    k.torus("orange", 0.188, 0.010, (x, y, d + 0.047), Z, 48, 8)
    for i in range(6):
        a = i * math.tau / 6 + 0.26
        k.bolt((x + math.cos(a) * 0.188, y + math.sin(a) * 0.188, d + 0.054), Z, 0.010, 0.007)
    k.rbox("navy", (0.05, 0.15, 0.05), (x - 0.235, y, d + 0.02), r=0.02, axis="z", bevel=0.008, name="Hinge")
    k.handle("orange", (x + 0.185, y - 0.06, d + 0.045), (x + 0.185, y + 0.06, d + 0.045), (0, 0, 0.045), 0.010)
    # the dial
    x, y = DIAL_AT
    k.lathe("charcoal", [(0, 0), (0.125, 0, 0.004), (0.13, 0.026, 0.01), (0.112, 0.034, 0.006), (0.106, 0.018), (0, 0.018)], (x, y, d - 0.002), Z, 44, name="Dial", k=3)
    k.decal(k.sheet.draw(360, 360, dial_art), (0.208, 0.208), (x, y, d + 0.0166), Z, Y, "cream", r=0.104)
    # breakers under it
    k.rbox("slate", (0.30, 0.15, 0.02), (x, 0.38, d + 0.006), r=0.02, axis="z", bevel=0.005, name="Panel")
    for i in range(3):
        xx = x - 0.09 + i * 0.09
        k.rbox("gasket", (0.045, 0.085, 0.012), (xx, 0.385, d + 0.018), r=0.008, axis="z", bevel=0.003)
        up = i != 2
        k.rbox("orange" if i == 0 else "cream", (0.030, 0.045, 0.028), (xx, 0.385 + (0.016 if up else -0.016), d + 0.030), r=0.006, axis="z", bevel=0.005)
        k.cyl("glow_green" if up else "glow_heat", 0.007, 0.006, 0.006, (xx, 0.448, d + 0.018), Z, 12, 0.002)
    k.decal(k.sheet.draw(420, 84, K.stencil("KUVARS YAKAR")), (0.34, 0.068), (x - 0.01, 0.215, d + 0.0007), Z, Y, "cream")
    k.decal(k.sheet.draw(180, 180, bolt_art), (0.10, 0.10), (-0.398, 0.226, d + 0.0007), Z, Y, "cream")
    k.grille(0.34, 0.07, (-0.165, 0.225, d), n=5)
    # hopper on top
    k.lathe("brass", [(0.045, 0.0), (0.05, 0.03, 0.01), (0.105, 0.115, 0.015), (0.115, 0.13, 0.004), (0.108, 0.133), (0.096, 0.115), (0.04, 0.032)], (-0.24, h - 0.004, 0.2), Y, 34, name="Hopper", k=3)
    k.lathe("charcoal", [(0, 0.05), (0.06, 0.05)], (-0.24, h - 0.004, 0.2), Y, 24, name="Throat", k=1)
    # a tray of quartz waiting on the lid
    k.tub("navy_soft", (0.30, 0.055, 0.2), 0.012, 0.03, (0.26, h - 0.002, 0.2), bevel=0.005)
    rnd = random.Random(5)
    for i in range(9):
        a = rnd.uniform(0, math.tau)
        shard(k, "powder_white", (0.26 + rnd.uniform(-0.09, 0.09), h + 0.028, 0.2 + rnd.uniform(-0.05, 0.05)), (math.cos(a) * 0.9, rnd.uniform(0.15, 0.7), math.sin(a) * 0.9), rnd.uniform(0.012, 0.019), rnd.uniform(0.05, 0.085), 6, a)
    # pipes into the wall and along the floor
    for sx, r, kind in ((-1, 0.026, "copper"), (1, 0.022, "steel_soft")):
        k.tube(kind, [(sx * 0.52, 0.34, 0.14), (sx * 0.63, 0.34, 0.14), (sx * 0.66, 0.40, 0.14), (sx * 0.66, 0.92, 0.12), (sx * 0.66, 0.98, 0.07), (sx * 0.66, 0.99, 0.0)], r, 14, 6, name="Pipe")
        for q in ((sx * 0.57, 0.34, 0.14), (sx * 0.66, 0.62, 0.131)):
            ax = X if q[1] < 0.5 else (0, 1, -0.05)
            k.cyl("charcoal", r * 1.45, r * 1.45, 0.028, q, ax, 20, 0.004)
        k.lathe("cream_dark", [(r * 1.1, 0.0), (r * 2.1, 0.0, 0.004), (r * 2.0, 0.014, 0.004), (r * 1.1, 0.014)], (sx * 0.66, 0.99, 0.0), Z, 24, k=2)
    k.cable([(0.40, 0.12, 0.38), (0.52, 0.03, 0.40), (0.68, 0.014, 0.30), (0.80, 0.014, 0.10), (0.82, 0.014, 0.0)], 0.013, "cloth_orange")


def power_crystals(k):
    """What glows behind the glass of the power unit (unit space)."""
    x, y = WINDOW_AT
    rnd = random.Random(11)
    z = UNIT_D - 0.055
    for i in range(11):
        a = -math.pi / 2 + (i - 5) * 0.27
        lean = (math.cos(a + math.pi) * 0.55, 1.0, rnd.uniform(-0.12, 0.4))
        shard(k, "quartz_glow", (x + math.cos(a) * 0.118 * (0.35 + 0.65 * (i % 2)), y - 0.150 + abs(i - 5) * 0.011, z + rnd.uniform(-0.02, 0.01)), lean, rnd.uniform(0.018, 0.031), rnd.uniform(0.12, 0.23) - abs(i - 5) * 0.012, 6, a)


def power_glass(k):
    x, y = WINDOW_AT
    k.lathe("tint_glass", [(0.0, 0.032), (0.10, 0.026), (0.158, 0.008), (0.158, 0.004), (0.10, 0.022), (0.0, 0.028)], (x, y, UNIT_D + 0.004), Z, 40, name="Glass", k=1)


def power_needle(k):
    """Dial needle, its axle at the origin, pointing up (+y)."""
    k.prism("orange", [(-0.006, -0.02), (0.006, -0.02), (0.0025, 0.085), (-0.0025, 0.085)], 0.0, 0.004, "z", bevel=0.0008, segs=1, name="Needle")
    k.cyl("charcoal", 0.013, 0.011, 0.009, (0, 0, 0.004), Z, 20, 0.002)


def dial_art(d, w, h, im, label="ENERJİ"):
    d.ellipse((0, 0, w, h), fill="#e4dccb")
    c = w / 2
    lo, hi = math.radians(225), math.radians(-45)
    for i in range(31):                                            # low quarter in orange
        a0 = lo + (hi - lo) * i / 40.0
        if i > 10:
            break
        d.line((c + math.cos(a0) * w * 0.36, c - math.sin(a0) * w * 0.36, c + math.cos(a0) * w * 0.43, c - math.sin(a0) * w * 0.43), fill=ORANGE, width=int(w * 0.03))
    for i in range(21):
        a = lo + (hi - lo) * i / 20
        r0 = 0.33 if i % 5 == 0 else 0.385
        d.line((c + math.cos(a) * w * r0, c - math.sin(a) * w * r0, c + math.cos(a) * w * 0.44, c - math.sin(a) * w * 0.44), fill=INK, width=int(w * (0.017 if i % 5 == 0 else 0.009)))
    K.text_fit(d, (w * 0.3, h * 0.68, w * 0.7, h * 0.82), label, "BarlowCondensed-Bold", INK)


def bolt_art(d, w, h, im):
    d.ellipse((w * 0.04, h * 0.04, w * 0.96, h * 0.96), outline=ORANGE, width=int(w * 0.07))
    d.polygon([(w * 0.56, h * 0.16), (w * 0.3, h * 0.55), (w * 0.48, h * 0.55), (w * 0.42, h * 0.86), (w * 0.71, h * 0.42), (w * 0.52, h * 0.42)], fill=ORANGE)


# --- the air filter ------------------------------------------------------------------------------

FILTER_FRONT = 0.10                                                # the case's face; the hatch in the wall is behind it
FILTER_DIAL = (-0.235, 1.275)
TRAY_AT = (0.0, 0.735, FILTER_FRONT + 0.004)                       # where RoomLife puts FilterTray


CREW = ("Defne", "Kaan", "Mira", "Teo", "Asya", "Emir", "Leyla", "Baran")
PENS = (INK, "#4b7f86", "#6b5a86", "#5b6473", "#6d7f4e", "#87603f", "#7a4a6a", "#3e5f8f")


def roster_art(d, w, h, im):
    """Whose turn it was to clean the filter. Eight pens for four weeks, then
    one pen for everybody: fifteen days so far (as on the whiteboard)."""
    d.rectangle((0, 0, w, h), fill="#ece4d3")
    K.text_fit(d, (w * 0.08, h * 0.080, w * 0.92, h * 0.190), "SÜZGEÇ NÖBETİ", "BarlowCondensed-Bold", INK)
    d.line((w * 0.08, h * 0.212, w * 0.92, h * 0.212), fill=ORANGE, width=int(h * 0.010))
    rnd = random.Random(12)
    x0, cw, y0, step = w * 0.40, w * 0.076, h * 0.292, h * 0.0835
    small = K.font("Barlow-Medium", h * 0.046)
    d.text((w * 0.08, h * 0.273), "hafta", font=small, fill="#6b7485", anchor="ls")
    for c in range(7):
        d.text((x0 + (c + 0.5) * cw, h * 0.273), str(c + 1), font=small, fill="#6b7485", anchor="ms")
        d.line((x0 + c * cw, y0, x0 + c * cw, y0 + 8 * step), fill="#d3cab8", width=max(1, int(h * 0.003)))
    for i, who in enumerate(CREW):
        y = y0 + i * step
        d.line((w * 0.08, y, x0 + 7 * cw, y), fill="#d3cab8", width=max(1, int(h * 0.003)))
        K.text_fit(d, (w * 0.08, y + step * 0.17, w * 0.38, y + step * 0.95), who, "Barlow-Medium", INK, "lm", like=CREW)
        for c in range(6 if i else 7):
            x, m, s = x0 + (c + 0.5) * cw + rnd.uniform(-0.07, 0.07) * cw, y + step * (0.52 + rnd.uniform(-0.06, 0.06)), step * rnd.uniform(0.27, 0.34)
            d.line([(x - s * 0.85, m - s * 0.05), (x - s * 0.25, m + s * 0.72), (x + s, m - s * 0.80)], fill=PENS[i] if c < 4 else ORANGE,
                   width=max(2, int(h * 0.0105)), joint="curve")
    d.line((w * 0.08, y0 + 8 * step, x0 + 7 * cw, y0 + 8 * step), fill="#d3cab8", width=max(1, int(h * 0.003)))


def air_filter(k):
    """The station's air filter over the hatch in the workshop nook: a hood with
    two ducts to the ceiling, the dial, the duty roster, the frame the tray
    slides into (wall plane z = 0). FilterTray, FilterPleats and a PowerNeedle go on top."""
    f = FILTER_FRONT
    k.rbox("cream", (0.88, 1.26, f - 0.02), (0, 0.94, (f + 0.02) / 2), r=0.09, axis="z", bevel=0.016, segs=3, k=6, name="Case")
    k.rbox("orange", (0.888, 0.024, f - 0.012), (0, 1.075, (f + 0.02) / 2), r=0.01, axis="z", bevel=0.004, name="Band")
    # the frame round the tray, dark inside, a latch on either side
    x, y, z = TRAY_AT
    with k.at((x, y, f - 0.004), pitch=90):
        k.tub("navy", (0.70, 0.052, 0.58), 0.034, 0.055, floor=0.006, bevel=0.006, name="Housing")
    k.box("gasket", (0.628, 0.508, 0.002), (x, y, f + 0.003), 0.0, name="Hidden")
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.screw((sx * 0.322, y + sy * 0.262, f + 0.048), Z, 0.0085)
        k.rbox("steel_soft", (0.050, 0.150, 0.010), (sx * 0.395, y, f + 0.004), r=0.012, axis="z", bevel=0.003)
        k.rbox("orange", (0.030, 0.100, 0.020), (sx * 0.395, y - 0.010, f + 0.022), r=0.010, axis="z", bevel=0.006)
        k.tube("steel_soft", [(sx * 0.395, y + 0.052, f + 0.018), (sx * 0.375, y + 0.052, f + 0.050), (sx * 0.338, y + 0.052, f + 0.056)], 0.0042, 8, 4)
        k.rbox("steel_soft", (0.016, 0.030, 0.014), (sx * 0.338, y + 0.052, f + 0.052), r=0.004, axis="z", bevel=0.003)
    k.decal(k.sheet.draw(620, 60, K.stencil("ÇEK, SİLKELE, GERİ TAK", INK, "BarlowCondensed-SemiBold")), (0.40, 0.0387), (0, 0.380, f), Z, Y, "cream")
    # the dial: how much gets through
    x, y = FILTER_DIAL
    k.lathe("charcoal", [(0, 0), (0.125, 0, 0.004), (0.13, 0.026, 0.01), (0.112, 0.034, 0.006), (0.106, 0.018), (0, 0.018)], (x, y, f - 0.002), Z, 44, name="Dial", k=3)
    k.decal(k.sheet.draw(360, 360, lambda d, w, h, im: dial_art(d, w, h, im, "HAVA")), (0.208, 0.208), (x, y, f + 0.0166), Z, Y, "cream", r=0.104)
    # the roster on its board
    with k.at((0.190, 1.258, f), roll=-1.6):
        k.rbox("wood", (0.292, 0.332, 0.012), (0, 0, 0.006), r=0.018, axis="z", bevel=0.003)
        k.box("paper", (0.258, 0.294, 0.0016), (0, -0.008, 0.0126), 0.0)
        k.decal(k.sheet.draw(460, 524, roster_art), (0.256, 0.292), (0, -0.008, 0.0134), Z, Y, "paper")
        k.rbox("steel_soft", (0.096, 0.034, 0.012), (0, 0.139, 0.019), r=0.008, axis="z", bevel=0.004)
        k.cyl("charcoal", 0.0045, 0.0045, 0.086, (0, 0.147, 0.025), X, 12, 0.001)
    # the hood
    k.prism("cream", [(0.02, 1.460), (0.098, 1.460), (0.220, 1.532), (0.220, 1.655), (0.02, 1.655)], -0.415, 0.415, "x", (0, 0, 0), 0.016, 3, name="Hood")
    k.rbox("navy", (0.66, 0.084, 0.010), (0, 1.592, 0.222), r=0.022, axis="z", bevel=0.003, name="Plate")
    k.decal(k.sheet.draw(760, 88, K.stencil("HAVA SÜZGECİ", CREAM)), (0.54, 0.0625), (0, 1.592, 0.227), Z, Y, "navy")
    for sx in (-1, 1):
        k.screw((sx * 0.303, 1.592, 0.227), Z, 0.0080)
        # ribbed ducts up to the ceiling, held to the wall halfway
        x, z, top = sx * 0.255, 0.122, 2.86
        n = 21
        a, b = 1.712, top - 0.03
        prof = [(0.070, a)]
        for i in range(n):
            q = a + (b - a) * i / n
            s = (b - a) / n
            prof += [(0.070, q + s * 0.18), (0.079, q + s * 0.42), (0.079, q + s * 0.66), (0.070, q + s * 0.90)]
        prof.append((0.070, b))
        k.lathe("steel_soft", prof, (x, 0, z), Y, 26, name="Duct", k=1)
        k.lathe("charcoal", [(0.0, 1.650), (0.100, 1.650, 0.004), (0.100, 1.668, 0.006), (0.084, 1.676, 0.004), (0.084, 1.722, 0.004), (0.0, 1.722)], (x, 0, z), Y, 32, name="Collar", k=2)
        k.lathe("orange", [(0.084, 1.690), (0.090, 1.690, 0.002), (0.090, 1.708, 0.002), (0.084, 1.708), (0.084, 1.690)], (x, 0, z), Y, 32, name="Clamp", k=2)
        k.lathe("cream_dark", [(0.074, top - 0.045), (0.082, top - 0.045, 0.003), (0.108, top - 0.012, 0.006), (0.108, top - 0.001), (0.074, top - 0.001), (0.074, top - 0.045)], (x, 0, z), Y, 32, name="Flange", k=2)
        k.lathe("orange", [(0.079, 2.262), (0.086, 2.262, 0.002), (0.086, 2.288, 0.002), (0.079, 2.288), (0.079, 2.262)], (x, 0, z), Y, 32, name="Clamp", k=2)
        k.box("slate", (0.036, 0.024, 0.048), (x, 2.275, 0.022), 0.003)
    k.box("slate", (0.62, 0.050, 0.012), (0, 2.275, 0.006), 0.003)
    # the pot that went aboard as a spare filter
    P.plant_pot(k, (0.0, 1.654, 0.108), 0.050, "terracotta", 21, 13, 1.0)
    P.card(k, 0.004, 1.655, 0.186, "yedek süzgeç", w=0.140, h=0.040, yaw=-5)


def filter_tray(k):
    """The filter's frame, origin at the middle of its back: it slides out
    along +z to be shaken. FilterPleats sit in it."""
    with k.at(pitch=90):
        k.tub("orange", (0.620, 0.046, 0.500), 0.030, 0.034, floor=0, bevel=0.006, name="Frame")
    for y in (-0.135, 0.135):
        k.rbox("steel_soft", (0.572, 0.014, 0.005), (0, y, 0.0375), r=0.003, axis="z", bevel=0.0015)
    k.rbox("orange", (0.250, 0.092, 0.012), (0, 0, 0.0405), r=0.024, axis="z", bevel=0.004)
    k.handle("charcoal", (-0.085, 0, 0.0465), (0.085, 0, 0.0465), (0, 0, 0.050), 0.0125, "steel_soft", 12)


def filter_pleats(k):
    """The folded paper in the tray, a mesh of its own: dust darkens it."""
    n, w = 19, 0.566
    fold = [(-w / 2 + w * i / (2 * n), -(0.034 if i % 2 else 0.009)) for i in range(2 * n + 1)]
    k.prism("pleat", [(w / 2, -0.004), (-w / 2, -0.004)] + fold, -0.222, 0.222, "y", (0, 0, 0), 0.0, name="Pleats")


# --- the laser platform ----------------------------------------------------------------------------

def laser_base(k):
    """Round cracking platform: plinth, turntable with clamps, panel on a stalk."""
    k.lathe("navy", [(0, 0), (0.60, 0.0, 0.01), (0.60, 0.05, 0.012), (0.55, 0.075, 0.01), (0, 0.075)], (0, 0, 0), Y, 64, name="Plinth", k=3)
    body = k.lathe("cream", [(0, 0.07), (0.50, 0.07), (0.47, 0.30, 0.05), (0.52, 0.47, 0.05), (0.52, 0.53, 0.02), (0.42, 0.55, 0.01), (0, 0.55)], (0, 0, 0), Y, 72, name="Body", k=5)
    k.lathe("orange", [(0.521, 0.475), (0.529, 0.48, 0.003), (0.529, 0.52, 0.003), (0.521, 0.525)], (0, 0, 0), Y, 72, name="Band", k=2)
    k.lathe("charcoal", [(0, 0.55), (0.36, 0.55, 0.004), (0.36, 0.572, 0.008), (0.30, 0.576, 0.006), (0.285, 0.566), (0, 0.566)], (0, 0, 0), Y, 60, name="Table", k=3)
    k.decal(k.sheet.draw(560, 560, table_art), (0.56, 0.56), (0, 0.5668, 0), Y, (0, 0, -1), "charcoal", r=0.28)
    for i in range(3):                                             # clamps that hold the stone
        with k.at((0, 0.572, 0), yaw=i * 120 + 30):
            k.rbox("steel_soft", (0.05, 0.03, 0.12), (0, 0.012, 0.2), r=0.012, bevel=0.005)
            k.prism("steel_mid", K.fillet([(-0.15, 0.02, 0.0), (-0.12, 0.10, 0.02), (-0.085, 0.10, 0.012), (-0.10, 0.02, 0.0)]), -0.018, 0.018, "x", (0, 0, 0), 0.004, 2)
            k.cyl("rubber", 0.016, 0.016, 0.04, (0, 0.1, 0.10), X, 14, 0.004)
    # vents and service door round the waist
    for i in range(20):
        a = math.radians(48 + i * 7.5)
        with k.at((math.cos(a) * 0.482, 0.23, -math.sin(a) * 0.482), yaw=math.degrees(a) + 90):
            k.rbox("charcoal", (0.026, 0.16, 0.02), (0, 0, 0), r=0.01, axis="z", bevel=0.003)
    k.drape(k.sheet.draw(520, 110, K.stencil("LAZER", INK)), (0.30, 0.064), (0, 0.22, 0.48), (0, 0.13, 1), Y, body, "cream", cells=(18, 4))
    # chute and bowl for the opened stones
    with k.at((0, 0, 0), yaw=62):
        k.prism("steel_soft", K.fillet([(-0.40, 0.52, 0.0), (-0.74, 0.36, 0.02), (-0.74, 0.345, 0.0), (-0.40, 0.50, 0.0)]), -0.10, 0.10, "x", (0, 0, 0), 0.003, 1)
        for sx in (-1, 1):
            k.prism("orange", K.fillet([(-0.40, 0.57, 0.0), (-0.74, 0.40, 0.02), (-0.74, 0.34, 0.0), (-0.40, 0.49, 0.0)]), sx * 0.105 - 0.008, sx * 0.105 + 0.008, "x", (0, 0, 0), 0.003, 1)
        k.tub("navy_soft", (0.34, 0.24, 0.30), 0.016, 0.06, (0, 0.0, 0.80), taper=0.03, bevel=0.007)
        k.tub("orange", (0.36, 0.025, 0.32), 0.026, 0.065, (0, 0.225, 0.80), bevel=0.006, floor=0.0)
    # panel on its stalk
    with k.at((0, 0, 0), yaw=-38):
        k.tube("steel_mid", [(0, 0.05, 0.56), (0, 0.55, 0.62), (0, 0.86, 0.60)], 0.020, 14, 5)
        with k.at((0, 0.96, 0.60), pitch=-28):
            k.rbox("cream", (0.32, 0.22, 0.05), (0, 0, 0), r=0.035, axis="z", bevel=0.010, segs=3)
            k.rbox("charcoal", (0.27, 0.13, 0.012), (0, 0.024, 0.024), r=0.015, axis="z", bevel=0.003)
            k.decal(k.sheet.draw(420, 190, laser_screen), (0.255, 0.115), (0, 0.024, 0.0305), Z, Y, "screen")
            for i in range(4):
                k.cyl(["orange", "glow_yellow", "cream_dark", "glow_cyan"][i], 0.012, 0.011, 0.012, (-0.09 + i * 0.06, -0.075, 0.03), Z, 16, 0.003)
    k.cable([(-0.35, 0.10, -0.42), (-0.5, 0.02, -0.52), (-0.62, 0.014, -0.42), (-0.78, 0.014, -0.5)], 0.018, "rubber")


def table_art(d, w, h, im):
    d.ellipse((0, 0, w, h), fill="#343b46")
    c = w / 2
    for r in (0.92, 0.62, 0.3):
        d.ellipse((c - c * r, c - c * r, c + c * r, c + c * r), outline="#c96f40" if r > 0.9 else "#78838f", width=int(w * 0.008))
    for i in range(36):
        a = i * math.tau / 36
        r0 = 0.80 if i % 3 else 0.72
        d.line((c + math.cos(a) * c * r0, c + math.sin(a) * c * r0, c + math.cos(a) * c * 0.88, c + math.sin(a) * c * 0.88), fill="#e4dccb", width=int(w * 0.006))
    d.line((c - c * 0.2, c, c + c * 0.2, c), fill="#e4dccb", width=int(w * 0.006))
    d.line((c, c - c * 0.2, c, c + c * 0.2), fill="#e4dccb", width=int(w * 0.006))


def laser_screen(d, w, h, im):
    """What the laser sees: the stone in cross-hairs with the cut across it, and three gauges."""
    d.rectangle((0, 0, w, h), fill="#26303b")
    cx, cy, r = w * 0.05 + h * 0.38, h * 0.5, h * 0.38
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):                          # corners of the target
        d.line([(cx + sx * r, cy + sy * r * 0.62), (cx + sx * r, cy + sy * r), (cx + sx * r * 0.62, cy + sy * r)], fill=CYAN, width=int(h * 0.022), joint="curve")
    rim = [(cx + math.cos(a) * r * 0.74 * (1 + 0.05 * math.sin(2 * a + 0.8) + 0.04 * math.sin(5 * a)), cy + math.sin(a) * r * 0.66 * (1 + 0.05 * math.sin(3 * a + 2.0))) for a in [math.tau * i / 60 for i in range(61)]]
    d.polygon(rim, fill="#3b4857")
    d.line(rim, fill=CYAN, width=int(h * 0.022), joint="curve")
    n = 9
    for i in range(n):                                                           # the cut: done on the left, still to come on the right
        x0 = cx - r * 0.62 + r * 1.24 * i / n
        d.line((x0, cy + r * 0.04 * math.sin(i * 2.1), x0 + r * 0.085, cy + r * 0.04 * math.sin(i * 2.1 + 1)), fill=ORANGE if i < 6 else "#6d7c8c", width=int(h * 0.028))
    x = cx - r * 0.62 + r * 1.24 * 6 / n - r * 0.03
    d.ellipse((x - h * 0.03, cy - h * 0.03, x + h * 0.03, cy + h * 0.03), fill=YELLOW)
    names = ["GÜÇ", "ISI", "TOZ"]
    for i, (name, v) in enumerate(zip(names, (0.82, 0.46, 0.28))):
        y = h * (0.17 + i * 0.25)
        K.text_fit(d, (w * 0.47, y, w * 0.59, y + h * 0.16), name, "BarlowCondensed-SemiBold", "#dfe3e6", "lm", like=names)
        d.rounded_rectangle((w * 0.62, y + h * 0.035, w * 0.95, y + h * 0.125), h * 0.03, fill="#3b4857")
        d.rounded_rectangle((w * 0.62, y + h * 0.035, w * (0.62 + 0.33 * v), y + h * 0.125), h * 0.03, fill=(CYAN, ORANGE, YELLOW)[i])


def laser_arms(k):
    """The three arms with the laser heads, turning about y; heads aim at
    (0, 0.70, 0) (platform space)."""
    k.lathe("steel_soft", [(0.405, 0.535), (0.455, 0.535, 0.006), (0.455, 0.57, 0.008), (0.405, 0.575, 0.006), (0.405, 0.535)], (0, 0, 0), Y, 60, name="Race", k=2)
    for i in range(3):
        with k.at((0, 0, 0), yaw=i * 120):
            k.tube("cream", [(0, 0.56, 0.43), (0, 0.74, 0.50), (0, 0.95, 0.47), (0, 1.08, 0.36)], 0.030, 16, 6, name="Arm", rfn=lambda t: 1.15 - 0.35 * t)
            for t in ((0, 0.66, 0.475), (0, 0.90, 0.488)):
                k.torus("orange", 0.034, 0.008, t, (0, 1, 0.12), 24, 8)
            aim = (Vector((0, 0.70, 0)) - Vector((0, 1.09, 0.34))).normalized()
            m = K.basis_from(aim).to_4x4()
            with k.at((0, 1.09, 0.34), m=m):
                k.lathe("navy", [(0, -0.10), (0.045, -0.10, 0.012), (0.052, -0.02, 0.02), (0.052, 0.06, 0.012), (0.034, 0.09, 0.006), (0.030, 0.14, 0.004), (0.020, 0.142), (0.018, 0.10)], (0, 0, 0), Y, 28, name="Head", k=4)
                k.torus("orange", 0.052, 0.006, (0, 0.03, 0), Y, 28, 8)
                k.cyl("glow_heat", 0.017, 0.015, 0.012, (0, 0.13, 0), Y, 18, 0.002)
            k.cable([(0.02, 0.60, 0.455), (0.045, 0.8, 0.535), (0.04, 1.0, 0.47), (0.02, 1.12, 0.38)], 0.008, "rubber")


# --- the drone --------------------------------------------------------------------------------------

def drone(k):
    """A round collector drone, 0.44 m wide; origin = its centre, the eye at +z."""
    shell = k.blob("cream", (0.40, 0.33, 0.40), (0, 0.015, 0), 0.92, 0.95, 48, 26, name="Shell")
    k.blob("navy", (0.375, 0.20, 0.375), (0, -0.075, 0), 0.9, 0.95, 44, 20, name="Belly")
    k.lathe("orange", [(0.195, -0.03), (0.213, -0.026, 0.006), (0.213, 0.01, 0.006), (0.195, 0.016)], (0, 0, 0), Y, 52, name="Belt", k=3)
    # one big eye
    e = Vector((0, 0.045, 0.165))
    n = Vector((0, 0.12, 1)).normalized()
    k.lathe("charcoal", [(0, 0.0), (0.088, 0.0), (0.092, 0.03, 0.012), (0.074, 0.046, 0.008), (0.064, 0.03), (0, 0.03)], e, n, 40, name="Socket", k=4)
    k.lathe("glow_cyan", [(0, 0.045), (0.035, 0.041), (0.062, 0.028)], e, n, 32, name="Iris", k=2)
    k.lathe("screen_off", [(0, 0.052), (0.018, 0.050), (0.026, 0.044)], e, n, 24, name="Pupil", k=2)
    k.torus("orange", 0.081, 0.006, e + n * 0.044, n, 36, 8)
    # thrusters
    for sx in (-1, 1):
        with k.at((sx * 0.205, 0.0, -0.02), roll=sx * 8):
            k.lathe("steel_soft", [(0, 0.055), (0.030, 0.055, 0.012), (0.040, 0.01, 0.02), (0.034, -0.05, 0.01), (0.044, -0.075, 0.004), (0.036, -0.075), (0.026, -0.045), (0, -0.04)], (0, 0, 0), Y, 26, name="Thruster", k=4)
            k.torus("orange", 0.040, 0.005, (0, 0.012, 0), Y, 26, 8)
            k.cyl("glow_yellow", 0.026, 0.026, 0.004, (0, -0.052, 0), Y, 18, 0.001)
    # claws tucked under the belly
    for i in range(3):
        with k.at((0, -0.135, 0), yaw=i * 120 + 60):
            k.tube("steel_mid", [(0, 0, 0.075), (0, -0.045, 0.125), (0, -0.10, 0.12), (0, -0.145, 0.07)], 0.0105, 10, 5, name="Claw", rfn=lambda t: 1.1 - 0.45 * t)
            k.blob("rubber", (0.022, 0.03, 0.022), (0, -0.147, 0.066), 0.8, 0.8, 12, 8)
            k.cyl("charcoal", 0.016, 0.016, 0.03, (0, 0, 0.078), X, 14, 0.003)
    # antenna, the ship's badge
    k.tube("steel_mid", [(0.05, 0.165, -0.06), (0.062, 0.215, -0.075), (0.066, 0.27, -0.085)], 0.0045, 8, 4)
    k.blob("orange", (0.026, 0.026, 0.026), (0.067, 0.28, -0.087), seg=16, rings=10)
    k.drape(k.sheet.draw(150, 150, K.eclipse(INK)), (0.078, 0.078), (-0.128, 0.085, 0.115), (-0.70, 0.45, 0.62), Y, shell, "cream")
    k.lathe("cream_dark", [(0, 0.012), (0.05, 0.010, 0.004), (0.055, 0.0)], (0, 0.177, 0), Y, 28, name="Cap", k=2)


# --- tea ----------------------------------------------------------------------------------------------

def tulip(k, p, tea=True):
    """Slim-waisted tea glass on its saucer."""
    with k.at(p):
        k.lathe("cream", [(0, 0.004), (0.020, 0.004), (0.042, 0.010, 0.006), (0.045, 0.013), (0.040, 0.013), (0.018, 0.007), (0, 0.007)], (0, 0, 0), Y, 28, name="Saucer", k=3)
        k.torus("orange", 0.0405, 0.0014, (0, 0.0128, 0), Y, 28, 6)
        if tea:
            k.lathe("tea", [(0, 0.010), (0.017, 0.010), (0.0205, 0.022, 0.008), (0.0155, 0.042, 0.01), (0.0195, 0.066, 0.01), (0.0208, 0.070), (0, 0.070)], (0, 0, 0), Y, 22, name="Tea", k=3)
        k.lathe("clear_glass", [(0.0218, 0.0695), (0.0232, 0.080), (0.0222, 0.080), (0.0208, 0.0695)], (0, 0, 0), Y, 22, name="Lip", k=1)
        k.torus("brass", 0.0229, 0.0009, (0, 0.080, 0), Y, 22, 6)


def tea_set(k):
    """Copper tray with the double teapot and four glasses (origin: tray base)."""
    k.lathe("copper", [(0, 0.004), (0.200, 0.004, 0.004), (0.222, 0.022, 0.006), (0.228, 0.024), (0.224, 0.028, 0.002), (0.200, 0.0095, 0.004), (0, 0.009)], (0, 0, 0), Y, 60, name="Tray", k=3)
    for i in range(24):
        a = i * math.tau / 24
        k.blob("brass", (0.010, 0.004, 0.010), (math.cos(a) * 0.186, 0.0095, math.sin(a) * 0.186), seg=8, rings=5)
    # lower kettle and the small pot on top of it
    with k.at((-0.055, 0.009, -0.065)):
        k.lathe("steel_soft", [(0, 0), (0.062, 0.0, 0.008), (0.078, 0.045, 0.03), (0.060, 0.092, 0.02), (0.050, 0.098, 0.004), (0, 0.098)], (0, 0, 0), Y, 40, name="Kettle", k=5)
        k.tube("steel_soft", [(0.066, 0.035, 0), (0.098, 0.055, 0), (0.108, 0.088, 0), (0.122, 0.096, 0)], 0.011, 12, 5, rfn=lambda t: 1.15 - 0.5 * t)
        k.tube("navy", [(-0.066, 0.075, 0), (-0.112, 0.078, 0), (-0.116, 0.038, 0), (-0.074, 0.026, 0)], 0.0075, 10, 6, name="Grip")
        with k.at((0, 0.098, 0)):
            k.lathe("orange", [(0, 0), (0.040, 0.0, 0.006), (0.054, 0.034, 0.02), (0.040, 0.066, 0.014), (0.032, 0.070, 0.003), (0, 0.070)], (0, 0, 0), Y, 36, name="Pot", k=5)
            k.lathe("orange", [(0.034, 0.069), (0.030, 0.080, 0.008), (0.006, 0.086, 0.003), (0.0, 0.086)], (0, 0, 0), Y, 28, name="Lid", k=3)
            k.blob("navy", (0.016, 0.016, 0.016), (0, 0.093, 0), seg=14, rings=9)
            k.tube("orange", [(0.044, 0.026, 0), (0.070, 0.042, 0), (0.078, 0.066, 0), (0.088, 0.072, 0)], 0.0078, 10, 5, rfn=lambda t: 1.15 - 0.5 * t)
            k.tube("navy", [(-0.044, 0.054, 0), (-0.078, 0.056, 0), (-0.081, 0.026, 0), (-0.050, 0.018, 0)], 0.0055, 9, 6)
    for x, z in ((0.095, -0.06), (0.115, 0.045), (0.03, 0.105), (-0.075, 0.115)):
        tulip(k, (x, 0.0095, z))
    # sugar
    with k.at((0.03, 0.0095, 0.022)):
        k.lathe("cream", [(0, 0), (0.022, 0.0, 0.004), (0.033, 0.022, 0.008), (0.030, 0.024), (0.018, 0.006), (0, 0.006)], (0, 0, 0), Y, 28, k=3)
        rnd = random.Random(3)
        for i in range(7):
            k.box("powder_white", (0.012, 0.010, 0.012), (rnd.uniform(-0.012, 0.012), 0.012 + 0.006 * (i % 3), rnd.uniform(-0.012, 0.012)), 0.0015, 1, rot=ry(rnd.uniform(0, 90)))


def bread(k):
    """The hollow bread on its stone: three generations of hands in the middle."""
    from mathutils import noise as N

    def stone(p):
        return Vector((p.x, p.y, p.z)) * (1.0 + 0.05 * N.noise(p * 9.0))
    k.blob("zuva_stone", (0.34, 0.055, 0.30), (0, 0.027, 0), 0.55, 0.85, 48, 14, fn=stone, name="Stone")

    def loaf(p):
        r = math.hypot(p.x, p.z) / 0.125
        up = 1.0 if p.y > 0 else 0.0
        dip = 0.036 * max(0.0, 1.0 - (r / 0.62) ** 2) * up
        crackle = 0.004 * N.noise(p * 46.0) + 0.006 * N.noise(p * 17.0)
        return Vector((p.x * (1 + crackle * 2), p.y - dip + crackle * up, p.z * (1 + crackle * 2)))
    k.blob("crust", (0.255, 0.085, 0.245), (0, 0.082, 0), 0.72, 1.0, 64, 34, fn=loaf, name="Loaf")
    rnd = random.Random(8)
    for i in range(26):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.075, 0.112)
        y = 0.082 + 0.0425 * (max(0.0, 1 - (r / 0.1275) ** 2.8) ** (1 / 2.8)) + 0.001
        k.blob("crumb", (0.0065, 0.0032, 0.004), (math.cos(a) * r, y, math.sin(a) * r), seg=8, rings=5, rot=ry(rnd.uniform(0, 180)))
    k.prism("crumb", K.fillet([(0.13, -0.03, 0), (0.185, -0.045, 0.02), (0.175, 0.02, 0.012), (0.135, 0.02, 0)]), 0.056, 0.095, "y", (0, 0, 0), 0.012, 3, name="Piece")


def bundle(k):
    """A stone wrapped in Zuva cloth, knotted on top (origin: base)."""
    from mathutils import noise as N

    def folds(p):
        a = math.atan2(p.z, p.x)
        t = (p.y + 0.09) / 0.18
        f = 0.10 * math.sin(a * 7 + 1.3 * math.sin(a * 2)) * max(0.0, t) ** 1.3 + 0.03 * math.sin(a * 11 + 2.0 * t)
        return Vector((p.x * (1 + f), p.y, p.z * (1 + f))) * (1 + 0.05 * N.noise(p * 14))
    k.blob("cloth_violet", (0.205, 0.18, 0.20), (0, 0.088, 0), 0.85, 0.95, 60, 30, fn=folds, name="Wrap")
    k.lathe("cloth_violet", [(0.052, 0.0), (0.030, 0.018, 0.01), (0.026, 0.028, 0.008), (0.036, 0.042)], (0, 0.158, 0), Y, 24, name="Neck", k=3)
    k.torus("cloth_orange", 0.029, 0.0065, (0, 0.183, 0), Y, 24, 8)
    k.torus("cloth_orange", 0.031, 0.005, (0, 0.192, 0.001), (0.1, 1, 0), 24, 8)
    for i in range(4):
        a = i * math.tau / 4 + 0.5
        dx, dz = math.cos(a), math.sin(a)
        k.leaf("cloth_violet", (dx * 0.014, 0.196, dz * 0.014), (dx, 0.9, dz), 0.085 + 0.012 * (i % 2), 0.055, 1.3, 7, 0.5)


def zerre_bowl(k):
    """A small beaten bowl with a handful of zerre: the visitors' money."""
    k.lathe("brass", [(0, 0.004), (0.030, 0.003, 0.004), (0.066, 0.030, 0.02), (0.073, 0.044), (0.069, 0.045), (0.060, 0.030, 0.015), (0.026, 0.010), (0, 0.009)], (0, 0, 0), Y, 40, name="Bowl", k=4)
    rnd = random.Random(21)
    for i in range(22):
        a, r = rnd.uniform(0, math.tau), 0.048 * math.sqrt(rnd.random())
        kind = "glow_violet" if i % 7 == 0 else "alien_violet"
        shard(k, kind, (math.cos(a) * r, 0.018 + 0.026 * rnd.random(), math.sin(a) * r), (rnd.uniform(-1, 1), rnd.uniform(0.15, 1.1), rnd.uniform(-1, 1)), rnd.uniform(0.0042, 0.0068), rnd.uniform(0.020, 0.034), 5, a, rnd.uniform(0.85, 1.12))


# --- the gate home ------------------------------------------------------------------------------------------

GATE_R, GATE_IN, GATE_Y = 1.24, 0.96, 1.33


def gate_ring(k):
    """A ring of Zuva masonry on a stepped foot: fifteen fitted blocks, brass in
    the joints, three sockets for stones (at 90, 210 and 330 degrees)."""
    n = 15
    rnd = random.Random(4)
    for i in range(n):
        a0 = math.tau * (i + 0.035) / n + math.pi / 2 - math.pi / n
        a1 = math.tau * (i + 0.965) / n + math.pi / 2 - math.pi / n
        out = GATE_R + rnd.uniform(-0.012, 0.02)
        inn = GATE_IN + rnd.uniform(-0.008, 0.008)
        pts = [(math.cos(a0 + (a1 - a0) * t / 5) * out, math.sin(a0 + (a1 - a0) * t / 5) * out) for t in range(6)]
        pts += [(math.cos(a1 + (a0 - a1) * t / 5) * inn, math.sin(a1 + (a0 - a1) * t / 5) * inn) for t in range(6)]
        half = 0.13 + rnd.uniform(-0.008, 0.012)
        k.prism("zuva_stone" if i % 4 else "zuva_dark", pts, -half, half, "z", (0, GATE_Y, 0), 0.016, 3, rnd.uniform(0.93, 1.08), name="Block")
        # carved line on the face of every block, the visitors' letters by the look of them
        am = (a0 + a1) / 2
        for s in (-1, 1):
            for q in range(3):
                aa = am + (q - 1) * 0.10
                r0, r1 = GATE_IN + 0.085, GATE_IN + 0.085 + [0.10, 0.055, 0.12][(q + i) % 3]
                k.tube("zuva_dark" if i % 4 else "zuva_stone", [(math.cos(aa) * r0, GATE_Y + math.sin(aa) * r0, s * (half + 0.0005)), (math.cos(aa) * r1, GATE_Y + math.sin(aa) * r1, s * (half + 0.0005))], 0.007, 8, 1, name="Mark")
    ring = [(math.cos(math.tau * i / 72) * (GATE_R - 0.14), GATE_Y + math.sin(math.tau * i / 72) * (GATE_R - 0.14), 0.0) for i in range(72)]
    k.tube("brass", ring, 0.030, 10, 1, True, name="Core", smooth=False)
    k.torus("brass", GATE_IN - 0.004, 0.014, (0, GATE_Y, 0.10), Z, 80, 8)
    k.torus("brass", GATE_IN - 0.004, 0.014, (0, GATE_Y, -0.10), Z, 80, 8)
    for a in (90, 210, 330):
        aa = math.radians(a)
        c = Vector((math.cos(aa) * (GATE_R - 0.135), GATE_Y + math.sin(aa) * (GATE_R - 0.135), 0))
        for s in (-1, 1):
            k.lathe("brass", [(0, 0.0), (0.105, 0.0, 0.004), (0.112, 0.022, 0.008), (0.085, 0.034, 0.008), (0.070, 0.020), (0, 0.016)], c + Vector((0, 0, s * 0.137)), (0, 0, s), 34, name="Socket", k=3)
    # the foot: two steps and wedges
    k.rbox("zuva_dark", (1.50, 0.10, 0.74), (0, 0.05, 0), r=0.10, bevel=0.018, segs=3, k=6)
    k.rbox("zuva_stone", (1.18, 0.10, 0.54), (0, 0.145, 0), r=0.08, bevel=0.016, segs=3, k=6)
    for s in (-1, 1):
        k.prism("zuva_dark", K.fillet([(s * 0.36, 0.18, 0.0), (s * 0.60, 0.18, 0.02), (s * 0.80, 0.52, 0.03), (s * 0.70, 0.60, 0.0)]), -0.10, 0.10, "z", (0, 0, 0), 0.014, 3, name="Wedge")


def gate_stones(k):
    """The three stones that open the gate, in their sockets."""
    for a, kind in ((90, "glow_violet"), (210, "glow_cyan"), (330, "glow_amber")):
        aa = math.radians(a)
        c = Vector((math.cos(aa) * (GATE_R - 0.135), GATE_Y + math.sin(aa) * (GATE_R - 0.135), 0))
        for s in (-1, 1):
            for i in range(6):
                b = i * math.tau / 6
                shard(k, kind, c + Vector((math.cos(b) * 0.034, math.sin(b) * 0.034, s * 0.148)), (math.cos(b) * 0.55, math.sin(b) * 0.55, s), 0.020, 0.075, 5, b)
            shard(k, kind, c + Vector((0, 0, s * 0.148)), (0.05, 0.08, s), 0.030, 0.115, 6, 0.3)


KITS = {
    "props_air": ({"AirFilter": air_filter, "FilterTray": filter_tray, "FilterPleats": filter_pleats}, 2048,
                  dict(density={"FilterTray": 1.4, "FilterPleats": 1.2}, edge_r=0.004)),
    "props_machines": ({"PowerUnit": power_unit, "PowerCrystals": power_crystals, "PowerGlass": power_glass, "PowerNeedle": power_needle,
                        "LaserBase": laser_base, "LaserArms": laser_arms, "Drone": drone}, 2048,
                       dict(density={"PowerUnit": 1.25, "Drone": 1.5, "PowerNeedle": 1.5}, edge_r=0.004)),
    "props_story": ({"TeaSet": tea_set, "Bread": bread, "Bundle": bundle, "ZerreBowl": zerre_bowl, "GateRing": gate_ring, "GateStones": gate_stones}, 2048,
                    dict(density={"TeaSet": 2.6, "Bread": 2.0, "Bundle": 2.0, "ZerreBowl": 2.8, "GateRing": 0.9}, edge_r=0.004)),
}


if __name__ == "__main__":
    P.KITS.clear()
    P.KITS.update(KITS)
    P.main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
