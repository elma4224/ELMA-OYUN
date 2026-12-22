#!/usr/bin/env python3
"""Looks for printed patches (labels, notes, screens) that cannot be read.

    bash tools/blender/blender.sh tools/blender/check_prints.py -- [--only props_left,props_living]

Every kit is built without baking (about ten seconds for all of them). From
random points of every patch a ray goes out and one goes in:
  COVERED  something lies in front of the print closer than NEAR, or the print
           is inside something: a label under a blank card, a badge in the shell
  FLOATS   a part of the patch has nothing under it: it runs past the edge of
           its panel, or stands off a surface that slopes away
Parts called "Painted" are bodies with a picture for a skin (a globe, a jug):
nothing lies under those. Things meant to be so are in KNOWN, with the reason. Exit code 1 on trouble.
"""
from __future__ import annotations

import argparse
import importlib
import os
import random
import sys

from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit as K  # noqa: E402

SCRIPTS = ("build_hangar_props", "build_rooms", "build_machines", "build_tools", "build_drone", "build_stand", "build_hull")
NEAR = 0.012            # m: things farther in front are seen past (a shelf's rail, a hanging coil)
GAP = 0.004             # m: a print this far off its surface shows a shadow line
COVER, FLOAT = 0.10, 0.12
RAYS = 220
KNOWN = {
    ("COVERED", "TradeKiosk"): "the scale runs round the big dial",
    ("FLOATS", "PosterStones"): "tape from the poster to the wall",
    ("FLOATS", "PosterShip"): "tape from the poster to the wall",
    ("FLOATS", "PosterRules"): "tape from the poster to the wall",
    ("FLOATS", "StarChart"): "the note hangs over the edge of the glass",
}


def kits_of(module) -> dict:
    if hasattr(module, "KITS"):
        return {name: (mods, opts.get("sheet_size", 2048)) for name, (mods, _, opts) in module.KITS.items()}
    return {"bench_tools": (module.TOOLS, 2048)}


def points_on(part, count: int):
    """Random points of a patch, spread by area, with the face normal."""
    verts, tris = part.data.vertices, part.data.loop_triangles
    rnd = random.Random(1)
    for t in rnd.choices(tris, [t.area for t in tris], k=count):
        r1, r2 = rnd.random() ** 0.5, rnd.random()
        a, b, c = (verts[i].co for i in t.vertices)
        yield a * (1 - r1) + b * (r1 * (1 - r2)) + c * (r1 * r2), t.normal


def check(kit_name: str, mods: dict, sheet_size: int) -> int:
    K.C.clear_scene()
    sheet, groups, offsets = K.build(mods, sheet_size)
    bad = 0
    for module, parts in groups.items():
        trees = []
        for p in parts:
            p.data.calc_loop_triangles()
            tree = BVHTree.FromPolygons([v.co.copy() for v in p.data.vertices], [tuple(t.vertices) for t in p.data.loop_triangles])
            trees.append((p, tree, K._artwork(p, sheet) <= 0.0))
        for p in (part for part, _, solid in trees if not solid):
            over: dict[str, int] = {}
            loose = 0
            for q, n in points_on(p, RAYS):
                under = 1.0
                for other, tree, solid in trees:
                    if other is p:
                        continue
                    _, out, _, far = tree.ray_cast(q + n * 0.00005, n, 0.5)
                    if out is not None and (far < NEAR or (solid and out.dot(n) > 0.0)):
                        over[other.name] = over.get(other.name, 0) + 1
                    down = tree.ray_cast(q + n * 0.0002, -n, 0.05)
                    if down[0] is not None:
                        under = min(under, down[3])
                loose += under > GAP
            said = [("COVERED", c / RAYS, "by " + name) for name, c in over.items() if c / RAYS > COVER]
            if loose / RAYS > FLOAT and not p.name.startswith("Painted"):
                said.append(("FLOATS", loose / RAYS, "more than %d mm off its surface" % round(GAP * 1000)))
            if not said:
                continue
            c = sum((v.co for v in p.data.vertices), Vector()) / len(p.data.vertices) - offsets[module]
            for what, share, how in said:
                reason = KNOWN.get((what, module))
                bad += reason is None
                print("%-8s %-14s %-15s %3.0f %% of a patch of %.0f cm2 at x %.2f, height %.2f, depth %.2f, %s%s"
                      % (what, kit_name, module, share * 100, sum(t.area for t in p.data.loop_triangles) * 1e4, c.x, c.z, -c.y, how,
                         "" if reason is None else "  (known: %s)" % reason), flush=True)
    return bad


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    bad = seen = 0
    for script in SCRIPTS:
        for name, (mods, sheet_size) in kits_of(importlib.import_module(script)).items():
            if not a.only or name in a.only.split(","):
                bad += check(name, mods, sheet_size)
                seen += 1
    print("%d kits, %d prints to mend" % (seen, bad), flush=True)
    if bad or not seen:
        sys.exit(1)


main()
