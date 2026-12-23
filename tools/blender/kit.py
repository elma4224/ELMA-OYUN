"""Modelling kit for the station's props: chunky, rounded, toy-like shapes with
printed labels, screens and stickers (used by build_hangar_props.py and later
prop scripts).

    k = Kit(Sheet())
    with k.at((0, 0.9, 0), yaw=20):
        k.rbox("cream", (0.4, 0.2, 0.3), (0, 0.1, 0), r=0.05)
        k.decal(k.sheet.draw(200, 60, stencil("03")), (0.1, 0.03), (0, 0.1, 0.15))
    bake_kit("bench_zone", {"ToolCart": tool_cart, ...}, 2048, out_dir)

Every shape is written in Godot axes (x right, y up, z toward the viewer) and
real metres, in the frame opened by Kit.at(). A shape becomes a "part" with its
palette colour and PBR values as colour attributes (build_workbench.KINDS).
Printed art is drawn with PIL on a Sheet and mapped through a second UV layer
("PrintUV"); it is baked into the same atlas, so the .glb keeps one texture set.

The bake material adds the station's hand-finished look on top of the palette:
edges catch a little light, corners gather soft cavity shade, big surfaces vary
slightly and get a touch darker toward the floor. Clean, never dirty.
"""

from __future__ import annotations

import math
import os
import random
import sys
from contextlib import contextmanager

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402
import build_workbench as W  # noqa: E402

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
FONTS = os.path.join(REPO, "assets", "fonts")
S = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # Godot -> Blender

# colours beyond the workbench set (sRGB hex); all inside the soft station palette
W.KINDS.update({
    "cream_dark": {"c": "c0b8a8", "r": 0.84},
    "cream_soft": {"c": "ddd6c8", "r": 0.86},
    "navy": {"c": "33425c", "r": 0.8},
    "navy_soft": {"c": C.PALETTE["TRAY_BLUE"], "r": 0.82},
    "orange_soft": {"c": "d4875a", "r": 0.8},
    "gasket": {"c": "262b31", "r": 0.92},
    "tyre": {"c": "2d3238", "r": 0.94},
    "brass": {"c": "bf9a5c", "r": 0.36, "m": 0.78},
    "copper": {"c": "b5744f", "r": 0.38, "m": 0.78},
    "steel_soft": {"c": "8b939c", "r": 0.42, "m": 0.78},
    "screen": {"c": "2e3540", "r": 0.42, "e": 0.85},
    "screen_off": {"c": "343b46", "r": 0.35},
    "glow_cyan": {"c": C.PALETTE["LED_CYAN"], "r": 0.5, "e": 0.75},
    "glow_yellow": {"c": C.PALETTE["LED_YELLOW"], "r": 0.5, "e": 0.8},
    "glow_warm": {"c": "f0cf9c", "r": 0.5, "e": 1.0},
    "glow_heat": {"c": "e08a4c", "r": 0.5, "e": 0.8},
    "glow_green": {"c": "a9cf9a", "r": 0.5, "e": 0.55},
    "wood": {"c": "a97a50", "r": 0.72, "wood": 1.0},
    "wood_dark": {"c": "7d583c", "r": 0.74, "wood": 1.0},
    "cloth_orange": {"c": "c4714a", "r": 0.94, "cloth": 1.0},
    "cloth_navy": {"c": "41506b", "r": 0.95, "cloth": 1.0},
    "cloth_cream": {"c": "cfc6b4", "r": 0.95, "cloth": 1.0},
    "cloth_green": {"c": "6d7f63", "r": 0.95, "cloth": 1.0},
    "felt": {"c": "b9ae9a", "r": 0.96, "cloth": 0.6},
    "bristle": {"c": "cdb98f", "r": 0.9, "wood": 0.6},
    "paper": {"c": "e2dac8", "r": 0.92},
    "leaf": {"c": "6b8a55", "r": 0.7},
    "leaf_light": {"c": "8caa68", "r": 0.68},
    "leaf_dark": {"c": "4d6a47", "r": 0.72},
    "soil": {"c": "55443a", "r": 0.96},
    "terracotta": {"c": "b9704e", "r": 0.86},
    "tint_glass": {"c": "8fa6ad", "r": 0.16},
    "alien_violet": {"c": "8a6cb4", "r": 0.5},
    "powder_amber": {"c": "dc9c50", "r": 0.95},
    "powder_white": {"c": "e2e0d8", "r": 0.95},
    "powder_teal": {"c": "5fb3ac", "r": 0.95},
    "powder_violet": {"c": "8d6fc0", "r": 0.95},
    "powder_rose": {"c": "d992a3", "r": 0.95},
    "powder_green": {"c": "4c9468", "r": 0.95},
    "powder_blue": {"c": "3f58a5", "r": 0.95},
    "powder_red": {"c": "a93349", "r": 0.95},
})
POWDERS = ("powder_amber", "powder_white", "powder_teal", "powder_violet", "powder_rose", "powder_green",
           "powder_blue", "powder_red")

INK = "#33425c"        # printed navy
CREAM = "#e4dccb"
ORANGE = "#c96f40"
CYAN = "#7fd3d6"
YELLOW = "#ecc76a"


# --- printed art ------------------------------------------------------------------------

def font(name: str, px: float) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(os.path.join(FONTS, name + ".ttf"), max(4, int(round(px))))


class Sheet:
    """One RGBA page of printed art; draw() packs a small drawing and returns
    its region (x0, y0, x1, y1 in pixels). Art is drawn 3x larger and reduced."""

    SS = 3

    def __init__(self, size: int = 2048):
        self.size = size
        self.img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        self.x = self.y = self.row = 6
        self.row = 0

    def draw(self, w: int, h: int, fn) -> tuple:
        big = Image.new("RGBA", (w * self.SS, h * self.SS), (0, 0, 0, 0))
        fn(ImageDraw.Draw(big), w * self.SS, h * self.SS, big)
        # colour under transparent pixels: spread it, so reducing leaves no dark fringe
        small = _premultiplied_resize(big, (w, h))
        if self.x + w + 6 > self.size:
            self.x = 6
            self.y += self.row + 8
            self.row = 0
        if self.y + h + 6 > self.size:
            raise RuntimeError("print sheet is full")
        self.img.paste(small, (self.x, self.y))
        region = (self.x, self.y, self.x + w, self.y + h)
        self.x += w + 8
        self.row = max(self.row, h)
        return region

    def image(self, name: str):
        arr = np.asarray(self.img, dtype=np.float32) / 255.0
        img = bpy.data.images.new(name, width=self.size, height=self.size, alpha=True)
        img.colorspace_settings.name = "sRGB"
        img.alpha_mode = "CHANNEL_PACKED"
        img.pixels.foreach_set(arr[::-1].ravel())
        img.update()
        img.pack()
        return img


def _premultiplied_resize(big, size):
    a = np.asarray(big, dtype=np.float32)
    al = a[..., 3:4] / 255.0
    pm = Image.merge("RGBA", [Image.fromarray(np.clip(ch, 0, 255).astype(np.uint8)) for ch in
                              (a[..., 0] * al[..., 0], a[..., 1] * al[..., 0], a[..., 2] * al[..., 0], a[..., 3])])
    sm = np.asarray(pm.resize(size, Image.LANCZOS), dtype=np.float32)
    sa = np.maximum(sm[..., 3:4], 1.0) / 255.0
    rgb = np.clip(sm[..., :3] / sa, 0, 255)
    return Image.fromarray(np.concatenate([rgb, sm[..., 3:4]], axis=-1).astype(np.uint8), "RGBA")


def text_fit(d, box, text, name, col, align="mm", pad=0.0, squeeze=1.0, like=()):
    """Largest text that fits `box`, centred (align="lm": at the left edge, "rm": at the right one).
    `like`: texts that belong together (a row of labels, a list): all of them get
    the size the longest one needs, and stand on the same line."""
    x0, y0, x1, y1 = box
    w, h = (x1 - x0) * (1 - pad), (y1 - y0) * (1 - pad)
    px = h * 1.4
    f = font(name, px)
    bs = [d.textbbox((0, 0), t, font=f) for t in (text, *like)]
    k = min(w / max(1, max(b[2] - b[0] for b in bs)), h / max(1, max(b[3] for b in bs) - min(b[1] for b in bs)))
    f = font(name, px * k * squeeze)
    bs = [d.textbbox((0, 0), t, font=f) for t in (text, *like)]
    b = bs[0]
    tx = {"mm": (x0 + x1) / 2 - (b[0] + b[2]) / 2, "lm": x0 - b[0], "rm": x1 - b[2]}[align]
    ty = (y0 + y1) / 2 - (min(q[1] for q in bs) + max(q[3] for q in bs)) / 2
    d.text((tx, ty), text, font=f, fill=col)


