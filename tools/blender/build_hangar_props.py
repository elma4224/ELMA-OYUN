"""Everything that fills the workshop hangar (docs/oyun-plani.md, 10).

    bash tools/blender/blender.sh tools/blender/build_hangar_props.py -- --only props_left[,props_right]
        [--draft folder] [--module TradeKiosk] [--out folder] [--size 2048]

Kits (one atlas each, one named mesh per prop) in assets/models/hangar_props/:
    props_bench   the bench island: tool rail with painted tool shadows, rolling
                  chest, machine stand, stool and the small things on the bench
    props_left    kiosk, crates, cart, jar shelf, drawers, gas bottles, reel...
    props_right   sample shelves, ore bin, planter, research console and chair
    props_nooks   lockers, suit rack, corner bench, peg board, wall pieces, rug
    props_beam    the desk the drone is flown from, its seat, hoist sling, pallet, barrels...
    props_upper   the ship's name, air ducts, fan and the airlock's signal lamp

Axes: Godot (x right, y up, z toward the viewer), metres. Floor props have
their base centre at the origin; wall props have the wall plane at z = 0 and
real heights above the floor. Bench pieces that belong to a fixed place are
drawn in bench space (origin under the bench centre).
"""

import math
import os
import random
import sys

import bmesh
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_tools as T  # noqa: E402
import kit as K  # noqa: E402
from kit import CREAM, CYAN, INK, ORANGE, YELLOW  # noqa: E402

OUT = os.path.join(K.REPO, "assets", "models", "hangar_props")
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
SLATE = "#2e3540"


def rx(deg):
    return Matrix.Rotation(math.radians(deg), 4, "X")


