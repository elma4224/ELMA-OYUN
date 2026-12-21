"""The workshop hangar of Jeot Kırıcı as modular .glb kits (Paket 3).

    bash tools/blender/blender.sh tools/blender/build_hangar.py -- [--only NAME] [--out DIR] [--preview DIR]

Inner hangar: 14.40 (x) x 11.52 (z) x 4.80 m (y): 3.20 m straight walls, then a
chamfered vault (2.16 m in, 1.60 m up on both long sides) to a flat ceiling.
Every module sits on the 0.72 m grid. Repeated modules share one mesh and one
baked texture set; a "kit" .glb holds several modules that share one atlas
(their meshes are baked side by side, then moved back to their own pivot).

Kits (assets/models/hangar/):
  hangar_walls.glb     WallPanel, WallPanelInset (0.72 x 3.20 columns), WallUpper
                       (0.72 x 1.60 above 3.20 on the end walls), CornerPost
  hangar_floor.glb     FloorTile, FloorVent (1.44 x 1.44, top at y = 0)
  hangar_ceiling.glb   CeilingPanel, CeilingLight (1.44 x 1.44, face at y = 0),
                       CeilingSlope (left vault slope, 1.44 along z, hangar space)
  hangar_ribs.glb      RibSide (left column + knee + slope, hangar space), RibBeam
  hangar_metal.glb     PipeRun (2.58 m), GantryRail (2.88 m), GantryHanger,
                       GantryBridge, GantryTrolley
  hangar_openings.glb  PanoramaWindow (2.88 wide), PortholeWall (1.44 wide),
                       AlcoveFrame (2.88 opening, 1.44 deep), KioskFrame, MaintenanceHatch
  airlock_door.glb     AirlockDoor (4.32 wide double-leaf door, status light)
  hangar_glass.glb     PanoramaGlass, PortholeGlass (alpha blended)
  floor_lines.glb      FloorLines (painted zone / walkway lines, hangar space)
  space_backdrop.glb   SpaceBackdrop (stars and nebula, emission)
  moon.glb             Moon (r = 1 m, cratered)

Wall modules are built in wall space: x along the wall, y up, +z out of the
wall into the hangar, z = 0 on the panel faces. Godot places and turns them
(scripts/station/hangar.gd). Modules marked "hangar space" keep hangar
coordinates (bench at the origin) and are placed at x = 0 (RibSide, CeilingSlope
mirrored by a 180 degree turn).
"""

from __future__ import annotations

import math
import os
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402
import build_workbench as W  # noqa: E402

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO, "assets", "models", "hangar")

# --- hangar measures (scripts/station/hangar.gd) -----------------------------------------------
GRID = C.GRID                      # 0.72
HALL_W, HALL_D, HALL_H = 14.40, 11.52, 4.80
WALL_H = 3.20
SLOPE_IN = 2.16                    # vault slope: horizontal run
FLAT_HALF = HALL_W / 2 - SLOPE_IN  # 5.04: flat ceiling half width
GAP = 0.004                        # shallow panel seams
BASE_H = 0.12
ROWS = [(0.12, 0.84), (0.84, 1.56), (1.56, 2.28), (2.28, 2.76), (2.86, 3.20)]
STRIPE = (2.76, 2.86)              # terracotta accent band
RIB_T, RIB_D = 0.30, 0.20          # rib thickness along z, depth out of the surfaces
# openings
WIN_W, WIN_H, WIN_R, WIN_CY = 2.40, 1.50, 0.24, 1.70
WIN_FRAME = (2.72, 1.84)
PORT_R, PORT_CY = 0.43, 1.70
ALCOVE_W, ALCOVE_D, ALCOVE_H = 2.88, 1.44, 2.86
DOOR_W, DOOR_OPEN_W, DOOR_OPEN_H = 4.32, 3.36, 2.76

W.KINDS.update({
    "wall": {"c": C.PALETTE["WHITE_PANEL"], "r": 0.86},
    "seam": {"c": C.PALETTE["SEAM"], "r": 0.9},
    "rivet": {"c": C.PALETTE["BOLT_WALL"], "r": 0.5, "m": 0.55},
    "baseboard": {"c": C.PALETTE["BASEBOARD"], "r": 0.8},
    "accent": {"c": C.PALETTE["ORANGE"], "r": 0.8},
    "rib": {"c": C.PALETTE["ANTHRACITE"], "r": 0.72},
    "rib_edge": {"c": C.PALETTE["STEEL_DARK"], "r": 0.66},
    "floor": {"c": C.PALETTE["FLOOR"], "r": 0.86},
    "floor_seam": {"c": "28323f", "r": 0.9},
    "vent": {"c": C.PALETTE["ANTHRACITE"], "r": 0.55, "m": 0.5},
    "vent_dark": {"c": "222830", "r": 0.92},
    "ceil": {"c": "cbc7bf", "r": 0.88},
    "strip_light": {"c": "f0dab8", "r": 0.5, "e": 1.0},
    "housing": {"c": C.PALETTE["ANTHRACITE"], "r": 0.72},
    "pipe": {"c": C.PALETTE["ANTHRACITE"], "r": 0.45, "m": 0.7},
    "clamp": {"c": C.PALETTE["STEEL_DARK"], "r": 0.5, "m": 0.6},
    "rail": {"c": C.PALETTE["ALU"], "r": 0.4, "m": 0.8},
    "cable": {"c": C.PALETTE["CHARCOAL"], "r": 0.6, "m": 0.4},
    "line_cream": {"c": C.PALETTE["WHITE"], "r": 0.72},
    "line_orange": {"c": C.PALETTE["ORANGE"], "r": 0.72},
    "moon": {"c": "a8a49c", "r": 0.92},
})


# --- geometry helpers (Godot axes) ----------------------------------------------------------

S = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # Godot -> Blender


def gmat(m: Matrix) -> Matrix:
    """A Godot-space 4x4 transform as the same transform in Blender space."""
    return S @ m @ S.inverted()


def rot_z(deg: float) -> Matrix:
    """Blender rotation equal to a Godot rotation about +z."""
    return Matrix.Rotation(math.radians(-deg), 4, "Y")


def move(parts, m_godot: Matrix) -> None:
    mb = gmat(m_godot)
    for p in parts:
        p.data.transform(mb)


def box(parts, kind, size, centre, bevel=0.004, segs=2, name="part", rot=None):
    return W.box(parts, kind, size, centre, bevel, segs, name, rot)


