"""Step 1 of the visitors' pictures: Ziravi, Ubzum and Zaleya, each in front of
a printed block of colour.

    bash tools/blender/blender.sh tools/ui/portraits.py -- --people <folder with people.blend> --out DIR [--only zib]
    python3 tools/ui/print_memories.py DIR --px 512 --cut --out assets/ui/pics
    python3 tools/ui/print_memories.py DIR --px 512 --cut --shadow --out assets/ui/pics

The player's own pictures come from tools/ui/render_looks.py.
"""
import argparse
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import memory_kit as K  # noqa: E402
from memory_kit import Scene  # noqa: E402

WHO = {"zib": (0.0, 1.655, 0.30, 26, "d8b26a", "c96f40", "3f7a80"), "zub": (0.0, 1.36, 0.36, -24, "9fb39a", "b07a3f", "4f6f5a"), "zab": (0.0, 1.055, 0.27, 22, "e0a987", "3f7a80", "ead9b4")}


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
    ap.add_argument("--people", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    ap.add_argument("--size", type=int, default=1024)
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:])
    K.PEOPLE_BLEND = os.path.join(a.people, "people.blend")
    os.makedirs(a.out, exist_ok=True)
    for n in [x for x in a.only.split(",") if x] or list(WHO):
        s, (x, z, half) = visitor(n)
        s.sun((-0.62, -0.62, 0.62), 3.2)
        s.sun((0.9, -0.25, 0.15), 0.45)
        dist = half / math.tan(math.radians(11.0))
        s.camera((x, -dist, z + half * 0.22), (x, 0.0, z), 22.0)
        s.info["sky"] = {"kind": "block", "ink": "ground", "centre": [0.5, 0.46]}
        s.shoot(a.out, (a.size, a.size), samples=16)
