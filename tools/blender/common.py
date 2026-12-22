"""Shared helpers for every Blender asset script of Jeot Kırıcı.

Single source rule: every 3D visual asset and every surface material is made
in Blender (4.x bpy) and handed to Godot as a .glb with baked, embedded PBR
textures. Godot keeps game logic, collisions, lights and runtime effects only.

Asset scripts import this module and run headless:

    bash tools/blender/blender.sh tools/blender/<asset>.py -- --out <dir>

Typical flow of one asset:

    clear_scene()
    obj = <model it with real metre sizes>
    add_bevel_and_weighted_normals(obj)          # or smooth_subdivide(obj)
    set_origin_base_center(obj)                  # or set_origin_at(obj, centre)
    apply_transforms(obj)
    unwrap_non_overlapping_uv(obj, size=1024)
    procedural_material(obj, "polymer")          # MATS key, or a spec dict
    bake_pbr(obj, size=1024)                     # albedo(+AO) / roughness / normal
    export_glb(path, [obj])
    render_preview(path_png, [obj])

Self test (temporary folder, leaves nothing in the repo):

    bash tools/blender/blender.sh tools/blender/common.py -- --selftest [--keep DIR]

Works with Blender 4.0 - 4.5 (and the renamed sockets of 5.x).
"""

from __future__ import annotations

import json
import math
import os
import struct
import sys
import tempfile

import bpy
import bmesh
from mathutils import Vector

# --- palette ----------------------------------------------------------------
# Same values as the Godot palette (scripts/station/station_mats.gd and the
# shell / mineral tables). Nothing pure white (#FFFFFF), pure black (#000000)
# or neon. Hex strings are sRGB, as artists read them.

PALETTE = {
    "WHITE": "d6d0c4",        # bench top and white bodies: matte warm cream-beige
    "WHITE_PANEL": "d2cec6",  # wall panels: warm matte light greige
    "SEAM": "9b968d",
    "ORANGE": "c96f40",       # soft terracotta-apricot orange
    "ORANGE_DARK": "a95a33",
    "SOCKET_RED": "b5553c",
    "ANTHRACITE": "454d57",
    "CHARCOAL": "383e46",
    "ALU": "a9afb6",
    "STEEL_DARK": "525a64",
    "RUBBER": "2a2f35",
    "FLOOR": "344354",        # muted slate blue
    "BASEBOARD": "59616b",
    "MAT_SLATE": "3b414a",    # work mat
    "MAT_GRID": "58606b",
    "TRAY_BLUE": "4a5a74",
    "BOLT_WALL": "aaa59c",
    "LED_YELLOW": "f2cf6b",
    "LED_CYAN": "6fd6dc",
    "LAMP_AMBER": "ffd6a3",
    "ROCK": "74767c",
    "ROCK_INNER": "55585e",
    "ROCK_RIM": "a4a6ab",
    "PORTHOLE_LIGHT": "c4d4ef",
}

# Geode shells: outer / inner / rim / pattern colour (scripts/station/geode_bench.gd SHELLS).
SHELLS = {
    "standart_gri": {"outer": "74767c", "inner": "55585e", "rim": "a4a6ab", "pattern": "a4a6ab"},
    "kumtasi_kehribar": {"outer": "9c8d78", "inner": "695c4c", "rim": "beb09a", "pattern": "c29b5b"},
    "arduvaz_mavi": {"outer": "4e5c6e", "inner": "3d4652", "rim": "8d99a6", "pattern": "7fa3b0"},
    "demir_murdum": {"outer": "5c494e", "inner": "46393d", "rim": "9b8a8e", "pattern": "9e4b49"},
    "buz_kabuk": {"outer": "6d7f8d", "inner": "4b5966", "rim": "b4c6d0", "pattern": "d6e3e8"},
    "ani_tasi": {"outer": "544d66", "inner": "3a3450", "rim": "9d8fbe", "pattern": "c8b6ea"},
}

# Minerals: crystal base / tip colours and roughness (scripts/station/minerals.gd DATA).
MINERALS = {
    "quartz": {"base": "d9dcd8", "tip": "f7f8f5", "rough": 0.20},
    "amethyst": {"base": "4a2a78", "tip": "a77fdc", "rough": 0.22},
    "citrine": {"base": "a8591c", "tip": "f2b545", "rough": 0.22},
    "rose_quartz": {"base": "d98a9c", "tip": "efb6c3", "rough": 0.24},
    "turquoise": {"base": "3fa9a3", "tip": "6cc9bf", "rough": 0.50},
    "malachite": {"base": "1d5a3c", "tip": "3fa36b", "rough": 0.60},
    "lapis": {"base": "22398a", "tip": "3553a8", "rough": 0.35},
    "ruby": {"base": "7a0f22", "tip": "c4223d", "rough": 0.18},
}

