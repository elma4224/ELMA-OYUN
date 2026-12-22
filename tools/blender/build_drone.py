"""The drone the player flies through the belt, repairs and builds up.

    bash tools/blender/blender.sh tools/blender/build_drone.py -- [--only drone_body,drone_parts]
        [--draft folder] [--module DroneBody] [--views "200,24;20,10"] [--together folder]

    drone_body    the hull with its open wiring bay, the lid of that bay, the
                  battery, its latch and lamps, the antenna
    drone_parts   what turns, opens or is added: jets, their grills, the
                  scanner head, the two arms with their jaws, the cages, and
                  the parts bought later

Axes as everywhere: x right, y up, metres. The drone's nose points to -z, its
origin is the middle of the hull. Where the pieces sit is written once, in
MOUNTS below; scripts/station/drone_model.gd repeats it (tests/test_drone.gd
compares both). --together draws the whole drone as it flies.
"""

import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_hangar_props as P  # noqa: E402
import kit as K  # noqa: E402
from build_hangar_props import X, Y, Z  # noqa: E402
from kit import CREAM, INK, ORANGE  # noqa: E402

K.W.KINDS.update({
    "glow_jet": {"c": "f3c98a", "r": 0.5, "e": 0.7},
    "lens": {"c": "26384a", "r": 0.10},
    "lens_ring": {"c": "5e86a0", "r": 0.14},
    "dust_rock": {"c": "9a8d7c", "r": 0.95},
    "verdigris": {"c": "7fa48f", "r": 0.95},
    "gold": {"c": "c9a04e", "r": 0.32, "m": 0.8},
    "board": {"c": "3f6b57", "r": 0.62},
})

BACK = (0, 0, -1)
HALF = Vector((0.230, 0.108, 0.300))             # of the hull
E1, E2 = 0.60, 0.68                              # how boxy it is, up and round
FLAT = 0.235                                     # the hull's round stern stops growing here
BAY = (58.0, 126.0, 8.0, 62.0)                   # the wiring bay on its right shoulder: azimuth, elevation
BAY_DEPTH = 0.040

## Where the pieces turn or sit (origin of the piece in the drone).
MOUNTS = {
    "JetFL": (-0.345, -0.012, -0.175), "JetFR": (0.345, -0.012, -0.175), "JetBL": (-0.345, -0.012, 0.185), "JetBR": (0.345, -0.012, 0.185),
    "DroneEye": (0.0, 0.098, -0.135),
    "ArmL": (-0.085, -0.108, -0.185), "ArmR": (0.085, -0.108, -0.185),
    "DroneCage": (0.0, -0.118, 0.035),
    "DroneCell": (0.0, 0.004, 0.268),
    "DroneAntenna": (-0.120, 0.090, 0.165),
    "DroneSecondEye": (0.0, -0.030, -0.292),
}
FORE = 0.150                                     # from the shoulder of an arm to its elbow


# --- the hull as a surface ---------------------------------------------------------------------

def _pw(c, e):
    return math.copysign(abs(c) ** e, c)


def hull(az, el, grow=0.0):
    """A point of the hull: az 0 is the nose, 90 the right side; el up. `grow`
    metres along the surface normal."""
    def at(a, b):
        ca, cb = math.radians(a), math.radians(b)
        x = HALF.x * _pw(math.cos(cb), E1) * _pw(math.sin(ca), E2)
        y = HALF.y * _pw(math.sin(cb), E1)
        z = -HALF.z * _pw(math.cos(cb), E1) * _pw(math.cos(ca), E2)
        t = max(0.0, -z / HALF.z)
        x *= 1.0 - 0.30 * t * t
        y = y * (1.0 - 0.24 * t * t) - 0.010 * t * t
        s = max(0.0, z / HALF.z)
        x *= 1.0 - 0.10 * s * s
        y *= 1.0 - 0.06 * s * s
        if z > FLAT:                                 # the stern is flat, for the battery
            z = FLAT + 0.028 * math.tanh((z - FLAT) / 0.028)
        return Vector((x, y, z))
    p = at(az, el)
    if grow == 0.0:
        return p
    b = max(-88.0, min(88.0, el))
    d = 0.8
    u = at(az + d, b) - at(az - d, b)
    v = at(az, min(89.5, b + d)) - at(az, max(-89.5, b - d))
    n = u.cross(v)
    if n.length < 1e-9:
        n = Vector((0, math.copysign(1.0, el), 0))
    n.normalize()
    if n.dot(p) < 0.0:
        n = -n
    return p + n * grow


def _steps(a, b, n):
    return [a + (b - a) * i / n for i in range(n + 1)]


def skin(k, kind, grow=0.0, hole=None, name="Core"):
    """The closed hull; `hole` leaves a patch open."""
    az = sorted(set(_steps(-180.0, 180.0, 60)[:-1] + (list(hole[:2]) if hole else [])))
    el = sorted(set(_steps(-86.0, 86.0, 30) + (list(hole[2:]) if hole else [])))
    bm = bmesh.new()
    rows = [[bm.verts.new(hull(a, e, grow)) for a in az] for e in el]
    n = len(az)
    inside = lambda a, e: hole and hole[0] < a < hole[1] and hole[2] < e < hole[3]  # noqa: E731
    for j in range(len(el) - 1):
        for i in range(n):
            q = (i + 1) % n
            mid = (az[i] + (az[q] if q else 180.0)) / 2.0
            if inside(mid, (el[j] + el[j + 1]) / 2.0):
                continue
            bm.faces.new((rows[j][i], rows[j][q], rows[j + 1][q], rows[j + 1][i]))
    for row, y in ((rows[0], -90.0), (rows[-1], 90.0)):
        tip = bm.verts.new(hull(0.0, y, 0.0) * 1.0 + Vector((0, math.copysign(grow, y), 0)))
        for i in range(n):
            bm.faces.new((row[i], row[(i + 1) % n], tip))
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if hole:                                      # an open shell may come out inside out
        f = max(bm.faces, key=lambda f: f.calc_center_median().y)
        if f.normal.y < 0.0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return k.add(bm, kind, name)


