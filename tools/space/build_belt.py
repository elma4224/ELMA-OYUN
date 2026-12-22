#!/usr/bin/env python3
"""The stones of the belt the drone flies among (assets/space): four boulders
with their skins, and the fine grain that lies over all of them up close.

  /opt/pyenv/bin/python tools/space/build_belt.py [--only 0,1,2,3,grain] [--small]

belt.glb           Boulder0-3, radius about 1: six square patches of a cube
                   blown up to a ball, 48 x 48 quads each
belt_skin<k>.webp  their colour; alpha 1 = stone, 0 = crystal
belt_bumps<k>.jpg  normals in the boulder's own space
belt_shape.png     how far the surface stands from the middle, by direction
                   (64 x 32 pixels per boulder, one below the other; grey 0-1
                   is radius SHAPE[0]-SHAPE[1]). BeltField feels the way with it.
belt_grain.png     tiles: normal in red and green, light and dark in blue, pits
                   in alpha

A boulder is one star-shaped surface r(d) of the direction d, like Zuva in
build_space.py: cut faces, ledges of its layers, pits, cracks and one or two
open pockets full of crystals.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_space as S  # noqa: E402
from build_space import fbm, hexc, png, smooth, value3  # noqa: E402

FACE = 640                       # texels along one patch
QUADS = 48
SHAPE = (0.4, 1.6)
# each patch: what u, v and the way out are, in the boulder's axes
FACES = [((0, 0, -1), (0, 1, 0), (1, 0, 0)), ((0, 0, 1), (0, 1, 0), (-1, 0, 0)), ((1, 0, 0), (0, 0, -1), (0, 1, 0)),
         ((1, 0, 0), (0, 0, 1), (0, -1, 0)), ((1, 0, 0), (0, 1, 0), (0, 0, 1)), ((-1, 0, 0), (0, 1, 0), (0, 0, -1))]
EDGE = 4                         # texels past the rim of a patch, for the filter

# base, second layer, dust; the crystals: their colour, where they open (direction, half angle)
KINDS = [
    {"stretch": (1.0, 0.78, 0.90), "cuts": 13, "low": 0.80, "axis": (0.15, 1.0, 0.2), "ledges": 5.0, "step": 0.035, "pits": 9,
     "col": ("7f7586", "9a8d92", "b7a89c"), "gem": "9b7fd6", "pockets": [((0.75, 0.35, 0.55), 0.36)]},
    {"stretch": (1.28, 0.74, 0.84), "cuts": 16, "low": 0.74, "axis": (0.55, 0.8, -0.2), "ledges": 8.0, "step": 0.045, "pits": 5,
     "col": ("8f6f60", "b08b6d", "d0b08c"), "gem": "e0a85a", "pockets": [((-0.5, 0.2, 0.85), 0.26), ((0.9, -0.2, -0.3), 0.18)]},
    {"stretch": (0.92, 1.12, 0.80), "cuts": 20, "low": 0.76, "axis": (0.95, 0.25, 0.1), "ledges": 13.0, "step": 0.030, "pits": 3,
     "col": ("5f6780", "7d879e", "a9adb8"), "gem": "6fb9c4", "pockets": [((0.1, 0.5, 0.86), 0.24)]},
    {"stretch": (1.05, 0.92, 1.0), "cuts": 9, "low": 0.84, "axis": (-0.3, 0.9, 0.4), "ledges": 3.0, "step": 0.020, "pits": 22,
     "col": ("6f5b62", "8d7674", "b39c90"), "gem": "b58ad8", "pockets": []},
]


def picture(name, a, **how):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(S.OUT, name), **how)
    print("space", name, a.shape[1], "x", a.shape[0], flush=True)


def unit(v):
    v = np.asarray(v, np.float64)
    return v / np.linalg.norm(v)


def patch(face, n, over=0):
    """Directions of the texels of one patch (over: that many past its rim)."""
    u, v, w = (np.array(a, np.float32) for a in FACES[face])
    t = (np.arange(-over, n + over) + 0.5) / n * 2 - 1
    t = np.tan(t * np.pi / 4)                          # even steps of the angle: no stretched corners
    p = w + t[None, :, None] * u - t[:, None, None] * v
    return (p / np.linalg.norm(p, axis=-1)[..., None]).astype(np.float32)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def spots(count, seed):
    rng = np.random.default_rng(seed)
    p = rng.normal(size=(count, 3))
    return (p / np.linalg.norm(p, axis=1)[:, None]).astype(np.float32), rng


def crystals(d, out, seed):
    """A floor of standing crystals: height over the pocket's ground, and which one."""
    pts, rng = spots(5200, seed)
    dist, i = cKDTree(pts).query(d.reshape(-1, 3), k=3)
    size = (0.020 + 0.032 * rng.random(len(pts)) ** 1.6).astype(np.float32)
    tall = (0.55 + 0.9 * rng.random(len(pts))).astype(np.float32)
    lean = rng.normal(size=(len(pts), 3)).astype(np.float32) * 0.35
    best = np.zeros(len(dist), np.float32)
    who = i[:, 0].copy()
    q = d.reshape(-1, 3)
    for k in range(3):
        j = i[:, k]
        off = q - pts[j]
        # a six-sided spike: the largest of three widths across it
        a = np.cross(pts[j], np.array([0.31, 0.77, 0.55], np.float32))
        a /= np.linalg.norm(a, axis=1)[:, None]
        b = np.cross(pts[j], a)
        x, y = (off * a).sum(1), (off * b).sum(1)
        x, y = x + lean[j, 0] * np.abs(x), y + lean[j, 1] * np.abs(y)
        hexa = np.maximum.reduce([np.abs(x), np.abs(0.5 * x + 0.866 * y), np.abs(0.5 * x - 0.866 * y)])
        h = np.minimum((size[j] - hexa) * 3.4, size[j] * 1.5 * tall[j])
        who = np.where(h > best, j, who)
        best = np.maximum(best, h)
    shade = rng.random(len(pts)).astype(np.float32)[who]
    return best.reshape(d.shape[:-1]), shade.reshape(d.shape[:-1])


