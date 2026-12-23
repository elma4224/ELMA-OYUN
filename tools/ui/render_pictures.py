"""Step 1 of the catalogue pictures: renders the game's own models and saves
what the printing step needs (colour, normals, depth, cavities) as .npz.

    bash tools/blender/blender.sh tools/ui/render_pictures.py -- --out DIR [--only a,b] [--size 960]
    python3 tools/ui/print_pictures.py DIR

A picture is a list of parts (glb, mesh, offset[, turn in degrees[, size]]);
`view` is the direction the camera looks from (azimuth, elevation), `roll`
turns the picture. `icon_geode` is for build_icon.py, not for the menus.
"""
import argparse
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "blender"))
import common as C  # noqa: E402

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
M = os.path.join(REPO, "assets", "models")
TOOLS = "tools/bench_tools.glb"
FINE = "tools/fine_tools.glb"
DRONE = "drone/drone_parts.glb"
STAND = "drone/drone_stand.glb"
GIFTS = "hangar_props/props_gifts.glb"
BODY = "drone/drone_body.glb"
UP = (0.0, 90.0)
FLAT = {"view": (0.0, 62.0), "roll": 32.0}      # hand tools: seen from above, lying across the picture

PICTURES = {}
PICTURES["min_memory_crystal"] = {"parts": [("minerals/memory_crystal.glb", None, (0, 0, 0))], "view": (28.0, 24.0)}
for m in ("quartz", "amethyst", "citrine", "rose_quartz", "turquoise", "malachite", "lapis", "ruby", "fluorite", "pyrite",
        "selenite", "agate", "opal", "emerald", "tourmaline", "bismuth", "olivine", "crocoite", "diamond", "zuvanite"):
    for twin in (m, m + "_broken"):
        PICTURES["min_" + twin] = {"parts": [("minerals/%s.glb" % m, twin, (0, 0, 0))], "view": (28.0, 24.0)}
for s in ("standart_gri", "kumtasi_kehribar", "arduvaz_mavi", "demir_murdum", "buz_kabuk", "ani_tasi"):
    PICTURES["shell_" + s] = {"parts": [("geodes/%s.glb" % s, None, (0, 0, 0))], "view": (20.0, 28.0)}
