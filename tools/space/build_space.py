#!/usr/bin/env python3
"""What lies outside the windows (assets/space): the sky and the broken planet
Zuva. Everything is computed here, no outside pictures.

  python3 tools/space/build_space.py [--only sky,zuva] [--small]

sky.png          4096 x 2048 equirectangular haze (u = 0.5 looks along -Z); the
                 stars are drawn by space_sky.gdshader
zuva_albedo.png  the planet's skin; the bite shows its layers and the crystals
zuva_bumps.png  normals in the planet's own space (not tangent space)
zuva.glb         the planet's shape, radius about 1
rocks.glb        four light faceted rocks for the ring and the drifting stones,
                 Grit0-3: the same ones in 80 faces, for where they are specks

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


def sway(d):
    """How far the steps of the bite wander off round rings (radians)."""
    return 0.34 * (fbm(d, 2.6, 90, 4) - 0.5)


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
    turn = ang + 0.10 * (fid - 0.5) + sway(d)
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


def round_the_bite():
    """The planet's grid. Its rings run round the bite and wander with the
    broken steps, so that a step's edge follows a ring instead of cutting
    through the squares like a saw; they lie close where the steps are, wide
    where nobody looks. Returns directions and the squares (a, b, c, e)."""
    b = BITE
    e1 = np.cross([0.0, 1.0, 0.0], b)
    e1 /= np.linalg.norm(e1)
    e2 = np.cross(b, e1)
    rings = [(0.0185 * i, 80) for i in range(1, 16)] + [(0.290, 160), (0.300, 320)]
    t, step = 0.310, 0.0045
    while t < 3.08:
        rings.append((t, 640 if step < 0.0185 else 320 if t < 2.5 else 160 if t < 2.7 else 80))
        step = step if t < 1.10 else min(step * 1.1, 0.0185) if t < 2.7 else 0.06
        t += step
    # where along each of 640 spokes a ring lies: the wander undone
    phi = np.arange(640) / 640.0 * 2 * np.pi
    side = np.cos(phi)[:, None] * e1 + np.sin(phi)[:, None] * e2
    ang = np.linspace(0, np.pi, 1600)
    far = ang[None] + np.stack([sway(np.cos(ang)[:, None] * b + np.sin(ang)[:, None] * s) for s in side])
    far = 0.5 * (np.maximum.accumulate(far, 1) + np.minimum.accumulate(far[:, ::-1], 1)[:, ::-1]) + ang[None] * 1e-6
    want = np.array([r[0] for r in rings])
    at = np.stack([np.interp(want, f, ang) for f in far], 1)
    much = (smooth(0.10, 0.28, want) * smooth(1.9, 1.3, want))[:, None]
    at = want[:, None] + (at - want[:, None]) * much
    dirs, start = [b[None]], []
    for (t, n), a in zip(rings, at):
        a, s = a[::640 // n], side[::640 // n]
        start.append(sum(len(x) for x in dirs))
        dirs.append(np.cos(a)[:, None] * b + np.sin(a)[:, None] * s)
    last = sum(len(x) for x in dirs)
    dirs.append(-b[None])
    squares, corners = [], []
    first = start[0] + np.arange(80)
    corners.append(np.stack([np.zeros(80, int), first, np.roll(first, -1)], 1))
    for i in range(len(rings) - 1):
        n, m = rings[i][1], rings[i + 1][1]
        p, q = start[i] + np.arange(n), start[i + 1] + np.arange(m)
        if n == m:
            squares.append(np.stack([p, q, np.roll(q, -1), np.roll(p, -1)], 1))
            continue
        out = m > n                                       # one ring has twice the corners of the other
        few, many = (p, q) if out else (q, p)
        a, c = many[::2], many[1::2]
        tri = np.concatenate([np.stack([few, a, c], 1), np.stack([few, c, np.roll(few, -1)], 1), np.stack([np.roll(few, -1), c, np.roll(a, -1)], 1)])
        corners.append(tri if out else tri[:, ::-1])
    end = start[-1] + np.arange(rings[-1][1])
    corners.append(np.stack([end, np.full(len(end), last), np.roll(end, -1)], 1))
    return np.concatenate(dirs), np.concatenate(squares), np.concatenate(corners)


def build_zuva(small):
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
    shape_zuva(r)


def shape_zuva(r):
    import trimesh
    h, w = r.shape
    dd, sq, tri = round_the_bite()
    rs = ndi.gaussian_filter(r, w / 1600.0, mode=("nearest", "wrap"))
    u = np.arctan2(dd[:, 0], dd[:, 2]) / (2 * np.pi) + 0.5
    v = 0.5 - np.arcsin(np.clip(dd[:, 1], -1, 1)) / np.pi
    rs = np.concatenate([rs[:, -1:], rs, rs[:, :1]], 1)            # the picture goes on past its seam
    pos = dd * ndi.map_coordinates(rs, [v * h - 0.5, u * w + 0.5], order=1, mode="nearest")[:, None]
    # every square is cut along its shorter diagonal
    p = pos[sq]
    cut = np.linalg.norm(p[:, 0] - p[:, 2], axis=1) <= np.linalg.norm(p[:, 1] - p[:, 3], axis=1)
    faces = np.concatenate([tri, sq[cut][:, [0, 1, 2]], sq[cut][:, [0, 2, 3]], sq[~cut][:, [0, 1, 3]], sq[~cut][:, [1, 2, 3]]])
    m = trimesh.Trimesh(vertices=pos, faces=faces, vertex_normals=dd, process=False)      # the shader finds its place in the pictures by itself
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
    for name, k, fine in [("Rock", 0, 3), ("Rock", 1, 3), ("Rock", 2, 2), ("Rock", 3, 2)] + [("Grit", k, 1) for k in range(4)]:
        rng = np.random.default_rng(700 + k)
        ico = trimesh.creation.icosphere(subdivisions=fine, radius=1.0)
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
        sc.add_geometry(m, node_name="%s%d" % (name, k), geom_name="%s%d" % (name, k))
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
