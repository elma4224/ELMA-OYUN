"""Meshes the people of Zuva and stores them for Blender.

    /opt/pyenv/bin/python tools/people/sculpt.py <out folder> [zib zub zab hands]

Needs numpy, scikit-image and pillow (pip install scikit-image pillow).
Writes <out>/<id>.npz (all parts), <out>/<id>.json (joints, order) and the
woven pictures <out>/<art>.png; tools/blender/build_people.py turns them into
.glb files.
"""

import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import people  # noqa: E402
import weave  # noqa: E402


def store(out, pid, data):
    arrays, meta = {}, {"joints": {b: [p, list(map(float, at))] for b, (p, at) in data["joints"].items()}, "height": data["height"], "parts": []}
    for i, p in enumerate(data["parts"]):
        k = "p%02d_" % i
        arrays[k + "v"], arrays[k + "f"] = p["v"].astype(np.float32), p["f"].astype(np.int32)
        for n in ("col", "uv", "low_v", "low_f"):
            if p.get(n) is not None:
                arrays[k + n] = p[n].astype(np.int32 if n == "low_f" else np.float32)
        bones = sorted(p["w"])
        arrays[k + "w"] = np.stack([np.asarray(p["w"][b], np.float32) for b in bones], 1)
        meta["parts"].append({"name": p["name"], "kind": p["kind"], "rough": p["rough"], "low": p["low"], "art": p["art"], "bones": bones, "rings": p.get("rings", [])})
        if p["art"]:
            fp = os.path.join(out, p["art"] + ".png")
            if not os.path.exists(fp):
                weave.picture(p["art"]).save(fp)
    np.savez(os.path.join(out, pid + ".npz"), **arrays)
    with open(os.path.join(out, pid + ".json"), "w") as f:
        json.dump(meta, f)


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for pid in sys.argv[2:] or list(people.PEOPLE):
        store(out, pid, people.PEOPLE[pid]())
        print("SCULPT", pid)


if __name__ == "__main__":
    main()