PICTURES.update({
    "tool_hammer": {"parts": [("bench/hammer.glb", None, (0, 0, -0.03)), ("bench/chisel.glb", None, (0.02, 0, 0.12))], **FLAT},
    "tool_mallet": {"parts": [(TOOLS, "Mallet", (0, 0, 0))], **FLAT},
    "tool_wedge": {"parts": [(TOOLS, "Wedge", (0, 0, 0))], **FLAT},
    "tool_probe": {"parts": [(TOOLS, "Probe", (0, 0, 0))], **FLAT},
    "tool_brush": {"parts": [(TOOLS, "Brush", (0, 0, 0))], **FLAT},
    "tool_drill": {"parts": [(TOOLS, "Drill", (0, 0, 0)), (TOOLS, "DrillBit", (0, 0, 0))], **FLAT},
    "tool_heat_gun": {"parts": [(TOOLS, "HeatGun", (0, 0, 0))], **FLAT},
    "tool_fork": {"parts": [(TOOLS, "Fork", (0, 0, 0))], **FLAT},
    "tool_scraper": {"parts": [(FINE, "SandBrush", (0, 0, 0)), (FINE, "SandHair", (0, 0, 0))], **FLAT},
    "tool_needle": {"parts": [(FINE, "BroadBrush", (0, 0, 0)), (FINE, "BroadHair", (0, 0, 0))], **FLAT},
    "tool_airpen": {"parts": [(FINE, "AirPen", (0, 0, 0))], **FLAT},
    "tool_tongs": {"parts": [(FINE, "TongsL", (0.0005, 0, 0.0072), (0, 8, 0)), (FINE, "TongsR", (0.0005, 0, -0.0072), (0, -8, 0))], **FLAT},
    "tool_toothbrush": {"parts": [(FINE, "Toothbrush", (0, 0, 0))], "view": (0.0, 28.0), "roll": 32.0},
    "tool_spray": {"parts": [(FINE, "SprayBottle", (0, 0, 0)), (FINE, "SprayTrigger", (0, 0, 0))], "view": (24.0, 12.0)},
    "tool_scale": {"parts": [(TOOLS, "Scale", (0, 0, 0))], "view": (28.0, 28.0)},
    "tool_polisher": {"parts": [(TOOLS, "Polisher", (0, 0, 0)), (TOOLS, "PolishWheel", (0.15, 0.19, 0.0))], "view": (32.0, 20.0)},
    "tool_vacuum": {"parts": [(TOOLS, "Vacuum", (0, 0, 0))], "view": (30.0, 26.0)},
    "gift_lantern": {"parts": [(GIFTS, "Lantern", (0, 0, 0)), (GIFTS, "LanternGlow", (0, 0, 0))], "view": (18.0, 12.0)},
    "gift_scales": {"parts": [(GIFTS, "Scales", (0, 0, 0)), (GIFTS, "ScalesBeam", (0, 0.236, 0.013), (0, 0, 4.3)), (GIFTS, "ScalesPan", (-0.0868, 0.2235, 0.013)), (GIFTS, "ScalesPan", (0.0868, 0.2365, 0.013))], "view": (24.0, 12.0)},
    "gift_quilt": {"parts": [(GIFTS, "Quilt", (0, 0, 0))], "view": (32.0, 24.0)},
    "gift_bird": {"parts": [(GIFTS, "Bird", (0, 0, 0)), (GIFTS, "BirdHead", (0, 0.142, 0.044), (0, 24, 0))], "view": (44.0, 14.0)},
    "gift_bowl": {"parts": [(GIFTS, "Bowl", (0, 0, 0))], "view": (22.0, 32.0)},
    "gift_doorstone": {"parts": [(GIFTS, "Doorstone", (0, 0, 0)), (GIFTS, "DoorstoneLine", (0, 0, 0))], "view": (26.0, 34.0)},
    "gift_chime": {"parts": [(GIFTS, "Chime", (0, 0, 0)), (GIFTS, "ChimeA", (-0.056, 0.194, 0)), (GIFTS, "ChimeB", (0, 0.194, 0)), (GIFTS, "ChimeC", (0.056, 0.194, 0))], "view": (22.0, 12.0)},
    "gift_beads": {"parts": [(GIFTS, "Beads", (0, 0, 0)), (GIFTS, "BeadsString", (0, 0.262, 0))], "view": (14.0, 10.0)},
    "gift_whistle": {"parts": [(GIFTS, "Whistle", (0, 0, 0)), (GIFTS, "WhistlePipes", (0, 0.094, 0.004))], "view": (20.0, 16.0)},
    "drone_wide_eye": {"parts": [(DRONE, "EyeWide", (0, 0, 0))], "view": (208.0, 12.0)},
    "drone_dust_caps": {"parts": [(DRONE, "JetGuard", (0, 0, 0))], "view": (205.0, 34.0)},
    "drone_big_cage": {"parts": [(DRONE, "CageLong", (0, 0, 0))], "view": (150.0, 26.0)},
    "drone_long_cell": {"parts": [(DRONE, "CellBig", (0, 0, 0))], "view": (32.0, 26.0)},
    "drone_pilot": {"parts": [(DRONE, "PilotCard", (0, 0, 0))], "view": (24.0, 40.0)},
    "drone_strong_jets": {"parts": [(DRONE, "JetStrong", (0, 0, 0))], "view": (-38.0, 24.0)},
    "drone_near_eye": {"parts": [(DRONE, "DroneSecondEye", (0, 0, 0))], "view": (205.0, 14.0)},
    "drone_kit": {"parts": [(STAND, "KitCrate", (0, 0, 0)), (DRONE, "DroneJet", (-0.36, 0.31, -0.16), (90, 0, 0)), (DRONE, "DroneJet", (-0.36, 0.31, 0.12), (90, 20, 0)), (DRONE, "DroneJet", (-0.13, 0.31, 0.14), (90, -30, 0)),
        (DRONE, "DroneEye", (-0.08, 0.27, -0.14), (0, 200, 0)), (DRONE, "EyeLens", (-0.08, 0.27, -0.14), (0, 200, 0)), ("drone/drone_body.glb", "DroneCell", (0.24, 0.30, 0.0), (-90, 0, 90))], "view": (28.0, 38.0)},
    # the pages of the drone's hand book: what is wrong, pulled apart (places: DroneModel)
    "fix_jet": {"parts": [(DRONE, "DroneJet", (0, 0, 0)), (DRONE, "JetDust", (0, 0, 0)), (DRONE, "JetGrill", (0, 0, 0.232))], "view": (-36.0, 16.0)},
    "fix_cell": {"parts": [(BODY, "DroneBody", (0, 0, 0)), (BODY, "CellRust", (0, 0, 0.271)), (BODY, "DroneCell", (0, 0.004, 0.468)), (BODY, "DroneLatch", (0, 0.0815, 0.530), (-70, 0, 0))],
        "view": (-52.0, 26.0), "focus": ((0, -0.005, 0.390), 0.50)},
    "fix_cable": {"parts": [(BODY, "DroneBody", (0, 0, 0)), (BODY, "PlugOrange", (0.202, 0.118, 0.040), (-20, 80, 30)), (BODY, "PlugBlue", (0.205, 0.114, 0.0), (-24, 92, 38)), (BODY, "PlugAmber", (0.200, 0.120, -0.044), (-16, 104, 26))],
        "view": (92.0, 46.0), "focus": ((0.200, 0.092, 0.0), 0.215)},
    "fix_claw": {"parts": [(DRONE, "ArmR", (0, 0, 0)), (DRONE, "JawR", (0, 0, -0.150)), (DRONE, "JawPebble", (0.012, 0.020, -0.162))], "view": (128.0, 34.0)},
    "fix_lens": {"parts": [(DRONE, "DroneEye", (0, 0, 0)), (DRONE, "EyeLens", (0, 0.036, -0.060)), (DRONE, "EyeGrime", (0, 0.036, -0.060))], "view": (206.0, 12.0)},
    # the drone pulled apart, for the chart on the drone room's wall (build_rooms.py, parts_chart)
    "drone_chart": {"parts": [(BODY, "DroneBody", (0, 0, 0)), (BODY, "DroneCover", (0.11, 0.27, 0.03)), (DRONE, "DroneAntenna", (-0.120, 0.19, 0.165)),
        (DRONE, "DroneEye", (0, 0.33, -0.135)), (DRONE, "EyeLens", (0, 0.366, -0.285)),
        (DRONE, "DroneJet", (0.58, -0.012, -0.175)), (DRONE, "JetGrill", (0.58, -0.012, 0.035)), (DRONE, "DroneJet", (0.58, -0.012, 0.32)), (DRONE, "JetGrill", (0.58, -0.012, 0.53)),
        (DRONE, "DroneJet", (-0.58, -0.012, -0.175), (0, 0, 180)), (DRONE, "DroneJet", (-0.58, -0.012, 0.32), (0, 0, 180)),
        (DRONE, "ArmL", (-0.10, -0.15, -0.36)), (DRONE, "JawL", (-0.10, -0.15, -0.55)), (DRONE, "ArmR", (0.10, -0.15, -0.36)), (DRONE, "JawR", (0.10, -0.15, -0.55)),
        (DRONE, "DroneCage", (0, -0.40, 0.10)), (BODY, "DroneCell", (0, 0.004, 0.66))], "view": (146.0, 20.0)},
    "dtool_driver": {"parts": [(STAND, "DroneDriver", (0, 0, 0))], "view": (0.0, 0.0), "roll": 38.0},
    "dtool_brush": {"parts": [(STAND, "DroneBrush", (0, 0, 0))], "view": (0.0, 0.0), "roll": 38.0},
    "dtool_oil": {"parts": [(STAND, "DroneOil", (0, 0, 0))], "view": (90.0, 8.0), "roll": 0.0},
    "dtool_cloth": {"parts": [(STAND, "DroneCloth", (0, 0, 0))], "view": (24.0, 40.0)},
    "icon_geode": {"parts": [("geodes/arduvaz_mavi.glb", "LowerHalf", (0, 0, 0)), ("minerals/amethyst.glb", "amethyst", (0.002, -0.036, 0.002), (0, 20, 0), 1.62),
        ("geodes/arduvaz_mavi.glb", "UpperHalf", (0.016, 0.006, -0.062), (-60, 0, -14))], "view": (-10.0, 31.0)},
})


