"""A human head to start from: the base mesh of the MakeHuman project and its
shape files (both CC0, https://github.com/makehumancommunity/mpfb2, folder
src/mpfb/data). tools/people/get-human.sh fetches them; nothing of the project's
program code is used.

    h = Human(folder); v = h.shape({"macrodetails/caucasian-female-young": 1.0, ...})

Metres, y up, the face looks toward +z, the own left side is +x.
"""
import gzip
import os

import numpy as np


class Human:
    def __init__(self, folder):
        self.folder = folder
        v, vt, f, ft, group, g = [], [], [], [], [], ""
        names = {}
        with open(os.path.join(folder, "3dobjs", "base.obj")) as src:
            for ln in src:
                if ln.startswith("v "):
                    v.append([float(x) for x in ln.split()[1:4]])
                elif ln.startswith("vt "):
                    vt.append([float(x) for x in ln.split()[1:3]])
                elif ln.startswith("g "):
                    g = ln.split()[1]
                elif ln.startswith("f "):
                    c = [[int(y) - 1 for y in x.split("/")[:2]] for x in ln.split()[1:]]
                    if len(c) == 3:
                        c.append(c[2])
                    f.append([x[0] for x in c])
                    ft.append([x[1] for x in c])
                    group.append(names.setdefault(g, len(names)))
        self.base = np.array(v, np.float32) * 0.1
        self.faces, self.group, self.names = np.array(f, np.int32), np.array(group, np.int32), names
        self.corner = np.array(vt, np.float32)[np.array(ft, np.int32)]          # texture place of every corner
        self._cache = {}

    def of(self, name):
        """The faces of a group: "body", "helper-l-eye", ..."""
        return self.faces[self.group == self.names[name]]

    def target(self, name):
        if name not in self._cache:
            with gzip.open(os.path.join(self.folder, "targets", name + ".target.gz"), "rt") as src:
                rows = [ln.split() for ln in src if ln.strip() and ln[0] != "#"]
            self._cache[name] = (np.array([int(r[0]) for r in rows], np.int32), np.array([[float(x) for x in r[1:4]] for r in rows], np.float32).reshape(-1, 3) * 0.1)
        return self._cache[name]

    def shape(self, mixing):
        """The mesh after adding the shape files, {name: weight}. A name that
        starts with "eyes/+", "cheek/+" or "ears/+" means both sides."""
        v = self.base.copy()
        for name, w in mixing.items():
            if not w:
                continue
            both = [name.replace("+", s) for s in ("l-", "r-")] if "+" in name else [name]
            for one in both:
                i, d = self.target(one)
                v[i] += d * w
        return v


def subdivide(v, f):
    """One Catmull-Clark step of a quad mesh (open edges stay on their curve)."""
    n, m = len(v), len(f)
    centre = v[f].mean(1)
    e = np.stack([f, np.roll(f, -1, 1)], -1).reshape(-1, 2)
    key = np.sort(e, 1)
    edges, inv, cnt = np.unique(key, axis=0, return_inverse=True, return_counts=True)
    inv = inv.reshape(-1)
    ne = len(edges)
    mid = v[edges].mean(1)
    near = np.zeros((ne, 3))
    np.add.at(near, inv, np.repeat(centre, 4, 0))
    open_ = cnt == 1
    ep = np.where(open_[:, None], mid, (v[edges].sum(1) + near) / 4.0)
    # vertices
    q = np.zeros((n, 3))
    val = np.zeros(n)
    np.add.at(q, f.ravel(), np.repeat(centre, 4, 0))
    np.add.at(val, f.ravel(), 1)
    r = np.zeros((n, 3))
    deg = np.zeros(n)
    for k in (0, 1):
        np.add.at(r, edges[:, k], mid)
        np.add.at(deg, edges[:, k], 1)
    val1, deg1 = np.maximum(val, 1)[:, None], np.maximum(deg, 1)[:, None]
    vp = (q / val1 + 2 * r / deg1 + (deg1 - 3) * v) / deg1
    rim = np.zeros((n, 3))
    on = np.zeros(n)
    for k in (0, 1):
        np.add.at(rim, edges[open_][:, k], v[edges[open_][:, 1 - k]])
        np.add.at(on, edges[open_][:, k], 1)
    b = on > 0
    vp[b] = v[b] * 0.75 + rim[b] / on[b][:, None] * 0.25
    vp[val == 0] = v[val == 0]
    out = np.vstack([vp, ep, centre]).astype(np.float32)
    ei = (n + inv).reshape(m, 4)
    c = (n + ne + np.arange(m))[:, None]
    quads = np.stack([f, ei, np.broadcast_to(c, (m, 4)), np.roll(ei, 1, 1)], -1).reshape(-1, 4)
    return out, quads.astype(np.int32)


def split_corners(uv):
    """What subdivide() does to per corner values (M, 4, D), in its order."""
    nxt = np.roll(uv, -1, 1)
    edge = (uv + nxt) * 0.5
    c = np.broadcast_to(uv.mean(1, keepdims=True), uv.shape)
    return np.stack([uv, edge, c, np.roll(edge, 1, 1)], 2).reshape(-1, 4, uv.shape[2])


def smooth(v, f, x, steps):
    """x (per point) averaged over the neighbours, `steps` times."""
    from scipy.sparse import coo_matrix, diags
    e = np.vstack([np.stack([f[:, i], f[:, (i + 1) % f.shape[1]]], 1) for i in range(f.shape[1])])
    n = len(v)
    a = coo_matrix((np.ones(len(e), np.float32), (e[:, 0], e[:, 1])), shape=(n, n)).tocsr()
    a = ((a + a.T) > 0).astype(np.float32)
    a = diags(1.0 / np.maximum(np.asarray(a.sum(1)).ravel(), 1)) @ a
    y = np.asarray(x, np.float32)
    for _ in range(steps):
        y = 0.5 * y + 0.5 * (a @ y)
    return np.asarray(y, np.float32)


def compact(v, f, *more):
    """Drop the points no face uses; also cut `more` (per point arrays)."""
    used = np.unique(f)
    at = np.full(len(v), -1, np.int32)
    at[used] = np.arange(len(used))
    return (v[used], at[f]) + tuple(m[used] for m in more) + (used,)


def triangles(f):
    t = np.vstack([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
    return t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
