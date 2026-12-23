#!/usr/bin/env python3
"""The ground Eklips stands on (assets/space): a piece of Zuva's small moon,
its craters and ledges, the crack with the crystals, the track of the landing,
and the hills up to the sky. Everything is computed here.

  /opt/pyenv/bin/python tools/space/build_moon.py [--only mesh,skin,far,dust] [--small] [--look DIR]

moon.glb          Near0-7, Far0-7: the ground in eight slices round the ship,
                  thinner the farther out; metres, in the ship's own space
moon_skin.webp    the inner 224 m: colour; alpha = how much of the sun gets there
moon_bumps.webp   normal (x, z) in red and green, open sky in blue, bare rock in alpha
moon_far_*        the same for everything round it, coarser
moon_shape.png    heights of the inner part, 16 bits in red and green (MoonGround
                  feels the way with it)
moon_dust.png     tiles: normal in red and green, light and dark in blue, pebbles in alpha
scripts/station/moon_rocks.gd   where the big stones and the things round the
                  ship stand (written here as well: their shadows are in the skin)

The things come from assets/models/ship/outpost.glb (tools/blender/build_outpost.py);
PROPS below says where they stand.

The sun stands where SpaceView.SUN says; the shadows of the ground and of the
big stones are part of the pictures. The ship's own shadow is not: the rooms
that are docked to it change.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.spatial import Delaunay, cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_belt as B  # noqa: E402
import build_space as S  # noqa: E402
from build_space import hexc, smooth  # noqa: E402

SUN = np.array([-0.80, 0.45, 0.40])
SUN = SUN / np.linalg.norm(SUN)
GROUND = -5.6                    # the floor under the ship (the hall's floor is 0)
SHIP = (0.0, 1.4)                # middle of the hall (x, z)
MID = (-4.0, -8.0)               # middle of the pictures
HALF, FAR = 112.0, 900.0         # half their width
SIZE, FAR_SIZE = 2048, 1024
ROUND = 4500.0                   # the moon's radius: a near horizon
SHAPE_SIZE = 800
LOW, SPAN = -30.0, 64.0          # moon_shape: height at 0, and up to 1
SEAM = 104.0                     # the near pictures end here (from MID, along x and z)

DUST, DUST_DARK, EJECTA = hexc("a99c97"), hexc("7f747b"), hexc("cdbfb1")
ROCK, ROCK_DARK = hexc("776b76"), hexc("544c5a")
STRATA = [hexc(c) for c in ("8b7a86", "a9805f", "6f6478", "b89a78", "7a5a58", "938592")]
GEM = hexc("9b7fd6")
OUTPOST = os.path.join(S.ROOT, "assets", "models", "ship", "outpost.glb")


_lattice = {}


def bumps(x, z, freq, seed):
    """Smooth random values of the plane, 0 .. 1, on a lattice of its own direction."""
    if seed not in _lattice:
        _lattice[seed] = np.random.default_rng(90000 + seed).random((256, 256)).astype(np.float32)
    a = 0.61 + 1.93 * seed
    c, s = np.float32(np.cos(a) * freq), np.float32(np.sin(a) * freq)
    at = []
    for t in (x * s + z * c + np.float32(311.7), x * c - z * s + np.float32(711.3)):
        k = np.floor(t)
        f = t - k
        at.append(k + f * f * (3 - 2 * f))
    return ndi.map_coordinates(_lattice[seed], at, output=np.float32, order=1, mode="grid-wrap")


def cloud(x, z, scale, seed, octaves=4, gain=0.5):
    """Clouds of the plane, 0 .. 1; `scale`: metres of the largest bumps."""
    s, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        s = s + bumps(x, z, 2.03 ** o / scale, seed + o) * amp
        tot, amp = tot + amp, amp * gain
    return s / tot


def blur(a, s):
    """A wide gaussian by way of a smaller picture."""
    f = int(s // 4)
    if f < 2:
        return ndi.gaussian_filter(a, s, truncate=3)
    n = a.shape[0]
    m = -(-n // f)
    small = np.pad(a, ((0, m * f - n), (0, m * f - n)), mode="edge").reshape(m, f, m, f).mean((1, 3))
    small = ndi.gaussian_filter(small, s / f, truncate=3)
    t = np.clip((np.arange(n) + 0.5) / f - 0.5, 0, m - 1)
    k = np.minimum(t.astype(int), m - 2)
    w = (t - k).astype(np.float32)
    rows = small[k] * (1 - w)[:, None] + small[k + 1] * w[:, None]
    return rows[:, k] * (1 - w) + rows[:, k + 1] * w


def ridged(x, z, scale, seed, octaves=5):
    s, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        n = 1.0 - np.abs(2.0 * bumps(x, z, 2.03 ** o / scale, seed + 11 * o) - 1.0)
        s, tot, amp = s + n * n * amp, tot + amp, amp * 0.5
    return s / tot


# --- what lies where ------------------------------------------------------------------------

def crater_list():
    """(x, z, radius, depth share, sharpness 0 .. 1), big and old ones first."""
    rng = np.random.default_rng(77)
    out = [(-62.0, -58.0, 30.0, 0.20, 0.75), (58.0, -30.0, 19.0, 0.22, 0.9), (22.0, -88.0, 24.0, 0.16, 0.45), (-46.0, 40.0, 22.0, 0.18, 0.6), (70.0, 48.0, 27.0, 0.17, 0.5)]
    for n, lo, hi, reach in ((12, 5.0, 11.0, 105.0), (70, 1.8, 5.0, 108.0), (520, 0.5, 1.8, 110.0)):
        made, tries = 0, 0
        while made < n and tries < 20000:
            tries += 1
            x, z = MID[0] + rng.uniform(-reach, reach), MID[1] + rng.uniform(-reach, reach)
            r = lo + (hi - lo) * rng.random() ** 2.2
            away = np.hypot(x - SHIP[0], z - SHIP[1])
            if away < 13.0 + r * 1.6 or (r > 1.8 and away < 20.0 + r * 1.8):
                continue
            if r > 1.8 and any(np.hypot(x - c[0], z - c[1]) < (r + c[2]) * 0.72 and r > c[2] * 0.35 for c in out):
                continue
            out.append((x, z, r, rng.uniform(0.14, 0.24), rng.uniform(0.25, 1.0)))
            made += 1
    far = []
    while len(far) < 90:
        a, d = rng.uniform(0, 2 * np.pi), 125.0 + 640.0 * rng.random() ** 1.3
        r = 9.0 + 58.0 * rng.random() ** 3.0
        if d - r < 122.0:
            continue
        far.append((MID[0] + np.sin(a) * d, MID[1] + np.cos(a) * d, r, rng.uniform(0.13, 0.22), rng.uniform(0.3, 1.0)))
    return out + far


CRATERS = crater_list()


def craters(x, z, h, cell):
    """Presses the craters into `h`. Returns it, the fresh dust round them and the bare walls."""
    fresh, bare = np.zeros_like(h), np.zeros_like(h)
    x0, z0 = x.flat[0], z.flat[0]
    for k, (cx, cz, r, deep, sharp) in enumerate(CRATERS):
        if r < cell * 2.2:
            continue
        reach = r * 2.6
        grid = x.ndim == 2 and x.shape[0] > 8
        if grid:                                     # a window of the picture
            i0, i1 = np.searchsorted(z[:, 0], [cz - reach, cz + reach])
            j0, j1 = np.searchsorted(x[0], [cx - reach, cx + reach])
            if i0 >= i1 or j0 >= j1:
                continue
            w = (slice(i0, i1), slice(j0, j1))
        else:
            w = np.hypot(x - cx, z - cz) < reach
            if not w.any():
                continue
        dx, dz = x[w] - cx, z[w] - cz
        a = np.arctan2(dz, dx)
        rng = np.random.default_rng(900 + k)
        wob = sum(rng.uniform(0.012, 0.045) * np.sin(m * a + rng.uniform(0, 6.28)) for m in (2, 3, 5, 7, 11))
        t = np.hypot(dx, dz) / (r * (1 + wob))
        d, rim = deep * r, 0.045 * r * (0.5 + 0.5 * sharp) + 0.05
        bowl = -d + (d + rim) * np.clip(t, 0, 1) ** (2.0 + 1.4 * sharp)
        if r > 14.0:                                 # flat floor, a step in the wall, a hump in the middle
            bowl = np.maximum(bowl, -0.78 * d) + 0.10 * d * np.exp(-(t / 0.16) ** 2)
            bowl = bowl + 0.05 * d * smooth(0.55, 0.62, t) * (1 - smooth(0.62, 0.80, t))
        out = rim * np.exp(-np.maximum(t - 1, 0) / 0.30) * (1 - smooth(2.0, 2.6, t))
        soft = 0.05 + 0.10 * (1 - sharp)
        inside = 1 - smooth(1 - soft, 1 + soft, t)
        h[w] = h[w] * (1 - 0.55 * inside * min(1.0, r / 12.0)) + bowl * inside + out * (1 - inside)
        rays = 0.6 + 0.4 * np.sin(a * rng.integers(7, 15) + rng.uniform(0, 6.28) + 2.0 * np.sin(a * 3))
        fresh[w] = np.maximum(fresh[w], sharp ** 2 * np.exp(-np.maximum(t - 0.95, 0) / 0.42) * rays * smooth(0.80, 1.0, t) * (1 - smooth(2.1, 2.6, t)))
        bare[w] = np.maximum(bare[w], sharp * smooth(0.45, 0.75, t) * (1 - smooth(0.98, 1.06, t)) * min(1.0, r / 5.0))
    return h, fresh, bare


def crack_way(x):
    """The long crack crosses the plain in front of the ship: its middle (z) at x."""
    return -43.0 + 9.0 * np.sin(x / 23.0 + 0.6) + 3.4 * np.sin(x / 7.3) + 0.9 * np.sin(x / 2.6 + 1.0) + 0.10 * (x + 4)


def track_way(z):
    """The track the ship cut when it came down, from behind: its middle (x) at z."""
    return 0.0016 * np.maximum(z - 8.0, 0.0) ** 2 + 0.03 * np.maximum(z - 8.0, 0)


def ground(x, z, cell):
    """Heights and what the ground is made of at x, z (metres); `cell`: how fine."""
    x, z = np.asarray(x, np.float32), np.asarray(z, np.float32)
    away = np.hypot(x - SHIP[0], z - SHIP[1])
    out = np.hypot(x - MID[0], z - MID[1])
    calm = smooth(15.0, 50.0, away)
    wx = 26.0 * (cloud(x, z, 120.0, 201, 3) - 0.5)
    wz = 26.0 * (cloud(x, z, 120.0, 211, 3) - 0.5)
    h = (cloud(x + wx, z + wz, 88.0, 221, 5, 0.5) - 0.5) * 15.0 * calm
    h = h + (cloud(x, z, 24.0, 231, 4) - 0.5) * 2.6 * smooth(12.0, 34.0, away)
    # the hills: a pass between them straight ahead, where Zuva stands
    ang = np.degrees(np.arctan2(x - SHIP[0], -(z - SHIP[1])))
    gap = np.exp(-(((ang + 5.0) / 21.0) ** 2))
    high = smooth(105.0, 470.0, out) * (1.0 - 0.74 * gap) * (0.75 + 0.25 * np.cos(np.radians(ang * 2 + 40)))
    ridge = ridged(x + 2.2 * wx, z + 2.2 * wz, 330.0, 241, 5)
    h = h + 128.0 * high * (ridge - 0.22) + 22.0 * smooth(90.0, 260.0, out) * (1 - 0.6 * gap) * (cloud(x + wx, z + wz, 140.0, 251, 4) - 0.42)
    # ledges: hard layers stand out as steps
    lie = 0.10 * x - 0.06 * z
    band = 5.2 + 4.8 * smooth(140.0, 320.0, out)
    k = (h + lie + 1.6 * (cloud(x, z, 30.0, 261, 4) - 0.5)) / band + 60.0
    f = k - np.floor(k)
    where = smooth(0.46, 0.60, cloud(x, z, 74.0, 271, 3)) * smooth(26.0, 60.0, away)
    where = np.maximum(where, 0.85 * smooth(150.0, 260.0, out))
    step = smooth(0.60, 0.74, f) - f
    h = h + step * band * 0.62 * where
    cliff = where * smooth(0.56, 0.64, f) * (1 - smooth(0.72, 0.80, f))
    layer = np.floor(k).astype(int)
    h, fresh, bare = craters(x, z, h, cell)
    # the crack: steep sides, crystals on its floor
    d = np.abs(z - crack_way(x)) + 0.9 * (cloud(x, z, 3.2, 281, 3) - 0.5)
    wide = (1.5 + 1.8 * cloud(x, z, 21.0, 291, 2)) * smooth(-104.0, -84.0, x) * (1 - smooth(66.0, 92.0, x))
    cut = (1 - smooth(wide * 0.55, wide * 1.10 + 0.02, d)) * (wide > 0.05)
    h = h - 5.2 * cut + 0.45 * np.exp(-((d - wide * 1.5) / 1.3) ** 2) * (wide > 0.05) * smooth(0.0, 1.0, wide)
    bare = np.maximum(bare, smooth(0.04, 0.25, cut) * (1 - smooth(0.85, 1.0, cut)))
    # the landing: a shallow track with ridges beside it, the dust blown off under the ship
    way = x - track_way(z)
    along = smooth(7.0, 12.0, z) * (1 - smooth(88.0, 104.0, z)) * (0.45 + 0.55 * smooth(96.0, 20.0, z))
    ditch = 1 - smooth(2.2, 4.3, np.abs(way) + 0.8 * (cloud(x, z, 2.4, 301, 3) - 0.5))
    ridge2 = np.exp(-((np.abs(way) - 5.0 - 0.8 * (cloud(x, z, 5.0, 302, 2) - 0.5)) / 1.1) ** 2)
    h = h + along * (0.62 * ridge2 * (0.6 + 0.8 * cloud(x, z, 3.0, 303, 3)) - 0.85 * ditch)
    skid = along * ditch
    a = np.arctan2(z - SHIP[1], x - SHIP[0])
    swept = (1 - smooth(9.0, 24.0, away + 5.0 * (cloud(np.cos(a) * 9, np.sin(a) * 9, 1.0, 311, 3) - 0.5)))
    # fine: ripples, lumps
    if cell < 0.4:
        h = h + 0.16 * (cloud(x, z, 2.6, 321, 3) - 0.5) + 0.07 * (cloud(x, z, 0.62, 331, 3) - 0.5) * (1 - 0.6 * swept)
        h = h + 0.10 * (cloud(x, z, 1.1, 341, 4) - 0.5) * np.clip(cliff + bare, 0, 1)
    h = h + GROUND - out * out / (2 * ROUND)
    rock = np.clip(np.maximum(cliff, bare), 0, 1)
    return {"h": h.astype(np.float32), "rock": rock, "fresh": fresh, "layer": layer, "cut": cut, "skid": skid, "swept": swept, "way": along}


# --- the things round the ship ----------------------------------------------------------------------

def _toward(ax, az, bx, bz):
    """The yaw that turns +z from a to b."""
    return float(np.degrees(np.arctan2(bx - ax, bz - az)))


def _run(ax, az, bx, bz):
    """Pieces of cable, six metres each, laid from a toward b."""
    d = np.hypot(bx - ax, bz - az)
    n = max(1, int(np.ceil(d / 6.0 - 0.05)))
    return [("CableRun", ax + (bx - ax) / d * 6.0 * i, az + (bz - az) / d * 6.0 * i, _toward(ax, az, bx, bz)) for i in range(n)]


def _at_crack(name, x, off, yaw):
    return (name, x, float(crack_way(np.float32(x))) + off, yaw)


def props_plan():
    """(piece of outpost.glb, x, z, yaw in degrees), hangar space."""
    out = [("Mast", -10.4, -12.6, 0.0), ("Relay", -19.4, -20.6, 150.0), ("Supplies", 6.4, -15.2, -28.0), ("Bottles", 9.9, -13.2, 24.0),
           ("Wreck", 13.5, -27.0, -24.0), ("Wreck", 7.4, 24.0, 150.0), ("Supplies", -10.6, 15.4, 164.0), ("Bottles", -7.8, 17.6, 200.0), ("Relay", 23.0, 15.5, 20.0)]
    for z, wide in ((-11.2, 2.3), (-15.4, 2.6), (-20.4, 3.1), (-26.6, 3.8)):       # the way to the hatch that leads in
        out += [("Marker", -0.84 - wide, z, 12.0), ("Marker", -0.84 + wide, z, -20.0)]
    out += _run(-10.2, -12.2, -6.2, -4.4) + _run(-19.2, -20.2, -11.4, -13.4)
    out += [_at_crack("GroveA", -16.0, 5.4, 0.0), _at_crack("GroveB", -13.6, 4.4, 70.0), _at_crack("GroveC", -18.4, 4.6, 20.0), _at_crack("GroveA", 9.0, 5.0, 130.0),
            _at_crack("GroveC", 11.2, 5.8, 10.0), _at_crack("GroveB", 30.0, 5.2, 210.0), _at_crack("GroveC", -36.0, 5.0, 40.0), _at_crack("GroveB", -37.6, 4.4, 300.0),
            ("GroveC", -8.6, -25.6, 80.0), ("GroveB", 19.0, 24.0, 15.0), ("GroveC", 20.4, 23.2, 200.0), ("GroveC", 16.4, -19.6, 0.0)]
    return out


ROOM = {"Mast": 2.6, "Relay": 1.7, "Supplies": 1.6, "Bottles": 1.7, "Wreck": 2.6, "Marker": 0.5, "CableRun": 0.4, "GroveA": 2.2, "GroveB": 1.4, "GroveC": 0.9}


def in_the_way(x, z, s):
    """Whether a stone of size s at x, z would stand in one of the things."""
    for name, px, pz, yaw in props_plan():
        for d in ((1.0, 3.0, 5.0) if name == "CableRun" else (0.0,)):
            a = np.radians(yaw)
            if np.hypot(x - px - np.sin(a) * d, z - pz - np.cos(a) * d) < s * 1.25 + ROOM[name]:
                return True
    return False


def things(shape):
    """The plan on the ground: (piece, x, y, z, pitch, yaw). A cable leans with it."""
    out = []
    for name, x, z, yaw in props_plan():
        y, pitch = shape(x, z), 0.0
        if name == "CableRun":
            a = np.radians(yaw)
            pitch = -float(np.arctan2(shape(x + np.sin(a) * 6.0, z + np.cos(a) * 6.0) - y, 6.0))
        out.append((name, round(x, 2), round(y - 0.02, 2), round(z, 2), round(pitch, 3), round(float(np.radians(yaw)), 3)))
    return out


def shadows_of(plan, xs, zs, h, cell):
    """What the things keep the sun from, and the ground they stand on (each 0 .. 1)."""
    import trimesh
    scene = trimesh.load(OUTPOST, process=False)
    pieces = {}
    for node in scene.graph.nodes_geometry:
        m, geo = scene.graph[node]
        g = scene.geometry[geo]
        pieces.setdefault(node, []).append((trimesh.transform_points(g.vertices, m).astype(np.float32), g.faces))
    dark, foot = np.zeros_like(h), np.zeros_like(h)
    fine = 4

    def lay(onto, px, pz, faces):
        """Draws flat triangles, four times finer than the picture."""
        u, v = (px - xs[0]) / cell + 0.5, (pz - zs[0]) / cell + 0.5
        i0, j0 = int(max(0, np.floor(v.min()) - 1)), int(max(0, np.floor(u.min()) - 1))
        i1, j1 = int(min(h.shape[0], np.ceil(v.max()) + 2)), int(min(h.shape[1], np.ceil(u.max()) + 2))
        if i1 - i0 < 2 or j1 - j0 < 2:
            return
        im = Image.new("L", ((j1 - j0) * fine, (i1 - i0) * fine))
        d = ImageDraw.Draw(im)
        q = np.stack([(u - j0) * fine, (v - i0) * fine], -1)[faces].reshape(-1, 6)
        for t in q[~(np.ptp(q[:, 0::2], axis=1) + np.ptp(q[:, 1::2], axis=1) < 0.4)].tolist():
            d.polygon(t, fill=255)
        a = np.asarray(im, np.float32).reshape(i1 - i0, fine, j1 - j0, fine).mean((1, 3)) / 255.0
        onto[i0:i1, j0:j1] = np.maximum(onto[i0:i1, j0:j1], a)

    def under(x, z):
        i, j = np.clip((z - zs[0]) / cell, 0, h.shape[0] - 1), np.clip((x - xs[0]) / cell, 0, h.shape[1] - 1)
        return h[i.astype(int), j.astype(int)]
    for name, x, y, z, pitch, yaw in plan:
        turn = euler((pitch, yaw, 0.0))
        for verts, faces in pieces[name]:
            p = verts @ turn.T + np.array([x, y, z])
            s = np.maximum(p[:, 1] - y, 0) / SUN[1]
            for _ in range(3):
                s = np.maximum(p[:, 1] - under(p[:, 0] - SUN[0] * s, p[:, 2] - SUN[2] * s), 0) / SUN[1]
            lay(dark, p[:, 0] - SUN[0] * s, p[:, 2] - SUN[2] * s, faces)
            low = faces[(p[:, 1][faces] < y + 0.7).all(1)]
            if len(low):
                lay(foot, p[:, 0], p[:, 2], low)
    return ndi.gaussian_filter(dark, 0.45), np.clip(ndi.gaussian_filter(foot, 0.30 / cell) * 1.3, 0, 1)


# --- the big stones -------------------------------------------------------------------------------

def stones(shape):
    """Where they stand: kind, x, y, z, size, turn (three angles)."""
    rng = np.random.default_rng(404)
    put = [(3, -23.0, -27.0, 3.4), (0, 21.0, -31.0, 5.2), (1, -41.0, -30.0, 6.4), (2, 38.0, -62.0, 9.5), (0, -17.0, -63.0, 7.6), (3, -78.0, -18.0, 8.2), (1, 62.0, -6.0, 5.6),
           (2, -34.0, 14.0, 4.4), (0, 31.0, 19.0, 4.8), (3, 8.0, -74.0, 4.0), (1, 12.0, -21.0, 1.7), (2, -11.5, -18.5, 1.2), (0, -54.0, -86.0, 10.5), (3, 72.0, -72.0, 11.0), (1, -30.0, 58.0, 7.0), (2, 44.0, 62.0, 8.0)]
    tries = 0
    while len(put) < 190 and tries < 20000:
        tries += 1
        a, d = rng.uniform(0, 2 * np.pi), 15.0 + 92.0 * np.sqrt(rng.random())
        x, z = SHIP[0] + np.sin(a) * d, SHIP[1] + np.cos(a) * d
        s = 0.20 + 0.006 * d + 3.4 * rng.random() ** 4.0 * min(1.0, d / 45.0)
        if np.hypot(x - MID[0], z - MID[1]) > HALF - 8 or abs(x - track_way(z)) < 7.5 + s and z > 4 or abs(x) < 9.0 + s and -17.0 < z < 9.0 or -9.5 - s < x < 3.0 + s and -40.0 < z < 0.0:
            continue
        if any(np.hypot(x - p[1], z - p[2]) < (s + p[3]) * 1.15 for p in put):
            continue
        put.append((int(rng.integers(0, 4)), x, z, s))
    out = []
    for k, x, z, s in put:
        y = shape(x, z) + s * rng.uniform(0.10, 0.42)
        if in_the_way(x, z, s):
            continue
        out.append((k, round(float(x), 2), round(float(y), 2), round(float(z), 2), round(float(s), 2), tuple(round(float(v), 3) for v in rng.uniform(0, 2 * np.pi, 3))))
    return out


def euler(t):
    """Godot's Basis.from_euler (YXZ)."""
    (x, y, z) = t
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    X = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Y @ X @ Z


