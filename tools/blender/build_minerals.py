"""The first eight minerals and the flying rock chips of Jeot Kırıcı as .glb files (Paket 1);
the other twelve are in build_gems.py, which uses the helpers of this file.

    bash tools/blender/blender.sh tools/blender/build_minerals.py -- [--out DIR] [--only ID] [--preview DIR]

Every mineral is one whole natural specimen with its own silhouette, built at a
horizontal radius of about R0 (Godot scales it to `size`), base resting on
z = 0 with a rounded underside that nestles in the open geode's hollow.
Crystal clusters carry two materials (glassy crystals, matte host rock), each
baked to its own 512 px albedo / roughness / normal set. Each .glb also holds
`<id>_broken`: the same specimen after one mistake too many (broken_twin).

Chips: two small bevelled matte rock crumbs in one .glb (`Chip_A`, `Chip_B`)
with a neutral light albedo that Godot tints per shell.
"""

from __future__ import annotations

import json
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector, geometry, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_MINERALS = os.path.join(REPO, "assets", "models", "minerals")
OUT_CHIPS = os.path.join(REPO, "assets", "models", "chips")

R0 = 0.04             # horizontal radius of every specimen (m)
FIT = 0.95            # largest horizontal reach, as a share of R0
TEX = 512
CHIP_R0 = 0.01

# colours (sRGB hex): nothing pure white / black / neon
LOOK = {
    "quartz": {"base": "c9c4b8", "tip": "e8e3d6", "rough": 0.20, "spec": 0.70, "host": "7d7a74"},
    "amethyst": {"base": "432a6b", "tip": "9a7cc6", "rough": 0.22, "spec": 0.70, "host": "5b5660"},
    "citrine": {"base": "9c5620", "tip": "e7ad4c", "rough": 0.22, "spec": 0.70, "host": "726b62"},
    "rose_quartz": {"base": "c98a98", "tip": "e5b7c0", "rough": 0.30, "spec": 0.55},
    "turquoise": {"base": "3d9f99", "tip": "6cc2b8", "vein": "4e4a40", "rough": 0.50, "spec": 0.40},
    "malachite": {"base": "1d5a3c", "tip": "3f9e68", "rough": 0.42, "spec": 0.50},
    "lapis": {"base": "21357f", "tip": "3553a0", "fleck": "d4b25a", "rough": 0.35, "spec": 0.50},
    "ruby": {"base": "6b0f22", "tip": "b21f3a", "rough": 0.18, "spec": 0.70, "host": "4f5258"},
}
HOST_ROUGH = 0.86


# --- geometry helpers -------------------------------------------------------------------

def _frame(axis: Vector):
    axis = axis.normalized()
    ref = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((1, 0, 0))
    u = axis.cross(ref).normalized()
    v = axis.cross(u).normalized()
    return axis, u, v


def prism(bm, grad, foot: Vector, axis: Vector, length: float, radius: float, rng,
          sides: int = 6, tip: float = 0.28, flat_top: bool = False, sink: float = 0.5) -> None:
    """A natural crystal: slightly irregular n-sided prism, pointed (rhombohedral
    tip) or flat topped with a chamfer ring (ruby). `grad` is 0 at the root and
    1 at the tip (crystal colour gradient)."""
    axis, u, v = _frame(axis)
    turn = rng.uniform(0.0, math.tau)
    radii = [radius * rng.uniform(0.86, 1.12) for _ in range(sides)]

    def ring(dist, scale, g):
        out = []
        for i in range(sides):
            a = turn + math.tau * i / sides
            p = foot + axis * dist + (u * math.cos(a) + v * math.sin(a)) * radii[i] * scale
            vert = bm.verts.new(p)
            vert[grad] = g
            out.append(vert)
        return out

    root = ring(-radius * sink, 1.0, 0.0)
    if flat_top:
        shoulder = ring(length * 0.9, 1.0, 0.8)
        cap = ring(length, 0.82, 1.0)
        rings = [root, shoulder, cap]
    else:
        shoulder = ring(length * (1.0 - tip), 1.0, 0.62)
        rings = [root, shoulder]
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    if flat_top:
        bm.faces.new(list(rings[-1]))
    else:
        apex = bm.verts.new(foot + axis * length + u * radius * rng.uniform(-0.08, 0.08))
        apex[grad] = 1.0
        for i in range(sides):
            bm.faces.new((shoulder[i], shoulder[(i + 1) % sides], apex))


