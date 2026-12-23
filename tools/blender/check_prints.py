#!/usr/bin/env python3
"""Looks for printed patches (labels, notes, screens) that cannot be read.

    bash tools/blender/blender.sh tools/blender/check_prints.py -- [--only props_left,props_living]

Every kit is built without baking (about ten seconds for all of them). From
random points of every patch a ray goes out and one goes in:
  COVERED  something lies in front of the print closer than NEAR, or the print
           is inside something: a label under a blank card, a badge in the shell
  FLOATS   a part of the patch has nothing under it: it runs past the edge of
           its panel, or stands off a surface that slopes away
  SHOWS    letters painted straight onto a surface have a ground of another
           colour than that surface: a box shows round them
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
COVER, FLOAT, SHOW = 0.10, 0.12, 0.10
TONE = 0.008            # how far two paints may differ (0 to 1, as seen)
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
    """Random points of a patch, spread by area: place, normal, place on the sheet."""
    verts, tris, uvs = part.data.vertices, part.data.loop_triangles, part.data.uv_layers["PrintUV"].data
    rnd = random.Random(1)
    for t in rnd.choices(tris, [t.area for t in tris], k=count):
        r1, r2 = rnd.random() ** 0.5, rnd.random()
        w = (1 - r1, r1 * (1 - r2), r1 * r2)
        yield (sum((verts[i].co * k for i, k in zip(t.vertices, w)), Vector()), t.normal,
               sum((uvs[i].uv * k for i, k in zip(t.loops, w)), Vector((0.0, 0.0))))


def paint_of(part):
    """The colour a part is painted with, as seen (sRGB)."""
    return tuple(c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055 for c in part.data.color_attributes["jk_base"].data[0].color[:3])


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
            loose = shows = clear = 0
            other_paint = None
            ground = paint_of(p) if K._sheer(p, sheet) else None
            for q, n, uv in points_on(p, RAYS):
                under, on = 1.0, None
                for other, tree, solid in trees:
                    if other is p:
                        continue
                    _, out, _, far = tree.ray_cast(q + n * 0.00005, n, 0.5)
                    if out is not None and (far < NEAR or (solid and out.dot(n) > 0.0)):
                        over[other.name] = over.get(other.name, 0) + 1
                    down = tree.ray_cast(q + n * 0.0002, -n, 0.05)
                    if down[0] is not None and down[3] < under:
                        under, on = down[3], other
                loose += under > GAP
                if ground is not None and under <= GAP and sheet.img.getpixel((min(sheet.size - 1, int(uv.x * sheet.size)), min(sheet.size - 1, int((1 - uv.y) * sheet.size))))[3] < 64:
                    clear += 1
                    if max(abs(a - b) for a, b in zip(ground, paint_of(on))) > TONE:
                        shows, other_paint = shows + 1, paint_of(on)
            said = [("COVERED", c / RAYS, "by " + name) for name, c in over.items() if c / RAYS > COVER]
            if loose / RAYS > FLOAT and not p.name.startswith("Painted"):
                said.append(("FLOATS", loose / RAYS, "more than %d mm off its surface" % round(GAP * 1000)))
            if shows / RAYS > SHOW and shows > clear / 2:
                said.append(("SHOWS", shows / RAYS, "its ground %s on %s" % tuple("".join("%02x" % round(v * 255) for v in c) for c in (ground, other_paint))))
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