_radii = {}


def radius(kind, d):
    """The boulder's radius toward d (its own axes), from belt_shape.png."""
    if not _radii:
        im = np.asarray(Image.open(os.path.join(S.OUT, "belt_shape.png")).convert("L"), np.float32) / 255.0
        for k in range(4):
            _radii[k] = B.SHAPE[0] + (B.SHAPE[1] - B.SHAPE[0]) * im[32 * k:32 * k + 32]
    d = d / np.maximum(np.linalg.norm(d, axis=-1), 1e-6)[..., None]
    u = (np.arctan2(d[..., 0], d[..., 2]) / (2 * np.pi) + 0.5) * 64 - 0.5
    v = (0.5 - np.arcsin(np.clip(d[..., 1], -1, 1)) / np.pi) * 32 - 0.5
    return ndi.map_coordinates(np.pad(_radii[kind], ((0, 0), (1, 1)), mode="wrap"), [np.clip(v, 0, 31), u + 1], order=1, mode="nearest")


def with_stones(h, xs, zs, rocks):
    """The heights with the tops of the stones on them."""
    top = h.copy()
    for k, x, y, z, s, t in rocks:
        r = s * 1.6
        i0, i1 = np.searchsorted(zs, [z - r, z + r])
        j0, j1 = np.searchsorted(xs, [x - r, x + r])
        if i0 >= i1 or j0 >= j1:
            continue
        dx, dz = np.meshgrid(xs[j0:j1] - x, zs[i0:i1] - z)
        turn = euler(t)
        flat = np.hypot(dx, dz)
        up = np.sqrt(np.maximum((s * 1.0) ** 2 - flat ** 2, 0))
        for _ in range(7):
            p = np.stack([dx, up, dz], -1)
            here = radius(k, p @ turn) * s
            up = 0.5 * up + 0.5 * np.sqrt(np.maximum(here ** 2 - flat ** 2, 0))
        p = np.stack([dx, np.maximum(up, 0), dz], -1)
        on = flat < radius(k, p @ turn) * s
        w = (slice(i0, i1), slice(j0, j1))
        top[w] = np.where(on, np.maximum(top[w], y + up), top[w])
    return top