def boulder(k, d):
    """Radius, colour and crystal share (0 .. 1) toward the directions d."""
    s, seed = KINDS[k], 3000 + 100 * k
    rng = np.random.default_rng(seed)
    warp = np.stack([fbm(d, 1.7, seed + 5 * j, 3) for j in range(3)], -1) - 0.5
    q = d + warp * 0.24
    q = q / np.linalg.norm(q, axis=-1)[..., None]
    r = 1.0 / np.linalg.norm(q / np.array(s["stretch"], np.float32), axis=-1)
    r = r * (1.0 + 0.20 * (fbm(d, 1.3, seed + 20, 3) - 0.5) * 2)
    # the big broken faces, their edges worn round
    cuts = rng.normal(size=(s["cuts"], 3))
    cuts /= np.linalg.norm(cuts, axis=1)[:, None]
    for c, h in zip(cuts, rng.uniform(s["low"], 1.02, s["cuts"])):
        dc = q @ c.astype(np.float32)
        plane = h * 0.93 / np.maximum(dc, 0.22)
        r = np.where(dc > 0.22, smin(r, plane, 0.045), r)
    # ledges: the layers wear back by turns
    p = d * r[..., None]
    t = (p @ unit(s["axis"]).astype(np.float32)) * s["ledges"] + 1.3 * (fbm(d, 2.6, seed + 30, 4) - 0.5) + 40.0
    n, f = np.floor(t), t - np.floor(t)
    hard = np.random.default_rng(seed + 1).random(128).astype(np.float32)[n.astype(int) % 128]
    lip = smooth(0.0, 0.10, f) * (1 - smooth(0.80, 1.0, f))
    where = smooth(0.35, 0.6, fbm(d, 1.9, seed + 40, 3))
    r = r + s["step"] * (hard - 0.5) * lip * where * 1.6
    # broken blocks: every cell sits a little higher or lower, cracks between
    pts, brng = spots(260, seed + 50)
    b = d + warp * 0.10 + 0.05 * (np.stack([value3(d, 9.0, seed + 60 + j) for j in range(3)], -1) - 0.5)
    b = b / np.linalg.norm(b, axis=-1)[..., None]
    dist, i = cKDTree(pts).query(b.reshape(-1, 3), k=2)
    up = (brng.random(len(pts)).astype(np.float32)[i[:, 0]] - 0.5).reshape(r.shape)
    gap = (dist[:, 1] - dist[:, 0]).reshape(r.shape).astype(np.float32)
    blocks = smooth(0.50, 0.62, fbm(d, 1.5, seed + 70, 3))
    crack = (1 - smooth(0.0, 0.016, gap)) * blocks
    r = r + 0.034 * up * smooth(0.0, 0.03, gap) * blocks - 0.018 * crack
    # pits knocked by smaller stones
    pts, prng = spots(s["pits"], seed + 80)
    pit = np.zeros_like(r)
    for c, a in zip(pts, 0.05 + 0.20 * prng.random(len(pts)) ** 2.2):
        x = np.linalg.norm(d - c, axis=-1) / a * (1 + 0.25 * (value3(d, 5.0, seed + 90) - 0.5))
        bowl = np.where(x < 1, (x * x - 1) * 0.36 * a, 0)
        rim = 0.09 * a * np.exp(-((x - 1.05) / 0.16) ** 2)
        r = r + bowl + rim
        pit = np.maximum(pit, 1 - smooth(0.75, 1.0, x))
    r = r + 0.030 * (fbm(d, 6.0, seed + 100, 5) - 0.5) + 0.010 * (fbm(d, 24.0, seed + 110, 4) - 0.5)
    # colour: two layers by turns, darker in cracks, dust where it can lie
    base, other, dust = (hexc(c) for c in s["col"])
    part = smooth(0.42, 0.58, hard * 0.75 + 0.25 * fbm(d, 3.0, seed + 120, 3))[..., None]
    col = base + (other - base) * part
    line = np.exp(-((f - 0.90) / 0.05) ** 2) * where
    col = col * (0.80 + 0.42 * fbm(d, 5.0, seed + 130, 6)[..., None]) * (1 - 0.30 * line[..., None])
    col = col * (1 - 0.55 * crack[..., None])
    lie = smooth(0.50, 0.70, fbm(d, 2.2, seed + 140, 5) + 0.25 * pit)[..., None]
    col = col + (dust * (0.9 + 0.2 * value3(d, 40.0, seed + 150)[..., None]) - col) * lie * 0.55
    gem = np.zeros_like(r)
    colour = hexc(s["gem"])
    # thin veins of crystal in the breaks
    v = np.abs(fbm(d + warp * 0.3, 2.4, seed + 160, 4) - 0.5)
    vein = (1 - smooth(0.0035, 0.0085, v)) * smooth(0.52, 0.62, fbm(d, 2.0, seed + 170, 3))
    r = r + 0.006 * vein
    gem = np.maximum(gem, vein * 0.8)
    shade = 0.75 + 0.5 * value3(d, 30.0, seed + 180)
    # the open pockets: a clean rim, a hollow, crystals standing in it
    for j, (at, half) in enumerate(s["pockets"]):
        a = np.linalg.norm(d - unit(at).astype(np.float32), axis=-1) * (1 + 0.55 * (fbm(d, 3.2, seed + 190 + j, 4) - 0.5) * 2)
        inside = 1 - smooth(half * 0.86, half, a)
        rim = np.exp(-((a - half * 1.04) / (0.09 * half)) ** 2)
        deep = 0.95 * half * (1 - np.clip(a / half, 0, 1) ** 2)
        h, tone = crystals(d, None, seed + 200 + j)
        r = r + rim * 0.030 - inside * (0.05 + deep) + inside * h * 1.25
        band = np.exp(-((a - half * 0.94) / (0.07 * half)) ** 2)             # the pale skin round the hollow
        col = col + (hexc("d9c7b4") - col) * (band * 0.85)[..., None]
        gem = np.maximum(gem, inside * smooth(0.0, 0.006, h + 0.004))
        shade = np.where(inside > 0.4, 0.62 + 0.75 * tone * (0.55 + 0.45 * smooth(0.0, 0.05, h)), shade)
    col = col + (colour * shade[..., None] - col) * gem[..., None]
    return r.astype(np.float32), col.astype(np.float32), gem.astype(np.float32)


