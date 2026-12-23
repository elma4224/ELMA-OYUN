"""What the inside of a geode is worked with: the turntable it sits on, the small
hand tools that take the crystal out and clean it, and the wooden stand they
wait in.

    bash tools/blender/blender.sh tools/blender/build_fine.py -- [--draft sheet.png] [--only A,B] [--out dir]

assets/models/tools/fine_tools.glb, one atlas, one mesh per piece.

Frames (Godot axes): the hand tools lie on the table (y = 0), handle toward +X,
working tip at x = -0.125 (AXIS in scripts/station/fine_work.gd has the height
of each one's axis). The toothbrush's bristles end at y = 0 under x = -0.112.
The hair of the two sand brushes is a mesh of its own and grows out of the ferrule
at x = -0.093, so the game can bend it. TongsL and TongsR are the two arms, both hinged at (0.052, 0.008, 0).
TurnBase and TurnPlate share the middle of the turntable's foot; the geode
rests on the rubber ring (radius 0.0322, top y = 0.0290). SprayTrigger hangs in
the bottle's frame. HOLES in fine_work.gd are the holes of FineStand.
"""

import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit as K  # noqa: E402
from kit import CREAM, INK, ORANGE  # noqa: E402

OUT = os.path.join(K.REPO, "assets", "models", "tools")
AXX = (1, 0, 0)
HINGE = 0.052
HOLES = (-0.060, -0.030, 0.000, 0.034, 0.064)


def _ring_scale(d, w, h, im):
    """Degrees round the edge of the turntable."""
    c = w / 2
    d.ellipse((0, 0, w - 1, h - 1), fill=CREAM)
    for i in range(72):
        a = math.tau * i / 72
        long = 0.115 if i % 6 == 0 else (0.075 if i % 2 == 0 else 0.045)
        r1 = c * 0.955
        r0 = r1 - c * long
        d.line((c + r0 * math.sin(a), c - r0 * math.cos(a), c + r1 * math.sin(a), c - r1 * math.cos(a)),
               fill=ORANGE if i == 0 else INK, width=int(w * (0.0085 if i % 6 == 0 else 0.0048)))
    f = K.font("BarlowCondensed-SemiBold", w * 0.056)
    for i in range(12):
        a = math.tau * i / 12
        t = str(i * 30)
        tile = K.Image.new("RGBA", (int(w * 0.12), int(w * 0.08)), (0, 0, 0, 0))
        K.ImageDraw.Draw(tile).text((tile.width / 2, tile.height / 2), t, font=f, fill=ORANGE if i == 0 else INK, anchor="mm")
        tile = tile.rotate(-math.degrees(a), expand=True, resample=K.Image.BICUBIC)
        r = c * 0.800
        im.alpha_composite(tile, (int(c + r * math.sin(a) - tile.width / 2), int(c - r * math.cos(a) - tile.height / 2)))


def turn_base(k):
    k.lathe("rubber", [(0.050, 0.0), (0.064, 0.0, 0.0008), (0.064, 0.0025), (0.050, 0.0025), (0.050, 0.0)], segs=48, name="Foot")
    k.lathe("navy", [(0, 0.0022), (0.066, 0.0022, 0.0015), (0.0705, 0.0055, 0.0022), (0.0690, 0.0100, 0.0015), (0.052, 0.0100), (0, 0.0100)], segs=56, name="Base", k=4)
    # the mark the scale is read against, and a small lamp beside it
    with k.at((0, 0.0062, 0.0692), pitch=-14):
        k.rbox("orange", (0.0074, 0.0056, 0.0046), (0, 0, 0), r=0.0015, axis="z", bevel=0.0007)
    for sx in (-1, 1):
        a = math.radians(11.5 * sx)
        k.cyl("glow_cyan" if sx > 0 else "cream", 0.0016, 0.0014, 0.0020, (0.0702 * math.sin(a), 0.0062, 0.0702 * math.cos(a)), (math.sin(a), 0, math.cos(a)), 10, 0.0004, 1)
    # the motor's little housing at the back, with a vent
    with k.at((0, 0.0060, -0.0725)):
        k.rbox("navy", (0.036, 0.0100, 0.0160), (0, 0, 0), r=0.004, axis="z", bevel=0.0016)
        for i in range(4):
            k.box("gasket", (0.0032, 0.0052, 0.0010), (-0.0105 + i * 0.0070, 0, -0.0082), 0.0, name="Hidden")