# --- light ------------------------------------------------------------------------------------------

def sunlight(ground_h, top, cell, far=150.0):
    """How much of the sun reaches the ground: 0 behind something, soft at the edge."""
    flat = np.hypot(SUN[0], SUN[2])
    dx, dz, rise = SUN[0] / flat, SUN[2] / flat, SUN[1] / flat
    n = ground_h.shape[0]
    free = np.full_like(ground_h, 1e3)
    d, last = cell, None
    while d < far:
        i, j = int(round(dz * d / cell)), int(round(dx * d / cell))
        d += max(cell, 0.03 * d)
        if (i, j) == last or max(abs(i), abs(j)) >= n:
            continue
        last = (i, j)
        way = (i * dz + j * dx) * cell                       # how far toward the sun that cell lies
        here = (slice(max(0, -i), min(n, n - i)), slice(max(0, -j), min(n, n - j)))
        there = (slice(max(0, i), min(n, n + i)), slice(max(0, j), min(n, n + j)))
        f = (ground_h[here] + np.float32(way * rise) - top[there]) / np.float32(0.010 * way + 0.05)      # over the sun's own width
        np.minimum(free[here], f, out=free[here])
    return smooth(-0.9, 1.1, ndi.gaussian_filter(np.minimum(free, 4.0), 0.7))


