"""Eklips from outside, as the drone sees it: a stubby boat with a navy belly,
cream sides and chunky frames round the windows.

    bash tools/blender/blender.sh tools/blender/build_hull.py -- [--only hull_front,hull_body,hull_rooms]
        [--draft folder] [--module HullFront] [--views "205,12;150,30"] [--together --draft folder]

    hull_front    the face with the windows of the hall and the two hatches of
                  the drone, one out and one in, the flaps of both
    hull_body     sides, belly, roof with what stands on it, the stern with the
                  two dead engines
    hull_rooms    one shell for every way the windows of a room can stand, the
                  plain roof and the one round the dome, the sleeve between two
                  rooms

All pieces are in the space of what they wrap: hall pieces in hangar space
(the window wall at z -5.04, floor at y 0), room pieces in room space (the
window wall at z -2.52). Outside is what one sees: the insides stay open.
"""

import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_hangar as H  # noqa: E402
import build_hangar_props as P  # noqa: E402
import build_rooms as M  # noqa: E402
import kit as K  # noqa: E402
from build_hangar_props import X, Y, Z  # noqa: E402
from kit import CREAM, INK, ORANGE  # noqa: E402

TAU = math.tau
OUT = (0, 0, -1)
BIG = 0.022                                      # bevel of a plate out here
HATCH = (-3.6, -1.46, 1.72, 1.20)                # x, y, width, height of the drone's way out (scripts/station/ship_hull.gd)
ENTRY_X = -0.84                                  # its way back in stands beside it, as big and as high

K.W.KINDS.update({
    "soot": {"c": "4a4440", "r": 0.95},
    "hull_dark": {"c": "2f3845", "r": 0.9},
})

# --- shapes ---------------------------------------------------------------------------------------


def rounded(pts, r, n=7, step=0.72):
    """A convex outline with round corners as [(x, y, nx, ny)], counter-clockwise,
    the straight sides cut into pieces no longer than `step`."""
    out = []
    m = len(pts)
    for i in range(m):
        a, b, c = Vector(pts[i - 1]), Vector(pts[i]), Vector(pts[(i + 1) % m])
        u, v = (a - b).normalized(), (c - b).normalized()
        half = math.acos(max(-1.0, min(1.0, u.dot(v)))) / 2.0
        d = r / math.tan(half)
        o = b + (u + v).normalized() * (r / math.sin(half))
        s, e = b + u * d - o, b + v * d - o
        a0 = math.atan2(s.y, s.x)
        turn = math.atan2(s.x * e.y - s.y * e.x, s.dot(e))
        for j in range(n + 1):
            t = a0 + turn * j / n
            out.append((o.x + math.cos(t) * r, o.y + math.sin(t) * r, math.cos(t), math.sin(t)))
    full = []
    for p, q in zip(out, out[1:] + out[:1]):
        full.append(p)
        gap = math.hypot(q[0] - p[0], q[1] - p[1])
        cuts = int(math.ceil(gap / step))
        if gap > step * 1.05:
            for j in range(1, cuts):
                t = j / cuts
                full.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, p[2], p[3]))
    return full


def inset(outline, d):
    return [(x - nx * d, y - ny * d) for x, y, nx, ny in outline]


def clip(poly, shape):
    """The part of a polygon inside a convex, counter-clockwise shape."""
    out = list(poly)
    for a, b in zip(shape, shape[1:] + shape[:1]):
        if not out:
            break
        side = lambda p: (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])  # noqa: B023,E731
        src, out = out, []
        for p, q in zip(src, src[1:] + src[:1]):
            sp, sq = side(p), side(q)
            if sp >= 0:
                out.append(p)
            if (sp >= 0) != (sq >= 0):
                t = sp / (sp - sq)
                out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    clean = []
    for p in out:
        if not clean or math.dist(p, clean[-1]) > 0.004:
            clean.append(p)
    if len(clean) > 1 and math.dist(clean[0], clean[-1]) <= 0.004:
        clean.pop()
    return clean


def area(p):
    return 0.5 * abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, p[1:] + p[:1])))


def rect(x0, x1, y0, y1, r=0.05):
    return [(x + (x0 + x1) / 2.0, y + (y0 + y1) / 2.0) for x, y in K.rr_pts(x1 - x0, y1 - y0, r, 3)]


def plate(k, kind, poly, z, shape=None, t=0.05, tint=1.0, name="Plate", bevel=BIG, small=0.01):
    """An armour plate in a wall that looks to -z, cut where the wall ends."""
    p = clip(poly, shape) if shape else poly
    if len(p) < 3 or area(p) < small:
        return None
    return k.prism(kind, p, z, z + t, "z", bevel=bevel, segs=2, tint=tint, name=name, angle=40)


def _ray(shape, a):
    """How far the outline of a rounded box (w, h, r) is from its middle."""
    w, h, r = shape
    dx, dy = math.cos(a), math.sin(a)
    lo, hi = 0.0, math.hypot(w, h)
    for _ in range(40):
        m = (lo + hi) / 2.0
        qx, qy = abs(dx * m) - w / 2 + r, abs(dy * m) - h / 2 + r
        d = math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r
        lo, hi = (m, hi) if d < 0 else (lo, m)
    return lo


def frame(k, kind, inner, outer, cx, cy, z0, z1, bevel=0.012, name="Frame", tint=1.0, n=40):
    """A flat ring between two rounded boxes (w, h, r), z0 .. z1 deep."""
    rays = {TAU * i / n for i in range(n)}
    for w, h, r in (inner, outer):
        for sx in (-1, 1):
            for sy in (-1, 1):
                for j in range(6 if r > 0.02 else 1):
                    t = math.pi / 2 * (j / 5.0 if r > 0.02 else 0.5)
                    px, py = (w / 2 - r + r * math.cos(t)) * sx, (h / 2 - r + r * math.sin(t)) * sy
                    rays.add(math.atan2(py, px) % TAU)
    rays = sorted(rays)
    keep = [a for i, a in enumerate(rays) if i == 0 or a - rays[i - 1] > 1e-3]
    bm = bmesh.new()
    loops = []
    for shape, z in ((inner, z0), (outer, z0), (outer, z1), (inner, z1)):
        loops.append([bm.verts.new((cx + math.cos(a) * _ray(shape, a), cy + math.sin(a) * _ray(shape, a), z)) for a in keep])
    m = len(keep)
    for a, b in zip(loops, loops[1:] + loops[:1]):
        for i in range(m):
            j = (i + 1) % m
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return k.add(bm, kind, name, bevel, 2, tint=tint, angle=40)