def lump(bm, centre: Vector, size: Vector, seed: int, amt: float = 0.18, seg: int = 12, rings: int = 7,
         flatten_top: float | None = None, facet: float = 0.0, local=None, grad=None, freq: float = 1.6) -> None:
    """Rounded rock / nodule: a noisy UV sphere. `facet` flattens it toward a
    few random planes (fractured faces); `flatten_top` cuts the top flat.
    `local` (float colour layer) stores the position relative to this lump."""
    rng = random.Random(seed)
    off = Vector((rng.uniform(-9, 9), rng.uniform(-9, 9), rng.uniform(-9, 9)))
    planes = [Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.6, 1))).normalized() for _ in range(7)]
    grid = []
    for i in range(1, rings):
        th = math.pi * i / rings - math.pi / 2.0
        row = []
        for j in range(seg):
            ph = math.tau * (j + 0.5 * (i % 2)) / seg
            d = Vector((math.cos(th) * math.cos(ph), math.cos(th) * math.sin(ph), math.sin(th)))
            k = 1.0 + amt * noise.noise(d * freq + off)
            if facet > 0.0:
                for pl in planes:
                    dd = d.dot(pl)
                    if dd > 0.72:
                        k = min(k, (1.0 - facet * 0.25) / max(dd, 0.3) * 0.86 + 0.14 * k)
            p = Vector((d.x * size.x, d.y * size.y, d.z * size.z)) * k
            if flatten_top is not None and p.z > flatten_top:
                p.z = flatten_top + (p.z - flatten_top) * 0.15
            row.append(p)
        grid.append(row)
    verts = [[bm.verts.new(centre + p) for p in row] for row in grid]
    bottom = bm.verts.new(centre + Vector((0, 0, -size.z * (1.0 + amt * noise.noise(Vector((0, 0, -1)) * freq + off)))))
    top = bm.verts.new(centre + Vector((0, 0, size.z if flatten_top is None else min(size.z, flatten_top))))
    for i in range(len(verts) - 1):
        for j in range(seg):
            j2 = (j + 1) % seg
            bm.faces.new((verts[i][j], verts[i][j2], verts[i + 1][j2], verts[i + 1][j]))
    for j in range(seg):
        bm.faces.new((verts[0][(j + 1) % seg], verts[0][j], bottom))
        bm.faces.new((verts[-1][j], verts[-1][(j + 1) % seg], top))
    if local is not None:
        for row in verts:
            for vv in row:
                vv[local] = (vv.co - centre) / max(size)
        bottom[local] = (bottom.co - centre) / max(size)
        top[local] = (top.co - centre) / max(size)
    if grad is not None:
        for vv in [x for row in verts for x in row] + [bottom, top]:
            vv[grad] = 0.0


def rock(bm, centre: Vector, size: Vector, seed: int, planes: int = 9, cut: float = 0.9, amt: float = 0.1,
         seg: int = 26, rings: int = 14, freq: float = 1.4, facet: float = 1.0, ridge: float = 0.04) -> None:
    """Raw broken rock: a noisy ellipsoid cut by `planes` seeded fracture planes
    (flat faces `cut` from the centre). `facet` pulls the skin onto the planes;
    `ridge` caps how far a fracture edge stands above the skin (soft chamfer)."""
    rng = random.Random(seed)
    off = Vector((rng.uniform(-9, 9), rng.uniform(-9, 9), rng.uniform(-9, 9)))
    cuts = []
    for i in range(planes):
        z = 1.0 - 2.0 * (i + 0.5) / planes
        rr = math.sqrt(max(0.0, 1.0 - z * z))
        ph = i * 2.399963 + rng.uniform(-0.5, 0.5)
        n = Vector((rr * math.cos(ph), rr * math.sin(ph), z * 0.8))
        n += Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), rng.uniform(-0.2, 0.2)))
        cuts.append((n.normalized(), cut * rng.uniform(0.92, 1.04)))
    grid = []
    for i in range(1, rings):
        th = math.pi * i / rings - math.pi / 2.0
        row = []
        for j in range(seg):
            ph = math.tau * (j + 0.5 * (i % 2)) / seg
            d = Vector((math.cos(th) * math.cos(ph), math.cos(th) * math.sin(ph), math.sin(th)))
            base = 1.0 + amt * noise.noise(d * freq + off)
            kf = 9.0
            for n, h in cuts:
                dd = d.dot(n)
                if dd > 0.2:
                    kf = min(kf, h / dd)
            k = base + facet * (min(kf, base + ridge) - base)
            row.append(centre + Vector((d.x * size.x, d.y * size.y, d.z * size.z)) * k)
        grid.append(row)
    verts = [[bm.verts.new(p) for p in row] for row in grid]

    def pole(z):
        d = Vector((0, 0, z))
        base = 1.0 + amt * noise.noise(d * freq + off)
        kf = min([h / d.dot(n) for n, h in cuts if d.dot(n) > 0.2] or [9.0])
        k = base + facet * (min(kf, base + ridge) - base)
        return bm.verts.new(centre + Vector((0, 0, z * size.z * k)))

    bottom, top = pole(-1.0), pole(1.0)
    for i in range(len(verts) - 1):
        for j in range(seg):
            j2 = (j + 1) % seg
            bm.faces.new((verts[i][j], verts[i][j2], verts[i + 1][j2], verts[i + 1][j]))
    for j in range(seg):
        bm.faces.new((verts[0][(j + 1) % seg], verts[0][j], bottom))
        bm.faces.new((verts[-1][j], verts[-1][(j + 1) % seg], top))


