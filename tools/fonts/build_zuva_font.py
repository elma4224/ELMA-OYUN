"""Draws the visitors' own script as a font: assets/fonts/Zuva.ttf.

    python tools/fonts/build_zuva_font.py [preview.png]      (needs fonttools, shapely, pillow)

Soft single-weight signs on one long water line: consonants stand on the line
as tall bent reeds, vowels are the small marks that hang on them. Letters a-z
and the digits have signs; Turkish letters fall back to their plain cousin.
"""
import math
import os
import sys

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely.affinity import scale
from shapely.geometry import LineString, Point
from shapely.ops import unary_union

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "fonts", "Zuva.ttf")
EM, W = 1000, 36                      # units, half the stroke width


def line(*pts):
    return LineString(pts).buffer(W, 12)


def arc(cx, cy, r, a0, a1, ry=None):
    ry = r if ry is None else ry
    n = max(6, int(abs(a1 - a0) / 9))
    return LineString([(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
                       for i in range(n + 1)]).buffer(W, 12)


def ring(cx, cy, r):
    return Point(cx, cy).buffer(r + W, 24).difference(Point(cx, cy).buffer(r - W, 24))


def dot(cx, cy, r=52):
    return Point(cx, cy).buffer(r, 16)


# x 0..width, water line y = 0, reeds reach y = 700, roots y = -200. The keys
# only name the drawings; SIGN below says which drawing stands for which letter.
SHAPES = {
    "z": (430, [arc(215, 520, 130, 200, 20), arc(215, 180, 210, 100, -60, 180), line((178, 356), (215, 390))]),
    "b": (420, [line((110, 700), (110, 0)), arc(110, 150, 190, 90, -90, 150)]),
    "v": (460, [arc(230, 260, 160, 180, 360, 260), line((70, 260), (70, 520)), line((390, 260), (390, 700))]),
    "n": (440, [arc(220, 300, 150, 0, 180, 250), line((70, 300), (70, 0)), line((370, 300), (370, -160))]),
    "r": (380, [line((110, 0), (110, 560)), arc(230, 560, 120, 180, 30)]),
    "l": (330, [arc(230, 160, 130, 180, 290, 160), line((100, 160), (100, 700))]),
    "m": (560, [arc(170, 330, 100, 0, 180, 170), arc(390, 330, 110, 0, 180, 170), line((70, 330), (70, 0)), line((275, 330), (275, 120)), line((500, 330), (500, 0))]),
    "t": (420, [line((210, 700), (210, 0)), arc(210, 430, 140, 200, 340, 90)]),
    "k": (430, [line((100, 700), (100, 0)), arc(330, 380, 210, 190, 260, 330), arc(330, 480, 200, 170, 90, 180)]),
    "s": (420, [arc(210, 420, 130, 30, 250, 130), arc(210, 130, 130, 70, -150, 130)]),
    "h": (450, [line((100, 700), (100, 0)), line((350, 0), (350, 330)), arc(225, 330, 125, 0, 90, 130)]),
    "d": (440, [ring(200, 160, 130), line((330, 160), (330, 700))]),
    "p": (420, [ring(230, 330, 130), line((100, 330), (100, -200))]),
    "g": (430, [ring(210, 260, 130), arc(210, -20, 130, 0, -150, 150), line((340, 260), (340, -20))]),
    "y": (420, [arc(210, 330, 130, 180, 360, 180), line((80, 330), (80, 480)), line((340, 480), (340, 330)), line((210, 150), (210, -200))]),
    "f": (380, [arc(240, 560, 130, 60, 180), line((110, 560), (110, 0)), dot(270, 300)]),
    "c": (400, [arc(230, 300, 170, 60, 300, 250)]),
    "j": (330, [line((210, 480), (210, 0)), arc(110, 0, 100, 0, -140, 170), dot(210, 650)]),
    "q": (440, [ring(220, 300, 140), dot(220, 300), line((360, 300), (360, -200))]),
    "x": (430, [arc(60, 250, 170, -70, 70, 260), arc(390, 250, 170, 110, 250, 260)]),
    "w": (600, [arc(170, 230, 110, 180, 360, 230), arc(410, 230, 120, 180, 360, 230), line((60, 230), (60, 460)), line((530, 230), (530, 460))]),
}
# letter -> (drawing, mirrored): far from the Latin letter of the same sound
SIGN = {"z": ("k", 1), "b": ("y", 0), "v": ("t", 0), "n": ("g", 1), "r": ("x", 0), "l": ("r", 1), "m": ("q", 1), "t": ("m", 0),
        "k": ("z", 1), "s": ("n", 0), "h": ("f", 1), "d": ("w", 0), "p": ("h", 1), "g": ("p", 1), "y": ("b", 1), "f": ("c", 0),
        "c": ("j", 1), "j": ("l", 1), "q": ("d", 0), "x": ("v", 1), "w": ("s", 1)}
G = {}
for _l, (_k, _flip) in SIGN.items():
    _w, _sh = SHAPES[_k]
    G[_l] = (_w, [scale(q, -1.0, 1.0, origin=(_w / 2, 0)) for q in _sh] if _flip else _sh)
# vowels: small marks on the water line
G.update({
    "a": (300, [ring(150, 120, 92), dot(150, 330, 44)]),
    "e": (290, [arc(145, 60, 100, 180, 0, 150)]),
    "i": (190, [dot(95, 40, 48), dot(95, 210, 48)]),
    "o": (320, [arc(160, 200, 100, 180, 360, 160), dot(160, 220, 40)]),
    "u": (300, [line((90, 0), (90, 230)), line((210, 0), (210, 230))]),
})
DIGITS = {
    "zero": (360, [ring(180, 330, 110)]),
    "one": (220, [line((110, 60), (110, 600))]),
    "two": (320, [line((90, 60), (90, 600)), line((230, 60), (230, 600))]),
    "three": (440, [line((90, 60), (90, 600)), line((220, 60), (220, 600)), line((350, 60), (350, 600))]),
    "four": (380, [line((190, 60), (190, 600)), arc(190, 330, 130, 180, 360, 130)]),
    "five": (380, [ring(190, 330, 130), line((190, 60), (190, 600))]),
    "six": (460, [ring(170, 330, 110), line((370, 60), (370, 600))]),
    "seven": (560, [ring(170, 330, 110), line((360, 60), (360, 600)), line((480, 60), (480, 600))]),
    "eight": (420, [ring(210, 470, 110), ring(210, 180, 110)]),
    "nine": (560, [ring(170, 470, 100), ring(170, 190, 100), line((430, 60), (430, 600))]),
}
PUNCT = {"period": (200, [dot(100, 30)]), "comma": (200, [arc(60, 30, 60, 60, -60)]), "question": (320, [arc(160, 420, 110, 200, -80), dot(160, 60)]),
         "exclam": (200, [line((100, 260), (100, 680)), dot(100, 60)]), "hyphen": (320, [line((70, 260), (250, 260))])}


def glyph(shapes):
    pen = TTGlyphPen(None)
    g = unary_union(shapes)
    polys = list(g.geoms) if g.geom_type == "MultiPolygon" else [g]
    for p in polys:
        p = p.simplify(1.2)
        for ring_, want_cw in [(p.exterior, True)] + [(h, False) for h in p.interiors]:
            pts = [(int(round(x)), int(round(y))) for x, y in ring_.coords[:-1]]
            area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1]))
            if (area < 0) != want_cw:
                pts.reverse()
            pen.moveTo(pts[0])
            for q in pts[1:]:
                pen.lineTo(q)
            pen.closePath()
    return pen.glyph()


