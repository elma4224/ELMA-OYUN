"""The workbench of Jeot Kırıcı and the things on it, as .glb files (Paket 2).

    bash tools/blender/blender.sh tools/blender/build_workbench.py -- [--only NAME] [--out DIR] [--preview DIR]

Writes (sizes, pivots and seating heights match the GDScript props they replace):
  assets/models/bench/workbench.glb     1.6 x 0.8 m bench, top at 0.92 m; meshes Tabletop + Body
  assets/models/bench/work_mat.glb      0.72 x 0.44 m slate rubber mat, 12 mm thick
  assets/models/bench/desk_lamp.glb     articulated lamp; meshes LampBody + LampHead (bulb inside)
  assets/models/bench/hammer.glb        handle along +X, head at x = -0.17 (strike face +Z)
  assets/models/bench/chisel.glb        along +X, tip at x = -0.125, butt at x = 0.08
  assets/models/props/sorting_tray.glb  separate 4-compartment tray (a purchasable upgrade)
  assets/models/props/crack_guide_poster.glb  small angled board clamped to the bench edge

Every part is modelled in Godot axes (x right, y up, z toward the player) and
converted to Blender (x, -z, y); the glTF Y-up export maps it back. Origins sit
at the base centre (Blender z = 0 -> Godot y = 0), except the hand tools, which
keep the origins the bench animation uses.

Each asset is one bevelled mesh (split into named meshes after baking) whose
parts carry their palette colour and PBR values as colour attributes. One
Principled material reads them, adds micro grain, brushed streaks on metal,
the mat's grid channels and the LED / bulb emission mask, and is baked to one
texture set: albedo (sRGB, AO multiplied in), roughness, metallic, OpenGL
normal and emission. The poster's printed face is drawn here (numpy) and baked
on its own 1024 px set.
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

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BENCH_DIR = os.path.join(REPO, "assets", "models", "bench")
PROPS_DIR = os.path.join(REPO, "assets", "models", "props")

# workbench measures (scripts/station/workbench.gd)
WIDTH, DEPTH, TOP_Y, TOP_THICK = 1.6, 0.8, 0.92, 0.1
BUMPER, LEG, LEG_INSET, APRON_H, CABINET_H, CABINET_INSET = 0.11, 0.085, 0.07, 0.03, 0.2, 0.17
MAT_SIZE, MAT_THICK = (0.72, 0.44), 0.012
# lamp (scripts/station/room_parts.gd): head pivot and tilt, bulb inside the shade
LAMP_REACH, LAMP_HEIGHT, LAMP_TILT = 0.52, 0.44, -12.0
# sorting tray
TRAY_W, TRAY_D, TRAY_H, TRAY_PAD = 0.32, 0.21, 0.05, 0.004
# poster paper (m) and texture
PAPER_W, PAPER_H = 0.24, 0.32

# part kinds: colour (sRGB hex), roughness, metallic, emission mask, pattern id
KINDS = {
    "cream": {"c": C.PALETTE["WHITE"], "r": 0.82},
    "panel": {"c": C.PALETTE["WHITE_PANEL"], "r": 0.83},
    "orange": {"c": C.PALETTE["ORANGE"], "r": 0.78},
    "orange_dark": {"c": C.PALETTE["ORANGE_DARK"], "r": 0.78},
    "slate": {"c": C.PALETTE["ANTHRACITE"], "r": 0.66},
    "charcoal": {"c": C.PALETTE["CHARCOAL"], "r": 0.7},
    "rubber": {"c": C.PALETTE["RUBBER"], "r": 0.88},
    "socket": {"c": C.PALETTE["SOCKET_RED"], "r": 0.7},
    "steel": {"c": C.PALETTE["ANTHRACITE"], "r": 0.42, "m": 0.75},
    "steel_mid": {"c": C.PALETTE["STEEL_DARK"], "r": 0.4, "m": 0.78},
    "alu": {"c": C.PALETTE["ALU"], "r": 0.36, "m": 0.8},
    "bolt": {"c": C.PALETTE["BOLT_WALL"], "r": 0.45, "m": 0.6},
    "led_yellow": {"c": C.PALETTE["LED_YELLOW"], "r": 0.5, "e": 1.0},
    "led_cyan": {"c": C.PALETTE["LED_CYAN"], "r": 0.5, "e": 1.0},
    "bulb": {"c": "f2d4ac", "r": 0.45, "e": 1.0},
    "shade_in": {"c": "dcc9b0", "r": 0.7},
    "mat": {"c": C.PALETTE["MAT_SLATE"], "r": 0.9, "p": 1.0},
    "mat_frame": {"c": "414852", "r": 0.9},
    "tray": {"c": C.PALETTE["TRAY_BLUE"], "r": 0.82},
    "tray_pad": {"c": C.PALETTE["MAT_SLATE"], "r": 0.9},
    "recess": {"c": C.PALETTE["CHARCOAL"], "r": 0.86},
}
GRID_COL = C.PALETTE["MAT_GRID"]


# --- Godot-axes helpers ---------------------------------------------------------

def gv(x, y, z) -> Vector:
    """Godot point -> Blender point."""
    return Vector((x, -z, y))


def gdir(v) -> Vector:
    return Vector((v[0], -v[2], v[1]))


def _finish(bm, name: str, kind: str, bevel: float, segs: int, angle: float = 32.0):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    if bevel > 0.0:
        b = obj.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = segs
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(angle)
        b.use_clamp_overlap = True
        C.apply_modifiers(obj)
    tag(obj, kind)
    return obj


def tag(obj, kind: str) -> None:
    """Stores the part's colour and PBR values on every face corner."""
    k = KINDS[kind]
    base = C.hex_rgba(k["c"])
    pbr = (k["r"], k.get("m", 0.0), k.get("e", 0.0), k.get("p", 0.0))
    me = obj.data
    n = len(me.loops)
    for name, val in (("jk_base", base), ("jk_pbr", pbr)):
        a = me.color_attributes.get(name) or me.color_attributes.new(name, "FLOAT_COLOR", "CORNER")
        a.data.foreach_set("color", list(val) * n)


def box(parts, kind, size, centre, bevel=0.004, segs=2, name="part", rot=None):
    """Axis-aligned (or `rot`-rotated, a Blender Matrix) box; size and centre in Godot axes."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    bmesh.ops.scale(bm, vec=Vector((sx, sz, sy)), verts=bm.verts)
    if rot is not None:
        bmesh.ops.transform(bm, matrix=rot, verts=bm.verts)
    bmesh.ops.translate(bm, vec=gv(*centre), verts=bm.verts)
    o = _finish(bm, name, kind, bevel, segs)
    parts.append(o)
    return o


def _axis_matrix(axis_b: Vector) -> Matrix:
    """Rotation taking Blender +Z onto `axis_b`."""
    return Vector((0, 0, 1)).rotation_difference(axis_b.normalized()).to_matrix().to_4x4()


def cyl(parts, kind, r1, r2, length, centre, axis=(0, 1, 0), segs=16, bevel=0.0015, bsegs=2, name="cyl"):
    """Cylinder / cone along `axis` (Godot), r1 at the -axis end."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=length)
    bmesh.ops.transform(bm, matrix=_axis_matrix(gdir(axis)), verts=bm.verts)
    bmesh.ops.translate(bm, vec=gv(*centre), verts=bm.verts)
    o = _finish(bm, name, kind, bevel, bsegs)
    parts.append(o)
    return o


