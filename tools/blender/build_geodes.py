"""The geode shells of Jeot Kırıcı as .glb files (four from Paket 1, the frozen
rock and the humming memory stone added later, and the ice crust `Ice`).

Each shell is one closed geode split cleanly at the equator into two meshes,
`UpperHalf` and `LowerHalf`, pivot at the centre of the equator (Blender z = 0,
Godot y = 0). Outer radius about R0; Godot scales a shell by radius / R0.

    bash tools/blender/blender.sh tools/blender/build_geodes.py -- [--out DIR] [--only ID] [--preview DIR]

Look (per shell): pitted, flat-faceted rock with softly chamfered facet edges, a pronounced bevelled
cut lip, a plain matte hollow. Patterns are computed per texel from the true
surface position (so they line up with the sweet spots Godot uses) and baked
with grain, light AO, roughness and an OpenGL tangent-space normal map into one
texture set shared by both halves.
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

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO, "assets", "models", "geodes")

R0 = 0.063             # mean outer radius (m); Godot geodes are 0.058 - 0.068
WALL = 0.20            # hollow radius = (1 - WALL) x the outer's low-frequency radius
NP = 36                # segments around
NT_OUT = 10            # outer rings from the lip down to the pole
NT_IN = 5              # hollow rings
LIP = 0.0034           # outer lip bevel (m)
LIP_IN = 0.0016        # inner lip bevel (m)
CAP_Y = -0.72          # Godot: no pattern on the bottom cap the geode stands on
TEX = C.TEX_HERO

# Sweet spots, Godot azimuth / elevation in degrees (scripts/station/geode_bench.gd)
SEAM_SPOT = (-20.0, 0.0)
KNOT_SPOT = (15.0, 25.0)
VEIN_SPOT = (-12.0, 14.0)
FROST_SPOT = (-16.0, 24.0)

# per shell: noise offset (its own silhouette), lump and dimple amounts, and the
# rock facets: `facets` cutting planes (seeded), cut depth `cut` (planes sit at
# cut x R0 from the centre), `facet` = how far the skin is pulled onto them and
# `ridge` = how far a facet edge may stand above the lumpy skin (soft chamfer).
SHAPES = {
    "standart_gri": {"off": (3.1, -7.4, 1.9), "lump": 0.06, "dimple": 0.09, "squash": 0.94,
                     "seed": 4101, "facets": 13, "cut": 0.93, "facet": 1.0, "ridge": 0.05},
    "kumtasi_kehribar": {"off": (-5.3, 2.2, 8.7), "lump": 0.05, "dimple": 0.08, "squash": 0.94,
                         "seed": 4202, "facets": 12, "cut": 0.935, "facet": 1.0, "ridge": 0.05},
    "arduvaz_mavi": {"off": (9.4, 4.6, -2.8), "lump": 0.05, "dimple": 0.085, "squash": 0.9,
                     "seed": 4303, "facets": 14, "cut": 0.93, "facet": 1.0, "ridge": 0.045},
    "demir_murdum": {"off": (-1.7, -9.9, -6.1), "lump": 0.07, "dimple": 0.1, "squash": 0.94,
                     "seed": 4404, "facets": 12, "cut": 0.925, "facet": 1.0, "ridge": 0.055},
    "buz_kabuk": {"off": (4.4, 7.1, -5.2), "lump": 0.055, "dimple": 0.07, "squash": 0.93,
                  "seed": 4505, "facets": 11, "cut": 0.935, "facet": 1.0, "ridge": 0.04},
    # river-smooth: hardly any facets, no pits
    "ani_tasi": {"off": (-8.8, 3.9, 2.6), "lump": 0.03, "dimple": 0.0, "squash": 0.9,
                 "seed": 4606, "facets": 9, "cut": 0.985, "facet": 0.45, "ridge": 0.02},
}
MIN_WALL = 0.075       # outer radius factor never comes closer than this to the hollow

ZONE_OUTER, ZONE_LIP, ZONE_RIM, ZONE_INNER = 0, 1, 2, 3


# --- directions ----------------------------------------------------------------

def godot_dir(az_el) -> Vector:
    """Godot _dir(az, el) = (sin az cos el, sin el, cos az cos el), in Godot axes."""
    az, el = math.radians(az_el[0]), math.radians(az_el[1])
    return Vector((math.sin(az) * math.cos(el), math.sin(el), math.cos(az) * math.cos(el)))


def to_blender(v: Vector) -> Vector:
    """Godot (x, y, z) -> Blender (x, -z, y): glTF Y-up export maps it back."""
    return Vector((v.x, -v.z, v.y))


# --- shape -----------------------------------------------------------------------

def _lump(d: Vector, sh) -> float:
    o = Vector(sh["off"])
    return sh["lump"] * noise.noise(d * 1.3 + o) + 0.35 * sh["lump"] * noise.noise(d * 2.9 + o * 1.7)


def _planes(sh):
    """Seeded facet planes: unit normals spread over the sphere (jittered
    Fibonacci points) with a small per-plane depth variation."""
    if "_planes" not in sh:
        rng = random.Random(sh["seed"])
        n = sh["facets"]
        planes = []
        for i in range(n):
            z = 1.0 - 2.0 * (i + 0.5) / n
            rr = math.sqrt(max(0.0, 1.0 - z * z))
            ph = i * 2.399963 + rng.uniform(-0.4, 0.4)
            v = Vector((rr * math.cos(ph), rr * math.sin(ph), z))
            v += Vector((rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18)))
            planes.append((v.normalized(), sh["cut"] * rng.uniform(0.975, 1.02)))
        sh["_planes"] = planes
    return sh["_planes"]


def facet_k(d: Vector, sh) -> float:
    """Radius factor of the convex rock cut by the facet planes along d."""
    best = 9.0
    for c, h in _planes(sh):
        dc = d.dot(c)
        if dc > 0.25:
            best = min(best, h / dc)
    return best


def outer_k(d: Vector, sh) -> float:
    """Outer radius factor along unit direction d (Blender axes): the lumpy
    skin pulled onto flat facets whose edges stay softly chamfered, with
    pronounced round dimples, never thinner than MIN_WALL over the hollow."""
    o = Vector(sh["off"])
    base = 1.0 + _lump(d, sh)
    flat = min(facet_k(d, sh), base + sh["ridge"])
    k = base + sh["facet"] * (flat - base)
    dist = noise.voronoi(d * 2.4 + o, distance_metric="DISTANCE")[0][0]
    k -= sh["dimple"] * math.exp(-(dist / 0.26) ** 2)
    return max(k, inner_k(d, sh) + MIN_WALL)


def inner_k(d: Vector, sh) -> float:
    return (1.0 - WALL) * (1.0 + 0.6 * sh["lump"] * noise.noise(d * 1.3 + Vector(sh["off"])))


def _d(theta: float, phi: float, s: float) -> Vector:
    return Vector((math.cos(theta) * math.cos(phi), math.cos(theta) * math.sin(phi), s * math.sin(theta)))


def build_half(bm, sh, s: float, zone_layer, half_layer, half_id: int) -> None:
    """One half (s = -1 lower, +1 upper) into bmesh `bm`: outer shell, two-step
    rounded outer lip, flat cut rim, rounded inner lip, hollow."""
    squash = sh["squash"]

    def P(d: Vector, k: float) -> Vector:
        p = d * (R0 * k)
        return Vector((p.x, p.y, p.z * (squash if s < 0 else 1.0)))

    phis = [2.0 * math.pi * j / NP for j in range(NP)]
    rings = []      # list of (ring verts, zone of the strip that ends at this ring)
    # outer: from the pole up to the lip start
    th_b = math.asin(LIP / R0)
    outer = []
    for i in range(NT_OUT):
        th = th_b + (math.pi / 2.0 - th_b) * i / NT_OUT
        outer.append([bm.verts.new(P(_d(th, ph, s), outer_k(_d(th, ph, s), sh))) for ph in phis])
    pole_out = bm.verts.new(P(Vector((0, 0, s)), outer_k(Vector((0, 0, s)), sh)))
    # lip: quadratic arc from the outer ring 0 to the cut plane, through the corner
    lip_mid, lip_end, rim_in, ilip_mid = [], [], [], []
    for j, ph in enumerate(phis):
        e = _d(0.0, ph, s)
        re = R0 * outer_k(e, sh)
        p0 = outer[0][j].co.copy()
        corner = Vector((e.x * re, e.y * re, 0.0))
        p2 = Vector((e.x * (re - LIP), e.y * (re - LIP), 0.0))
        lip_mid.append(bm.verts.new(0.25 * p0 + 0.5 * corner + 0.25 * p2))
        lip_end.append(bm.verts.new(p2))
        ri = R0 * inner_k(e, sh)
        rim_in.append(bm.verts.new(Vector((e.x * (ri + LIP_IN), e.y * (ri + LIP_IN), 0.0))))
    th_bi = math.asin(LIP_IN / (R0 * (1.0 - WALL)))
    inner = []
    for i in range(NT_IN):
        th = th_bi + (math.pi / 2.0 - th_bi) * i / NT_IN
        inner.append([bm.verts.new(P(_d(th, ph, s), inner_k(_d(th, ph, s), sh))) for ph in phis])
    pole_in = bm.verts.new(P(Vector((0, 0, s)), inner_k(Vector((0, 0, s)), sh)))
    for j, ph in enumerate(phis):
        e = _d(0.0, ph, s)
        ri = R0 * inner_k(e, sh)
        corner = Vector((e.x * ri, e.y * ri, 0.0))
        ilip_mid.append(bm.verts.new(0.25 * rim_in[j].co + 0.5 * corner + 0.25 * inner[0][j].co))

    def strip(a, b, zone):
        for j in range(NP):
            j2 = (j + 1) % NP
            f = bm.faces.new((a[j], a[j2], b[j2], b[j]))
            f[zone_layer] = zone
            f[half_layer] = half_id

    def fan(ring, pole, zone):
        for j in range(NP):
            f = bm.faces.new((ring[j], ring[(j + 1) % NP], pole))
            f[zone_layer] = zone
            f[half_layer] = half_id

    for i in range(NT_OUT - 1):
        strip(outer[i], outer[i + 1], ZONE_OUTER)
    fan(outer[-1], pole_out, ZONE_OUTER)
    strip(lip_end, lip_mid, ZONE_LIP)
    strip(lip_mid, outer[0], ZONE_LIP)
    strip(rim_in, lip_end, ZONE_RIM)
    strip(ilip_mid, rim_in, ZONE_RIM)
    strip(inner[0], ilip_mid, ZONE_RIM)
    for i in range(NT_IN - 1):
        strip(inner[i + 1], inner[i], ZONE_INNER)
    fan(inner[-1], pole_in, ZONE_INNER)


def build_geode(shell_id: str):
    sh = SHAPES[shell_id]
    mesh = bpy.data.meshes.new(shell_id)
    bm = bmesh.new()
    zone_layer = bm.faces.layers.int.new("zone")
    half_layer = bm.faces.layers.int.new("half")
    build_half(bm, sh, -1.0, zone_layer, half_layer, 0)
    build_half(bm, sh, 1.0, zone_layer, half_layer, 1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(shell_id, mesh)
    bpy.context.scene.collection.objects.link(obj)
    # soft facets, crisp lip edges
    for p in mesh.polygons:
        p.use_smooth = True
    if hasattr(mesh, "use_auto_smooth"):
        mesh.use_auto_smooth = True
        mesh.auto_smooth_angle = math.radians(40.0)
    wn = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    wn.keep_sharp = True
    wn.weight = 50
    C.apply_modifiers(obj)
    return obj


# --- zone colour attribute (bake source for the per-texel zone map) ----------------

def write_zone_colours(obj) -> None:
    mesh = obj.data
    attr = mesh.color_attributes.new("zonecol", "FLOAT_COLOR", "CORNER")
    zones = mesh.attributes["zone"].data
    cols = {ZONE_OUTER: (1, 0, 0, 1), ZONE_LIP: (0, 1, 0, 1), ZONE_RIM: (0, 0, 1, 1), ZONE_INNER: (0, 0, 0, 1)}
    for poly in mesh.polygons:
        c = cols[zones[poly.index].value]
        for li in poly.loop_indices:
            attr.data[li].color = c


def _emit_material(name: str, build):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    nt.links.new(build(nt), emit.inputs["Color"])
    return mat


POS_SCALE = 0.2        # position map stores p / POS_SCALE + 0.5 (fits 0..1)


def bake_maps(obj, size: int):
    """Per-texel object-space position and zone weights, from the true geometry."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 4
    scene.cycles.use_denoising = False

    def pos(nt):
        tc = nt.nodes.new("ShaderNodeTexCoord")
        m = nt.nodes.new("ShaderNodeVectorMath")
        m.operation = "MULTIPLY_ADD"
        m.inputs[1].default_value = (1.0 / POS_SCALE,) * 3
        m.inputs[2].default_value = (0.5, 0.5, 0.5)
        nt.links.new(tc.outputs["Object"], m.inputs[0])
        return m.outputs["Vector"]

    def zone(nt):
        a = nt.nodes.new("ShaderNodeAttribute")
        a.attribute_name = "zonecol"
        return a.outputs["Color"]

    maps = {}
    for key, build in (("pos", pos), ("zone", zone)):
        mat = _emit_material(f"bake_{key}", build)
        obj.data.materials.clear()
        obj.data.materials.append(mat)
        img = bpy.data.images.new(f"{obj.name}_{key}", width=size, height=size, alpha=True, float_buffer=True)
        img.colorspace_settings.name = "Non-Color"
        C._bake(obj, mat, img, "EMIT", C.BAKE_MARGIN_PX)
        maps[key] = C.image_array(img)
        bpy.data.images.remove(img)
        bpy.data.materials.remove(mat)
    return maps


