#!/usr/bin/env python3
"""Paper, ink and small signs of the menus (assets/ui).

The menus look like a printed parts catalogue: cream stock, navy ink, brick
orange as the second plate. Everything here is drawn by this script; no
outside images.

  python3 tools/ui/build_ui_art.py [--only name,name]

Nine-slice pictures are drawn at twice the size they are shown at (InkBox in
scripts/ui/ink_box.gd draws them at half scale). Ink pictures are white with
alpha: the game tints them.
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ndi

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "ui")
PAPER = np.array([0xED, 0xE4, 0xD3]) / 255.0
SLIP = np.array([0xF1, 0xE9, 0xDA]) / 255.0
SHADOW = np.array([0x16, 0x1D, 0x2A]) / 255.0


def noise(shape, sigma, seed, wrap=True):
    """Smooth noise, mean 0, standard deviation 1."""
    n = np.random.default_rng(seed).standard_normal(shape)
    n = ndi.gaussian_filter(n, sigma, mode="wrap" if wrap else "reflect")
    return (n - n.mean()) / n.std()


def fibres(shape, count, seed, length=26):
    """Short curved paper fibres, 0 .. 1."""
    rng = np.random.default_rng(seed)
    im = Image.new("L", (shape[1] * 2, shape[0] * 2), 0)
    d = ImageDraw.Draw(im)
    for _ in range(count):
        x, y = rng.uniform(0, shape[1] * 2), rng.uniform(0, shape[0] * 2)
        a = rng.uniform(0, np.pi * 2)
        pts = [(x, y)]
        for _k in range(6):
            a += rng.normal(0, 0.35)
            x += np.cos(a) * length / 3
            y += np.sin(a) * length / 3
            pts.append((x, y))
        d.line(pts, fill=int(rng.uniform(60, 200)), width=1)
    return np.asarray(im.resize((shape[1], shape[0]), Image.LANCZOS)) / 255.0


def save(name, rgba):
    os.makedirs(OUT, exist_ok=True)
    a = (np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(a, "RGBA" if a.shape[2] == 4 else "RGB").save(os.path.join(OUT, name + ".png"), optimize=True)
    print("ui", name, a.shape[1], "x", a.shape[0])


def rounded(shape, x0, y0, x1, y1, r, wob=0.0, seed=1, soft=0.7):
    """Alpha of a rounded rectangle whose edge wavers by `wob` pixels."""
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(float)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    qx = np.abs(xx - cx) - (x1 - x0) / 2 + r
    qy = np.abs(yy - cy) - (y1 - y0) / 2 + r
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
    if wob:
        d = d + noise(shape, 5.0, seed) * wob * 0.6 + noise(shape, 1.6, seed + 1) * wob * 0.4
    return np.clip(0.5 - d / (2 * soft), 0, 1), d


def paper(name, size, pad, off, blur, alpha, base, r=9, wob=0.9, seed=3, age=0.035):
    h, w = size
    a, d = rounded((h, w), pad, pad, w - pad, h - pad, r, wob, seed)
    body = np.ones((h, w, 3)) * base
    tone = noise((h, w), 38, seed + 5) * 0.006 + noise((h, w), 0.8, seed + 6) * 0.006
    f = fibres((h, w), int(h * w / 900), seed + 7)
    edge = np.clip(1 + d / 46.0, 0, 1) ** 2            # 1 at the rim, 0 well inside
    body = body * (1 + tone[..., None]) - f[..., None] * 0.02
    body = body * (1 - edge[..., None] * np.array([age, age * 1.25, age * 1.9]))
    # a light rim on top and left, where the sheet catches the lamp
    sh = ndi.gaussian_filter(np.roll(a, off, axis=0), blur) * alpha
    out_a = a + sh * (1 - a)
    rgb = (body * a[..., None] + SHADOW * (sh * (1 - a))[..., None]) / np.maximum(out_a, 1e-5)[..., None]
    save(name, np.dstack([rgb, out_a]))


def ink_edge(shape, seed, rough):
    return noise(shape, 2.2, seed) * rough * 0.6 + noise(shape, 0.9, seed + 1) * rough * 0.4


def voids(shape, seed, amount=1.0):
    """Tiny holes where the ink did not take."""
    n = noise(shape, 0.9, seed)
    m = noise(shape, 14, seed + 1)
    return 1 - np.clip((n - 2.35 + m * 0.35) * 2.0, 0, 1) * 0.55 * amount


def ink_block(name, size, pad, r, rough=0.8, seed=11):
    h, w = size
    _a, d = rounded((h, w), pad, pad, w - pad, h - pad, r)
    a = np.clip(0.5 - (d + ink_edge((h, w), seed, rough)) / 1.5, 0, 1) * voids((h, w), seed + 4)
    save(name, np.dstack([np.ones((h, w, 3)), a]))


def ink_frame(name, size, pad, r, line, rough=0.55, seed=21, dash=0):
    h, w = size
    _a, d = rounded((h, w), pad, pad, w - pad, h - pad, r)
    band = np.abs(d + line / 2) - line / 2 + ink_edge((h, w), seed, rough) * 0.8
    a = np.clip(0.5 - band / 1.4, 0, 1) * voids((h, w), seed + 4)
    if dash:
        yy, xx = np.mgrid[0:h, 0:w]
        on = np.where(np.abs(xx - w / 2) * h > np.abs(yy - h / 2) * w, yy, xx) % dash < dash * 0.58
        a = a * ndi.gaussian_filter(on.astype(float), 0.6)
    save(name, np.dstack([np.ones((h, w, 3)), a]))


def tab(name, size=(110, 220), pad=8, r=16, seed=41):
    """An index tab: round at the top, open at the bottom."""
    h, w = size
    a, d = rounded((h, w), pad, pad, w - pad, h + 60, r, 0.8, seed)
    body = np.ones((h, w, 3)) * PAPER * (1 + noise((h, w), 0.8, seed + 2)[..., None] * 0.006)
    save(name, np.dstack([body, a]))


def grain(name="grain", n=512):
    """Paper grain laid over print by multiplying: ink and stock both get it."""
    g = noise((n, n), 0.7, 61) * 0.011 + noise((n, n), 2.4, 62) * 0.007 + noise((n, n), 30, 63) * 0.006
    f = fibres((n, n), 420, 64)
    v = np.clip(0.975 + g - f * 0.03, 0.86, 1.0)
    save(name, np.dstack([v, v * 0.998, v * 0.992]))


def rub(name="rub", n=512):
    """Where a rubber stamp or a dry roller left gaps: alpha multiplier."""
    v = 1 - np.clip(noise((n, n), 1.3, 71) * 0.42 + noise((n, n), 9, 72) * 0.36 - 0.42, 0, 0.92)
    save(name, np.dstack([v, v, v]))


# --- signs: drawn eight times larger, then given an ink edge ------------------------------

S = 96          # shown at 48 or smaller


def sign(name, draw, seed, rough=0.55):
    k = 6
    im = Image.new("L", (S * k, S * k), 0)
    d = ImageDraw.Draw(im)
    draw(d, lambda *p: [(x * k, y * k) for x, y in p], k)
    a = np.asarray(im.resize((S * 2, S * 2), Image.LANCZOS)) / 255.0
    f = ndi.distance_transform_edt(a > 0.5) - ndi.distance_transform_edt(a <= 0.5)
    f = ndi.gaussian_filter(f, 1.0) + ink_edge(f.shape, seed, rough)
    a = np.clip(0.5 + f / 1.7, 0, 1) * voids(f.shape, seed + 3, 0.8)
    im = Image.fromarray((a * 255).astype(np.uint8)).resize((S, S), Image.LANCZOS)
    a = np.asarray(im) / 255.0
    save("sign_" + name, np.dstack([np.ones((S, S, 3)), a]))


def poly(d, P, pts, fill=255):
    d.polygon(P(*pts), fill=fill)


def stroke(d, P, k, pts, w, fill=255, close=False):
    p = P(*(pts + [pts[0]] if close else pts))
    d.line(p, fill=fill, width=int(w * k), joint="curve")
    for x, y in p:
        d.ellipse((x - w * k / 2, y - w * k / 2, x + w * k / 2, y + w * k / 2), fill=fill)


def signs():
    out = {}

    def shard(d, P, k):
        # the visitors' money: a splinter of crystal with two facets
        o = [(48, 8), (68, 34), (60, 84), (40, 88), (26, 40)]
        poly(d, P, o)
        poly(d, P, [(48, 18), (55, 38), (50, 78), (44, 80), (34, 42)], 0)
        stroke(d, P, k, [(48, 14), (47, 82)], 4.5)
        stroke(d, P, k, [(30, 40), (47, 46), (64, 36)], 4)
    out["shard"] = shard

    def bolt(d, P, k):
        poly(d, P, [(56, 6), (22, 54), (44, 54), (36, 90), (74, 38), (51, 38)])
    out["bolt"] = bolt

    def air(d, P, k):
        for y, x1 in ((30, 74), (48, 84), (66, 62)):
            pts = [(12 + t * (x1 - 12) / 16.0, y + 5 * np.sin(t * 0.8 + y)) for t in range(17)]
            stroke(d, P, k, pts, 7)
    out["air"] = air

    def check(d, P, k):
        stroke(d, P, k, [(16, 52), (38, 74), (80, 20)], 12)
    out["check"] = check

    def cross(d, P, k):
        stroke(d, P, k, [(22, 22), (74, 74)], 11)
        stroke(d, P, k, [(74, 22), (22, 74)], 11)
    out["cross"] = cross

    def arrow(d, P, k):
        stroke(d, P, k, [(14, 48), (78, 48)], 9)
        stroke(d, P, k, [(54, 24), (80, 48), (54, 72)], 9)
    out["arrow"] = arrow

    def chevron(d, P, k):
        stroke(d, P, k, [(36, 18), (64, 48), (36, 78)], 11)
    out["chevron"] = chevron

    def lock(d, P, k):
        d.rounded_rectangle([18 * k, 42 * k, 78 * k, 86 * k], 7 * k, fill=255)
        d.arc([28 * k, 10 * k, 68 * k, 66 * k], 180, 360, fill=255, width=int(9 * k))
        d.ellipse([42 * k, 54 * k, 54 * k, 66 * k], fill=0)
        poly(d, P, [(45, 62), (51, 62), (53, 77), (43, 77)], 0)
    out["lock"] = lock

    def clock(d, P, k):
        d.ellipse([10 * k, 10 * k, 86 * k, 86 * k], outline=255, width=int(8 * k))
        stroke(d, P, k, [(48, 28), (48, 50), (64, 60)], 7)
    out["clock"] = clock

    def star(d, P, k):
        # a cut stone seen from above: flawless
        pts = [(48 + 38 * np.cos(np.pi * i / 4 + np.pi / 8), 48 + 38 * np.sin(np.pi * i / 4 + np.pi / 8)) for i in range(8)]
        inn = [(48 + 18 * np.cos(np.pi * i / 4 + np.pi / 8), 48 + 18 * np.sin(np.pi * i / 4 + np.pi / 8)) for i in range(8)]
        stroke(d, P, k, pts, 6, close=True)
        stroke(d, P, k, inn, 5, close=True)
        for i in range(8):
            stroke(d, P, k, [pts[i], inn[i]], 4)
    out["cut"] = star

    def crack(d, P, k):
        stroke(d, P, k, [(56, 6), (42, 30), (56, 46), (36, 66), (46, 90)], 8)
        stroke(d, P, k, [(56, 46), (76, 52)], 6)
        stroke(d, P, k, [(42, 30), (24, 26)], 6)
    out["crack"] = crack

    def weight(d, P, k):
        poly(d, P, [(26, 34), (70, 34), (84, 86), (12, 86)])
        d.ellipse([34 * k, 8 * k, 62 * k, 36 * k], outline=255, width=int(8 * k))
    out["weight"] = weight

    def shine(d, P, k):
        for cx, cy, r in ((42, 52, 34), (76, 20, 15)):
            pts = []
            for i in range(8):
                rr = r if i % 2 == 0 else r * 0.24
                pts.append((cx + rr * np.sin(np.pi * i / 4), cy - rr * np.cos(np.pi * i / 4)))
            poly(d, P, pts)
    out["shine"] = shine

    def pin(d, P, k):
        d.ellipse([28 * k, 6 * k, 68 * k, 46 * k], fill=255)
        poly(d, P, [(42, 40), (54, 40), (49, 92), (47, 92)])
        d.ellipse([38 * k, 14 * k, 48 * k, 24 * k], fill=0)
    out["pin"] = pin

    def save_disk(d, P, k):
        # a page with a turned corner: a written record
        stroke(d, P, k, [(22, 10), (60, 10), (78, 28), (78, 86), (22, 86)], 7, close=True)
        stroke(d, P, k, [(60, 10), (60, 28), (78, 28)], 6)
        for y in (44, 57, 70):
            stroke(d, P, k, [(34, y), (66, y)], 5)
    out["page"] = save_disk

    def gear(d, P, k):
        for i in range(8):
            a = np.pi * i / 4
            c, s = np.cos(a), np.sin(a)
            q = [(48 + c * x - s * y, 48 + s * x + c * y) for x, y in ((22, -9), (41, -7), (41, 7), (22, 9))]
            poly(d, P, q)
        d.ellipse([20 * k, 20 * k, 76 * k, 76 * k], fill=255)
        d.ellipse([36 * k, 36 * k, 60 * k, 60 * k], fill=0)
    out["gear"] = gear

    def door(d, P, k):
        stroke(d, P, k, [(24, 88), (24, 10), (72, 10), (72, 88)], 7)
        poly(d, P, [(32, 18), (58, 26), (58, 88), (32, 88)])
        d.ellipse([48 * k, 54 * k, 54 * k, 60 * k], fill=0)
        stroke(d, P, k, [(10, 88), (86, 88)], 7)
    out["door"] = door

    def rock(d, P, k):
        o = [(20, 34), (42, 12), (68, 18), (86, 46), (74, 78), (40, 86), (12, 64)]
        stroke(d, P, k, o, 7, close=True)
        stroke(d, P, k, [(42, 12), (50, 40), (86, 46)], 5)
        stroke(d, P, k, [(50, 40), (34, 62), (12, 64)], 5)
        stroke(d, P, k, [(34, 62), (40, 86)], 5)
    out["rock"] = rock

    def book(d, P, k):
        stroke(d, P, k, [(48, 22), (30, 14), (10, 16), (10, 76), (30, 74), (48, 82), (66, 74), (86, 76), (86, 16), (66, 14)], 6.5, close=True)
        stroke(d, P, k, [(48, 22), (48, 80)], 5)
        for y in (32, 44, 56):
            stroke(d, P, k, [(20, y), (38, y + 3)], 4)
            stroke(d, P, k, [(58, y + 3), (76, y)], 4)
    out["book"] = book

    def heart(d, P, k):
        # two cups on one table: closeness
        for x in (12, 52):
            poly(d, P, [(x, 34), (x + 32, 34), (x + 27, 68), (x + 5, 68)])
        stroke(d, P, k, [(6, 80), (90, 80)], 7)
        stroke(d, P, k, [(24, 24), (30, 16), (24, 8)], 4.5)
        stroke(d, P, k, [(64, 24), (70, 16), (64, 8)], 4.5)
    out["cups"] = heart

    def mouse(d, P, k):
        d.rounded_rectangle([24 * k, 8 * k, 72 * k, 88 * k], 24 * k, outline=255, width=int(7 * k))
        poly(d, P, [(30, 34), (47, 34), (47, 14), (38, 16), (31, 24)])
        stroke(d, P, k, [(27, 38), (69, 38)], 5)
        stroke(d, P, k, [(48, 12), (48, 38)], 5)
    out["mouse"] = mouse
    for i, (n, f) in enumerate(out.items()):
        sign(n, f, 100 + i * 7)


JOBS = {
    "sheet": lambda: paper("sheet", (520, 520), 56, 16, 17, 0.42, PAPER, seed=3),
    "slip": lambda: paper("slip", (220, 300), 22, 6, 6, 0.36, SLIP, r=6, wob=0.8, seed=13, age=0.02),
    "card": lambda: paper("card", (200, 200), 8, 2, 2.2, 0.22, SLIP * 1.006, r=7, wob=0.7, seed=23, age=0.012),
    "tab": lambda: tab("tab"),
    "block": lambda: ink_block("block", (120, 160), 6, 7),
    "frame": lambda: ink_frame("frame", (120, 160), 6, 7, 3.2),
    "frame_bold": lambda: ink_frame("frame_bold", (120, 160), 6, 8, 6.4, seed=26),
    "frame_dash": lambda: ink_frame("frame_dash", (120, 160), 6, 7, 3.2, seed=27, dash=20),
    "grain": grain,
    "rub": rub,
    "signs": signs,
}

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    only = [x for x in ap.parse_args().only.split(",") if x]
    for job, fn in JOBS.items():
        if not only or job in only:
            fn()