def band(k, kind, outline, rings, lo, hi, tint=1.0, name="Skin", grow=0.0):
    """Skin over the rings [(inset, z)] of a body, only where the outline's y is
    between lo and hi."""
    m = len(outline)
    bm = bmesh.new()
    rows = []
    for d, z in rings:
        rows.append([bm.verts.new((x - nx * (d - grow), y - ny * (d - grow), z)) for x, y, nx, ny in outline])
    for a, b in zip(rows, rows[1:]):
        for i in range(m):
            j = (i + 1) % m
            mid = (outline[i][1] + outline[j][1]) / 2.0
            if lo <= mid <= hi:
                bm.faces.new((a[i], a[j], b[j], b[i]))
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    if not bm.faces:
        bm.free()
        return None
    for f in bm.faces:                                               # everything looks outward
        f.normal_update()
        c = f.calc_center_median()
        o = min(outline, key=lambda p: (p[0] - c.x) ** 2 + (p[1] - c.y) ** 2)
        if f.normal.x * o[2] + f.normal.y * o[3] + (f.normal.z * (1 if c.z > 0 else -1)) * 0.6 < 0:
            f.normal_flip()
    return k.add(bm, kind, name, 0.0, tint=tint)


def window(k, cx, cy=H.WIN_CY, z=0.0, eyebrow=True):
    """The frame round a panorama window, as thick as a ship can wear it."""
    w, h, r = H.WIN_W + 0.07, H.WIN_H + 0.07, H.WIN_R + 0.03
    frame(k, "navy", (w, h, r), (w + 0.36, h + 0.36, r + 0.16), cx, cy, z + 0.09, z - 0.20, 0.035, "Frame", n=36)
    frame(k, "orange", (w + 0.01, h + 0.01, r), (w + 0.10, h + 0.10, r + 0.04), cx, cy, z - 0.17, z - 0.225, 0.012, "Trim", n=36)
    for i in range(16):
        a = TAU * (i + 0.5) / 16
        s = (_ray((w + 0.23, h + 0.23, r + 0.09), a))
        k.bolt((cx + math.cos(a) * s, cy + math.sin(a) * s, z - 0.198), OUT, 0.026, 0.018)
    if eyebrow:
        k.prism("cream", K.fillet([(-0.10, 0.0, 0.02), (0.02, 0.0, 0.0), (0.02, 0.30, 0.0), (-0.12, 0.13, 0.05)]), -1.30, 1.30, "x", (cx, cy + h / 2 + 0.17, z), 0.018, 2, name="Eyebrow")


def porthole(k, cx, cy=H.PORT_CY, z=0.0):
    r = H.PORT_R + 0.012
    k.lathe("navy", [(r, -0.09), (r, 0.18, 0.03), (r + 0.17, 0.18, 0.05), (r + 0.19, 0.0, 0.02), (r + 0.19, -0.09), (r, -0.09)], (cx, cy, z), OUT, 64, k=4, name="Frame")
    k.torus("orange", r + 0.020, 0.024, (cx, cy, z - 0.182), OUT, 64, 8)
    for i in range(10):
        a = TAU * (i + 0.5) / 10
        k.bolt((cx + math.cos(a) * (r + 0.110), cy + math.sin(a) * (r + 0.110), z - 0.178), OUT, 0.026, 0.018)


def lamp(k, x, y, z, r=0.10, up=0.0):
    n = Vector((0, up, -1)).normalized()
    k.lathe("slate", [(0, -0.02), (r * 1.25, -0.02, 0.01), (r * 1.2, 0.06, 0.02), (r * 0.92, 0.10, 0.015), (r * 0.82, 0.05), (0, 0.04)], (x, y, z), tuple(n), 30, k=3, name="Lamp")
    k.lathe("glow_warm", [(r * 0.82, 0.045), (r * 0.7, 0.075, 0.02), (0, 0.092)], (x, y, z), tuple(n), 28, k=3, name="Bulb")


def rail(k, pts, r=0.022):
    k.tube("orange", pts, r, 12, 6, name="Rail")


# --- the hall ----------------------------------------------------------------------------------------

FACE = -5.43                                     # the front plates' outside
ROUND = 0.80                                     # how far the edges of the front and the stern roll back
SPAN = (-4.63, 7.55)                             # straight part of the sides
SHAPE = [(-7.75, -1.55), (-6.05, -3.20), (6.05, -3.20), (7.75, -1.55), (7.75, 3.10), (5.35, 5.45), (-5.35, 5.45), (-7.75, 3.10)]
BELLY = -0.62                                    # below this it is navy
BELT = -0.10


def outline():
    return rounded(SHAPE, 1.0)


def _front_rings(z0, sign, n=6):
    return [(ROUND * (1.0 - math.cos(math.pi / 2 * i / n)), z0 + sign * ROUND * math.sin(math.pi / 2 * i / n)) for i in range(n + 1)]


