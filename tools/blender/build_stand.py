"""Where the drone lives inside the ship: the round lift in the floor that takes
it down to the hatch, the computer on its arm, the tools it is mended with and
the box a second drone comes in.

    bash tools/blender/blender.sh tools/blender/build_stand.py -- [--draft folder]
        [--module StandLift] [--views "30,24;210,18"] [--out assets/models/drone]
        [--together --draft folder]

Every piece has the middle of the floor tile (1.44 x 1.44 m, top at y = 0) as
its origin, so scripts/station/drone_stand.gd only puts them all in one place.
The drone rests nose to -z; its cage stands on the cradle's rails (REST).
Hand tools have their origin where the hand holds them, tip to -y.
"""

import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_drone as D  # noqa: E402,F401  (its colours)
import build_hangar_props as P  # noqa: E402
import kit as K  # noqa: E402
from build_hangar_props import X, Y, Z  # noqa: E402
from kit import CREAM, INK, ORANGE  # noqa: E402

TAU = math.tau
R = 0.60                                         # of the opening
DEEP = 1.95                                      # of the shaft
REST = 0.690                                     # top of the cradle's rails: the cage stands here
POST = Vector((0.605, 0, -0.605))                # foot of the computer's arm, on the tile's right corner by the nose
FACE = 45.0                                      # whoever works on the drone stands to its right and behind it: the arm looks there
SCREEN = Vector((0.0, 1.250, 0.070))             # middle of the screen, from the post
SCREEN_TILT = -12.0
HOVER = REST + 0.380                             # height of the drone's middle when its cage stands on the rails

K.W.KINDS.update({
    "tile": {"c": "3d4957", "r": 0.86},
    "floor_tile": {"c": K.C.PALETTE["FLOOR"], "r": 0.86},
    "foam": {"c": "3a4250", "r": 0.96},
})


def annulus(k, region, r0, r1, y, a0, a1, under="cream", segs=14):
    """A printed piece of a flat ring: the drawing's width runs along the arc."""
    bm = bmesh.new()
    rows = []
    for i in range(segs + 1):
        a = a0 + (a1 - a0) * i / segs
        rows.append([bm.verts.new((r * math.sin(a), 0.0, r * math.cos(a))) for r in (r0, r1)])
    for p, q in zip(rows, rows[1:]):
        bm.faces.new((p[0], p[1], q[1], q[0]))
    for f in bm.faces:
        f.normal_update()
        if f.normal.y < 0:
            f.normal_flip()
    x0, y0, x1, y1 = region
    s = float(k.sheet.size)
    mid = (a0 + a1) / 2.0

    def uv(co):
        a = math.atan2(co.x, co.z)
        while a < mid - math.pi:
            a += TAU
        while a > mid + math.pi:
            a -= TAU
        u = (a - a0) / (a1 - a0)
        v = (math.hypot(co.x, co.z) - r0) / (r1 - r0)
        return ((x0 + (x1 - x0) * u) / s, 1.0 - (y0 + (y1 - y0) * v) / s)
    return k.add(bm, under, "Print", 0.0, print_uv=uv, local=Matrix.Translation(Vector((0, y, 0))))


def stripes(n):
    def fn(d, w, h, im):
        d.rectangle((0, 0, w, h), fill=CREAM)
        s = w / n
        for i in range(-1, n + 1):
            d.polygon([(i * s, h), (i * s + s * 0.5, h), (i * s + s * 0.5 + h * 0.6, 0), (i * s + h * 0.6, 0)], fill=ORANGE)
    return fn


# --- in the floor -----------------------------------------------------------------------------

