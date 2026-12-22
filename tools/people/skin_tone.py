"""Sets the skin tone of the baked people of Zuva without baking them again.

    /opt/pyenv/bin/python tools/people/skin_tone.py --src <folder of sculpt.py> [--only zib,zub,zab] [--sheet out.png]

Finds the skin's part of the texture through the sculpt (which triangle belongs
to which part) and moves its brightness so that the face's middle tone meets
TONE; clothes and eyes stay as they are. Safe to run again: it works towards a
fixed tone. The picture inside assets/models/people/<id>.glb is replaced; run
the import afterwards.
"""

import argparse
import io
import json
import os
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.spatial import cKDTree

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PEOPLE = os.path.join(REPO, "assets", "models", "people")
# the middle tone of the face, and how far its colour may lean towards it
TONE = {"zib": ("a27fd8", 0.45), "zub": ("8f6cc6", 0.45), "zab": ("b797e2", 0.35)}
KNEE, TOP = 0.52, 0.90
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)


def hexc(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float64)


def read(path):
    raw = open(path, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    j = json.loads(raw[20:20 + n])
    at = 20 + n
    m = struct.unpack("<I", raw[at:at + 4])[0]
    return j, raw[at + 8:at + 8 + m]


def write(path, j, views):
    out, at = [], 0
    for v, b in zip(j["bufferViews"], views):
        pad = (-at) % 4
        out.append(b"\0" * pad)
        at += pad
        v["byteOffset"], v["byteLength"] = at, len(b)
        out.append(b)
        at += len(b)
    out.append(b"\0" * ((-at) % 4))
    body = b"".join(out)
    j["buffers"][0]["byteLength"] = len(body)
    head = json.dumps(j, separators=(",", ":")).encode()
    head += b" " * ((-len(head)) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(head) + 8 + len(body)))
        f.write(struct.pack("<I4s", len(head), b"JSON") + head)
        f.write(struct.pack("<I4s", len(body), b"BIN\0") + body)


def accessor(j, body, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    t, w = TYPES[a["componentType"]], WIDTH[a["type"]]
    at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    step = v.get("byteStride", 0)
    size = np.dtype(t).itemsize * w
    if step and step != size:
        rows = np.frombuffer(body, np.uint8, count=step * (a["count"] - 1) + size, offset=at)
        rows = np.lib.stride_tricks.as_strided(rows, (a["count"], size), (step, 1))
        return np.frombuffer(rows.copy().tobytes(), t).reshape(-1, w)
    return np.frombuffer(body, t, count=a["count"] * w, offset=at).reshape(-1, w)


def masks(j, body, src, pid, size):
    """Pictures of where the skin lies in the texture, and of where the face does."""
    z = np.load(os.path.join(src, pid + ".npz"))
    meta = json.load(open(os.path.join(src, pid + ".json")))
    pts, own = [], []
    for i, p in enumerate(meta["parts"]):
        v = z["p%02d_v" % i]
        pts.append(v)
        own.append(np.full(len(v), i))
    tree, own = cKDTree(np.vstack(pts)), np.concatenate(own)
    skin = np.array([p["kind"] == "skin" for p in meta["parts"]])
    head = np.array([p["name"] == "Head" for p in meta["parts"]])
    m, f = Image.new("L", (size, size)), Image.new("L", (size, size))
    dm, df = ImageDraw.Draw(m), ImageDraw.Draw(f)
    for prim in (q for me in j["meshes"] for q in me["primitives"]):
        pos = accessor(j, body, prim["attributes"]["POSITION"])
        uv = accessor(j, body, prim["attributes"]["TEXCOORD_0"]) * size
        nor = accessor(j, body, prim["attributes"]["NORMAL"])
        tri = accessor(j, body, prim["indices"]).reshape(-1, 3).astype(np.int64)
        mid = pos[tri].mean(1)
        part = own[tree.query(mid)[1]]
        front = nor[tri].mean(1)[:, 2] > 0.35
        for t in np.nonzero(skin[part])[0]:
            q = [tuple(uv[k]) for k in tri[t]]
            dm.polygon(q, fill=255, outline=255)
            if head[part[t]] and front[t]:
                df.polygon(q, fill=255)
    return m.filter(ImageFilter.MaxFilter(9)), f


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--only", default="zib,zub,zab")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    shown = []
    for pid in a.only.split(","):
        path = os.path.join(PEOPLE, pid + ".glb")
        j, body = read(path)
        views = [body[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in j["bufferViews"]]
        which = next(i for i, im in enumerate(j["images"]) if im.get("name", "").endswith("albedo"))
        at = j["images"][which]["bufferView"]
        im = Image.open(io.BytesIO(views[at])).convert("RGB")
        skin, face = masks(j, body, a.src, pid, im.width)
        px = np.asarray(im, np.float64) / 255
        c = lin(px)
        on = np.asarray(skin) > 127
        f = np.asarray(face) > 127
        mid = np.median(c[f], 0)
        want, lean = lin(hexc(TONE[pid][0])), TONE[pid][1]
        gain = want / mid
        flat = float((want @ [0.2126, 0.7152, 0.0722]) / (mid @ [0.2126, 0.7152, 0.0722]))
        g = flat + (gain - flat) * lean
        d = c * g
        top = d.max(-1, keepdims=True)
        soft = np.where(top > KNEE, KNEE + (TOP - KNEE) * (1 - np.exp(-(top - KNEE) / (TOP - KNEE))), top)
        d = srgb(np.clip(d * soft / np.maximum(top, 1e-6), 0, 1))
        k = np.asarray(skin.filter(ImageFilter.GaussianBlur(1.2)), np.float64)[..., None] / 255
        new = Image.fromarray(np.uint8(np.clip(px * (1 - k) + d * k, 0, 1) * 255 + 0.5))
        after = np.median(np.asarray(new)[f], 0)
        print(pid, "skin %.0f%% of the picture, face %s -> %s" % (on.mean() * 100, (srgb(mid) * 255).round(), after))
        b = io.BytesIO()
        new.save(b, "PNG", compress_level=7)
        views[at] = b.getvalue()
        write(path, j, views)
        shown.append(new.resize((700, 700)))
    if a.sheet:
        s = Image.new("RGB", (700 * len(shown), 700))
        for i, q in enumerate(shown):
            s.paste(q, (700 * i, 0))
        s.save(a.sheet)


if __name__ == "__main__":
    main()