def main():
    names = [".notdef", "space"] + sorted(G) + list(DIGITS) + list(PUNCT)
    glyphs, adv = {".notdef": TTGlyphPen(None).glyph(), "space": TTGlyphPen(None).glyph()}, {".notdef": (300, 0), "space": (330, 0)}
    for src in (G, DIGITS, PUNCT):
        for n, (w, shapes) in src.items():
            glyphs[n] = glyph(shapes)
            adv[n] = (w + 70, 0)
    cmap = {32: "space"}
    for c in G:
        cmap[ord(c)] = cmap[ord(c.upper())] = c
    for ch, base in zip("çğıöşüâîûÇĞİÖŞÜ", "cgiosuaiucgiosu"):
        cmap[ord(ch)] = base
    for d, n in zip("0123456789", DIGITS):
        cmap[ord(d)] = n
    for ch, n in zip(".,?!-", PUNCT):
        cmap[ord(ch)] = n
    cmap[ord("…")] = "period"
    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder(names)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics({n: (adv[n][0], glyphs[n].xMin if hasattr(glyphs[n], "xMin") and glyphs[n].numberOfContours else 0) for n in names})
    fb.setupHorizontalHeader(ascent=820, descent=-260)
    fb.setupNameTable({"familyName": "Zuva", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=820, sTypoDescender=-260, usWinAscent=820, usWinDescent=260)
    fb.setupPost()
    fb.save(OUT)
    print("saved", os.path.abspath(OUT), len(cmap), "characters")
    if len(sys.argv) > 1:
        from PIL import Image, ImageDraw, ImageFont
        im = Image.new("RGB", (1500, 640), "#e4dccb")
        d = ImageDraw.Draw(im)
        f = ImageFont.truetype(OUT, 92)
        for i, t in enumerate(["zib zab. zuva ba zubiri?", "abcdefghijklm", "nopqrstuvwxyz", "0123456789 .,?!-", "nema zuva tolu vire"]):
            d.text((40, 20 + i * 120), t, font=f, fill="#33425c")
        im.save(sys.argv[1])


if __name__ == "__main__":
    main()
