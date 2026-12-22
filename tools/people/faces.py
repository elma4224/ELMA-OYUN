"""The heads of the people the player can be: the human base mesh (human.py)
shaped for each of them, skin painted here, brows, hair and beards sculpted as
locks. Metres; the eyes sit at the height EYES, the face looks toward +z.

    /opt/pyenv/bin/python tools/people/faces.py <human data> <folder> [name ...]
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import human as H  # noqa: E402
import sdf as S  # noqa: E402
from people import hexc, mix  # noqa: E402
from sdf import V, ell, noise, step01, su  # noqa: E402
from shapes import curve, smax  # noqa: E402

EYES = (0.0, 1.600, -0.004)                     # height of the eyes, middle of the skull (z)


def macro(sex, white=1.0, asian=0.0, black=0.0, old=0.0, muscle=0.5, weight=0.5, ideal=1.0):
    """The person before the details: origins, age and build."""
    def steps(x):
        return [(n, w) for n, w in (("min", max(0, 1 - 2 * x)), ("average", 1 - abs(2 * x - 1)), ("max", max(0, 2 * x - 1))) if w > 0]
    out = {}
    for age, w in (("young", 1 - old), ("old", old)):
        if w <= 0:
            continue
        for race, r in (("caucasian", white), ("asian", asian), ("african", black)):
            out["macrodetails/%s-%s-%s" % (race, sex, age)] = w * r
        for m, wm in steps(muscle):
            for g, wg in steps(weight):
                key = "%s-%s-%smuscle-%sweight" % (sex, age, m, g)
                out["macrodetails/universal-" + key] = w * wm * wg
                out["macrodetails/proportions/" + key + "-idealproportions"] = w * wm * wg * ideal
    return out


SMILE = "expression/units/caucasian/mouth-corner-puller"

PEOPLE = {
    # olive skin, dark hair in a low knot
    "deniz": dict(base=macro("female", 0.80, 0.08, 0.12, weight=0.46), scale=1.11, tone="c99272", lips="a9564c", iris="5d3d22", hair="knot", hair_col="35221a", lash=0.9, brow=0.56, brow_y=-0.0030, freckles=0, blush=0.7,
                  shape={"eyes/+eye-scale-incr": 0.65, "eyes/+eye-height2-incr": 0.60, "eyes/+eye-height1-incr": 0.35, "eyes/+eye-eyefold-up": 0.35, "eyes/+eye-corner1-up": 0.35, "nose/nose-scale-horiz-decr": 0.30, "nose/nose-hump-decr": 0.3, "nose/nose-point-up": 0.25,
                         "mouth/mouth-upperlip-volume-incr": 0.35, "mouth/mouth-lowerlip-volume-incr": 0.35, "mouth/mouth-angles-up": 0.5, SMILE: 0.30, "cheek/+cheek-bones-incr": 0.35, "chin/chin-width-decr": 0.25, "head/head-oval": 0.5}),
    # dark skin, short natural curls
    "asya": dict(base=macro("female", 0.10, 0.05, 0.85, weight=0.50), scale=1.11, tone="7b5240", lips="7d4440", iris="38231a", hair="coils", hair_col="1c1412", lash=0.9, brow=0.60, brow_y=-0.0030, freckles=0, blush=0.45,
                 shape={"eyes/+eye-scale-incr": 0.60, "eyes/+eye-height2-incr": 0.55, "eyes/+eye-height1-incr": 0.35, "eyes/+eye-eyefold-up": 0.35, "eyes/+eye-corner1-up": 0.45, "nose/nose-scale-horiz-decr": 0.25, "mouth/mouth-angles-up": 0.55, SMILE: 0.34, "cheek/+cheek-bones-incr": 0.5,
                        "chin/chin-width-decr": 0.15, "head/head-oval": 0.4}),
    # light brown skin, black swept hair
    "emre": dict(base=macro("male", 0.55, 0.40, 0.05, muscle=0.60, weight=0.47), scale=1.09, tone="c58d69", lips="a4604f", iris="3b271b", hair="swept", hair_col="211a18", lash=0.30, brow=0.80, brow_y=-0.0040, stubble=0.42, blush=0.5,
                 shape={"eyes/+eye-scale-incr": 0.65, "eyes/+eye-height2-incr": 0.80, "eyes/+eye-height1-incr": 0.50, "eyes/+eye-eyefold-up": 0.50, "nose/nose-scale-horiz-decr": 0.15, "mouth/mouth-angles-up": 0.45, SMILE: 0.26, "chin/chin-width-incr": 0.20, "chin/chin-jaw-drop-decr": 0.2,
                        "cheek/+cheek-bones-incr": 0.35, "head/head-oval": 0.25}),
    # fair skin, grey hair and beard
    "kemal": dict(base=macro("male", 1.0, 0.0, 0.0, old=0.16, muscle=0.58, weight=0.54), scale=1.09, tone="d3a083", lips="a9665a", iris="51707a", hair="combed", hair_col="4a372b", grey=0.34, beard="short", lash=0.25, brow=0.90, brow_y=-0.0040, blush=0.9,
                  shape={"eyes/+eye-scale-incr": 0.60, "eyes/+eye-height2-incr": 0.75, "eyes/+eye-height1-incr": 0.45, "eyes/+eye-eyefold-up": 0.45, "mouth/mouth-angles-up": 0.5, SMILE: 0.30, "head/head-square": 0.25, "nose/nose-volume-incr": 0.2}),
}


class Head:
    def __init__(self, base, who, level=3):
        self.who, self.o = who, dict(blush=0.6, stubble=0.0, freckles=0, beard="", brow=1.0, lash=0.5)
        self.o.update(PEOPLE[who])
        o = self.o
        self.parts = []
        v = base.shape({**o["base"], **o["shape"]})
        body = base.of("body")
        eye = v[np.unique(base.of("helper-l-eye"))]
        ey = (eye[:, 1].min() + eye[:, 1].max()) / 2
        b = v[np.unique(body)]
        b = b[b[:, 1] > ey - 0.05]
        zm = (b[:, 2].min() + b[b[:, 1] > ey + 0.03][:, 2].max()) / 2
        k = o["scale"]
        self.move = lambda p: ((np.asarray(p) - np.array([0, ey, zm])) * k + np.array(EYES)).astype(np.float32)
        v = self.move(v)
        # eyeballs
        eye = v[np.unique(base.of("helper-l-eye"))]
        lo, hi = eye.min(0), eye.max(0)
        self.eye_r = float((hi[0] - lo[0] + hi[1] - lo[1]) / 4)
        self.eye_c = np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2] + self.eye_r])
        self.lash_low, self.lash_up = v[np.unique(base.of("helper-l-eyelashes-1"))], v[np.unique(base.of("helper-l-eyelashes-2"))]
        # the head and the neck, as far as the collar hides
        sel = base.group == base.names["body"]
        sel &= (v[base.faces][:, :, 1] > EYES[1] - 0.205).all(1) & (np.abs(v[base.faces][:, :, 0]) < 0.105).all(1)
        f, uv = base.faces[sel], base.corner[sel]
        v, f, used = H.compact(v, f)
        self.first, self.first_f = used, f                      # the light mesh: the first points of the fine one
        for _ in range(level):
            v, f = H.subdivide(v, f)
            uv = H.split_corners(uv)
        self.base = base
        self.v, self.q, self.f = v, f, H.triangles(f)
        self.n = S.normals(v, self.f)
        self.masks(base, uv)
        self.scalp()

    def masks(self, base, uv):
        """Lips, lids and ears, from the pictures that belong to the base mesh."""
        from PIL import Image
        n = len(self.v)
        cnt = np.zeros(n, np.float32)
        np.add.at(cnt, self.q.ravel(), 1)
        self.m = {}
        for name in ("lips", "eyelids", "ears"):
            im = np.asarray(Image.open(os.path.join(base.folder, "textures", "mpfb_%s.jpg" % name)).convert("L"), np.float32) / 255
            h, w = im.shape
            x, y = uv[..., 0].ravel() * w - 0.5, (1 - uv[..., 1].ravel()) * h - 0.5
            x0, y0 = np.clip(np.floor(x).astype(int), 0, w - 2), np.clip(np.floor(y).astype(int), 0, h - 2)
            fx, fy = np.clip(x - x0, 0, 1), np.clip(y - y0, 0, 1)
            val = (im[y0, x0] * (1 - fx) + im[y0, x0 + 1] * fx) * (1 - fy) + (im[y0 + 1, x0] * (1 - fx) + im[y0 + 1, x0 + 1] * fx) * fy
            out = np.zeros(n, np.float32)
            np.add.at(out, self.q.ravel(), val.astype(np.float32))
            self.m[name] = out / np.maximum(cnt, 1)

    # --- places on the head --------------------------------------------------------------------

    def scalp(self):
        from scipy.spatial import cKDTree
        self.c = np.array([0.0, EYES[1] + 0.022, EYES[2]])
        self.tree = cKDTree(self.v)
        keep = (self.m["ears"] < 0.05) & ((self.v - self.c) * self.n).sum(1).__gt__(0)
        d = self.v[keep] - self.c
        r = np.linalg.norm(d, axis=1)
        self.dirs, self.rad = cKDTree(d / r[:, None]), r
        front = (self.m["lips"] > 0.5)
        self.mouth = self.v[front].mean(0)
        z = self.v[:, 2] - 100 * (np.abs(self.v[:, 0]) > 0.02)
        self.nose = self.v[np.argmax(z)]

    def skin(self, p):
        """Signed distance to the skin."""
        d, i = self.tree.query(p, workers=-1)
        s = ((p - self.v[i]) * self.n[i]).sum(1)
        return np.where(d < 0.004, s, np.sign(s) * d).astype(np.float32)

    def on(self, az, el, off=0.0):
        """The point `off` above the skin, seen from the middle of the skull:
        az 0 in front, + to the own left, el 90 on top (degrees)."""
        a, e = math.radians(az), math.radians(el)
        w = np.array([math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)])
        d, i = self.dirs.query(w, k=8)
        k = 1 / (d + 0.004) ** 2
        return self.c + w * (float((self.rad[i] * k).sum() / k.sum()) + off)

    def look(self, p):
        """(az, el) of points."""
        q = np.asarray(p) - self.c
        return np.degrees(np.arctan2(q[:, 0], q[:, 2])), np.degrees(np.arctan2(q[:, 1], np.hypot(q[:, 0], q[:, 2])))

    def arc(self, a, b, n=5, off=(0.004, 0.004), lift=0.0):
        """Points on the way over the skull from a to b (both az, el)."""
        def w(ae):
            x, y = math.radians(ae[0]), math.radians(ae[1])
            return np.array([math.sin(x) * math.cos(y), math.sin(y), math.cos(x) * math.cos(y)])
        p, q = w(a), w(b)
        om = math.acos(np.clip(p @ q, -1, 1))
        out = []
        for t in np.linspace(0, 1, n):
            d = (math.sin((1 - t) * om) * p + math.sin(t * om) * q) / max(math.sin(om), 1e-6)
            az, el = math.degrees(math.atan2(d[0], d[2])), math.degrees(math.asin(np.clip(d[1], -1, 1)))
            out.append(self.on(az, el, off[0] * (1 - t) + off[1] * t + lift * math.sin(math.pi * t)))
        return out

    def front(self, x, y):
        """Point of the face in front of (x, y), y measured from the eyes."""
        q = np.array([x, EYES[1] + y])
        k = self.n[:, 2] > 0.05
        w = self.v[k]
        d = np.hypot(w[:, 0] - q[0], w[:, 1] - q[1])
        i = np.argsort(d)[:12]
        z = w[i][:, 2]
        good = z > z.max() - 0.006
        g = 1 / (d[i][good] + 0.0004) ** 2
        return np.array([x, q[1], float((z[good] * g).sum() / g.sum())])

    # --- parts ---------------------------------------------------------------------------------

    def put(self, name, kind, v, f, col, rough=0.5, w="head"):
        self.parts.append(dict(name=name, kind=kind, slot="Fixed", v=np.asarray(v, np.float32), f=np.asarray(f, np.int32), col=np.clip(col, 0, 1).astype(np.float32), rough=rough, glow=0.0, w=w))

    def paint(self):
        o, v, n = self.o, self.v, self.n
        tone = hexc(o["tone"])
        red, deep = tone * V(1.02, 0.76, 0.70), tone * V(0.62, 0.45, 0.41)
        light = 1 - (1 - tone) * V(0.84, 0.88, 0.90)
        q = S.mirror(v)
        x, y = q[:, 0], v[:, 1] - EYES[1]
        front = step01(n[:, 2], -0.1, 0.35)
        c = np.broadcast_to(tone, v.shape).copy()
        # hollows a little deeper and redder, ridges a little lighter
        for steps, scale, a, b in ((6, 0.00022, 0.55, 0.20), (60, 0.0016, 0.40, 0.25)):
            cav = ((H.smooth(v, self.q, v, steps) - v) * n).sum(1) / scale
            c = mix(c, deep, np.clip(cav, 0, 1) * a)
            c = mix(c, light, np.clip(-cav, 0, 1) * b)
        nose = np.exp(-(((v - self.nose) / V(0.016, 0.012, 0.016)) ** 2).sum(1))
        cheek = np.exp(-(((x - 0.042) / 0.020) ** 2) - (((y + 0.036) / 0.016) ** 2)) * front
        chin = np.exp(-((x / 0.018) ** 2) - (((v[:, 1] - self.mouth[1] + 0.036) / 0.012) ** 2)) * front
        c = mix(c, red, np.clip((0.55 * cheek + 0.50 * nose + 0.25 * chin) * o["blush"] + 0.45 * self.m["ears"], 0, 1))
        brow = np.exp(-(((y - 0.052) / 0.020) ** 2)) * front
        c = mix(c, light, 0.22 * brow)
        # lids
        lid = step01(self.m["eyelids"], 0.15, 0.75)
        c = mix(c, mix(red, deep, 0.35), 0.30 * lid)
        # beard shadow
        hair = hexc(o["hair_col"])
        if o["stubble"] or o["beard"]:
            jaw = self.beard_zone(v)
            grain = step01(noise(v, 900.0, 7), 0.35, 0.75)
            much = o["stubble"] if not o["beard"] else 0.55
            c = mix(c, c * 0.72 + hair * 0.22, jaw * much * (0.45 + 0.85 * grain))
        # lips
        lip = step01(self.m["lips"], 0.35, 0.62)
        lc = hexc(o["lips"])
        up = v[:, 1] > self.mouth[1] + 0.0005
        lc = np.where(up[:, None], lc * 0.90, lc * 1.04)
        lines = 0.94 + 0.12 * noise(v * V(1, 0.15, 0.4), 700.0, 4)
        c = mix(c, lc * lines[:, None], lip * 0.80)
        # freckles
        if o["freckles"]:
            r = np.random.default_rng(o["freckles"])
            for _ in range(90):
                fx, fy, rad = r.normal(0, 0.026), -0.022 + r.normal(0, 0.009), 0.0007 + 0.0007 * r.random()
                c = mix(c, deep, np.exp(-(((v[:, 0] - fx) ** 2 + (y - fy) ** 2) / rad ** 2)) * front * 0.65)
        # what lies under the hair takes its colour
        line = self.hairline_d(v)
        c = mix(c, hair * 0.75, step01(line, 0.004, -0.006) * (1 - self.m["ears"]) * 0.9)
        # dark edge of the lids
        from scipy.spatial import cKDTree
        rim = np.vstack([self.lash_low, self.lash_up])
        ball = np.linalg.norm(rim - self.eye_c, axis=1)
        rim = S.catmull(rim[ball < np.percentile(ball, 45)][np.argsort(rim[ball < np.percentile(ball, 45)][:, 0])], 14)
        d = cKDTree(rim).query(q)[0]
        c = mix(c, deep * 0.55, np.exp(-((d / 0.0013) ** 2)) * (0.35 + 0.5 * o["lash"]) * (n[:, 2] > -0.3))
        c = c * (1 + 0.055 * (noise(v, 38.0, 2) - 0.5) + 0.075 * (noise(v, 210.0, 3) - 0.5) + 0.05 * (noise(v, 800.0, 5) - 0.5))[:, None]
        self.put("Face", "skin", v, self.f, c, rough=0.50)

    def eyes(self):
        o = self.o
        nu, nv = 80, 56
        u, t = np.meshgrid(np.linspace(0, 2 * np.pi, nu + 1), np.linspace(0, np.pi, nv + 1), indexing="ij")
        q = np.stack([np.sin(t) * np.sin(u), np.sin(t) * np.cos(u), np.cos(t)], -1).reshape(-1, 3).astype(np.float32)
        ang = np.arccos(np.clip(q[:, 2], -1, 1))
        iris, dark = hexc(o["iris"]), hexc("120d0b")
        R = 0.0070 * o["scale"] / self.eye_r
        c0 = np.broadcast_to(hexc("e4dcd2"), q.shape).copy()
        c0 = mix(c0, hexc("cfa898"), step01(ang, 0.75, 1.30) * 0.6)
        fib = 0.5 + 0.5 * np.sin(np.arctan2(q[:, 1], q[:, 0]) * 47 + 5 * noise(q, 7.0, 5))
        ir = mix(np.broadcast_to(iris, q.shape).copy(), np.minimum(iris * 2.0 + 0.05, 1), (0.20 + 0.55 * fib) * step01(ang, R * 0.45, R * 0.80) * step01(-q[:, 1], -0.30, 0.40))
        ir = mix(ir, iris * 0.28, step01(ang, R * 0.80, R * 1.0))
        c0 = mix(c0, ir, step01(ang, R + 0.03, R - 0.02))
        c0 = mix(c0, dark, step01(ang, R * 0.46, R * 0.38))
        c0 = c0 * (1 - 0.42 * step01(q[:, 1], 0.12, 0.42))[:, None]                          # the lid's shadow
        for at, size, much in (((0.17, 0.20, 0.95), 0.080, 0.95), ((-0.14, -0.20, 0.97), 0.045, 0.30)):
            w = np.array(at) / np.linalg.norm(at)
            c0 = mix(c0, hexc("f3eee6"), much * step01(np.arccos(np.clip(q @ w, -1, 1)), size, size * 0.6))
        r = self.eye_r * (1 + 0.075 * np.exp(-((ang / (R * 0.95)) ** 2)))
        i, j = np.meshgrid(np.arange(nu), np.arange(nv), indexing="ij")
        a = (i * (nv + 1) + j).ravel()
        f = np.vstack([np.stack([a, a + nv + 2, a + 1], 1), np.stack([a, a + nv + 1, a + nv + 2], 1)]).astype(np.int32)
        for s in (1, -1):
            g = S.rot(y=-1.0 * s)
            self.put("Eye_" + ("l" if s > 0 else "r"), "eye", (q * r[:, None]) @ g.T + self.eye_c * (s, 1, 1), f, c0, rough=0.06, w="eye_l" if s > 0 else "eye_r")

    def lashes(self):
        """A soft dark edge on the lids and pointed lashes, longer outside."""
        o = self.o
        for pts, up in ((self.lash_up, True), (self.lash_low, False)):
            d = np.linalg.norm(pts - self.eye_c, axis=1)
            order = np.argsort(pts[:, 0])
            p, d = pts[order], d[order]
            # the strip has a row near the lid and a row at the tips: split by place along the eye
            bins = np.linspace(p[0, 0], p[-1, 0], 12)
            root, tip = [], []
            for a, b in zip(bins, bins[1:]):
                k = (p[:, 0] >= a) & (p[:, 0] <= b)
                if k.sum() < 2:
                    continue
                g, h = p[k], d[k]
                root.append(g[np.argmin(h)])
                tip.append(g[np.argmax(h)])
            root, tip = S.catmull(np.array(root), 6), S.catmull(np.array(tip), 6)
            root = H_smooth(root, 6)
            tip = H_smooth(tip, 6)
            t = np.linspace(0, 1, len(root))
            for s in (1, -1):
                side = np.array([s, 1, 1])
                bone = ("lid_" if up else "low_") + ("l" if s > 0 else "r")
                if up:
                    self.tube("Lash", root * side, (0.00050 + 0.00045 * o["lash"]) * (1.0 if up else 0.55) * np.clip(np.minimum(t, 1 - t) * 6, 0.25, 1), hexc("15100e"), bone)
                if not up:
                    continue
                n = 19 if up else 9
                for i, u in enumerate(np.linspace(0.06, 0.985, n)):
                    j = min(int(u * (len(root) - 1)), len(root) - 1)
                    r0, r1 = root[j], tip[j]
                    out = (r1 - r0) * (0.55 + 0.55 * o["lash"]) * (1.0 if up else 0.42)
                    out = out * (0.60 + 0.55 * u) + np.array([0.0022, 0, -0.0004]) * (u - 0.35) * o["lash"]
                    mid = r0 + out * 0.55 + np.array([0, -0.0007 if up else 0.0004, 0.0004])
                    w = (0.00022 + 0.00014 * o["lash"]) * (1.0 if up else 0.42)
                    self.tube("Lash", np.array([r0, mid, r0 + out]) * side, [w * 1.5, w, w * 0.15], hexc("15100e"), bone, nu=5, sub=3)

    def tube(self, name, pts, rad, colour, w="head", nu=7, sub=1):
        q = np.hstack([np.asarray(pts, float), np.reshape(np.broadcast_to(rad, len(pts)), (-1, 1))])
        if sub > 1:
            q = S.catmull(q, sub)
        p, r = q[:, :3], np.maximum(q[:, 3], 2e-5)
        d = np.gradient(p, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-12
        x = np.cross(d, np.array([0.05, 0.1, 1.0]))
        x /= np.linalg.norm(x, axis=1, keepdims=True) + 1e-12
        y = np.cross(d, x)
        a = np.linspace(0, 2 * np.pi, nu, endpoint=False)
        v = (p[:, None] + (np.cos(a)[None, :, None] * x[:, None] + np.sin(a)[None, :, None] * y[:, None]) * r[:, None, None]).reshape(-1, 3)
        n = len(p)
        i, j = np.meshgrid(np.arange(n - 1), np.arange(nu), indexing="ij")
        a0, b0 = (i * nu + j).ravel(), (i * nu + (j + 1) % nu).ravel()
        f = np.vstack([np.stack([a0, b0, b0 + nu], 1), np.stack([a0, b0 + nu, a0 + nu], 1)])
        self.put(name, "rubber", v, f, np.broadcast_to(colour, v.shape), rough=0.6, w=w)

    def brows(self):
        """Short locks that lie on the brow, up inside and toward the temple outside."""
        o = self.o
        ex = self.eye_c[0]
        k = o["brow"]
        way = [(ex - 0.0168, 0.0163), (ex - 0.0060, 0.0190), (ex + 0.0070, 0.0207), (ex + 0.0170, 0.0184), (ex + 0.0245, 0.0136)]
        dy = o.get("brow_y", 0.0)
        L = Locks(self)
        n = 19
        line = S.catmull(np.array(way), 12)
        for i in range(n):
            t = i / (n - 1)
            j = int(t * (len(line) - 1) * 0.86)
            x, y = line[j]
            tx, ty = line[min(j + 9, len(line) - 1)] - line[max(j - 3, 0)]
            m = math.hypot(tx, ty)
            tx, ty = tx / m, ty / m
            lean = 0.9 * (1 - t) ** 2.2 - 0.12 * t                                    # how far the hairs stand up
            hx, hy = tx - ty * lean, ty + tx * lean
            m = math.hypot(hx, hy)
            hx, hy = hx / m, hy / m
            ln = 0.0074 + 0.0030 * math.sin(math.pi * t)
            thick = curve(np.array([t]), [(0, 0.80), (0.3, 1.0), (0.7, 0.85), (1, 0.45)])[0]
            for row in (-1, 0, 1):
                bx, by = x - ty * 0.0017 * k * row * thick, y + dy + tx * 0.0017 * k * row * thick - 0.0004
                pts = [self.front(bx + hx * ln * s, by + hy * ln * s) + np.array([0, 0, 0.0004 + 0.0008 * math.sin(math.pi * s)]) for s in (0, 0.35, 0.7, 1.0)]
                L.add(pts, np.array([0.0008, 0.0012, 0.0011, 0.0006]) * k * thick, np.array([0.0006, 0.0010, 0.0009, 0.0005]) * k, lines=1, tip=0.55)
        L.ready()
        q = np.concatenate([r[0] for r in L.rows])
        lo, hi = q.min(0) - 0.004, q.max(0) + 0.004
        v, f = S.mesh(lambda p: L(p, k=10, far=0.010), lo, hi, 0.00038)
        col = L.paint(v, hexc(o.get("brow_col", o["hair_col"])))
        self.put("Brow_l", "hair", v, f, col, rough=0.6, w="brow_l")
        self.put("Brow_r", "hair", v * V(-1, 1, 1), f[:, ::-1], col, rough=0.6, w="brow_r")

    # --- hair ----------------------------------------------------------------------------------

    LINES = {
        # where the hair begins: elevation for each side angle; the last value is the nape
        "knot": [(0, 37), (22, 37), (38, 33), (52, 24), (62, 10), (70, -4), (76, -9), (81, -7), (87, -3), (95, -4), (101, -12), (108, -24), (118, -34), (140, -41), (180, -43)],
        "coils": [(0, 38), (20, 38), (36, 35), (50, 26), (60, 12), (68, -2), (75, -13), (80, -11), (86, -4), (95, -4), (101, -12), (108, -24), (118, -33), (140, -39), (180, -41)],
        "swept": [(0, 38), (18, 38.5), (34, 37), (46, 28), (56, 12), (66, -4), (73, -20), (79, -21), (84, -10), (88, -4), (96, -4), (102, -13), (109, -25), (118, -34), (140, -40), (180, -42)],
        "combed": [(0, 40), (14, 41), (30, 45), (42, 40), (52, 22), (62, 2), (73, -20), (79, -21), (84, -10), (88, -4), (96, -4), (102, -13), (109, -25), (118, -34), (140, -40), (180, -42)],
    }

    def hairline(self, az):
        keys = self.LINES[self.o["hair"]]
        return np.interp(np.abs(az), [k[0] for k in keys], [k[1] for k in keys])

    def hairline_d(self, p):
        """How far below the hairline a point lies, in metres (< 0: hair)."""
        az, el = self.look(p)
        wobble = 2.4 * (noise(p, 85.0, 9) - 0.5)
        return ((self.hairline(az) + wobble - el) * math.radians(1) * 0.095).astype(np.float32)

    def cap(self, p, thick, soft=0.006):
        """Hair that lies on the skull; thick is a number or fn(az, el)."""
        d = self.skin(p)
        if callable(thick):
            thick = thick(*self.look(p))
        return smax(d - thick, self.hairline_d(p), soft)

    def hair(self):
        getattr(self, "hair_" + self.o["hair"])()

    def hair_solid(self, fn, L, h=0.0014, name="Hair", lo=(-0.125, -0.115, -0.155), hi=(0.125, 0.165, 0.135), tint=None):
        at = np.array([0, EYES[1], EYES[2]])
        v, f = S.mesh(fn, at + lo, at + hi, h)
        c = hexc(self.o["hair_col"])
        c = self.frost(v, L.paint(v, c) if L else tint(v, c))
        self.put(name, "hair", v, f, c, rough=0.50 if L else 0.78)

    def frost(self, v, c):
        """Grey that comes in at the temples and on the chin."""
        g = self.o.get("grey", 0.0)
        if not g:
            return c
        az, el = self.look(v)
        zone = np.maximum(step01(np.abs(az), 40, 75) * step01(el, 34, 2) * step01(np.abs(az), 165, 100) * step01(el, -46, -22), np.exp(-((v[:, 0] / 0.024) ** 2)) * step01(el, -44, -56))
        fine = noise(np.stack([az * 0.55, el * 0.55, v[:, 1] * 60], 1).astype(np.float32), 1.0, 8)
        return mix(c, hexc("a49d94"), np.clip(g * zone * (0.45 + 0.9 * fine), 0, 0.85))

    def brushed(self, p, period=2.0, lean=0.42, seed=3):
        """Fine strands of short hair, brushed back and down: -1..1."""
        az, el = self.look(p)
        az = np.abs(az)
        across = el + lean * np.minimum(az, 120) + 5.5 * (noise(p, 55.0, seed) - 0.5)
        back = step01(az, 118, 150)
        across = across * (1 - back) + back * (az * 0.9 + 4.0 * (noise(p, 60.0, seed + 1) - 0.5))
        big = np.sin(across * 2 * math.pi / (period * 3.3) + 6 * noise(p, 40.0, seed + 2))
        return (0.55 * np.sin(across * 2 * math.pi / period) + 0.45 * big).astype(np.float32)

    def edge(self, p, deep):
        """0 at the hairline, 1 from `deep` metres inside on."""
        return step01(-self.hairline_d(p), 0.0, deep)

    def hair_swept(self):
        """Short at the sides, long on top, swept to the own left and back."""
        L = Locks(self)
        n = 10
        for i in range(n):
            t = i / (n - 1)
            a = (-42 - 98 * t, 44 + 18 * math.sin(math.pi * min(t * 1.2, 1)))
            b = (50 + 92 * t, 32 + 6 * t)
            up = 0.014 - 0.006 * t
            j = 2.5 * math.sin(i * 2.4)
            L.add(self.arc(a, (b[0], b[1] + j), 6, (0.003, 0.0022), up), [0.012, 0.0180, 0.0195, 0.0185, 0.0165, 0.011], [0.006, 0.0090, 0.0095, 0.0085, 0.0070, 0.004], lines=5)
        for i, (a0, a1, up) in enumerate(((-36, -4, 0.013), (-22, 14, 0.018), (-8, 32, 0.0195), (8, 48, 0.0175), (22, 60, 0.013))):
            p = [self.on(a0, 38.5, 0.002), self.on(a0 + 2, 45, up * 0.75), self.on(a0 * 0.62 + a1 * 0.38, 57, up * 1.12), self.on(a1, 60, up * 0.9), self.on(a1 + 24, 50, 0.005)]
            L.add(p, [0.012, 0.0165, 0.0175, 0.0155, 0.009], [0.005, 0.0090, 0.0095, 0.0080, 0.004], lines=5)
        L.ready()

        def thick(az, el):
            return 0.0024 + 0.0050 * step01(el, 22, 46)

        def fn(p):
            e = self.edge(p, 0.012)
            side = self.cap(p, thick, 0.0025) + 0.0016 * (1 - e) - 0.00075 * e * self.brushed(p)
            return su(side, L(p), 0.0035)
        self.hair_solid(fn, L, 0.0011)

    def hair_combed(self):
        """Combed back in waves, a little thin at the temples."""
        L = Locks(self)
        for i, a0 in enumerate(np.linspace(-46, 46, 9)):
            side = math.sin(math.radians(a0))
            e0 = float(self.hairline(a0)) + 1.0
            b = (180 - 58 * side * 1.25, 24 - 10 * abs(side))
            up = 0.0125 - 0.0075 * abs(side) + 0.0012 * math.sin(i * 2.1)
            L.add(self.arc((a0, e0), b, 7, (0.003, 0.0015), up), [0.009, 0.0160, 0.0180, 0.0185, 0.0185, 0.017, 0.011], np.array([0.004, 0.0085, 0.0085, 0.0075, 0.0062, 0.0045, 0.0015]) * (1 - 0.25 * abs(side)), lines=5)
        L.ready()

        def thick(az, el):
            return 0.0034 + 0.0050 * step01(el, 14, 45)

        def fn(p):
            e = self.edge(p, 0.012)
            side = self.cap(p, thick, 0.0025) + 0.0020 * (1 - e) - 0.0010 * e * self.brushed(p, 2.4)
            return su(side, L(p), 0.0035)
        self.hair_solid(fn, L, 0.0011)

    def hair_knot(self):
        """Pulled back into a low knot, two loose strands beside the face."""
        L = Locks(self)
        ka, ke = 180, -6
        part = 9.0
        for s in (-1, 1):
            for i, a0 in enumerate(np.linspace(6, 98, 9)):
                az = s * a0 + (part if a0 < 40 else part * max(0, 1 - (a0 - 40) / 30))
                e0 = float(self.hairline(az)) + 0.5
                up = 0.0070 + 0.0045 * math.exp(-((a0 - 25) / 28) ** 2)
                w = 0.0150 if a0 < 70 else 0.0125
                L.add(self.arc((az, e0), (ka - s * 14, ke + 16 - 26 * (a0 / 98)), 7, (0.0015, 0.008), up), [0.008, w, w * 1.08, w * 1.05, w, w * 0.9, 0.009], [0.003, 0.0070, 0.0075, 0.0070, 0.0070, 0.0065, 0.004], lines=5)
            for i, a0 in enumerate((108, 120, 134, 148, 164)):
                L.add(self.arc((s * a0, float(self.hairline(a0)) + 1), (ka - s * 5, ke - 8), 5, (0.0015, 0.008), 0.003), [0.007, 0.0125, 0.0130, 0.0115, 0.008], [0.003, 0.0055, 0.0060, 0.0060, 0.004], lines=4)
            # hair combed over the temple; on one side a loose strand comes out of it
            L.add([self.on(part + s * 1, 41, 0.003), self.on(part * 0.6 + s * 22, 41, 0.0105), self.on(s * 48, 27, 0.0100), self.on(s * 72, 14, 0.0085), self.on(s * 102, 8, 0.0085), self.on(s * 140, 4, 0.0085)],
                  [0.008, 0.0150, 0.0150, 0.0135, 0.0125, 0.008], [0.003, 0.0070, 0.0070, 0.0060, 0.0055, 0.004], lines=5)
        for s, e in ((1, 1.0), (-1, 0.62)):
            L.add([self.on(part + s * 20, 41, 0.007), self.on(s * 50, 25, 0.0125), self.on(s * 61, 6, 0.0120), self.on(s * 66, -14, 0.0085), self.on(s * (66 - 3 * e), -14 - 20 * e, 0.0085), self.on(s * (62 - 6 * e), -14 - 36 * e, 0.0070)],
                  [0.005, 0.0075, 0.0068, 0.0060, 0.0048, 0.003], [0.003, 0.0042, 0.0040, 0.0036, 0.0030, 0.002], lines=3, tip=0.45)
            L.add([self.on(part + s * 24, 41, 0.006), self.on(s * 55, 22, 0.0115), self.on(s * 67, 4, 0.0100), self.on(s * 73, -12, 0.0075), self.on(s * 72, -14 - 13 * e, 0.0085)],
                  [0.004, 0.0062, 0.0055, 0.0042, 0.0025], [0.003, 0.0038, 0.0034, 0.0028, 0.002], lines=2, tip=0.5)
        # the knot: strands wound round its axis
        c = self.on(ka, ke, 0.0155)
        ax = (c - self.c) / np.linalg.norm(c - self.c)
        x = np.cross(np.array([0, 1.0, 0]), ax)
        x /= np.linalg.norm(x)
        y = np.cross(ax, x)
        for j in range(7):
            a0 = j * 2 * math.pi / 7
            pts = []
            for t in np.linspace(0, 1, 8):
                a = a0 + 2.9 * t
                r = 0.0285 * (1 - t) ** 0.6 + 0.003
                h = -0.014 + 0.027 * t ** 0.75
                pts.append(c + x * math.cos(a) * r + y * math.sin(a) * r * 0.94 + ax * h)
            L.add(pts, [0.009, 0.0125, 0.0130, 0.0125, 0.0115, 0.0100, 0.0080, 0.005], [0.006, 0.0090, 0.0095, 0.0090, 0.0085, 0.0075, 0.0060, 0.004], lines=4, about=c - ax * 0.012)
        L.ready()

        def fn(p):
            d = su(self.cap(p, 0.0045), L(p), 0.0040)
            q = p - V(*c)
            return su(d, np.sqrt((q * q).sum(1)) - 0.020, 0.006)
        self.hair_solid(fn, L, lo=(-0.125, -0.115, -0.170))

    def hair_coils(self):
        """Short natural curls: many small coils, higher on top, faded at the sides."""
        n = 2600
        i = np.arange(n) + 0.5
        el = np.degrees(np.arcsin(1 - 2 * i / n))
        az = (i * 137.50776) % 360 - 180
        rng = np.random.default_rng(5)
        az, el = az + rng.normal(0, 1.2, n), el + rng.normal(0, 1.2, n)
        keep = el > self.hairline(az) + 1.5
        top = step01(el, 8, 52)
        pts, rad = [], []
        for a, e, k in zip(az[keep], el[keep], top[keep]):
            rim = float(step01(np.array([e - self.hairline(a)]), 0.0, 13.0)[0])
            pts.append(self.on(a, e, 0.0016 + (0.0012 + 0.0160 * k) * rim))
            rad.append(0.0024 + 0.0030 * k * rim + 0.0008 * rng.random())
        from scipy.spatial import cKDTree
        pts, rad = np.array(pts, np.float32), np.array(rad, np.float32)
        tree = cKDTree(pts)
        axis = rng.normal(size=(len(pts), 3)).astype(np.float32)
        axis /= np.linalg.norm(axis, axis=1, keepdims=True)

        def coils(p):
            d, j = tree.query(p, k=5, workers=-1)
            out = None
            for k in range(5):
                rel = p - pts[j[:, k]]
                along = (rel * axis[j[:, k]]).sum(1)
                r = d[:, k].astype(np.float32) - rad[j[:, k]] - 0.00065 * np.cos(along / 0.00085)
                out = r if out is None else su(out, r, 0.0012)
            return out

        def thick(az_, el_):
            return 0.0010 + 0.0165 * step01(el_, 8, 52) * step01(el_ - self.hairline(az_), 0.0, 13.0)

        def tint(v, c):
            d, j = tree.query(v, workers=-1)
            deep = np.clip(d / rad[j], 0, 1.2)
            return (c * (0.62 + 0.62 * deep)[:, None] * (0.9 + 0.2 * np.random.default_rng(2).random(len(pts))[j])[:, None]).astype(np.float32)
        self.hair_solid(lambda p: su(self.cap(p, thick, 0.004), coils(p), 0.0010), None, 0.0011, tint=tint)

    # --- beard ---------------------------------------------------------------------------------

    def beard_zone(self, p):
        """1 where a beard grows."""
        az, el = self.look(p)
        a = np.abs(az)
        top = np.interp(a, [0, 8, 14, 20, 30, 45, 60, 72, 80, 88], [-33.5, -33.5, -34, -37, -41, -39, -30, -15, -6, -6])
        low = np.interp(a, [0, 25, 50, 70, 85], [-73, -71, -63, -52, -42])
        z = step01(el, top + 1.5, top - 2.0) * step01(el, low - 3, low + 5) * step01(a, 90, 80)
        lip = self.lips_near(p)
        return (z * step01(lip, 0.0010, 0.0035)).astype(np.float32)

    def lips_near(self, p):
        """How far from the lips, seen from the front: hair must not hang over them either."""
        from scipy.spatial import cKDTree
        if not hasattr(self, "_lip"):                             # points spread over the lips' faces: a smooth distance
            tri = self.v[self.f[self.m["lips"][self.f].mean(1) > 0.45]]
            n = 6
            k = [(i / n, j / n) for i in range(n + 1) for j in range(n + 1 - i)]
            self._lip = cKDTree(np.concatenate([tri[:, 0] * a + tri[:, 1] * b + tri[:, 2] * (1 - a - b) for a, b in k])[:, :2])
        last = getattr(self, "_lip_last", None)
        if last is None or last[0] is not p:
            last = self._lip_last = p, np.minimum(self._lip.query(p[:, :2], workers=-1, distance_upper_bound=0.012)[0], 0.012).astype(np.float32)
        return last[1]

    def beard(self):
        """A short, kept beard: strands that run down over the jaw, and a moustache of locks."""
        L = Locks(self)
        y = self.mouth[1] - EYES[1]
        for s in (-1, 1):
            for x0, y0, x1, y1, up in ((0.0015, 0.0150, 0.0150, 0.0090, 0.0030), (0.0050, 0.0170, 0.0215, 0.0065, 0.0034), (0.0095, 0.0172, 0.0275, 0.0010, 0.0036), (0.0140, 0.0165, 0.0315, -0.0060, 0.0034), (0.0185, 0.0150, 0.0340, -0.0135, 0.0030)):
                pts = [self.front(s * (x0 + (x1 - x0) * t), y + y0 + (y1 - y0) * t ** 1.3) + np.array([0, 0, 0.0004 + up * math.sin(math.pi * min(t + 0.12, 1.0))]) for t in (0, 0.3, 0.65, 1.0)]
                L.add(pts, [0.0022, 0.0038, 0.0036, 0.0018], [0.0014, 0.0027, 0.0026, 0.0014], lines=2, tip=0.45)
        L.ready()

        def strands(p):
            az, el = self.look(p)
            across = az * np.maximum(np.cos(np.radians(el)), 0.2) + 5.0 * (noise(p, 50.0, 21) - 0.5)
            clump = np.sin(across * 2 * math.pi / 8.5 + 4 * noise(p, 26.0, 22))
            return across, clump

        def fn(p):
            across, clump = strands(p)
            q = p.copy()
            _a, e0 = self.look(p)
            q[:, 1] += 0.0032 * clump * step01(e0, -46, -58) + 0.0007 * clump      # pointed lower edge
            zone = self.beard_zone(q) * step01(self.lips_near(p), 0.0012, 0.0040)
            az, el = self.look(p)
            full = 0.0034 + 0.0042 * step01(-el, 44, 66) * step01(np.abs(az), 62, 25)
            fine = np.sin(across * 2 * math.pi / 2.1 + 5 * noise(p, 45.0, 23))
            shell = self.skin(p) + 0.0012 - (0.0012 + full + 0.0007 * fine + 0.0007 * clump) * zone
            lip = self.lips_near(p)
            shell = np.where(lip < 0.0026, np.maximum(shell, 0.0010), shell)
            return su(shell, np.where(lip < 0.0012, 0.0015, L(p, far=0.022)), 0.0022)
        at = np.array([0, EYES[1], EYES[2]])
        v, f = S.mesh(fn, at + (-0.095, -0.150, -0.045), at + (0.095, 0.010, 0.125), 0.0010)
        across, clump = strands(v)
        c = hexc(self.o.get("beard_col", self.o["hair_col"]))
        fine = noise(np.stack([across * 0.9, v[:, 1] * 38, v[:, 2] * 10], 1).astype(np.float32), 1.0, 31)
        col = c * (0.86 + 0.26 * fine + 0.05 * clump)[:, None]
        col = self.frost(v, col)
        self.put("Beard", "hair", v, f, col, rough=0.62)

    def build(self):
        self.paint()
        self.eyes()
        self.lashes()
        self.brows()
        self.hair()
        if self.o["beard"]:
            self.beard()
        return self.parts


def for_game(head):
    """The head's parts for build_player.py --bake: light meshes, weights, bones
    and the shapes that shut the eyes."""
    BLINK = "expression/units/caucasian/eye-%s-closure"
    n0 = len(head.first)
    k = head.o["scale"]
    lids = {}
    for s, side in (("l", "left"), ("r", "right")):
        i, d = head.base.target(BLINK % side)
        move = np.zeros((len(head.base.base), 3), np.float32)
        move[i] = d
        lids["blink_" + s] = move[head.first] * k
    # how far the upper lid turns about the eye when it shuts
    i, d = head.base.target(BLINK % "left")
    v0 = head.v[:n0]
    m = lids["blink_l"]
    near = (np.linalg.norm(v0 - head.eye_c, axis=1) < head.eye_r * 1.25) & (m[:, 1] < -0.002)
    a0 = np.arctan2(v0[near, 1] - head.eye_c[1], v0[near, 2] - head.eye_c[2])
    a1 = np.arctan2(v0[near, 1] + m[near, 1] - head.eye_c[1], v0[near, 2] + m[near, 2] - head.eye_c[2])
    turn = float(np.degrees(np.percentile(a0 - a1, 90)))
    parts = []
    lash = {}
    for p in head.parts:
        q = dict(p)
        bone = p["w"] if p["w"][:3] in ("eye", "lid") else "head"
        if p["name"] == "Face":
            q["low_v"], q["low_f"], q["morph"] = v0, H.triangles(head.first_f), lids
        elif p["name"] == "Lash":
            if p["w"][:3] == "low":
                continue
            lash.setdefault(p["w"], []).append(p)
            continue
        elif p["name"][:4] == "Brow":
            q["low"] = 420
        elif p["name"][:4] == "Eye_":
            q["low"] = 620
        elif p["name"] == "Hair":
            q["low"] = 9000
        elif p["name"] == "Beard":
            q["low"] = 3600
        q["w"] = bone
        parts.append(q)
    for bone, some in lash.items():
        n = np.cumsum([0] + [len(p["v"]) for p in some])
        parts.append({**some[0], "name": "Lash_" + bone[-1], "w": bone, "low": 900, "v": np.concatenate([p["v"] for p in some]),
                      "f": np.concatenate([p["f"] + a for p, a in zip(some, n)]), "col": np.concatenate([p["col"] for p in some])})
    side = np.array([-1.0, 1.0, 1.0])
    joints = [["head", "", [0.0, 1.500, -0.024], None]]
    for s, e in (("l", head.eye_c), ("r", head.eye_c * side)):
        joints += [["eye_" + s, "head", [float(a) for a in e], None], ["lid_" + s, "head", [float(a) for a in e], None]]
    return parts, joints, turn


def store_game(out, name, head):
    import json
    parts, joints, turn = for_game(head)
    arrays, meta = {}, []
    for i, p in enumerate(parts):
        k = "p%03d_" % i
        arrays[k + "v"], arrays[k + "f"], arrays[k + "c"] = p["v"], p["f"], p["col"]
        arrays[k + "w"] = np.ones((len(p["v"]), 1), np.float32)
        if "low_v" in p:
            arrays[k + "low_v"], arrays[k + "low_f"] = p["low_v"], p["low_f"]
            for n, d in p["morph"].items():
                arrays[k + "m_" + n] = d
        meta.append({**{q: p[q] for q in ("name", "kind", "slot", "rough", "glow")}, "bones": [p["w"]], "twin": False, "low": p.get("low", 0), "morph": list(p.get("morph", {}))})
    np.savez(os.path.join(out, name + ".npz"), **arrays)
    with open(os.path.join(out, name + ".json"), "w") as f:
        json.dump({"parts": meta, "joints": joints, "lid": turn}, f)
    return turn


def H_smooth(p, steps):
    q = np.array(p, float)
    for _ in range(steps):
        q[1:-1] = 0.5 * q[1:-1] + 0.25 * (q[:-2] + q[2:])
    return q


class Locks:
    """Hair as flat, pointed locks. add() takes points, half widths and half
    thicknesses along a lock; it lies flat toward the middle of the skull, or
    toward `about`."""

    def __init__(self, head):
        self.c, self.rows = head.c, []

    def add(self, pts, wide, thick, lines=3, tip=0.25, about=None):
        pts = np.asarray(pts, float)
        n = len(pts)
        t = np.linspace(0, 1, n)
        way = S.catmull(pts, 10)
        ln = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])
        step = min(0.0020, ln[-1] / 8)
        m = max(8, int(ln[-1] / step))
        at = np.linspace(0, ln[-1], m)
        q = np.stack([np.interp(at, ln, way[:, i]) for i in range(3)], 1)
        u = at / ln[-1]
        d = np.gradient(q, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        out = q - (self.c if about is None else about)
        out -= d * (out * d).sum(1, keepdims=True)
        out /= np.linalg.norm(out, axis=1, keepdims=True)
        side = np.cross(d, out)
        end = np.clip((1 - u) / tip, 0.0, 1.0)
        w = curve(u, list(zip(t, np.broadcast_to(wide, n)))) * np.sqrt(np.clip(u / 0.10, 0.10, 1)) * end ** 0.62 + 0.0004
        h = curve(u, list(zip(t, np.broadcast_to(thick, n)))) * end ** 0.45 + 0.0004
        self.rows.append((q, d, side, out, w, h, np.full(m, float(lines)), np.full(m, len(self.rows) * 1.7), np.full(m, len(self.rows)), u))

    def ready(self):
        from scipy.spatial import cKDTree
        self.a = [np.concatenate([r[i] for r in self.rows]).astype(np.float32) for i in range(10)]
        self.tree = cKDTree(self.a[0])
        self.shade = np.random.default_rng(len(self.rows)).normal(0, 1, len(self.rows)).astype(np.float32)
        return self

    def _dist(self, p, i, rows):
        q, d, side, out, w, h, lines, ph = self.a[:8]
        rel = p[rows] - q[i]
        al = (rel * d[i]).sum(1)
        al = np.sign(al) * np.maximum(np.abs(al) - 0.0011, 0)
        x, y = (rel * side[i]).sum(1), (rel * out[i]).sum(1)
        wi, hi = w[i], h[i]
        ang = x / wi
        crest = hi * (0.88 + 0.12 * np.cos(np.clip(ang, -1, 1) * math.pi * lines[i] + ph[i]))
        e = np.sqrt((x / wi) ** 2 + (y / crest) ** 2 + 1e-9)
        dist = np.where(e > 1, (e - 1) * np.sqrt(x * x + y * y + 1e-12) / e, (e - 1) * np.minimum(wi, crest))
        return np.sqrt(np.maximum(dist, 0) ** 2 + al * al) + np.minimum(dist, 0), ang

    def __call__(self, p, k=16, far=0.036):
        best = np.full(len(p), far, np.float32)
        near, idx = self.tree.query(p, k=k, distance_upper_bound=far, workers=-1)
        rows, cols = np.nonzero(np.isfinite(near))
        if len(rows):
            dist, _ = self._dist(p, idx[rows, cols], rows)
            np.minimum.at(best, rows, dist.astype(np.float32))
        return best

    def paint(self, v, colour):
        """Every lock its own shade, darker at the root, thin strands along it."""
        near, idx = self.tree.query(v, k=8, workers=-1)
        rows = np.repeat(np.arange(len(v)), 8)
        d, ang = self._dist(v, idx.ravel(), rows)
        j = d.reshape(-1, 8).argmin(1)
        i = idx[np.arange(len(v)), j]
        x = ang.reshape(-1, 8)[np.arange(len(v)), j]
        lock, u = self.a[8][i].astype(int), self.a[9][i]
        strand = noise(np.stack([x * 9 + lock * 3.1, u * 1.6, lock * 7.7], 1).astype(np.float32), 1.0, 4)
        k = (1 + 0.075 * self.shade[lock]) * (0.80 + 0.26 * step01(u, 0.0, 0.35)) * (0.80 + 0.42 * strand)
        c = np.asarray(colour, np.float32) * k[:, None]
        return mix(c, c * V(1.16, 1.0, 0.86), step01(strand, 0.45, 0.75))


def main():
    import time

    import player
    base = H.Human(sys.argv[1])
    out = sys.argv[2]
    os.makedirs(out, exist_ok=True)
    for who in [a for a in sys.argv[3:] if a[0] != "-"] or list(PEOPLE):
        t = time.time()
        h = Head(base, who)
        h.build()
        if "--game" in sys.argv:
            print("LID", who, "%.1f degrees" % store_game(out, "head_" + who, h), len(h.first_f), "quads")
        else:
            player.store(out, "head_" + who, h.parts)
        print("HEAD", who, sum(len(p["f"]) for p in h.parts), "%.0f s" % (time.time() - t), flush=True)


if __name__ == "__main__":
    main()
