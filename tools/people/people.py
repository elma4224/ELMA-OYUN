"""The three people of Zuva (docs/oyun-plani.md, answers 9, 16, 17): Ziravi the
traveller (tall, long neck, swept-back head), Ubzum the stone master (broad,
heavy brow, a beard of soft barbels) and Zaleya the word keeper (small, very
large eyes, a crown of petals). Plain purple skin, woven clothes, nothing
mechanical.

Every person is a function returning
    {"joints": {bone: (parent, position)}, "parts": [part, ...], "height": m}
and a part is
    {"name", "v", "f", "col" (N, 3 sRGB) or "uv" + "art", "rough", "kind",
     "w": {bone: (N,) weights}, "low": how many triangles it may keep}
"kind": skin, cloth, eye, brass, stone. Coordinates: Godot axes, the person
looks toward +z, feet at y = 0.
"""

import math

import numpy as np

import sdf as S
from sdf import cone, ell, mirror, noise, rot, spots, ss, step01, su

H = 0.0042           # voxel of heads and hands


def hexc(s):
    return np.array([int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


def mix(a, b, t):
    t = np.asarray(t, np.float32)
    if t.ndim == 1:
        t = t[:, None]
    return a * (1 - t) + b * t


def part(name, kind, v, f, low, w, col=None, uv=None, art=None, rough=0.6, side=None):
    return {"name": name, "kind": kind, "v": v, "f": f, "low": low, "w": w, "col": col, "uv": uv, "art": art, "rough": rough, "side": side}


def solid(name, kind, fn, lo, hi, low, w, col, h=H, rough=0.6):
    """Meshes a distance function and colours it: col(p, n) -> (N, 3)."""
    v, f = S.mesh(fn, lo, hi, h)
    n = S.normals(v, f)
    return part(name, kind, v, f, low, w(v), col=np.clip(col(v, n), 0, 1), rough=rough)


def ball(name, kind, c, r, low, w, col, squash=(1, 1, 1), nu=40, nv=26, rough=0.1, m=None):
    u, t = np.meshgrid(np.linspace(0, 2 * np.pi, nu + 1), np.linspace(0, np.pi, nv + 1), indexing="ij")
    q = np.stack([np.sin(t) * np.sin(u), np.cos(t), np.sin(t) * np.cos(u)], -1).reshape(-1, 3)
    d = q.copy()
    q = q * np.array(squash) * r
    if m is not None:
        q = q @ np.asarray(m).T
    v = (q + np.array(c)).astype(np.float32)
    i, j = np.meshgrid(np.arange(nu), np.arange(nv), indexing="ij")
    a = (i * (nv + 1) + j).ravel()
    b, cc, e = a + nv + 1, a + nv + 2, a + 1
    f = np.vstack([np.stack([a, e, cc], 1), np.stack([a, cc, b], 1)]).astype(np.int32)
    return part(name, kind, v, f, low, w(v), col=np.clip(col(d.astype(np.float32), v), 0, 1), rough=rough)


def tube(name, kind, pts, rads, low, w, col, nu=14, sub=6, rough=0.6, closed=False):
    """Round cord through points."""
    path = S.catmull(np.hstack([np.asarray(pts, float), np.reshape(np.broadcast_to(rads, len(pts)), (-1, 1))]), sub)
    if closed:
        path[-1] = path[0]
    p, r = path[:, :3], path[:, 3]
    d = np.gradient(p, axis=0)
    if closed:
        d[0] = d[-1] = p[1] - p[-2]
    d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
    ref = np.array([0.0, 1.0, 0.0]) if np.abs(d[:, 1]).mean() < 0.8 else np.array([1.0, 0.0, 0.0])
    x = np.cross(d, ref)
    x /= np.linalg.norm(x, axis=1, keepdims=True) + 1e-9
    y = np.cross(d, x)
    a = np.linspace(0, 2 * np.pi, nu + 1)
    v = (p[None] + (np.cos(a)[:, None, None] * x[None] + np.sin(a)[:, None, None] * y[None]) * r[None, :, None]).reshape(-1, 3).astype(np.float32)
    nv = len(p) - 1
    i, j = np.meshgrid(np.arange(nu), np.arange(nv), indexing="ij")
    q = (i * (nv + 1) + j).ravel()
    b, c, e = q + nv + 1, q + nv + 2, q + 1
    f = np.vstack([np.stack([q, e, c], 1), np.stack([q, c, b], 1)]).astype(np.int32)
    caps = []
    for end, flip in ((0, False), (nv, True)):
        if closed:
            break
        k = len(v) + len(caps) // max(1, nu) * 0
        v = np.vstack([v, p[end][None].astype(np.float32)])
        ci = len(v) - 1
        for s in range(nu):
            t = (s * (nv + 1) + end, (s + 1) * (nv + 1) + end)
            caps.append((ci, t[1], t[0]) if flip else (ci, t[0], t[1]))
    if caps:
        f = np.vstack([f, np.array(caps, np.int32)])
    c0 = col(v, None) if callable(col) else np.broadcast_to(col, (len(v), 3)).astype(np.float32)
    return part(name, kind, v, f, low, w(v), col=c0, rough=rough)


# --- weights ------------------------------------------------------------------------------------

def only(bone):
    return lambda v: {bone: np.ones(len(v), np.float32)}


def ladder(steps):
    """Weights by height: [(bone, y), ...] from low to high; between two
    heights the weight slides from one bone to the next."""
    def fn(v):
        y = v[:, 1]
        out = {}
        for i, (b, at) in enumerate(steps):
            w = np.ones(len(v), np.float32)
            if i > 0:
                w = w * step01(y, steps[i - 1][1], at)
            if i < len(steps) - 1:
                w = w * (1 - step01(y, at, steps[i + 1][1]))
            out[b] = out.get(b, 0) + w
        t = sum(out.values()) + 1e-9
        return {b: w / t for b, w in out.items()}
    return fn


def along(a, b, c, bones, soft=0.09):
    """Weights of an arm: bones (upper, fore, hand) with joints a (shoulder),
    b (elbow), c (wrist)."""
    a, b, c = (np.array(q, np.float32) for q in (a, b, c))

    def fn(v):
        n1 = (b - a) / np.linalg.norm(b - a) + (c - b) / np.linalg.norm(c - b)
        n1 /= np.linalg.norm(n1)
        n2 = (c - b) / np.linalg.norm(c - b)
        t1 = step01((v - b) @ n1, -soft / 2, soft / 2)
        t2 = step01((v - c) @ n2, -soft / 3, soft / 3)
        out = {}
        for q, w in zip(bones, (1 - t1, t1 * (1 - t2), t1 * t2)):
            out[q] = out.get(q, 0) + w
        return out
    return fn


def robe_weights(steps, hip, hems=("hem_f", "hem_b", "hem_l", "hem_r"), much=1.0):
    """Like ladder() above the hip; below it the four hem bones take over by
    the side of the body the cloth hangs on."""
    base = ladder(steps)

    def fn(v):
        w = base(v)
        t = (1 - step01(v[:, 1], 0.05, hip)) * much
        a = np.arctan2(v[:, 0], v[:, 2])
        k = {hems[0]: np.maximum(0, np.cos(a)) ** 1.5, hems[1]: np.maximum(0, -np.cos(a)) ** 1.5,
             hems[3]: np.maximum(0, np.sin(a)) ** 1.5, hems[2]: np.maximum(0, -np.sin(a)) ** 1.5}
        s = sum(k.values()) + 1e-9
        out = {b: q * (1 - t) for b, q in w.items()}
        for b, q in k.items():
            out[b] = out.get(b, 0) + q / s * t
        return out
    return fn


def flip(p, bones=True):
    """The same part on the other side of the body."""
    q = dict(p)
    q["name"] = p["name"].replace("_l", "_r") if p["name"].endswith("_l") else p["name"] + "_r"
    q["v"] = p["v"] * np.array([-1, 1, 1], np.float32)
    q["f"] = p["f"][:, ::-1].copy()
    if "low_v" in p:
        q["low_v"] = p["low_v"] * np.array([-1, 1, 1], np.float32)
        q["low_f"] = p["low_f"][:, ::-1].copy()
    q["w"] = {(b[:-2] + "_r" if b.endswith("_l") else b): w for b, w in p["w"].items()} if bones else p["w"]
    return q


# --- shared anatomy --------------------------------------------------------------------------------

def hand(p, wrist, m, palm, fingers, k=0.012):
    """A soft hand at `wrist`; m turns hand space (fingers toward -y, palm
    toward +z, thumb toward +x) into body space. fingers: [base, mid, tip, r]."""
    q = (p - np.array(wrist, np.float32)) @ m
    d = ell(q, (0, -palm[1] * 0.75, 0), palm)
    d = su(d, cone(q, (0, 0.02, 0), (0, -palm[1] * 0.6, 0), palm[2] * 1.15, palm[2] * 1.05), 0.03)
    for base, mid, tip, r in fingers:
        path = S.catmull(np.array([list(base) + [r * 1.08], list(mid) + [r * 0.92], list(tip) + [r * 0.80]]), 4)
        f = None
        for i in range(len(path) - 1):
            c = cone(q, path[i, :3], path[i + 1, :3], path[i, 3], path[i + 1, 3])
            f = c if f is None else np.minimum(f, c)
        f = su(f, ell(q, tip, (r * 1.0, r * 1.15, r * 0.95)), r * 0.8)
        d = su(d, f, k)
    return d


def front(fn, x, y, z0=0.35):
    """Where the skin lies in front of (x, y): marches in from z0."""
    z = z0
    for _ in range(80):
        d = float(fn(np.array([[x, y, z]], np.float32))[0])
        z -= max(d * 0.7, 0.0002)
        if d < 0.0002:
            break
    return np.array([x, y, z], np.float32)


class Eye:
    """An eye set into the skin: c on the surface, turned out by yaw, its long
    axis tilted by roll (+ = outer corner up), opening w x h (half sizes)."""

    def __init__(self, c, yaw, roll, w, h, r, sink=0.004):
        self.c, self.yaw, self.w, self.h, self.r = np.asarray(c, np.float32), yaw, w, h, r
        self.m = rot(y=yaw, z=roll)
        self.n = rot(y=yaw)[:, 2]
        self.ball = self.c - self.n * (r + sink)

    def cut(self, d, q, rim=0.0055, soft=0.006):
        """Raises the lids round the opening and opens it down to the eyeball."""
        shell = np.sqrt(((q - self.ball) ** 2).sum(1)) - (self.r + rim)          # the lids hug the eyeball
        shell = np.maximum(shell, ell(q, self.c, (self.w * 1.34 + rim, self.h * 1.42 + rim, self.r * 1.2), self.m))
        d = su(d, shell, 0.012)
        return ss(d, ell(q, self.c + self.n * 0.010, (self.w, self.h, self.r * 0.95), self.m), soft)

    def edge(self, q):
        return ell(q, self.c, (self.w, self.h, self.r * 0.95), self.m)

    def place(self, side):
        s = -1 if side == "l" else 1
        return tuple(self.ball * np.array([s, 1, 1])), rot(y=self.yaw * s)


def eye_colour(iris, deep="1d1526", ring="d9c7f2"):
    """Dark glossy eye: a wide pupil melting into the iris, a thin pale ring."""
    i, d, r = hexc(iris), hexc(deep), hexc(ring)

    def fn(q, v):
        z = np.clip(q[:, 2], -1, 1)
        a = np.arccos(z)
        c = mix(d, i, step01(a, 0.34, 0.78))
        fib = 0.5 + 0.5 * np.sin(np.arctan2(q[:, 1], q[:, 0]) * 34 + 3 * noise(q, 6.0, 5))
        c = mix(c, c * 0.72, (fib * step01(a, 0.4, 0.6) * (1 - step01(a, 0.85, 1.0)))[:, None])
        c = mix(c, r, (np.exp(-((a - 0.93) / 0.055) ** 2) * 0.55)[:, None])
        c = mix(c, d, step01(a, 0.98, 1.12))
        # the lamps of the room, always in the same corner of the eye
        for at, size, much in (((-0.34, 0.42, 0.84), 0.115, 0.92), ((0.30, -0.28, 0.91), 0.06, 0.35)):
            w = np.array(at) / np.linalg.norm(at)
            c = mix(c, hexc("f6eefc"), much * step01(np.arccos(np.clip(q @ w, -1, 1)), size, size * 0.55))
        return c
    return fn


def lid(name, c, r, skin, m=None, low=240):
    """The eyelid: a cap over the front of the eyeball, modelled closed. The
    game turns it up and over, into the head, while the eye is open (bone
    lid_l / lid_r)."""
    nu, nv = 40, 16
    u, t = np.meshgrid(np.linspace(0, 2 * np.pi, nu + 1), np.linspace(0, 1.62, nv + 1), indexing="ij")
    q = np.stack([np.sin(t) * np.sin(u), np.sin(t) * np.cos(u), np.cos(t)], -1).reshape(-1, 3).astype(np.float32)
    v = q * r
    if m is not None:
        v = v @ np.asarray(m).T
    v = (v + np.array(c)).astype(np.float32)
    i, j = np.meshgrid(np.arange(nu), np.arange(nv), indexing="ij")
    a = (i * (nv + 1) + j).ravel()
    b, cc, e = a + nv + 1, a + nv + 2, a + 1
    f = np.vstack([np.stack([a, e, cc], 1), np.stack([a, cc, b], 1)]).astype(np.int32)[:, ::-1]
    col = mix(np.broadcast_to(skin, v.shape).copy(), skin * 0.62, np.exp(-((q[:, 1] + 0.30) / 0.05) ** 2) * 0.8)
    return part(name, "skin", v, f, low, only("lid_l" if name.endswith("_l") else "lid_r")(v), col=np.clip(col, 0, 1).astype(np.float32), rough=0.55)


# --- Ziravi (Zib) -----------------------------------------------------------------------------------

def ziravi():
    base, pale, deep = hexc("8b6cc2"), hexc("b79fe0"), hexc("66499c")
    J = {"root": (None, (0, 0, 0)), "hips": ("root", (0, 0.98, 0)), "chest": ("hips", (0, 1.24, 0)), "neck": ("chest", (0, 1.46, -0.01)),
         "head": ("neck", (0, 1.70, -0.005)), "jaw": ("head", (0, 1.735, 0.02)), "lid_l": ("head", (-0.047, 1.778, 0.062)), "lid_r": ("head", (0.047, 1.778, 0.062)),
         "arm_l": ("chest", (-0.165, 1.385, 0)), "fore_l": ("arm_l", (-0.245, 1.115, -0.015)), "hand_l": ("fore_l", (-0.205, 0.905, 0.170)),
         "arm_r": ("chest", (0.165, 1.385, 0)), "fore_r": ("arm_r", (0.245, 1.115, -0.015)), "hand_r": ("fore_r", (0.205, 0.905, 0.170)),
         "hem_f": ("root", (0, 0.55, 0.12)), "hem_b": ("root", (0, 0.55, -0.12)), "hem_l": ("root", (-0.14, 0.55, 0)), "hem_r": ("root", (0.14, 0.55, 0))}

    def skull(p):
        q = mirror(p)
        d = ell(p, (0, 1.790, -0.015), (0.086, 0.098, 0.118))
        # the skull runs back and up into a long soft crest
        d = su(d, S.chain(p, [(0, 1.82, -0.03), (0, 1.875, -0.12), (0, 1.915, -0.215), (0, 1.930, -0.300)], [0.078, 0.064, 0.044, 0.018], sub=4), 0.05)
        for s in (-1, 1):                                    # two shallow furrows along the crest
            d = ss(d, S.chain(p, [(s * 0.030, 1.897, 0.015), (s * 0.042, 1.934, -0.10), (s * 0.028, 1.952, -0.20), (s * 0.010, 1.948, -0.27)], [0.004, 0.011, 0.008, 0.002], sub=4), 0.026)
        # narrow face and chin
        d = su(d, cone(p, (0, 1.755, 0.040), (0, 1.672, 0.070), 0.060, 0.029), 0.045)
        d = su(d, ell(q, (0.050, 1.742, 0.058), (0.030, 0.022, 0.030)), 0.03)
        # temples wide enough for the long eyes, and a brow that runs into the crest
        d = su(d, ell(q, (0.050, 1.782, 0.030), (0.036, 0.034, 0.052)), 0.030)
        d = su(d, S.chain(q, [(0.010, 1.806, 0.100), (0.048, 1.822, 0.082), (0.076, 1.832, 0.036), (0.074, 1.850, -0.030)], [0.010, 0.010, 0.008, 0.003], sub=4), 0.026)
        # nose: a low ridge ending in two slits
        return su(d, cone(p, (0, 1.796, 0.098), (0, 1.730, 0.113), 0.008, 0.0100), 0.026)
    eye = Eye(front(skull, 0.0475, 1.776), 27, 17, 0.0365, 0.0190, 0.0345, sink=0.001)

    def head(p):
        q = mirror(p)
        d = eye.cut(skull(p), q)
        d = ss(d, ell(q, (0.0085, 1.722, 0.128), (0.0028, 0.0105, 0.010), rot(z=16)), 0.004)
        # mouth: a long quiet line between two soft lips
        d = su(d, S.chain(q, [(-0.002, 1.7005, 0.1035), (0.018, 1.7015, 0.097), (0.033, 1.7045, 0.082)], [0.0030, 0.0026, 0.001], sub=3), 0.014)
        d = su(d, S.chain(q, [(-0.002, 1.6875, 0.1010), (0.016, 1.6890, 0.095), (0.030, 1.6960, 0.081)], [0.0042, 0.0034, 0.001], sub=3), 0.014)
        d = ss(d, S.chain(q, [(-0.002, 1.6945, 0.1120), (0.018, 1.6955, 0.1040), (0.036, 1.7025, 0.0840)], [0.0024, 0.0022, 0.0014], sub=4), 0.003)
        # ears: thin fins swept back
        fin = ell(q, (0.098, 1.785, -0.055), (0.0085, 0.030, 0.062), rot(x=-24, y=-20, z=-10))
        fin = ss(fin, ell(q, (0.108, 1.787, -0.050), (0.0065, 0.020, 0.044), rot(x=-24, y=-20, z=-10)), 0.006)
        d = su(d, fin, 0.016)
        # the neck, with three soft folds a side
        neck = S.chain(p, [(0, 1.38, -0.020), (0, 1.52, -0.018), (0, 1.64, -0.022), (0, 1.745, -0.020)], [0.066, 0.046, 0.042, 0.050], sub=5)
        neck = su(neck, cone(q, (0.020, 1.70, 0.012), (0.012, 1.45, 0.030), 0.012, 0.009), 0.02)
        for i in range(3):
            neck = ss(neck, S.chain(q, [(0.030, 1.604 - i * 0.022, 0.034), (0.047, 1.612 - i * 0.022, 0.004), (0.046, 1.624 - i * 0.022, -0.022)], [0.002, 0.0034, 0.0015], sub=3), 0.007)
        return su(d, neck, 0.035)

    def skin(p, n):
        q = mirror(p)
        c = np.broadcast_to(base, p.shape).copy()
        front = np.clip(n[:, 2], 0, 1)
        c = mix(c, pale, 0.42 * front * step01(p[:, 1], 1.80, 1.66) + 0.30 * step01(p[:, 1], 1.70, 1.50))
        c = mix(c, deep, 0.75 * step01(p[:, 2], -0.02, -0.24) * step01(p[:, 1], 1.80, 1.88))
        # bands across the crest and a fine row of pale freckles over brow and cheek
        band = 0.5 + 0.5 * np.sin((p[:, 2] * 0.94 - p[:, 1] * 0.34) * 118 + 1.6 * noise(p, 26, 4))
        c = mix(c, deep * 0.86, 0.34 * step01(band, 0.45, 0.95) * step01(p[:, 2], -0.060, -0.16) * step01(p[:, 1], 1.80, 1.86))
        s, r = spots(p, 78, 0.36, 9)
        near = np.exp(-((q[:, 1] - (1.752 + 0.5 * (q[:, 0] - 0.05))) / 0.020) ** 2) * step01(q[:, 0], 0.030, 0.052) + np.exp(-((q[:, 1] - 1.862) / 0.028) ** 2) * step01(q[:, 2], -0.02, 0.05)
        c = mix(c, hexc("d9c8f4"), 0.85 * s * np.clip(near, 0, 1) * (r > 0.35))
        c = mix(c, c * 0.80 + hexc("7a3f78") * 0.12, np.exp(-((q[:, 1] - 1.6955 - 0.18 * np.maximum(0, q[:, 0] - 0.018)) / 0.0062) ** 2) * (q[:, 0] < 0.036) * (p[:, 2] > 0.06) * 0.8)
        lid_ = np.exp(-(eye.edge(q) / 0.0055) ** 2)
        c = mix(c, deep * 0.72, 0.75 * lid_ * (p[:, 2] > 0.03))
        c = mix(c, hexc("b0649c"), 0.35 * step01(q[:, 0], 0.092, 0.104) * (p[:, 1] > 1.74))
        return c * (0.965 + 0.07 * noise(p, 60, 2))[:, None]

    def head_w(v):
        w = ladder([("chest", 1.42), ("neck", 1.50), ("neck", 1.63), ("head", 1.72)])(v)
        jaw = step01(v[:, 1], 1.700, 1.688) * step01(v[:, 2], 0.020, 0.060) * step01(v[:, 1], 1.625, 1.665)
        w["jaw"] = w["head"] * jaw
        w["head"] = w["head"] * (1 - jaw)
        return w

    parts = [solid("Head", "skin", head, (-0.15, 1.36, -0.34), (0.15, 2.00, 0.16), 6200, head_w, skin, h=0.0032, rough=0.52)]
    for s, side in ((-1, "l"), (1, "r")):
        at, m = eye.place(side)
        J["lid_" + side] = ("head", at)
        parts.append(ball("Eye_" + side, "eye", at, eye.r, 620, only("head"), eye_colour("9a6b2e"), rough=0.07, m=m))
        parts.append(lid("Lid_" + side, at, eye.r + 0.0014, base * 0.92, m=m))

    # arms: long, thin, four-fingered
    a, b, w0 = J["arm_l"][1], J["fore_l"][1], J["hand_l"][1]
    hm = rot(x=-52, y=16, z=-6) @ rot(y=-62)

    def arm(p):
        d = S.chain(p, [a, (-0.215, 1.25, -0.012), b, (-0.232, 1.01, 0.075), w0], [0.040, 0.036, 0.029, 0.029, 0.021], sub=5)
        fin = [((0.017, -0.075, 0.000), (0.024, -0.128, 0.012), (0.022, -0.172, 0.036), 0.0088),
               ((0.001, -0.080, 0.000), (0.002, -0.142, 0.012), (0.001, -0.190, 0.040), 0.0090),
               ((-0.015, -0.074, 0.000), (-0.022, -0.126, 0.014), (-0.021, -0.166, 0.040), 0.0084),
               ((0.022, -0.030, 0.006), (0.044, -0.064, 0.022), (0.046, -0.098, 0.040), 0.0090)]
        return su(d, hand(p, w0, hm, (0.026, 0.050, 0.0145), fin), 0.022)

    def arm_skin(p, n):
        c = np.broadcast_to(base, p.shape).copy()
        t = step01(np.linalg.norm(p - np.array(w0, np.float32), axis=1), 0.09, 0.19) * (p[:, 1] < w0[1] + 0.02)
        c = mix(c, deep * 0.92, 0.8 * t)
        s, r = spots(p, 60, 0.33, 5)
        c = mix(c, hexc("cdb9ee"), 0.5 * s * (r > 0.5) * step01(p[:, 1], 1.02, 0.94) * (1 - t))
        return c * (0.96 + 0.08 * noise(p, 60, 2))[:, None]
    al = solid("Arm_l", "skin", arm, (-0.34, 0.66, -0.10), (-0.08, 1.46, 0.36), 2900, along(a, b, w0, ("arm_l", "fore_l", "hand_l"), 0.10), arm_skin, h=0.0036, rough=0.54)
    parts += [al, flip(al)]

    # clothes: a long wrapped coat, a travelling cape, wide sleeves, a high collar
    steps = [("hips", 0.95), ("hips", 1.04), ("chest", 1.26)]

    def coat(u, v):
        th = u * 2 * np.pi + np.pi
        y = 1.445 - v * 1.425
        r = np.interp(y, [0.02, 0.35, 0.70, 0.98, 1.06, 1.20, 1.34, 1.40, 1.445], [0.300, 0.250, 0.206, 0.158, 0.142, 0.152, 0.160, 0.128, 0.070])
        sq = np.interp(y, [0.02, 0.9, 1.2, 1.40, 1.445], [0.94, 0.80, 0.72, 0.76, 0.95])
        amp = np.interp(y, [0.02, 0.6, 1.02, 1.10, 1.45], [0.058, 0.040, 0.008, 0.004, 0.0])
        r = r + amp * S.folds(th, [(7, 1.0), (11, 0.55), (17, 0.25)], 4)
        # the front edge crosses from the left shoulder to the right hem
        edge = np.interp(y, [0.0, 1.05, 1.44], [0.16, 0.10, -0.42])
        k = (th - 2 * np.pi - edge + np.pi) % (2 * np.pi) - np.pi
        r = r + 0.007 * step01(k, -0.02, 0.02) * step01(k, 1.7, 0.9)
        belt = np.exp(-((y - 1.055) / 0.020) ** 2)
        r = r - 0.004 * belt
        return np.stack([np.sin(th) * r, y, np.cos(th) * r * sq - 0.004], 1)
    parts.append(cloth("Coat", coat, 420, 520, 84, 46, robe_weights(steps, 0.92), "zib_coat"))

    def belt(u, v):
        th = u * 2 * np.pi
        y = 1.085 - v * 0.062
        r = 0.150 + 0.006 * np.sin(v * np.pi) + 0.003 * np.sin(3 * th)
        return np.stack([np.sin(th) * r, y + 0.006 * np.sin(th), np.cos(th) * r * 0.80 - 0.003], 1)
    parts.append(cloth("Belt", belt, 200, 24, 56, 4, ladder(steps), "zib_belt"))

    def cape(u, v):
        # from the collar over both shoulders, open in front, longer behind
        th = np.pi + (u - 0.5) * 2 * np.pi * np.interp(v, [0, 0.35, 1], [0.93, 0.80, 0.66])
        back = 0.5 - 0.5 * np.cos(th)
        drop = 0.30 + 0.36 * back ** 1.4
        yt = 1.452
        # the cloth first lies on the shoulder, then falls
        s = v * (0.150 + drop)
        lay = np.minimum(s, 0.150)
        fall = np.maximum(0, s - 0.150)
        wide = np.interp(np.abs(np.sin(th)), [0, 1], [0.108, 0.212])
        r = 0.070 + (wide - 0.070) * np.sin(np.clip(lay / 0.150, 0, 1) * np.pi / 2) + 0.075 * (fall / 0.6)
        y = yt - 0.052 * np.clip(lay / 0.150, 0, 1) ** 2.2 - fall
        amp = 0.020 * step01(fall, 0.0, 0.34)
        r = r + amp * S.folds(th, [(5, 1.0), (9, 0.6)], 8)
        return np.stack([np.sin(th) * r, y, np.cos(th) * r * 0.92 - 0.012 * back], 1)

    def cape_w(v):
        w = {"chest": np.ones(len(v), np.float32)}
        t = step01(np.abs(v[:, 0]), 0.13, 0.22) * step01(v[:, 1], 1.42, 1.20) * 0.45
        w["arm_l"] = t * (v[:, 0] < 0)
        w["arm_r"] = t * (v[:, 0] > 0)
        w["chest"] = 1 - t
        return w
    parts.append(cloth("Cape", cape, 420, 240, 64, 24, cape_w, "zib_cape", closed=False, thick=0.006))

    def collar(u, v):
        th = np.pi + (u - 0.5) * 2 * np.pi * 0.80
        back = 0.5 - 0.5 * np.cos(th)
        h = 0.045 + 0.075 * back
        r = 0.066 + v * (0.012 + 0.016 * back) + 0.004 * np.sin(4 * th)
        return np.stack([np.sin(th) * r, 1.435 + (1 - v) * 0 + v * h, np.cos(th) * r - 0.016], 1)
    c = cloth("Collar", collar, 220, 40, 48, 6, only("chest"), "zib_collar", closed=False, thick=-0.006)
    parts.append(c)

    sl = sleeve("Sleeve_l", [(-0.120, 1.405, 0.0), (-0.205, 1.30, -0.010), (-0.250, 1.12, -0.012), (-0.236, 1.02, 0.080), (-0.214, 0.945, 0.140)],
                [0.052, 0.066, 0.070, 0.082, 0.098], "zib_sleeve", along(a, b, w0, ("arm_l", "fore_l", "fore_l"), 0.12), droop=0.075, seed=3)
    parts += [sl, flip(sl)]
    # a brass pin and a cord with the traveller's stone
    parts.append(tube("Cord", "cloth", [(-0.052, 1.452, 0.060), (-0.050, 1.40, 0.118), (-0.012, 1.300, 0.142), (0.030, 1.385, 0.126), (0.050, 1.452, 0.060)], 0.0042, 520, only("chest"), hexc("4a3a6b"), rough=0.9))
    parts.append(ball("Stone", "stone", (-0.012, 1.285, 0.146), 0.021, 420, only("chest"), lambda q, v: mix(hexc("e08a4c"), hexc("f0c070"), step01(noise(v, 90, 3), 0.4, 0.7)), squash=(0.8, 1.25, 0.6), rough=0.2))
    parts.append(ball("Pin", "brass", (0.046, 1.440, 0.078), 0.017, 360, only("chest"), lambda q, v: np.broadcast_to(hexc("c39a55"), v.shape), squash=(1, 1, 0.45), rough=0.35))
    parts.append(ball("Buckle", "brass", (0.0, 1.056, 0.124), 0.030, 420, only("hips"), lambda q, v: mix(hexc("c39a55"), hexc("8a6a36"), step01(np.abs(np.hypot(q[:, 0], q[:, 1]) - 0.62), 0.10, 0.04)), squash=(1.0, 1.15, 0.36), rough=0.38))
    return {"joints": J, "parts": parts, "height": 1.95}


def cloth(name, P, nu, nv, lu, lv, w, art, closed=True, thick=0.0, rough=0.93):
    """High and low version of the same surface. The high one is baked onto
    the low one; `art` names the woven picture (tools/people/weave.py)."""
    v, f, uv, side = S.grid(P, nu, nv, closed, abs(thick))
    lvv, lf, luv, lside = S.grid(P, lu, lv, closed, abs(thick))
    if thick < 0:                                   # the surface was written inside out
        f, lf = f[:, ::-1], lf[:, ::-1]
    p = part(name, "cloth", v, f, 0, {}, uv=uv, art=art, rough=rough, side=side)
    p["low_v"], p["low_f"], p["w"] = lvv, lf, w(lvv)
    return p


def sleeve(name, pts, rads, art, w, droop=0.0, seed=1, flat=0.86, nu=220, nv=200, lu=26, lv=18, folds=0.10):
    path = S.catmull(np.hstack([np.array(pts, float), np.array(rads, float)[:, None]]), 12)
    seg = np.linalg.norm(np.diff(path[:, :3], axis=0), axis=1)
    t = np.concatenate([[0], np.cumsum(seg)]) / seg.sum()

    def P(u, v):
        c = np.stack([np.interp(v, t, path[:, i]) for i in range(4)], 1)
        e = 1e-3
        d = np.stack([np.interp(np.minimum(v + e, 1), t, path[:, i]) - np.interp(np.maximum(v - e, 0), t, path[:, i]) for i in range(3)], 1)
        d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
        x = np.cross(d, np.array([0.0, 0.0, 1.0]))
        x /= np.linalg.norm(x, axis=1, keepdims=True) + 1e-9
        y = np.cross(d, x)
        a = u * 2 * np.pi
        rr = c[:, 3] * (1 + folds * S.folds(a, [(4, 1.0), (7, 0.6)], seed) * step01(v, 0.05, 0.6) + 0.05 * np.sin(v * 46 + 1.5 * np.sin(a + 1)) * np.exp(-((v - 0.55) / 0.16) ** 2))
        out = c[:, :3] + (np.cos(a)[:, None] * x + np.sin(a)[:, None] * y * flat) * rr[:, None]
        out[:, 1] -= droop * step01(v, 0.55, 1.0) * np.clip(-(np.cos(a) * x[:, 1] + np.sin(a) * y[:, 1]) + 0.25, 0, 1.25)
        return out
    return cloth(name, P, nu, nv, lu, lv, w, art, thick=0.005)


# --- Ubzum (Zub) ----------------------------------------------------------------------------------------

def ubzum():
    base, pale, deep = hexc("7657ab"), hexc("a78cd0"), hexc("553c86")
    J = {"root": (None, (0, 0, 0)), "hips": ("root", (0, 0.72, 0)), "chest": ("hips", (0, 1.02, 0)), "neck": ("chest", (0, 1.30, 0.03)),
         "head": ("neck", (0, 1.38, 0.05)), "jaw": ("head", (0, 1.405, 0.06)), "lid_l": ("head", (-0.074, 1.500, 0.172)), "lid_r": ("head", (0.074, 1.500, 0.172)),
         "arm_l": ("chest", (-0.300, 1.240, 0.0)), "fore_l": ("arm_l", (-0.430, 0.960, -0.010)), "hand_l": ("fore_l", (-0.345, 0.760, 0.200)),
         "arm_r": ("chest", (0.300, 1.240, 0.0)), "fore_r": ("arm_r", (0.430, 0.960, -0.010)), "hand_r": ("fore_r", (0.345, 0.760, 0.200)),
         "beard_l": ("jaw", (-0.05, 1.355, 0.165)), "beard_r": ("jaw", (0.05, 1.355, 0.165)),
         "hem_f": ("root", (0, 0.42, 0.20)), "hem_b": ("root", (0, 0.42, -0.20)), "hem_l": ("root", (-0.24, 0.42, 0)), "hem_r": ("root", (0.24, 0.42, 0))}
    barbs = [(0.030, 1.356, 0.196, 0.165, 0.012, 0.0155), (0.066, 1.362, 0.180, 0.200, 0.024, 0.0165), (0.102, 1.378, 0.148, 0.150, 0.040, 0.0150)]

    def skull(p):
        q = mirror(p)
        d = ell(p, (0, 1.500, 0.030), (0.160, 0.142, 0.158))
        d = su(d, ell(p, (0, 1.405, 0.052), (0.150, 0.086, 0.138)), 0.07)              # jowls
        d = su(d, cone(p, (0, 1.20, 0.0), (0, 1.38, 0.02), 0.205, 0.140), 0.10)         # no neck to speak of
        # three worn plates over the skull, like pebbles under the skin
        d = su(d, ell(p, (0, 1.628, 0.030), (0.072, 0.026, 0.064)), 0.022)
        d = su(d, ell(p, (0, 1.612, -0.066), (0.086, 0.028, 0.060), rot(x=30)), 0.020)
        d = su(d, ell(q, (0.098, 1.588, 0.014), (0.036, 0.026, 0.056), rot(z=-46)), 0.018)
        d = su(d, ell(p, (0, 1.545, -0.128), (0.080, 0.050, 0.024), rot(x=14)), 0.020)
        # heavy brow
        d = su(d, S.chain(q, [(0.006, 1.533, 0.182), (0.060, 1.552, 0.182), (0.118, 1.540, 0.142), (0.146, 1.505, 0.092)], [0.021, 0.027, 0.024, 0.012], sub=4), 0.030)
        return d
    # two warm eyes, and a small pair above that sees the grain of stone
    eye = Eye(front(skull, 0.071, 1.497), 22, -9, 0.0310, 0.0175, 0.0295, sink=0.002)
    small = Eye(front(skull, 0.042, 1.590), 14, 0, 0.0112, 0.0088, 0.0125, sink=-0.0035)

    def head(p):
        q = mirror(p)
        d = small.cut(eye.cut(skull(p), q, rim=0.0065, soft=0.006), q, rim=0.0022, soft=0.0025)
        # broad nose, folded at the sides
        d = su(d, ell(p, (0, 1.468, 0.196), (0.040, 0.026, 0.030)), 0.028)
        d = ss(d, ell(q, (0.018, 1.459, 0.2235), (0.0065, 0.0095, 0.013), rot(z=-30)), 0.006)
        # wide mouth
        d = su(d, S.chain(q, [(-0.003, 1.422, 0.202), (0.048, 1.421, 0.188), (0.092, 1.414, 0.148)], [0.0150, 0.0135, 0.007], sub=4), 0.016)
        d = su(d, S.chain(q, [(-0.003, 1.394, 0.197), (0.046, 1.395, 0.184), (0.088, 1.404, 0.146)], [0.0175, 0.0150, 0.007], sub=4), 0.016)
        d = ss(d, S.chain(q, [(-0.003, 1.4080, 0.2200), (0.048, 1.4085, 0.2050), (0.100, 1.4110, 0.1560)], [0.0042, 0.0040, 0.0026], sub=5), 0.004)
        # the soft beard
        for x, y, z, l, out, r in barbs:
            t = S.chain(q, [(x, y + 0.012, z - 0.026), (x + out * 0.25, y - l * 0.28, z + 0.046), (x + out * 0.7, y - l * 0.66, z + 0.092), (x + out, y - l, z + 0.112)], [r * 1.1, r, r * 0.72, r * 0.42], sub=4)
            d = su(d, t, 0.018)
        return d

    def skin(p, n):
        q = mirror(p)
        c = np.broadcast_to(base, p.shape).copy()
        c = mix(c, pale, 0.55 * np.clip(n[:, 2], 0, 1) * step01(p[:, 1], 1.47, 1.36))
        plate = np.minimum.reduce([ell(p, (0, 1.628, 0.030), (0.074, 0.028, 0.066)), ell(p, (0, 1.612, -0.066), (0.088, 0.030, 0.062), rot(x=30)),
                                   ell(q, (0.098, 1.588, 0.014), (0.038, 0.028, 0.058), rot(z=-46)), ell(p, (0, 1.545, -0.128), (0.082, 0.052, 0.026), rot(x=14))])
        c = mix(c, deep, 0.80 * step01(plate, 0.012, 0.0))
        c = mix(c, deep * 0.80, 0.55 * np.exp(-((plate - 0.004) / 0.004) ** 2))
        s, r = spots(p, 46, 0.40, 13)
        c = mix(c, deep, 0.40 * s * (r > 0.45) * step01(p[:, 1], 1.44, 1.52))
        tip = step01(p[:, 1], 1.33, 1.20) * (p[:, 2] > 0.13)
        c = mix(c, hexc("c9a7dc"), 0.75 * tip)
        c = mix(c, deep * 0.66, 0.8 * np.maximum(np.exp(-(eye.edge(q) / 0.0065) ** 2), np.exp(-(small.edge(q) / 0.004) ** 2)) * (p[:, 2] > 0.10))
        c = mix(c, c * 0.76, np.exp(-((q[:, 1] - 1.4085) / 0.0075) ** 2) * (q[:, 0] < 0.100) * (p[:, 2] > 0.13) * 0.8)
        return c * (0.94 + 0.12 * noise(p, 44, 2))[:, None]

    def head_w(v):
        w = ladder([("chest", 1.22), ("chest", 1.28), ("neck", 1.345), ("head", 1.405)])(v)
        jaw = step01(v[:, 1], 1.416, 1.402) * step01(v[:, 2], 0.075, 0.135)
        beard = step01(v[:, 1], 1.350, 1.290) * step01(v[:, 2], 0.170, 0.200)
        jaw = np.maximum(jaw, beard)
        for b in list(w):
            w[b] = w[b] * (1 - jaw)
        w["jaw"] = jaw * (1 - beard)
        left = step01(v[:, 0], 0.012, -0.012)
        w["beard_l"] = jaw * beard * left
        w["beard_r"] = jaw * beard * (1 - left)
        return w
    parts = [solid("Head", "skin", head, (-0.24, 1.14, -0.24), (0.24, 1.70, 0.27), 6400, head_w, skin, h=0.0036, rough=0.62)]
    for s, side in ((-1, "l"), (1, "r")):
        at, m = eye.place(side)
        J["lid_" + side] = ("head", at)
        parts.append(ball("Eye_" + side, "eye", at, eye.r, 560, only("head"), eye_colour("b9803a"), rough=0.07, m=m))
        parts.append(lid("Lid_" + side, at, eye.r + 0.0014, base * 0.88, m=m))
        at, m = small.place(side)
        parts.append(ball("Small_" + side, "eye", at, small.r, 240, only("head"), eye_colour("b9803a"), nu=24, nv=14, rough=0.07, m=m))

    a, b, w0 = J["arm_l"][1], J["fore_l"][1], J["hand_l"][1]
    hm = rot(x=-46, y=20, z=-8) @ rot(y=-58)

    def arm(p):
        d = S.chain(p, [a, (-0.385, 1.11, -0.005), b, (-0.405, 0.855, 0.105), w0], [0.088, 0.084, 0.069, 0.071, 0.050], sub=5)
        fin = [((0.040, -0.092, 0.0), (0.056, -0.156, 0.012), (0.054, -0.212, 0.040), 0.0185),
               ((-0.002, -0.098, 0.0), (-0.002, -0.172, 0.014), (-0.002, -0.232, 0.046), 0.0195),
               ((-0.044, -0.090, 0.0), (-0.060, -0.152, 0.016), (-0.058, -0.204, 0.044), 0.0182),
               ((0.050, -0.030, 0.010), (0.096, -0.074, 0.030), (0.104, -0.124, 0.054), 0.0190)]
        return su(d, hand(p, w0, hm, (0.062, 0.070, 0.032), fin, 0.012), 0.030)

    def arm_skin(p, n):
        c = np.broadcast_to(base, p.shape).copy()
        far = np.linalg.norm(p - np.array(w0, np.float32), axis=1)
        t = step01(far, 0.13, 0.22) * (p[:, 1] < w0[1] + 0.03)
        c = mix(c, deep, 0.75 * t)
        s, r = spots(p, 34, 0.42, 6)
        c = mix(c, deep, 0.45 * s * (r > 0.4) * step01(p[:, 1], 0.78, 0.95))
        return c * (0.94 + 0.12 * noise(p, 44, 2))[:, None]
    al = solid("Arm_l", "skin", arm, (-0.56, 0.48, -0.14), (-0.18, 1.36, 0.42), 3000, along(a, b, w0, ("arm_l", "fore_l", "hand_l"), 0.15), arm_skin, h=0.0048, rough=0.64)
    parts += [al, flip(al)]
    # linen wound round the forearms
    fw = along(a, b, w0, ("arm_l", "fore_l", "hand_l"), 0.10)
    path = S.catmull(np.array([list(b) + [0.0], [-0.405, 0.855, 0.105, 0.0], list(w0) + [0.0]]), 12)[:, :3]

    def wrap(u, v):
        i = 0.20 + v * 0.66
        t = np.linspace(0, 1, len(path))
        c = np.stack([np.interp(i, t, path[:, k]) for k in range(3)], 1)
        d = np.stack([np.interp(i + 0.01, t, path[:, k]) - np.interp(i - 0.01, t, path[:, k]) for k in range(3)], 1)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        x = np.cross(d, np.array([0.0, 0.0, 1.0]))
        x /= np.linalg.norm(x, axis=1, keepdims=True)
        y = np.cross(d, x)
        th = u * 2 * np.pi
        r = np.interp(i, [0, 0.5, 1.0], [0.074, 0.0755, 0.056])
        turn = (v * 6.0 + u) % 1.0                                # overlapping windings
        r = r + 0.0065 * (1 - turn) * np.sin(np.clip(v, 0.0, 1.0) * np.pi) ** 0.25
        return c + (np.cos(th)[:, None] * x + np.sin(th)[:, None] * y) * r[:, None]
    wl = cloth("Wrap_l", wrap, 200, 260, 24, 20, fw, "zub_wrap")
    parts += [wl, flip(wl)]

    steps = [("hips", 0.68), ("hips", 0.80), ("chest", 1.06)]

    def tunic(u, v):
        th = u * 2 * np.pi + np.pi
        y = 1.315 - v * 1.300
        r = np.interp(y, [0.015, 0.30, 0.62, 0.80, 0.95, 1.10, 1.22, 1.28, 1.315], [0.395, 0.365, 0.330, 0.315, 0.322, 0.330, 0.312, 0.262, 0.205])
        sq = np.interp(y, [0.0, 0.7, 1.0, 1.25, 1.315], [0.88, 0.84, 0.80, 0.80, 0.95])
        amp = np.interp(y, [0.0, 0.45, 0.76, 0.9, 1.3], [0.040, 0.028, 0.008, 0.007, 0.0])
        r = r + amp * S.folds(th, [(8, 1.0), (13, 0.5)], 21)
        belly = 0.030 * np.exp(-((y - 0.86) / 0.20) ** 2) * np.maximum(0, np.cos(th)) ** 2
        return np.stack([np.sin(th) * r, y, np.cos(th) * (r * sq + belly)], 1)
    parts.append(cloth("Tunic", tunic, 420, 460, 80, 42, robe_weights(steps, 0.66), "zub_tunic"))

    def apron(u, v):
        s = (u - 0.5) * 2
        y = 1.115 - v * 0.80
        half = np.interp(y, [0.31, 0.75, 0.90, 1.115], [1.02, 0.98, 0.80, 0.52])
        th = s * half
        r = np.interp(y, [0.30, 0.62, 0.80, 0.95, 1.10, 1.22], [0.392, 0.348, 0.326, 0.334, 0.342, 0.330])
        sq = np.interp(y, [0.0, 0.7, 1.0, 1.25], [0.88, 0.84, 0.80, 0.80])
        belly = 0.030 * np.exp(-((y - 0.86) / 0.20) ** 2) * np.maximum(0, np.cos(th)) ** 2
        r = r + 0.010 * step01(v, 0.35, 1.0) * S.folds(th + 1.0, [(6, 1.0)], 5) + 0.005 * np.exp(-((y - 0.30) / 0.03) ** 2)
        return np.stack([np.sin(th) * r, y + 0.018 * s * s, np.cos(th) * (r * sq + belly) + 0.004], 1)
    parts.append(cloth("Apron", apron, 300, 300, 34, 30, robe_weights(steps, 0.66), "zub_apron", closed=False, thick=0.009, rough=0.78))

    def yoke(u, v):
        th = u * 2 * np.pi + np.pi
        r = 0.196 + 0.158 * np.sin(np.clip(v * 1.1, 0, 1) * np.pi / 2) + 0.004 * np.sin(5 * th)
        wide = np.interp(np.abs(np.sin(th)), [0, 1], [0.88, 1.0])
        y = 1.318 - 0.018 * v - 0.128 * v ** 2.2 - np.cos(th) * (0.020 + 0.026 * v)
        r = r + 0.010 * v * S.folds(th, [(6, 1.0), (10, 0.5)], 31)
        return np.stack([np.sin(th) * r * wide, y, np.cos(th) * r * 0.86 + 0.006], 1)

    def yoke_w(v):
        t = step01(np.abs(v[:, 0]), 0.24, 0.36) * 0.5
        return {"chest": 1 - t, "arm_l": t * (v[:, 0] < 0), "arm_r": t * (v[:, 0] > 0)}
    parts.append(cloth("Yoke", yoke, 420, 160, 60, 14, yoke_w, "zub_yoke", thick=0.010))

    def belt(u, v):
        th = u * 2 * np.pi
        y = 0.835 - v * 0.092
        r = 0.331 + 0.008 * np.sin(v * np.pi)
        belly = 0.030 * np.exp(-((y - 0.86) / 0.20) ** 2) * np.maximum(0, np.cos(th)) ** 2
        return np.stack([np.sin(th) * r, y, np.cos(th) * (r * 0.822 + belly) + 0.004], 1)
    parts.append(cloth("Belt", belt, 240, 30, 60, 4, ladder(steps), "zub_belt", rough=0.72))
    sl = sleeve("Sleeve_l", [(-0.245, 1.262, 0.0), (-0.350, 1.17, -0.004), (-0.405, 1.045, -0.010)], [0.106, 0.118, 0.112], "zub_sleeve",
                along(a, b, w0, ("arm_l", "fore_l", "hand_l"), 0.15), droop=0.0, seed=9, flat=1.0, lu=26, lv=9, nv=120, folds=0.05)
    parts += [sl, flip(sl)]
    parts.append(ball("Buckle", "brass", (0.0, 0.790, 0.316), 0.050, 520, only("hips"), lambda q, v: mix(hexc("bd9450"), hexc("7f6030"), step01(np.abs(np.hypot(q[:, 0], q[:, 1]) - 0.60), 0.09, 0.04)), squash=(1.05, 1.05, 0.30), rough=0.40))
    for i, (x, ln) in enumerate(((-0.150, 0.075), (-0.185, 0.095), (0.165, 0.085))):        # small tools in the belt
        z = math.sqrt(max(0.0, 1 - (x / 0.335) ** 2)) * 0.335 * 0.822 + 0.030
        parts.append(tube("Tool%d" % i, "brass" if i % 2 else "stone", [(x, 0.850, z), (x + 0.004, 0.80, z + 0.006), (x + 0.006, 0.790 - ln, z + 0.004)], [0.011, 0.010, 0.006], 220, only("hips"),
                          hexc("8b939c") if i % 2 else hexc("6b5548"), nu=10, sub=3, rough=0.5))
    return {"joints": J, "parts": parts, "height": 1.70}


# --- Zaleya (Zab) ------------------------------------------------------------------------------------------

def zaleya():
    base, pale, deep = hexc("a488d2"), hexc("cdb9ea"), hexc("7c5fb0")
    rose = hexc("cf8fb8")
    J = {"root": (None, (0, 0, 0)), "hips": ("root", (0, 0.58, 0)), "chest": ("hips", (0, 0.76, 0)), "neck": ("chest", (0, 0.91, -0.004)),
         "head": ("neck", (0, 0.985, 0.0)), "jaw": ("head", (0, 1.030, 0.02)), "lid_l": ("head", (-0.056, 1.092, 0.056)), "lid_r": ("head", (0.056, 1.092, 0.056)),
         "arm_l": ("chest", (-0.105, 0.868, 0.0)), "fore_l": ("arm_l", (-0.160, 0.690, -0.008)), "hand_l": ("fore_l", (-0.105, 0.590, 0.115)),
         "arm_r": ("chest", (0.105, 0.868, 0.0)), "fore_r": ("arm_r", (0.160, 0.690, -0.008)), "hand_r": ("fore_r", (0.105, 0.590, 0.115)),
         "petal_l": ("head", (-0.05, 1.20, -0.05)), "petal_r": ("head", (0.05, 1.20, -0.05)), "petal_b": ("head", (0, 1.21, -0.07)),
         "hem_f": ("root", (0, 0.32, 0.10)), "hem_b": ("root", (0, 0.32, -0.10)), "hem_l": ("root", (-0.12, 0.32, 0)), "hem_r": ("root", (0.12, 0.32, 0))}
    # petals: x side, path, width
    petals = [([(0.0, 1.196, 0.030), (0.0, 1.262, -0.045), (0.0, 1.235, -0.150), (0.0, 1.130, -0.215), (0.0, 1.010, -0.222)], 0.096),
              ([(0.040, 1.192, 0.020), (0.078, 1.250, -0.040), (0.112, 1.210, -0.132), (0.128, 1.098, -0.178), (0.136, 0.985, -0.172)], 0.086),
              ([(0.078, 1.165, 0.012), (0.128, 1.198, -0.012), (0.166, 1.140, -0.060), (0.178, 1.040, -0.084), (0.184, 0.950, -0.072)], 0.070)]

    def leaf(q, pts, wide):
        path = S.catmull(np.array(pts), 5)
        n = len(path)
        d = None
        for i in range(n - 1):
            t = (i + 0.5) / (n - 1)
            c = (path[i] + path[i + 1]) / 2
            ax = path[i + 1] - path[i]
            ln = np.linalg.norm(ax)
            ax = ax / ln
            nr = c - np.array([0.0, 1.09, -0.02])
            nr = nr - ax * (nr @ ax)
            nr /= np.linalg.norm(nr) + 1e-9
            sd = np.cross(ax, nr)
            m = np.stack([sd, ax, nr], 1).astype(np.float32)
            r = wide * (0.42 + 0.58 * math.sin(math.pi * min(1.0, 0.18 + t * 0.92)) ** 0.8) * (1.0 - 0.55 * t ** 3)
            e = ell(q, c, (r, ln * 1.5, 0.0062 + 0.005 * (1 - t)), m)
            d = e if d is None else su(d, e, 0.012)
        return d

    def skull(p):
        q = mirror(p)
        d = ell(p, (0, 1.112, -0.012), (0.108, 0.104, 0.104))
        d = su(d, cone(p, (0, 1.070, 0.018), (0, 1.004, 0.052), 0.070, 0.026), 0.045)
        d = su(d, ell(q, (0.050, 1.040, 0.050), (0.036, 0.030, 0.032)), 0.04)          # cheeks
        return su(d, ell(q, (0.056, 1.095, 0.030), (0.048, 0.050, 0.052)), 0.03)
    # very large eyes
    eye = Eye(front(skull, 0.0530, 1.091), 27, 10, 0.0385, 0.0325, 0.0430, sink=-0.0035)

    def head(p):
        q = mirror(p)
        d = eye.cut(skull(p), q, rim=0.0034, soft=0.004)
        # button of a nose, a small mouth
        d = su(d, ell(p, (0, 1.052, 0.096), (0.0095, 0.0075, 0.010)), 0.014)
        d = ss(d, ell(q, (0.0055, 1.0485, 0.107), (0.0020, 0.0032, 0.006)), 0.003)
        d = su(d, S.chain(q, [(-0.001, 1.0285, 0.0850), (0.010, 1.0285, 0.0820), (0.017, 1.0305, 0.0760)], [0.0036, 0.0030, 0.0012], sub=3), 0.010)
        d = su(d, S.chain(q, [(-0.001, 1.0195, 0.0830), (0.009, 1.0205, 0.0800), (0.015, 1.0255, 0.0755)], [0.0042, 0.0034, 0.0012], sub=3), 0.010)
        d = ss(d, S.chain(q, [(-0.001, 1.0240, 0.0920), (0.010, 1.0245, 0.0885), (0.019, 1.0290, 0.0790)], [0.0018, 0.0017, 0.0010], sub=4), 0.0025)
        for i, (pts, wide) in enumerate(petals):
            d = su(d, leaf(p if i == 0 else q, pts, wide), 0.014)
        neck = S.chain(p, [(0, 0.86, -0.006), (0, 0.93, -0.008), (0, 1.02, -0.010)], [0.044, 0.031, 0.036], sub=5)
        return su(d, neck, 0.028)

    def petal_t(p):
        """0 at the crown, 1 at the tips; and whether a point is on a petal."""
        q = mirror(p)
        best = np.full(len(p), 9.0, np.float32)
        t = np.zeros(len(p), np.float32)
        which = np.zeros(len(p), np.int32)
        for i, (pts, _w) in enumerate(petals):
            path = S.catmull(np.array(pts), 6).astype(np.float32)
            for k, c in enumerate(path):
                dd = np.sqrt((((p if i == 0 else q) - c) ** 2).sum(1))
                m = dd < best
                best[m] = dd[m]
                t[m] = k / (len(path) - 1)
                which[m] = i
        return t, which, best

    def skin(p, n):
        q = mirror(p)
        c = np.broadcast_to(base, p.shape).copy()
        c = mix(c, pale, 0.55 * np.clip(n[:, 2], 0, 1) * step01(p[:, 1], 1.13, 1.02))
        t, which, dist = petal_t(p)
        on = step01(t, 0.18, 0.40) * (dist < 0.055)
        c = mix(c, mix(base * 0.94, rose, step01(t, 0.35, 1.0)), 0.95 * on)
        vein = 0.5 + 0.5 * np.sin(t * 62)
        c = mix(c, deep, 0.28 * on * step01(vein, 0.75, 0.95) * (1 - t))
        c = mix(c, hexc("f0cfe0"), 0.75 * on * step01(t, 0.88, 1.0))
        s, r = spots(p, 95, 0.36, 17)
        nose = np.exp(-((p[:, 1] - 1.052) / 0.016) ** 2) * step01(q[:, 0], 0.075, 0.02) * (p[:, 2] > 0.05)
        brow = np.exp(-((q[:, 1] - 1.158) / 0.018) ** 2) * (p[:, 2] > 0.03)
        c = mix(c, deep, 0.75 * s * np.clip(nose + brow, 0, 1) * (r > 0.3))
        c = mix(c, rose, 0.30 * np.exp(-(((q[:, 0] - 0.056) / 0.022) ** 2 + ((q[:, 1] - 1.038) / 0.014) ** 2)) * (p[:, 2] > 0.05))
        c = mix(c, deep * 0.86, 0.62 * np.exp(-(eye.edge(q) / 0.0034) ** 2) * (p[:, 2] > 0.03))
        c = mix(c, hexc("8d5a96"), np.exp(-((q[:, 1] - 1.0243 - 0.25 * np.maximum(0, q[:, 0] - 0.01)) / 0.0045) ** 2) * (q[:, 0] < 0.019) * (p[:, 2] > 0.06) * 0.7)
        return c * (0.97 + 0.06 * noise(p, 70, 2))[:, None]

    def head_w(v):
        w = ladder([("chest", 0.885), ("neck", 0.925), ("neck", 0.965), ("head", 1.005)])(v)
        jaw = step01(v[:, 1], 1.0265, 1.0185) * step01(v[:, 2], 0.020, 0.052) * step01(v[:, 1], 0.965, 0.990)
        t, which, dist = petal_t(v)
        pet = step01(t, 0.25, 0.75) * (dist < 0.06) * (v[:, 2] < 0.02)
        w["jaw"] = w["head"] * jaw
        w["petal_b"] = w["head"] * pet * (which == 0)
        w["petal_l"] = w["head"] * pet * (which > 0) * (v[:, 0] < 0)
        w["petal_r"] = w["head"] * pet * (which > 0) * (v[:, 0] >= 0)
        # the petal tips hang beside the neck: they belong to the head alone
        low = pet * (1 - w["head"])
        for b in ("chest", "neck"):
            w[b] = w[b] * (1 - (dist < 0.05) * (t > 0.5))
        w["petal_b"] = np.where((dist < 0.05) & (t > 0.5) & (which == 0), 1.0, w["petal_b"])
        w["petal_l"] = np.where((dist < 0.05) & (t > 0.5) & (which > 0) & (v[:, 0] < 0), 1.0, w["petal_l"])
        w["petal_r"] = np.where((dist < 0.05) & (t > 0.5) & (which > 0) & (v[:, 0] >= 0), 1.0, w["petal_r"])
        w["head"] = np.clip(1 - sum(w[b] for b in w if b != "head"), 0, 1)
        del low
        return w
    parts = [solid("Head", "skin", head, (-0.24, 0.85, -0.27), (0.24, 1.32, 0.15), 7600, head_w, skin, h=0.0030, rough=0.50)]
    for s, side in ((-1, "l"), (1, "r")):
        at, m = eye.place(side)
        J["lid_" + side] = ("head", at)
        parts.append(ball("Eye_" + side, "eye", at, eye.r, 760, only("head"), eye_colour("7f9fd0", deep="231a33", ring="efe6fb"), nu=48, nv=30, rough=0.06, m=m))
        parts.append(lid("Lid_" + side, at, eye.r + 0.0014, base * 0.94, m=m))

    a, b, w0 = J["arm_l"][1], J["fore_l"][1], J["hand_l"][1]
    hm = rot(x=-58, y=30, z=-6) @ rot(y=-60)

    def arm(p):
        d = S.chain(p, [a, (-0.142, 0.780, -0.006), b, (-0.142, 0.635, 0.052), w0], [0.027, 0.024, 0.020, 0.020, 0.0145], sub=5)
        fin = [((0.012, -0.046, 0.0), (0.017, -0.074, 0.008), (0.015, -0.098, 0.022), 0.0070),
               ((0.000, -0.049, 0.0), (0.000, -0.082, 0.008), (0.000, -0.108, 0.024), 0.0072),
               ((-0.011, -0.045, 0.0), (-0.017, -0.072, 0.009), (-0.016, -0.094, 0.024), 0.0068),
               ((0.015, -0.018, 0.004), (0.031, -0.040, 0.014), (0.032, -0.060, 0.026), 0.0070)]
        return su(d, hand(p, w0, hm, (0.0185, 0.031, 0.0105), fin, 0.009), 0.014)

    def arm_skin(p, n):
        far = np.linalg.norm(p - np.array(w0, np.float32), axis=1)
        t = step01(far, 0.05, 0.11) * (p[:, 1] < w0[1] + 0.012)
        c = mix(np.broadcast_to(base, p.shape).copy(), rose, 0.55 * t)
        s, r = spots(p, 80, 0.34, 7)
        return mix(c, deep, 0.4 * s * (r > 0.5) * (1 - t)) * (0.97 + 0.06 * noise(p, 70, 2))[:, None]
    al = solid("Arm_l", "skin", arm, (-0.22, 0.44, -0.06), (-0.04, 0.91, 0.23), 2600, along(a, b, w0, ("arm_l", "fore_l", "hand_l"), 0.07), arm_skin, h=0.0026, rough=0.52)
    parts += [al, flip(al)]

    steps = [("hips", 0.55), ("hips", 0.62), ("chest", 0.78)]

    def dress(u, v):
        th = u * 2 * np.pi + np.pi
        y = 0.915 - v * 0.900
        r = np.interp(y, [0.015, 0.20, 0.42, 0.60, 0.72, 0.83, 0.88, 0.915], [0.225, 0.196, 0.158, 0.122, 0.104, 0.108, 0.086, 0.046])
        amp = np.interp(y, [0.0, 0.4, 0.62, 0.7, 0.92], [0.040, 0.026, 0.008, 0.003, 0.0])
        r = r + amp * S.folds(th, [(7, 1.0), (12, 0.5), (19, 0.2)], 14)
        return np.stack([np.sin(th) * r, y, np.cos(th) * r * np.interp(y, [0.0, 0.7, 0.9], [0.95, 0.82, 0.92]) - 0.004], 1)
    parts.append(cloth("Dress", dress, 380, 420, 72, 38, robe_weights(steps, 0.52), "zab_dress"))

    def shawl(u, v):
        th = u * 2 * np.pi + np.pi
        side = np.abs(np.sin(th)) ** 1.4
        drop = 0.150 + 0.115 * (0.5 + 0.5 * np.cos(2 * th)) + 0.030 * np.cos(th)          # points in front and behind
        s = v * (0.082 + drop)
        lay = np.minimum(s, 0.082) / 0.082
        fall = np.maximum(0, s - 0.082)
        r = 0.050 + (np.interp(side, [0, 1], [0.112, 0.142]) - 0.050) * np.sin(lay * np.pi / 2) + 0.17 * fall
        y = 0.932 - 0.036 * lay ** 2.2 - fall
        r = r + 0.013 * step01(fall, 0, 0.12) * S.folds(th, [(6, 1.0), (10, 0.6)], 23)
        return np.stack([np.sin(th) * r, y, np.cos(th) * r * 0.94 - 0.006], 1)

    def shawl_w(v):
        t = step01(np.abs(v[:, 0]), 0.085, 0.145) * step01(v[:, 1], 0.90, 0.78) * 0.55
        return {"chest": 1 - t, "arm_l": t * (v[:, 0] < 0), "arm_r": t * (v[:, 0] > 0)}
    parts.append(cloth("Shawl", shawl, 420, 200, 66, 20, shawl_w, "zab_shawl", thick=0.005))

    def hood(u, v):
        th = u * 2 * np.pi + np.pi
        r = 0.045 + 0.016 * np.sin(v * np.pi) + 0.0025 * np.sin(6 * th + 3 * v)
        return np.stack([np.sin(th) * r, 0.958 - v * 0.034 + 0.008 * np.cos(th + 0.5), np.cos(th) * r - 0.008], 1)
    parts.append(cloth("Scarf", hood, 220, 40, 40, 6, only("chest"), "zab_scarf"))
    sl = sleeve("Sleeve_l", [(-0.080, 0.876, 0.0), (-0.140, 0.800, -0.004), (-0.166, 0.695, -0.006), (-0.146, 0.640, 0.055), (-0.124, 0.606, 0.090)],
                [0.036, 0.046, 0.049, 0.057, 0.066], "zab_sleeve", along(a, b, w0, ("arm_l", "fore_l", "fore_l"), 0.08), droop=0.050, seed=12)
    parts += [sl, flip(sl)]
    # word stones on a string, one for every name she keeps
    rs = np.random.RandomState(5)
    cols = [hexc(c) for c in ("e0a24c", "6fb3ac", "d98aa8", "e6e0d2", "8b6cc2", "c9744a")]
    ring = []
    for i in range(19):
        t = -0.62 + 1.24 * i / 18.0
        th = t * 1.9
        r = 0.116 + 0.018 * math.cos(th)
        y = 0.868 - 0.098 * math.cos(th * 0.92) ** 2
        ring.append((math.sin(th) * r, y, math.cos(th) * r * 1.02 + 0.006))
    parts.append(tube("String", "cloth", ring, 0.0018, 260, only("chest"), hexc("5a4a78"), nu=6, sub=2, rough=0.9))
    for i, c in enumerate(ring):
        col = cols[i % len(cols)] * rs.uniform(0.9, 1.08)
        parts.append(ball("Word%02d" % i, "stone", (c[0], c[1] - 0.004, c[2] + 0.003), 0.0088 + 0.0022 * rs.rand(), 80, only("chest"), lambda q, v, col=col: np.broadcast_to(col, v.shape),
                          squash=(1.0, 1.15, 0.72), nu=12, nv=8, rough=0.28))
    return {"joints": J, "parts": parts, "height": 1.30}


PEOPLE = {"zib": ziravi, "zub": ubzum, "zab": zaleya}
