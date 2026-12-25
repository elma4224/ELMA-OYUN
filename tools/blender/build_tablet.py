"""The tablet the player holds: a thick field tablet for gloved hands. Its glass
stays empty, the page of the game lies over it (scripts/ui/tablet_screen.gd).

    bash tools/blender/blender.sh tools/blender/build_tablet.py -- [--draft folder]
        [--views "0,0;30,24"] [--out assets/models/hangar_props]

Origin: the middle of the glass, the glass looks to +z, up is +y. SCREEN has the
shape of the page (TabletScreen.PAGE); `Px` is one point of the page in metres.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_hangar_props as P  # noqa: E402
import kit as K  # noqa: E402
from build_hangar_props import X, Y, Z  # noqa: E402
from kit import CREAM, INK  # noqa: E402

PX = 0.36 / 1136.0
SCREEN = (1136 * PX, 628 * PX)                   # 0.360 x 0.199 m
SIDE = 0.0215                                    # the rim left and right: a gloved thumb lies on it
EDGE = 0.0105                                    # above and below
THICK = 0.017

K.W.KINDS.update({
    "shell": {"c": K.C.PALETTE["WHITE_PANEL"], "r": 0.74},
    "rim": {"c": "232d3b", "r": 0.62},
    "glass": {"c": "141b24", "r": 0.16},
    "lens": {"c": "0a0e14", "r": 0.10},
    "grip": {"c": "323b48", "r": 0.94},
    "led": {"c": "9fdc8a", "r": 0.5, "e": 1.0},
})


def tablet(k):
    w, h = SCREEN[0] + 2 * SIDE, SCREEN[1] + 2 * EDGE
    # the shell: cream at the back and round the edge, a dark rim let into its front
    k.rbox("shell", (w, h, THICK), (0, 0, -THICK / 2 - 0.0006), r=0.021, axis="z", bevel=0.0042, segs=3, k=8, name="Shell")
    k.rbox("rim", (w - 0.0075, h - 0.0065, 0.0030), (0, 0, -0.0009), r=0.0175, axis="z", bevel=0.0009, segs=2, k=8, name="Rim")
    # rubber round the four corners, it leaves the glass free
    out, r = 0.0024, 0.0225
    long, high = 0.050, 0.043                    # how far it reaches along the edges
    gx, gy = SCREEN[0] / 2 + 0.0016, SCREEN[1] / 2 + 0.0016
    for sx in (-1, 1):
        for sy in (-1, 1):
            ox, oy = w / 2 + out, h / 2 + out
            pts = [(ox, h / 2 - high)] + [(ox - r + r * math.cos(a), oy - r + r * math.sin(a)) for a in (math.pi / 2 * i / 9 for i in range(10))] + [(w / 2 - long, oy), (w / 2 - long, gy), (gx, gy), (gx, h / 2 - high)]
            pts = [(sx * x, sy * y) for x, y in pts]
            k.prism("orange", pts if sx * sy > 0 else pts[::-1], -THICK - 0.0030, 0.0019, "z", bevel=0.0013, segs=2, name="Corner")
            for i in range(3):                       # grooves for the grip
                k.box("orange_dark", (0.0016, 0.0009, THICK * 0.7), (sx * (w / 2 - long + 0.008 + i * 0.0052), sy * (oy - 0.0001), -THICK / 2), 0.0003, 1, name="Groove")
    # where the thumbs lie: a rough pad on either side
    for sx in (-1, 1):
        x = sx * (SCREEN[0] / 2 + SIDE / 2 + 0.0006)
        k.rbox("grip", (SIDE - 0.0065, 0.088, 0.0026), (x, -0.006, 0.0002), r=0.0055, axis="z", bevel=0.0008, segs=2, name="Pad")
        for i in range(9):
            k.box("rim", (SIDE - 0.0110, 0.0017, 0.0010), (x, -0.006 + (i - 4) * 0.0086, 0.0016), 0.0004, 1, name="Rib")
        k.rbox("rubber", (0.0062, 0.074, THICK * 0.62), (sx * (w / 2 + 0.0008), -0.006, -THICK / 2 - 0.0006), r=0.0028, axis="z", bevel=0.0008, name="Side")
    # eye, little lamp and sensor in the upper rim
    y = h / 2 - EDGE / 2 - 0.0004
    k.cyl("steel_mid", 0.0030, 0.0030, 0.0014, (0, y, 0.0009), Z, 20, 0.0003, name="Ring")
    k.cyl("lens", 0.0021, 0.0021, 0.0012, (0, y, 0.0013), Z, 18, 0.0002, name="Lens")
    k.cyl("led", 0.0010, 0.0010, 0.0010, (0.0105, y, 0.0009), Z, 12, 0.0002, name="Led")
    for i in range(5):
        k.box("lens", (0.0030, 0.0010, 0.0006), (-0.026 + i * 0.0046, y, 0.0007), 0.0002, 1, name="Slot")
    # keys on the upper edge, the big one is orange
    for i, (x, ww, kind) in enumerate(((-0.112, 0.018, "slate"), (-0.090, 0.018, "slate"), (0.108, 0.026, "orange_dark"))):
        k.rbox(kind, (ww, 0.0046, 0.0066), (x, h / 2 + 0.0008, -THICK / 2 - 0.0006), r=0.0020, axis="y", bevel=0.0007, name="Key")
    # the name, low in the middle
    s = k.sheet
    label = s.draw(150, 46, K.stencil("EKLİPS", col=CREAM, name="BarlowCondensed-SemiBold"))
    k.decal(label, (0.0150, 0.0046), (0, -h / 2 + 0.0073, 0.0006), Z, Y, under="rim", lift=0.0001, name="Name")
    # the back: a stiffening frame, a strap for the hand, the ship's mark
    bz = -THICK - 0.0006
    for sx in (-1, 1):
        k.rbox("panel", (0.012, h * 0.74, 0.0040), (sx * 0.128, 0, bz - 0.0012), r=0.004, axis="z", bevel=0.0010, name="Bar")
    k.rbox("rubber", (0.262, 0.036, 0.0030), (0, 0, bz - 0.0052), r=0.008, axis="z", bevel=0.0010, name="Strap")
    mark = s.draw(200, 200, K.eclipse(INK, None))
    k.decal(mark, (0.040, 0.040), (0, 0.062, bz - 0.0002), (0, 0, -1), Y, under="shell", name="Mark")
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.bolt((sx * 0.128, sy * h * 0.33, bz - 0.0032), (0, 0, -1), 0.0030, 0.0014)


def glass(k):
    k.rbox("glass", (SCREEN[0] + 0.0016, SCREEN[1] + 0.0016, 0.0008), (0, 0, 0.0004), r=0.0045, axis="z", bevel=0.0002, segs=1, k=6, name="Glass")


KITS = {
    "tablet": ({"Tablet": tablet, "TabletGlass": glass}, 1024, dict(density={"Tablet": 1.0, "TabletGlass": 0.15}, edge_r=0.0012, floor_shade=0.0, ao_distance=0.02)),
}


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--out" not in args and "--draft" not in args:
        args += ["--out", os.path.join(K.REPO, "assets", "models", "hangar_props")]
    P.KITS.clear()
    P.KITS.update(KITS)
    P.main(args)
