"""The workshop's hand tools and small bench machines (docs/oyun-plani.md, 4).

    bash tools/blender/blender.sh tools/blender/build_tools.py -- [--draft sheet.png] [--out dir]
    bash tools/blender/blender.sh tools/blender/build_tools.py -- --gear --size 1024

assets/models/tools/bench_tools.glb, one atlas, one mesh per tool, each with one
job: Mallet, Wedge, Probe, Drill + DrillBit, HeatGun, Brush, Fork, Loupe, Scale,
Polisher + PolishWheel, Vacuum.

--gear bakes assets/models/tools/belt_gear.glb: loop, sheaths and clip that
hold the tools on the player's belt.

Frames (Godot axes): hand tools lie on the table (y = 0) with the handle toward
+X and the working end toward -X. The mallet shares the hammer's frame (strike
face at z = 0.099 around x = -0.17), the wedge the chisel's (tip x = -0.125,
butt x = 0.08); the other working tips sit at x = -0.125 (TIPS). Pistol grips
point to +Z. TOOLS is also read by build_hangar_props.py to paint the shadows
of the tools on the tool rail.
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


def grip_along_x(k, x0, x1, y, r, kind="rubber", band="orange", bands=2, z=0.0):
    """Soft tool handle along X: waist, palm swell, end cap."""
    n = x1 - x0
    k.lathe(kind, [(0, 0), (r * 0.8, 0, 0.004), (r * 0.94, n * 0.12, 0.01), (r * 0.86, n * 0.4, 0.05), (r * 1.08, n * 0.78, 0.04),
                   (r * 0.9, n, 0.008), (0, n)], (x0, y, z), AXX, 22, name="Grip", k=5)
    for i in range(bands):
        x = x0 + n * (0.12 + 0.1 * i)
        k.torus(band, r * 0.93, r * 0.12, (x, y, z), AXX, 22, 6)


def mallet(k):
    y = 0.044
    # barrel head along Z: two soft faces, one firm (navy), one very soft (cream)
    k.lathe("wood", [(0.034, -0.046), (0.0415, -0.03, 0.02), (0.0425, 0.0, 0.06), (0.0415, 0.03, 0.02), (0.034, 0.046)],
            (-0.17, y, 0.034), (0, 0, 1), 28, name="Head")
    k.lathe("cloth_cream", [(0, 0), (0.036, 0, 0.006), (0.0385, 0.006, 0.004), (0.0385, 0.019, 0.004), (0, 0.019)], (-0.17, y, 0.099), (0, 0, -1), 28, name="Face")
    k.lathe("navy", [(0, 0), (0.036, 0, 0.006), (0.0385, 0.006, 0.004), (0.0385, 0.019, 0.004), (0, 0.019)], (-0.17, y, -0.031), (0, 0, 1), 28, name="Face")
    for z in (0.005, 0.063):
        k.torus("brass", 0.0405, 0.0028, (-0.17, y, z), (0, 0, 1), 28, 6)
    k.lathe("wood", [(0.0125, 0), (0.0135, 0.06, 0.1), (0.0125, 0.12, 0.1), (0.0165, 0.225, 0.05), (0.0135, 0.288, 0.01), (0, 0.29)],
            (-0.15, y, 0.034), AXX, 18, name="Handle")
    k.torus("cloth_orange", 0.0148, 0.003, (0.03, y, 0.034), AXX, 20, 6)
    for x in (0.036, 0.042, 0.048, 0.054):
        k.torus("cloth_orange", 0.0152, 0.003, (x, y, 0.034), AXX, 20, 6)
    k.tube("cloth_orange", [(0.139, y, 0.034), (0.15, y - 0.01, 0.045), (0.157, y - 0.018, 0.034), (0.15, y - 0.01, 0.023), (0.139, y, 0.034)], 0.0018, 6, 5)


def wedge(k):
    y = 0.018
    # broad splitting blade: thick shoulders, long flat grind
    k.prism("alu", [(-0.125, -0.0006), (-0.125, 0.0006), (-0.075, 0.0085), (-0.052, 0.0095), (-0.052, -0.0095), (-0.075, -0.0085)],
            -0.031, 0.031, "z", (0, y, 0), 0.0012, 2, name="Blade")
    k.prism("steel_soft", [(-0.055, -0.012), (-0.055, 0.012), (-0.03, 0.0145), (-0.03, -0.0145)], -0.024, 0.024, "z", (0, y, 0), 0.004, 2, name="Shoulder")
    k.lathe("orange", [(0.0, 0), (0.03, 0, 0.004), (0.034, 0.005, 0.004), (0.03, 0.011, 0.004), (0.0, 0.011)], (-0.032, y, 0), AXX, 26, name="Guard")
    k.lathe("navy", [(0.014, 0), (0.0165, 0.02, 0.02), (0.015, 0.045, 0.03), (0.0172, 0.075, 0.01), (0.0165, 0.083, 0.004), (0, 0.083)],
            (-0.021, y, 0), AXX, 20, name="Grip")
    for x in (0.0, 0.013, 0.026):
        k.torus("cream", 0.0156, 0.0014, (x, y, 0), AXX, 20, 6)
    k.lathe("steel_soft", [(0, 0), (0.0145, 0, 0.003), (0.0165, 0.004, 0.003), (0.015, 0.018, 0.005), (0, 0.018)], (0.062, y, 0), AXX, 20, name="Butt")


def probe(k):
    """Stone listener: a brass bell on a soft pod with a little echo screen."""
    y = 0.026
    k.lathe("brass", [(0.0, 0.004), (0.017, 0.004, 0.003), (0.0225, 0, 0.0015), (0.024, 0.002, 0.0015), (0.019, 0.012, 0.01), (0.0085, 0.024, 0.01), (0.007, 0.034)],
            (-0.125, y, 0), AXX, 28, name="Bell")
    k.cyl("rubber", 0.0095, 0.0095, 0.012, (-0.086, y, 0), AXX, 18, 0.002)
    k.blob("cream", (0.105, 0.048, 0.062), (-0.032, y, 0), 0.62, 0.62, 28, 16)
    k.blob("orange", (0.05, 0.043, 0.05), (0.032, y, 0), 0.7, 0.8, 24, 12)
    k.lathe("navy", [(0, 0), (0.021, 0, 0.003), (0.023, 0.004, 0.003), (0.0215, 0.007, 0.002), (0, 0.007)], (-0.034, y + 0.0208, 0), (0, 1, 0), 28, name="Bezel")
    k.decal(k.sheet.draw(150, 150, echo_dial), (0.038, 0.038), (-0.034, y + 0.0279, 0), (0, 1, 0), (-1, 0, 0), "screen", r=0.0189)
    grip_along_x(k, 0.045, 0.165, y - 0.004, 0.0165, "navy", "cream", 1)
    for i in (0, 1):
        k.cyl("glow_yellow" if i == 0 else "glow_cyan", 0.003, 0.0026, 0.003, (0.004, y + 0.0225, -0.012 + i * 0.024), (0.1, 1, 0), 12, 0.0006, 1)
    # spring cable to the ear piece, curled beside the handle
    pts = [(0.158 + 0.012 * math.sin(t * 0.9), 0.008 + 0.004 * math.sin(t * 2), 0.0 + 0.0085 * t) for t in range(1, 6)]
    k.tube("rubber", [(0.166, y - 0.004, 0)] + pts + [(0.14, 0.007, 0.056), (0.118, 0.007, 0.055)], 0.0028, 6, 5)
    k.lathe("cream", [(0, 0), (0.008, 0.0, 0.003), (0.0085, 0.012, 0.003), (0, 0.013)], (0.108, 0.009, 0.055), AXX, 14)


def echo_dial(d, w, h, im):
    d.ellipse((0, 0, w, h), fill="#2e3540")
    for i, r in enumerate((0.86, 0.62, 0.36)):
        a = [40, 200, 300][i]
        d.arc((w / 2 * (1 - r), h / 2 * (1 - r), w / 2 * (1 + r), h / 2 * (1 + r)), a, a + [250, 130, 280][i], fill=K.CYAN, width=int(w * 0.035))
    d.ellipse((w * 0.6, h * 0.3, w * 0.7, h * 0.4), fill=K.YELLOW)
    d.ellipse((w * 0.46, h * 0.46, w * 0.54, h * 0.54), fill=K.CYAN)


def _pistol(k, y, body, grip_kind, trigger="orange_dark"):
    """Pistol grip toward +Z with a soft pad and a trigger."""
    with k.at((0.045, y, 0.03), yaw=14):
        k.rbox(grip_kind, (0.04, 0.034, 0.1), (0, 0, 0.045), r=0.015, axis="z", bevel=0.005)
        k.rbox(body, (0.047, 0.04, 0.016), (0, 0, 0.1), r=0.017, axis="z", bevel=0.005)
        for i in range(4):
            k.box("charcoal", (0.004, 0.026, 0.008), (-0.0195, 0, 0.022 + i * 0.016), 0.0015)
    k.box(trigger, (0.012, 0.012, 0.026), (0.012, y, 0.045), 0.004, 2, rot=Matrix.Rotation(math.radians(14), 4, "Y"))


def drill(k):
    y = 0.036
    k.lathe("navy", [(0, 0), (0.024, 0, 0.004), (0.032, 0.014, 0.01), (0.0335, 0.05, 0.02), (0.0335, 0.098, 0.01), (0.028, 0.122, 0.012), (0.0, 0.128)],
            (-0.028, y, 0), AXX, 28, name="Body", k=5)
    k.torus("cream", 0.0335, 0.0035, (0.028, y, 0), AXX, 28, 8)
    k.lathe("steel_soft", [(0, -0.036), (0.0105, -0.036, 0.002), (0.015, -0.022, 0.003), (0.0175, -0.018, 0.002), (0.0175, 0.0, 0.002), (0, 0.0)],
            (-0.028, y, 0), AXX, 20, name="Chuck", bumps=None)
    k.lathe("orange", [(0.018, 0), (0.024, 0, 0.003), (0.025, 0.012, 0.004), (0.02, 0.018, 0.002)], (-0.036, y, 0), AXX, 26, name="Collar", bumps=(13, 0.02))
    _pistol(k, y, "navy", "rubber")
    # clip-on power cell under the grip, with a charge bar
    with k.at((0.0728, y, 0.142), yaw=14):
        k.rbox("cream", (0.075, 0.052, 0.03), (0, 0, 0), r=0.013, bevel=0.005, axis="z")
        k.decal(k.sheet.draw(120, 40, charge_bar), (0.045, 0.014), (0, 0.026, 0.0), (0, 1, 0), (0, 0, -1), "screen", r=0.003)
    # flat badge on top of the body
    k.rbox("cream", (0.052, 0.006, 0.02), (0.052, y + 0.0325, 0.0), r=0.005, bevel=0.0015)
    k.decal(k.sheet.draw(200, 72, K.stencil("ELMAS UÇ")), (0.046, 0.0165), (0.052, y + 0.0355, 0.0), (0, 1, 0), (0, 0, -1), "cream")
    k.grille(0.024, 0.02, (0.075, y, 0.0338), n=4)


def charge_bar(d, w, h, im):
    d.rounded_rectangle((0, 0, w, h), radius=int(h * 0.2), fill="#2e3540")
    for i in range(5):
        x = w * (0.08 + i * 0.175)
        d.rounded_rectangle((x, h * 0.22, x + w * 0.13, h * 0.78), radius=int(h * 0.08), fill=K.CYAN if i < 4 else "#46505d")


def drill_bit(k):
    """The spinning diamond core bit; same frame as Drill."""
    y = 0.036
    k.lathe("steel_soft", [(0, 0.0), (0.0045, 0.0), (0.0045, 0.012), (0.003, 0.016), (0.003, 0.064), (0, 0.064)], (-0.125, y, 0), AXX, 12, name="Bit", k=2)
    k.lathe("brass", [(0.0022, -0.0006), (0.0056, 0.0, 0.0008), (0.0058, 0.009, 0.001), (0.0044, 0.011)], (-0.125, y, 0), AXX, 16, name="Crown", k=2)
    for i in range(3):
        a = math.tau * i / 3
        k.tube("steel_mid", [(-0.105 + 0.008 * j, y + 0.0036 * math.sin(a + j * 1.1), 0.0036 * math.cos(a + j * 1.1)) for j in range(6)], 0.0008, 5, 3)


def heat_gun(k):
    y = 0.042
    k.lathe("steel_soft", [(0.015, 0.0), (0.0185, 0.0, 0.0015), (0.0185, 0.03, 0.004), (0.025, 0.05, 0.004), (0.025, 0.062)], (-0.125, y, 0), AXX, 28, name="Nozzle")
    k.lathe("glow_heat", [(0, 0.012), (0.0148, 0.012), (0.0148, 0.0135), (0, 0.0135)], (-0.125, y, 0), AXX, 24, name="Coil", k=1)
    for i in range(3):
        k.torus("steel_mid", 0.0195 + i * 0.0014, 0.0014, (-0.108 + i * 0.009, y, 0), AXX, 26, 6)
    k.lathe("orange", [(0.026, 0), (0.036, 0.006, 0.006), (0.041, 0.03, 0.02), (0.041, 0.075, 0.02), (0.036, 0.1, 0.01), (0.026, 0.108, 0.004), (0, 0.108)],
            (-0.066, y, 0), AXX, 30, name="Body", k=5)
    k.torus("cream", 0.0405, 0.004, (-0.014, y, 0), AXX, 30, 8)
    # air intake: a slotted ring at the back
    k.lathe("charcoal", [(0.012, 0), (0.028, 0.0, 0.003), (0.028, 0.008, 0.003), (0.012, 0.008)], (0.04, y, 0), AXX, 26, name="Intake")
    for i in range(10):
        a = math.tau * i / 10
        k.box("gasket", (0.004, 0.0035, 0.011), (0.0475, y + 0.02 * math.sin(a), 0.02 * math.cos(a)), 0.0,
              rot=Matrix.Rotation(-a, 4, "X"), name="Hidden")
    _pistol(k, y, "orange", "rubber", "navy")
    with k.at((0.0735, y, 0.146), yaw=14):
        k.cyl("charcoal", 0.013, 0.011, 0.018, (0, 0, 0), (0, 0, 1), 16, 0.003)
    k.tube("rubber", [(0.0765, y, 0.155), (0.083, y - 0.012, 0.172), (0.11, 0.008, 0.178), (0.14, 0.007, 0.162), (0.147, 0.007, 0.13)], 0.0045, 7, 6)
    k.cyl("cream", 0.0125, 0.0125, 0.005, (-0.036, y + 0.0405, 0.0), (0, 1, 0), 22, 0.0012)
    k.decal(k.sheet.draw(90, 90, heat_mark), (0.022, 0.022), (-0.036, y + 0.043, 0.0), (0, 1, 0), (0, 0, -1), "cream", r=0.0109)


def heat_mark(d, w, h, im):
    d.ellipse((w * 0.02, h * 0.02, w * 0.98, h * 0.98), fill=CREAM)
    lw = int(w * 0.075)
    for x in (0.32, 0.5, 0.68):
        d.line([(w * (x + 0.05 * math.sin(t * 1.25)), h * (0.75 - t * 0.1)) for t in range(6)], fill=INK, width=lw, joint="curve")


def brush(k):
    y = 0.02
    k.lathe("wood", [(0.0, 0), (0.011, 0.0, 0.003), (0.012, 0.018, 0.01), (0.0085, 0.05, 0.03), (0.0125, 0.11, 0.05), (0.009, 0.185, 0.02), (0.0, 0.192)],
            (-0.03, y, 0), AXX, 18, name="Handle")
    k.prism("copper", K.rr_pts(0.046, 0.02, 0.009), -0.0, 0.03, "x", (-0.058, y, 0), 0.0015, 2, name="Ferrule")
    for x in (-0.051, -0.036):
        k.prism("brass", K.rr_pts(0.0475, 0.0215, 0.0095), 0, 0.003, "x", (x, y, 0), 0.0008, 1)
    rnd = k.rnd
    # tufts: many thin wedges fanning out
    for i in range(34):
        z = -0.019 + 0.038 * ((i * 0.618) % 1.0)
        yy = y - 0.0065 + 0.013 * ((i * 0.381) % 1.0)
        ln = 0.056 + rnd.uniform(-0.006, 0.005) - abs(z) * 0.25
        tip = (-0.056 - ln - 0.008, yy + (yy - y) * 0.7 + rnd.uniform(-0.002, 0.002), z * 1.28 + rnd.uniform(-0.002, 0.002))
        k.tube("bristle", [(-0.056, yy, z), ((-0.056 + tip[0]) / 2, yy + (yy - y) * 0.25, z * 1.1), tip], 0.0034, 5, 2,
               tint=rnd.uniform(0.84, 1.06), rfn=lambda t: 1.0 - 0.55 * t)
    k.torus("brass", 0.0042, 0.0012, (0.165, y, 0), (0, 0, 1), 12, 6)


def fork(k):
    """Resonance fork, a gift from the visitors: two slender prongs grown out of
    a violet stone. Nothing on it is straight or bolted."""
    y = 0.02
    for s in (-1, 1):
        k.tube("brass", [(-0.0, y, 0.004 * s), (-0.018, y, 0.02 * s), (-0.045, y, 0.0215 * s), (-0.09, y, 0.016 * s), (-0.125, y, 0.0165 * s)],
               0.0052, 10, 7, rfn=lambda t: 1.15 - 0.5 * t + 0.35 * max(0.0, t - 0.9) * 10 * 0.3)
        k.blob("brass", (0.013, 0.012, 0.012), (-0.126, y, 0.0166 * s), seg=14, rings=8)
    k.blob("alien_violet", (0.03, 0.021, 0.026), (0.006, y, 0), 0.8, 0.8, 7, 6)
    k.tube("brass", [(0.014, y, 0), (0.05, y + 0.003, 0.002), (0.09, y, -0.001), (0.135, y - 0.004, 0.0)], 0.0072, 12, 7,
           rfn=lambda t: 0.72 + 0.55 * math.sin(math.pi * min(1.0, t * 1.1)) ** 2)
    pts = []
    for i in range(46):
        a = i * 0.72
        pts.append((0.036 + i * 0.0017, y + 0.0015 + 0.0098 * math.sin(a), 0.0098 * math.cos(a)))
    k.tube("cloth_navy", pts, 0.0017, 6, 2)
    k.blob("alien_violet", (0.017, 0.015, 0.015), (0.142, y - 0.004, 0), 0.9, 0.9, 7, 6)
    k.tube("cloth_orange", [(0.13, y - 0.012, 0.003), (0.136, 0.006, 0.02), (0.15, 0.004, 0.034), (0.166, 0.004, 0.036)], 0.0018, 6, 5)


def loupe(k):
    y = 0.012
    k.torus("brass", 0.034, 0.0045, (-0.09, y, 0), (0, 1, 0), 34, 8)
    k.cyl("tint_glass", 0.0325, 0.0325, 0.005, (-0.09, y, 0), (0, 1, 0), 30, 0.0015)
    k.cyl("brass", 0.0052, 0.0062, 0.02, (-0.047, y, 0), AXX, 14, 0.001)
    k.lathe("wood_dark", [(0.0065, 0), (0.0085, 0.01, 0.01), (0.0075, 0.04, 0.03), (0.0105, 0.085, 0.02), (0.0, 0.1)], (-0.04, y, 0), AXX, 16)


def scale_(k):
    """Precise balance: wide soft body, steel pan on a post, tilted dial."""
    k.rbox("cream", (0.2, 0.038, 0.17), (0, 0.026, 0), r=0.035, bevel=0.009, segs=3)
    k.rbox("navy", (0.206, 0.012, 0.176), (0, 0.013, 0), r=0.037, bevel=0.004)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.cyl("rubber", 0.011, 0.012, 0.008, (sx * 0.075, 0.004, sz * 0.06), segs=14, bevel=0.002)
    k.lathe("steel_soft", [(0.022, 0), (0.014, 0.012, 0.01), (0.012, 0.026), (0, 0.026)], (0, 0.044, -0.018), segs=20)
    k.lathe("alu", [(0, 0), (0.03, 0.0, 0.01), (0.064, 0.007, 0.006), (0.07, 0.013, 0.002), (0.066, 0.0125, 0.002), (0.0, 0.004)], (0, 0.069, -0.018), segs=36, name="Pan")
    with k.at((0, 0.036, 0.08), pitch=-38):
        k.rbox("navy", (0.104, 0.044, 0.02), (0, 0.004, 0), r=0.012, axis="z", bevel=0.004)
        k.decal(k.sheet.draw(270, 96, scale_face), (0.088, 0.031), (0, 0.004, 0.01), (0, 0, 1), (0, 1, 0), "screen", r=0.005)
    k.cyl("orange", 0.0075, 0.007, 0.007, (0.076, 0.048, 0.052), segs=18, bevel=0.002)
    k.cyl("glow_cyan", 0.0035, 0.003, 0.003, (-0.078, 0.0465, 0.052), segs=12, bevel=0.0007)


def scale_face(d, w, h, im):
    d.rectangle((0, 0, w, h), fill="#2e3540")
    K.text_fit(d, (w * 0.08, h * 0.12, w * 0.62, h * 0.78), "0.000", "BarlowCondensed-SemiBold", K.CYAN)
    K.text_fit(d, (w * 0.7, h * 0.2, w * 0.9, h * 0.62), "gr", "BarlowCondensed-Medium", K.YELLOW)
    d.line((w * 0.08, h * 0.88, w * 0.92, h * 0.88), fill="#5b6675", width=int(h * 0.04))
    d.line((w * 0.08, h * 0.88, w * 0.3, h * 0.88), fill=K.YELLOW, width=int(h * 0.05))


# where the two polishing wheels sit on the machine (centre), also in bench_layout
WHEEL_Y, WHEEL_X, WHEEL_R = 0.19, 0.15, 0.082


def polisher(k):
    """Double-ended polishing machine; the wheels are the separate PolishWheel."""
    k.rbox("navy", (0.3, 0.03, 0.2), (0, 0.015, 0), r=0.045, bevel=0.007)
    for sx in (-1, 1):
        k.bolt((sx * 0.115, 0.03, 0.07), (0, 1, 0), 0.008)
    k.lathe("navy", [(0.062, 0), (0.046, 0.05, 0.05), (0.046, 0.11)], (0, 0.028, 0), segs=28, name="Neck")
    motor = k.lathe("cream", [(0, 0), (0.052, 0, 0.012), (0.066, 0.02, 0.02), (0.066, 0.13, 0.02), (0.052, 0.15, 0.012), (0, 0.15)], (-0.075, WHEEL_Y, 0), AXX, 34, name="Motor")
    for x in (-0.035, 0.035):
        k.torus("orange", 0.0655, 0.0045, (x, WHEEL_Y, 0), AXX, 34, 8)
    for i in range(5):
        k.box("cream_dark", (0.045, 0.006, 0.012), (0, WHEEL_Y + 0.064 - 0.004 * abs(i - 2), -0.03 + i * 0.015), 0.002)
    k.cyl("steel_soft", 0.011, 0.011, 0.4, (0, WHEEL_Y, 0), AXX, 16, 0.002)
    for s in (-1, 1):
        # guard: a hood over the back half of the wheel
        pts = K.fillet([(0.098 * math.cos(math.radians(a)), 0.098 * math.sin(math.radians(a))) for a in range(28, 215, 11)])
        inner = [(p[0] * 0.95, p[1] * 0.95) for p in reversed(pts)]
        with k.at((s * WHEEL_X, WHEEL_Y, 0), yaw=90):
            k.prism("orange", pts + inner, -0.027, 0.027, "z", (0, 0, 0), 0.0018, 2, name="Hood")
            side = -s
            k.prism("orange", pts + [(0.0, -0.03)], side * 0.027 - 0.002, side * 0.027 + 0.002, "z", (0, 0, 0), 0.0012, 2, name="Hood")
        # tool rest
        k.box("steel_mid", (0.05, 0.008, 0.035), (s * WHEEL_X, WHEEL_Y - 0.03, 0.112), 0.003)
        k.box("steel_mid", (0.018, 0.012, 0.06), (s * 0.105, WHEEL_Y - 0.036, 0.088), 0.003)
        k.cyl("orange", 0.009, 0.008, 0.012, (s * 0.105, WHEEL_Y - 0.026, 0.085), segs=14, bevel=0.002)
    # switch and dial
    k.lathe("socket", [(0.0115, 0), (0.0115, 0.006, 0.003), (0.0, 0.0075)], (-0.028, WHEEL_Y - 0.085, 0.0535), (0, -0.25, 1), 18)
    k.lathe("glow_green", [(0.0095, 0), (0.0095, 0.005, 0.002), (0.0, 0.006)], (0.0, WHEEL_Y - 0.085, 0.0515), (0, -0.25, 1), 18)
    k.lathe("charcoal", [(0.013, 0), (0.012, 0.01, 0.002), (0.0, 0.0115)], (0.028, WHEEL_Y - 0.085, 0.0525), (0, -0.25, 1), 18, bumps=(8, 0.04))
    k.decal(k.sheet.draw(300, 56, K.stencil("PARLATMA", CREAM)), (0.12, 0.0224), (0, 0.0302, 0.076), (0, 1, 0), (0, 0, -1), "navy")
    k.drape(k.sheet.draw(120, 120, K.eclipse(INK)), (0.042, 0.042), (0, WHEEL_Y + 0.02, 0.063), (0, 0.32, 1), (0, 1, 0), motor, "cream")


def polish_wheel(k):
    """Felt wheel on its own axle point (centre at the origin, axis X)."""
    k.lathe("felt", [(0.02, -0.018), (0.076, -0.018, 0.006), (WHEEL_R, -0.012, 0.004), (WHEEL_R, 0.012, 0.004), (0.076, 0.018, 0.006), (0.02, 0.018)], (0, 0, 0), AXX, 40, name="Felt")
    for r in (0.036, 0.056):
        k.torus("cream_dark", r, 0.0016, (0.0185, 0, 0), AXX, 36, 6)
        k.torus("cream_dark", r, 0.0016, (-0.0185, 0, 0), AXX, 36, 6)
    k.lathe("steel_soft", [(0, -0.026), (0.02, -0.026, 0.002), (0.027, -0.0185, 0.002), (0.027, 0.0185, 0.002), (0.02, 0.026, 0.002), (0, 0.026)], (0, 0, 0), AXX, 24, name="Flange")
    k.bolt((0.026, 0, 0), AXX, 0.012, 0.009)
    k.bolt((-0.026, 0, 0), (-1, 0, 0), 0.012, 0.009)


def vacuum(k):
    """Palm-size dust vacuum: catches the powder that falls out of a shell."""
    y = 0.05
    k.lathe("cream", [(0, 0), (0.04, 0.0, 0.012), (0.0475, 0.03, 0.03), (0.045, 0.1, 0.03), (0.03, 0.125, 0.01), (0, 0.128)], (0.0, y, 0), AXX, 30, name="Tank")
    k.lathe("tint_glass", [(0.044, 0), (0.0475, 0.004, 0.003), (0.043, 0.04, 0.02), (0.03, 0.058, 0.01), (0.022, 0.06)], (-0.002, y, 0), (-1, 0, 0), 30, name="Cup")
    k.lathe("powder_violet", [(0, 0.001), (0.0415, 0.001), (0.0415, 0.004), (0, 0.004)], (0.0, y, 0), (-1, 0, 0), 26, k=1)
    k.torus("orange", 0.0475, 0.0045, (0.0, y, 0), AXX, 32, 8)
    k.prism("navy", K.rr_pts(0.05, 0.024, 0.01), -0.125, -0.055, "x", (0, y - 0.004, 0), 0.003, 2, name="Nozzle")
    k.prism("rubber", K.rr_pts(0.056, 0.03, 0.012), -0.125, -0.112, "x", (0, y - 0.004, 0), 0.003, 2, name="Lip")
    k.handle("navy", (0.03, y + 0.043, 0), (0.115, y + 0.036, 0), (0, 0.03, 0), 0.0075)


# --- what the tools hang from on the player's belt -------------------------------------
# Frame: the middle of a steel clip on the belt, +Y up, +Z away from the body,
# X along the belt. The game puts the tools in (scripts/station/belt_tools.gd).

def _web(k, kind, path, width, t, x=0.0, name="Web"):
    """A piece of webbing that follows the side view `path` [(z, y)]."""
    pts = [Vector((-z, y)) for z, y in path]
    out, back = [], []
    for i, p in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        d = (b - a).normalized()
        q = Vector((-d.y, d.x)) * t / 2
        out.append(p + q)
        back.append(p - q)
    outline = [tuple(p) for p in out + list(reversed(back))]
    return k.prism(kind, outline, x - width / 2, x + width / 2, "x", bevel=min(0.0009, t * 0.3), segs=2, name=name)


def _stitches(k, x0, x1, y, z, n):
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        k.box("cream_dark", (abs(x1 - x0) / n * 0.62, 0.0011, 0.0009), (x, y, z), 0.0003, 1, name="Stitch")


def _keeper(k, w=0.034):
    """The steel tongue that is pushed over the clip."""
    k.rbox("steel_soft", (w, 0.030, 0.0042), (0, 0.004, 0.0150), 0.006, "z", 0.0012)
    k.rbox("charcoal", (w * 0.52, 0.0055, 0.0020), (0, 0.0075, 0.0171), 0.0024, "z", 0.0006)
    k.screw((0, -0.0035, 0.0171), (0, 0, 1), 0.0034)


def belt_loop(k):
    """A loop of webbing for a hammer's neck: the head rests on it."""
    r, z = 0.0300, 0.0460
    _keeper(k)
    _web(k, "cloth_navy", [(0.0128, -0.004), (0.0126, -0.030), (0.0124, -0.060), (0.0126, -0.084), (0.0140, -0.106)], 0.030, 0.0030)
    ring = [(math.sin(a) * r, z - math.cos(a) * r) for a in (math.tau * i / 30 for i in range(30))]
    k.strap("cloth_orange", ring, -0.1060, -0.0830, 0.0036)
    k.strap("cloth_navy", [(x * 1.14, z + (zz - z) * 1.14) for x, zz in ring], -0.0975, -0.0915, 0.0012)
    _stitches(k, -0.012, 0.012, -0.0345, 0.0143, 5)
    _stitches(k, -0.012, 0.012, -0.0755, 0.0142, 5)
    for x in (-0.0085, 0.0085):
        k.lathe("steel_soft", [(0, 0), (0.0042, 0, 0.0006), (0.0036, 0.0014, 0.0006), (0, 0.0016)], (x, -0.0550, 0.0139), (0, 0, 1), 14)