def open_sky(h, top, cell):
    a = np.ones_like(h)
    for r, w in ((0.35, 0.35), (1.1, 0.45), (3.4, 0.55), (10.0, 0.5)):
        s = r / cell
        if s < 0.6 or s > h.shape[0] / 6:
            continue
        a = a * (1 - w * np.clip((blur(top, s) - h) / (r * 0.62), 0, 1))
    return a


def slope(h, cell):
    gz, gx = np.gradient(h, cell)
    l = np.sqrt(gx * gx + gz * gz + 1)
    return -gx / l, 1 / l, -gz / l


def colours(g, x, z, h, cell, sky):
    """What the ground looks like in even light."""
    nx, ny, nz = slope(h, cell)
    steep = 1 - smooth(0.62, 0.86, ny)
    rock = np.clip(np.maximum(g["rock"] * (1 - smooth(0.90, 0.985, ny)), steep), 0, 1)
    n1, n2 = cloud(x, z, 31.0, 401, 5), cloud(x, z, 6.5, 411, 4)
    dust = DUST + (DUST_DARK - DUST) * (smooth(0.40, 0.66, n1) * 0.75)[..., None]
    dust = dust * (0.86 + 0.28 * n2)[..., None]
    fine = cloud(x, z, 0.9 if cell < 0.4 else 9.0, 421, 4)
    dust = dust * (0.90 + 0.20 * fine)[..., None]
    dust = dust + (EJECTA - dust) * (0.75 * np.clip(g["fresh"], 0, 1))[..., None]
    # layers of rock: their colours by turns
    pick = np.array(STRATA, np.float32)[g["layer"] % len(STRATA)]
    line = 0.80 + 0.35 * cloud(x * 0.15, h * 5.0 + z * 0.1, 3.0, 431, 3)
    stone = (0.45 * ROCK + 0.55 * pick) * line[..., None]
    stone = stone + (ROCK_DARK - stone) * (0.55 * smooth(0.52, 0.72, cloud(x, z, 1.7 if cell < 0.4 else 16.0, 441, 4)))[..., None]
    col = dust + (stone - dust) * rock[..., None]
    # crests are rubbed pale, hollows keep the dark
    crest = np.clip((h - ndi.gaussian_filter(h, 1.2 / cell if cell < 0.4 else 2.0)) * (1.4 if cell < 0.4 else 0.10), -0.12, 0.16)
    col = col * (1 + crest)[..., None]
    # under the ship the jets blew the pale dust away in streaks; the track shows darker ground
    col = col * (1 - 0.20 * g["swept"] - 0.24 * g["skid"])[..., None]
    # what glows down in the crack colours its walls
    col = col + (GEM * 0.85 - col) * (0.60 * smooth(0.35, 0.95, g["cut"]))[..., None]
    return np.clip(col, 0.02, 0.95), rock


