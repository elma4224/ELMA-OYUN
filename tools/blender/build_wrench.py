"""The wrench the player tightens the ship's leg with, and the bolt it turns
(the first film outside, scripts/station/guest_film.gd).

    bash tools/blender/blender.sh tools/blender/build_wrench.py -- [--draft folder]
        [--views "0,0;30,24"] [--out assets/models/tools]

Origin of both: the middle of the bolt's head. The bolt's axis is z, its head
looks to +z. The wrench's shaft goes along +y, GRIP metres up lies the hand.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_hangar_props as P  # noqa: E402
import kit as K  # noqa: E402
from build_hangar_props import Z  # noqa: E402

GRIP = 0.205                                     # the middle of the handle (GuestFilm.GRIP)
END = 0.300                                      # the middle of the open jaw

K.W.KINDS.update({
    "forged": {"c": "87919b", "r": 0.56, "m": 0.55},
    "forged_in": {"c": "56606b", "r": 0.66, "m": 0.45},
    "zinc": {"c": "a7a697", "r": 0.50, "m": 0.55},
})


def wrench(k):
    # the closed end, round the bolt
    k.torus("forged", 0.0245, 0.0082, (0, 0, 0), Z, 40, 12, name="Ring")
    # the shaft: a neck at the ring, wider under the hand, and the open jaw
    k.prism("forged", [(-0.0105, 0.024), (0.0105, 0.024), (0.0088, 0.055), (0.0100, 0.140), (0.0100, 0.262), (0.0125, 0.284), (-0.0125, 0.284), (-0.0100, 0.262), (-0.0100, 0.140), (-0.0088, 0.055)],
            -0.0050, 0.0050, "z", bevel=0.0022, segs=3, name="Shaft")
    for s in (-1, 1):                            # the hollow along both faces
        k.rbox("forged_in", (0.0088, 0.070, 0.0010), (0, 0.092, s * 0.0049), r=0.0042, axis="z", bevel=0.0003, segs=1, k=6, name="Hollow")
    r, w = 0.0285, 0.0128
    a0 = math.asin(w / r)                        # here the jaw opens
    rim = [(r * math.sin(a), END + r * math.cos(a)) for a in (a0 + (2 * math.pi - 2 * a0) * i / 34 for i in range(35))]
    jaw = rim[::-1] + [(w, END - 0.004), (w * 0.55, END - 0.0125), (-w * 0.55, END - 0.0125), (-w, END - 0.004)]
    k.prism("forged", jaw, -0.0064, 0.0064, "z", bevel=0.0018, segs=2, name="Jaw")
    # rubber where the glove holds it, between two orange bands
    k.rbox("rubber", (0.0290, 0.104, 0.0205), (0, GRIP, 0), r=0.0085, axis="y", bevel=0.0024, segs=3, k=8, name="Grip")
    for i in range(7):
        k.rbox("rubber", (0.0302, 0.0050, 0.0217), (0, GRIP + (i - 3) * 0.0118, 0), r=0.0088, axis="y", bevel=0.0012, segs=2, k=8, name="Rib")
    for s in (-1, 1):
        k.rbox("orange", (0.0312, 0.0090, 0.0226), (0, GRIP + s * 0.0545, 0), r=0.0090, axis="y", bevel=0.0018, segs=2, k=8, name="Band")


def bolt(k):
    k.cyl("forged_in", 0.0250, 0.0270, 0.0420, (0, 0, -0.0340), Z, 30, 0.0010, name="Boss")          # down to the brace's round side
    k.cyl("forged_in", 0.0350, 0.0350, 0.0050, (0, 0, -0.0115), Z, 36, 0.0012, name="Washer")
    k.cyl("zinc", 0.0185, 0.0185, 0.0190, (0, 0, 0), Z, 6, 0.0018, name="Head")
    k.cyl("zinc", 0.0128, 0.0116, 0.0030, (0, 0, 0.0105), Z, 28, 0.0008, name="Crown")
    k.cyl("orange", 0.0062, 0.0062, 0.0012, (0, 0, 0.0122), Z, 20, 0.0003, name="Dot")


KITS = {
    "wrench": ({"Wrench": wrench, "Bolt": bolt}, 512, dict(density={"Wrench": 1.0, "Bolt": 1.0}, edge_r=0.0012, floor_shade=0.0, ao_distance=0.02)),
}


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--out" not in args and "--draft" not in args:
        args += ["--out", os.path.join(K.REPO, "assets", "models", "tools")]
    P.KITS.clear()
    P.KITS.update(KITS)
    P.main(args)