def turn_plate(k):
    k.lathe("steel_soft", [(0.056, 0.0106), (0.0652, 0.0106, 0.0008), (0.0660, 0.0122, 0.0006), (0.0660, 0.0156, 0.0006), (0.0648, 0.0172, 0.0008), (0.056, 0.0172), (0.056, 0.0106)],
            segs=144, name="Edge", bumps=(72, 0.0045))
    k.lathe("cream", [(0, 0.0108), (0.0600, 0.0108), (0.0635, 0.0168), (0.0628, 0.0176, 0.0004), (0, 0.0176)], segs=64, name="Top", k=2)
    k.decal(k.sheet.draw(760, 760, _ring_scale), (0.1236, 0.1236), (0, 0.0176, 0), (0, 1, 0), (0, 0, 1), "cream", r=0.0617, k=14, lift=0.0002)
    # a deep ring, open in the middle: round undersides of 57 to 70 mm sink in up to 10 mm
    k.lathe("rubber", [(0.0270, 0.0172), (0.0390, 0.0172, 0.0006), (0.0372, 0.0265, 0.0040), (0.0324, 0.0290, 0.0016), (0.0290, 0.0262, 0.0020), (0.0270, 0.0172)], segs=52, name="Ring", k=4)
    k.lathe("charcoal", [(0, 0.0172), (0.0272, 0.0172), (0.0272, 0.0180, 0.0004), (0, 0.0180)], segs=44, name="Pad")
    for i in range(6):
        a = math.tau * (i + 0.5) / 6
        k.cyl("orange", 0.0022, 0.0020, 0.0014, (0.0432 * math.cos(a), 0.0181, 0.0432 * math.sin(a)), segs=14, bevel=0.0004)


def _hair(k, y, r0, r1, rows, wool, tint):
    """Soft hair from the ferrule (x = -0.093) to a round tip at x = -0.125."""
    rnd = k.rnd
    k.lathe(wool, [(0, 0), (r1 * 0.34, 0.0010, 0.002), (r1 * 0.66, 0.0050, 0.004), (r1 * 0.84, 0.0110, 0.006), (r0 * 0.93, 0.0268, 0.003), (r0 * 0.88, 0.0293), (0, 0.0293)],
            (-0.1206, y, 0), AXX, 24, name="Core", tint=tint * 0.80)
    for u0, n in rows:
        for i in range(n):
            a = math.tau * (i + rnd.uniform(-0.45, 0.45)) / n
            u = u0 * rnd.uniform(0.95, 1.05)
            end = -0.1254 + 0.0098 * u ** 2.8 + rnd.uniform(-0.0006, 0.0010)
            swirl = rnd.uniform(-0.14, 0.14)
            path = []
            for x, r, turn in ((-0.0905, r0 * 0.96, 0.0), (-0.0985, r1 * 0.90, 0.2), (-0.1065, r1 * 1.0, 0.5), ((-0.1065 + end) * 0.5 - 0.0008, r1 * 0.97, 0.8), (end, r1 * 0.80, 1.0)):
                path.append((x, y + math.cos(a + swirl * turn) * r * u, math.sin(a + swirl * turn) * r * u))
            k.tube(wool, path if u0 > 0.9 else path[2:], 0.00092, 5, 1, tint=tint * rnd.uniform(0.86, 1.12), rfn=lambda t: 1.0 - 0.80 * t ** 3, smooth=False)