def stencil(text, col=INK, name="BarlowCondensed-Bold", like=()):
    """Painted lettering straight on the surface."""
    return lambda d, w, h, im: text_fit(d, (0, 0, w, h), text, name, col, pad=0.06, like=like)


def tape(text, bg=INK, fg=CREAM, seed=3, like=()):
    """Embossed label tape: letters sit a little unevenly, ends cut by hand."""
    def fn(d, w, h, im):
        rnd = random.Random(seed)
        d.polygon([(rnd.uniform(0, h * 0.06), 0), (w - rnd.uniform(0, h * 0.1), h * 0.01), (w, h), (h * 0.03, h * 0.99)],
                  fill=bg)
        f = font("BarlowCondensed-SemiBold", h * 0.74)
        adv = [d.textlength(ch, font=f) + h * 0.13 for ch in text]
        k = min(1.0, (w - h * 0.5) / max(1.0, *(sum(d.textlength(ch, font=f) + h * 0.13 for ch in t) for t in (text, *like))))
        if k < 1.0:
            f = font("BarlowCondensed-SemiBold", h * 0.74 * k)
            adv = [d.textlength(ch, font=f) + h * 0.13 * k for ch in text]
        x = (w - sum(adv)) / 2
        for ch, a in zip(text, adv):
            d.text((x, h * 0.5 + rnd.uniform(-0.025, 0.025) * h), ch, font=f, fill=fg, anchor="lm")
            x += a
    return fn


def hazard(c1=ORANGE, c2=CREAM, n=7):
    def fn(d, w, h, im):
        d.rectangle((0, 0, w, h), fill=c2)
        s = w / n
        for i in range(-2, n + 2):
            x = i * s
            d.polygon([(x, h), (x + s * 0.5, h), (x + s * 0.5 + h, 0), (x + h, 0)], fill=c1)
    return fn


def star4(cx, cy, long, short, waist, turn=0.0):
    """A four-pointed flare: outline points, the long arm along `turn` (radians, y down)."""
    pts = []
    for i in range(8):
        r = waist if i % 2 else (long if i % 4 == 0 else short)
        a = turn + i * math.pi / 4
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def eclipse(col=INK, bg=None):
    """The station's badge: a darkened sun in a ring, the light coming back
    round its upper right edge (the ship is called Eklips)."""
    def fn(d, w, h, im):
        r = min(w, h) / 2 * 0.98
        cx, cy = w / 2, h / 2
        lw = max(1, int(r * 0.09))
        if bg:
            d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=bg)
        d.ellipse((cx - r + lw, cy - r + lw, cx + r - lw, cy + r - lw), outline=col, width=lw)
        a = [math.tau * i / 96 for i in range(97)]
        big, dark, off = r * 0.63, r * 0.50, r * 0.075
        d.polygon([(cx + math.cos(t) * big, cy + math.sin(t) * big) for t in a]
                  + [(cx - off + math.cos(t) * dark, cy + off + math.sin(t) * dark) for t in reversed(a)], fill=col)
        k = r * 0.57 * math.sqrt(0.5)
        d.polygon(star4(cx + k, cy - k, r * 0.40, r * 0.30, r * 0.07, -math.pi / 4), fill=col)
    return fn


def gauge(frac=0.6, col=INK, bg=CREAM, warn=True, ticks=9):
    """Round dial with a needle."""
    def fn(d, w, h, im):
        r = min(w, h) / 2 * 0.97
        cx, cy = w / 2, h / 2
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=bg)
        a0, a1 = math.radians(215), math.radians(-35)
        if warn:
            d.arc((cx - r * 0.8, cy - r * 0.8, cx + r * 0.8, cy + r * 0.8), -20, 35, fill=ORANGE, width=int(r * 0.13))
        for i in range(ticks):
            a = a0 + (a1 - a0) * i / (ticks - 1)
            k = 0.66 if i % 2 == 0 else 0.76
            d.line((cx + math.cos(a) * r * k, cy - math.sin(a) * r * k, cx + math.cos(a) * r * 0.88, cy - math.sin(a) * r * 0.88),
                   fill=col, width=max(1, int(r * 0.05)))
        a = a0 + (a1 - a0) * frac
        d.line((cx - math.cos(a) * r * 0.16, cy + math.sin(a) * r * 0.16, cx + math.cos(a) * r * 0.7, cy - math.sin(a) * r * 0.7),
               fill=ORANGE, width=max(1, int(r * 0.08)))
        d.ellipse((cx - r * 0.12, cy - r * 0.12, cx + r * 0.12, cy + r * 0.12), fill=col)
    return fn


def rounded(fn, r=0.12):
    """Clips a drawing to a rounded rectangle (r = share of the height)."""
    def out(d, w, h, im):
        fn(d, w, h, im)
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), radius=int(h * r), fill=255)
        im.putalpha(ImageChops.multiply(im.getchannel("A"), m))
    return out


def hand(d, box, lines, ink=INK, step=0.0, seed=1, lift=0.012):
    """Handwriting: `lines` in one size, as big as `box` allows, every line a
    little off. A line that starts with "*" is underlined in orange."""
    x0, y0, x1, y1 = box
    rnd = random.Random(seed + len(lines) * 7)
    step = step or (y1 - y0) / len(lines)
    f = font("PatrickHand-Regular", step * 0.98)
    wide = max(d.textlength(t.lstrip("*"), font=f) for t in lines) * 1.02
    if wide > x1 - x0:
        f = font("PatrickHand-Regular", step * 0.98 * (x1 - x0) / wide)
    for i, t in enumerate(lines):
        x, y = x0 + rnd.uniform(0, 0.02) * (x1 - x0), y0 + (i + 0.8) * step + rnd.uniform(-1, 1) * lift * step
        d.text((x, y), t.lstrip("*"), font=f, fill=ink, anchor="ls")
        if t.startswith("*"):
            n = d.textlength(t[1:], font=f)
            d.line((x, y + step * 0.17, x + n, y + step * 0.13), fill=ORANGE, width=max(1, int(step * 0.07)))


def note(*lines, bg="#efe2ae", ink=INK, sketch=None):
    """A sticky note with a few written words (and a little drawing under them)."""
    def fn(d, w, h, im):
        d.polygon([(0, h * 0.01), (w, 0), (w * 0.99, h * 0.97), (w * 0.02, h)], fill=bg)
        step = min((0.44 if sketch else 0.82) * h / len(lines), h * 0.25)
        top = h * 0.06 if sketch else (h - step * len(lines)) / 2 - h * 0.01
        hand(d, (w * 0.1, top, w * 0.91, 0), lines, ink, step, len(lines[0]))
        if sketch:
            sketch(d, (w * 0.12, h * 0.52, w * 0.88, h * 0.94), ink, im)
    return fn


PICS = os.path.join(REPO, "assets", "ui", "pics")
STONES = {"ametist": "amethyst", "kuvars": "quartz", "sitrin": "citrine", "pembe kuvars": "rose_quartz", "turkuaz": "turquoise",
          "malahit": "malachite", "lapis": "lapis", "yakut": "ruby", "akik": "agate", "pirit": "pyrite", "selenit": "selenite",
          "florit": "fluorite", "olivin": "olivine", "turmalin": "tourmaline", "bizmut": "bismuth", "opal": "opal", "krokoit": "crocoite",
          "zümrüt": "emerald", "elmas": "diamond", "zuvanit": "zuvanite"}


def picture(im, box, name):
    """A printed picture of the catalogue ("min_ruby", "shell_buz_kabuk"), as big as fits `box`."""
    x0, y0, x1, y1 = box
    p = Image.open(os.path.join(PICS, name + ".png")).convert("RGBA")
    p = p.crop(p.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox())
    k = min((x1 - x0) / p.width, (y1 - y0) / p.height)
    p = p.resize((max(1, round(p.width * k)), max(1, round(p.height * k))), Image.LANCZOS)
    im.alpha_composite(p, (round((x0 + x1 - p.width) / 2), round((y0 + y1 - p.height) / 2)))


