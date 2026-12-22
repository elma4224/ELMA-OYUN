"""Pictures of the people the player can be, for the page where one is picked
and for the save slots: the game's own models, helmet open, cut out.

    bash tools/blender/blender.sh tools/ui/render_looks.py -- [--only deniz,emre] [--px 512] [--samples 64] [--out assets/ui/pics]

Who there is and the colours of the suits: scripts/game/character_data.gd.
"""
import argparse
import json
import math
import os
import re
import sys

import bpy
import numpy as np
from mathutils import Euler, Vector

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
import common as C  # noqa: E402
import build_player as P  # noqa: E402

PEOPLE = os.path.join(ROOT, "assets", "models", "people")
CENTRE, HALF = Vector((0.0, 0.0, 1.565)), 0.245
TURN = {"deniz": 24, "emre": -22, "asya": 20, "kemal": -24}     # degrees round the person


def data():
    t = open(os.path.join(ROOT, "scripts", "game", "character_data.gd"), encoding="utf-8").read()
    suits = {m[0]: {"Suit": m[1], "Accent": m[2], "Glove": m[3]} for m in re.findall(r'"(\w+)": \{"name".*?"suit": Color\("(\w+)"\), "accent": Color\("(\w+)"\), "glove": Color\("(\w+)"\)', t)}
    plate = re.search(r'PLATE := Color\("(\w+)"\)', t).group(1)
    first = json.loads(re.search(r"const FIRST := (\{.*?\})", t).group(1))
    return {who: {**suits[s], "Plate": plate} for who, s in first.items()}


def tint(colours):
    """The paint is baked grey; the game multiplies it by the chosen colour."""
    for m in bpy.data.materials:
        n = m.name.split(".")[0]
        if n not in colours or not m.use_nodes:
            continue
        nt = m.node_tree
        bsdf = next(q for q in nt.nodes if q.type == "BSDF_PRINCIPLED")
        base = C._socket(bsdf, "Base Color")
        tex = base.links[0].from_socket
        mix = nt.nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        c = np.minimum(1.0, P.srgb(colours[n]) / P.GREY)
        lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
        mix.inputs[2].default_value = (*lin, 1.0)
        nt.links.new(tex, mix.inputs[1])
        nt.links.new(mix.outputs[0], base)


def one(who, colours, a):
    C.clear_scene()
    for f in ("suit", "head_" + who):
        bpy.ops.import_scene.gltf(filepath=os.path.join(PEOPLE, f + ".glb"))
    tint(colours)
    opened = [-166.0, -58.0]
    for o in bpy.data.objects:
        if o.type != "ARMATURE":
            continue
        for b in o.pose.bones:
            b.rotation_mode = "QUATERNION"
            deg = {"glass_a": opened[0], "glass_b": opened[1]}.get(b.name)
            if deg is not None:                                       # about the figure's own x axis
                rest = b.bone.matrix_local.to_3x3()
                b.rotation_quaternion = (rest.inverted() @ Euler((math.radians(deg), 0, 0)).to_matrix() @ rest).to_quaternion()
    scene = P.stage(a.samples, True)
    bpy.data.objects.remove(bpy.data.objects["Stage"], do_unlink=True)
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    cd = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cd)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cd.clip_start, cd.lens = 0.02, 75
    P.aim(scene, cam, CENTRE, HALF, TURN[who], 2.0, a.px, a.px)
    scene.render.filepath = os.path.abspath(os.path.join(a.out, "look_%s.png" % who))
    bpy.ops.render.render(write_still=True)
    print("LOOK", scene.render.filepath, flush=True)


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--px", type=int, default=512)
    ap.add_argument("--samples", type=int, default=64)
    ap.add_argument("--out", default=os.path.join(ROOT, "assets", "ui", "pics"))
    a = ap.parse_args(argv)
    who = data()
    for n in a.only.split(",") if a.only else who:
        one(n, who[n], a)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