def stand_ring(k):
    """The floor tile with the round opening, its collar, and the shaft below."""
    # the tile: a square plate with a hole, four quarters so no face is long and thin
    seg = 14
    half = 0.72 - 0.0025
    for q in range(4):
        pts = []
        for i in range(seg + 1):
            a = q * TAU / 4 + (i / seg) * TAU / 4
            pts.append(((R + 0.075) * math.cos(a), (R + 0.075) * math.sin(a)))
        a0, a1 = q * TAU / 4, (q + 1) * TAU / 4
        corner = (half * (math.cos(a0) + math.cos(a1)), half * (math.sin(a0) + math.sin(a1)))
        e1 = (half * math.cos(a1), half * math.sin(a1))
        e0 = (half * math.cos(a0), half * math.sin(a0))
        g = 0.0012
        mid = Vector((math.cos((a0 + a1) / 2), math.sin((a0 + a1) / 2))) * g
        outline = [(x + mid.x, y + mid.y) for x, y in pts + [e1, corner, e0]]
        k.prism("floor_tile", outline, -0.030, 0.0, "y", bevel=0.003, segs=1, name="Tile", angle=40)
    # collar: cream ring with a rubber lip, bolts, and the stripes where nobody should stand
    k.lathe("cream", [(R + 0.002, -0.05), (R + 0.002, 0.030, 0.008), (R + 0.012, 0.040, 0.006), (R + 0.105, 0.040, 0.014), (R + 0.118, 0.0, 0.004), (R + 0.118, -0.05), (R + 0.002, -0.05)], (0, 0, 0), Y, 96, k=4, name="Collar")
    art = k.sheet.draw(1500, 92, stripes(9))
    for q in range(4):
        annulus(k, art, R + 0.022, R + 0.090, 0.0408, q * TAU / 4 + 0.13, (q + 1) * TAU / 4 - 0.13)
    k.torus("orange", R + 0.0045, 0.0085, (0, 0.036, 0), Y, 96, 8)
    for q in range(4):
        a = q * TAU / 4
        c, s = math.sin(a), math.cos(a)
        with k.at((c * (R + 0.056), 0.040, s * (R + 0.056)), yaw=math.degrees(a)):
            k.rbox("slate", (0.150, 0.012, 0.074), (0, 0.004, 0), r=0.014, bevel=0.004)
            for t in (-1, 1):
                k.bolt((t * 0.055, 0.0095, 0), Y, 0.0085, 0.005)
            k.lathe("glow_yellow", [(0.013, 0.0), (0.012, 0.006, 0.003), (0, 0.0085)], (0, 0.0100, 0), Y, 18, k=2)
    for sx, sz in ((-1, -1), (-1, 1), (1, 1)):                            # lifting eyes sunk in the corners
        if True:
            k.lathe("steel_mid", [(0, 0.0), (0.030, 0.0, 0.002), (0.030, 0.0035, 0.002), (0, 0.0035)], (sx * 0.645, 0, sz * 0.645), Y, 24, k=2)
            k.box("gasket", (0.030, 0.0012, 0.006), (sx * 0.645, 0.0041, sz * 0.645), 0.0, 1)
    # the shaft: ribs, three rings of light, the rails the lift runs on
    k.lathe("slate", [(R + 0.002, -0.02), (R + 0.045, -0.02), (R + 0.045, -DEEP), (0.0, -DEEP), (0.0, -DEEP + 0.03), (R + 0.002, -DEEP + 0.03), (R + 0.002, -0.02)], (0, 0, 0), Y, 64, name="Shaft")
    for i in range(6):
        y = -0.16 - i * 0.30
        k.lathe("charcoal", [(R + 0.004, y - 0.022), (R + 0.004, y + 0.022), (R - 0.010, y + 0.014, 0.004), (R - 0.010, y - 0.014, 0.004), (R + 0.004, y - 0.022)], (0, 0, 0), Y, 64, k=2, name="Rib")
    for y in (-0.31, -0.91, -1.51):
        k.lathe("glow_warm", [(R + 0.004, y - 0.013), (R + 0.004, y + 0.013), (R - 0.004, y + 0.009, 0.003), (R - 0.004, y - 0.009, 0.003), (R + 0.004, y - 0.013)], (0, 0, 0), Y, 64, k=2, name="Ring")
    for a in (0.6, 2.2, 3.74, 5.34):
        c, s = math.cos(a), math.sin(a)
        with k.at((c * (R - 0.010), 0, s * (R - 0.010)), yaw=-math.degrees(a)):
            k.rbox("steel_mid", (0.030, DEEP - 0.12, 0.046), (0, -(DEEP + 0.06) / 2, 0), r=0.006, bevel=0.003, name="Rail")


