"""Pictures of Ziravi, Ubzum and Zaleya for the slip under what they say, the
orders and the notebook: the game's own models on a printed block of colour,
and the same shape in plain ink for somebody not met yet (who_*_shadow).

    bash tools/blender/blender.sh tools/ui/render_visitors.py -- [--only zib,zub] [--px 512] [--samples 128] [--out assets/ui/pics]
"""
import argparse
import math
import os
import re
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
import common as C  # noqa: E402
import build_player as P  # noqa: E402

PEOPLE = os.path.join(ROOT, "assets", "models", "people")
INK, PAPER = "22304f", "f0e7d4"
# height of the middle of the picture, half its height, degrees round the person,
# how the neck and the head are held (degrees about the figure's own axes), and
# the colour behind
WHO = {
    "zib": (1.665, 0.30, 26, {"neck": (0, -5, 0), "head": (3, -7, -4)}, "d8b26a"),
    "zub": (1.375, 0.35, -24, {"neck": (0, 5, 0), "head": (0, 7, 4)}, "9fb39a"),
    "zab": (1.065, 0.27, 22, {"neck": (0, -5, 0), "head": (-3, -6, 6)}, "e0a987"),
}


def eyes():
    """How far the lids are turned back while the eye is open: as the game does it."""
    t = open(os.path.join(ROOT, "scripts", "station", "visitor.gd"), encoding="utf-8").read()
    cap = float(re.search(r"LID_CAP := ([\d.]+)", t).group(1))
    out = {}
    for who, lid, yaw, roll, wide in re.findall(r'"(\w+)": \{"speed".*?"lid": ([\d.]+), "eye": Vector2\((-?\d+), (-?\d+)\), "open": ([\d.]+)', t):
        out[who] = (cap + float(wide) * (1.0 - 2.0 * float(lid)), float(yaw), float(roll))
    return out


def turn_bone(b, turned):
    """turned: in the figure's own space, whichever way the bone lies."""
    rest = b.bone.matrix_local.to_3x3()
    b.rotation_mode = "QUATERNION"
    b.rotation_quaternion = (rest.inverted() @ turned @ rest).to_quaternion()


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


def block(px, colour, seed):
    """A printed block of colour: its ink a little uneven, its edges worn. (h, w, 4)"""
    rng = np.random.default_rng(seed)
    at = (np.arange(px) + 0.5) / px
    coarse, fine = np.linspace(0, 1, 9), rng.normal(0, 1, (px, px))
    blot = np.stack([np.interp(at, coarse, r) for r in rng.normal(0, 1, (9, 9))])
    blot = np.stack([np.interp(at, coarse, blot[:, i]) for i in range(px)], 1)
    out = np.ones((px, px, 4), np.float32)
    out[..., :3] = rgb(colour) * (1.0 + 0.012 * blot + 0.010 * fine)[..., None]
    far = np.full((px, px), 1.0)
    x, y = np.meshgrid(at, at)
    for side, along in ((x, y), (1 - x, y), (y, x), (1 - y, x)):
        worn = sum(rng.normal(0, 1) / math.sqrt(f) * np.sin(math.tau * (f * at + rng.random())) for f in range(3, 40))
        far = np.minimum(far, side - np.interp(along, at, 0.011 + 0.0019 * worn))
    out[..., 3] = np.clip(far * px + 0.5, 0, 1)
    return out


def over(ground, colour, alpha):
    """colour laid over the block, inside its edges."""
    out = ground.copy()
    out[..., :3] = np.clip(ground[..., :3] * (1 - alpha[..., None]) + colour * alpha[..., None], 0, 1)
    return out


def save(px, path):
    img = bpy.data.images.new(os.path.basename(path), px.shape[1], px.shape[0], alpha=True)
    img.alpha_mode = "STRAIGHT"
    img.pixels.foreach_set(px.astype(np.float32).ravel())
    img.filepath_raw, img.file_format = path, "PNG"
    img.save()
    print("WHO", path, flush=True)


def one(who, a):
    z, half, turn, pose, ground = WHO[who]
    lids, yaw, roll = eyes()[who]
    C.clear_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(PEOPLE, who + ".glb"))
    for o in bpy.data.objects:
        if o.type != "ARMATURE":
            continue
        for n, (x, y, r) in pose.items():
            turn_bone(o.pose.bones[n], Euler([math.radians(v) for v in (x, r, y)]).to_matrix())
        for side, n in ((-1.0, "lid_l"), (1.0, "lid_r")):            # Godot's y is up, Blender's z
            h = Matrix.Rotation(math.radians(yaw * side), 3, "Y") @ Matrix.Rotation(math.radians(roll * side), 3, "Z") @ Vector((1, 0, 0))
            turn_bone(o.pose.bones[n], Matrix.Rotation(-math.radians(lids), 3, Vector((h.x, -h.z, h.y))))
    scene = P.stage(a.samples, True)
    bpy.data.objects.remove(bpy.data.objects["Stage"], do_unlink=True)
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    cd = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cd)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cd.clip_start, cd.lens = 0.02, 75
    P.aim(scene, cam, Vector((0.0, 0.0, z)), half, turn, 2.0, a.px, a.px)
    out = os.path.abspath(os.path.join(a.out, "who_%s.png" % who))
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(out)
    px = np.empty(len(img.pixels), np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(a.px, a.px, 4)
    seed = sorted(WHO).index(who) + 5
    save(over(block(a.px, ground, seed), px[..., :3], px[..., 3]), out)
    pale = "".join("%02x" % round(255 * v) for v in 0.5 * rgb(ground) + 0.5 * rgb(PAPER))
    save(over(block(a.px, pale, seed), rgb(INK), px[..., 3]), out.replace(".png", "_shadow.png"))


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--px", type=int, default=512)
    ap.add_argument("--samples", type=int, default=128)
    ap.add_argument("--out", default=os.path.join(ROOT, "assets", "ui", "pics"))
    a = ap.parse_args(argv)
    for n in a.only.split(",") if a.only else WHO:
        one(n, a)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