def load_parts(parts):
    objs = []
    for path, mesh, off, *more in parts:
        turn = [math.radians(a) for a in (more[0] if more else (0, 0, 0))]
        size = more[1] if len(more) > 1 else 1.0
        # Godot's axes to Blender's: (x, y, z) -> (x, -z, y)
        spin = Euler((turn[0], -turn[2], turn[1]), "XYZ").to_matrix().to_4x4() @ Matrix.Scale(size, 4)
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(M, path))
        new = [o for o in bpy.data.objects if o not in before]
        for o in new:
            if o.type == "MESH" and (mesh is None or o.name.split(".")[0] == mesh):
                mw = o.matrix_world.copy()
                o.parent = None
                o.matrix_world = Matrix.Translation(Vector((off[0], -off[2], off[1]))) @ spin @ mw
                objs.append(o)
        for o in new:
            if o not in objs:
                bpy.data.objects.remove(o)
    return objs


def shoot(name, spec, out, size):
    C.clear_scene()
    objs = load_parts(spec["parts"])
    sc = bpy.context.scene
    az, el = (math.radians(a) for a in spec["view"])
    d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    z = d.normalized()
    x = Vector((0, 0, 1)).cross(z)
    x = x.normalized() if x.length > 1e-4 else Vector((1, 0, 0))
    y = z.cross(x)
    r = math.radians(spec.get("roll", 0.0))
    x, y = x * math.cos(r) - y * math.sin(r), x * math.sin(r) + y * math.cos(r)
    u = [p.dot(x) for p in pts]
    v = [p.dot(y) for p in pts]
    w = [p.dot(z) for p in pts]
    span = max(max(u) - min(u), max(v) - min(v))
    cu, cv = (max(u) + min(u)) / 2, (max(v) + min(v)) / 2
    if "focus" in spec:                                     # a detail of something large: middle and width of the picture
        (fx, fy, fz), span = spec["focus"]
        mid = Vector((fx, -fz, fy))
        cu, cv, span = mid.dot(x), mid.dot(y), span / 1.12
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    cam.ortho_scale = span * 1.12
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    far = max(w) - min(w) + 1.0
    co.matrix_world = Matrix.Translation(x * cu + y * cv + z * (max(w) + 0.5)) @ Matrix((x, y, z)).transposed().to_4x4()
    sc.camera = co
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 12
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.resolution_percentage = 100
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    sc.world.light_settings.distance = span * 0.18
    vl = sc.view_layers[0]
    vl.use_pass_normal = vl.use_pass_z = vl.use_pass_diffuse_color = vl.use_pass_ambient_occlusion = True
    vl.use_pass_glossy_color = vl.use_pass_emit = True
    sc.use_nodes = True
    nt = sc.node_tree
    nt.nodes.clear()
    rl = nt.nodes.new("CompositorNodeRLayers")
    fo = nt.nodes.new("CompositorNodeOutputFile")
    fo.base_path = os.path.join(out, "_tmp%d" % os.getpid())
    fo.format.file_format = "OPEN_EXR"
    fo.format.color_depth = "16"
    fo.format.color_mode = "RGBA"
    fo.file_slots.clear()
    for s in ("Alpha", "Normal", "Depth", "DiffCol", "AO", "GlossCol", "Emit"):
        fo.file_slots.new(s)
        nt.links.new(rl.outputs[s], fo.inputs[s])
    sc.frame_set(1)
    bpy.ops.render.render(write_still=False)
    data = {}
    for s in ("Alpha", "Normal", "Depth", "DiffCol", "AO", "GlossCol", "Emit"):
        f = os.path.join(out, "_tmp%d" % os.getpid(), s + "0001.exr")
        img = bpy.data.images.load(f)
        a = np.empty(size * size * 4, np.float32)
        img.pixels.foreach_get(a)
        a = a.reshape(size, size, 4)[::-1]
        data[s] = a[..., :3].astype(np.float16) if s in ("Normal", "DiffCol", "GlossCol", "Emit") else a[..., 0].astype(np.float32)
        bpy.data.images.remove(img)
    np.savez(os.path.join(out, name + ".npz"), span=span, axes=np.array([x, y, z]), **data)
    print("PIC", name, "%.3f m" % span, flush=True)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    ap.add_argument("--size", type=int, default=960)
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    os.makedirs(a.out, exist_ok=True)
    want = [n for n in a.only.split(",") if n] or list(PICTURES)
    for n in want:
        shoot(n, PICTURES[n], a.out, a.size)