def picture(name, a, **how):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(S.OUT, name), **how)
    print("moon", name, a.shape[1], "x", a.shape[0], flush=True)


def axes(half, n):
    s = (np.arange(n) + 0.5) / n * 2 * half - half
    return (MID[0] + s).astype(np.float32), (MID[1] + s).astype(np.float32)


def plate(half, n, rocks, name, small, plan=()):
    xs, zs = axes(half, n)
    x, z = np.meshgrid(xs, zs)
    cell = 2 * half / n
    g = ground(x, z, cell)
    h = g["h"]
    top = with_stones(h, xs, zs, rocks) if half < 200 else h
    lit = sunlight(h, top, cell, 150.0 if half < 200 else 620.0)
    sky = open_sky(h, top, cell)
    if plan:
        dark, foot = shadows_of(plan, xs, zs, h, cell)
        lit = lit * (1 - 0.97 * dark)
        sky = sky * (1 - 0.45 * foot)
    col, rock = colours(g, x, z, h, cell, sky)
    nx, ny, nz = slope(ndi.gaussian_filter(h, 0.6), cell)
    picture(name + "_skin.webp", np.dstack([np.clip(col, 0, 1) ** (1 / 1.0), lit]), quality=90, method=4, exact=True)
    picture(name + "_bumps.webp", np.dstack([nx * 0.5 + 0.5, nz * 0.5 + 0.5, sky, rock]), quality=94, method=4, exact=True)
    return g, lit, sky, col, (nx, ny, nz)


