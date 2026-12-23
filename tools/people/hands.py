"""The player's own hand: a work glove and the sleeve of the suit, with a bone
in every finger joint (answer 24: hands you can see).

    /opt/pyenv/bin/python tools/people/hands.py <folder>
    bash tools/blender/blender.sh tools/blender/build_people.py -- --src <folder> --only hand [--draft <folder>]

One right hand; the game mirrors it for the left. Hand space (Godot axes,
metres): the wrist is the origin, the fingers point to -z, the back of the hand
looks up, the thumb is at -x. Three surfaces: "Glove" and "Sleeve" are painted
in light greys, the game multiplies in the colours of the chosen character;
"Trim" (leather, rubber, buckle) keeps its own.
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf as S  # noqa: E402
from people import hexc, mix, part, solid  # noqa: E402
from sculpt import store  # noqa: E402
from sdf import cone, ell, noise, rot, ss, step01, su  # noqa: E402

# finger: knuckle, splay (degrees, + away from the thumb), lengths, radii at the joints
FINGERS = {
    "index": ((-0.0305, 0.0030, -0.0900), -5.0, (0.0410, 0.0265, 0.0200), (0.0127, 0.0120, 0.0113, 0.0104)),
    "middle": ((-0.0085, 0.0065, -0.0955), -1.0, (0.0445, 0.0295, 0.0212), (0.0130, 0.0123, 0.0115, 0.0106)),
    "ring": ((0.0132, 0.0045, -0.0910), 4.0, (0.0415, 0.0275, 0.0205), (0.0126, 0.0118, 0.0111, 0.0102)),
    "pinky": ((0.0328, -0.0010, -0.0815), 10.0, (0.0325, 0.0210, 0.0185), (0.0114, 0.0106, 0.0100, 0.0093)),
}
CURL = (13.0, 17.0, 11.0)                    # how far each joint is bent in the sculpt
# The game's own hands are sculpted with the fingers this much farther apart
# (degrees), so that every finger is a tube of its own and no cloth is stretched
# between two of them when one bends and the other does not; player_hand.gd
# (OPEN) turns them back.
OPEN = {"index": -9.0, "middle": -3.0, "ring": 4.0, "pinky": 10.0}
WEB = (0.010, 0.019)                         # from the knuckle: here the fingers part
SOFT = [0.008, 0.021]                       # how gradually they hand the cloth over: fingers, thumb
OWN = [0.020, 0.032]                         # .. and here each one's cloth goes with it alone
SLIT = 0.0014                                # half the gap between them
THUMB = [(-0.0240, -0.0100, -0.0200), (-0.0500, -0.0175, -0.0480), (-0.0650, -0.0205, -0.0770), (-0.0725, -0.0215, -0.1005)]
THUMB_R = (0.0190, 0.0155, 0.0136, 0.0118)


SPLAY = {n: q[1] for n, q in FINGERS.items()}


def finger_joints(name):
    base, _s, ln, _r = FINGERS[name]
    splay = SPLAY[name]
    pts, bend = [np.array(base)], 0.0
    y = rot(y=-splay)
    for n, c in zip(ln, CURL):
        bend += c
        d = rot(x=-bend) @ np.array([0.0, 0.0, -1.0])
        pts.append(pts[-1] + y @ d * n)
    return pts


JOINTS = {n: finger_joints(n) for n in FINGERS}
RADII = {n: FINGERS[n][3] for n in FINGERS}
JOINTS["thumb"], RADII["thumb"] = [np.array(q) for q in THUMB], THUMB_R


def open_fingers():
    for n in FINGERS:
        SPLAY[n] = FINGERS[n][1] + OPEN[n]
        JOINTS[n] = finger_joints(n)


def past_web(p, name, web=WEB):
    """0 at the knuckle, 1 where the finger is on its own."""
    j = JOINTS[name]
    ax = ((j[1] - j[0]) / np.linalg.norm(j[1] - j[0])).astype(np.float32)
    return step01((p - j[0].astype(np.float32)) @ ax, *web)


def limb(p, name, grow=0.0):
    j, r = JOINTS[name], RADII[name]
    d = None
    for i in range(3):
        c = cone(p, j[i], j[i + 1], r[i] + grow, r[i + 1] + grow)
        d = c if d is None else su(d, c, 0.004)
    # a glove is a little loose: soft rings where the fingers bend
    for i in (1, 2):
        ax = (j[i + 1] - j[i - 1]) / np.linalg.norm(j[i + 1] - j[i - 1])
        t = (p - j[i].astype(np.float32)) @ ax.astype(np.float32)
        d = d + 0.0011 * np.exp(-((t / 0.0021) ** 2)) - 0.0007 * np.exp(-(((np.abs(t) - 0.0058) / 0.0030) ** 2))
    return d


def palm(p):
    d = ell(p, (0.0010, -0.0020, -0.0520), (0.0455, 0.0195, 0.0520))
    d = su(d, cone(p, (-0.0270, 0.0010, -0.0780), (0.0300, -0.0015, -0.0720), 0.0165, 0.0145), 0.022)
    d = su(d, cone(p, (0.0, -0.0010, 0.0200), (0.0, -0.0010, -0.0350), 0.0285, 0.0255), 0.022)
    d = su(d, ell(p, (-0.0270, -0.0125, -0.0330), (0.0200, 0.0175, 0.0300), rot(y=38)), 0.018)       # ball of the thumb
    d = su(d, ell(p, (0.0270, -0.0110, -0.0350), (0.0165, 0.0150, 0.0320)), 0.016)
    d = ss(d, ell(p, (0.0000, -0.0300, -0.0560), (0.0230, 0.0130, 0.0300)), 0.014)                 # hollow of the palm
    return d


def glove_raw(p):
    d = palm(p)
    names = list(FINGERS)
    each = [limb(p, n) for n in names]
    free = [past_web(p, n) for n in names]
    for k, n in enumerate(names):
        q = each[k]
        for o in (k - 1, k + 1):                                # a slit between neighbours
            if 0 <= o < len(names):
                t = np.minimum(free[k], free[o])
                q = ss(q, -((each[k] - each[o]) * 0.5 + SLIT - 0.02 * (1 - t)), 0.0014)
        d = su(d, q, 0.0075 * (1 - free[k]) + 0.0008 * free[k])
    return su(d, limb(p, "thumb"), 0.016)


def cuff_r(p):
    """Round the wrist: distance to the arm's axis, and along it."""
    return np.sqrt((p[:, 0] / 1.14) ** 2 + ((p[:, 1] + 0.001) / 0.98) ** 2), p[:, 2]


