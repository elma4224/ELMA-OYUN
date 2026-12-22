"""The player: a stocky astronaut in a clean, technical work suit (the owner's
choices of 22 December 2026, docs/oyun-plani.md section 6). Hard plates over
padded cloth, bellows in the joints, a pack with tanks, hoses, a wrist screen,
and a helmet whose two panes slide back behind the head.

    /opt/pyenv/bin/python tools/people/player.py <folder> [m f] [--fine]     pictures
    /opt/pyenv/bin/python tools/people/player.py <folder> --game            the suit for build_player.py --bake
    bash tools/blender/blender.sh tools/blender/build_player.py -- --src <folder> --draft <folder>

Godot axes, metres; the person looks toward +z, so the own left side is +x.
Slots are the surfaces the player colours: Suit (cloth), Plate, Accent, Glove;
Fixed keeps its own colours, Light shines, Glass is glass.
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf as S  # noqa: E402
from people import hexc, mix  # noqa: E402
from sdf import V, cone, ell, mirror, noise, rot, ss, step01, su  # noqa: E402
from shapes import PLAIN, Limb, curve, frame, hoop, line, march, merge, outline, path, rbox, ribs, rod, smax  # noqa: E402

GREY = 0.80                                     # what the player colours is painted this light
DARK, INKY, STEEL, SOFT = hexc("2b3342"), hexc("1d2430"), hexc("8f979f"), hexc("4a5568")
RUBBER = hexc("23272f")

# the frame every body shares: joints of the left side (+x), metres
SHOULDER, ELBOW, WRIST = (0.206, 1.372, -0.014), (0.330, 1.142, -0.020), (0.424, 0.920, 0.036)
HIP, KNEE, ANKLE = (0.102, 0.850, 0.000), (0.121, 0.480, 0.010), (0.130, 0.128, -0.018)
EAR = (0.0, 1.605, -0.006)                      # the helmet turns about this axis
NECK = (0.0, 1.452, -0.020)
R_GLASS, X_GLASS = 0.188, 0.174
TILT = rot(x=10)                                # the neck ring leans forward

BODIES = {
    "m": dict(chest=1.0, waist=1.0, hip=1.0, limb=1.06, wide=1.0),
    "f": dict(chest=0.945, waist=0.90, hip=1.035, limb=1.0, wide=0.955),
}


def grey(v, amount=0.05, scale=70.0, seed=2):
    """The light paint under a chosen colour, a little uneven."""
    return np.full((len(v), 3), GREY, np.float32) * (1 - amount / 2 + amount * noise(v, scale, seed))[:, None]


def flat(c):
    return lambda v, n: np.broadcast_to(np.asarray(c, np.float32), v.shape).copy()


def uneven(c, amount=0.12, scale=60.0, seed=3):
    c = np.asarray(c, np.float32)
    return lambda v, n: c * (1 - amount / 2 + amount * noise(v, scale, seed))[:, None]


class Suit:
    def __init__(self, kind="m", fine=False):
        self.kind, self.fine = kind, fine
        self.o = BODIES[kind]
        self.parts = []
        w = self.o["wide"]
        self.shoulder = np.array(SHOULDER) * (w, 1, 1)
        self.elbow = np.array(ELBOW) * (w, 1, 1)
        self.wrist = np.array(WRIST) * (w, 1, 1)
        self.hip, self.knee, self.ankle = np.array(HIP), np.array(KNEE), np.array(ANKLE)
        self.arm = Limb(self.shoulder, self.elbow)
        self.fore = Limb(self.elbow, self.wrist)
        self.thigh = Limb(self.hip, self.knee)
        self.shin = Limb(self.knee, self.ankle)

    # --- bookkeeping ----------------------------------------------------------------------

    def add(self, name, kind, slot, v, f, col, w="root", rough=0.6, glow=0.0, both=False):
        c = np.clip(col(v, S.normals(v, f)), 0, 1).astype(np.float32)
        p = {"name": name, "kind": kind, "slot": slot, "v": v, "f": f, "col": c, "rough": rough, "glow": glow, "w": w}
        self.parts.append(p)
        if both:
            q = dict(p)
            q["name"] = name[:-2] + "_r" if name.endswith("_l") else name + "_r"
            q["v"], q["f"] = v * V(-1, 1, 1), f[:, ::-1].copy()
            q["w"] = w[:-2] + "_r" if w.endswith("_l") else w
            self.parts.append(q)
        return p

    def solid(self, name, kind, slot, fn, lo, hi, col, h=0.0030, **kw):
        v, f = S.mesh(fn, lo, hi, h * (0.62 if self.fine else 1.0))
        return self.add(name, kind, slot, v, f, col, **kw)

    def stud(self, base, start, way, build, h=0.0009):
        """Small thing set on a surface: build(q) gets points in its own frame
        (z out of the surface) and returns a distance."""
        c, n = march(base, start, way)
        m = frame(n)
        lo, hi = c - 0.035, c + 0.035
        return S.mesh(lambda p: build((p - c.astype(np.float32)) @ m), lo, hi, h)

    # --- the cloth body ---------------------------------------------------------------------

    def torso(self, p):
        o = self.o
        q = mirror(p)
        d = ell(p, (0, 1.250, -0.006), (0.176 * o["chest"], 0.185, 0.128 * o["chest"]))
        d = su(d, cone(q, (0.050, 1.392, -0.016), (0.180 * o["wide"], 1.366, -0.014), 0.066, 0.070), 0.06)
        d = su(d, ell(p, (0, 1.050, 0.002), (0.150 * o["waist"], 0.150, 0.124 * o["waist"])), 0.09)
        d = su(d, ell(p, (0, 0.905, -0.006), (0.166 * o["hip"], 0.112, 0.136 * o["hip"])), 0.08)
        return d

    def shell(self, p):
        """The smooth barrel the chest plates are pressed over."""
        o = self.o
        d = ell(p, (0, 1.262, 0.004), (0.186 * o["chest"], 0.182, 0.148 * o["chest"]))
        d = su(d, ell(p, (0, 1.300, 0.040), (0.150 * o["chest"], 0.120, 0.120 * o["chest"])), 0.05)
        if self.kind == "f":
            d = su(d, ell(p, (0, 1.272, 0.075), (0.120, 0.075, 0.088)), 0.05)
        return su(d, self.torso(p), 0.03)

    def cloth(self):
        def torso(p):
            f = 0.0030 * np.sin(p[:, 1] * 120 + 7 * noise(p, 13.0, 3)) * step01(np.abs(p[:, 1] - 1.02), 0.07, 0.10)
            return smax(self.torso(p) + f, 0.86 - p[:, 1], 0.02)
        self.solid("Torso", "cloth", "Suit", torso, (-0.30, 0.78, -0.20), (0.30, 1.52, 0.20), lambda v, n: grey(v), 0.0040, w="chest")

        def waist(p):
            y = p[:, 1]
            return smax(self.torso(p) - 0.010 - ribs(y, 0.0215, 0.0052, 0.4), np.abs(y - 1.032) - 0.066, 0.010)
        self.solid("Waist", "rubber", "Fixed", waist, (-0.24, 0.95, -0.20), (0.24, 1.12, 0.20), uneven(DARK), 0.0024, w="spine")

        # upper arm: two padded rolls between seams
        def roll(cuts, deep):
            def bump(t, a, p):
                out = 0.0030 * (noise(p, 26.0, 5) - 0.5) + 0.0022 * np.sin(t * 175 + 1.4 * np.sin(a + 0.7) + 5 * noise(p, 14.0, 2))
                for c in cuts:
                    out = out - deep * np.exp(-(((t - c) / 0.0052) ** 2))
                return out
            return bump
        k = self.o["limb"]
        prof = [(-0.05, 0.074 * k), (0.03, 0.081 * k), (0.09, 0.077 * k), (0.135, 0.079 * k), (0.185, 0.071 * k), (0.25, 0.064 * k)]
        up = roll((0.098, 0.186), 0.0062)
        lo, hi = np.minimum(self.shoulder, self.elbow) - 0.11, np.maximum(self.shoulder, self.elbow) + 0.11
        self.solid("Arm_l", "cloth", "Suit", lambda p: self.arm.body(p, prof, -0.06, 0.222, 0.016, up), lo, hi, lambda v, n: self._seams(v, self.arm, (0.098, 0.186), (-1.9, 1.35)), 0.0030, w="arm_l", both=True)
        # elbow bellows
        ln = self.arm.len

        def elbow(p):
            t, r, a = self.arm.at(p)
            t2, r2, a2 = self.fore.at(p)
            d1 = smax((r - 0.0615 * k - ribs(t, 0.0165, 0.0042)) * 0.9, np.maximum(0.190 - t, t - ln - 0.02), 0.008)
            d2 = smax((r2 - 0.0615 * k - ribs(t2, 0.0165, 0.0042, 1.2)) * 0.9, np.maximum(-0.02 - t2, t2 - 0.075), 0.008)
            return su(su(d1, d2, 0.012), ell(p, self.elbow, (0.061 * k,) * 3), 0.006)
        lo, hi = self.elbow - 0.13, self.elbow + 0.13
        self.solid("Elbow_l", "rubber", "Fixed", elbow, lo, hi, uneven(DARK), 0.0024, w="fore_l", both=True)

        # thigh
        prof = [(-0.09, 0.088 * k), (0.02, 0.108 * k), (0.11, 0.107 * k), (0.19, 0.100 * k), (0.28, 0.089 * k), (0.35, 0.080 * k)]
        up = roll((0.120, 0.226), 0.0068)
        lo, hi = np.minimum(self.hip, self.knee) - 0.14, np.maximum(self.hip, self.knee) + 0.14
        self.solid("Thigh_l", "cloth", "Suit", lambda p: smax(self.thigh.body(p, prof, -0.075, 0.292, 0.018, up), 0.0012 - p[:, 0], 0.006), lo, hi,
                   lambda v, n: self._seams(v, self.thigh, (0.120, 0.226), (1.75, -1.6)), 0.0034, w="thigh_l", both=True)
        ln2 = self.thigh.len

        def knee(p):
            t, r, a = self.thigh.at(p)
            t2, r2, a2 = self.shin.at(p)
            d1 = smax((r - 0.0790 * k - ribs(t, 0.019, 0.0048)) * 0.9, np.maximum(0.262 - t, t - ln2 - 0.02), 0.009)
            d2 = smax((r2 - 0.0770 * k - ribs(t2, 0.019, 0.0048, 1.0)) * 0.9, np.maximum(-0.02 - t2, t2 - 0.090), 0.009)
            return su(su(d1, d2, 0.014), ell(p, self.knee, (0.078 * k,) * 3), 0.008)
        lo, hi = self.knee - 0.15, self.knee + 0.15
        self.solid("Knee_l", "rubber", "Fixed", knee, lo, hi, uneven(DARK), 0.0027, w="shin_l", both=True)
        # calf
        prof = [(0.05, 0.082 * k), (0.12, 0.092 * k), (0.20, 0.087 * k), (0.30, 0.073 * k), (0.36, 0.072 * k)]
        up = roll((0.205,), 0.0060)
        lo, hi = np.minimum(self.knee, self.ankle) - 0.12, np.maximum(self.knee, self.ankle) + 0.12
        self.solid("Calf_l", "cloth", "Suit", lambda p: self.shin.body(p, prof, 0.066, 0.318, 0.014, up), lo, hi, lambda v, n: self._seams(v, self.shin, (0.205,), (1.9,)), 0.0032, w="shin_l", both=True)

    def _seams(self, v, limb, rings, lengthwise):
        """Sewn seams: a dark line with stitches beside it."""
        t, r, a = limb.at(v)
        c = grey(v, 0.07, 55.0)
        for z0 in rings:
            c = mix(c, c * 0.66, np.exp(-(((t - z0) / 0.0030) ** 2)))
            for o in (-0.0088, 0.0088):
                on = np.abs((a * r / 0.0092) % 1.0 - 0.5) < 0.30
                c = mix(c, np.minimum(c * 1.18, 0.96), np.exp(-(((t - z0 - o) / 0.0013) ** 2)) * on)
        for a0 in lengthwise:
            s = (np.angle(np.exp(1j * (a - a0)))) * r
            c = mix(c, c * 0.70, np.exp(-((s / 0.0020) ** 2)))
            on = np.abs((t / 0.0092) % 1.0 - 0.5) < 0.30
            c = mix(c, np.minimum(c * 1.18, 0.96), np.exp(-(((np.abs(s) - 0.0072) / 0.0012) ** 2)) * on)
        return c

    # --- plates ----------------------------------------------------------------------------------

    def chest(self):
        o = self.o
        k = o["chest"]
        half = [(0.0, 1.352), (0.062, 1.360), (0.108, 1.405), (0.142, 1.398), (0.146, 1.345), (0.158, 1.290), (0.166, 1.225), (0.150, 1.170), (0.090, 1.140), (0.0, 1.128)]
        pts = [(x * k, y) for x, y in half] + [(-x * k, y) for x, y in half[-2:0:-1]]
        box = [(0.047, 1.262), (0.047, 1.176), (-0.047, 1.176), (-0.047, 1.262)]

        def mask(p):
            return outline(p[:, 0], p[:, 1], pts, 0.010)
        ridge = [(-0.150 * k, 1.292), (-0.072, 1.284), (-0.058, 1.262), (-0.058, 1.140)]

        def plate(p):
            x, y = np.abs(p[:, 0]), p[:, 1]
            h = self.shell(p)
            d = smax(h - 0.0215 - 0.0060 * np.exp(-((x / 0.020) ** 2)) * step01(y, 1.29, 1.33), mask(p), 0.013)
            d = smax(d, -(h - 0.0095), 0.003)
            d = smax(d, -p[:, 2], 0.004)
            # the joint between upper and lower half, and the seat of the control box
            d = d + line(path(x, y, [(-a, b) for a, b in ridge]), 0.0021, 0.0042)
            return ss(d, np.maximum(outline(p[:, 0], y, box, 0.008), -(h - 0.013)), 0.004)
        self.chest_fn = plate

        def col(v, n):
            c = grey(v, 0.04)
            x, y = np.abs(v[:, 0]), v[:, 1]
            return mix(c, c * 0.52, np.exp(-((path(x, y, [(-a, b) for a, b in ridge]) / 0.0022) ** 2)) * (n[:, 2] > 0))
        self.solid("Chest", "plate", "Plate", plate, (-0.21, 1.10, -0.02), (0.21, 1.44, 0.26), col, 0.0024, w="chest", rough=0.40)
        # a coloured wedge along the upper edge of the lower half
        def wedge(p):
            x, y = np.abs(p[:, 0]), p[:, 1]
            m = outline(x, y, [(0.074, 1.272), (0.150 * k, 1.279), (0.153 * k, 1.262), (0.074, 1.252)], 0.002)
            return smax(plate(p) - 0.0024, m, 0.0022)
        self.solid("ChestMark", "plate", "Accent", wedge, (-0.20, 1.23, 0.02), (0.20, 1.30, 0.24), lambda v, n: grey(v, 0.04), 0.0020, w="chest", rough=0.42)

        # the ship's badge: a darkened sun, the light coming back round its edge
        bc, bn = march(plate, (0.088, 1.330, 0.4), (0, 0, -1))
        bm = frame(bn)
        self.badge_at = (bc, bm)

        def badge(p):
            q = (p - bc.astype(np.float32)) @ bm
            r = np.hypot(q[:, 0], q[:, 1])
            d = smax(r - 0.0235, np.abs(q[:, 2] - 0.0005) - 0.0030, 0.0014)
            return d + line(r - 0.0192, 0.0008, 0.0010)

        def badge_col(v, n_):
            q = (v - bc.astype(np.float32)) @ bm
            x, y, r = q[:, 0] / 0.0235, q[:, 1] / 0.0235, np.hypot(q[:, 0], q[:, 1]) / 0.0235
            out = np.broadcast_to(hexc("202b42"), v.shape).copy()
            sun = (np.hypot(x, y) < 0.57) & (np.hypot(x + 0.036, y + 0.036) > 0.415)       # a whole ring, broad on one side
            k = 0.36
            a, b = (x - k + y - k) * 0.7071, (y - k - x + k) * 0.7071                       # the flash, set slantwise
            star = (np.abs(a) / 0.44 + np.abs(b) / 0.13 < 1) | (np.abs(b) / 0.36 + np.abs(a) / 0.13 < 1)
            out = mix(out, hexc("f1e4c6"), (sun | star) & (r < 0.80))
            return mix(out, STEEL, (r > 0.84) & (n_ @ bn.astype(np.float32) > -0.2))
        self.solid("Badge", "metal", "Fixed", badge, bc - 0.030, bc + 0.030, badge_col, 0.00075, w="chest", rough=0.34)

        # control box in its seat
        c, n = march(self.shell, (0, 1.219, 0.4), (0, 0, -1))
        m = frame(n)
        c = c + n * 0.017

        def control(p):
            q = (p - c.astype(np.float32)) @ m
            d = rbox(q, (0, 0, 0), (0.0465, 0.0425, 0.016), 0.0085)
            d = ss(d, rbox(q, (0, 0.0145, 0.017), (0.0335, 0.0165, 0.0035), 0.003), 0.0015)          # display
            for x in (-0.026, 0.026):
                d = su(d, rod(q, (x, -0.0205, 0.010), (x, -0.0205, 0.0235), 0.0098, 0.0025), 0.002)
            for i in range(3):
                d = su(d, rbox(q, (-0.0095 + 0.0095 * i, -0.0205, 0.0165), (0.0032, 0.0085, 0.0030), 0.0014), 0.0012)
            return d

        def control_col(v, n_):
            q = (v - c.astype(np.float32)) @ m
            out = uneven(INKY, 0.10)(v, n_)
            knob = np.minimum(np.hypot(q[:, 0] - 0.026, q[:, 1] + 0.0205), np.hypot(q[:, 0] + 0.026, q[:, 1] + 0.0205))
            out = mix(out, STEEL, (knob < 0.0104) & (q[:, 2] > 0.0172))
            mark = (np.abs(q[:, 0] - 0.026) < 0.0011) & (q[:, 1] > -0.0205) & (knob < 0.0104)
            return mix(out, hexc("c9551f"), mark & (q[:, 2] > 0.0172))
        self.solid("Control", "rubber", "Fixed", control, (-0.07, 1.15, 0.05), (0.07, 1.29, 0.26), control_col, 0.0015, w="chest", rough=0.45)

        def display(p):
            q = (p - c.astype(np.float32)) @ m
            return rbox(q, (0, 0.0145, 0.0140), (0.0325, 0.0155, 0.0012), 0.001)
        self.solid("Display", "light", "Light", display, (-0.07, 1.18, 0.05), (0.07, 1.29, 0.26), self._display_col(c, m), 0.0011, w="chest", rough=0.25, glow=1.6)

        # yokes: straps from the plate over the shoulders to the pack
        def yoke(p):
            q = mirror(p)
            x0 = 0.112 + 0.010 * step01(p[:, 2], 0.05, -0.10)
            band = np.maximum(np.abs(q[:, 0] - x0) - 0.026, 1.330 - p[:, 1])
            return smax(smax(self.torso(p) - 0.0150, band, 0.007), -(self.torso(p) - 0.002), 0.003)
        self.solid("Yoke", "rubber", "Fixed", yoke, (-0.17, 1.32, -0.18), (0.17, 1.50, 0.17), uneven(SOFT, 0.10), 0.0026, w="chest", rough=0.7)
        # belly: two narrow plates under the chest, like the scales of a fish
        for i, (y0, y1, x) in enumerate(((1.118, 1.068, 0.112), (1.072, 1.024, 0.098))):
            def scale(p, y0=y0, y1=y1, x=x, i=i):
                m2 = outline(p[:, 0], p[:, 1], [(x * k, y0), (x * k * 0.92, y1 + 0.010), (0.0, y1 - 0.004), (-x * k * 0.92, y1 + 0.010), (-x * k, y0)], 0.008)
                t = self.torso(p)
                return smax(smax(smax(t - 0.0275 + 0.0035 * i, m2, 0.010), -p[:, 2], 0.004), -(t - 0.0172 + 0.0020 * i), 0.003)
            self.solid("Belly%d" % i, "plate", "Plate", scale, (-0.16, 0.99, 0.0), (0.16, 1.15, 0.22), lambda v, n: grey(v, 0.04), 0.0024, w="spine", rough=0.40)

    def _display_col(self, c, m):
        def fn(v, n):
            q = (v - c.astype(np.float32)) @ m
            x, y = q[:, 0], q[:, 1] - 0.0145
            out = np.broadcast_to(hexc("10303a"), v.shape).copy()
            on = hexc("a8e6ea")
            beat = 0.0065 * np.exp(-(((x + 0.004) / 0.0022) ** 2)) - 0.0045 * np.exp(-(((x - 0.0010) / 0.0020) ** 2))
            out = mix(out, on, (np.abs(y - 0.002 - beat) < 0.0010) & (np.abs(x) < 0.027))
            return mix(out, on * 0.75, (np.abs(y + 0.0095) < 0.0012) & (x > -0.027) & (x < 0.011))
        return fn

    def shoulders(self):
        c = self.shoulder + np.array([0.018, 0.006, 0.0])
        way = np.array([-0.52, -0.854, 0.0])

        def dome(p, grow=0.0):
            return ell(p, c, (0.092 + grow, 0.095 + grow, 0.098 + grow))

        out_ = np.array([0.86, 0.51, 0.0], np.float32)                      # the middle of the outer face
        up_ = np.array([-0.51, 0.86, 0.0], np.float32)
        field = [(-0.036, 0.024), (0.036, 0.024), (0.047, 0.0), (0.036, -0.026), (-0.036, -0.026), (-0.047, 0.0)]

        def face(p):
            q = p - c.astype(np.float32)
            return q[:, 2], q @ up_, q @ out_

        def cap(p):
            t = (p - c.astype(np.float32)) @ way.astype(np.float32)
            rim = 0.030
            a, b, o_ = face(p)
            d = smax(dome(p, 0.010), t - rim, 0.012)
            d = smax(d, -dome(p, -0.004), 0.004)
            d = d + line(t - rim + 0.017, 0.0018, 0.0026)
            m2 = np.where(o_ > 0, outline(a, b, field, 0.005), 0.05)
            d = d + 0.0022 * step01(m2, 0.0010, -0.0010)                       # a shallow field
            for x in (-0.057, 0.057):                                         # two screws
                r = np.where(o_ > 0, np.hypot(a - x, b + 0.002), 0.05)
                d = d + line(r - 0.0052, 0.0008, 0.0016) + 0.0012 * step01(np.maximum(np.abs(b + 0.002 - (a - x) * 0.6) - 0.0008, r - 0.0042), 0.0004, -0.0004)
            return d

        def mark(p):
            """Coloured plate in the field, with three slots."""
            a, b, o_ = face(p)
            m2 = np.where(o_ > 0, outline(a, b, [(x * 0.86, y * 0.82) for x, y in field], 0.004), 0.05)
            d = smax(np.abs(dome(p, 0.0092)) - 0.0022, m2, 0.0016)
            for i in (-1, 0, 1):
                s_ = np.maximum(np.abs(a - 0.0125 * i - b * 0.35) - 0.0022, np.abs(b) - 0.0110)
                d = smax(d, -np.where(o_ > 0, s_, 0.05), 0.0010)
            return d

        def lame(p):
            t = (p - c.astype(np.float32)) @ way.astype(np.float32)
            d = smax(dome(p, 0.0015), np.maximum(t - 0.062, 0.010 - t), 0.010)
            return smax(d, -dome(p, -0.010), 0.004)
        lo, hi = c - 0.13, c + 0.13

        def col(v, n):
            t = (v - c.astype(np.float32)) @ way.astype(np.float32)
            g = grey(v, 0.04)
            a, b, o_ = face(v)
            m2 = np.where(o_ > 0, outline(a, b, field, 0.005), 0.05)
            g = mix(g, INKY, (m2 < -0.0004) * 0.92)
            screw = np.where(o_ > 0, np.hypot(np.abs(a) - 0.057, b + 0.002), 0.05)
            g = mix(g, STEEL, (screw < 0.0050) * 0.9)
            g = mix(g, g * 0.5, np.exp(-(((screw - 0.0054) / 0.0009) ** 2)))
            return mix(g, g * 0.55, np.exp(-(((t - 0.013) / 0.0016) ** 2)) * (dome(v, 0.004) > 0))
        self.solid("Cap_l", "plate", "Plate", cap, lo, hi, col, 0.0016, w="cap_l", rough=0.40, both=True)
        self.solid("CapMark_l", "plate", "Accent", mark, lo, hi, lambda v, n: grey(v, 0.04), 0.0013, w="cap_l", rough=0.42, both=True)
        self.solid("Lame_l", "plate", "Accent", lame, lo, hi, lambda v, n: grey(v, 0.04), 0.0024, w="arm_l", rough=0.42, both=True)

    def forearms(self):
        k = self.o["limb"]
        L = self.fore
        prof = [(0.035, 0.0720 * k), (0.060, 0.0745 * k), (0.090, 0.0710 * k), (0.150, 0.0650 * k), (0.200, 0.0600 * k), (0.235, 0.0585 * k)]
        side = 1.42

        def cuff(p):
            t, r, a = L.at(p)
            d = L.body(p, prof, 0.048 + 0.010 * np.cos(a), 0.212, 0.009)
            lip = np.exp(-(((t - 0.058 - 0.010 * np.cos(a)) / 0.0085) ** 2))
            d = d - 0.0032 * lip
            for s in (-side, side):                                          # the two halves of the shell
                d = d + line(np.angle(np.exp(1j * (a - s))) * r, 0.0017, 0.0034)
            return d + line(t - 0.170, 0.0017, 0.0030)
        self.cuff_fn = cuff

        def col(v, n):
            t, r, a = L.at(v)
            g = grey(v, 0.04)
            dark = np.exp(-(((t - 0.170) / 0.0017) ** 2))
            for s in (-side, side):
                dark = np.maximum(dark, np.exp(-((np.angle(np.exp(1j * (a - s))) * r / 0.0017) ** 2)))
            return mix(g, g * 0.52, dark)
        lo, hi = np.minimum(self.elbow, self.wrist) - 0.10, np.maximum(self.elbow, self.wrist) + 0.10
        self.solid("Fore_l", "plate", "Plate", cuff, lo, hi, col, 0.0021, w="fore_l", rough=0.40, both=True)

        def band(p):
            t, r, a = L.at(p)
            return smax(L.body(p, prof, 0.177, 0.196, 0.003) - 0.0022, np.maximum(0.177 - t, t - 0.196), 0.002)
        self.solid("ForeBand_l", "plate", "Accent", band, lo, hi, lambda v, n: grey(v, 0.04), 0.0021, w="fore_l", rough=0.42, both=True)

        def ring(p):
            t, r, a = L.at(p)
            d = L.body(p, [(0.20, 0.0555), (0.24, 0.0555)], 0.2135, 0.2370, 0.004)
            for i in range(3):                                               # locking tabs
                q = np.angle(np.exp(1j * (a - 0.7 - i * 2 * math.pi / 3)))
                d = su(d, np.maximum(np.maximum(np.abs(q) * 0.055 - 0.0085, np.abs(t - 0.2250) - 0.0070), np.abs(r - 0.056) - 0.0042) - 0.0012, 0.002)
            return d
        self.solid("Wrist_l", "metal", "Fixed", ring, lo, hi, uneven(STEEL, 0.08), 0.0017, w="fore_l", rough=0.34, both=True)

        # elbow pad, wrapped round the back of the joint
        A = self.arm

        def pad(p):
            t, r, a = A.at(p)
            t = t - A.len + 0.004
            b = np.angle(np.exp(1j * (a - math.pi)))
            u = b * 0.075
            mk = outline(u, t, [(-0.030, -0.052), (0.030, -0.052), (0.050, -0.018), (0.050, 0.018), (0.030, 0.052), (-0.030, 0.052), (-0.050, 0.018), (-0.050, -0.018)], 0.008)
            R = 0.0745 * k + 0.0100 * np.exp(-((u / 0.036) ** 2) - ((t / 0.038) ** 2))
            d = smax(smax((r - R) * 0.95, mk, 0.010), -(r - R + 0.0105), 0.003)
            return d + line(outline(u, t, [(-0.018, -0.032), (0.018, -0.032), (0.030, 0.0), (0.018, 0.032), (-0.018, 0.032), (-0.030, 0.0)], 0.004), 0.0016, 0.0026) * (r > R - 0.006)
        self.solid("ElbowPad_l", "plate", "Plate", pad, self.elbow - 0.13, self.elbow + 0.13, lambda v, n: grey(v, 0.04), 0.0021, w="elbow_l", rough=0.42, both=True)

    def screen(self):
        """The wrist screen on the left forearm: it faces the eyes when the arm
        is bent, so it sits on the upper side."""
        L = self.fore
        ang = 0.35
        c = L.point(0.118, 0.0655 * self.o["limb"], ang)
        n = L.x * math.sin(ang) + L.z * math.cos(ang)
        y = -L.y
        x = np.cross(y, n)
        m = np.stack([x, y, n], 1).astype(np.float32)
        self.screen_at = (c, m)

        def case(p):
            q = (p - c.astype(np.float32)) @ m
            d = rbox(q, (0, 0, 0.004), (0.040, 0.050, 0.0145), 0.0085)
            d = su(d, rbox(q, (0, 0, -0.012), (0.050, 0.042, 0.012), 0.008), 0.008)
            d = ss(d, rbox(q, (0, 0.007, 0.0195), (0.0315, 0.0335, 0.0030), 0.0025), 0.0012)
            for i in range(3):                                               # keys under the glass
                d = su(d, rbox(q, (-0.020 + 0.020 * i, -0.0385, 0.0185), (0.0075, 0.0042, 0.0024), 0.0014), 0.0010)
            return d
        lo, hi = c - 0.085, c + 0.085

        def col(v, n_):
            q = (v - c.astype(np.float32)) @ m
            out = uneven(INKY, 0.10)(v, n_)
            key = (np.abs(q[:, 1] + 0.0385) < 0.0046) & (q[:, 2] > 0.0188)
            return mix(out, hexc("c9551f"), key & (q[:, 0] < -0.010))
        self.solid("Watch", "rubber", "Fixed", case, lo, hi, col, 0.0014, w="fore_l", rough=0.45)

        def glass(p):
            q = (p - c.astype(np.float32)) @ m
            return rbox(q, (0, 0.007, 0.0172), (0.0305, 0.0325, 0.0010), 0.0009)

        def glass_col(v, n_):
            q = (v - c.astype(np.float32)) @ m
            x, y = q[:, 0], q[:, 1] - 0.007
            on, out = hexc("a8e6ea"), np.broadcast_to(hexc("0f2a33"), v.shape).copy()
            for i, (y0, full, tint) in enumerate(((0.018, 0.86, on), (0.006, 0.62, hexc("e9b45c")))):
                rail = (np.abs(y - y0) < 0.0030) & (np.abs(x) < 0.0250)
                out = mix(out, tint * 0.25, rail)
                out = mix(out, tint, rail & (x < -0.0250 + 0.05 * full))
            for j, dx in enumerate((-0.021, -0.011, -0.001)):               # three digits
                seg = (np.abs(np.abs(x - dx) - 0.0030) < 0.0011) & (np.abs(y + 0.0125) < 0.0072)
                bar = (np.abs(x - dx) < 0.0040) & (np.minimum(np.abs(y + 0.0125 - 0.0062), np.abs(y + 0.0125 + 0.0062)) < 0.0011)
                out = mix(out, on, seg | bar)
            return out
        self.solid("WatchGlass", "light", "Light", glass, lo, hi, glass_col, 0.0010, w="fore_l", rough=0.2, glow=1.5)

    def belt(self):
        o = self.o
        rx, rz, y0 = 0.176 * o["hip"], 0.150 * o["hip"], 0.948

        def belt(p):
            d = hoop(p, (0, y0, -0.004), 1.0, 0.0, 0.0, 0.0) * 0 + hoop(p * V(1 / rx, 1, 1 / rz), (0, y0, -0.004 / rz), 1.0, 0.075, 0.0265, 0.0) * min(rx, rz)
            q = np.sqrt((p[:, 0] / rx) ** 2 + ((p[:, 2] + 0.004) / rz) ** 2)
            rad = (q - 1.0) * (rx + rz) * 0.5
            d = _box2(np.abs(rad) - 0.0095, np.abs(p[:, 1] - y0) - 0.0265, 0.006)
            a = np.arctan2(p[:, 0] / rx, (p[:, 2] + 0.004) / rz)
            for i in range(12):
                s = np.angle(np.exp(1j * (a - (i + 0.5) * math.pi / 6))) * 0.16
                d = d + line(s, 0.0018, 0.0036)
            return d
        self.solid("Belt", "rubber", "Fixed", belt, (-0.23, 0.90, -0.20), (0.23, 1.00, 0.20), uneven(INKY, 0.12), 0.0022, w="hips", rough=0.55)
        z = rz - 0.004

        def buckle(p):
            q = p - V(0, y0, z + 0.012)
            d = rbox(q, (0, 0, 0), (0.040, 0.0335, 0.0105), 0.0085)
            r = np.hypot(q[:, 0], q[:, 1])
            d = d + line(r - 0.0215, 0.0018, 0.0024) * (q[:, 2] > 0)
            return ss(d, ell(q, (0.0055, 0.0055, 0.0195), (0.0150, 0.0150, 0.0110)), 0.0015)
        self.solid("Buckle", "metal", "Fixed", buckle, (-0.06, 0.90, 0.10), (0.06, 1.00, 0.20), uneven(STEEL, 0.08), 0.0016, w="hips", rough=0.34)
        # clips the tools hang from: left side, right side
        clips = []
        for a in (0.92, 1.55, 2.18):
            c = np.array([math.sin(a) * (rx + 0.0135), y0, math.cos(a) * (rz + 0.0135) - 0.004])
            n = np.array([math.sin(a) / rx, 0, math.cos(a) / rz])
            m = frame(n / np.linalg.norm(n))

            def clip(p, c=c, m=m):
                q = (p - c.astype(np.float32)) @ m
                d = rbox(q, (0, 0.002, 0), (0.0165, 0.0290, 0.0060), 0.0040)
                d = su(d, rbox(q, (0, -0.0170, 0.0085), (0.0100, 0.0100, 0.0065), 0.0035), 0.003)
                return ss(d, rbox(q, (0, 0.0130, 0.006), (0.0080, 0.0070, 0.0050), 0.002), 0.0015)
            clips.append(S.mesh(clip, c - 0.04, c + 0.04, 0.0017 * (0.62 if self.fine else 1.0)))
        v, f = merge(clips)
        self.add("Clips_l", "metal", "Fixed", v, f, uneven(STEEL, 0.08), w="hips", rough=0.36, both=True)

        # hip plates over the top of the thighs
        def tasset(p):
            t, side, fwd = self.thigh.flat(p)
            a = np.arctan2(side, fwd)
            r = np.hypot(side, fwd)
            s = np.angle(np.exp(1j * (a - 1.18))) * 0.115
            m = outline(s, t, [(-0.064, 0.012), (-0.060, 0.118), (0.0, 0.146), (0.060, 0.118), (0.064, 0.012)], 0.010)
            flare = 0.1235 * o["limb"] + 0.010 * step01(t, 0.02, 0.13)
            d = smax(np.abs(r - flare) - 0.0065, m, 0.009)
            return d + line(outline(s, t, [(-0.045, 0.030), (-0.042, 0.106), (0.0, 0.126), (0.042, 0.106), (0.045, 0.030)], 0.006), 0.0016, 0.0024) * (r > flare)
        lo, hi = self.hip + np.array([-0.06, -0.20, -0.17]), self.hip + np.array([0.18, 0.06, 0.18])

        def hanger(p):
            """Two webbing loops from the belt to the plate."""
            t, side, fwd = self.thigh.flat(p)
            a = np.arctan2(side, fwd)
            r = np.hypot(side, fwd)
            s_ = np.angle(np.exp(1j * (a - 1.18))) * 0.115
            R = np.interp(t, [-0.10, -0.075, 0.030], [0.090, 0.096, 0.1235 * o["limb"] + 0.0085])
            d = _box2(np.abs(r - R) - 0.0028, np.abs(np.abs(s_) - 0.030) - 0.0115, 0.002)
            return smax(d, np.maximum(-0.088 - t, t - 0.034), 0.003)
        self.solid("Hanger_l", "rubber", "Fixed", hanger, lo + (0, 0, 0), hi + (0, 0.06, 0), uneven(INKY, 0.12), 0.0020, w="tasset_l", rough=0.7, both=True)
        self.solid("Tasset_l", "plate", "Plate", tasset, lo, hi, lambda v, n: grey(v, 0.04), 0.0024, w="tasset_l", rough=0.40, both=True)

    def legs(self):
        k = self.o["limb"]
        # knee cap, wrapped round the front of the joint
        c = self.knee

        def cap(p):
            q = p - c.astype(np.float32)
            r, a = np.hypot(q[:, 0], q[:, 2]), np.arctan2(q[:, 0], q[:, 2])
            u, y = a * 0.100, q[:, 1] - 0.004
            mk = outline(u, y, [(0.040, 0.068), (0.066, 0.024), (0.056, -0.046), (0.026, -0.070), (-0.026, -0.070), (-0.056, -0.046), (-0.066, 0.024), (-0.040, 0.068)], 0.010)
            R = 0.0960 * k + 0.0150 * np.exp(-((u / 0.050) ** 2) - ((y / 0.052) ** 2))
            d = smax(smax((r - R) * 0.95, mk, 0.012), -(r - R + 0.0120), 0.003)
            g = outline(u, y, [(0.026, 0.046), (0.044, 0.016), (0.036, -0.032), (0.016, -0.048), (-0.016, -0.048), (-0.036, -0.032), (-0.044, 0.016), (-0.026, 0.046)], 0.005)
            return d + line(g, 0.0018, 0.0030) * (r > R - 0.008)
        self.solid("KneeCap_l", "plate", "Plate", cap, c - 0.15, c + 0.15, lambda v, n: grey(v, 0.04), 0.0022, w="knee_l", rough=0.42, both=True)

        L = self.shin
        prof = [(0.05, 0.0920 * k), (0.12, 0.1010 * k), (0.20, 0.0960 * k), (0.30, 0.0820 * k), (0.36, 0.0800 * k)]

        def guard(p):
            t, r, a = L.at(p)
            s = a * 0.09
            mk = outline(s, t, [(-0.080, 0.084), (-0.052, 0.070), (0.052, 0.070), (0.080, 0.084), (0.092, 0.200), (0.074, 0.300), (-0.074, 0.300), (-0.092, 0.200)], 0.008)
            R = curve(t, prof) + 0.0075 + 0.0075 * np.exp(-((a / 0.22) ** 2))
            d = smax((r - R) * 0.94, mk, 0.011)
            d = smax(d, -(r - R + 0.016), 0.003)
            g = np.minimum(path(np.abs(s), t, [(0.034, 0.070), (0.034, 0.190), (0.058, 0.222), (0.12, 0.222)]), 1.0)
            return d + line(g, 0.0018, 0.0034)

        def col(v, n):
            t, r, a = L.at(v)
            s = np.abs(a * 0.09)
            g = grey(v, 0.04)
            return mix(g, g * 0.52, np.exp(-((path(s, t, [(0.034, 0.070), (0.034, 0.190), (0.058, 0.222), (0.12, 0.222)]) / 0.0018) ** 2)) * (r > 0.085))
        lo, hi = np.minimum(self.knee, self.ankle) - 0.13, np.maximum(self.knee, self.ankle) + 0.13
        self.solid("Shin_l", "plate", "Plate", guard, lo, hi, col, 0.0023, w="shin_l", rough=0.40, both=True)

        def strap(p):
            t, r, a = L.at(p)
            R = curve(t, prof) - 0.004
            d = _box2(np.abs(r - R) - 0.0050, np.minimum(np.abs(t - 0.120), np.abs(t - 0.262)) - 0.0115, 0.003)
            return smax(d, 1.05 - np.abs(a), 0.01)
        self.solid("ShinStrap_l", "rubber", "Fixed", strap, lo, hi, uneven(INKY, 0.12), 0.0022, w="shin_l", rough=0.6, both=True)
        # side pocket on the outer thigh
        T = self.thigh

        def pocket(p):
            t, side, fwd = T.flat(p)
            a0 = 1.42
            u = fwd * math.cos(a0) + side * math.sin(a0)
            w = side * math.cos(a0) - fwd * math.sin(a0)
            q = np.stack([w, -(t - 0.212), u - 0.105 * k], 1)
            d = rbox(q, (0, 0, 0), (0.040, 0.047, 0.021), 0.012)
            d = su(d, rbox(q, (0, 0.030, 0.0095), (0.042, 0.019, 0.0155), 0.006), 0.002)
            return ss(d, rbox(q, (0, 0.030, 0.030), (0.0085, 0.0110, 0.0085), 0.002), 0.0015)
        lo, hi = self.hip + np.array([-0.02, -0.34, -0.14]), self.hip + np.array([0.20, -0.10, 0.14])
        self.solid("Pocket_l", "cloth", "Suit", pocket, lo, hi, lambda v, n: grey(v, 0.07, 55.0), 0.0024, w="thigh_l", both=True)

    def boots(self):
        a = self.ankle
        x0, z0 = a[0] + 0.006, a[2]
        turn = rot(y=7)

        K = 1.10                                                     # a size larger than the rest

        def loc(p):
            return (p - V(x0, 0, z0)) @ turn / K
        foot = [(0.052, 0.176), (0.030, 0.196), (-0.026, 0.196), (-0.052, 0.170), (-0.058, 0.090), (-0.046, 0.010), (-0.046, -0.070), (-0.028, -0.098), (0.030, -0.098), (0.048, -0.070), (0.050, 0.010), (0.062, 0.095)]

        def sole(p):
            q = loc(p)
            o = outline(q[:, 0], q[:, 2], foot, 0.012)
            lift = 0.012 * step01(q[:, 2], 0.120, 0.215) + 0.004 * step01(q[:, 2], -0.060, -0.110)
            y = q[:, 1] - lift
            d = _box2(o - 0.002, np.abs(y - 0.0205) - 0.0205, 0.006)
            # tread: notches round the rim and across the bottom
            s = np.abs((q[:, 2] / 0.0250) % 1.0 - 0.5) * 0.0250
            d = np.maximum(d, -np.maximum(np.maximum(s - 0.0042, y - 0.0150), -(o + 0.012)))
            d = np.maximum(d, -np.maximum(np.maximum(np.abs(q[:, 2] - 0.022) - 0.020, y - 0.0085), -0.07 - q[:, 0]))
            return d + line(y - 0.0305, 0.0018, 0.0028)
        lo, hi = (x0 - 0.13, -0.004, z0 - 0.16), (x0 + 0.14, 0.085, z0 + 0.28)

        def big(fn):
            return lambda p: fn(p) * K
        self.solid("Sole_l", "rubber", "Fixed", big(sole), lo, hi, uneven(RUBBER, 0.16), 0.0023, w="foot_l", rough=0.78, both=True)

        def upper(p):
            q = loc(p)
            d = ell(q, (0.001, 0.058, 0.108), (0.058, 0.050, 0.092))
            d = su(d, ell(q, (0, 0.066, -0.030), (0.053, 0.062, 0.066)), 0.05)
            d = su(d, cone(q, (0, 0.085, -0.004), (0, 0.185, 0.002), 0.062, 0.068), 0.035)
            return smax(d, 0.032 - q[:, 1], 0.006)

        def boot(p):
            q = loc(p)
            f = ribs(q[:, 1] * 0.80 - q[:, 2] * 0.45, 0.017, 0.0032) * np.exp(-(((q[:, 1] - 0.108 - 0.10 * q[:, 2]) / 0.026) ** 2))
            return smax(upper(p) - f, q[:, 1] - 0.176, 0.008)
        self.solid("Boot_l", "rubber", "Fixed", big(boot), (x0 - 0.13, 0.02, z0 - 0.16), (x0 + 0.14, 0.215, z0 + 0.28), uneven(DARK, 0.12), 0.0025, w="foot_l", rough=0.66, both=True)

        def cap(p):
            q = loc(p)
            d = smax(upper(p) - 0.0085, 0.088 + 0.42 * np.maximum(q[:, 1] - 0.05, 0) - q[:, 2], 0.009)
            d = smax(d, 0.040 - q[:, 1], 0.004)
            return d + line(q[:, 2] - 0.104 - 0.42 * np.maximum(q[:, 1] - 0.05, 0), 0.0017, 0.0028)
        self.solid("Toe_l", "plate", "Plate", big(cap), (x0 - 0.13, 0.02, z0 + 0.05), (x0 + 0.14, 0.15, z0 + 0.28), lambda v, n: grey(v, 0.05), 0.0022, w="toe_l", rough=0.44, both=True)

        def counter(p):
            q = loc(p)
            d = smax(upper(p) - 0.0080, q[:, 2] + 0.030 + 0.25 * np.abs(q[:, 1] - 0.075), 0.009)
            d = smax(d, np.maximum(0.040 - q[:, 1], q[:, 1] - 0.118), 0.008)
            return d
        self.solid("Heel_l", "plate", "Accent", big(counter), (x0 - 0.13, 0.02, z0 - 0.16), (x0 + 0.14, 0.16, z0 + 0.03), lambda v, n: grey(v, 0.05), 0.0022, w="foot_l", rough=0.44, both=True)

        def instep(p):
            """Strap with a lever over the foot."""
            q = loc(p)
            s = q[:, 2] - 0.050 + 0.50 * (q[:, 1] - 0.10)
            d = smax(smax(upper(p) - 0.0095, np.maximum(np.abs(s) - 0.0185, 0.044 - q[:, 1]), 0.005), -(upper(p) - 0.002), 0.002)
            d = d + line(np.abs(s) - 0.0135, 0.0013, 0.0014)
            return su(d, rbox(q, (0.0600, 0.0900, 0.0545), (0.0085, 0.0170, 0.0150), 0.005, rot(x=-24)), 0.002)

        def instep_col(v, n):
            q = loc(v)
            return mix(uneven(INKY, 0.12)(v, n), STEEL, rbox(q, (0.0600, 0.0900, 0.0545), (0.0095, 0.0180, 0.0160), 0.005, rot(x=-24)) < 0.0012)
        self.solid("Instep_l", "rubber", "Fixed", big(instep), (x0 - 0.13, 0.03, z0 - 0.04), (x0 + 0.14, 0.20, z0 + 0.17), instep_col, 0.0020, w="foot_l", rough=0.55, both=True)

        def ring(p):
            q = loc(p)
            d = _box2(np.abs(np.hypot(q[:, 0], q[:, 2] - 0.001) - 0.0735) - 0.0080, np.abs(q[:, 1] - 0.182) - 0.0140, 0.005)
            return d + line(q[:, 1] - 0.182, 0.0018, 0.0026)
        self.solid("AnkleRing_l", "metal", "Fixed", big(ring), (x0 - 0.13, 0.16, z0 - 0.12), (x0 + 0.13, 0.235, z0 + 0.12), uneven(STEEL, 0.08), 0.0021, w="shin_l", rough=0.36, both=True)

    # --- the pack -----------------------------------------------------------------------------------

    def pack(self):
        c = np.array([0.0, 1.222, -0.232])

        def main(p):
            q = p - c.astype(np.float32)
            d = rbox(q, (0, 0.010, 0), (0.158, 0.186, 0.082), 0.040)
            d = su(d, rbox(q, (0, -0.150, 0.004), (0.142, 0.070, 0.074), 0.034), 0.02)
            # a sunk field on the back with the vents
            d = ss(d, rbox(q, (0, 0.012, -0.085), (0.098, 0.122, 0.016), 0.012), 0.004)
            d = d + line(q[:, 1] + 0.128, 0.0020, 0.0042)
            return d + line(np.abs(q[:, 0]) - 0.122, 0.0019, 0.0034) * (q[:, 1] > -0.126)

        def col(v, n):
            q = v - c.astype(np.float32)
            g = grey(v, 0.04)
            dark = np.maximum(np.exp(-(((q[:, 1] + 0.128) / 0.0020) ** 2)), np.exp(-(((np.abs(q[:, 0]) - 0.122) / 0.0019) ** 2)) * (q[:, 1] > -0.126))
            return mix(g, g * 0.50, dark)
        self.pack_fn = main
        self.solid("Pack", "plate", "Plate", main, c + (-0.19, -0.25, -0.12), c + (0.19, 0.23, 0.12), col, 0.0026, w="chest", rough=0.42)

        def core(p):
            q = p - c.astype(np.float32)
            d = rbox(q, (0, 0.012, -0.070), (0.096, 0.120, 0.0105), 0.006)
            for i in range(6):                                                # vents
                d = ss(d, rbox(q, (0, -0.088 + 0.0165 * i, -0.0830), (0.062, 0.0040, 0.0060), 0.0028, rot(x=-24)), 0.0015)
            d = ss(d, rbox(q, (0, 0.082, -0.0815), (0.078, 0.026, 0.0035), 0.004), 0.0012)          # name plate seat
            return ss(d, rbox(q, (0, 0.034, -0.0815), (0.078, 0.0095, 0.0045), 0.0035), 0.0012)      # light bar seat
        self.solid("PackCore", "rubber", "Fixed", core, c + (-0.12, -0.13, -0.10), c + (0.12, 0.15, -0.04), uneven(INKY, 0.10), 0.0017, w="chest", rough=0.5)

        def bar(p):
            q = p - c.astype(np.float32)
            d = rbox(q, (0, 0.034, -0.0790), (0.0755, 0.0070, 0.0022), 0.002)
            s = np.abs((q[:, 0] / 0.0190) % 1.0 - 0.5) * 0.0190
            return np.maximum(d, 0.0013 - s)
        self.solid("PackBar", "light", "Light", bar, c + (-0.12, 0.0, -0.10), c + (0.12, 0.07, -0.06), flat(hexc("a8e6ea")), 0.0014, w="chest", glow=2.0, rough=0.3)

        def plate(p):
            q = p - c.astype(np.float32)
            return rbox(q, (0, 0.082, -0.0785), (0.0755, 0.0235, 0.0016), 0.0014)
        self.solid("NamePlate", "plate", "Fixed", plate, c + (-0.12, 0.04, -0.10), c + (0.12, 0.13, -0.06), flat(hexc("e6dcc8")), 0.0014, w="chest", rough=0.5)

        # tanks in the sides, held by two bands
        a, b = c + (0.170, -0.150, 0.004), c + (0.170, 0.110, 0.004)

        def tank(p):
            d = cone(p, a, b, 0.0500, 0.0500)
            return d + line(np.abs(p[:, 1] - a[1] - 0.13) - 0.128, 0.0018, 0.0028)
        self.solid("Tank_l", "plate", "Accent", tank, a - 0.07, b + 0.07, lambda v, n: grey(v, 0.04), 0.0025, w="chest", rough=0.36, both=True)

        def bands(p):
            q = p - V(*a)
            r = np.hypot(q[:, 0], q[:, 2])
            d = _box2(np.abs(r - 0.0515) - 0.0038, np.minimum(np.abs(q[:, 1] - 0.052), np.abs(q[:, 1] - 0.208)) - 0.0105, 0.002)
            top = rod(p, b + (0, 0.044, 0), b + (0, 0.064, 0), 0.0180, 0.004)
            return su(d, top, 0.002)
        self.solid("Bands_l", "metal", "Fixed", bands, a - 0.07, b + 0.09, uneven(STEEL, 0.08), 0.0020, w="chest", rough=0.36, both=True)

        def grip(p):
            """Carrying handle on top."""
            pts = [c + (-0.060, 0.186, -0.030), c + (-0.056, 0.216, -0.034), c + (0.0, 0.222, -0.035), c + (0.056, 0.216, -0.034), c + (0.060, 0.186, -0.030)]
            return S.chain(p, pts, [0.0095, 0.0095, 0.0105, 0.0095, 0.0095], sub=6)
        self.solid("Grip", "rubber", "Fixed", grip, c + (-0.09, 0.15, -0.07), c + (0.09, 0.25, 0.01), uneven(INKY, 0.1), 0.0021, w="chest", rough=0.6)

        def aerial(p):
            q = p - (c + (-0.128, 0.176, -0.020)).astype(np.float32)
            d = rod(q, (0, 0, 0), (0, 0.030, 0), 0.0110, 0.003)
            d = su(d, cone(q, (0, 0.03, 0), (0, 0.118, 0), 0.0042, 0.0028), 0.004)
            return su(d, ell(q, (0, 0.124, 0), (0.0068, 0.0085, 0.0068)), 0.002)
        self.solid("Aerial", "metal", "Fixed", aerial, c + (-0.16, 0.15, -0.05), c + (-0.09, 0.33, 0.02), uneven(STEEL, 0.08), 0.0017, w="chest", rough=0.4)

        # hoses: pack, round the ribs, into the control box
        pts = [(0.128, 1.128, -0.185), (0.196, 1.120, -0.130), (0.214, 1.118, -0.020), (0.180, 1.122, 0.096), (0.112, 1.168, 0.168), (0.070, 1.205, 0.186), (0.042, 1.210, 0.180)]
        k = self.o["chest"]
        pts = [(x * (0.35 + 0.65 * k), y, z * (0.5 + 0.5 * k)) for x, y, z in pts]
        way = S.catmull(np.array(pts), 14)
        seg = np.linalg.norm(np.diff(way, axis=0), axis=1)
        at = np.concatenate([[0], np.cumsum(seg)])

        def hose(p):
            from scipy.spatial import cKDTree
            fine_t = np.arange(0, at[-1], 0.0012)
            fine = np.stack([np.interp(fine_t, at, way[:, i]) for i in range(3)], 1)
            dist, i = cKDTree(fine).query(p)
            return (dist.astype(np.float32) - 0.0128 - ribs(fine_t[i].astype(np.float32), 0.0086, 0.0020)) * 0.9
        self.solid("Hose_l", "rubber", "Fixed", hose, (0.0, 1.08, -0.23), (0.26, 1.26, 0.24), uneven(INKY, 0.1), 0.0019, w="chest", rough=0.55, both=True)
        d1 = way[-1] - way[-8]
        d1 = d1 / np.linalg.norm(d1)

        def nut(p):
            q = way[-6]
            d = rod(p, q - d1 * 0.010, q + d1 * 0.012, 0.0180, 0.003)
            return su(d, rod(p, way[4] - (way[6] - way[2]) * 0.3, way[4] + (way[6] - way[2]) * 0.3, 0.0180, 0.003), 0.001)
        self.solid("HoseNut_l", "metal", "Accent", nut, (0.0, 1.08, -0.23), (0.26, 1.26, 0.24), lambda v, n: grey(v, 0.04), 0.0019, w="chest", rough=0.4, both=True)

    # --- helmet ----------------------------------------------------------------------------------------

    @staticmethod
    def dome(p, grow=0.0):
        """Body of revolution about the ears; also the angle of a point round
        that axis (degrees, 0 in front, 90 on top) and its distance from it."""
        q = p - V(*EAR)
        r = np.sqrt(q[:, 1] ** 2 + q[:, 2] ** 2)
        X, R, n = X_GLASS + grow, R_GLASS + grow, 2.35
        k = ((np.abs(q[:, 0]) / X) ** n + (r / R) ** n + 1e-9) ** (1 / n)
        a = np.degrees(np.arctan2(q[:, 1], q[:, 2]))
        return (k - 1) * np.minimum(X, R) * 0.96, a, r

    @staticmethod
    def lune(a, r, lo, hi):
        """Distance to a slice between two angles about the ear axis."""
        mid, half = (lo + hi) / 2, (hi - lo) / 2
        off = np.abs((a - mid + 180.0) % 360.0 - 180.0) - half
        return r * np.sin(np.radians(np.clip(off, -90, 90)))

    def collar_plane(self, p, at=0.0):
        """> 0 above the seat of the helmet on the neck ring."""
        return ((p - V(*NECK)) @ TILT)[:, 1] - at

    def helmet(self, open_=False):
        rest = 112.0, 226.0                             # the shell behind the head
        turn_a, turn_b = (166.0, 58.0) if open_ else (0.0, 0.0)

        def shell(p):
            d, a, r = self.dome(p, -0.004)
            q = p - V(*EAR)
            back = self.lune(a, r, *rest)
            low = self.lune(a, r, 214.0, 306.0)          # the jaw: what carries the ear pods
            m = su(back, low, 0.02)
            s = smax(d, m, 0.010)
            s = smax(s, -(d + 0.0155), 0.004)
            s = smax(s, -self.collar_plane(p, 0.004), 0.004)
            # a raised spine over the back and two cut lines
            s = s - 0.0055 * step01(np.abs(q[:, 0]), 0.034, 0.026) * step01(-back, 0.004, 0.012)
            return s + line(np.abs(q[:, 0]) - 0.078, 0.0018, 0.0030) * (a > 90)
        c = V(*EAR)
        lo, hi = c - 0.22, c + 0.22

        def col(v, n):
            q = v - V(*EAR)
            d, a, r = self.dome(v, -0.004)
            g = grey(v, 0.04)
            g = mix(g, g * 0.52, np.exp(-(((np.abs(q[:, 0]) - 0.078) / 0.0018) ** 2)) * ((a > 90) | (a < -90)))
            inside = d < -0.0125
            return mix(g, DARK * 0.8, inside)
        self.solid("Shell", "plate", "Plate", shell, lo, hi, col, 0.0024, w="helmet", rough=0.38)

        def lining(p):
            d, a, r = self.dome(p, -0.0195)
            m = self.lune(a, r, 118.0, 228.0)
            q = p - V(*EAR)
            pads = 0.0035 * np.abs(np.sin(np.radians(a) * 7.0)) ** 0.5 + 0.0030 * np.abs(np.cos(q[:, 0] / 0.045 * math.pi / 2)) ** 0.5
            s = smax(d - pads + 0.006, m, 0.008)
            s = smax(s, -(d + 0.018), 0.004)
            return smax(s, -self.collar_plane(p, 0.008), 0.004)
        self.solid("Lining", "cloth", "Fixed", lining, lo, hi, uneven(DARK, 0.12), 0.0028, w="helmet", rough=0.85)

        def bead(p):
            """Rubber seal along the edge of the opening."""
            d, a, r = self.dome(p, -0.004)
            m = su(self.lune(a, r, *rest), self.lune(a, r, 214.0, 306.0), 0.02)
            e = np.sqrt((d + 0.0072) ** 2 + (m - 0.0010) ** 2) - 0.0098
            return smax(e, -self.collar_plane(p, 0.012), 0.004)
        self.solid("Bead", "rubber", "Fixed", bead, lo, hi, uneven(INKY, 0.10), 0.0022, w="helmet", rough=0.6)

        # ear pods: the hinge of the panes, with a ring of light
        x = X_GLASS - 0.018

        def cup(p):
            q = p - V(*EAR)
            r = np.hypot(q[:, 1], q[:, 2])
            d = _box2(r - 0.0560, np.abs(q[:, 0] - x + 0.0140) - 0.0190, 0.014)
            d = d + line(r - 0.0400, 0.0022, 0.0026) * (q[:, 0] < x - 0.01)
            return ss(d, ell(q, (x - 0.0400, 0, 0), (0.0160, 0.0290, 0.0290)), 0.006)
        self.solid("Cup_l", "cloth", "Fixed", cup, c + (x - 0.05, -0.075, -0.075), c + (x + 0.02, 0.075, 0.075), uneven(SOFT * 0.62, 0.12), 0.0021, w="helmet", rough=0.8, both=True)

        def pod(p):
            q = p - V(*EAR)
            r = np.hypot(q[:, 1], q[:, 2])
            d = _box2(r - 0.0520, np.abs(q[:, 0] - x - 0.012) - 0.0215, 0.008)
            d = ss(d, _box2(np.abs(r - 0.0345) - 0.0042, np.abs(q[:, 0] - x - 0.034) - 0.0040, 0.001), 0.0012)
            d = su(d, _box2(r - 0.0215, np.abs(q[:, 0] - x - 0.034) - 0.0065, 0.004), 0.002)
            for i in range(6):
                w = i * math.pi / 3 + 0.3
                d = ss(d, _box2(np.hypot(q[:, 1] - 0.0445 * math.sin(w), q[:, 2] - 0.0445 * math.cos(w)) - 0.0024, np.abs(q[:, 0] - x - 0.034) - 0.002, 0.0005), 0.0008)
            return d

        def pod_col(v, n):
            q = v - V(*EAR)
            r = np.hypot(q[:, 1], q[:, 2])
            return mix(uneven(INKY, 0.10)(v, n), hexc("c9a15a") * 0.0 + STEEL, (r < 0.0225) & (q[:, 0] > x + 0.034))
        self.solid("Pod_l", "rubber", "Fixed", pod, c + (x - 0.03, -0.07, -0.07), c + (x + 0.06, 0.07, 0.07), pod_col, 0.0016, w="helmet", rough=0.42, both=True)

        def halo(p):
            q = p - V(*EAR)
            r = np.hypot(q[:, 1], q[:, 2])
            return _box2(np.abs(r - 0.0345) - 0.0034, np.abs(q[:, 0] - x - 0.0315) - 0.0014, 0.0008)
        self.solid("Halo_l", "light", "Light", halo, c + (x, -0.05, -0.05), c + (x + 0.05, 0.05, 0.05), flat(hexc("a8e6ea")), 0.0013, w="helmet", glow=2.2, rough=0.3, both=True)

        def cover(p):
            """A coloured plate over the hinge, a touch wider than the pod."""
            q = p - V(*EAR)
            r = np.hypot(q[:, 1], q[:, 2])
            return _box2(np.abs(r - 0.0570) - 0.0042, np.abs(q[:, 0] - x - 0.010) - 0.0150, 0.003)
        self.solid("PodRing_l", "plate", "Accent", cover, c + (x - 0.03, -0.08, -0.08), c + (x + 0.05, 0.08, 0.08), lambda v, n: grey(v, 0.04), 0.0018, w="helmet", rough=0.4, both=True)

        # panes: the wide front one runs outside, the narrow top one between it and the shell
        panes = (("Front", 0.0065, -50.0, 58.0, turn_a, "glass_a"), ("Top", 0.0010, 58.0, 114.0, turn_b, "glass_b"))
        for name, grow, a0, a1, turn, bone in panes:
            back = rot(x=turn)

            def spin(p, back=back):
                return (p - V(*EAR)) @ back.T + V(*EAR) if turn else p

            def pane(p, grow=grow, a0=a0, a1=a1, spin=spin):
                d, a, r = self.dome(spin(p), grow)
                return np.maximum(np.maximum(d, -(d + 0.0032)), self.lune(a, r, a0 + 1.0, a1 - 1.0))

            def rim(p, grow=grow, a0=a0, a1=a1, spin=spin):
                d, a, r = self.dome(spin(p), grow)
                m = self.lune(a, r, a0, a1)
                return smax(np.maximum(d - 0.0022, -(d + 0.0055)), np.abs(m + 0.0045) - 0.0045, 0.003)
            self.solid("Glass" + name, "glass", "Glass", pane, lo, hi, flat(hexc("9fc9cf")), 0.0024, w=bone, rough=0.06)
            self.solid("Rim" + name, "metal", "Fixed", rim, lo, hi, uneven(STEEL, 0.06), 0.0022, w=bone, rough=0.34)

        # neck ring
        def ring(p):
            q = (p - V(*NECK)) @ TILT
            r = np.hypot(q[:, 0], q[:, 2])
            d = _box2(np.abs(r - 0.1500) - 0.0125, np.abs(q[:, 1] + 0.004) - 0.0165, 0.006)
            d = d + line(q[:, 1] - 0.0010, 0.0018, 0.0030)
            a = np.arctan2(q[:, 0], q[:, 2])
            for w in (-0.62, 0.62):
                s = np.angle(np.exp(1j * (a - w))) * 0.16
                d = su(d, rbox(np.stack([s, q[:, 1] + 0.004, r - 0.1625], 1), (0, 0, 0), (0.0150, 0.0110, 0.0070), 0.004), 0.003)
            return d
        self.solid("Collar", "metal", "Fixed", ring, (-0.20, 1.38, -0.21), (0.20, 1.53, 0.18), uneven(STEEL, 0.07), 0.0021, w="chest", rough=0.34)

        def neck(p):
            q = (p - V(*NECK)) @ TILT
            r = np.hypot(q[:, 0], q[:, 2])
            R = 0.1400 + 0.020 * step01(q[:, 1], 0.0, -0.06) + ribs(q[:, 1], 0.0150, 0.0035)
            return smax((np.abs(r - R) - 0.006) * 0.9, np.abs(q[:, 1] + 0.035) - 0.034, 0.004)
        self.solid("NeckBellows", "rubber", "Fixed", neck, (-0.21, 1.34, -0.21), (0.21, 1.50, 0.18), uneven(DARK, 0.1), 0.0025, w="chest", rough=0.7)

        # two strips of soft light inside the brow of the shell: they light the face
        def strip(p):
            d, a, r = self.dome(p, -0.0215)
            q = p - V(*EAR)
            return smax(smax(np.abs(d) - 0.0022, self.lune(a, r, 114.0, 118.5), 0.001), np.maximum(np.abs(np.abs(q[:, 0]) - 0.052) - 0.036, 0.09 - r), 0.002)
        self.solid("Inside", "light", "Light", strip, lo, hi, flat(hexc("fdf0d8")), 0.0016, w="helmet", glow=9.0, rough=0.3)

        # work lamp on the shell's right brow
        at = V(*EAR) + V(-0.098, 0.128, -0.075)

        def lamp(p):
            q = (p - at) @ rot(y=8, x=-4)
            d = rod(q, (0, 0, -0.030), (0, 0, 0.034), 0.0205, 0.005)
            d = ss(d, rod(q, (0, 0, 0.028), (0, 0, 0.045), 0.0160, 0.002), 0.0015)
            return su(d, rbox(q, (0.006, -0.018, -0.006), (0.0120, 0.0120, 0.0200), 0.004), 0.006)
        self.solid("Lamp", "rubber", "Fixed", lamp, at - 0.06, at + 0.06, uneven(INKY, 0.1), 0.0017, w="helmet", rough=0.45)

        def bulb(p):
            q = (p - at) @ rot(y=8, x=-4)
            return ell(q, (0, 0, 0.026), (0.0155, 0.0155, 0.0060))
        self.solid("Bulb", "light", "Light", bulb, at - 0.05, at + 0.06, flat(hexc("fbe7bf")), 0.0014, w="helmet", glow=2.5, rough=0.2)

    def hands(self, left="easy", right="easy"):
        """The gloves of the game's own hands (hands.py), set on the wrists."""
        import hands as H
        import rig
        L = self.fore
        down = L.y
        # hand space: fingers -z, back of the hand +y, thumb -x (right hand)
        inward = np.array([-1.0, 0.0, 0.0])
        palm = inward - down * (inward @ down)
        palm /= np.linalg.norm(palm)
        z = -down
        y = -palm
        x = np.cross(y, z)
        m = np.stack([x, y, z], 1)
        self.hand_m = m
        g = H.hand()
        big = 1.20

        def place(q):
            return (np.asarray(q) * big @ m.T + self.wrist + L.y * 0.004).astype(np.float32)
        self.hand_place, self.hand_big = place, big
        glove = None
        for p in g["parts"]:
            if p["name"] in ("Sleeve", "Stripe", "Strap", "Buckle"):
                continue
            if p["name"] == "Glove":
                glove = p["v"] * V(-1, 1, 1), p["f"][:, ::-1].copy()
            f = p["f"][p["v"][p["f"]].mean(1)[:, 2] < 0.030]
            for side, how in (("l", left), ("r", right)):
                v = place((rig.bend_fingers(p["v"], how) if how else p["v"]) * V(-1, 1, 1))     # hands.py has the right hand
                if side == "r":
                    v = v * V(-1, 1, 1)
                q_ = self.add("H_" + p["name"] + "_" + side, "cloth" if p["name"] == "Glove" else "rubber", "Glove" if p["name"] == "Glove" else "Fixed", v, f if side == "r" else f[:, ::-1].copy(),
                         lambda q, n, c=p["col"]: c, w="hand_" + side, rough=p["rough"])
                if not how:                                                 # the game bends the fingers itself
                    q_["skin"] = {(b if b != "arm" else "fore") + "_" + side: w for b, w in H.weights(p["v"]).items()}
        from scipy.spatial import cKDTree
        gv, gn = glove[0], S.normals(*glove)
        tree = cKDTree(gv)

        def over(p):
            d, i = tree.query(p, workers=-1)
            s_ = ((p - gv[i]) * gn[i]).sum(1)
            return np.where(d < 0.004, s_, np.sign(s_) * d).astype(np.float32)
        back = gv[(gn[:, 1] > 0.6) & (gv[:, 2] < -0.02) & (gv[:, 2] > -0.075)]
        x0, x1 = np.percentile(back[:, 0], [6, 94])
        xm, w = (x0 + x1) / 2, (x1 - x0) / 2

        def shield(p):
            u, z = p[:, 0] - xm, p[:, 2]
            mk = outline(u, z, [(-w * 0.72, -0.018), (w * 0.72, -0.018), (w * 0.95, -0.050), (w * 0.80, -0.074), (-w * 0.80, -0.074), (-w * 0.95, -0.050)], 0.004)
            d = smax(over(p) - 0.0062, mk, 0.006)
            d = smax(d, -p[:, 1], 0.002)
            return d + line(path(u, z, [(-w * 0.55, -0.030), (-w * 0.35, -0.060), (w * 0.35, -0.060), (w * 0.55, -0.030)]), 0.0011, 0.0018)
        v, f = S.mesh(shield, (x0 - 0.02, -0.005, -0.10), (x1 + 0.02, 0.055, 0.0), 0.0014)
        self.add("H_Shield_l", "plate", "Plate", place(v), f, lambda q, n: grey(q, 0.04), w="hand_l", rough=0.42, both=True)

    def build(self, open_=True, left="easy", right="easy"):
        self.cloth()
        self.chest()
        self.shoulders()
        self.forearms()
        self.screen()
        self.belt()
        self.legs()
        self.boots()
        self.pack()
        self.helmet(open_)
        self.hands(left, right)
        return self.parts


