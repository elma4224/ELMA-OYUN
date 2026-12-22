#!/usr/bin/env python3
"""What lies outside the windows (assets/space): the sky and the broken planet
Zuva. Everything is computed here, no outside pictures.

  python3 tools/space/build_space.py [--only sky,zuva] [--small]

sky.png          4096 x 2048 equirectangular sky (u = 0 looks along -Z)
zuva_albedo.png  the planet's skin; the bite shows its layers and the crystals
zuva_bumps.png  normals in the planet's own space (not tangent space)
zuva.glb         the planet's shape, radius about 1
rocks.glb        four light faceted rocks for the ring and the drifting stones

The planet is one star-shaped surface r(d) of the direction d, so the skin, the
bite and the layers inside it are all functions of d.
"""
import argparse
import os

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "space")
# middle of the bite, seen from the hangar: right of the planet's face
BITE = np.array([0.66, 0.10, 0.74])
BITE = BITE / np.linalg.norm(BITE)


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0


# --- noise on the sphere ---------------------------------------------------------------

_G = {}


def value3(p, freq, seed):
    """Smooth value noise of 3D points (..., 3), 0 .. 1."""
    if seed not in _G:
        _G[seed] = np.random.default_rng(seed).random((64, 64, 64)).astype(np.float32)
    g = _G[seed]
    q = p * freq + 31.7
    i = np.floor(q).astype(np.int32)
    f = (q - i).astype(np.float32)
    f = f * f * f * (f * (f * 6 - 15) + 10)
    i0, i1 = i & 63, (i + 1) & 63
    x0, y0, z0 = i0[..., 0], i0[..., 1], i0[..., 2]
    x1, y1, z1 = i1[..., 0], i1[..., 1], i1[..., 2]
    fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
    a = g[x0, y0, z0] * (1 - fx) + g[x1, y0, z0] * fx
    b = g[x0, y1, z0] * (1 - fx) + g[x1, y1, z0] * fx
    c = g[x0, y0, z1] * (1 - fx) + g[x1, y0, z1] * fx
    d = g[x0, y1, z1] * (1 - fx) + g[x1, y1, z1] * fx
    return (a * (1 - fy) + b * fy) * (1 - fz) + (c * (1 - fy) + d * fy) * fz


def fbm(p, freq, seed, octaves=5, gain=0.5):
    s, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        s = s + value3(p, freq * 2 ** o, seed + o) * amp
        tot += amp
        amp *= gain
    return s / tot


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cells(p, freq, seed):
    """Nearest and second nearest feature point (Voronoi) and the cell's own number."""
    rng = np.random.default_rng(seed)
    pts = rng.normal(size=(int(freq), 3))
    pts /= np.linalg.norm(pts, axis=1)[:, None]
    from scipy.spatial import cKDTree
    d, i = cKDTree(pts).query(p.reshape(-1, 3), k=2)
    sh = p.shape[:-1]
    return d[:, 0].reshape(sh), d[:, 1].reshape(sh), rng.random(len(pts))[i[:, 0]].reshape(sh)


def directions(w, h):
    """Unit vectors of an equirectangular picture; u = 0.5 looks along +Z."""
    u = (np.arange(w) + 0.5) / w
    v = (np.arange(h) + 0.5) / h
    lon = (u - 0.5) * 2 * np.pi
    lat = (0.5 - v) * np.pi
    cl = np.cos(lat)[:, None]
    return np.stack([np.sin(lon)[None, :] * cl, np.repeat(np.sin(lat)[:, None], w, 1), np.cos(lon)[None, :] * cl], -1).astype(np.float32)


# --- Zuva --------------------------------------------------------------------------------

SEA, SHALLOW, SHORE = hexc("2c5560"), hexc("4b8381"), hexc("d3b581")
LOW, FIELD, ROCK, HIGH = hexc("8a9a68"), hexc("6f8557"), hexc("b8734c"), hexc("dcc7a6")
ICE = hexc("d9d3e2")
LAYERS = [hexc(c) for c in ("8f7bbd", "7a6494", "9a6a78", "b86f4c", "d9a56a", "e6cfa4", "a8623f")]   # from the heart out


