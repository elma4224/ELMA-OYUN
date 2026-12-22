"""Heads and shoulders of the eight people one of whom lives on the Eklips
(scripts/game/character_data.gd), for their portraits (tools/ui/portraits.py
prints them).

    /opt/pyenv/bin/python tools/people/crew.py <out folder> [defne kaan ...]

Every bust is a list of parts {name, ink, axis, v, f}: `ink` names a colour of
the portrait, `axis` is the way the gouge marks run. Godot axes, metres; the
person looks toward +z, the chin is near y = 1.55.
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf as S  # noqa: E402
from people import Eye, front  # noqa: E402
from sdf import cone, ell, mirror, noise, rot, ss, su  # noqa: E402

BASE = dict(wide=1.0, tall=1.0, jaw=1.0, corner=1.0, chin=0.0, chin_out=0.0, cheek=1.0, brow=1.0, nose=1.0, nose_w=1.0, hook=0.0, eye_w=0.0172, eye_h=0.0098, eye_y=1.6385, eye_x=0.0335,
            slant=4.0, lips=1.0, mouth=0.0235, smile=0.25, neck=1.0, ears=1.0, shoulders=1.0, age=0.0, brow_t=1.0, brow_arch=0.35, brow_y=0.0)


class Bust:
    def __init__(self, **o):
        self.o = {**BASE, **o}
        self.parts = []

    # --- shapes ---------------------------------------------------------------------------

    def solid(self, name, ink, fn, lo, hi, h=0.0026, axis=(0.15, 1.0, 0.25)):
        v, f = S.mesh(fn, lo, hi, h)
        self.parts.append({"name": name, "ink": ink, "axis": axis, "v": v, "f": f})

    def stroke(self, name, ink, pts, r, taper=None, sub=6, nu=10):
        """A drawn line: a thin tube through points."""
        t = np.ones(len(pts)) if taper is None else np.asarray(taper, float)
        path = S.catmull(np.hstack([np.asarray(pts, float), (t * r)[:, None]]), sub)
        p, rad = path[:, :3], np.maximum(path[:, 3], 1e-4)
        d = np.gradient(p, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
        ref = np.array([0.0, 0.0, 1.0]) if np.abs(d[:, 2]).mean() < 0.8 else np.array([0.0, 1.0, 0.0])
        x = np.cross(d, ref)
        x /= np.linalg.norm(x, axis=1, keepdims=True) + 1e-9
        y = np.cross(d, x)
        a = np.linspace(0, 2 * np.pi, nu, endpoint=False)
        v = (p[:, None] + (np.cos(a)[None, :, None] * x[:, None] + np.sin(a)[None, :, None] * y[:, None]) * rad[:, None, None]).reshape(-1, 3)
        n = len(p)
        i, j = np.meshgrid(np.arange(n - 1), np.arange(nu), indexing="ij")
        q, r2 = (i * nu + j).ravel(), (i * nu + (j + 1) % nu).ravel()
        f = np.vstack([np.stack([q, r2, r2 + nu], 1), np.stack([q, r2 + nu, q + nu], 1)])
        self.parts.append({"name": name, "ink": ink, "axis": (0, 1, 0), "v": v.astype(np.float32), "f": f.astype(np.int32)})

    def ball(self, name, ink, c, r, squash=(1, 1, 1), axis=(0, 1, 0), n=28):
        u, t = np.meshgrid(np.linspace(0, 2 * np.pi, n + 1), np.linspace(0, np.pi, n // 2 + 1), indexing="ij")
        v = np.stack([np.sin(t) * np.sin(u), np.cos(t), np.sin(t) * np.cos(u)], -1).reshape(-1, 3) * np.array(squash) * r + np.array(c)
        m = n // 2 + 1
        i, j = np.meshgrid(np.arange(n), np.arange(n // 2), indexing="ij")
        a = (i * m + j).ravel()
        f = np.vstack([np.stack([a, a + 1, a + m + 1], 1), np.stack([a, a + m + 1, a + m], 1)])
        self.parts.append({"name": name, "ink": ink, "axis": axis, "v": v.astype(np.float32), "f": f.astype(np.int32)})

    # --- the head -------------------------------------------------------------------------

    def skull(self, p):
        o, q = self.o, mirror(p)
        w, chin = o["wide"], 1.553 - o["chin"]
        d = ell(p, (0, 1.668, -0.016), (0.0765 * w, 0.0925 * o["tall"], 0.0945))
        d = su(d, cone(p, (0, 1.628, 0.022), (0, chin + 0.014, 0.050 + o["chin_out"]), 0.060 * w, 0.0215 * o["jaw"]), 0.045)
        d = su(d, cone(q, (0.0500 * o["corner"] * w, 1.598, 0.004), (0.012 * o["jaw"], chin + 0.006, 0.052 + o["chin_out"]), 0.0200, 0.0150 * o["jaw"]), 0.030)
        d = su(d, ell(q, (0.0445 * w, 1.6165, 0.0480), (0.0230 * o["cheek"], 0.0170 * o["cheek"], 0.0200)), 0.026)
        d = su(d, cone(q, (0.010, 1.6640, 0.0735), (0.0500 * w, 1.6625, 0.0520), 0.0105 * o["brow"], 0.0095 * o["brow"]), 0.022)
        if o["age"] > 0:                                    # heavy cheeks, a second chin
            d = su(d, ell(q, (0.036, 1.572, 0.050), (0.026, 0.024, 0.024)), 0.03)
            d = su(d, ell(p, (0, chin - 0.012, 0.022), (0.052, 0.024, 0.040)), 0.03)
        return d

    def face(self, p):
        o, q = self.o, mirror(p)
        d = self.eye.cut(self.skull(p), q, rim=0.0022, soft=0.003)
        # nose: bridge, tip, wings
        ln, nw = o["nose"], o["nose_w"]
        tip = np.array([0.0, 1.6040, 0.0800 + 0.0265 * ln])
        mid = np.array([0.0, 1.6360, 0.0790 + 0.0110 * ln + o["hook"] * 0.010])
        d = su(d, cone(p, (0, 1.6600, 0.0725), mid, 0.0068 * nw, 0.0074 * nw), 0.014)
        d = su(d, cone(p, mid, tip, 0.0074 * nw, 0.0108 * nw), 0.010)
        d = su(d, ell(q, (0.0105 * nw, 1.6015, 0.0800 + 0.0085 * ln), (0.0078 * nw, 0.0072, 0.0110)), 0.007)
        d = ss(d, ell(q, (0.0062 * nw, 1.5945, 0.0800 + 0.0140 * ln), (0.0036 * nw, 0.0030, 0.0050)), 0.004)
        # lips
        l, m = o["lips"], o["mouth"]
        y = 1.5795 + (q[:, 0] / m) ** 2 * 0.0052 * o["smile"]
        r = p.copy()
        r[:, 1] = p[:, 1] - y + 1.5795
        z0 = self.lip_z
        d = su(d, ell(r, (0, 1.5832, z0 - 0.0030), (m * 0.90, 0.0044 * l, 0.0088)), 0.006)
        d = su(d, ell(r, (0, 1.5738, z0 - 0.0032), (m * 0.74, 0.0056 * l, 0.0090)), 0.006)
        d = ss(d, ell(r, (0, 1.5792, z0 + 0.0060), (m * 1.02, 0.0012, 0.0100)), 0.0035)
        d = ss(d, ell(p, (0, 1.5635, z0 + 0.0030), (0.0150, 0.0040, 0.0060)), 0.010)
        d = ss(d, ell(p, (0, 1.5915, z0 + 0.0060), (0.0036, 0.0060, 0.0060)), 0.008)
        # ears
        e = o["ears"]
        m0 = rot(y=-18, z=-6)
        d = su(d, ell(q, (0.0790 * o["wide"], 1.6270, -0.0140), (0.0085, 0.0270 * e, 0.0175 * e), m0), 0.008)
        d = ss(d, ell(q, (0.0885 * o["wide"], 1.6290, -0.0080), (0.0062, 0.0170 * e, 0.0100 * e), m0), 0.005)
        # neck
        k = o["neck"]
        d = su(d, cone(p, (0, 1.590, -0.022), (0, 1.430, -0.030), 0.0440 * k, 0.0500 * k), 0.022)
        return d

    def build_head(self, gaze=(0.10, 0.02, 1.0)):
        o = self.o
        c = front(self.skull, o["eye_x"], o["eye_y"])
        self.eye = Eye(c, 17, o["slant"], o["eye_w"], o["eye_h"], 0.0165, sink=-0.0008)
        self.lip_z = float(front(self.skull, 0.0, 1.5795)[2]) + 0.002
        self.solid("Face", "skin", self.face, (-0.11, 1.42, -0.13), (0.11, 1.79, 0.13), 0.0021, axis=(0.18, 1.0, 0.30))
        for s in ("l", "r"):
            at, _ = self.eye.place(s)
            self.ball("Eye_" + s, "eye", at, self.eye.r)
        self.gaze = gaze
        # drawn lines: upper lids, mouth, brows
        for s in (-1, 1):
            up, lo = [], []
            for t in np.linspace(-1.0, 1.0, 9):
                a = np.array([t * o["eye_w"] * 1.03, o["eye_h"] * 1.02 * math.sqrt(max(0.0, 1 - t * t)), 0.0])
                b = np.array([t * o["eye_w"] * 0.96, -o["eye_h"] * 0.98 * math.sqrt(max(0.0, 1 - t * t)), 0.0])
                for q, out in ((a, up), (b, lo)):
                    w = self.eye.m @ q + self.eye.c
                    z = float(front(self.face, w[0], w[1] + (0.0012 if out is up else -0.0010))[2])
                    out.append((s * w[0], w[1] + (0.0008 if out is up else -0.0006), min(z, w[2] + 0.006) + 0.0004))
            self.stroke("LidLine", "key", up, 0.0019, [0.35, 0.7, 0.95, 1.1, 1.2, 1.25, 1.2, 1.05, 0.75])
            self.stroke("LidLow", "deep", lo, 0.0009, [0.2, 0.6, 1, 1, 1, 1, 1, 0.8, 0.4])
        l, m = o["lips"], o["mouth"]
        pts = []
        for t in np.linspace(-1.0, 1.0, 9):
            x, y = t * m * 1.04, 1.5792 + t * t * 0.0052 * o["smile"] + 0.0010 * (1 - t * t) * math.cos(t * 6.0)
            pts.append((x, y, float(front(self.face, x, y)[2]) + 0.0006))
        self.stroke("Mouth", "key", pts, 0.0016, [0.8, 0.75, 0.9, 1.1, 1.0, 1.1, 0.9, 0.75, 0.8])

    def nose_line(self, side):
        """One cut along the far side of the nose and under its tip."""
        o = self.o
        ln, nw = o["nose"], o["nose_w"]

        def on(x, y):
            return (x, y, float(front(self.face, x, y)[2]) + 0.0002)
        s = side
        side_pts = [on(s * 0.0098 * nw, 1.6300), on(s * 0.0118 * nw, 1.6170), on(s * 0.0165 * nw, 1.6060), on(s * 0.0178 * nw, 1.6000), on(s * 0.0130 * nw, 1.5958)]
        self.stroke("NoseSide", "key", side_pts, 0.0011, [0.15, 0.7, 1.0, 1.1, 0.7])
        z = 0.0800 + 0.0140 * ln
        under = [(-s * 0.0100 * nw, 1.5955, z - 0.0050), (-s * 0.0050 * nw, 1.5938, z + 0.0030), (0.0, 1.5928, z + 0.0070), (s * 0.0055 * nw, 1.5938, z + 0.0030)]
        self.stroke("NoseUnder", "key", under, 0.0012, [0.4, 1.2, 0.8, 1.0])

    def brows(self, ink="hair", raise_l=0.0):
        o = self.o
        for s in (-1, 1):
            pts = []
            for t in np.linspace(0, 1, 6):
                x = 0.0125 + t * 0.0420
                y = 1.6590 + o["brow_y"] + 0.0085 * o["brow_arch"] * math.sin(math.pi * min(1.0, t * 1.25) * 0.8) * 2.0 - 0.0060 * t * t + (raise_l if s < 0 else 0.0)
                pts.append((s * x, y, float(front(self.skull, x, y)[2]) + 0.0020))
            self.stroke("Brow", ink, pts, 0.0036 * o["brow_t"], [0.75, 1.05, 1.1, 0.95, 0.7, 0.25])

    def lines(self, much=1.0):
        """Folds beside the mouth and under the eyes."""
        for s in (-1, 1):
            pts = [(s * x, y, float(front(self.face, x, y)[2]) + 0.0003) for x, y in ((0.0215, 1.6050), (0.0285, 1.5960), (0.0325, 1.5850), (0.0320, 1.5750))]
            self.stroke("Fold", "key", pts, 0.0011 * much, [0.3, 1, 0.9, 0.2])
            pts = [(s * x, y, float(front(self.face, x, y)[2]) + 0.0003) for x, y in ((0.0215, 1.6235), (0.0320, 1.6195), (0.0425, 1.6225))]
            self.stroke("Bag", "deep", pts, 0.0010 * much, [0.2, 1, 0.3])

    def freckles(self, n, seed):
        r = np.random.default_rng(seed)
        for i in range(n):
            x = r.normal(0, 0.021)
            y = 1.6130 + r.normal(0, 0.0055) + 0.10 * abs(x)
            z = float(front(self.face, x, y)[2])
            self.ball("Freckle", "deep", (x, y, z - 0.0006), 0.0013 + 0.0008 * r.random(), n=10)

    # --- work clothes ---------------------------------------------------------------------

    def suit(self, second="second", zip_=True):
        k = self.o["shoulders"]

        up = 0.030

        def body(p):
            p = p - S.V(0, up, 0)
            q = mirror(p)
            d = cone(q, (0.0, 1.418, -0.030), (0.150 * k, 1.366, -0.034), 0.060, 0.062)
            d = su(d, ell(p, (0, 1.270, -0.022), (0.178 * k, 0.170, 0.112)), 0.06)
            d = su(d, cone(q, (0.152 * k, 1.362, -0.034), (0.205 * k, 1.130, -0.020), 0.060, 0.052), 0.030)
            f = 0.0024 * np.sin(p[:, 1] * 95 + 9 * noise(p, 14.0, 3)) * np.clip((q[:, 0] - 0.10) / 0.05, 0, 1)
            return d + f
        self.solid("Suit", "suit", body, (-0.34, 1.12, -0.18), (0.34, 1.54, 0.13), 0.0042, axis=(0.25, 1.0, 0.1))
        m = rot(x=14)

        def collar(p):
            q = (p - S.V(0, 1.468 + up, -0.022)) @ m
            r = np.sqrt((q[:, 0] / 1.05) ** 2 + (q[:, 2]) ** 2)
            d = np.sqrt(np.maximum(np.abs(r - 0.0660) - 0.0040, 0) ** 2 + np.maximum(np.abs(q[:, 1]) - 0.0160, 0) ** 2) - 0.0065
            return ss(d, ell(q, (0, 0.022, 0.075), (0.0085, 0.050, 0.060)), 0.004)
        self.solid("Collar", second, collar, (-0.10, 1.42, -0.12), (0.10, 1.56, 0.08), 0.0024, axis=(0.1, 1.0, 0.0))
        for s in (-1, 1):                                    # shoulder straps
            pts = []
            for y in (1.418, 1.36, 1.30, 1.22, 1.13):
                x = 0.074 * k + 0.10 * (1.418 - y) * 0.25
                pts.append((s * x, y + up, float(front(body, x, y + up)[2]) + 0.002))
            self.stroke("Strap", second, [(s * 0.068 * k, 1.462 + up, -0.060), (s * 0.070 * k, 1.470 + up, -0.020)] + pts, 0.0125)
        if zip_:
            pts = [(0.0, y, float(front(body, 0.0, y)[2]) + 0.0008) for y in (1.470, 1.41, 1.33, 1.25, 1.16)]
            self.stroke("Zip", "key", pts, 0.0026)
        self.body = body

    # --- hair -----------------------------------------------------------------------------

    def cap(self, p, grow=0.010, line=1.690, back=1.0):
        """Hair that covers the skull behind the hairline."""
        w = self.o["wide"]
        d = ell(p, (0, 1.674, -0.024), (0.0775 * w + grow, 0.0950 * self.o["tall"] + grow, 0.0960 + grow * back))
        q = mirror(p)
        cut = ell(q, (0, line - 0.088, 0.108), (0.072 * w, 0.092, 0.098))
        d = ss(d, cut, 0.010)
        return ss(d, ell(q, (0.060 * w, 1.590, 0.040), (0.060, 0.062, 0.056)), 0.010)


def defne():
    b = Bust(jaw=0.94, corner=0.90, chin=0.002, nose=0.88, nose_w=0.92, lips=1.15, smile=0.85, eye_h=0.0106, slant=5, neck=0.86, shoulders=0.90, brow_t=0.85, brow_arch=0.5)
    b.build_head((0.16, 0.02, 1.0))
    b.nose_line(1)
    b.brows()
    b.freckles(26, 4)

    def hair(p):
        q = mirror(p)
        d = b.cap(p, 0.013, 1.694)
        d = su(d, S.chain(p, [(0.030, 1.768, 0.020), (0.070, 1.720, 0.046), (0.088, 1.655, 0.030), (0.084, 1.590, 0.022), (0.066, 1.556, 0.034)], [0.020, 0.026, 0.026, 0.024, 0.010]), 0.018)
        d = su(d, S.chain(p, [(0.020, 1.768, 0.030), (-0.050, 1.742, 0.050), (-0.086, 1.670, 0.032), (-0.086, 1.595, 0.020), (-0.068, 1.553, 0.034)], [0.020, 0.024, 0.026, 0.026, 0.010]), 0.018)
        d = su(d, ell(p, (0, 1.625, -0.066), (0.088, 0.082, 0.054)), 0.03)
        d = su(d, S.chain(p, [(0.034, 1.764, 0.040), (0.004, 1.734, 0.078), (-0.036, 1.708, 0.074), (-0.062, 1.688, 0.056)], [0.013, 0.015, 0.013, 0.006]), 0.012)
        return d + 0.0016 * np.sin(np.arctan2(p[:, 0], p[:, 2] + 0.03) * 34 + 6 * noise(p, 16.0, 2))
    b.solid("Hair", "hair", hair, (-0.14, 1.52, -0.16), (0.14, 1.81, 0.12), 0.0026, axis=(1.0, 0.12, 0.5))
    m = rot(x=-24)

    def band(p):
        q = (p - S.V(0, 1.690, -0.016)) @ m
        r = np.sqrt((q[:, 0] / 1.0) ** 2 + (q[:, 2] / 1.12) ** 2 + (q[:, 1] * 0.25) ** 2)
        return np.maximum(np.abs(r - 0.0990) - 0.0050, np.abs(q[:, 1] - 0.040) - 0.0130)
    b.solid("Band", "accent", band, (-0.13, 1.66, -0.15), (0.13, 1.82, 0.13), 0.0026, axis=(0.2, 1.0, 0.0))
    b.suit()
    return b


def kaan():
    b = Bust(wide=1.05, jaw=1.22, corner=1.12, chin=0.004, chin_out=0.004, brow=1.25, nose=1.08, nose_w=1.18, hook=0.7, lips=0.95, smile=0.35, mouth=0.0250, eye_h=0.0086, slant=1, neck=1.22, shoulders=1.14, brow_t=1.45, brow_arch=0.12, brow_y=-0.002)
    b.build_head((-0.14, 0.0, 1.0))
    b.nose_line(-1)
    b.brows()
    b.lines(0.8)

    def hair(p):
        d = b.cap(p, 0.008, 1.700)
        for i, x in enumerate((-0.042, -0.018, 0.008, 0.034)):
            d = su(d, S.chain(p, [(x - 0.006, 1.738, -0.016), (x + 0.004, 1.764, 0.022), (x + 0.026, 1.752, 0.066)], [0.022, 0.019, 0.007]), 0.012)
        return d + 0.0014 * np.sin(p[:, 0] * 420 + 7 * noise(p, 18.0, 2))
    b.solid("Hair", "hair", hair, (-0.12, 1.58, -0.15), (0.12, 1.83, 0.11), 0.0026, axis=(1.0, 0.1, 0.3))

    def beard(p):
        q = mirror(p)
        d = b.skull(p) - 0.0075
        d = np.maximum(d, -b.skull(p) - 0.004)
        up = 1.592 + 0.62 * np.maximum(q[:, 0] - 0.030, 0) + 0.004 * noise(p, 90.0, 4)
        d = np.maximum(d, p[:, 1] - up)
        d = np.maximum(d, 0.006 - (p[:, 2] + 0.30 * (1.62 - p[:, 1])))
        mo = ell(q, (0, 1.5795, b.lip_z + 0.004), (0.0225, 0.0090, 0.014))
        d = ss(d, mo, 0.005)
        mu = cone(q, (0.004, 1.5915, b.lip_z + 0.0015), (0.0270, 1.5800, b.lip_z - 0.010), 0.0052, 0.0050)
        d = su(d, mu, 0.004)
        return d + 0.0012 * np.sin(p[:, 0] * 460 + 9 * noise(p, 30.0, 5))
    b.solid("Beard", "hair", beard, (-0.10, 1.52, -0.05), (0.10, 1.66, 0.12), 0.0021, axis=(1.0, 0.25, 0.2))
    b.suit()

    def scarf(p):
        q = (p - S.V(0, 1.494, -0.018)) @ rot(x=16)
        r = np.sqrt((q[:, 0] / 1.05) ** 2 + q[:, 2] ** 2)
        a = np.arctan2(q[:, 0], q[:, 2])
        d = np.sqrt((r - 0.080) ** 2 + (q[:, 1] * 0.62) ** 2) - (0.0195 + 0.0025 * np.sin(a * 9 + q[:, 1] * 160))
        d = su(d, cone(p, (0.012, 1.472, 0.066), (0.034, 1.396, 0.092), 0.0150, 0.0210), 0.012)
        return su(d, cone(p, (0.004, 1.472, 0.066), (-0.018, 1.416, 0.094), 0.0130, 0.0160), 0.010)
    b.solid("Scarf", "accent", scarf, (-0.14, 1.36, -0.13), (0.14, 1.555, 0.13), 0.0026, axis=(0.5, 1.0, 0.0))
    return b


def mira():
    b = Bust(jaw=0.98, corner=0.95, chin=0.0, cheek=1.10, nose=0.82, nose_w=1.25, lips=1.55, mouth=0.0245, smile=0.95, eye_h=0.0106, slant=6, neck=0.92, shoulders=0.95, brow_t=0.95, brow_arch=0.62, brow_y=0.002)
    b.build_head((0.18, 0.05, 1.0))
    b.nose_line(1)
    b.brows(raise_l=0.003)
    rs = np.random.default_rng(5)
    dots = [(math.sin(t) * math.sin(u), math.cos(t), math.sin(t) * math.cos(u)) for t, u in zip(np.arccos(1 - 1.62 * (np.arange(150) + 0.5) / 150), np.arange(150) * 2.39996)]

    def hair(p):
        d = b.cap(p, 0.018, 1.700)
        d = su(d, ell(p, (0, 1.724, -0.036), (0.122, 0.104, 0.112)), 0.03)
        d = ss(d, ell(p, (0, 1.612, 0.106), (0.074, 0.092, 0.090)), 0.012)
        return d
    c = np.array([0, 1.724, -0.036])

    def curls(p):
        d = hair(p)
        for x, y, z in dots:
            q = c + np.array([x * 0.116, y * 0.099, z * 0.106])
            if q[1] < 1.640 and q[2] > -0.01:
                continue
            if q[2] > 0.035 and q[1] < 1.700:
                continue
            d = np.minimum(d, ell(p, q, (0.0200, 0.0185, 0.0200)))
        return d
    b.solid("Hair", "hair", curls, (-0.16, 1.58, -0.18), (0.16, 1.87, 0.12), 0.0030, axis=(0.4, 1.0, 0.3))
    del rs
    # goggles pushed up into the hair
    tilt = rot(x=-34)
    for s in (-1, 1):
        at = np.array([s * 0.0360, 1.7290, 0.0880])

        def cup(p, at=at):
            q = (p - at.astype(np.float32)) @ tilt
            r = np.sqrt(q[:, 0] ** 2 + q[:, 1] ** 2)
            d = np.maximum(r - 0.0300, np.abs(q[:, 2]) - 0.0140) - 0.003
            return ss(d, np.maximum(r - 0.0220, 0.004 - q[:, 2]), 0.003)

        def lens(p, at=at):
            q = (p - at.astype(np.float32)) @ tilt
            return np.maximum(np.sqrt(q[:, 0] ** 2 + q[:, 1] ** 2) - 0.0225, np.abs(q[:, 2] - 0.0040) - 0.0025)
        lo, hi = at - 0.045, at + 0.045
        b.solid("Goggle", "accent", cup, lo, hi, 0.0022, axis=(0.3, 1.0, 0.0))
        b.solid("Lens", "glass", lens, lo, hi, 0.0022, axis=(1.0, 0.8, 0.0))
    b.stroke("Bridge", "key", [(-0.010, 1.735, 0.098), (0, 1.737, 0.102), (0.010, 1.735, 0.098)], 0.0060)
    for s in (-1, 1):
        b.stroke("GoggleStrap", "key", [(s * 0.066, 1.722, 0.076), (s * 0.104, 1.712, 0.034), (s * 0.128, 1.704, -0.030)], 0.0085)
    b.suit()
    return b


def teo():
    b = Bust(wide=0.94, tall=1.05, jaw=0.86, corner=0.86, chin=0.008, cheek=0.9, nose=1.35, nose_w=0.95, hook=0.35, lips=0.85, smile=0.9, mouth=0.0240, eye_h=0.0100, slant=-3, neck=0.88, ears=1.18, shoulders=0.94, brow_t=1.0, brow_arch=0.55, brow_y=0.004)
    b.build_head((0.10, 0.10, 1.0))
    b.nose_line(1)
    b.brows()
    b.freckles(16, 8)
    r = np.random.default_rng(3)
    balls = []
    for i in range(130):
        t, u = math.acos(1 - 1.30 * (i + 0.5) / 130), i * 2.39996
        q = np.array([0, 1.690, -0.020]) + np.array([math.sin(t) * math.sin(u) * 0.088, math.cos(t) * 0.092, math.sin(t) * math.cos(u) * 0.100])
        if q[2] > 0.030 and q[1] < 1.712:
            continue
        if q[1] < 1.640 and q[2] > -0.015:
            continue
        balls.append((q + r.normal(0, 0.004, 3), 0.0150 + 0.0085 * r.random()))

    def hair(p):
        d = b.cap(p, 0.008, 1.700)
        for q, s in balls:
            d = np.minimum(d, ell(p, q, (s, s * 0.9, s)))
        return d
    b.solid("Hair", "hair", hair, (-0.14, 1.58, -0.16), (0.14, 1.84, 0.12), 0.0028, axis=(0.5, 1.0, 0.4))
    b.suit()
    # a rolled map under the strap, a pencil behind the ear
    b.stroke("Map", "paper", [(0.120, 1.150, 0.112), (0.098, 1.320, 0.098), (0.082, 1.450, 0.072)], 0.0210, nu=20)
    b.stroke("MapTie", "accent", [(0.1010, 1.300, 0.0995), (0.0995, 1.312, 0.0985)], 0.0225, nu=20)
    b.stroke("Pencil", "accent", [(0.086, 1.668, -0.050), (0.090, 1.660, 0.010), (0.092, 1.652, 0.060)], 0.0040)
    b.stroke("PencilTip", "key", [(0.092, 1.652, 0.060), (0.0925, 1.650, 0.072)], 0.0040, [1.0, 0.1])
    return b


def asya():
    b = Bust(wide=0.97, jaw=0.92, corner=0.92, chin=0.0, cheek=1.12, nose=0.74, nose_w=0.98, lips=1.10, smile=0.65, mouth=0.0220, eye_h=0.0084, eye_w=0.0180, slant=8, neck=0.84, shoulders=0.88, brow_t=0.8, brow_arch=0.4, brow=0.8, brow_y=0.004)
    b.build_head((-0.16, -0.02, 1.0))
    b.nose_line(-1)
    b.brows()

    def hair(p):
        q = mirror(p)
        d = b.cap(p, 0.010, 1.704)
        d = su(d, S.chain(q, [(0.006, 1.776, 0.024), (0.046, 1.746, 0.054), (0.076, 1.690, 0.042), (0.085, 1.640, 0.004), (0.074, 1.600, -0.040)], [0.012, 0.017, 0.017, 0.016, 0.016]), 0.012)
        d = su(d, ell(p, (0, 1.612, -0.062), (0.074, 0.070, 0.044)), 0.03)
        d = ss(d, cone(p, (0, 1.790, 0.030), (0, 1.772, -0.060), 0.0035, 0.0035), 0.006)
        return d + 0.0010 * np.sin(np.arctan2(p[:, 0], p[:, 2] + 0.05) * 44 + 3 * noise(p, 10.0, 2))
    b.solid("Hair", "hair", hair, (-0.12, 1.52, -0.15), (0.12, 1.80, 0.11), 0.0026, axis=(1.0, 0.0, 0.7))
    path = S.catmull(np.array([(-0.052, 1.560, -0.070), (-0.092, 1.505, -0.026), (-0.108, 1.450, 0.058), (-0.106, 1.380, 0.100), (-0.100, 1.300, 0.112), (-0.094, 1.220, 0.114)]), 4)

    def braid(p):
        d = None
        for i in range(len(path) - 1):
            c = (path[i] + path[i + 1]) / 2
            ax = path[i + 1] - path[i]
            ax = ax / np.linalg.norm(ax)
            sd = np.cross(ax, np.array([0, 0.2, 1.0]))
            sd /= np.linalg.norm(sd)
            m = np.stack([sd, ax, np.cross(sd, ax)], 1).astype(np.float32)
            m = m @ rot(z=26 if i % 2 else -26)
            e = ell(p, c + sd * (0.0060 if i % 2 else -0.0060), (0.0195, 0.0140, 0.0150), m)
            d = e if d is None else su(d, e, 0.004)
        return d
    b.solid("Braid", "hair", braid, (-0.16, 1.16, -0.11), (-0.02, 1.60, 0.14), 0.0024, axis=(0.7, 0.7, 0.0))
    b.stroke("Tie", "accent", [(-0.104, 1.232, 0.114), (-0.082, 1.226, 0.116)], 0.0130)
    m = rot(y=52, x=-28, z=-24)

    def leaf(p):
        q = (p - S.V(0.094, 1.690, 0.018)) @ m
        w = 0.0190 * np.sqrt(np.clip(1 - ((q[:, 1] - 0.004) / 0.040) ** 2, 0, 1))
        return np.maximum(np.maximum(np.abs(q[:, 0]) - w, np.abs(q[:, 1] - 0.004) - 0.040), np.abs(q[:, 2] + 6.0 * q[:, 0] ** 2) - 0.0022)
    b.solid("Leaf", "leaf", leaf, (0.03, 1.62, -0.05), (0.16, 1.76, 0.09), 0.0020, axis=(0.6, 1.0, 0.2))
    b.suit()
    return b


def emir():
    b = Bust(wide=0.99, jaw=1.05, corner=1.02, chin=0.003, nose=0.95, nose_w=1.32, lips=1.45, mouth=0.0255, smile=1.05, eye_h=0.0102, slant=3, neck=1.05, ears=0.95, shoulders=1.05, brow_t=1.15, brow_arch=0.35, brow_y=0.002)
    b.build_head((-0.12, 0.08, 1.0))
    b.nose_line(-1)
    b.brows()

    def hair(p):
        d = b.cap(p, 0.0050, 1.706)
        top = ell(p, (0, 1.728, -0.018), (0.074, 0.054, 0.084))
        d = su(d, top, 0.012)
        d = ss(d, ell(p, (0, 1.602, 0.110), (0.068, 0.098, 0.090)), 0.004)
        return d + 0.0016 * noise(p, 170.0, 3)
    b.solid("Hair", "hair", hair, (-0.11, 1.58, -0.14), (0.11, 1.81, 0.10), 0.0022, axis=(0.3, 1.0, 0.2))

    def goatee(p):
        q = mirror(p)
        d = np.maximum(b.skull(p) - 0.0050, -b.skull(p) - 0.003)
        d = np.maximum(d, ell(q, (0, 1.556, 0.080), (0.0170, 0.0165, 0.040)))
        return d + 0.0010 * noise(p, 200.0, 3)
    b.solid("Goatee", "hair", goatee, (-0.04, 1.52, 0.03), (0.04, 1.59, 0.12), 0.0018, axis=(1.0, 0.2, 0.0))
    # the headset
    arc = [(0.094 * math.sin(a), 1.652 + 0.146 * math.cos(a), -0.014) for a in np.radians(np.linspace(-92, 92, 13))]
    b.stroke("Bow", "accent", arc, 0.0085)
    for s in (-1, 1):
        def cup(p, s=s):
            q = p - S.V(s * 0.0990, 1.6290, -0.0120)
            r = np.sqrt((q[:, 1] / 1.18) ** 2 + q[:, 2] ** 2)
            return np.maximum(r - 0.0310, np.abs(q[:, 0]) - 0.0115) - 0.0040

        def pad(p, s=s):
            q = p - S.V(s * 0.0860, 1.6290, -0.0120)
            r = np.sqrt((q[:, 1] / 1.18) ** 2 + q[:, 2] ** 2)
            return np.maximum(r - 0.0330, np.abs(q[:, 0]) - 0.0060) - 0.0040
        b.solid("Cup", "accent", cup, (s * 0.099 - 0.03, 1.575, -0.06), (s * 0.099 + 0.03, 1.685, 0.04), 0.0024, axis=(0.0, 1.0, 0.4))
        b.solid("Pad", "key", pad, (s * 0.086 - 0.03, 1.575, -0.06), (s * 0.086 + 0.03, 1.685, 0.04), 0.0024)
    b.stroke("Boom", "key", [(-0.108, 1.606, 0.010), (-0.092, 1.578, 0.070), (-0.052, 1.560, 0.108), (-0.032, 1.560, 0.114)], 0.0032)
    b.ball("Mic", "key", (-0.028, 1.561, 0.114), 0.0100, (1.3, 0.9, 0.9))
    b.suit()
    return b


def leyla():
    b = Bust(wide=0.97, jaw=0.90, corner=0.90, chin=0.004, nose=1.05, nose_w=0.95, hook=0.35, lips=1.30, smile=0.55, mouth=0.0225, eye_h=0.0112, eye_w=0.0178, slant=5, neck=0.84, shoulders=0.88, brow_t=1.05, brow_arch=0.62, brow_y=0.003)
    b.build_head((0.14, -0.04, 1.0))
    b.nose_line(1)
    b.brows()

    def hair(p):
        d = b.cap(p, 0.016, 1.702)
        rnd = np.random.default_rng(9)
        for s in (-1, 1):
            for i in range(7):
                t = i / 6.0
                x0, z0 = s * (0.030 + 0.052 * min(1.0, t * 1.8)), 0.034 - 0.105 * t
                w = 0.016
                pts = [(x0 * 0.8, 1.770 - 0.012 * t, z0 + 0.010), (s * (0.082 + 0.018 * math.sin(t * 5)), 1.690, z0 * 0.8 + 0.006), (s * (0.100 + w * math.sin(1.0 + i)), 1.600, z0 * 0.8 - 0.004),
                       (s * (0.094 + w * math.sin(3.0 + i)), 1.520, z0 * 0.7 + 0.016), (s * (0.112 + w * math.sin(5.0 + i)), 1.430, z0 * 0.7 + 0.036), (s * (0.098 + w * math.sin(6.6 + i)), 1.350 + 0.02 * rnd.random(), z0 * 0.6 + 0.062)]
                d = su(d, S.chain(p, pts, [0.018, 0.024, 0.025, 0.024, 0.021, 0.006], sub=4), 0.007)
        d = su(d, ell(p, (0, 1.560, -0.082), (0.098, 0.140, 0.052)), 0.02)
        return d
    b.solid("Hair", "hair", hair, (-0.18, 1.30, -0.17), (0.18, 1.82, 0.12), 0.0030, axis=(1.0, 0.25, 0.4))
    # round glasses
    for s in (-1, 1):
        cx, cy = s * 0.0345, 1.6370
        z = 0.0935
        b.stroke("Glasses", "accent", [(cx + 0.0262 * math.cos(a), cy + 0.0250 * math.sin(a), z - 0.30 * abs(cx + 0.0262 * math.cos(a)) + 0.006) for a in np.linspace(0, 2 * np.pi, 25)], 0.0021)
        b.stroke("Arm", "accent", [(s * 0.0605, 1.6420, 0.0800), (s * 0.0800, 1.6440, 0.0400), (s * 0.0860, 1.6420, -0.0080)], 0.0018)
    b.stroke("GlassBridge", "accent", [(-0.0088, 1.6420, 0.0970), (0.0, 1.6450, 0.0985), (0.0088, 1.6420, 0.0970)], 0.0020)
    b.suit()
    return b


def baran():
    b = Bust(wide=1.10, tall=0.98, jaw=1.30, corner=1.12, chin=0.002, cheek=1.25, brow=1.15, nose=1.12, nose_w=1.45, lips=0.9, smile=0.6, mouth=0.0240, eye_h=0.0084, slant=-4, neck=1.36, ears=1.12, shoulders=1.18, age=1.0, brow_t=1.7, brow_arch=0.30, brow_y=0.002)
    b.build_head((0.12, 0.04, 1.0))
    b.nose_line(1)
    b.brows()
    b.lines(1.1)

    def hair(p):
        q = mirror(p)
        d = ell(q, (0.070 * 1.10, 1.650, -0.034), (0.022, 0.044, 0.050))
        d = su(d, ell(p, (0, 1.640, -0.082), (0.080, 0.050, 0.040)), 0.03)
        d = np.maximum(d, -(b.skull(p) + 0.004))
        return d + 0.0014 * np.sin(p[:, 2] * 380 + 8 * noise(p, 20.0, 2))
    b.solid("Hair", "hair", hair, (-0.12, 1.57, -0.14), (0.12, 1.72, 0.04), 0.0024, axis=(0.2, 0.3, 1.0))

    def tash(p):
        q = mirror(p)
        z = b.lip_z
        d = S.chain(q, [(0.0, 1.5945, z + 0.0100), (0.0170, 1.5900, z + 0.0085), (0.0330, 1.5780, z - 0.0040), (0.0420, 1.5690, z - 0.0130)], [0.0095, 0.0108, 0.0085, 0.0030])
        return d + 0.0012 * np.sin(p[:, 0] * 430 + 5 * noise(p, 30.0, 4))
    b.solid("Moustache", "hair", tash, (-0.07, 1.54, 0.03), (0.07, 1.62, 0.13), 0.0018, axis=(1.0, 0.45, 0.0))
    # the lost glasses
    for s in (-1, 1):
        cx, cy, z = s * 0.0350, 1.7060, 0.0830
        b.stroke("Glasses", "accent", [(cx + 0.0270 * math.cos(a), cy + 0.0190 * math.sin(a), z - 0.34 * abs(cx + 0.0270 * math.cos(a)) - 0.55 * 0.0190 * math.sin(a) + 0.006) for a in np.linspace(0, 2 * np.pi, 25)], 0.0026)
        b.stroke("Arm", "accent", [(s * 0.0620, 1.7060, 0.0660), (s * 0.0860, 1.6960, 0.0200), (s * 0.0920, 1.6750, -0.0200)], 0.0022)
    b.stroke("GlassBridge", "accent", [(-0.0085, 1.7100, 0.0855), (0.0, 1.7125, 0.0870), (0.0085, 1.7100, 0.0855)], 0.0024)
    b.suit()
    return b


CREW = {"defne": defne, "kaan": kaan, "mira": mira, "teo": teo, "asya": asya, "emir": emir, "leyla": leyla, "baran": baran}


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for n in sys.argv[2:] or list(CREW):
        b = CREW[n]()
        arrays, meta = {}, {"gaze": list(map(float, b.gaze)), "parts": []}
        for i, p in enumerate(b.parts):
            arrays["v%03d" % i], arrays["f%03d" % i] = p["v"], p["f"]
            meta["parts"].append({"name": p["name"], "ink": p["ink"], "axis": list(map(float, p["axis"]))})
        np.savez(os.path.join(out, "crew_%s.npz" % n), **arrays)
        with open(os.path.join(out, "crew_%s.json" % n), "w") as f:
            json.dump(meta, f)
        print("BUST", n, sum(len(p["f"]) for p in b.parts), flush=True)


if __name__ == "__main__":
    main()