def stand_lift(k):
    """What goes down: the round plate, a column with bellows, the turntable and
    the cradle. The plate closes the opening when the lift is up."""
    r = R - 0.018
    k.lathe("slate", [(0, -0.030), (r, -0.030, 0.004), (r, 0.022, 0.006), (0, 0.022)], (0, 0, 0), Y, 80, k=3, name="Plate")
    for i in range(3):                                                    # rubber rings one can stand on
        q = r - 0.055 - i * 0.075
        k.lathe("rubber", [(q - 0.024, 0.0215), (q - 0.024, 0.028, 0.002), (q + 0.024, 0.028, 0.002), (q + 0.024, 0.0215), (q - 0.024, 0.0215)], (0, 0, 0), Y, 72, k=2, name="Mat")
    # column
    k.lathe("navy", [(0, 0.022), (0.205, 0.022, 0.010), (0.190, 0.060, 0.020), (0.120, 0.085, 0.020), (0.118, 0.160, 0.010), (0, 0.160)], (0, 0, 0), Y, 48, k=4, name="Foot")
    k.torus("orange", 0.192, 0.008, (0, 0.036, 0), Y, 52, 8)
    prof = [(0.0, 0.158), (0.086, 0.158)]
    for i in range(9):                                                    # bellows
        y = 0.164 + i * 0.036
        prof += [(0.104, y + 0.010, 0.006), (0.084, y + 0.028, 0.006)]
    k.lathe("rubber", prof + [(0.086, 0.490), (0.0, 0.490)], (0, 0, 0), Y, 44, k=3, name="Bellows")
    k.lathe("cream", [(0, 0.482), (0.122, 0.482, 0.010), (0.138, 0.520, 0.020), (0.150, 0.556, 0.010), (0, 0.556)], (0, 0, 0), Y, 48, k=4, name="Head")
    for i in range(6):
        a = TAU * i / 6 + 0.4
        k.bolt((math.cos(a) * 0.133, 0.512, math.sin(a) * 0.133), (math.cos(a), 0.3, math.sin(a)), 0.0080, 0.005)
    k.lathe("steel_mid", [(0, 0.556), (0.142, 0.556, 0.003), (0.142, 0.574, 0.003), (0, 0.574)], (0, 0, 0), Y, 52, k=2, name="Turntable")


def stand_cradle(k):
    """Turns on top of the lift and holds the drone by its cage."""
    top = REST
    k.rbox("cream", (0.460, 0.034, 0.400), (0, 0.592, 0.018), r=0.070, bevel=0.012, segs=3, name="Tray")
    k.rbox("orange", (0.468, 0.008, 0.408), (0, 0.583, 0.018), r=0.073, bevel=0.003)
    for s in (-1, 1):
        # rails under the cage, with a turned-up end at each corner
        for z in (-0.135, 0.170):
            k.rbox("slate", (0.050, 0.060, 0.050), (s * 0.135, 0.632, z), r=0.012, bevel=0.006)
        k.rbox("rubber", (0.058, 0.024, 0.390), (s * 0.135, top - 0.018, 0.018), r=0.010, axis="z", bevel=0.005, name="Rail")
        for z in (-0.130, 0.165):
            k.tube("orange", [(s * 0.205, 0.605, z), (s * 0.262, 0.622, z), (s * 0.296, 0.668, z), (s * 0.300, 0.742, z)], 0.0125, 12, 7, name="Prong")
            k.lathe("rubber", [(0, -0.034), (0.0185, -0.034, 0.006), (0.0185, 0.034, 0.006), (0, 0.034)], (s * 0.300, 0.752, z), Y, 18, k=3)
    # charging shoe at the back with its two springs, lamps at the front
    k.rbox("navy", (0.120, 0.052, 0.044), (0, 0.634, 0.196), r=0.014, axis="z", bevel=0.006)
    for s in (-1, 1):
        k.coil("brass", (s * 0.030, 0.668, 0.196), 0.0105, 0.0024, 4, Y, 1.5, 14)
        k.rbox("gold", (0.026, 0.008, 0.026), (s * 0.030, 0.690, 0.196), r=0.005, bevel=0.002)
    k.cable([(0.052, 0.630, 0.205), (0.150, 0.632, 0.245), (0.190, 0.600, 0.215), (0.196, 0.578, 0.160)], 0.0065, "cloth_orange")
    k.decal(k.sheet.draw(260, 58, K.stencil("ŞARJ", CREAM)), (0.090, 0.0201), (0, 0.630, 0.2184), Z, Y, "navy")
    k.decal(k.sheet.draw(230, 130, front_mark), (0.092, 0.052), (0, 0.6094, -0.128), Y, (0, 0, -1), "cream")


