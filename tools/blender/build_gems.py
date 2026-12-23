"""The twelve later minerals of Jeot Kırıcı as .glb files.

    bash tools/blender/blender.sh tools/blender/build_gems.py -- [--only fluorite,pyrite] [--draft DIR] [--out DIR] [--preview DIR]

fluorite, pyrite, selenite, agate, opal, emerald, tourmaline, bismuth, olivine,
crocoite, diamond and zuvanite (the one that is only found here: it comes from
Zuva itself). Built like the first eight (build_minerals.py: horizontal radius
R0, base on z = 0, `<id>_crystal` + `<id>_host` or one `<id>_stone`, each baked
to its own set, joined into one mesh) and with the same broken twin.

Two vertex layers feed the materials: `grad` (0 at the root, 1 at the tip, or
the way from the middle of a face to its edge) and `local` (what a pattern has
to follow; every builder below says what it puts there).
--draft renders the unbaked specimens, three views each; --preview the baked
ones with their broken twins.
"""

from __future__ import annotations

import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402
import build_minerals as M  # noqa: E402
from build_minerals import Tree, lump, new_object, prism, rock, rough_around, shade  # noqa: E402

MM = 0.001
TAU = math.tau

# colours (sRGB hex); nothing pure white, black or neon
LOOK = {
    "fluorite": {"host": "8d8a80"},
    "pyrite": {"host": "4a4d55"},
    "selenite": {"host": "9c8a6c"},
    "opal": {"host": "6a4a36"},
    "emerald": {"host": "bfb6a2"},
    "tourmaline": {"host": "b3a894"},
    "bismuth": {"host": "77747c"},
    "crocoite": {"host": "5c4433"},
    "diamond": {"host": "51606a"},
    "zuvanite": {"host": "3d3946"},
}
M.LOOK.update(LOOK)


# --- shapes --------------------------------------------------------------------------------

def shaft(bm, grad, local, foot, axis, section, stations, turn=0.0, cap="flat", rng=None, watermelon=False):
    """A crystal column. `section`: corners (a, b) round its axis; `stations`:
    [(distance, scale or (scale a, scale b), grad, twist)]. `local` holds
    (cos, sin) of the way round and the distance along it; on a `watermelon`
    cap its z is -1 - (the way from the middle to the rim)."""
    axis, u, v = M._frame(axis)
    n = len(section)
    if rng is not None:
        section = [(a * rng.uniform(0.94, 1.06), b * rng.uniform(0.94, 1.06)) for a, b in section]
    way = [0.0]
    for i in range(n):
        p, q = section[i], section[(i + 1) % n]
        way.append(way[-1] + math.hypot(q[0] - p[0], q[1] - p[1]))
    rings = []

    def ring(dist, scale, g, twist, z=None):
        sa, sb = scale if isinstance(scale, tuple) else (scale, scale)
        c, s = math.cos(turn + twist), math.sin(turn + twist)
        out = []
        for i, (a, b) in enumerate(section):
            x, y = a * sa, b * sb
            vert = bm.verts.new(foot + axis * dist + u * (x * c - y * s) + v * (x * s + y * c))
            vert[grad] = g
            phi = TAU * way[i] / way[-1]
            vert[local] = Vector((math.cos(phi), math.sin(phi), dist if z is None else z))
            out.append(vert)
        return out

    for st in stations:
        rings.append(ring(*st))
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    if cap == "point":
        d, _s, g, _t = stations[-1]
        apex = bm.verts.new(foot + axis * (d + (d - stations[-2][0]) * 0.55))
        apex[grad] = g
        apex[local] = Vector((0, 0, d))
        for i in range(n):
            bm.faces.new((rings[-1][i], rings[-1][(i + 1) % n], apex))
    elif watermelon:
        d, s, g, t = stations[-1]
        rim = ring(d, s, g, t, -2.0)
        mid = bm.verts.new(foot + axis * (d + 0.0006))
        mid[grad] = g
        mid[local] = Vector((0, 0, -1.0))
        for i in range(n):
            bm.faces.new((rim[i], rim[(i + 1) % n], mid))
    else:
        bm.faces.new(list(rings[-1]))


