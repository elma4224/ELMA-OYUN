"""Soft shapes for living things (numpy only, no Blender): signed distance
functions that melt into each other, a mesher for them, and cloth surfaces that
are drawn round the body as rings with folds. Godot axes (x right, y up, z
toward the viewer), metres. Points are (N, 3) float32 arrays."""

import numpy as np


def V(*a):
    return np.array(a, dtype=np.float32)


def rot(x=0.0, y=0.0, z=0.0):
    """Rotation matrix from degrees, applied z, then x, then y."""
    a, b, c = np.radians([x, y, z])
    rx = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    ry = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    rz = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (ry @ rx @ rz).astype(np.float32)


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def ell(p, c, r, m=None):
    """Ellipsoid at c with radii r, turned by the matrix m."""
    q = p - V(*c)
    if m is not None:
        q = q @ m
    r = V(*r)
    k0 = np.sqrt(((q / r) ** 2).sum(1))
    k1 = np.sqrt(((q / (r * r)) ** 2).sum(1)) + 1e-9
    return k0 * (k0 - 1.0) / k1


def cone(p, a, b, ra, rb):
    """Capsule whose radius runs from ra at a to rb at b."""
    a, b = V(*a), V(*b)
    ba = b - a
    t = np.clip(((p - a) @ ba) / float(ba @ ba), 0.0, 1.0)
    q = p - a - t[:, None] * ba
    return np.sqrt((q * q).sum(1)) - (ra + (rb - ra) * t)


def su(a, b, k):
    """Smooth union."""
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def ss(a, b, k):
    """a with b smoothly cut away."""
    return -su(-a, b, k)


def catmull(pts, sub):
    """Smooth path (M, D) through control points, sub steps per piece."""
    p = np.asarray(pts, dtype=np.float64)
    ext = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for t in np.linspace(0, 1, sub, endpoint=False):
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    out.append(p[-1])
    return np.array(out)


def chain(p, pts, rads, k=0.01, sub=5, flat=None):
    """A soft limb through pts with the radii rads. `flat` = (axis, factor)
    squeezes the cross section."""
    path = catmull(np.hstack([np.asarray(pts, float), np.asarray(rads, float)[:, None]]), sub)
    d = None
    q = p
    if flat is not None:
        q = p.copy()
        mid = np.asarray(pts, float).mean(0)
        q[:, flat[0]] = (q[:, flat[0]] - mid[flat[0]]) / flat[1] + mid[flat[0]]
        path = path.copy()
        path[:, flat[0]] = (path[:, flat[0]] - mid[flat[0]]) / flat[1] + mid[flat[0]]
    for i in range(len(path) - 1):
        c = cone(q, path[i, :3], path[i + 1, :3], path[i, 3], path[i + 1, 3])
        d = c if d is None else np.minimum(d, c)
    if flat is not None:
        d = d * min(1.0, flat[1])
    return d


# --- noise -------------------------------------------------------------------------------

def _hash(i, j, k, seed):
    n = (i * 73856093) ^ (j * 19349663) ^ (k * 83492791) ^ (seed * 2654435)
    n = (n ^ (n >> 13)) * 1274126177
    return ((n ^ (n >> 16)) & 0xFFFFFF).astype(np.float32) / float(0xFFFFFF)


def noise(p, scale, seed=1):
    """Value noise, 0 .. 1."""
    q = p * scale
    f = np.floor(q)
    i = f.astype(np.int64)
    t = q - f
    t = t * t * (3 - 2 * t)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[:, 0] if dx else 1 - t[:, 0]) * (t[:, 1] if dy else 1 - t[:, 1]) * (t[:, 2] if dz else 1 - t[:, 2])
                out = out + w * _hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return out


def spots(p, scale, size, seed=3):
    """Round spots on a jittered grid: 1 inside, 0 outside. size 0 .. 0.5."""
    q = p * scale
    i = np.floor(q).astype(np.int64)
    best = np.full(len(p), 9.0, np.float32)
    keep = np.zeros(len(p), np.float32)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i + np.array([dx, dy, dz])
                j = np.stack([_hash(c[:, 0], c[:, 1], c[:, 2], seed + s) for s in range(3)], 1)
                r = _hash(c[:, 0], c[:, 1], c[:, 2], seed + 7)
                d = np.sqrt(((c + 0.2 + 0.6 * j - q) ** 2).sum(1)) / (0.45 + 0.75 * r)
                m = d < best
                best[m] = d[m]
                keep[m] = r[m]
    return np.clip((size - best) / 0.08 + 0.5, 0, 1), keep