def sand_brush(k):
    y = 0.0095
    k.lathe("brass", [(0.0070, 0), (0.0078, 0.0004, 0.0004), (0.0079, 0.0060, 0.003), (0.0062, 0.0180, 0.004), (0.0060, 0.0215, 0.0006), (0, 0.0215)], (-0.0935, y, 0), AXX, 26, name="Ferrule")
    for x in (-0.0880, -0.0850):
        k.torus("brass", 0.0077, 0.0006, (x, y, 0), AXX, 26, 6)
    k.lathe("wood", [(0, 0), (0.0057, 0, 0.0010), (0.0078, 0.0190, 0.010), (0.0060, 0.0540, 0.018), (0.0078, 0.0960, 0.014), (0.0066, 0.1160, 0.004), (0, 0.1180)],
            (-0.0732, y, 0), AXX, 22, name="Handle", k=6)
    k.lathe("orange", [(0.0060, 0), (0.0080, 0.0010, 0.0008), (0.0071, 0.0190, 0.0040), (0, 0.0212)], (0.0308, y, 0), AXX, 22, name="Butt", k=5)
    for x in (-0.0600, -0.0560):
        k.torus("cloth_navy", 0.0076, 0.0009, (x, y, 0), AXX, 20, 6)


def sand_hair(k):
    _hair(k, 0.0095, 0.0070, 0.0086, ((0.15, 5), (0.36, 14), (0.58, 25), (0.79, 38), (0.97, 58)), "cloth_cream", 1.0)


def broad_brush(k):
    y = 0.0125
    k.lathe("steel_soft", [(0.0098, 0), (0.0108, 0.0004, 0.0004), (0.0110, 0.0075, 0.003), (0.0070, 0.0190, 0.005), (0.0064, 0.0225, 0.0006), (0, 0.0225)], (-0.0935, y, 0), AXX, 30, name="Ferrule")
    k.torus("steel_soft", 0.0108, 0.0008, (-0.0875, y, 0), AXX, 30, 6)
    k.lathe("navy", [(0, 0), (0.0061, 0, 0.0010), (0.0080, 0.0200, 0.010), (0.0062, 0.0560, 0.018), (0.0084, 0.1010, 0.012), (0.0070, 0.1220, 0.004), (0, 0.1235)],
            (-0.0720, y, 0), AXX, 22, name="Handle", k=6)
    for x in (-0.0600, -0.0555, 0.0300):
        k.torus("cream", 0.0078, 0.0009, (x, y, 0), AXX, 20, 6)


def broad_hair(k):
    _hair(k, 0.0125, 0.0098, 0.0122, ((0.12, 6), (0.30, 16), (0.48, 28), (0.66, 40), (0.83, 54), (0.97, 78)), "bristle", 0.62)


def _air_label(d, w, h, im):
    K.text_fit(d, (w * 0.04, h * 0.02, w * 0.96, h * 0.98), "HAVA", "BarlowCondensed-Bold", INK)