def drone_hatch(k, hx, z, edge, x0, x1, ring, words, inward):
    """A lit tunnel into the belly, the plate round it from x0 to x1, and over
    it a board that says which way it is meant."""
    _, hy, hw, hh = HATCH
    top, bottom = BELLY - 0.02, -2.42
    # the plate is cut in four so that no face has a hole in it
    w2, h2 = hw / 2 + 0.26, hh / 2 + 0.26
    plate(k, "navy", rect(x0, hx - w2 + 0.10, bottom, top), z, edge, tint=0.95)
    plate(k, "navy", rect(hx + w2 - 0.10, x1, bottom, top), z, edge, tint=0.95)
    plate(k, "navy", rect(hx - w2 + 0.12, hx + w2 - 0.12, hy + h2 - 0.10, top), z, edge, tint=0.95, small=0.0)
    plate(k, "navy", rect(hx - w2 + 0.12, hx + w2 - 0.12, bottom, hy - h2 + 0.10), z, edge, tint=0.95, small=0.0)
    frame(k, "cream", (hw + 0.02, hh + 0.02, 0.24), (hw + 0.40, hh + 0.40, 0.40), hx, hy, z + 0.10, z - 0.16, 0.030, "HatchFrame", n=36)
    frame(k, "orange", (hw + 0.03, hh + 0.03, 0.24), (hw + 0.13, hh + 0.13, 0.29), hx, hy, z - 0.13, z - 0.185, 0.012, "Trim", n=36)
    for i in range(18):                                               # the ring of lights
        a = TAU * (i + 0.5) / 18
        s = _ray((hw + 0.27, hh + 0.27, 0.34), a)
        k.lathe(ring if i % 3 else "glow_warm", [(0.030, 0.0), (0.028, 0.016, 0.008), (0, 0.022)], (hx + math.cos(a) * s, hy + math.sin(a) * s, z - 0.158), OUT, 18, k=2, name="Bulb")
    # a tunnel with three lit ribs and a door at its end
    tw, th = hw + 0.06, hh + 0.06
    for i, (z0, z1) in enumerate(((z + 0.09, z + 0.62), (z + 0.66, z + 1.14), (z + 1.18, z + 1.66))):
        frame(k, "hull_dark", (tw, th, 0.25), (tw + 0.10, th + 0.10, 0.28), hx, hy, z0, z1, 0.0, "Tunnel", n=28)
        frame(k, "glow_warm", (tw - 0.02, th - 0.02, 0.24), (tw + 0.06, th + 0.06, 0.27), hx, hy, z1, z1 + 0.04, 0.0, "Rib", n=28)
    k.rbox("slate", (tw + 0.1, th + 0.1, 0.05), (hx, hy, z + 1.75), r=0.2, axis="z", bevel=0.01, name="Door")
    for s in (-1, 1):
        k.rbox("cream_dark", (0.74, th - 0.18, 0.04), (hx + s * 0.40, hy, z + 1.715), r=0.05, axis="z", bevel=0.012, name="Door")
        k.decal(k.sheet.draw(260, 64, K.hazard()), (0.66, 0.16), (hx + s * 0.40, hy - 0.40, z + 1.6948), OUT, Y, "cream_dark")
    for s in (-1, 1):
        k.box("orange", (0.05, 0.05, 1.50), (hx + s * 0.36, hy - hh / 2 + 0.05, z + 0.86), 0.008, 2, name="Track")
    # the board over it, on two brackets, with a lamp at each end
    y = 0.20
    paint, ink = ("orange", CREAM) if inward else ("navy", CREAM)
    with k.at((hx, y, z), pitch=-6):
        k.rbox(paint, (2.44, 0.46, 0.05), (0, 0, -0.075), r=0.09, axis="z", bevel=0.016, segs=3, name="Board")
        k.rbox("cream", (2.52, 0.54, 0.03), (0, 0, -0.048), r=0.12, axis="z", bevel=0.010, name="Rim")
        k.decal(k.sheet.draw(860, 190, K.stencil(words, ink)), (1.62, 0.358), (-0.26, 0, -0.1002), OUT, Y, paint)
        k.decal(k.sheet.draw(210, 190, way_sign(inward)), (0.40, 0.362), (0.90, 0, -0.1002), OUT, Y, paint)
        for s in (-1, 1):
            k.bolt((s * 1.14, 0.15, -0.100), OUT, 0.020, 0.012)
            k.bolt((s * 1.14, -0.15, -0.100), OUT, 0.020, 0.012)
            k.box("slate", (0.10, 0.34, 0.08), (s * 0.80, 0, -0.01), 0.012, 2, name="Bracket")


def way_sign(inward):
    """A hatch and an arrow: into it, or out of it. The arrow points down, to
    the hatch under the board, or up and away from it."""
    def fn(d, w, h, im):
        def p(x, y):
            return (w * (1.0 - x), h * y)                             # seen from outside
        col, lw = CREAM, max(3, int(w * 0.085))
        d.line([p(0.18, 0.56), p(0.18, 0.92), p(0.82, 0.92), p(0.82, 0.56)], fill=col, width=lw, joint="curve")
        tip, tail = (0.74, 0.08) if inward else (0.06, 0.70)
        back = tip + (-0.30 if inward else 0.30)
        d.line([p(0.5, tail), p(0.5, (tip + back) / 2)], fill=col, width=lw)
        d.polygon([p(0.5, tip), p(0.24, back), p(0.76, back)], fill=col)
    return fn