def look(folder, name, col, lit, sky, n):
    """The ground from above as the sun shows it, to judge it by."""
    l = np.clip(n[0] * SUN[0] + n[1] * SUN[1] + n[2] * SUN[2], 0, 1)
    c = col * ((l ** 0.8 * lit * 1.55)[..., None] * np.array([1.0, 0.94, 0.85]) + (0.20 * sky)[..., None] * np.array([0.75, 0.82, 1.25]))
    Image.fromarray((np.clip(c, 0, 1) ** (1 / 1.35) * 255).astype(np.uint8)).save(os.path.join(folder, name + ".png"))


# --- the shape ---------------------------------------------------------------------------------------

def pitch(d):
    """Metres between the mesh's points, `d` metres from the ship."""
    return np.where(d < 9.0, 1.25, np.where(d < 120.0, 0.46 + 0.0150 * d, 2.26 + 0.036 * (d - 120.0)))


def edges():
    """Points along everything sharp: rims, the crack, the track. The mesh gets its corners from them."""
    out = []
    for cx, cz, r, deep, sharp in CRATERS:
        d = np.hypot(cx - SHIP[0], cz - SHIP[1])
        if r < 0.9 + 0.012 * d:
            continue
        step = max(float(pitch(d)) * 0.62, r * 0.16)
        for t in ((0.0, 0.45, 0.80, 0.99, 1.28, 1.8) if r > 4 else (0.0, 0.62, 0.99, 1.5)):
            n = max(1, int(2 * np.pi * r * t / step))
            a = np.arange(n) / n * 2 * np.pi + 0.4 * t
            out.append(np.stack([cx + np.cos(a) * r * t, cz + np.sin(a) * r * t], -1))
    x = []
    at = -102.0
    while at < 92.0:
        x.append(at)
        at += 0.75 + 0.012 * abs(at)
    x = np.array(x)
    mid, wide = crack_way(x), (1.5 + 1.8 * cloud(x.astype(np.float32), crack_way(x).astype(np.float32), 21.0, 291, 2)) * smooth(-104.0, -84.0, x) * (1 - smooth(66.0, 92.0, x))
    for k in (-2.4, -1.12, -0.86, -0.58, 0.0, 0.58, 0.86, 1.12, 2.4):
        out.append(np.stack([x, mid + k * wide], -1)[wide > 0.2])
    z = np.arange(7.5, 102.0, 1.15)
    for k in (-7.6, -6.1, -5.0, -4.0, -2.9, -1.5, 0.0, 1.5, 2.9, 4.0, 5.0, 6.1, 7.6):
        out.append(np.stack([track_way(z) + k, z], -1))
    p = np.concatenate(out)
    # not two in one place
    order = np.random.default_rng(5).permutation(len(p))
    p = p[order]
    gap = 0.42 * pitch(np.hypot(p[:, 0] - SHIP[0], p[:, 1] - SHIP[1]))
    tree, keep = cKDTree(p), np.ones(len(p), bool)
    for i in range(len(p)):
        if keep[i]:
            for j in tree.query_ball_point(p[i], gap[i]):
                if j > i:
                    keep[j] = False
    return p[keep]