def new_object(name: str, build) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    grad = bm.verts.layers.float.new("grad")
    local = bm.verts.layers.float_vector.new("local")
    build(bm, grad, local)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def shade(obj, angle_deg: float, bevel: float = 0.0) -> None:
    for p in obj.data.polygons:
        p.use_smooth = True
    if hasattr(obj.data, "use_auto_smooth"):
        obj.data.use_auto_smooth = True
        obj.data.auto_smooth_angle = math.radians(angle_deg)
    if bevel > 0.0:
        b = obj.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = 1
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(angle_deg)
        b.harden_normals = True
    tri = obj.modifiers.new("Triangulate", "TRIANGULATE")      # tangents need tris / quads
    tri.quad_method = "BEAUTY"
    tri.ngon_method = "BEAUTY"
    wn = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    wn.keep_sharp = True
    wn.weight = 50
    C.apply_modifiers(obj)


def tri_count(obj) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


# --- materials ------------------------------------------------------------------------------

class Tree:
    """Small node-building helper for the bake source materials."""

    def __init__(self, obj, name: str, spec: float):
        self.mat = bpy.data.materials.new(name)
        self.mat.use_nodes = True
        self.nt = self.mat.node_tree
        self.nt.nodes.clear()
        self.out = self.n("ShaderNodeOutputMaterial")
        self.bsdf = self.n("ShaderNodeBsdfPrincipled")
        self.link(self.bsdf.outputs[0], self.out.inputs["Surface"])
        C._socket(self.bsdf, "Specular IOR Level", "Specular").default_value = spec
        self.coord = self.n("ShaderNodeTexCoord").outputs["Object"]
        self.mat["jk_spec"] = json.dumps({"specular": spec})
        obj.data.materials.clear()
        obj.data.materials.append(self.mat)

    def n(self, kind, **inputs):
        node = self.nt.nodes.new(kind)
        for k, v in inputs.items():
            if isinstance(v, bpy.types.NodeSocket):
                self.link(v, node.inputs[k])
            else:
                node.inputs[k].default_value = v
        return node

    def link(self, a, b):
        self.nt.links.new(a, b)

    def attr(self, name):
        a = self.n("ShaderNodeAttribute")
        a.attribute_name = name
        return a

    def noise(self, scale, detail=4.0, vec=None):
        return self.n("ShaderNodeTexNoise", Scale=scale, Detail=detail, Vector=vec or self.coord).outputs["Fac"]

    def ramp(self, fac, stops):
        r = self.n("ShaderNodeValToRGB")
        els = r.color_ramp.elements
        while len(els) < len(stops):
            els.new(0.5)
        for el, (pos, col) in zip(els, stops):
            el.position = pos
            el.color = C.hex_rgba(col) if isinstance(col, str) else col
        self.link(fac, r.inputs["Fac"])
        return r.outputs["Color"]

    def mix(self, a, b, fac, blend="MIX"):
        m = self.n("ShaderNodeMixRGB")
        m.blend_type = blend
        self.link(fac, m.inputs["Fac"]) if isinstance(fac, bpy.types.NodeSocket) else None
        if not isinstance(fac, bpy.types.NodeSocket):
            m.inputs["Fac"].default_value = fac
        for sock, val in ((m.inputs["Color1"], a), (m.inputs["Color2"], b)):
            if isinstance(val, bpy.types.NodeSocket):
                self.link(val, sock)
            else:
                sock.default_value = C.hex_rgba(val) if isinstance(val, str) else val
        return m.outputs["Color"]

    def math(self, op, a, b=0.0, clamp=False):
        m = self.n("ShaderNodeMath")
        m.operation = op
        m.use_clamp = clamp
        for sock, val in ((m.inputs[0], a), (m.inputs[1], b)):
            if isinstance(val, bpy.types.NodeSocket):
                self.link(val, sock)
            else:
                sock.default_value = val
        return m.outputs[0]

    def finish(self, colour, rough, height=None, bump_strength=0.3, bump_dist=0.0004):
        ao = self.n("ShaderNodeMixRGB")
        ao.name = "AO_MULTIPLY"
        ao.blend_type = "MULTIPLY"
        ao.inputs["Fac"].default_value = 0.0
        ao.inputs["Color2"].default_value = (1, 1, 1, 1)
        self.link(colour, ao.inputs["Color1"])
        self.link(ao.outputs["Color"], C._socket(self.bsdf, "Base Color"))
        if isinstance(rough, bpy.types.NodeSocket):
            self.link(rough, C._socket(self.bsdf, "Roughness"))
        else:
            C._socket(self.bsdf, "Roughness").default_value = rough
        if height is not None:
            b = self.n("ShaderNodeBump", Strength=bump_strength, Distance=bump_dist, Height=height)
            self.link(b.outputs["Normal"], C._socket(self.bsdf, "Normal"))
        return self.mat


