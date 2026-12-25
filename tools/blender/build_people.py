"""Turns the sculpted people of Zuva (tools/people/sculpt.py) into rigged,
textured .glb files.

    /opt/pyenv/bin/python tools/people/sculpt.py <folder>
    bash tools/blender/blender.sh tools/blender/build_people.py -- --src <folder> [--only zib,zub,zab,hand]
        [--draft <folder>]  (pictures of the sculpts, nothing baked)

The fine sculpt is baked onto a light mesh: colour, roughness, metal and a
tangent-space normal map, with the soft shade of folds and corners in the
colour. All bones point straight up and are not turned, so the game can pose
them in the person's own axes (Visitor). One mesh, one material, one skeleton.
"""

import argparse
import json
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(1, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "people"))
import common as C  # noqa: E402
import build_workbench as W  # noqa: E402
from mend import mend  # noqa: E402

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(REPO, "assets", "models", "people")
SIZE = 2048                          # texture side; --size for quick tries
METAL = {"brass": 0.78}
FACE = {"Head": 2.1, "Eye": 2.4, "Lid": 1.6, "Arm": 1.25, "Word": 2.0, "Stone": 1.8}     # texel share


def to_b(v):
    """Godot axes -> Blender axes."""
    return np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)


def mesh_obj(name, v, f):
    me = bpy.data.meshes.new(name)
    v = to_b(np.asarray(v, np.float32))
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", v.ravel())
    me.loops.add(len(f) * 3)
    me.loops.foreach_set("vertex_index", np.asarray(f, np.int32).ravel())
    me.polygons.add(len(f))
    me.polygons.foreach_set("loop_start", np.arange(0, len(f) * 3, 3, dtype=np.int32))
    me.polygons.foreach_set("loop_total", np.full(len(f), 3, np.int32))
    me.update(calc_edges=True)
    me.validate()
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def high_material(name, meta, src):
    """The sculpt's look: painted colour or woven picture, fine skin or threads."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = W.Nodes(m)
    out = t.n("ShaderNodeOutputMaterial")
    out.name = "OUT"
    b = t.n("ShaderNodeBsdfPrincipled")
    b.name = "BSDF"
    t.link(b.outputs[0], out.inputs["Surface"])
    pos = t.n("ShaderNodeTexCoord").outputs["Object"]
    if meta["art"]:
        uv = t.n("ShaderNodeUVMap")
        uv.uv_map = "Paint"
        tex = t.n("ShaderNodeTexImage", Vector=uv.outputs["UV"])
        tex.image = bpy.data.images.load(os.path.join(src, meta["art"] + ".png"), check_existing=True)
        tex.extension = "EXTEND"
        col = tex.outputs["Color"]
    else:
        a = t.n("ShaderNodeAttribute")
        a.attribute_name = "Paint"
        col = a.outputs["Color"]
    kind = meta["kind"]
    big = t.noise(pos, 9.0, 2.0)
    v = t.math("ADD", 0.93, t.math("MULTIPLY", big, 0.14))
    c = t.n("ShaderNodeVectorMath", Vector=col)
    c.operation = "SCALE"
    t.link(v, c.inputs["Scale"])
    t.link(c.outputs["Vector"], C._socket(b, "Base Color"))
    r = t.math("ADD", meta["rough"], t.math("MULTIPLY", t.math("SUBTRACT", t.noise(pos, 60.0, 3.0), 0.5), 0.10), clamp=True)
    t.link(r, C._socket(b, "Roughness"))
    C._socket(b, "Metallic").default_value = METAL.get(kind, 0.0)
    C._socket(b, "Specular IOR Level", "Specular").default_value = 0.4
    if kind == "skin":
        pores = t.n("ShaderNodeTexVoronoi", Vector=pos, Scale=330.0)
        h = t.math("ADD", t.math("MULTIPLY", pores.outputs["Distance"], 0.8), t.math("MULTIPLY", t.noise(pos, 150.0, 4.0), 0.9))
        strength, dist = 0.30, 0.0006
    elif kind == "cloth" and meta["art"]:
        sep = t.n("ShaderNodeSeparateXYZ", Vector=uv.outputs["UV"])
        a_ = t.math("SINE", t.math("MULTIPLY", sep.outputs[0], 2400.0))
        b_ = t.math("SINE", t.math("MULTIPLY", sep.outputs[1], 1700.0))
        h = t.math("ADD", t.math("MULTIPLY", t.math("ADD", a_, b_), 0.35), t.math("MULTIPLY", t.noise(pos, 120.0, 3.0), 0.9))
        strength, dist = 0.42, 0.0011
    else:
        h = t.noise(pos, 140.0, 3.0)
        strength, dist = 0.12, 0.0005
    bump = t.n("ShaderNodeBump", Height=h)
    bump.inputs["Strength"].default_value = strength
    bump.inputs["Distance"].default_value = dist
    t.link(bump.outputs["Normal"], C._socket(b, "Normal"))
    return m


def cut_rings(obj, at):
    """Loops of edges across the figure, at these z (Godot axes)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for z in at:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=0.0002, plane_co=(0, -z, 0), plane_no=(0, 1, 0))
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.polygons.foreach_set("use_smooth", np.ones(len(obj.data.polygons), bool))