def airpen(k):
    """Blows: air from the cartridge at the back comes out of the thin pipe."""
    y = 0.0112
    k.lathe("steel_soft", [(0.0009, 0.0040), (0.0010, 0, 0.0002), (0.0018, 0, 0.0004), (0.0020, 0.0200), (0, 0.0200)], (-0.1250, y, 0), AXX, 14, name="Pipe", k=2)
    k.cyl("gasket", 0.0010, 0.0010, 0.0010, (-0.1215, y, 0), AXX, 10, 0.0, 1, name="Hidden")
    k.lathe("steel_mid", [(0, 0), (0.0030, 0, 0.0008), (0.0068, 0.0140, 0.002), (0.0078, 0.0190, 0.001), (0, 0.0190)], (-0.1090, y, 0), AXX, 22, name="Nose")
    k.torus("orange", 0.0080, 0.0015, (-0.0888, y, 0), AXX, 24, 8)
    k.lathe("cream", [(0, 0), (0.0080, 0, 0.0010), (0.0088, 0.0240, 0.012), (0.0080, 0.0560, 0.012), (0.0092, 0.0860, 0.004), (0, 0.0870)], (-0.0875, y, 0), AXX, 26, name="Body", k=6)
    for i in range(4):
        k.torus("rubber", 0.0087, 0.0010, (-0.0770 + i * 0.0044, y, 0), AXX, 24, 6)
    # the lever the finger rests on
    with k.at((-0.0400, y + 0.0090, 0), roll=-4):
        k.rbox("navy", (0.0300, 0.0030, 0.0070), (0, 0, 0), r=0.0030, bevel=0.0011)
        k.cyl("steel_soft", 0.0011, 0.0011, 0.0090, (0.0125, -0.0010, 0), (0, 0, 1), 10, 0.0003, 1)
    k.wrap(k.sheet.draw(170, 60, _air_label), (0.0215, 0.0072), 0.0083, (-0.0150, y, 0), AXX, (0.0, 0.35, 1.0), "cream", lift=0.0006)
    k.lathe("brass", [(0, 0), (0.0086, 0, 0.0008), (0.0086, 0.0060, 0.0008), (0, 0.0060)], (-0.0015, y, 0), AXX, 24, name="Thread", bumps=(16, 0.02))
    k.lathe("orange", [(0, 0), (0.0088, 0, 0.0010), (0.0108, 0.0040, 0.003), (0.0108, 0.0330, 0.006), (0.0052, 0.0420, 0.003), (0, 0.0424)], (0.0045, y, 0), AXX, 26, name="Cell", k=5)
    k.torus("cream", 0.0108, 0.0010, (0.0170, y, 0), AXX, 26, 6)


def _tongs_arm(k, s):
    y = 0.0080
    path = [(HINGE, 0.0008), (0.0440, 0.0030), (0.0250, 0.0120), (0.0000, 0.0180), (-0.0350, 0.0205), (-0.0700, 0.0190), (-0.0980, 0.0135), (-0.1170, 0.0078)]
    pts = [Vector((p[0], p[2])) for p in K.smooth_path([(x, 0, z) for x, z in path], 5)]

    def band(a, b, inner, outer):
        """The part a..b of the arm as an outline, `inner` / `outer` off the middle line."""
        left, right = [], []
        n = len(pts) - 1
        for i in range(int(round(a * n)), int(round(b * n)) + 1):
            t = (pts[min(i + 1, n)] - pts[max(i - 1, 0)]).normalized()
            nrm = Vector((t.y, -t.x))
            if nrm.y < 0:
                nrm = -nrm
            left.append(pts[i] + nrm * outer)
            right.append(pts[i] + nrm * inner)
        return [(p.x, -p.y * s) for p in left + right[::-1]]          # prism "y": the second axis is -Z
    k.prism("steel_soft", band(0.0, 1.0, -0.0009, 0.0009), y - 0.0046, y + 0.0046, "y", (0, 0, 0), 0.0005, 1, name="Arm")
    k.prism("navy", band(0.22, 0.66, 0.0006, 0.0030), y - 0.0060, y + 0.0060, "y", (0, 0, 0), 0.0010, 2, name="Pad")
    for u in (0.32, 0.41, 0.50, 0.59):
        p = pts[int(round(u * (len(pts) - 1)))]
        k.box("cream", (0.0022, 0.0090, 0.0012), (p.x, y, (p.y + 0.0031) * s), 0.0004, 1)
    k.blob("orange", (0.0150, 0.0112, 0.0074), (-0.1180, y, 0.0072 * s), 0.8, 0.8, 16, 10, rot=Matrix.Rotation(math.radians(16 * s), 4, "Y"))
    if s > 0:
        k.lathe("navy", [(0, 0), (0.0052, 0, 0.0012), (0.0052, 0.0128, 0.0012), (0, 0.0128)], (HINGE, y - 0.0064, 0), (0, 1, 0), 18, name="Hinge")
        k.cyl("brass", 0.0026, 0.0024, 0.0016, (HINGE, y + 0.0070, 0), segs=14, bevel=0.0005)


def tongs_l(k):
    _tongs_arm(k, 1)


def tongs_r(k):
    _tongs_arm(k, -1)