def rough_around(t: Tree, centre: float, spread: float, scale: float = 140.0):
    r = t.n("ShaderNodeMapRange", Value=t.noise(scale), **{"To Min": centre - spread, "To Max": centre + spread})
    return r.outputs["Result"]


def crystal_material(obj, mid: str):
    lk = LOOK[mid]
    t = Tree(obj, f"{mid}_crystal", lk["spec"])
    g = t.attr("grad").outputs["Fac"]
    col = t.ramp(g, [(0.0, lk["base"]), (1.0, lk["tip"])])
    cloud = t.n("ShaderNodeMapRange", Value=t.noise(55.0, 3.0), **{"To Min": 0.9, "To Max": 1.06}).outputs["Result"]
    grey = t.n("ShaderNodeCombineColor", Red=cloud, Green=cloud, Blue=cloud).outputs[0]
    col = t.mix(col, grey, 1.0, "MULTIPLY")
    growth = t.n("ShaderNodeTexWave", Scale=180.0, Distortion=2.0, Vector=t.coord)
    growth.bands_direction = "Z"
    return t.finish(col, rough_around(t, lk["rough"], 0.015), growth.outputs["Fac"], 0.05, 0.0002)


def host_material(obj, mid: str):
    lk = LOOK[mid]
    t = Tree(obj, f"{mid}_host", C.MATTE_SPECULAR)
    host = C.hex_rgba(lk["host"])
    lo = tuple(c * 0.82 for c in host[:3]) + (1.0,)
    hi = tuple(c * 1.12 for c in host[:3]) + (1.0,)
    col = t.ramp(t.noise(70.0, 6.0), [(0.3, lo), (0.7, hi)])
    vor = t.n("ShaderNodeTexVoronoi", Scale=160.0, Vector=t.coord).outputs["Distance"]
    return t.finish(col, rough_around(t, HOST_ROUGH, 0.03), vor, 0.35, 0.0004)


def nodule_material(obj, mid: str):
    lk = LOOK[mid]
    t = Tree(obj, f"{mid}_stone", lk["spec"])
    height = t.noise(160.0, 4.0)
    if mid == "rose_quartz":
        cloud = t.noise(18.0, 5.0)
        col = t.ramp(cloud, [(0.32, lk["base"]), (0.7, lk["tip"])])
        rough = rough_around(t, lk["rough"], 0.03, 40.0)
    elif mid == "turquoise":
        mott = t.ramp(t.noise(30.0, 6.0), [(0.35, lk["base"]), (0.68, lk["tip"])])
        vor = t.n("ShaderNodeTexVoronoi", Scale=55.0, Vector=t.coord)
        vor.feature = "DISTANCE_TO_EDGE"
        wobble = t.math("MULTIPLY", t.noise(90.0), 0.02)
        edge = t.math("ADD", vor.outputs["Distance"], wobble)
        web = t.math("LESS_THAN", edge, 0.028)
        col = t.mix(mott, lk["vein"], web)
        rough = t.math("ADD", rough_around(t, lk["rough"], 0.03), t.math("MULTIPLY", web, 0.18), clamp=True)
        height = t.math("SUBTRACT", height, t.math("MULTIPLY", web, 0.6))
    elif mid == "malachite":
        local = t.attr("local").outputs["Vector"]
        dist = t.n("ShaderNodeVectorMath", Vector=local)
        dist.operation = "LENGTH"
        warp = t.math("ADD", dist.outputs["Value"], t.math("MULTIPLY", t.noise(25.0), 0.08))
        bands = t.math("SINE", t.math("MULTIPLY", warp, 46.0))
        fac = t.math("ADD", t.math("MULTIPLY", bands, 0.5), 0.5)
        col = t.ramp(fac, [(0.2, lk["base"]), (0.55, "2f7d52"), (0.85, lk["tip"])])
        rough = rough_around(t, lk["rough"], 0.04)
        height = t.math("ADD", t.math("MULTIPLY", fac, 0.5), t.math("MULTIPLY", height, 0.5))
    else:   # lapis: dark navy, mottled, a few fine gold pyrite flecks
        mott = t.ramp(t.noise(26.0, 6.0), [(0.35, lk["base"]), (0.7, lk["tip"])])
        vor = t.n("ShaderNodeTexVoronoi", Scale=230.0, Vector=t.coord)
        tiny = t.math("LESS_THAN", vor.outputs["Distance"], 0.19)       # a small fleck per cell...
        cell = t.n("ShaderNodeSeparateColor", Color=vor.outputs["Color"]).outputs[0]
        fleck = t.math("MULTIPLY", t.math("LESS_THAN", cell, 0.14), tiny)   # ...in a few of the cells
        col = t.mix(mott, lk["fleck"], fleck)
        rough = t.math("SUBTRACT", rough_around(t, lk["rough"], 0.03), t.math("MULTIPLY", fleck, 0.15))
        height = t.math("ADD", height, t.math("MULTIPLY", fleck, 0.4))
    return t.finish(col, rough, height, 0.25, 0.0004)


