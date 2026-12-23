#!/usr/bin/env python3
"""Do two surfaces of a baked model share texels of its atlas? Then one shows the
other's paint (a stain on a letter, a hole in a lamp). Run it after every bake:

    /opt/pyenv/bin/python -I tools/blender/check_uv.py [model.glb ...]      (default: every baked model)

Needs numpy only; the whole set takes about 30 seconds. Exit code 1 when a model
has more shared texels than it may.
"""
import glob
import json
import os
import struct
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

GRID = 1024                 # texels per side of the test raster
ALLOWED = 300               # crumbs of thin coils, nobody can see them
KNOWN = {"zub.glb": 7500, "zib.glb": 900,      # skin under the collar, the hollow of the arm: covered by cloth
         "props_left.glb": 700,                # the hose on its reel: where one turn is pressed into the next
         "head_asya.glb": 700, "head_deniz.glb": 1600,      # folds of hair, the inside of the lips: the same colour on both
         "hull_rooms.glb": 400,
         "bismuth.glb": 500}                   # the thin edges of its steps: the same colours on both
TWINS = ("suit.glb",)       # the left arm and leg wear the paint of the right ones on purpose
TYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read(path):
    """[(material, mesh name, triangles as uv[n, 3, 2])]"""
    with open(path, "rb") as f:
        b = f.read()
    n = struct.unpack("<I", b[12:16])[0]
    doc, base = json.loads(b[20:20 + n]), 20 + n + 8

    def values(i):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        t, w = np.dtype(TYPES[a["componentType"]]), WIDTH[a["type"]]
        at, step = base + v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", 0)
        if step and step != t.itemsize * w:
            raw = np.frombuffer(b, np.uint8, step * a["count"], at).reshape(a["count"], step)[:, :t.itemsize * w]
            return np.frombuffer(raw.tobytes(), t).reshape(a["count"], w)
        return np.frombuffer(b, t, a["count"] * w, at).reshape(a["count"], w)

    baked = [i for i, m in enumerate(doc.get("materials", [])) if "baseColorTexture" in m.get("pbrMetallicRoughness", {})]
    out = []
    for m in doc.get("meshes", []):
        for p in m["primitives"]:
            if "TEXCOORD_0" in p["attributes"] and "indices" in p and p.get("material", -1) in baked:      # glass and live screens carry no paint
                uv = values(p["attributes"]["TEXCOORD_0"]).astype(float)
                out.append((p.get("material", -1), m["name"], uv[values(p["indices"]).ravel().astype(int)].reshape(-1, 3, 2)))
    return out


def shared(path):
    """(path, shared texels, the worst pairs of meshes)"""
    parts, total, pairs = read(path), 0, {}
    names = {p[1] for p in parts}
    parts = [p for p in parts if not (p[1].endswith("_broken") and p[1][:-7] in names)]      # a cracked crystal wears the paint of the whole one on purpose
    if os.path.basename(path) in TWINS:                        # one of two faces with the very same place
        for i, (m, name, tris) in enumerate(parts):
            key = np.round(tris * 65536).astype(np.int64)
            key = np.take_along_axis(key, np.lexsort((key[:, :, 1], key[:, :, 0]), axis=1)[:, :, None], 1).reshape(-1, 6)
            parts[i] = (m, name, tris[np.sort(np.unique(key, axis=0, return_index=True)[1])])
    for mat in sorted({p[0] for p in parts}):
        count = np.zeros((GRID, GRID), np.uint8)
        owner = np.full((GRID, GRID), -1, np.int32)
        for i, (m, name, tris) in enumerate(parts):
            if m != mat:
                continue
            for a, b, c in tris * GRID:
                area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
                if abs(area) < 1e-6:
                    continue
                if area < 0:
                    b, c = c, b
                lo = np.maximum(0, np.floor(np.minimum(np.minimum(a, b), c))).astype(int)
                hi = np.minimum(GRID - 1, np.ceil(np.maximum(np.maximum(a, b), c))).astype(int)
                if (hi < lo).any():
                    continue
                x, y = np.meshgrid(np.arange(lo[0], hi[0] + 1) + 0.5, np.arange(lo[1], hi[1] + 1) + 0.5)
                inside = np.ones(x.shape, bool)
                for p, q in ((a, b), (b, c), (c, a)):          # well inside: neighbours share their edge
                    inside &= ((q[0] - p[0]) * (y - p[1]) - (q[1] - p[1]) * (x - p[0])) / (np.hypot(*(q - p)) + 1e-9) > 0.05
                if not inside.any():
                    continue
                box = np.s_[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1]
                hit = inside & (count[box] > 0)
                for o in np.unique(owner[box][hit]):
                    k = tuple(sorted((parts[o][1], name)))
                    pairs[k] = pairs.get(k, 0) + int((owner[box][hit] == o).sum())
                count[box][inside] += 1
                owner[box][inside] = i
        total += int((count > 1).sum())
    return path, total, sorted(pairs.items(), key=lambda x: -x[1])[:4]


def main(paths):
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models")
    paths = paths or sorted(glob.glob(os.path.join(here, "**", "*.glb"), recursive=True))
    bad = 0
    with ProcessPoolExecutor() as pool:
        for path, n, pairs in pool.map(shared, paths):
            if n > KNOWN.get(os.path.basename(path), ALLOWED):
                bad += 1
                print("SHARED %6d  %s  %s" % (n, os.path.relpath(path), ", ".join("%s + %s" % k for k, _ in pairs)))
    print("%d models looked at, %d with shared texels" % (len(paths), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