# --- the computer and the tools --------------------------------------------------------------------------

def _arm_frame():
    """The post's own axes: +z to whoever works here."""
    return Matrix.Translation(POST) @ Matrix.Rotation(math.radians(FACE), 4, "Y")


def _screen_frame():
    return _arm_frame() @ Matrix.Translation(SCREEN) @ Matrix.Rotation(math.radians(SCREEN_TILT), 4, "X")


SOCKET = Vector((-0.179, -0.060, -0.020))        # of the link cable, on the screen's left cheek


def front_mark(d, w, h, im):
    d.polygon([(w * 0.06, h * 0.94), (w * 0.5, h * 0.52), (w * 0.94, h * 0.94), (w * 0.94, h * 0.70), (w * 0.5, h * 0.28), (w * 0.06, h * 0.70)], fill=ORANGE)
    d.polygon([(w * 0.06, h * 0.52), (w * 0.5, h * 0.10), (w * 0.94, h * 0.52), (w * 0.94, h * 0.44), (w * 0.5, h * 0.02), (w * 0.06, h * 0.44)], fill=INK)


def stand_arm(k):
    """A post on the corner of the tile: screen on a swivel, a tray for the
    tools, a hook for the link cable, the pocket for the book."""
    with k.at((0, 0, 0), m=_arm_frame()):
        k.rbox("slate", (0.150, 0.030, 0.150), (0, 0.015, 0), r=0.030, bevel=0.008)
        for sx in (-1, 1):
            for sz in (-1, 1):
                k.bolt((sx * 0.055, 0.030, sz * 0.055), Y, 0.0090, 0.006)
        k.lathe("cream", [(0, 0.030), (0.052, 0.030, 0.006), (0.039, 0.085, 0.020), (0.033, 0.130, 0.010), (0.033, 1.020, 0.004), (0, 1.020)], (0, 0, 0), Y, 32, k=4, name="Post")
        for y in (0.700, 0.985):
            k.lathe("orange", [(0.033, y), (0.0405, y, 0.004), (0.0405, y + 0.036, 0.004), (0.033, y + 0.036), (0.033, y)], (0, 0, 0), Y, 32, k=2, name="Clamp")
        # tray for the tools on a bracket
        k.prism("slate", K.fillet([(-0.150, 0.790, 0.004), (-0.026, 0.706, 0.004), (-0.026, 0.732, 0.004), (-0.120, 0.806, 0.004), (-0.150, 0.806, 0.004)]), -0.013, 0.013, "x", (0, 0, 0), 0.004, 2, name="Bracket")
        with k.at((0, 0.806, 0.122)):
            k.tub("navy_soft", (0.310, 0.034, 0.170), 0.009, 0.026, (0, 0, 0), 0.006)
            k.rbox("cloth_orange", (0.284, 0.004, 0.146), (0, 0.0105, 0), r=0.018, bevel=0.001, tint=0.92)
        # hook for the cable, pocket for the book
        k.tube("steel_mid", [(-0.030, 0.640, 0.010), (-0.078, 0.640, 0.010), (-0.092, 0.656, 0.010)], 0.0060, 9, 4, name="Hook")
        with k.at((0, 0.43, 0.043)):
            k.rbox("navy", (0.180, 0.130, 0.006), (0, 0.0, -0.004), r=0.012, axis="z", bevel=0.002)
            k.rbox("navy", (0.180, 0.078, 0.006), (0, -0.026, 0.026), r=0.012, axis="z", bevel=0.002)
            for s in (-1, 1):
                k.rbox("navy", (0.006, 0.078, 0.034), (s * 0.087, -0.026, 0.011), r=0.002, axis="z", bevel=0.001)
            k.rbox("navy", (0.180, 0.006, 0.034), (0, -0.062, 0.011), r=0.004, bevel=0.002)
        k.tube("steel_mid", [(0, 1.010, 0), (0, 1.110, -0.004), (0, 1.200, -0.012), (0, 1.238, 0.012)], 0.0135, 12, 7, name="Neck")
        k.blob("slate", (0.050, 0.050, 0.050), (0, 1.236, 0.006), 0.9, 0.9, 20, 12, name="Joint")
    # the screen: a cream box with a hood, knobs below
    with k.at((0, 0, 0), m=_screen_frame()):
        k.rbox("cream", (0.330, 0.262, 0.060), (0, 0, -0.022), r=0.036, axis="z", bevel=0.013, segs=3, name="Case")
        k.rbox("navy", (0.250, 0.180, 0.040), (0, 0.004, -0.056), r=0.030, axis="z", bevel=0.012, name="Back")
        k.rbox("slate", (0.294, 0.194, 0.008), (0, 0.020, 0.0085), r=0.022, axis="z", bevel=0.003, name="Bezel")
        k.prism("cream", K.fillet([(-0.052, 0.120, 0.004), (0.032, 0.126, 0.006), (0.032, 0.138, 0.005), (-0.052, 0.131, 0.008)]), -0.158, 0.158, "x", (0, 0, 0), 0.003, 2, name="Hood")
        for i, c in enumerate(("orange", "navy", "navy")):
            k.lathe(c, [(0, 0), (0.0125, 0, 0.002), (0.0115, 0.010, 0.003), (0, 0.011)], (0.062 + i * 0.034, -0.103, 0.0082), Z, 20, k=2)
        k.decal(k.sheet.draw(300, 58, K.stencil("DRON MASASI", INK)), (0.112, 0.0217), (-0.080, -0.103, 0.0082), Z, Y, "cream")
        for s in (-1, 1):
            k.screw((s * 0.146, -0.108, 0.0082), Z, 0.0045)
        k.lathe("slate", [(0, 0), (0.017, 0, 0.002), (0.017, 0.014, 0.003), (0.009, 0.014), (0.009, 0.004), (0, 0.004)], (-0.165, SOCKET.y, SOCKET.z), (-1, 0, 0), 22, k=2, name="Socket")