def step01(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --- meshing -----------------------------------------------------------------------------

def mesh(f, lo, hi, h, B=8):
    """Surface of f = 0 inside the box. Only blocks near the surface are
    sampled finely. Returns (verts, faces)."""
    from skimage.measure import marching_cubes
    lo, hi = np.asarray(lo, np.float32), np.asarray(hi, np.float32)
    nb = np.ceil((hi - lo) / (h * B)).astype(int)
    vol = np.full(tuple(nb * B + 1), 1.0, np.float32)
    ii = np.stack(np.meshgrid(*[np.arange(n) for n in nb], indexing="ij"), -1).reshape(-1, 3)
    d = f((lo + (ii + 0.5) * B * h).astype(np.float32))
    active = np.abs(d) < B * h * 0.87 * 1.35 + 0.012
    for i in ii[(~active) & (d < 0)]:
        a = i * B
        vol[a[0]:a[0] + B + 1, a[1]:a[1] + B + 1, a[2]:a[2] + B + 1] = -1.0
    g = np.stack(np.meshgrid(*[np.arange(B + 1)] * 3, indexing="ij"), -1).reshape(-1, 3)
    act = ii[active]
    for s in range(0, len(act), 700):
        part = act[s:s + 700]
        pts = lo + (part[:, None, :] * B + g[None]) * h
        val = f(pts.reshape(-1, 3).astype(np.float32)).reshape(len(part), B + 1, B + 1, B + 1)
        for i, v in zip(part, val):
            a = i * B
            vol[a[0]:a[0] + B + 1, a[1]:a[1] + B + 1, a[2]:a[2] + B + 1] = v
    vs, fs, _, _ = marching_cubes(vol, 0.0, spacing=(h, h, h))
    return (vs + lo).astype(np.float32), fs.astype(np.int32)


def normals(v, f):
    n = np.zeros_like(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3):
        np.add.at(n, f[:, i], fn)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)


# --- cloth: a grid of rings -----------------------------------------------------------------

def grid(P, nu, nv, closed=True, thick=0.0, lip=0.0):
    """Mesh of a surface P(u, v) -> (N, 3), u round the body, v from top to
    hem. thick > 0 adds the inside (for things one can look into). Returns
    verts, faces, uv, (u, v) per vertex, side (0 outside, 1 inside)."""
    us = np.linspace(0, 1, nu + 1)
    vs = np.linspace(0, 1, nv + 1)
    uu, vv = np.meshgrid(us, vs, indexing="ij")
    uv = np.stack([uu.ravel(), vv.ravel()], 1)
    v = P(uv[:, 0], uv[:, 1]).astype(np.float32)
    i, j = np.meshgrid(np.arange(nu), np.arange(nv), indexing="ij")
    a = (i * (nv + 1) + j).ravel()
    b, c, d = a + nv + 1, a + nv + 2, a + 1
    f = np.vstack([np.stack([a, d, c], 1), np.stack([a, c, b], 1)]).astype(np.int32)
    side = np.zeros(len(v), np.float32)
    if thick > 0:
        n = normals(v, f)
        if closed:                                     # the seam's two columns share one normal
            m = n[:nv + 1] + n[-(nv + 1):]
            m /= np.linalg.norm(m, axis=1, keepdims=True) + 1e-9
            n[:nv + 1] = m
            n[-(nv + 1):] = m
        inn = v - n * thick
        k = len(v)
        rim = []
        cols = np.arange(nu)
        e0 = cols * (nv + 1) + nv
        e1 = e0 + nv + 1
        rim += [np.stack([e0, e0 + k, e1 + k], 1), np.stack([e0, e1 + k, e1], 1)]
        if not closed:
            r = np.arange(nv)
            rim += [np.stack([r, r + k, r + 1 + k], 1), np.stack([r, r + 1 + k, r + 1], 1)]
            r2 = r + nu * (nv + 1)
            rim += [np.stack([r2, r2 + 1 + k, r2 + k], 1), np.stack([r2, r2 + 1, r2 + 1 + k], 1)]
        f = np.vstack([f, f[:, ::-1] + k] + rim).astype(np.int32)
        v = np.vstack([v, inn])
        uv = np.vstack([uv, uv])
        side = np.concatenate([side, np.ones(k, np.float32)])
    return v, f, uv.astype(np.float32), side


def folds(theta, waves, seed=0):
    """Soft pleats round the body: a sum of rounded ridges, -1 .. 1."""
    rs = np.random.RandomState(seed)
    out = 0.0
    tot = 0.0
    for n, a in waves:
        ph = rs.uniform(0, 2 * np.pi)
        wob = 0.35 * np.sin(theta + rs.uniform(0, 6.28)) + 0.2 * np.sin(2 * theta + rs.uniform(0, 6.28))
        s = np.sin(n * theta + ph + wob * n * 0.25)
        out = out + a * (1.0 - 2.0 * np.abs(s) ** 0.8)
        tot += a
    return out / tot