def load(src, pid, low=True):
    """Objects of a person: [(meta, high, low, weights)]."""
    z = np.load(os.path.join(src, pid + ".npz"))
    with open(os.path.join(src, pid + ".json")) as f:
        meta = json.load(f)
    out = []
    for i, p in enumerate(meta["parts"]):
        k = "p%02d_" % i
        hi = mesh_obj(p["name"] + "_hi", z[k + "v"], z[k + "f"])
        if k + "col" in z:
            col = lin(np.clip(z[k + "col"], 0, 1))
            a = hi.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
            a.data.foreach_set("color", np.hstack([col, np.ones((len(col), 1), np.float32)]).astype(np.float32).ravel())
        if k + "uv" in z:
            uv = z[k + "uv"][z[k + "f"].ravel()].copy()
            uv[:, 1] = 1.0 - uv[:, 1]
            hi.data.uv_layers.new(name="Paint").data.foreach_set("uv", uv.astype(np.float32).ravel())
        hi.data.materials.append(high_material(p["name"], p, src))
        lo = None
        w = z[k + "w"]
        if low:
            if k + "low_v" in z:
                lo = mesh_obj(p["name"], z[k + "low_v"], z[k + "low_f"])
            else:
                lo = hi.copy()
                lo.data = hi.data.copy()
                lo.name = p["name"]
                bpy.context.scene.collection.objects.link(lo)
                lo.data.materials.clear()
                for n, b in enumerate(p["bones"]):                # weights ride along while the mesh is thinned out
                    g = lo.vertex_groups.new(name=b)
                    col_w = w[:, n]
                    for q in np.unique(np.round(col_w, 2)):
                        if q > 0.004:
                            g.add(np.nonzero(np.round(col_w, 2) == q)[0].tolist(), float(q), "REPLACE")
                tris = len(hi.data.polygons)
                if p["low"] and p["low"] < tris:
                    d = lo.modifiers.new("Thin", "DECIMATE")
                    d.ratio = p["low"] / float(tris)
                    C.select_only([lo])
                    bpy.context.view_layer.objects.active = lo
                    bpy.ops.object.modifier_apply(modifier="Thin")
                if p.get("rings"):                                # more loops where it bends, each with the weights of the sculpt itself
                    cut_rings(lo, p["rings"])
                    tree = KDTree(len(hi.data.vertices))
                    for q in hi.data.vertices:
                        tree.insert(q.co, q.index)
                    tree.balance()
                    lo.vertex_groups.clear()
                    w = w[[tree.find(q.co)[1] for q in lo.data.vertices]]
                else:
                    w = None
            if w is not None:
                for n, b in enumerate(p["bones"]):
                    g = lo.vertex_groups.new(name=b)
                    for vi, q in enumerate(w[:, n]):
                        if q > 0.004:
                            g.add([vi], float(q), "REPLACE")
        out.append((p, hi, lo))
    return meta, out


# --- light mesh: UVs --------------------------------------------------------------------------