# --- specimens --------------------------------------------------------------------------------

def _cluster_build(mid, rng, count, length, slender, spread, tilt, host_size, flat_top=False, sides=6, tip=0.28):
    # host rock: rounded underside, low flat-ish top the crystals grow from
    host = new_object(f"{mid}_host", lambda bm, grad, local: lump(
        bm, Vector((0, 0, host_size.z * 0.9)), host_size, rng.randint(0, 9999), 0.2, 16, 9,
        flatten_top=host_size.z * 1.35, facet=0.3))

    def crystals(bm, grad, local):
        for i in range(count):
            a = math.tau * i / count + rng.uniform(-0.4, 0.4)
            rr = spread * math.sqrt(rng.uniform(0.0, 1.0)) * (0.35 if i == 0 else 1.0)
            foot = Vector((math.cos(a) * rr, math.sin(a) * rr, host_size.z * 1.6 - rr * 0.45))
            out = Vector((math.cos(a), math.sin(a), 0.0)) * (rr / max(spread, 1e-6))
            axis = (Vector((0, 0, 1)) + out * tilt + Vector((rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), 0))).normalized()
            ln = length * rng.uniform(0.62, 1.0) * (1.15 if i == 0 else 1.0) * (1.0 - 0.35 * rr / max(spread, 1e-6))
            prism(bm, grad, foot, axis, ln, ln * slender, rng, sides, tip, flat_top)

    return new_object(f"{mid}_crystal", crystals), host


def build_specimen(mid: str):
    rng = random.Random(sum(ord(ch) * (i + 1) for i, ch in enumerate(mid)))
    if mid == "quartz":
        cr, host = _cluster_build(mid, rng, 11, 0.042, 0.15, 0.015, 0.62, Vector((0.022, 0.02, 0.01)))
    elif mid == "amethyst":
        cr, host = _cluster_build(mid, rng, 15, 0.024, 0.3, 0.018, 0.95, Vector((0.024, 0.022, 0.011)), tip=0.36)
    elif mid == "citrine":
        cr, host = _cluster_build(mid, rng, 8, 0.034, 0.3, 0.014, 0.62, Vector((0.022, 0.02, 0.01)))
    elif mid == "ruby":
        cr, host = _cluster_build(mid, rng, 8, 0.018, 0.46, 0.017, 0.85, Vector((0.024, 0.022, 0.012)),
                                  flat_top=True, tip=0.0)
    else:
        cr, host = None, None
    parts = []
    if cr is not None:
        shade(cr, 35.0, bevel=0.00035)
        shade(host, 40.0)
        crystal_material(cr, mid)
        host_material(host, mid)
        parts = [cr, host]
    else:
        if mid == "rose_quartz":
            # massive rose quartz: a broken crystal mass, two fractured chunks grown
            # together, flat conchoidal breaks with softly bevelled edges
            def mass(bm, grad, local):
                rock(bm, Vector((0.004, 0, 0.016)), Vector((0.034, 0.028, 0.02)), 41, planes=11, cut=0.8,
                     amt=0.07, seg=22, rings=12, freq=1.2, ridge=0.02)
                rock(bm, Vector((-0.012, 0.006, 0.026)), Vector((0.017, 0.015, 0.014)), 43, planes=7, cut=0.8,
                     amt=0.05, seg=14, rings=8, freq=1.5, ridge=0.015)
            st = new_object(f"{mid}_stone", mass)
            angle = 26.0
        elif mid == "turquoise":
            # raw turquoise nodule: lumpy, with a few broad worn fracture faces
            st = new_object(f"{mid}_stone", lambda bm, grad, local: rock(
                bm, Vector((0, 0, 0.017)), Vector((0.036, 0.031, 0.02)), 58, planes=11, cut=0.93,
                amt=0.13, seg=26, rings=14, freq=1.9, facet=0.75, ridge=0.06))
            angle = 50.0
        elif mid == "lapis":
            # angular cut raw lapis: a few big flat fractures, crisp but bevelled edges
            st = new_object(f"{mid}_stone", lambda bm, grad, local: rock(
                bm, Vector((0, 0, 0.017)), Vector((0.037, 0.03, 0.022)), 77, planes=9, cut=0.78,
                amt=0.05, seg=26, rings=14, freq=1.1, facet=1.0, ridge=0.015))
            angle = 24.0
        else:   # malachite: botryoidal, overlapping rounded bubbles on a small base
            def bubbles(bm, grad, local):
                lump(bm, Vector((0, 0, 0.012)), Vector((0.033, 0.028, 0.013)), 5, 0.1, 14, 7, local=local)
                spots = [(0.0, 0.0, 0.024, 0.016), (0.017, 0.006, 0.02, 0.012), (-0.015, 0.009, 0.019, 0.012),
                         (0.004, -0.016, 0.019, 0.011), (-0.008, -0.01, 0.026, 0.01), (0.012, 0.016, 0.02, 0.009),
                         (-0.019, -0.006, 0.016, 0.009)]
                for i, (x, y, z, r) in enumerate(spots):
                    lump(bm, Vector((x, y, z)), Vector((r, r, r * 0.9)), 100 + i, 0.06, 12, 7, local=local)
            st = new_object(f"{mid}_stone", bubbles)
            angle = 70.0
        shade(st, angle)
        nodule_material(st, mid)
        parts = [st]
    seat(parts)
    return parts