# --- patterns (numpy, Godot axes) ------------------------------------------------------

def _lin(hex_str):
    return C.hex_rgba(hex_str)[:3]


def _smooth(e0, e1, x):
    import numpy as np
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _vein_mask(n, r, through, beta_deg, width, wiggle, aa):
    """Godot _vein(): great circle through `through` at beta from level, wiggled
    sin(3a) along its axis. Returns a 0..1 mask, `width` metres across."""
    import numpy as np
    up = Vector((0.0, 1.0, 0.0))
    east = up.cross(through).normalized()
    north = through.cross(east).normalized()
    b = math.radians(beta_deg)
    t = east * math.cos(b) + north * math.sin(b)
    axis = through.cross(t).normalized()
    a = np.arctan2(n @ np.array(t), n @ np.array(through))
    off = n @ np.array(axis)
    target = wiggle * np.sin(3.0 * a) / np.sqrt(1.0 + (wiggle * np.sin(3.0 * a)) ** 2)
    dist = np.abs(off - target) * r
    return 1.0 - _smooth(width * 0.5 - aa, width * 0.5 + aa, dist)


def _spot_dist(n, r, d: Vector):
    import numpy as np
    dd = np.array(d.normalized())
    return np.arccos(np.clip(n @ dd, -1.0, 1.0)) * r