def hull_front(k):
    o = outline()
    rings = _front_rings(SPAN[0], -1.0) + [(ROUND + 0.07, FACE + 0.002), (ROUND + 0.07, FACE + 0.12)]
    band(k, "navy", o, rings, -9.0, BELLY)
    band(k, "slate", o, rings, BELLY, BELT, grow=-0.02)
    band(k, "cream", o, rings, BELT, 9.0)
    edge = inset(o, ROUND + 0.075)
    z = FACE
    # dark sheets behind the grooves
    for y, h, w in ((-0.58, 0.16, 13.74), (-0.08, 0.14, 13.74), (0.50, 0.14, 13.74), (2.90, 0.14, 13.70), (3.44, 0.14, 13.00)):
        k.box("hull_dark", (w, h, 0.05), (0, y, z + 0.075), 0.0, 1, name="Back")
    for x, y0, y1 in ((-5.76, 0.5, 3.4), (-2.89, 0.5, 4.55), (-2.89, -0.7, -0.1), (-1.43, 0.5, 3.4), (1.43, 0.5, 3.4), (2.89, -0.7, 4.55), (4.33, -0.1, 3.4), (-5.04, -2.5, 0.5), (-2.18, -2.5, 0.5), (0.5, -2.5, 0.5), (3.2, -2.5, -0.6)):
        k.box("hull_dark", (0.14, y1 - y0, 0.05), (x, (y0 + y1) / 2, z + 0.078), 0.0, 1, name="Back")
    # belly: the drone's two hatches and three plates
    for x0, x1 in ((-7.4, -5.06), (0.52, 3.18), (3.22, 7.4)):
        plate(k, "navy", rect(x0, x1, -2.9, BELLY - 0.02), z, edge, tint=0.93 if x0 == 3.22 else 1.0)
    drone_hatch(k, HATCH[0], z, edge, -5.02, -2.20, "glow_yellow", "DRON ÇIKIŞI", False)
    drone_hatch(k, ENTRY_X, z, edge, -2.16, 0.48, "glow_green", "DRON GİRİŞİ", True)
    # belt: slate with an orange line and small lamps
    for x0, x1 in ((-7.4, -2.90), (-2.86, 2.86), (2.90, 7.4)):
        plate(k, "slate", rect(x0, x1, BELLY + 0.02, BELT - 0.02, 0.04), z, edge, t=0.05)
    k.tube("orange", [(-6.72, BELT - 0.24, z - 0.012), (6.72, BELT - 0.24, z - 0.012)], 0.042, 12, 1, smooth=False, name="Line")
    for x in (-6.2, -1.9, 1.9, 6.2):
        lamp(k, x, BELT - 0.24, z - 0.03, 0.075)
    # below, beside and above the windows
    for x0, x1 in ((-7.4, -5.06), (-5.02, -2.20), (-2.16, 0.48), (0.52, 2.88), (2.92, 4.31), (4.35, 7.4)):
        plate(k, "cream", rect(x0, x1, BELT + 0.02, 0.48), z, edge, tint=0.985)
    for c in (-4.32, 0.0):
        frame(k, "cream", (H.WIN_W + 0.30, H.WIN_H + 0.30, 0.36), (2.84, 2.36, 0.05), c, H.WIN_CY, z, z + 0.05, BIG, "Plate", n=36)
        window(k, c, z=z)
    frame(k, "cream", (H.PORT_R * 2 + 0.30, H.PORT_R * 2 + 0.30, H.PORT_R + 0.149), (1.40, 1.40, 0.05), 3.60, H.PORT_CY, z, z + 0.05, BIG, "Plate", n=48)
    porthole(k, 3.60, z=z)
    plate(k, "cream", rect(2.90, 4.30, 0.52, 0.98), z, edge)
    plate(k, "cream", rect(2.90, 4.30, 2.42, 2.88), z, edge)
    plate(k, "cream", rect(-7.4, -5.78, 0.52, 2.88), z, edge)
    plate(k, "cream", rect(-2.86, -1.45, 0.52, 2.88), z, edge)
    plate(k, "cream", rect(1.45, 2.86, 0.52, 2.88), z, edge, tint=0.985)
    plate(k, "cream", rect(4.35, 7.4, 0.52, 2.88), z, edge)
    for x0, x1 in ((-7.4, -2.91), (-2.87, 2.87), (2.91, 7.4)):
        plate(k, "orange", rect(x0, x1, 2.92, 3.42), z, edge)            # the ship's stripe
        plate(k, "cream", rect(x0, x1, 3.46, 5.2), z, edge)
    # the name, the badge, a number
    k.decal(k.sheet.draw(1100, 300, K.stencil("EKLİPS", INK)), (3.10, 0.845), (0, 4.02, z), OUT, Y, "cream")
    k.decal(k.sheet.draw(520, 520, K.eclipse(INK)), (0.96, 0.96), (5.28, 1.78, z), OUT, Y, "cream")
    k.decal(k.sheet.draw(300, 200, K.stencil("15", ORANGE)), (0.84, 0.56), (-4.55, 4.02, z), OUT, Y, "cream")
    # what a ship collects: a patch, an air grille, a filler cap, rails to hold on to
    with k.at((2.10, 2.05, z), roll=-5):
        k.rbox("cream_dark", (0.74, 0.62, 0.03), (0, 0, -0.012), r=0.05, axis="z", bevel=0.010, name="Patch")
        for x in (-0.30, 0.0, 0.30):
            for y in (-0.24, 0.24):
                k.bolt((x, y, -0.027), OUT, 0.022, 0.014)
    k.rbox("slate", (1.02, 0.44, 0.05), (4.50, 4.02, z - 0.012), r=0.05, axis="z", bevel=0.014, name="Vent")
    for i in range(5):
        k.rbox("hull_dark", (0.88, 0.044, 0.03), (4.50, 3.86 + i * 0.08, z - 0.032), r=0.018, axis="z", bevel=0.004)
    k.lathe("orange", [(0, 0), (0.17, 0, 0.02), (0.16, 0.05, 0.02), (0.06, 0.06, 0.01), (0, 0.06)], (-2.14, 0.90, z), OUT, 36, k=3, name="Cap")
    k.rbox("navy", (0.22, 0.05, 0.05), (-2.14, 0.90, z - 0.07), r=0.02, axis="z", bevel=0.01)
    rail(k, [(-2.52, 1.34, z + 0.01), (-2.52, 1.36, z - 0.13), (-2.52, 2.50, z - 0.13), (-2.52, 2.52, z + 0.01)])
    rail(k, [(-1.78, 1.34, z + 0.01), (-1.78, 1.36, z - 0.13), (-1.78, 2.50, z - 0.13), (-1.78, 2.52, z + 0.01)])
    rail(k, [(0.74, -1.56, z + 0.01), (0.78, -1.56, z - 0.13), (2.92, -1.56, z - 0.13), (2.96, -1.56, z + 0.01)])
    for x in (-3.6, 3.6):
        lamp(k, x, 3.17, z - 0.02, 0.13, -0.35)


def hull_flap(k, number="1"):
    """Shuts a hatch; its hinge is the origin (bottom edge), it falls outward."""
    w, h = HATCH[2] - 0.02, HATCH[3] - 0.02
    k.rbox("cream", (w, h, 0.08), (0, h / 2 + 0.01, 0.0), r=0.22, axis="z", bevel=0.020, segs=3, name="Flap")
    k.rbox("cream_dark", (w - 0.26, h - 0.26, 0.03), (0, h / 2 + 0.01, -0.045), r=0.14, axis="z", bevel=0.010, name="Panel")
    k.rbox("slate", (w - 0.16, h - 0.16, 0.03), (0, h / 2 + 0.01, 0.046), r=0.16, axis="z", bevel=0.008, name="Inside")
    k.decal(k.sheet.draw(330, 330, K.stencil(number, INK)), (0.44, 0.44), (0, h / 2 + 0.05, -0.0602), OUT, Y, "cream_dark")
    for s in (-1, 1):
        k.decal(k.sheet.draw(260, 90, K.hazard()), (0.34, 0.118), (s * 0.50, 0.24, -0.0602), OUT, Y, "cream_dark")
        k.lathe("steel_mid", [(0, -0.12), (0.040, -0.12, 0.006), (0.040, 0.12, 0.006), (0, 0.12)], (s * 0.55, 0.0, 0.0), X, 20, k=2, name="Hinge")
        k.tube("steel_soft", [(s * 0.70, 0.95, 0.07), (s * 0.70, 0.45, 0.16)], 0.018, 10, 1, smooth=False, name="Strut")


