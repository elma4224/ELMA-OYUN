"""The player's figure (tools/people/player.py) in Blender.

    /opt/pyenv/bin/python tools/people/player.py <folder> m f
    bash tools/blender/blender.sh tools/blender/build_player.py -- --src <folder> --draft <folder>
        [--who player_m_open] [--views front,back] [--tile 900] [--samples 24] [--colours <json>]

--draft renders pictures of the sculpt itself, nothing baked.
"""
import argparse
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402
import build_workbench as W  # noqa: E402
from build_people import lin, mesh_obj  # noqa: E402

GREY = 0.80
COLOURS = {"Suit": "46566e", "Plate": "e9dfcb", "Accent": "c9622f", "Glove": "39414f", "Skin": "d9a27c", "Hair": "3a2a22"}
METAL = {"metal": 0.85}


def srgb(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def material(meta, tint):
    m = bpy.data.materials.new(meta["name"])
    m.use_nodes = True
    t = W.Nodes(m)
    out = t.n("ShaderNodeOutputMaterial")
    pos = t.n("ShaderNodeTexCoord").outputs["Object"]
    a = t.n("ShaderNodeAttribute")
    a.attribute_name = "Paint"
    kind = meta["kind"]
    if kind == "light":
        e = t.n("ShaderNodeEmission")
        t.link(a.outputs["Color"], e.inputs["Color"])
        e.inputs["Strength"].default_value = meta["glow"]
        t.link(e.outputs[0], out.inputs["Surface"])
        return m
    if kind == "glass":
        g = t.n("ShaderNodeBsdfGlossy")
        g.inputs["Roughness"].default_value = 0.03
        tr = t.n("ShaderNodeBsdfTransparent")
        tr.inputs["Color"].default_value = (0.80, 0.92, 0.94, 1.0)
        fr = t.n("ShaderNodeFresnel")
        fr.inputs["IOR"].default_value = 1.35
        k = t.math("ADD", t.math("MULTIPLY", fr.outputs[0], 0.8), 0.02)
        mx = t.n("ShaderNodeMixShader")
        t.link(k, mx.inputs[0])
        t.link(tr.outputs[0], mx.inputs[1])
        t.link(g.outputs[0], mx.inputs[2])
        t.link(mx.outputs[0], out.inputs["Surface"])
        return m
    b = t.n("ShaderNodeBsdfPrincipled")
    t.link(b.outputs[0], out.inputs["Surface"])
    c = t.n("ShaderNodeVectorMath", Vector=a.outputs["Color"])
    c.operation = "MULTIPLY"
    c.inputs[1].default_value = tuple(tint)
    t.link(c.outputs["Vector"], C._socket(b, "Base Color"))
    C._socket(b, "Metallic").default_value = METAL.get(kind, 0.0)
    C._socket(b, "Specular IOR Level", "Specular").default_value = 0.45
    if kind == "skin":
        for nm in ("Subsurface Weight", "Subsurface"):
            if nm in b.inputs:
                b.inputs[nm].default_value = 0.22
        b.inputs["Subsurface Radius"].default_value = (0.012, 0.005, 0.003)
        if "Subsurface Scale" in b.inputs:
            b.inputs["Subsurface Scale"].default_value = 0.6
    r = t.math("ADD", meta["rough"], t.math("MULTIPLY", t.math("SUBTRACT", t.noise(pos, 70.0, 3.0), 0.5), 0.10), clamp=True)
    t.link(r, C._socket(b, "Roughness"))
    if kind == "cloth":
        wv = t.math("ADD", t.math("SINE", t.math("MULTIPLY", t.n("ShaderNodeSeparateXYZ", Vector=pos).outputs[0], 2600.0)),
                    t.math("SINE", t.math("MULTIPLY", t.n("ShaderNodeSeparateXYZ", Vector=pos).outputs[2], 2600.0)))
        h, strength, dist = t.math("ADD", t.math("MULTIPLY", wv, 0.25), t.noise(pos, 130.0, 3.0)), 0.35, 0.0008
    elif kind == "plate":
        h, strength, dist = t.noise(pos, 260.0, 2.0), 0.05, 0.0004
    else:
        h, strength, dist = t.noise(pos, 170.0, 3.0), 0.10, 0.0005
    bump = t.n("ShaderNodeBump", Height=h)
    bump.inputs["Strength"].default_value = strength
    bump.inputs["Distance"].default_value = dist
    t.link(bump.outputs["Normal"], C._socket(b, "Normal"))
    return m


def load(src, who, colours, at=(0.0, 0.0), turn=0.0):
    z = np.load(os.path.join(src, who + ".npz"))
    with open(os.path.join(src, who + ".json")) as f:
        meta = json.load(f)
    lo, hi = np.full(3, 9.0), np.full(3, -9.0)
    for i, p in enumerate(meta):
        k = "p%03d_" % i
        v = z[k + "v"]
        lo, hi = np.minimum(lo, v.min(0)), np.maximum(hi, v.max(0))
        o = mesh_obj(p["name"], v, z[k + "f"])
        o.location, o.rotation_euler = (at[0], at[1], 0.0), (0, 0, math.radians(turn))
        col = lin(np.clip(z[k + "c"], 0, 1))
        a = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.hstack([col, np.ones((len(col), 1), np.float32)]).astype(np.float32).ravel())
        tint = np.ones(3)
        if p["slot"] in colours:
            tint = lin(srgb(colours[p["slot"]])) / lin(np.array([GREY]))[0]
        o.data.materials.append(material(p, tint))
    held = os.path.join(src, who + "_held.json")
    if os.path.exists(held):
        with open(held) as f:
            for t in json.load(f):
                hold(t, at, turn)
    return lo, hi