def skin(k, n):
    """The two pictures of a boulder: six patches, three beside each other."""
    over = 24
    sheet = np.zeros((2 * (n + 2 * EDGE), 3 * (n + 2 * EDGE), 4), np.float32)
    bumps = np.zeros(sheet.shape[:2] + (3,), np.float32)
    for f in range(6):
        d = patch(f, n, over)
        r, col, gem = boulder(k, d)
        p = d * r[..., None]
        du = np.gradient(p, axis=1)
        dv = np.gradient(p, axis=0)
        nrm = np.cross(dv, du)
        nrm /= np.maximum(np.linalg.norm(nrm, axis=-1), 1e-9)[..., None]
        nrm = np.where(((nrm * d).sum(-1) < 0)[..., None], -nrm, nrm)
        # hollows hold the dark, edges are worn pale
        occ = np.clip(1 + (r - ndi.gaussian_filter(r, n / 42)) * 7.0, 0.42, 1.0)
        wear = np.clip((r - ndi.gaussian_filter(r, n / 190)) * 26.0, 0, 0.30)[..., None] * (1 - gem[..., None])
        col = np.clip((col + (1 - col) * wear) * occ[..., None], 0.03, 0.95)
        cut = slice(over - EDGE, over + n + EDGE)
        y, x = (f // 3) * (n + 2 * EDGE), (f % 3) * (n + 2 * EDGE)
        size = n + 2 * EDGE
        sheet[y:y + size, x:x + size] = np.dstack([col, 1 - gem])[cut, cut]
        bumps[y:y + size, x:x + size] = nrm[cut, cut] * 0.5 + 0.5
    picture("belt_skin%d.webp" % k, sheet, quality=93, method=6, exact=True)
    picture("belt_bumps%d.jpg" % k, bumps, quality=95, subsampling=0)


def ball(k):
    """The boulder's shape: every patch a grid, laid over the same directions."""
    q = QUADS
    t = np.tan((np.arange(q + 1) / q * 2 - 1) * np.pi / 4)
    verts, uvs, faces = [], [], []
    wide, high = 3 * (FACE + 2 * EDGE), 2 * (FACE + 2 * EDGE)
    for f in range(6):
        u, v, w = (np.array(a, np.float32) for a in FACES[f])
        d = w + t[None, :, None] * u - t[:, None, None] * v
        d = (d / np.linalg.norm(d, axis=-1)[..., None]).astype(np.float32)
        # the shape is the skin's, without what is finer than its quads
        r = np.zeros(d.shape[:2], np.float32)
        ring = [(0, 0)] + [(np.cos(a) * m, np.sin(a) * m) for m in (0.010, 0.020) for a in np.arange(8) * np.pi / 4]
        side = np.cross(d, w + 0.01)
        side /= np.maximum(np.linalg.norm(side, axis=-1), 1e-6)[..., None]
        up = np.cross(d, side)
        for a, b in ring:
            e = d + side * a + up * b
            r += boulder(k, (e / np.linalg.norm(e, axis=-1)[..., None]).astype(np.float32))[0]
        r /= len(ring)
        base = sum(len(x) for x in verts)
        verts.append((d * r[..., None]).reshape(-1, 3))
        s = np.arange(q + 1) / q * FACE + EDGE
        x0, y0 = (f % 3) * (FACE + 2 * EDGE), (f // 3) * (FACE + 2 * EDGE)
        uvs.append(np.stack([np.repeat((x0 + s)[None] / wide, q + 1, 0), np.repeat((y0 + s)[:, None] / high, q + 1, 1)], -1).reshape(-1, 2))
        ids = np.arange((q + 1) ** 2).reshape(q + 1, q + 1) + base
        a, b, c, e = ids[:-1, :-1], ids[:-1, 1:], ids[1:, 1:], ids[1:, :-1]
        faces += [np.stack([a, c, b], -1).reshape(-1, 3), np.stack([a, e, c], -1).reshape(-1, 3)]
    p, uv, tri = np.concatenate(verts), np.concatenate(uvs), np.concatenate(faces)
    n = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
    if (n * p[tri[:, 0]]).sum() < 0:
        tri = tri[:, ::-1]
        n = -n
    # normals: summed over the points that lie in the same place (the patches' rims)
    key = np.round(p * 1e5).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    total = np.zeros((inv.max() + 1, 3))
    for c in range(3):
        np.add.at(total, inv[tri[:, c]], n)
    nrm = total[inv]
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1), 1e-12)[:, None]
    return p, uv, tri, nrm