def hull_body(k):
    o = outline()
    # four hoops hold the skin together; between them it lies a little deeper
    cuts = [SPAN[0], -1.62, 1.42, 4.46, SPAN[1]]
    for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
        zs = [a, a + 0.13, a + 0.16]
        n = 3
        inner = [a + 0.16 + (b - a - 0.32) * j / n for j in range(n + 1)]
        rings = [(0.0, a), (0.0, a + 0.13)] + [(0.035, z) for z in inner] + [(0.0, b - 0.13), (0.0, b)]
        t = (1.0, 0.985, 1.0, 0.985)[i]
        band(k, "navy", o, rings, -9.0, BELLY, t)
        band(k, "slate", o, rings, BELLY, BELT, t, grow=-0.02)
        band(k, "cream", o, rings, BELT, 9.0, t)
        del zs
    for z in cuts[1:-1]:
        band(k, "orange", o, [(0.02, z - 0.11), (-0.045, z - 0.09), (-0.060, z - 0.05), (-0.060, z + 0.05), (-0.045, z + 0.09), (0.02, z + 0.11)], BELT, 9.0, name="Hoop")
        band(k, "steel_mid", o, [(0.02, z - 0.11), (-0.045, z - 0.09), (-0.060, z - 0.05), (-0.060, z + 0.05), (-0.045, z + 0.09), (0.02, z + 0.11)], -9.0, BELT, name="Hoop")
    for s in (-1, 1):
        k.tube("orange", [(s * 7.735, BELT - 0.24, SPAN[0] - 0.1), (s * 7.735, BELT - 0.24, 7.6)], 0.042, 12, 1, smooth=False, name="Line")
    # stern
    rings = _front_rings(SPAN[1], 1.0) + [(ROUND + 0.07, SPAN[1] + ROUND), (ROUND + 0.07, SPAN[1] + ROUND - 0.12)]
    band(k, "navy", o, rings, -9.0, BELLY)
    band(k, "slate", o, rings, BELLY, BELT, grow=-0.02)
    band(k, "cream", o, rings, BELT, 9.0)
    edge = inset(o, ROUND + 0.075)
    z = SPAN[1] + ROUND
    k.prism("hull_dark", inset(o, ROUND + 0.08), z - 0.11, z - 0.07, "z", bevel=0.0, name="Back")
    for x0, x1 in ((-7.4, -2.62), (-2.58, 2.58), (2.62, 7.4)):
        plate(k, "navy", rect(x0, x1, -2.9, BELLY - 0.02), z - 0.05, edge, tint=0.97)
        plate(k, "slate", rect(x0, x1, BELLY + 0.02, BELT - 0.02, 0.04), z - 0.05, edge)
        plate(k, "cream", rect(x0, x1, BELT + 0.02, 2.88), z - 0.05, edge)
        plate(k, "orange", rect(x0, x1, 2.92, 3.42), z - 0.05, edge)
        plate(k, "cream", rect(x0, x1, 3.46, 5.2), z - 0.05, edge, tint=0.985)
    # the ring visitors dock at
    k.lathe("navy", [(1.45, -0.05), (1.45, 0.42, 0.05), (1.90, 0.42, 0.08), (2.02, -0.05, 0.02), (1.45, -0.05)], (0, 1.55, z), Z, 72, k=4, name="Dock")
    k.torus("orange", 1.52, 0.045, (0, 1.55, z + 0.42), Z, 72, 8)
    k.cyl("slate", 1.47, 1.47, 0.06, (0, 1.55, z + 0.06), Z, 64, 0.0, name="Shut")
    for i in range(12):
        a = TAU * (i + 0.5) / 12
        k.bolt((math.cos(a) * 1.72, 1.55 + math.sin(a) * 1.72, z + 0.42), Z, 0.045, 0.03)
    k.box("orange", (0.08, 2.8, 0.03), (0, 1.55, z + 0.10), 0.01, 2)
    # two engines that say nothing
    for s in (-1, 1):
        with k.at((s * 4.70, 1.05, z)):
            k.lathe("slate", [(0, -0.08), (1.35, -0.08, 0.03), (1.30, 0.22, 0.08), (0.95, 0.40, 0.10), (0, 0.40)], (0, 0, 0), Z, 60, k=4, name="Mount")
            k.lathe("cream", [(0.86, 0.36), (1.02, 0.42, 0.06), (1.16, 0.90, 0.10), (1.42, 1.62, 0.05), (1.34, 1.64, 0.03), (1.05, 0.90, 0.10), (0.80, 0.50, 0.05), (0.0, 0.48)], (0, 0, 0), Z, 72, k=5, name="Bell")
            k.torus("orange", 1.385, 0.060, (0, 0, 1.62), Z, 72, 9)
            for t in (0.62, 0.98):
                k.torus("slate", 1.10 + (t - 0.62) * 0.42, 0.035, (0, 0, t), Z, 64, 7)
            k.lathe("soot", [(0.78, 0.505), (0.40, 0.52, 0.05), (0.30, 0.80, 0.08), (0.0, 0.90)], (0, 0, 0), Z, 40, k=3, name="Core")
    # roof: hatch, mast with a dish, pipes, rungs up the side
    y = 5.45
    for zc in (-3.05, 0.0, 2.95, 5.9):
        for x in (-3.0, 0.0, 3.0):
            k.rbox("cream_soft", (2.6, 0.06, 2.3 if zc != 5.9 else 1.9), (x, y - 0.02, zc), r=0.10, bevel=0.022, name="RoofPlate", tint=0.985 if (x == 0) != (zc > 2) else 1.0)
    k.lathe("navy", [(0, 0), (0.62, 0, 0.02), (0.58, 0.16, 0.05), (0, 0.20)], (3.0, y + 0.02, -3.05), Y, 44, k=4, name="Lid")
    k.wheel((3.0, y + 0.30, -3.05), 0.17, 0.05, (0, 1, 0), "orange", "steel_mid")
    k.lathe("slate", [(0, 0), (0.34, 0, 0.02), (0.20, 0.12, 0.05), (0.075, 0.22, 0.05), (0.065, 1.65, 0.01), (0, 1.65)], (-3.1, y, 0.1), Y, 32, k=4, name="Mast")
    with k.at((-3.1, y + 1.72, 0.1), yaw=28, pitch=34):
        k.lathe("cream", [(0, 0.16), (0.24, 0.13, 0.03), (0.66, -0.06, 0.05), (0.92, -0.34, 0.03), (0.88, -0.37), (0.62, -0.13), (0.22, 0.05), (0, 0.07)], (0, 0, 0), Z, 60, k=4, name="Dish")
        k.torus("orange", 0.905, 0.034, (0, 0, -0.35), Z, 60, 8)
        for i in range(3):
            a = TAU * i / 3 + 0.4
            k.tube("steel_soft", [(math.cos(a) * 0.62, math.sin(a) * 0.62, -0.10), (0, 0, -0.74)], 0.018, 8, 1, smooth=False)
        k.lathe("orange", [(0, -0.09), (0.08, -0.09, 0.015), (0.09, 0.05, 0.02), (0, 0.10)], (0, 0, -0.74), Z, 26, k=3)
    for x, h, r in ((0.7, 0.85, 0.15), (1.25, 0.60, 0.12), (-0.2, 0.42, 0.20)):
        k.lathe("slate", [(0, 0), (r * 1.3, 0, 0.01), (r, 0.10, 0.03), (r, h, 0.01), (0, h)], (x, y, 2.95), Y, 26, k=3, name="Pipe")
        k.lathe("cream", [(0, h + 0.05), (r * 1.35, h + 0.05, 0.02), (r * 0.9, h + 0.18, 0.04), (0, h + 0.21)], (x, y, 2.95), Y, 26, k=3, name="Cowl")
    k.tube("steel_soft", [(3.4, y, 3.0), (3.4, y + 1.5, 3.0), (3.42, y + 2.9, 3.0)], 0.030, 9, 4, name="Aerial", rfn=lambda t: 1.0 - 0.7 * t)
    k.blob("orange", (0.11, 0.11, 0.11), (3.42, y + 2.92, 3.0), 1, 1, 16, 10)
    for zc in (-0.4, 3.2):
        rail(k, [(-4.9, y - 0.02, zc - 0.9), (-4.9, y + 0.16, zc - 0.86), (-4.9, y + 0.16, zc + 0.86), (-4.9, y - 0.02, zc + 0.9)], 0.030)
        rail(k, [(4.9, y - 0.02, zc - 0.9), (4.9, y + 0.16, zc - 0.86), (4.9, y + 0.16, zc + 0.86), (4.9, y - 0.02, zc + 0.9)], 0.030)
    # tanks under the belly
    for s in (-1, 1):
        k.blob("cream_dark", (1.5, 1.25, 5.4), (s * 2.6, -3.25, 1.6), 0.55, 0.55, 40, 18, name="Tank")
        for zc in (-0.1, 3.3):
            k.tube("orange", [(s * 2.6 - 0.77, -3.0, zc), (s * 2.6 - 0.80, -3.35, zc), (s * 2.6 - 0.45, -3.89, zc), (s * 2.6, -3.93, zc), (s * 2.6 + 0.45, -3.89, zc), (s * 2.6 + 0.80, -3.35, zc), (s * 2.6 + 0.77, -3.0, zc)], 0.050, 9, 5, name="Strap")
    # two lamps that look back at whoever comes to dock
    for s in (-1, 1):
        k.lathe("slate", [(0, -0.02), (0.18, -0.02, 0.01), (0.17, 0.09, 0.03), (0.12, 0.13, 0.02), (0, 0.10)], (s * 2.35, 3.62, z - 0.02), Z, 30, k=3)
        k.lathe("glow_warm", [(0.12, 0.10), (0.10, 0.14, 0.03), (0, 0.16)], (s * 2.35, 3.62, z - 0.02), Z, 28, k=3, name="Bulb")


