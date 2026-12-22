"""Solves the grips of the player's hand (hands.py) and prints them as the
table POSES of scripts/station/player_hand.gd.

    /opt/pyenv/bin/python tools/people/hand_poses.py [--json file]

A pose is one row per finger: spread, and how far the three joints close beyond
the sculpt (degrees); the thumb has three turns (x, y, z) per joint, applied as
Godot's Basis.from_euler does (YXZ).
"""
import json
import sys
import os

import numpy as np
from scipy.optimize import minimize

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hands import CURL, FINGERS, JOINTS, RADII  # noqa: E402
from sdf import rot  # noqa: E402

LIMIT = ((-25, 82), (-17, 100), (-14, 75))


def turn(axis, deg):
    a = np.radians(deg)
    x, y, z = axis / np.linalg.norm(axis)
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


def finger(name, row):
    """Joint positions and frames of a finger bent by row = spread, c1, c2, c3."""
    j = JOINTS[name]
    ax = np.array(rot(y=-FINGERS[name][1]), float) @ np.array([1.0, 0, 0])
    g, p, out, frames = np.eye(3), j[0], [j[0]], []
    for i in range(3):
        r = turn(ax, -row[i + 1])
        if i == 0:
            r = turn(np.array([0, 1.0, 0]), -row[0]) @ r
        g = g @ r
        frames.append((g.copy(), p.copy()))
        p = p + g @ (j[i + 1] - j[i])
        out.append(p)
    return out, frames


def thumb(row):
    j = JOINTS["thumb"]
    g, p, out, frames = np.eye(3), j[0], [j[0]], []
    for i in range(3):
        g = g @ np.array(rot(*row[i * 3:i * 3 + 3]), float)
        frames.append((g.copy(), p.copy()))
        p = p + g @ (j[i + 1] - j[i])
        out.append(p)
    return out, frames


def axis_dist(p, c, d):
    q = p - c
    return np.linalg.norm(q - (q @ d) * d)


def wrap(name, c, d, r, squeeze=0.0008):
    """Bends a finger until it lies round a bar (point c, direction d, radius r)."""
    rad = RADII[name]

    def cost(x):
        row = [x[3], x[0], x[1], x[2]]
        pts, _f = finger(name, row)
        e = 0.0
        for i in range(3):
            for t, w in ((0.35, 0.5), (0.7, 1.0), (1.0, 1.0)):
                q = pts[i] + (pts[i + 1] - pts[i]) * t
                want = r + rad[i] + (rad[i + 1] - rad[i]) * t - squeeze
                gap = axis_dist(q, c, d) - want
                e += w * (gap * 1000) ** 2 * (4.0 if gap < 0 else (0.35 if i == 0 else 1.0))
        for k in range(3):
            lo, hi = LIMIT[k]
            e += max(0, lo - x[k]) ** 2 + max(0, x[k] - hi) ** 2
        e += 0.010 * (x[1] - 1.25 * x[2]) ** 2 + 0.6 * x[3] ** 2
        return e
    best = min((minimize(cost, s, method="Nelder-Mead", options={"maxiter": 1600, "xatol": 0.05, "fatol": 0.01}) for s in ((55, 35, 40, 0), (30, 50, 50, 0), (70, 20, 30, 0))), key=lambda q: q.fun)
    x = best.x
    return [x[3], x[0], x[1], x[2]]


def thumb_to(target, c=None, d=None, r=0.0, start=None, bend=1.0, mid=None):
    """Thumb with its tip at `target`, outside the bar."""
    rad = RADII["thumb"]

    def cost(x):
        pts, _f = thumb(x)
        e = ((pts[3] - target) * 1000) @ ((pts[3] - target) * 1000) * 0.6
        if mid is not None:
            e += ((pts[2] - mid) * 1000) @ ((pts[2] - mid) * 1000) * 0.15
        if c is not None:
            for i in range(3):
                for t in (0.5, 1.0):
                    q = pts[i] + (pts[i + 1] - pts[i]) * t
                    gap = axis_dist(q, c, d) - (r + rad[i + 1] - 0.001)
                    if gap < 0:
                        e += (gap * 1000) ** 2 * 3
        e += 0.004 * (np.asarray(x[:3]) ** 2).sum() + 0.010 * (np.asarray(x[3:]) ** 2).sum() + 0.05 * (x[5] ** 2 + x[8] ** 2) * bend
        return e
    best = min((minimize(cost, s, method="Powell", options={"maxiter": 4000, "xtol": 0.02, "ftol": 1e-4}) for s in ([0] * 9, [-20, 20, -20, -10, 20, 0, -10, 20, 0], [-30, -20, 0, -20, 10, 0, -20, 10, 0])), key=lambda q: q.fun)
    return [float(q) for q in best.x], best.fun


def bar_grip(r, z, tilt=0.0, thumb_at=None, index=None):
    """Fist round a bar that lies across the palm. tilt: its thumb end leans toward the fingertips."""
    c = np.array([0.0, -0.0165 - r, z])
    d = np.array(rot(y=tilt), float) @ np.array([1.0, 0, 0])
    p = {n: wrap(n, c, d, r) for n in FINGERS}
    if index:
        p["index"] = index
    at = np.array(thumb_at) if thumb_at is not None else finger("index", p["index"])[0][2] + np.array([-0.004, -0.004, -0.0225])
    p["thumb"], err = thumb_to(at, c, d, r)
    return p, c, d, err