def stand_screen(k):
    """The glass of the computer; the game draws on it."""
    with k.at((0, 0, 0), m=_screen_frame()):
        k.rbox("screen_off", (0.272, 0.172, 0.003), (0, 0.020, 0.0128), r=0.012, axis="z", bevel=0.0)


def book_cover(d, w, h, im):
    d.rectangle((0, 0, w, h), fill="#c96f40")
    d.rectangle((0, 0, w * 0.085, h), fill="#a9532b")
    d.rounded_rectangle((w * 0.17, h * 0.09, w * 0.92, h * 0.43), radius=h * 0.03, fill="#efe6d2")
    K.text_fit(d, (w * 0.21, h * 0.115, w * 0.88, h * 0.255), "DRON", "BarlowCondensed-Bold", INK)
    K.text_fit(d, (w * 0.21, h * 0.275, w * 0.88, h * 0.395), "EL KİTABI", "BarlowCondensed-Bold", INK)
    # the drone from the front, as in the book
    cx, cy, s = w * 0.545, h * 0.68, w * 0.30
    d.rounded_rectangle((cx - s * 0.62, cy - s * 0.34, cx + s * 0.62, cy + s * 0.26), radius=s * 0.26, fill="#efe6d2")
    d.rectangle((cx - s * 0.62, cy - s * 0.02, cx + s * 0.62, cy + s * 0.06), fill="#33425c")
    for t in (-1, 1):
        d.ellipse((cx + t * s * 1.02 - s * 0.24, cy - s * 0.24, cx + t * s * 1.02 + s * 0.24, cy + s * 0.24), fill="#33425c")
        d.ellipse((cx + t * s * 1.02 - s * 0.14, cy - s * 0.14, cx + t * s * 1.02 + s * 0.14, cy + s * 0.14), fill="#efe6d2")
    d.ellipse((cx - s * 0.17, cy - s * 0.60, cx + s * 0.17, cy - s * 0.26), fill="#33425c")
    d.ellipse((cx - s * 0.08, cy - s * 0.51, cx + s * 0.08, cy - s * 0.35), fill="#ecc76a")
    d.rounded_rectangle((cx - s * 0.56, cy + s * 0.30, cx + s * 0.56, cy + s * 0.74), radius=s * 0.12, outline="#efe6d2", width=int(w * 0.016))