# --- materials: the matte values measured and approved in Görev 4/4 ------------
# rough: centre value; rough_range: micro variation baked into the roughness
# map; specular: Principled "Specular IOR Level" (0.5 = F0 0.04, like Godot's
# metallic_specular). These are starting references, tuned per asset if needed.

MATTE_SPECULAR = 0.26

MATS = {
    "polymer": {"base": PALETTE["WHITE"], "rough": 0.82, "rough_range": (0.78, 0.86), "specular": MATTE_SPECULAR},
    "panel": {"base": PALETTE["WHITE_PANEL"], "rough": 0.86, "rough_range": (0.82, 0.90), "specular": MATTE_SPECULAR},
    "floor": {"base": PALETTE["FLOOR"], "rough": 0.86, "rough_range": (0.82, 0.90), "specular": MATTE_SPECULAR},
    "mat_rubber": {"base": PALETTE["MAT_SLATE"], "rough": 0.90, "rough_range": (0.88, 0.92), "specular": MATTE_SPECULAR},
    "shell": {"base": SHELLS["standart_gri"]["outer"], "rough": 0.88, "rough_range": (0.85, 0.92), "specular": MATTE_SPECULAR},
    "shell_vein": {"base": SHELLS["kumtasi_kehribar"]["pattern"], "rough": 0.82, "rough_range": (0.78, 0.85), "specular": MATTE_SPECULAR},
    "plastic_orange": {"base": PALETTE["ORANGE"], "rough": 0.60, "rough_range": (0.56, 0.64), "specular": 0.4},
    "brushed_metal": {"base": PALETTE["ALU"], "rough": 0.40, "rough_range": (0.32, 0.48), "specular": 0.5,
                      "metallic": 0.80, "brushed": True},
    "crystal_amethyst": {"base": MINERALS["amethyst"]["tip"], "rough": 0.22, "rough_range": (0.20, 0.24), "specular": 0.70},
    "crystal_citrine": {"base": MINERALS["citrine"]["tip"], "rough": 0.22, "rough_range": (0.20, 0.24), "specular": 0.70},
    "crystal_quartz": {"base": MINERALS["quartz"]["base"], "rough": 0.20, "rough_range": (0.18, 0.22), "specular": 0.70},
    "crystal_ruby": {"base": MINERALS["ruby"]["tip"], "rough": 0.18, "rough_range": (0.16, 0.20), "specular": 0.70},
}

# texture sizes and bake margins (pixels)
TEX_HERO = 1024          # geodes, hero props
TEX_DETAIL = 2048        # sharp veins / lettering
TEX_ARCH = 1024          # architecture modules (2048 for big ones), same texel density
BAKE_MARGIN_PX = 16      # 8-16 px around every UV island
GRID = 0.72              # modular architecture grid (m)

# palette guard: no channel above / below these in an albedo (sRGB 0-1)
ALBEDO_MAX = 0.96
ALBEDO_MIN = 0.03


# --- colour helpers -------------------------------------------------------------

def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(hex_str: str, alpha: float = 1.0) -> tuple:
    """sRGB hex -> linear RGBA, the space Blender colour sockets use."""
    h = hex_str.lstrip("#")
    rgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(srgb_to_linear(v) for v in rgb) + (alpha,)


def check_palette_hex(hex_str: str) -> bool:
    """False for pure white, pure black or neon (fully saturated and bright)."""
    h = hex_str.lstrip("#").lower()
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    if min(r, g, b) >= 0.999 or max(r, g, b) <= 0.001:
        return False
    mx, mn = max(r, g, b), min(r, g, b)
    sat = 0.0 if mx == 0 else (mx - mn) / mx
    return not (sat >= 0.9 and mx >= 0.9)


# --- scene ----------------------------------------------------------------------

def clear_scene() -> None:
    """Empties the scene and every orphan datablock (meshes, materials, images...)."""
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.textures,
                 bpy.data.node_groups, bpy.data.cameras, bpy.data.lights, bpy.data.curves,
                 bpy.data.worlds):
        for block in list(coll):
            if block.users == 0 or coll in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
                try:
                    coll.remove(block)
                except (RuntimeError, ReferenceError):
                    pass
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def select_only(objs) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    if objs:
        bpy.context.view_layer.objects.active = objs[0]