def _box2(a, b, r):
    a, b = a + r, b + r
    return np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - r


def store(out, name, parts):
    arrays, meta = {}, []
    for i, p in enumerate(parts):
        k = "p%03d_" % i
        arrays[k + "v"], arrays[k + "f"], arrays[k + "c"] = p["v"].astype(np.float32), p["f"].astype(np.int32), p["col"]
        meta.append({q: p[q] for q in ("name", "kind", "slot", "rough", "glow", "w")})
    np.savez(os.path.join(out, name + ".npz"), **arrays)
    with open(os.path.join(out, name + ".json"), "w") as f:
        json.dump(meta, f)


def main():
    import time
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    fine = "--fine" in sys.argv
    if "--game" in sys.argv:                         # the suit as the game wants it: helmet shut, hands open, weights
        import rig
        t = time.time()
        s = Suit("m", fine)
        s.build(False, None, None)
        PLAIN[0] = True                                  # and once more without the grooves: the light mesh comes from that
        low = Suit("m", False)
        low.build(False, None, None)
        PLAIN[0] = False
        rig.store_game(out, "suit", s, low)
        print("SUIT", len(s.parts), "parts", sum(len(p["f"]) for p in s.parts), "tris", "%.0f s" % (time.time() - t), flush=True)
        return
    for kind in [a for a in sys.argv[2:] if a in BODIES] or ["m"]:
        for open_ in (True, False) if "--both" in sys.argv else (("--closed" not in sys.argv),):
            t = time.time()
            s = Suit(kind, fine)
            s.build(open_)
            store(out, "player_%s_%s" % (kind, "open" if open_ else "shut"), s.parts)
            print("SCULPT", kind, open_, len(s.parts), "parts", sum(len(p["f"]) for p in s.parts), "tris", "%.0f s" % (time.time() - t), flush=True)


if __name__ == "__main__":
    main()
