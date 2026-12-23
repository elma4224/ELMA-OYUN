"""What fills a geode: the rock the crystal is dug out of (scripts/station/rock_fill.gd).

    /opt/pyenv/bin/python tools/rock/build_fill.py [--only clay] [--sheet sheet.png]

One pair of 512 px tiles per kind, each tile 6 cm of rock, seamless:
  <kind>_albedo.png    colour (light shading baked in)
  <kind>_detail.png    r, g: normal (OpenGL, +Y up), b: roughness, a: height
Kinds: clay (grey stone), sand (sandstone), slate, crust (iron), frost (ice).
The relief itself is dug by the player and comes from a height field in the game.
"""

import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(REPO, "assets", "rock")
N = 512
MM = N / 60.0                            # texels per millimetre


def fbm(seed, scale_mm, beta=1.9, cut_mm=0.25):
    """Seamless cloud noise, 0 .. 1: detail from scale_mm down to cut_mm."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((N, N)))
    k = np.hypot(*np.meshgrid(np.fft.fftfreq(N), np.fft.fftfreq(N)))
    lo, hi = 1.0 / (scale_mm * MM), 1.0 / (cut_mm * MM)
    a = np.where(k > 0, 1.0 / np.maximum(k, lo) ** beta, 0.0) * np.exp(-(k / hi) ** 2)
    a[k < lo * 0.45] = 0.0
    x = np.fft.ifft2(f * a).real
    x = (x - x.mean()) / x.std()
    return 0.5 + 0.5 * np.tanh(x * 0.62)


def cells(seed, count):
    """Seamless Worley cells: (nearest distance, second, index), in texels."""
    rng = np.random.default_rng(seed)
    p = rng.uniform(0, N, (count, 2))
    tiled = np.concatenate([p + np.array([i, j]) * N for i in (-1, 0, 1) for j in (-1, 0, 1)])
    yy, xx = np.mgrid[0:N, 0:N]
    d, i = cKDTree(tiled).query(np.stack([yy.ravel(), xx.ravel()], 1), k=2)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), (i[:, 0] % count).reshape(N, N)


def grit(seed, count, r_mm, stretch=0.5):
    """Small stones lying in the ground: (height 0 .. 1, id or -1)."""
    rng = np.random.default_rng(seed)
    h = np.zeros((N, N))
    who = np.full((N, N), -1)
    for n in range(count):
        r = rng.uniform(*r_mm) * MM
        cy, cx = rng.uniform(0, N, 2)
        a, q = rng.uniform(0, np.pi), rng.uniform(1.0 - stretch, 1.0)
        R = int(r * 1.5) + 2
        yy, xx = np.mgrid[-R:R + 1, -R:R + 1].astype(float)
        u, v = xx * np.cos(a) + yy * np.sin(a), (-xx * np.sin(a) + yy * np.cos(a)) / q
        d = np.hypot(u, v) * (1 + 0.16 * np.sin(np.arctan2(v, u) * 3 + rng.uniform(0, 6)) + 0.09 * np.sin(np.arctan2(v, u) * 5 + rng.uniform(0, 6)))
        b = np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1)) * min(1.0, r / (0.9 * MM))
        iy, ix = (int(cy) + yy.astype(int)) % N, (int(cx) + xx.astype(int)) % N
        more = b > h[iy, ix]
        h[iy, ix] = np.where(more, b, h[iy, ix])
        who[iy, ix] = np.where(more, n, who[iy, ix])
    return h, who


def hexa(c):
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def solid(c):
    return np.broadcast_to(hexa(c), (N, N, 3)).copy()


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(x, mm):
    return nd.gaussian_filter(x, mm * MM, mode="wrap")


def cavity(h, mm):
    """How far a point lies under its surroundings (0 .. 1), for shading."""
    return np.clip((blur(h, mm) - h), 0, None)


def clay():
    """Dense clay with rounded grit: comes off in peels."""
    big, mid, fine = fbm(11, 26), fbm(12, 8, 2.3), fbm(13, 2.2, 1.8, 0.3)
    g, who = grit(14, 90, (0.45, 1.25), 0.35)
    tone = np.random.default_rng(15).uniform(0, 1, 91)[who]
    h = 0.40 * mid + 0.10 * fine + 0.60 * g
    c = mix(solid("80665a"), solid("a58b78"), smooth(0.65 * big + 0.35 * mid, 0.25, 0.78))
    c = mix(c, solid("6f5549"), 0.5 * smooth(fbm(17, 12, 2.3), 0.58, 0.85))
    pebble = np.where((tone > 0.6)[..., None], solid("d2c3ad"), np.where((tone > 0.3)[..., None], solid("6a5850"), solid("a08a7a")))
    c = mix(c, pebble, smooth(g, 0.10, 0.34))
    c *= (0.95 + 0.10 * fine)[..., None]
    rough = 0.88 + 0.06 * fine - 0.14 * smooth(g, 0.2, 0.6)
    return c, h, rough, 0.95


def sand():
    """Packed sand in soft bands: a few grains catch the light."""
    big, mid, fine = fbm(21, 24), fbm(22, 7, 2.2), fbm(27, 1.1, 1.2, 0.2)
    d1, d2, who = cells(23, 5200)
    r = np.random.default_rng(24)
    grain = np.sqrt(np.clip(1 - (d1 / (0.40 * MM)) ** 2, 0, 1))
    tone, hue = r.uniform(0, 1, 5200)[who], r.uniform(0, 1, 5200)[who]
    g, _ = grit(25, 34, (0.6, 1.5), 0.35)
    band = smooth(np.sin((np.mgrid[0:N, 0:N][0] / N * 4 + 0.9 * (mid - 0.5) + 0.6 * big) * 2 * np.pi), 0.1, 0.95)
    h = 0.40 * mid + 0.20 * grain * (0.5 + 0.5 * tone) + 0.55 * g
    c = mix(solid("b08a5a"), solid("d8ba86"), smooth(0.7 * big + 0.3 * mid, 0.22, 0.8))
    c = mix(c, solid("bf7f4e"), 0.38 * band)
    c = mix(c, solid("f0dfb8"), 0.8 * (hue > 0.95) * grain)
    c = mix(c, solid("7d5a42"), 0.7 * (hue < 0.05) * grain)
    c *= (0.90 + 0.10 * grain * (0.4 + tone))[..., None]
    rough = 0.90 - 0.45 * (hue > 0.95) * grain
    return c, h, rough, 0.75


def slate():
    """Leafy rock: thin sheets, seen as lines where a wall is cut."""
    big, mid, fine = fbm(31, 24), fbm(32, 9, 2.4), fbm(33, 2.0, 1.8, 0.3)
    y = np.mgrid[0:N, 0:N][0] / N
    leaf = (y * 18 + 0.55 * (mid - 0.5) + 0.7 * big) % 1.0
    edge = np.exp(-(np.minimum(leaf, 1 - leaf) / 0.09) ** 2)
    d1, d2, who = cells(34, 34)
    tone = np.random.default_rng(35).uniform(0, 1, 34)[who]
    h = 0.34 * tone + 0.34 * mid + 0.08 * fine - 0.22 * edge
    c = mix(solid("526070"), solid("7b8b98"), smooth(0.5 * big + 0.28 * tone + 0.22 * mid, 0.22, 0.75))
    c = mix(c, solid("66756f"), 0.45 * smooth(fbm(36, 14, 2.3), 0.55, 0.85))
    c = mix(c, solid("3d4855"), 0.42 * edge)
    c = mix(c, solid("a9bac2"), 0.35 * smooth(leaf, 0.55, 0.9) * (1 - edge))
    c *= (0.96 + 0.08 * fine)[..., None]
    return c, h, 0.64 + 0.12 * fine - 0.10 * tone, 0.8


def crust():
    """Iron crust: plum rust over dark metal lumps."""
    big, mid, fine = fbm(41, 22), fbm(42, 7, 2.2), fbm(43, 2.0, 1.7, 0.3)
    g, who = grit(44, 60, (1.2, 3.2), 0.35)
    metal = smooth(g, 0.30, 0.55)
    h = 0.42 * mid + 0.12 * fine + 0.85 * g
    c = mix(solid("6a453f"), solid("98665a"), smooth(0.5 * big + 0.5 * mid, 0.28, 0.75))
    c = mix(c, solid("b98062"), 0.55 * smooth(fbm(46, 9, 2.2), 0.62, 0.9))
    c = mix(c, solid("5b5157"), metal)
    c = mix(c, solid("8d8287"), 0.6 * smooth(g, 0.75, 0.95))
    c *= (0.93 + 0.13 * fine)[..., None]
    return c, h, 0.90 - 0.42 * metal - 0.05 * fine, 1.15


def frost():
    """Frozen mud: ice in the pores, white veins."""
    big, mid, fine = fbm(51, 24), fbm(52, 8, 2.3), fbm(53, 2.0, 1.8, 0.3)
    d1, d2, who = cells(54, 40)
    vein = np.exp(-((d2 - d1 + 12 * (mid - 0.5)) / (0.42 * MM)) ** 2) * smooth(big, 0.25, 0.6)
    ice = smooth(fbm(55, 11, 2.3), 0.58, 0.72)
    g, _ = grit(56, 60, (0.5, 1.3), 0.35)
    h = 0.42 * mid + 0.08 * fine * (1 - ice) + 0.45 * g + 0.14 * vein
    c = mix(solid("66737f"), solid("8f9ca6"), smooth(0.6 * big + 0.4 * mid, 0.25, 0.78))
    c = mix(c, solid("776c66"), 0.50 * smooth(fbm(57, 16, 2.2), 0.5, 0.8))
    c = mix(c, solid("a9cad5"), 0.62 * ice)
    c = mix(c, solid("e4edee"), 0.70 * vein)
    c *= (0.95 + 0.09 * fine)[..., None]
    return c, h, 0.82 - 0.54 * ice - 0.10 * vein, 0.95


KINDS = {"clay": clay, "sand": sand, "slate": slate, "crust": crust, "frost": frost}


def build(kind):
    c, h, rough, depth = KINDS[kind]()                  # depth: height of 1.0 in millimetres
    c = np.clip(c * (1 - 1.1 * cavity(h, 0.55))[..., None] * (1 - 0.6 * cavity(h, 1.8))[..., None], 0.035, 0.93)
    s = depth * MM                                       # height in texels
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * s
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * s
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)        # rows run down: +Y is up
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    height = (h - h.min()) / (h.max() - h.min())
    detail = np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, np.clip(rough, 0.05, 1), height])
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((c * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, kind + "_albedo.png"), optimize=True)
    Image.fromarray((detail * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, kind + "_detail.png"), optimize=True)
    print(kind, "albedo", c.reshape(-1, 3).mean(0).round(3), "rough", round(float(rough.mean()), 2))
    # a lit look for the sheet
    l = np.array([-0.45, 0.55, 0.70])
    return np.clip(c * (0.35 + 0.9 * np.clip(n @ (l / np.linalg.norm(l)), 0, 1))[..., None], 0, 1)


if __name__ == "__main__":
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None
    looks = [build(k) for k in KINDS if only in (None, k)]
    if "--sheet" in sys.argv:
        Image.fromarray((np.concatenate(looks, 1) * 255).astype(np.uint8)).save(sys.argv[sys.argv.index("--sheet") + 1])
