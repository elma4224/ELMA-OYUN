"""Four puffs of smoke or dust for the opening film: heaps of round lumps, not
photographs, so that they sit beside the modelled stones.

    /opt/pyenv/bin/python tools/space/build_puffs.py [--look file.png]

Writes assets/space/puffs.png, 2 x 2 puffs of 512 px: RG the way the surface
leans (0.5 = toward the eye), B how thick it is there, A where it is. The shader
film_puff.gdshader lights them and eats them away from the thin places.
"""
import argparse
import os

import numpy as np
import scipy.ndimage as ndi
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "space", "puffs.png")
N = 512


def cloud(n, cells, rng):
    """Smooth noise 0..1 with three octaves."""
    out = np.zeros((n, n))
    total = 0.0
    for k in range(3):
        g = rng.random((cells * 2 ** k + 3,) * 2)
        c = np.linspace(1, cells * 2 ** k + 1, n)
        out += ndi.map_coordinates(g, np.meshgrid(c, c, indexing="ij"), order=3) * 0.5 ** k
        total += 0.5 ** k
    return np.clip(out / total, 0, 1)


def puff(seed):
    rng = np.random.default_rng(seed)
    c = (np.arange(N) + 0.5) / N * 2 - 1
    x, y = np.meshgrid(c, -c)
    wx = x + 0.10 * (cloud(N, 5, rng) - 0.5)
    wy = y + 0.10 * (cloud(N, 5, rng) - 0.5)
    top = np.full((N, N), -1.0)
    lumps = []
    for i in range(70):                                       # a few big lumps in the middle, small ones on and round them
        big = i < 9
        r = rng.uniform(0.26, 0.40) if big else rng.uniform(0.09, 0.21)
        a = rng.uniform(0, 2 * np.pi)
        d = rng.uniform(0.0, 0.34) if big else rng.uniform(0.18, 0.80 - r)
        z = rng.uniform(-0.05, 0.12) if big else 0.36 * np.sqrt(max(0.0, 1 - (d / 0.72) ** 2)) + rng.uniform(-0.12, 0.10)
        lumps.append((np.cos(a) * d, np.sin(a) * d, z, r))
    for lx, ly, lz, r in lumps:
        q = r * r - (wx - lx) ** 2 - (wy - ly) ** 2
        h = np.where(q > 0, lz + np.sqrt(np.maximum(q, 0)), -1.0)
        k = 0.045                                             # they melt into one another a little
        m = np.clip(0.5 + 0.5 * (h - top) / k, 0, 1)
        top = np.where(h > -0.99, np.where(top > -0.99, top * (1 - m) + h * m + k * m * (1 - m), h), top)
    there = (top > -0.99).astype(float)
    edge = ndi.distance_transform_edt(there) / (N / 2)
    alpha = np.clip(edge / 0.055, 0, 1)
    alpha = alpha * alpha * (3 - 2 * alpha)
    h = np.where(there > 0, np.maximum(top, 0.0), 0.0)
    h = ndi.gaussian_filter(h, 2.2) + 0.030 * (cloud(N, 14, rng) - 0.5)
    gy, gx = np.gradient(h, 2.0 / N)
    nx, ny = -gx, gy
    s = np.sqrt(nx ** 2 + ny ** 2 + 0.55)
    thick = np.clip(h / max(h.max(), 1e-6), 0, 1) * (0.75 + 0.5 * (cloud(N, 6, rng) - 0.5)) * alpha
    return np.dstack([nx / s * 0.5 + 0.5, ny / s * 0.5 + 0.5, np.clip(thick, 0, 1), alpha])


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--look")
    a = p.parse_args()
    four = [puff(s) for s in (3, 8, 21, 34)]
    sheet = np.vstack([np.hstack(four[:2]), np.hstack(four[2:])])
    Image.fromarray((sheet * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT, optimize=True)
    if a.look:
        nx, ny = sheet[..., 0] * 2 - 1, sheet[..., 1] * 2 - 1
        nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1))
        lit = np.clip((nx * 0.55 + ny * 0.6 + nz * 0.58) * 0.6 + 0.4, 0, 1)[..., None]
        col = np.array([0.36, 0.33, 0.42]) * (1 - lit) + np.array([0.93, 0.86, 0.76]) * lit
        al = sheet[..., 3:]
        Image.fromarray(((col * al + np.array([0.08, 0.10, 0.17]) * (1 - al)) * 255).astype(np.uint8)).save(a.look)
    print("puffs", sheet.shape, os.path.getsize(OUT))


if __name__ == "__main__":
    main()