def drone_book(k):
    """The hand book in its pocket on the post."""
    with k.at((0, 0, 0), m=_arm_frame() @ Matrix.Translation(Vector((0.004, 0.448, 0.0535)))):
        k.rbox("orange", (0.150, 0.200, 0.020), (0, 0.030, 0), r=0.008, axis="z", bevel=0.003)
        k.rbox("cream", (0.144, 0.190, 0.014), (0.004, 0.030, 0), r=0.004, axis="z", bevel=0.001)
        k.decal(k.sheet.draw(420, 560, book_cover), (0.148, 0.197), (0, 0.030, 0.0102), Z, Y, "orange", r=0.007)


def link_hung(k):
    """The link cable coiled on its hook."""
    with k.at((0, 0, 0), m=_arm_frame() @ Matrix.Translation(Vector((-0.070, 0.558, 0.012)))):
        k.coil("cloth_orange", (0, 0, 0), 0.080, 0.0066, 4, (1, 0, 0.12), 1.0, 26)
        k.cable([(0.0, -0.078, 0.02), (-0.006, -0.130, 0.036), (-0.004, -0.176, 0.040)], 0.0066, "cloth_orange")
        k.rbox("charcoal", (0.030, 0.052, 0.022), (-0.004, -0.200, 0.040), r=0.006, bevel=0.003)
        k.rbox("gold", (0.018, 0.012, 0.010), (-0.004, -0.231, 0.040), r=0.002, bevel=0.001)


def link_taut(k):
    """The same cable from the computer into the open wiring bay of the drone,
    which stands straight on its cradle."""
    p, m = D.frame_at(D.BAY[0] + 34.0, (D.BAY[2] + D.BAY[3]) / 2.0, -0.028)
    port = Vector((0, HOVER, 0)) + Vector(p)
    out = (m.to_3x3() @ Vector((0, 0, 1))).normalized()
    a = _screen_frame() @ SOCKET
    left = (_screen_frame().to_3x3() @ Vector((-1, 0, 0))).normalized()
    b = port + out * 0.085
    low = (a + b) / 2.0 + Vector((0.055, -0.120, 0.035))
    k.cable([tuple(a), tuple(a + left * 0.030 + Vector((0, -0.006, 0))), tuple(low), tuple(b + out * 0.030 + Vector((0, 0.004, 0))), tuple(b)], 0.0066, "cloth_orange", 9)
    k.lathe("rubber", [(0, 0), (0.0105, 0, 0.002), (0.0085, 0.030, 0.003), (0, 0.030)], tuple(a + left * -0.004), tuple(left), 16, k=2)
    with k.at(tuple(port), m=m.to_3x3().to_4x4()):
        link_plug(k)


def link_plug(k):
    """The free end of the link cable (origin where it goes in, plug to -z)."""
    k.rbox("charcoal", (0.030, 0.022, 0.050), (0, 0, 0.034), r=0.006, axis="z", bevel=0.003)
    k.rbox("gold", (0.018, 0.010, 0.014), (0, 0, 0.003), r=0.002, axis="z", bevel=0.001)
    k.lathe("rubber", [(0, 0.056), (0.0105, 0.056, 0.002), (0.0085, 0.084, 0.003), (0, 0.084)], (0, 0, 0), Z, 16, k=2)


# --- hand tools (origin in the hand, tip to -y) ---------------------------------------------------------------