def torus(parts, kind, major, minor, centre, axis=(0, 1, 0), seg=24, ring=8, name="torus"):
    bm = bmesh.new()
    rings = []
    for i in range(seg):
        a = math.tau * i / seg
        row = []
        for j in range(ring):
            b = math.tau * j / ring
            rr = major + minor * math.cos(b)
            row.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), minor * math.sin(b))))
        rings.append(row)
    for i in range(seg):
        for j in range(ring):
            a, b = rings[i], rings[(i + 1) % seg]
            bm.faces.new((a[j], b[j], b[(j + 1) % ring], a[(j + 1) % ring]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.transform(bm, matrix=_axis_matrix(gdir(axis)), verts=bm.verts)
    bmesh.ops.translate(bm, vec=gv(*centre), verts=bm.verts)
    o = _finish(bm, name, kind, 0.0, 0)
    parts.append(o)
    return o


def sphere(parts, kind, radius, centre, scale=(1, 1, 1), seg=16, rings=8, name="sphere"):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=radius)
    bmesh.ops.scale(bm, vec=Vector((scale[0], scale[2], scale[1])), verts=bm.verts)
    bmesh.ops.translate(bm, vec=gv(*centre), verts=bm.verts)
    o = _finish(bm, name, kind, 0.0, 0)
    parts.append(o)
    return o


def bar(parts, kind, a, b, w, h, bevel=0.002, name="bar"):
    """Box from Godot point a to b, `w` wide across (Godot z), `h` thick."""
    pa, pb = gv(*a), gv(*b)
    d = pb - pa
    x = d.normalized()
    up = Vector((0, -1, 0))                      # Godot +z, the width direction
    z = x.cross(up).normalized()
    y = z.cross(x).normalized()
    rot = Matrix((x, y, z)).transposed().to_4x4()
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((d.length, w, h)), verts=bm.verts)
    bmesh.ops.transform(bm, matrix=rot, verts=bm.verts)
    bmesh.ops.translate(bm, vec=(pa + pb) * 0.5, verts=bm.verts)
    o = _finish(bm, name, kind, bevel, 2)
    parts.append(o)
    return o


def hex_bolt(parts, p, n=(0, 1, 0), r=0.0065, h=0.004):
    q = Vector(p) + Vector(n) * (h * 0.5)
    return cyl(parts, "bolt", r, r * 0.92, h, tuple(q), n, segs=6, bevel=0.0008, name="bolt")


def join(parts, name: str):
    C.select_only(parts)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    return obj


def shade(obj, angle: float = 35.0) -> None:
    for p in obj.data.polygons:
        p.use_smooth = True
    if hasattr(obj.data, "use_auto_smooth"):
        obj.data.use_auto_smooth = True
        obj.data.auto_smooth_angle = math.radians(angle)
    tri = obj.modifiers.new("Triangulate", "TRIANGULATE")      # tangents need tris / quads
    tri.quad_method = "BEAUTY"
    tri.ngon_method = "BEAUTY"
    wn = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    wn.keep_sharp = True
    wn.weight = 50
    C.apply_modifiers(obj)


def tri_count(obj) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


# --- material: palette attributes -> Principled (bake source) --------------------------

class Nodes:
    def __init__(self, mat):
        self.nt = mat.node_tree
        self.nt.nodes.clear()

    def n(self, kind, **inputs):
        node = self.nt.nodes.new(kind)
        for k, v in inputs.items():
            if hasattr(v, "is_linked") or hasattr(v, "links"):
                self.nt.links.new(v, node.inputs[k])
            else:
                node.inputs[k].default_value = v
        return node

    def link(self, a, b):
        self.nt.links.new(a, b)

    def math(self, op, a, b=0.0, clamp=False):
        node = self.nt.nodes.new("ShaderNodeMath")
        node.operation = op
        node.use_clamp = clamp
        for i, v in enumerate((a, b)):
            if hasattr(v, "links"):
                self.nt.links.new(v, node.inputs[i])
            else:
                node.inputs[i].default_value = v
        return node.outputs[0]

    def smooth(self, x, e0, e1):
        node = self.nt.nodes.new("ShaderNodeMapRange")
        node.interpolation_type = "SMOOTHSTEP"
        self.nt.links.new(x, node.inputs["Value"])
        node.inputs["From Min"].default_value = e0
        node.inputs["From Max"].default_value = e1
        return node.outputs["Result"]

    def noise(self, vec, scale, detail=4.0):
        return self.n("ShaderNodeTexNoise", Vector=vec, Scale=scale, Detail=detail).outputs["Fac"]


def _grid_mask(t, xyz):
    """Mat grid channels (40 mm), inside the raised frame, top face only."""
    def line(c):
        f = t.math("ABSOLUTE", t.math("SUBTRACT", t.math("FRACT", t.math("ADD", t.math("DIVIDE", c, 0.04), 0.5)), 0.5))
        return t.math("SUBTRACT", 1.0, t.smooth(t.math("MULTIPLY", f, 0.04), 0.0007, 0.0012))
    x, y, z = xyz.outputs[0], xyz.outputs[1], xyz.outputs[2]
    g = t.math("MAXIMUM", line(x), line(y))
    inside = t.math("MULTIPLY", t.math("LESS_THAN", t.math("ABSOLUTE", x), MAT_SIZE[0] / 2 - 0.024),
                    t.math("LESS_THAN", t.math("ABSOLUTE", y), MAT_SIZE[1] / 2 - 0.024))
    top = t.math("GREATER_THAN", z, MAT_THICK - 0.0008)
    return t.math("MULTIPLY", g, t.math("MULTIPLY", inside, top))