def hull_tape(k):
    """What the player hung before the two engines after the crash: a rope across
    each bell and a board on it."""
    for s in (-1, 1):
        with k.at((s * 4.70, 1.05, SPAN[1] + ROUND)):
            for a in ((0.62, 3.76) if s < 0 else (0.9, 4.04)):
                c, q = math.cos(a), math.sin(a)
                k.tube("cloth_orange", [(c * 1.33, q * 1.33, 1.665), (0, 0, 1.70), (-c * 1.33, -q * 1.33, 1.665)], 0.016, 6, 1, smooth=False, name="Rope")
            with k.at((0, -0.10, 1.715), roll=-6 * s):
                k.rbox("cream", (0.92, 0.40, 0.02), (0, 0, 0), r=0.04, axis="z", bevel=0.005, name="Board")
                k.decal(k.sheet.draw(420, 170, engine_board("DURUYOR" if s < 0 else "BU DA")), (0.88, 0.356), (0, 0, 0.0102), Z, Y, "cream", r=0.03)


def hull_panes(k):
    """Dark panes for the windows of the hall: the film flies the hull without
    the hall behind it."""
    z = FACE + 0.14
    for c in (-4.32, 0.0):
        k.rbox("screen_off", (H.WIN_W + 0.12, H.WIN_H + 0.12, 0.02), (c, H.WIN_CY, z), r=H.WIN_R + 0.04, axis="z", bevel=0.0, name="Pane")
    k.lathe("screen_off", [(0, 0.0), (H.PORT_R + 0.04, 0.0), (H.PORT_R + 0.04, 0.02), (0, 0.02)], (3.60, H.PORT_CY, z), OUT, 40, k=2, name="Pane")


def engine_board(text):
    def fn(d, w, h, im):
        d.rectangle((0, 0, w, h), fill=CREAM)
        K.text_fit(d, (w * 0.08, h * 0.10, w * 0.92, h * 0.90), text, "PatrickHand-Regular", INK, "mm")
    return fn