def drone_driver(k):
    """Short screwdriver with a fat ribbed grip."""
    k.lathe("orange", [(0, 0.052), (0.013, 0.050, 0.005), (0.0165, 0.030, 0.008), (0.0155, -0.018, 0.008), (0.011, -0.036, 0.006), (0.010, -0.046, 0.002), (0, -0.046)], (0, 0, 0), Y, 30, k=4, bumps=(6, 0.055), name="Grip")
    k.lathe("navy", [(0, 0.0535), (0.0125, 0.0530, 0.002), (0.0135, 0.044, 0.002), (0, 0.044)], (0, 0.0, 0), Y, 24, k=2)
    k.lathe("brass", [(0, -0.044), (0.0088, -0.044, 0.001), (0.0082, -0.053, 0.001), (0, -0.053)], (0, 0, 0), Y, 20, k=2)
    k.tube("steel_soft", [(0, -0.050, 0), (0, -0.138, 0)], 0.0036, 12, 1, smooth=False, name="Shaft")
    k.lathe("steel_soft", [(0, -0.134), (0.0036, -0.134), (0.0030, -0.146, 0.001), (0.0010, -0.151), (0, -0.151)], (0, 0, 0), Y, 12, k=2)


def drone_brush(k):
    """Round dusting brush."""
    k.lathe("wood", [(0, 0.088), (0.0085, 0.085, 0.006), (0.0090, 0.040, 0.010), (0.0125, 0.000, 0.012), (0.0095, -0.034, 0.008), (0.0130, -0.044, 0.003), (0, -0.044)], (0, 0, 0), Y, 26, k=4, name="Grip")
    k.lathe("copper", [(0, -0.042), (0.0140, -0.042, 0.001), (0.0160, -0.062, 0.002), (0, -0.062)], (0, 0, 0), Y, 26, k=2, name="Ferrule")
    k.torus("brass", 0.0156, 0.0012, (0, -0.056, 0), Y, 26, 6)
    k.lathe("bristle", [(0, -0.060), (0.0150, -0.060), (0.0230, -0.092, 0.010), (0.0200, -0.116, 0.006), (0.0, -0.121)], (0, 0, 0), Y, 34, k=4, bumps=(17, 0.05), name="Hair")


def drone_oil(k):
    """Oil can with a long bent spout (tip to -y, the can stands off to +z)."""
    with k.at((0, 0.020, 0.030), pitch=52):
        k.lathe("navy", [(0, -0.036), (0.034, -0.036, 0.006), (0.036, -0.010, 0.006), (0.024, 0.020, 0.014), (0.010, 0.034, 0.004), (0, 0.034)], (0, 0, 0), Y, 34, k=4, name="Can")
        k.torus("orange", 0.0352, 0.0026, (0, -0.030, 0), Y, 34, 7)
        k.torus("orange", 0.0352, 0.0020, (0, -0.012, 0), Y, 34, 7)
        k.tube("steel_soft", [(0, 0.030, 0), (0, 0.075, 0), (0, 0.112, 0.010), (0, 0.142, 0.038)], 0.0042, 10, 7, name="Spout", rfn=lambda t: 1.35 - 0.75 * t)
        k.decal(k.sheet.draw(200, 90, K.stencil("YAĞ", CREAM)), (0.026, 0.0117), (0, -0.0205, 0.0357), Z, Y, "navy")


def drone_cloth(k):
    """Folded wiping cloth, soft and a little crooked."""
    def soft(co):
        return (co.x + 0.004 * math.sin(co.z * 60), co.y + 0.0035 * math.sin(co.x * 70 + 1.0) * math.cos(co.z * 55), co.z)
    k.blob("cloth_orange", (0.094, 0.016, 0.076), (0, 0, 0), 0.5, 0.35, 34, 10, fn=soft, name="Cloth")
    k.blob("cloth_orange", (0.074, 0.014, 0.060), (0.004, 0.011, -0.003), 0.5, 0.35, 30, 8, fn=soft, tint=1.05, name="Cloth", rot=Matrix.Rotation(0.12, 4, "Y"))


# --- a drone in a box ------------------------------------------------------------------------------------------

KIT = (1.02, 0.36, 0.66)


