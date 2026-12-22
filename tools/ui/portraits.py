"""Step 1 of the portraits: the eight people of the crew list (sculpted by
tools/people/crew.py) and the three visitors, each in front of a printed block
of colour.

    /opt/pyenv/bin/python tools/people/crew.py <crew folder>
    bash tools/blender/blender.sh tools/ui/portraits.py -- --crew <crew folder> --people <folder with people.blend> --out DIR [--only defne,zib]
    python3 tools/ui/print_memories.py DIR --px 512 --cut --out assets/ui/pics
    python3 tools/ui/print_memories.py DIR --px 512 --cut --shadow --only who_zib,who_zub,who_zab --out assets/ui/pics

The colours of skin and suit are read from scripts/game/character_data.gd.
"""
import argparse
import json
import math
import os
import re
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import memory_kit as K  # noqa: E402
from memory_kit import Scene  # noqa: E402

DATA = os.path.join(K.REPO, "scripts", "game", "character_data.gd")
## hair, second colour of the suit, accent, ground, turn of the body, tilt of the head
LOOK = {
    "defne": ("6b3f2b", "ead9b4", "3f7a80", "e6c98f", 24, 3),
    "kaan": ("33282b", "8c93a0", "a8452c", "a9bcb4", -26, -2),
    "mira": ("2c2430", "d9a441", "c9551f", "e2a56b", 22, 4),
    "teo": ("b0562c", "c9551f", "d9a441", "9fb7bd", 26, -4),
    "asya": ("27232f", "ead9b4", "c4633b", "d9c08a", -24, -3),
    "emir": ("2a2226", "3f5573", "c9551f", "8fb0a8", -22, 3),
    "leyla": ("4a2d2a", "ead9b4", "d9a441", "d7a98c", 24, -3),
    "baran": ("77706c", "3f5573", "2f4a6d", "c7b78e", 20, 2),
}
WHO = {"zib": (0.0, 1.655, 0.30, 26, "d8b26a", "c96f40", "3f7a80"), "zub": (0.0, 1.36, 0.36, -24, "9fb39a", "b07a3f", "4f6f5a"), "zab": (0.0, 1.055, 0.27, 22, "e0a987", "3f7a80", "ead9b4")}


def colours():
    t = open(DATA, encoding="utf-8").read()
    return {m[0]: (m[1], m[2]) for m in re.findall(r'"(\w+)": \{"name".*?"skin": Color\("(\w+)"\), "sleeve": Color\("(\w+)"\)', t)}


def blend(a, b, t):
    p, q = [[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in (a, b)]
    return "".join("%02x" % round(x * (1 - t) + y * t) for x, y in zip(p, q))


def crew(n, folder):
    s = Scene("face_" + n)
    skin, suit = colours()[n]
    hair, second, accent, ground, turn, tilt = LOOK[n]
    s.info["inks"] = {"skin": skin, "deep": blend(skin, "3a2430", 0.42), "hair": hair, "suit": suit, "second": second, "accent": accent, "ground": ground, "glass": "a7c9cc", "paper": "f1e9da", "leaf": "6d8a5a", "iris": "3a2a26"}
    z = np.load(os.path.join(folder, "crew_%s.npz" % n))
    meta = json.load(open(os.path.join(folder, "crew_%s.json" % n)))
    a, b = math.radians(turn), math.radians(tilt)
    ry = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    rz = np.array([[math.cos(b), -math.sin(b), 0], [math.sin(b), math.cos(b), 0], [0, 0, 1]])
    piv = np.array([0, 1.52, -0.02])
    gaze = None
    for i, p in enumerate(meta["parts"]):
        v = z["v%03d" % i].astype(float)
        up = np.clip((v[:, 1:2] - 1.44) / 0.09, 0, 1)                    # the neck carries the tilt
        q = ((v - piv) @ rz.T + piv) * up + v * (1 - up)
        q = q @ ry.T
        w = np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1)
        if p["ink"] == "eye":
            g = np.array(meta["gaze"]) @ rz.T @ ry.T
            # they look past us, not at the turn of the head
            g = g * 0.5 + np.array([0.0, 0.0, 1.0]) * 0.5
            g /= np.linalg.norm(g)
            m = s.ink("iris", "look", centre=(g[0], -g[2], g[1]))
        elif p["ink"] in ("key", "deep"):
            m = s.ink(p["ink"], "flat", edge=p["ink"] == "key")
        elif p["ink"] == "skin":
            m = s.ink("skin", axis=axis(p["axis"], ry), line=0.75, lift=0.04)
        else:
            m = s.ink(p["ink"], axis=axis(p["axis"], ry), line=0.85)
        s.add(s.mesh_np(w, z["f%03d" % i]), m)
    return s


def axis(a, ry):
    q = np.array(a) @ ry.T
    return (round(q[0], 4), round(-q[2], 4), round(q[1], 4))


def visitor(n):
    s = Scene("who_" + n)
    x, z, half, turn, ground, cloth, second = WHO[n]
    s.info["inks"] = {"skin": "8d6fb8", "lid": "6e5a93", "cloth": cloth, "second": second, "lamp": "f0cf73", "ground": ground}
    c = s.ink("cloth", axis=(0.2, 0.1, 1.0), line=0.85)
    d = s.ink("second", axis=(0.5, 0.0, 1.0), line=0.85)
    k = s.ink("skin", axis=(0.15, 0.3, 1.0), line=0.75, lift=0.04)
    eye, dark, gold = s.ink("key", "eye"), s.ink("key", "flat"), s.ink("lamp", "flat")
    inks = {"": c, "Head": k, "Arm": k, "Lid": s.ink("lid", axis=(0.15, 0.3, 1.0), line=0.0), "Eye": eye, "Small": eye, "Cape": d, "Collar": d, "Apron": d, "Yoke": d, "Shawl": d, "Scarf": d, "Belt": d, "Wrap": d,
            "Cord": dark, "String": dark, "Stone": gold, "Word": gold, "Pin": gold, "Buckle": gold, "Tool": dark}
    pose = {"zib": {"neck": (0, -6, 0), "head": (2, -8, -4)}, "zub": {"neck": (0, 6, 0), "head": (0, 8, 4)}, "zab": {"neck": (0, -5, 0), "head": (-3, -7, 7)}}[n]
    s.person(n, (0, 0, 0), turn, 1.0, pose, inks)
    return s, (x, z, half)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--crew", required=True)
    ap.add_argument("--people", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    ap.add_argument("--size", type=int, default=1024)
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:])
    K.PEOPLE_BLEND = os.path.join(a.people, "people.blend")
    os.makedirs(a.out, exist_ok=True)
    for n in [x for x in a.only.split(",") if x] or list(LOOK) + list(WHO):
        if n in WHO:
            s, (x, z, half) = visitor(n)
        else:
            s, (x, z, half) = crew(n, a.crew), (0.0, 1.604, 0.212)
        s.sun((-0.62, -0.62, 0.62), 3.2)
        s.sun((0.9, -0.25, 0.15), 0.45)
        dist = half / math.tan(math.radians(11.0))
        s.camera((x, -dist, z + half * 0.22), (x, 0.0, z), 22.0)
        s.info["sky"] = {"kind": "block", "ink": "ground", "centre": [0.5, 0.46]}
        s.shoot(a.out, (a.size, a.size), samples=16)
