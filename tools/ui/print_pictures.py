#!/usr/bin/env python3
"""Step 2 of the catalogue pictures: turns the renders of render_pictures.py
into two-plate prints (a flat colour plate and a navy line plate that never
sit perfectly on each other) and writes assets/ui/pics/<name>.png.

    python3 tools/ui/print_pictures.py DIR [--px 288] [--only a,b]
"""
import argparse
import glob
import os
import zlib

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "ui", "pics")
INK = np.array([0x26, 0x34, 0x4A]) / 255.0
PAPER = np.array([0xED, 0xE4, 0xD3]) / 255.0


def srgb(x):
    x = np.clip(x, 0, 1)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - 0.055)


def noise(shape, sigma, seed):
    n = ndi.gaussian_filter(np.random.default_rng(seed).standard_normal(shape), sigma)
    return n / n.std()


def grow(mask, r):
    """Soft-edged dilation by r pixels."""
    return np.clip(r + 0.5 - ndi.distance_transform_edt(~mask), 0, 1)


def printed(f, px):
    z = np.load(f)
    n = z["Normal"].astype(np.float32)
    alpha = z["Alpha"]
    H = alpha.shape[0]
    k = H / px
    seed = zlib.crc32(os.path.basename(f).encode()) % 100000
    solid = alpha > 0.5
    # base colour: diffuse, or the glossy colour where the thing is metal
    dif, glo = z["DiffCol"].astype(np.float32), z["GlossCol"].astype(np.float32)
    metal = (glo.max(-1) > dif.max(-1) * 1.6)[..., None]
    base = srgb(np.where(metal, glo * 0.75, dif))
    base = ndi.median_filter(base, size=(5, 5, 1))
    ax = z["axes"]
    L = np.array([-0.52, 0.62, 0.59])                       # picture space: from the upper left
    cam = np.stack([(n * ax[0]).sum(-1), (n * ax[1]).sum(-1), (n * ax[2]).sum(-1)], -1)
    cam = ndi.gaussian_filter(cam, (1.0, 1.0, 0))
    lam = (cam * (L / np.linalg.norm(L))).sum(-1)
    ao = np.clip(ndi.gaussian_filter(z["AO"], 2.0), 0, 1)
    light = lam * 0.62 + 0.30 * ao + 0.10
    # three inks: shade, body, light, with a slightly wandering border
    wob = noise((H, H), 7, seed) * 0.018
    s = 0.7 * k / H * 10
    t_dark = np.clip((light + wob - 0.30) / 0.05 + 0.5, 0, 1)
    t_lite = np.clip((light + wob - 0.74) / 0.05 + 0.5, 0, 1)
    shade = base * np.array([0.66, 0.68, 0.80]) * 0.96
    lite = base + (1 - base) * 0.30
    col = shade + (base - shade) * t_dark[..., None]
    col = col + (lite - col) * t_lite[..., None]
    # shine of crystals and metal: a hard white patch
    hv = np.array([-0.30, 0.36, 0.88])
    spec = (cam * hv / np.linalg.norm(hv)).sum(-1)
    gloss = np.where(metal[..., 0], 0.7, 0.0)
    if "min_" in os.path.basename(f):
        sat = base.max(-1) - base.min(-1)
        gloss = np.maximum(gloss, 0.8 * ((sat > 0.16) | (base.mean(-1) > 0.6)))
    col = col + (np.array([1.0, 0.98, 0.94]) - col) * (np.clip((spec - 0.955) / 0.02, 0, 1) * gloss)[..., None]
    col = np.clip(col + z["Emit"].astype(np.float32) * 0.4, 0, 1)
    # muted like ink on cream stock
    grey = col.mean(-1, keepdims=True)
    col = grey + (col - grey) * 0.94
    col = col * (0.93 + 0.07 * PAPER)
    # --- line plate
    depth = np.where(solid, z["Depth"], z["Depth"][solid].max() if solid.any() else 1)
    span = float(z["span"])
    gz = np.maximum(np.abs(depth - np.roll(depth, 1, 0)), np.abs(depth - np.roll(depth, 1, 1)))
    flat = np.clip(cam[..., 2], 0.15, 1)
    jump = gz * flat > span * 0.010
    dn = np.maximum((1 - (cam * np.roll(cam, 2, 0)).sum(-1)), (1 - (cam * np.roll(cam, 2, 1)).sum(-1)))
    crease = dn > 0.16
    da = np.maximum(np.abs(base - np.roll(base, 2, 0)).sum(-1), np.abs(base - np.roll(base, 2, 1)).sum(-1))
    seam = da > 0.42
    inner = solid & ndi.binary_erosion(solid, iterations=int(2 * k))
    rim = solid & ~ndi.binary_erosion(solid, iterations=max(1, int(0.5 * k)))
    def clean(m, least):
        lab, c = ndi.label(m, np.ones((3, 3)))
        if c == 0:
            return m
        size = ndi.sum(m, lab, range(1, c + 1))
        return np.isin(lab, 1 + np.where(size > least)[0])
    line = np.maximum(grow(rim, 0.95 * k), grow(clean(jump & solid, 12 * k), 0.62 * k))
    line = np.maximum(line, grow(clean(crease & inner, 14 * k), 0.30 * k) * 0.85)
    line = np.maximum(line, grow(clean(seam & inner, 16 * k), 0.22 * k) * 0.6)
    # the plates: colour a hair off, ink edge alive, tiny dry spots
    dx, dy = np.random.default_rng(seed).uniform(-1, 1, 2)
    m = np.hypot(dx, dy) + 1e-6
    off = (dy / m * 1.0 * k, dx / m * 1.2 * k)
    c_a = ndi.shift(solid.astype(np.float32), off, order=1)
    c_col = np.stack([ndi.shift(col[..., i], off, order=1, mode="nearest") for i in range(3)], -1)
    dry = 1 - np.clip((noise((H, H), 1.1 * k, seed + 3) - 2.5), 0, 1) * 0.5
    c_a = c_a * dry
    warp = [noise((H, H), 3.2 * k, seed + 5 + i) * 0.22 * k for i in (0, 1)]
    yy, xx = np.mgrid[0:H, 0:H].astype(np.float32)
    line = ndi.map_coordinates(line, [yy + warp[0], xx + warp[1]], order=1)
    a = line + c_a * (1 - line)
    rgb = (INK * line[..., None] + c_col * (c_a * (1 - line))[..., None]) / np.maximum(a, 1e-4)[..., None]
    rgba = np.dstack([rgb * a[..., None], a])
    im = [np.asarray(Image.fromarray(rgba[..., i].astype(np.float32), "F").resize((px, px), Image.LANCZOS)) for i in range(4)]
    a = np.clip(im[3], 0, 1)
    rgb = np.clip(np.stack(im[:3], -1) / np.maximum(a, 1e-3)[..., None], 0, 1)
    rgb = np.where(a[..., None] > 0.004, rgb, INK)
    return np.dstack([rgb, a])


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("--px", type=int, default=288)
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    only = [x for x in a.only.split(",") if x]
    os.makedirs(OUT, exist_ok=True)
    for f in sorted(glob.glob(os.path.join(a.dir, "*.npz"))):
        n = os.path.basename(f)[:-4]
        if only and n not in only:
            continue
        im = printed(f, a.px)
        Image.fromarray((im * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, n + ".png"), optimize=True)
        print("print", n)