def seat(parts) -> None:
    """Base at z = 0, widest reach FIT x R0."""
    lo = min(C.world_bounds(p)[0].z for p in parts)
    reach = max(math.hypot(v.co.x, v.co.y) for p in parts for v in p.data.vertices)
    k = FIT * R0 / reach
    for p in parts:
        for v in p.data.vertices:
            v.co = Vector((v.co.x * k, v.co.y * k, (v.co.z - lo) * k))
        p.data.update()


def strip_attributes(obj) -> None:
    for a in ("grad", "local"):
        if a in obj.data.attributes:
            obj.data.attributes.remove(obj.data.attributes[a])


def build_mineral(mid: str, out_dir: str, preview_dir: str | None) -> dict:
    C.clear_scene()
    return bake_mineral(mid, build_specimen(mid), out_dir, TEX, preview_dir)


def bake_mineral(mid: str, parts, out_dir: str, size: int, preview_dir: str | None = None) -> dict:
    """Bakes the parts of a specimen, joins them, adds the broken twin, writes <mid>.glb."""
    info = {"mineral": mid, "parts": {}}
    for p in parts:
        crystal = p.name.endswith("_crystal")      # glassy faces: lighter, cleaner AO
        tex = size if crystal or len(parts) == 1 or size == TEX else size // 2
        C.unwrap_non_overlapping_uv(p, size=tex)
        C.bake_pbr(p, size=tex, ao_strength=0.25 if crystal else 0.45, ao_samples=96 if crystal else 48,
                   ao_distance=0.006 if crystal else 0.01)
        info["parts"][p.name] = {"tris": tri_count(p), "rough_mean": p.data.materials[0].get("jk_rough_mean")}
        strip_attributes(p)
    for img in list(bpy.data.images):
        if img.name.endswith("_ao"):
            bpy.data.images.remove(img)
    C.select_only(parts)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = mid
    info["tris"] = tri_count(obj)
    info["texture"] = size
    twin = broken_twin(obj, mid)
    info["broken"] = tri_count(twin)
    path = os.path.join(out_dir, f"{mid}.glb")
    C.export_glb(path, [obj, twin])
    info["bytes"] = os.path.getsize(path)
    if preview_dir:
        os.makedirs(preview_dir, exist_ok=True)
        twin.location.x = 0.09
        C.render_preview(os.path.join(preview_dir, f"{mid}.png"), [obj, twin], size=420, samples=24)
    return info


# --- broken ----------------------------------------------------------------------------------

def _islands(bm):
    left = set(bm.verts)
    while left:
        stack = [left.pop()]
        part = [stack[0]]
        while stack:
            for e in stack.pop().link_edges:
                for v in e.verts:
                    if v in left:
                        left.remove(v)
                        stack.append(v)
                        part.append(v)
        yield part


def _spread(part):
    """(middle, reach, thickness) of some vertices."""
    import numpy as np
    pts = np.array([v.co[:] for v in part])
    mid = pts.mean(0)
    _u, _s, axes = np.linalg.svd(pts - mid, full_matrices=False)
    along = (pts - mid) @ axes.T
    return Vector(mid), float(np.linalg.norm(pts - mid, axis=1).max()), float(np.ptp(along[:, 2]))


