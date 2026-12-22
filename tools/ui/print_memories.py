#!/usr/bin/env python3
"""Step 2 of the memory cards: prints the scenes of memories.py like linocuts.

    /opt/pyenv/bin/python tools/ui/print_memories.py DIR [--only a,b] [--px 960] [--out folder]

Three printings that never sit perfectly on each other: a pale plate, the
colour plate with its lights carved out as lines, and the navy key plate that
carries shadows, edges and night. The gouge marks follow the forms: they are
the level lines of a field that lies on every object (its "grain"), kept at an
even distance in the picture.
"""
import argparse
import glob
import json
import os
import zlib

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "ui", "memories")
KEY = np.array([0x24, 0x30, 0x46]) / 255.0
PAPER = np.array([0xF1, 0xE9, 0xDA]) / 255.0


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0


def soft(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(shape, sigma, seed):
    small = max(1, int(sigma // 3))
    n = np.random.default_rng(seed).standard_normal((shape[0] // small + 4, shape[1] // small + 4))
    n = ndi.gaussian_filter(n, sigma / small)
    n = ndi.zoom(n, small, order=1)[:shape[0], :shape[1]] if small > 1 else n[:shape[0], :shape[1]]
    return ((n - n.mean()) / n.std()).astype(np.float32)


def level_lines(h, same, gap, width):
    """Coverage (0..1) of lines along the level sets of `h`, about `gap` pixels
    apart, `width` (0..1) of the gap wide. New lines grow in between when the
    form comes closer. `same`: neighbours that belong to the same surface."""
    g2 = np.full(h.shape, np.inf, np.float32)
    for ax in (0, 1):
        d = np.abs(np.diff(h, axis=ax))
        ok = same[ax]
        d = np.where(ok, d, np.inf)
        lo = np.full(h.shape, np.inf, np.float32)
        a = [slice(None), slice(None)]
        b = [slice(None), slice(None)]
        a[ax] = slice(0, -1)
        b[ax] = slice(1, None)
        lo[tuple(a)] = np.minimum(lo[tuple(a)], d)
        lo[tuple(b)] = np.minimum(lo[tuple(b)], d)
        lo[~np.isfinite(lo)] = 0.0
        g2 = lo ** 2 if ax == 0 else g2 + lo ** 2
    g = np.sqrt(g2)
    g = np.exp(ndi.gaussian_filter(np.log(g + 1e-7), 2.5))
    f = 1.0 / (g * gap)                                     # lines per unit that would give the wanted gap
    k = np.floor(np.log2(np.maximum(f, 1e-6)))
    t = np.log2(np.maximum(f, 1e-6)) - k
    p = np.exp2(k)
    phase = h * p
    real_gap = 1.0 / (g * p)                                # pixels between the coarse lines: gap .. 2 gap
    d1 = np.abs(phase - np.round(phase)) * real_gap
    half = phase + 0.5
    d2 = np.abs(half - np.round(half)) * real_gap
    w1 = width * gap * 0.5 * (1.0 + 0.35 * t)
    w2 = width * gap * 0.5 * soft(t, 0.25, 0.95)
    c = np.clip(w1 - d1 + 0.5, 0, 1) * (w1 > 0.35)
    return np.maximum(c, np.clip(w2 - d2 + 0.5, 0, 1) * (w2 > 0.35))


def shifted(a, dy, dx, fill=0.0):
    return ndi.shift(a, (dy, dx), order=1, mode="constant", cval=fill)


def clean(m, least):
    lab, n = ndi.label(m, np.ones((3, 3)))
    if n == 0:
        return m
    size = ndi.sum(m, lab, range(1, n + 1))
    return np.isin(lab, 1 + np.where(size > least)[0])


class Print:
    def __init__(self, f, px, cut=False, shadow=False):
        self.shadow = shadow                                 # somebody not met yet: only the outline, all navy
        self.cut = cut                                       # no paper margin: the block itself, cut out
        z = np.load(f)
        with open(f[:-4] + ".json") as j:
            self.info = json.load(j)
        self.name = self.info["name"]
        self.seed = zlib.crc32(self.name.encode()) % 100000
        self.alpha = z["Alpha"]
        self.solid = self.alpha > 0.5
        self.H, self.W = self.alpha.shape
        self.k = self.W / px
        self.n = z["Normal"].astype(np.float32)
        self.p = z["Position"].astype(np.float32)
        self.depth = z["Depth"].astype(np.float32)
        self.mat = np.round(z["IndexMA"]).astype(np.int32)
        self.col = z["DiffCol"].astype(np.float32)
        self.obj = np.round(z["IndexOB"]).astype(np.int32)
        light = (z["DiffDir"] + z["DiffInd"]).mean(-1).astype(np.float32)
        self.light = light
        self.axes = z["axes"]
        self.px = px

    def field(self, d, m):
        """The grain field of one material."""
        p = self.p
        ax = np.array(d["axis"], np.float32)
        ax /= np.linalg.norm(ax)
        if d["grain"] == "ring":
            c = np.array(d["centre"], np.float32)
            q = p - c
            along = (q * ax).sum(-1, keepdims=True)
            return np.linalg.norm(q - along * ax, axis=-1)
        return (p * ax).sum(-1)

    def eye(self, m, main, pale, cover, key):
        """Wide dark eyes: a spark on the lit side, a thin crescent of light below."""
        n = np.stack([(self.n * a).sum(-1) for a in self.axes], -1)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-4)

        def near(x, y, c):
            d = np.array([x, y, np.sqrt(1 - x * x - y * y)])
            return soft((n * d).sum(-1), c - 0.012, c + 0.012)
        spark = np.maximum(near(-0.30, 0.42, 0.965), near(0.30, -0.36, 0.991))
        key[m] = 1.0 - spark[m]
        main[m] = PAPER
        pale[m] = PAPER
        cover[m] = 0.0

    def look(self, m, d, ink, main, pale, cover, key):
        """Human eyes: white, iris and pupil toward `centre`, a spark."""
        g = np.array(d["centre"], np.float32)
        a = np.arccos(np.clip((self.n * g).sum(-1), -1, 1))
        n = np.stack([(self.n * q).sum(-1) for q in self.axes], -1)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-4)
        spark = soft((n * np.array([-0.26, 0.40, 0.879])).sum(-1), 0.975, 0.990)
        pupil = np.maximum(1 - soft(a, 0.26, 0.31), soft(a, 0.56, 0.61) * (1 - soft(a, 0.69, 0.74)))
        key[m] = (pupil * (1 - spark))[m]
        t = (soft(a, 0.69, 0.74))[..., None]
        white = PAPER * 1.03
        col = np.clip(ink * (1 - t) + white * t, 0, 1)
        col = col * (1 - spark[..., None]) + PAPER * spark[..., None]
        main[m] = col[m]
        pale[m] = PAPER
        cover[m] = 1.0

    def nearest(self, names, m, inks):
        """Painted colours of a game model, each pixel in the nearest ink."""
        names = names[1:].split("|")
        c = ndi.median_filter(self.col, size=(5, 5, 1))[m]
        c = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.clip(c, 1e-6, 1) ** (1 / 2.4) - 0.055)
        t = np.stack([inks[n] for n in names])
        w = np.array([1.0, 1.0, 1.0])
        i = (((c[:, None] - t[None]) * w) ** 2).sum(-1).argmin(-1)
        dark = np.array([n == "key" for n in names])[i]
        self.dark_paint[m] = dark
        return t[i]

    def make(self):
        self.dark_paint = np.zeros((self.H, self.W), bool)
        k, H, W, seed = self.k, self.H, self.W, self.seed
        info = self.info
        inks = {n: rgb(c) for n, c in info["inks"].items()}
        inks["key"] = KEY
        if self.shadow:
            n = info["sky"]["ink"]
            inks[n] = PAPER + (inks[n] - PAPER) * 0.42
        # --- tone of the picture: lamps and sun, evened out
        L = self.light.copy()
        ref = np.percentile(L[self.solid], 88) if self.solid.any() else 1.0
        L = np.clip(L / max(ref, 1e-4), 0, 1.6)
        same_obj = (self.mat == np.roll(self.mat, 1, 0))
        L = np.where(self.solid, L, 0)
        w = ndi.gaussian_filter(self.solid.astype(np.float32), 1.6 * k)
        L = np.where(self.solid, ndi.gaussian_filter(L, 1.6 * k) / np.maximum(w, 1e-3), 0)
        L = L ** 0.62
        wander = noise((H, W), 26 * k, seed) * 0.030 + noise((H, W), 7 * k, seed + 1) * 0.016
        # --- per material
        pale = np.ones((H, W, 3), np.float32) * PAPER
        main = np.ones((H, W, 3), np.float32) * PAPER
        cover = np.zeros((H, W), np.float32)
        key = np.zeros((H, W), np.float32)
        near = 0.05 + 0.022 * np.minimum(self.depth, 60.0)
        same = [(self.mat[1:] == self.mat[:-1]) & (np.abs(self.depth[1:] - self.depth[:-1]) < near[1:]), (self.mat[:, 1:] == self.mat[:, :-1]) & (np.abs(self.depth[:, 1:] - self.depth[:, :-1]) < near[:, 1:])]
        jx, jy = noise((H, W), 34 * k, seed + 11), noise((H, W), 34 * k, seed + 12)
        jit = noise((H, W), 9 * k, seed + 13)
        gap = 11.5 * k
        for mid, d in info["mats"].items():
            m = (self.mat == int(mid)) & self.solid
            if m.sum() < 30:
                continue
            ink = self.nearest(d["ink"], m, inks) if d["ink"].startswith("*") else inks[d["ink"]]
            if d["grain"] == "eye" and not self.shadow:
                self.eye(m, main, pale, cover, key)
                continue
            if d["grain"] == "look" and not self.shadow:
                self.look(m, d, ink, main, pale, cover, key)
                continue
            if d["ink"] == "key" or self.shadow:
                key[m] = 1.0
                main[m] = KEY
                pale[m] = KEY
                cover[m] = 1.0
                continue
            tone = L[m] * d["tone"] + d["lift"] + wander[m]
            if d["emit"] > 0:
                tone = np.full(tone.shape, 0.62, np.float32)
            pale[m] = PAPER + (ink - PAPER) * 0.40
            main[m] = ink
            if d["grain"] == "flat":
                cover[m] = 1.0
                key[m] = np.clip((0.26 - tone) / 0.03, 0, 1)
                continue
            h = self.field(d, m)
            ys, xs = np.nonzero(m)
            y0, y1, x0, x1 = max(0, ys.min() - 2), min(H, ys.max() + 3), max(0, xs.min() - 2), min(W, xs.max() + 3)
            box = (slice(y0, y1), slice(x0, x1))
            hb = h[box]
            # a hand never cuts straight: the field wanders a little, more where the lines lie wide
            fy, fx = np.gradient(ndi.gaussian_filter(np.where(m[box], hb, hb[m[box]].mean()), 3 * k))
            gm = np.hypot(fy, fx)
            hb = hb + np.minimum(gm, np.percentile(gm[m[box]], 90)) * (jx[box] * 3.2 * k + jit[box] * 0.9 * k)
            sm = [same[0][y0:y1 - 1, x0:x1], same[1][y0:y1, x0:x1 - 1]]
            t = np.zeros(hb.shape, np.float32)
            t[m[box]] = tone
            dark = np.clip((0.50 - t) / 0.40, 0, 1)
            if self.cut:                                     # a face: no hatching in a shadow as small as the nose's
                part, n = ndi.label((dark > 0) & m[box])
                dark = np.where((np.bincount(part.ravel(), minlength=n + 1) > (74 * k) ** 2)[part], dark, 0)
            wdark = np.where(dark > 0.0, 0.16 + 0.74 * dark, 0) * d["line"]
            lite = np.clip((t - 0.80) / 0.42, 0, 1)
            wlite = np.where(lite > 0.0, 0.12 + 0.50 * lite, 0) * d["line"]
            kl = level_lines(hb, sm, gap, np.clip(wdark, 0, 0.92))
            kl = np.maximum(kl, soft(0.13 - t, 0.0, 0.03))
            wl = level_lines(hb, sm, gap * 1.12, np.clip(wlite, 0, 0.7))
            mb = m[box]
            key[box][mb] = kl[mb]
            cover[box][mb] = 1.0 - wl[mb]
        key[self.dark_paint] = 1.0
        # --- edges: between things, at jumps in depth, along sharp creases
        z = np.where(self.solid, self.depth, self.depth[self.solid].max() * 1.3 if self.solid.any() else 1.0)
        cam = np.stack([(self.n * a).sum(-1) for a in self.axes], -1)
        cam = np.where(self.solid[..., None], cam, np.array([0, 0, 1.0]))
        flat = np.clip(cam[..., 2], 0.12, 1)
        plain = np.isin(self.mat, [int(i) for i, d in info["mats"].items() if not d.get("edge", True)])
        jump = np.zeros((H, W), bool)
        edge = np.zeros((H, W), bool)
        for ax in (0, 1):
            dz = np.abs(z - np.roll(z, 1, ax)) * flat
            jump |= dz > 0.028 * np.minimum(z, np.roll(z, 1, ax)) * 0.55
            edge |= ((self.mat != np.roll(self.mat, 1, ax)) | (self.obj != np.roll(self.obj, 1, ax))) & ~plain & ~np.roll(plain, 1, ax)
        c2 = ndi.gaussian_filter(cam, (0.8 * k, 0.8 * k, 0))
        c2 /= np.maximum(np.linalg.norm(c2, axis=-1, keepdims=True), 1e-4)
        dn = np.zeros((H, W), np.float32)
        s = max(1, int(1.5 * k))
        for ax in (0, 1):
            dn = np.maximum(dn, 1 - (c2 * np.roll(c2, s, ax)).sum(-1))
        crease = clean((dn > 0.20) & self.solid, 40 * k)
        jump = clean(jump, 16 * k)
        edge = clean(edge, 16 * k)
        for a in (jump, edge, crease):
            a[:2] = a[-2:] = a[:, :2] = a[:, -2:] = False
        shade = np.clip(1.0 - ndi.gaussian_filter(L, 5 * k), 0, 1)
        breath = 1.0 + 0.30 * noise((H, W), 16 * k, seed + 21) + 0.18 * noise((H, W), 5 * k, seed + 22)
        r_jump = (0.9 + 1.7 * shade) * k * np.clip(breath, 0.35, 1.8)
        r_edge = (0.45 + 1.1 * shade) * k * np.clip(breath, 0.2, 1.8)
        r_crease = (0.25 + 0.9 * shade) * k * np.clip(breath, 0.1, 1.7)
        for m, r in ((jump, r_jump), (edge, r_edge), (crease, r_crease)):
            if m.any():
                key = np.maximum(key, np.clip(r - ndi.distance_transform_edt(~m) + 0.5, 0, 1))
        # --- the sky behind it all
        sky_cover, sky_main, sky_pale, sky_key = self.sky(info["sky"], inks)
        out = ~self.solid
        for a, b in ((main, sky_main), (pale, sky_pale)):
            a[out] = b[out]
        cover[out] = sky_cover[out]
        near = ndi.gaussian_filter(self.solid.astype(np.float32), 1.0) > 0.25
        key = np.where(out, np.maximum(np.where(near, key, 0), sky_key), key)
        return self.press(pale, main, cover, key)

    # --- skies ------------------------------------------------------------------------------------

    def sky(self, d, inks):
        H, W, k, seed = self.H, self.W, self.k, self.seed
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
        u, v = xx / W, yy / W
        ink = inks.get(d.get("ink", "sky"), PAPER)
        cover = np.zeros((H, W), np.float32)
        key = np.zeros((H, W), np.float32)
        main = np.ones((H, W, 3), np.float32) * ink
        pale = np.ones((H, W, 3), np.float32) * (PAPER + (ink - PAPER) * 0.42)
        kind = d.get("kind", "plain")
        jx = noise((H, W), 40 * k, seed + 31)
        jy = noise((H, W), 10 * k, seed + 32)
        if kind == "rings":
            cx, cy = d["centre"][0], d["centre"][1] * H / W
            r = np.hypot(u - cx, v - cy) + jx * 0.0022 + jy * 0.0008
            ph = r / d["step"]
            q = np.abs(ph - np.round(ph))
            fade = np.clip(r / d.get("reach", 0.5), 0, 1)
            half = 0.36 - 0.24 * fade
            half = half * (1.0 + 0.16 * noise((H, W), 26 * k, seed + 33))
            cover = np.clip((q - half) * d["step"] * W + 0.5, 0, 1)
            cover = np.where(r < d["step"] * 0.4, 1, cover)
        elif kind == "rays":
            cx, cy = d["centre"][0], d["centre"][1] * H / W
            r = np.hypot(u - cx, v - cy)
            a = np.arctan2(v - cy, u - cx) + jx * 0.004
            n = d.get("count", 46)
            ph = a / (2 * np.pi) * n + 0.18 * np.sin(np.round(a / (2 * np.pi) * n) * 12.9)
            q = np.abs(ph - np.round(ph))
            half = np.clip(0.34 - 0.10 * np.clip(r / 0.8, 0, 1) + 0.10 * noise((H, W), 60 * k, seed + 34) * 0.4, 0.1, 0.45)
            wpx = r * W * 2 * np.pi / n
            cover = 1 - np.clip((half - q) * wpx + 0.5, 0, 1) * soft(r, d.get("sun", 0.08) * 1.35, d.get("sun", 0.08) * 1.5)
            cover = np.where(r < d.get("sun", 0.08), 0.0, cover)
        elif kind == "streaks":
            ph = (v + jx * 0.005 + jy * 0.0008) / d.get("step", 0.026)
            q = np.abs(ph - np.round(ph))
            swell = noise((H, W), 30 * k, seed + 35)
            half = np.clip(d.get("open", 0.20) + 0.14 * swell, 0, 0.42)
            cover = 1 - np.clip((half - q) * d.get("step", 0.026) * W + 0.5, 0, 1) * (half > 0.05)
        elif kind == "block":
            # a plain block of colour; toward its corners the cleared wood still prints
            cx, cy = d["centre"][0], d["centre"][1] * H / W
            r = np.hypot(u - cx, v - cy)
            a = np.arctan2(v - cy, u - cx)
            ph = (r + jx * 0.004 + jy * 0.0010) / 0.034
            q = np.abs(ph - np.round(ph))
            brk = noise((H, W), 26 * k, seed + 36)
            half = 0.24 * soft(r, 0.40, 0.66) * soft(brk + 1.4 * soft(r, 0.42, 0.70), 0.5, 1.6)
            cover = 1 - np.clip((half - q) * 0.034 * W + 0.4, 0, 1) * (half > 0.03)
        elif kind == "night":
            cover[:] = 1.0
            rng = np.random.default_rng(d.get("seed", 1))
            carve = np.zeros((H, W), np.float32)
            # leftover ridges of the cleared wood: faint short strokes that all bend round one point
            cx, cy = d.get("pole", [0.5, -0.2])
            r = np.hypot(u - cx, v - cy * H / W) + jx * 0.004
            ph = r / 0.0145
            q = np.abs(ph - np.round(ph))
            brk = noise((H, W), 15 * k, seed + 36)
            carve = np.maximum(carve, np.clip((0.10 * soft(brk, 0.7, 1.7) - q) * 0.0145 * W + 0.35, 0, 1) * (brk > 0.75) * 0.8)
            for _ in range(d.get("stars", 100)):
                x, y, s = rng.uniform(0, W), rng.uniform(0, H * 0.86), (0.8 + 3.0 * rng.random() ** 5) * k
                x0, x1, y0, y1 = int(max(0, x - 9 * s)), int(min(W, x + 9 * s)), int(max(0, y - 9 * s)), int(min(H, y + 9 * s))
                if x1 <= x0 or y1 <= y0:
                    continue
                qx, qy = np.abs(xx[y0:y1, x0:x1] - x), np.abs(yy[y0:y1, x0:x1] - y)
                star = np.clip(s - (qx + qy) * 0.8 + 0.5, 0, 1)
                if s > 1.9 * k:
                    star = np.maximum(star, np.clip(s * 0.55 - (qx ** 0.6 + qy ** 0.6) ** (1 / 0.6) * 0.18 + 0.5, 0, 1))
                carve[y0:y1, x0:x1] = np.maximum(carve[y0:y1, x0:x1], star)
            cover = 1.0 - carve
            pale[:] = PAPER * 0.55 + rgb("f0c25a") * 0.45
        for t in d.get("trails", []):
            pts = np.array(t, np.float32) * np.array([W, H], np.float32)
            n = 90
            s = np.linspace(0, len(pts) - 1, n)
            px = np.interp(s, range(len(pts)), pts[:, 0])
            py = np.interp(s, range(len(pts)), pts[:, 1])
            for i in range(n):
                w = (0.3 + 2.4 * (i / n) ** 1.6) * k
                if (i // 5) % 4 == 3 and i < n * 0.72:
                    continue
                x, y = px[i], py[i]
                x0, x1, y0, y1 = int(max(0, x - w - 2)), int(min(W, x + w + 3)), int(max(0, y - w - 2)), int(min(H, y + w + 3))
                if x1 <= x0 or y1 <= y0:
                    continue
                c = np.clip(w - np.hypot(xx[y0:y1, x0:x1] - x, yy[y0:y1, x0:x1] - y) + 0.5, 0, 1)
                cover[y0:y1, x0:x1] = np.minimum(cover[y0:y1, x0:x1], 1 - c)
        for q in d.get("moons", []):
            cx, cy, r = q[0] * W, q[1] * H, q[2] * W
            dd = np.hypot(xx - cx, yy - cy)
            inside = np.clip(r - dd + 0.5, 0, 1)
            ph = (dd * (1 + 0.02 * jx)) / (8.5 * k)
            side = ((xx - cx) * q[3] + (yy - cy) * q[4]) / r if len(q) > 4 else np.zeros_like(xx)
            half = np.clip(0.02 + 0.44 * np.clip(side, 0, 1), 0, 0.48)
            lines = np.clip((half - np.abs(ph - np.round(ph))) * 8.5 * k + 0.5, 0, 1) * (half > 0.05)
            cover = cover * (1 - inside) + inside * lines
        return cover, main, pale, key

    # --- the press --------------------------------------------------------------------------------

    def press(self, pale, main, cover, key):
        H, W, k, seed = self.H, self.W, self.k, self.seed
        rng = np.random.default_rng(seed + 50)
        m = int((0.012 if self.cut else 0.030) * W)          # paper margin round the block
        ph, pw = H + 2 * m, W + 2 * m
        pad = [(m, m), (m, m)]
        ragged = [noise((ph, pw), 5 * k, seed + 51 + i) * 0.8 * k + noise((ph, pw), 1.6 * k, seed + 54 + i) * 0.35 * k for i in range(3)]
        yy, xx = np.mgrid[0:ph, 0:pw].astype(np.float32)
        d_in = np.minimum(np.minimum(yy - m, ph - 1 - m - yy), np.minimum(xx - m, pw - 1 - m - xx))

        def plate(a, off, warp, i):
            """One block on the paper: moved, its edges alive, cut off at its own border."""
            q = np.pad(a, pad + [(0, 0)] * (a.ndim - 2), mode="edge")
            crd = [yy - off[0] + warp * ragged[1], xx - off[1] + warp * ragged[2]]
            if q.ndim == 3:
                return np.stack([ndi.map_coordinates(q[..., c], crd, order=1, mode="nearest") for c in range(3)], -1)
            return ndi.map_coordinates(q, crd, order=1, mode="nearest")
        border = [np.clip(d_in + ragged[0] * 1.4 + o + 0.5, 0, 1) for o in (0.0, -1.2 * k, 0.6 * k)]
        turn = rng.uniform(-1, 1, 4) * k
        o_pale, o_main = (turn[0] * 1.3, turn[1] * 1.3), (turn[2] * 0.9, turn[3] * 0.9)
        # ink never lies quite even; a few specks stay dry
        roll = 1.0 - 0.055 * (0.5 + 0.5 * np.tanh(noise((ph, pw), 14 * k, seed + 61))) - 0.05 * soft(noise((ph, pw), 1.1 * k, seed + 62), 1.2, 2.6)
        dry = [1.0 - soft(noise((ph, pw), 0.9 * k, seed + 63 + i), 2.75, 3.3) for i in range(3)]
        paper = np.ones((ph, pw, 3), np.float32) * PAPER
        paper *= (1.0 + 0.010 * noise((ph, pw), 1.0 * k, seed + 70) + 0.008 * noise((ph, pw), 9 * k, seed + 71))[..., None]
        c1 = border[1] * dry[0]
        img = paper * (1 - c1[..., None]) + paper / PAPER * plate(pale, o_pale, 0.6, 0) * c1[..., None]
        c2 = plate(cover, o_main, 0.8, 1) * border[2] * dry[1] * roll
        col = plate(main, o_main, 0.8, 1)
        img = img * (1 - c2[..., None]) + col * c2[..., None]
        c3 = plate(key, (0, 0), 0.7, 2) * border[0] * dry[2] * (0.5 + 0.5 * roll) * 0.985
        ink = KEY * (1.0 + 0.05 * noise((ph, pw), 1.4 * k, seed + 72))[..., None]
        img = img * (1 - c3[..., None]) + ink * c3[..., None]
        if self.cut:
            a = np.maximum(np.clip(d_in + ragged[0] * 1.4 + 0.5, 0, 1), 0)[..., None]
            img = np.concatenate([img, a], -1)
        im = Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA" if self.cut else "RGB")
        return im.resize((self.px, round(self.px * ph / pw)), Image.LANCZOS)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("--px", type=int, default=960)
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--cut", action="store_true", help="no paper round the picture (portraits)")
    ap.add_argument("--shadow", action="store_true", help="only the dark outline (<name>_shadow.png)")
    a = ap.parse_args()
    only = [x for x in a.only.split(",") if x]
    os.makedirs(a.out, exist_ok=True)
    for f in sorted(glob.glob(os.path.join(a.dir, "*.npz"))):
        n = os.path.basename(f)[:-4]
        if only and n not in only:
            continue
        Print(f, a.px, a.cut, a.shadow).make().save(os.path.join(a.out, n + ("_shadow" if a.shadow else "") + ".png"), optimize=True)
        print("print", n, flush=True)