def scatter():
    """The mesh's points (x, z): dense near the ship, thin far out."""
    rng = np.random.default_rng(12)
    rows, r = [], 1.0
    while r < FAR:
        n = max(6, int(round(2 * np.pi * r / float(pitch(r)))))
        a = (np.arange(n) + rng.random()) / n * 2 * np.pi + rng.uniform(-0.20, 0.20, n) * 2 * np.pi / n
        q = r + rng.uniform(-0.20, 0.20, n) * float(pitch(r))
        rows.append(np.stack([SHIP[0] + np.sin(a) * q, SHIP[1] + np.cos(a) * q], -1))
        r += float(pitch(r)) * 0.88
    p = np.concatenate(rows)
    sharp = edges()
    near = cKDTree(sharp).query(p)[0]
    p = p[near > 0.62 * pitch(np.hypot(p[:, 0] - SHIP[0], p[:, 1] - SHIP[1]))]
    a = np.arange(240) / 240 * 2 * np.pi
    rim = np.stack([SHIP[0] + np.sin(a) * FAR, SHIP[1] + np.cos(a) * FAR], -1)
    p = np.concatenate([p, sharp, rim])
    return p[np.hypot(p[:, 0] - SHIP[0], p[:, 1] - SHIP[1]) <= FAR + 0.1]