def _sheath(k, w, tall, colour):
    """A stiff pocket for a blade, its rim held open by a steel frame."""
    top, z, deep = -0.0860, 0.0370, 0.0310
    _keeper(k)
    _web(k, "cloth_navy", [(0.0128, -0.004), (0.0124, -0.040), (0.0126, -0.070), (0.0170, -0.096), (0.0200, -0.118)], 0.026, 0.0030)
    k.tub("rubber", (w, tall, deep), 0.0036, deep * 0.42, (0, top - tall, z), 0.0045, bevel=0.0012)
    k.tub(colour, (w + 0.0044, 0.0120, deep + 0.0044), 0.0030, deep * 0.45, (0, top - 0.0100, z), 0.0, 0, bevel=0.0012, name="Rim")
    k.rbox("steel_soft", (w * 0.62, 0.0125, deep * 0.74), (0, top - tall + 0.0030, z), deep * 0.30, "y", 0.0030, name="Tip")
    front = z + deep / 2 - 0.0008
    for sx in (-1, 1):
        k.screw((sx * (w / 2 - 0.0095), top - 0.0205, front), (0, 0, 1), 0.0030)
    k.rbox(colour, (w * 0.40, tall * 0.40, 0.0022), (0, top - tall * 0.56, front - 0.0010), 0.0045, "z", 0.0007, name="Patch")