def ry(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Y")


def rz(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Z")


# --- shared bits --------------------------------------------------------------------------

def jar(k, p, r, h, powder, fill=0.62, lid="orange", label=None, heap=True):
    """Glass jar of crystal powder: the powder itself below, tinted glass above."""
    with k.at(p):
        f = h * fill
        k.lathe(powder, [(0, 0.002), (r * 0.9, 0.002, r * 0.14), (r * 0.965, r * 0.2), (r * 0.965, f), (0, f + (r * 0.22 if heap else 0))], (0, 0, 0), Y, 22, name="Powder", k=3)
        k.lathe("tint_glass", [(r, f - 0.002), (r, h * 0.86, r * 0.25), (r * 0.8, h * 0.95, r * 0.1), (r * 0.8, h * 0.97)], (0, 0, 0), Y, 22, name="Glass", k=3)
        k.lathe("tint_glass", [(r * 0.86, 0), (r, 0.003, 0.002), (r, r * 0.16), (r * 0.965, r * 0.17)], (0, 0, 0), Y, 22, name="Glass", k=2)
        k.lathe(lid, [(0, h * 0.94), (r * 0.86, h * 0.94, 0.003), (r * 0.9, h * 1.0, 0.004), (r * 0.84, h * 1.055, 0.006), (0, h * 1.06)], (0, 0, 0), Y, 20, name="Lid", k=3, bumps=(12, 0.012))
        if label is not None:
            k.box("paper", (r * 0.95, h * 0.24, 0.003), (0, f * 0.55, r * 0.955), 0.001, 1, name="Label")
            k.decal(label, (r * 0.88, h * 0.21), (0, f * 0.55, r * 0.955 + 0.0015), Z, Y, "paper", lift=0.0004)


def jar_labels(k):
    """Hand-written jar labels by the powder they stand for."""
    names = ["sitrin", "kuvars", "turkuaz", "ametist", "pembe", "malahit", "lapis", "yakut"]      # in the order of K.POWDERS
    out = {}
    for powder, n in zip(K.POWDERS, names):
        def fn(d, w, h, im, n=n):
            d.rectangle((0, 0, w, h), fill="#e6dfcf")
            d.line((w * 0.06, h * 0.2, w * 0.94, h * 0.2), fill=ORANGE, width=max(1, int(h * 0.07)))
            K.text_fit(d, (w * 0.08, h * 0.28, w * 0.92, h * 0.97), n, "PatrickHand-Regular", INK, like=names)
        out[powder] = k.sheet.draw(96, 52, fn)
    return out


def knob(k, p, n=Z, r=0.018, h=0.016, kind="charcoal", mark="cream"):
    k.lathe(kind, [(0, 0), (r * 1.15, 0, r * 0.1), (r * 1.1, h * 0.25, r * 0.1), (r * 0.9, h, r * 0.25), (0, h)], p, n, 20, bumps=(10, 0.03), name="Knob")
    q = Vector(p) + Vector(n).normalized() * h
    m = K.basis_from(n)
    k.box(mark, (r * 0.16, 0.0016, r * 0.75), q + (m @ Vector((0, 0, -r * 0.42))), 0.0005, 1, rot=m, name="Bolt")


def button(k, p, n=Z, r=0.012, kind="glow_yellow", h=0.007):
    k.cyl("charcoal", r * 1.35, r * 1.3, h * 0.45, Vector(p) + Vector(n).normalized() * h * 0.22, n, 18, 0.001, 1, name="Mount")
    k.lathe(kind, [(0, 0), (r, 0, 0.001), (r * 0.94, h, r * 0.3), (0, h * 1.05)], p, n, 18, name="Button")


def glyphs(text, col=CYAN, bg=None, pad=0.05):
    def fn(d, w, h, im):
        if bg:
            d.rectangle((0, 0, w, h), fill=bg)
        K.text_fit(d, (w * pad, h * pad, w * (1 - pad), h * (1 - pad)), text, "Zuva", col)
    return fn


# ==========================================================================================
# props_bench
# ==========================================================================================

# where every tool hangs on the rail: name -> (x, y of the hook, roll) in bench space;
# scripts/station/tool_rail.gd uses the same numbers (tests compare them)
RAIL = {"Mallet": (-0.715, 1.372), "Wedge": (-0.555, 1.31), "Probe": (-0.455, 1.355), "Brush": (-0.335, 1.36), "Drill": (-0.235, 1.33),
        "HeatGun": (0.01, 1.31), "Fork": (0.275, 1.355)}
RAIL_LABELS = {"Mallet": "TOKMAK", "Wedge": "KAMA", "Probe": "DİNLEYİCİ", "Brush": "FIRÇA", "Drill": "MATKAP", "HeatGun": "ISI", "Fork": "ÇATAL"}
RAIL_Z = -0.415                 # board face
RAIL_X0, RAIL_X1, RAIL_Y0, RAIL_Y1 = -0.79, 0.79, 0.945, 1.4


def tool_hang(name):
    """Tool frame -> bench space when it hangs on the rail: handle up, seen from its side."""
    x, y = RAIL[name]
    # tool -X points down, its table side (y = 0) lies against the board, +Z grips turn right
    m = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    # hook height = the +X end of the handle
    return m, x, y


def tool_shadow(name, px_per_m, soft=0.0035):
    """The shadow painted behind a hanging tool, as two L masks (the line round it,
    the darker middle) with its bounds (m) and size (pixels). Both are cut out of
    the same blurred shape: a brush leaves round corners and one even line."""
    from kit import Kit
    kk = Kit(K.Sheet(2048))
    T.TOOLS[name](kk)
    if name == "Drill":
        T.TOOLS["DrillBit"](kk)
    m, _, _ = tool_hang(name)
    pts, tris = [], []
    inv = K.S.inverted()
    for o in kk.parts:
        me = o.data
        me.calc_loop_triangles()
        vs = [m @ (inv @ v.co) for v in me.vertices]
        for t in me.loop_triangles:
            tris.append([(vs[i].x, vs[i].y) for i in t.vertices])
        pts += [(v.x, v.y) for v in vs]
    for o in kk.parts:
        K.bpy.data.objects.remove(o, do_unlink=True)
    x0, x1 = min(p[0] for p in pts) - 0.012, max(p[0] for p in pts) + 0.012
    y0, y1 = min(p[1] for p in pts) - 0.012, max(p[1] for p in pts) + 0.012
    w, h = int((x1 - x0) * px_per_m), int((y1 - y0) * px_per_m)
    im = Image.new("L", (w * 3, h * 3), 0)
    d = ImageDraw.Draw(im)
    for t in tris:
        d.polygon([((x - x0) * px_per_m * 3, (y1 - y) * px_per_m * 3) for x, y in t], fill=255)
    s = soft * px_per_m * 3
    f = np.asarray(im.filter(ImageFilter.GaussianBlur(s)), np.float32) / 255.0
    line, middle = (Image.fromarray((np.clip((f - at) * s * 1.5 + 0.5, 0.0, 1.0) * 255).astype(np.uint8)) for at in (0.08, 0.65))
    return line, middle, (x0, x1, y0, y1), (w, h)


def tool_rail(k):
    w, h = RAIL_X1 - RAIL_X0, RAIL_Y1 - RAIL_Y0
    cy = (RAIL_Y0 + RAIL_Y1) / 2
    z = RAIL_Z
    k.rbox("navy", (w, h, 0.02), (0, cy, z - 0.01), r=0.05, axis="z", bevel=0.005)
    k.rbox("cream", (w + 0.036, h + 0.036, 0.014), (0, cy, z - 0.02), r=0.064, axis="z", bevel=0.005)
    # posts clamped to the back edge of the bench
    for sx in (-1, 1):
        k.box("steel_mid", (0.05, 0.62, 0.026), (sx * 0.62, 1.03, z - 0.041), 0.006)
        k.rbox("orange", (0.1, 0.07, 0.07), (sx * 0.62, 0.905, z - 0.012), r=0.018, axis="y", bevel=0.008)
        k.cyl("charcoal", 0.013, 0.013, 0.04, (sx * 0.62, 0.86, z + 0.005), Y, 14, 0.003)
        k.lathe("charcoal", [(0, 0), (0.022, 0, 0.004), (0.022, 0.012, 0.004), (0, 0.013)], (sx * 0.62, 0.832, z + 0.005), Y, 18, bumps=(6, 0.07))
    # painted shadow of every tool, a hook and a name tape
    for name, (x, y) in RAIL.items():
        line, middle, (x0, x1, y0, y1), (pw, ph) = tool_shadow(name, 1000)
        def art(d, w_, h_, im, line=line, middle=middle):
            im.paste(Image.new("RGBA", (w_, h_), CREAM), (0, 0), line)
            im.paste(Image.new("RGBA", (w_, h_), "#40516e"), (0, 0), middle)
        reg = k.sheet.draw(pw, ph, art)
        k.decal(reg, (x1 - x0, y1 - y0), (x + (x0 + x1) / 2, hook_offset(name) + y + (y0 + y1) / 2, z), Z, Y, "navy", lift=0.0006)
        k.cyl("steel_soft", 0.0035, 0.0035, 0.03, (x, y + 0.004, z + 0.015), Z, 10, 0.0008, 1, name="Hook")
        k.blob("orange", (0.012, 0.012, 0.012), (x, y + 0.004, z + 0.031), seg=12, rings=8)
        lab = RAIL_LABELS[name]
        lw = 0.018 + 0.0085 * len(lab)
        k.decal(k.sheet.draw(int(lw * 1500), 30, K.tape(lab, CREAM, INK, seed=len(lab))), (lw, 0.02), (x + (x0 + x1) / 2, RAIL_Y0 + 0.02, z), Z, Y, "navy", lift=0.0009)
    # right end, behind the lamp: small parts bins and a rule
    for i, (kind, px) in enumerate((("orange", 0.43), ("cream", 0.54), ("orange", 0.65))):
        with k.at((px, 1.0, z)):
            k.prism(kind, [(0.0, 0.0), (-0.055, 0.0), (-0.075, 0.055), (-0.069, 0.055), (-0.051, 0.006), (-0.004, 0.006), (-0.004, 0.09), (0.0, 0.09)],
                    -0.05, 0.05, "x", (0, 0, 0), 0.0015, 1, name="Bin")
            for sx in (-1, 1):
                k.prism(kind, [(0.0, 0.0), (-0.055, 0.0), (-0.075, 0.055), (0.0, 0.09)], sx * 0.049 - 0.002, sx * 0.049 + 0.002, "x", (0, 0, 0), 0.0008, 1, name="Bin")
            for j in range(7):
                k.blob(["steel_soft", "brass", "copper"][(i + j) % 3], (0.018, 0.012, 0.014), (-0.033 + 0.011 * j, 0.018 + 0.006 * (j % 3), 0.026 + 0.012 * ((j * 2) % 3)),
                       seg=6, rings=4, rot=ry(j * 40))
    k.decal(k.sheet.draw(210, 210, K.note("önce dinle,", "sonra vur", sketch=lambda d, b, c, im: K.rock_sketch(d, (b[0] + (b[2] - b[0]) * 0.12, b[1], b[2] - (b[2] - b[0]) * 0.12, b[3]), c, (b[3] - b[1]) * 0.035))),
            (0.085, 0.085), (0.44, 1.25, z), Z, (0.06, 1, 0), "navy", lift=0.0012)
    k.decal(k.sheet.draw(190, 240, photo_card), (0.07, 0.088), (0.56, 1.23, z), Z, (-0.05, 1, 0), "navy", lift=0.0012)
    k.decal(k.sheet.draw(200, 200, K.note("kuvarsın", "hepsini satma!", "ünite aç kalır", bg="#cfdcd6")), (0.075, 0.075), (0.685, 1.255, z), Z, (0.03, 1, 0), "navy", lift=0.0012)
    # slim warm work light along the top edge
    k.rbox("charcoal", (1.2, 0.022, 0.05), (0, RAIL_Y1 + 0.006, z + 0.018), r=0.01, axis="y", bevel=0.004)
    k.box("glow_warm", (1.14, 0.004, 0.02), (0, RAIL_Y1 - 0.0065, z + 0.026), 0.0015)
    rail_back(k, cy, z - 0.027)


def rail_back(k, cy, z):
    """The side of the board that looks at the windows: a framed chart, a rag on
    its hook, a power strip with its cable. `z`: the back face of the board."""
    k.rbox("wood", (1.13, 0.408, 0.016), (0, cy, z - 0.008), r=0.014, axis="z", bevel=0.005)
    k.decal(k.sheet.draw(1080, 360, how_a_geode_grows), (1.09, 0.3633), (0, cy, z - 0.016), (0, 0, -1), Y, "wood", lift=0.0008)
    # rag
    x = 0.725
    k.rbox("orange", (0.036, 0.05, 0.010), (x, 1.352, z - 0.005), r=0.012, axis="z", bevel=0.003)
    k.tube("steel_soft", [(x, 1.350, z - 0.008), (x, 1.336, z - 0.036), (x, 1.352, z - 0.046)], 0.0042, 9, 4)
    bm = bmesh.new()
    rows = []
    for j in range(13):
        t = j / 12
        half = 0.010 + 0.052 * min(1.0, t * 2.4) ** 0.7
        row = []
        for i in range(17):
            u = i / 16 * 2 - 1
            fold = math.sin(u * 7.5 + 0.8) * 0.0085 * (0.35 + 0.65 * t) - 0.012 * (1 - t) * (1 - u * u)
            hem = (0.030 * u + 0.012 * math.sin(u * 3.1)) * t
            row.append(bm.verts.new((x + u * half, 1.349 - 0.255 * t - hem, z - 0.026 - 0.010 * (1 - t) + fold)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(16):
            bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.004)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    k.add(bm, "cloth_orange", "Rag", 0.0)
    # power strip; its cable runs down the post
    x = -0.725
    k.rbox("navy", (0.062, 0.27, 0.030), (x, 1.215, z - 0.015), r=0.016, axis="z", bevel=0.006)
    for y in (1.285, 1.215, 1.145):
        k.lathe("cream_soft", [(0.0, 0.0), (0.021, 0.0, 0.002), (0.021, 0.004, 0.002), (0.017, 0.004), (0.016, 0.001), (0.0, 0.001)], (x, y, z - 0.030), (0, 0, -1), 26)
        for sx in (-1, 1):
            k.cyl("gasket", 0.0032, 0.0032, 0.0012, (x + sx * 0.0072, y, z - 0.0313), Z, 10, 0.0)
    k.box("glow_warm", (0.012, 0.006, 0.003), (x, 1.334, z - 0.0305), 0.001)
    k.tube("charcoal", [(x, 1.082, z - 0.015), (x, 1.035, z - 0.018), (x + 0.045, 0.985, z - 0.024), (-0.632, 0.93, z - 0.034), (-0.625, 0.86, z - 0.034), (-0.625, 0.748, z - 0.034)], 0.0052, 8, 6)
    k.lathe("charcoal", [(0.0, 0.0), (0.013, 0.0, 0.003), (0.013, 0.022, 0.003), (0.0, 0.022)], (-0.625, 0.752, z - 0.034), (0, -1, 0), 16)
    for y in (0.90, 0.81):
        k.box("steel_soft", (0.024, 0.010, 0.010), (-0.625, y, z - 0.032), 0.002)


def _hollow(cx, cy, r, k=1.0, seed=0, n=96):
    """The lumpy round outline of a hollow in the rock."""
    out = []
    for i in range(n):
        a = math.tau * i / n
        q = r * k * (1 + 0.055 * math.sin(2 * a + seed) + 0.04 * math.sin(3 * a + 2.3 * seed) + 0.015 * math.sin(7 * a + seed))
        out.append((cx + math.cos(a) * q, cy + math.sin(a) * q * 0.92))
    return out


def _inward(d, cx, cy, r, seed, tones):
    """Crystals on the wall of a hollow, all pointing to its middle."""
    rnd = random.Random(seed)
    for ring, (n, reach, width) in enumerate(((23, 0.40, 0.155), (19, 0.60, 0.135))):
        for i in range(n):
            a = math.tau * (i + 0.5 * ring) / n + rnd.uniform(-0.05, 0.05)
            foot, tip = r * 1.02, r * (1 - reach * rnd.uniform(0.72, 1.08))
            wide = r * width * rnd.uniform(0.8, 1.1)
            u, v = Vector((math.cos(a), math.sin(a) * 0.92)), Vector((-math.sin(a), math.cos(a) * 0.92))
            c = Vector((cx, cy))
            neck = tip + (foot - tip) * 0.34
            left, right, end = v * wide * 0.5, v * wide * -0.5, u * tip
            tone = tones[(i * 2 + ring) % 3]
            d.polygon([tuple(c + p) for p in (u * foot + left, u * neck + left, end, u * neck + right, u * foot + right)], fill=tone)
            light = tones[3] if (i + ring) % 2 else tones[(i * 2 + ring + 1) % 3]
            d.polygon([tuple(c + p) for p in (u * foot + left * 0.2, u * neck + left * 0.2, end, u * neck + right, u * foot + right)], fill=light)


def how_a_geode_grows(d, w, h, im):
    """Four drawings in a row: the bubble in the lava, the hot water, the crystals, the hammer."""
    d.rectangle((0, 0, w, h), fill="#ece4d3")
    K.text_fit(d, (w * 0.02, h * 0.035, w * 0.62, h * 0.165), "JEOT NASIL OLUR?", "BarlowCondensed-Bold", INK, "lm")
    K.text_fit(d, (w * 0.70, h * 0.078, w * 0.982, h * 0.152), "kesit resimleri, ölçeksiz", "Barlow-Medium", "#6b7486", "rm")
    gap, y0, y1 = w * 0.014, h * 0.20, h * 0.76
    pw = (w - gap * 5) / 4
    steps = (("ilk gün", "Lavda kabarcık kalır"), ("bin yıl", "Sıcak su içeri sızar"), ("milyon yıl", "Kristaller boşluğa büyür"), ("bugün", "Gerisi sana kalmış"))
    whens, says = [s[0] for s in steps], [s[1] for s in steps]
    for i in range(4):
        x0 = gap + i * (pw + gap)
        x1 = x0 + pw
        cx, cy, r = (x0 + x1) / 2, (y0 + y1) / 2 + h * 0.012, (y1 - y0) * 0.36
        card = Image.new("RGBA", (int(w), int(h)), (0, 0, 0, 0))
        c = ImageDraw.Draw(card)
        rnd = random.Random(40 + i)

        def bands(tones, base, step):
            c.rectangle((x0, y0, x1, y1), fill=base)
            for j, tone in enumerate(tones):
                y = y0 + (y1 - y0) * (0.10 + step * j)
                top = [(x0 + (x1 - x0) * t / 24, y + h * 0.012 * math.sin(t * 0.55 + j * 1.9)) for t in range(25)]
                c.polygon(top + [(p[0], p[1] + h * (0.030 + 0.012 * (j % 2))) for p in reversed(top)], fill=tone)
        if i == 0:
            bands(("#e2803a", "#d8662e", "#eea24c", "#dd7433", "#efb05a", "#e2803a"), "#c4512b", 0.155)
            c.polygon([(x0, y0)] + [(x0 + (x1 - x0) * t / 20, y0 + h * (0.050 + 0.016 * math.sin(t * 1.7))) for t in range(21)] + [(x1, y0)], fill="#4b3a3a")
            for _ in range(9):
                bx, by, br = rnd.uniform(x0, x1), rnd.uniform(y0 + h * 0.1, y1), h * rnd.uniform(0.008, 0.020)
                c.ellipse((bx - br, by - br, bx + br, by + br), fill="#5a3230", outline="#f3bd6c", width=max(1, int(h * 0.005)))
            c.polygon(_hollow(cx, cy, r, 1.07, 1.0), fill="#f3bd6c")
            c.polygon(_hollow(cx, cy, r, 1.0, 1.0), fill="#4a2c2e")
            c.polygon(_hollow(cx + r * 0.10, cy + r * 0.10, r, 0.80, 1.0), fill="#5e3a38")
        elif i in (1, 2):
            bands(("#93826f", "#7f705f", "#93826f", "#85745f", "#93826f"), "#8a7a68", 0.18)
            if i == 1:
                for sx, lean in ((-0.55, 0.30), (0.10, -0.12), (0.62, -0.34)):          # cracks full of water
                    a = Vector((cx + sx * r * 1.15, y0))
                    b = Vector((cx + (sx + lean) * r * 0.95, cy - r * 0.70))
                    pts = [a.lerp(b, t / 5) + Vector((h * 0.010 * (-1) ** t, 0)) * (0 if t in (0, 5) else 1) for t in range(6)]
                    c.line([tuple(p) for p in pts], fill="#3f9aa0", width=int(h * 0.017), joint="curve")
            for k_, tone in ((1.10, "#e5d6b4"), (1.02, "#c4783e"), (0.95, "#efe3c6"), (0.88, "#a9583a"), (0.82, "#e5d6b4")):
                c.polygon(_hollow(cx, cy, r, k_, 1.0), fill=tone)
            c.polygon(_hollow(cx, cy, r, 0.76, 1.0), fill="#2b2a44" if i == 2 else "#4c4146")
            if i == 1:
                pool = [(px, max(py, cy - r * 0.20 + h * 0.004 * math.sin(px * 0.05))) for px, py in _hollow(cx, cy, r, 0.76, 1.0)]
                c.polygon(pool, fill="#4da7ab")
                c.line([(min(p[0] for p in pool) + r * 0.05, cy - r * 0.20), (max(p[0] for p in pool) - r * 0.05, cy - r * 0.20)], fill="#a5dcd6", width=int(h * 0.009))
                for bx, by in ((-0.34, 0.10), (-0.10, 0.34), (0.24, 0.05), (0.38, 0.30), (0.02, 0.10)):
                    br = r * 0.055
                    c.ellipse((cx + bx * r - br, cy + by * r - br, cx + bx * r + br, cy + by * r + br), outline="#a5dcd6", width=max(1, int(h * 0.005)))
                for bx, by in ((-0.22, -0.44), (0.12, -0.36)):                         # drops
                    px, py, br = cx + bx * r, cy + by * r, r * 0.06
                    c.polygon([(px, py - br * 2.2), (px + br * 0.9, py - br * 0.2), (px - br * 0.9, py - br * 0.2)], fill="#4da7ab")
                    c.ellipse((px - br, py - br, px + br, py + br), fill="#4da7ab")
            else:
                _inward(c, cx, cy, r * 0.79, 3, ("#7d59b5", "#5f4193", "#9474c9", "#b79be0"))
        else:
            c.rectangle((x0, y0, x1, y1), fill="#2b3a5c")
            sx, sy = cx - r * 0.42, cy + r * 0.26
            for t in range(9):                                                        # the blow
                a = math.radians(-150 + t * 22)
                c.line([(sx + math.cos(a) * r * 1.18, sy + math.sin(a) * r * 1.08), (sx + math.cos(a) * r * 1.42, sy + math.sin(a) * r * 1.30)], fill="#e6b35a", width=int(h * 0.010))
            for k_, tone in ((1.0, "#8d8a86"), (0.90, "#6d6b6c"), (0.84, "#e5d6b4"), (0.78, "#c4783e"), (0.73, "#2b2440")):
                c.polygon(_hollow(sx, sy, r, k_, 1.0), fill=tone)
            _inward(c, sx, sy, r * 0.75, 8, ("#7d59b5", "#5f4193", "#9474c9", "#b79be0"))
            K.picture(card, (cx + r * 0.10, y0 + h * 0.02, x1 - pw * 0.02, cy + r * 0.42), "tool_hammer")
        mask = Image.new("L", (int(w), int(h)), 0)
        ImageDraw.Draw(mask).rounded_rectangle((x0, y0, x1, y1), h * 0.035, fill=255)
        im.paste(card, (0, 0), ImageChops.multiply(mask, card.getchannel("A")))
        f = h * 0.070
        d.rounded_rectangle((x0, y1 + h * 0.030, x0 + f * 1.5, y1 + h * 0.030 + f * 1.5), f * 0.35, fill=ORANGE)
        K.text_fit(d, (x0, y1 + h * 0.030, x0 + f * 1.5, y1 + h * 0.030 + f * 1.5), str(i + 1), "BarlowCondensed-Bold", "#f3ead8", pad=0.16)
        K.text_fit(d, (x0 + f * 1.9, y1 + h * 0.022, x1, y1 + h * 0.092), whens[i], "BarlowCondensed-Bold", "#a9542b", "lm", like=whens)
        K.text_fit(d, (x0 + f * 1.9, y1 + h * 0.090, x1, y1 + h * 0.175), says[i], "BarlowCondensed-SemiBold", INK, "lm", like=says)


def hook_offset(name):
    """The hook sits at the +X end of the tool's handle: move the hanging tool down by its length."""
    ends = {"Mallet": 0.153, "Wedge": 0.080, "Probe": 0.166, "Brush": 0.169, "Drill": 0.100, "HeatGun": 0.048, "Fork": 0.150}
    return -ends[name]


def photo_card(d, w, h, im):
    """Instant photo: a hill, a house and two people waving; the reason to go home."""
    d.rectangle((0, 0, w, h), fill="#e8e2d4")
    x0, y0, x1, y1 = w * 0.08, h * 0.06, w * 0.92, h * 0.76
    d.rectangle((x0, y0, x1, y1), fill="#a9c3c9")
    d.ellipse((w * 0.62, h * 0.12, w * 0.8, h * 0.26), fill="#ecc76a")
    d.pieslice((x0 - w * 0.3, h * 0.42, w * 0.85, h * 1.2), 180, 360, fill="#8a9a6a")
    d.rectangle((x0, y1, x1, h), fill="#e8e2d4")
    d.polygon([(w * 0.3, h * 0.42), (w * 0.44, h * 0.32), (w * 0.58, h * 0.42)], fill="#b5613c")
    d.rectangle((w * 0.33, h * 0.42, w * 0.55, h * 0.58), fill="#e9dcc3")
    d.rectangle((w * 0.41, h * 0.48, w * 0.47, h * 0.58), fill="#5a4636")
    for px, c in ((0.66, "#c96f40"), (0.75, "#4a5a74")):
        d.ellipse((w * (px - 0.022), h * 0.5, w * (px + 0.022), h * 0.535), fill="#8a5a3e")
        d.rounded_rectangle((w * (px - 0.028), h * 0.535, w * (px + 0.028), h * 0.64), radius=int(w * 0.02), fill=c)
        d.line((w * (px + 0.02), h * 0.55, w * (px + 0.055), h * 0.5), fill=c, width=int(w * 0.016))
    d.rectangle((0, 0, w, y0), fill="#e8e2d4")
    d.rectangle((0, 0, x0, h), fill="#e8e2d4")
    d.rectangle((x1, 0, w, h), fill="#e8e2d4")
    K.text_fit(d, (w * 0.12, h * 0.8, w * 0.88, h * 0.95), "evde, bahar", "PatrickHand-Regular", INK)


def drawer_front(k, w, h, y, z, kind="navy", pull="orange", label=None, x=0.0):
    k.rbox(kind, (w, h, 0.022), (x, y, z), r=0.016, axis="z", bevel=0.005)
    k.rbox(pull, (w * 0.42, 0.02, 0.026), (x, y + h * 0.24, z + 0.02), r=0.009, axis="z", bevel=0.005)
    if label:
        k.decal(label, (0.09, 0.024), (x - w * 0.5 + 0.08, y - h * 0.22, z + 0.011), Z, Y, kind)


def tool_chest(k):
    """Rolling chest on the left of the bench: rounded cream shell, five drawers,
    one left a little open, tools and a mug on the ribbed top."""
    w, d = 0.66, 0.5
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.caster((sx * 0.25, 0, sz * 0.18), 0.1, 0.038, yaw=sx * 30 + sz * 15)
    k.rbox("navy", (w - 0.03, 0.05, d - 0.03), (0, 0.122, 0), r=0.06, bevel=0.01)
    k.rbox("cream", (w, 0.62, d), (0, 0.455, 0), r=0.075, bevel=0.014, segs=3)
    k.rbox("orange", (w + 0.022, 0.034, d + 0.022), (0, 0.782, 0), r=0.084, bevel=0.012, segs=3)
    k.rbox("rubber", (w - 0.05, 0.012, d - 0.05), (0, 0.8, 0), r=0.055, bevel=0.003)
    for i in range(9):
        k.box("charcoal", (0.012, 0.004, d - 0.09), (-0.26 + i * 0.065, 0.807, 0), 0.0015, 1, name="Hidden")
    ys = [(0.7, 0.085), (0.605, 0.085), (0.5, 0.105), (0.37, 0.135), (0.225, 0.135)]
    labs = ["UÇLAR", "VİDALAR", "KESKİLER", "YEDEK PARÇA", "SAKIN AÇMA"]
    for i, ((y, h), lab) in enumerate(zip(ys, labs)):
        out = 0.085 if i == 2 else 0.0
        z = d / 2 + 0.006 + out
        drawer_front(k, w - 0.13, h, y, z, "navy", "orange", k.sheet.draw(170, 46, K.tape(lab, CREAM if i < 4 else ORANGE, INK if i < 4 else CREAM, i + 2, labs)))
        if out:
            k.box("charcoal", (w - 0.17, h * 0.62, out + 0.02), (0, y - h * 0.12, z - out / 2 - 0.01), 0.002)
            for j in range(5):
                k.tube("steel_soft" if j % 2 else "brass", [(-0.2 + j * 0.085, y + h * 0.22, z - 0.03), (-0.13 + j * 0.085, y + h * 0.23, z - 0.055)], 0.007, 8, 1)
    # side handle and stickers
    k.handle("orange", (w / 2 + 0.002, 0.66, -0.13), (w / 2 + 0.002, 0.66, 0.13), (0.05, 0, 0), 0.0115)
    k.decal(k.sheet.draw(230, 230, K.eclipse(CREAM, ORANGE)), (0.15, 0.15), (-w / 2 - 0.0002, 0.55, 0.02), (-1, 0, 0), Y, "cream", r=0.0749)
    k.decal(k.sheet.draw(220, 90, K.rounded(K.hazard(), 0.2)), (0.16, 0.065), (-w / 2 - 0.0002, 0.31, 0.06), (-1, 0, 0), Y, "cream")
    # on top: socket set, screwdrivers in a tin, a rag
    top = 0.806
    k.rbox("orange", (0.2, 0.022, 0.12), (-0.16, top + 0.011, -0.12), r=0.014, bevel=0.004)
    for i in range(6):
        for j in range(2):
            r = 0.008 + 0.0014 * i
            k.lathe("steel_soft", [(0, 0), (r, 0, 0.001), (r, 0.024, 0.002), (r * 0.6, 0.0245), (r * 0.6, 0.018), (0, 0.018)],
                    (-0.235 + i * 0.03, top + 0.02, -0.147 + j * 0.05), Y, 12, name="Bolt", k=2)
    tin(k, (0.2, top, -0.13))
    rag(k, (0.09, top, 0.1), 0.2, "cloth_orange")


def tin(k, p):
    """Enamel tin with screwdrivers, a pencil and a rule in it."""
    with k.at(p):
        k.lathe("cream", [(0, 0), (0.044, 0, 0.006), (0.046, 0.095, 0.002), (0.0415, 0.0955), (0.0405, 0.02), (0, 0.02)], (0, 0, 0), Y, 26, name="Tin")
        k.torus("navy", 0.0447, 0.0024, (0, 0.095, 0), Y, 26, 6)
        for i, (kind, a, ln) in enumerate((("orange", 20, 0.1), ("navy", 110, 0.085), ("glow_yellow", 200, 0.092), ("cloth_green", 290, 0.08))):
            ax = Vector((math.cos(math.radians(a)) * 0.22, 1, math.sin(math.radians(a)) * 0.22)).normalized()
            base = Vector((math.cos(math.radians(a)) * 0.014, 0.03, math.sin(math.radians(a)) * 0.014))
            k.cyl("steel_soft", 0.0028, 0.0028, 0.09, base + ax * 0.045, ax, 8, 0.0005, 1)
            k.lathe(kind if kind != "glow_yellow" else "wood", [(0, 0), (0.008, 0, 0.003), (0.0105, ln * 0.4, 0.01), (0.0085, ln * 0.8, 0.006), (0.0, ln)], base + ax * 0.08, ax, 12, name="Grip")


def rag(k, p, s, kind):
    """A crumpled cloth."""
    rnd = random.Random(4)
    ph = [rnd.uniform(0, 6) for _ in range(6)]

    def fn(co):
        a = math.atan2(co.z, co.x)
        rr = 1 + 0.16 * math.sin(3 * a + ph[0]) + 0.09 * math.sin(7 * a + ph[1])
        y = max(0.0, co.y) * (1 + 0.6 * math.sin(co.x * 60 + ph[2]) * 0.4 + 0.5 * math.sin(co.z * 75 + ph[3]) * 0.4)
        return (co.x * rr, y, co.z * rr)
    k.blob(kind, (s, s * 0.34, s * 0.7), p, 1.0, 1.0, 40, 16, fn=fn, name="Rag")


def machine_stand(k):
    """Sturdy stand on the right of the bench for the machines; painted places
    show what still belongs there."""
    w, d, h = 0.92, 0.5, 0.86
    for sx in (-1, 1):
        k.prism("orange", K.fillet([(-0.21, 0, 0.0), (-0.155, 0, 0), (-0.05, h - 0.06, 0.05), (0.05, h - 0.06, 0.05), (0.155, 0, 0), (0.21, 0, 0), (0.2, h - 0.03, 0.06), (-0.2, h - 0.03, 0.06)]),
                sx * 0.36 - 0.026, sx * 0.36 + 0.026, "x", (0, 0, 0), 0.007, 2, name="Leg")
        for sz in (-1, 1):
            k.rbox("rubber", (0.075, 0.022, 0.085), (sx * 0.36, 0.011, sz * 0.182), r=0.015, bevel=0.004)
    k.rbox("steel_mid", (0.7, 0.05, 0.035), (0, 0.2, -0.1), r=0.012, axis="x", bevel=0.004)
    k.rbox("navy", (0.74, 0.024, 0.34), (0, 0.3, 0), r=0.03, bevel=0.006)
    k.rbox("cream", (w, 0.055, d), (0, h - 0.0275, 0), r=0.06, bevel=0.013, segs=3)
    k.rbox("navy_soft", (w - 0.06, 0.006, d - 0.06), (0, h + 0.001, 0), r=0.045, bevel=0.002)
    # painted footprints: the wheel and the scale
    def spot(txt, ratio):
        def fn(dd, ww, hh, im):
            lw = int(hh * 0.02)
            dd.rounded_rectangle((lw, lw, ww - lw, hh - lw), radius=int(hh * 0.12), outline="#8fa0bb", width=lw)
            K.text_fit(dd, (ww * 0.15, hh * 0.38, ww * 0.85, hh * 0.62), txt, "BarlowCondensed-SemiBold", "#8fa0bb")
        return fn
    k.decal(k.sheet.draw(420, 230, spot("PARLATMA ÇARKI", 1)), (0.44, 0.24), (-0.2, h + 0.004, 0.0), Y, (0, 0, -1), "navy_soft")
    k.decal(k.sheet.draw(240, 210, spot("TERAZİ", 1)), (0.25, 0.22), (0.27, h + 0.004, 0.0), Y, (0, 0, -1), "navy_soft")
    # on the lower shelf: grit tins, a bucket and folded cloths
    for i, (kind, lid) in enumerate((("orange", "cream"), ("cream", "navy"), ("cloth_green", "cream"))):
        k.lathe(kind, [(0, 0), (0.05, 0, 0.006), (0.05, 0.088, 0.004), (0, 0.088)], (-0.28 + i * 0.115, 0.312, -0.04 + 0.02 * (i % 2)), Y, 24)
        k.lathe(lid, [(0, 0), (0.0525, 0, 0.003), (0.0525, 0.018, 0.005), (0, 0.018)], (-0.28 + i * 0.115, 0.396, -0.04 + 0.02 * (i % 2)), Y, 24)
    for i, kind in enumerate(("cloth_cream", "cloth_navy", "cloth_orange")):
        k.rbox(kind, (0.17, 0.024, 0.14), (0.2, 0.324 + i * 0.025, 0.0), r=0.02, bevel=0.009, tint=1.0)
    k.decal(k.sheet.draw(330, 60, K.stencil("EKLİPS / ATÖLYE 02")), (0.26, 0.047), (0.0, h - 0.0275, d / 2), Z, Y, "cream")


def stool(k):
    """Swivel stool: five feet, a column and a saddle-stitched orange seat."""
    for i in range(5):
        a = math.tau * i / 5 + 0.3
        c, s = math.cos(a), math.sin(a)
        k.tube("steel_mid", [(c * 0.03, 0.115, s * 0.03), (c * 0.12, 0.1, s * 0.12), (c * 0.235, 0.076, s * 0.235)], 0.017, 9, 4, rfn=lambda t: 1.15 - 0.4 * t)
        k.caster((c * 0.235, 0, s * 0.235), 0.075, 0.027, yaw=math.degrees(-a) + 60 * i)
    k.cyl("steel_soft", 0.021, 0.021, 0.4, (0, 0.31, 0), Y, 18, 0.002)
    k.cyl("charcoal", 0.034, 0.03, 0.2, (0, 0.21, 0), Y, 20, 0.006)
    k.torus("steel_mid", 0.16, 0.0105, (0, 0.27, 0), Y, 34, 8)
    for i in range(3):
        a = math.tau * i / 3
        k.cyl("steel_mid", 0.007, 0.007, 0.13, (math.cos(a) * 0.095, 0.27, math.sin(a) * 0.095), (math.cos(a), 0, math.sin(a)), 8, 0.001)
    k.lathe("charcoal", [(0.03, 0.5), (0.13, 0.512, 0.02), (0.165, 0.535, 0.01), (0, 0.54)], (0, 0, 0), Y, 32)
    k.lathe("orange", [(0, 0.532), (0.165, 0.532, 0.012), (0.186, 0.56, 0.02), (0.176, 0.594, 0.025), (0.08, 0.596, 0.06), (0, 0.588)], (0, 0, 0), Y, 40, name="Seat", k=6)
    k.torus("orange_dark", 0.176, 0.0035, (0, 0.5885, 0), Y, 44, 6)
    k.cyl("orange_dark", 0.01, 0.01, 0.005, (0, 0.589, 0), Y, 14, 0.0015)
    k.tube("steel_soft", [(0.05, 0.52, 0.0), (0.13, 0.505, 0.03), (0.19, 0.51, 0.04)], 0.005, 8, 4)
    k.blob("orange", (0.03, 0.017, 0.02), (0.195, 0.511, 0.041))


def mug(k):
    k.lathe("cream", [(0, 0.0), (0.036, 0, 0.006), (0.041, 0.03, 0.03), (0.0405, 0.088, 0.0015), (0.0365, 0.0885, 0.0015), (0.036, 0.012, 0.01), (0, 0.01)], (0, 0, 0), Y, 30, name="Mug")
    k.lathe("wood_dark", [(0, 0.07), (0.0362, 0.07)], (0, 0, 0), Y, 28, name="Tea", k=1)
    k.tube("cream", [(0.0385, 0.072, 0), (0.062, 0.07, 0), (0.066, 0.044, 0), (0.054, 0.024, 0), (0.0385, 0.022, 0)], 0.0055, 9, 6)
    k.torus("orange", 0.041, 0.0016, (0, 0.074, 0), Y, 30, 6)
    k.torus("orange", 0.0412, 0.0016, (0, 0.068, 0), Y, 30, 6)


def notebook(k):
    """The log book: open, pencil in the fold, a pressed leaf."""
    k.rbox("cloth_navy", (0.3, 0.008, 0.21), (0, 0.004, 0), r=0.008, bevel=0.002)
    def ruled(d, w, h):
        d.rectangle((0, 0, w, h), fill="#e6dfcd")
        for i in range(10):
            d.line((w * 0.07, h * (0.135 + i * 0.088), w * 0.95, h * (0.135 + i * 0.088)), fill="#c5cbd0", width=max(1, int(h * 0.004)))

    def log(d, w, h, im):
        ruled(d, w, h)
        K.hand(d, (w * 0.08, h * 0.049, w * 0.95, h * 0.841), ["*Kuşakta 15. gün", "Motor yine susuyor.", "Gemi kıpırdamıyor.", "", "Dron sağlam. Dışarı", "çıktık, üç taş getirdi.",
                                                              "", "Birini açacağım,", "bakalım içinde ne var."], INK, seed=4)

    def how(d, w, h, im):
        ruled(d, w, h)
        K.hand(d, (w * 0.08, h * 0.049, w * 0.95, h * 0.225), ["*Nereye vurmalı?", "Sesin boş çıktığı yere."], INK, seed=2)
        nx, ny = K.rock_sketch(d, (w * 0.16, h * 0.30, w * 0.80, h * 0.62), INK, h * 0.009)
        tail, bow, tip = (w * 0.445, h * 0.705), (nx - w * 0.01, h * 0.70), (nx, ny + h * 0.05)       # an arrow from the words to the notch
        d.line([tuple(tail[j] * (1 - t) ** 2 + 2 * bow[j] * t * (1 - t) + tip[j] * t * t for j in (0, 1)) for t in [i / 12 for i in range(13)]], fill=INK, width=int(h * 0.006), joint="curve")
        d.line([(nx - w * 0.028, ny + h * 0.072), tip, (nx + w * 0.026, ny + h * 0.074)], fill=INK, width=int(h * 0.006), joint="curve")
        K.hand(d, (w * 0.46, h * 0.66, w * 0.95, h * 0.74), ["keski buraya"], ORANGE, seed=3)
        K.hand(d, (w * 0.08, h * 0.75, w * 0.95, h * 0.929), ["Sert vurursam içi", "çatlıyor. Yavaş."], INK, seed=5)
    for s in (-1, 1):
        # softly arched page blocks
        prof = [(s * 0.002, 0.008), (s * 0.002, 0.0155), (s * 0.03, 0.0205), (s * 0.075, 0.0185), (s * 0.144, 0.0165), (s * 0.144, 0.008)]
        k.prism("paper", K.fillet([(x, y, 0.02) for x, y in prof]) if s > 0 else list(reversed(K.fillet([(x, y, 0.02) for x, y in prof]))), -0.1, 0.1, "z", (0, 0, 0), 0.0008, 1, name="Pages", angle=50)
        reg = k.sheet.draw(300, 528, how if s > 0 else log)
        with k.at((s * 0.0865, 0.01835, 0), roll=-s * 1.6):
            k.decal(reg, (0.108, 0.19), (0, 0, 0), Y, (0, 0, -1), "paper", lift=0.0012)
    k.cyl("orange", 0.0036, 0.0036, 0.15, (0.01, 0.0225, 0.01), (0.25, 0.03, 1), 6, 0.0003, 1)
    k.cyl("wood", 0.0036, 0.0008, 0.012, (0.0296, 0.0247, 0.0885), (0.25, 0.03, 1), 6, 0.0, 1)


def radio(k):
    """Little speaker radio with a cloth front and a carrying strap."""
    k.rbox("orange", (0.23, 0.145, 0.085), (0, 0.078, 0), r=0.04, axis="z", bevel=0.012, segs=3)
    k.rbox("cloth_cream", (0.12, 0.1, 0.01), (-0.038, 0.078, 0.0415), r=0.03, axis="z", bevel=0.004)
    for i in range(5):
        k.box("cream_dark", (0.09, 0.0028, 0.003), (-0.038, 0.05 + i * 0.014, 0.0472), 0.0008, 1, name="Hidden")
    k.lathe("cream", [(0, 0), (0.027, 0, 0.003), (0.026, 0.012, 0.005), (0, 0.013)], (0.062, 0.098, 0.0425), Z, 26, bumps=(18, 0.012))
    k.box("orange_dark", (0.003, 0.014, 0.003), (0.062, 0.111, 0.056), 0.0008, 1)
    for i in range(3):
        k.cyl("charcoal", 0.007, 0.006, 0.008, (0.042 + i * 0.02, 0.048, 0.0455), Z, 14, 0.0015)
    k.cyl("glow_yellow", 0.003, 0.0025, 0.003, (0.089, 0.126, 0.044), Z, 10, 0.0005)
    k.tube("cloth_navy", [(-0.085, 0.145, 0), (-0.06, 0.18, 0), (0, 0.192, 0), (0.06, 0.18, 0), (0.085, 0.145, 0)], 0.006, 8, 5)
    k.cyl("steel_soft", 0.0022, 0.0018, 0.2, (0.075, 0.24, -0.025), (0.25, 1, 0), 8, 0.0004)
    k.blob("steel_soft", (0.008, 0.008, 0.008), (0.1, 0.338, -0.025), seg=10, rings=6)
    for sx in (-1, 1):
        k.box("rubber", (0.03, 0.008, 0.06), (sx * 0.07, 0.004, 0), 0.002)


def kettle(k):
    """Electric kettle on its ring."""
    k.lathe("charcoal", [(0, 0), (0.075, 0, 0.004), (0.077, 0.018, 0.006), (0, 0.02)], (0, 0, 0), Y, 32)
    k.lathe("cloth_green", [(0, 0.02), (0.07, 0.02, 0.012), (0.074, 0.06, 0.04), (0.058, 0.15, 0.03), (0.048, 0.168, 0.004), (0, 0.168)], (0, 0, 0), Y, 34, name="Body")
    k.lathe("cream", [(0, 0), (0.046, 0, 0.004), (0.04, 0.014, 0.01), (0, 0.018)], (0, 0.168, 0), Y, 28)
    k.lathe("wood", [(0.005, 0), (0.011, 0.01, 0.006), (0.008, 0.02, 0.005), (0, 0.021)], (0, 0.184, 0), Y, 18)
    k.tube("cloth_green", [(0.055, 0.1, 0), (0.085, 0.13, 0), (0.105, 0.155, 0)], 0.014, 12, 5, rfn=lambda t: 1.1 - 0.45 * t)
    k.tube("wood", [(-0.05, 0.155, 0), (-0.09, 0.15, 0), (-0.105, 0.11, 0), (-0.085, 0.06, 0)], 0.0095, 10, 6)
    k.cyl("steel_soft", 0.007, 0.007, 0.016, (-0.052, 0.155, 0), X, 12, 0.001)
    k.cyl("steel_soft", 0.007, 0.007, 0.016, (-0.08, 0.06, 0), X, 12, 0.001)


def powder_box(k):
    """Small wooden rack with six vials of crystal powder; sits on the bench."""
    k.rbox("wood", (0.24, 0.016, 0.07), (0, 0.008, 0), r=0.01, bevel=0.003)
    k.rbox("wood", (0.24, 0.012, 0.06), (0, 0.056, 0), r=0.01, bevel=0.003)
    for sx in (-1, 1):
        k.rbox("wood_dark", (0.012, 0.066, 0.066), (sx * 0.114, 0.036, 0), r=0.008, axis="x", bevel=0.003)
    for i in range(6):
        jar(k, (-0.088 + i * 0.035, 0.016, 0), 0.0135, 0.08, K.POWDERS[(i * 3 + 1) % 8], 0.45 + 0.08 * (i % 3), ["orange", "navy", "cream"][i % 3])


def goggles(k):
    """Safety goggles left on the bench."""
    for s in (-1, 1):
        k.torus("orange", 0.031, 0.0062, (s * 0.036, 0.033, 0.012), (s * 0.18, 0, 1), 26, 8)
        k.cyl("tint_glass", 0.0285, 0.0285, 0.004, (s * 0.036, 0.033, 0.0125), (s * 0.18, 0, 1), 24, 0.001)
        k.tube("cloth_navy", [(s * 0.068, 0.033, 0.006), (s * 0.085, 0.03, -0.03), (s * 0.06, 0.02, -0.075), (s * 0.0, 0.012, -0.09)], 0.0055, 7, 6)
    k.tube("orange", [(-0.008, 0.038, 0.016), (0, 0.042, 0.0175), (0.008, 0.038, 0.016)], 0.0045, 8, 4)


# ==========================================================================================
# props_left
# ==========================================================================================

def kiosk_screen(d, w, h, im):
    """Quiet trade display: stones and prices on the left, a curve on the right."""
    rnd = random.Random(12)
    d.rectangle((0, 0, w, h), fill=SLATE)
    d.rounded_rectangle((w * 0.03, h * 0.06, w * 0.97, h * 0.17), radius=int(h * 0.03), fill="#3b4654")
    K.text_fit(d, (w * 0.05, h * 0.075, w * 0.3, h * 0.155), "zuva timu", "Zuva", CYAN, align="lm")
    for i in range(4):                                                           # how well the far end is heard
        x = w * (0.895 + i * 0.014)
        d.rounded_rectangle((x, h * (0.128 - i * 0.014), x + w * 0.008, h * 0.148), radius=int(w * 0.002), fill=CYAN if i < 3 else "#5d6b7b")
    # six stones and what one of them brings (Economy.PRICE)
    names = [("kuvars", "Beyaz kuvars", 6), ("ametist", "Ametist", 11), ("turkuaz", "Turkuaz", 22), ("malahit", "Malahit", 28), ("lapis", "Lapis lazuli", 40), ("yakut", "Ham yakut", 78)]
    for i, (key, name, price) in enumerate(names):
        y = h * (0.225 + i * 0.12)
        d.rounded_rectangle((w * 0.03, y, w * 0.47, y + h * 0.1), radius=int(h * 0.02), fill="#364151")
        K.stone(im, (w * 0.04, y + h * 0.008, w * 0.105, y + h * 0.092), key)
        K.text_fit(d, (w * 0.12, y + h * 0.016, w * 0.36, y + h * 0.086), name, "BarlowCondensed-SemiBold", "#dfe3e6", "lm", like=[n[1] for n in names])
        K.text_fit(d, (w * 0.39, y + h * 0.018, w * 0.455, y + h * 0.082), str(price), "BarlowCondensed-Bold", YELLOW, like=["78"])
    x0, y0, x1, y1 = w * 0.51, h * 0.225, w * 0.97, h * 0.62
    d.rounded_rectangle((x0, y0, x1, y1), radius=int(h * 0.02), fill="#364151")
    for i in range(1, 4):
        d.line((x0, y0 + (y1 - y0) * i / 4, x1, y0 + (y1 - y0) * i / 4), fill="#445061", width=max(1, int(h * 0.004)))
    v, pts = 0.45, []
    for i in range(15):
        v = min(0.88, max(0.12, v + rnd.uniform(-0.16, 0.19)))
        pts.append((x0 + (x1 - x0) * (0.04 + 0.92 * i / 14), y1 - (y1 - y0) * v))
    d.line(pts, fill=CYAN, width=int(h * 0.011), joint="curve")
    d.ellipse((pts[-1][0] - h * 0.013, pts[-1][1] - h * 0.013, pts[-1][0] + h * 0.013, pts[-1][1] + h * 0.013), fill=YELLOW)
    d.rounded_rectangle((x0, h * 0.67, x0 + (x1 - x0) * 0.48, h * 0.94), radius=int(h * 0.03), fill="#c98a52")
    d.rounded_rectangle((x0 + (x1 - x0) * 0.52, h * 0.67, x1, h * 0.94), radius=int(h * 0.03), fill="#4a7f86")
    K.text_fit(d, (x0 + (x1 - x0) * 0.06, h * 0.74, x0 + (x1 - x0) * 0.42, h * 0.87), "SAT", "BarlowCondensed-Bold", "#f0e7d6")
    K.text_fit(d, (x0 + (x1 - x0) * 0.6, h * 0.74, x0 + (x1 - x0) * 0.92, h * 0.87), "AL", "BarlowCondensed-Bold", "#f0e7d6")


def trade_kiosk(k):
    """Trade terminal for the kiosk frame: screen and keys, a funnel that sends
    stones up a tube, a roller hatch where goods arrive, a tray for the money."""
    w, d = 1.86, 0.5
    # body
    k.rbox("navy", (w, 0.14, d - 0.02), (0, 0.2, d / 2 - 0.02), r=0.05, bevel=0.012)
    k.rbox("cream", (w, 0.86, d), (0, 0.69, d / 2), r=0.09, bevel=0.018, segs=3)
    k.rbox("orange", (w + 0.03, 0.05, d + 0.06), (0, 1.125, d / 2 + 0.01), r=0.1, bevel=0.016, segs=3)
    # hatch with a rolling shutter: bought goods come out here
    k.rbox("charcoal", (0.92, 0.6, 0.03), (-0.34, 0.68, d + 0.002), r=0.07, axis="z", bevel=0.01)
    k.rbox("gasket", (0.8, 0.48, 0.02), (-0.34, 0.68, d + 0.014), r=0.045, axis="z", bevel=0.004)
    for i in range(7):
        k.rbox("navy_soft", (0.77, 0.056, 0.016), (-0.34, 0.49 + i * 0.0635, d + 0.024), r=0.012, axis="z", bevel=0.005)
    k.rbox("orange", (0.24, 0.032, 0.034), (-0.34, 0.492, d + 0.04), r=0.013, axis="z", bevel=0.007)
    k.decal(k.sheet.draw(780, 36, K.hazard(n=22)), (0.78, 0.036), (-0.34, 0.4145, d + 0.0172), Z, Y, "charcoal")
    k.decal(k.sheet.draw(230, 56, K.stencil("TESLİMAT")), (0.24, 0.058), (-0.34, 1.035, d), Z, Y, "cream")
    # right column: money tray, slot and dials
    k.rbox("navy", (0.5, 0.62, 0.024), (0.56, 0.69, d + 0.004), r=0.06, axis="z", bevel=0.009)
    k.rbox("brass", (0.2, 0.022, 0.016), (0.56, 0.9, d + 0.02), r=0.008, axis="z", bevel=0.004)
    k.rbox("gasket", (0.15, 0.007, 0.018), (0.56, 0.9, d + 0.0215), r=0.003, axis="z", bevel=0.0)
    k.decal(k.sheet.draw(120, 120, zerre_mark), (0.066, 0.066), (0.56, 0.951, d + 0.016), Z, Y, "navy")
    with k.at((0.56, 0.52, d + 0.012)):
        k.tub("brass", (0.3, 0.075, 0.13), 0.008, 0.05, (0, -0.03, 0.07), taper=0.02, bevel=0.003)
        rnd = random.Random(3)
        for i in range(9):
            k.blob("alien_violet" if i % 3 else "glow_cyan", (0.034, 0.02, 0.022), (rnd.uniform(-0.09, 0.09), -0.008 + 0.006 * (i % 3), 0.07 + rnd.uniform(-0.03, 0.03)),
                   0.9, 0.9, 6, 4, rot=ry(rnd.uniform(0, 180)) @ rz(rnd.uniform(-20, 20)))
    knob(k, (0.42, 0.7, d + 0.016), Z, 0.026, 0.022, "cream", "orange")
    knob(k, (0.52, 0.7, d + 0.016), Z, 0.026, 0.022, "cream", "orange")
    button(k, (0.62, 0.7, d + 0.016), Z, 0.017, "glow_yellow", 0.01)
    button(k, (0.7, 0.7, d + 0.016), Z, 0.017, "glow_cyan", 0.01)
    k.decal(k.sheet.draw(300, 60, glyphs("zuva ba zerru", CREAM)), (0.32, 0.064), (0.56, 0.785, d + 0.016), Z, Y, "navy")
    # sloped key desk
    k.prism("cream", K.fillet([(-0.02, 1.145, 0), (-0.02, 1.34, 0.03), (-0.2, 1.3, 0.05), (-(d - 0.02), 1.175, 0.02), (-(d - 0.02), 1.145, 0)]), -0.86, 0.86, "x", (0, 0, 0), 0.01, 2, name="Desk")
    nrm = Vector((0, 0.9095, 0.4157)).normalized()       # desk slope between (z .2, y 1.3) and (z .48, y 1.175)
    up = Vector((0, 0.4157, -0.9095)).normalized()

    def on_desk(x, t):                                   # t: 0 near, 1 far
        return Vector((x, 1.186 + 0.106 * t, 0.455 - 0.235 * t))
    m = Matrix((X, tuple(nrm), tuple(Vector(X).cross(nrm)))).transposed().to_4x4()
    for r_ in range(3):
        for c in range(9):
            kind = "orange" if (r_, c) in ((0, 8), (1, 8)) else "navy" if c in (0, 4) else "cream_soft"
            p = on_desk(-0.62 + c * 0.066, 0.16 + r_ * 0.26)
            k.prism(kind, K.rr_pts(0.05, 0.044, 0.011, 3), -0.002, 0.016, "y", (0, 0, 0), 0.004, 2, name="Key")
            _place_last(k, p, m)
    # a big friendly dial and a lever on the right of the keys
    p = on_desk(0.22, 0.5)
    knob(k, p, nrm, 0.052, 0.036, "orange", "cream")
    k.decal(k.sheet.draw(170, 170, ring_ticks), (0.16, 0.16), p, nrm, up, "cream")
    for i in range(4):
        q = on_desk(0.4 + i * 0.075, 0.5)
        k.box("charcoal", (0.018, 0.003, 0.15), q + nrm * 0.001, 0.001, 1, rot=m)
        s_ = on_desk(0.4 + i * 0.075, 0.25 + 0.17 * ((i * 2) % 4))
        k.box("cream_soft" if i != 1 else "orange", (0.04, 0.022, 0.026), s_ + nrm * 0.011, 0.005, 2, rot=m)
    k.decal(k.sheet.draw(280, 40, glyphs("timu tolu vire nema", INK)), (0.3, 0.043), on_desk(0.51, 0.93), nrm, up, "cream")
    # screen hood leaning back
    with k.at((0, 1.28, 0.2), pitch=-9):
        k.rbox("cream", (1.62, 0.72, 0.16), (0, 0.42, -0.05), r=0.1, axis="z", bevel=0.02, segs=3)
        k.rbox("charcoal", (1.42, 0.58, 0.03), (0, 0.42, 0.028), r=0.06, axis="z", bevel=0.009)
        k.decal(k.sheet.draw(1180, 460, kiosk_screen), (1.32, 0.5), (0, 0.42, 0.043), Z, Y, "screen", r=0.03)
        for sx in (-1, 1):
            k.rbox("orange", (0.05, 0.5, 0.18), (sx * 0.8, 0.42, -0.045), r=0.02, axis="x", bevel=0.012)
        k.cyl("glow_cyan", 0.011, 0.01, 0.008, (0.66, 0.095, 0.033), Z, 18, 0.002)
        k.decal(k.sheet.draw(260, 48, K.stencil("TİCARET TERMİNALİ")), (0.27, 0.05), (-0.56, 0.098, 0.031), Z, Y, "cream")
    # funnel on the roof and the glass send tube into the wall
    k.lathe("steel_soft", [(0.06, 0), (0.07, 0.06, 0.03), (0.2, 0.17, 0.02), (0.212, 0.175, 0.004), (0.2, 0.18, 0.004), (0.055, 0.06)], (0.46, 2.12, 0.21), Y, 40, name="Funnel")
    k.torus("orange", 0.205, 0.017, (0.46, 2.296, 0.21), Y, 40, 10)
    k.cyl("charcoal", 0.085, 0.085, 0.06, (0.46, 2.1, 0.21), Y, 28, 0.008)
    k.tube("tint_glass", [(-0.5, 2.02, 0.16), (-0.5, 2.26, 0.17), (-0.47, 2.43, 0.12), (-0.44, 2.47, 0.0)], 0.062, 22, 7)
    for p, n in (((-0.5, 2.07, 0.16), Y), ((-0.497, 2.27, 0.168), (0.05, 1, 0)), ((-0.447, 2.46, 0.03), (0.1, 0.3, -1))):
        k.torus("orange", 0.066, 0.011, p, n, 28, 8)
    k.blob("cream", (0.085, 0.15, 0.085), (-0.5, 2.17, 0.167), 0.5, 1.0, 22, 12)
    k.torus("navy", 0.041, 0.006, (-0.5, 2.17, 0.167), Y, 24, 6)
    k.rbox("cream", (0.62, 0.07, 0.24), (0.0, 2.055, 0.14), r=0.03, bevel=0.012)
    k.cyl("glow_yellow", 0.02, 0.016, 0.03, (0.0, 2.105, 0.17), Y, 20, 0.005)
    # stickers: a trader's sign, the ship's badge
    k.decal(k.sheet.draw(200, 150, trader_sticker), (0.145, 0.109), (0.215, 0.80, d), Z, (-0.12, 1, 0), "cream")
    k.decal(k.sheet.draw(120, 120, K.eclipse(INK)), (0.09, 0.09), (0.22, 1.04, d), Z, Y, "cream")


def _place_last(k, p, m):
    """Moves the newest part (built at the frame origin) to p with rotation m."""
    o = k.parts[-1]
    f = K.S @ k.stack[-1]
    o.data.transform(f @ Matrix.Translation(Vector(p)) @ m @ f.inverted())


def ring_ticks(d, w, h, im):
    for i in range(13):
        a = math.radians(140 + 260 * i / 12)
        r0, r1 = w * (0.4 if i % 3 else 0.37), w * 0.47
        d.line((w / 2 + math.cos(a) * r0, h / 2 + math.sin(a) * r0, w / 2 + math.cos(a) * r1, h / 2 + math.sin(a) * r1), fill=INK if i < 10 else ORANGE, width=int(w * 0.018))


def zerre_mark(d, w, h, im):
    """The visitors' money: one cut splinter in a ring, as the menus print it."""
    lw = int(w * 0.05)
    d.ellipse((lw, lw, w - lw, h - lw), outline=CREAM, width=lw)
    tip, left, right, low_l, low_r, mid = [(w * x, h * y) for x, y in ((0.51, 0.17), (0.32, 0.41), (0.68, 0.36), (0.42, 0.83), (0.61, 0.80), (0.505, 0.44))]
    d.polygon([tip, left, mid], fill="#d9cbe9")
    d.polygon([tip, mid, right], fill="#b9a3dc")
    d.polygon([left, low_l, ((low_l[0] + low_r[0]) / 2, (low_l[1] + low_r[1]) / 2), mid], fill="#c5b2e2")
    d.polygon([mid, ((low_l[0] + low_r[0]) / 2, (low_l[1] + low_r[1]) / 2), low_r, right], fill="#8a6cb4")


def trader_sticker(d, w, h, im):
    d.rounded_rectangle((0, 0, w, h), radius=int(h * 0.18), fill="#8a6cb4")
    d.rounded_rectangle((w * 0.03, h * 0.04, w * 0.97, h * 0.96), radius=int(h * 0.15), outline="#d9cbe9", width=int(h * 0.025))
    K.text_fit(d, (w * 0.12, h * 0.14, w * 0.88, h * 0.56), "zib", "Zuva", "#efe6d2")
    K.text_fit(d, (w * 0.14, h * 0.64, w * 0.86, h * 0.84), "nema vire", "Zuva", "#d9cbe9")


def crate(k, size, body="cream", band="navy", num="07", text="NUMUNE", open_=False, seed=1):
    """Moulded supply case: rounded shell, seated lid, latches, handle wells."""
    w, h, d = size
    r = min(w, d) * 0.16
    lid = h * 0.24
    k.rbox(body, (w - 0.02, h - lid - 0.012, d - 0.02), (0, (h - lid) / 2 + 0.006, 0), r=r, bevel=0.016, segs=3)
    k.rbox(band, (w, 0.03, d), (0, h - lid - 0.014, 0), r=r * 1.05, bevel=0.008)
    k.rbox(body, (w - 0.012, lid - 0.004, d - 0.012), (0, h - lid / 2, 0), r=r, bevel=0.022, segs=3)
    # stacking ribs on the lid and feet
    for sx in (-1, 1):
        k.rbox(band, (0.05, 0.012, d * 0.62), (sx * w * 0.27, h + 0.003, 0), r=0.018, bevel=0.004)
        for sz in (-1, 1):
            k.rbox("rubber", (0.08, 0.02, 0.08), (sx * (w / 2 - r * 0.75), 0.01, sz * (d / 2 - r * 0.75)), r=0.024, bevel=0.005)
    # bumpers on the lower corners
    for sx in (-1, 1):
        for sz in (-1, 1):
            with k.at((sx * (w / 2 - r), 0, sz * (d / 2 - r))):
                a0 = {(1, 1): 0, (-1, 1): 90, (-1, -1): 180, (1, -1): 270}[(sx, sz)]
                arc = [(math.cos(math.radians(a0 + 90 * i / 6)) * (r + 0.008), math.sin(math.radians(a0 + 90 * i / 6)) * (r + 0.008)) for i in range(7)]
                arc2 = [(x * (r - 0.03) / (r + 0.008), y * (r - 0.03) / (r + 0.008)) for x, y in reversed(arc)]
                pts = [(x, -y) for x, y in arc + arc2]                 # prism y-axis outline: v = -z
                k.prism("orange" if body != "orange" else "cream", pts, 0.03, h * 0.36, "y", (0, 0, 0), 0.006, 2, name="Bumper")
    # latches and a carrying well
    for sx in (-1, 1):
        k.rbox("orange" if body != "orange" else "navy", (0.055, 0.085, 0.022), (sx * w * 0.28, h - lid - 0.012, d / 2 - 0.004), r=0.012, axis="z", bevel=0.005)
        k.box("steel_soft", (0.03, 0.014, 0.012), (sx * w * 0.28, h - lid - 0.038, d / 2 + 0.008), 0.003, 1, name="Bolt")
        with k.at((sx * (w / 2 - 0.012), h * 0.46, 0), yaw=90 * sx):
            k.rbox("charcoal", (0.17, 0.06, 0.006), (0, 0, 0.004), r=0.028, axis="z", bevel=0.002)
            k.rbox(band, (0.13, 0.018, 0.02), (0, 0.012, 0.01), r=0.008, axis="z", bevel=0.004)
    col = INK if body == "cream" else CREAM
    f = min(1.0, w / 0.6)
    k.decal(k.sheet.draw(260, 120, K.stencil(num, col)), (0.13 * f, 0.06 * f), (-0.075 * f, h * 0.37, d / 2 - 0.0099), Z, Y, body)
    if text:
        k.decal(k.sheet.draw(280, 46, K.stencil(text, col, "BarlowCondensed-SemiBold")), (0.15 * f, 0.025 * f), (0.08 * f, h * 0.37 - 0.018 * f, d / 2 - 0.0099), Z, Y, body)
        k.decal(k.sheet.draw(280, 40, glyphs("zerru ba tolu", col)), (0.15 * f, 0.022 * f), (0.08 * f, h * 0.37 + 0.018 * f, d / 2 - 0.0099), Z, Y, body)


def crate_l(k):
    crate(k, (0.78, 0.5, 0.54), "cream", "navy", "07", "YEDEK PARÇA")


def crate_m(k):
    crate(k, (0.62, 0.4, 0.46), "navy_soft", "navy", "12", "NUMUNE")


def crate_s(k):
    crate(k, (0.46, 0.32, 0.36), "orange", "cream", "3", "KIRILIR")


def cargo_cart(k):
    """Platform trolley with a looped push bar."""
    w, d = 1.02, 0.6
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.wheel((sx * 0.36, 0.09, sz * 0.24), 0.09, 0.05, Z, "orange")
            k.prism("steel_mid", K.fillet([(-0.05, 0.215, 0), (0.05, 0.215, 0), (0.024, 0.075, 0.015), (-0.024, 0.075, 0.015)]), 0.029 * sz - 0.004, 0.029 * sz + 0.004, "z", (sx * 0.36, 0, sz * 0.24), 0.002)
    k.rbox("navy", (w, 0.045, d), (0, 0.235, 0), r=0.08, bevel=0.012, segs=3)
    k.rbox("rubber", (w - 0.08, 0.008, d - 0.08), (0, 0.26, 0), r=0.055, bevel=0.002)
    for i in range(7):
        k.box("charcoal", (0.012, 0.004, d - 0.14), (-0.39 + i * 0.13, 0.265, 0), 0.0015, 1, name="Hidden")
    # push bar
    k.tube("alu", [(-0.47, 0.25, -0.24), (-0.5, 0.6, -0.24), (-0.57, 0.93, -0.235), (-0.585, 0.98, -0.15), (-0.585, 0.985, 0.0), (-0.585, 0.98, 0.15), (-0.57, 0.93, 0.235), (-0.5, 0.6, 0.24), (-0.47, 0.25, 0.24)], 0.0165, 12, 6)
    k.tube("cloth_orange", [(-0.585, 0.984, -0.115), (-0.585, 0.985, 0.0), (-0.585, 0.984, 0.115)], 0.0215, 12, 4)
    k.tube("alu", [(-0.505, 0.6, -0.24), (-0.51, 0.6, 0), (-0.505, 0.6, 0.24)], 0.011, 10, 4)
    k.decal(k.sheet.draw(330, 60, K.stencil("EKLİPS 40 KG", CREAM)), (0.2, 0.036), (0.1, 0.235, d / 2), Z, Y, "navy")
    # ratchet strap end hanging
    k.tube("cloth_orange", [(0.35, 0.262, 0.3), (0.35, 0.235, 0.312), (0.352, 0.16, 0.314), (0.345, 0.09, 0.325)], 0.007, 6, 4)


def bracket(k, x, y, depth, kind="orange"):
    k.prism(kind, K.fillet([(0, 0, 0), (0, -0.2, 0.02), (-0.03, -0.2, 0.02), (-0.045, -0.06, 0.05), (-depth, -0.022, 0.015), (-depth, 0, 0)]), x - 0.012, x + 0.012, "x", (0, y, 0), 0.004, 2, name="Bracket")


def jar_shelf(k):
    """Two wall planks of powder jars, heights and colours never twice in a row."""
    w = 1.5
    labels = jar_labels(k)
    rnd = random.Random(21)
    for row, y in enumerate((1.42, 1.84)):
        k.rbox("wood", (w, 0.036, 0.23), (0, y, 0.118), r=0.02, bevel=0.006)
        for x in (-0.56, 0.0, 0.56):
            bracket(k, x, y - 0.018, 0.2)
        k.box("steel_mid", (w - 0.1, 0.01, 0.01), (0, y + 0.075, 0.215), 0.002)
        for x in (-0.69, -0.23, 0.23, 0.69):
            k.cyl("steel_mid", 0.0045, 0.0045, 0.062, (x, y + 0.048, 0.215), Y, 8, 0.0005)
        x = -0.66
        i = row * 5
        while x < 0.62:
            r = rnd.choice([0.044, 0.052, 0.06, 0.038])
            h = rnd.choice([0.13, 0.17, 0.21, 0.24]) if r > 0.04 else 0.12
            x += r
            if rnd.random() < 0.13:
                x += 0.05
            if x + r > 0.72:
                break
            powder = K.POWDERS[(i * 5 + row) % 8]
            jar(k, (x, y + 0.018, 0.12 + rnd.uniform(-0.02, 0.015)), r, h, powder, rnd.uniform(0.35, 0.75), ["orange", "navy", "cream", "wood"][i % 4], labels[powder])
            x += r + rnd.uniform(0.012, 0.03)
            i += 1
    # a scoop and a hanging funnel under the lower plank
    k.tube("steel_soft", [(-0.3, 1.36, 0.19), (-0.3, 1.31, 0.195)], 0.003, 6, 1)
    k.lathe("copper", [(0.008, 0), (0.012, 0.045, 0.01), (0.055, 0.095, 0.006), (0.05, 0.095)], (-0.3, 1.215, 0.19), Y, 26)
    k.blob("wood", (0.15, 0.03, 0.05), (0.28, 1.3, 0.19), 0.6, 0.9, 20, 10, rot=rz(90))
    k.tube("steel_soft", [(0.28, 1.4, 0.19), (0.28, 1.37, 0.195)], 0.003, 6, 1)


def parts_drawers(k):
    """Wall cabinet of 30 small drawers; a few pulled out."""
    w, h, d = 0.96, 0.86, 0.2
    cy, head = 1.62, 0.034                             # head: room for the motto above the drawers
    top = cy + h / 2 + head
    k.rbox("cream", (w, h + head, d), (0, cy + head / 2, d / 2), r=0.05, axis="z", bevel=0.014, segs=3)
    k.rbox("charcoal", (w - 0.07, h - 0.07, 0.01), (0, cy, d - 0.002), r=0.025, axis="z", bevel=0.002)
    icons = [k.sheet.draw(133, 51, fn) for fn in (part_icon(i) for i in range(6))]
    kinds = ["cream_soft", "cream_soft", "navy_soft", "cream_soft", "orange_soft"]
    n = 0
    for r in range(6):
        for c in range(5):
            x, y = -0.352 + c * 0.176, cy + 0.325 - r * 0.13
            out = {7: 0.06, 18: 0.03, 21: 0.045}.get(n, 0.0)
            kind = kinds[(n * 7 + r) % 5]
            k.rbox(kind, (0.164, 0.118, 0.03 + out), (x, y, d + 0.012 + out / 2), r=0.012, axis="z", bevel=0.004, segs=1)
            k.rbox("charcoal", (0.06, 0.014, 0.014), (x, y - 0.03, d + 0.031 + out), r=0.005, axis="z", bevel=0.002, name="Bolt")
            k.decal(icons[(n * 5 + r) % 6], (0.094, 0.036), (x, y + 0.018, d + 0.027 + out), Z, Y, kind)
            n += 1
    k.decal(k.sheet.draw(380, 50, K.tape("VİDA, SOMUN, PUL, NE OLUR NE OLMAZ", INK, CREAM, 8)), (0.6, 0.04), (0, cy + h / 2 - 0.0075, d + 0.0001), Z, Y, "cream")
    # things on top
    k.rbox("cloth_green", (0.22, 0.09, 0.13), (-0.28, top + 0.045, 0.1), r=0.02, bevel=0.008)
    k.coil("rubber", (0.12, top + 0.03, 0.1), 0.075, 0.009, 3, Y)
    k.lathe("orange", [(0, 0), (0.055, 0, 0.005), (0.055, 0.1, 0.01), (0.02, 0.125, 0.01), (0, 0.125)], (0.33, top, 0.1), Y, 26)


PARTS = ["SOMUN", "VİDA", "PUL", "YAY", "KRİSTAL", "SİGORTA"]


def part_icon(i):
    def fn(d, w, h, im):
        d.rounded_rectangle((0, 0, w, h), radius=int(h * 0.12), fill="#e8e1d2")
        cx, cy, s = w * 0.21, h / 2, h * 0.3
        c = INK
        if i == 0:
            d.regular_polygon((cx, cy, s), 6, fill=c)
            d.ellipse((cx - s * 0.4, cy - s * 0.4, cx + s * 0.4, cy + s * 0.4), fill="#e8e1d2")
        elif i == 1:
            d.rounded_rectangle((cx - s * 0.9, cy - s * 0.5, cx - s * 0.4, cy + s * 0.5), radius=int(s * 0.1), fill=c)
            d.rectangle((cx - s * 0.4, cy - s * 0.22, cx + s, cy + s * 0.22), fill=c)
        elif i == 2:
            d.ellipse((cx - s, cy - s, cx + s, cy + s), outline=c, width=int(s * 0.45))
        elif i == 3:
            d.line([(cx - s, cy + s * 0.5), (cx - s * 0.5, cy - s * 0.6), (cx, cy + s * 0.5), (cx + s * 0.5, cy - s * 0.6), (cx + s, cy + s * 0.5)], fill=c, width=int(s * 0.26))
        elif i == 4:
            d.polygon([(cx, cy - s * 1.15), (cx + s * 0.62, cy - s * 0.35), (cx + s * 0.4, cy + s), (cx - s * 0.4, cy + s), (cx - s * 0.62, cy - s * 0.35)], fill=ORANGE)
        else:
            d.rounded_rectangle((cx - s, cy - s * 0.35, cx + s, cy + s * 0.35), radius=int(s * 0.3), fill=ORANGE)
        K.text_fit(d, (w * 0.41, h * 0.22, w * 0.93, h * 0.78), PARTS[i], "BarlowCondensed-Bold", INK, "lm", like=PARTS)
    return fn


def gas_bottles(k):
    """Two bottles chained into a small wheeled rack."""
    k.rbox("navy", (0.62, 0.04, 0.34), (0, 0.05, 0), r=0.05, bevel=0.01)
    for sx in (-1, 1):
        k.wheel((sx * 0.3, 0.07, -0.16), 0.07, 0.04, X, "cream")
    k.tube("steel_mid", [(-0.28, 0.06, -0.15), (-0.28, 0.9, -0.15), (-0.26, 1.02, -0.17), (0, 1.05, -0.18), (0.26, 1.02, -0.17), (0.28, 0.9, -0.15), (0.28, 0.06, -0.15)], 0.014, 10, 6)
    k.tube("steel_mid", [(-0.28, 0.55, -0.15), (0.28, 0.55, -0.15)], 0.011, 8, 1)
    for x, r, h, kind, band in ((-0.14, 0.115, 1.12, "orange", "cream"), (0.14, 0.115, 0.86, "cloth_green", "cream")):
        k.lathe(kind, [(0, 0.07), (r, 0.07, 0.025), (r, h - 0.14, 0.09), (0.035, h, 0.02), (0.035, h + 0.02)], (x, 0, 0.0), Y, 34, name="Bottle", k=6)
        for y in (0.2, 0.26):
            k.torus(band, r + 0.0006, 0.006, (x, y, 0), Y, 34, 6)
        k.cyl("brass", 0.02, 0.018, 0.06, (x, h + 0.045, 0), Y, 14, 0.003)
        k.cyl("brass", 0.013, 0.013, 0.07, (x, h + 0.05, 0.035), Z, 12, 0.002)
        k.torus("socket", 0.032, 0.007, (x, h + 0.085, 0), Y, 22, 8)
        k.cyl("cream", 0.032, 0.032, 0.02, (x + 0.036, h + 0.06, 0.055), (0.2, 0.1, 1), 24, 0.004)
        k.decal(k.sheet.draw(90, 90, K.gauge(0.62 if x < 0 else 0.3)), (0.054, 0.054), Vector((x + 0.036, h + 0.06, 0.055)) + Vector((0.2, 0.1, 1)).normalized() * 0.01, (0.2, 0.1, 1), Y, "cream", r=0.0269)
    loop = [(-0.14 - 0.1155 * math.sin(a), 0.1155 * math.cos(a)) for a in (math.pi * i / 16 for i in range(17))]
    loop += [(0.14 + 0.1155 * math.sin(a), -0.1155 * math.cos(a)) for a in (math.pi * i / 16 for i in range(17))]
    k.strap("navy", loop, 0.53, 0.565, 0.0035)
    k.rbox("orange", (0.05, 0.048, 0.014), (0.0, 0.5475, 0.1215), r=0.01, axis="z", bevel=0.004)
    k.cable([(-0.14, 1.17, 0.075), (-0.12, 1.0, 0.17), (0.0, 0.72, 0.19), (0.13, 0.8, 0.17), (0.14, 0.91, 0.075)], 0.0095, "rubber")
    k.coil("rubber", (0.0, 0.95, -0.12), 0.11, 0.0095, 3, Z)
    k.wrap(k.sheet.draw(200, 130, K.stencil("Ar", CREAM)), (0.12, 0.078), 0.115, (-0.14, 0.42, 0), Y, (-0.25, 0, 1), "orange")
    k.wrap(k.sheet.draw(200, 130, K.stencil("CO2", CREAM)), (0.12, 0.078), 0.115, (0.14, 0.42, 0), Y, (0.25, 0, 1), "cloth_green")


def cable_reel(k):
    """Wheeled reel with orange hose."""
    for sx in (-1, 1):
        k.prism("navy", K.fillet([(-0.2, 0, 0.02), (0.2, 0, 0.02), (0.06, 0.38, 0.05), (-0.06, 0.38, 0.05)]), sx * 0.17 - 0.011, sx * 0.17 + 0.011, "x", (0, 0, 0), 0.004, 2, name="Side")
        k.lathe("cream", [(0, 0), (0.05, 0, 0.004), (0.2, 0.006, 0.01), (0.212, 0.012, 0.005), (0.2, 0.02, 0.005), (0, 0.02)], (sx * 0.135, 0.3, 0), (sx, 0, 0), 38, name="Flange")
        for i in range(5):
            a = math.tau * i / 5
            k.cyl("charcoal", 0.028, 0.028, 0.004, (sx * 0.1562, 0.3 + math.sin(a) * 0.12, math.cos(a) * 0.12), X, 18, 0.001, 1)
    k.cyl("charcoal", 0.07, 0.07, 0.27, (0, 0.3, 0), X, 24, 0.002)
    for layer in range(2):
        n = 9 - layer
        pts = []
        for i in range(n * 22):
            a = math.tau * i / 22
            r = 0.103 + layer * 0.026
            pts.append((-0.112 + layer * 0.013 + 0.026 * i / 22 * (0.224 / (0.026 * n)), 0.3 + r * math.sin(a), r * math.cos(a)))
        k.tube("cloth_orange", pts, 0.0132, 7, 1, smooth=False)
    k.tube("cloth_orange", [(0.09, 0.3, 0.13), (0.09, 0.12, 0.16), (0.1, 0.016, 0.25), (0.02, 0.014, 0.36), (-0.1, 0.014, 0.38)], 0.0132, 8, 6)
    k.lathe("brass", [(0.013, 0), (0.017, 0.005, 0.003), (0.017, 0.035, 0.003), (0.01, 0.05)], (-0.1, 0.0175, 0.38), (-1, 0, 0.1), 14)
    k.tube("steel_soft", [(0.185, 0.3, 0), (0.215, 0.3, 0), (0.22, 0.36, 0.05)], 0.009, 8, 4)
    k.cyl("wood", 0.017, 0.015, 0.08, (0.265, 0.36, 0.05), X, 14, 0.004)
    k.tube("steel_mid", [(-0.17, 0.4, 0), (-0.17, 0.58, 0), (-0.1, 0.62, 0), (0.1, 0.62, 0), (0.17, 0.58, 0), (0.17, 0.4, 0)], 0.011, 10, 5)


def ladder(k):
    """Folding ladder hung on two wall hooks (seen from the front, lying on its side)."""
    y0 = 2.25
    for dy in (0.0, 0.42):
        k.rbox("alu", (2.3, 0.05, 0.028), (0, y0 + dy, 0.055), r=0.012, axis="x", bevel=0.004)
    for i in range(7):
        k.cyl("orange", 0.014, 0.014, 0.4, (-0.96 + i * 0.32, y0 + 0.21, 0.055), Y, 12, 0.002)
    for sx in (-1, 1):
        for dy in (0.0, 0.42):
            k.rbox("rubber", (0.05, 0.062, 0.036), (sx * 1.14, y0 + dy, 0.055), r=0.012, axis="x", bevel=0.005)
        k.tube("steel_mid", [(sx * 0.66, y0 - 0.0, 0.0), (sx * 0.66, y0 - 0.05, 0.03), (sx * 0.66, y0 - 0.05, 0.085), (sx * 0.66, y0 + 0.02, 0.1)], 0.009, 8, 5)


# ==========================================================================================
# props_right
# ==========================================================================================

SHELF_YS = (0.42, 0.86, 1.3, 1.74)        # top faces of the sample shelves; game code puts stones on them
SHELF_W, SHELF_D = 1.24, 0.42


def sample_shelf(k, variant=0):
    """Open rack: steel posts with soft orange shelves. The middle levels stay
    free for the player's stones, bins below, jars and boxes on top."""
    w, d = SHELF_W, SHELF_D
    for sx in (-1, 1):
        for z in (0.035, d - 0.035):
            k.rbox("slate", (0.05, 1.98, 0.05), (sx * (w / 2 - 0.03), 0.99, z), r=0.015, bevel=0.006)
            k.rbox("rubber", (0.07, 0.02, 0.07), (sx * (w / 2 - 0.03), 0.01, z), r=0.018, bevel=0.004)
        k.box("slate", (0.022, 0.03, d - 0.08), (sx * (w / 2 - 0.03), 0.16, d / 2), 0.004)
        k.box("slate", (0.022, 0.03, d - 0.08), (sx * (w / 2 - 0.03), 1.9, d / 2), 0.004)
    # cross brace at the back
    for s in (-1, 1):
        k.tube("steel_mid", [(-s * (w / 2 - 0.05), 0.5, 0.02), (s * (w / 2 - 0.05), 1.65, 0.02)], 0.006, 6, 1)
    for i, y in enumerate(SHELF_YS):
        k.rbox("orange", (w - 0.02, 0.036, d), (0, y - 0.018, d / 2), r=0.03, bevel=0.007)
        k.rbox("felt", (w - 0.13, 0.004, d - 0.07), (0, y + 0.0005, d / 2), r=0.02, bevel=0.0012)
        k.rbox("cream", (w - 0.2, 0.034, 0.008), (0, y - 0.018, d + 0.001), r=0.01, axis="z", bevel=0.002)
        rows = [["AMETİST", "KUVARS", "SİTRİN"], ["LAPİS", "YAKUT", "TURKUAZ"], ["MALAHİT", "PEMBE", "KARIŞIK"], ["TOZ", "ESKİ KAYIT", "?"]]
        tags = rows[(i + variant) % 4]
        for j, t in enumerate(tags):
            k.decal(k.sheet.draw(190, 40, K.stencil(t, INK, "BarlowCondensed-SemiBold", sum(rows, []))), (0.13, 0.0274), (-0.34 + j * 0.34, y - 0.018, d + 0.005), Z, Y, "cream")
    # bottom: tilted open bins
    for j, kind in enumerate(("navy_soft", "cream", "navy_soft") if variant == 0 else ("cream", "orange_soft", "cream")):
        with k.at((-0.38 + j * 0.38, 0.05, d / 2 + 0.02), pitch=9):
            k.tub(kind, (0.35, 0.26, 0.36), 0.014, 0.04, (0, 0, 0), taper=0.025, bevel=0.005)
            k.rbox("charcoal", (0.12, 0.03, 0.008), (0, 0.19, 0.181), r=0.012, axis="z", bevel=0.002)
            rnd = random.Random(j + variant * 10)
            for q in range(7):
                r = rnd.uniform(0.05, 0.075)
                rock(k, (rnd.uniform(-0.1, 0.1), 0.17 + rnd.uniform(-0.03, 0.03), rnd.uniform(-0.1, 0.1)), r, q + j * 9)
    top = SHELF_YS[3]
    labels = jar_labels(k) if variant == 0 else None
    if variant == 0:
        x = -0.5
        for i, (r, h) in enumerate(((0.055, 0.2), (0.045, 0.15), (0.06, 0.17), (0.045, 0.22), (0.05, 0.14))):
            powder = K.POWDERS[(i * 3 + 2) % 8]
            jar(k, (x + r, top + 0.003, 0.2 + 0.03 * (i % 2)), r, h, powder, 0.5 + 0.08 * (i % 3), ["cream", "orange", "navy"][i % 3], labels[powder])
            x += 2 * r + 0.02
        k.rbox("wood", (0.3, 0.16, 0.24), (0.38, top + 0.083, 0.21), r=0.02, bevel=0.006)
        k.decal(k.sheet.draw(200, 90, K.stencil("CAM", CREAM)), (0.12, 0.054), (0.38, top + 0.083, 0.33), Z, Y, "wood")
    else:
        for i, (kind, ww, hh) in enumerate((("cloth_navy", 0.055, 0.24), ("cloth_orange", 0.05, 0.225), ("cloth_cream", 0.06, 0.24), ("cloth_green", 0.045, 0.21), ("cloth_navy", 0.055, 0.235))):
            x = -0.5 + i * 0.066
            k.rbox(kind, (ww, hh, 0.19), (x, top + hh / 2 + 0.002, 0.2), r=0.008, axis="y", bevel=0.004, segs=1)
            k.decal(k.sheet.draw(40, 90, spine(i)), (ww * 0.62, 0.085), (x, top + hh * 0.62, 0.295), Z, Y, kind)
        k.rbox("cloth_orange", (0.05, 0.23, 0.19), (-0.13, top + 0.106, 0.2), r=0.008, axis="y", bevel=0.004, segs=1)
        plant_pot(k, (0.13, top, 0.2), 0.07, "terracotta", 5)
        k.rbox("navy_soft", (0.26, 0.13, 0.22), (0.42, top + 0.067, 0.21), r=0.03, bevel=0.008)
        k.rbox("cream", (0.268, 0.03, 0.228), (0.42, top + 0.135, 0.21), r=0.032, bevel=0.006)


SPINES = ["KAYALAR", "KUŞAK", "TAMİR", "KRİSTAL", "GÖKYÜZÜ", "ŞİİR", "SES", "BİTKİ"]


def spine(i):
    """Back of a book: two bands and the title, read from below."""
    def fn(d, w, h, im):
        for y in (0.07, 0.90):
            d.rectangle((0, h * y, w, h * (y + 0.03)), fill=YELLOW if i % 2 else CREAM)
        side = Image.new("RGBA", (int(h * 0.74), w), (0, 0, 0, 0))
        K.text_fit(ImageDraw.Draw(side), (0, w * 0.2, side.width, w * 0.8), SPINES[i % len(SPINES)], "BarlowCondensed-Bold", CREAM, like=SPINES)
        side = side.rotate(90, expand=True)
        im.alpha_composite(side, (0, int(h * 0.13)))
    return fn


def rock(k, p, r, seed, kind="stone_grey"):
    """Rough little boulder (uncracked ore)."""
    rnd = random.Random(seed)
    cuts = [(Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized(), rnd.uniform(0.72, 0.95)) for _ in range(9)]

    def fn(co):
        v = Vector((co.x / r, co.y / r, co.z / r))
        for n, dd in cuts:
            t = v.dot(n)
            if t > dd:
                v -= n * (t - dd) * 0.85
        return v * r
    k.blob(["stone_grey", "stone_sand", "stone_blue", "stone_rust"][seed % 4], (2 * r, 1.8 * r, 1.9 * r), p, 1, 1, 14, 9, fn=fn, name="Ore", tint=rnd.uniform(0.9, 1.05))


K.W.KINDS.update({
    "stone_grey": {"c": "84868b", "r": 0.92}, "stone_sand": {"c": "c4a06f", "r": 0.92},
    "stone_blue": {"c": "566a85", "r": 0.9}, "stone_rust": {"c": "7a5550", "r": 0.9},
})


def ore_bin(k):
    """Open ore tub on skids; the game fills it with real uncracked geodes."""
    w, d, h = 1.04, 0.7, 0.5
    for sx in (-1, 1):
        k.rbox("rubber", (0.1, 0.05, d * 0.92), (sx * 0.34, 0.025, 0), r=0.02, axis="z", bevel=0.008)
    k.tub("navy_soft", (w, h - 0.05, d), 0.03, 0.12, (0, 0.05, 0), taper=0.07, floor=0.04, bevel=0.009)
    k.tub("orange", (w + 0.05, 0.05, d + 0.05), 0.062, 0.14, (0, h - 0.045, 0), bevel=0.011, floor=0.0)
    for sx in (-1, 1):
        k.handle("orange", (sx * (w / 2 - 0.02), 0.33, -0.12), (sx * (w / 2 - 0.02), 0.33, 0.12), (sx * 0.06, 0.01, 0), 0.013)
    lean = (0, -0.07, h - 0.05)                 # the front wall leans out toward the rim
    z = d / 2 - 0.07 * (h - 0.27) / (h - 0.05)
    k.decal(k.sheet.draw(420, 120, K.stencil("CEVHER", CREAM)), (0.42, 0.12), (-0.13, 0.27, z), lean, Y, "navy_soft")
    k.decal(k.sheet.draw(130, 130, K.eclipse(CREAM)), (0.12, 0.12), (0.26, 0.27, z), lean, Y, "navy_soft")


def card(k, x, y, z, *lines, w=0.19, h=0.056, yaw=0.0):
    """A folded paper card with a few written words, standing before a find."""
    with k.at((x, y, z), yaw=yaw):
        k.prism("paper", [(0.018, 0.0), (0.0, h), (-0.018, 0.0), (-0.0155, 0.0), (0.0, h - 0.008), (0.0155, 0.0)], -w / 2, w / 2, "x", (0, 0, 0), 0.0, name="Card")

        def art(d, a, b, im):
            d.rectangle((0, 0, a, b), fill="#ece4d3")
            K.hand(d, (a * 0.05, b * 0.05, a * 0.96, b * 0.95), lines, seed=len(lines[0]))
        k.decal(k.sheet.draw(int(w * 1500), int(h * 1500), art), (w - 0.006, h - 0.006), (0, h / 2, 0.009), (0, 0.018, h), (0, h, -0.018), "paper", lift=0.0006)


def plant_pot(k, p, r, kind="terracotta", seed=1, leaves=11, size=1.0, leaf="leaf"):
    rnd = random.Random(seed)
    with k.at(p):
        k.lathe(kind, [(0, 0), (r * 0.72, 0, r * 0.08), (r, r * 1.5, r * 0.05), (r * 1.08, r * 1.52, r * 0.04), (r * 1.08, r * 1.78, r * 0.05), (r * 0.94, r * 1.78, r * 0.03), (r * 0.9, r * 1.55), (0, r * 1.55)], (0, 0, 0), Y, 28, name="Pot")
        k.lathe("soil", [(0, r * 1.6), (r * 0.93, r * 1.58)], (0, 0, 0), Y, 20, k=1)
        for i in range(leaves):
            a = i * 2.4 + rnd.uniform(-0.3, 0.3)
            e = rnd.uniform(0.5, 1.5)
            dr = Vector((math.cos(a), e * 1.25, math.sin(a)))
            k.leaf(rnd.choice([leaf, leaf + "_light", leaf + "_dark"]), (math.cos(a) * r * 0.2, r * 1.55, math.sin(a) * r * 0.2), dr, r * rnd.uniform(1.9, 3.3) * size, r * rnd.uniform(0.6, 0.85) * size, rnd.uniform(0.5, 1.25), 5)


def hydro_planter(k):
    """Two-tier water garden: herbs above, big leaves below, a soft grow light."""
    w, d = 1.15, 0.44
    for sx in (-1, 1):
        k.rbox("cream", (0.07, 1.68, d), (sx * (w / 2 - 0.035), 0.86, d / 2), r=0.03, axis="x", bevel=0.014, segs=3)
        k.rbox("cloth_green", (0.074, 0.12, d + 0.004), (sx * (w / 2 - 0.035), 1.22, d / 2), r=0.01, axis="x", bevel=0.003)
        k.rbox("rubber", (0.09, 0.03, d + 0.02), (sx * (w / 2 - 0.035), 0.015, d / 2), r=0.012, axis="y", bevel=0.006)
    k.rbox("cream", (w, 0.09, d + 0.02), (0, 1.7, d / 2), r=0.05, axis="y", bevel=0.018, segs=3)
    k.box("glow_warm", (w - 0.24, 0.01, 0.14), (0, 1.652, d / 2 + 0.02), 0.003)
    rnd = random.Random(8)
    for y, h in ((0.3, 0.2), (1.0, 0.17)):
        k.tub("cream", (w - 0.12, h, d - 0.02), 0.022, 0.06, (0, y, d / 2), taper=0.015, bevel=0.006)
        k.rbox("cloth_green", (w - 0.1, 0.022, d), (0, y + h * 0.42, d / 2), r=0.06, bevel=0.005)
        k.rbox("soil", (w - 0.18, 0.02, d - 0.08), (0, y + h - 0.03, d / 2), r=0.04, bevel=0.004)
        if y < 0.5:
            k.box("glow_warm", (w - 0.24, 0.008, 0.1), (0, 0.996, d / 2 + 0.05), 0.002)
    # lower tier: three leafy heads
    for i in range(4):
        cx = -0.39 + i * 0.26
        for j in range(15):
            a = j * 2.4 + i
            e = 0.35 + 1.7 * (j / 14)
            k.leaf(rnd.choice(["leaf", "leaf_light", "leaf_light", "leaf_dark"]), (cx + math.cos(a) * 0.015, 0.47, d / 2 + math.sin(a) * 0.015), (math.cos(a), e, math.sin(a)),
                   rnd.uniform(0.14, 0.21), rnd.uniform(0.07, 0.1), rnd.uniform(0.7, 1.3), 5, 0.3)
    # upper tier: tall blades, herbs and a trailing vine
    for i in range(16):
        x = -0.44 + 0.055 * i + rnd.uniform(-0.01, 0.01)
        tall = i % 4 == 1
        for j in range(5):
            a = j * 2.4 + i * 1.3
            k.leaf("leaf_dark" if tall else rnd.choice(["leaf", "leaf_light"]), (x, 1.145, d / 2 + rnd.uniform(-0.08, 0.08)), (math.cos(a) * 0.45, 1.6 if tall else 1.0, math.sin(a) * 0.45),
                   rnd.uniform(0.24, 0.36) if tall else rnd.uniform(0.1, 0.17), 0.026 if tall else 0.045, 0.35 if tall else 0.7, 5)
    for vx, vl in ((-0.36, 0.42), (0.1, 0.3), (0.42, 0.5)):
        pts = [(vx, 1.15, d - 0.04), (vx + 0.01, 1.17, d + 0.01), (vx + 0.015, 1.1, d + 0.03)] + [(vx + 0.015 + 0.02 * math.sin(i * 1.7), 1.1 - vl * i / 5, d + 0.03 + 0.012 * math.cos(i * 2.1)) for i in range(1, 6)]
        k.tube("leaf_dark", pts, 0.0034, 5, 3)
        for i in range(9):
            t = i / 8
            s = 1 if i % 2 else -1
            k.leaf(rnd.choice(["leaf", "leaf_light"]), (vx + 0.015 + 0.02 * math.sin(t * 5 * 1.7), 1.12 - vl * t, d + 0.034), (s * 0.9, 0.15, 0.6), 0.06, 0.042, 1.0, 4)
    k.cable([(w / 2 - 0.1, 0.36, 0.03), (w / 2 - 0.07, 0.62, 0.015), (w / 2 - 0.1, 0.9, 0.012), (w / 2 - 0.08, 1.05, 0.03)], 0.011, "cloth_green")
    k.decal(k.sheet.draw(300, 70, K.stencil("SU İÇTİ: PZT / PER", "#6d7f63")), (0.24, 0.056), (-0.3, 1.7, d + 0.0102), Z, Y, "cream")
    k.cyl("cream_soft", 0.036, 0.036, 0.014, (0.4, 1.7, d + 0.012), Z, 24, 0.004)
    k.decal(k.sheet.draw(90, 90, K.gauge(0.7, "#6d7f63")), (0.06, 0.06), (0.4, 1.7, d + 0.0192), Z, Y, "cream", r=0.0299)


def research_screen(d, w, h, im):
    """Crystal cross-section, a spectrum and a few readings."""
    rnd = random.Random(31)
    d.rectangle((0, 0, w, h), fill=SLATE)
    cx, cy, r = w * 0.27, h * 0.5, h * 0.34
    for i, rr in enumerate((1.0, 0.78, 0.55, 0.3)):
        pts = [(cx + math.cos(a) * r * rr * (1 + 0.06 * math.sin(3 * a + i)), cy + math.sin(a) * r * rr * (1 + 0.05 * math.cos(5 * a + i))) for a in [math.tau * j / 60 for j in range(61)]]
        d.line(pts, fill=CYAN if i % 2 == 0 else "#5d8f98", width=int(h * 0.009), joint="curve")
    d.line((cx - r * 1.15, cy, cx + r * 1.15, cy), fill="#5b6675", width=int(h * 0.005))
    d.line((cx, cy - r * 1.15, cx, cy + r * 1.15), fill="#5b6675", width=int(h * 0.005))
    K.stone(im, (cx - r * 0.42, cy - r * 0.42, cx + r * 0.42, cy + r * 0.42), "ametist")
    x0, x1 = w * 0.55, w * 0.95
    n = 26
    for i in range(n):
        v = 0.08 + 0.9 * math.exp(-((i - 7) / 2.4) ** 2) * 0.7 + 0.75 * math.exp(-((i - 17) / 1.5) ** 2) + rnd.uniform(0, 0.08)
        x = x0 + (x1 - x0) * i / n
        d.rectangle((x, h * 0.5 - h * 0.34 * min(1.0, v), x + (x1 - x0) / n * 0.6, h * 0.5), fill=YELLOW if 14 < i < 20 else CYAN)
    d.line((x0, h * 0.515, x1, h * 0.515), fill="#5b6675", width=int(h * 0.006))
    names = ["SERTLİK", "PARLAKLIK", "YOĞUNLUK"]
    xb = x0 + (x1 - x0) * 0.42
    for i, name in enumerate(names):
        y = h * (0.6 + i * 0.105)
        K.text_fit(d, (x0, y, xb - w * 0.02, y + h * 0.07), name, "BarlowCondensed-SemiBold", "#c3cad2", "lm", like=names)
        d.rounded_rectangle((xb, y + h * 0.014, x1, y + h * 0.058), radius=int(h * 0.02), fill="#3f4a59")
        d.rounded_rectangle((xb, y + h * 0.014, xb + (x1 - xb) * [0.72, 0.4, 0.55][i], y + h * 0.058), radius=int(h * 0.02), fill=[CYAN, YELLOW, "#a58bd0"][i])


def research_console(k):
    """Research desk: a curved control bench, two screens on arms and the reader
    cradle where a stone is studied."""
    w, d = 1.36, 0.72
    for sx in (-1, 1):
        k.prism("cream", K.fillet([(-0.06, 0, 0.02), (-0.62, 0, 0.02), (-0.56, 0.7, 0.08), (-0.06, 0.7, 0.03)]), sx * 0.58 - 0.035, sx * 0.58 + 0.035, "x", (0, 0, 0), 0.012, 3, name="Side")
        k.rbox("rubber", (0.09, 0.02, 0.6), (sx * 0.58, 0.01, 0.34), r=0.02, bevel=0.005)
    k.rbox("navy", (1.1, 0.42, 0.03), (0, 0.42, 0.12), r=0.04, axis="z", bevel=0.007)
    k.prism("cream", K.fillet([(0.0, 0.7, 0), (0.0, 0.8, 0.02), (-0.36, 0.8, 0.12), (-(d + 0.02), 0.742, 0.03), (-(d + 0.02), 0.7, 0.02)]), -w / 2, w / 2, "x", (0, 0, 0), 0.014, 3, name="Top")
    k.prism("orange", K.fillet([(-0.02, 0.688, 0), (-0.02, 0.702, 0), (-(d + 0.002), 0.702, 0.0), (-(d + 0.002), 0.688, 0)]), -w / 2 + 0.03, w / 2 - 0.03, "x", (0, 0, 0), 0.004, 2, name="Trim")
    n = Vector((0, 0.38, 0.058)).normalized()
    m = Matrix((X, tuple(n), tuple(Vector(X).cross(n)))).transposed().to_4x4()

    def on(x, t):
        return Vector((x, 0.753 + 0.042 * t, 0.68 - 0.27 * t))
    # keyboard slab
    k.box("charcoal", (0.5, 0.014, 0.18), on(-0.12, 0.42) + n * 0.004, 0.005, 2, rot=m)
    for r_ in range(4):
        for c in range(12):
            kind = "orange" if (r_, c) == (1, 11) else "navy_soft" if (r_ + c) % 7 == 0 else "cream_soft"
            k.box(kind, (0.032, 0.012, 0.032), on(-0.12, 0.42) + Vector((-0.215 + c * 0.039, 0, 0)) + Vector((0, -0.153, 1)).normalized() * (0.06 - r_ * 0.04) + n * 0.014, 0.004, 1, rot=m, name="Key")
    knob(k, on(0.24, 0.3), n, 0.03, 0.026, "orange", "cream")
    knob(k, on(0.24, 0.75), n, 0.02, 0.02, "charcoal", "cream")
    for i in range(3):
        button(k, on(0.32 + i * 0.045, 0.75), n, 0.012, ["glow_yellow", "glow_cyan", "socket"][i], 0.007)
    # reader cradle on the right: a stone study dish with three arms and a ring light
    c = Vector((0.47, 0.8, 0.24))
    k.lathe("navy", [(0, 0), (0.12, 0, 0.01), (0.125, 0.03, 0.012), (0.1, 0.045, 0.01), (0, 0.045)], c, Y, 36)
    k.lathe("steel_soft", [(0.085, 0.044), (0.092, 0.05, 0.003), (0.08, 0.054, 0.003), (0.04, 0.047, 0.01), (0, 0.046)], c, Y, 32)
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        cc, ss = math.cos(a), math.sin(a)
        k.tube("orange", [c + Vector((cc * 0.105, 0.03, ss * 0.105)), c + Vector((cc * 0.135, 0.12, ss * 0.135)), c + Vector((cc * 0.1, 0.22, ss * 0.1)), c + Vector((cc * 0.062, 0.262, ss * 0.062))], 0.0105, 9, 5, rfn=lambda t: 1.15 - 0.4 * t)
    k.torus("charcoal", 0.066, 0.0125, c + Vector((0, 0.268, 0)), Y, 32, 10)
    k.torus("glow_cyan", 0.064, 0.0045, c + Vector((0, 0.257, 0)), Y, 32, 6)
    # screens on a back post
    k.cyl("steel_mid", 0.026, 0.026, 0.62, (-0.2, 1.06, 0.09), Y, 18, 0.004)
    k.cyl("charcoal", 0.05, 0.045, 0.05, (-0.2, 0.82, 0.09), Y, 22, 0.008)
    with k.at((-0.27, 1.25, 0.16), yaw=8, pitch=-6):
        k.rbox("cream", (0.78, 0.48, 0.07), (0, 0, 0), r=0.07, axis="z", bevel=0.014, segs=3)
        k.decal(k.sheet.draw(760, 440, research_screen), (0.68, 0.39), (0, 0.006, 0.035), Z, Y, "screen", r=0.03)
        k.cyl("glow_cyan", 0.006, 0.005, 0.004, (0.34, -0.212, 0.036), Z, 12, 0.001)
        k.decal(k.sheet.draw(170, 170, K.note("merceği", "silmeyi", "unutma")), (0.085, 0.085), (0.316, 0.18, 0.0362), Z, (0.08, 1, 0), "cream", lift=0.0012)
    with k.at((0.36, 1.32, 0.16), yaw=-22, pitch=-4):
        k.rbox("navy", (0.36, 0.32, 0.06), (0, 0, 0), r=0.05, axis="z", bevel=0.012)
        k.decal(k.sheet.draw(300, 250, tree_screen), (0.3, 0.25), (0, 0.004, 0.03), Z, Y, "screen", r=0.02)
    k.tube("steel_mid", [(-0.2, 1.3, 0.09), (0.05, 1.33, 0.06), (0.36, 1.32, 0.12)], 0.014, 10, 5)
    # papers and a pencil
    for i, a in enumerate((8, -5, 14)):
        k.box("paper", (0.15, 0.0014, 0.2), (-0.53, 0.8 + 0.0016 * i, 0.22), 0.0, rot=ry(a))
    k.decal(k.sheet.draw(210, 280, K.note("Numune 12", "40 gr, sert", "ışıkta mor", bg="#e6dfcd", sketch=lambda dd, b, cc, im: K.stone(im, b, "ametist"))), (0.145, 0.195),
            (-0.53, 0.804, 0.22), Y, (math.sin(math.radians(-14)), 0, -math.cos(math.radians(14))), "paper", lift=0.001)
    k.cable([(-0.2, 0.86, 0.06), (-0.3, 0.7, 0.03), (-0.32, 0.4, 0.05), (-0.42, 0.05, 0.02)], 0.009)


def tree_screen(d, w, h, im):
    d.rectangle((0, 0, w, h), fill=SLATE)
    nodes = [(0.5, 0.86, YELLOW), (0.24, 0.62, CYAN), (0.5, 0.6, CYAN), (0.76, 0.62, CYAN), (0.16, 0.36, "#5d6b7c"), (0.36, 0.34, CYAN), (0.62, 0.34, "#5d6b7c"), (0.84, 0.36, "#5d6b7c"), (0.5, 0.13, "#5d6b7c")]
    for a, b in ((0, 1), (0, 2), (0, 3), (1, 4), (1, 5), (2, 5), (2, 6), (3, 6), (3, 7), (5, 8), (6, 8)):
        d.line((nodes[a][0] * w, nodes[a][1] * h, nodes[b][0] * w, nodes[b][1] * h), fill="#5b6675", width=int(h * 0.012))
    for x, y, c in nodes:
        r = h * 0.055
        d.ellipse((x * w - r, y * h - r, x * w + r, y * h + r), fill=c)


def desk_chair(k):
    """Rolling chair with a bucket seat."""
    for i in range(5):
        a = math.tau * i / 5
        c, s = math.cos(a), math.sin(a)
        k.tube("steel_mid", [(c * 0.03, 0.11, s * 0.03), (c * 0.13, 0.1, s * 0.13), (c * 0.25, 0.078, s * 0.25)], 0.017, 9, 4, rfn=lambda t: 1.15 - 0.4 * t)
        k.caster((c * 0.25, 0, s * 0.25), 0.077, 0.027, yaw=70 * i)
    k.cyl("charcoal", 0.033, 0.03, 0.24, (0, 0.23, 0), Y, 20, 0.006)
    k.cyl("steel_soft", 0.02, 0.02, 0.1, (0, 0.38, 0), Y, 16, 0.002)
    k.rbox("charcoal", (0.24, 0.03, 0.22), (0, 0.42, 0), r=0.05, bevel=0.008)

    def dish(co):
        return (co.x, co.y - 0.035 * (1 - (co.x / 0.25) ** 2) * (1 if co.y > 0 else 0.2), co.z)
    k.blob("cloth_navy", (0.5, 0.11, 0.48), (0, 0.478, 0.0), 0.45, 0.62, 34, 14, fn=dish, name="Seat")

    def back(co):
        return (co.x, co.y, co.z + 0.07 * (co.x / 0.24) ** 2 + 0.02 * math.sin((co.y + 0.2) * 7))
    k.blob("cloth_navy", (0.47, 0.44, 0.1), (0, 0.8, -0.25), 0.5, 0.5, 34, 16, fn=back, name="Back")
    k.tube("steel_mid", [(0, 0.415, -0.08), (0, 0.41, -0.27), (0, 0.5, -0.315), (0, 0.72, -0.31)], 0.017, 10, 6)
    k.blob("orange", (0.3, 0.13, 0.07), (0, 1.03, -0.235), 0.5, 0.5, 26, 12, fn=back, name="Head")


# ==========================================================================================
# props_nooks
# ==========================================================================================

def lockers(k):
    """Four lockers with rounded doors, stickers and things on the roof; the
    second one does not close any more."""
    w, h, d = 1.96, 1.92, 0.5
    k.rbox("navy", (w, 0.08, d - 0.04), (0, 0.04, d / 2 - 0.02), r=0.03, bevel=0.008)
    k.rbox("cream", (w, h - 0.08, d), (0, 0.08 + (h - 0.08) / 2, d / 2), r=0.05, bevel=0.014, segs=3)
    dw = w / 4
    for i in range(4):
        x = -w / 2 + dw * (i + 0.5)
        ajar = i == 1
        with k.at((x - dw / 2 + 0.025, 0, d + 0.002), yaw=-13 if ajar else 0):
            xx = dw / 2 - 0.025
            kind = ["cream_soft", "orange", "cream_soft", "navy_soft"][i]
            k.rbox(kind, (dw - 0.035, h - 0.16, 0.026), (xx, h / 2 + 0.035, 0.012), r=0.045, axis="z", bevel=0.007)
            for j in range(5):
                k.box("charcoal", (0.2, 0.009, 0.006), (xx, h - 0.2 - j * 0.03, 0.0265), 0.002, 1, name="Hidden")
            k.rbox("orange" if i != 1 else "cream", (0.03, 0.15, 0.03), (dw - 0.1, 0.98, 0.036), r=0.012, axis="y", bevel=0.007)
            k.decal(k.sheet.draw(110, 110, K.stencil(str(i + 1), INK if i in (0, 2) else CREAM)), (0.1, 0.1), (0.06 + 0.04, 1.5, 0.0252), Z, Y, kind)
        if ajar:
            k.box("gasket", (dw - 0.06, h - 0.2, 0.004), (x, h / 2 + 0.035, d + 0.001), 0.0)
            k.tube("cloth_green", [(x + 0.06, 1.62, d + 0.02), (x + 0.1, 1.4, d + 0.035), (x + 0.085, 1.1, d + 0.03), (x + 0.12, 0.86, d + 0.04)], 0.03, 8, 5)
    stick = [(0, 1.18, 0.11, K.eclipse(INK), 150, 150, 0.12), (2, 1.2, -0.06, trader_sticker, 200, 150, 0.1), (3, 1.15, 0.02, cat_sticker, 170, 170, 0.12), (2, 0.72, 0.05, K.note("2. dolap", "kapanmıyor,", "zorlama"), 160, 160, 0.09)]
    for i, y, ox, fn, pw, ph, hh in stick:
        x = -w / 2 + dw * (i + 0.5) + ox
        k.decal(k.sheet.draw(pw, ph, fn), (hh * pw / ph, hh), (x, y, d + 0.0272), Z, (0.05 * (i - 1), 1, 0), ["cream_soft", "orange", "cream_soft", "navy_soft"][i], lift=0.001)
    # on the roof: a helmet, a duffel bag and a box
    helmet(k, (-0.66, h, 0.25), 0.15)
    k.blob("cloth_green", (0.56, 0.24, 0.3), (0.05, h + 0.115, 0.25), 0.8, 0.55, 30, 14, rot=ry(6))
    k.tube("cloth_navy", [(-0.08, h + 0.2, 0.33), (-0.04, h + 0.27, 0.34), (0.12, h + 0.27, 0.32), (0.17, h + 0.2, 0.31)], 0.011, 8, 5)
    k.rbox("orange", (0.36, 0.2, 0.3), (0.66, h + 0.1, 0.24), r=0.04, bevel=0.012)
    k.rbox("cream", (0.37, 0.05, 0.31), (0.66, h + 0.21, 0.24), r=0.045, bevel=0.01)


def cat_sticker(d, w, h, im):
    """A cat in a space helmet."""
    d.ellipse((w * 0.04, h * 0.04, w * 0.96, h * 0.96), fill="#ecc76a", outline=CREAM, width=int(w * 0.04))
    d.polygon([(w * 0.28, h * 0.42), (w * 0.3, h * 0.2), (w * 0.46, h * 0.32)], fill=INK)
    d.polygon([(w * 0.72, h * 0.42), (w * 0.7, h * 0.2), (w * 0.54, h * 0.32)], fill=INK)
    d.ellipse((w * 0.26, h * 0.28, w * 0.74, h * 0.7), fill=INK)
    for s in (-1, 1):
        cx = w * (0.5 + s * 0.11)
        d.ellipse((cx - w * 0.05, h * 0.42, cx + w * 0.05, h * 0.53), fill="#d9e6d0")
        d.ellipse((cx - w * 0.016, h * 0.43, cx + w * 0.016, h * 0.52), fill=INK)
    d.polygon([(w * 0.47, h * 0.55), (w * 0.53, h * 0.55), (w * 0.5, h * 0.59)], fill=ORANGE)
    d.pieslice((w * 0.26, h * 0.6, w * 0.74, h * 1.1), 180, 360, fill=INK)
    d.ellipse((w * 0.18, h * 0.16, w * 0.82, h * 0.78), outline=CREAM, width=int(w * 0.03))


def helmet(k, p, r, visor="screen_off"):
    with k.at(p):
        k.blob("cream", (2 * r, 1.92 * r, 2.06 * r), (0, r * 0.98, 0), 0.92, 0.92, 34, 22)
        # visor and its frame: patches laid over the front of the dome
        pts = K.rr_pts(1.42 * r, 1.02 * r, 0.46 * r, 7)
        _curved_patch(k, visor, pts, lambda x, y: math.sqrt(max(0.0, (1.075 * r) ** 2 - x * x - (y * 1.02) ** 2)), (0, r * 1.03, 0), 0.004)
        _curved_patch(k, "orange", K.rr_pts(1.6 * r, 1.2 * r, 0.54 * r, 7), lambda x, y: math.sqrt(max(0.0, (1.052 * r) ** 2 - x * x - (y * 1.02) ** 2)), (0, r * 1.03, 0), 0.004)
        for s in (-1, 1):
            k.lathe("navy", [(0, 0), (r * 0.3, 0, 0.004), (r * 0.26, r * 0.16, 0.012), (0, r * 0.18)], (s * r * 0.93, r * 0.95, 0), (s, 0, 0), 24)
        k.torus("steel_soft", r * 0.78, r * 0.085, (0, r * 0.1, 0), Y, 34, 8)


def _curved_patch(k, kind, outline, fz, centre, th):
    """Patch with rounded outline laid over a dome z = fz(x, y)."""
    bm = bmesh.new()
    c = bm.verts.new((0, 0, fz(0, 0)))
    rings = []
    for q in (0.2, 0.4, 0.6, 0.8, 0.93, 1.0):
        rings.append([bm.verts.new((x * q, y * q, fz(x * q, y * q))) for x, y in outline])
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((c, rings[0][i], rings[0][j]))
        for a, b in zip(rings, rings[1:]):
            bm.faces.new((a[i], b[i], b[j], a[j]))
    back = [bm.verts.new((v.co.x, v.co.y, v.co.z - 0.02)) for v in rings[-1]]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((rings[-1][i], back[i], back[j], rings[-1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.faces[0].normal.z < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return k.add(bm, kind, "Patch", 0.0, local=Matrix.Translation(Vector(centre)))


def suit_rack(k):
    """Vacuum suit hanging on its stand, helmet above, boots below."""
    k.rbox("navy", (0.62, 0.05, 0.46), (0, 0.025, 0), r=0.09, bevel=0.012)
    k.cyl("steel_mid", 0.022, 0.022, 1.62, (0, 0.84, -0.15), Y, 18, 0.004)
    k.tube("steel_mid", [(-0.24, 1.5, -0.08), (-0.12, 1.57, -0.12), (0, 1.585, -0.15), (0.12, 1.57, -0.12), (0.24, 1.5, -0.08)], 0.013, 10, 5)

    # torso: soft padded shell
    def torso(co):
        t = (co.y + 0.31) / 0.62
        pinch = 1.0 - 0.16 * math.exp(-((t - 0.28) / 0.13) ** 2)
        fold = 1.0 + 0.012 * math.sin(co.y * 70)
        return (co.x * pinch * fold, co.y, co.z * pinch * fold)
    k.blob("cloth_cream", (0.52, 0.62, 0.31), (0, 1.2, -0.02), 0.6, 0.7, 40, 26, fn=torso, name="Torso")
    k.torus("orange", 0.13, 0.022, (0, 1.5, -0.02), Y, 34, 10)
    k.torus("steel_soft", 0.128, 0.012, (0, 1.525, -0.02), Y, 34, 8)
    k.rbox("navy", (0.27, 0.19, 0.07), (0, 1.24, 0.145), r=0.045, axis="z", bevel=0.014)
    button(k, (-0.075, 1.265, 0.18), Z, 0.016, "glow_yellow", 0.009)
    button(k, (-0.025, 1.265, 0.18), Z, 0.016, "glow_cyan", 0.009)
    knob(k, (0.07, 1.26, 0.18), Z, 0.024, 0.02, "orange", "cream")
    k.decal(k.sheet.draw(200, 56, K.stencil("EKLİPS", CREAM)), (0.13, 0.036), (-0.03, 1.195, 0.18), Z, Y, "navy")

    def limb(p0, p1, p2, r0, r1, n=0):
        def rfn(t):
            return (r0 + (r1 - r0) * t) / r0 * (1.0 + 0.05 * math.sin(t * 46))
        k.tube("cloth_cream", [p0, p1, p2], r0, 18, 10, rfn=rfn, name="Limb")
    for s in (-1, 1):
        limb((s * 0.215, 1.39, -0.03), (s * 0.305, 1.18, -0.01), (s * 0.315, 0.94, 0.03), 0.082, 0.062)
        k.torus("orange", 0.066, 0.014, (s * 0.315, 0.92, 0.034), (0, 1, -0.12), 24, 8)
        # glove: palm and four soft fingers
        k.blob("navy", (0.1, 0.12, 0.075), (s * 0.316, 0.85, 0.042), 0.8, 0.8, 20, 12)
        for f in range(4):
            k.tube("navy", [(s * (0.285 + f * 0.021), 0.81, 0.045), (s * (0.283 + f * 0.022), 0.765, 0.055), (s * (0.285 + f * 0.021), 0.735, 0.07)], 0.0125, 9, 4)
        k.tube("navy", [(s * 0.272, 0.875, 0.055), (s * 0.255, 0.835, 0.075), (s * 0.262, 0.8, 0.085)], 0.0145, 9, 4)
        k.torus("orange", 0.085, 0.012, (s * 0.262, 1.3, -0.02), (0.25 * s, 1, 0), 26, 8)
        limb((s * 0.105, 0.98, -0.02), (s * 0.125, 0.62, 0.0), (s * 0.125, 0.3, 0.0), 0.108, 0.08)
        k.torus("orange", 0.084, 0.015, (s * 0.125, 0.29, 0.0), Y, 26, 8)
        k.blob("navy", (0.13, 0.17, 0.27), (s * 0.125, 0.135, 0.045), 0.62, 0.7, 24, 14)
        k.rbox("rubber", (0.135, 0.035, 0.285), (s * 0.125, 0.0675, 0.045), r=0.06, bevel=0.008)
        k.blob("cloth_navy", (0.12, 0.15, 0.06), (s * 0.125, 0.6, 0.09), 0.6, 0.6, 18, 10)
    helmet(k, (0, 1.535, -0.02), 0.155)
    k.tube("orange", [(-0.1, 1.28, 0.14), (-0.2, 1.36, 0.14), (-0.21, 1.46, 0.04), (-0.13, 1.51, 0.0)], 0.016, 10, 6)


def corner_bench(k):
    """Corner seat: thick cushions, a patchwork blanket, a small table."""
    w, d = 1.36, 0.6
    k.rbox("cream", (w, 0.24, d), (0, 0.16, d / 2), r=0.07, bevel=0.018, segs=3)
    k.rbox("navy", (w - 0.08, 0.05, d - 0.08), (0, 0.025, d / 2), r=0.05, bevel=0.008)

    def pad(seed):
        rnd = random.Random(seed)
        p = [rnd.uniform(0, 6) for _ in range(3)]
        return lambda co: (co.x, co.y * (1 + 0.05 * math.sin(co.x * 9 + p[0])) - (0.012 if co.y > 0 else 0) * math.cos(co.x * 5 + p[1]), co.z + 0.006 * math.sin(co.x * 13 + p[2]))
    for i, s in enumerate((-1, 1)):
        k.blob("cloth_orange", (w / 2 - 0.02, 0.17, d - 0.04), (s * (w / 4 - 0.004), 0.352, d / 2 + 0.01), 0.38, 0.3, 44, 14, fn=pad(i), name="Cushion")
        k.blob("cloth_orange", (w / 2 - 0.03, 0.42, 0.17), (s * (w / 4 - 0.004), 0.62, 0.1), 0.36, 0.34, 40, 16, fn=pad(i + 5), name="Cushion", rot=rx(-9))
        k.torus("orange_dark", 0.01, 0.004, (s * w / 4, 0.655, 0.187), (0, 0.15, 1), 14, 6)
    k.blob("cloth_navy", (0.4, 0.36, 0.15), (-0.44, 0.6, 0.27), 0.6, 0.45, 32, 14, rot=rx(-20) @ rz(9), name="Pillow")
    k.blob("cloth_cream", (0.32, 0.3, 0.13), (-0.14, 0.57, 0.29), 0.6, 0.45, 30, 12, rot=rx(-24) @ rz(-12), name="Pillow")

    # blanket over the right arm of the seat
    def drape(co):
        return (co.x + 0.01 * math.sin(co.z * 24), co.y + 0.008 * math.sin(co.x * 30 + co.z * 11), co.z)
    k.blob("cloth_green", (0.34, 0.05, d + 0.05), (0.46, 0.443, d / 2 + 0.03), 0.3, 0.25, 40, 10, fn=drape, name="Blanket")
    k.blob("cloth_green", (0.33, 0.22, 0.04), (0.46, 0.345, d + 0.04), 0.3, 0.3, 40, 10, fn=drape, name="Blanket")
    for i in range(9):
        k.tube("cloth_cream", [(0.31 + i * 0.038, 0.24, d + 0.045), (0.312 + i * 0.038, 0.205, d + 0.048)], 0.0035, 5, 2)
    for x in (0.36, 0.42, 0.5, 0.56):
        k.box("cloth_cream", (0.014, 0.003, d - 0.02), (x, 0.4705, d / 2 + 0.03), 0.001, 1, name="Hidden")


def side_table(k):
    """Small round table, a cup, biscuits and an open book."""
    k.lathe("navy", [(0, 0), (0.15, 0, 0.01), (0.14, 0.016, 0.01), (0.03, 0.03, 0.02), (0.021, 0.07)], (0, 0, 0), Y, 34)
    k.cyl("steel_mid", 0.02, 0.02, 0.44, (0, 0.27, 0), Y, 18, 0.002)
    k.lathe("wood", [(0, 0.475), (0.2, 0.475, 0.008), (0.215, 0.492, 0.01), (0.205, 0.506, 0.008), (0, 0.506)], (0, 0, 0), Y, 44)
    with k.at((0.09, 0.506, 0.05), yaw=40):
        mug(k)
    k.lathe("cream", [(0, 0.004), (0.055, 0.0, 0.004), (0.078, 0.012, 0.004), (0.074, 0.013), (0.05, 0.006), (0, 0.006)], (-0.08, 0.506, -0.06), Y, 32)
    for i in range(4):
        k.cyl("wood", 0.021, 0.021, 0.009, (-0.1 + 0.03 * (i % 2), 0.518 + 0.007 * i, -0.07 + 0.018 * (i // 2)), (0.1 * i, 1, 0.12), 18, 0.003)


def rug(k):
    """Round woven rug."""
    kinds = ["cloth_navy", "cloth_cream", "cloth_orange", "cloth_cream", "cloth_navy", "cloth_green", "cloth_cream", "cloth_navy"]
    r = 0.02
    n = 16
    for i in range(n):
        rr = 0.03 + i * 0.056
        k.torus(kinds[(i // 2) % 8], rr, 0.03, (0, -0.0135, 0), Y, max(18, 12 + i * 3), 8, tint=1.0 - 0.03 * (i % 2)) if i else k.lathe("cloth_orange", [(0, 0.016), (0.04, 0.012, 0.004), (0.05, 0)], (0, 0, 0), Y, 18)


def peg_board(k):
    """Peg board with everyday tools, hose and gauges (wall piece)."""
    w, h, cy = 1.1, 0.8, 1.62
    k.rbox("navy_soft", (w, h, 0.024), (0, cy, 0.022), r=0.045, axis="z", bevel=0.006)
    def holes(d, ww, hh, im):
        nx, ny = 20, 14
        for i in range(nx):
            for j in range(ny):
                x, y = ww * (i + 0.5) / nx, hh * (j + 0.5) / ny
                r = hh * 0.009
                d.ellipse((x - r, y - r, x + r, y + r), fill="#2f3b50")
    k.decal(k.sheet.draw(600, 420, holes), (w - 0.06, h - 0.06), (0, cy, 0.034), Z, Y, "navy_soft")
    z = 0.05
    # wrench set
    for i, ln in enumerate((0.26, 0.225, 0.19, 0.16)):
        x = -0.47 + i * 0.062
        top = cy + 0.33
        rr = ln * 0.075
        k.torus("steel_soft", rr, rr * 0.42, (x, top - rr, z), Z, 20, 6)
        k.rbox("steel_soft", (ln * 0.07, ln * 0.74, 0.008), (x, top - rr - ln * 0.46, z), r=0.003, axis="z", bevel=0.002)
        with k.at((x, top - ln * 0.95, z)):
            k.prism("steel_soft", K.fillet([(-rr * 1.1, -rr * 1.2, 0.002), (-rr * 0.45, -rr * 1.3, 0), (-rr * 0.45, -rr * 0.35, rr * 0.3), (rr * 0.45, -rr * 0.35, rr * 0.3), (rr * 0.45, -rr * 1.3, 0), (rr * 1.1, -rr * 1.2, 0.002), (rr * 0.95, rr * 0.6, rr * 0.4), (-rr * 0.95, rr * 0.6, rr * 0.4)]), -0.0045, 0.0045, "z", (0, 0, 0), 0.0015, 1)
        k.cyl("orange", 0.005, 0.005, 0.03, (x, top - rr + rr * 0.55, 0.045), Z, 8, 0.001, 1, name="Bolt")
    # pliers
    for s in (-1, 1):
        k.tube("socket", [(-0.17 + s * 0.006, cy + 0.2, z), (-0.17 + s * 0.028, cy + 0.12, z), (-0.17 + s * 0.02, cy + 0.03, z)], 0.0095, 9, 5)
        k.prism("steel_mid", K.fillet([(0, 0, 0), (0.017, 0.02, 0.01), (0.004, 0.085, 0), (0, 0.085, 0)]) if s > 0 else [(-x, y) for x, y in reversed(K.fillet([(0, 0, 0), (0.017, 0.02, 0.01), (0.004, 0.085, 0), (0, 0.085, 0)]))], -0.006, 0.006, "z", (-0.17, cy + 0.2, z), 0.002, 1)
    k.cyl("steel_soft", 0.009, 0.009, 0.018, (-0.17, cy + 0.205, z), Z, 14, 0.002)
    # hose coil
    k.coil("cloth_orange", (0.09, cy + 0.12, 0.075), 0.15, 0.014, 3, Z, seg=30)
    k.tube("cloth_orange", [(0.2, cy + 0.02, 0.09), (0.215, cy - 0.14, 0.08), (0.2, cy - 0.3, 0.07)], 0.014, 8, 5)
    k.lathe("brass", [(0.014, 0), (0.018, 0.004, 0.002), (0.016, 0.03, 0.004), (0.007, 0.06)], (0.2, cy - 0.3, 0.07), (0, -1, 0), 14)
    k.cyl("steel_mid", 0.012, 0.012, 0.09, (0.09, cy + 0.235, 0.075), Z, 12, 0.002)
    # gauges
    for i, (gx, gy, r, f) in enumerate(((0.4, cy + 0.24, 0.075, 0.55), (0.43, cy + 0.05, 0.055, 0.8), (0.36, cy - 0.11, 0.06, 0.25))):
        k.lathe(["cream", "orange", "cream"][i], [(0, 0), (r, 0, 0.004), (r, 0.03, 0.006), (r * 0.87, 0.034, 0.003), (r * 0.85, 0.027), (0, 0.027)], (gx, gy, 0.036), Z, 34)
        k.decal(k.sheet.draw(int(r * 2200), int(r * 2200), K.gauge(f)), (r * 1.7, r * 1.7), (gx, gy, 0.063), Z, Y, "cream", r=r * 0.849)
    k.tube("copper", [(0.4, cy + 0.17, 0.045), (0.4, cy + 0.14, 0.05), (0.43, cy + 0.12, 0.05), (0.43, cy + 0.1, 0.045)], 0.006, 8, 5)
    k.tube("copper", [(0.41, cy - 0.005, 0.045), (0.39, cy - 0.03, 0.05), (0.37, cy - 0.04, 0.05), (0.362, cy - 0.055, 0.045)], 0.006, 8, 5)
    # ruler, tape measure and brushes on the lower row
    k.rbox("wood", (0.5, 0.034, 0.006), (-0.24, cy - 0.33, z - 0.008), r=0.004, axis="z", bevel=0.001)
    k.decal(k.sheet.draw(500, 34, ruler), (0.49, 0.033), (-0.24, cy - 0.33, z - 0.005), Z, Y, "wood")
    k.rbox("orange", (0.085, 0.085, 0.036), (-0.42, cy - 0.16, z + 0.004), r=0.026, axis="z", bevel=0.006)
    k.cyl("cream", 0.022, 0.022, 0.004, (-0.42, cy - 0.16, z + 0.023), Z, 24, 0.001)
    for i in range(3):
        x = -0.27 + i * 0.075
        k.cyl("wood", 0.007, 0.0085, 0.13, (x, cy - 0.1, z), Y, 10, 0.002)
        k.cyl("copper", 0.0095, 0.011, 0.02, (x, cy - 0.172, z), Y, 12, 0.001)
        k.lathe("bristle", [(0, 0), (0.010, 0, 0.001), (0.0085, 0.03, 0.01), (0, 0.045)], (x, cy - 0.18, z), (0, -1, 0), 12)
    k.decal(k.sheet.draw(240, 50, K.tape("GERİ AS!", ORANGE, CREAM, 5)), (0.16, 0.033), (0.425, cy - 0.335, 0.034), Z, Y, "navy_soft", lift=0.001)


def ruler(d, w, h, im):
    for i in range(51):
        x = w * (0.01 + 0.98 * i / 50)
        d.line((x, 0, x, h * (0.55 if i % 10 == 0 else 0.4 if i % 5 == 0 else 0.26)), fill="#3d2c20", width=max(1, int(w * 0.0016)))
        if i % 10 == 0 and i:
            K.text_fit(d, (x - h * 0.35, h * 0.56, x + h * 0.35, h * 0.96), str(i), "BarlowCondensed-SemiBold", "#3d2c20")


def star_chart(k):
    """Lit chart of the belt with orbits and the ship's drift (wall piece)."""
    w, h, cy = 1.1, 0.8, 1.66
    k.rbox("cream", (w, h, 0.045), (0, cy, 0.024), r=0.07, axis="z", bevel=0.013, segs=3)
    k.rbox("charcoal", (w - 0.1, h - 0.1, 0.01), (0, cy, 0.045), r=0.045, axis="z", bevel=0.003)
    k.decal(k.sheet.draw(900, 630, chart_art), (w - 0.13, h - 0.13), (0, cy, 0.05), Z, Y, "screen", r=0.035)
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.screw((sx * (w / 2 - 0.028), cy + sy * (h / 2 - 0.028), 0.0465), Z, 0.009)
    k.decal(k.sheet.draw(150, 150, K.note("burada mıyız?", "bence biraz", "daha solda")), (0.1, 0.1), (0.47, cy - 0.33, 0.0515), Z, (-0.1, 1, 0), "cream", lift=0.0012)      # in front of the glass, not under its corner


def chart_art(d, w, h, im):
    rnd = random.Random(77)
    d.rectangle((0, 0, w, h), fill="#28303c")
    cx, cy = w * 0.36, h * 0.54
    for i, r in enumerate((0.1, 0.2, 0.31, 0.44, 0.6)):
        d.ellipse((cx - w * r, cy - w * r * 0.55, cx + w * r, cy + w * r * 0.55), outline="#4d6a78" if i != 3 else CYAN, width=int(h * (0.004 if i != 3 else 0.007)))
    d.ellipse((cx - h * 0.055, cy - h * 0.055, cx + h * 0.055, cy + h * 0.055), fill="#e6b566")
    for i, (r, a, s, c) in enumerate(((0.1, 40, 0.012, "#a9afb6"), (0.2, 160, 0.02, "#b9785a"), (0.31, 250, 0.017, "#7fa3a8"), (0.6, 330, 0.026, "#8a7bb0"))):
        x, y = cx + w * r * math.cos(math.radians(a)), cy + w * r * 0.55 * math.sin(math.radians(a))
        d.ellipse((x - h * s, y - h * s, x + h * s, y + h * s), fill=c)
    # the belt: broken pieces along the cyan orbit
    for i in range(150):
        a = rnd.uniform(0, math.tau)
        r = 0.44 + rnd.gauss(0, 0.017)
        x, y = cx + w * r * math.cos(a), cy + w * r * 0.55 * math.sin(a)
        s = h * rnd.uniform(0.002, 0.007)
        d.ellipse((x - s, y - s, x + s, y + s), fill="#9fb4bb")
    for i in range(120):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        s = h * rnd.uniform(0.0012, 0.003)
        d.ellipse((x - s, y - s, x + s, y + s), fill="#66788a")
    pts = [(w * 0.93, h * 0.1), (w * 0.86, h * 0.2), (w * 0.8, h * 0.33), (w * 0.785, h * 0.47)]
    for a, b in zip(pts, pts[1:]):
        for t in range(6):
            if t % 2 == 0:
                d.line((a[0] + (b[0] - a[0]) * t / 6, a[1] + (b[1] - a[1]) * t / 6, a[0] + (b[0] - a[0]) * (t + 1) / 6, a[1] + (b[1] - a[1]) * (t + 1) / 6), fill=YELLOW, width=int(h * 0.007))
    x, y = pts[-1]
    d.ellipse((x - h * 0.03, y - h * 0.03, x + h * 0.03, y + h * 0.03), outline=YELLOW, width=int(h * 0.007))
    d.ellipse((x - h * 0.01, y - h * 0.01, x + h * 0.01, y + h * 0.01), fill=YELLOW)
    K.text_fit(d, (x + h * 0.05, y - h * 0.03, x + h * 0.21, y + h * 0.03), "EKLİPS", "BarlowCondensed-SemiBold", YELLOW)
    d.rectangle((w * 0.03, h * 0.035, w * 0.24, h * 0.135), fill=SLATE)           # the orbits do not run through the title
    K.text_fit(d, (w * 0.045, h * 0.05, w * 0.23, h * 0.12), "TAŞ KUŞAĞI", "BarlowCondensed-SemiBold", "#9fc0c4", "lm")


def wall_cables(k):
    """Bundle of thick cables with clamps, a junction box and one hanging lamp plug."""
    for i, (kind, r) in enumerate((("rubber", 0.018), ("cloth_orange", 0.014), ("cloth_navy", 0.016), ("rubber", 0.012))):
        x = -0.12 + i * 0.05
        k.tube(kind, [(x, 2.8, 0.03), (x + 0.02 * math.sin(i), 2.3, 0.035), (x, 1.9, 0.03), (x - 0.02 * math.cos(i * 2), 1.62, 0.035), (-0.09 + i * 0.045, 1.5, 0.035)], r, 9, 6)
    for y in (2.55, 2.05, 1.72):
        k.rbox("orange", (0.26, 0.035, 0.05), (-0.045, y, 0.028), r=0.012, axis="z", bevel=0.007)
        for sx in (-1, 1):
            k.bolt((-0.045 + sx * 0.115, y, 0.053), Z, 0.007)
    k.rbox("cream", (0.4, 0.46, 0.13), (-0.02, 1.27, 0.065), r=0.05, axis="z", bevel=0.014, segs=3)
    k.rbox("navy", (0.3, 0.3, 0.016), (-0.02, 1.28, 0.133), r=0.035, axis="z", bevel=0.005)
    for i in range(3):
        k.rbox("cream", (0.05, 0.1, 0.02), (-0.1 + i * 0.08, 1.32, 0.148), r=0.012, axis="z", bevel=0.005)
        k.rbox("orange", (0.034, 0.045, 0.024), (-0.1 + i * 0.08, 1.335 if i != 1 else 1.305, 0.156), r=0.008, axis="z", bevel=0.005)
    button(k, (-0.1, 1.2, 0.141), Z, 0.012, "glow_yellow", 0.007)
    button(k, (-0.05, 1.2, 0.141), Z, 0.012, "glow_cyan", 0.007)
    k.decal(k.sheet.draw(170, 60, K.stencil("ENERJİ", CREAM)), (0.11, 0.039), (0.05, 1.2, 0.1412), Z, Y, "navy")
    k.tube("rubber", [(0.08, 1.05, 0.06), (0.1, 0.86, 0.05), (0.2, 0.66, 0.05), (0.16, 0.3, 0.05), (0.12, 0.02, 0.05)], 0.016, 9, 7)


def bollard(k):
    k.lathe("charcoal", [(0, 0), (0.11, 0, 0.01), (0.105, 0.03, 0.01), (0, 0.035)], (0, 0, 0), Y, 30)
    k.lathe("orange", [(0.06, 0.03), (0.06, 0.66, 0.05), (0.0, 0.7)], (0, 0, 0), Y, 28, k=6)
    for y in (0.42, 0.54):
        k.lathe("cream", [(0.059, -0.025), (0.0622, -0.024, 0.002), (0.0622, 0.024, 0.002), (0.059, 0.025)], (0, y, 0), Y, 28)


def extinguisher(k):
    """Fire extinguisher in its bracket (wall piece)."""
    k.rbox("cream", (0.26, 0.72, 0.02), (0, 1.12, 0.012), r=0.05, axis="z", bevel=0.005)
    k.lathe("socket", [(0, 0), (0.075, 0, 0.012), (0.078, 0.36, 0.05), (0.03, 0.42, 0.015), (0.024, 0.44)], (0, 0.82, 0.105), Y, 32, name="Tank", k=6)
    k.torus("cream", 0.0772, 0.006, (0, 1.05, 0.105), Y, 32, 6)
    k.cyl("brass", 0.02, 0.02, 0.05, (0, 1.275, 0.105), Y, 16, 0.003)
    k.rbox("charcoal", (0.03, 0.018, 0.13), (0, 1.315, 0.13), r=0.008, axis="x", bevel=0.004)
    k.rbox("charcoal", (0.03, 0.014, 0.12), (0, 1.34, 0.125), r=0.006, axis="x", bevel=0.004)
    k.tube("rubber", [(0.02, 1.29, 0.11), (0.1, 1.27, 0.13), (0.115, 1.1, 0.14), (0.105, 0.92, 0.15)], 0.011, 9, 7)
    k.lathe("charcoal", [(0.012, 0), (0.026, 0.09, 0.01), (0.022, 0.09)], (0.105, 0.93, 0.15), (0, -1, 0), 18)
    k.torus("steel_mid", 0.083, 0.008, (0, 0.98, 0.105), Y, 30, 6)
    k.decal(k.sheet.draw(170, 170, flame_mark), (0.12, 0.12), (0, 1.4, 0.022), Z, Y, "cream")


def flame_mark(d, w, h, im):
    d.rounded_rectangle((0, 0, w, h), radius=int(h * 0.12), fill="#b5553c")
    pts = [(0.5, 0.1), (0.66, 0.36), (0.8, 0.58), (0.74, 0.8), (0.5, 0.92), (0.26, 0.8), (0.2, 0.58), (0.33, 0.44), (0.4, 0.54), (0.42, 0.32)]
    d.polygon([(x * w, y * h) for x, y in pts], fill=CREAM)
    d.ellipse((w * 0.4, h * 0.58, w * 0.62, h * 0.86), fill="#b5553c")


def first_aid(k):
    k.rbox("cream", (0.42, 0.34, 0.13), (0, 1.5, 0.066), r=0.055, axis="z", bevel=0.015, segs=3)
    k.rbox("cloth_green", (0.43, 0.02, 0.134), (0, 1.5, 0.066), r=0.008, axis="z", bevel=0.003)
    k.rbox("cloth_green", (0.17, 0.17, 0.008), (0, 1.5, 0.133), r=0.05, axis="z", bevel=0.003)
    k.rbox("cream", (0.03, 0.1, 0.006), (0, 1.5, 0.139), r=0.006, axis="z", bevel=0.002)
    k.rbox("cream", (0.1, 0.03, 0.006), (0, 1.5, 0.1392), r=0.006, axis="z", bevel=0.002)
    for sx in (-1, 1):
        k.rbox("charcoal", (0.035, 0.05, 0.016), (sx * 0.15, 1.5, 0.134), r=0.008, axis="z", bevel=0.004)


def wall_clock(k):
    """Station clock: plain face, orange second hand."""
    cy = 2.5
    k.lathe("navy", [(0, 0), (0.2, 0, 0.01), (0.2, 0.05, 0.015), (0.178, 0.056, 0.006), (0.174, 0.04), (0, 0.04)], (0, cy, 0), Z, 44)
    def face(d, w, h, im):
        d.ellipse((0, 0, w, h), fill="#e4dccb")
        for i in range(60):
            a = math.tau * i / 60
            r0 = 0.4 if i % 5 == 0 else 0.445
            d.line((w * (0.5 + r0 * math.sin(a)), h * (0.5 - r0 * math.cos(a)), w * (0.5 + 0.475 * math.sin(a)), h * (0.5 - 0.475 * math.cos(a))), fill=INK, width=int(w * (0.016 if i % 5 == 0 else 0.006)))
        for ang, ln, wd in ((305, 0.24, 0.032), (52, 0.36, 0.022)):
            a = math.radians(ang)
            d.line((w * (0.5 - 0.05 * math.sin(a)), h * (0.5 + 0.05 * math.cos(a)), w * (0.5 + ln * math.sin(a)), h * (0.5 - ln * math.cos(a))), fill=INK, width=int(w * wd))
        a = math.radians(170)
        d.line((w * (0.5 - 0.08 * math.sin(a)), h * (0.5 + 0.08 * math.cos(a)), w * (0.5 + 0.4 * math.sin(a)), h * (0.5 - 0.4 * math.cos(a))), fill=ORANGE, width=int(w * 0.01))
        d.ellipse((w * 0.47, h * 0.47, w * 0.53, h * 0.53), fill=ORANGE)
    k.decal(k.sheet.draw(330, 330, face), (0.346, 0.346), (0, cy, 0.04), Z, Y, "cream", r=0.1729)


def whiteboard(k):
    """Planning board: station sketch, tallies, magnets."""
    w, h, cy = 1.3, 0.86, 1.62
    k.rbox("wood", (w, h, 0.03), (0, cy, 0.018), r=0.03, axis="z", bevel=0.007)
    k.decal(k.sheet.draw(1000, 640, plan_art), (w - 0.08, h - 0.08), (0, cy, 0.033), Z, Y, "cream", r=0.012)
    k.rbox("wood_dark", (w * 0.6, 0.02, 0.07), (0, cy - h / 2 - 0.005, 0.045), r=0.012, bevel=0.005)
    for i, kind in enumerate(("navy", "orange", "cloth_green")):
        k.cyl(kind, 0.008, 0.008, 0.11, (-0.2 + i * 0.13, cy - h / 2 + 0.013, 0.05), (1, 0, 0.05 * i), 12, 0.002)
    k.rbox("felt", (0.11, 0.03, 0.045), (0.26, cy - h / 2 + 0.02, 0.05), r=0.01, bevel=0.005)
    for i, (x, y) in enumerate(((-0.575, 0.075), (0.425, 0.331), (0.56, -0.2))):
        k.cyl(["orange", "navy", "socket"][i], 0.016, 0.014, 0.012, (x, cy + y, 0.038), Z, 18, 0.003)
    k.decal(k.sheet.draw(170, 170, K.note("bulaşık sırası", "pzt: ben", "sal: ben", "çar: yine ben")), (0.13, 0.13), (0.43, cy + 0.26, 0.034), Z, (0.05, 1, 0), "cream", lift=0.0012)


def plan_art(d, w, h, im):
    rnd = random.Random(5)
    d.rectangle((0, 0, w, h), fill="#e9e3d6")
    lw = int(h * 0.008)

    def room(x, y, ww, hh, col=INK, dash=False):
        if not dash:
            d.rounded_rectangle((x * w, y * h, (x + ww) * w, (y + hh) * h), radius=int(h * 0.02), outline=col, width=lw)
        else:
            for i in range(0, 20, 2):
                d.line(((x + ww * i / 20) * w, y * h, (x + ww * (i + 1) / 20) * w, y * h), fill=col, width=lw)
                d.line(((x + ww * i / 20) * w, (y + hh) * h, (x + ww * (i + 1) / 20) * w, (y + hh) * h), fill=col, width=lw)
                d.line((x * w, (y + hh * i / 20) * h, x * w, (y + hh * (i + 1) / 20) * h), fill=col, width=lw)
                d.line(((x + ww) * w, (y + hh * i / 20) * h, (x + ww) * w, (y + hh * (i + 1) / 20) * h), fill=col, width=lw)
    room(0.3, 0.3, 0.24, 0.34)
    K.text_fit(d, (0.33 * w, 0.42 * h, 0.51 * w, 0.5 * h), "atölye", "PatrickHand-Regular", INK)
    room(0.14, 0.3, 0.13, 0.16, ORANGE, True)
    K.text_fit(d, (0.155 * w, 0.345 * h, 0.255 * w, 0.41 * h), "depo?", "PatrickHand-Regular", ORANGE, like=["sera!!", "yatak"])
    room(0.57, 0.3, 0.13, 0.16, ORANGE, True)
    K.text_fit(d, (0.585 * w, 0.345 * h, 0.685 * w, 0.41 * h), "sera!!", "PatrickHand-Regular", ORANGE, like=["depo?", "yatak"])
    room(0.57, 0.49, 0.13, 0.16, "#6d7f63", True)
    K.text_fit(d, (0.585 * w, 0.535 * h, 0.685 * w, 0.6 * h), "yatak", "PatrickHand-Regular", "#6d7f63", like=["sera!!", "depo?"])
    K.text_fit(d, (0.06 * w, 0.06 * h, 0.5 * w, 0.17 * h), "eklips nasıl büyür", "PatrickHand-Regular", INK)
    d.line((0.06 * w, 0.185 * h, 0.5 * w, 0.18 * h), fill=ORANGE, width=lw)
    todo = ["süzgeci temizle", "dronu yağla", "eve haber ver"]
    for i in range(3):
        y = 0.75 + i * 0.075
        d.rectangle((0.07 * w, y * h, 0.07 * w + h * 0.035, y * h + h * 0.035), outline=INK, width=int(lw * 0.8))
        if i < 2:
            d.line([(0.072 * w, (y + 0.018) * h), (0.079 * w, (y + 0.032) * h), (0.1 * w, (y - 0.008) * h)], fill=ORANGE, width=lw, joint="curve")
        K.text_fit(d, (0.12 * w, (y - 0.016) * h, 0.5 * w, (y + 0.052) * h), todo[i], "PatrickHand-Regular", INK, "lm", like=todo)
    for i in range(3):
        x0 = 0.62 + i * 0.08
        for j in range(4):
            d.line(((x0 + j * 0.013) * w, 0.78 * h, (x0 + j * 0.013 + 0.002) * w, 0.86 * h), fill=INK, width=lw)
        d.line(((x0 - 0.008) * w, 0.85 * h, (x0 + 0.05) * w, 0.79 * h), fill=INK, width=lw)
    K.text_fit(d, (0.61 * w, 0.89 * h, 0.86 * w, 0.95 * h), "gün sayıyorum", "PatrickHand-Regular", "#7a8594")


def poster(art, w=0.6, h=0.84, cy=1.62):
    def fn(k):
        k.rbox("paper", (w, h, 0.004), (0, cy, 0.004), r=0.004, axis="z", bevel=0.001, segs=1)
        k.decal(k.sheet.draw(600, int(600 * h / w), art), (w, h), (0, cy, 0.006), Z, Y, "paper")
        for sx in (-1, 1):
            for sy in (-1, 1):
                k.decal(k.sheet.draw(24, 14, lambda d, a, b, im: d.rectangle((0, 0, a, b), fill="#cdbb8f")), (0.055, 0.03), (sx * (w / 2 - 0.012), cy + sy * (h / 2 - 0.012), 0.0066), Z, (sx * sy, 1, 0), "paper", lift=0.0012)
    return fn


# the shells of GeodeBench.SHELLS by one letter: what the poster calls them, and their colour
POSTER_SHELLS = [("g", "gri", "#8d908f"), ("k", "kumtaşı", "#c98a52"), ("a", "arduvaz", "#4f6285"), ("d", "demirli", "#7a4a4d"), ("b", "buzlu", "#8fbac8")]


def poster_crystals(d, w, h, im):
    """'Bu taşı tanı': the twenty stones as the catalogue prints them, cheap to
    dear, with a dot for every shell they are found in (GeodeBench.SHELLS)."""
    d.rectangle((0, 0, w, h), fill="#e6dcc6")
    d.rectangle((0, 0, w, h * 0.105), fill="#33425c")
    K.text_fit(d, (w * 0.08, h * 0.018, w * 0.92, h * 0.087), "BU TAŞI TANI", "BarlowCondensed-Bold", "#e6dcc6")
    known = [("kuvars", "BEYAZ KUVARS", "gb"), ("akik", "AKİK", "gk"), ("pirit", "PİRİT", "ad"), ("ametist", "AMETİST", "ga"),
             ("sitrin", "SİTRİN", "gk"), ("pembe kuvars", "PEMBE KUVARS", "gk"), ("selenit", "SELENİT", "kb"), ("florit", "FLORİT", "ga"),
             ("turkuaz", "TURKUAZ", "kb"), ("malahit", "MALAHİT", "ad"), ("olivin", "OLİVİN", "d"), ("lapis", "LAPİS LAZULİ", "ab"),
             ("turmalin", "TURMALİN", "b"), ("bizmut", "BİZMUT", "d"), ("opal", "OPAL", "kb"), ("yakut", "HAM YAKUT", "d"),
             ("krokoit", "KROKOİT", "d"), ("zümrüt", "ZÜMRÜT", "a"), ("elmas", "ELMAS", "d"), ("zuvanit", "ZUVANİT", "b")]
    ink = {code: colour for code, _name, colour in POSTER_SHELLS}
    for i, (key, name, shells) in enumerate(known):
        cx, y = w * (0.1475 + 0.235 * (i % 4)), h * (0.122 + 0.162 * (i // 4))
        d.ellipse((cx - w * 0.092, y + h * 0.018, cx + w * 0.092, y + h * 0.092), fill="#d6c8ab")
        K.stone(im, (cx - w * 0.088, y, cx + w * 0.088, y + h * 0.092), key)
        K.text_fit(d, (cx - w * 0.111, y + h * 0.098, cx + w * 0.111, y + h * 0.123), name, "BarlowCondensed-Bold", INK, like=[k[1] for k in known])
        for j, s in enumerate(shells):
            x, r = cx + w * 0.026 * (j - (len(shells) - 1) / 2), w * 0.0092
            d.ellipse((x - r, y + h * 0.137 - r, x + r, y + h * 0.137 + r), fill=ink[s])
    d.line((w * 0.05, h * 0.939, w * 0.95, h * 0.939), fill="#b9ab8b", width=int(h * 0.0025))
    for j, (_code, name, colour) in enumerate(POSTER_SHELLS):
        x, y, r = w * (0.062 + 0.186 * j), h * 0.967, w * 0.0115
        d.ellipse((x - r, y - r, x + r, y + r), fill=colour)
        K.text_fit(d, (x + w * 0.022, y - h * 0.015, x + w * 0.165, y + h * 0.015), name, "Barlow-Medium", "#46536b", "lm", like=[s[1] for s in POSTER_SHELLS])


def poster_ship(d, w, h, im):
    """Old mission poster: the small ship in front of a darkened sun."""
    d.rectangle((0, 0, w, h), fill="#2a3750")
    rnd = random.Random(6)
    for i in range(80):
        x, y, s = rnd.uniform(0, w), rnd.uniform(0, h * 0.7), w * rnd.uniform(0.001, 0.0045)
        d.ellipse((x - s, y - s, x + s, y + s), fill="#e6dcc6")

    def disc(x, y, r, col):
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)
    cx, cy, r = w * 0.5, h * 0.335, w * 0.28
    for k, col in ((1.52, "#36405a"), (1.34, "#5a4850"), (1.20, "#8e5340"), (1.09, "#c96f40")):      # the glow in flat steps, as a print does it
        disc(cx + r * (k - 1) * 0.12, cy - r * (k - 1) * 0.12, r * k, col)
    disc(cx + r * 0.018, cy - r * 0.018, r * 1.035, "#ecc76a")
    disc(cx - r * 0.02, cy + r * 0.02, r, "#1c2436")
    q = r * 1.01 * math.sqrt(0.5)
    d.polygon(K.star4(cx + q, cy - q, r * 0.50, r * 0.36, r * 0.05, -math.pi / 4), fill="#f3e9d2")
    disc(cx + q, cy - q, r * 0.075, "#f3e9d2")
    # the orange world below
    d.ellipse((-w * 0.35, h * 0.60, w * 1.35, h * 1.80), fill="#c96f40")
    d.ellipse((-w * 0.25, h * 0.645, w * 1.45, h * 1.85), fill="#b3592f")
    for i in range(4):
        y = h * (0.725 + i * 0.04)
        d.line([(w * t / 10, y + math.sin(t * 0.9 + i) * h * 0.008) for t in range(11)], fill="#c96f40", width=int(h * 0.006))
    # the ship, small and stubborn: a round hull with three lit windows and landing legs
    sx, sy, sr = w * 0.44, h * 0.475, w * 0.125
    d.ellipse((sx - sr, sy - sr * 0.72, sx + sr, sy + sr * 0.72), fill="#e6dcc6")
    d.pieslice((sx - sr, sy - sr * 0.72, sx + sr, sy + sr * 0.72), 0, 180, fill="#cbbd9f")
    d.rectangle((sx - sr * 1.04, sy - sr * 0.07, sx + sr * 1.04, sy + sr * 0.07), fill="#c96f40")
    for t in (-0.46, 0.0, 0.46):
        disc(sx + t * sr, sy - sr * 0.33, sr * 0.14, "#2a3750")
        disc(sx + t * sr, sy - sr * 0.33, sr * 0.10, "#ecc76a")
    for t in (-1, 1):
        d.polygon([(sx + t * sr * 0.5, sy + sr * 0.56), (sx + t * sr * 0.78, sy + sr * 1.02), (sx + t * sr * 0.62, sy + sr * 1.02), (sx + t * sr * 0.32, sy + sr * 0.64)], fill="#e6dcc6")
    d.line((sx, sy - sr * 0.7, sx, sy - sr * 1.08), fill="#e6dcc6", width=int(w * 0.007))
    disc(sx, sy - sr * 1.12, w * 0.009, "#ecc76a")
    K.text_fit(d, (w * 0.08, h * 0.77, w * 0.92, h * 0.9), "EKLİPS", "BarlowCondensed-Bold", "#e6dcc6")
    K.text_fit(d, (w * 0.14, h * 0.915, w * 0.86, h * 0.955), "TAŞ KUŞAĞI SEFERİ", "BarlowCondensed-Medium", "#e6dcc6")


def poster_rules(d, w, h, im):
    """Workshop rules with little drawings."""
    d.rectangle((0, 0, w, h), fill="#dfe0d3")
    d.rectangle((0, 0, w, h * 0.13), fill="#6d7f63")
    K.text_fit(d, (w * 0.08, h * 0.03, w * 0.92, h * 0.105), "ATÖLYE KURALLARI", "BarlowCondensed-Bold", "#e9e3d3")
    rules = ["Gözlük takılı mı?", "Önce dinle, sonra vur.", "Dikişi zorlama.", "Aleti yerine as.", "Çayı mattan uzak tut."]
    for i, t in enumerate(rules):
        y = h * (0.2 + i * 0.155)
        d.ellipse((w * 0.07, y, w * 0.07 + h * 0.085, y + h * 0.085), fill=ORANGE)
        K.text_fit(d, (w * 0.07, y + h * 0.014, w * 0.07 + h * 0.085, y + h * 0.071), str(i + 1), "BarlowCondensed-Bold", "#f0e8d8")
        K.text_fit(d, (w * 0.26, y + h * 0.014, w * 0.95, y + h * 0.074), t, "PatrickHand-Regular", INK, "lm", like=rules)
        d.line((w * 0.26, y + h * 0.1, w * 0.94, y + h * 0.1), fill="#b9bfae", width=int(h * 0.003))


# ==========================================================================================
# props_beam
# ==========================================================================================

def drone_desk(k):
    """The drone's flight desk: a low wrap-around desk with a round scope, two
    sticks, a trim lever, the dish that talks to the drone, and the seat in
    front of it."""
    k.rbox("navy", (1.5, 0.06, 0.62), (0, 0.03, -0.05), r=0.12, bevel=0.014)
    k.prism("cream", K.fillet([(0.26, 0.05, 0.02), (0.3, 0.72, 0.1), (0.16, 0.86, 0.06), (-0.3, 0.72, 0.05), (-0.3, 0.66, 0.02), (-0.06, 0.6, 0.12), (-0.02, 0.05, 0.02)]), -0.62, 0.62, "x", (0, 0, 0), 0.02, 3, name="Desk")
    for sx in (-1, 1):
        k.prism("orange", K.fillet([(0.27, 0.05, 0.02), (0.315, 0.73, 0.1), (0.165, 0.876, 0.06), (-0.32, 0.733, 0.05), (-0.32, 0.648, 0.02), (-0.075, 0.59, 0.12), (-0.035, 0.05, 0.02)]), sx * 0.645 - 0.035, sx * 0.645 + 0.035, "x", (0, 0, 0), 0.012, 3, name="Cheek")
    # sloped top runs from (z -.16, y .86) to (z .3, y .72)
    n = Vector((0, 0.46, 0.14)).normalized()
    up = Vector((0, 0.14, -0.46)).normalized()
    m = Matrix((X, tuple(n), tuple(Vector(X).cross(n)))).transposed().to_4x4()

    def on(x, t):
        return Vector((x, 0.735 + 0.107 * t, 0.25 - 0.352 * t))
    # scope
    c = on(0, 0.62)
    k.lathe("charcoal", [(0, 0), (0.17, 0, 0.006), (0.175, 0.03, 0.01), (0.155, 0.038, 0.006), (0.15, 0.03), (0, 0.03)], c, n, 44)
    k.decal(k.sheet.draw(420, 420, scope_art), (0.298, 0.298), c + n * 0.0302, n, up, "screen", r=0.1489)
    k.torus("orange", 0.171, 0.0085, c + n * 0.034, n, 44, 8)
    # sticks
    for sx in (-1, 1):
        p = on(sx * 0.36, 0.36)
        k.lathe("charcoal", [(0, 0), (0.062, 0, 0.005), (0.055, 0.018, 0.01), (0.028, 0.03, 0.01), (0.02, 0.042)], p, n, 28)
        k.tube("steel_soft", [p + n * 0.03, p + n * 0.09 + Vector((0, 0, 0.004)), p + n * 0.13], 0.011, 10, 3)
        k.blob("orange" if sx > 0 else "navy", (0.05, 0.105, 0.052), p + n * 0.175, 0.75, 0.9, 22, 14, rot=m)
        k.cyl("glow_yellow", 0.009, 0.008, 0.008, p + n * 0.228, n, 14, 0.002)
        for i in range(3):
            button(k, on(sx * (0.28 + i * 0.07), 0.86), n, 0.015, ["glow_cyan", "glow_yellow", "socket"][(i + (sx > 0)) % 3], 0.009)
    # charge lever with a scale
    k.box("charcoal", (0.03, 0.004, 0.24), on(0.53, 0.55) + n * 0.002, 0.001, 1, rot=m)
    k.tube("steel_soft", [on(0.53, 0.42), on(0.53, 0.42) + n * 0.09 + Vector((0, 0, 0.02))], 0.008, 8, 1)
    k.blob("orange", (0.075, 0.032, 0.036), on(0.53, 0.42) + n * 0.1 + Vector((0, 0, 0.02)), 0.6, 0.6, 18, 10)
    k.decal(k.sheet.draw(60, 330, charge_scale), (0.04, 0.22), on(0.575, 0.55), n, up, "cream")
    k.decal(k.sheet.draw(330, 60, K.stencil("DRON KUMANDASI")), (0.27, 0.049), on(-0.36, 0.09), n, up, "cream")
    k.decal(k.sheet.draw(200, 200, K.note("pil azsa", "uzağa", "gitme")), (0.085, 0.085), on(-0.53, 0.55), n, up + Vector((0.15, 0, 0)), "cream", lift=0.0012)
    # the dish on the window side, aimed out at the belt
    k.prism("steel_mid", K.fillet([(-0.05, 0.72, 0), (0.05, 0.72, 0), (0.026, 0.90, 0.02), (-0.026, 0.90, 0.02)]), -0.27, -0.2, "z", (0, 0, 0), 0.006, 2)
    k.lathe("slate", [(0, -0.040), (0.034, -0.040, 0.005), (0.034, 0.040, 0.005), (0, 0.040)], (0, 0.915, -0.235), X, 26, k=3, name="Hinge")
    for sx in (-1, 1):
        k.lathe("orange", [(0, 0), (0.024, 0, 0.003), (0.022, 0.012, 0.004), (0, 0.013)], (sx * 0.040, 0.915, -0.235), (sx, 0, 0), 22, k=2)
    with k.at((0, 0.960, -0.285), yaw=-12, pitch=16):
        k.lathe("cream", [(0, 0.030), (0.040, 0.028, 0.006), (0.098, 0.004, 0.010), (0.150, -0.046, 0.005), (0.143, -0.050), (0.092, -0.008), (0.040, 0.012), (0, 0.014)], (0, 0, 0), Z, 52, k=4, name="Dish")
        k.torus("orange", 0.1470, 0.0062, (0, 0, -0.047), Z, 52, 8)
        k.lathe("navy", [(0, 0.028), (0.030, 0.028, 0.004), (0.026, 0.060, 0.006), (0, 0.062)], (0, 0, 0), Z, 26, k=3)
        tip = Vector((0, 0, -0.118))
        for i in range(3):
            a = math.tau * i / 3 + 0.5
            k.tube("steel_soft", [(math.cos(a) * 0.104, math.sin(a) * 0.104, -0.013), tuple(tip)], 0.0036, 8, 1, smooth=False)
        k.lathe("orange", [(0, -0.018), (0.014, -0.018, 0.003), (0.017, 0.008, 0.004), (0.010, 0.020, 0.003), (0, 0.021)], tuple(tip), Z, 24, k=3)
    for sx in (-1, 1):
        k.cable([(sx * 0.02, 0.90, -0.20), (sx * 0.2, 0.9, -0.22), (sx * 0.34, 0.66, -0.3), (sx * 0.4, 0.3, -0.31), (sx * 0.5, 0.03, -0.33)], 0.014, "cloth_orange" if sx < 0 else "rubber")


def scope_art(d, w, h, im):
    d.ellipse((0, 0, w, h), fill="#28313c")
    for r in (0.94, 0.68, 0.4):
        d.ellipse((w * (0.5 - r / 2), h * (0.5 - r / 2), w * (0.5 + r / 2), h * (0.5 + r / 2)), outline="#4f7f86", width=int(w * 0.007))
    d.line((w * 0.03, h * 0.5, w * 0.97, h * 0.5), fill="#466f78", width=int(w * 0.005))
    d.line((w * 0.5, h * 0.03, w * 0.5, h * 0.97), fill="#466f78", width=int(w * 0.005))
    d.pieslice((w * 0.03, h * 0.03, w * 0.97, h * 0.97), -70, -38, fill="#37545c")
    for x, y, s in ((0.66, 0.24, 0.026), (0.33, 0.37, 0.018), (0.72, 0.62, 0.015), (0.42, 0.76, 0.022)):
        d.ellipse((w * (x - s), h * (y - s), w * (x + s), h * (y + s)), fill=YELLOW if s > 0.025 else CYAN)
    d.rectangle((w * 0.61, h * 0.19, w * 0.71, h * 0.29), outline=YELLOW, width=int(w * 0.008))


def charge_scale(d, w, h, im):
    for i in range(9):
        y = h * (0.03 + 0.94 * i / 8)
        c = ORANGE if i < 3 else INK
        d.line((0, y, w * (0.75 if i % 2 == 0 else 0.45), y), fill=c, width=int(h * 0.012))


def pilot_seat(k):
    """Low pilot seat on a rail."""
    k.rbox("charcoal", (0.36, 0.05, 0.5), (0, 0.025, 0), r=0.05, bevel=0.01)
    k.lathe("steel_mid", [(0.09, 0), (0.05, 0.05, 0.03), (0.045, 0.28)], (0, 0.05, 0), Y, 26)

    def dish(co):
        return (co.x, co.y - 0.03 * (1 - (co.x / 0.25) ** 2) * (1 if co.y > 0 else 0.2), co.z)
    k.blob("cloth_orange", (0.5, 0.13, 0.5), (0, 0.39, 0.0), 0.42, 0.5, 36, 14, fn=dish)

    def back(co):
        return (co.x, co.y, co.z - 0.06 * (co.x / 0.24) ** 2)
    k.blob("cloth_orange", (0.48, 0.5, 0.13), (0, 0.7, 0.24), 0.45, 0.42, 36, 16, fn=back, rot=rx(9))
    k.blob("cream", (0.42, 0.44, 0.1), (0, 0.69, 0.285), 0.5, 0.45, 30, 14, fn=back, rot=rx(9))
    for sx in (-1, 1):
        k.tube("steel_mid", [(sx * 0.2, 0.36, 0.12), (sx * 0.275, 0.42, 0.1), (sx * 0.285, 0.53, 0.05)], 0.014, 10, 5)
        k.rbox("navy", (0.06, 0.035, 0.26), (sx * 0.285, 0.545, -0.01), r=0.02, axis="y", bevel=0.01)


def sling_load(k):
    """What hangs from the gantry hook: a big wrapped boulder in a rope sling
    (origin = the hook point, the load hangs below)."""
    rnd = random.Random(9)
    r = 0.44
    cuts = [(Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized(), rnd.uniform(0.74, 0.93)) for _ in range(16)]

    def fn(co):
        v = Vector((co.x / r, co.y / r, co.z / r))
        for nn, dd in cuts:
            t = v.dot(nn)
            if t > dd:
                v -= nn * (t - dd) * 0.88
        return v * r
    c = Vector((0, -1.02, 0))
    k.blob("stone_blue", (2 * r, 1.7 * r, 1.8 * r), c, 1, 1, 40, 26, fn=fn, name="Boulder")
    k.torus("steel_soft", 0.045, 0.012, (0, -0.05, 0), Z, 22, 8)
    for i in range(6):
        a = math.tau * i / 6 + 0.2
        cc, ss = math.cos(a), math.sin(a)
        pts = [(0, -0.09, 0), (cc * 0.2, -0.42, ss * 0.19), (cc * r * 0.93, -0.86, ss * r * 0.86), (cc * r * 0.98, -1.05, ss * r * 0.9), (cc * r * 0.72, -1.32, ss * r * 0.66), (0, -1.42, 0)]
        k.tube("cloth_orange", pts, 0.0125, 8, 6)
    for y, rr in ((-0.8, 0.9), (-1.14, 0.98)):
        k.tube("cloth_orange", [(math.cos(a) * r * rr, y + 0.01 * math.sin(a * 3), math.sin(a) * r * rr * 0.92) for a in [math.tau * i / 14 for i in range(14)]], 0.0115, 8, 3, True)
    # a card tied to the upper rope
    with k.at((0.125, -0.905, 0.402), yaw=16):
        k.rbox("paper", (0.128, 0.158, 0.003), (0, 0, 0), r=0.014, axis="z", bevel=0.0008, segs=1)
        k.decal(k.sheet.draw(200, 248, tag_art), (0.122, 0.152), (0, 0, 0.0015), Z, Y, "paper", r=0.011, lift=0.0004)
        k.torus("brass", 0.0075, 0.0022, (0, 0.063, 0.0022), Z, 18, 6)
        k.tube("cloth_cream", [(0, 0.060, 0.004), (0.002, 0.082, 0.006), (0.004, 0.112, -0.022), (-0.002, 0.122, -0.052)], 0.0021, 6, 4)


def tag_art(d, w, h, im):
    d.rectangle((0, 0, w, h), fill="#e2d4a8")
    d.ellipse((w * 0.44, h * 0.035, w * 0.56, h * 0.13), fill="#7a6a4a")
    d.line((w * 0.1, h * 0.2, w * 0.9, h * 0.2), fill=ORANGE, width=max(1, int(h * 0.012)))
    K.text_fit(d, (w * 0.08, h * 0.24, w * 0.92, h * 0.46), "BUNA", "PatrickHand-Regular", INK, like=["DOKUNMA"])
    K.text_fit(d, (w * 0.08, h * 0.46, w * 0.92, h * 0.68), "DOKUNMA", "PatrickHand-Regular", ORANGE, like=["BUNA"])
    K.text_fit(d, (w * 0.08, h * 0.74, w * 0.92, h * 0.88), "kendi geldi", "PatrickHand-Regular", INK)


def pallet(k):
    for z in (-0.32, 0.0, 0.32):
        for x in (-0.4, 0.0, 0.4):
            k.box("wood_dark", (0.12, 0.09, 0.09), (x, 0.063, z), 0.006, 1)
        k.box("wood", (0.98, 0.018, 0.09), (0, 0.01, z), 0.004, 1)
    for i in range(7):
        k.box("wood", (0.105, 0.02, 0.8), (-0.43 + i * 0.1433, 0.118, 0), 0.004, 1, tint=[1.0, 0.92, 1.06, 0.96, 1.02, 0.9, 1.0][i])


def barrel(k):
    """Rounded drum with two hoops."""
    k.lathe("navy_soft", [(0, 0), (0.2, 0, 0.02), (0.235, 0.05, 0.06), (0.24, 0.35, 0.3), (0.235, 0.65, 0.06), (0.2, 0.7, 0.02), (0.18, 0.7), (0.176, 0.685), (0, 0.685)], (0, 0, 0), Y, 40, name="Drum")
    for y in (0.17, 0.53):
        k.torus("orange", 0.2385, 0.011, (0, y, 0), Y, 40, 8)
    k.cyl("charcoal", 0.026, 0.026, 0.016, (0.09, 0.692, 0.05), Y, 18, 0.003)
    k.cyl("charcoal", 0.018, 0.018, 0.012, (-0.1, 0.691, -0.05), Y, 16, 0.003)
    def label(d, w, h, im):
        d.rectangle((0, 0, w, h), fill=CREAM)
        K.text_fit(d, (w * 0.08, h * 0.14, w * 0.6, h * 0.86), "SU", "BarlowCondensed-Bold", INK)
        cx, cy, r = w * 0.79, h * 0.56, h * 0.2
        d.polygon([(cx, cy - r * 2.0)] + [(cx + r * math.cos(a), cy + r * math.sin(a)) for a in [math.radians(-28 + 236 * i / 14) for i in range(15)]], fill="#4a8791")
    k.wrap(k.sheet.draw(300, 160, label), (0.26, 0.139), 0.24, (0, 0.35, 0), Y, Z, "cream", segs=14)


def canister(k):
    """Fuel can with a carrying bridge."""
    k.rbox("orange", (0.32, 0.38, 0.16), (0, 0.2, 0), r=0.055, axis="z", bevel=0.018, segs=3)
    k.rbox("orange_dark", (0.2, 0.22, 0.008), (0, 0.19, 0.079), r=0.03, axis="z", bevel=0.003)
    k.tube("orange", [(-0.09, 0.38, 0), (-0.085, 0.44, 0), (0.0, 0.452, 0), (0.06, 0.44, 0), (0.065, 0.38, 0)], 0.016, 10, 6)
    k.lathe("charcoal", [(0, 0), (0.032, 0, 0.004), (0.032, 0.035, 0.006), (0, 0.038)], (0.12, 0.385, 0), (0.35, 1, 0), 22, bumps=(12, 0.03))
    k.decal(k.sheet.draw(130, 130, drop_mark), (0.11, 0.11), (0, 0.19, 0.083), Z, Y, "orange_dark")


def drop_mark(d, w, h, im):
    pts = [(0.5, 0.06)] + [(0.5 + 0.3 * math.cos(a), 0.62 + 0.3 * math.sin(a)) for a in [math.radians(-25 + 230 * i / 14) for i in range(15)]]
    d.polygon([(x * w, y * h) for x, y in pts], fill=CREAM)


def hanging_plant(k):
    """Macrame pot with a long trailing plant (origin = ceiling hook)."""
    rnd = random.Random(15)
    y = -0.85
    k.lathe("cream", [(0, 0), (0.09, 0, 0.03), (0.135, 0.09, 0.05), (0.12, 0.17, 0.01), (0.11, 0.17), (0.105, 0.14), (0, 0.14)], (0, y, 0), Y, 32)
    k.torus("orange", 0.135, 0.004, (0, y + 0.095, 0), Y, 32, 6)
    k.lathe("soil", [(0, 0.148), (0.108, 0.145)], (0, y, 0), Y, 18, k=1)
    for i in range(4):
        a = math.tau * i / 4 + 0.4
        k.tube("cloth_cream", [(0, 0, 0), (math.cos(a) * 0.05, -0.3, math.sin(a) * 0.05), (math.cos(a) * 0.137, y + 0.14, math.sin(a) * 0.137), (math.cos(a) * 0.12, y + 0.03, math.sin(a) * 0.12), (0, y - 0.03, 0)], 0.0045, 6, 5)
    k.tube("cloth_cream", [(0, y - 0.03, 0), (0.005, y - 0.13, 0.004), (-0.004, y - 0.22, 0)], 0.012, 7, 3, rfn=lambda t: 1.0 + 0.5 * t)
    for v in range(9):
        a = v * 2.4
        cc, ss = math.cos(a), math.sin(a)
        ln = rnd.uniform(0.35, 0.85)
        pts = [(cc * 0.05, y + 0.15, ss * 0.05), (cc * 0.13, y + 0.2, ss * 0.13), (cc * 0.17, y + 0.1, ss * 0.17)] + [(cc * (0.175 + 0.02 * math.sin(i)), y + 0.1 - ln * i / 5, ss * (0.175 + 0.02 * math.cos(i))) for i in range(1, 6)]
        k.tube("leaf_dark", pts, 0.003, 5, 3)
        for i in range(12):
            t = i / 11
            s = 1 if i % 2 else -1
            pp = Vector((cc * 0.175, y + 0.13 - (ln + 0.02) * t, ss * 0.175))
            k.leaf(rnd.choice(["leaf", "leaf_light", "leaf_dark"]), pp, (cc * 0.6 - ss * s * 0.8, 0.2, ss * 0.6 + cc * s * 0.8), rnd.uniform(0.05, 0.075), 0.045, 1.0, 4)


def pendant_lamp(k):
    """Hanging work lamp (origin = ceiling hook)."""
    k.tube("rubber", [(0, 0, 0), (0.004, -0.4, 0), (0, -0.78, 0)], 0.006, 7, 4)
    k.lathe("charcoal", [(0, 0), (0.028, 0, 0.004), (0.03, -0.05, 0.004), (0, -0.05)], (0, -0.74, 0), Y, 20)
    k.lathe("orange", [(0.03, -0.78), (0.06, -0.8, 0.03), (0.19, -0.92, 0.03), (0.2, -0.95, 0.004), (0.192, -0.95), (0.182, -0.925), (0.055, -0.81), (0.03, -0.8)], (0, 0, 0), Y, 40, name="Shade", k=5)
    k.blob("glow_warm", (0.09, 0.1, 0.09), (0, -0.865, 0), seg=20, rings=12)


def tall_plant(k):
    """Big-leafed plant in a floor pot."""
    plant_pot(k, (0, 0, 0), 0.19, "cream", 12, 0)
    k.torus("orange", 0.176, 0.006, (0, 0.2, 0), Y, 34, 6)
    rnd = random.Random(44)
    for i in range(13):
        a = i * 2.4
        cc, ss = math.cos(a), math.sin(a)
        h = rnd.uniform(0.45, 1.05)
        lean = rnd.uniform(0.12, 0.34)
        top = Vector((cc * lean, 0.3 + h, ss * lean))
        k.tube("leaf_dark", [(cc * 0.03, 0.28, ss * 0.03), (cc * lean * 0.4, 0.3 + h * 0.6, ss * lean * 0.4), top], 0.0085, 7, 5, rfn=lambda t: 1.1 - 0.5 * t)
        for j in range(3):
            aa = a + (j - 1) * 0.75
            k.leaf(rnd.choice(["leaf", "leaf_light", "leaf"]), top, (math.cos(aa), 0.75 - 0.3 * abs(j - 1), math.sin(aa)), rnd.uniform(0.26, 0.38), rnd.uniform(0.11, 0.16), rnd.uniform(0.9, 1.5), 6, 0.22)


# --- the upper walls ---------------------------------------------------------------------------

def letters(k, text, kind, height, centre, depth, bevel=0.006, font_name="BarlowCondensed-Bold", spacing=1.04, name="Letters"):
    """Raised lettering: the font's outlines as solid letters, front face toward +z.
    Answers its width and, per letter, two points well inside its strokes."""
    import bpy
    from mathutils.bvhtree import BVHTree
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = text
    cu.font = bpy.data.fonts.load(os.path.join(K.FONTS, font_name + ".ttf"), check_existing=True)
    cu.size = 1.0
    cu.space_character = spacing
    cu.resolution_u = 6
    cu.extrude = 0.5
    ob = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(ob)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1.0), verts=bm.verts, edges=bm.edges)
    xs, ys = [v.co.x for v in bm.verts], [v.co.y for v in bm.verts]
    cap = 0.70                                             # height of a capital in this font
    s = height / cap
    for v in bm.verts:
        v.co = Vector(((v.co.x - (min(xs) + max(xs)) / 2) * s + centre[0], v.co.y * s + centre[1], v.co.z * depth + depth / 2 + centre[2]))
    w = (max(xs) - min(xs)) * s
    # where a pin can hold a letter: behind a stroke, with room on every side
    tree = BVHTree.FromBMesh(bm)
    left, pins = set(bm.verts), []
    while left:
        part, todo = set(), [left.pop()]
        while todo:
            v = todo.pop()
            part.add(v)
            for e in v.link_edges:
                o = e.other_vert(v)
                if o in left:
                    left.remove(o)
                    todo.append(o)
        px, py = [v.co.x for v in part], [v.co.y for v in part]
        ok = []
        for i in range(25):
            for j in range(25):
                x, y = min(px) + (max(px) - min(px)) * i / 24, min(py) + (max(py) - min(py)) * j / 24
                m = height * 0.05
                if all(tree.ray_cast(Vector((x + dx, y + dy, -9)), Vector((0, 0, 1)))[0] for dx, dy in ((-m, 0), (m, 0), (0, -m), (0, m))):
                    ok.append((x, y))
        if ok and max(py) - min(py) > height * 0.3:
            pins += [max(ok, key=lambda p: p[1] - p[0] * 0.3), min(ok, key=lambda p: p[1] + p[0] * 0.3)]
    k.add(bm, kind, name, bevel, 2)
    return w, pins


def sign_ship(k):
    """The ship's name over the windows: navy letters on standoffs, its badge
    beside them (a dark sun, the light coming back round one edge), a warm
    light line below (origin: wall plane, centre)."""
    ey = 0.0
    w, pins = letters(k, "EKL\u0130PS", "navy", 0.66, (0.42, ey - 0.25, 0.05), 0.055, 0.008)          # capitals come out 0.50 m tall
    for x, y in pins:
        k.cyl("steel_soft", 0.012, 0.012, 0.05, (x, y, 0.026), Z, 10, 0.0)
    ex = 0.42 - w / 2 - 0.62
    k.cyl("orange", 0.40, 0.40, 0.05, (ex, ey, 0.05), Z, 56, 0.012, 2, name="Plate")
    k.torus("navy", 0.36, 0.012, (ex, ey, 0.078), Z, 56, 8)
    # the corona glows behind the dark disc; the disc sits low and to the left of it
    k.cyl("glow_yellow", 0.262, 0.262, 0.018, (ex, ey, 0.082), Z, 64, 0.004, 2, name="Corona")
    k.lathe("gasket", [(0.0, 0.0), (0.232, 0.0, 0.003), (0.224, 0.018, 0.012), (0.14, 0.040, 0.05), (0.0, 0.050)], (ex - 0.024, ey - 0.024, 0.0905), Z, 64, name="DarkSun", k=5)
    q = 0.226 * math.sqrt(0.5)
    k.prism("glow_warm", [(x, -y) for x, y in K.star4(0, 0, 0.165, 0.130, 0.030, -math.pi / 4)], 0.0, 0.020, "z", (ex + q, ey + q, 0.114), 0.003, 2, name="Flare")
    k.cyl("glow_warm", 0.040, 0.036, 0.026, (ex + q, ey + q, 0.125), Z, 24, 0.004, name="FlareHeart")
    k.cyl("orange", 0.016, 0.016, 0.024, (ex + q, ey + q, 0.102), Z, 12, 0.0, name="FlarePost")
    for s in (-1, 1):
        k.cyl("steel_soft", 0.013, 0.01, 0.014, (ex + s * 0.36 * 0.92, ey, 0.082), Z, 12, 0.002)
    k.box("slate", (w + 1.42, 0.05, 0.05), (0.08, -0.53, 0.03), 0.008, name="Rail")
    k.box("glow_warm", (w + 1.36, 0.022, 0.02), (0.08, -0.507, 0.058), 0.004, name="Glow")


def duct_run(k):
    """Round air duct hanging under the vault, 2.88 m long, with one round
    outlet looking down (origin: middle of the duct)."""
    L, r = 2.88, 0.15
    prof = []
    n = 24
    for i in range(n + 1):
        z = -L / 2 + L * i / n
        prof.append((r + (0.0035 if i % 2 else 0.0), z))
    k.lathe("cream_soft", [(r * 0.94, -L / 2)] + prof + [(r * 0.94, L / 2)], (0, 0, 0), Z, 30, name="Duct", k=1)
    for z in (-L / 2 + 0.03, L / 2 - 0.03):
        k.lathe("orange", [(r, -0.028), (r + 0.016, -0.026, 0.003), (r + 0.016, 0.026, 0.003), (r, 0.028)], (0, 0, z), Z, 30, name="Collar", k=2)
    for z in (-0.95, 0.95):
        k.lathe("charcoal", [(r, -0.014), (r + 0.008, -0.013, 0.002), (r + 0.008, 0.013, 0.002), (r, 0.014)], (0, 0, z), Z, 30, name="Strap", k=2)
        k.cyl("steel_soft", 0.006, 0.006, 0.26, (0, r + 0.12, z), Y, 8, 0.0, name="Rod")
    # outlet: a flared cup with rings, turned toward the room
    with k.at((0.0, -r * 0.7, 0.0), roll=0.0):
        k.lathe("cream", [(0.085, 0.03), (0.085, -0.04), (0.115, -0.11, 0.02), (0.128, -0.125, 0.006), (0.118, -0.128), (0.075, -0.05)], (0, 0, 0), Y, 28, name="Outlet", k=3)
        for q in (0.035, 0.07):
            k.torus("charcoal", q, 0.004, (0, -0.095, 0), Y, 22, 6)
        for a in range(4):
            with k.at((0, -0.095, 0), yaw=a * 45):
                k.box("charcoal", (0.19, 0.006, 0.006), (0, 0, 0), 0.0)


def wall_fan(k):
    """Big ventilation ring on the upper wall; the blades are a mesh of their own."""
    R = 0.42
    k.lathe("cream", [(R - 0.03, 0.0), (R + 0.09, 0.0), (R + 0.09, 0.05, 0.012), (R + 0.03, 0.10, 0.02), (R - 0.02, 0.10, 0.01), (R - 0.035, 0.0)], (0, 0, 0), Z, 56, name="Ring", k=4)
    k.torus("orange", R + 0.035, 0.012, (0, 0, 0.098), Z, 56, 8)
    k.cyl("gasket", R, R, 0.012, (0, 0, 0.006), Z, 48, 0.0, name="Dark")
    for i in range(8):
        a = i * math.tau / 8 + 0.2
        k.cyl("steel_soft", 0.013, 0.011, 0.012, (math.cos(a) * (R + 0.065), math.sin(a) * (R + 0.065), 0.058), Z, 10, 0.002, 1)
    for a in range(3):                                                          # guard
        k.torus("charcoal", R * (0.36 + 0.3 * a), 0.006, (0, 0, 0.118), Z, 48, 6)
    for a in range(4):
        with k.at((0, 0, 0.114), roll=a * 45 + 22.5):
            k.box("charcoal", (R * 2 - 0.02, 0.010, 0.010), (0, 0, 0), 0.002, 1)
    k.cyl("slate", 0.07, 0.06, 0.03, (0, 0, 0.128), Z, 26, 0.006)


def fan_blades(k):
    R = 0.40
    k.cyl("slate", 0.085, 0.075, 0.06, (0, 0, 0.0), Z, 26, 0.008)
    for i in range(5):
        with k.at((0, 0, 0), roll=i * 72):
            pts = [(0.05, -0.03), (0.16, -0.085), (R * 0.92, -0.10), (R * 0.98, 0.0), (R * 0.9, 0.075), (0.16, 0.055), (0.05, 0.03)]
            with k.at((0, 0, 0), m=rx(24)):
                k.prism("orange_soft", K.fillet([(x, y, 0.02) if i_ in (2, 3, 4) else (x, y, 0.0) for i_, (x, y) in enumerate(pts)]), -0.004, 0.004, "z", bevel=0.002, segs=1, name="Blade")


def dock_beacon(k):
    """Signal lamp over the airlock: dark until somebody docks (the game
    lights the dome). Origin: wall plane, middle."""
    k.rbox("cream", (0.62, 0.20, 0.05), (0, 0, 0.025), 0.05, "z", 0.008, name="Plate")
    k.rbox("slate", (0.30, 0.13, 0.02), (-0.13, 0, 0.056), 0.025, "z", 0.004, name="Panel")
    k.decal(k.sheet.draw(256, 110, dock_art), (0.27, 0.105), (-0.13, 0, 0.0665), Z, Y, "slate")
    k.cyl("charcoal", 0.075, 0.07, 0.03, (0.19, 0, 0.062), Z, 30, 0.006)
    for a in range(3):
        with k.at((0.19, 0, 0.12), roll=a * 60):
            k.tube("steel_soft", [(-0.066, 0, -0.045), (-0.066, 0, 0.01), (0, 0, 0.05), (0.066, 0, 0.01), (0.066, 0, -0.045)], 0.0045, 7, 6, name="Cage")


def beacon_dome(k):
    k.lathe("orange", [(0.0, 0.092), (0.03, 0.088, 0.01), (0.052, 0.062, 0.016), (0.054, 0.0), (0.0, 0.0)], (0, 0, 0), Z, 28, name="Dome", k=5)


def dock_art(d, w, h, im):
    d.rectangle((0, 0, w, h), fill="#2e3540")
    d.rounded_rectangle((w * 0.04, h * 0.12, w * 0.38, h * 0.88), h * 0.1, outline="#7fd3d6", width=int(h * 0.05))
    d.line((w * 0.21, h * 0.12, w * 0.21, h * 0.88), fill="#7fd3d6", width=int(h * 0.04))
    K.text_fit(d, (w * 0.44, h * 0.14, w * 0.96, h * 0.52), "HAVA", "BarlowCondensed-Bold", CREAM, "lm", like=["KİLİDİ"])
    K.text_fit(d, (w * 0.44, h * 0.5, w * 0.96, h * 0.88), "KİLİDİ", "BarlowCondensed-Bold", CREAM, "lm", like=["HAVA"])


KITS = {
    "props_bench": ({"ToolRail": tool_rail, "ToolChest": tool_chest, "MachineStand": machine_stand, "Stool": stool, "Mug": mug, "Notebook": notebook, "Radio": radio,
                     "Kettle": kettle, "PowderRack": powder_box, "Goggles": goggles}, 2048,
                    dict(density={"ToolRail": 1.5, "Mug": 1.7, "Notebook": 1.8, "Radio": 1.4, "Kettle": 1.4, "PowderRack": 1.6, "Goggles": 1.4}, edge_r=0.003, ao_distance=0.06, grain=110.0)),
    "props_left": ({"TradeKiosk": trade_kiosk, "CrateL": crate_l, "CrateM": crate_m, "CrateS": crate_s, "CargoCart": cargo_cart, "JarShelf": jar_shelf,
                    "PartsDrawers": parts_drawers, "GasBottles": gas_bottles, "CableReel": cable_reel, "Ladder": ladder}, 2048,
                   dict(density={"TradeKiosk": 1.25}, edge_r=0.005)),
    "props_right": ({"SampleShelfA": lambda k: sample_shelf(k, 0), "SampleShelfB": lambda k: sample_shelf(k, 1), "OreBin": ore_bin, "HydroPlanter": hydro_planter,
                     "ResearchConsole": research_console, "DeskChair": desk_chair, "TallPlant": tall_plant}, 2048, dict(density={"ResearchConsole": 1.3}, edge_r=0.005)),
    "props_nooks": ({"Lockers": lockers, "SuitRack": suit_rack, "CornerBench": corner_bench, "SideTable": side_table, "Rug": rug, "PegBoard": peg_board, "StarChart": star_chart,
                     "WallCables": wall_cables, "Bollard": bollard, "Extinguisher": extinguisher, "FirstAid": first_aid, "WallClock": wall_clock, "Whiteboard": whiteboard,
                     "PosterStones": poster(poster_crystals), "PosterShip": poster(poster_ship), "PosterRules": poster(poster_rules, 0.5, 0.7)}, 2048,
                    dict(density={"SuitRack": 1.2, "PegBoard": 1.2}, edge_r=0.005, sheet_size=3072)),
    "props_beam": ({"DroneDesk": drone_desk, "PilotSeat": pilot_seat, "SlingLoad": sling_load, "Pallet": pallet, "Barrel": barrel, "Canister": canister,
                    "HangingPlant": hanging_plant, "PendantLamp": pendant_lamp}, 2048, dict(density={"DroneDesk": 1.3}, edge_r=0.005)),
    "props_upper": ({"SignShip": sign_ship, "DuctRun": duct_run, "WallFan": wall_fan, "FanBlades": fan_blades, "DockBeacon": dock_beacon, "BeaconDome": beacon_dome},
                    2048, dict(density={"DockBeacon": 1.8, "BeaconDome": 1.5, "DuctRun": 0.8}, edge_r=0.005)),
}


def main(argv):
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--module", default="")
    ap.add_argument("--draft", default="")
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--size", type=int, default=0)
    ap.add_argument("--views", default="32,22")
    ap.add_argument("--tile", type=int, default=430)
    a = ap.parse_args(argv)
    names = [n for n in KITS if not a.only or n in a.only.split(",")]
    for n in names:
        mods, size, opts = KITS[n]
        if a.module:
            mods = {m: f for m, f in mods.items() if m in a.module.split(",")}
        if not mods:
            continue
        K.C.clear_scene()
        if a.draft:
            views = tuple(tuple(float(q) for q in v.split(",")) for v in a.views.split(";"))
            K.draft(n, mods, os.path.join(a.draft, n + ("_" + a.module.replace(",", "_")[:40] if a.module else "") + ".png"), a.tile, 16, views, opts.get("sheet_size", 2048), 4)
            continue
        objs = K.bake_kit(n, mods, a.size or size, a.out, **opts)
        for o in objs:
            print("PROP", n, o.name, K.W.tri_count(o))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