def lay_out(parts):
    """One UV square for the whole person; cloth keeps its woven grid as one
    piece, faces get more room."""
    for p, _hi, lo in parts:
        me = lo.data
        while me.uv_layers:
            me.uv_layers.remove(me.uv_layers[0])
        me.uv_layers.new(name="UVMap")
        C.select_only([lo])
        bpy.context.view_layer.objects.active = lo
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(78), island_margin=0.0, area_weight=0.6, correct_aspect=True, scale_to_bounds=False)
        bpy.ops.uv.average_islands_scale()
        bpy.ops.object.mode_set(mode="OBJECT")
        area3 = sum(q.area for q in me.polygons)
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers[0].data.foreach_get("uv", uv)
        t = uv.reshape(-1, 3, 2)
        a, b = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
        area2 = 0.5 * np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum()
        k = math.sqrt(area3 / max(area2, 1e-12)) * next((q for n, q in FACE.items() if p["name"].startswith(n)), 1.0)
        me.uv_layers[0].data.foreach_set("uv", uv * k)


def pack(obj):
    C.select_only([obj])
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=5.0 / SIZE)
    bpy.ops.object.mode_set(mode="OBJECT")


# --- baking ---------------------------------------------------------------------------------------

def _through_emission(mats, socket):
    """Lets every sculpt material show one of its inputs as light. Returns undo."""
    undo = []
    for m in mats:
        nt = m.node_tree
        b, out = nt.nodes["BSDF"], nt.nodes["OUT"]
        e = nt.nodes.new("ShaderNodeEmission")
        s = C._socket(b, socket)
        if s.is_linked:
            nt.links.new(s.links[0].from_socket, e.inputs["Color"])
        else:
            v = s.default_value
            e.inputs["Color"].default_value = (v, v, v, 1.0) if isinstance(v, float) else tuple(v)
        nt.links.new(e.outputs[0], out.inputs["Surface"])
        undo.append((nt, e, b, out))
    return undo


def _back(undo):
    for nt, e, b, out in undo:
        nt.links.new(b.outputs[0], out.inputs["Surface"])
        nt.nodes.remove(e)


def bake(pid, parts):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.use_denoising = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    imgs = {n: C._bake_image("%s_%s" % (pid, n), SIZE, non_color=n != "albedo") for n in ("albedo", "roughness", "metallic", "normal", "ao")}
    imgs["normal"].generated_color = (0.5, 0.5, 1.0, 1.0)
    mat = bpy.data.materials.new(pid + "_mat")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    mat.node_tree.nodes.active = node
    for _p, _hi, lo in parts:
        lo.data.materials.clear()
        lo.data.materials.append(mat)
    # the shade of the whole figure on itself (light meshes)
    node.image = imgs["ao"]
    for _p, hi, lo in parts:
        hi.hide_render = True
        lo.hide_render = False
    scene.cycles.samples = 40
    scene.world.light_settings.distance = 0.16
    for i, (_p, _hi, lo) in enumerate(parts):
        C.select_only([lo])
        bpy.context.view_layer.objects.active = lo
        bpy.ops.object.bake(type="AO", margin=8, use_clear=i == 0, use_selected_to_active=False)
    for channel, socket in (("albedo", "Base Color"), ("roughness", "Roughness"), ("metallic", "Metallic"), ("normal", None)):
        node.image = imgs[channel]
        undo = _through_emission([hi.data.materials[0] for _p, hi, _lo in parts], socket) if socket else []
        scene.cycles.samples = 6 if socket else 10
        for i, (p, hi, lo) in enumerate(parts):
            for _q, h2, l2 in parts:
                h2.hide_render = h2 is not hi
                l2.hide_render = l2 is not lo
            bpy.ops.object.select_all(action="DESELECT")
            hi.select_set(True)
            lo.select_set(True)
            bpy.context.view_layer.objects.active = lo
            reach = 0.004 if p["name"].startswith(("Eye", "Lid", "Small", "Word", "String", "Cord")) else 0.016
            kw = {} if socket else {"normal_space": "TANGENT", "normal_r": "POS_X", "normal_g": "POS_Y", "normal_b": "POS_Z"}
            bpy.ops.object.bake(type="EMIT" if socket else "NORMAL", margin=8, use_clear=i == 0, use_selected_to_active=True,
                                cage_extrusion=reach, max_ray_distance=reach * 2.2, **kw)
        _back(undo)
        print("BAKED", pid, channel, flush=True)
    # rays that passed over a rim and hit the wall inside left dark marks: fill them from beside
    maps, tris = {k: C.image_array(imgs[k]) for k in ("albedo", "roughness", "metallic", "normal")}, []
    for _p, _hi, lo in parts:
        me = lo.data
        me.calc_loop_triangles()
        uv, t = np.empty(len(me.loops) * 2, np.float32), np.empty(len(me.loop_triangles) * 3, np.int32)
        me.uv_layers[0].data.foreach_get("uv", uv)
        me.loop_triangles.foreach_get("loops", t)
        tris.append(uv.reshape(-1, 2)[t].reshape(-1, 3, 2) * SIZE)
    print("MENDED", pid, mend(maps, np.vstack(tris)), "texels", flush=True)
    for k, m in maps.items():
        imgs[k].pixels.foreach_set(m.ravel())
        imgs[k].update()
    # soft shade into the colour, and a second, gentler colour of light in it (skin never goes grey)
    al, ao = C.image_array(imgs["albedo"]), C.image_array(imgs["ao"])
    k = np.clip(ao[..., :1], 0, 1)
    warm = np.array([1.0, 0.90, 0.97], np.float32)
    al[..., :3] = np.clip(al[..., :3] * (0.55 + 0.45 * k) * (warm + (1 - warm) * k), 0.03, 0.96)
    imgs["albedo"].pixels.foreach_set(al.ravel().astype(np.float32))
    imgs["albedo"].update()
    return mat, imgs