def stone(im, box, name):
    """The catalogue picture of a stone by its Turkish name."""
    picture(im, box, "min_" + STONES[name])


def rock_sketch(d, box, ink=INK, lw=2.0):
    """Pencil drawing of a closed geode: a lumpy outline, dimples, the seam in
    orange with the notch ringed. Returns the place of the notch."""
    x0, y0, x1, y1 = box
    cx, cy, rx, ry = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2

    def rim(a, k=1.0):
        r = k * (0.93 + 0.045 * math.sin(2 * a + 0.9) + 0.035 * math.sin(3 * a + 2.1) + 0.02 * math.sin(7 * a))
        return (cx + math.cos(a) * rx * r, cy + math.sin(a) * ry * r)
    d.line([rim(math.tau * i / 72) for i in range(73)], fill=ink, width=int(lw), joint="curve")
    d.line([rim(0.35 + 0.95 * i / 14, 0.88) for i in range(15)], fill=ink, width=max(1, int(lw * 0.6)), joint="curve")
    for a, k, s in ((-2.2, 0.55, 0.13), (-1.2, 0.62, 0.1), (-0.5, 0.45, 0.12), (2.3, 0.6, 0.1), (1.5, 0.62, 0.08)):
        px, py = rim(a, k)
        d.arc((px - rx * s, py - ry * s, px + rx * s, py + ry * s), 200, 350, fill=ink, width=max(1, int(lw * 0.7)))
    d.line([(rim(math.pi)[0], cy - ry * 0.02), (cx - rx * 0.45, cy + ry * 0.05), (cx - rx * 0.1, cy - ry * 0.02), (cx + rx * 0.4, cy + ry * 0.05), (rim(0.0)[0], cy)],
           fill=ORANGE, width=int(lw * 1.3), joint="curve")
    nx, ny = cx - rx * 0.27, cy + ry * 0.02
    d.line([(nx - rx * 0.07, ny - ry * 0.12), (nx, ny + ry * 0.1), (nx + rx * 0.07, ny - ry * 0.12)], fill=ink, width=int(lw * 1.2), joint="curve")
    d.ellipse((nx - rx * 0.17, ny - ry * 0.24, nx + rx * 0.17, ny + ry * 0.24), outline=ORANGE, width=int(lw * 1.1))
    return nx, ny


# --- shapes ------------------------------------------------------------------------------

def rr_pts(w, h, r, k=5):
    """Rounded rectangle outline, counter-clockwise."""
    r = min(r, w / 2 - 1e-5, h / 2 - 1e-5)
    if r <= 1e-5:
        return [(w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2), (-w / 2, -h / 2)]
    out = []
    for cx, cy, a0 in ((w / 2 - r, -h / 2 + r, -90), (w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180)):
        for i in range(k + 1):
            a = math.radians(a0 + 90 * i / k)
            out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


def circle_pts(r, n=24):
    return [(r * math.cos(math.tau * i / n), r * math.sin(math.tau * i / n)) for i in range(n)]


def fillet(points, k=4):
    """2D polyline [(x, y[, radius])] with its corners rounded by arcs."""
    out = []
    n = len(points)
    for i, p in enumerate(points):
        r = p[2] if len(p) > 2 else 0.0
        if r <= 0 or i == 0 or i == n - 1:
            out.append((p[0], p[1]))
            continue
        a, b, c = Vector(points[i - 1][:2]), Vector(p[:2]), Vector(points[i + 1][:2])
        u, v = (a - b), (c - b)
        lu, lv = u.length, v.length
        u.normalize()
        v.normalize()
        ang = math.acos(max(-1.0, min(1.0, u.dot(v))))
        if ang > math.radians(176):
            out.append((b.x, b.y))
            continue
        cut = min(r / math.tan(ang / 2), lu * 0.49, lv * 0.49)
        rr = cut * math.tan(ang / 2)
        mid = (u + v).normalized() * (rr / math.sin(ang / 2))
        ctr = b + mid
        s, e = b + u * cut - ctr, b + v * cut - ctr
        a0, a1 = math.atan2(s.y, s.x), math.atan2(e.y, e.x)
        d = (a1 - a0 + math.pi) % math.tau - math.pi
        for j in range(k + 1):
            t = a0 + d * j / k
            out.append((ctr.x + rr * math.cos(t), ctr.y + rr * math.sin(t)))
    return out


def smooth_path(pts, sub=6, closed=False):
    """Catmull-Rom through `pts` (3D)."""
    p = [Vector(q) for q in pts]
    n = len(p)
    if n < 3 and not closed:
        return [p[0].lerp(p[-1], i / sub) for i in range(sub + 1)] if sub > 1 else p
    out = []
    last = n if closed else n - 1
    for i in range(last):
        p1, p2 = p[i], p[(i + 1) % n]
        p0 = p[i - 1] if i > 0 or closed else p1 + (p1 - p2)
        p3 = p[(i + 2) % n] if closed or i + 2 < n else p2 + (p2 - p1)
        for j in range(sub):
            t = j / sub
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    if not closed:
        out.append(p[-1])
    return out


def basis_from(axis, up_hint=(0, 1, 0)) -> Matrix:
    """Rotation taking +Y onto `axis` (Godot space)."""
    y = Vector(axis).normalized()
    ref = Vector(up_hint)
    if abs(y.dot(ref)) > 0.95:
        ref = Vector((0, 0, 1)) if abs(y.z) < 0.9 else Vector((1, 0, 0))
    x = y.cross(ref).normalized()
    z = x.cross(y).normalized()
    return Matrix((x, y, z)).transposed().to_4x4()


AXES = {"x": Matrix(((0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 0, 0), (0, 0, 0, 1))),     # (a, b, along) -> along = x, a = y..
        "y": Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1))),
        "z": Matrix.Identity(4)}