def atlas_material(obj, name: str, specular: float, emission_strength: float = 0.0, grain: float = 140.0):
    """Principled source reading jk_base / jk_pbr: grain-varied colour (AO slot),
    roughness +- micro noise and brushed streaks on metal, metallic, emission
    mask, grid channels where the pattern id is 1, fine bump."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    t = Nodes(mat)
    out = t.n("ShaderNodeOutputMaterial")
    bsdf = t.n("ShaderNodeBsdfPrincipled")
    t.link(bsdf.outputs[0], out.inputs["Surface"])
    base = t.n("ShaderNodeAttribute")
    base.attribute_name = "jk_base"
    pbr_a = t.n("ShaderNodeAttribute")
    pbr_a.attribute_name = "jk_pbr"
    pbr = t.n("ShaderNodeSeparateColor", Color=pbr_a.outputs["Color"])
    rough_in, metal, emit = pbr.outputs[0], pbr.outputs[1], pbr.outputs[2]
    pattern = pbr_a.outputs["Alpha"]
    coord = t.n("ShaderNodeTexCoord").outputs["Object"]
    xyz = t.n("ShaderNodeSeparateXYZ", Vector=coord)
    g1 = t.noise(coord, grain, 6.0)
    # brushed streaks: noise stretched along the part (object X), used on metal only
    mapping = t.n("ShaderNodeMapping", Vector=coord)
    mapping.inputs["Scale"].default_value = (4.0, 220.0, 220.0)
    streak = t.noise(mapping.outputs["Vector"], 3.0, 3.0)
    # colour: +-4 % grain, metal streaks, grid lines
    var = t.n("ShaderNodeMapRange", Value=g1)
    var.inputs["From Min"].default_value = 0.3
    var.inputs["From Max"].default_value = 0.7
    var.inputs["To Min"].default_value = 0.96
    var.inputs["To Max"].default_value = 1.04
    col = t.n("ShaderNodeVectorMath", Vector=base.outputs["Color"])
    col.operation = "MULTIPLY"
    t.link(var.outputs["Result"], col.inputs[1])
    grid = t.math("MULTIPLY", _grid_mask(t, xyz), pattern)
    mixg = t.n("ShaderNodeMix", Factor=grid)
    mixg.data_type = "RGBA"
    t.link(col.outputs["Vector"], mixg.inputs[6])
    mixg.inputs[7].default_value = C.hex_rgba(GRID_COL)
    ao_mix = t.n("ShaderNodeMixRGB")
    ao_mix.name = "AO_MULTIPLY"
    ao_mix.blend_type = "MULTIPLY"
    ao_mix.inputs["Fac"].default_value = 0.0
    ao_mix.inputs["Color2"].default_value = (1.0, 1.0, 1.0, 1.0)
    t.link(mixg.outputs[2], ao_mix.inputs["Color1"])
    t.link(ao_mix.outputs["Color"], C._socket(bsdf, "Base Color"))
    # roughness
    r = t.math("ADD", rough_in, t.math("MULTIPLY", t.math("SUBTRACT", g1, 0.5), 0.06))
    r = t.math("ADD", r, t.math("MULTIPLY", t.math("MULTIPLY", t.math("SUBTRACT", streak, 0.5), 0.16), metal))
    r = t.math("ADD", r, t.math("MULTIPLY", grid, -0.04), clamp=True)
    t.link(r, C._socket(bsdf, "Roughness"))
    t.link(metal, C._socket(bsdf, "Metallic"))
    C._socket(bsdf, "Specular IOR Level", "Specular").default_value = specular
    # emission mask: colour x mask, strength applied on the rebuilt material
    if emission_strength > 0.0:
        em = t.n("ShaderNodeVectorMath", Vector=base.outputs["Color"])
        em.operation = "SCALE"
        t.link(emit, em.inputs["Scale"])
        t.link(em.outputs["Vector"], C._socket(bsdf, "Emission Color", "Emission"))
        C._socket(bsdf, "Emission Strength").default_value = 1.0
    # normal: fine grain bump, metal streaks, grid channels pressed in
    fine = t.noise(coord, grain * 4.0, 3.0)
    height = t.math("ADD", t.math("MULTIPLY", fine, 0.3), t.math("MULTIPLY", t.math("MULTIPLY", streak, metal), 0.5))
    height = t.math("SUBTRACT", height, t.math("MULTIPLY", grid, 1.0))
    bump = t.n("ShaderNodeBump", Height=height)
    bump.inputs["Strength"].default_value = 0.22
    bump.inputs["Distance"].default_value = 0.0006
    t.link(bump.outputs["Normal"], C._socket(bsdf, "Normal"))
    mat["jk_spec"] = '{"specular": %.3f, "emission_strength": %.3f}' % (specular, emission_strength)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return mat


def bake_set(obj, size: int, emission: bool, metallic: bool, ao_strength=0.5, ao_distance=0.04, ao_samples=48):
    """Bakes the source material of `obj` into albedo / roughness / normal
    (+ metallic, emission) and rebuilds it textured (common._rebuild_textured).
    Albedo goes through an Emission pass so metal parts keep their colour."""
    import json
    mat = obj.data.materials[0]
    s = json.loads(mat.get("jk_spec", "{}"))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 8
    scene.cycles.use_denoising = False
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tag_ = obj.name
    margin = C.BAKE_MARGIN_PX
    imgs = {}
    if ao_strength > 0.0:
        scene.cycles.samples = ao_samples
        if scene.world is None:
            scene.world = bpy.data.worlds.new("World")
        scene.world.light_settings.distance = ao_distance
        ao = C._bake_image(f"{tag_}_ao", size, non_color=True)
        C._bake(obj, mat, ao, "AO", margin)
        scene.cycles.samples = 8
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = ao
        mix = nt.nodes["AO_MULTIPLY"]
        nt.links.new(node.outputs["Color"], mix.inputs["Color2"])
        mix.inputs["Fac"].default_value = ao_strength
    imgs["albedo"] = C._bake_image(f"{tag_}_albedo", size, non_color=False)
    C._bake_through_emission(obj, mat, bsdf, "Base Color", imgs["albedo"], margin)
    imgs["roughness"] = C._bake_image(f"{tag_}_roughness", size, non_color=True)
    C._bake_through_emission(obj, mat, bsdf, "Roughness", imgs["roughness"], margin)
    imgs["normal"] = C._bake_image(f"{tag_}_normal", size, non_color=True)
    C._bake(obj, mat, imgs["normal"], "NORMAL", margin, normal_space="TANGENT",
            normal_r="POS_X", normal_g="POS_Y", normal_b="POS_Z")
    if metallic:
        imgs["metallic"] = C._bake_image(f"{tag_}_metallic", size, non_color=True)
        C._bake_through_emission(obj, mat, bsdf, "Metallic", imgs["metallic"], margin)
    if emission:
        imgs["emission"] = C._bake_image(f"{tag_}_emission", size, non_color=False)
        C._bake(obj, mat, imgs["emission"], "EMIT", margin)
    C._albedo_guard(imgs["albedo"])
    for img in imgs.values():
        img.pack()
    C._rebuild_textured(mat, imgs, s)
    for img in list(bpy.data.images):
        if img.name.endswith("_ao"):
            bpy.data.images.remove(img)
    return imgs


def split_by(obj, groups: dict):
    """Splits a baked object into named meshes by the face index sets in `groups`
    ({name: set of polygon indices}); all keep the shared material."""
    out = []
    for name, keep in groups.items():
        o = obj.copy()
        o.data = obj.data.copy()
        bpy.context.scene.collection.objects.link(o)
        o.name = name
        o.data.name = name
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
        bm.to_mesh(o.data)
        bm.free()
        out.append(o)
    bpy.data.objects.remove(obj, do_unlink=True)
    return out


def strip(objs) -> None:
    for o in objs:
        for a in ("jk_base", "jk_pbr"):
            if a in o.data.color_attributes:
                o.data.color_attributes.remove(o.data.color_attributes[a])


def finish(name: str, parts, size: int, specular: float, out_path: str, emission: float = 0.0,
           groups=None, angle: float = 35.0, ao_distance: float = 0.04, ao_strength: float = 0.5):
    """Join, shade, unwrap, bake, (split), export. `groups` maps output mesh
    names to the source parts that go in each."""
    metal = any(p.data.color_attributes["jk_pbr"].data[0].color[1] > 0.0 for p in parts)
    owner = []
    for i, p in enumerate(parts):
        owner.extend([i] * len(p.data.polygons))
    obj = join(parts, name)
    shade(obj, angle)
    C.unwrap_non_overlapping_uv(obj, size=size)
    atlas_material(obj, f"{name}_mat", specular, emission)
    bake_set(obj, size, emission > 0.0, metal, ao_strength=ao_strength, ao_distance=ao_distance)
    if groups:
        # face ownership after triangulation: map each triangle back through its source part
        idx = {id(p): i for i, p in enumerate(parts)}
        objs = _split_groups(obj, groups, idx)
    else:
        objs = [obj]
    strip(objs)
    C.export_glb(out_path, objs)
    return objs


def _split_groups(obj, groups, idx):
    part_of = obj.data.attributes["jk_part"].data
    sets = {}
    for name, members in groups.items():
        want = {idx[id(p)] for p in members}
        sets[name] = {p.index for p in obj.data.polygons if part_of[p.index].value in want}
    objs = split_by(obj, sets)
    for o in objs:
        if "jk_part" in o.data.attributes:
            o.data.attributes.remove(o.data.attributes["jk_part"])
    return objs


def mark_parts(parts) -> None:
    """Face int attribute jk_part = index of the source part (survives join/triangulate)."""
    for i, p in enumerate(parts):
        a = p.data.attributes.get("jk_part") or p.data.attributes.new("jk_part", "INT", "FACE")
        a.data.foreach_set("value", [i] * len(p.data.polygons))


# --- workbench -----------------------------------------------------------------------------

def build_workbench(out_dir):
    parts = []
    hx, hz = WIDTH / 2.0, DEPTH / 2.0
    y = TOP_Y - TOP_THICK / 2.0
    top = box(parts, "cream", (WIDTH - 0.02, TOP_THICK, DEPTH - 0.02), (0, y, 0), 0.014, 3, "Tabletop")
    for sx in (-1, 1):
        for sz in (-1, 1):
            p = (sx * (hx - BUMPER / 2.0 + 0.012), y, sz * (hz - BUMPER / 2.0 + 0.012))
            box(parts, "orange", (BUMPER, TOP_THICK + 0.024, BUMPER), p, 0.016, 3, "Bumper")
            hex_bolt(parts, (p[0] + sx * 0.02, y + TOP_THICK / 2 + 0.012, p[2] + sz * 0.02))
            hex_bolt(parts, (p[0], y, p[2] + sz * BUMPER / 2.0), (0, 0, sz))
    # front fascia: power LED bar and the cyan status light
    z = hz - 0.01
    x0 = -hx + 0.24
    box(parts, "charcoal", (0.2, 0.045, 0.012), (x0, y, z), 0.004, 2, "PowerBarFrame")
    for i in range(6):
        box(parts, "led_yellow", (0.024, 0.026, 0.006), (x0 - 0.075 + 0.03 * i, y, z + 0.006), 0.0015, 2, "PowerSegment")
    box(parts, "charcoal", (0.07, 0.03, 0.012), (x0 + 0.17, y, z), 0.004, 2, "StatusHousing")
    box(parts, "led_cyan", (0.05, 0.016, 0.006), (x0 + 0.17, y, z + 0.006), 0.004, 3, "StatusLight")
    # apron, cabinet, drawers with dark slate grips and rails
    w = WIDTH - 2.0 * CABINET_INSET
    box(parts, "slate", (WIDTH - 0.12, APRON_H, DEPTH - 0.12), (0, TOP_Y - TOP_THICK - APRON_H / 2, 0), 0.006, 2, "Apron")
    cy = TOP_Y - TOP_THICK - APRON_H - CABINET_H / 2.0
    depth = DEPTH - 0.16
    box(parts, "panel", (w, CABINET_H, depth), (0, cy, -0.01), 0.012, 3, "Cabinet")
    front_z = depth / 2.0 - 0.01
    dw = w / 3.0 - 0.02
    for i in range(2):
        x = -w / 2.0 + dw / 2.0 + 0.012 + i * (dw + 0.012)
        box(parts, "cream", (dw, CABINET_H - 0.04, 0.02), (x, cy, front_z + 0.006), 0.008, 3, "Drawer")
        box(parts, "slate", (dw * 0.42, 0.018, 0.014), (x, cy + 0.035, front_z + 0.022), 0.005, 3, "DrawerGrip")
        for sx in (-1, 1):
            box(parts, "slate", (0.006, CABINET_H - 0.05, 0.008), (x + sx * (dw / 2.0 + 0.003), cy, front_z + 0.006), 0.002, 2, "DrawerRail")
            for sy in (-1, 1):
                hex_bolt(parts, (x + sx * (dw / 2.0 - 0.018), cy + sy * (CABINET_H / 2.0 - 0.036), front_z + 0.016), (0, 0, 1), 0.005)
    # side tool rack in the right third: screwdrivers, wrenches, a coiled cable
    cx = w / 2.0 - dw / 2.0 - 0.012
    rz = front_z + 0.008
    box(parts, "slate", (dw, CABINET_H - 0.04, 0.014), (cx, cy, rz), 0.005, 2, "RackPanel")
    box(parts, "charcoal", (dw - 0.03, 0.018, 0.008), (cx, cy + 0.05, rz + 0.01), 0.003, 2, "RackRail")
    for i in range(2):
        x = cx - dw / 2.0 + 0.04 + i * 0.035
        cyl(parts, "orange", 0.009, 0.011, 0.055, (x, cy + 0.03, rz + 0.02), segs=10, name="Driver")
        cyl(parts, "alu", 0.003, 0.003, 0.05, (x, cy - 0.022, rz + 0.02), segs=6, bevel=0.0, name="DriverShaft")
    for i in range(2):
        x = cx - dw / 2.0 + 0.125 + i * 0.04
        box(parts, "alu", (0.012, 0.085, 0.005), (x, cy, rz + 0.016), 0.0015, 2, "Wrench")
        torus(parts, "alu", 0.0125, 0.0045, (x, cy - 0.05, rz + 0.016), (0, 0, 1), 16, 6, "WrenchRing")
    hook_x = cx + dw / 2.0 - 0.045
    box(parts, "charcoal", (0.014, 0.03, 0.04), (hook_x, cy + 0.05, rz + 0.022), 0.004, 2, "Hook")
    for k in range(3):
        torus(parts, "rubber", 0.03, 0.0042, (hook_x, cy - k * 0.004, rz + 0.04 + k * 0.006), (0, 0, 1), 20, 6, "Coil")
    for sx in (-1, 1):
        for sy in (-1, 1):
            hex_bolt(parts, (cx + sx * (dw / 2.0 - 0.015), cy + sy * (CABINET_H / 2.0 - 0.035), rz + 0.007), (0, 0, 1), 0.005)
    # legs: orange, slate collars and foot pads, red power sockets on the front pair
    lx, lz = hx - LEG_INSET, hz - LEG_INSET
    leg_top = TOP_Y - TOP_THICK
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, zz = sx * lx, sz * lz
            box(parts, "orange", (LEG, leg_top, LEG), (x, leg_top / 2.0, zz), 0.012, 3, "Leg")
            box(parts, "slate", (LEG + 0.02, 0.06, LEG + 0.02), (x, leg_top - 0.03, zz), 0.008, 2, "Collar")
            box(parts, "slate", (LEG + 0.03, 0.04, LEG + 0.03), (x, 0.02, zz), 0.01, 2, "FootPad")
            box(parts, "rubber", (LEG + 0.022, 0.006, LEG + 0.022), (x, 0.003, zz), 0.002, 2, "Foot")
            if sz > 0:
                torus(parts, "socket", 0.022, 0.006, (x, cy, zz + LEG / 2.0 + 0.004), (0, 0, 1), 20, 8, "Socket")
                cyl(parts, "charcoal", 0.016, 0.016, 0.006, (x, cy, zz + LEG / 2.0 + 0.002), (0, 0, 1), 16, 0.001, 1, "SocketHole")
    box(parts, "orange", (2.0 * lx - LEG, 0.05, 0.04), (0, 0.2, -lz), 0.01, 3, "CrossbarBack")
    for sx in (-1, 1):
        box(parts, "orange", (0.04, 0.05, 2.0 * lz - LEG), (sx * lx, 0.2, 0), 0.01, 3, "CrossbarSide")
        for sz in (-1, 1):
            box(parts, "slate", (LEG + 0.016, 0.07, LEG + 0.016), (sx * lx, 0.2, sz * lz), 0.008, 2, "Clamp")
    mark_parts(parts)
    body = [p for p in parts if p is not top]
    return finish("workbench", parts, 1024, C.MATTE_SPECULAR, os.path.join(out_dir, "workbench.glb"),
                  emission=1.0, groups={"Tabletop": [top], "Body": body}, ao_distance=0.05)


def build_work_mat(out_dir):
    parts = []
    sx, sz = MAT_SIZE
    box(parts, "mat", (sx, MAT_THICK, sz), (0, MAT_THICK / 2.0, 0), 0.004, 3, "MatBody")
    f = 0.018
    lip = 0.0015
    for s in (-1, 1):
        box(parts, "mat_frame", (sx - 0.006, lip * 2, f), (0, MAT_THICK, s * (sz / 2.0 - f / 2.0 - 0.003)), 0.0012, 2, "FrameX")
        box(parts, "mat_frame", (f, lip * 2, sz - 0.006 - 2 * f), (s * (sx / 2.0 - f / 2.0 - 0.003), MAT_THICK, 0), 0.0012, 2, "FrameZ")
    return finish("work_mat", parts, 1024, C.MATTE_SPECULAR, os.path.join(out_dir, "work_mat.glb"),
                  angle=40.0, ao_distance=0.01, ao_strength=0.4)


def lamp_head_matrix() -> Matrix:
    """Godot head transform (translate p2, rotate z by LAMP_TILT) in Blender axes."""
    p2 = gv(-LAMP_REACH, LAMP_HEIGHT - 0.03, 0)
    return Matrix.Translation(p2) @ Matrix.Rotation(math.radians(-LAMP_TILT), 4, "Y")


def build_desk_lamp(out_dir):
    parts = []
    box(parts, "orange", (0.15, 0.03, 0.15), (0, 0.015, 0), 0.01, 3, "LampBase")
    for sx in (-1, 1):
        for sz in (-1, 1):
            hex_bolt(parts, (sx * 0.055, 0.03, sz * 0.055))
    cyl(parts, "steel", 0.04, 0.034, 0.04, (0, 0.05, 0), segs=20, name="Turret")
    p0 = (0, 0.095, 0)
    p1 = (-0.07, LAMP_HEIGHT, 0)
    p2 = (-LAMP_REACH, LAMP_HEIGHT - 0.03, 0)
    for zz in (-0.016, 0.016):
        bar(parts, "alu", (p0[0], p0[1], zz), (p1[0], p1[1], zz), 0.008, 0.016, 0.003, "ArmLow")
        bar(parts, "alu", (p1[0], p1[1], zz), (p2[0], p2[1], zz), 0.008, 0.014, 0.003, "ArmHigh")
    a = Vector(p0).lerp(Vector(p1), 0.15) + Vector((0.02, 0, 0))
    b = Vector(p0).lerp(Vector(p1), 0.7) + Vector((0.02, 0, 0))
    bar(parts, "steel_mid", tuple(a), tuple(b), 0.008, 0.008, 0.002, "Spring")
    for p in (p0, p1, p2):
        cyl(parts, "steel", 0.024, 0.024, 0.056, p, (0, 0, 1), 18, 0.003, 2, "Joint")
        cyl(parts, "alu", 0.01, 0.01, 0.062, p, (0, 0, 1), 6, 0.001, 1, "JointPin")
    n_body = len(parts)
    # head, built in head space then posed
    head = []
    cyl(head, "steel", 0.014, 0.014, 0.05, (0, -0.03, 0), segs=10, name="Neck")
    cyl(head, "orange_dark", 0.042, 0.04, 0.03, (0, -0.06, 0), segs=24, name="ShadeCap")
    shade_obj = _bell(head)
    torus(head, "orange_dark", 0.101, 0.005, (0, -0.175, 0), (0, 1, 0), 32, 8, "ShadeRim")
    cyl(head, "slate", 0.016, 0.016, 0.02, (0, -0.093, 0), segs=12, name="Socket")
    sphere(head, "bulb", 0.032, (0, -0.13, 0), (1, 0.78, 1), 18, 10, "Bulb")
    m = lamp_head_matrix()
    for o in head:
        o.data.transform(m)
    del shade_obj
    parts += head
    mark_parts(parts)
    return finish("desk_lamp", parts, 1024, 0.3, os.path.join(out_dir, "desk_lamp.glb"), emission=1.3,
                  groups={"LampBody": parts[:n_body], "LampHead": parts[n_body:]}, ao_distance=0.03)


def _bell(parts):
    """Open bell shade with a wall: orange outside, warm pale inside."""
    segs = 32
    r_top, r_bot, y_top, y_bot, wall = 0.042, 0.1, -0.075, -0.175, 0.0025
    for kind, off, flip in (("orange", 0.0, False), ("shade_in", -wall, True)):
        bm = bmesh.new()
        ring_t, ring_b = [], []
        for i in range(segs):
            a = math.tau * i / segs
            for rr, yy, ring in ((r_top + off, y_top, ring_t), (r_bot + off, y_bot, ring_b)):
                ring.append(bm.verts.new(gv(rr * math.cos(a), yy, rr * math.sin(a))))
        # 3 rings so the curve of the bell reads (slight flare toward the mouth)
        mids = []
        for i in range(segs):
            a = math.tau * i / segs
            rr = 0.62 * (r_top + off) + 0.38 * (r_bot + off) - 0.004
            mids.append(bm.verts.new(gv(rr * math.cos(a), y_top + 0.45 * (y_bot - y_top), rr * math.sin(a))))
        for i in range(segs):
            j = (i + 1) % segs
            for a_, b_ in ((ring_t, mids), (mids, ring_b)):
                f = (a_[i], a_[j], b_[j], b_[i])
                bm.faces.new(f[::-1] if flip else f)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if flip:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        o = _finish(bm, "Shade" if not flip else "ShadeInner", kind, 0.0, 0)
        parts.append(o)
    return parts[-1]


def build_hammer(out_dir):
    parts = []
    hx, hy = -0.17, 0.035
    box(parts, "steel", (0.07, 0.07, 0.163), (hx, hy, -0.0015), 0.012, 3, "Head")
    box(parts, "alu", (0.074, 0.064, 0.022), (hx, hy, 0.088), 0.009, 3, "StrikeFace")       # face plane z = 0.099
    box(parts, "alu", (0.062, 0.03, 0.014), (hx, hy, -0.089), 0.006, 3, "Peen")
    box(parts, "steel_mid", (0.05, 0.062, 0.062), (-0.115, hy, 0), 0.01, 3, "Adapter")
    for z in (-0.016, 0.016):
        hex_bolt(parts, (-0.115, hy + 0.031, z), r=0.006)
    cyl(parts, "steel", 0.026, 0.024, 0.024, (-0.078, 0.034, 0), (1, 0, 0), 20, 0.003, 2, "Ferrule")
    # ergonomic handle: slight waist and swell, dark grip with orange bands
    x0, x1 = -0.066, 0.165
    prof = [(0.0, 0.021), (0.25, 0.0225), (0.55, 0.021), (0.85, 0.0245), (1.0, 0.0235)]
    bm = bmesh.new()
    segs = 20
    rings = []
    for t, r in prof:
        x = x0 + (x1 - x0) * t
        rings.append([bm.verts.new(gv(x, 0.034 + r * math.sin(math.tau * i / segs), r * math.cos(math.tau * i / segs)))
                      for i in range(segs)])
    for a, b in zip(rings, rings[1:]):
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    parts.append(_finish(bm, "Grip", "rubber", 0.002, 2))
    for i, x in enumerate((-0.03, 0.02, 0.07, 0.12)):
        cyl(parts, "orange", 0.0245 if i < 3 else 0.026, 0.0245 if i < 3 else 0.026, 0.014, (x, 0.034, 0), (1, 0, 0), 20, 0.002, 2, "Band")
    cyl(parts, "orange", 0.027, 0.025, 0.02, (0.172, 0.034, 0), (1, 0, 0), 20, 0.004, 2, "EndCap")
    _drop_to_zero(parts)
    return finish("hammer", parts, 512, 0.35, os.path.join(out_dir, "hammer.glb"), angle=38.0, ao_distance=0.015)


def _drop_to_zero(parts) -> None:
    """The bench animation keeps the tool origins: assert the lowest point is at y = 0
    (hammer head bottom / chisel grip bottom), nothing below."""
    lo = min(C.world_bounds(p)[0].z for p in parts)
    assert -0.0015 < lo < 0.0015, f"lowest point {lo:.4f} m, expected 0"


def build_chisel(out_dir):
    parts = []
    y = 0.018
    cyl(parts, "rubber", 0.017, 0.0155, 0.1, (0.03, y, 0), (1, 0, 0), 18, 0.004, 3, "Grip")
    for x in (0.0, 0.028, 0.056):
        cyl(parts, "charcoal", 0.0175, 0.0175, 0.004, (x, y, 0), (1, 0, 0), 18, 0.001, 1, "Rib")
    cyl(parts, "orange", 0.019, 0.019, 0.008, (-0.022, y, 0), (1, 0, 0), 20, 0.0025, 2, "Guard")
    cyl(parts, "steel", 0.011, 0.013, 0.014, (-0.032, y, 0), (1, 0, 0), 14, 0.0015, 2, "Ferrule")
    cyl(parts, "alu", 0.006, 0.006, 0.058, (-0.066, y, 0), (1, 0, 0), 10, 0.0008, 1, "Shaft")
    # flat-ground blade: full thickness at the shaft, ground to a thin edge at the tip (x = -0.125)
    bm = bmesh.new()
    x_root, x_tip = -0.09, -0.125
    w, t0, t1 = 0.011, 0.0042, 0.0008
    pts = []
    for x, t in ((x_root, t0), (x_tip, t1)):
        for sy in (-1, 1):
            for sz in (-1, 1):
                pts.append(bm.verts.new(gv(x, y + sy * t, sz * w)))
    v = pts
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([v[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    parts.append(_finish(bm, "Blade", "alu", 0.0006, 2))
    _drop_to_zero(parts)
    return finish("chisel", parts, 512, 0.35, os.path.join(out_dir, "chisel.glb"), angle=38.0, ao_distance=0.01)


# --- sorting tray (separate purchasable prop) -------------------------------------------------

def build_sorting_tray(out_dir):
    parts = []
    w, d, h, pad = TRAY_W, TRAY_D, TRAY_H, TRAY_PAD
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(parts, "tray_pad", (0.04, pad, 0.04), (sx * (w / 2 - 0.03), pad / 2, sz * (d / 2 - 0.03)), 0.001, 2, "Pad")
    box(parts, "tray", (w, 0.014, d), (0, pad + 0.007, 0), 0.004, 2, "Base")
    for sz in (-1, 1):
        box(parts, "tray", (w, h, 0.014), (0, pad + h / 2, sz * (d / 2 - 0.007)), 0.004, 3, "WallZ")
    for sx in (-1, 1):
        box(parts, "tray", (0.014, h, d), (sx * (w / 2 - 0.007), pad + h / 2, 0), 0.004, 3, "WallX")
        box(parts, "recess", (0.004, 0.014, 0.09), (sx * (w / 2 + 0.0008), pad + h * 0.62, 0), 0.0015, 2, "GripRecess")
    box(parts, "tray", (w - 0.02, h * 0.8, 0.008), (0, pad + h * 0.4, 0), 0.003, 2, "DividerX")
    box(parts, "tray", (0.008, h * 0.8, d - 0.02), (0, pad + h * 0.4, 0), 0.003, 2, "DividerZ")
    for sx in (-1, 1):
        for sz in (-1, 1):
            p = (sx * (w / 2 - 0.012), pad + 0.032, sz * (d / 2 - 0.012))
            box(parts, "orange", (0.046, 0.064, 0.046), p, 0.01, 3, "Bumper")
            hex_bolt(parts, (p[0], p[1] + 0.032, p[2]), r=0.0055)
    return finish("sorting_tray", parts, 512, C.MATTE_SPECULAR, os.path.join(out_dir, "sorting_tray.glb"),
                  ao_distance=0.02)


# --- crack guide poster ---------------------------------------------------------------------

POSTER_LEAN = 14.0        # board leans back (deg)
BOARD_Y = 0.085           # board bottom above the bench top
BOARD_YAW = 40.0          # the board turns toward the BENCH camera; the clamp stays square to the edge
BOARD_OUT = -0.08         # board centre left of the clamp (Godot x): it hangs beside the bench, clear of the tray


def _board_matrix() -> Matrix:
    """Board space (x across, y up the board, z out of the face) -> Blender."""
    lean = Matrix.Rotation(math.radians(-POSTER_LEAN), 4, "X")  # top leans back (Godot -z)
    yaw = Matrix.Rotation(math.radians(BOARD_YAW), 4, "Z")      # Godot yaw: +z turns toward +x
    return Matrix.Translation(gv(BOARD_OUT, BOARD_Y, 0)) @ yaw @ lean


def build_poster(out_dir):
    fw, fh = PAPER_W + 0.024, PAPER_H + 0.024
    stand = []
    # clamp on the bench edge: top jaw on the bench, plate down the edge, screw jaw
    box(stand, "slate", (0.05, 0.012, 0.07), (0.0, 0.006, 0), 0.003, 2, "ClampTop")
    # (the tabletop is TOP_THICK thick: the lower jaw's pad touches its underside)
    box(stand, "slate", (0.012, 0.126, 0.07), (-0.031, -0.051, 0), 0.003, 2, "ClampPlate")
    box(stand, "slate", (0.05, 0.012, 0.05), (0.0, -TOP_THICK - 0.009, 0), 0.003, 2, "ClampJaw")
    cyl(stand, "steel", 0.0045, 0.0045, 0.024, (0.0, -TOP_THICK - 0.0135, 0), (0, 1, 0), 10, 0.0008, 1, "Screw")
    cyl(stand, "rubber", 0.009, 0.009, 0.003, (0.0, -TOP_THICK - 0.0015, 0), (0, 1, 0), 12, 0.0006, 1, "Pad")
    cyl(stand, "orange", 0.011, 0.011, 0.008, (0.0, -TOP_THICK - 0.03, 0), (0, 1, 0), 14, 0.002, 2, "Knob")
    board = []
    box(board, "slate", (fw, fh, 0.01), (0, fh / 2, -0.005), 0.003, 2, "Frame")
    t = 0.012
    for s in (-1, 1):
        box(board, "slate", (fw, t, 0.004), (0, fh / 2 + s * (fh / 2 - t / 2), 0.002), 0.0012, 2, "FrameH")
        box(board, "slate", (t, fh - 2 * t, 0.004), (s * (fw / 2 - t / 2), fh / 2, 0.002), 0.0012, 2, "FrameV")
    for sx in (-1, 1):
        for sy in (0, 1):
            box(board, "orange", (0.024, 0.024, 0.006), (sx * (fw / 2 - 0.009), 0.009 + sy * (fh - 0.018), 0.004), 0.003, 2, "Clip")
    m = _board_matrix()
    for o in board:
        o.data.transform(m)
    # post from the clamp to the back of the board, with a slate hinge block
    back = m @ gv(0, 0.03, -0.01)
    bar(stand, "steel", (0.0, 0.012, 0.0), (back.x, back.z, -back.y), 0.012, 0.012, 0.002, "Post")
    hinge = m @ gv(0, 0.03, -0.016)
    box(stand, "slate", (0.04, 0.02, 0.016), (hinge.x, hinge.z, -hinge.y), 0.003, 2, "Hinge")
    parts = stand + board
    obj = join(parts, "PosterStand")
    shade(obj, 35.0)
    C.unwrap_non_overlapping_uv(obj, size=512)
    atlas_material(obj, "poster_stand_mat", C.MATTE_SPECULAR)
    bake_set(obj, 512, False, True, ao_distance=0.02)
    strip([obj])
    face = build_poster_face(m)
    path = os.path.join(out_dir, "crack_guide_poster.glb")
    C.export_glb(path, [obj, face])
    return [obj, face]


def build_poster_face(m: Matrix):
    """The printed guide: a UV-mapped sheet just in front of the frame."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    hw, z = PAPER_W / 2, 0.0006
    vs = [bm.verts.new(gv(x, y, z)) for x, y in ((-hw, 0.012), (hw, 0.012), (hw, 0.012 + PAPER_H), (-hw, 0.012 + PAPER_H))]
    f = bm.faces.new(vs)
    for loop, (u, v) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[uv].uv = (u, v)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if f.normal.dot(Vector((0, -1, 0))) < 0:            # must face Godot +z (Blender -y)
        bmesh.ops.reverse_faces(bm, faces=[f])
    mesh = bpy.data.meshes.new("PosterFace")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("PosterFace", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.transform(m)
    # subdivide a little so the AO/normal bake has something to work with
    sub = obj.modifiers.new("Sub", "SUBSURF")
    sub.subdivision_type = "SIMPLE"
    sub.levels = 2
    C.apply_modifiers(obj)
    for p in obj.data.polygons:
        p.use_smooth = True
    tri = obj.modifiers.new("Triangulate", "TRIANGULATE")
    C.apply_modifiers(obj)
    art = C.array_image("poster_art_src", poster_art(1024))
    art.colorspace_settings.name = "Non-Color"        # linear values, drawn in numpy
    mat = bpy.data.materials.new("crack_guide_paper")
    mat.use_nodes = True
    t = Nodes(mat)
    out = t.n("ShaderNodeOutputMaterial")
    bsdf = t.n("ShaderNodeBsdfPrincipled")
    t.link(bsdf.outputs[0], out.inputs["Surface"])
    tex = t.n("ShaderNodeTexImage")
    tex.image = art
    tex.interpolation = "Cubic"
    coord = t.n("ShaderNodeTexCoord").outputs["Object"]
    g = t.noise(coord, 900.0, 6.0)
    var = t.n("ShaderNodeMapRange", Value=g)
    var.inputs["From Min"].default_value = 0.3
    var.inputs["From Max"].default_value = 0.7
    var.inputs["To Min"].default_value = 0.97
    var.inputs["To Max"].default_value = 1.03
    col = t.n("ShaderNodeVectorMath", Vector=tex.outputs["Color"])
    col.operation = "MULTIPLY"
    t.link(var.outputs["Result"], col.inputs[1])
    ao_mix = t.n("ShaderNodeMixRGB")
    ao_mix.name = "AO_MULTIPLY"
    ao_mix.blend_type = "MULTIPLY"
    ao_mix.inputs["Fac"].default_value = 0.0
    ao_mix.inputs["Color2"].default_value = (1, 1, 1, 1)
    t.link(col.outputs["Vector"], ao_mix.inputs["Color1"])
    t.link(ao_mix.outputs["Color"], C._socket(bsdf, "Base Color"))
    r = t.math("ADD", 0.86, t.math("MULTIPLY", t.math("SUBTRACT", g, 0.5), 0.05), clamp=True)
    t.link(r, C._socket(bsdf, "Roughness"))
    C._socket(bsdf, "Specular IOR Level", "Specular").default_value = C.MATTE_SPECULAR
    bump = t.n("ShaderNodeBump", Height=t.noise(coord, 2600.0, 2.0))
    bump.inputs["Strength"].default_value = 0.12
    bump.inputs["Distance"].default_value = 0.0002
    t.link(bump.outputs["Normal"], C._socket(bsdf, "Normal"))
    mat["jk_spec"] = '{"specular": %.3f}' % C.MATTE_SPECULAR
    obj.data.materials.append(mat)
    bake_set(obj, 1024, False, False, ao_strength=0.0)
    bpy.data.images.remove(art)
    return obj


# --- poster artwork (numpy, linear colour) ------------------------------------------------------

def poster_art(px: int):
    """The four crack tricks as clean icons on matte paper. Rows top to bottom:
    standart_gri (seam notch), kumtasi_kehribar (crossing vein knot),
    arduvaz_mavi (wandering warm spot), demir_murdum (hidden vein: listen for the click)."""
    import numpy as np
    W, H = PAPER_W, PAPER_H
    ys, xs = np.mgrid[0:px, 0:px].astype(np.float32)
    X = (xs + 0.5) / px * W                     # metres from the left
    Y = H - (ys + 0.5) / px * H                 # metres from the top (row 0 = bottom of the image)
    aa = W / px * 0.9

    def lin(h):
        return np.array(C.hex_rgba(h)[:3], dtype=np.float32)

    paper, ink, orange = lin("d6d0c4"), lin("383e46"), lin("c96f40")
    img = np.empty((px, px, 3), np.float32)
    img[:] = paper
    # soft vignette of the paper
    img *= (1.0 - 0.05 * (((X - W / 2) / W) ** 2 + ((Y - H / 2) / H) ** 2))[..., None]

    def put(mask, col, alpha=1.0):
        m = np.clip(mask, 0.0, 1.0)[..., None] * alpha
        img[:] = img * (1.0 - m) + col * m

    def sm(e0, e1, x):
        t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)

    def disc(cx, cy, r):
        return 1.0 - sm(r - aa, r + aa, np.hypot(X - cx, Y - cy))

    def ring(cx, cy, r, w):
        return 1.0 - sm(w / 2 - aa, w / 2 + aa, np.abs(np.hypot(X - cx, Y - cy) - r))

    def seg_d(ax, ay, bx, by):
        dx, dy = bx - ax, by - ay
        t = np.clip(((X - ax) * dx + (Y - ay) * dy) / (dx * dx + dy * dy), 0.0, 1.0)
        return np.hypot(X - ax - t * dx, Y - ay - t * dy), t

    def seg(ax, ay, bx, by, w, dash=0.0):
        d, t = seg_d(ax, ay, bx, by)
        m = 1.0 - sm(w / 2 - aa, w / 2 + aa, d)
        if dash > 0.0:
            length = math.hypot(bx - ax, by - ay)
            m *= (np.mod(t * length / dash, 1.0) < 0.55)
        return m

    def rrect(x0, y0, x1, y1, r, w):
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        hx, hy = (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
        qx, qy = np.abs(X - cx) - hx, np.abs(Y - cy) - hy
        d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
        return 1.0 - sm(w / 2 - aa, w / 2 + aa, np.abs(d)), d

    def arc(cx, cy, r, a0, a1, w):
        ang = np.degrees(np.arctan2(Y - cy, X - cx))
        inside = ((ang - a0) % 360.0) <= ((a1 - a0) % 360.0)
        return ring(cx, cy, r, w) * inside

    def arrow(ax, ay, bx, by, w, col):
        put(seg(ax, ay, bx, by, w), col)
        ang = math.atan2(by - ay, bx - ax)
        for s in (-1, 1):
            a = ang + math.pi + s * 0.55
            put(seg(bx, by, bx + 0.008 * math.cos(a), by + 0.008 * math.sin(a), w), col)

    # header band: orange strip with a hammer pictogram and a crack zigzag in paper colour
    _, d = rrect(0.008, 0.006, W - 0.008, 0.04, 0.006, 0.0)
    put(1.0 - sm(-aa, aa, d), orange)
    hx0, hy0 = 0.03, 0.023
    put(seg(hx0 - 0.01, hy0 - 0.008, hx0 + 0.01, hy0 - 0.008, 0.007), paper)          # head
    put(seg(hx0, hy0 - 0.008, hx0, hy0 + 0.011, 0.0035), paper)                       # handle
    pts = [(0.06, 0.017), (0.075, 0.029), (0.09, 0.016), (0.105, 0.03), (0.12, 0.018), (0.135, 0.028)]
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        put(seg(ax, ay, bx, by, 0.0024), paper)
    for i in range(4):                                                                # four tip pips
        put(disc(0.165 + i * 0.016, 0.023, 0.0035), paper)
    # four rows
    shells = [C.SHELLS[k] for k in ("standart_gri", "kumtasi_kehribar", "arduvaz_mavi", "demir_murdum")]
    row_h = 0.066
    for i, sh in enumerate(shells):
        y0 = 0.05 + i * (row_h + 0.002)
        y1 = y0 + row_h
        cy = (y0 + y1) / 2
        frame, _ = rrect(0.008, y0, W - 0.008, y1, 0.006, 0.0014)
        put(frame, ink, 0.85)
        for k in range(i + 1):                                                        # row number pips
            put(disc(0.016, y0 + 0.011 + k * 0.0085, 0.0026), orange)
        # the shell icon
        gx, r = 0.058, 0.024
        put(disc(gx, cy, r), lin(sh["outer"]))
        put(ring(gx, cy, r, 0.0016), ink, 0.7)
        if i == 0:      # standart_gri: the seam line with a notch to set the chisel in
            put(seg(gx - r, cy, gx + r, cy, 0.0022) * disc(gx, cy, r), lin(sh["rim"]))
            nx = gx + r * 0.45
            put(seg(nx - 0.004, cy - 0.004, nx, cy + 0.0005, 0.002), ink)
            put(seg(nx, cy + 0.0005, nx + 0.004, cy - 0.004, 0.002), ink)
            put(ring(nx, cy - 0.001, 0.0065, 0.0016), orange)
        elif i == 1:    # kumtasi_kehribar: two veins crossing in a knot
            for s in (-1, 1):
                put(seg(gx - r * 0.75, cy - s * r * 0.7, gx + r * 0.75, cy + s * r * 0.7, 0.0026) * disc(gx, cy, r), lin(sh["pattern"]))
            put(disc(gx + 0.0, cy, 0.0028), ink)
            put(ring(gx, cy, 0.0075, 0.0016), orange)
        elif i == 2:    # arduvaz_mavi: specks, and a warm spot that wanders
            for (ox, oy) in ((-0.012, 0.01), (0.009, 0.013), (-0.015, -0.007), (0.004, -0.014), (0.014, -0.002), (-0.003, 0.003)):
                put(disc(gx + ox, cy + oy, 0.0018), lin(sh["pattern"]))
            glow = np.exp(-(((X - gx - 0.008) ** 2 + (Y - cy + 0.006) ** 2) / (2 * 0.004 ** 2))) * disc(gx, cy, r)
            put(glow, orange, 0.9)
        else:           # demir_murdum: the vein is hidden (faint dashes)
            put(seg(gx - r * 0.8, cy + r * 0.45, gx + r * 0.8, cy - r * 0.35, 0.0018, dash=0.004) * disc(gx, cy, r), lin(sh["pattern"]), 0.55)
        # the hint pictogram on the right half of the row
        px0 = 0.1
        if i == 0:      # chisel wedge pointing down at a seam notch
            put(seg(px0, cy, px0 + 0.12, cy, 0.0024), ink)
            nx = px0 + 0.07
            put(seg(nx - 0.006, cy, nx, cy + 0.006, 0.0022), ink)
            put(seg(nx, cy + 0.006, nx + 0.006, cy, 0.0022), ink)
            put(seg(nx + 0.008, cy - 0.024, nx + 0.001, cy - 0.003, 0.005), lin(C.PALETTE["ALU"]))
            put(seg(nx + 0.008, cy - 0.024, nx + 0.013, cy - 0.032, 0.007), orange)
        elif i == 1:    # X with a target ring on the crossing
            put(seg(px0 + 0.03, cy - 0.02, px0 + 0.09, cy + 0.02, 0.0028), lin(sh["pattern"]))
            put(seg(px0 + 0.03, cy + 0.02, px0 + 0.09, cy - 0.02, 0.0028), lin(sh["pattern"]))
            put(ring(px0 + 0.06, cy, 0.009, 0.0022), orange)
            put(disc(px0 + 0.06, cy, 0.0025), ink)
        elif i == 2:    # dashed wandering path ending at a warm spot
            path = [(px0 + 0.01, cy - 0.012), (px0 + 0.035, cy + 0.012), (px0 + 0.06, cy - 0.008), (px0 + 0.085, cy + 0.01)]
            for (ax, ay), (bx, by) in zip(path, path[1:]):
                put(seg(ax, ay, bx, by, 0.0022, dash=0.005), ink)
            glow = np.exp(-(((X - px0 - 0.1) ** 2 + (Y - cy - 0.004) ** 2) / (2 * 0.006 ** 2)))
            put(glow, orange, 0.95)
            put(ring(px0 + 0.1, cy + 0.004, 0.011, 0.0014), orange, 0.7)
        else:           # an ear and the click: listen for the hidden vein
            ex, ey = px0 + 0.03, cy
            put(arc(ex, ey + 0.004, 0.011, -100.0, 180.0, 0.0035), ink)
            put(seg(ex - 0.011, ey + 0.004, ex - 0.004, ey - 0.014, 0.0035), ink)
            put(arc(ex, ey + 0.003, 0.004, 180.0, 0.0, 0.0022), ink)
            for k, rr in enumerate((0.012, 0.019, 0.026)):
                put(arc(ex + 0.03, ey, rr, -40.0, 40.0, 0.0024), orange, 1.0 - 0.2 * k)
            put(seg(ex + 0.062, ey, ex + 0.1, ey, 0.0018, dash=0.005), lin(sh["pattern"]))
    np.clip(img, C.srgb_to_linear(C.ALBEDO_MIN), C.srgb_to_linear(C.ALBEDO_MAX), out=img)
    return img


# --- main ---------------------------------------------------------------------------------------

ASSETS = {
    "workbench": (build_workbench, BENCH_DIR),
    "work_mat": (build_work_mat, BENCH_DIR),
    "desk_lamp": (build_desk_lamp, BENCH_DIR),
    "hammer": (build_hammer, BENCH_DIR),
    "chisel": (build_chisel, BENCH_DIR),
    "sorting_tray": (build_sorting_tray, PROPS_DIR),
    "crack_guide_poster": (build_poster, PROPS_DIR),
}


def main(argv) -> int:
    only = argv[argv.index("--only") + 1] if "--only" in argv else None
    out = argv[argv.index("--out") + 1] if "--out" in argv else None
    preview = argv[argv.index("--preview") + 1] if "--preview" in argv else None
    for name, (build, out_dir) in ASSETS.items():
        if only and only != name:
            continue
        C.clear_scene()
        objs = build(out or out_dir)
        info = {"asset": name, "tris": {o.name: tri_count(o) for o in objs},
                "textures": sorted({f"{n.image.size[0]}px" for o in objs for m in o.data.materials
                                    for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image})}
        print("ASSET", info)
        if preview:
            os.makedirs(preview, exist_ok=True)
            C.render_preview(os.path.join(preview, f"{name}.png"), objs, size=360, samples=24)
    return 0


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    sys.exit(main(args))