def zuva(d):
    """Radius, colour, light of its own for every direction."""
    warp = np.stack([fbm(d, 2.3, s, 3) for s in (40, 50, 60)], -1) - 0.5
    land = fbm(d + warp * 0.55, 1.5, 7, 6, 0.52)
    land = (land - 0.5) * 2.6 + 0.53
    # terraces: the land climbs in steps
    steps = 6.0
    k = land * steps
    lvl = np.floor(k) + smooth(0.62, 0.98, k - np.floor(k))
    t = np.clip(lvl / steps, 0, 1.2)
    sea = land < 0.40
    height = np.where(sea, 0.0, (t - 0.33) * 0.062)
    col = np.where((land < 0.33)[..., None], SEA, SHALLOW)
    col = SEA + (SHALLOW - SEA) * smooth(0.22, 0.4, land)[..., None]
    for a, c in ((0.40, SHORE), (0.455, LOW), (0.56, FIELD), (0.68, ROCK), (0.82, HIGH)):
        col = np.where((land >= a)[..., None], c, col)
    edge = np.abs(k - np.floor(k) - 0.8) < 0.14
    col = np.where((edge & ~sea)[..., None], col * 0.86, col)
    # fields and dry patches, ice at the poles
    patch = fbm(d, 9.0, 80, 3)
    col = col * (0.93 + 0.14 * patch[..., None])
    pole = smooth(0.80, 0.86, np.abs(d[..., 1]) + (patch - 0.5) * 0.16)
    col = col * (1 - pole[..., None]) + ICE * pole[..., None]
    height = height + pole * 0.012
    r = 1.0 + height
    # old roads of light gone dark: thin pale lines on the land
    n1, n2, _ = cells(d, 220, 5)
    road = smooth(0.012, 0.004, n2 - n1) * (~sea) * (1 - pole) * smooth(0.45, 0.6, patch)
    col = col * (1 - 0.35 * road[..., None]) + hexc("e6d6b4") * 0.35 * road[..., None]
    # cracks running out of the bite
    ang = np.arccos(np.clip(d @ BITE, -1, 1))
    jag = np.stack([fbm(d, 9.0, s_, 4) for s_ in (110, 120, 130)], -1) - 0.5
    c1, c2, _ = cells(d + warp * 0.25 + jag * 0.10, 40, 9)
    crack = smooth(0.020, 0.004, c2 - c1) * smooth(1.7, 1.0, ang)
    r = r - 0.03 * crack
    col = col * (1 - 0.7 * crack[..., None]) + hexc("4a3440") * 0.7 * crack[..., None]
    # the bite: an open pit of broken steps down to the hollow, like a geode
    # knocked open; every step is one layer of the planet, its edge chipped
    f1, f2, fid = cells(d + warp * 0.04, 520, 12)
    turn = ang + 0.10 * (fid - 0.5) + 0.34 * (fbm(d, 2.6, 90, 4) - 0.5)
    x = np.clip((turn - 0.30) / 0.66, 0, 1.0) * len(LAYERS)
    k = np.minimum(np.floor(x), len(LAYERS) - 1)
    f = x - k
    tread = (k + smooth(0.72, 1.0, f)) / len(LAYERS)          # flat floor, then a steep riser
    inner = 0.46 + 0.54 * tread ** 0.9
    inner = np.where(turn > 0.96, 9.0, inner)
    inside = inner < r
    ri = np.minimum(r, inner)
    lay = np.array(LAYERS)[k.astype(int)]
    lay = lay * (0.90 + 0.16 * fid[..., None])
    riser = smooth(0.66, 0.80, f)
    band = 0.5 + 0.5 * np.sin(f * 60)
    lay = lay * (1 - riser[..., None] * (0.16 + 0.12 * band[..., None]))
    # the heart: crystal faces, lit from within
    g1, g2, gid = cells(d, 1500, 15)
    core = smooth(0.42, 0.30, turn) * inside
    cry = hexc("7d6bb0") * (0.72 + 0.6 * gid[..., None]) + (hexc("d6c8f4") - hexc("7d6bb0")) * smooth(0.6, 0.95, gid)[..., None] * 0.75
    cry = cry * (1 - 0.3 * smooth(0.006, 0.0, g2 - g1)[..., None])
    lay = lay * (1 - core[..., None]) + cry * core[..., None]
    ri = ri + core * (0.13 * gid - 0.02) * smooth(0.0, 0.05, g2 - g1)
    col = np.where(inside[..., None], lay, col)
    glow = np.maximum(core * (0.35 + 0.65 * smooth(0.4, 1.0, gid)), inside * 0.22 * smooth(0.75, 0.35, turn))
    rr = np.where(inside, ri, r)
    # a pale broken lip where the crust ends
    lip = smooth(0.05, 0.0, np.abs(turn - 0.96)) * (ang < 1.6)
    col = col * (1 - 0.35 * lip[..., None]) + hexc("e2cda6") * 0.35 * lip[..., None]
    return rr.astype(np.float32), np.clip(col, 0.03, 0.95).astype(np.float32), glow.astype(np.float32)