def mesh(name="moon.glb"):
    """Writes the ground's mesh; returns its points and triangles."""
    import trimesh
    p = scatter()
    h = ground(p[:, 0], p[:, 1], 0.5)["h"]
    net = Delaunay(p)
    tri = net.simplices
    v = np.stack([p[:, 0], h, p[:, 1]], -1)
    n = np.cross(v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]])
    tri = np.where((n[:, 1] < 0)[:, None], tri[:, ::-1], tri)
    n = np.where((n[:, 1] < 0)[:, None], -n, n)
    vn = np.zeros_like(v)
    for c in range(3):
        np.add.at(vn, tri[:, c], n)
    vn /= np.maximum(np.linalg.norm(vn, axis=1), 1e-9)[:, None]
    mid = v[tri].mean(1)
    part = ((np.degrees(np.arctan2(mid[:, 0] - SHIP[0], mid[:, 2] - SHIP[1])) + 360.0) % 360.0 // 45.0).astype(int)
    near = np.maximum(np.abs(mid[:, 0] - MID[0]), np.abs(mid[:, 2] - MID[1])) < SEAM
    sc = trimesh.Scene()
    total = 0
    for which, on in (("Near", near), ("Far", ~near)):
        for k in range(8):
            t = tri[on & (part == k)]
            ids, back = np.unique(t, return_inverse=True)
            m = trimesh.Trimesh(vertices=v[ids], faces=back.reshape(t.shape), vertex_normals=vn[ids], process=False)
            m.visual = trimesh.visual.TextureVisuals(uv=np.zeros((len(ids), 2)), material=trimesh.visual.material.PBRMaterial(name="moon", roughnessFactor=1.0))
            sc.add_geometry(m, node_name="%s%d" % (which, k), geom_name="%s%d" % (which, k))
            total += len(t)
    sc.export(os.path.join(S.OUT, name))
    print("moon", name, total, "triangles,", int(near.sum()), "of them near", flush=True)
    return net, h


def shape_picture(net, h):
    """The mesh's heights for whoever flies over it: 16 bits in two channels."""
    from scipy.interpolate import LinearNDInterpolator
    xs, zs = axes(HALF, SHAPE_SIZE)
    x, z = np.meshgrid(xs, zs)
    y = LinearNDInterpolator(net, h)(np.stack([x.ravel(), z.ravel()], -1)).reshape(x.shape)
    v = (np.clip((y - LOW) / SPAN, 0, 1) * 65535 + 0.5).astype(np.uint16)
    print("moon heights %.1f to %.1f" % (y.min(), y.max()))
    Image.fromarray(np.dstack([v >> 8, v & 255, np.zeros_like(v)]).astype(np.uint8)).save(os.path.join(S.OUT, "moon_shape.png"))


def felt():
    """The ground as the game feels it (moon_shape.png): x, z -> height."""
    a = np.asarray(Image.open(os.path.join(S.OUT, "moon_shape.png")).convert("RGB"), np.float64)
    h = LOW + SPAN * (a[..., 0] * 256 + a[..., 1]) / 65535.0
    n = h.shape[0]

    def at(x, z):
        i, j = (z - MID[1] + HALF) / (2 * HALF) * n - 0.5, (x - MID[0] + HALF) / (2 * HALF) * n - 0.5
        return float(ndi.map_coordinates(h, [[i], [j]], order=1, mode="nearest")[0])
    return at


def write_rocks(rocks, plan):
    path = os.path.join(S.ROOT, "scripts", "station", "moon_rocks.gd")
    with open(path, "w", encoding="utf8") as f:
        f.write("class_name MoonRocks\nextends RefCounted\n## The big stones on the moon round the ship and the things that stand there.\n## Written by tools/space/build_moon.py: their shadows are in the ground's picture.\n\n")
        f.write("## [kind of boulder, middle, size, turn (Basis.from_euler)]\nconst ROCKS := [\n")
        for k, x, y, z, s, t in rocks:
            f.write("\t[%d, Vector3(%.2f, %.2f, %.2f), %.2f, Vector3(%.3f, %.3f, %.3f)],\n" % (k, x, y, z, s, *t))
        f.write("]\n\n## [piece of outpost.glb, where, turn (Basis.from_euler)]\nconst THINGS := [\n")
        for name, x, y, z, pitch, yaw in plan:
            f.write("\t[\"%s\", Vector3(%.2f, %.2f, %.2f), Vector3(%.3f, %.3f, 0.0)],\n" % (name, x, y, z, pitch, yaw))
        f.write("]\n")
    print("moon", len(rocks), "stones,", len(plan), "things")


def dust(n):
    """Tiling ground close up: soft lumps, small craters, pebbles lying in it."""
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

    rng = np.random.default_rng(9)
    t = (np.arange(n) + 0.5) / n
    yy, xx = np.meshgrid(t, t, indexing="ij")
    h = 0.030 * many(4, 500, 6) + 0.006 * many(48, 520, 3, 0.8)
    pebble = np.zeros((n, n), np.float32)
    tone = np.zeros((n, n), np.float32)
    # pits, then pebbles of every size
    for kind, count, lo, hi in (("pit", 26, 0.012, 0.055), ("stone", 330, 0.004, 0.022), ("stone", 1500, 0.0018, 0.0045)):
        for _ in range(count):
            cx, cy, r = rng.random(), rng.random(), lo + (hi - lo) * rng.random() ** 3
            w = int(np.ceil(r * n * 1.8)) + 2
            ci, cj = int(cy * n), int(cx * n)
            ii, jj = np.meshgrid(np.arange(ci - w, ci + w + 1), np.arange(cj - w, cj + w + 1), indexing="ij")
            dy, dx = (ii + 0.5) / n - cy, (jj + 0.5) / n - cx
            a, q = rng.uniform(0, np.pi), rng.uniform(0.62, 1.0)
            u, v = dx * np.cos(a) + dy * np.sin(a), (-dx * np.sin(a) + dy * np.cos(a)) / q
            ang = np.arctan2(v, u)
            d = np.hypot(u, v) / (r * (1 + 0.12 * np.sin(3 * ang + a * 5) + 0.07 * np.sin(5 * ang + a * 9)))
            at = (ii % n, jj % n)
            if kind == "pit":
                h[at] += np.where(d < 1, (d * d - 1) * 0.30 * r, 0) + 0.10 * r * np.exp(-((d - 1.08) / 0.2) ** 2)
            else:
                up = np.sqrt(np.clip(1 - d ** 2.6, 0, 1)) * r * rng.uniform(0.45, 0.85)
                on = d < 1
                base = ndi.zoom(h[at], 1) if False else h[at]
                h[at] = np.where(on, np.maximum(base, base * 0.3 + h[ci % n, cj % n] * 0.7 + up), base)
                pebble[at] = np.maximum(pebble[at], np.where(on, smooth(1.0, 0.75, d), 0))
                tone[at] = np.where(on, rng.uniform(-0.5, 0.5), tone[at])
    h = ndi.gaussian_filter(h, 0.55, mode="wrap")
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * n / 2 * 1.15
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * n / 2 * 1.15
    l = np.sqrt(gx * gx + gy * gy + 1)
    hollow = np.clip((ndi.gaussian_filter(h, n / 90, mode="wrap") - h) * 34, -0.5, 0.5)
    light = np.clip(0.5 + (many(9, 540, 5) - 0.5) * 0.7 + tone * 0.45 * pebble - hollow * 0.55, 0, 1)
    picture("moon_dust.png", np.dstack([-gx / l * 0.5 + 0.5, -gy / l * 0.5 + 0.5, light, pebble]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="mesh,skin,far,dust")
    ap.add_argument("--small", action="store_true")
    ap.add_argument("--look", default="")
    a = ap.parse_args()
    want = a.only.split(",")
    q = 4 if a.small else 1
    if a.look:
        S.OUT, keep = a.look, S.OUT
        for f in ("belt_shape.png",):
            Image.open(os.path.join(keep, f)).save(os.path.join(a.look, f))
    if "mesh" in want:
        shape_picture(*mesh())
    shape = felt()
    rocks, plan = stones(shape), things(shape)
    if "mesh" in want:
        if not a.look:
            write_rocks(rocks, plan)
    if "skin" in want:
        g, lit, sky, col, n = plate(HALF, SIZE // q, rocks, "moon", a.small, plan)
        if a.look:
            look(a.look, "near", col, lit, sky, n)
    if "far" in want:
        g, lit, sky, col, n = plate(FAR, FAR_SIZE // q, [], "moon_far", a.small)
        if a.look:
            look(a.look, "far", col, lit, sky, n)
    if "dust" in want:
        dust(1024 // q)


if __name__ == "__main__":
    main()
