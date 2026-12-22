"""Woven and printed cloth for the people of Zuva: flat pictures wrapped round
the clothes (u round the body, v from the top to the hem). PIL only.

    weave.picture("zib_coat") -> PIL image (RGB)
"""

import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "fonts", "Zuva.ttf")
W, H = 2048, 1024
CREAM, SAND, OCHRE, RUST = "#d8ccb2", "#c4b18e", "#c08a4a", "#b7653a"
NAVY, TEAL, PLUM, WINE = "#37425e", "#4f8d8a", "#4a3a63", "#7d3f55"
WORDS = ["zuva ba", "lumi timu", "numa ba tolu", "zib zub zab", "dela", "vasa halu", "sela luma", "oru zuva", "tera tolu", "neva mi"]


def _base(col, w=W, h=H, seed=1, slub=0.05):
    """Hand-woven ground: threads of slightly different strength both ways."""
    rs = np.random.RandomState(seed)
    c = np.array([int(col[i:i + 2], 16) for i in (1, 3, 5)], np.float32)
    warp = np.convolve(rs.randn(w + 8), np.ones(3) / 3, "same")[4:-4][None, :]
    weft = np.convolve(rs.randn(h + 8), np.ones(3) / 3, "same")[4:-4][:, None]
    big = np.asarray(Image.fromarray((rs.rand(12, 24) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255 - 0.5
    k = 1 + slub * (warp + weft) * 0.8 + 0.12 * big
    return Image.fromarray(np.clip(c * k[..., None], 0, 255).astype(np.uint8))


def _band(im, y0, y1, col, seed=2):
    b = _base(col, im.width, max(1, int(y1 - y0)), seed)
    im.paste(b, (0, int(y0)))


def _letters(im, y, size, col, seed=1, gap=1.2, x0=0, x1=None):
    """A line of Zuva writing all the way round."""
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(FONT, size)
    rnd = random.Random(seed)
    x = x0
    x1 = im.width if x1 is None else x1
    while x < x1:
        w = rnd.choice(WORDS)
        ln = d.textlength(w, font=f)
        if x + ln > x1:
            break
        d.text((x, y), w, font=f, fill=col)
        x += ln + size * gap


def _stitch(im, y, col, n=150, w=5, h=3):
    d = ImageDraw.Draw(im)
    for i in range(n):
        x = im.width * (i + 0.25) / n
        d.rectangle((x, y, x + im.width / n * 0.5, y + h), fill=col)


def _diamonds(im, y0, y1, n, col, inner=None):
    d = ImageDraw.Draw(im)
    c = (y0 + y1) / 2
    hh = (y1 - y0) / 2
    w = im.width / n
    for i in range(n):
        x = (i + 0.5) * w
        d.polygon([(x - w * 0.42, c), (x, c - hh), (x + w * 0.42, c), (x, c + hh)], fill=col)
        if inner:
            d.polygon([(x - w * 0.18, c), (x, c - hh * 0.44), (x + w * 0.18, c), (x, c + hh * 0.44)], fill=inner)


def _steps(im, y0, y1, n, col):
    """Terraces, the way the hillside fields were cut."""
    d = ImageDraw.Draw(im)
    w = im.width / n
    h = y1 - y0
    for i in range(n):
        x = i * w
        for k in range(4):
            d.rectangle((x + k * w / 8, y1 - (k + 1) * h / 4, x + w - k * w / 8 - w * 0.12, y1 - k * h / 4), fill=col)


def zib_coat():
    im = _base("#cdbf9f", seed=3)
    d = ImageDraw.Draw(im)
    for i in range(28):                                       # thin woven stripes down the coat
        x = W * (i + 0.5) / 28
        d.rectangle((x, 0, x + 3, H), fill="#b9a87f")
    _band(im, H * 0.845, H * 0.935, NAVY, 5)
    _letters(im, H * 0.853, 74, "#e2cf9c", 4)
    _band(im, H * 0.945, H * 0.957, RUST, 6)
    _band(im, H * 0.825, H * 0.836, RUST, 7)
    _steps(im, H * 0.785, H * 0.822, 44, "#a98f5e")
    # border along the crossing edge: u = theta/2pi, the edge runs from -0.42 rad (top) to 0.16 (hem)
    for y in range(0, int(H * 0.82), 2):
        yy = 1.445 - y / H * 1.425
        e = np.interp(yy, [0.0, 1.05, 1.44], [0.16, 0.10, -0.42]) / (2 * math.pi)
        x = ((e + 0.5) % 1.0) * W                              # the coat's u starts at the back
        d.rectangle((x + 4, y, x + 34, y + 2), fill=RUST)
        d.rectangle((x + 40, y, x + 44, y + 2), fill="#e2cf9c")
    return im


def zib_belt():
    im = _base(RUST, 2048, 128, 9)
    _letters(im, 22, 70, "#f0dcae", 9)
    _stitch(im, 6, "#f0dcae")
    _stitch(im, 118, "#f0dcae")
    return im


def zib_cape():
    im = _base("#5d4a86", seed=11)
    _band(im, H * 0.80, H * 0.905, "#3f335f", 12)
    _diamonds(im, H * 0.812, H * 0.893, 40, "#c08a4a", "#3f335f")
    _band(im, H * 0.925, H * 0.945, OCHRE, 13)
    _band(im, H * 0.765, H * 0.777, OCHRE, 14)
    d = ImageDraw.Draw(im)
    for x0, x1 in ((0, 26), (W - 26, W)):
        d.rectangle((x0, 0, x1, H), fill=OCHRE)
    for r, c in ((0.16, 26), (0.30, 26)):
        _stitch(im, H * r, "#8d78b8", 90, 5, 3)
    return im


def zib_collar():
    im = _base("#5d4a86", 1024, 256, 15)
    _band(im, 200, 256, OCHRE, 16)
    _stitch(im, 180, "#e2cf9c", 60)
    return im


def zib_sleeve():
    im = _base("#cdbf9f", 1024, 1024, 17)
    d = ImageDraw.Draw(im)
    for i in range(12):
        x = 1024 * (i + 0.5) / 12
        d.rectangle((x, 0, x + 3, 1024), fill="#b9a87f")
    _band(im, 820, 960, NAVY, 18)
    _letters(im, 846, 84, "#e2cf9c", 21)
    _band(im, 975, 1024, RUST, 19)
    _band(im, 795, 808, RUST, 20)
    return im


def zub_tunic():
    im = _base("#4c5573", seed=31, slub=0.07)
    _steps(im, H * 0.90, H * 0.965, 36, "#c9a86a")
    _band(im, H * 0.972, H * 0.985, "#c9a86a", 32)
    _stitch(im, H * 0.885, "#c9a86a", 120)
    return im


def zub_apron():
    im = _base("#8a5a3a", 1024, 1024, 33, 0.03)
    d = ImageDraw.Draw(im)
    rs = random.Random(3)
    for _ in range(90):                                        # scratches of a mason's work
        x, y, a = rs.uniform(60, 960), rs.uniform(120, 960), rs.uniform(-0.6, 0.6)
        ln = rs.uniform(14, 60)
        d.line((x, y, x + math.cos(a) * ln, y + math.sin(a) * ln), fill="#a57a55" if rs.random() < 0.6 else "#6f452b", width=rs.choice((2, 3)))
    im = im.filter(ImageFilter.GaussianBlur(0.8))
    d = ImageDraw.Draw(im)
    for x in (26, 990):
        d.rectangle((x, 0, x + 8, 1024), fill="#5f3a24")
    d.rectangle((0, 990, 1024, 998), fill="#5f3a24")
    for i in range(46):                                        # saddle stitch
        y = 1024 * (i + 0.2) / 46
        d.rectangle((42, y, 47, y + 12), fill="#e0c58e")
        d.rectangle((977, y, 982, y + 12), fill="#e0c58e")
    for i in range(40):
        x = 60 + 900 * i / 40
        d.rectangle((x, 976, x + 13, 981), fill="#e0c58e")
    # a big pocket and the mason's mark: a square, a door, a sun
    d.rounded_rectangle((300, 430, 724, 700), 22, outline="#5f3a24", width=8)
    d.rounded_rectangle((314, 444, 710, 686), 16, outline="#e0c58e", width=3)
    d.line((300, 500, 724, 500), fill="#5f3a24", width=7)
    d.rectangle((462, 170, 562, 300), outline="#e0c58e", width=10)
    d.arc((462, 120, 562, 220), 180, 360, fill="#e0c58e", width=10)
    d.ellipse((492, 196, 532, 236), fill="#e0c58e")
    return im


def zub_yoke():
    im = _base("#b7a27a", seed=35)
    _band(im, H * 0.70, H * 0.88, "#4f8d8a", 36)
    _diamonds(im, H * 0.725, H * 0.855, 34, "#e2d3ac", "#b7653a")
    _band(im, H * 0.91, H * 0.94, RUST, 37)
    _band(im, H * 0.63, H * 0.655, RUST, 38)
    _letters(im, H * 0.34, 150, "#8a7650", 6, 1.4)
    return im


def zub_belt():
    im = _base("#5a3b28", 2048, 256, 39, 0.02)
    _stitch(im, 22, "#e0c58e", 130)
    _stitch(im, 230, "#e0c58e", 130)
    _steps(im, 80, 180, 38, "#7a5338")
    return im


def zub_wrap():
    im = _base("#d3c6a9", 1024, 1024, 41, 0.09)
    d = ImageDraw.Draw(im)
    for i in range(-1, 8):                                     # the edges of the linen strip
        for s in (0, 1):
            y0 = (i + 0.0) / 6 * 1024 + s * 8
            d.line((0, y0, 1024, y0 - 1024 / 6), fill="#a8997a" if s else "#8d7f63", width=4)
    return im


def zub_sleeve():
    im = _base("#4c5573", 1024, 512, 43, 0.07)
    _band(im, 400, 512, "#5d678a", 44)
    _stitch(im, 410, "#c9a86a", 50)
    _stitch(im, 490, "#c9a86a", 50)
    return im


def zab_dress():
    im = _base("#dccfb6", seed=51)
    _band(im, H * 0.86, H * 0.945, "#4f8d8a", 52)
    _letters(im, H * 0.866, 70, "#f0e4c4", 12)
    _band(im, H * 0.955, H * 0.968, "#cf8fa8", 53)
    _band(im, H * 0.842, H * 0.853, "#cf8fa8", 54)
    d = ImageDraw.Draw(im)
    rnd = random.Random(8)
    for i in range(170):                                       # small embroidered seeds
        x, y = rnd.uniform(0, W), H * rnd.uniform(0.44, 0.82)
        r = rnd.uniform(4, 7)
        c = rnd.choice(["#4f8d8a", "#cf8fa8", "#c08a4a"])
        d.ellipse((x - r * 0.55, y - r, x + r * 0.55, y + r), fill=c)
    return im


def zab_shawl():
    im = _base("#3f7f80", seed=55)
    _letters(im, H * 0.42, 104, "#9fd0c6", 14, 0.9)
    _letters(im, H * 0.60, 104, "#9fd0c6", 15, 0.9)
    _band(im, H * 0.80, H * 0.90, "#e2d3ac", 56)
    _diamonds(im, H * 0.812, H * 0.888, 52, "#b7653a", "#e2d3ac")
    _band(im, H * 0.955, H, "#cf8fa8", 57)
    _stitch(im, H * 0.925, "#e2d3ac", 150)
    return im


def zab_scarf():
    im = _base("#cf8fa8", 1024, 256, 58)
    _stitch(im, 60, "#f3dfe2", 50)
    _stitch(im, 190, "#f3dfe2", 50)
    return im


def zab_sleeve():
    im = _base("#dccfb6", 1024, 1024, 59)
    _band(im, 830, 950, "#4f8d8a", 60)
    _letters(im, 850, 78, "#f0e4c4", 18)
    _band(im, 965, 1024, "#cf8fa8", 61)
    return im


def picture(name):
    return globals()[name]().convert("RGB")