def apply_transforms(obj, location: bool = False) -> None:
    """Apply rotation and scale (and location if asked) so the mesh holds real metres."""
    select_only([obj])
    bpy.ops.object.transform_apply(location=location, rotation=True, scale=True)


def _set_smooth(obj) -> None:
    for p in obj.data.polygons:
        p.use_smooth = True
    if hasattr(obj.data, "use_auto_smooth"):        # Blender < 4.1 needs it for custom normals
        obj.data.use_auto_smooth = True
        obj.data.auto_smooth_angle = math.radians(180.0)


def add_bevel_and_weighted_normals(obj, width: float = 0.004, segments: int = 3,
                                   angle_deg: float = 30.0, apply: bool = False) -> None:
    """Rounded edges (Bevel, 2-3 segments) and Weighted Normal shading: no razor box edges."""
    bev = obj.modifiers.new("Bevel", "BEVEL")
    bev.width = width
    bev.segments = max(2, min(3, segments))
    bev.limit_method = "ANGLE"
    bev.angle_limit = math.radians(angle_deg)
    bev.harden_normals = True
    bev.miter_outer = "MITER_ARC"
    wn = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    wn.keep_sharp = True
    wn.weight = 50
    _set_smooth(obj)
    if apply:
        apply_modifiers(obj)


def smooth_subdivide(obj, levels: int = 2, apply: bool = False) -> None:
    """Organic / round forms: Subdivision Surface + Shade Smooth."""
    sub = obj.modifiers.new("Subdivision", "SUBSURF")
    sub.levels = levels
    sub.render_levels = levels
    for p in obj.data.polygons:
        p.use_smooth = True
    if apply:
        apply_modifiers(obj)


def apply_modifiers(obj) -> None:
    select_only([obj])
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


# --- pivots -----------------------------------------------------------------------

def world_bounds(obj):
    bpy.context.view_layer.update()
    pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def set_origin_at(obj, point, move_to_world_origin: bool = True) -> None:
    """Origin at `point` (world). Geode halves use the shell centre on the equator."""
    cursor = bpy.context.scene.cursor
    keep = cursor.location.copy()
    cursor.location = Vector(point)
    select_only([obj])
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    cursor.location = keep
    if move_to_world_origin:
        obj.location = (0.0, 0.0, 0.0)


