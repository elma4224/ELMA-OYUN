"""The little ear Ubzum draws on the laser platform with chalk (visit "makine").
Writes assets/ui/pics/chalk_ear.png; the game lays it on the machine as a decal.

  /opt/pyenv/bin/python tools/ui/chalk.py
"""
import os

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

SIZE = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "pics", "chalk_ear.png")
CHALK = (104, 78, 152)          # their own chalk: purple, it shows on the cream body
# strokes in a 100 x 100 box, y down; the hand presses harder in the middle
STROKES = [
    ([(41, 60), (35, 48), (36, 31), (48, 19), (63, 20), (73, 31), (73, 46), (65, 58), (58, 67), (56, 78), (47, 85), (39, 79)], 3.5),
    ([(47, 52), (45, 41), (50, 31), (60, 31), (64, 40), (59, 49), (52, 55), (54, 64)], 2.8),
    ([(25, 38), (21, 47), (24, 57)], 2.5),
    ([(15, 32), (9, 47), (14, 63)], 2.5),
]


def curve(points):
    """A smooth line through the points (Catmull-Rom), nine steps a unit."""
    p = np.array(points, float)
    n = int(9 * np.linalg.norm(np.diff(p, axis=0), axis=1).sum())
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        t = np.linspace(0, 1, n // (len(p) - 3), endpoint=False)[:, None]
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(out)


def main():
    rng = np.random.default_rng(7)
    ink = np.zeros((SIZE, SIZE))
    s = SIZE / 100.0
    for points, width in STROKES:
        line = curve(points)
        wob = gaussian_filter(rng.normal(size=len(line)), 60) * 7.0
        for i, (x, y) in enumerate(line):
            t = i / len(line)
            press = 0.62 + 0.38 * np.sin(np.pi * min(1.0, t * 1.15 + 0.05)) + 0.25 * wob[i]
            r = width * s * 0.5 * (0.75 + 0.35 * press)
            n = 18
            a, d = rng.uniform(0, 2 * np.pi, n), r * np.sqrt(rng.uniform(0, 1, n))
            px = np.clip(((x + 0.35 * wob[i]) * s + np.cos(a) * d).astype(int), 0, SIZE - 1)
            py = np.clip(((y + 0.35 * wob[i]) * s + np.sin(a) * d).astype(int), 0, SIZE - 1)
            np.add.at(ink, (py, px), 0.34 * press)
    # the paint under it is not quite smooth: chalk stays on the high spots
    grain = zoom(rng.random((SIZE // 3 + 2, SIZE // 3 + 2)), 3, order=1)[:SIZE, :SIZE]
    a = np.clip(gaussian_filter(ink, 1.0) * 1.5, 0, 1) * np.clip((grain - 0.18) * 2.4, 0.12, 1.0)
    dust = np.clip(gaussian_filter(ink, 9) * 0.55, 0, 0.16)
    a = np.clip(np.maximum(a * 0.95, dust), 0, 1)
    img = np.zeros((SIZE, SIZE, 4), np.uint8)
    img[..., :3] = CHALK
    img[..., 3] = (a * 255).astype(np.uint8)
    Image.fromarray(img).save(OUT, optimize=True)
    print("chalk ear", os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    main()