def rebuild(mat, imgs, pid):
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    for k in ("albedo", "roughness", "metallic", "normal"):
        imgs[k].pack()
    C._rebuild_textured(mat, {k: imgs[k] for k in ("albedo", "roughness", "metallic", "normal")}, {"specular": 0.4, "emission_strength": 0.0})


# --- skeleton -------------------------------------------------------------------------------------------

def skeleton(pid, joints, obj):
    ad = bpy.data.armatures.new(pid + "_bones")
    ao = bpy.data.objects.new("Bones", ad)
    bpy.context.scene.collection.objects.link(ao)
    C.select_only([ao])
    bpy.context.view_layer.objects.active = ao
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for b, (parent, at) in joints.items():
        e = ad.edit_bones.new(b)
        e.head = Vector((at[0], -at[2], at[1]))
        e.tail = e.head + Vector((0, 0, 0.05))
        e.roll = 0.0
        made[b] = e
        if parent:
            e.parent = made[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    m = obj.modifiers.new("Bones", "ARMATURE")
    m.object = ao
    obj.parent = ao
    return ao


def build(src, pid, out):
    C.clear_scene()
    meta, parts = load(src, pid)
    lay_out(parts)
    # everything shares one square: join copies to pack, then read the UVs back
    lows = [lo for _p, _h, lo in parts]
    counts = [len(lo.data.loops) for lo in lows]
    copies = []
    for lo in lows:
        c = lo.copy()
        c.data = lo.data.copy()
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    C.select_only(copies)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.object.join()
    joined = copies[0]
    pack(joined)
    uv = np.empty(len(joined.data.loops) * 2, np.float32)
    joined.data.uv_layers[0].data.foreach_get("uv", uv)
    at = 0
    for lo, n in zip(lows, counts):
        lo.data.uv_layers[0].data.foreach_set("uv", uv[at * 2:(at + n) * 2])
        at += n
    bpy.data.objects.remove(joined, do_unlink=True)
    mat, imgs = bake(pid, parts)
    for _p, hi, _lo in parts:
        bpy.data.objects.remove(hi, do_unlink=True)
    slots = {}
    for p, _hi, lo in parts:                                 # surfaces the game colours by itself (the hand)
        if "slot" in p:
            m = slots.setdefault(p["slot"], bpy.data.materials.get(p["slot"]) or bpy.data.materials.new(p["slot"]))
            lo.data.materials.clear()
            lo.data.materials.append(m)
    C.select_only(lows)
    bpy.context.view_layer.objects.active = lows[0]
    bpy.ops.object.join()
    body = lows[0]
    body.name = body.data.name = "Body"
    body.hide_render = False
    rebuild(mat, imgs, pid)
    if slots:
        names = [m.name for m in body.data.materials]
        for i, n in enumerate(names):
            c = mat.copy()
            bpy.data.materials[n].name = n + "_old"
            c.name = n
            body.data.materials[i] = c
        for a in list(body.data.color_attributes):           # the paint is in the texture now; the game would multiply it in once more
            body.data.color_attributes.remove(a)
    else:                                                    # the visitors: half of it once more, a plain purple, neither pale nor dark
        for a in body.data.color_attributes:
            c = np.empty(len(a.data) * 4, np.float32)
            a.data.foreach_get("color", c)
            a.data.foreach_set("color", np.sqrt(np.clip(c, 0, 1)))
    arm = skeleton(pid, meta["joints"], body)
    os.makedirs(out, exist_ok=True)
    C.select_only([body, arm])
    path = os.path.join(out, pid + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                              export_materials="EXPORT", export_image_format="AUTO", export_texcoords=True, export_normals=True,
                              export_tangents=True, export_extras=True, export_cameras=False, export_lights=False,
                              export_skins=True, export_def_bones=False, export_animations=False, export_morph=False,
                              export_all_influences=False)
    print("PERSON", pid, [m.name for m in body.data.materials], len(body.data.polygons), "tris", os.path.getsize(path) // 1024, "KB", flush=True)


def draft(src, pid, out, views, tile, samples):
    """Pictures of the sculpt itself."""
    C.clear_scene()
    meta, parts = load(src, pid, low=False)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = C.hex_rgba("8d97a6")
    bg.inputs["Strength"].default_value = 0.7
    for col, energy, rot in (("ffe2c0", 3.4, (52, 0, 40)), ("c4d4ef", 1.2, (62, 0, -125))):
        ld = bpy.data.lights.new("Sun", "SUN")
        ld.color = C.hex_rgba(col)[:3]
        ld.energy = energy
        ld.angle = 0.25
        lo = bpy.data.objects.new("Sun", ld)
        lo.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.collection.objects.link(lo)
    for p, hi, _lo in parts:
        hi.hide_render = p["name"].startswith("Lid")
    cd = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cd)
    scene.collection.objects.link(cam)
    scene.camera = cam
    h = meta["height"]
    head = Vector(meta["joints"].get("head", (None, (0, 0, 0)))[1])
    for name, az, el, close in views:
        a, e = math.radians(az), math.radians(el)
        cd.lens = 70
        ctr = Vector((0, 0, h * 0.5)) if not close else Vector((0, -0.02, head.y + h * 0.045))
        half = h * 0.56 if not close else h * (0.135 if pid != "zab" else 0.17)
        if pid == "hand":                                    # the player's own: `close` is the middle and half the size
            ctr, half = Vector(close[:3]), close[3]
        elif close == "hand":
            q = meta["joints"]["hand_l"][1]
            ctr, half = Vector((q[0], -q[2] - 0.03, q[1] - h * 0.03)), h * 0.10
        dist = half / math.tan(cd.angle / 2)
        cam.location = ctr + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        cd.clip_start = 0.02
        scene.render.resolution_x = tile if close else int(tile * 0.62)
        scene.render.resolution_y = tile
        scene.render.filepath = os.path.join(out, "%s_%s.png" % (pid, name))
        bpy.ops.render.render(write_still=True)
        print("DRAFT", scene.render.filepath, flush=True)


HAND_VIEWS = [("back", -40, 58, (0, 0.05, 0, 0.14)), ("under", 150, -38, (0, 0.05, 0, 0.14)), ("wrist", -30, 62, (0, -0.02, 0.02, 0.058)), ("wrist2", 60, 20, (0, -0.02, 0, 0.058))]
VIEWS = [("front", 12, 4, False), ("side", 68, 6, False), ("face", 18, 2, True), ("face2", 62, 6, True), ("hand", -28, 22, "hand")]


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--only", default="zib,zub,zab")
    ap.add_argument("--draft", default="")
    ap.add_argument("--views", default="")
    ap.add_argument("--tile", type=int, default=560)
    ap.add_argument("--samples", type=int, default=14)
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--size", type=int, default=SIZE)
    a = ap.parse_args(argv)
    globals()["SIZE"] = a.size
    for pid in a.only.split(","):
        if a.draft:
            os.makedirs(a.draft, exist_ok=True)
            draft(a.src, pid, a.draft, [v for v in (HAND_VIEWS if pid == "hand" else VIEWS) if not a.views or v[0] in a.views.split(",")], a.tile, a.samples)
        else:
            build(a.src, pid, a.out)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