def hold(t, at, turn):
    """A model of the game in the figure's hand; t["m"] is 3 x 4, Godot axes."""
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=t["glb"])
    m = np.vstack([np.array(t["m"]), [0, 0, 0, 1]])
    c = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1.0]])      # Godot -> Blender
    a = math.radians(turn)
    put = np.array([[math.cos(a), -math.sin(a), 0, at[0]], [math.sin(a), math.cos(a), 0, at[1]], [0, 0, 1, 0], [0, 0, 0, 1.0]])
    w = Matrix((put @ c @ m @ np.linalg.inv(c)).tolist())
    for o in set(bpy.data.objects) - old:
        if o.parent is None:
            o.matrix_world = w @ o.matrix_world


VIEWS = {"head": (20, 2), "headf": (0, 0), "heads": (88, 2), "headb": (215, 12), "front": (0, 3), "three": (34, 6), "side": (90, 4), "back": (180, 5), "back3": (214, 9), "top": (28, 38), "bust": (24, 3), "bustback": (200, 12), "bustside": (78, 3), "arm": (62, 24), "feet": (36, 16)}
CLOSE = {"head": (1.605, 0.150), "headf": (1.605, 0.150), "heads": (1.605, 0.155), "headb": (1.605, 0.155), "bust": (1.52, 0.29), "bustback": (1.40, 0.36), "bustside": (1.52, 0.29), "arm": (1.06, 0.26), "feet": (0.20, 0.27)}


def stage(samples, dark=False):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 5
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = C.hex_rgba("66738a" if dark else "9aa3ad")
    bg.inputs["Strength"].default_value = 0.40 if dark else 0.55
    lights = (("ffe2bf", 3.4, (50, 0, 40), 0.30), ("a9c8ff", 3.2, (62, 0, -140), 0.35), ("ffd9b0", 1.6, (66, 0, 150), 0.4), ("dfe8ff", 0.35, (78, 0, -30), 0.7)) if dark else \
        (("ffe6c8", 3.6, (48, 0, 38), 0.35), ("bcd0ee", 1.3, (60, 0, -130), 0.5), ("ffffff", 0.7, (70, 0, 180), 0.6))
    for col, energy, turn, soft in lights:
        ld = bpy.data.lights.new("Sun", "SUN")
        ld.color, ld.energy, ld.angle = C.hex_rgba(col)[:3], energy, soft
        lo = bpy.data.objects.new("Sun", ld)
        lo.rotation_euler = tuple(math.radians(a) for a in turn)
        scene.collection.objects.link(lo)
    # a sheet of floor that curves up behind the figures; it turns with the camera
    import bmesh
    me = bpy.data.meshes.new("Stage")
    bm = bmesh.new()
    prof = [(-16.0, 0.0), (2.4, 0.0)] + [(2.4 + 6.0 * math.sin(t), 6.0 - 6.0 * math.cos(t)) for t in np.linspace(0.06, math.pi / 2, 24)] + [(8.4, 14.0)]
    rows = [[bm.verts.new((x, y, z)) for x in (-30.0, 30.0)] for y, z in prof]
    for a, b in zip(rows, rows[1:]):
        bm.faces.new((a[0], a[1], b[1], b[0]))
    bm.to_mesh(me)
    for q in me.polygons:
        q.use_smooth = True
    o = bpy.data.objects.new("Stage", me)
    m = bpy.data.materials.new("Stage")
    m.use_nodes = True
    pb = m.node_tree.nodes["Principled BSDF"]
    C._socket(pb, "Base Color").default_value = C.hex_rgba("343a48" if dark else "8b9099")
    C._socket(pb, "Roughness").default_value = 0.9
    me.materials.append(m)
    scene.collection.objects.link(o)
    o.visible_shadow = False
    return scene