def box_x(parts, kind, size, centre, bevel=0.004, segs=2, name="trim"):
    """Box bevelled only on its edges along x: runs that continue into the next
    module (baseboard, accent band) without a notch at the joint."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    bmesh.ops.scale(bm, vec=Vector((sx, sz, sy)), verts=bm.verts)
    bmesh.ops.translate(bm, vec=W.gv(*centre), verts=bm.verts)
    edges = [e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).normalized().x) > 0.99]
    bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segs, affect="EDGES", profile=0.5,
                    clamp_overlap=True)
    o = W._finish(bm, name, kind, 0.0, 0)
    parts.append(o)
    return o


def rivet(parts, x, y, z=0.0, r=0.0075):
    return W.cyl(parts, "rivet", r, r * 0.85, 0.005, (x, y, z + 0.0025), (0, 0, 1), segs=6,
                 bevel=0.0, name="rivet")


def bolt(parts, p, r, h):
    """Wall bolt: a six-sided head with one bevel row (W.hex_bolt has two, 164
    tris; these sit 2-3 m from the eye)."""
    return W.cyl(parts, "bolt", r, r * 0.92, h, (p[0], p[1], p[2] + h / 2), (0, 0, 1), segs=6, bevel=0.0008,
                 bsegs=1, name="bolt")


def prism(parts, kind, pts, z0, z1, bevel=0.01, segs=2, name="prism"):
    """Polygon `pts` (Godot x, y), extruded along Godot z from z0 to z1."""
    bm = bmesh.new()
    front = [bm.verts.new(W.gv(x, y, z1)) for x, y in pts]
    back = [bm.verts.new(W.gv(x, y, z0)) for x, y in pts]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], back[i], back[j], front[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = W._finish(bm, name, kind, bevel, segs)
    parts.append(o)
    return o


def _sdf_rrect(hw, hh, r):
    def f(x, y):
        qx, qy = abs(x) - hw + r, abs(y) - hh + r
        return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r
    return f


def rrect(w, h, r):
    return _sdf_rrect(w / 2, h / 2, min(r, w / 2, h / 2))


def rect(w, h):
    return _sdf_rrect(w / 2, h / 2, 0.0)


def circle(r):
    return _sdf_rrect(r, r, r)


def _hit(sdf, dx, dy):
    lo, hi = 0.0, 20.0
    for _ in range(60):
        mid = (lo + hi) / 2
        if sdf(dx * mid, dy * mid) < 0.0:
            lo = mid
        else:
            hi = mid
    return lo


def arc_angles(w, h, r, k=5):
    """Ray angles through k + 1 points on each rounded corner of a w x h
    rectangle with radius r: a rounded outline needs its points on the arcs,
    the straight sides need none (Paket 4A: rounded rings at ~40 % of the tris)."""
    out = []
    for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        cx, cy = sx * (w / 2 - r), sy * (h / 2 - r)
        for i in range(k + 1):
            t = math.pi / 2 * i / k
            out.append(math.atan2(cy + sy * r * math.sin(t), cx + sx * r * math.cos(t)))
    return out


def loops(shapes, n=96, corners=(), arcs=()):
    """Matching point loops (one per shape, CCW) on rays from the centre; the
    rays also pass through the corners of rectangles listed in `corners` (w, h)
    and along the rounded corners listed in `arcs` (w, h, r[, k])."""
    angles = {round(math.tau * k / n, 9) for k in range(n)}
    for w, h in corners:
        for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
            angles.add(round(math.atan2(sy * h / 2, sx * w / 2) % math.tau, 9))
    for a in arcs:
        for ang in arc_angles(*a):
            angles.add(round(ang % math.tau, 9))
    angles = sorted(angles)
    out = []
    for sdf in shapes:
        out.append([(math.cos(a) * _hit(sdf, math.cos(a), math.sin(a)),
                     math.sin(a) * _hit(sdf, math.cos(a), math.sin(a))) for a in angles])
    return out


def ring(parts, kind, inner, outer, cx, cy, z0, z1, bevel=0.01, corners=(), n=96, name="ring", arcs=()):
    """Plate between two closed outlines (shape functions), z0..z1 thick."""
    li, lo = loops([inner, outer], n, corners, arcs)
    bm = bmesh.new()
    fi = [bm.verts.new(W.gv(cx + x, cy + y, z1)) for x, y in li]
    fo = [bm.verts.new(W.gv(cx + x, cy + y, z1)) for x, y in lo]
    bi = [bm.verts.new(W.gv(cx + x, cy + y, z0)) for x, y in li]
    bo = [bm.verts.new(W.gv(cx + x, cy + y, z0)) for x, y in lo]
    m = len(li)
    for k in range(m):
        j = (k + 1) % m
        bm.faces.new((fi[k], fo[k], fo[j], fi[j]))
        bm.faces.new((bi[j], bo[j], bo[k], bi[k]))
        bm.faces.new((fi[j], bi[j], bi[k], fi[k]))
        bm.faces.new((fo[k], bo[k], bo[j], fo[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = W._finish(bm, name, kind, bevel, 2)
    parts.append(o)
    return o


def plate(parts, kind, shape, cx, cy, z0, z1, bevel=0.008, n=96, name="plate", arcs=()):
    """Solid plate with the outline `shape`, z0..z1 thick."""
    (pts,) = loops([shape], n, (), arcs)
    return prism(parts, kind, [(cx + x, cy + y) for x, y in pts], z0, z1, bevel, 2, name)


# --- wall pieces -----------------------------------------------------------------------------

def panel_cell(parts, x0, x1, y0, y1, rivets=True, inset=False, backing=True):
    """One wall panel (cream greige) in front of a seam backing, with rivets."""
    cx, cy, w, h = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
    box(parts, "wall", (w - GAP, h - GAP, 0.04), (cx, cy, -0.02), 0.006, 2, "Panel")
    if backing:
        box(parts, "seam", (w, h, 0.05), (cx, cy, -0.065), 0.0, 0, "Backing")
    if inset and w > 0.3 and h > 0.3:
        box(parts, "wall", (w - 0.14, h - 0.14, 0.012), (cx, cy, 0.004), 0.004, 2, "Inset")
    if rivets and w > 0.2 and h > 0.2:
        for sx in (-1, 1):
            for sy in (-1, 1):
                rivet(parts, cx + sx * (w / 2 - 0.03), cy + sy * (h / 2 - 0.03))


def wall_strip(parts, x0, x1, inset=False, rows=ROWS, base=True, stripe=True):
    """Columns of 0.72 from x0 to x1: panels, baseboard and the accent band."""
    cols = max(1, int(round((x1 - x0) / GRID)))
    cw = (x1 - x0) / cols
    for c in range(cols):
        a, b = x0 + c * cw, x0 + (c + 1) * cw
        for i, (y0, y1) in enumerate(rows):
            panel_cell(parts, a, b, y0, y1, inset=inset and i in (0, 2))
    run(parts, x0, x1, base, stripe)


def run(parts, x0, x1, base=True, stripe=True):
    if stripe:
        box_x(parts, "accent", (x1 - x0, STRIPE[1] - STRIPE[0], 0.046), (0.5 * (x0 + x1), sum(STRIPE) / 2, -0.017),
              0.004, 2, "Stripe")
        box(parts, "seam", (x1 - x0, STRIPE[1] - STRIPE[0], 0.05), (0.5 * (x0 + x1), sum(STRIPE) / 2, -0.065), 0.0, 0,
            "Backing")
    if base:
        box_x(parts, "baseboard", (x1 - x0, BASE_H, 0.05), (0.5 * (x0 + x1), BASE_H / 2, -0.015), 0.006, 2,
              "Baseboard")


def wall_panel(parts, inset=False):
    wall_strip(parts, -GRID / 2, GRID / 2, inset)


def wall_upper(parts):
    for y0, y1 in ((0.0, 0.8), (0.8, 1.6)):
        panel_cell(parts, -GRID / 2, GRID / 2, y0, y1)


def corner_post(parts):
    box(parts, "rib", (0.2, WALL_H, 0.2), (0, WALL_H / 2, 0), 0.03, 2, "Post")
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(parts, "rib_edge", (0.035, WALL_H - 0.02, 0.035), (sx * 0.088, WALL_H / 2, sz * 0.088), 0.008, 2)
    box(parts, "rib_edge", (0.24, 0.03, 0.24), (0, 0.015, 0), 0.006, 2, "Foot")


# --- floor and ceiling -------------------------------------------------------------------------

def floor_tile(parts):
    box(parts, "floor_seam", (1.44, 0.04, 1.44), (0, -0.026, 0), 0.0, 0, "Backing")
    for i in (-1, 1):
        for j in (-1, 1):
            box(parts, "floor", (GRID - 0.005, 0.03, GRID - 0.005), (i * GRID / 2, -0.015, j * GRID / 2), 0.004, 2,
                "Tile")


def floor_vent(parts):
    box(parts, "floor_seam", (1.44, 0.04, 1.44), (0, -0.026, 0), 0.0, 0, "Backing")
    # frame tiles around a 1.0 x 1.0 grille
    o, i = 0.72 - 0.0025, 0.5
    for a, b, c, d in ((-o, o, i, o), (-o, o, -o, -i), (-o, -i, -i, i), (i, o, -i, i)):
        box(parts, "floor", (b - a, 0.03, d - c), ((a + b) / 2, -0.015, (c + d) / 2), 0.004, 2, "Tile")
    box(parts, "vent", (1.0, 0.02, 0.03), (0, -0.01, -0.485), 0.004, 2)
    box(parts, "vent", (1.0, 0.02, 0.03), (0, -0.01, 0.485), 0.004, 2)
    box(parts, "vent", (0.03, 0.02, 1.0), (-0.485, -0.01, 0), 0.004, 2)
    box(parts, "vent", (0.03, 0.02, 1.0), (0.485, -0.01, 0), 0.004, 2)
    box(parts, "vent_dark", (0.97, 0.02, 0.97), (0, -0.09, 0), 0.0, 0, "Pit")
    for k in range(15):
        z = -0.455 + k * 0.065
        box(parts, "vent", (0.94, 0.04, 0.016), (0, -0.026, z), 0.003, 2, "Slat")


def ceiling_panel(parts):
    box(parts, "seam", (1.44, 0.04, 1.44), (0, 0.065, 0), 0.0, 0, "Backing")
    for i in (-1, 1):
        for j in (-1, 1):
            box(parts, "ceil", (GRID - 0.005, 0.04, GRID - 0.005), (i * GRID / 2, 0.02, j * GRID / 2), 0.005, 2)


def ceiling_light(parts):
    box(parts, "seam", (1.44, 0.04, 1.44), (0, 0.065, 0), 0.0, 0, "Backing")
    for sx in (-1, 1):
        for j in (-1, 1):
            box(parts, "ceil", (0.58 - 0.005, 0.04, GRID - 0.005), (sx * 0.43, 0.02, j * GRID / 2), 0.005, 2)
        box(parts, "housing", (0.02, 0.09, 1.44), (sx * 0.13, 0.045, 0), 0.003, 2, "Channel")
    box(parts, "housing", (0.26, 0.02, 1.44), (0, 0.1, 0), 0.0, 0, "ChannelTop")
    box(parts, "strip_light", (0.22, 0.016, 1.44 - 0.05), (0, 0.045, 0), 0.004, 2, "Diffuser")


def _slope_frame():
    """(origin, along-slope unit, inward normal, angle) of the left vault slope (Godot xy)."""
    o = Vector((-HALL_W / 2, WALL_H))
    d = Vector((SLOPE_IN, HALL_H - WALL_H))
    length = d.length
    d.normalize()
    n = Vector((d.y, -d.x))              # into the hangar (down and right)
    return o, d, n, math.degrees(math.atan2(d.y, d.x)), length


def ceiling_slope(parts):
    o, d, n, ang, length = _slope_frame()
    rot = rot_z(ang)
    k = 3
    seg = length / k
    for i in range(k):
        s = seg * (i + 0.5)
        for j in (-1, 1):
            c = o + d * s - n * 0.02
            box(parts, "ceil", (seg - 0.005, 0.04, GRID - 0.005), (c.x, c.y, j * GRID / 2), 0.005, 2, "Panel", rot)
    c = o + d * (length / 2) - n * 0.065
    box(parts, "seam", (length, 0.05, 1.44), (c.x, c.y, 0), 0.0, 0, "Backing", rot)


# --- ribs ------------------------------------------------------------------------------------------

def _rib_inner():
    o, d, n, ang, length = _slope_frame()
    p = o + n * RIB_D
    x_in = -HALL_W / 2 + RIB_D
    knee = p + d * ((x_in - p.x) / d.x)
    top = p + d * ((HALL_H - RIB_D - p.y) / d.y)
    return knee, top, n


def rib_side(parts):
    knee, top, n = _rib_inner()
    x_end = -FLAT_HALF + GRID          # -4.32: joint with the beam
    pts = [(-HALL_W / 2, 0.0), (-HALL_W / 2 + RIB_D, 0.0), (knee.x, knee.y), (top.x, top.y),
           (x_end, HALL_H - RIB_D), (x_end, HALL_H), (-FLAT_HALF, HALL_H), (-HALL_W / 2, WALL_H)]
    prism(parts, "rib", pts, -RIB_T / 2, RIB_T / 2, 0.02, 2, "Rib")
    xi = -HALL_W / 2 + RIB_D
    for sz in (-1, 1):
        z = sz * (RIB_T / 2 - 0.02)
        box(parts, "rib_edge", (0.012, knee.y - 0.03, 0.03), (xi + 0.006, (knee.y + 0.03) / 2, z), 0.003, 2)
        a = Vector((knee.x, knee.y)) + n * 0.006
        b = Vector((top.x, top.y)) + n * 0.006
        W.bar(parts, "rib_edge", (a.x, a.y, z), (b.x, b.y, z), 0.03, 0.012, 0.003, "flange")
        box(parts, "rib_edge", (x_end - top.x, 0.012, 0.03), ((x_end + top.x) / 2, HALL_H - RIB_D - 0.006, z),
            0.003, 2)
    box(parts, "rib_edge", (0.05, RIB_D + 0.06, RIB_T + 0.04), (x_end, HALL_H - RIB_D / 2, 0), 0.008, 2, "Joint")
    box(parts, "rib_edge", (0.3, 0.025, RIB_T + 0.12), (-HALL_W / 2 + 0.15, 0.0125, 0), 0.006, 2, "BasePlate")
    for sz in (-1, 1):
        for x in (-HALL_W / 2 + 0.24,):
            W.hex_bolt(parts, (x, 0.025, sz * (RIB_T / 2 + 0.03)), (0, 1, 0), 0.012, 0.008)
    for y in (0.5, 1.4, 2.3):
        for sz in (-1, 1):
            W.hex_bolt(parts, (xi, y, sz * 0.07), (1, 0, 0), 0.01, 0.006)


def rib_beam(parts):
    span = 2 * (FLAT_HALF - GRID)
    box(parts, "rib", (span, RIB_D, RIB_T), (0, HALL_H - RIB_D / 2, 0), 0.02, 2, "Beam")
    for sz in (-1, 1):
        box(parts, "rib_edge", (span - 0.04, 0.012, 0.03), (0, HALL_H - RIB_D - 0.006, sz * (RIB_T / 2 - 0.02)),
            0.003, 2)
    for x in (-2.88, -1.44, 0.0, 1.44, 2.88):
        for sz in (-1, 1):
            W.hex_bolt(parts, (x, HALL_H - RIB_D, sz * 0.07), (0, -1, 0), 0.01, 0.006)


# --- pipes and gantry crane ------------------------------------------------------------------

PIPE_LEN = 2 * GRID * 2 - RIB_T    # 2.58: between two ribs 2.88 apart


def pipe_run(parts):
    L = PIPE_LEN
    for r, y, z in ((0.05, 2.98, 0.085), (0.035, 3.12, 0.07), (0.02, 3.045, 0.17)):
        W.cyl(parts, "pipe", r, r, L, (0, y, z), (1, 0, 0), segs=16, bevel=0.002, name="Pipe")
        for sx in (-1, 1):
            W.cyl(parts, "clamp", r + 0.014, r + 0.014, 0.03, (sx * (L / 2 - 0.015), y, z), (1, 0, 0), segs=16,
                  bevel=0.003, name="Flange")
    for x in (-GRID, 0.0, GRID):
        box(parts, "clamp", (0.05, 0.3, 0.014), (x, 3.05, 0.007), 0.003, 2, "Bracket")
        box(parts, "clamp", (0.03, 0.026, 0.2), (x, 3.19, 0.1), 0.003, 2, "Arm")
        for r, y, z in ((0.05, 2.98, 0.085), (0.035, 3.12, 0.07)):
            W.torus(parts, "clamp", r + 0.004, 0.006, (x, y, z), (1, 0, 0), 20, 6, "Strap")


RAIL_Y = 4.30                       # rail top
RAIL_LEN = 4 * GRID                 # 2.88


def gantry_rail(parts):
    box(parts, "rail", (0.16, 0.02, RAIL_LEN - 0.004), (0, RAIL_Y - 0.01, 0), 0.004, 2, "Flange")
    box(parts, "rail", (0.16, 0.02, RAIL_LEN - 0.004), (0, RAIL_Y - 0.15, 0), 0.004, 2, "Flange")
    box(parts, "rail", (0.022, 0.12, RAIL_LEN - 0.004), (0, RAIL_Y - 0.08, 0), 0.003, 2, "Web")


def gantry_hanger(parts):
    box(parts, "clamp", (0.08, HALL_H - RAIL_Y - 0.02, 0.08), (0, (HALL_H + RAIL_Y) / 2, 0), 0.008, 2, "Rod")
    box(parts, "clamp", (0.26, 0.02, 0.26), (0, HALL_H - 0.01, 0), 0.004, 2, "TopPlate")
    box(parts, "clamp", (0.22, 0.04, 0.14), (0, RAIL_Y + 0.02, 0), 0.006, 2, "Saddle")
    for sx in (-1, 1):
        W.hex_bolt(parts, (sx * 0.09, RAIL_Y + 0.04, 0), (0, 1, 0), 0.01, 0.006)


def gantry_bridge(parts):
    x = 3.6
    box(parts, "rib", (2 * x - 0.3, 0.16, 0.22), (0, RAIL_Y + 0.22, 0), 0.012, 2, "Girder")
    box(parts, "rib_edge", (2 * x - 0.3, 0.02, 0.1), (0, RAIL_Y + 0.31, 0), 0.004, 2, "TopRail")
    for sx in (-1, 1):
        box(parts, "rib", (0.26, 0.14, 0.72), (sx * x, RAIL_Y + 0.07, 0), 0.012, 2, "EndTruck")
        box(parts, "accent", (0.27, 0.04, 0.73), (sx * x, RAIL_Y + 0.1, 0), 0.006, 2, "TruckBand")
        for sz in (-1, 1):
            W.cyl(parts, "clamp", 0.045, 0.045, 0.05, (sx * x, RAIL_Y + 0.045, sz * 0.24), (1, 0, 0), 16, 0.004,
                  2, "Wheel")
    for k in (-1, 0, 1):
        box(parts, "accent", (0.5, 0.05, 0.226), (k * 2.2, RAIL_Y + 0.22, 0), 0.004, 2, "Band")


def gantry_trolley(parts):
    top = RAIL_Y + 0.32
    box(parts, "rib", (0.42, 0.13, 0.5), (0, top + 0.065, 0), 0.012, 2, "Trolley")
    for sz in (-1, 1):
        box(parts, "accent", (0.3, 0.06, 0.012), (0, top + 0.07, sz * 0.256), 0.003, 2, "Plate")
    hook_y = 2.9
    for sx in (-1, 1):
        W.cyl(parts, "cable", 0.008, 0.008, RAIL_Y + 0.14 - hook_y - 0.14, (sx * 0.06, (RAIL_Y + 0.14 + hook_y + 0.14) / 2, 0),
              (0, 1, 0), 8, 0.0, 0, "Cable")
    box(parts, "rib", (0.24, 0.28, 0.14), (0, hook_y, 0), 0.02, 2, "HookBlock")
    for sz in (-1, 1):
        box(parts, "accent", (0.18, 0.12, 0.01), (0, hook_y + 0.02, sz * 0.073), 0.003, 2, "Plate")
    W.cyl(parts, "clamp", 0.012, 0.012, 0.1, (0, hook_y - 0.19, 0), (0, 1, 0), 8, 0.002, 2, "Shank")
    W.torus(parts, "clamp", 0.055, 0.014, (0, hook_y - 0.28, 0), (0, 0, 1), 20, 8, "Hook")


# --- openings -----------------------------------------------------------------------------

def backing(parts, x0, x1, y0, y1):
    box(parts, "seam", (x1 - x0, y1 - y0, 0.05), ((x0 + x1) / 2, (y0 + y1) / 2, -0.065), 0.0, 0, "Backing")


def panorama_window(parts):
    hw = 2 * GRID                        # 1.44
    fw, fh = WIN_FRAME
    fy0, fy1 = WIN_CY - fh / 2, WIN_CY + fh / 2
    for c in range(4):
        a, b = -hw + c * GRID, -hw + (c + 1) * GRID
        panel_cell(parts, a, b, 0.12, fy0)
        panel_cell(parts, a, b, fy1, STRIPE[0], rivets=False)
        panel_cell(parts, a, b, STRIPE[1], WALL_H)
    for sx in (-1, 1):
        panel_cell(parts, sx * fw / 2, sx * hw, fy0, fy1, rivets=False) if sx > 0 else \
            panel_cell(parts, -hw, -fw / 2, fy0, fy1, rivets=False)
    run(parts, -hw, hw)
    # rays: few along the straight sides, dense on the rounded corners (Paket 4A)
    win = [(WIN_W, WIN_H, WIN_R, 6)]
    ring(parts, "cream", rrect(WIN_W, WIN_H, WIN_R), rect(fw, fh), 0, WIN_CY, -0.03, 0.07, 0.012, [(fw, fh)], n=8,
         name="Frame", arcs=win)
    ring(parts, "cream", rrect(WIN_W + 0.07, WIN_H + 0.07, WIN_R + 0.035), rrect(fw - 0.1, fh - 0.1, 0.05), 0, WIN_CY,
         0.07, 0.1, 0.01, n=8, name="FrameStep", arcs=[(WIN_W + 0.07, WIN_H + 0.07, WIN_R + 0.035, 5),
                                                      (fw - 0.1, fh - 0.1, 0.05, 2)])
    # the reveal and the glass stop sit deep in the opening: no bevel
    ring(parts, "rib", rrect(WIN_W, WIN_H, WIN_R), rrect(WIN_W + 0.08, WIN_H + 0.08, WIN_R + 0.04), 0, WIN_CY,
         -0.34, -0.03, 0.0, n=8, name="Reveal", arcs=win)
    ring(parts, "rib", rrect(WIN_W - 0.07, WIN_H - 0.07, WIN_R - 0.035), rrect(WIN_W + 0.01, WIN_H + 0.01, WIN_R + 0.005),
         0, WIN_CY, -0.16, -0.11, 0.0, n=8, name="GlassStop", arcs=win)
    for k in range(5):
        x = -1.0 + k * 0.5
        for y in (fy0 + 0.05, fy1 - 0.05):
            bolt(parts, (x, y, 0.07), 0.009, 0.005)


def porthole_wall(parts):
    hw = GRID
    side = 1.36
    py0, py1 = PORT_CY - side / 2, PORT_CY + side / 2
    for c in range(2):
        a, b = -hw + c * GRID, -hw + (c + 1) * GRID
        panel_cell(parts, a, b, 0.12, py0)
        panel_cell(parts, a, b, py1, STRIPE[0], rivets=False)
        panel_cell(parts, a, b, STRIPE[1], WALL_H)
    panel_cell(parts, -hw, -side / 2, py0, py1, rivets=False)
    panel_cell(parts, side / 2, hw, py0, py1, rivets=False)
    run(parts, -hw, hw)
    # 56 rays round the flange (was 96): the silhouette stays round at arm's length
    ring(parts, "wall", circle(PORT_R + 0.01), rect(side - GAP, side - GAP), 0, PORT_CY, -0.04, 0.0, 0.006,
         [(side - GAP, side - GAP)], n=40, name="Plate")
    backing(parts, -side / 2, side / 2, py0, py0 + 0.3)
    ring(parts, "cream", circle(PORT_R), circle(0.62), 0, PORT_CY, -0.02, 0.06, 0.01, n=56, name="Flange")
    ring(parts, "cream", circle(0.47), circle(0.57), 0, PORT_CY, 0.06, 0.09, 0.008, n=56, name="FlangeStep")
    W.torus(parts, "accent", PORT_R + 0.012, 0.016, (0, PORT_CY, 0.065), (0, 0, 1), 48, 6, "Gasket")
    # the tunnel and the glass stop sit deep in the opening: no bevel
    ring(parts, "rib", circle(PORT_R), circle(PORT_R + 0.03), 0, PORT_CY, -0.34, -0.02, 0.0, n=48, name="Tunnel")
    ring(parts, "rib", circle(PORT_R - 0.03), circle(PORT_R + 0.005), 0, PORT_CY, -0.16, -0.11, 0.0, n=48,
         name="GlassStop")
    for k in range(12):
        a = math.tau * (k + 0.5) / 12
        bolt(parts, (0.595 * math.cos(a), PORT_CY + 0.595 * math.sin(a), 0.06), 0.011, 0.006)
    for k in range(4):
        a = math.tau * k / 4 + math.pi / 4
        p0 = (0.5 * math.cos(a), PORT_CY + 0.5 * math.sin(a), 0.105)
        p1 = (0.64 * math.cos(a), PORT_CY + 0.64 * math.sin(a), 0.105)
        W.bar(parts, "rib", p0, p1, 0.03, 0.05, 0.006, "Dog")


def alcove_frame(parts):
    hw = ALCOVE_W / 2
    for c in range(4):
        a, b = -hw + c * GRID, -hw + (c + 1) * GRID
        panel_cell(parts, a, b, ALCOVE_H, WALL_H)
    for sx in (-1, 1):
        box(parts, "rib", (0.1, ALCOVE_H + 0.05, 0.1), (sx * hw, (ALCOVE_H + 0.05) / 2, 0), 0.012, 2, "Jamb")
        box(parts, "accent", (0.104, 0.05, 0.104), (sx * hw, 0.9, 0), 0.006, 2, "JambMark")
    box(parts, "rib", (ALCOVE_W + 0.1, 0.1, 0.1), (0, ALCOVE_H, 0), 0.012, 2, "Head")
    box(parts, "ceil", (ALCOVE_W, 0.04, ALCOVE_D), (0, ALCOVE_H + 0.02, -ALCOVE_D / 2), 0.004, 2, "Soffit")
    box(parts, "housing", (1.5, 0.02, 0.18), (0, ALCOVE_H - 0.005, -0.8), 0.004, 2, "LightHousing")
    box(parts, "strip_light", (1.4, 0.014, 0.12), (0, ALCOVE_H - 0.016, -0.8), 0.004, 2, "LightStrip")


def kiosk_frame(parts):
    w, y0, y1 = 2.16, BASE_H, 2.64
    box(parts, "rib", (w, 0.08, 0.05), (0, y1 - 0.04, 0.025), 0.01, 2, "Top")
    for sx in (-1, 1):
        box(parts, "rib", (0.08, y1 - y0, 0.05), (sx * (w / 2 - 0.04), (y0 + y1) / 2, 0.025), 0.01, 2, "Side")
        box(parts, "accent", (0.2, 0.03, 0.054), (sx * (w / 2 - 0.14), y1 - 0.065, 0.026), 0.004, 2, "Mark")
        box(parts, "accent", (0.03, 0.2, 0.054), (sx * (w / 2 - 0.065), y1 - 0.18, 0.026), 0.004, 2, "Mark")
        for y in (0.4, 1.4, 2.4):
            W.hex_bolt(parts, (sx * (w / 2 - 0.04), y, 0.05), (0, 0, 1), 0.009, 0.005)


def maintenance_hatch(parts):
    cy, w, h = 0.95, 0.9, 1.3
    hatch = [(w, h, 0.1, 4)]
    ring(parts, "cream", rrect(w, h, 0.1), rect(w + 0.16, h + 0.16), 0, cy, -0.02, 0.05, 0.008,
         [(w + 0.16, h + 0.16)], n=8, name="Frame", arcs=hatch)
    plate(parts, "wall", rrect(w - 0.01, h - 0.01, 0.095), 0, cy, -0.03, 0.02, 0.006, n=8, name="Leaf", arcs=hatch)
    ring(parts, "accent", rrect(w + 0.005, h + 0.005, 0.1), rrect(w + 0.04, h + 0.04, 0.115), 0, cy, 0.0, 0.035, 0.004,
         n=8, name="Seal", arcs=hatch)
    box(parts, "rib", (0.05, 0.36, 0.04), (0.3, cy, 0.04), 0.008, 2, "Handle")
    for sy in (-1, 1):
        box(parts, "rib", (0.04, 0.04, 0.03), (0.3, cy + sy * 0.15, 0.02), 0.006, 2)
    box(parts, "rib", (0.5, 0.08, 0.008), (-0.05, cy + 0.45, 0.024), 0.003, 2, "Label")


def airlock_door(parts):
    hw = DOOR_W / 2
    jw = 0.24
    ow = DOOR_OPEN_W / 2
    # surround: wall panels beside the frame and along the top
    for sx in (-1, 1):
        x0, x1 = (ow + jw, hw) if sx > 0 else (-hw, -ow - jw)
        for i, (y0, y1) in enumerate(ROWS[:4]):
            panel_cell(parts, x0, x1, y0, y1, rivets=False)
        run(parts, x0, x1, base=True, stripe=False)
    for c in range(6):
        panel_cell(parts, -hw + c * GRID, -hw + (c + 1) * GRID, STRIPE[1], WALL_H)
    box_x(parts, "accent", (DOOR_W, STRIPE[1] - STRIPE[0], 0.046), (0, sum(STRIPE) / 2, -0.017), 0.004, 2, "Stripe")
    backing(parts, -hw, hw, 0.0, STRIPE[1])
    box(parts, "seam", (DOOR_OPEN_W + 0.1, DOOR_OPEN_H, 0.04), (0, DOOR_OPEN_H / 2, -0.13), 0.0, 0, "DoorBacking")
    # thick chamfered frame
    for sx in (-1, 1):
        box(parts, "cream", (jw, DOOR_OPEN_H + jw, 0.16), (sx * (ow + jw / 2), (DOOR_OPEN_H + jw) / 2, 0.02), 0.03, 2,
            "Jamb")
        box(parts, "accent", (0.03, DOOR_OPEN_H, 0.05), (sx * (ow + 0.012), DOOR_OPEN_H / 2, -0.03), 0.006, 2, "Seal")
        for y in (0.4, 1.2, 2.0):
            W.hex_bolt(parts, (sx * (ow + jw / 2), y, 0.1), (0, 0, 1), 0.012, 0.007)
    box(parts, "cream", (DOOR_OPEN_W + 2 * jw, jw, 0.16), (0, DOOR_OPEN_H + jw / 2, 0.02), 0.03, 2, "Lintel")
    box(parts, "accent", (DOOR_OPEN_W, 0.03, 0.05), (0, DOOR_OPEN_H - 0.012, -0.03), 0.006, 2, "Seal")
    # two leaves, closed
    lw = ow - 0.01
    for sx in (-1, 1):
        cx = sx * (lw / 2 + 0.005)
        box(parts, "cream", (lw, DOOR_OPEN_H - 0.02, 0.06), (cx, DOOR_OPEN_H / 2, -0.06), 0.01, 2, "Leaf")
        for y in (0.55, 1.36, 2.17):
            box(parts, "cream", (lw - 0.26, 0.62, 0.014), (cx, y, -0.024), 0.006, 2, "LeafPlate")
        box(parts, "rib", (0.05, 0.72, 0.05), (sx * 0.2, 1.25, 0.012), 0.012, 2, "Handle")
        for sy in (-1, 1):
            box(parts, "rib", (0.04, 0.04, 0.05), (sx * 0.2, 1.25 + sy * 0.3, -0.012), 0.006, 2)
    box(parts, "accent", (0.03, DOOR_OPEN_H - 0.02, 0.065), (0, DOOR_OPEN_H / 2, -0.055), 0.006, 2, "CentreSeal")
    # opening console on the right jamb (vertical lever)
    cx = ow + jw / 2
    box(parts, "rib", (0.16, 0.7, 0.06), (cx, 1.3, 0.13), 0.012, 2, "Console")
    box(parts, "rib_edge", (0.04, 0.26, 0.05), (cx, 1.36, 0.18), 0.008, 2, "Lever")
    box(parts, "accent", (0.1, 0.03, 0.03), (cx, 1.0, 0.165), 0.004, 2, "ConsoleMark")
    # status light above the door
    box(parts, "rib", (0.4, 0.13, 0.09), (0, DOOR_OPEN_H + jw + 0.075, 0.06), 0.015, 2, "LightHousing")
    box(parts, "led_cyan", (0.28, 0.05, 0.02), (0, DOOR_OPEN_H + jw + 0.075, 0.11), 0.008, 2, "StatusLight")
    # threshold plate
    box(parts, "rib_edge", (DOOR_OPEN_W + 0.2, 0.016, 0.3), (0, 0.008, 0.13), 0.004, 2, "Sill")


# --- floor lines (hangar space) -------------------------------------------------------------

LINE_W = 0.05
ISLAND = (2.0, 1.6)                  # half size of the bench island frame (x, z)
POCKETS_X = (-6.9, -4.7)
POCKETS_Z = (1.8, 3.24, 4.68, 6.12)
THRESHOLD_Z = HALL_D / 2 + 0.72 - 0.42   # in front of the airlock door (hangar z 6.48 - 0.42)


def _line(parts, kind, a, b):
    """Painted strip from (x, z) a to b, axis aligned."""
    (x0, z0), (x1, z1) = a, b
    w = abs(x1 - x0) or LINE_W
    d = abs(z1 - z0) or LINE_W
    box(parts, kind, (w, 0.0025, d), ((x0 + x1) / 2, 0.00175, (z0 + z1) / 2), 0.0, 0, "Line")


def floor_lines(parts):
    hx, hz = ISLAND
    # island frame (cream) with terracotta corners
    _line(parts, "line_cream", (-hx + 0.4, -hz), (hx - 0.4, -hz))
    _line(parts, "line_cream", (-hx + 0.4, hz), (hx - 0.4, hz))
    _line(parts, "line_cream", (-hx, -hz + 0.4), (-hx, hz - 0.4))
    _line(parts, "line_cream", (hx, -hz + 0.4), (hx, hz - 0.4))
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * hx, sz * hz
            _line(parts, "line_orange", (cx - sx * 0.4 + sx * LINE_W / 2, cz), (cx + sx * LINE_W / 2, cz))
            _line(parts, "line_orange", (cx, cz - sz * 0.4), (cx, cz - sz * LINE_W / 2))
    # walkway from the island to the airlock threshold
    for sx in (-1, 1):
        _line(parts, "line_cream", (sx * 1.2, hz + 0.3), (sx * 1.2, THRESHOLD_Z - 0.3))
    # three parking pockets, back left (open toward the room)
    x0, x1 = POCKETS_X
    for z in POCKETS_Z:
        _line(parts, "line_cream", (x0, z), (x1, z))
    _line(parts, "line_orange", (x0, POCKETS_Z[0]), (x0, POCKETS_Z[-1]))
    for z in POCKETS_Z:
        _line(parts, "line_orange", (x1 - 0.3, z + 0.06), (x1, z + 0.06))
    # airlock threshold: one terracotta and one cream line
    _line(parts, "line_orange", (-1.8, THRESHOLD_Z), (1.8, THRESHOLD_Z))
    _line(parts, "line_cream", (-1.8, THRESHOLD_Z - 0.14), (1.8, THRESHOLD_Z - 0.14))


# --- glass, backdrop, moon ---------------------------------------------------------------------

def _flat(parts, kind, shape, cy, z, name):
    (pts,) = loops([shape], 96)
    bm = bmesh.new()
    vs = [bm.verts.new(W.gv(x, cy + y, z)) for x, y in pts]
    f = bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if f.normal.dot(Vector((0, -1, 0))) < 0:            # face Godot +z (into the hangar)
        bmesh.ops.reverse_faces(bm, faces=[f])
    bmesh.ops.triangulate(bm, faces=bm.faces)
    o = W._finish(bm, name, kind, 0.0, 0)
    parts.append(o)
    return o


def build_glass(out_dir):
    W.KINDS["glass"] = {"c": "b9c6d8", "r": 0.1}
    objs = []
    p = []
    _flat(p, "glass", rrect(WIN_W - 0.04, WIN_H - 0.04, WIN_R - 0.02), WIN_CY, -0.135, "PanoramaGlass")
    _flat(p, "glass", circle(PORT_R - 0.01), PORT_CY, -0.135, "PortholeGlass")
    p[1].data.transform(Matrix.Translation((30.0, 0, 0)))
    W.mark_parts(p)
    groups = {"PanoramaGlass": [p[0]], "PortholeGlass": [p[1]]}
    idx = {id(o): i for i, o in enumerate(p)}
    obj = W.join(p, "hangar_glass")
    W.shade(obj, 35)
    C.unwrap_non_overlapping_uv(obj, size=256)
    mat = W.atlas_material(obj, "hangar_glass_mat", 0.5, 0.0, grain=6.0)
    W.bake_set(obj, 256, False, False, ao_strength=0.0)
    objs = W._split_groups(obj, groups, idx)
    for o in objs:
        if o.name.startswith("PortholeGlass"):
            o.data.transform(Matrix.Translation((-30.0, 0, 0)))
    W.strip(objs)
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    C._socket(bsdf, "Alpha").default_value = 0.16
    mat.blend_method = "BLEND"
    if hasattr(mat, "shadow_method"):
        mat.shadow_method = "NONE"
    C.export_glb(os.path.join(out_dir, "hangar_glass.glb"), objs)
    return objs


BACKDROP = (40.0, 20.0, -6.0)        # width, height, bottom (local y); centre x = 0


def backdrop_art(w: int, h: int, squeeze: float):
    """Deep blue space with a soft nebula haze and stars (sRGB, 0..1). Stars are
    drawn squeezed by `squeeze` across so they look round on the wide plane."""
    import numpy as np
    rng = np.random.default_rng(91)
    yy = np.linspace(0.0, 1.0, h)[:, None]
    top, bottom = np.array([0.105, 0.14, 0.215]), np.array([0.07, 0.095, 0.15])
    img = bottom + (top - bottom) * yy[..., None] * np.ones((1, w, 1))

    def value_noise(cells_x, cells_y, seed):
        g = np.random.default_rng(seed).random((cells_y + 2, cells_x + 2))
        xs = np.linspace(0, cells_x, w, endpoint=False)
        ys = np.linspace(0, cells_y, h, endpoint=False)
        x0, y0 = xs.astype(int), ys.astype(int)
        fx, fy = xs - x0, ys - y0
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        a = g[y0][:, x0]
        b = g[y0][:, x0 + 1]
        c = g[y0 + 1][:, x0]
        d = g[y0 + 1][:, x0 + 1]
        top_ = a + (b - a) * fx[None, :]
        bot_ = c + (d - c) * fx[None, :]
        return top_ + (bot_ - top_) * fy[:, None]

    fbm = sum(value_noise(int(3 * 2 ** o), int(3 * 2 ** o / 2) + 1, 10 + o) * 0.5 ** o for o in range(5)) / 1.9375
    band = np.exp(-((yy - 0.58 - 0.12 * np.sin(np.linspace(0, 3.1, w))[None, :]) / 0.2) ** 2)
    haze = np.clip((fbm - 0.42) * 2.2, 0, 1) * band
    violet, teal = np.array([0.27, 0.24, 0.40]), np.array([0.17, 0.33, 0.40])
    mix = value_noise(4, 3, 77)[..., None]
    neb = violet * (1 - mix) + teal * mix
    img = img + (neb - img) * (haze[..., None] * 0.55)
    # stars
    n = 2600
    sx, sy = rng.random(n) * w, rng.random(n) * h
    mag = rng.random(n) ** 3
    tint = rng.choice([[1.0, 0.95, 0.88], [0.9, 0.95, 1.0], [1.0, 1.0, 1.0]], n)
    for x, y, m, t in zip(sx, sy, mag, tint):
        r = 0.7 + 2.2 * m
        x0, x1 = int(max(0, x - r * 3)), int(min(w, x + r * 3 + 1))
        y0, y1 = int(max(0, y - r * 3 * squeeze)), int(min(h, y + r * 3 * squeeze + 1))
        if x1 <= x0 or y1 <= y0:
            continue
        gx = (np.arange(x0, x1) - x) / r
        gy = (np.arange(y0, y1) - y) / (r * squeeze)
        k = np.exp(-(gy[:, None] ** 2 + gx[None, :] ** 2) * 1.6)
        b = 0.35 + 0.55 * m
        img[y0:y1, x0:x1] += (np.array(t) * b - img[y0:y1, x0:x1]) * (k[..., None] * min(1.0, 0.6 + m))
    return np.clip(img, C.ALBEDO_MIN, 0.92)


def _byte_image(name, arr, srgb=True):
    import numpy as np
    h, w = arr.shape[:2]
    img = bpy.data.images.new(name, width=w, height=h, alpha=False)
    img.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    out = np.ones((h, w, 4), dtype=np.float32)
    out[:, :, :3] = arr[::-1, :, :3]             # Blender rows go bottom-up
    img.pixels.foreach_set(out.ravel())
    img.update()
    img.pack()
    return img


def build_backdrop(out_dir):
    import numpy as np
    bw, bh, by = BACKDROP
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    vs = [bm.verts.new(W.gv(x, y, 0.0)) for x, y in ((-bw / 2, by), (bw / 2, by), (bw / 2, by + bh), (-bw / 2, by + bh))]
    f = bm.faces.new(vs)
    for loop, (u, v) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[uv].uv = (u, v)
    if f.normal.dot(Vector((0, -1, 0))) < 0:
        bmesh.ops.reverse_faces(bm, faces=[f])
    me = bpy.data.meshes.new("SpaceBackdrop")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("SpaceBackdrop", me)
    bpy.context.scene.collection.objects.link(obj)
    size = 2048
    art = backdrop_art(size, size, squeeze=bw / bh)
    imgs = {
        "albedo": _byte_image("SpaceBackdrop_albedo", np.full((16, 16, 3), 0.06)),
        "roughness": _byte_image("SpaceBackdrop_roughness", np.full((16, 16, 3), 0.95), srgb=False),
        "normal": _byte_image("SpaceBackdrop_normal", np.tile(np.array([0.5, 0.5, 1.0]), (16, 16, 1)), srgb=False),
        "emission": _byte_image("SpaceBackdrop_emission", art),
    }
    mat = bpy.data.materials.new("space_backdrop")
    mat.use_nodes = True
    C._rebuild_textured(mat, imgs, {"specular": 0.05, "emission_strength": 1.0})
    obj.data.materials.append(mat)
    C.export_glb(os.path.join(out_dir, "space_backdrop.glb"), [obj])
    return [obj]


def build_moon(out_dir):
    import random
    rnd = random.Random(7)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    craters = []
    for _ in range(26):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
        craters.append((d, rnd.uniform(0.12, 0.34), rnd.uniform(0.03, 0.07)))
    for v in bm.verts:
        n = v.co.normalized()
        k = 1.0
        for d, r, depth in craters:
            a = n.angle(d) / r
            if a < 1.0:
                k -= depth * (1 - a * a)
            elif a < 1.45:
                k += depth * 0.35 * math.sin((a - 1.0) / 0.45 * math.pi)
        v.co = n * k
    o = W._finish(bm, "Moon", "moon", 0.0, 0)
    W.mark_parts([o])
    obj = W.join([o], "Moon")
    W.shade(obj, 60)
    C.unwrap_non_overlapping_uv(obj, size=512)
    W.atlas_material(obj, "moon_mat", C.MATTE_SPECULAR, 0.0, grain=9.0)
    W.bake_set(obj, 512, False, False, ao_strength=0.7, ao_distance=0.25, ao_samples=32)
    W.strip([obj])
    C.export_glb(os.path.join(out_dir, "moon.glb"), [obj])
    return [obj]


# --- kits --------------------------------------------------------------------------------------

_SLOPE_OUT = (-(HALL_H - WALL_H), SLOPE_IN, 0.0)      # outward normal of the left slope (unnormalised)
# Faces turned this way can never be seen (backs against the hull, tops above
# the ceiling); with the hidden backings they get a tiny corner of the atlas.
HIDDEN = {
    "WallPanel": [(0, 0, -1)], "WallPanelInset": [(0, 0, -1)], "WallUpper": [(0, 0, -1)],
    "FloorTile": [(0, -1, 0)], "FloorVent": [(0, -1, 0)],
    "CeilingPanel": [(0, 1, 0)], "CeilingLight": [(0, 1, 0)], "CeilingSlope": [_SLOPE_OUT],
    "RibSide": [(-1, 0, 0), (0, 1, 0), _SLOPE_OUT], "RibBeam": [(0, 1, 0)],
    "PanoramaWindow": [(0, 0, -1)], "PortholeWall": [(0, 0, -1)], "AlcoveFrame": [(0, 0, -1), (0, 1, 0)],
    "KioskFrame": [(0, 0, -1)], "MaintenanceHatch": [(0, 0, -1)], "AirlockDoor": [(0, 0, -1)],
    "FloorLines": [(0, -1, 0)], "PipeRun": [(0, 0, -1)],
}
LOW_PARTS = ("Backing", "DoorBacking", "Pit", "ChannelTop")


def shrink_hidden(obj, part_dirs, low, size):
    """Scales the UVs of hidden faces to 4 % (each face becomes its own tiny
    island) and packs the atlas again, so visible faces get the texels."""
    me = obj.data
    part = me.attributes["jk_part"].data
    uv = me.uv_layers.active.data
    for poly in me.polygons:
        pi = part[poly.index].value
        n = poly.normal
        hide = pi in low or any(n.dot(d) > 0.9 for d in part_dirs.get(pi, ()))
        if not hide:
            continue
        li = list(poly.loop_indices)
        c = sum((uv[i].uv for i in li), Vector((0.0, 0.0))) / len(li)
        for i in li:
            uv[i].uv = c + (uv[i].uv - c) * 0.04
    C.select_only([obj])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=C.BAKE_MARGIN_PX / float(size))
    bpy.ops.object.mode_set(mode="OBJECT")

def build_kit(name, modules, size, out_dir, emission=0.0, ao_distance=0.12, grain=40.0):
    """Builds every module (mesh name -> builder(parts)) side by side, bakes one
    atlas for all of them, splits them into named meshes back at their pivots."""
    all_parts, groups, offsets = [], {}, {}
    for i, (mname, fn) in enumerate(modules):
        parts = []
        fn(parts)
        off = Vector((i * 30.0, 0.0, 0.0))
        for p in parts:
            p.data.transform(Matrix.Translation(off))
        groups[mname] = parts
        offsets[mname] = off
        all_parts += parts
    W.mark_parts(all_parts)
    metal = any(p.data.color_attributes["jk_pbr"].data[0].color[1] > 0.0 for p in all_parts)
    idx = {id(p): i for i, p in enumerate(all_parts)}
    part_dirs, low = {}, set()
    for mname, parts in groups.items():
        dirs = [W.gdir(Vector(d).normalized()) for d in HIDDEN.get(mname, ())]
        for p in parts:
            part_dirs[idx[id(p)]] = dirs
            if p.name.split(".")[0] in LOW_PARTS:
                low.add(idx[id(p)])
    obj = W.join(all_parts, name)
    W.shade(obj, 35)
    C.unwrap_non_overlapping_uv(obj, size=size)
    shrink_hidden(obj, part_dirs, low, size)
    W.atlas_material(obj, f"{name}_mat", C.MATTE_SPECULAR, emission, grain=grain)
    W.bake_set(obj, size, emission > 0.0, metal, ao_strength=0.5, ao_distance=ao_distance, ao_samples=24)
    objs = W._split_groups(obj, groups, idx)
    for o in objs:
        o.data.transform(Matrix.Translation(-offsets[o.name]))
    W.strip(objs)
    C.export_glb(os.path.join(out_dir, f"{name}.glb"), objs)
    return objs


def build_walls(out_dir):
    return build_kit("hangar_walls", [
        ("WallPanel", lambda p: wall_panel(p, False)),
        ("WallPanelInset", lambda p: wall_panel(p, True)),
        ("WallUpper", wall_upper),
        ("CornerPost", corner_post),
    ], 2048, out_dir)


def build_floor(out_dir):
    return build_kit("hangar_floor", [("FloorTile", floor_tile), ("FloorVent", floor_vent)], 2048, out_dir,
                     ao_distance=0.05, grain=60.0)


def build_ceiling(out_dir):
    return build_kit("hangar_ceiling", [
        ("CeilingPanel", ceiling_panel), ("CeilingLight", ceiling_light), ("CeilingSlope", ceiling_slope),
    ], 1024, out_dir, emission=1.0)


def build_ribs(out_dir):
    return build_kit("hangar_ribs", [("RibSide", rib_side), ("RibBeam", rib_beam)], 1024, out_dir, ao_distance=0.2)


def build_metal(out_dir):
    return build_kit("hangar_metal", [
        ("PipeRun", pipe_run), ("GantryRail", gantry_rail), ("GantryHanger", gantry_hanger),
        ("GantryBridge", gantry_bridge), ("GantryTrolley", gantry_trolley),
    ], 1024, out_dir, ao_distance=0.08)


def build_openings(out_dir):
    return build_kit("hangar_openings", [
        ("PanoramaWindow", panorama_window), ("PortholeWall", porthole_wall), ("AlcoveFrame", alcove_frame),
        ("KioskFrame", kiosk_frame), ("MaintenanceHatch", maintenance_hatch),
    ], 2048, out_dir, emission=1.0)


def build_door(out_dir):
    return build_kit("airlock_door", [("AirlockDoor", airlock_door)], 2048, out_dir, emission=1.0)


def build_lines(out_dir):
    return build_kit("floor_lines", [("FloorLines", floor_lines)], 512, out_dir, ao_distance=0.0, grain=30.0)


ASSETS = {
    "hangar_walls": build_walls,
    "hangar_floor": build_floor,
    "hangar_ceiling": build_ceiling,
    "hangar_ribs": build_ribs,
    "hangar_metal": build_metal,
    "hangar_openings": build_openings,
    "airlock_door": build_door,
    "hangar_glass": build_glass,
    "floor_lines": build_lines,
    "space_backdrop": build_backdrop,
    "moon": build_moon,
}


def main(argv) -> int:
    only = argv[argv.index("--only") + 1].split(",") if "--only" in argv else None
    out = argv[argv.index("--out") + 1] if "--out" in argv else OUT_DIR
    preview = argv[argv.index("--preview") + 1] if "--preview" in argv else None
    for name, build in ASSETS.items():
        if only and name not in only:
            continue
        C.clear_scene()
        objs = build(out)
        info = {"asset": name, "tris": {o.name: W.tri_count(o) for o in objs},
                "textures": sorted({f"{n.image.size[0]}px" for o in objs for m in o.data.materials
                                    for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image})}
        print("ASSET", info, flush=True)
        if preview:
            os.makedirs(preview, exist_ok=True)
            C.render_preview(os.path.join(preview, f"{name}.png"), objs, size=420, samples=16)
    return 0


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    sys.exit(main(args))