def pattern_maps(shell_id: str, maps):
    """Albedo (linear), roughness and height maps of the shell before grain/AO."""
    import numpy as np
    pal = C.SHELLS[shell_id]
    pos = (maps["pos"][:, :, :3] - 0.5) * POS_SCALE                # Blender object space
    g = np.stack([pos[:, :, 0], pos[:, :, 2], -pos[:, :, 1]], axis=-1)   # Godot axes
    r = np.linalg.norm(g, axis=-1)
    n = g / np.maximum(r, 1e-6)[..., None]
    z = maps["zone"][:, :, :3]
    w_out, w_lip, w_rim = z[:, :, 0], z[:, :, 1], z[:, :, 2]
    w_in = np.clip(1.0 - w_out - w_lip - w_rim, 0.0, 1.0)
    outer, inner, rim, pat = (np.array(_lin(pal[k])) for k in ("outer", "inner", "rim", "pattern"))
    # the cut lip: standart_gri shows a clean pale seam groove, the others keep their skin
    lip = rim * 0.85 + outer * 0.15 if shell_id == "standart_gri" else outer * 0.9
    col = (w_out[..., None] * outer + w_lip[..., None] * lip + w_rim[..., None] * rim + w_in[..., None] * inner)
    rough = w_out * 0.88 + w_lip * 0.84 + w_rim * 0.83 + w_in * 0.9
    height = np.zeros_like(r)
    skin = (w_out + w_lip) * _smooth(CAP_Y - 0.02, CAP_Y + 0.04, n[:, :, 1])   # pattern area
    aa = 0.00022
    if shell_id == "kumtasi_kehribar":
        knot = godot_dir(KNOT_SPOT)
        for beta, dark in ((42.0, 0.0), (-42.0, 0.06)):
            m = _vein_mask(n, r, knot, beta, 0.0032, 0.05, aa) * skin
            vc = pat * (1.0 - dark)
            col = col * (1.0 - m[..., None]) + vc * m[..., None]
            rough = rough * (1.0 - m) + 0.8 * m
            height -= 0.00022 * m
        dk = _spot_dist(n, r, knot)
        pit = np.exp(-(dk / 0.0034) ** 2) * skin
        core = (1.0 - _smooth(0.0016, 0.0026, dk)) * skin
        knot_col = pat * 0.62
        col = col * (1.0 - 0.55 * pit[..., None]) + knot_col * 0.55 * pit[..., None]
        col = col * (1.0 - core[..., None]) + (outer * 0.5) * core[..., None]
        height -= 0.0009 * pit
        rough = rough * (1.0 - pit) + 0.84 * pit
    elif shell_id == "arduvaz_mavi":
        rng = random.Random(7031)
        for _ in range(34):
            y = rng.uniform(CAP_Y + 0.05, 0.97)
            ph = rng.uniform(0.0, 2.0 * math.pi)
            d = Vector((math.sqrt(1.0 - y * y) * math.cos(ph), y, math.sqrt(1.0 - y * y) * math.sin(ph)))
            rad = rng.uniform(0.0024, 0.0042)
            m = (1.0 - _smooth(rad - aa * 1.5, rad + aa * 1.5, _spot_dist(n, r, d))) * skin
            sc = pat * (1.0 - rng.uniform(0.0, 0.3)) + outer * rng.uniform(0.0, 0.3)
            col = col * (1.0 - m[..., None]) + sc * m[..., None]
            rough = rough * (1.0 - m) + 0.84 * m
            height += 0.00008 * m
    elif shell_id == "demir_murdum":
        m = _vein_mask(n, r, godot_dir(VEIN_SPOT), 72.0, 0.0021, 0.09, aa * 0.8) * skin
        col = col * (1.0 - m[..., None]) + pat * m[..., None]
        rough = rough * (1.0 - m) + 0.79 * m
        height -= 0.00016 * m
    elif shell_id == "buz_kabuk":
        # rime: pale crystals grown over the crown, five fine cracks meeting in a star
        star = godot_dir(FROST_SPOT)
        east = Vector((0.0, 1.0, 0.0)).cross(star).normalized()
        north = star.cross(east).normalized()
        u, v = n @ np.array(east), n @ np.array(north)
        ang, dk = np.arctan2(v, u), _spot_dist(n, r, star)
        q = n * 5.0 + np.array((3.1, -1.7, 0.4))
        cloud = 0.5 + 0.25 * (np.sin(q[..., 0] * 2.1 + np.sin(q[..., 1] * 1.7) * 1.6) + np.sin(q[..., 2] * 2.6 + np.sin(q[..., 0] * 3.1)))
        rime = _smooth(0.52, 0.86, cloud * 0.55 + n[:, :, 1] * 0.55) * skin
        col = col * (1.0 - 0.72 * rime[..., None]) + pat * 0.72 * rime[..., None]
        rough = rough * (1.0 - rime) + 0.8 * rime
        height += 0.00012 * rime
        for i, a in enumerate((0.35, 1.55, 2.75, 4.05, 5.3)):
            d = np.abs(np.sin(ang - a + 0.22 * np.sin(dk * 260.0 + i * 1.7))) * dk
            along = np.cos(ang - a) > 0.0
            w = 0.0011 * (1.0 - _smooth(0.004, 0.034, dk))
            m = (1.0 - _smooth(w, w + aa * 1.6, d)) * along * skin * (dk < 0.036)
            col = col * (1.0 - m[..., None]) + pat * m[..., None]
            height -= 0.00035 * m
        core = (1.0 - _smooth(0.002, 0.0031, dk)) * skin
        col = col * (1.0 - core[..., None]) + (outer * 0.5) * core[..., None]
        height -= 0.0006 * np.exp(-(dk / 0.003) ** 2) * skin
    elif shell_id == "ani_tasi":
        # engraved by hand: three crossing orbits, a ring of marks round the seam, small stars
        lines = np.zeros_like(r)
        for ax, wd in (((0.36, 0.86, 0.36), 0.0012), ((-0.52, 0.8, 0.3), 0.0012), ((0.12, 0.95, -0.28), 0.0009)):
            a = np.array(Vector(ax).normalized())
            lines = np.maximum(lines, 1.0 - _smooth(wd * 0.5, wd * 0.5 + aa * 1.4, np.abs(n @ a) * r))
        az = np.arctan2(n[:, :, 0], n[:, :, 2])
        marks = np.zeros_like(r)
        rng = random.Random(77)
        for i in range(26):
            a0 = -math.pi + (i + 0.5) * math.tau / 26
            x = ((az - a0 + math.pi) % math.tau - math.pi) * r
            y = (n[:, :, 1] - 0.2) * r
            hgt = rng.choice([0.0022, 0.0034, 0.0045])
            stroke = (np.abs(x) < 0.00055) & (np.abs(y) < hgt)
            kind = rng.randrange(3)
            if kind == 0:
                stroke |= np.abs(np.hypot(x, y - hgt - 0.0012) - 0.0012) < 0.0004
            elif kind == 1:
                stroke |= (np.abs(y - hgt * 0.4) < 0.0005) & (np.abs(x - 0.0011) < 0.0014)
            else:
                stroke |= (np.abs(y + hgt * 0.5) < 0.0005) & (np.abs(x + 0.0011) < 0.0014)
            marks = np.maximum(marks, stroke.astype(np.float32))
        lines = np.maximum(lines, marks)
        for i in range(9):
            y = rng.uniform(0.42, 0.95)
            ph = rng.uniform(0.0, math.tau)
            d = Vector((math.sqrt(1 - y * y) * math.cos(ph), y, math.sqrt(1 - y * y) * math.sin(ph)))
            lines = np.maximum(lines, 1.0 - _smooth(0.0007, 0.0012, _spot_dist(n, r, d)))
        m = lines * skin
        col = col * (1.0 - m[..., None]) + pat * m[..., None]
        rough = rough * 0.86 * (1.0 - m) + 0.7 * m
        height -= 0.0004 * m
    aux = np.stack([rough, height / 0.001 * 0.5 + 0.5, w_out + w_lip * 0.5], axis=-1)
    return col.astype(np.float32), aux.astype(np.float32)