# --- the rooms -------------------------------------------------------------------------------------------

RW, RIN, ROUT = 3.93, 2.86, -2.91                # half width; how far it reaches in and out
RTOP, RLOW = 3.78, -0.95
RROUND = 0.42


def _room_outline():
    """The shell from above, the window side left open: (x, z, nx, nz)."""
    pts = [(-RW, ROUT), (RW, ROUT), (RW, RIN), (-RW, RIN)]
    return rounded(pts, 0.55, 6, 0.80)


def _wrap(k, kind, o, rows, front, tint=1.0, name="Skin"):
    """Skin round a room: rows of (inset, y). `front`: also over the straight
    part of the window side."""
    m = len(o)
    bm = bmesh.new()
    vs = [[bm.verts.new((x - nx * d, y, z - nz * d)) for x, z, nx, nz in o] for d, y in rows]
    for a, b in zip(vs, vs[1:]):
        for i in range(m):
            j = (i + 1) % m
            if not front and o[i][3] < -0.999 and o[j][3] < -0.999:
                continue
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
            f.normal_update()
            nx, nz = o[i][2] + o[j][2], o[i][3] + o[j][3]
            up = 1.0 if (a[i].co.y + b[i].co.y) / 2 > 1.4 else -1.0
            if f.normal.x * nx + f.normal.z * nz + f.normal.y * up * 0.8 < 0:
                f.normal_flip()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    return k.add(bm, kind, name, 0.0, tint=tint)


def room_shell(windows, badge=None):
    def fn(k):
        o = _room_outline()
        z = ROUT
        arc = [(RROUND * (1 - math.cos(math.pi / 2 * i / 5)), RROUND * math.sin(math.pi / 2 * i / 5)) for i in range(6)]
        # belly with its rolled edge, belt, sides, shoulder
        _wrap(k, "navy", o, [(RROUND + 0.35, RLOW)] + [(d, RLOW + RROUND - y) for d, y in reversed(arc)] + [(0.0, -0.36)], True)
        _wrap(k, "slate", o, [(0.02, -0.36), (0.02, -0.02)], True)
        _wrap(k, "cream", o, [(0.0, -0.02), (0.0, 0.9), (0.0, 1.9), (0.0, 2.92)], False)
        _wrap(k, "cream", o, [(0.0, 2.92), (0.0, RTOP - RROUND)] + [(d, RTOP - RROUND + y) for d, y in arc[1:]] + [(RROUND + 0.30, RTOP + 0.002)], True)
        ring = [(x + nx * 0.004, -0.19, zz + nz * 0.004) for x, zz, nx, nz in o]
        k.tube("orange", ring, 0.038, 10, 1, True, smooth=False, name="Line")
        for y in (0.92, 2.94):                                           # shallow hoops
            pts = [(x + nx * 0.0, y, zz + nz * 0.0) for x, zz, nx, nz in o if not (nz < -0.999)]
            start = next(i for i, p in enumerate(o) if p[3] >= -0.999 and o[i - 1][3] < -0.999)
            run = [o[(start + i) % len(o)] for i in range(len(o))]
            run = [p for p in run if p[3] >= -0.999]
            k.tube("cream_dark", [(x, y, zz) for x, zz, nx, nz in run], 0.026, 8, 1, smooth=False, name="Seam")
            del pts
        # the window side
        flat = RW - 0.55
        for y in (0.50, 2.90):
            k.box("hull_dark", (2 * flat, 0.12, 0.05), (0, y, z + 0.075), 0.0, 1, name="Back")
        spans, x = [], -flat - 0.01
        for kind, c in windows:
            half = 1.43 if kind == "pano" else 0.71
            if c - half - x > 0.06:
                spans.append((x, c - half - 0.01))
            x = c + half + 0.01
        spans.append((x, flat + 0.01))
        for x0, x1 in spans:
            if x1 - x0 > 0.06:
                plate(k, "cream", rect(x0, x1, 0.52, 2.88), z, None)
        seams = [s[0] for s in spans] + [s[1] for s in spans]
        for x in seams:
            if abs(x) < flat - 0.1:
                k.box("hull_dark", (0.12, 2.5, 0.05), (x, 1.7, z + 0.078), 0.0, 1, name="Back")
        n = 5
        for i in range(n):
            w = (2 * flat + 0.02) / n
            plate(k, "cream", rect(-flat - 0.01 + i * w + 0.012, -flat - 0.01 + (i + 1) * w - 0.012, 0.0, 0.48), z, None, tint=0.985 if i % 2 else 1.0)
        for i in range(3):
            w = (2 * flat + 0.02) / 3
            plate(k, "orange", rect(-flat - 0.01 + i * w + 0.012, -flat - 0.01 + (i + 1) * w - 0.012, 2.92, 3.30, 0.03), z - 0.012, None)
        for kind, c in windows:
            if kind == "pano":
                frame(k, "cream", (H.WIN_W + 0.30, H.WIN_H + 0.30, 0.36), (2.84, 2.36, 0.05), c, H.WIN_CY, z, z + 0.05, BIG, "Plate", n=32)
                window(k, c, z=z)
            else:
                frame(k, "cream", (H.PORT_R * 2 + 0.30, H.PORT_R * 2 + 0.30, H.PORT_R + 0.149), (1.40, 1.40, 0.05), c, H.PORT_CY, z, z + 0.05, BIG, "Plate", n=40)
                plate(k, "cream", rect(c - 0.70, c + 0.70, 0.52, 0.98), z)
                plate(k, "cream", rect(c - 0.70, c + 0.70, 2.42, 2.88), z)
                porthole(k, c, z=z)
        if badge:
            badge(k, z)
        for s in (-1, 1):
            lamp(k, s * 2.95, 3.12, z - 0.035, 0.085, -0.3)
            rail(k, [(s * RW, 1.18, 1.35), (s * (RW + 0.12), 1.18, 1.38), (s * (RW + 0.12), 1.18, 2.02), (s * RW, 1.18, 2.05)], 0.020)
    return fn


def _badge_dron(k, z):
    k.decal(k.sheet.draw(420, 420, K.eclipse(INK)), (1.02, 1.02), (0, 1.92, z), OUT, Y, "cream")
    k.decal(k.sheet.draw(560, 130, K.stencil("EKLİPS", INK)), (1.34, 0.311), (0, 1.02, z), OUT, Y, "cream")