def toothbrush(k):
    y = 0.0150
    k.rbox("orange", (0.0310, 0.0052, 0.0118), (-0.1120, y - 0.0012, 0), r=0.0055, bevel=0.0016, segs=3)
    rnd = k.rnd
    for i in range(8):
        for j in range(4):
            x = -0.1235 + 0.0033 * i + (0.0008 if j % 2 else 0.0)
            z = -0.0039 + 0.0026 * j
            mid = j in (1, 2)
            foot = 0.0004 if mid else 0.0
            k.tube("cloth_navy" if mid and i % 2 == 0 else "cloth_cream", [(x, y - 0.0034, z), (x + rnd.uniform(-0.0004, 0.0004), foot, z * 1.10 + rnd.uniform(-0.0003, 0.0003))],
                   0.0014, 6, 1, tint=rnd.uniform(0.95, 1.07), smooth=False)
    k.tube("orange", [(-0.0985, y - 0.0012, 0), (-0.0800, y + 0.0006, 0), (-0.0560, y - 0.0020, 0), (-0.0200, y - 0.0040, 0), (0.0200, y - 0.0034, 0), (0.0520, y - 0.0052, 0)],
           0.0052, 14, 7, rfn=lambda t: 0.62 + 0.75 * K.C.smooth(t * 1.7) if hasattr(K.C, "smooth") else 0.62 + 0.72 * min(1.0, t * 1.7) - 0.08 * max(0.0, t - 0.75) * 4)
    k.blob("orange", (0.0130, 0.0136, 0.0136), (0.0520, y - 0.0052, 0), seg=16, rings=8)
    k.rbox("rubber", (0.0360, 0.0030, 0.0076), (-0.0300, y + 0.0016, 0), r=0.0034, bevel=0.0012)
    for i in range(5):
        k.box("cream", (0.0014, 0.0010, 0.0058), (-0.0425 + i * 0.0062, y + 0.0033, 0), 0.0003, 1, name="Bolt")


def _water_label(d, w, h, im):
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=int(h * 0.12), fill=CREAM)
    cx, cy, r = w * 0.26, h * 0.60, h * 0.21
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill="#5f93b0")
    d.polygon([(cx - r * 0.93, cy - r * 0.36), (cx, cy - r * 2.25), (cx + r * 0.93, cy - r * 0.36)], fill="#5f93b0")
    d.arc((cx - r * 0.62, cy - r * 0.62, cx + r * 0.62, cy + r * 0.62), 100, 175, fill=CREAM, width=max(2, int(h * 0.035)))
    K.text_fit(d, (w * 0.47, h * 0.18, w * 0.93, h * 0.86), "SU", "BarlowCondensed-Bold", INK)


def spray_bottle(k):
    k.lathe("tint_glass", [(0, 0), (0.0235, 0, 0.0035), (0.0250, 0.0100, 0.010), (0.0250, 0.0560, 0.012), (0.0115, 0.0760, 0.008), (0.0105, 0.0820), (0, 0.0820)], segs=36, name="Bottle", k=6)
    k.lathe("tint_glass", [(0.0242, 0.0060), (0.0254, 0.0100, 0.006), (0.0254, 0.0500, 0.0006), (0.0242, 0.0506), (0.0242, 0.0060)], segs=36, name="Water", k=4, tint=0.70)
    k.wrap(k.sheet.draw(230, 130, _water_label), (0.0330, 0.0187), 0.0257, (0, 0.0290, 0), (0, 1, 0), (0.25, 0, 1), "cream", lift=0.0005, segs=12)
    k.lathe("navy", [(0, 0), (0.0130, 0, 0.0012), (0.0138, 0.0110, 0.0016), (0.0095, 0.0150, 0.002), (0, 0.0150)], (0, 0.0790, 0), segs=28, name="Cap", bumps=(18, 0.022))
    k.rbox("navy", (0.0380, 0.0150, 0.0170), (-0.0060, 0.0985, 0), r=0.0060, axis="z", bevel=0.0024, segs=3)
    k.rbox("navy", (0.0140, 0.0180, 0.0140), (0.0020, 0.0890, 0), r=0.0040, bevel=0.0018)
    k.lathe("orange", [(0, 0), (0.0030, 0, 0.0005), (0.0062, 0.0014, 0.001), (0.0062, 0.0080, 0.001), (0, 0.0080)], (-0.0330, 0.0990, 0), AXX, 20, name="Nozzle", bumps=(8, 0.03))
    k.torus("cream", 0.0118, 0.0012, (0, 0.0940, 0), (0, 1, 0), 24, 6)