def seam(p, name):
    """0 on the seams along both sides of a finger."""
    j = JOINTS[name]
    out = np.full(len(p), 9.0, np.float32)
    along = np.zeros(len(p), np.float32)
    at = 0.0
    for i in range(3):
        a, b = j[i].astype(np.float32), j[i + 1].astype(np.float32)
        ax = (b - a) / np.linalg.norm(b - a)
        side = np.cross(ax, np.array([0, 1.0, 0.0], np.float32))
        side /= np.linalg.norm(side)
        up = np.cross(side, ax)
        q = p - a
        t = q @ ax
        inside = (t > -0.004) & (t < np.linalg.norm(b - a) + (0.0 if i < 2 else 0.02))
        h = np.abs(q @ up + 0.0010)
        m = inside & (h < out)
        out[m], along[m] = h[m], (t + at)[m]
        at += float(np.linalg.norm(b - a))
    return out, along


def glove(p):
    d = glove_raw(p)
    for n in FINGERS:                                          # sewn seams along the fingers
        h, _t = seam(p, n)
        near = np.exp(-np.maximum(limb(p, n), 0) / 0.002)
        d = d + 0.0007 * np.exp(-((h / 0.0009) ** 2)) * near
    # creases where the glove folds between thumb and wrist, and soft unevenness
    d = d - 0.0012 * (noise(p, 95.0, 5) - 0.5) - 0.0006 * (noise(p, 240.0, 8) - 0.5)
    r, z = cuff_r(p)
    gaunt = np.maximum(np.abs(r - 0.0350 - 0.10 * np.clip(z, 0, 0.06)) - 0.0026, np.abs(z - 0.0300) - 0.0260)
    d = su(d, gaunt - 0.0018, 0.010)
    return d


