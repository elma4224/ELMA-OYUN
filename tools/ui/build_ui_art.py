#!/usr/bin/env python3
"""The small signs of the menus (assets/ui/sign_*.png): clean shapes with round
ends, white with alpha, so the game can tint them. The cards themselves are
drawn by the engine (scripts/ui/soft_box.gd).

  python3 tools/ui/build_ui_art.py [--only name,name]
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "assets", "ui")
GRID = 96         # the shapes are written on a 96 x 96 field
S = 128           # and saved at this size (shown at 48 or smaller)


def sign(name, draw):
    k = 8
    im = Image.new("L", (GRID * k, GRID * k), 0)
    d = ImageDraw.Draw(im)
    draw(d, lambda *p: [(x * k, y * k) for x, y in p], k)
    a = np.asarray(im.resize((S, S), Image.LANCZOS))
    rgba = np.dstack([np.full((S, S, 3), 255, np.uint8), a])
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "sign_" + name + ".png"), optimize=True)
    print("ui sign_" + name)


def poly(d, P, pts, fill=255):
    d.polygon(P(*pts), fill=fill)


def stroke(d, P, k, pts, w, fill=255, close=False):
    p = P(*(pts + [pts[0]] if close else pts))
    d.line(p, fill=fill, width=int(w * k), joint="curve")
    for x, y in p:
        d.ellipse((x - w * k / 2, y - w * k / 2, x + w * k / 2, y + w * k / 2), fill=fill)


def signs():
    """Name -> how it is drawn."""
    out = {}

    def shard(d, P, k):
        # the visitors' money: a splinter of crystal with two facets
        o = [(48, 8), (68, 34), (60, 84), (40, 88), (26, 40)]
        poly(d, P, o)
        poly(d, P, [(48, 18), (55, 38), (50, 78), (44, 80), (34, 42)], 0)
        stroke(d, P, k, [(48, 14), (47, 82)], 4.5)
        stroke(d, P, k, [(30, 40), (47, 46), (64, 36)], 4)
    out["shard"] = shard

    def bolt(d, P, k):
        poly(d, P, [(56, 6), (22, 54), (44, 54), (36, 90), (74, 38), (51, 38)])
    out["bolt"] = bolt

    def air(d, P, k):
        for y, x1 in ((30, 74), (48, 84), (66, 62)):
            pts = [(12 + t * (x1 - 12) / 16.0, y + 5 * np.sin(t * 0.8 + y)) for t in range(17)]
            stroke(d, P, k, pts, 7)
    out["air"] = air

    def check(d, P, k):
        stroke(d, P, k, [(16, 52), (38, 74), (80, 20)], 12)
    out["check"] = check

    def cross(d, P, k):
        stroke(d, P, k, [(22, 22), (74, 74)], 11)
        stroke(d, P, k, [(74, 22), (22, 74)], 11)
    out["cross"] = cross

    def arrow(d, P, k):
        stroke(d, P, k, [(14, 48), (78, 48)], 9)
        stroke(d, P, k, [(54, 24), (80, 48), (54, 72)], 9)
    out["arrow"] = arrow

    def chevron(d, P, k):
        stroke(d, P, k, [(36, 18), (64, 48), (36, 78)], 11)
    out["chevron"] = chevron

    def lock(d, P, k):
        d.rounded_rectangle([18 * k, 42 * k, 78 * k, 86 * k], 7 * k, fill=255)
        d.arc([28 * k, 10 * k, 68 * k, 66 * k], 180, 360, fill=255, width=int(9 * k))
        d.ellipse([42 * k, 54 * k, 54 * k, 66 * k], fill=0)
        poly(d, P, [(45, 62), (51, 62), (53, 77), (43, 77)], 0)
    out["lock"] = lock

    def clock(d, P, k):
        d.ellipse([10 * k, 10 * k, 86 * k, 86 * k], outline=255, width=int(8 * k))
        stroke(d, P, k, [(48, 28), (48, 50), (64, 60)], 7)
    out["clock"] = clock

    def star(d, P, k):
        # a cut stone seen from above: flawless
        pts = [(48 + 38 * np.cos(np.pi * i / 4 + np.pi / 8), 48 + 38 * np.sin(np.pi * i / 4 + np.pi / 8)) for i in range(8)]
        inn = [(48 + 18 * np.cos(np.pi * i / 4 + np.pi / 8), 48 + 18 * np.sin(np.pi * i / 4 + np.pi / 8)) for i in range(8)]
        stroke(d, P, k, pts, 6, close=True)
        stroke(d, P, k, inn, 5, close=True)
        for i in range(8):
            stroke(d, P, k, [pts[i], inn[i]], 4)
    out["cut"] = star

    def crack(d, P, k):
        stroke(d, P, k, [(56, 6), (42, 30), (56, 46), (36, 66), (46, 90)], 8)
        stroke(d, P, k, [(56, 46), (76, 52)], 6)
        stroke(d, P, k, [(42, 30), (24, 26)], 6)
    out["crack"] = crack

    def weight(d, P, k):
        poly(d, P, [(26, 34), (70, 34), (84, 86), (12, 86)])
        d.ellipse([34 * k, 8 * k, 62 * k, 36 * k], outline=255, width=int(8 * k))
    out["weight"] = weight

    def shine(d, P, k):
        for cx, cy, r in ((42, 52, 34), (76, 20, 15)):
            pts = []
            for i in range(8):
                rr = r if i % 2 == 0 else r * 0.24
                pts.append((cx + rr * np.sin(np.pi * i / 4), cy - rr * np.cos(np.pi * i / 4)))
            poly(d, P, pts)
    out["shine"] = shine

    def pin(d, P, k):
        d.ellipse([28 * k, 6 * k, 68 * k, 46 * k], fill=255)
        poly(d, P, [(42, 40), (54, 40), (49, 92), (47, 92)])
        d.ellipse([38 * k, 14 * k, 48 * k, 24 * k], fill=0)
    out["pin"] = pin

    def save_disk(d, P, k):
        # a page with a turned corner: a written record
        stroke(d, P, k, [(22, 10), (60, 10), (78, 28), (78, 86), (22, 86)], 7, close=True)
        stroke(d, P, k, [(60, 10), (60, 28), (78, 28)], 6)
        for y in (44, 57, 70):
            stroke(d, P, k, [(34, y), (66, y)], 5)
    out["page"] = save_disk

    def gear(d, P, k):
        for i in range(8):
            a = np.pi * i / 4
            c, s = np.cos(a), np.sin(a)
            q = [(48 + c * x - s * y, 48 + s * x + c * y) for x, y in ((22, -9), (41, -7), (41, 7), (22, 9))]
            poly(d, P, q)
        d.ellipse([20 * k, 20 * k, 76 * k, 76 * k], fill=255)
        d.ellipse([36 * k, 36 * k, 60 * k, 60 * k], fill=0)
    out["gear"] = gear

    def door(d, P, k):
        stroke(d, P, k, [(24, 88), (24, 10), (72, 10), (72, 88)], 7)
        poly(d, P, [(32, 18), (58, 26), (58, 88), (32, 88)])
        d.ellipse([48 * k, 54 * k, 54 * k, 60 * k], fill=0)
        stroke(d, P, k, [(10, 88), (86, 88)], 7)
    out["door"] = door

    def rock(d, P, k):
        o = [(20, 34), (42, 12), (68, 18), (86, 46), (74, 78), (40, 86), (12, 64)]
        stroke(d, P, k, o, 7, close=True)
        stroke(d, P, k, [(42, 12), (50, 40), (86, 46)], 5)
        stroke(d, P, k, [(50, 40), (34, 62), (12, 64)], 5)
        stroke(d, P, k, [(34, 62), (40, 86)], 5)
    out["rock"] = rock

    def book(d, P, k):
        stroke(d, P, k, [(48, 22), (30, 14), (10, 16), (10, 76), (30, 74), (48, 82), (66, 74), (86, 76), (86, 16), (66, 14)], 6.5, close=True)
        stroke(d, P, k, [(48, 22), (48, 80)], 5)
        for y in (32, 44, 56):
            stroke(d, P, k, [(20, y), (38, y + 3)], 4)
            stroke(d, P, k, [(58, y + 3), (76, y)], 4)
    out["book"] = book

    def heart(d, P, k):
        # two cups on one table: closeness
        for x in (12, 52):
            poly(d, P, [(x, 34), (x + 32, 34), (x + 27, 68), (x + 5, 68)])
        stroke(d, P, k, [(6, 80), (90, 80)], 7)
        stroke(d, P, k, [(24, 24), (30, 16), (24, 8)], 4.5)
        stroke(d, P, k, [(64, 24), (70, 16), (64, 8)], 4.5)
    out["cups"] = heart

    # the mouse: which of its parts is meant is filled
    def mouse_body(d, P, k):
        d.rounded_rectangle([20 * k, 5 * k, 76 * k, 91 * k], 28 * k, outline=255, width=int(7 * k))
        stroke(d, P, k, [(23, 44), (73, 44)], 5)

    def button(d, P, side):
        pts = [(27, 40), (45, 40), (45, 12), (38, 14), (31, 20), (27, 29)]
        poly(d, P, [(x if side < 0 else 96 - x, y) for x, y in pts])

    def mouse_left(d, P, k):
        mouse_body(d, P, k)
        button(d, P, -1)
        stroke(d, P, k, [(48, 9), (48, 44)], 5)
    out["mouse_left"] = mouse_left

    def mouse_right(d, P, k):
        mouse_body(d, P, k)
        button(d, P, 1)
        stroke(d, P, k, [(48, 9), (48, 44)], 5)
    out["mouse_right"] = mouse_right

    def mouse_wheel(d, P, k):
        mouse_body(d, P, k)
        d.rounded_rectangle([40 * k, 14 * k, 56 * k, 40 * k], 8 * k, fill=255)
    out["mouse_wheel"] = mouse_wheel

    def mouse(d, P, k):
        # it is only moved
        d.rounded_rectangle([28 * k, 16 * k, 68 * k, 80 * k], 20 * k, outline=255, width=int(6.5 * k))
        stroke(d, P, k, [(48, 28), (48, 40)], 6)
        for s in (-1, 1):
            poly(d, P, [(48 + s * 45, 48), (48 + s * 30, 36), (48 + s * 30, 60)])
    out["mouse"] = mouse

    def tool(d, P, k):
        # a hammer, its head up at the left
        stroke(d, P, k, [(40, 40), (80, 82)], 11)
        poly(d, P, [(16, 42), (44, 12), (58, 22), (50, 32), (56, 38), (36, 58), (30, 52), (24, 54)])
    out["tool"] = tool

    def face(d, P, k):
        # one of the visitors: a long head with large eyes
        d.ellipse([18 * k, 4 * k, 78 * k, 62 * k], fill=255)
        pts = [(48 + s * x, y) for s in (-1, 1) for x, y in ((29.5, 38), (27, 52), (20, 68), (11, 81), (5, 87), (0, 89))]
        poly(d, P, pts[:6] + pts[6:][::-1])
        for s in (-1, 1):                                 # the eyes, their outer ends higher
            c, n = np.cos(0.52), np.sin(0.52)
            poly(d, P, [(48 + s * (14.5 + 11.5 * np.cos(t) * c + 6.8 * np.sin(t) * n), 50 - 11.5 * np.cos(t) * n + 6.8 * np.sin(t) * c) for t in np.linspace(0, 2 * np.pi, 40)], 0)
    out["face"] = face

    def speech(d, P, k):
        d.rounded_rectangle([8 * k, 12 * k, 88 * k, 68 * k], 16 * k, fill=255)
        poly(d, P, [(24, 60), (48, 66), (22, 90)])
        for y, x1 in ((32, 70), (48, 54)):
            stroke(d, P, k, [(26, y), (x1, y)], 7, 0)
    out["speech"] = speech

    def photo(d, P, k):
        # a picture card: a sun over hills
        d.rounded_rectangle([8 * k, 14 * k, 88 * k, 82 * k], 10 * k, outline=255, width=int(7 * k))
        d.ellipse([58 * k, 26 * k, 74 * k, 42 * k], fill=255)
        poly(d, P, [(18, 72), (38, 40), (52, 60), (60, 50), (78, 72)])
    out["photo"] = photo

    def order(d, P, k):
        # a list on a clip board, two lines ticked off
        d.rounded_rectangle([16 * k, 14 * k, 80 * k, 90 * k], 9 * k, outline=255, width=int(7 * k))
        d.rounded_rectangle([34 * k, 6 * k, 62 * k, 24 * k], 6 * k, fill=255)
        for y in (42, 66):
            stroke(d, P, k, [(28, y), (34, y + 6), (43, y - 6)], 5)
            stroke(d, P, k, [(54, y), (68, y)], 6)
    out["order"] = order

    def keys(d, P, k):
        # a key board with a space bar
        d.rounded_rectangle([6 * k, 22 * k, 90 * k, 76 * k], 10 * k, outline=255, width=int(7 * k))
        for y, xs in ((38, (22, 35, 48, 61, 74)), (50, (28, 41, 54, 67))):
            for x in xs:
                d.rounded_rectangle([(x - 4) * k, (y - 4) * k, (x + 4) * k, (y + 4) * k], 2 * k, fill=255)
        stroke(d, P, k, [(34, 63), (62, 63)], 7)
    out["keys"] = keys

    def tablet(d, P, k):
        d.rounded_rectangle([6 * k, 18 * k, 90 * k, 78 * k], 10 * k, outline=255, width=int(7 * k))
        stroke(d, P, k, [(28, 34), (28, 62)], 6)
        for y, x1 in ((38, 72), (50, 72), (62, 58)):
            stroke(d, P, k, [(42, y), (x1, y)], 5)
    out["tablet"] = tablet
    return out


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    only = [x for x in ap.parse_args().only.split(",") if x]
    for n, f in signs().items():
        if not only or n in only:
            sign(n, f)