def normals(d, r, w, h):
    """Normals of the surface d * r in the planet's own space."""
    p = d * r[..., None]
    du = np.roll(p, -1, 1) - np.roll(p, 1, 1)
    dv = np.empty_like(p)
    dv[1:-1] = p[2:] - p[:-2]
    dv[0], dv[-1] = p[1] - p[0], p[-1] - p[-2]
    n = np.cross(dv, du)
    n /= np.maximum(np.linalg.norm(n, axis=-1), 1e-9)[..., None]
    n = np.where(((n * d).sum(-1) < 0)[..., None], -n, n)
    return n


def rows(fn, w, h, step=256):
    """Runs fn on strips of the picture (keeps the memory small)."""
    d = directions(w, h)
    parts = [fn(d[y:y + step]) for y in range(0, h, step)]
    return d, [np.concatenate(p) for p in zip(*parts)]


def png(name, a):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name))
    print("space", name, a.shape[1], "x", a.shape[0])


def build_zuva(small):
    import trimesh
    w = 1024 if small else 4096
    h = w // 2
    d, (r, col, glow) = rows(zuva, w, h)
    n = normals(d, ndi.gaussian_filter(r, w / 1400.0, mode=("nearest", "wrap")), w, h)
    # hollows hold the dark: compare with the blurred surface
    occ = np.clip(1 + (r - ndi.gaussian_filter(r, w / 260.0, mode=("nearest", "wrap"))) * 9, 0.62, 1.08)
    col = np.clip(col * occ[..., None], 0.03, 0.95)
    png("zuva_albedo.png", np.dstack([col, 1 - glow * 0.85]))      # alpha: 1 = no light of its own
    half = n[::2, ::2]
    png("zuva_bumps.png", half * 0.5 + 0.5)
    # the shape: a grid over the same directions, seams doubled
    nu, nv = 340, 170
    u = np.linspace(0, 1, nu + 1)
    v = np.linspace(0, 1, nv + 1)
    lon, lat = (u - 0.5) * 2 * np.pi, (0.5 - v) * np.pi
    dd = np.stack([np.sin(lon)[None] * np.cos(lat)[:, None], np.repeat(np.sin(lat)[:, None], nu + 1, 1), np.cos(lon)[None] * np.cos(lat)[:, None]], -1)
    rs = ndi.gaussian_filter(r, w / 1600.0, mode=("nearest", "wrap"))
    ri = ndi.map_coordinates(rs, [np.repeat((v * h - 0.5)[:, None], nu + 1, 1), np.repeat((u * w - 0.5)[None], nv + 1, 0)], order=1, mode="nearest")
    pos = (dd * ri[..., None]).reshape(-1, 3)
    uv = np.stack([np.repeat(u[None], nv + 1, 0), np.repeat(v[:, None], nu + 1, 1)], -1).reshape(-1, 2)
    ids = np.arange((nu + 1) * (nv + 1)).reshape(nv + 1, nu + 1)
    a, b, c, e = ids[:-1, :-1], ids[:-1, 1:], ids[1:, 1:], ids[1:, :-1]
    faces = np.concatenate([np.stack([a, c, b], -1).reshape(-1, 3), np.stack([a, e, c], -1).reshape(-1, 3)])
    nrm = dd.reshape(-1, 3)
    m = trimesh.Trimesh(vertices=pos, faces=faces, vertex_normals=nrm, process=False)
    m.visual = trimesh.visual.TextureVisuals(uv=np.stack([uv[:, 0], 1 - uv[:, 1]], -1), material=trimesh.visual.material.PBRMaterial(name="zuva", roughnessFactor=1.0))
    m.metadata["name"] = "Zuva"
    sc = trimesh.Scene()
    sc.add_geometry(m, node_name="Zuva", geom_name="Zuva")
    sc.export(os.path.join(OUT, "zuva.glb"))
    print("space zuva.glb", len(faces), "triangles")