def weights(v):
    v = np.asarray(v, np.float32)
    names = list(FINGERS) + ["thumb"]
    dist = np.stack([limb(v, n) for n in names], 1)
    own = np.max(np.stack([past_web(v, n, OWN) for n in FINGERS], 1), 1)
    soft = np.repeat((SOFT[0] * (1 - own) + 0.0004 * own)[:, None], len(names), 1)
    near = np.exp(-(dist - dist.min(1, keepdims=True)) / soft)
    # the cloth between thumb and hand gives over a wider stretch
    rest = dist[:, :4].min(1)
    t = step01(dist[:, 4] - np.minimum(rest, palm(v)), SOFT[1], -SOFT[1])
    near[:, :4] /= near[:, :4].sum(1, keepdims=True) + 1e-9
    near[:, :4] *= (1 - t)[:, None]
    near[:, 4] = t
    near /= near.sum(1, keepdims=True)
    out = {"hand": np.zeros(len(v), np.float32)}
    for k, n in enumerate(names):
        j = [q.astype(np.float32) for q in JOINTS[n]]
        cut = []
        for i in range(3):
            a = (j[i + 1] - j[i]) / np.linalg.norm(j[i + 1] - j[i])
            b = a if i == 0 else (j[i] - j[i - 1]) / np.linalg.norm(j[i] - j[i - 1])
            m = (a + b) / np.linalg.norm(a + b)
            if i == 0:
                s = (0.012, 0.010) if n != "thumb" else (0.016, 0.018)
            else:
                s = (0.0062, 0.0062)
            cut.append(step01((v - j[i]) @ m, -s[0], s[1]))
        if n == "thumb":                                     # the ball of the thumb moves with it, the back of the hand less
            cut[0] = cut[0] * step01(-v[:, 0], 0.004, 0.030)
        else:
            cut[0] = cut[0] * step01(-v[:, 2], 0.066, 0.092)
        w = near[:, k]
        out["hand"] += w * (1 - cut[0])
        out[n + "1"] = w * cut[0] * (1 - cut[1])
        out[n + "2"] = w * cut[0] * cut[1] * (1 - cut[2])
        out[n + "3"] = w * cut[0] * cut[1] * cut[2]
    arm = step01(v[:, 2], -0.006, 0.030)
    out = {b: w * (1 - arm) for b, w in out.items()}
    out["arm"] = arm
    return out


def glove_colour(v, n):
    base = np.full((len(v), 3), 0.80, np.float32)
    c = base * (0.95 + 0.10 * noise(v, 160.0, 4))[:, None]
    stitch = np.zeros(len(v), np.float32)
    dark = np.zeros(len(v), np.float32)
    for q in FINGERS:
        h, t = seam(v, q)
        near = np.exp(-np.maximum(limb(v, q), 0) / 0.0015) * (v[:, 2] < -0.070)
        dark = np.maximum(dark, np.exp(-((h / 0.0010) ** 2)) * near)
        dash = (np.abs((t / 0.0042) % 1.0 - 0.5) < 0.30) * np.exp(-(((h - 0.0024) / 0.0006) ** 2)) * near
        stitch = np.maximum(stitch, dash)
    r, z = cuff_r(v)
    for z0 in (0.0085, 0.0505):                                # two rows of stitches round the cuff
        a = np.arctan2(v[:, 0], v[:, 1])
        ring = np.exp(-(((z - z0) / 0.0007) ** 2)) * (r > 0.030)
        stitch = np.maximum(stitch, ring * (np.abs((a * 0.040 / 0.0046) % 1.0 - 0.5) < 0.30))
    c = mix(c, c * 0.60, dark * 0.9)
    c = mix(c, np.minimum(c * 1.22, 0.97), stitch)
    worn = np.clip((noise(v, 60.0, 9) - 0.60) * 3.0, 0, 1) * 0.10                               # a little work on it
    return c * (1 - worn[:, None])


def shell(name, inside, thick, colour, low, h=0.0013, rough=0.7, grow=0.0):
    """A patch that lies on the glove where `inside` is negative."""
    def fn(p):
        g = glove_raw(p)
        return ss(np.maximum(np.maximum(g - thick, -(g + 0.0022)), inside(p)), np.maximum(np.abs(inside(p)) - 0.0002, thick * 0.75 - g), 0.0006) - grow
    return solid(name, "cloth", fn, (-0.095, -0.050, -0.200), (0.062, 0.040, 0.075), low, weights, colour, h=h, rough=rough)