class Kit:
    def __init__(self, sheet: Sheet | None = None, seed: int = 1):
        self.sheet = sheet
        self.parts = []
        self.stack = [Matrix.Identity(4)]
        self.rnd = random.Random(seed)
        self.fine = 1.0

    @contextmanager
    def coarse(self, share=0.55):
        """Fewer sides on everything round inside the block: a part made to be
        looked at closely, lying about as one of many."""
        was, self.fine = self.fine, self.fine * share
        try:
            yield self
        finally:
            self.fine = was

    def _sides(self, n, least):
        return max(min(n, least), int(round(n * self.fine)))

    # frames
    @contextmanager
    def at(self, pos=(0, 0, 0), yaw=0.0, pitch=0.0, roll=0.0, scale=1.0, m=None):
        t = Matrix.Translation(Vector(pos)) @ Matrix.Rotation(math.radians(yaw), 4, "Y") \
            @ Matrix.Rotation(math.radians(pitch), 4, "X") @ Matrix.Rotation(math.radians(roll), 4, "Z") \
            @ Matrix.Scale(scale, 4)
        if m is not None:
            t = Matrix.Translation(Vector(pos)) @ m
        self.stack.append(self.stack[-1] @ t)
        try:
            yield self
        finally:
            self.stack.pop()

    def add(self, bm, kind, name, bevel=0.0, segs=2, angle=32.0, tint=1.0, print_uv=None, local=None):
        """Bevels the sharp edges of `bm`, moves it into the open frame and
        stores it as a part. `print_uv` maps a vertex to sheet UV (decals)."""
        if bevel > 0.0:
            bm.normal_update()
            lim = math.radians(angle)
            edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > lim]
            if edges:
                bmesh.ops.bevel(bm, geom=edges, offset=bevel, offset_type="OFFSET", segments=segs, profile=0.5,
                                affect="EDGES", clamp_overlap=True)
        uvs = None
        if print_uv is not None:
            bm.faces.ensure_lookup_table()
            uvs = [print_uv(l.vert.co) for f in bm.faces for l in f.loops]
        m = S @ self.stack[-1]
        if local is not None:
            m = m @ local
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        self._tag(obj, kind, tint, uvs)
        self.parts.append(obj)
        return obj

    @staticmethod
    def _tag(obj, kind, tint, uvs):
        k = W.KINDS[kind]
        me = obj.data
        n = len(me.loops)
        base = C.hex_rgba(k["c"])
        t = tint ** 2.2
        base = tuple(min(0.93, c * t) for c in base[:3]) + (1.0,)
        vals = {"jk_base": base, "jk_pbr": (k["r"], k.get("m", 0.0), k.get("e", 0.0), 0.0),
                "jk_extra": (1.0 if uvs is not None else 0.0, k.get("cloth", 0.0), k.get("wood", 0.0), 1.0)}
        for name, v in vals.items():
            a = me.color_attributes.new(name, "FLOAT_COLOR", "CORNER")
            a.data.foreach_set("color", list(v) * n)
        me.uv_layers.new(name="UVMap")
        pu = me.uv_layers.new(name="PrintUV")
        if uvs is not None:
            pu.data.foreach_set("uv", [c for uv in uvs for c in uv])
        me.uv_layers.active = me.uv_layers["UVMap"]

    # solids
    def box(self, kind, size, centre=(0, 0, 0), bevel=0.006, segs=2, rot=None, tint=1.0, name="Box"):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
        loc = Matrix.Translation(Vector(centre))
        if rot is not None:
            loc = loc @ rot
        return self.add(bm, kind, name, bevel, segs, tint=tint, local=loc)

    def prism(self, kind, pts, a, b, axis="z", centre=(0, 0, 0), bevel=0.004, segs=2, tint=1.0, name="Prism", angle=32.0):
        """Outline `pts` extruded from a to b along `axis`. In-plane axes:
        z: (x, y); y: (x, -z seen from above); x: (z, y)."""
        bm = bmesh.new()
        f = [bm.verts.new((x, y, b)) for x, y in pts]
        g = [bm.verts.new((x, y, a)) for x, y in pts]
        bm.faces.new(f)
        bm.faces.new(list(reversed(g)))
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((g[i], g[j], f[j], f[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.add(bm, kind, name, bevel, segs, angle=angle, tint=tint, local=Matrix.Translation(Vector(centre)) @ self._ax(axis))

    @staticmethod
    def _ax(axis):
        """Maps (u, v, along) to Godot axes. y: u = x, v = -z, along = y; x: u = -z ... kept right-handed."""
        if axis == "z":
            return Matrix.Identity(4)
        if axis == "y":
            return Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
        return Matrix(((0, 0, 1, 0), (0, 1, 0, 0), (-1, 0, 0, 0), (0, 0, 0, 1)))      # x: u = -z, v = y

    def rbox(self, kind, size, centre=(0, 0, 0), r=0.03, axis="y", bevel=0.006, segs=2, k=5, tint=1.0, name="RBox"):
        """Box with big rounded corners around `axis` and a small round on the caps."""
        sx, sy, sz = size
        w, h, d = {"y": (sx, sz, sy), "z": (sx, sy, sz), "x": (sz, sy, sx)}[axis]
        k, segs = self._sides(k, 2), self._sides(segs, 1)
        return self.prism(kind, rr_pts(w, h, r, k), -d / 2, d / 2, axis, centre, bevel, segs, tint, name)

    def tub(self, kind, size, t=0.02, r=0.04, centre=(0, 0, 0), taper=0.0, floor=None, bevel=0.005, k=5, tint=1.0, name="Tub"):
        """Open container: outer size, wall `t`, corner radius `r`; the bottom is
        `taper` metres narrower on each side. Origin at the bottom centre.
        floor=0 leaves the bottom out: an open frame (rims, collars)."""
        sx, sy, sz = size
        floor = t if floor is None else floor
        bm = bmesh.new()

        def ring(w, d, rad, y):
            return [bm.verts.new((x, y, -z)) for x, z in rr_pts(w, d, max(rad, 0.001), k)]
        o0 = ring(sx - 2 * taper, sz - 2 * taper, r - taper * 0.5, 0.0)
        o1 = ring(sx, sz, r, sy)
        i1 = ring(sx - 2 * t, sz - 2 * t, r - t * 0.7, sy)
        f = taper * (1 - floor / sy)
        i0 = ring(sx - 2 * t - 2 * f, sz - 2 * t - 2 * f, r - t * 0.7 - f * 0.5, floor)
        n = len(o0)
        for a, b in ((o0, o1), (o1, i1), (i1, i0)):
            for i in range(n):
                j = (i + 1) % n
                bm.faces.new((a[i], a[j], b[j], b[i]))
        if floor > 0.0:
            bm.faces.new(list(reversed(o0)))
            bm.faces.new(i0)
        else:
            for i in range(n):
                j = (i + 1) % n
                bm.faces.new((i0[i], i0[j], o0[j], o0[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.add(bm, kind, name, bevel, 2, tint=tint, local=Matrix.Translation(Vector(centre)))

    def strap(self, kind, pts, y0, y1, t=0.003, tint=1.0, name="Strap"):
        """Flat band following the closed outline pts [(x, z)] between two heights."""
        n = len(pts)
        bm = bmesh.new()
        rings = []
        for i in range(n):
            a, b = Vector(pts[i - 1]), Vector(pts[(i + 1) % n])
            d = (b - a).normalized()
            out = Vector((d.y, -d.x))
            p = Vector(pts[i])
            q = p + out * t
            rings.append([bm.verts.new(v) for v in ((p.x, y0, p.y), (q.x, y0, q.y), (q.x, y1, q.y), (p.x, y1, p.y))])
        for i in range(n):
            a, b = rings[i], rings[(i + 1) % n]
            for j in range(4):
                bm.faces.new((a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.add(bm, kind, name, 0.0, tint=tint)

    def cyl(self, kind, r1, r2, h, centre=(0, 0, 0), axis=(0, 1, 0), segs=24, bevel=0.003, bsegs=2, tint=1.0, name="Cyl"):
        segs, bsegs = self._sides(segs, 8), self._sides(bsegs, 1)
        bm = bmesh.new()
        a = [bm.verts.new((r1 * math.cos(t), -h / 2, r1 * math.sin(t))) for t in (math.tau * i / segs for i in range(segs))]
        b = [bm.verts.new((r2 * math.cos(t), h / 2, r2 * math.sin(t))) for t in (math.tau * i / segs for i in range(segs))]
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], b[i], b[j], a[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.add(bm, kind, name, bevel, bsegs, tint=tint, local=Matrix.Translation(Vector(centre)) @ basis_from(axis))

    def lathe(self, kind, prof, centre=(0, 0, 0), axis=(0, 1, 0), segs=28, tint=1.0, name="Lathe", k=4, bumps=None):
        """Revolves the profile [(radius, y[, corner radius])] around `axis`.
        bumps = (count, depth): a gently scalloped outline (knobs, wheels).
        A profile that ends where it starts makes a ring with an open middle."""
        k = self._sides(k, 2)
        if bumps is None:
            segs = self._sides(segs, 10)
        ring = tuple(prof[0][:2]) == tuple(prof[-1][:2])
        pts = fillet(prof, k)
        bm = bmesh.new()
        rings = []
        for r, y in pts:
            if r < 1e-5:
                rings.append([bm.verts.new((0, y, 0))])
                continue
            row = []
            for i in range(segs):
                t = math.tau * i / segs
                rr = r * (1.0 + (bumps[1] * math.cos(bumps[0] * t) if bumps else 0.0))
                row.append(bm.verts.new((rr * math.cos(t), y, rr * math.sin(t))))
            rings.append(row)
        for a, b in zip(rings, rings[1:]):
            for i in range(segs):
                j = (i + 1) % segs
                q = [a[i % len(a)], b[i % len(b)], b[j % len(b)], a[j % len(a)]]
                u = []
                for v in q:
                    if v not in u:
                        u.append(v)
                if len(u) >= 3:
                    bm.faces.new(u)
        if ring:
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        else:
            for row, flip in ((rings[0], False), (rings[-1], True)):
                if len(row) > 2:
                    bm.faces.new(list(reversed(row)) if flip else row)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.add(bm, kind, name, 0.0, tint=tint, local=Matrix.Translation(Vector(centre)) @ basis_from(axis))

    def tube(self, kind, pts, r, segs=9, sub=6, closed=False, tint=1.0, name="Tube", rfn=None, smooth=True):
        """Round rod along a smooth path (hoses, cables, bent handles). rfn(t)
        scales the radius along the path."""
        segs, sub = self._sides(segs, 6), self._sides(sub, 3)
        path = smooth_path(pts, sub, closed) if smooth else [Vector(p) for p in pts]
        n = len(path)
        bm = bmesh.new()
        tangent = lambda i: ((path[(i + 1) % n] - path[i - 1]) if closed else  # noqa: E731
                             (path[min(i + 1, n - 1)] - path[max(i - 1, 0)])).normalized()
        t0 = tangent(0)
        u = t0.cross(Vector((0, 1, 0)))
        if u.length < 0.05:
            u = t0.cross(Vector((1, 0, 0)))
        u.normalize()
        rings = []
        for i in range(n):
            t = tangent(i)
            u = (u - t * u.dot(t)).normalized()
            v = t.cross(u)
            rr = r * (rfn(i / max(1, n - 1)) if rfn else 1.0)
            rings.append([bm.verts.new(path[i] + (u * math.cos(a) + v * math.sin(a)) * rr)
                          for a in (math.tau * j / segs for j in range(segs))])
        for i in range(n if closed else n - 1):
            a, b = rings[i], rings[(i + 1) % n]
            for j in range(segs):
                q = (j + 1) % segs
                bm.faces.new((a[j], b[j], b[q], a[q]))
        if not closed:
            bm.faces.new(rings[0])
            bm.faces.new(list(reversed(rings[-1])))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.add(bm, kind, name, 0.0, tint=tint)

    def torus(self, kind, major, minor, centre=(0, 0, 0), axis=(0, 1, 0), seg=28, ring=8, tint=1.0, name="Torus"):
        b = basis_from(axis)
        c = Vector(centre)
        seg = self._sides(seg, 14)
        pts = [c + b @ Vector((major * math.cos(math.tau * i / seg), 0, major * math.sin(math.tau * i / seg))) for i in range(seg)]
        return self.tube(kind, pts, minor, ring, 1, True, tint, name, smooth=False)

    def blob(self, kind, size, centre=(0, 0, 0), e1=1.0, e2=1.0, seg=24, rings=14, tint=1.0, name="Blob", rot=None, fn=None):
        """Superellipsoid: e = 1 is an ellipsoid, 0.3-0.5 a cushion or soft box.
        fn(co) may push each point around afterwards."""
        seg, rings = self._sides(seg, 8), self._sides(rings, 5)
        bm = bmesh.new()
        p = lambda c, e: math.copysign(abs(c) ** e, c)  # noqa: E731
        rows = []
        for i in range(rings + 1):
            th = -math.pi / 2 + math.pi * i / rings
            row = []
            for j in range(seg):
                ph = math.tau * j / seg
                co = Vector((size[0] / 2 * p(math.cos(th), e1) * p(math.cos(ph), e2), size[1] / 2 * p(math.sin(th), e1),
                             size[2] / 2 * p(math.cos(th), e1) * p(math.sin(ph), e2)))
                if fn:
                    co = Vector(fn(co))
                row.append(co)
                if i in (0, rings):
                    break
            rows.append([bm.verts.new(c) for c in row])
        for a, b in zip(rows, rows[1:]):
            for j in range(seg):
                q = (j + 1) % seg
                f = [a[j % len(a)], b[j % len(b)], b[q % len(b)], a[q % len(a)]]
                u = []
                for v in f:
                    if v not in u:
                        u.append(v)
                if len(u) >= 3:
                    bm.faces.new(u)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        loc = Matrix.Translation(Vector(centre))
        if rot is not None:
            loc = loc @ rot
        return self.add(bm, kind, name, 0.0, tint=tint, local=loc)

    def decal(self, region, size, centre=(0, 0, 0), normal=(0, 0, 1), up=(0, 1, 0), under="cream", r=0.0, lift=0.0007,
              tint=1.0, name="Print", k=4):
        """A printed patch lying on a surface. `under`: the part kind that shows
        through the clear areas of the art (use "screen" for lit displays)."""
        n = Vector(normal).normalized()
        u = Vector(up)
        u = (u - n * u.dot(n)).normalized()
        rt = u.cross(n)
        w, h = size
        pts = rr_pts(w, h, r, k)
        bm = bmesh.new()
        vs = [bm.verts.new((x, y, 0.0)) for x, y in pts]
        bm.faces.new(vs)
        x0, y0, x1, y1 = region
        s = float(self.sheet.size)

        def uv(co):
            a, b = co.x / w + 0.5, co.y / h + 0.5
            return ((x0 + (x1 - x0) * a) / s, 1.0 - (y1 + (y0 - y1) * b) / s)
        m = Matrix((rt, u, n)).transposed().to_4x4()
        return self.add(bm, under, name, 0.0, tint=tint, print_uv=uv,
                        local=Matrix.Translation(Vector(centre) + n * lift) @ m)

    def wrap(self, region, size, radius, centre=(0, 0, 0), axis=(0, 1, 0), toward=(0, 0, 1), under="cream", lift=0.0007, segs=10,
             tint=1.0, name="Print"):
        """A printed patch bent round a cylinder of `radius` about `axis`; `centre`
        lies on the axis at the patch's middle, which faces `toward`."""
        up = Vector(axis).normalized()
        n = Vector(toward)
        n = (n - up * n.dot(up)).normalized()
        w, h = size
        ang = w / radius
        rr = radius + lift
        bm = bmesh.new()
        rows = []
        for i in range(segs + 1):
            a = (i / segs - 0.5) * ang
            rows.append([bm.verts.new((math.sin(a) * rr, y, math.cos(a) * rr)) for y in (-h / 2, h / 2)])
        for a, b in zip(rows, rows[1:]):
            bm.faces.new((a[0], b[0], b[1], a[1]))
        x0, y0, x1, y1 = region
        s = float(self.sheet.size)

        def uv(co):
            a, b = math.atan2(co.x, co.z) / ang + 0.5, co.y / h + 0.5
            return ((x0 + (x1 - x0) * a) / s, 1.0 - (y1 + (y0 - y1) * b) / s)
        m = Matrix((up.cross(n), up, n)).transposed().to_4x4()
        return self.add(bm, under, name, 0.0, tint=tint, print_uv=uv, local=Matrix.Translation(Vector(centre)) @ m)

    def drape(self, region, size, centre, normal, up, onto, under="cream", lift=0.0012, cells=(10, 8), tint=1.0, name="Print"):
        """A printed patch that follows a curved part: every corner of a fine
        grid is pressed along `normal` onto `onto` (a part made just before)."""
        n = Vector(normal).normalized()
        u = Vector(up)
        u = (u - n * u.dot(n)).normalized()
        w, h = size
        bm = bmesh.new()
        rows = [[bm.verts.new((w * (i / cells[0] - 0.5), h * (j / cells[1] - 0.5), 0.0)) for i in range(cells[0] + 1)] for j in range(cells[1] + 1)]
        for a, b in zip(rows, rows[1:]):
            for i in range(cells[0]):
                bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
        x0, y0, x1, y1 = region
        s = float(self.sheet.size)

        def uv(co):
            return ((x0 + (x1 - x0) * (co.x / w + 0.5)) / s, 1.0 - (y1 + (y0 - y1) * (co.y / h + 0.5)) / s)
        p = self.add(bm, under, name, 0.0, tint=tint, print_uv=uv,
                     local=Matrix.Translation(Vector(centre)) @ Matrix((u.cross(n), u, n)).transposed().to_4x4())
        out = p.data.polygons[0].normal.copy()
        tree = BVHTree.FromPolygons([v.co for v in onto.data.vertices], [tuple(f.vertices) for f in onto.data.polygons])
        for v in p.data.vertices:
            at = tree.ray_cast(v.co + out * 0.1, -out, 0.2)[0]
            if at is not None:
                v.co = at + out * lift
        return p

    # small hardware
    def bolt(self, p, n=(0, 0, 1), r=0.009, h=0.005, kind="steel_soft"):
        q = Vector(p) + Vector(n).normalized() * h / 2
        return self.cyl(kind, r, r * 0.9, h, q, n, segs=6, bevel=0.001, bsegs=1, name="Bolt")

    def screw(self, p, n=(0, 0, 1), r=0.007, kind="steel_soft"):
        """Low round head."""
        q = Vector(p) + Vector(n).normalized() * r * 0.25
        return self.cyl(kind, r, r * 0.8, r * 0.5, q, n, segs=10, bevel=0.0, name="Bolt")

    def handle(self, kind, a, b, out, r=0.01, mount="charcoal", segs=8):
        """U-shaped grab handle from a to b standing `out` (vector) off the surface."""
        a, b, o = Vector(a), Vector(b), Vector(out)
        e = (b - a).normalized() * min(o.length * 0.7, (b - a).length * 0.2)
        self.tube(kind, [a, a + o * 0.72, a + o + e, b + o - e, b + o * 0.72, b], r, segs, 5, name="Handle")
        for p in (a, b):
            self.cyl(mount, r * 1.9, r * 1.7, r * 0.9, p + o.normalized() * r * 0.45, o, 12, r * 0.2, 1, name="Mount")

    def wheel(self, centre, r=0.1, w=0.05, axis=(1, 0, 0), hub="orange", tyre="tyre", segs=26):
        h = w / 2
        self.lathe(tyre, [(r * 0.5, -h), (r * 0.86, -h, w * 0.18), (r, -h * 0.55, w * 0.2), (r, h * 0.55, w * 0.2),
                          (r * 0.86, h, w * 0.18), (r * 0.5, h)], centre, axis, segs, name="Tyre", k=3)
        self.lathe(hub, [(0, -h * 0.86), (r * 0.36, -h * 0.86, 0.004), (r * 0.56, -h * 0.5, 0.004), (r * 0.56, h * 0.5, 0.004),
                         (r * 0.36, h * 0.86, 0.004), (0, h * 0.86)], centre, axis, segs, name="Hub", k=2)
        self.cyl("steel_soft", r * 0.16, r * 0.16, w * 1.06, centre, axis, 12, 0.002, 1)

    def caster(self, p, h=0.1, r=None, yaw=0.0):
        """Swivel caster whose wheel touches y = p.y; the plate is at p.y + h."""
        r = r or h * 0.36
        with self.at(p, yaw=yaw):
            self.wheel((0, r, 0), r, r * 0.75, (1, 0, 0), "steel_soft", segs=18)
            for s in (-1, 1):
                self.box("steel_mid", (0.006, h * 0.62, r * 0.9), (s * r * 0.52, h * 0.58, 0.0), 0.002)
            self.cyl("steel_mid", r * 0.72, r * 0.72, h * 0.12, (0, h * 0.93, 0), segs=14, bevel=0.002)

    def cable(self, pts, r=0.008, kind="rubber", sub=7):
        return self.tube(kind, pts, r, 7, sub, name="Cable")

    def coil(self, kind, centre, R, r, turns=3, axis=(0, 0, 1), gap=1.02, seg=20):
        """A cable or hose wound into a flat bundle."""
        b = basis_from(axis)
        c = Vector(centre)
        rnd = self.rnd
        for t in range(turns):
            a0 = rnd.random() * math.tau
            off = (t - (turns - 1) / 2) * r * 2 * gap
            rr = R * (1 + rnd.uniform(-0.04, 0.04))
            pts = [c + b @ Vector((rr * math.cos(a0 + math.tau * i / seg), off + math.sin(i * 1.7) * r * 0.25,
                                   rr * math.sin(a0 + math.tau * i / seg))) for i in range(seg)]
            self.tube(kind, pts, r, 7, 1, True, name="Coil", smooth=False)

    def grille(self, w, h, centre, normal_axis="z", n=7, frame="slate", bar="charcoal", dark="gasket", r=0.012):
        """Louvred vent on a front (+z) face."""
        x, y, z = centre
        self.prism(frame, rr_pts(w, h, r), 0, 0.008, "z", (x, y, z), 0.002)
        self.prism(dark, rr_pts(w - 0.018, h - 0.018, r * 0.7), 0.0078, 0.0088, "z", (x, y, z), 0.0)
        step = (h - 0.026) / n
        for i in range(n):
            self.box(bar, (w - 0.022, step * 0.42, 0.007), (x, y - h / 2 + 0.013 + step * (i + 0.5), z + 0.0105), 0.0015,
                     rot=Matrix.Rotation(math.radians(28), 4, "X"))

    def leaf(self, kind, base, direction, length, width, bend=0.5, segs=5, fold=0.25, tint=1.0, tip=0.0):
        """One curved leaf blade with a folded mid rib."""
        d = Vector(direction).normalized()
        side = d.cross(Vector((0, 1, 0)))
        side = side.normalized() if side.length > 0.05 else Vector((1, 0, 0))
        nrm = side.cross(d).normalized()
        bm = bmesh.new()
        rows = []
        p = Vector(base)
        cur = d.copy()
        for i in range(segs + 1):
            t = i / segs
            wd = width * math.sin(math.pi * min(1.0, t * 0.92 + 0.08)) ** 0.75 * (1 - tip * t)
            if i == segs:
                wd = 0.0
            n = side.cross(cur).normalized()
            rows.append([bm.verts.new(p - side * wd / 2 + n * wd * fold), bm.verts.new(p),
                         bm.verts.new(p + side * wd / 2 + n * wd * fold)] if wd > 1e-4 else [bm.verts.new(p)])
            cur = (cur + Vector((0, -1, 0)) * bend / segs).normalized()
            p = p + cur * length / segs
        for a, b in zip(rows, rows[1:]):
            if len(b) == 3 and len(a) == 3:
                bm.faces.new((a[0], a[1], b[1], b[0]))
                bm.faces.new((a[1], a[2], b[2], b[1]))
            elif len(b) == 1 and len(a) == 3:
                bm.faces.new((a[0], a[1], b[0]))
                bm.faces.new((a[1], a[2], b[0]))
            elif len(a) == 1 and len(b) == 3:
                bm.faces.new((a[0], b[1], b[0]))
                bm.faces.new((a[0], b[2], b[1]))
        th = max(0.0012, width * 0.03)
        geom = bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=th)
        del geom, nrm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.add(bm, kind, "Leaf", 0.0, tint=tint)


# --- bake material: palette + prints + hand-finished edges -------------------------------------

def kit_material(obj, name, specular, emission_strength, grain, sheet_img, edge=0.17, edge_r=0.006, floor_shade=0.12,
                 height=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    t = W.Nodes(mat)
    out = t.n("ShaderNodeOutputMaterial")
    bsdf = t.n("ShaderNodeBsdfPrincipled")
    t.link(bsdf.outputs[0], out.inputs["Surface"])

    def attr(n):
        a = t.n("ShaderNodeAttribute")
        a.attribute_name = n
        return a
    base, pbr_a, ext_a = attr("jk_base"), attr("jk_pbr"), attr("jk_extra")
    pbr = t.n("ShaderNodeSeparateColor", Color=pbr_a.outputs["Color"])
    ext = t.n("ShaderNodeSeparateColor", Color=ext_a.outputs["Color"])
    rough_in, metal, emit = pbr.outputs[0], pbr.outputs[1], pbr.outputs[2]
    printed, cloth, wood = ext.outputs[0], ext.outputs[1], ext.outputs[2]
    coord = t.n("ShaderNodeTexCoord").outputs["Object"]
    xyz = t.n("ShaderNodeSeparateXYZ", Vector=coord)
    g1 = t.noise(coord, grain, 6.0)
    big = t.noise(coord, 5.5, 2.0)

    def scaled(sx, sy, sz):
        m = t.n("ShaderNodeMapping", Vector=coord)
        m.inputs["Scale"].default_value = (sx, sy, sz)
        return m.outputs["Vector"]
    streak = t.noise(scaled(4.0, 220.0, 220.0), 3.0, 3.0)
    woodn = t.noise(scaled(9.0, 90.0, 90.0), 1.6, 4.0)

    def rng(v, a, b, lo=0.3, hi=0.7):
        m = t.n("ShaderNodeMapRange", Value=v)
        for k, x in (("From Min", lo), ("From Max", hi), ("To Min", a), ("To Max", b)):
            m.inputs[k].default_value = x
        return m.outputs["Result"]
    # printed art over the base colour
    col = base.outputs["Color"]
    pmask = None
    if sheet_img is not None:
        uv = t.n("ShaderNodeUVMap")
        uv.uv_map = "PrintUV"
        tex = t.n("ShaderNodeTexImage", Vector=uv.outputs["UV"])
        tex.image = sheet_img
        tex.interpolation = "Cubic"
        tex.extension = "CLIP"
        pmask = t.math("MULTIPLY", tex.outputs["Alpha"], printed)
        mixp = t.n("ShaderNodeMix", Factor=pmask)
        mixp.data_type = "RGBA"
        t.link(col, mixp.inputs[6])
        t.link(tex.outputs["Color"], mixp.inputs[7])
        col = mixp.outputs[2]
    lit = col                                       # what a display shows: no edge light, no shade
    # value variation: fine grain, large soft clouds, wood grain
    var = t.math("MULTIPLY", rng(g1, 0.97, 1.03), rng(big, 0.955, 1.045))
    var = t.math("MULTIPLY", var, t.math("ADD", 1.0, t.math("MULTIPLY", wood, rng(woodn, -0.2, 0.12))))
    # edges: where the rounded normal leaves the true one
    bev = t.n("ShaderNodeBevel")
    bev.samples = 6
    bev.inputs["Radius"].default_value = edge_r
    geo = t.n("ShaderNodeNewGeometry")
    dot = t.n("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    t.link(bev.outputs["Normal"], dot.inputs[0])
    t.link(geo.outputs["True Normal"], dot.inputs[1])
    em = t.math("SUBTRACT", 1.0, t.smooth(dot.outputs["Value"], 0.86, 0.995))
    em = t.math("MULTIPLY", em, rng(big, 0.55, 1.0))
    var = t.math("MULTIPLY", var, t.math("ADD", 1.0, t.math("MULTIPLY", em, edge)))
    # a little darker and calmer toward the floor
    hgt = t.n("ShaderNodeMapRange", Value=xyz.outputs[2])
    hgt.inputs["From Min"].default_value = 0.0
    hgt.inputs["From Max"].default_value = max(0.05, height)
    hgt.inputs["To Min"].default_value = 1.0 - floor_shade
    hgt.inputs["To Max"].default_value = 1.0
    var = t.math("MULTIPLY", var, hgt.outputs["Result"])
    c2 = t.n("ShaderNodeVectorMath", Vector=col)
    c2.operation = "SCALE"
    t.link(var, c2.inputs["Scale"])
    ao_mix = t.n("ShaderNodeMixRGB")
    ao_mix.name = "AO_MULTIPLY"
    ao_mix.blend_type = "MULTIPLY"
    ao_mix.inputs["Fac"].default_value = 0.0
    ao_mix.inputs["Color2"].default_value = (1.0, 1.0, 1.0, 1.0)
    t.link(c2.outputs["Vector"], ao_mix.inputs["Color1"])
    t.link(ao_mix.outputs["Color"], C._socket(bsdf, "Base Color"))
    # roughness
    r = t.math("ADD", rough_in, t.math("MULTIPLY", t.math("SUBTRACT", g1, 0.5), 0.07))
    r = t.math("ADD", r, t.math("MULTIPLY", t.math("MULTIPLY", t.math("SUBTRACT", streak, 0.5), 0.16), metal))
    r = t.math("ADD", r, t.math("MULTIPLY", em, -0.07), clamp=True)
    t.link(r, C._socket(bsdf, "Roughness"))
    t.link(metal, C._socket(bsdf, "Metallic"))
    C._socket(bsdf, "Specular IOR Level", "Specular").default_value = specular
    if emission_strength > 0.0:
        e = t.n("ShaderNodeVectorMath", Vector=lit)
        e.operation = "SCALE"
        t.link(emit, e.inputs["Scale"])
        t.link(e.outputs["Vector"], C._socket(bsdf, "Emission Color", "Emission"))
        C._socket(bsdf, "Emission Strength").default_value = 1.0
    # surface: grain, brushed streaks, wood and woven cloth
    fine = t.noise(coord, grain * 4.0, 3.0)
    height_ = t.math("ADD", t.math("MULTIPLY", fine, 0.3), t.math("MULTIPLY", t.math("MULTIPLY", streak, metal), 0.5))
    height_ = t.math("ADD", height_, t.math("MULTIPLY", t.math("MULTIPLY", woodn, wood), 0.9))
    waves = []
    for axis in ("X", "Z"):
        w = t.n("ShaderNodeTexWave", Vector=coord, Scale=95.0, Distortion=0.6)
        w.bands_direction = axis
        waves.append(w.outputs["Fac"])
    weave = t.math("MULTIPLY", t.math("ADD", waves[0], waves[1]), cloth)
    height_ = t.math("ADD", height_, t.math("MULTIPLY", weave, 0.8))
    bump = t.n("ShaderNodeBump", Height=height_)
    bump.inputs["Strength"].default_value = 0.24
    bump.inputs["Distance"].default_value = 0.0008
    t.link(bump.outputs["Normal"], C._socket(bsdf, "Normal"))
    mat["jk_spec"] = '{"specular": %.3f, "emission_strength": %.3f}' % (specular, emission_strength)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return mat


LOW_PARTS = ("Bolt", "Mount", "Hidden")          # tiny hardware: 0.45 of the texels
PRINT = 3.0                                      # printed patches: up to 3 times the texels of the paint round them,
SMALL = 0.02                                     # below this many square metres (a note, a jar label) up to twice that


def _artwork(part, sheet):
    """Pixels per metre a printed patch was drawn with; 0.0 for plain parts."""
    me = part.data
    if me.color_attributes["jk_extra"].data[0].color[0] < 0.5:
        return 0.0
    uv = me.uv_layers["PrintUV"].data
    px = sum(abs(sum(uv[i].uv.cross(uv[j].uv) for i, j in zip(f.loop_indices, [*f.loop_indices[1:], f.loop_indices[0]]))) / 2 for f in me.polygons)
    return sheet.size * math.sqrt(px / max(sum(f.area for f in me.polygons), 1e-9))


def _sheer(part, sheet):
    """True for a patch with a clear edge (letters, a round badge): paint on the
    surface under it, not a sheet of paper that would shade it."""
    uv = np.empty(len(part.data.loops) * 2, np.float32)
    part.data.uv_layers["PrintUV"].data.foreach_get("uv", uv)
    (u0, v0), (u1, v1) = uv.reshape(-1, 2).min(0), uv.reshape(-1, 2).max(0)
    s = sheet.size
    a = np.asarray(sheet.img)[round((1 - v1) * s):round((1 - v0) * s), round(u0 * s):round(u1 * s), 3]
    return np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]]).mean() < 64


def _print_factor(art, m2):
    """How many times denser than plain paint each printed patch may be."""
    return np.where(art > 0.0, PRINT * np.clip(np.sqrt(SMALL / np.maximum(m2, 1e-9)), 1.0, 2.0), 1.0)


def _layout(obj, size, margin_px, factor, art, overhead=()):
    """Shares the atlas out. `factor` per part scales its islands; printed patches
    (`art`: pixels per metre of their artwork) never get more than was drawn;
    faces that rest on the floor get next to nothing (`overhead`: parts that hang
    at the ceiling, whose undersides are seen)."""
    me = obj.data
    n = len(me.polygons)
    start, total, part = (np.empty(n, np.int32) for _ in range(3))
    me.polygons.foreach_get("loop_start", start)
    me.polygons.foreach_get("loop_total", total)
    me.attributes["jk_part"].data.foreach_get("value", part)
    area, normal = np.empty(n, np.float32), np.empty(n * 3, np.float32)
    me.polygons.foreach_get("area", area)
    me.polygons.foreach_get("normal", normal)
    vert, co = np.empty(len(me.loops), np.int32), np.empty(len(me.vertices) * 3, np.float32)
    me.loops.foreach_get("vertex_index", vert)
    me.vertices.foreach_get("co", co)
    low = np.abs(np.minimum.reduceat(co.reshape(-1, 3)[vert, 2], start)) < 0.012
    floor = low & (normal.reshape(-1, 3)[:, 2] < -0.98) & ~np.isin(part, list(overhead))
    face = np.repeat(np.arange(n), total)
    after = np.arange(len(me.loops)) + 1
    after[start + total - 1] = start
    m2 = np.maximum(np.bincount(part, area, len(factor)), 1e-9)

    def read():
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers["UVMap"].data.foreach_get("uv", uv)
        return uv.reshape(-1, 2)

    def pack(uv):
        me.uv_layers["UVMap"].data.foreach_set("uv", uv.astype(np.float32).ravel())
        C.select_only([obj])
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.select_all(action="SELECT")
        # the default method leaves twice the margin asked for, half the atlas went to gaps
        bpy.ops.uv.pack_islands(rotate=True, margin=margin_px / float(size), margin_method="FRACTION")
        bpy.ops.object.mode_set(mode="OBJECT")

    uv = read() * factor[part][face, None]
    c = np.add.reduceat(uv, start) / total[:, None]
    uv = np.where(floor[face, None], c[face] + (uv - c[face]) * 0.06, uv)
    pack(uv)
    if art.any():
        uv = read()
        px = np.abs(np.add.reduceat(uv[:, 0] * uv[after, 1] - uv[after, 0] * uv[:, 1], start)) * 0.5 * size * size
        got = np.sqrt(np.bincount(part, px, len(factor)) / m2)
        fine = np.where(art > 0.0, np.clip(art / np.maximum(got, 1e-6), 1.0 / _print_factor(art, m2), 1.0), 1.0)
        if fine.min() < 0.95:
            pack(uv * fine[part][face, None])


def build(modules: dict, sheet_size=2048, seed=7):
    """Runs the module builders ({mesh name: fn(kit)}) 30 m apart on one print
    sheet. Returns (sheet, {name: parts}, {name: offset})."""
    sheet = Sheet(sheet_size)
    groups, offsets = {}, {}
    for i, (name, fn) in enumerate(modules.items()):
        k = Kit(sheet, seed + i)
        fn(k)
        off = Vector((i * 30.0, 0.0, 0.0))
        for p in k.parts:
            p.data.transform(Matrix.Translation(off))
        groups[name] = k.parts
        offsets[name] = off
    return sheet, groups, offsets


def bake_kit(name, modules, size, out_dir, emission=1.0, ao_distance=0.1, grain=70.0, margin_px=3, edge=0.17, edge_r=0.006,
             specular=C.MATTE_SPECULAR, floor_shade=0.12, height=1.0, sheet_size=2048, ao_strength=0.55, ao_samples=20,
             density=None):
    """Builds every module, bakes one atlas for all of them and exports
    <out_dir>/<name>.glb with one named mesh per module at its own origin.
    density: {module: factor} gives a module more (or fewer) texels."""
    sheet, groups, offsets = build(modules, sheet_size)
    parts = [p for ps in groups.values() for p in ps]
    W.mark_parts(parts)
    idx = {id(p): i for i, p in enumerate(parts)}
    overhead = {i for i, p in enumerate(parts) if p.name.split(".")[0] == "Overhead"}
    art = np.array([_artwork(p, sheet) for p in parts])
    paint = {i for i, p in enumerate(parts) if art[i] > 0.0 and _sheer(p, sheet)}
    factor = np.array([(density or {}).get(n, 1.0) * (0.45 if p.name.split(".")[0] in LOW_PARTS else 1.0)
                       for n, ps in groups.items() for p in ps])
    factor = factor * _print_factor(art, np.array([sum(f.area for f in p.data.polygons) for p in parts]))
    obj = W.join(parts, name)
    W.shade(obj, 38)
    obj.data.uv_layers.active = obj.data.uv_layers["UVMap"]
    C.unwrap_non_overlapping_uv(obj, size=size, margin_px=margin_px)
    _layout(obj, size, margin_px, factor, art, overhead)
    img = sheet.image(name + "_prints") if sheet.x > 6 or sheet.y > 6 else None
    kit_material(obj, name + "_mat", specular, emission, grain, img, edge, edge_r, floor_shade, height)
    # the print layer must not be mistaken for the bake target
    obj.data.uv_layers.active = obj.data.uv_layers["UVMap"]
    obj.data.uv_layers["UVMap"].active_render = True
    metal = any(p > 0 for p in _metals(obj))
    W.bake_set(obj, size, emission > 0.0, metal, ao_strength=ao_strength, ao_distance=ao_distance, ao_samples=ao_samples, paint=paint)
    objs = W._split_groups(obj, groups, idx)
    for o in objs:
        o.data.transform(Matrix.Translation(-offsets[o.name]))
        o.data.uv_layers.remove(o.data.uv_layers["PrintUV"])
        if "jk_extra" in o.data.color_attributes:
            o.data.color_attributes.remove(o.data.color_attributes["jk_extra"])
    W.strip(objs)
    os.makedirs(out_dir, exist_ok=True)
    C.export_glb(os.path.join(out_dir, name + ".glb"), objs)
    return objs


def _metals(obj):
    a = obj.data.color_attributes["jk_pbr"].data
    v = np.empty(len(a) * 4, dtype=np.float32)
    a.foreach_get("color", v)
    return np.unique(v.reshape(-1, 4)[:, 1])


# --- previews --------------------------------------------------------------------------------

def draft(name, modules, path, tile=460, samples=24, views=((32.0, 22.0),), sheet_size=2048, cols=4):
    """Quick look without baking: every module rendered with the live material."""
    sheet, groups, offsets = build(modules, sheet_size)
    img = sheet.image(name + "_prints")
    objs = []
    for n, parts in groups.items():
        W.mark_parts(parts)
        o = W.join(parts, n)
        W.shade(o, 38)
        kit_material(o, n + "_mat", C.MATTE_SPECULAR, 1.0, 70.0, img)
        o.data.transform(Matrix.Translation(-offsets[n]))
        objs.append(o)
    contact_sheet(objs, path, tile, samples, views, cols)
    return objs


def contact_sheet(objs, path, tile=460, samples=24, views=((32.0, 22.0),), cols=4):
    """One picture per object and view, on a soft grey floor, in a labelled grid."""
    import tempfile
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.render.resolution_x = scene.render.resolution_y = tile
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    world = scene.world or bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = C.hex_rgba("8d97a6")
    bg.inputs["Strength"].default_value = 0.75
    temp = []
    for col, energy, rot in (("ffe2c0", 3.2, (48, 0, 38)), ("c4d4ef", 1.1, (62, 0, -130))):
        ld = bpy.data.lights.new("PrevSun", "SUN")
        ld.color = C.hex_rgba(col)[:3]
        ld.energy = energy
        ld.angle = 0.25
        lo = bpy.data.objects.new("PrevSun", ld)
        lo.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.collection.objects.link(lo)
        temp.append(lo)
    me = bpy.data.meshes.new("PrevFloor")
    me.from_pydata([(-40, -40, 0), (40, -40, 0), (40, 40, 0), (-40, 40, 0)], [], [(0, 1, 2, 3)])
    fl = bpy.data.objects.new("PrevFloor", me)
    fm = bpy.data.materials.new("PrevFloor")
    fm.use_nodes = True
    C._socket(fm.node_tree.nodes["Principled BSDF"], "Base Color").default_value = C.hex_rgba("4a5768")
    C._socket(fm.node_tree.nodes["Principled BSDF"], "Roughness").default_value = 0.9
    me.materials.append(fm)
    scene.collection.objects.link(fl)
    temp.append(fl)
    cd = bpy.data.cameras.new("PrevCam")
    cd.lens = 60
    cam = bpy.data.objects.new("PrevCam", cd)
    scene.collection.objects.link(cam)
    temp.append(cam)
    scene.camera = cam
    tmp = tempfile.mkdtemp(prefix="jk_sheet_")
    tiles = []
    for o in objs:
        for p in objs:
            p.hide_render = p is not o
        lo, hi = C.world_bounds(o)
        fl.location.z = lo.z - 0.0005
        ctr = (lo + hi) / 2
        rad = max((hi - lo).length / 2, 0.01)
        cd.clip_start = rad * 0.02
        for v, (az, el) in enumerate(views):
            a, e = math.radians(az), math.radians(el)
            dist = rad / math.tan(cd.angle / 2) * 1.02
            cam.location = ctr + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist
            cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
            fp = os.path.join(tmp, f"{o.name}_{v}.png")
            scene.render.filepath = fp
            bpy.ops.render.render(write_still=True)
            im = Image.open(fp).convert("RGB")
            d = ImageDraw.Draw(im)
            size = hi - lo
            d.text((8, 6), f"{o.name}  {W.tri_count(o)} tris  {size.x:.2f}x{size.z:.2f}x{size.y:.2f}", font=font("Barlow-SemiBold", 17),
                   fill="#ffffff", stroke_width=2, stroke_fill="#222831")
            tiles.append(im)
    rows = math.ceil(len(tiles) / cols)
    sheet = Image.new("RGB", (tile * min(cols, len(tiles)), tile * rows), "#30363f")
    for i, im in enumerate(tiles):
        sheet.paste(im, ((i % cols) * tile, (i // cols) * tile))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sheet.save(path)
    for o in temp:
        bpy.data.objects.remove(o, do_unlink=True)
    for o in objs:
        o.hide_render = False
    print("SHEET", path, flush=True)