# --- drifting rocks --------------------------------------------------------------------------

def build_rocks():
    """Flat-faceted boulders of a few hundred triangles; the colour of a face
    sits in its vertices, alpha 0 marks a crystal face."""
    import trimesh
    sc = trimesh.Scene()
    base = [hexc("8d8290"), hexc("a07f6c"), hexc("6f7388"), hexc("7d6a72")]
    for k in range(4):
        rng = np.random.default_rng(700 + k)
        ico = trimesh.creation.icosphere(subdivisions=3 if k < 2 else 2, radius=1.0)
        v = np.array(ico.vertices)
        stretch = np.array([[1.0, 0.72, 0.86], [1.15, 0.8, 0.7], [1.0, 0.9, 0.78], [1.3, 0.62, 0.8]])[k]
        rad = np.full(len(v), 1.12) + 0.16 * (value3(v, 1.7, 800 + k) - 0.5) * 2
        cut = rng.normal(size=(15, 3))
        cut /= np.linalg.norm(cut, axis=1)[:, None]
        for c, h in zip(cut, rng.uniform(0.74, 1.0, 15)):
            dc = v @ c
            rad = np.where(dc > 0.25, np.minimum(rad, h / np.maximum(dc, 0.25)), rad)
        p = v * rad[:, None] * stretch
        tri = p[ico.faces]
        n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        mid = tri.mean(1)
        mid /= np.linalg.norm(mid, axis=1)[:, None]
        shade = 0.82 + 0.36 * value3(mid, 3.0, 810 + k)[:, None]
        col = base[k] * shade
        vein = smooth(0.70, 0.76, value3(mid, 2.2, 820 + k))
        gem = hexc("9b86d6") if k != 2 else hexc("6fb9b4")
        col = col * (1 - vein[:, None]) + gem * (0.8 + 0.5 * rng.random(len(col)))[:, None] * vein[:, None]
        rgba = np.concatenate([np.clip(col, 0.03, 0.95), 1 - vein[:, None]], 1)
        m = trimesh.Trimesh(vertices=tri.reshape(-1, 3), faces=np.arange(len(tri) * 3).reshape(-1, 3),
                            vertex_normals=np.repeat(n, 3, 0), vertex_colors=(np.repeat(rgba, 3, 0) * 255).astype(np.uint8), process=False)
        sc.add_geometry(m, node_name="Rock%d" % k, geom_name="Rock%d" % k)
    sc.export(os.path.join(OUT, "rocks.glb"))
    print("space rocks.glb")


# --- the sky -------------------------------------------------------------------------------