def room_roof(k):
    """Flat lid with a skylight box and pipes."""
    for i in range(3):
        for j in range(2):
            k.rbox("cream_soft", (2.18, 0.07, 2.12), (-2.24 + i * 2.24, RTOP + 0.005, -1.10 + j * 2.18), r=0.10, bevel=0.024, name="RoofPlate", tint=0.985 if (i + j) % 2 else 1.0)
    k.rbox("hull_dark", (6.9, 0.04, 4.6), (0, RTOP - 0.03, -0.02), r=0.2, bevel=0.0, name="Back")
    k.rbox("navy", (1.10, 0.24, 0.80), (-1.9, RTOP + 0.14, 0.9), r=0.10, bevel=0.035, name="Box")
    for i in range(5):
        k.rbox("hull_dark", (0.86, 0.02, 0.05), (-1.9, RTOP + 0.262, 0.66 + i * 0.12), r=0.02, bevel=0.004)
    for x, h in ((1.7, 0.55), (2.1, 0.38)):
        k.lathe("slate", [(0, 0), (0.15, 0, 0.01), (0.11, 0.09, 0.03), (0.11, h, 0.01), (0, h)], (x, RTOP + 0.03, 1.2), Y, 24, k=3, name="Pipe")
        k.lathe("cream", [(0, h + 0.05), (0.16, h + 0.05, 0.02), (0.10, h + 0.15, 0.03), (0, h + 0.17)], (x, RTOP + 0.03, 1.2), Y, 24, k=3, name="Cowl")
    rail(k, [(0.7, RTOP + 0.02, -1.5), (0.72, RTOP + 0.18, -1.5), (2.38, RTOP + 0.18, -1.5), (2.4, RTOP + 0.02, -1.5)], 0.026)


def room_roof_dome(k):
    """The lid with the round opening of the dome."""
    hw, hd, R = 3.36, 2.42, M.DOME_R + 0.14
    corner = math.atan2(hd, hw)

    def rim(a):
        c, s = math.cos(a), math.sin(a)
        t = min(hw / max(abs(c), 1e-6), hd / max(abs(s), 1e-6))
        return (c * t, s * t)
    for i in range(24):
        a0, a1 = TAU * i / 24, TAU * (i + 1) / 24
        pts = [(R * math.cos(a0 + (a1 - a0) * j / 4), R * math.sin(a0 + (a1 - a0) * j / 4)) for j in range(5)] + [rim(a1)]
        pts += [rim(c) for c in (corner, math.pi - corner, math.pi + corner, TAU - corner) if a0 + 1e-6 < c < a1 - 1e-6]
        k.prism("cream_soft", pts + [rim(a0)], RTOP - 0.04, RTOP + 0.035, "y", bevel=0.004, segs=1, name="RoofPlate", tint=1.0 if i % 4 < 2 else 0.985)
    k.lathe("navy", [(R - 0.02, RTOP - 0.30), (R - 0.02, RTOP + 0.10, 0.03), (R + 0.24, RTOP + 0.10, 0.05), (R + 0.28, RTOP - 0.02), (R - 0.02, RTOP - 0.30)], (0, 0, 0), Y, 96, k=4, name="Collar")
    k.torus("orange", R + 0.03, 0.035, (0, RTOP + 0.105, 0), Y, 96, 8)
    for i in range(24):
        a = TAU * (i + 0.5) / 24
        k.bolt((math.cos(a) * (R + 0.15), RTOP + 0.10, math.sin(a) * (R + 0.15)), Y, 0.028, 0.018)


def dock_sleeve(k):
    """Bellows between two doorways: origin on the floor between them, the way
    runs along z."""
    w, h = 2.30, 3.10
    for i in range(5):
        z = -0.28 + i * 0.14
        frame(k, "rubber" if i % 2 == 0 else "slate", (w - 0.30, h - 0.30, 0.30), (w + (0.10 if i % 2 == 0 else 0.0), h + (0.10 if i % 2 == 0 else 0.0), 0.36), 0, 1.36, z - 0.07, z + 0.07, 0.020, "Fold", n=28)


def _layouts():
    return {"RoomPano": room_shell([("pano", 0.0)]), "RoomTwin": room_shell([("pano", -1.44), ("pano", 1.44)]),
            "RoomPort": room_shell([("port", -2.16), ("port", 2.16)], _badge_dron)}


KITS = {
    "hull_front": ({"HullFront": hull_front, "HullFlap": hull_flap, "HullGate": lambda k: hull_flap(k, "2")}, 2048, dict(density={"HullFlap": 1.6, "HullGate": 1.6}, edge_r=0.014, edge=0.20, floor_shade=0.0, ao_distance=0.45, grain=18.0, height=3.0)),
    "hull_body": ({"HullBody": hull_body, "HullTape": hull_tape, "HullPanes": hull_panes}, 2048, dict(edge_r=0.014, edge=0.20, floor_shade=0.0, ao_distance=0.5, grain=14.0, height=3.0)),
    "hull_rooms": (dict(_layouts(), **{"RoomRoof": room_roof, "RoomRoofDome": room_roof_dome, "DockSleeve": dock_sleeve}), 2048, dict(edge_r=0.014, edge=0.20, floor_shade=0.0, ao_distance=0.45, grain=16.0, height=3.0)),
}


def together(k):
    """Draft only: the hall with two rooms."""
    hull_front(k)
    hull_body(k)
    with k.at((HATCH[0], HATCH[1] - HATCH[3] / 2, FACE), pitch=-95):
        hull_flap(k)
    for x, fn, roof in ((11.88, "RoomTwin", room_roof_dome), (-11.88, "RoomPort", room_roof)):
        with k.at((x, 0, -2.16)):
            _layouts()[fn](k)
            roof(k)
        with k.at((math.copysign(7.85, x), 0, -3.6), yaw=90):
            dock_sleeve(k)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--out" not in args and "--draft" not in args:
        args += ["--out", os.path.join(K.REPO, "assets", "models", "ship")]
    P.KITS.clear()
    P.KITS.update({"hull_together": ({"Ship": together}, 2048, {})} if "--together" in args else KITS)
    P.main([a for a in args if a != "--together"])