def _crystals(bm):
    """The islands of the mesh, each with the thin growth steps that lie on it:
    [[vertices, vertices of a step ...]], biggest first."""
    parts = [(p, *_spread(p)) for p in _islands(bm) if len(p) > 3]
    big = sorted((q for q in parts if q[3] > 0.0013), key=lambda q: -q[2])
    out = [[q[0]] for q in big]
    for p, mid, _reach, thick in parts:
        if thick <= 0.0013 and big:
            i = min(range(len(big)), key=lambda k: (big[k][1] - mid).length / big[k][2])
            out[i].append(p)
    return out


def _loops(edges):
    """Closed rings of vertices along `edges`, in order."""
    left = set(edges)
    while left:
        e = left.pop()
        ring = [e.verts[0], e.verts[1]]
        while True:
            on = next((x for x in ring[-1].link_edges if x in left), None)
            if on is None:
                break
            left.remove(on)
            v = on.other_vert(ring[-1])
            if v is ring[0]:
                break
            ring.append(v)
        if len(ring) >= 3:
            yield ring


def _inside(p, poly) -> bool:
    """Whether `p` lies in the polygon `poly` (2D)."""
    inside = False
    for i in range(len(poly)):
        a, b = poly[i - 1], poly[i]
        if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
            inside = not inside
    return inside


def _snap(bm, uv, part, at: Vector, way: Vector, rng, rough: float) -> None:
    """Cuts `part` (its vertices) off beyond the plane through `at` and closes
    it with an uneven break. The break takes its colour from the skin beside
    it: a patch of a few texels, so its tangents stay sound."""
    edges = {e for v in part for e in v.link_edges}
    faces = {f for v in part for f in v.link_faces}
    open_before = {e for e in edges if e.is_boundary}
    cut = bmesh.ops.bisect_plane(bm, geom=list(set(part) | edges | faces), dist=1e-6, plane_co=at, plane_no=way, clear_outer=True)
    left = {v for v in part if v.is_valid} | {v for v in cut["geom_cut"] if isinstance(v, bmesh.types.BMVert) and v.is_valid}
    rim = [e for e in {e for v in left for e in v.link_edges} if e.is_boundary and e not in open_before and all(abs((v.co - at).dot(way)) < 2e-5 for v in e.verts)]
    if len(rim) < 3:
        return
    side = next(iter(rim[0].link_faces), None)
    base = side.loops[0][uv].uv.copy() if side is not None else Vector((0.5, 0.5))
    mat = side.material_index if side is not None else 0
    _n, u, v = _frame(way)
    new = []
    for loop in _loops(rim):
        c = sum((x.co for x in loop), Vector()) / len(loop)
        r = max((x.co - c).length for x in loop)
        if rough <= 0.0:                                 # a crystal: one shallow hollow
            mid = bm.verts.new(c + way * rng.uniform(-0.26, 0.12) * max(r, 0.003))
            new += [bm.faces.new((loop[i], loop[(i + 1) % len(loop)], mid)) for i in range(len(loop))]
            continue
        # a lump breaks in facets: loose points over the cut, joined to the rim
        flat = [Vector(((x.co - c).dot(u), (x.co - c).dot(v))) for x in loop]
        step = r / 3.6
        for i in range(-4, 5):
            for j in range(-4, 5):
                p = Vector(((i + 0.5 * (j % 2)) * step + rng.uniform(-0.3, 0.3) * step, j * step * 0.87 + rng.uniform(-0.3, 0.3) * step))
                if _inside(p, flat[:len(loop)]) and min((p - q).length for q in flat) > step * 0.45:
                    flat.append(p)
        n = len(loop)
        pts, _e, tris, _a, _b, _c = geometry.delaunay_2d_cdt(flat, [], [list(range(n))], 1, 1e-7)
        if len(pts) != len(flat):
            raise RuntimeError("the rim of a break crosses itself")
        verts = list(loop)
        for p in pts[n:]:
            q = c + u * p.x + v * p.y
            verts.append(bm.verts.new(q + way * rough * r * (0.30 * noise.noise(q * 60.0 + Vector((9, 4, 7))) + rng.uniform(-0.07, 0.03))))
        new += [bm.faces.new([verts[k] for k in t]) for t in tris]
    for f in new:
        f.material_index = mat
        f.smooth = False
        for loop in f.loops:
            d = loop.vert.co - at
            loop[uv].uv = base + Vector((d.dot(u), d.dot(v))) * 0.12