def belt_sheath(k):
    _sheath(k, 0.048, 0.0900, "orange")


def belt_sheath_wide(k):
    _sheath(k, 0.080, 0.0820, "orange")


def belt_clip(k):
    """A sprung steel clip that closes round a thin handle."""
    _keeper(k, 0.030)
    r, z = 0.0128, 0.0330
    for y in (-0.0030, 0.0120):
        gap = math.radians(52)
        pts = [(math.sin(a) * r, y, z + math.cos(a) * r) for a in (gap + (math.tau - 2 * gap) * i / 18 for i in range(19))]
        lips = [(pts[0][0] * 1.28, y, pts[0][2] + 0.0052)] + pts + [(pts[-1][0] * 1.28, y, pts[-1][2] + 0.0052)]
        k.tube("steel_soft", lips, 0.0021, 8, 2)
    k.rbox("steel_soft", (0.0110, 0.0230, 0.0030), (0, 0.0045, 0.0182), 0.003, "z", 0.0008)


GEAR = {"BeltLoop": belt_loop, "BeltSheath": belt_sheath, "BeltSheathWide": belt_sheath_wide, "BeltClip": belt_clip}


TOOLS = {
    "Mallet": mallet, "Wedge": wedge, "Probe": probe, "Drill": drill, "DrillBit": drill_bit, "HeatGun": heat_gun, "Brush": brush, "Fork": fork,
    "Loupe": loupe, "Scale": scale_, "Polisher": polisher, "PolishWheel": polish_wheel, "Vacuum": vacuum,
}


def main(argv):
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--draft")
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--only", default="")
    ap.add_argument("--size", type=int, default=2048)
    ap.add_argument("--gear", action="store_true", help="what the tools hang from on the belt, instead of the tools")
    a = ap.parse_args(argv)
    K.C.clear_scene()
    mods = {n: f for n, f in (GEAR if a.gear else TOOLS).items() if not a.only or n in a.only.split(",")}
    if a.draft:
        K.draft("tools", mods, a.draft, views=((-25.0, 40.0), (150.0, 30.0)), cols=6, tile=400, samples=20)
        return
    objs = K.bake_kit("belt_gear" if a.gear else "bench_tools", mods, a.size, a.out, emission=1.0, ao_distance=0.03, grain=160.0, edge=0.2, edge_r=0.0016, floor_shade=0.0,
                      density=None if a.gear else {"Polisher": 0.7, "Scale": 0.8})
    for o in objs:
        print("TOOL", o.name, K.W.tri_count(o))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