# --- material (bake source) -------------------------------------------------------------

def shell_material(obj, shell_id: str, col_img, aux_img):
    """Principled source: pattern colour x grain -> AO_MULTIPLY -> Base Color;
    roughness map +- micro noise; bump from the pattern height and soft dimples."""
    mat = bpy.data.materials.new(f"{shell_id}_shell")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    L = nt.links.new
    out = N("ShaderNodeOutputMaterial")
    bsdf = N("ShaderNodeBsdfPrincipled")
    L(bsdf.outputs[0], out.inputs["Surface"])
    uv = N("ShaderNodeUVMap")
    tex_col = N("ShaderNodeTexImage")
    tex_col.image = col_img
    tex_col.interpolation = "Closest"
    tex_aux = N("ShaderNodeTexImage")
    tex_aux.image = aux_img
    tex_aux.interpolation = "Closest"
    L(uv.outputs["UV"], tex_col.inputs["Vector"])
    L(uv.outputs["UV"], tex_aux.inputs["Vector"])
    sep = N("ShaderNodeSeparateColor")
    L(tex_aux.outputs["Color"], sep.inputs["Color"])
    tc = N("ShaderNodeTexCoord")
    # grain: fine mottling of the stone colour (0.9 - 1.07)
    grain = N("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = 90.0
    grain.inputs["Detail"].default_value = 8.0
    L(tc.outputs["Object"], grain.inputs["Vector"])
    gmap = N("ShaderNodeMapRange")
    gmap.inputs["From Min"].default_value = 0.3
    gmap.inputs["From Max"].default_value = 0.7
    gmap.inputs["To Min"].default_value = 0.9
    gmap.inputs["To Max"].default_value = 1.07
    L(grain.outputs["Fac"], gmap.inputs["Value"])
    mul = N("ShaderNodeVectorMath")
    mul.operation = "MULTIPLY"
    L(tex_col.outputs["Color"], mul.inputs[0])
    L(gmap.outputs["Result"], mul.inputs[1])
    ao_mix = N("ShaderNodeMixRGB")
    ao_mix.name = "AO_MULTIPLY"
    ao_mix.blend_type = "MULTIPLY"
    ao_mix.inputs["Fac"].default_value = 0.0
    ao_mix.inputs["Color2"].default_value = (1.0, 1.0, 1.0, 1.0)
    L(mul.outputs["Vector"], ao_mix.inputs["Color1"])
    L(ao_mix.outputs["Color"], C._socket(bsdf, "Base Color"))
    # roughness: map value +- 0.02 micro variation
    rn = N("ShaderNodeMapRange")
    rn.inputs["To Min"].default_value = -0.02
    rn.inputs["To Max"].default_value = 0.02
    L(grain.outputs["Fac"], rn.inputs["Value"])
    radd = N("ShaderNodeMath")
    radd.operation = "ADD"
    radd.use_clamp = True
    L(sep.outputs[0], radd.inputs[0])
    L(rn.outputs["Result"], radd.inputs[1])
    L(radd.outputs[0], C._socket(bsdf, "Roughness"))
    C._socket(bsdf, "Specular IOR Level", "Specular").default_value = C.MATTE_SPECULAR
    # height: pattern carving + soft dimples (outer skin only) + fine grit
    vor = N("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = 48.0
    L(tc.outputs["Object"], vor.inputs["Vector"])
    dimp = N("ShaderNodeMapRange")
    dimp.inputs["From Min"].default_value = 0.0
    dimp.inputs["From Max"].default_value = 0.6
    dimp.inputs["To Min"].default_value = 0.0
    dimp.inputs["To Max"].default_value = 1.0
    L(vor.outputs["Distance"], dimp.inputs["Value"])
    dmask = N("ShaderNodeMath")
    dmask.operation = "MULTIPLY"
    L(dimp.outputs["Result"], dmask.inputs[0])
    L(sep.outputs[2], dmask.inputs[1])
    bump1 = N("ShaderNodeBump")
    bump1.inputs["Strength"].default_value = 0.85
    bump1.inputs["Distance"].default_value = 0.0009
    L(dmask.outputs[0], bump1.inputs["Height"])
    bump2 = N("ShaderNodeBump")
    bump2.inputs["Strength"].default_value = 0.9
    bump2.inputs["Distance"].default_value = 0.001
    L(sep.outputs[1], bump2.inputs["Height"])
    L(bump1.outputs["Normal"], bump2.inputs["Normal"])
    grit = N("ShaderNodeTexNoise")
    grit.inputs["Scale"].default_value = 260.0
    grit.inputs["Detail"].default_value = 4.0
    L(tc.outputs["Object"], grit.inputs["Vector"])
    bump3 = N("ShaderNodeBump")
    bump3.inputs["Strength"].default_value = 0.12
    bump3.inputs["Distance"].default_value = 0.0002
    L(grit.outputs["Fac"], bump3.inputs["Height"])
    L(bump2.outputs["Normal"], bump3.inputs["Normal"])
    L(bump3.outputs["Normal"], C._socket(bsdf, "Normal"))
    mat["jk_spec"] = '{"specular": %.2f}' % C.MATTE_SPECULAR
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return mat


# --- halves ------------------------------------------------------------------------------

def _shift_upper(obj, dz: float) -> None:
    mesh = obj.data
    halves = mesh.attributes["half"].data
    moved = set()
    for poly in mesh.polygons:
        if halves[poly.index].value == 1:
            moved.update(poly.vertices)
    for v in moved:
        mesh.vertices[v].co.z += dz
    mesh.update()


def split_halves(obj):
    """Copies of the baked geode holding only its lower / upper half."""
    out = []
    for name, keep in (("LowerHalf", 0), ("UpperHalf", 1)):
        o = obj.copy()
        o.data = obj.data.copy()
        bpy.context.scene.collection.objects.link(o)
        o.name = name
        bm = bmesh.new()
        bm.from_mesh(o.data)
        layer = bm.faces.layers.int["half"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != keep], context="FACES")
        bm.to_mesh(o.data)
        bm.free()
        for a in ("zone", "half", "zonecol"):
            if a in o.data.attributes:
                o.data.attributes.remove(o.data.attributes[a])
        out.append(o)
    bpy.data.objects.remove(obj, do_unlink=True)
    return out


def tri_count(obj) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def build(shell_id: str, out_dir: str, preview_dir: str | None) -> dict:
    C.clear_scene()
    obj = build_geode(shell_id)
    C.unwrap_non_overlapping_uv(obj, size=TEX, angle_deg=60.0)
    write_zone_colours(obj)
    maps = bake_maps(obj, TEX)
    col, aux = pattern_maps(shell_id, maps)
    col_img = C.array_image(f"{shell_id}_src_col", col)
    aux_img = C.array_image(f"{shell_id}_src_aux", aux)
    shell_material(obj, shell_id, col_img, aux_img)
    _shift_upper(obj, 5.0)              # the halves must not shade each other's hollow
    C.bake_pbr(obj, size=TEX, ao_strength=0.5, ao_samples=48, ao_distance=0.03)
    _shift_upper(obj, -5.0)
    bpy.data.images.remove(col_img)
    bpy.data.images.remove(aux_img)
    mat = obj.data.materials[0]
    for img in list(bpy.data.images):
        if img.name.endswith("_ao"):
            bpy.data.images.remove(img)
    halves = split_halves(obj)
    path = os.path.join(out_dir, f"{shell_id}.glb")
    C.export_glb(path, halves)
    info = {"shell": shell_id, "tris": {h.name: tri_count(h) for h in halves}, "texture": TEX,
            "rough_mean": mat.get("jk_rough_mean"), "bytes": os.path.getsize(path)}
    if preview_dir:
        os.makedirs(preview_dir, exist_ok=True)
        C.render_preview(os.path.join(preview_dir, f"{shell_id}_closed.png"), halves, size=320, samples=24)
        up = next(h for h in halves if h.name == "UpperHalf")
        up.location = (0.0, 0.16, 0.0)
        up.rotation_euler = (math.radians(180.0), 0.0, 0.0)
        C.render_preview(os.path.join(preview_dir, f"{shell_id}_open.png"), halves, size=320, samples=24,
                         angles=((20.0, 55.0), (-35.0, 70.0), (160.0, 40.0)))
    return info


def build_ice(out_dir: str, preview_dir: str | None) -> None:
    """The ice crust that sits over buz_kabuk: one lumpy closed skin with flat
    chisel-like facets, thick on the crown and creeping down in tongues. The
    game draws it glassy and melts it away (scripts/station/shell_cover.gd)."""
    C.clear_scene()
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
    rng = random.Random(52)
    cuts = []
    for i in range(20):
        v = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1) + 0.3)).normalized()
        cuts.append((v, rng.uniform(1.09, 1.17)))
    off = Vector((2.7, -3.3, 8.1))
    for v in bm.verts:
        d = v.co.normalized()
        k = 1.13 + 0.05 * noise.noise(d * 1.6 + off) + 0.035 * max(0.0, d.z)
        for c, h in cuts:
            dc = d.dot(c)
            if dc > 0.3:
                k = min(k, h / dc)
        k += 0.012 * noise.noise(d * 5.2 + off)
        if d.z < -0.62:                       # flat where it stands
            k = min(k, 1.03)
        v.co = d * R0 * max(k, 1.045)
        v.co.z *= 0.97
    me = bpy.data.meshes.new("Ice")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("Ice", me)
    bpy.context.scene.collection.objects.link(obj)
    dec = obj.modifiers.new("Decimate", "DECIMATE")
    dec.ratio = 0.16
    C.apply_modifiers(obj)
    for p in obj.data.polygons:
        p.use_smooth = True
    C.unwrap_non_overlapping_uv(obj, size=TEX, angle_deg=60.0)
    mat = bpy.data.materials.new("ice_src")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    N, L = nt.nodes.new, nt.links.new
    out, bsdf, tc = N("ShaderNodeOutputMaterial"), N("ShaderNodeBsdfPrincipled"), N("ShaderNodeTexCoord")
    L(bsdf.outputs[0], out.inputs["Surface"])
    fog = N("ShaderNodeTexNoise")
    fog.inputs["Scale"].default_value = 26.0
    fog.inputs["Detail"].default_value = 6.0
    fog.inputs["Distortion"].default_value = 1.2
    L(tc.outputs["Object"], fog.inputs["Vector"])
    crack = N("ShaderNodeTexVoronoi")
    crack.feature = "DISTANCE_TO_EDGE"
    crack.inputs["Scale"].default_value = 30.0
    L(tc.outputs["Object"], crack.inputs["Vector"])
    ramp = N("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = C.hex_rgba("8fb1c2")
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = C.hex_rgba("dcebf0")
    L(fog.outputs["Fac"], ramp.inputs["Fac"])
    line = N("ShaderNodeMapRange")
    line.inputs["From Min"].default_value = 0.0
    line.inputs["From Max"].default_value = 0.035
    line.inputs["To Min"].default_value = 0.75
    line.inputs["To Max"].default_value = 0.0
    L(crack.outputs["Distance"], line.inputs["Value"])
    mix = N("ShaderNodeMixRGB")
    mix.inputs["Color2"].default_value = C.hex_rgba("eef4f5")
    L(line.outputs["Result"], mix.inputs["Fac"])
    L(ramp.outputs["Color"], mix.inputs["Color1"])
    ao = N("ShaderNodeMixRGB")
    ao.name = "AO_MULTIPLY"
    ao.blend_type = "MULTIPLY"
    ao.inputs["Fac"].default_value = 0.0
    ao.inputs["Color2"].default_value = (1, 1, 1, 1)
    L(mix.outputs["Color"], ao.inputs["Color1"])
    L(ao.outputs["Color"], C._socket(bsdf, "Base Color"))
    rr = N("ShaderNodeMapRange")
    rr.inputs["To Min"].default_value = 0.1
    rr.inputs["To Max"].default_value = 0.34
    L(fog.outputs["Fac"], rr.inputs["Value"])
    L(rr.outputs["Result"], C._socket(bsdf, "Roughness"))
    b1 = N("ShaderNodeBump")
    b1.inputs["Strength"].default_value = 0.5
    b1.inputs["Distance"].default_value = 0.0016
    L(fog.outputs["Fac"], b1.inputs["Height"])
    b2 = N("ShaderNodeBump")
    b2.inputs["Strength"].default_value = 0.6
    b2.inputs["Distance"].default_value = 0.0007
    b2.invert = True
    L(line.outputs["Result"], b2.inputs["Height"])
    L(b1.outputs["Normal"], b2.inputs["Normal"])
    L(b2.outputs["Normal"], C._socket(bsdf, "Normal"))
    mat["jk_spec"] = '{"specular": 0.5}'
    obj.data.materials.append(mat)
    C.bake_pbr(obj, size=TEX, ao_strength=0.0)
    C.export_glb(os.path.join(out_dir, "buz_ortu.glb"), [obj])
    if preview_dir:
        os.makedirs(preview_dir, exist_ok=True)
        C.render_preview(os.path.join(preview_dir, "buz_ortu.png"), [obj], size=320, samples=24)
    print("ICE tris", tri_count(obj))


def build_memory_crystal(out_dir: str, preview_dir: str | None) -> None:
    """What a memory stone holds: a slim six-sided crystal, cut flat, with three
    engraved rings that keep a little light (emission map). About 0.04 m in
    radius like the minerals, base at z = 0."""
    C.clear_scene()
    bm = bmesh.new()
    prof = [(0.0, 0.0), (0.0145, 0.009), (0.0205, 0.024), (0.0215, 0.05), (0.0165, 0.066), (0.0, 0.084)]
    rings = []
    for i, (rr, z) in enumerate(prof):
        if rr == 0.0:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((math.cos(math.tau * j / 6 + 0.12 * i) * rr * (1.0 if j % 2 else 0.9), math.sin(math.tau * j / 6 + 0.12 * i) * rr, z)) for j in range(6)])
    for a, b in zip(rings, rings[1:]):
        for j in range(6):
            q = (j + 1) % 6
            if len(a) == 1:
                bm.faces.new((a[0], b[q], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[j], a[q], b[0]))
            else:
                bm.faces.new((a[j], a[q], b[q], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # lying in the shell like something put away with care: tipped on its side
    bmesh.ops.rotate(bm, cent=(0, 0, 0.042), matrix=Matrix.Rotation(math.radians(64), 3, "Y"), verts=bm.verts)
    low = min(v.co.z for v in bm.verts)
    cx = sum(v.co.x for v in bm.verts) / len(bm.verts)
    bmesh.ops.translate(bm, vec=(-cx, 0, -low), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.0011, segments=2, affect="EDGES", profile=0.6)
    me = bpy.data.meshes.new("MemoryCrystal")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("MemoryCrystal", me)
    bpy.context.scene.collection.objects.link(obj)
    for p in me.polygons:
        p.use_smooth = True
    if hasattr(me, "use_auto_smooth"):
        me.use_auto_smooth = True
        me.auto_smooth_angle = math.radians(28.0)
    C.unwrap_non_overlapping_uv(obj, size=TEX // 2, angle_deg=50.0)
    mat = bpy.data.materials.new("memory_src")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    N, L = nt.nodes.new, nt.links.new
    out, bsdf, tc = N("ShaderNodeOutputMaterial"), N("ShaderNodeBsdfPrincipled"), N("ShaderNodeTexCoord")
    L(bsdf.outputs[0], out.inputs["Surface"])
    axis = Matrix.Rotation(math.radians(64), 3, "Y") @ Vector((0, 0, 1))
    dot = N("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.inputs[1].default_value = axis
    L(tc.outputs["Object"], dot.inputs[0])
    mist = N("ShaderNodeTexNoise")
    mist.inputs["Scale"].default_value = 60.0
    mist.inputs["Detail"].default_value = 5.0
    mist.inputs["Distortion"].default_value = 1.5
    L(tc.outputs["Object"], mist.inputs["Vector"])
    ramp = N("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.3
    ramp.color_ramp.elements[0].color = C.hex_rgba("5d4a92")
    ramp.color_ramp.elements[1].position = 0.72
    ramp.color_ramp.elements[1].color = C.hex_rgba("c3b0ee")
    L(mist.outputs["Fac"], ramp.inputs["Fac"])
    # rings: thin bands along the crystal's axis
    ring_sum = None
    base = min(axis @ v.co for v in me.vertices)
    for at in (0.026, 0.04, 0.054):
        sub = N("ShaderNodeMath")
        sub.operation = "SUBTRACT"
        L(dot.outputs["Value"], sub.inputs[0])
        sub.inputs[1].default_value = base + at
        ab = N("ShaderNodeMath")
        ab.operation = "ABSOLUTE"
        L(sub.outputs[0], ab.inputs[0])
        mr = N("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0.0005
        mr.inputs["From Max"].default_value = 0.0009
        mr.inputs["To Min"].default_value = 1.0
        mr.inputs["To Max"].default_value = 0.0
        L(ab.outputs[0], mr.inputs["Value"])
        if ring_sum is None:
            ring_sum = mr.outputs["Result"]
        else:
            ad = N("ShaderNodeMath")
            ad.operation = "MAXIMUM"
            L(ring_sum, ad.inputs[0])
            L(mr.outputs["Result"], ad.inputs[1])
            ring_sum = ad.outputs[0]
    mix = N("ShaderNodeMixRGB")
    mix.inputs["Color2"].default_value = C.hex_rgba("e6dcf7")
    L(ring_sum, mix.inputs["Fac"])
    L(ramp.outputs["Color"], mix.inputs["Color1"])
    ao = N("ShaderNodeMixRGB")
    ao.name = "AO_MULTIPLY"
    ao.blend_type = "MULTIPLY"
    ao.inputs["Fac"].default_value = 0.0
    ao.inputs["Color2"].default_value = (1, 1, 1, 1)
    L(mix.outputs["Color"], ao.inputs["Color1"])
    L(ao.outputs["Color"], C._socket(bsdf, "Base Color"))
    C._socket(bsdf, "Roughness").default_value = 0.2
    em = N("ShaderNodeMixRGB")
    em.inputs["Color1"].default_value = C.hex_rgba("3b2f63")
    em.inputs["Color2"].default_value = C.hex_rgba("d9c8ff")
    L(ring_sum, em.inputs["Fac"])
    L(em.outputs["Color"], C._socket(bsdf, "Emission Color", "Emission"))
    C._socket(bsdf, "Emission Strength").default_value = 1.0
    mat["jk_spec"] = '{"specular": 0.7, "emission": true, "emission_strength": 0.9}'
    obj.data.materials.append(mat)
    C.bake_pbr(obj, size=TEX // 2, ao_strength=0.0, emission_map=True)
    path = os.path.join(os.path.dirname(out_dir), "minerals", "memory_crystal.glb") if out_dir == OUT_DIR else os.path.join(out_dir, "memory_crystal.glb")
    C.export_glb(path, [obj])
    if preview_dir:
        C.render_preview(os.path.join(preview_dir, "memory_crystal.png"), [obj], size=320, samples=24)
    print("CRYSTAL tris", tri_count(obj))


def main(argv) -> int:
    out_dir = OUT_DIR
    only = None
    preview = None
    if "--out" in argv:
        out_dir = argv[argv.index("--out") + 1]
    if "--only" in argv:
        only = argv[argv.index("--only") + 1]
    if "--preview" in argv:
        preview = argv[argv.index("--preview") + 1]
    if only is None or "buz_ortu" in only.split(","):
        build_ice(out_dir, preview)
    if only is None or "memory_crystal" in only.split(","):
        build_memory_crystal(out_dir, preview)
    for shell_id in C.SHELLS:
        if only and shell_id not in only.split(","):
            continue
        info = build(shell_id, out_dir, preview)
        total = sum(info["tris"].values())
        assert 1500 <= total <= 2800, f"{shell_id}: {total} triangles"
        print("GEODE", info, "total_tris", total)
    return 0


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    sys.exit(main(args))