def broken_twin(obj, mid: str):
    """The same specimen after one mistake too many: crystals snapped off at an
    angle, a lump with corners gone. Same materials, same textures."""
    twin = obj.copy()
    twin.data = obj.data.copy()
    twin.name = twin.data.name = f"{mid}_broken"
    bpy.context.scene.collection.objects.link(twin)
    rng = random.Random(len(mid) * 977 + ord(mid[0]))
    bm = bmesh.new()
    bm.from_mesh(twin.data)
    uv = bm.loops.layers.uv.active
    # the crystals stand open in the rock: close their feet, or a break that
    # runs down to there stays open
    for f in bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)["faces"]:
        side = next((g for e in f.edges for g in e.link_faces if g is not f), None)
        if side is not None:
            f.material_index = side.material_index
            base = side.loops[0][uv].uv.copy()
            for i, loop in enumerate(f.loops):
                loop[uv].uv = base + Vector((math.cos(i), math.sin(i))) * 0.0006
    parts = _crystals(bm)
    if not any(m.name.endswith("_crystal") for m in obj.data.materials if m):      # one lump
        for az, el, share in ((-60.0, 40.0, 0.50), (35.0, 28.0, 0.62)):
            a, e = math.radians(az), math.radians(el)
            way = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
            verts = [v for v in bm.verts if v.is_valid]
            c = sum((v.co for v in verts), Vector()) / len(verts)
            far = max((v.co - c).dot(way) for v in verts)
            for group in _crystals(bm):
                _snap(bm, uv, group[0], c + way * far * share, way, rng, 1.0)
    else:
        k = 0
        cuts = []
        for group in parts:
            p = group[0]
            if p[0].link_faces and p[0].link_faces[0].material_index != 0:
                continue                                  # the rock they stand on stays whole
            low, high = min(p, key=lambda v: v.co.length), max(p, key=lambda v: v.co.length)
            axis = high.co - low.co
            if any((low.co - at).dot(way) > 0.0 and (low.co - mid).length < reach * 1.1 for at, way, mid, reach in cuts):
                bmesh.ops.delete(bm, geom=[v for q in group for v in q], context="VERTS")      # it stood on what broke off
                continue
            if axis.length < 0.006:
                continue
            k += 1
            if k % 3 == 0:                                # every third one came through
                continue
            n = axis.normalized()
            tilt = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.55
            at, way = low.co + axis * rng.uniform(0.34, 0.62), (n + tilt).normalized()
            cuts.append((at, way, *_spread(p)[:2]))
            for q in group:
                _snap(bm, uv, q, at, way, rng, 0.0)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(twin.data)
    bm.free()
    if hasattr(twin.data, "use_auto_smooth"):
        twin.data.use_auto_smooth = True
        twin.data.auto_smooth_angle = math.radians(32.0)
    twin.data.update()
    return twin


# --- chips ---------------------------------------------------------------------------------------

def build_chips(out_dir: str, preview_dir: str | None) -> dict:
    """Two small matte rock crumbs, bevelled, neutral light albedo (tinted in Godot)."""
    C.clear_scene()
    objs = []
    for name, seed, size in (("Chip_A", 3, Vector((1.0, 0.8, 0.62))), ("Chip_B", 9, Vector((0.85, 1.0, 0.55)))):
        o = new_object(name, lambda bm, grad, local, seed=seed, size=size: lump(
            bm, Vector((0, 0, 0)), size * CHIP_R0, seed, 0.22, 8, 5, facet=1.0, freq=1.4))
        shade(o, 40.0, bevel=0.0006)
        t = Tree(o, f"{name}_rock", C.MATTE_SPECULAR)
        col = t.ramp(t.noise(900.0, 5.0), [(0.3, "aeaba5"), (0.7, "cbc8c1")])
        t.finish(col, rough_around(t, 0.9, 0.02, 600.0), t.noise(2200.0), 0.3, 0.0001)
        C.unwrap_non_overlapping_uv(o, size=256)
        C.bake_pbr(o, size=256, ao_strength=0.3, ao_samples=16, ao_distance=0.004)
        strip_attributes(o)
        objs.append(o)
    for img in list(bpy.data.images):
        if img.name.endswith("_ao"):
            bpy.data.images.remove(img)
    path = os.path.join(out_dir, "rock_chips.glb")
    C.export_glb(path, objs)
    info = {"chips": {o.name: tri_count(o) for o in objs}, "texture": 256, "bytes": os.path.getsize(path)}
    if preview_dir:
        objs[1].location = (0.025, 0.0, 0.0)
        C.render_preview(os.path.join(preview_dir, "rock_chips.png"), objs, size=256, samples=16)
    return info


def main(argv) -> int:
    out_m, out_c = OUT_MINERALS, OUT_CHIPS
    only = argv[argv.index("--only") + 1] if "--only" in argv else None
    preview = argv[argv.index("--preview") + 1] if "--preview" in argv else None
    if "--out" in argv:
        out_m = out_c = argv[argv.index("--out") + 1]
    for mid in C.MINERALS:
        if only and only != mid:
            continue
        info = build_mineral(mid, out_m, preview)
        assert 600 <= info["tris"] <= 1400, f"{mid}: {info['tris']} triangles"
        print("MINERAL", info)
    if not only or only == "chips":
        print("CHIPS", build_chips(out_c, preview))
    return 0


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    sys.exit(main(args))