def aim(scene, cam, ctr, half, az, el, w, h):
    cd = cam.data
    dist = half / math.tan(cd.angle / 2) * (1.0 if h >= w else w / h)
    e, z = math.radians(el), math.radians(az)
    cam.location = ctr + Vector((math.sin(z) * math.cos(e), -math.cos(z) * math.cos(e), math.sin(e))) * dist
    cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = w, h


def group(a):
    """All of --who in one picture, side by side, turned a little inward."""
    many = a.who.split(",")
    given = json.loads(a.colours) if a.colours else {}
    C.clear_scene()
    step = a.step
    for i, who in enumerate(many):
        x = (i - (len(many) - 1) / 2) * step
        load(a.src, who, {**COLOURS, **given.get(who, {})}, (x, 0.0), -11.0 * x / max(step, 0.1))
    scene = stage(a.samples, a.dark)
    cd = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cd)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cd.lens = 70
    w, h = int(a.tile * a.wide), a.tile
    aim(scene, cam, Vector((0, 0, a.high)), a.half, a.az, a.el, w, h)
    bpy.data.objects["Stage"].rotation_euler = (0, 0, math.radians(a.az))
    scene.render.filepath = os.path.join(a.draft, a.name + ".png")
    bpy.ops.render.render(write_still=True)
    print("DRAFT", scene.render.filepath, flush=True)


def draft(a):
    if a.group:
        return group(a)
    colours = dict(COLOURS)
    if a.colours:
        colours.update(json.loads(a.colours))
    os.makedirs(a.draft, exist_ok=True)
    for who in a.who.split(","):
        C.clear_scene()
        lo, hi = load(a.src, who, colours)
        scene = stage(a.samples, a.dark)
        cd = bpy.data.cameras.new("Cam")
        cam = bpy.data.objects.new("Cam", cd)
        scene.collection.objects.link(cam)
        scene.camera = cam
        cd.clip_start = 0.02
        for name in a.views.split(","):
            az, el = VIEWS[name]
            cd.lens = 75
            if name in CLOSE:
                y, half = CLOSE[name]
                ctr = Vector((0.0 if name != "arm" else 0.30, 0, y))
                if name == "feet":
                    ctr = Vector((0, 0, y))
                w, h = a.tile, a.tile
            else:
                ctr, half = Vector((0, 0, 0.92)), 1.00
                w, h = int(a.tile * 0.62), a.tile
            dist = half / math.tan(cd.angle / 2) if w >= h else half / math.tan(cd.angle / 2)
            e, z = math.radians(el), math.radians(az)
            cam.location = ctr + Vector((math.sin(z) * math.cos(e), -math.cos(z) * math.cos(e), math.sin(e))) * dist
            cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
            for q in bpy.data.objects:
                if q.name == "Stage":
                    q.rotation_euler = (0, 0, z)
            scene.render.resolution_x, scene.render.resolution_y = w, h
            scene.render.filepath = os.path.join(a.draft, "%s_%s.png" % (who, name))
            bpy.ops.render.render(write_still=True)
            print("DRAFT", scene.render.filepath, flush=True)


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--draft", default="")
    ap.add_argument("--who", default="player_m_open")
    ap.add_argument("--views", default="three")
    ap.add_argument("--tile", type=int, default=900)
    ap.add_argument("--samples", type=int, default=20)
    ap.add_argument("--colours", default="")
    ap.add_argument("--dark", action="store_true")
    ap.add_argument("--group", action="store_true")
    ap.add_argument("--name", default="group")
    ap.add_argument("--step", type=float, default=0.92)
    ap.add_argument("--wide", type=float, default=1.78)
    ap.add_argument("--high", type=float, default=0.92)
    ap.add_argument("--half", type=float, default=1.02)
    ap.add_argument("--az", type=float, default=0.0)
    ap.add_argument("--el", type=float, default=4.0)
    draft(ap.parse_args(argv))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