def build_sky(small):
    w = 1024 if small else 4096
    h = w // 2
    d = directions(w, h)
    d = np.stack([-d[..., 0], d[..., 1], -d[..., 2]], -1)          # u = 0.5 looks along -Z
    out = np.zeros((h, w, 3), np.float32)
    base_top, base_low = hexc("151d30"), hexc("0f1524")
    pole = np.array([0.25, 0.86, 0.44])
    pole /= np.linalg.norm(pole)                                   # the milky band circles this axis
    sun = np.array([-0.72, 0.42, -0.60])
    sun /= np.linalg.norm(sun)
    for y in range(0, h, 256):
        q = d[y:y + 256]
        up = q[..., 1:2] * 0.5 + 0.5
        c = base_low + (base_top - base_low) * up
        warp = np.stack([fbm(q, 2.0, s, 4) for s in (200, 210, 220)], -1) - 0.5
        a = q @ pole + warp[..., 0] * 0.55
        band = np.exp(-(a / 0.30) ** 2)
        cloud = fbm(q + warp * 0.8, 2.6, 230, 7, 0.55)
        fine = fbm(q + warp * 0.5, 7.0, 240, 6, 0.55)
        dens = smooth(0.36, 0.78, cloud) * band
        hue = smooth(0.35, 0.65, fbm(q, 1.1, 260, 3))[..., None]
        neb = hexc("4d4070") * (1 - hue) + hexc("2c5566") * hue
        c = c + (neb - c) * (dens * 0.72)[..., None]
        warm = smooth(0.62, 0.9, cloud) * band * smooth(0.45, 0.75, fine)
        c = c + (hexc("a06f73") - c) * (warm * 0.42)[..., None]
        lane = smooth(0.50, 0.68, fbm(q + warp * 0.9, 3.6, 270, 6)) * np.exp(-((a - 0.03) / 0.13) ** 2)
        c = c * (1 - 0.62 * lane[..., None])
        # the sun stands left of the windows; its light washes that side of the sky
        s = np.arccos(np.clip(q @ sun, -1, 1))
        c = c + hexc("e9b48a") * (0.30 * np.exp(-(s / 0.30) ** 2) + 0.12 * np.exp(-(s / 0.85) ** 2))[..., None]
        c = c + np.array([1.0, 0.93, 0.80]) * (np.exp(-(s / 0.030) ** 4) * 0.95 + 0.4 * np.exp(-(s / 0.07) ** 2))[..., None]
        out[y:y + 256] = c
    # stars: round on the sphere, thicker in the band, a few bright ones
    rng = np.random.default_rng(301)
    n = 14000
    v = rng.normal(size=(n * 3, 3))
    v /= np.linalg.norm(v, axis=1)[:, None]
    keep = rng.random(len(v)) < 0.25 + 0.75 * np.exp(-((v @ pole) / 0.34) ** 2)
    v = v[keep][:n]
    mag = rng.pareto(2.6, len(v))
    mag = np.clip(mag / 6.0, 0.02, 1.0)
    tints = np.array([[1.0, 0.94, 0.86], [0.86, 0.92, 1.0], [1.0, 1.0, 0.98], [1.0, 0.84, 0.72]])
    tint = tints[rng.choice(4, len(v), p=[0.35, 0.3, 0.25, 0.1])]
    px = w / 4096.0
    lat = np.arcsin(v[:, 1])
    lon = np.arctan2(-v[:, 0], -v[:, 2])                            # matches d above
    lon = np.arctan2(v[:, 0], -v[:, 2])
    xs = (lon / (2 * np.pi) + 0.5) * w
    ys = (0.5 - lat / np.pi) * h
    for x, y, m, t, la in zip(xs, ys, mag, tint, lat):
        r = (0.75 + 2.5 * m) * px
        sq = 1.0 / max(np.cos(la), 0.08)
        R = r * 3.2
        y0, y1 = int(max(0, y - R)), int(min(h, y + R + 2))
        x0, x1 = int(x - R * sq), int(x + R * sq + 2)
        gx = (np.arange(x0, x1) - x) / (r * sq)
        gy = (np.arange(y0, y1) - y) / r
        k = np.exp(-(gy[:, None] ** 2 + gx[None] ** 2))
        if m > 0.55:                                              # a soft halo round the bright ones
            k = np.maximum(k, 0.2 * np.exp(-(gy[:, None] ** 2 + gx[None] ** 2) / 5.0))
        b = 0.28 + 0.72 * min(1.0, m * 1.7)
        xi = np.arange(x0, x1) % w
        out[y0:y1, xi] += t * (k * b)[..., None] * (1 - out[y0:y1, xi])
    png("sky.png", np.clip(out, 0.02, 0.97))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--small", action="store_true")
    a = ap.parse_args()
    only = [x for x in a.only.split(",") if x]
    if not only or "zuva" in only:
        build_zuva(a.small)
    if not only or "rocks" in only:
        build_rocks()
    if not only or "sky" in only:
        build_sky(a.small)
