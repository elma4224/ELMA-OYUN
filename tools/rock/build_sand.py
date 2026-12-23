"""The sand a geode is filled with (scripts/station/sand_fill.gd).

    /opt/pyenv/bin/python tools/rock/build_sand.py [--sheet sheet.png]

One seamless 1024 px tile, 4 cm of loose sand:
  assets/rock/sand_detail.png    r, g: normal (OpenGL, +Y up), b: how bright a grain is, a: a number of its own
The colours belong to the shell and are given in the game, and so is the shape
of the surface: it comes from the height field the player brushes in.
"""

import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(REPO, "assets", "rock", "sand_detail.png")
N = 1024
MM = N / 40.0                            # texels per millimetre
GRAINS = 9200


def even_points(seed, count):
    """Points that keep their distance: loose grains, no clumps and no grid."""
    r = np.random.default_rng(seed)
    p = r.uniform(0, N, (count, 2))
    for _ in range(3):
        d, i = cKDTree(p, boxsize=N).query(p, k=4)
        push = np.zeros_like(p)
        for k in range(1, 4):
            away = (p - p[i[:, k]] + N / 2) % N - N / 2
            push += away / np.maximum(d[:, k:k + 1], 1e-6) * np.maximum(0.0, N / np.sqrt(count) * 0.95 - d[:, k:k + 1]) * 0.35
        p = (p + push) % N
    return p


def build():
    r = np.random.default_rng(7)
    p = even_points(6, GRAINS)
    size = r.uniform(0.72, 1.28, GRAINS)
    lift = r.uniform(0.0, 1.0, GRAINS)
    angle, flat = r.uniform(0, np.pi, GRAINS), r.uniform(0.70, 1.0, GRAINS)
    own = r.uniform(0.0, 1.0, GRAINS)
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    at = np.stack([yy.ravel(), xx.ravel()], 1)
    _, near = cKDTree(p, boxsize=N).query(at, k=6)
    best = np.full(N * N, -9.0)
    who = np.zeros(N * N, int)
    reach = 0.31 * MM                    # half a grain: about 0.6 mm across
    for k in range(6):
        g = near[:, k]
        d = (at - p[g] + N / 2) % N - N / 2
        c, s = np.cos(angle[g]), np.sin(angle[g])
        u, v = d[:, 1] * c + d[:, 0] * s, (-d[:, 1] * s + d[:, 0] * c) / flat[g]
        dome = 1.0 - (np.hypot(u, v) / (reach * size[g])) ** 2
        h = np.sqrt(np.clip(dome, 0, 1)) * 0.8 + np.minimum(dome, 0) * 0.5 + 0.55 * lift[g]
        more = h > best
        best, who = np.where(more, h, best), np.where(more, g, who)
    h = np.maximum(best, -0.4).reshape(N, N)
    who = who.reshape(N, N)
    h = nd.gaussian_filter(h, 1.1, mode="wrap")
    s = 0.30 * MM * 0.55                 # flattened: seen from far it stays soft
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * s
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * s
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    under = np.clip(nd.gaussian_filter(h, 0.42 * MM, mode="wrap") - h, 0, None)
    tone = 0.62 + 0.26 * (own[who] - 0.5) + 0.10 * (h - h.mean()) - 0.30 * np.minimum(under, 0.35)
    tile = np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, np.clip(tone, 0, 1), r.permutation(GRAINS)[who] / GRAINS])
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray((tile * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT, optimize=True)
    print("sand", tile.shape, "tone", tone.mean().round(3), tone.std().round(3), os.path.getsize(OUT) // 1024, "KB")
    light = np.array([-0.45, 0.55, 0.70])
    return np.clip(tone * (0.35 + 0.9 * np.clip(n @ (light / np.linalg.norm(light)), 0, 1)), 0, 1)


if __name__ == "__main__":
    look = build()
    if "--sheet" in sys.argv:
        Image.fromarray((look * 255).astype(np.uint8)).save(sys.argv[sys.argv.index("--sheet") + 1])