def plate(k, kind, patch, t=0.010, base=0.0015, n=(16, 9), round_=0.30, bevel=0.0035, name="Plate", tint=1.0):
    """An armour plate that follows the hull. patch = az0, az1, el0, el1."""
    a0, a1, e0, e1 = patch
    bm = bmesh.new()
    top, low = [], []
    for j in range(n[1] + 1):
        v = j / n[1] * 2.0 - 1.0
        over = max(0.0, (abs(v) - (1.0 - round_)) / round_)
        inset = round_ * 0.5 * (1.0 - math.sqrt(max(0.0, 1.0 - over * over)))
        tr, lr = [], []
        for i in range(n[0] + 1):
            u = (i / n[0] * 2.0 - 1.0) * (1.0 - inset)
            a, e = a0 + (a1 - a0) * (u + 1) / 2, e0 + (e1 - e0) * (v + 1) / 2
            tr.append(bm.verts.new(hull(a, e, base + t)))
            lr.append(bm.verts.new(hull(a, e, base - 0.003)))
        top.append(tr)
        low.append(lr)
    for j in range(n[1]):
        for i in range(n[0]):
            bm.faces.new((top[j][i], top[j][i + 1], top[j + 1][i + 1], top[j + 1][i]))
            bm.faces.new((low[j][i], low[j + 1][i], low[j + 1][i + 1], low[j][i + 1]))
    rim = [(0, i) for i in range(n[0] + 1)] + [(j, n[0]) for j in range(1, n[1] + 1)] + [(n[1], i) for i in range(n[0] - 1, -1, -1)] + [(j, 0) for j in range(n[1] - 1, 0, -1)]
    for (j, i), (q, r) in zip(rim, rim[1:] + rim[:1]):
        bm.faces.new((top[j][i], low[j][i], low[q][r], top[q][r]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return k.add(bm, kind, name, bevel, 2, angle=48.0, tint=tint)


def bay(k):
    """The open wiring bay: floor and walls, lying inside the hull."""
    a0, a1, e0, e1 = BAY
    n = (14, 8)
    bm = bmesh.new()
    lip = [[bm.verts.new(hull(a, e, 0.0)) for a in _steps(a0, a1, n[0])] for e in _steps(e0, e1, n[1])]
    floor = [[bm.verts.new(hull(a, e, -BAY_DEPTH)) for a in _steps(a0 + 5, a1 - 5, n[0])] for e in _steps(e0 + 4, e1 - 4, n[1])]
    for j in range(n[1]):
        for i in range(n[0]):
            bm.faces.new((floor[j][i], floor[j][i + 1], floor[j + 1][i + 1], floor[j + 1][i]))
    rim = [(0, i) for i in range(n[0] + 1)] + [(j, n[0]) for j in range(1, n[1] + 1)] + [(n[1], i) for i in range(n[0] - 1, -1, -1)] + [(j, 0) for j in range(n[1] - 1, 0, -1)]
    for (j, i), (q, r) in zip(rim, rim[1:] + rim[:1]):
        bm.faces.new((lip[j][i], floor[j][i], floor[q][r], lip[q][r]))
    for row in lip[1:-1]:
        for v in row[1:-1]:
            bm.verts.remove(v)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mid = hull((a0 + a1) / 2, (e0 + e1) / 2)
    f = max(bm.faces, key=lambda f: f.calc_area())
    if f.normal.dot(mid) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return k.add(bm, "slate", "Bay")


def frame_at(az, el, grow=0.0, up=(0, 1, 0)):
    """A frame on the hull: +z points away from it, +y up along it."""
    p = hull(az, el, grow)
    n = (hull(az, el, grow + 0.01) - p).normalized()
    u = Vector(up)
    u = (u - n * u.dot(n))
    u = u.normalized() if u.length > 1e-4 else Vector((0, 0, -1))
    m = Matrix((u.cross(n), u, n)).transposed().to_4x4()
    return tuple(p), m


# --- printed --------------------------------------------------------------------------------------

def number_art(d, w, h, im):
    d.ellipse((h * 0.05, h * 0.05, w - h * 0.05, h * 0.95), fill=INK)
    K.text_fit(d, (w * 0.22, h * 0.14, w * 0.78, h * 0.86), "1", "BarlowCondensed-Bold", CREAM, "mm")


def cage_art(d, w, h, im):
    d.rectangle((0, 0, w, h), fill=CREAM)
    s = h * 0.24
    for i in range(-2, int(w / s) + 3):
        d.polygon([(i * s * 2, h), (i * s * 2 + s, h), (i * s * 2 + s * 1.9, h * 0.76), (i * s * 2 + s * 0.9, h * 0.76)], fill=ORANGE)
    K.text_fit(d, (w * 0.06, h * 0.08, w * 0.94, h * 0.68), "TAŞ KAFESİ", "BarlowCondensed-Bold", INK, "mm")


# --- the hull and what is on it ------------------------------------------------------------------------

def drone_body(k):
    skin(k, "navy", 0.0, BAY)
    bay(k)
    # cream armour on the shoulders, the nose and the back; the grooves between show the navy hull
    nose = plate(k, "cream", (-52, 52, 2, 64), n=(22, 11), round_=0.26, name="Nose")
    left = plate(k, "cream", (-127, -57, 4, 66), name="Shoulder")
    plate(k, "cream", (134, 226, 26, 66), n=(16, 7), name="Stern")
    plate(k, "slate", (-62, 62, -34, -6), 0.007, n=(22, 5), round_=0.4, name="Chin")
    for s in (-1, 1):
        lo, hi = sorted((s * 70, s * 150))
        plate(k, "navy_soft", (lo, hi, -38, -5), 0.007, n=(16, 5), round_=0.4, name="Flank")
    # the orange belt round the middle
    for lo, hi in ((-54, 54), (-131, -58), (58, 131)):
        pts = [hull(a, -1.2 if abs(a) > 55 else 0.2, 0.0045) for a in _steps(lo, hi, 18)]
        k.tube("orange", pts, 0.0052, 8, 1, name="Belt", smooth=False)
    # carrying handle along the back
    k.tube("orange", [(0, 0.100, -0.030), (0, 0.142, -0.020), (0, 0.156, 0.030), (0, 0.156, 0.095), (0, 0.140, 0.145), (0, 0.098, 0.158)], 0.0125, 14, 7, name="Handle")
    for z in (-0.031, 0.159):
        k.lathe("slate", [(0, -0.012), (0.026, -0.012, 0.003), (0.024, 0.006, 0.004), (0.015, 0.012, 0.002), (0, 0.012)], (0, 0.104, z), Y, 22, k=3)
    k.tube("rubber", [(0, 0.156, 0.022), (0, 0.156, 0.102)], 0.0165, 14, 1, smooth=False, name="Grip", rfn=lambda t: 1.0)
    # two lamps in the nose
    for s in (-1, 1):
        p, m = frame_at(s * 25, 24, 0.004)
        with k.at(p, m=m):
            k.lathe("slate", [(0, -0.010), (0.036, -0.010, 0.002), (0.037, 0.010, 0.005), (0.030, 0.015, 0.003), (0.027, 0.008), (0, 0.006)], (0, 0, 0), Z, 34, k=3, name="Lamp")
            k.lathe("glow_warm", [(0.0265, 0.006), (0.022, 0.0115, 0.006), (0, 0.014)], (0, 0, 0), Z, 30, k=4, name="Bulb")
    # air slots on the left shoulder, the ship's badge, a number on the stern
    p, m = frame_at(-108, 33, 0.0115)
    with k.at(p, m=m):
        for i in range(4):
            k.rbox("gasket", (0.040, 0.0052, 0.003), (0, -0.018 + i * 0.012, 0.0004), r=0.0025, axis="z", bevel=0.0008)
    k.drape(k.sheet.draw(260, 260, K.eclipse(INK)), (0.070, 0.070), hull(-78, 34, 0.012), hull(-78, 34, 0.03) - hull(-78, 34, 0.02), Y, left, "cream")
    k.drape(k.sheet.draw(300, 74, K.stencil("EKLİPS", INK)), (0.092, 0.023), hull(0, 40, 0.012), hull(0, 40, 0.03) - hull(0, 40, 0.02), Y, nose, "cream", cells=(14, 4))
    # four stub arms to the jets: a cast bracket, a brace, a hose
    for n in ("JetFL", "JetFR", "JetBL", "JetBR"):
        q = Vector(MOUNTS[n])
        s = math.copysign(1.0, q.x)
        fr = -1.0 if q.z < 0 else 1.0
        root = Vector((s * (0.188 if fr < 0 else 0.205), -0.018, q.z * 0.92))
        end = q - Vector((s * 0.082, 0, 0))
        k.lathe("slate", [(0, 0), (0.040, 0, 0.004), (0.037, 0.016, 0.006), (0.026, 0.022, 0.003), (0, 0.022)], root, (s, 0, 0), 26, k=3, name="Flange")
        for i in range(5):
            a = math.tau * i / 5 + 0.3
            k.bolt(tuple(root + Vector((s * 0.0155, math.cos(a) * 0.032, math.sin(a) * 0.032))), (s, 0, 0), 0.0040, 0.0035)
        k.tube("cream_soft", [root + Vector((s * 0.018, 0, 0)), end], 0.0205, 16, 1, smooth=False, name="Strut")
        k.lathe("orange", [(0.020, -0.010), (0.029, -0.009, 0.003), (0.029, 0.009, 0.003), (0.020, 0.010)], (root + end) / 2 + Vector((s * 0.014, 0, 0)), (s, 0, 0), 24, k=2, name="Collar")
        k.cable([root + Vector((s * 0.004, 0.030, fr * -0.010)), root + Vector((s * 0.040, 0.046, fr * -0.016)), end + Vector((s * -0.010, 0.038, fr * -0.012)), end + Vector((s * 0.006, 0.020, fr * -0.008))], 0.0052, "rubber", 6)
    # the stern: a flat plate with rails and contacts for the battery
    k.rbox("slate", (0.262, 0.116, 0.030), (0, -0.002, 0.252), r=0.030, axis="z", bevel=0.005)
    for s in (-1, 1):
        k.rbox("steel_mid", (0.012, 0.018, 0.026), (s * 0.104, 0.004, 0.278), r=0.004, axis="z", bevel=0.002, name="Rail")
        k.box("orange", (0.012, 0.050, 0.004), (s * 0.123, 0.004, 0.2685), 0.0015)
    for x, y in ((-0.050, 0.022), (0.0, 0.022), (0.050, 0.022)):
        k.rbox("charcoal", (0.034, 0.034, 0.006), (x, y, 0.2690), r=0.006, axis="z", bevel=0.0015)
        k.rbox("gold", (0.018, 0.018, 0.008), (x, y, 0.2735), r=0.005, axis="z", bevel=0.002, name="Contact")
    k.decal(k.sheet.draw(240, 60, K.stencil("PİL BURAYA", CREAM)), (0.110, 0.0275), (0, -0.036, 0.267), Z, Y, "slate")
    # under the belly: two rails that carry the cage, a skid, the shoulder block of the arms
    for s in (-1, 1):
        k.rbox("steel_mid", (0.020, 0.016, 0.300), (s * 0.118, -0.110, 0.035), r=0.005, axis="z", bevel=0.002, name="Rail")
        for z in (-0.085, 0.155):
            k.rbox("slate", (0.034, 0.030, 0.034), (s * 0.118, -0.098, z), r=0.006, bevel=0.003)
    k.rbox("slate", (0.236, 0.040, 0.066), (0, -0.090, -0.185), r=0.020, bevel=0.007)
    k.rbox("orange", (0.060, 0.012, 0.070), (0, -0.112, -0.185), r=0.008, bevel=0.003)
    # what lies in the wiring bay
    wiring(k)


def wiring(k):
    """A green board with parts, three sockets in three colours, screw posts at
    the corners. The plugs are pieces of their own."""
    p, m = frame_at(92, 35, -BAY_DEPTH + 0.003)
    with k.at(p, m=m):
        k.rbox("board", (0.118, 0.046, 0.004), (0.004, 0.010, 0.002), r=0.004, axis="z", bevel=0.001)
        for x, y, w, h, z, c in ((-0.036, 0.018, 0.020, 0.014, 0.008, "charcoal"), (-0.010, 0.020, 0.014, 0.010, 0.012, "copper"), (0.016, 0.018, 0.024, 0.016, 0.007, "charcoal"), (0.044, 0.022, 0.010, 0.010, 0.014, "brass"),
                                 (-0.040, 0.000, 0.012, 0.008, 0.006, "cream"), (0.046, 0.004, 0.012, 0.012, 0.008, "orange")):
            k.rbox(c, (w, h, z), (x, y, 0.004 + z / 2), r=0.002, axis="z", bevel=0.001, segs=1)
        for i in range(6):
            k.box("gold", (0.0020, 0.010, 0.0008), (-0.022 + i * 0.006, 0.002, 0.0042), 0.0, 1)
        for i, c in enumerate(("orange", "powder_blue", "powder_amber")):
            x = -0.034 + i * 0.034
            k.rbox("charcoal", (0.022, 0.016, 0.012), (x, -0.024, 0.006), r=0.003, axis="z", bevel=0.0012, name="Socket")
            k.rbox(c, (0.024, 0.005, 0.0125), (x, -0.0345, 0.006), r=0.002, axis="z", bevel=0.001)
            k.box("gasket", (0.013, 0.007, 0.001), (x, -0.024, 0.0122), 0.0, 1)
    for az, el in ((63, 14), (121, 14), (66, 56), (118, 56)):
        q, mm = frame_at(az, el, -0.012)
        with k.at(q, m=mm):
            k.cyl("steel_mid", 0.0075, 0.0075, 0.026, (0, 0, -0.004), Z, 14, 0.001)


def drone_cover(k):
    """The lid of the wiring bay, in the drone's own axes."""
    c = plate(k, "cream", (57, 127, 4, 66), name="Cover")
    k.drape(k.sheet.draw(250, 150, number_art), (0.080, 0.048), hull(84, 33, 0.012), hull(84, 33, 0.03) - hull(84, 33, 0.02), Y, c, "cream")
    p, m = frame_at(109, 33, 0.0115)
    with k.at(p, m=m):
        k.rbox("orange", (0.026, 0.040, 0.006), (0, 0, 0.002), r=0.005, axis="z", bevel=0.002)
        k.rbox("gasket", (0.014, 0.026, 0.002), (0, 0, 0.0052), r=0.003, axis="z", bevel=0.0006)


def drone_screw(k):
    """One round-headed screw; its seat lies in the origin, the head at +z."""
    k.lathe("steel_soft", [(0, -0.012), (0.0038, -0.012, 0.0006), (0.0038, 0.0), (0.0092, 0.0, 0.0006), (0.0086, 0.0042, 0.002), (0, 0.0052)], (0, 0, 0), Z, 20, k=2, name="Screw")
    for r in (0, 90):
        with k.at((0, 0, 0.0052), roll=r):
            k.box("gasket", (0.0100, 0.0018, 0.0012), (0, 0, 0), 0.0, 1, name="Cross")


def drone_plug(kind):
    def fn(k):
        """A plug with the end of its cable; it goes into the socket toward -z."""
        k.rbox("charcoal", (0.018, 0.012, 0.016), (0, 0, 0.008), r=0.003, axis="z", bevel=0.0015)
        k.rbox(kind, (0.021, 0.015, 0.012), (0, 0, 0.021), r=0.004, axis="z", bevel=0.002)
        for i in range(3):
            k.box(kind, (0.0225, 0.0012, 0.008), (0, -0.004 + i * 0.004, 0.021), 0.0004, 1, tint=0.8)
        k.lathe("rubber", [(0, 0.026), (0.0058, 0.026, 0.001), (0.0048, 0.040, 0.002), (0, 0.040)], (0, 0, 0), Z, 14, k=2)
        for x in (-0.004, 0.004):
            k.box("gold", (0.0024, 0.0050, 0.006), (x, 0, -0.002), 0.0005, 1)
    return fn


def drone_cell(k):
    """The battery; origin where it meets the stern plate, it slides off to +z."""
    k.rbox("navy", (0.236, 0.138, 0.094), (0, 0, 0.050), r=0.034, axis="z", bevel=0.008, segs=3)
    k.rbox("cream", (0.248, 0.150, 0.026), (0, 0, 0.104), r=0.040, axis="z", bevel=0.010, segs=3)
    k.rbox("cream_dark", (0.170, 0.052, 0.006), (0, -0.026, 0.1165), r=0.012, axis="z", bevel=0.0025)
    k.rbox("gasket", (0.158, 0.040, 0.003), (0, -0.026, 0.1190), r=0.008, axis="z", bevel=0.0008)
    for s in (-1, 1):
        for i in range(3):
            k.box("navy_soft", (0.004, 0.090, 0.008), (s * 0.1185, 0, 0.026 + i * 0.020), 0.0015)
    k.decal(k.sheet.draw(200, 66, K.stencil("PİL", INK)), (0.072, 0.024), (-0.056, 0.030, 0.1172), Z, Y, "cream")
    k.decal(k.sheet.draw(220, 66, K.hazard(n=6)), (0.090, 0.018), (0.062, 0.030, 0.1172), Z, Y, "cream", r=0.004)
    for x in (-0.050, 0.0, 0.050):
        k.rbox("gold", (0.015, 0.015, 0.005), (x, 0.018, 0.0015), r=0.004, axis="z", bevel=0.001, name="Contact")


def drone_latch(k):
    """The lever on the battery; it turns about x in its origin."""
    k.tube("orange", [(-0.052, 0, 0), (-0.052, 0.010, 0.026), (-0.040, 0.012, 0.038), (0.040, 0.012, 0.038), (0.052, 0.010, 0.026), (0.052, 0, 0)], 0.0062, 10, 5, name="Lever")
    for s in (-1, 1):
        k.cyl("slate", 0.0125, 0.0125, 0.014, (s * 0.052, 0, 0), X, 18, 0.003)


def cell_lamp(k):
    """One lamp of the battery's gauge; the drone lights it by itself."""
    k.rbox("glow_green", (0.030, 0.024, 0.005), (0, 0, 0.0025), r=0.005, axis="z", bevel=0.0018)


def cell_rust(k):
    """The green crust that grows on dirty contacts."""
    rnd = k.rnd
    for x in (-0.050, 0.0, 0.050):
        for i in range(9):
            a, r = rnd.random() * math.tau, 0.013 * rnd.random() ** 0.5
            s = rnd.uniform(0.005, 0.011)
            k.blob("verdigris" if i % 3 else "powder_white", (s, s * 0.9, s * 0.55), (x + math.cos(a) * r, 0.022 + math.sin(a) * r, 0.0062), seg=9, rings=6, tint=rnd.uniform(0.85, 1.1), name="Crust")


def drone_antenna(k):
    k.lathe("slate", [(0, -0.010), (0.016, -0.010, 0.002), (0.013, 0.010, 0.004), (0.006, 0.022, 0.003), (0, 0.022)], (0, 0, 0), Y, 20, k=3)
    k.coil("steel_mid", (0, 0.030, 0), 0.0055, 0.0022, 4, (0, 1, 0))
    k.tube("steel_mid", [(0, 0.020, 0), (-0.004, 0.100, 0.012), (-0.012, 0.190, 0.036)], 0.0028, 7, 7, rfn=lambda t: 1.0 - 0.3 * t)
    k.blob("orange", (0.020, 0.020, 0.020), (-0.0125, 0.196, 0.038), seg=16, rings=10)


# --- what turns, opens or is added -----------------------------------------------------------------------

def drone_jet(k):
    """One jet, pointing back (+z). The origin is where it turns; its arm comes
    from the left (-x)."""
    k.lathe("cream", [(0, -0.104), (0.022, -0.103, 0.008), (0.052, -0.082, 0.024), (0.062, -0.040, 0.02), (0.062, 0.040, 0.01), (0.050, 0.058, 0.006), (0.044, 0.058)], (0, 0, 0), Z, 40, k=5, name="Barrel")
    k.lathe("orange", [(0.060, -0.030), (0.069, -0.027, 0.004), (0.069, -0.004, 0.004), (0.060, -0.001)], (0, 0, 0), Z, 40, k=3, name="Band")
    k.lathe("navy", [(0.060, 0.008), (0.0655, 0.010, 0.002), (0.0655, 0.034, 0.002), (0.060, 0.036)], (0, 0, 0), Z, 40, k=2, name="Band")
    # the bell, open to the back
    k.lathe("steel_mid", [(0.048, 0.050), (0.054, 0.060, 0.004), (0.074, 0.112, 0.002), (0.069, 0.113), (0.049, 0.064, 0.004), (0.045, 0.034, 0.004), (0, 0.032)], (0, 0, 0), Z, 40, k=3, name="Bell")
    for i in range(6):
        a = math.tau * i / 6 + 0.26
        k.tube("charcoal", [(math.cos(a) * 0.012, math.sin(a) * 0.012, 0.040), (math.cos(a + 0.5) * 0.044, math.sin(a + 0.5) * 0.044, 0.044)], 0.0040, 7, 1, smooth=False, name="Vane")
    k.lathe("steel_soft", [(0, 0.032), (0.014, 0.034, 0.004), (0.008, 0.054, 0.004), (0, 0.058)], (0, 0, 0), Z, 18, k=3)
    # the turning joint
    k.lathe("slate", [(0, 0.050), (0.030, 0.050, 0.004), (0.030, 0.078, 0.004), (0.022, 0.088, 0.003), (0, 0.088)], (0, 0, 0), (-1, 0, 0), 26, k=3, name="Joint")
    for a in range(4):
        b = math.tau * a / 4 + 0.4
        k.bolt((-0.0885, math.cos(b) * 0.014, math.sin(b) * 0.014), (-1, 0, 0), 0.0034, 0.0025)
    # cooling ribs on the free side, a small lamp on top
    for i in range(4):
        k.rbox("cream_dark", (0.012, 0.050, 0.0045), (0.064, 0.0, -0.066 + i * 0.0105), r=0.004, axis="z", bevel=0.0015)
    k.lathe("slate", [(0, 0), (0.0105, 0, 0.001), (0.0095, 0.006, 0.002), (0, 0.006)], (0, 0.0605, -0.058), Y, 16, k=2)
    k.lathe("glow_yellow", [(0.0068, 0.005), (0.0055, 0.011, 0.003), (0, 0.0125)], (0, 0.0605, -0.058), Y, 14, k=3)


def jet_grill(k):
    """The grill over a bell; origin in the middle of its seat, +z out."""
    k.lathe("orange", [(0.064, -0.004), (0.079, -0.004, 0.002), (0.080, 0.007, 0.003), (0.066, 0.009, 0.002), (0.064, -0.004)], (0, 0, 0), Z, 44, k=3, name="Rim")
    for r in (0.018, 0.042):
        k.torus("steel_soft", r, 0.0022, (0, 0, 0.003), Z, 30, 7)
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        k.tube("steel_soft", [(math.cos(a) * 0.066, math.sin(a) * 0.066, 0.003), (-math.cos(a) * 0.066, -math.sin(a) * 0.066, 0.003)], 0.0024, 7, 1, smooth=False)
        b = math.radians(90 + i * 120)
        k.rbox("orange", (0.022, 0.018, 0.009), (math.cos(b) * 0.080, math.sin(b) * 0.080, 0.0015), r=0.007, axis="z", bevel=0.002)


def jet_dust(k):
    """What the belt leaves in a bell: packed grit, a pebble or two."""
    rnd = k.rnd
    for i in range(46):
        a = rnd.random() * math.tau
        r = 0.052 * rnd.random() ** 0.6
        s = rnd.uniform(0.010, 0.024) * (1.0 - 0.35 * r / 0.052)
        k.blob("dust_rock" if i % 5 else "slate", (s, s * rnd.uniform(0.6, 0.9), s * 0.75), (math.cos(a) * r, math.sin(a) * r, 0.050 + rnd.uniform(0.0, 0.030) * (0.4 + r / 0.052)), 0.8, 0.8, 9, 6,
               tint=rnd.uniform(0.80, 1.12), name="Grit", rot=Matrix.Rotation(rnd.random() * 3.0, 4, Vector((rnd.random(), rnd.random(), 1.0)).normalized()))


def jet_guard(k):
    """Bought later: a cloth filter over the front of a jet; same origin as the jet."""
    k.lathe("slate", [(0.050, -0.088), (0.060, -0.086, 0.004), (0.069, -0.058, 0.004), (0.066, -0.052), (0.050, -0.076)], (0, 0, 0), Z, 40, k=2, name="Frame")
    k.lathe("cloth_cream", [(0, -0.132), (0.034, -0.128, 0.012), (0.056, -0.104, 0.012), (0.058, -0.084)], (0, 0, 0), Z, 36, k=5, name="Cloth", bumps=(18, 0.035))
    k.torus("orange", 0.0595, 0.0036, (0, 0, -0.084), Z, 40, 8)


def drone_eye(k):
    """The scanner head: it turns about y in its origin, the lens looks to -z."""
    k.lathe("slate", [(0, -0.006), (0.066, -0.006, 0.003), (0.064, 0.010, 0.005), (0.050, 0.014, 0.003), (0, 0.014)], (0, 0, 0), Y, 40, k=3, name="Base")
    k.lathe("navy", [(0, 0.014), (0.050, 0.014, 0.003), (0.052, 0.060, 0.008), (0, 0.062)], (0, 0, 0), Y, 40, k=4, name="Drum")
    k.lathe("cream", [(0.049, 0.052), (0.056, 0.054, 0.003), (0.053, 0.070, 0.010), (0.030, 0.082, 0.012), (0, 0.085)], (0, 0, 0), Y, 40, k=5, name="Hood")
    for i in range(7):
        a = math.radians(150 + i * 20)
        k.box("navy_soft", (0.005, 0.030, 0.004), (math.sin(a) * 0.0525, 0.034, -math.cos(a) * 0.0525), 0.001, rot=Matrix.Rotation(math.radians(180 - (150 + i * 20)), 4, "Y"))
    with k.at((0, 0.036, -0.046)):
        k.lathe("slate", [(0, 0.0), (0.030, 0.0, 0.002), (0.030, 0.014, 0.004), (0.023, 0.016), (0.021, 0.008), (0, 0.007)], (0, 0, 0), BACK, 34, k=3, name="Barrel")
    k.blob("orange", (0.014, 0.010, 0.014), (0, 0.088, 0), seg=14, rings=8)


def eye_lens(k):
    """Glass and ring of the scanner; origin in the ring's seat, it looks to -z."""
    k.lathe("orange", [(0.0215, 0.0), (0.0315, 0.0, 0.002), (0.0320, 0.010, 0.003), (0.0255, 0.013, 0.002), (0.0215, 0.0)], (0, 0, 0), BACK, 36, k=3, name="Ring", bumps=(24, 0.012))
    k.lathe("lens", [(0.0235, 0.003), (0.0160, 0.0090, 0.004), (0, 0.0115)], (0, 0, 0), BACK, 32, k=5, name="Glass")
    k.lathe("lens_ring", [(0.0130, 0.0100), (0.0085, 0.0115), (0, 0.0122)], (0, 0, 0), BACK, 26, k=2, name="Glass")
    k.lathe("gasket", [(0.0062, 0.0119), (0.003, 0.0126), (0, 0.0128)], (0, 0, 0), BACK, 18, k=2, name="Glass")


def eye_grime(k):
    """Dust on the lens, to be wiped off."""
    rnd = k.rnd
    for i in range(30):
        a, r = rnd.random() * math.tau, 0.022 * rnd.random() ** 0.55
        s = rnd.uniform(0.004, 0.010)
        k.blob("dust_rock", (s, s * 0.8, s * 0.35), (math.cos(a) * r, math.sin(a) * r, -0.0125 + 0.006 * (r / 0.022) ** 2), seg=8, rings=5, tint=rnd.uniform(0.9, 1.15), name="Grit")


def eye_wide(k):
    """Bought later: the wide scanner, two lenses under a small dish."""
    k.lathe("slate", [(0, -0.006), (0.072, -0.006, 0.003), (0.070, 0.012, 0.005), (0.056, 0.016, 0.003), (0, 0.016)], (0, 0, 0), Y, 44, k=3, name="Base")
    k.rbox("navy", (0.150, 0.056, 0.086), (0, 0.046, 0.0), r=0.030, bevel=0.010, segs=3)
    k.rbox("cream", (0.160, 0.020, 0.096), (0, 0.080, 0.0), r=0.034, bevel=0.007, segs=3)
    for s in (-1, 1):
        with k.at((s * 0.038, 0.046, -0.040)):
            k.lathe("slate", [(0, 0.0), (0.029, 0.0, 0.002), (0.029, 0.016, 0.004), (0.022, 0.018), (0.020, 0.010), (0, 0.008)], (0, 0, 0), BACK, 32, k=3)
            k.lathe("orange", [(0.0215, 0.014), (0.0300, 0.014, 0.002), (0.0300, 0.022, 0.003), (0.0245, 0.024, 0.002), (0.0215, 0.014)], (0, 0, 0), BACK, 34, k=2)
            k.lathe("lens", [(0.0225, 0.016), (0.0150, 0.0210, 0.004), (0, 0.0235)], (0, 0, 0), BACK, 28, k=4)
            k.lathe("lens_ring", [(0.0120, 0.0220), (0.0080, 0.0235), (0, 0.0242)], (0, 0, 0), BACK, 22, k=2)
    k.tube("steel_mid", [(0, 0.086, 0.020), (0, 0.112, 0.022)], 0.0065, 10, 1, smooth=False)
    k.lathe("cream", [(0, 0.0), (0.022, 0.002, 0.006), (0.050, 0.022, 0.004), (0.053, 0.023), (0.050, 0.016), (0.022, -0.005, 0.006), (0, -0.006)], (0, 0.120, 0.012), (0, 0.42, -1), 36, k=4, name="Dish")
    k.tube("orange", [(0, 0.120, 0.010), (0, 0.137, -0.034)], 0.0028, 8, 1, smooth=False)
    k.blob("orange", (0.013, 0.013, 0.013), (0, 0.138, -0.036), seg=14, rings=8)


def arm(k, s):
    """Upper half of an arm, stretched out to -z; it turns about y in its origin."""
    k.lathe("slate", [(0, -0.020), (0.026, -0.020, 0.004), (0.026, 0.016, 0.004), (0, 0.016)], (0, 0, 0), Y, 26, k=3, name="Joint")
    k.lathe("orange", [(0, 0.014), (0.016, 0.014, 0.002), (0.014, 0.022, 0.003), (0, 0.022)], (0, 0, 0), Y, 20, k=2)
    k.prism("cream", K.fillet([(-0.017, 0.012, 0.010), (0.017, 0.012, 0.010), (0.012, FORE - 0.012, 0.010), (-0.012, FORE - 0.012, 0.010)]), -0.013, 0.013, "y", (0, 0, 0), 0.004, 2, name="Beam")
    k.box("orange", (0.0265, 0.0265, 0.014), (0, 0, -FORE * 0.30), 0.003)
    k.tube("steel_soft", [(s * 0.024, 0.0, -0.016), (s * 0.021, 0.0, -FORE + 0.018)], 0.0052, 10, 1, smooth=False, name="Ram")
    k.tube("slate", [(s * 0.024, 0.0, -0.016), (s * 0.0225, 0.0, -FORE * 0.55)], 0.0080, 12, 1, smooth=False, name="Ram")
    k.lathe("slate", [(0, -0.018), (0.020, -0.018, 0.003), (0.020, 0.018, 0.003), (0, 0.018)], (0, 0, -FORE), Y, 24, k=3, name="Elbow")


def jaw(k, s):
    """Lower half: a bent jaw with a rubber cheek, turning about y in its
    origin. `s` is the side it is on; it closes toward the middle."""
    q = -s
    pts = [(s * 0.004, 0, 0), (s * 0.024, 0, -0.046), (s * 0.022, 0, -0.098), (q * 0.010, 0, -0.138)]
    for y in (-0.013, 0.013):
        k.tube("cream_soft", [(x, y, z) for x, _, z in pts], 0.0088, 10, 6, name="Finger", rfn=lambda t: 1.15 - 0.35 * t)
    path = K.smooth_path(pts, 6)
    for i in (5, 10, 15):
        p = path[i]
        k.tube("orange", [(p.x, -0.013, p.z), (p.x, 0.013, p.z)], 0.0068, 9, 1, smooth=False, name="Rung")
    k.tube("rubber", [(x + q * 0.0095, 0, z) for x, _, z in pts[1:]], 0.0125, 12, 6, name="Pad", rfn=lambda t: 0.75 + 0.45 * math.sin(math.pi * min(1.0, t + 0.08)))
    k.blob("rubber", (0.026, 0.044, 0.026), (pts[-1][0] + q * 0.003, 0, pts[-1][2]), 0.7, 0.8, 16, 10, name="Tip")


def _cage(k, back, label):
    """Bent hoops on two rails; open at the front. Origin on the drone's rails."""
    w, h, front = 0.262, 0.262, -0.255
    r = 0.075
    hoop = lambda z, x=1.0, lift=0.0: [(-0.118, 0.0, z), (-w * x + 0.02, -0.022, z), (-w * x, -r, z), (-w * x, -h + r + lift, z), (-w * x + r, -h + lift, z),  # noqa: E731
                                       (0, -h + lift, z), (w * x - r, -h + lift, z), (w * x, -h + r + lift, z), (w * x, -r, z), (w * x - 0.02, -0.022, z), (0.118, 0.0, z)]
    n = 4 if back < 0.35 else 5
    zs = [front + (back - front) * i / (n - 1) for i in range(n)]
    for i, z in enumerate(zs):
        k.tube("orange" if i in (0, n - 1) else "steel_mid", hoop(z, 1.0, 0.0), 0.0092 if i in (0, n - 1) else 0.0070, 10, 5, name="Hoop")
    for x, y, c, rr in ((-w, -h * 0.5, "steel_mid", 0.0066), (w, -h * 0.5, "steel_mid", 0.0066), (-0.135, -h, "steel_mid", 0.0066), (0.135, -h, "steel_mid", 0.0066), (0.0, -h, "steel_mid", 0.0066)):
        k.tube(c, [(x, y, front), (x, y, back)], rr, 9, 1, smooth=False, name="Bar")
    # the back is shut with a net of rods and carries the plate
    for y in (-0.085, -0.150, -0.212):
        k.tube("steel_mid", [(-w, y, back), (w, y, back)], 0.0056, 8, 1, smooth=False, name="Bar")
    for x in (-0.150, -0.075, 0.075, 0.150):
        k.tube("steel_mid", [(x, -0.022, back), (x, -h, back)], 0.0056, 8, 1, smooth=False, name="Bar")
    k.rbox("cream", (0.230, 0.076, 0.008), (0, -0.150, back + 0.010), r=0.014, axis="z", bevel=0.003)
    k.decal(label, (0.216, 0.064), (0, -0.150, back + 0.0142), Z, Y, "cream", r=0.010)
    # shoes on the rails, rubber on the corners it may knock with
    for s in (-1, 1):
        for z in (-0.085, 0.120):
            k.rbox("slate", (0.040, 0.022, 0.046), (s * 0.118, 0.0, z), r=0.007, bevel=0.003)
        for z in (front, back):
            k.tube("rubber", [(s * w, -r - 0.012, z), (s * w, -h + r + 0.012, z)], 0.0150, 12, 1, smooth=False, name="Bumper")
    # rubber slats the stones lie on
    for x in (-0.068, 0.068, -0.195, 0.195):
        k.rbox("rubber", (0.030, 0.008, back - front - 0.04), (x, -h + 0.010 + (0.022 if abs(x) > 0.1 else 0.0), (back + front) / 2), r=0.003, axis="z", bevel=0.002, name="Slat")


def drone_cage(k):
    _cage(k, 0.215, k.sheet.draw(430, 128, cage_art))


def cage_long(k):
    """Bought later: the same cage, two stones longer."""
    _cage(k, 0.455, k.sheet.draw(430, 128, cage_art))


def cell_big(k):
    """Bought later: twice the battery."""
    k.rbox("navy", (0.236, 0.138, 0.150), (0, 0, 0.078), r=0.034, axis="z", bevel=0.008, segs=3)
    for z in (0.030, 0.092):
        k.rbox("orange", (0.244, 0.146, 0.012), (0, 0, z), r=0.036, axis="z", bevel=0.004)
    for s in (-1, 1):
        k.lathe("cream", [(0, -0.062), (0.030, -0.062, 0.008), (0.032, 0.050, 0.008), (0, 0.052)], (s * 0.132, 0.0, 0.078), Z, 28, k=3, name="Tank")
        k.cable([(s * 0.132, 0.0, 0.132), (s * 0.128, 0.036, 0.150), (s * 0.090, 0.050, 0.156)], 0.0048, "rubber", 6)
    k.rbox("cream", (0.248, 0.150, 0.026), (0, 0, 0.160), r=0.040, axis="z", bevel=0.010, segs=3)
    k.rbox("cream_dark", (0.170, 0.052, 0.006), (0, -0.026, 0.1725), r=0.012, axis="z", bevel=0.0025)
    k.rbox("gasket", (0.158, 0.040, 0.003), (0, -0.026, 0.1750), r=0.008, axis="z", bevel=0.0008)
    k.decal(k.sheet.draw(260, 66, K.stencil("UZUN PİL", INK)), (0.095, 0.024), (-0.040, 0.030, 0.1732), Z, Y, "cream")
    for x in (-0.050, 0.0, 0.050):
        k.rbox("gold", (0.015, 0.015, 0.005), (x, 0.018, 0.0015), r=0.004, axis="z", bevel=0.001, name="Contact")


def jet_strong(k):
    """Bought later: a cowl with fins round a jet; same origin as the jet."""
    k.lathe("navy", [(0.064, -0.072), (0.072, -0.070, 0.004), (0.080, 0.020, 0.012), (0.078, 0.052, 0.004), (0.070, 0.052), (0.066, 0.0)], (0, 0, 0), Z, 40, k=4, name="Cowl")
    k.lathe("orange", [(0.066, -0.078), (0.075, -0.076, 0.003), (0.075, -0.062, 0.003), (0.066, -0.060)], (0, 0, 0), Z, 40, k=2)
    for a in (45, 135, 225, 315):
        with k.at((0, 0, 0), roll=a):
            k.prism("cream", K.fillet([(-0.050, 0.070, 0.006), (0.040, 0.074, 0.004), (0.052, 0.100, 0.008), (0.010, 0.102, 0.010)]), -0.004, 0.004, "x", (0, 0, 0), 0.002, 2, name="Fin")


def pilot_card(k):
    """Bought later: the autopilot, a cartridge for the wiring bay. Origin in
    its slot, it goes in toward -z."""
    k.rbox("cream", (0.062, 0.020, 0.030), (0, 0, 0.019), r=0.004, axis="y", bevel=0.002)
    k.rbox("orange", (0.066, 0.024, 0.008), (0, 0, 0.032), r=0.005, axis="y", bevel=0.002)
    k.box("board", (0.050, 0.004, 0.012), (0, 0, 0.000), 0.0006, 1)
    for i in range(8):
        k.box("gold", (0.0036, 0.0046, 0.008), (-0.021 + i * 0.006, 0, -0.002), 0.0004, 1)
    k.decal(k.sheet.draw(220, 60, K.stencil("OTOPİLOT", INK)), (0.052, 0.0142), (0, 0.0102, 0.017), Y, BACK, "cream")


def second_eye(k):
    """Bought later: a pair of short-sighted eyes under the nose."""
    k.rbox("slate", (0.096, 0.030, 0.030), (0, 0, 0.006), r=0.012, axis="z", bevel=0.005)
    for s in (-1, 1):
        k.lathe("orange", [(0.011, 0.008), (0.0155, 0.008, 0.001), (0.0155, 0.014, 0.002), (0.011, 0.015)], (s * 0.027, 0, 0), BACK, 24, k=2)
        k.lathe("lens", [(0.012, 0.010), (0.007, 0.0145, 0.003), (0, 0.016)], (s * 0.027, 0, 0), BACK, 22, k=4)
    k.box("glow_yellow", (0.010, 0.005, 0.003), (0, 0, -0.0095), 0.001)


def jaw_pebble(k):
    """The pebble that jams an elbow."""
    k.blob("dust_rock", (0.026, 0.021, 0.024), (0, 0, 0), 0.75, 0.8, 14, 9, rot=Matrix.Rotation(0.7, 4, "Y"), fn=lambda c: c * (1.0 + 0.14 * math.sin(c.x * 260) * math.cos(c.z * 240)))


KITS = {
    "drone_body": ({"DroneBody": drone_body, "DroneCover": drone_cover, "DroneCell": drone_cell, "DroneLatch": drone_latch, "CellLamp": cell_lamp, "CellRust": cell_rust,
                    "DroneAntenna": drone_antenna, "DroneScrew": drone_screw, "PlugOrange": drone_plug("orange"), "PlugBlue": drone_plug("powder_blue"), "PlugAmber": drone_plug("powder_amber")}, 2048,
                   dict(density={"DroneScrew": 1.6, "PlugOrange": 1.5, "PlugBlue": 1.5, "PlugAmber": 1.5, "CellLamp": 1.3, "DroneCell": 1.2}, edge_r=0.003, floor_shade=0.0, ao_distance=0.05)),
    "drone_parts": ({"DroneJet": drone_jet, "JetGrill": jet_grill, "JetDust": jet_dust, "JetGuard": jet_guard, "JetStrong": jet_strong, "DroneEye": drone_eye, "EyeLens": eye_lens, "EyeGrime": eye_grime, "EyeWide": eye_wide,
                     "ArmL": lambda k: arm(k, -1), "ArmR": lambda k: arm(k, 1), "JawL": lambda k: jaw(k, -1), "JawR": lambda k: jaw(k, 1), "JawPebble": jaw_pebble,
                     "DroneCage": drone_cage, "CageLong": cage_long, "CellBig": cell_big, "PilotCard": pilot_card, "DroneSecondEye": second_eye}, 2048,
                    dict(density={"DroneCage": 0.8, "CageLong": 0.7, "EyeLens": 1.6, "PilotCard": 1.6, "JetDust": 0.6}, edge_r=0.003, floor_shade=0.0, ao_distance=0.05)),
}


# --- the whole drone, for looking at ---------------------------------------------------------------------------

def together(k, late=False, out=0.0):
    drone_body(k)
    drone_cover(k)
    for az, el in ((63, 14), (121, 14), (66, 56), (118, 56)):
        p, m = frame_at(az, el, 0.0118)
        with k.at(p, m=m):
            drone_screw(k)
    for n in ("JetFL", "JetFR", "JetBL", "JetBR"):
        with k.at(MOUNTS[n], roll=180.0 if n.endswith("L") else 0.0, pitch=0.0):
            drone_jet(k)
            with k.at((0, 0, 0.112)):
                jet_grill(k)
            if late:
                jet_strong(k)
                jet_guard(k)
    with k.at(MOUNTS["DroneEye"]):
        if late:
            eye_wide(k)
        else:
            drone_eye(k)
            with k.at((0, 0.036, -0.060)):
                eye_lens(k)
    for s, n in ((-1, "ArmL"), (1, "ArmR")):
        with k.at(MOUNTS[n], yaw=s * (62 - 66 * out)):
            arm(k, s)
            with k.at((0, 0, -FORE), yaw=-s * (118 - 128 * out)):
                jaw(k, s)
    with k.at(MOUNTS["DroneCage"]):
        (cage_long if late else drone_cage)(k)
        for i, (x, y, z) in enumerate(((-0.125, -0.135, -0.105), (0.128, -0.130, -0.085), (0.0, -0.128, 0.095))):
            k.blob(("cream_dark", "powder_amber", "steel_mid")[i], (0.235, 0.225, 0.235), (x, y, z), 0.9, 0.9, 22, 14, tint=0.8, name="Stone")
    with k.at(MOUNTS["DroneCell"]):
        (cell_big if late else drone_cell)(k)
        front = 0.1735 if late else 0.1200
        for i in range(4):
            with k.at((-0.057 + i * 0.038, -0.026, front)):
                cell_lamp(k)
        with k.at((0.0, 0.0775, 0.062)):
            drone_latch(k)
    with k.at(MOUNTS["DroneAntenna"]):
        drone_antenna(k)
    if late:
        with k.at(MOUNTS["DroneSecondEye"]):
            second_eye(k)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--together" in args:
        i = args.index("--together")
        path = os.path.join(args[i + 1], "drone_together.png")
        views = "205,24;335,14;90,8;180,70" if "--views" not in args else args[args.index("--views") + 1]
        tile = 620 if "--tile" not in args else int(args[args.index("--tile") + 1])
        K.C.clear_scene()
        which = {"Dron": lambda k: together(k), "DronSonra": lambda k: together(k, True, 1.0)}
        if "--module" in args:
            which = {m: which[m] for m in args[args.index("--module") + 1].split(",")}
        K.draft("drone", which, path, tile, 24, tuple(tuple(float(q) for q in v.split(",")) for v in views.split(";")), 2048, 4)
    else:
        P.KITS.clear()
        P.KITS.update(KITS)
        P.main(args)