def cube(bm, grad, local, centre, edge, turn, cut=3, plate=0.0, rng=None):
    """A cube crystal. grad: 0 in the middle of a face, 1 on its edges;
    `local`: (u, v, which pair of faces) for growth lines. `plate` > 0 lays a
    second, smaller growth step of that height on some of the faces."""
    h = edge / 2.0
    faces = []
    for ax in range(3):
        for s in (-1.0, 1.0):
            faces.append((ax, s, h, 1.0, 0.0, 0.0))
            if plate > 0.0 and rng.random() < 0.6:
                k = rng.uniform(0.42, 0.7)
                faces.append((ax, s, h + plate, k, rng.uniform(-1, 1) * (0.92 - k), rng.uniform(-1, 1) * (0.92 - k)))
    for ax, s, out, k, du, dv in faces:
        ua, va = (ax + 1) % 3, (ax + 2) % 3
        raised = k < 1.0
        m = 1 if raised else cut
        grid = []
        for i in range(m + 1):
            row = []
            for j in range(m + 1):
                fu, fv = -1.0 + 2.0 * i / m, -1.0 + 2.0 * j / m
                p = Vector((0, 0, 0))
                p[ax] = s * out
                p[ua] = (fu * k + du) * h
                p[va] = (fv * k + dv) * h
                vert = bm.verts.new(centre + turn @ p)
                vert[grad] = max(abs(p[ua]), abs(p[va])) / h
                vert[local] = Vector((p[ua] / h, p[va] / h, float(ax)))
                row.append(vert)
            grid.append(row)
        for i in range(m):
            for j in range(m):
                q = [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
                bm.faces.new(q if s > 0 else list(reversed(q)))
        if raised:                                       # the step's little walls
            rim = [grid[0][0], grid[1][0], grid[1][1], grid[0][1]]
            low = []
            for r in rim:
                d = turn.inverted() @ (r.co - centre)
                d[ax] = s * (h - 0.0002)
                vert = bm.verts.new(centre + turn @ d)
                vert[grad] = r[grad]
                vert[local] = r[local]
                low.append(vert)
            for i in range(4):
                j = (i + 1) % 4
                bm.faces.new((low[i], low[j], rim[j], rim[i]) if s > 0 else (rim[i], rim[j], low[j], low[i]))


def hopper(bm, grad, local, centre, edge, turn, steps, wall, deep, rng):
    """A bismuth hopper: a cube whose faces go down in square steps. grad: how
    deep a step lies (0 - 1); `local`: (u, v, step)."""
    h = edge / 2.0
    for ax in range(3):
        for s in (-1.0, 1.0):
            if ax == 2 and s < 0:
                continue
            ua, va = (ax + 1) % 3, (ax + 2) % 3
            cu, cv = rng.uniform(-0.12, 0.12) * h, rng.uniform(-0.12, 0.12) * h

            def ring(half, depth, k, g, corner=(cu, cv)):
                out = []
                f = 1.0 - half / h
                for fu, fv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = Vector((0, 0, 0))
                    p[ax] = s * (h - depth)
                    p[ua] = fu * half + corner[0] * f
                    p[va] = fv * half + corner[1] * f
                    vert = bm.verts.new(centre + turn @ p)
                    vert[grad] = g
                    vert[local] = Vector((p[ua] / h, p[va] / h, float(k)))
                    out.append(vert)
                return out

            def band(a, b):
                for i in range(4):
                    j = (i + 1) % 4
                    q = (a[i], a[j], b[j], b[i])
                    bm.faces.new(q if s > 0 else tuple(reversed(q)))

            half, depth = h, 0.0
            for k in range(steps):
                g = k / float(steps)
                inner = half - wall * rng.uniform(0.8, 1.2)
                if inner < wall:
                    break
                band(ring(half, depth, k, g), ring(inner, depth, k, g))
                down = depth + deep * rng.uniform(0.75, 1.25)
                band(ring(inner, depth, k, g + 0.06), ring(inner, down, k, g + 0.14))
                half, depth = inner, down
            floor = ring(half, depth, steps, 1.0)
            bm.faces.new(floor if s > 0 else list(reversed(floor)))


def octa(bm, grad, local, centre, r, turn, bulge=0.06, cut=3):
    """An octahedron with faintly rounded faces. grad: 0 in the middle of a
    face, 1 on its edges; `local`: the way to its three corners."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                a, b, c = Vector((sx, 0, 0)), Vector((0, sy, 0)), Vector((0, 0, sz))
                rows = []
                for i in range(cut + 1):
                    row = []
                    for j in range(cut + 1 - i):
                        wa, wb = i / cut, j / cut
                        wc = 1.0 - wa - wb
                        p = a * wa + b * wb + c * wc
                        inside = 27.0 * wa * wb * wc
                        p = p * (1.0 + bulge * inside)
                        vert = bm.verts.new(centre + turn @ (p * r))
                        vert[grad] = 1.0 - min(1.0, 3.0 * min(wa, wb, wc))
                        vert[local] = Vector((wa, wb, wc))
                        row.append(vert)
                    rows.append(row)
                flip = sx * sy * sz < 0
                for i in range(cut):
                    for j in range(cut - i):
                        tri = (rows[i][j], rows[i + 1][j], rows[i][j + 1])
                        bm.faces.new(tuple(reversed(tri)) if flip else tri)
                        if j < cut - i - 1:
                            tri = (rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1])
                            bm.faces.new(tuple(reversed(tri)) if flip else tri)


def merged(name, build, close=0.00004):
    """new_object, with the corners that lie on each other made one (so the
    bevel finds the edges)."""
    def both(bm, grad, local):
        build(bm, grad, local)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=close)
    return new_object(name, both)


def rot(x=0.0, y=0.0, z=0.0):
    return (Matrix.Rotation(math.radians(z), 3, "Z") @ Matrix.Rotation(math.radians(y), 3, "Y") @ Matrix.Rotation(math.radians(x), 3, "X"))


def lean(az, tilt):
    """The way a crystal points: `tilt` degrees off the upright, toward `az`
    (0: right, 90: away from the player, 270: toward the player)."""
    a, t = math.radians(az), math.radians(tilt)
    return Vector((math.cos(a) * math.sin(t), math.sin(a) * math.sin(t), math.cos(t)))


def round_section(n, amt, lobes, r=1.0, phase=0.0):
    return [(r * (1.0 + amt * math.cos(lobes * (TAU * i / n) + phase)) * math.cos(TAU * i / n),
             r * (1.0 + amt * math.cos(lobes * (TAU * i / n) + phase)) * math.sin(TAU * i / n)) for i in range(n)]


# --- material helpers ----------------------------------------------------------------------

def tone(t: Tree, col, value):
    """col times a grey value (a socket)."""
    g = t.n("ShaderNodeCombineColor", Red=value, Green=value, Blue=value).outputs[0]
    return t.mix(col, g, 1.0, "MULTIPLY")


def remap(t: Tree, value, lo, hi, a, b):
    return t.n("ShaderNodeMapRange", Value=value, **{"From Min": lo, "From Max": hi, "To Min": a, "To Max": b}).outputs["Result"]


def stretched(t: Tree, sx, sy, sz):
    m = t.n("ShaderNodeMapping", Vector=t.coord)
    m.inputs["Scale"].default_value = (sx, sy, sz)
    return m.outputs["Vector"]


def inner_planes(t: Tree, col, scale, lo, hi, veil="f2ece0", much=0.0):
    """What a clear stone shows inside: flat-sided patches, lighter and darker,
    and (much > 0) thin pale veils along their borders."""
    vor = t.n("ShaderNodeTexVoronoi", Scale=scale, Vector=t.coord)
    cell = t.n("ShaderNodeSeparateColor", Color=vor.outputs["Color"]).outputs[0]
    col = tone(t, col, remap(t, cell, 0.0, 1.0, lo, hi))
    if much > 0.0:
        edge = t.n("ShaderNodeTexVoronoi", Scale=scale * 0.8, Vector=t.coord)
        edge.feature = "DISTANCE_TO_EDGE"
        line = remap(t, edge.outputs["Distance"], 0.0, 0.10, much, 0.0)
        some = remap(t, t.noise(scale * 0.55, 3.0), 0.52, 0.66, 0.0, 1.0)
        col = t.mix(col, veil, t.math("MULTIPLY", line, some))
    return col


def around(t: Tree):
    """(the way round a shaft 0 - 1, the distance along it) out of `local`."""
    sep = t.n("ShaderNodeSeparateXYZ", Vector=t.attr("local").outputs["Vector"])
    ang = t.math("ARCTAN2", sep.outputs[1], sep.outputs[0])
    return t.math("ADD", t.math("DIVIDE", ang, TAU), 0.5), sep.outputs[2]


def spec(t: Tree, **more):
    import json
    s = json.loads(t.mat["jk_spec"])
    s.update(more)
    t.mat["jk_spec"] = json.dumps(s)


# --- the twelve -----------------------------------------------------------------------------

def host_lump(mid, seed, size, top=1.35, facet=0.3, at=(0, 0, 0)):
    s = Vector(size) * MM
    return new_object(f"{mid}_host", lambda bm, grad, local: lump(
        bm, Vector(at) * MM + Vector((0, 0, s.z * 0.9)), s, seed, 0.2, 18, 9, flatten_top=s.z * top, facet=facet))


def fluorite(rng):
    cubes = [(-5, 3, 22, 27, 12, 20, 24), (15, -6, 16, 21, -12, 10, 52), (-18, -9, 14, 18, 20, -8, 70), (3, -18, 12, 17, 6, 24, 12),
             (15, 14, 15, 18, -18, 14, 30), (-13, 17, 15, 19, 10, -20, 48), (7, 0, 36, 12, 24, 8, 66), (-16, 0, 34, 10, -14, 22, 10),
             (24, 3, 26, 9, 12, 30, 40), (-6, -23, 21, 8, 30, 12, 60), (-26, 5, 20, 9, 8, 26, 20)]

    def build(bm, grad, local):
        for x, y, z, e, rx, ry, rz in cubes:
            cube(bm, grad, local, Vector((x, y, z)) * MM, e * MM, rot(rx, ry, rz), 3, 0.00045 if e > 11 else 0.0, rng)
    cr = merged("fluorite_crystal", build)
    host = host_lump("fluorite", 31, (31, 28, 9))
    shade(cr, 35.0, bevel=0.0004)
    shade(host, 40.0)
    t = Tree(cr, "fluorite_crystal", 0.70)
    g = t.math("ADD", t.attr("grad").outputs["Fac"], t.math("MULTIPLY", t.math("SUBTRACT", t.noise(120.0, 3.0), 0.5), 0.35))
    col = t.ramp(g, [(0.20, "6fb79c"), (0.52, "5aa39a"), (0.74, "6a6fb0"), (0.97, "6b4a9c")])
    col = inner_planes(t, col, 120.0, 0.88, 1.12, much=0.30)
    sq = t.n("ShaderNodeSeparateXYZ", Vector=t.attr("local").outputs["Vector"])
    big = t.math("MAXIMUM", t.math("ABSOLUTE", sq.outputs[0]), t.math("ABSOLUTE", sq.outputs[1]))
    steps = t.math("SINE", t.math("MULTIPLY", big, 26.0))                      # square growth lines
    t.finish(col, rough_around(t, 0.17, 0.03), steps, 0.10, 0.0002)
    M.host_material(host, "fluorite")
    return [cr, host]


def pyrite(rng):
    cubes = [(-6, 2, 21, 29, 9, -8, 18), (15, -5, 17, 22, 4, 12, 50), (-16, -14, 12, 16, -16, 6, 36), (6, -20, 11, 14, 18, 8, 74),
             (12, 15, 14, 18, -8, 16, 8), (-19, 11, 13, 15, 14, 10, 60), (3, -4, 38, 11, 22, 18, 44), (23, 5, 27, 9, -20, 16, 20)]

    def build(bm, grad, local):
        for x, y, z, e, rx, ry, rz in cubes:
            cube(bm, grad, local, Vector((x, y, z)) * MM, e * MM, rot(rx, ry, rz), 2, 0.0007 if e > 13 else 0.0, rng)
    cr = merged("pyrite_crystal", build)
    host = host_lump("pyrite", 47, (30, 27, 9))
    shade(cr, 35.0, bevel=0.0004)
    shade(host, 40.0)
    t = Tree(cr, "pyrite_crystal", 0.5)
    sq = t.n("ShaderNodeSeparateXYZ", Vector=t.attr("local").outputs["Vector"])
    wob = t.math("MULTIPLY", t.math("SUBTRACT", t.noise(260.0, 2.0), 0.5), 0.10)
    lines = t.math("SINE", t.math("MULTIPLY", t.math("ADD", sq.outputs[0], wob), 27.0))
    fine = t.math("MULTIPLY", t.math("SINE", t.math("MULTIPLY", sq.outputs[0], 83.0)), 0.35)
    some = remap(t, t.noise(60.0, 2.0), 0.35, 0.65, 0.25, 1.0)
    h = t.math("MULTIPLY", t.math("ADD", lines, fine), some)
    col = t.ramp(t.noise(70.0, 5.0), [(0.30, "ab8d50"), (0.50, "cbb06c"), (0.72, "ddc98c")])
    col = tone(t, col, remap(t, h, -1.4, 1.4, 0.90, 1.06))
    tarnish = remap(t, t.noise(45.0, 4.0), 0.60, 0.74, 0.0, 0.55)
    col = t.mix(col, "7d5a34", tarnish)
    t.finish(col, t.math("ADD", rough_around(t, 0.30, 0.04), t.math("MULTIPLY", tarnish, 0.25)), h, 0.22, 0.0003)
    C._socket(t.bsdf, "Metallic").default_value = 0.55
    spec(t, metallic=0.55)
    M.host_material(host, "pyrite")
    return [cr, host]


def selenite(rng):
    blades = [(0, 90, 5, 66, 7.6, 14), (-3, 184, 20, 61, 6.8, 40), (4, 350, 22, 58, 6.6, -24), (-6, 205, 40, 50, 6.0, 64), (7, 330, 41, 49, 6.2, 12),
              (0, 262, 26, 46, 5.6, 84), (2, 75, 30, 50, 5.8, -52), (-9, 160, 56, 40, 5.0, 20), (10, 15, 57, 40, 5.2, 72), (3, 285, 52, 33, 4.4, 40),
              (-3, 235, 57, 31, 4.2, -30), (6, 50, 48, 37, 4.6, 24), (-7, 125, 44, 38, 4.6, -10), (12, 345, 72, 27, 3.8, 50), (-12, 195, 74, 26, 3.6, -44)]
    flat = [(1.0, 0.0), (0.70, 0.30), (-0.70, 0.30), (-1.0, 0.0), (-0.70, -0.30), (0.70, -0.30)]

    def build(bm, grad, local):
        for x, az, tilt, ln, w, turn in blades:
            sec = [(a * w * MM, b * w * MM) for a, b in flat]
            lm = ln * MM
            foot = Vector((x, rng.uniform(-3, 3), 9)) * MM
            shaft(bm, grad, local, foot, lean(az, tilt), sec,
                  [(-6 * MM, 1.0, 0.0, 0.0), (lm * 0.45, 1.0, 0.42, 0.0), (lm * 0.78, 0.94, 0.8, 0.0), (lm, (0.10, 0.20), 1.0, 0.0)],
                  math.radians(turn), "flat", rng)
    cr = new_object("selenite_crystal", build)
    host = host_lump("selenite", 12, (25, 23, 10))
    shade(cr, 32.0, bevel=0.0004)
    shade(host, 40.0)
    t = Tree(cr, "selenite_crystal", 0.60)
    way, along = around(t)
    fib = t.math("SINE", t.math("MULTIPLY", t.math("ADD", way, t.math("MULTIPLY", t.noise(60.0, 2.0), 0.03)), 330.0))
    fib2 = t.math("SINE", t.math("MULTIPLY", way, 118.0))
    col = t.ramp(t.attr("grad").outputs["Fac"], [(0.0, "a99c8c"), (0.30, "cfc8bc"), (0.75, "e6e2d8"), (1.0, "eeebe2")])
    cloud = remap(t, t.noise(42.0, 4.0), 0.40, 0.68, 0.0, 0.55)                 # clearer, greyer places
    col = t.mix(col, "a9b4b8", cloud)
    col = tone(t, col, remap(t, fib2, -1.0, 1.0, 0.95, 1.03))
    t.finish(col, rough_around(t, 0.30, 0.05), t.math("ADD", fib, fib2), 0.18, 0.0002)
    M.host_material(host, "selenite")
    return [cr, host]


def agate(rng):
    """Half of a broken nodule. local.z: 1 on the banded face (grad: from its
    middle to the rim), 0 on the skin, 2 on the little crystals in the hollow."""
    face_n = Vector((0.10, -0.66, 0.74)).normalized()
    u = Vector((0, 0, 1)).cross(face_n).normalized()
    v = face_n.cross(u).normalized()
    centre = Vector((0, 4, 27)) * MM
    seg = 40

    def outline(a):
        return (35.5 + 2.4 * math.cos(2 * a + 0.4) + 1.5 * math.cos(3 * a + 1.9) + 3.4 * noise.noise(Vector((math.cos(a) * 1.6, math.sin(a) * 1.6, 3.1)))) * MM

    def at(a, f, up=0.0):
        r = outline(a) * f
        return centre + u * (math.cos(a) * r) + v * (math.sin(a) * r * 0.86) + face_n * up

    def build(bm, grad, local):
        def ring(f, up, g, z, back=False):
            out = []
            for i in range(seg):
                a = TAU * i / seg
                p = at(a, f, up)
                if back:
                    d = (p - centre)
                    p = centre + d * (1.0 + 0.05 * noise.noise(d * 140.0))
                vert = bm.verts.new(p)
                vert[grad] = g
                vert[local] = Vector((math.cos(a) * f, math.sin(a) * f, z))
                out.append(vert)
            return out

        def strip(a, b):
            for i in range(seg):
                j = (i + 1) % seg
                bm.faces.new((a[i], a[j], b[j], b[i]))
        # the skin: round the back, from the rim to the pole
        deep = 27.0 * MM
        rings = [ring(0.985, 0.0, 0, 0), ring(1.0, -1.4 * MM, 0, 0)]
        for k in range(1, 9):
            psi = math.radians(k * 10.5)
            rings.append(ring(math.cos(psi), -1.4 * MM - deep * math.sin(psi), 0, 0, True))
        for a, b in zip(rings, rings[1:]):
            strip(b, a)
        pole = bm.verts.new(centre - face_n * (deep + 1.0 * MM))
        for i in range(seg):
            bm.faces.new((rings[-1][(i + 1) % seg], rings[-1][i], pole))
        # the face, and the hollow in its middle
        fr = [ring(f, up * MM, f, 1) for f, up in ((0.985, 0.0), (0.8, 0.25), (0.6, 0.3), (0.42, 0.15), (0.30, -0.3), (0.255, -2.6), (0.17, -4.6))]
        for a, b in zip(fr, fr[1:]):
            strip(a, b)
        bottom = bm.verts.new(at(0.0, 0.0, -5.4 * MM))
        bottom[grad] = 0.0
        bottom[local] = Vector((0, 0, 1))
        for i in range(seg):
            bm.faces.new((fr[-1][i], fr[-1][(i + 1) % seg], bottom))
        for i in range(17):                                             # quartz points in the hollow
            a = TAU * i / 17 + rng.uniform(-0.15, 0.15)
            f = 0.23 if i % 2 else 0.12
            axis = (face_n * 1.0 - (u * math.cos(a) + v * math.sin(a)) * rng.uniform(0.25, 0.7)).normalized()
            n0 = len(bm.verts)
            prism(bm, grad, at(a, f, -4.6 * MM), axis, rng.uniform(4.2, 6.4) * MM, rng.uniform(1.0, 1.5) * MM, rng, 6, 0.4)
            bm.verts.ensure_lookup_table()
            for k in range(n0, len(bm.verts)):
                bm.verts[k][local] = Vector((0, 0, 2))
    st = new_object("agate_stone", build)
    shade(st, 38.0)
    t = Tree(st, "agate_stone", 0.55)
    z = t.n("ShaderNodeSeparateXYZ", Vector=t.attr("local").outputs["Vector"]).outputs[2]
    on_face = t.math("GREATER_THAN", z, 0.5)
    on_gem = t.math("GREATER_THAN", z, 1.5)
    wavy = t.math("ADD", t.math("MULTIPLY", t.math("SUBTRACT", t.noise(34.0, 1.0), 0.5), 0.36), t.math("MULTIPLY", t.math("SUBTRACT", t.noise(150.0, 2.0), 0.5), 0.07))
    g = t.math("ADD", t.attr("grad").outputs["Fac"], wavy)
    bands = t.ramp(g, [(0.24, "efe6d6"), (0.31, "c7cdd0"), (0.36, "7f93a4"), (0.41, "dccfb6"), (0.45, "b8622f"), (0.50, "8c3f1f"), (0.54, "d99a5c"),
                       (0.58, "efe3cb"), (0.62, "97a5b0"), (0.68, "5f7687"), (0.72, "e4d3b0"), (0.77, "c2703a"), (0.83, "7c3a20"), (0.89, "a9562c"), (0.95, "4f3426")])
    fine = t.math("SINE", t.math("MULTIPLY", g, 190.0))
    bands = tone(t, bands, remap(t, fine, -1.0, 1.0, 0.93, 1.05))
    skin = t.ramp(t.noise(90.0, 6.0), [(0.30, "4e3a2b"), (0.52, "715640"), (0.74, "8b7055")])
    col = t.mix(skin, bands, on_face)
    col = t.mix(col, "ddd6c8", on_gem)
    rough = t.math("SUBTRACT", rough_around(t, 0.86, 0.04), t.math("MULTIPLY", on_face, 0.62))
    pits = t.n("ShaderNodeTexVoronoi", Scale=230.0, Vector=t.coord).outputs["Distance"]
    height = t.math("MULTIPLY", t.math("ADD", pits, t.noise(160.0, 4.0)), t.math("SUBTRACT", 1.0, on_face))
    t.finish(col, rough, height, 0.45, 0.0006)
    return [st]


def opal(rng):
    """Boulder opal: a brown ironstone that broke along its opal vein."""
    host = new_object("opal_host", lambda bm, grad, local: rock(
        bm, Vector((0, 2, 16)) * MM, Vector((37, 29, 19)) * MM, 23, planes=11, cut=0.88, amt=0.12, seg=26, rings=14, freq=1.5, ridge=0.03))

    def build(bm, grad, local):
        lump(bm, Vector((-3, -8, 21)) * MM, Vector((28, 19, 12)) * MM, 8, 0.10, 34, 18, freq=1.3)
        lump(bm, Vector((19, 7, 25)) * MM, Vector((13, 10, 8)) * MM, 15, 0.12, 20, 11, freq=1.4)
        lump(bm, Vector((-22, 12, 21)) * MM, Vector((10, 8, 7)) * MM, 19, 0.12, 18, 9, freq=1.4)
    cr = new_object("opal_crystal", build)
    shade(host, 30.0)
    shade(cr, 60.0)
    t = Tree(cr, "opal_crystal", 0.65)
    warp = t.n("ShaderNodeVectorMath", Vector=t.coord)
    warp.operation = "ADD"
    nz = t.n("ShaderNodeTexNoise", Scale=60.0, Detail=2.0, Vector=t.coord)
    sc = t.n("ShaderNodeVectorMath", Vector=nz.outputs["Color"])
    sc.operation = "SCALE"
    sc.inputs["Scale"].default_value = 0.008
    t.link(sc.outputs["Vector"], warp.inputs[1])
    vor = t.n("ShaderNodeTexVoronoi", Scale=190.0, Vector=warp.outputs["Vector"])
    hue = t.n("ShaderNodeSeparateColor", Color=vor.outputs["Color"])
    fire = t.ramp(hue.outputs[0], [(0.0, "2f8f9c"), (0.18, "3f78c0"), (0.34, "57b58a"), (0.50, "9ac65c"), (0.64, "e0b04a"), (0.80, "de7a4c"), (0.94, "cf6a94")])
    soft = remap(t, vor.outputs["Distance"], 0.35, 0.80, 1.0, 0.25)
    where = remap(t, t.noise(46.0, 2.0), 0.36, 0.52, 0.22, 1.0)
    some = remap(t, hue.outputs[1], 0.05, 0.40, 0.35, 1.0)
    milk = t.ramp(t.noise(30.0, 4.0), [(0.3, "7fa6b8"), (0.55, "a9c4c8"), (0.75, "cfd8cf")])
    col = t.mix(milk, fire, t.math("MULTIPLY", t.math("MULTIPLY", soft, where), some))
    t.finish(col, rough_around(t, 0.13, 0.03), t.noise(120.0, 3.0), 0.05, 0.0003)
    lk = Tree(host, "opal_host", C.MATTE_SPECULAR)
    c2 = lk.ramp(lk.noise(55.0, 6.0), [(0.28, "47311f"), (0.5, "6d4a31"), (0.74, "8f6847")])
    level = lk.math("ABSOLUTE", lk.math("SUBTRACT", lk.noise(26.0, 3.0), 0.5))
    line = lk.math("MULTIPLY", lk.math("LESS_THAN", level, 0.011), remap(lk, lk.noise(40.0, 2.0), 0.46, 0.56, 0.0, 1.0))
    c2 = lk.mix(c2, "7fb0b8", lk.math("MULTIPLY", line, 0.8))
    lk.finish(c2, rough_around(lk, 0.80, 0.05), lk.noise(170.0, 5.0), 0.4, 0.0005)
    return [cr, host]


def emerald(rng):
    cols = [(0, 3, 90, 7, 58, 8.6), (-13, -3, 195, 20, 43, 6.8), (12, -6, 325, 21, 39, 6.2), (10, 13, 50, 26, 32, 5.2), (-10, 14, 135, 30, 29, 4.8),
            (-1, -14, 268, 40, 25, 4.4), (20, 4, 5, 50, 20, 3.6), (-20, 5, 175, 52, 18, 3.4)]

    def build(bm, grad, local):
        for x, y, az, tilt, ln, r in cols:
            prism(bm, grad, Vector((x, y, 9)) * MM, lean(az, tilt), ln * MM, r * MM, rng, 6, 0.0, True)
    cr = new_object("emerald_crystal", build)

    def calcite(bm, grad, local):
        lump(bm, Vector((0, 0, 8)) * MM, Vector((29, 26, 10)) * MM, 4, 0.16, 18, 9, flatten_top=11 * MM, facet=0.5)
        for x, y, z, e, rx, ry, rz in ((-16, -13, 11, 13, 25, 20, 10), (15, -15, 10, 12, -20, 28, 40), (22, 9, 10, 11, 18, -24, 70), (-19, 15, 11, 12, -26, 18, 30), (2, 21, 10, 13, 30, 10, 55)):
            cube(bm, grad, local, Vector((x, y, z)) * MM, e * MM, rot(rx, ry, rz) @ Matrix(((1, 0.28, 0.2), (0, 1, 0.24), (0, 0, 1))), 1, 0.0, rng)
    host = merged("emerald_host", calcite)
    shade(cr, 35.0, bevel=0.0004)
    shade(host, 30.0, bevel=0.0004)
    t = Tree(cr, "emerald_crystal", 0.70)
    col = t.ramp(t.attr("grad").outputs["Fac"], [(0.0, "0f4a34"), (0.45, "1a7a50"), (0.85, "35a36c"), (1.0, "58b886")])
    col = inner_planes(t, col, 95.0, 0.80, 1.18, "9fd6b4", 0.45)
    garden = remap(t, t.n("ShaderNodeTexNoise", Scale=1.0, Detail=5.0, Vector=stretched(t, 260, 260, 60)).outputs["Fac"], 0.56, 0.72, 0.0, 0.5)
    col = t.mix(col, "0e3d2e", garden)
    t.finish(col, rough_around(t, 0.17, 0.02), t.n("ShaderNodeTexNoise", Scale=1.0, Detail=2.0, Vector=stretched(t, 700, 700, 50)).outputs["Fac"], 0.12, 0.0002)
    h = Tree(host, "emerald_host", 0.4)
    c2 = h.ramp(h.noise(60.0, 5.0), [(0.3, "a89c84"), (0.55, "c8bea9"), (0.75, "dbd3c2")])
    h.finish(c2, rough_around(h, 0.58, 0.05), h.noise(190.0, 4.0), 0.25, 0.0004)
    return [cr, host]


def tourmaline(rng):
    cols = [(-2, 2, 90, 4, 66, 7.4), (10, -3, 340, 9, 57, 6.0), (-13, -4, 200, 12, 52, 6.2), (3, -13, 280, 16, 44, 5.2), (9, 12, 60, 14, 48, 5.4),
            (-11, 11, 140, 18, 40, 4.8), (19, 5, 10, 24, 33, 4.0), (-20, 3, 178, 27, 30, 3.8), (-7, -16, 240, 30, 26, 3.4), (15, -13, 315, 32, 25, 3.4)]

    def build(bm, grad, local):
        for x, y, az, tilt, ln, r in cols:
            sec = round_section(12, 0.13, 3, r * MM)
            lm = ln * MM
            shaft(bm, grad, local, Vector((x, y, 8)) * MM, lean(az, tilt), sec,
                  [(-5 * MM, 1.0, 0.0, 0.0), (lm * 0.5, 1.0, 0.5, 0.0), (lm * 0.965, 1.0, 0.965, 0.0), (lm, 0.86, 1.0, 0.0)],
                  rng.uniform(0, TAU), "flat", None, True)
    cr = new_object("tourmaline_crystal", build)
    host = host_lump("tourmaline", 66, (27, 25, 10), facet=0.6)
    shade(cr, 40.0)
    shade(host, 34.0)
    t = Tree(cr, "tourmaline_crystal", 0.65)
    way, along = around(t)
    cap = t.math("LESS_THAN", along, -0.5)
    f = t.math("SUBTRACT", t.math("MULTIPLY", along, -1.0), 1.0)
    g = t.math("ADD", t.attr("grad").outputs["Fac"], t.math("MULTIPLY", t.math("SUBTRACT", t.noise(50.0, 2.0), 0.5), 0.14))
    side = t.ramp(g, [(0.05, "24513f"), (0.34, "3b8260"), (0.50, "a8c29c"), (0.60, "e0a9b0"), (0.80, "cf5f86"), (1.0, "b23f6c")])
    rind = t.ramp(f, [(0.0, "e58aa4"), (0.55, "d9678c"), (0.72, "ecd2c4"), (0.84, "5e9a72"), (1.0, "2c6a4c")])
    groove = t.math("ADD", t.math("SINE", t.math("MULTIPLY", way, 226.0)), t.math("MULTIPLY", t.math("SINE", t.math("MULTIPLY", way, 540.0)), 0.6))
    side = tone(t, side, remap(t, groove, -1.6, 1.6, 0.86, 1.08))
    col = t.mix(side, rind, cap)
    col = inner_planes(t, col, 130.0, 0.92, 1.08)
    t.finish(col, rough_around(t, 0.20, 0.03), t.math("MULTIPLY", groove, t.math("SUBTRACT", 1.0, cap)), 0.35, 0.0003)
    M.host_material(host, "tourmaline")
    return [cr, host]


def bismuth(rng):
    cubes = [(-4, 1, 24, 32, 10, 12, 22, 5), (15, -9, 16, 24, -12, 16, 58, 4), (-19, -11, 13, 19, 14, -14, 40, 4), (13, 15, 15, 20, -16, -10, 14, 4), (-15, 15, 13, 16, 18, 8, 66, 3),
             (6, -2, 43, 13, 24, 20, 40, 3)]

    def build(bm, grad, local):
        for x, y, z, e, rx, ry, rz, k in cubes:
            hopper(bm, grad, local, Vector((x, y, z)) * MM, e * MM, rot(rx, ry, rz), k, e * 0.072 * MM, e * 0.055 * MM, rng)
    cr = merged("bismuth_crystal", build)
    host = host_lump("bismuth", 90, (26, 24, 8), top=1.2, facet=0.0)
    shade(cr, 35.0)
    shade(host, 60.0)
    t = Tree(cr, "bismuth_crystal", 0.6)
    drift = t.math("MULTIPLY", t.math("SUBTRACT", t.noise(48.0, 3.0), 0.5), 0.85)
    g = t.math("ADD", t.math("MULTIPLY", t.attr("grad").outputs["Fac"], 0.75), drift)
    g = t.math("FRACT", t.math("ADD", g, 1.0))
    col = t.ramp(g, [(0.0, "dcb35e"), (0.15, "e29a72"), (0.30, "d6769a"), (0.45, "9f74c4"), (0.60, "6189cc"), (0.74, "55b3b6"), (0.86, "93c47c"), (1.0, "dcb35e")])
    col = tone(t, col, remap(t, t.noise(300.0, 3.0), 0.3, 0.7, 0.90, 1.08))
    t.finish(col, rough_around(t, 0.24, 0.04), t.noise(220.0, 2.0), 0.06, 0.0002)
    C._socket(t.bsdf, "Metallic").default_value = 0.35
    spec(t, metallic=0.35)
    h = Tree(host, "bismuth_host", 0.5)
    c2 = h.ramp(h.noise(80.0, 5.0), [(0.3, "5f5c66"), (0.7, "8a8690")])
    h.finish(c2, rough_around(h, 0.48, 0.06), h.noise(140.0, 4.0), 0.3, 0.0005)
    return [cr, host]


def olivine(rng):
    """A piece of a stony-iron meteorite: green grains in grey metal."""
    centre, size = Vector((0, 0, 20)) * MM, Vector((35, 28, 21)) * MM
    host = new_object("olivine_host", lambda bm, grad, local: rock(
        bm, centre, size, 62, planes=8, cut=0.84, amt=0.05, seg=24, rings=13, freq=1.2, ridge=0.02))
    bpy.context.view_layer.update()
    hits = []
    for i in range(46):
        z = 1.0 - 1.45 * (i + 0.5) / 46
        r = math.sqrt(max(0.0, 1.0 - z * z))
        a = i * 2.399963
        d = Vector((r * math.cos(a), r * math.sin(a), z))
        ok, p, n, _f = host.ray_cast(centre + d * 0.2, -d)
        if ok and all((p - q[0]).length > 0.0098 for q in hits):
            hits.append((p.copy(), n.copy()))

    def build(bm, grad, local):
        for i, (p, n) in enumerate(hits):
            s = rng.uniform(5.0, 7.6) * MM
            v0 = len(bm.verts)
            lump(bm, Vector((0, 0, 0)), Vector((s, s * rng.uniform(0.75, 1.0), s * 0.62)), 300 + i, 0.22, 8, 4, facet=0.5, freq=1.5)
            bm.verts.ensure_lookup_table()
            q = n.to_track_quat("Z", "Y").to_matrix() @ rot(0, 0, rng.uniform(0, 180))
            for k in range(v0, len(bm.verts)):
                bm.verts[k].co = p + q @ bm.verts[k].co
                bm.verts[k][local] = Vector((float(i % 7) / 7.0, 0, 0))
    cr = new_object("olivine_crystal", build)
    shade(cr, 34.0)
    shade(host, 26.0)
    t = Tree(cr, "olivine_crystal", 0.70)
    one = t.n("ShaderNodeSeparateXYZ", Vector=t.attr("local").outputs["Vector"]).outputs[0]
    col = t.ramp(one, [(0.0, "78872c"), (0.3, "98a63e"), (0.6, "b7ab45"), (0.9, "6d8a3a")])
    col = inner_planes(t, col, 210.0, 0.74, 1.22, "dfe0a0", 0.35)
    t.finish(col, rough_around(t, 0.14, 0.03), t.noise(260.0, 3.0), 0.08, 0.0002)
    h = Tree(host, "olivine_host", 0.5)
    vor = h.n("ShaderNodeTexVoronoi", Scale=165.0, Vector=h.coord)
    edge = h.n("ShaderNodeTexVoronoi", Scale=165.0, Vector=h.coord)
    edge.feature = "DISTANCE_TO_EDGE"
    grain = remap(h, h.math("ADD", edge.outputs["Distance"], h.math("MULTIPLY", h.noise(400.0), 0.03)), 0.115, 0.15, 0.0, 1.0)
    few = h.math("LESS_THAN", h.n("ShaderNodeSeparateColor", Color=vor.outputs["Color"]).outputs[1], 0.62)
    grain = h.math("MULTIPLY", grain, few)
    metal = h.ramp(h.noise(60.0, 5.0), [(0.3, "6e7076"), (0.55, "8d8f94"), (0.78, "a9a8a6")])
    plates = h.n("ShaderNodeTexWave", Scale=95.0, Distortion=1.0, Vector=h.coord)      # the etched lines of meteoric iron
    plates.bands_direction = "DIAGONAL"
    metal = tone(h, metal, remap(h, plates.outputs["Fac"], 0.0, 1.0, 0.88, 1.08))
    green = h.ramp(h.n("ShaderNodeSeparateColor", Color=vor.outputs["Color"]).outputs[0], [(0.0, "6f7f2c"), (0.5, "97a042"), (1.0, "ad9d44")])
    c2 = h.mix(metal, green, grain)
    rough = h.math("SUBTRACT", rough_around(h, 0.40, 0.05), h.math("MULTIPLY", grain, 0.22))
    h.finish(c2, rough, h.math("ADD", h.math("MULTIPLY", grain, 0.8), h.math("MULTIPLY", h.noise(300.0, 3.0), 0.3)), 0.35, 0.0005)
    m = h.math("SUBTRACT", 0.72, h.math("MULTIPLY", grain, 0.72))
    h.link(m, C._socket(h.bsdf, "Metallic"))
    return [cr, host]


def crocoite(rng):
    def build(bm, grad, local):
        for i in range(46):
            a = i * 2.399963 + rng.uniform(-0.3, 0.3)
            rr = 15.0 * math.sqrt((i + 0.5) / 46)
            tilt = 8 + 58 * (rr / 15.0) + rng.uniform(-16, 16)
            az = math.degrees(a) + rng.uniform(-38, 38)
            ln = (52 - 20 * rr / 15.0) * rng.uniform(0.62, 1.06) * MM
            w = rng.uniform(1.15, 2.1) * MM
            sec = [(w, 0), (0, w * 0.8), (-w, 0), (0, -w * 0.8)]
            shaft(bm, grad, local, Vector((math.cos(a) * rr, math.sin(a) * rr, 8)) * MM, lean(az, tilt), sec,
                  [(-4 * MM, 1.0, 0.0, 0.0), (ln * 0.93, 1.0, 0.92, 0.0), (ln, (0.45, 0.62), 1.0, 0.0)], rng.uniform(0, 3.1), "flat", rng)
        for i in range(5):                                              # some lie across the others
            a = TAU * i / 5 + 0.5
            sec = [(1.5 * MM, 0), (0, 1.2 * MM), (-1.5 * MM, 0), (0, -1.2 * MM)]
            foot = Vector((math.cos(a) * 21, math.sin(a) * 21, 17 + 5 * (i % 3))) * MM
            shaft(bm, grad, local, foot, lean(math.degrees(a) + 160 + 14 * (i % 2), 74), sec,
                  [(0.0, 0.8, 0.3, 0.0), (0.004, 1.0, 0.5, 0.0), (0.036, 1.0, 0.9, 0.0), (0.040, 0.5, 1.0, 0.0)], 0.4 * i, "flat", rng)
    cr = new_object("crocoite_crystal", build)
    host = host_lump("crocoite", 71, (24, 22, 10), facet=0.4)
    shade(cr, 30.0)
    shade(host, 40.0)
    t = Tree(cr, "crocoite_crystal", 0.65)
    way, along = around(t)
    col = t.ramp(t.attr("grad").outputs["Fac"], [(0.0, "7e2410"), (0.35, "b83c16"), (0.75, "e0622a"), (1.0, "ee8a48")])
    col = tone(t, col, remap(t, t.noise(140.0, 3.0), 0.3, 0.7, 0.86, 1.12))
    t.finish(col, rough_around(t, 0.19, 0.03), t.math("SINE", t.math("MULTIPLY", way, 90.0)), 0.12, 0.0002)
    M.host_material(host, "crocoite")
    return [cr, host]


def diamond(rng):
    stones = [(-3, -5, 33, 23, 8, 12, 20), (19, 7, 22, 12, -18, 20, 50), (-21, 6, 20, 10.5, 24, -10, 14), (12, -20, 15, 8.5, 12, 32, 70), (-14, -20, 14, 6.5, -20, 16, 36)]

    def build(bm, grad, local):
        for x, y, z, r, rx, ry, rz in stones:
            octa(bm, grad, local, Vector((x, y, z)) * MM, r * MM, rot(rx, ry, rz), 0.05, 4)
    cr = merged("diamond_crystal", build)

    def blue_ground(bm, grad, local):
        rock(bm, Vector((0, 2, 13)) * MM, Vector((34, 29, 15)) * MM, 17, planes=11, cut=0.88, amt=0.14, seg=26, rings=13, freq=1.7, ridge=0.05)
        for i in range(9):                                              # the round pebbles it carries
            a = i * 2.4 + 0.3
            r = rng.uniform(3.0, 5.0)
            lump(bm, Vector((math.cos(a) * 27, 2 + math.sin(a) * 23, 14 + 6 * math.sin(i * 1.7))) * MM, Vector((r, r * 0.9, r * 0.8)) * MM, 40 + i, 0.15, 9, 6)
    host = new_object("diamond_host", blue_ground)
    shade(cr, 24.0, bevel=0.0005)
    shade(host, 34.0)
    t = Tree(cr, "diamond_crystal", 0.90)
    sep = t.n("ShaderNodeSeparateXYZ", Vector=t.attr("local").outputs["Vector"])
    base = t.ramp(t.attr("grad").outputs["Fac"], [(0.0, "8fa6b4"), (0.55, "b9cad2"), (0.9, "dde6e6"), (1.0, "eef0ec")])
    # triangles inside triangles, as light that turns round in the stone: every
    # face falls into four of them, each of those into four more
    wa, wb, wc = sep.outputs[0], sep.outputs[1], sep.outputs[2]

    def quarter(a, b, c, tones):
        out = t.math("ADD", tones[3], 0.0)
        for w, k in ((a, tones[0]), (b, tones[1]), (c, tones[2])):
            out = t.math("ADD", out, t.math("MULTIPLY", t.math("GREATER_THAN", w, 0.5), k - tones[3]))
        return out
    first = quarter(wa, wb, wc, (1.16, 0.80, 0.98, 0.64))
    mid = t.math("MULTIPLY", t.math("LESS_THAN", wa, 0.5), t.math("MULTIPLY", t.math("LESS_THAN", wb, 0.5), t.math("LESS_THAN", wc, 0.5)))
    turned = [t.math("ABSOLUTE", t.math("SUBTRACT", mid, t.math("FRACT", t.math("MULTIPLY", w, 1.9999)))) for w in (wa, wb, wc)]
    second = quarter(turned[0], turned[1], turned[2], (0.84, 1.14, 1.02, 0.90))
    col = tone(t, base, t.math("MULTIPLY", first, second))
    big = t.n("ShaderNodeTexVoronoi", Scale=210.0, Vector=t.coord)
    c1 = t.n("ShaderNodeSeparateColor", Color=big.outputs["Color"])
    col = tone(t, col, remap(t, c1.outputs[0], 0.0, 1.0, 0.86, 1.12))
    col = t.mix(col, "e9d09a", t.math("MULTIPLY", t.math("GREATER_THAN", c1.outputs[1], 0.93), 0.35))
    col = t.mix(col, "7fa9cc", t.math("MULTIPLY", t.math("LESS_THAN", c1.outputs[1], 0.12), 0.55))
    tri = t.math("FRACT", t.math("MULTIPLY", t.math("MINIMUM", t.math("MINIMUM", wa, wb), wc), 15.0))
    t.finish(col, rough_around(t, 0.07, 0.015), tri, 0.05, 0.0002)
    M.host_material(host, "diamond")
    return [cr, host]


def zuvanite(rng):
    """Twisted spires with a light in them. Nothing on Earth grows like this."""
    spires = [(0, 3, 90, 5, 70, 9.4, 150), (-14, -2, 192, 19, 52, 7.4, -140), (13, -4, 335, 20, 49, 7.0, 135), (6, 15, 62, 25, 41, 6.0, -120), (-9, 14, 128, 29, 37, 5.6, 125),
              (1, -15, 272, 34, 33, 5.2, -130), (22, 5, 8, 44, 25, 4.0, 110), (-22, 6, 170, 46, 23, 3.8, -110)]
    sec4 = [(1.0, 0.0), (0.40, 0.40), (0.0, 1.0), (-0.40, 0.40), (-1.0, 0.0), (-0.40, -0.40), (0.0, -1.0), (0.40, -0.40)]

    def build(bm, grad, local):
        for x, y, az, tilt, ln, r, tw in spires:
            lm = ln * MM
            sec = [(a * r * MM, b * r * MM) for a, b in sec4]
            st = [(-5 * MM, 0.86, 0.0, 0.0)]
            for k in range(1, 11):
                f = k / 10.0
                swell = (1.0 - f ** 2.3) * 0.94 + 0.06
                st.append((lm * f, swell * (0.90 + 0.10 * math.sin(f * 3.1)), f, math.radians(tw) * f))
            shaft(bm, grad, local, Vector((x, y, 9)) * MM, lean(az, tilt), sec, st, rng.uniform(0, 1.5), "flat")
    cr = new_object("zuvanite_crystal", build)
    host = host_lump("zuvanite", 5, (28, 26, 10), facet=0.6)
    shade(cr, 40.0)
    shade(host, 34.0)
    t = Tree(cr, "zuvanite_crystal", 0.70)
    way, along = around(t)
    g = t.attr("grad").outputs["Fac"]
    ridge = t.math("ABSOLUTE", t.math("SUBTRACT", t.math("MULTIPLY", t.math("FRACT", t.math("MULTIPLY", way, 4.0)), 2.0), 1.0))    # 1 on the four ribs, 0 in the grooves
    col = t.ramp(g, [(0.0, "3c2360"), (0.4, "6a3f9a"), (0.8, "a077c8"), (1.0, "cdb0e2")])
    col = t.mix(col, "d9c2ea", remap(t, ridge, 0.80, 1.0, 0.0, 0.55))
    col = inner_planes(t, col, 120.0, 0.84, 1.16)
    t.finish(col, rough_around(t, 0.20, 0.03), t.math("SINE", t.math("MULTIPLY", way, 200.0)), 0.10, 0.0002)
    # the light lies in the grooves and dies away toward the tips
    glow = t.math("MULTIPLY", remap(t, ridge, 0.0, 0.42, 1.0, 0.0), remap(t, g, 0.05, 0.9, 1.0, 0.12))
    glow = t.math("MULTIPLY", glow, remap(t, t.noise(70.0, 2.0), 0.3, 0.7, 0.6, 1.0))
    lit = t.mix((0, 0, 0, 1), "c08af0", glow)
    t.link(lit, C._socket(t.bsdf, "Emission Color", "Emission"))
    C._socket(t.bsdf, "Emission Strength").default_value = 1.0
    spec(t, emission=True, emission_strength=1.5)
    M.host_material(host, "zuvanite")
    return [cr, host]


GEMS = {"fluorite": fluorite, "pyrite": pyrite, "selenite": selenite, "agate": agate, "opal": opal, "emerald": emerald, "tourmaline": tourmaline,
        "bismuth": bismuth, "olivine": olivine, "crocoite": crocoite, "diamond": diamond, "zuvanite": zuvanite}
SIZE = {"agate": 1024, "opal": 1024, "olivine": 1024, "bismuth": 1024}      # patterns that have to stay sharp in the hand


def specimen(mid):
    rng = random.Random(sum(ord(ch) * (i + 1) for i, ch in enumerate(mid)))
    parts = GEMS[mid](rng)
    M.seat(parts)
    return parts


def main(argv) -> int:
    only = argv[argv.index("--only") + 1].split(",") if "--only" in argv else list(GEMS)
    out = argv[argv.index("--out") + 1] if "--out" in argv else M.OUT_MINERALS
    draft = argv[argv.index("--draft") + 1] if "--draft" in argv else None
    preview = argv[argv.index("--preview") + 1] if "--preview" in argv else None
    for mid in GEMS:
        if mid not in only:
            continue
        C.clear_scene()
        parts = specimen(mid)
        tris = sum(M.tri_count(p) for p in parts)
        tall = max(C.world_bounds(p)[1].z for p in parts)
        print("GEM", mid, tris, "triangles,", round(tall * 1000, 1), "mm tall")
        assert 500 <= tris <= 3200, f"{mid}: {tris} triangles"
        if draft:
            os.makedirs(draft, exist_ok=True)
            C.render_preview(os.path.join(draft, f"{mid}.png"), parts, size=340, samples=20)
            continue
        print("MINERAL", M.bake_mineral(mid, parts, out, SIZE.get(mid, M.TEX), preview))
    return 0


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    sys.exit(main(args))