def shapes():
    out = []
    for k in range(len(KINDS)):
        d = S.directions(64, 32)
        r = np.zeros(d.shape[:2], np.float32)
        rng = np.random.default_rng(5)
        for _ in range(24):                          # the mean over a drone-sized patch, a little on the far side
            e = d + rng.normal(size=d.shape).astype(np.float32) * 0.035
            r = r + boulder(k, (e / np.linalg.norm(e, axis=-1)[..., None]).astype(np.float32))[0]
        out.append(r / 24)
    a = (np.concatenate(out) - SHAPE[0]) / (SHAPE[1] - SHAPE[0])
    print("radius from %.2f to %.2f" % (np.concatenate(out).min(), np.concatenate(out).max()))
    png("belt_shape.png", np.repeat(a[..., None], 3, 2))


def grain(n):
    """Tiling close-up skin: grit, pits, hair cracks and small steps."""
    def noise(freq, seed):
        g = np.random.default_rng(seed).random((freq, freq)).astype(np.float32)
        t = (np.arange(n) + 0.5) / n * freq
        yy, xx = np.meshgrid(t, t, indexing="ij")
        return ndi.map_coordinates(g, [yy, xx], order=3, mode="grid-wrap")

    def many(freq, seed, octaves, gain=0.55):
        s, amp, tot = 0.0, 1.0, 0.0
        for o in range(octaves):
            s, tot, amp = s + noise(freq * 2 ** o, seed + o) * amp, tot + amp, amp * gain
        return s / tot

    def cell(count, seed, wob):
        rng = np.random.default_rng(seed)
        pts = rng.random((count, 2))
        tiled = np.concatenate([pts + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
        t = (np.arange(n) + 0.5) / n
        yy, xx = np.meshgrid(t, t, indexing="ij")
        q = np.stack([yy + wob[0], xx + wob[1]], -1)
        dist, i = cKDTree(tiled).query(q.reshape(-1, 2), k=2)
        return dist[:, 0].reshape(n, n), dist[:, 1].reshape(n, n), rng.random(count)[i[:, 0] % count].reshape(n, n)

    wob = [(many(6, 40 + j, 4) - 0.5) * 0.05 for j in (0, 10)]
    a1, a2, tone = cell(46, 50, wob)
    b1, _, _ = cell(420, 51, wob)
    crack = 1 - smooth(0.0, 0.010, a2 - a1)
    step = tone * smooth(0.0, 0.02, a2 - a1)
    pit = 1 - smooth(0.006, 0.017, b1)
    soft = many(5, 60, 6)
    grit = many(64, 70, 3, 0.8)
    h = 0.55 * soft + 0.13 * step - 0.16 * crack - 0.12 * pit + 0.10 * grit
    h = ndi.gaussian_filter(h, 0.7, mode="wrap")
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * n / 34.0
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * n / 34.0
    l = np.sqrt(gx * gx + gy * gy + 1)
    light = np.clip(0.5 + (soft - 0.5) * 1.1 + (grit - 0.5) * 0.35 + (tone - 0.5) * 0.12, 0, 1)
    png("belt_grain.png", np.dstack([-gx / l * 0.5 + 0.5, -gy / l * 0.5 + 0.5, light, np.clip(1 - 0.75 * crack - 0.6 * pit, 0, 1)]))


def main():
    global FACE
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--small", action="store_true")
    a = ap.parse_args()
    want = a.only.split(",") if a.only else ["0", "1", "2", "3", "grain", "shape", "mesh"]
    n = 160 if a.small else FACE
    for w in want:
        if w.isdigit():
            skin(int(w), n)
    if "grain" in want:
        grain(512)
    if "shape" in want:
        shapes()
    if "mesh" in want:
        import trimesh
        sc = trimesh.Scene()
        for k in range(len(KINDS)):
            p, uv, tri, nrm = ball(k)
            m = trimesh.Trimesh(vertices=p, faces=tri, vertex_normals=nrm, process=False)
            m.visual = trimesh.visual.TextureVisuals(uv=np.stack([uv[:, 0], 1 - uv[:, 1]], -1), material=trimesh.visual.material.PBRMaterial(name="belt%d" % k, roughnessFactor=1.0))
            sc.add_geometry(m, node_name="Boulder%d" % k, geom_name="Boulder%d" % k)
        sc.export(os.path.join(S.OUT, "belt.glb"))
        print("space belt.glb", QUADS * QUADS * 12, "triangles each")


if __name__ == "__main__":
    main()