def kit_crate(k):
    """The case a new drone comes in: a tray of foam with a place for every part."""
    w, h, d = KIT
    k.tub("cream", (w, h - 0.05, d), 0.030, 0.060, (0, 0.05, 0), 0.0, bevel=0.010, name="Case")
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.rbox("navy", (0.120, 0.052, 0.120), (sx * (w / 2 - 0.066), 0.026, sz * (d / 2 - 0.066)), r=0.026, bevel=0.010, name="Foot")
            k.rbox("navy", (0.070, h - 0.05, 0.070), (sx * (w / 2 - 0.028), 0.05 + (h - 0.05) / 2, sz * (d / 2 - 0.028)), r=0.030, bevel=0.012, name="Corner")
    k.rbox("foam", (w - 0.062, 0.150, d - 0.062), (0, 0.165, 0), r=0.034, bevel=0.006, name="Foam")
    for s in (-1, 1):
        k.handle("charcoal", (s * (w / 2 + 0.001), 0.225, -0.070), (s * (w / 2 + 0.001), 0.225, 0.070), (s * 0.040, 0, 0), 0.0115)
    k.decal(k.sheet.draw(760, 150, kit_label), (0.480, 0.0947), (0, 0.190, d / 2 + 0.0002), Z, Y, "cream")
    for s in (-1, 1):
        k.rbox("steel_mid", (0.050, 0.052, 0.012), (s * 0.300, 0.318, d / 2 + 0.004), r=0.008, axis="z", bevel=0.003, name="Clasp")


def kit_label(d, w, h, im):
    d.rectangle((0, 0, w, h), fill=INK)
    K.text_fit(d, (w * 0.03, h * 0.12, w * 0.63, h * 0.88), "DRON TAKIMI", "BarlowCondensed-Bold", CREAM, "lm")
    K.text_fit(d, (w * 0.67, h * 0.14, w * 0.98, h * 0.50), "9 PARÇA", "BarlowCondensed-Medium", ORANGE, "lm")
    K.text_fit(d, (w * 0.67, h * 0.52, w * 0.98, h * 0.88), "ELLE TAKILIR", "BarlowCondensed-Medium", CREAM, "lm")


def together(k):
    """Draft only: everything in its place with the drone on top."""
    for fn in (stand_ring, stand_lift, stand_cradle, stand_arm, stand_screen, drone_book, link_taut):
        fn(k)
    with k.at((0, HOVER, 0)):
        D.together(k)
    m = _arm_frame()
    for fn, x in ((drone_driver, -0.110), (drone_brush, -0.060), (drone_oil, 0.030), (drone_cloth, 0.100)):
        with k.at((0, 0, 0), m=m @ Matrix.Translation(Vector((x, 0.832, 0.122))) @ (Matrix.Rotation(math.radians(90), 4, "X") if fn not in (drone_oil, drone_cloth) else Matrix.Identity(4))):
            fn(k)


KITS = {
    "drone_stand": ({"StandRing": stand_ring, "StandLift": stand_lift, "StandCradle": stand_cradle, "StandArm": stand_arm, "StandScreen": stand_screen,
                     "DroneBook": drone_book, "LinkHung": link_hung, "LinkTaut": link_taut, "LinkPlug": link_plug, "DroneDriver": drone_driver, "DroneBrush": drone_brush,
                     "DroneOil": drone_oil, "DroneCloth": drone_cloth, "KitCrate": kit_crate}, 2048,
                    dict(density={"StandRing": 0.8, "StandLift": 0.9, "DroneDriver": 1.8, "DroneBrush": 1.8, "DroneOil": 1.7, "DroneCloth": 1.4, "LinkPlug": 1.6, "DroneBook": 1.3, "StandScreen": 0.5, "KitCrate": 0.9},
                         edge_r=0.004, floor_shade=0.0, ao_distance=0.10)),
}


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--out" not in args and "--draft" not in args:
        args += ["--out", os.path.join(K.REPO, "assets", "models", "drone")]
    P.KITS.clear()
    P.KITS.update({"stand_together": ({"Stand": together}, 2048, {})} if "--together" in args else KITS)
    P.main([a for a in args if a != "--together"])