def spray_trigger(k):
    """Hinged at its top (-0.0165, 0.0925, 0) under the head."""
    k.prism("orange", [(-0.0205, 0.0925), (-0.0245, 0.0820), (-0.0255, 0.0690), (-0.0285, 0.0640), (-0.0240, 0.0625), (-0.0205, 0.0690), (-0.0190, 0.0810), (-0.0125, 0.0925)],
            -0.0042, 0.0042, "z", (0, 0, 0), 0.0012, 2, name="Trigger")


def fine_stand(k):
    top = 0.0400
    k.rbox("wood", (0.1720, 0.0360, 0.0500), (0, 0.0220, 0), r=0.0140, bevel=0.0045, segs=3)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.cyl("rubber", 0.0060, 0.0064, 0.0044, (sx * 0.0680, 0.0022, sz * 0.0140), segs=16, bevel=0.0008)
    for i, x in enumerate(HOLES):
        r = 0.0125 if i == 2 else (0.0118 if i == 3 else 0.0102)
        k.lathe("brass", [(r, 0), (r + 0.0030, 0, 0.0006), (r + 0.0030, 0.0016, 0.0006), (r, 0.0016), (r, 0)], (x, top - 0.0002, 0), segs=28, name="Collar", k=2)
        k.lathe("gasket", [(0, 0), (r + 0.0005, 0), (r + 0.0005, 0.0006), (0, 0.0006)], (x, top - 0.0003, 0), segs=24, name="Hidden", k=1)
    k.rbox("navy", (0.0700, 0.0150, 0.0024), (0, 0.0215, 0.0252), r=0.0045, axis="z", bevel=0.0008)
    k.decal(k.sheet.draw(300, 58, K.stencil("İNCE İŞ", CREAM)), (0.0560, 0.0108), (0, 0.0215, 0.0264), (0, 0, 1), (0, 1, 0), "navy")
    for sx in (-1, 1):
        k.screw((sx * 0.0305, 0.0215, 0.0264), (0, 0, 1), 0.0022)


PIECES = {
    "TurnBase": turn_base, "TurnPlate": turn_plate, "SandBrush": sand_brush, "SandHair": sand_hair, "BroadBrush": broad_brush, "BroadHair": broad_hair, "AirPen": airpen, "TongsL": tongs_l, "TongsR": tongs_r,
    "Toothbrush": toothbrush, "SprayBottle": spray_bottle, "SprayTrigger": spray_trigger, "FineStand": fine_stand,
}


def main(argv):
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--draft")
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--only", default="")
    ap.add_argument("--size", type=int, default=2048)
    ap.add_argument("--views", default="-25,40;150,30")
    a = ap.parse_args(argv)
    K.C.clear_scene()
    mods = {n: f for n, f in PIECES.items() if not a.only or n in a.only.split(",")}
    if a.draft:
        views = tuple(tuple(float(v) for v in p.split(",")) for p in a.views.split(";"))
        K.draft("fine", mods, a.draft, views=views, cols=6, tile=400, samples=20)
        return
    objs = K.bake_kit("fine_tools", mods, a.size, a.out, emission=1.0, ao_distance=0.02, grain=190.0, edge=0.2, edge_r=0.0010, floor_shade=0.0,
                      density={"FineStand": 0.7, "SprayBottle": 0.85, "TurnBase": 0.75})
    for o in objs:
        print("FINE", o.name, K.W.tri_count(o))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