def hand():
    parts = []
    g = solid("Glove", "cloth", glove, (-0.095, -0.050, -0.200), (0.062, 0.040, 0.075), 6200, weights, glove_colour, h=0.0012, rough=0.78)
    g["rings"] = [0.0085, 0.0140, 0.0225, 0.0310, 0.0380, 0.0470]               # the cuff bends with the wrist as finely as the strap on it
    parts.append(g)
    leather, dark, orange, navy = hexc("6f5340"), hexc("3a2c26"), hexc("c9551f"), hexc("2f3b52")

    def leather_col(v, n):
        c = mix(np.broadcast_to(leather, v.shape).copy(), leather * 1.22, step01(noise(v, 75.0, 2), 0.45, 0.8))
        return mix(c, dark, 0.55 * step01(noise(v, 210.0, 6), 0.62, 0.8))

    def rubber(v, n):
        return mix(np.broadcast_to(navy, v.shape).copy(), navy * 0.75, step01(noise(v, 120.0, 3), 0.4, 0.8))
    # fingertips dipped in dark rubber
    for n in list(FINGERS) + ["thumb"]:
        j = JOINTS[n]
        ax = ((j[3] - j[2]) / np.linalg.norm(j[3] - j[2])).astype(np.float32)
        a = (j[2] + (j[3] - j[2]) * (0.42 if n != "thumb" else 0.48)).astype(np.float32)
        own = n
        parts.append(shell("Tip_" + n, lambda p, a=a, ax=ax, own=own: np.maximum(-((p - a) @ ax) + 0.0012 * np.sin((p @ np.cross(ax, np.array([0, 1.0, 0], np.float32))) * 420), limb(p, own, 0.0035)), 0.0011, rubber, 190, rough=0.62))
    # leather in the palm, sewn on
    parts.append(shell("Palm", lambda p: np.maximum(ell(p, (0.0010, -0.0200, -0.0520), (0.0400, 0.0220, 0.0440)), p[:, 1] + 0.0050), 0.0013, leather_col, 620, rough=0.58))
    # pads over the knuckles
    for n in FINGERS:
        j = JOINTS[n]
        c = (j[0] + (j[1] - j[0]) * 0.10).astype(np.float64) + np.array([0, FINGERS[n][3][0] * 0.95, 0.0])
        parts.append(shell("Pad_" + n, lambda p, c=c, n=n: ell(p, tuple(c), (0.0088, 0.0090, 0.0135), rot(y=-SPLAY[n])), 0.0026, rubber, 130, rough=0.66))
    # strap with a buckle round the wrist; like the cuff under it, it widens toward the arm
    def strap(p):
        r, z = cuff_r(p)
        return np.maximum(np.abs(r - 0.0408 - 0.10 * z) - 0.0016, np.abs(z - 0.0225) - 0.0080) - 0.0010

    def strap_col(v, n):
        _r, z = cuff_r(v)
        edge = np.exp(-(((np.abs(z - 0.0225) - 0.0066) / 0.0008) ** 2))
        a = np.arctan2(v[:, 0], v[:, 1])
        return mix(np.broadcast_to(orange, v.shape).copy(), hexc("f1d9b8"), edge * (np.abs((a * 0.041 / 0.0040) % 1.0 - 0.5) < 0.30) * 0.85)
    only_arm = weights
    band = solid("Strap", "cloth", strap, (-0.055, -0.050, 0.004), (0.055, 0.050, 0.042), 900, only_arm, strap_col, h=0.0011, rough=0.66)
    # its light mesh is a plain ring: 48 steps round the wrist, 8 points across
    side = [(0.0026, -0.0074), (0.0026, 0.0), (0.0026, 0.0074), (0.0012, 0.0090), (-0.0026, 0.0090), (-0.0026, 0.0), (-0.0026, -0.0090), (0.0012, -0.0090)]
    a = np.linspace(0, 2 * np.pi, 48, endpoint=False)[:, None]
    z = np.array([q[1] for q in side])[None] + 0.0225
    r = np.array([q[0] for q in side])[None] + 0.0408 + 0.10 * z
    band["low_v"] = np.stack([1.14 * r * np.sin(a), 0.98 * r * np.cos(a) - 0.001, np.broadcast_to(z, (48, len(side)))], -1).reshape(-1, 3).astype(np.float32)
    i, k = [q.ravel() for q in np.meshgrid(np.arange(48), np.arange(len(side)), indexing="ij")]
    at = lambda i, k: (i % 48) * len(side) + k % len(side)
    band["low_f"] = np.vstack([np.stack([at(i, k), at(i, k + 1), at(i + 1, k + 1)], 1), np.stack([at(i, k), at(i + 1, k + 1), at(i + 1, k)], 1)]).astype(np.int32)
    band["w"] = only_arm(band["low_v"])
    parts.append(band)

    def buckle(p):
        q = p - S.V(0.004, 0.0445, 0.0225)
        up = q[:, 1] - 0.10 * q[:, 2] + 9.0 * q[:, 0] ** 2                                   # it lies on the slope and bends round the wrist
        d = np.maximum(np.abs(q[:, 0]) - 0.0105, np.abs(q[:, 2]) - 0.0108) - 0.0015
        d = ss(np.maximum(d, np.abs(up) - 0.0024), np.maximum(np.abs(q[:, 0] - 0.0008) - 0.0066, np.abs(q[:, 2]) - 0.0072), 0.0012)
        pin = np.maximum(np.maximum(np.abs(q[:, 0] - 0.0005) - 0.0100, np.abs(q[:, 2]) - 0.0010), np.abs(up - 0.0012) - 0.0010) - 0.0005
        return su(d, pin, 0.0010)
    parts.append(solid("Buckle", "brass", buckle, (-0.012, 0.034, 0.006), (0.020, 0.054, 0.039), 900, only_arm, lambda v, n: mix(np.broadcast_to(hexc("c9a15a"), v.shape).copy(), hexc("8d6a35"), step01(noise(v, 200.0, 2), 0.5, 0.9)), h=0.0006, rough=0.38))

    # the sleeve: soft rings of cloth, a stripe, tucked into the glove
    def sleeve(p):
        z = p[:, 2]
        a = np.arctan2(p[:, 0], p[:, 1])
        r = np.sqrt((p[:, 0] / 1.10) ** 2 + p[:, 1] ** 2)
        big = 0.0330 + 0.026 * step01(z, 0.030, 0.115) + 0.014 * step01(z, 0.10, 0.45)
        fold = 0.0050 * np.sin(z * 118 + 1.5 * np.sin(a + 0.6) + 2.4 * noise(p, 18.0, 4)) * step01(z, 0.045, 0.09)
        fold += 0.0032 * np.sin(z * 71 - 2.0 * np.cos(a * 2 + 1.0)) * step01(z, 0.06, 0.12)
        d = np.abs(r - big - fold) - 0.0022
        return np.maximum(d * 0.80, np.maximum(0.0260 - z, z - 0.620))

    def sleeve_col(v, n):
        z = v[:, 2]
        c = np.full((len(v), 3), 0.80, np.float32) * (0.94 + 0.12 * noise(v, 110.0, 4))[:, None]
        for z0 in (0.128, 0.146):                                # double row of stitches
            a = np.arctan2(v[:, 0], v[:, 1])
            ring = np.exp(-(((z - z0) / 0.0011) ** 2))
            c = mix(c, c * 0.62, ring * 0.7)
            c = mix(c, np.full(3, 0.97, np.float32), ring * (np.abs((a * 0.062 / 0.0070) % 1.0 - 0.5) < 0.30))
        return c

    def arm_only(v):
        return {"arm": np.ones(len(v), np.float32)}
    parts.append(solid("Sleeve", "cloth", sleeve, (-0.098, -0.092, 0.020), (0.098, 0.092, 0.628), 3000, arm_only, sleeve_col, h=0.0022, rough=0.86))

    def band(p):
        z = p[:, 2]
        d = sleeve(p) - 0.0016
        return np.maximum(d, np.abs(z - 0.137) - 0.0064)
    parts.append(solid("Stripe", "cloth", band, (-0.090, -0.085, 0.125), (0.090, 0.085, 0.150), 520, arm_only,
                       lambda v, n: mix(np.broadcast_to(orange, v.shape).copy(), orange * 0.8, step01(noise(v, 90.0, 5), 0.5, 0.9)), h=0.0018, rough=0.7))
    slot = {"Glove": "Glove", "Sleeve": "Sleeve"}
    for p in parts:
        p["slot"] = slot.get(p["name"], "Trim")
    j = {"hand": (None, (0, 0, 0)), "arm": ("hand", (0, 0, 0.004))}
    for n in list(FINGERS) + ["thumb"]:
        for i in range(3):
            j[n + str(i + 1)] = ("hand" if i == 0 else n + str(i), tuple(float(q) for q in JOINTS[n][i]))
    return {"joints": j, "parts": parts, "height": 0.36}


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    open_fingers()
    data = hand()
    store(out, "hand", data)
    # slots of the three surfaces
    fp = os.path.join(out, "hand.json")
    meta = json.load(open(fp))
    for m, p in zip(meta["parts"], data["parts"]):
        m["slot"] = p["slot"]
    json.dump(meta, open(fp, "w"))
    print("SCULPT hand", sum(len(p["f"]) for p in data["parts"]), "triangles;", math.floor(sum(p["low"] for p in data["parts"])), "in the game")