def solve():
    out = {}
    out["rest"] = {n: [0, 0, 0, 0] for n in FINGERS} | {"thumb": [0] * 9}
    out["easy"] = {"index": [0, 4, 8, 6], "middle": [0, 10, 13, 9], "ring": [0, 16, 17, 12], "pinky": [2, 20, 20, 14], "thumb": [-6, 8, -4, -4, 6, 0, -8, 6, 0]}
    out["open"] = {"index": [3, -14, -13, -9], "middle": [0, -13, -14, -9], "ring": [-2, -12, -13, -9], "pinky": [-4, -11, -12, -8], "thumb": [4, -22, 4, 2, -10, 0, 4, -8, 0]}
    out["point"] = {"index": [0, -9, -10, -6], "middle": [0, 58, 62, 40], "ring": [0, 62, 64, 42], "pinky": [0, 62, 62, 42], "thumb": [-20, -12, 46, 10, -4, 0, 14, -30, 0]}
    info = {}
    for name, r, z, tilt in (("fist", 0.0222, -0.0740, 9.0), ("grip", 0.0162, -0.0765, 8.0)):
        p, c, d, e = bar_grip(r, z, tilt, thumb_at=(-0.0520, -0.0640, -0.0960) if name == "fist" else None)
        out[name] = p
        info[name] = {"c": c.tolist(), "d": d.tolist(), "r": r, "err": float(e)}
    # pistol: the same fist with the index on the trigger
    p, c, d, e = bar_grip(0.0190, -0.0760, 4.0, thumb_at=(-0.0560, -0.0300, -0.1020), index=[2, 34, 30, 22])
    out["pistol"] = p
    info["pistol"] = {"c": c.tolist(), "d": d.tolist(), "r": 0.019, "err": float(e)}
    # can: open round something as thick as a mug
    p, c, d, e = bar_grip(0.0350, -0.0800, 2.0, thumb_at=(-0.0560, -0.0660, -0.0830))
    p["pinky"] = [0, 24, 17, 20]
    out["can"] = p
    info["can"] = {"c": c.tolist(), "d": d.tolist(), "r": 0.035, "err": float(e)}
    # pinch: a thin stem between thumb, index and middle finger; it points along the fingers and rests on the web of the thumb
    a, b = np.array([-0.0320, -0.0430, -0.1300]), np.array([-0.0450, 0.0110, -0.0440])
    d = (a - b) / np.linalg.norm(a - b)
    p = {}
    for n, off, rows in (("index", (0.0080, 0.0140, -0.006), (30, 30, 14)), ("middle", (0.0175, -0.0060, 0.002), (44, 40, 20))):
        t = a - d * 0.012 + np.array(off)

        def cost(x, n=n, t=t):
            pts, _f = finger(n, [x[3], x[0], x[1], x[2]])
            e = (((pts[3] - t) * 1000) ** 2).sum() + 0.02 * (x[1] - 1.8 * x[2]) ** 2 + 0.3 * x[3] ** 2
            for q in (pts[1], pts[2], (pts[1] + pts[2]) / 2):
                g = axis_dist(q, a, d) - (0.0095 + RADII[n][1])
                e += (g * 1000) ** 2 * 2 if g < 0 else 0
            return e
        x = minimize(cost, (*rows, 0), method="Nelder-Mead", options={"maxiter": 2500}).x
        p[n] = [x[3], x[0], x[1], x[2]]
    p["ring"], p["pinky"] = [0, 50, 48, 26], [2, 56, 50, 28]
    p["thumb"], e = thumb_to(a - d * 0.016 + np.array([-0.0175, -0.0060, 0.004]), a, d, 0.0095)
    out["pinch"] = p
    info["pinch"] = {"c": a.tolist(), "d": d.tolist(), "r": 0.0095, "err": float(e)}
    # both hands under a stone: fingers gently bent
    out["cup"] = {"index": [2, 14, 16, 8], "middle": [0, 18, 18, 10], "ring": [-1, 20, 20, 12], "pinky": [-3, 20, 22, 12], "thumb": [-10, -12, 0, -6, 2, 0, -8, 4, 0]}
    return out, info


if __name__ == "__main__":
    poses, info = solve()
    if "--json" in sys.argv:
        json.dump({"poses": poses, "info": info}, open(sys.argv[sys.argv.index("--json") + 1], "w"))
    print("const POSES := {")
    for n, p in poses.items():
        print('\t"%s": {%s},' % (n, ", ".join('"%s": [%s]' % (f, ", ".join("%.1f" % q for q in row)) for f, row in p.items())))
    print("}")
    for n, i in info.items():
        print("#", n, "bar at", np.round(i["c"], 4).tolist(), "along", np.round(i["d"], 3).tolist(), "r", i["r"], "err %.1f" % i["err"])