def set_origin_base_center(obj, move_to_world_origin: bool = True) -> None:
    """Origin at the bottom centre: rests on z = 0 in Blender, y = 0 in Godot."""
    lo, hi = world_bounds(obj)
    set_origin_at(obj, ((lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0, lo.z), move_to_world_origin)


def snap_to_grid(value: float, grid: float = GRID) -> float:
    return round(value / grid) * grid


def check_grid_fit(obj, grid: float = GRID, tol: float = 0.0005) -> bool:
    """Architecture modules: width / height multiples of the 0.72 m grid."""
    lo, hi = world_bounds(obj)
    size = hi - lo
    return all(abs(s - snap_to_grid(s, grid)) <= tol or s < tol for s in (size.x, size.z))


# --- UV -------------------------------------------------------------------------

def unwrap_non_overlapping_uv(obj, size: int = TEX_HERO, margin_px: int = BAKE_MARGIN_PX,
                              angle_deg: float = 66.0) -> None:
    """Smart UV project + pack with a pixel margin: islands never overlap."""
    if not obj.data.uv_layers:
        obj.data.uv_layers.new(name="UVMap")
    select_only([obj])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    margin = margin_px / float(size)
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle_deg), island_margin=margin,
                             area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(rotate=True, margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")


def uv_overlaps(obj, samples: int = 256) -> int:
    """Rough check: UV triangles sharing raster cells of a `samples` grid (0 = clean)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.active
    cells = {}
    hits = 0
    for face in bm.faces:
        pts = [l[uv].uv.copy() for l in face.loops]
        for i in range(1, len(pts) - 1):
            a, b, c = pts[0], pts[i], pts[i + 1]
            xs = [p.x for p in (a, b, c)]
            ys = [p.y for p in (a, b, c)]
            for gx in range(int(min(xs) * samples), int(max(xs) * samples) + 1):
                for gy in range(int(min(ys) * samples), int(max(ys) * samples) + 1):
                    p = Vector(((gx + 0.5) / samples, (gy + 0.5) / samples))
                    if _in_tri(p, a, b, c):
                        owner = cells.get((gx, gy))
                        if owner is not None and owner != face.index:
                            hits += 1
                        cells[(gx, gy)] = face.index
    bm.free()
    return hits


def _in_tri(p, a, b, c) -> bool:
    def s(p1, p2, p3):
        return (p1.x - p3.x) * (p2.y - p3.y) - (p2.x - p3.x) * (p1.y - p3.y)
    d1, d2, d3 = s(p, a, b), s(p, b, c), s(p, c, a)
    neg = d1 < 0 or d2 < 0 or d3 < 0
    pos = d1 > 0 or d2 > 0 or d3 > 0
    return not (neg and pos)


# --- materials --------------------------------------------------------------------

def _socket(node, *names):
    """First input socket that exists (names changed between Blender versions)."""
    for n in names:
        if n in node.inputs:
            return node.inputs[n]
    raise KeyError(f"{node.name}: none of {names}")


def _spec(spec):
    if isinstance(spec, str):
        spec = MATS[spec]
    out = {"metallic": 0.0, "brushed": False, "noise_scale": 180.0, "color_var": 0.05,
           "bump": 0.15, "emission": None, "emission_strength": 0.0}
    out.update(spec)
    assert check_palette_hex(out["base"]), f"palette: {out['base']} is pure white, black or neon"
    return out


def procedural_material(obj, spec, name: str | None = None):
    """Principled BSDF with procedural micro detail: colour and roughness noise,
    a gentle bump, brushed streaks for metals and an optional low emission.
    This is the bake source; bake_pbr() replaces it with embedded textures."""
    s = _spec(spec)
    mat = bpy.data.materials.new(name or (spec if isinstance(spec, str) else obj.name + "_mat"))
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])
    if s["brushed"]:
        mapping.inputs["Scale"].default_value = (1.0, 60.0, 1.0)   # streaks along local X
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = s["noise_scale"]
    noise.inputs["Detail"].default_value = 6.0
    nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    # colour: base +- color_var in value, never past the palette guard
    base = hex_rgba(s["base"])
    lo = tuple(max(c * (1.0 - s["color_var"]), srgb_to_linear(ALBEDO_MIN)) for c in base[:3]) + (1.0,)
    hi = tuple(min(c * (1.0 + s["color_var"]), srgb_to_linear(ALBEDO_MAX)) for c in base[:3]) + (1.0,)
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = lo
    ramp.color_ramp.elements[1].color = hi
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    ao_mix = nt.nodes.new("ShaderNodeMixRGB")         # AO slot: bake_pbr() plugs the AO map here
    ao_mix.name = "AO_MULTIPLY"
    ao_mix.blend_type = "MULTIPLY"
    ao_mix.inputs["Fac"].default_value = 0.0
    ao_mix.inputs["Color2"].default_value = (1.0, 1.0, 1.0, 1.0)
    nt.links.new(ramp.outputs["Color"], ao_mix.inputs["Color1"])
    nt.links.new(ao_mix.outputs["Color"], _socket(bsdf, "Base Color"))
    # roughness: micro variation inside rough_range
    rmap = nt.nodes.new("ShaderNodeMapRange")
    rmap.inputs["To Min"].default_value = s["rough_range"][0]
    rmap.inputs["To Max"].default_value = s["rough_range"][1]
    nt.links.new(noise.outputs["Fac"], rmap.inputs["Value"])
    nt.links.new(rmap.outputs["Result"], _socket(bsdf, "Roughness"))
    _socket(bsdf, "Metallic").default_value = s["metallic"]
    _socket(bsdf, "Specular IOR Level", "Specular").default_value = s["specular"]
    # normal: gentle bump from a finer noise
    fine = nt.nodes.new("ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = s["noise_scale"] * 3.0
    nt.links.new(mapping.outputs["Vector"], fine.inputs["Vector"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = s["bump"]
    bump.inputs["Distance"].default_value = 0.0005
    nt.links.new(fine.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], _socket(bsdf, "Normal"))
    if s["emission"]:
        assert check_palette_hex(s["emission"]), "emission colour is pure white, black or neon"
        _socket(bsdf, "Emission Color", "Emission").default_value = hex_rgba(s["emission"])
        _socket(bsdf, "Emission Strength").default_value = s["emission_strength"]
    mat["jk_spec"] = json.dumps({k: v for k, v in s.items() if k != "rough_range"} | {"rough_range": list(s["rough_range"])})
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return mat


def _bake_image(name: str, size: int, non_color: bool, alpha: bool = False):
    img = bpy.data.images.new(name, width=size, height=size, alpha=alpha, float_buffer=False)
    img.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return img


def _bake(obj, mat, img, bake_type: str, margin: int, clear: bool = True, **kw) -> None:
    nt = mat.node_tree
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = img
    for n in nt.nodes:
        n.select = False
    node.select = True
    nt.nodes.active = node
    select_only([obj])
    scene = bpy.context.scene
    scene.render.bake.margin = margin
    if hasattr(scene.render.bake, "margin_type"):
        scene.render.bake.margin_type = "EXTEND"
    bpy.ops.object.bake(type=bake_type, margin=margin, use_clear=clear, **kw)
    nt.nodes.remove(node)


def bake_pbr(obj, size: int = TEX_HERO, out_dir: str | None = None, margin: int = BAKE_MARGIN_PX,
             ao_strength: float = 0.55, ao_samples: int = 32, metallic_map: bool | None = None,
             emission_map: bool | None = None, ao_distance: float | None = None):
    """Bakes the procedural material of `obj` to textures and rebuilds it as a
    plain image-texture Principled BSDF that the glTF exporter embeds:
      Albedo (sRGB, cavity/AO multiplied in), Roughness (Non-Color),
      Normal (OpenGL tangent space, Non-Color), optional Metallic and Emission.
    Returns {"albedo": img, "roughness": img, "normal": img, ...}."""
    mat = obj.data.materials[0]
    s = json.loads(mat.get("jk_spec", "{}"))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 8
    scene.cycles.use_denoising = False      # denoising empties bakes on builds without OpenImageDenoise
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tag = obj.name
    imgs = {}
    # 1) ambient occlusion, then multiplied into the albedo source
    if ao_strength > 0.0:
        scene.cycles.samples = ao_samples
        if ao_distance is not None and scene.world is not None:
            scene.world.light_settings.distance = ao_distance   # reach of the AO rays (m)
        ao = _bake_image(f"{tag}_ao", size, non_color=True)
        _bake(obj, mat, ao, "AO", margin)
        scene.cycles.samples = 8
        ao_node = nt.nodes.new("ShaderNodeTexImage")
        ao_node.image = ao
        mix = nt.nodes["AO_MULTIPLY"]
        nt.links.new(ao_node.outputs["Color"], mix.inputs["Color2"])
        mix.inputs["Fac"].default_value = ao_strength
    # 2) albedo: diffuse colour only (no lighting)
    imgs["albedo"] = _bake_image(f"{tag}_albedo", size, non_color=False)
    _bake(obj, mat, imgs["albedo"], "DIFFUSE", margin, pass_filter={"COLOR"})
    # 3) roughness and 4) tangent-space normal (OpenGL: +Y up, as glTF and Godot expect)
    imgs["roughness"] = _bake_image(f"{tag}_roughness", size, non_color=True)
    _bake_through_emission(obj, mat, bsdf, "Roughness", imgs["roughness"], margin)
    imgs["normal"] = _bake_image(f"{tag}_normal", size, non_color=True)
    _bake(obj, mat, imgs["normal"], "NORMAL", margin, normal_space="TANGENT",
          normal_r="POS_X", normal_g="POS_Y", normal_b="POS_Z")
    if metallic_map is None:
        metallic_map = bool(bsdf.inputs["Metallic"].is_linked)
    if metallic_map:
        imgs["metallic"] = _bake_image(f"{tag}_metallic", size, non_color=True)
        _bake_through_emission(obj, mat, bsdf, "Metallic", imgs["metallic"], margin)
    if emission_map is None:
        emission_map = bool(s.get("emission"))
    if emission_map:
        imgs["emission"] = _bake_image(f"{tag}_emission", size, non_color=False)
        _bake(obj, mat, imgs["emission"], "EMIT", margin)
    _albedo_guard(imgs["albedo"])
    for k, img in imgs.items():
        img.pack()
    _rebuild_textured(mat, imgs, s)
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
        for k, img in imgs.items():
            img.filepath_raw = os.path.join(out_dir, f"{tag}_{k}.png")
            img.file_format = "PNG"
            img.save()
    return imgs


def _bake_through_emission(obj, mat, bsdf, socket_name: str, img, margin: int) -> None:
    """Bakes the exact value feeding a BSDF input (Cycles' own ROUGHNESS pass
    does not return the input value) by routing it through an Emission shader."""
    nt = mat.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    surface_link = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].is_linked else None
    sock = _socket(bsdf, socket_name)
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 1.0
    if sock.is_linked:
        nt.links.new(sock.links[0].from_socket, emit.inputs["Color"])
    else:
        v = float(sock.default_value)
        emit.inputs["Color"].default_value = (v, v, v, 1.0)
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    try:
        _bake(obj, mat, img, "EMIT", margin)
    finally:
        nt.nodes.remove(emit)
        if surface_link is not None:
            nt.links.new(surface_link, out.inputs["Surface"])


def _albedo_guard(img) -> None:
    """Clamps the baked albedo into the palette range: no pure white or black texel."""
    import numpy as np
    px = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(px)
    rgb = px.reshape(-1, 4)[:, :3]
    if rgb.max() > ALBEDO_MAX or rgb.min() < ALBEDO_MIN:
        np.clip(rgb, ALBEDO_MIN, ALBEDO_MAX, out=rgb)
        img.pixels.foreach_set(px)
        img.update()


def _rebuild_textured(mat, imgs, s) -> None:
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])

    def tex(img):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        n.interpolation = "Linear"
        return n

    nt.links.new(tex(imgs["albedo"]).outputs["Color"], _socket(bsdf, "Base Color"))
    nt.links.new(tex(imgs["roughness"]).outputs["Color"], _socket(bsdf, "Roughness"))
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.space = "TANGENT"
    nt.links.new(tex(imgs["normal"]).outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], _socket(bsdf, "Normal"))
    _socket(bsdf, "Metallic").default_value = float(s.get("metallic", 0.0))
    if "metallic" in imgs:
        nt.links.new(tex(imgs["metallic"]).outputs["Color"], _socket(bsdf, "Metallic"))
    _socket(bsdf, "Specular IOR Level", "Specular").default_value = float(s.get("specular", MATTE_SPECULAR))
    if "emission" in imgs:
        nt.links.new(tex(imgs["emission"]).outputs["Color"], _socket(bsdf, "Emission Color", "Emission"))
        _socket(bsdf, "Emission Strength").default_value = float(s.get("emission_strength", 0.0))
    # Godot's glTF import ignores KHR_materials_specular, so the approved specular
    # also travels as a material extra (Godot keeps glTF extras as metadata).
    for key in list(mat.keys()):
        del mat[key]
    mat["jk_specular"] = float(s.get("specular", MATTE_SPECULAR))
    # mean of the baked roughness map: Godot's runtime "catlak" look adds a fixed
    # amount on top of the texture by scaling its roughness multiplier
    mat["jk_rough_mean"] = round(image_mean(imgs["roughness"]), 4)


def image_mean(img) -> float:
    """Mean of the first channel over the texels a bake wrote (UV islands and
    their margins; empty texels stay 0)."""
    import numpy as np
    px = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(px)
    ch = px.reshape(-1, 4)[:, 0]
    ch = ch[ch > 0.004]
    return float(ch.mean()) if ch.size else 0.0


def image_array(img):
    """Pixels of `img` as a float32 numpy array (height, width, 4)."""
    import numpy as np
    px = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(px)
    return px.reshape(img.size[1], img.size[0], 4)


def array_image(name: str, arr):
    """A float, Non-Color image holding `arr` (height, width, 3 or 4), for use as a
    bake source (pattern colour / roughness / height maps)."""
    import numpy as np
    h, w = arr.shape[:2]
    img = bpy.data.images.new(name, width=w, height=h, alpha=True, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    out = np.ones((h, w, 4), dtype=np.float32)
    out[:, :, :arr.shape[2]] = arr[:, :, :min(arr.shape[2], 4)]
    img.pixels.foreach_set(out.ravel())
    img.update()
    img.pack()
    return img


# --- export ---------------------------------------------------------------------

def clean_names(objs) -> None:
    """Mesh data named after its object, no '.001' tails, ASCII only."""
    for o in objs:
        base = o.name.split(".")[0]
        safe = "".join(ch if ch.isascii() and (ch.isalnum() or ch in "_-") else "_" for ch in base)
        o.name = safe
        if o.data is not None:
            o.data.name = safe
        for slot in getattr(o, "material_slots", []):
            if slot.material:
                slot.material.name = "".join(ch if ch.isascii() and (ch.isalnum() or ch in "_-") else "_"
                                             for ch in slot.material.name.split(".")[0])


def export_glb(path: str, objs=None) -> str:
    """Y-up glTF binary with modifiers applied and textures embedded."""
    objs = objs if objs is not None else [o for o in bpy.context.scene.objects if o.type == "MESH"]
    clean_names(objs)
    select_only(objs)
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_texcoords=True,
        export_normals=True,
        export_tangents=True,
        export_extras=True,
        export_cameras=False,
        export_lights=False,
    )
    return path


def read_glb_json(path: str) -> dict:
    """The JSON chunk of a .glb (for checks and tests)."""
    with open(path, "rb") as f:
        magic, _version, _length = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF", "not a glb"
        clen, ctype = struct.unpack("<I4s", f.read(8))
        assert ctype == b"JSON"
        return json.loads(f.read(clen))


# --- preview ----------------------------------------------------------------------

def render_preview(path: str, objs=None, size: int = 384, samples: int = 16,
                   angles=((35.0, 25.0), (-55.0, 20.0), (145.0, 55.0))) -> str:
    """Three views side by side (front-right, front-left, high back) in one PNG,
    lit by a warm key, a cool fill and a soft grey world. Cycles CPU (works headless)."""
    objs = objs if objs is not None else [o for o in bpy.context.scene.objects if o.type == "MESH"]
    lo = Vector((min(world_bounds(o)[0].x for o in objs), min(world_bounds(o)[0].y for o in objs),
                 min(world_bounds(o)[0].z for o in objs)))
    hi = Vector((max(world_bounds(o)[1].x for o in objs), max(world_bounds(o)[1].y for o in objs),
                 max(world_bounds(o)[1].z for o in objs)))
    centre = (lo + hi) / 2.0
    radius = max((hi - lo).length / 2.0, 0.01)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False      # some builds (Ubuntu) ship without OpenImageDenoise
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Filmic" if "Filmic" in [i.identifier for i in
        scene.view_settings.bl_rna.properties["view_transform"].enum_items] else "AgX"
    world = scene.world or bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = hex_rgba("2b3340")
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    temp = []
    for name, col, energy, rot in (("PrevKey", "ffd6a3", 3.0, (50, 0, 35)), ("PrevFill", "c4d4ef", 1.2, (60, 0, -140))):
        ld = bpy.data.lights.new(name, "SUN")
        ld.color = hex_rgba(col)[:3]
        ld.energy = energy
        lo_ = bpy.data.objects.new(name, ld)
        lo_.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.collection.objects.link(lo_)
        temp.append(lo_)
    cam_data = bpy.data.cameras.new("PrevCam")
    cam_data.lens = 50
    cam_data.clip_start = max(radius * 0.02, 0.0005)    # small assets (chips) sit closer than 0.1 m
    cam = bpy.data.objects.new("PrevCam", cam_data)
    scene.collection.objects.link(cam)
    temp.append(cam)
    scene.camera = cam
    dist = radius / math.tan(cam_data.angle / 2.0) * 1.15
    tiles = []
    tmpdir = tempfile.mkdtemp(prefix="jk_prev_")
    for i, (az, el) in enumerate(angles):
        a, e = math.radians(az), math.radians(el)
        cam.location = centre + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist
        cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(tmpdir, f"v{i}.png")
        bpy.ops.render.render(write_still=True)
        tiles.append(bpy.data.images.load(scene.render.filepath))
    sheet = bpy.data.images.new("preview_sheet", width=size * len(tiles), height=size, alpha=False)
    px = [0.0] * (size * len(tiles) * size * 4)
    for t, img in enumerate(tiles):
        src = list(img.pixels[:])
        for y in range(size):
            row = src[y * size * 4:(y + 1) * size * 4]
            start = (y * size * len(tiles) + t * size) * 4
            px[start:start + size * 4] = row
    sheet.pixels[:] = px
    sheet.filepath_raw = path
    sheet.file_format = "PNG"
    sheet.save()
    for o in temp:
        bpy.data.objects.remove(o, do_unlink=True)
    for img in tiles:
        bpy.data.images.remove(img)
    bpy.data.images.remove(sheet)
    return path


# --- self test ----------------------------------------------------------------------

def _selftest(keep: str | None = None) -> int:
    """Bevelled cube -> polymer bake (256 px) -> glb -> checks -> preview, in a temp folder."""
    out = keep or tempfile.mkdtemp(prefix="jk_blender_selftest_")
    os.makedirs(out, exist_ok=True)
    problems = []
    for name, h in list(PALETTE.items()) + [(k, v["outer"]) for k, v in SHELLS.items()]:
        if name in ("LAMP_AMBER",):           # light colour, not an albedo
            continue
        if not check_palette_hex(h):
            problems.append(f"palette {name} {h}")
    clear_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    cube = bpy.context.active_object
    cube.name = "SelftestCrate"
    cube.scale = (0.3, 0.2, 0.15)
    cube.rotation_euler = (0.0, 0.0, math.radians(20.0))
    cube.location = (1.0, 2.0, 0.5)
    apply_transforms(cube)
    add_bevel_and_weighted_normals(cube, width=0.01, segments=3, apply=True)
    set_origin_base_center(cube)
    lo, hi = world_bounds(cube)
    if abs(lo.z) > 1e-5 or abs((lo.x + hi.x) / 2) > 1e-5 or abs((lo.y + hi.y) / 2) > 1e-5:
        problems.append(f"pivot not base-centre: {lo} {hi}")
    size = 256
    unwrap_non_overlapping_uv(cube, size=size, margin_px=8)
    ov = uv_overlaps(cube, samples=128)
    if ov:
        problems.append(f"uv overlaps: {ov}")
    procedural_material(cube, "polymer")
    imgs = bake_pbr(cube, size=size, out_dir=out, margin=8, ao_samples=8)
    px = imgs["albedo"].pixels[:]
    mx = max(px[i] for i in range(len(px)) if i % 4 != 3)
    mn = min(px[i] for i in range(len(px)) if i % 4 != 3)
    if mx > ALBEDO_MAX + 1e-3 or mn < ALBEDO_MIN - 1e-3:
        problems.append(f"albedo out of palette range {mn:.3f}-{mx:.3f}")
    rp = imgs["roughness"].pixels[:]
    rvals = [rp[i] for i in range(0, len(rp), 4) if rp[i] > 0.01] or [0.0]
    rmean = sum(rvals) / len(rvals)
    if not 0.76 <= rmean <= 0.88:
        problems.append(f"roughness mean {rmean:.3f} outside polymer range")
    glb = export_glb(os.path.join(out, "selftest_crate.glb"), [cube])
    j = read_glb_json(glb)
    mat = j["materials"][0]
    pbr = mat.get("pbrMetallicRoughness", {})
    if "baseColorTexture" not in pbr or "metallicRoughnessTexture" not in pbr or "normalTexture" not in mat:
        problems.append(f"glb material lacks textures: {json.dumps(mat)[:300]}")
    if len(j.get("images", [])) < 2:
        problems.append("glb has no embedded images")
    pos = j["accessors"][j["meshes"][0]["primitives"][0]["attributes"]["POSITION"]]
    if abs(pos["min"][1]) > 1e-4:
        problems.append(f"glb not resting on y = 0 (Y-up): min y {pos['min'][1]:.5f}")
    if j["nodes"][0]["name"] != "SelftestCrate":
        problems.append(f"node name {j['nodes'][0]['name']}")
    prev = render_preview(os.path.join(out, "selftest_preview.png"), [cube], size=128, samples=4)
    if not os.path.getsize(prev):
        problems.append("empty preview")
    print("SELFTEST blender", bpy.app.version_string)
    print("SELFTEST out", out)
    print("SELFTEST glb", os.path.getsize(glb), "bytes; images", len(j.get("images", [])),
          "; extensions", j.get("extensionsUsed", []))
    print("SELFTEST size m", [round(pos["max"][i] - pos["min"][i], 4) for i in range(3)])
    print("SELFTEST albedo", round(mn, 3), round(mx, 3), "roughness mean", round(rmean, 3))
    for p in problems:
        print("SELFTEST PROBLEM", p)
    print("SELFTEST", "OK" if not problems else f"FAIL ({len(problems)})")
    return 0 if not problems else 1


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--selftest" in argv:
        keep = argv[argv.index("--keep") + 1] if "--keep" in argv else None
        sys.exit(_selftest(keep))
    if "--dry-run" in argv:
        print("common.py loaded: Blender", bpy.app.version_string, "-", len(MATS), "materials,",
              len(PALETTE), "palette colours")
        sys.exit(0)
