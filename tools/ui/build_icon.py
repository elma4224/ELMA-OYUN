#!/usr/bin/env python3
"""The game's icon and the picture shown while it starts, printed like the
catalogue pictures.

    bash tools/blender/blender.sh tools/ui/render_pictures.py -- --out DIR --only icon_geode --size 1024
    python3 tools/ui/build_icon.py DIR

Writes assets/ui/icon.png (256, the window's icon), assets/ui/icon.ico (every
size Windows asks for, goes into the exe) and assets/ui/splash.png (navy, the
same navy as GameRoot's curtain and the project's boot_splash/bg_color).
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

import print_pictures as P

ROOT = P.ROOT
UI = os.path.join(ROOT, "assets", "ui")
FONTS = os.path.join(ROOT, "assets", "fonts")
RUST = np.array([0xC9, 0x6F, 0x40]) / 255.0
NAVY = (0x26, 0x34, 0x4A)
CREAM = (0xED, 0xE4, 0xD3)
SOFT = (0xA9, 0xB0, 0xB8)
SIZES = (16, 20, 24, 32, 40, 48, 64, 128, 256)


def picture(f, px):
    return Image.fromarray((P.printed(f, px) * 255 + 0.5).astype(np.uint8), "RGBA")


def tile(px):
    """The rust-coloured printed tile the geode sits on."""
    k = 4
    n = px * k
    m = Image.new("L", (n, n), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, n - 1, n - 1), radius=int(n * 0.17), fill=255)
    a = np.asarray(m.resize((px, px), Image.LANCZOS)).astype(np.float32) / 255
    grain = P.noise((px, px), max(px / 40.0, 0.8), 4) * 0.018 if px >= 64 else np.zeros((px, px))
    rgb = np.clip(RUST * (1 + grain[..., None]), 0, 1)
    return Image.fromarray((np.dstack([rgb, a]) * 255 + 0.5).astype(np.uint8), "RGBA")


def icon(f, px):
    out = tile(px)
    side = round(px * (0.96 if px >= 64 else 1.08))         # the picture has its own margin
    # the ink line is about a pixel wide at any size; small icons get a finer one
    pic = picture(f, side) if px >= 64 else picture(f, side * 3).resize((side, side), Image.LANCZOS)
    full = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    full.paste(pic, ((px - side) // 2, (px - side) // 2))
    out.alpha_composite(full)
    return out


def splash(f):
    w, h = 1920, 1080
    out = Image.new("RGBA", (w, h), NAVY + (255,))
    pic = picture(f, 430)
    # cut out of paper: a cream edge, so the dark side of the rock stays off the navy
    room = Image.new("RGBA", (470, 470), (0, 0, 0, 0))
    room.paste(pic, (20, 20))
    edge = P.grow(np.asarray(room)[..., 3] > 128, 7)
    cut = np.dstack([np.broadcast_to(np.array(CREAM, np.float32), edge.shape + (3,)), edge * 255])
    at = ((w - 470) // 2, 190)
    out.alpha_composite(Image.fromarray(cut.astype(np.uint8), "RGBA"), at)
    out.alpha_composite(room, at)
    d = ImageDraw.Draw(out)
    title = ImageFont.truetype(os.path.join(FONTS, "BarlowCondensed-Bold.ttf"), 148)
    small = ImageFont.truetype(os.path.join(FONTS, "Barlow-Medium.ttf"), 34)
    d.text((w / 2, 735), "Jeot Kırıcı", font=title, fill=CREAM, anchor="mm")
    d.text((w / 2, 855), "Yükleniyor", font=small, fill=SOFT, anchor="mm")
    return out.convert("RGB")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    a = ap.parse_args()
    f = os.path.join(a.dir, "icon_geode.npz")
    pics = [icon(f, s) for s in SIZES]
    pics[-1].save(os.path.join(UI, "icon.png"), optimize=True)
    pics[-1].save(os.path.join(UI, "icon.ico"), sizes=[(s, s) for s in SIZES], append_images=pics[:-1])
    splash(f).save(os.path.join(UI, "splash.png"), optimize=True)
    print("icon.png, icon.ico, splash.png")
