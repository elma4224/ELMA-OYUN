"""Rooms that dock to the workshop: doors and collars, and what stands in the
storage room, the bedroom, the greenhouse, the laboratory, the drone hangar and
the dome (scripts/station/station_rooms.gd places them).

    bash tools/blender/blender.sh tools/blender/build_rooms.py -- [--only props_dock,props_living]
        [--draft folder] [--module Bunk] [--views "32,22;-60,10"]

    props_dock      door frame, door leaf, tunnel, closed dock, the signs, the dome
    props_living    storage room and bedroom
    props_growing   greenhouse and laboratory
    props_flying    dome
    props_drones    drone room: the chart, the rack, the repair table
    props_dress     what fills walls and floors: high shelves, garden wall, lamps, pictures, pipes, floor paint

Same rules as build_hangar_props.py (axes, origins, atlas per kit): wall pieces
have the wall plane at z = 0 and face +z, floor pieces stand on y = 0.
"""

import math
import os
import random
import sys

import bmesh
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_hangar_props as P  # noqa: E402
import build_drone as D  # noqa: E402
import build_machines as M  # noqa: E402
import build_stand as T  # noqa: E402
import kit as K  # noqa: E402
from build_hangar_props import SLATE, X, Y, Z, rx, ry, rz  # noqa: E402
from build_machines import shard  # noqa: E402
from kit import CREAM, CYAN, INK, ORANGE, YELLOW  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

C = K.C
K.W.KINDS.update({
    "wall": {"c": C.PALETTE["WHITE_PANEL"], "r": 0.86},
    "seam": {"c": C.PALETTE["SEAM"], "r": 0.9},
    "baseboard": {"c": C.PALETTE["BASEBOARD"], "r": 0.8},
    "accent": {"c": C.PALETTE["ORANGE"], "r": 0.8},
    "ceil": {"c": "cbc7bf", "r": 0.88},
    "water": {"c": "5f9aa6", "r": 0.10},
    "tomato": {"c": "c4553a", "r": 0.42},
    "cloth_teal": {"c": "4a7f86", "r": 0.95, "cloth": 1.0},
    "cloth_rose": {"c": "b98a86", "r": 0.95, "cloth": 1.0},
    "tea_leaf": {"c": "5d5a36", "r": 0.9},
    "soot": {"c": "6b5a49", "r": 0.95},
    "paint_cream": {"c": "b9b2a2", "r": 0.82},
    "paint_orange": {"c": "b7633a", "r": 0.82},
    "paint_teal": {"c": "4c8088", "r": 0.82},
    "kraft": {"c": "b8966a", "r": 0.93},
    "sign_depo": {"c": "c96f40", "r": 0.7},
    "sign_yatak": {"c": "a97f4e", "r": 0.7},
    "sign_sera": {"c": "5f7d4d", "r": 0.7},
    "sign_lab": {"c": "3f737a", "r": 0.7},
    "sign_dron": {"c": "41506b", "r": 0.7},
    "sign_kubbe": {"c": "7a5ea6", "r": 0.7},
})
TAU = math.tau


# --- the way into a room ------------------------------------------------------------------------

OPEN_W, OPEN_H = 1.10, 2.24            # clear opening of a room door
DOOR_W = 1.44                          # two wall columns


def _frame(k):
    """Wall columns round a doorway: same rows and orange band as the hangar walls."""
    k.box("wall", (DOOR_W - 0.004, 0.316, 0.04), (0, 2.60, -0.02), 0.006, name="Panel")
    k.box("accent", (DOOR_W, 0.10, 0.046), (0, 2.81, -0.017), 0.004, name="Stripe")
    k.box("wall", (DOOR_W - 0.004, 0.336, 0.04), (0, 3.03, -0.02), 0.006, name="Panel")
    k.box("seam", (DOOR_W, 0.96, 0.05), (0, 2.72, -0.065), 0.0, name="Hidden")
    for sx in (-1, 1):
        x = sx * (OPEN_W / 2 + 0.085)
        k.rbox("cream", (0.17, OPEN_H + 0.03, 0.17), (x, (OPEN_H + 0.03) / 2, 0.015), r=0.03, axis="x", bevel=0.022, segs=3, name="Jamb")
        k.box("slate", (0.05, OPEN_H, 0.16), (sx * (OPEN_W / 2 + 0.028), OPEN_H / 2, -0.13), 0.006, name="Pocket")
        k.box("orange", (0.024, OPEN_H - 0.02, 0.045), (sx * (OPEN_W / 2 + 0.006), OPEN_H / 2, 0.02), 0.006, name="Seal")
        k.rbox("baseboard", (0.186, 0.15, 0.186), (x, 0.075, 0.015), r=0.02, bevel=0.010)
        for y in (0.42, 1.12, 1.82):
            k.bolt((x + sx * 0.03, y, 0.10), Z, 0.010, 0.006)
    k.rbox("cream", (DOOR_W + 0.012, 0.20, 0.19), (0, OPEN_H + 0.10, 0.015), r=0.04, axis="z", bevel=0.022, segs=3, name="Lintel")
    k.box("orange", (OPEN_W - 0.02, 0.024, 0.045), (0, OPEN_H - 0.006, 0.02), 0.006, name="Seal")


def room_door(k):
    """Frame of an open way: lamp over it, a hand plate on the right jamb."""
    _frame(k)
    k.rbox("slate", (0.34, 0.09, 0.05), (0, OPEN_H + 0.10, 0.120), r=0.02, axis="z", bevel=0.008)
    k.rbox("glow_cyan", (0.24, 0.028, 0.012), (0, OPEN_H + 0.10, 0.147), r=0.012, axis="z", bevel=0.004)
    x = OPEN_W / 2 + 0.085
    k.rbox("slate", (0.11, 0.24, 0.035), (x, 1.24, 0.112), r=0.025, axis="z", bevel=0.008)
    k.rbox("rubber", (0.075, 0.11, 0.012), (x, 1.21, 0.133), r=0.02, axis="z", bevel=0.004)
    k.cyl("glow_green", 0.011, 0.010, 0.008, (x, 1.315, 0.132), Z, 14, 0.002)
    k.box("steel_mid", (OPEN_W + 0.02, 0.014, 0.34), (0, 0.007, -0.07), 0.004, name="Sill")
    for i in range(9):
        k.box("charcoal", (0.05, 0.004, 0.20), (-0.44 + i * 0.11, 0.0155, -0.07), 0.001, 1, name="Hidden")


def room_leaf(k):
    """Right half of the sliding door (x from the middle); the left one is the
    same turned round, so both faces look alike."""
    w, h = 0.553, OPEN_H - 0.006
    cx = w / 2 + 0.001
    k.rbox("cream", (w, h, 0.052), (cx, h / 2 + 0.004, 0), r=0.012, axis="z", bevel=0.007)
    k.box("accent", (0.016, h - 0.01, 0.060), (0.009, h / 2 + 0.004, 0), 0.004, name="Seal")
    for s in (-1, 1):
        z = s * 0.026
        for y0, y1 in ((0.10, 0.78), (0.88, 1.32)):
            k.rbox("cream_soft", (w - 0.13, y1 - y0, 0.012), (cx + 0.01, (y0 + y1) / 2, z), r=0.03, axis="z", bevel=0.005)
        k.rbox("slate", (w - 0.13, 0.52, 0.014), (cx + 0.01, 1.72, z), r=0.10, axis="z", bevel=0.005)
        k.rbox("tint_glass", (w - 0.21, 0.44, 0.010), (cx + 0.01, 1.72, z + s * 0.006), r=0.07, axis="z", bevel=0.003)
        k.rbox("charcoal", (0.034, 0.24, 0.022), (0.075, 1.12, z + s * 0.004), r=0.014, axis="z", bevel=0.005)
        k.box("orange", (w - 0.10, 0.05, 0.010), (cx + 0.01, 0.055, z), 0.003)


def collar(k):
    """0.36 m of the tunnel between two rooms (from z = 0 back to z = -0.36)."""
    L = 0.36
    with k.at((0, 1.16, 0), pitch=-90):
        k.tub("slate", (1.36, L, 2.46), 0.05, 0.16, (0, 0, 0), floor=0, bevel=0.0, name="Shell")
        for i in range(3):
            k.tub("charcoal", (1.28, 0.05, 2.38), 0.035, 0.13, (0, 0.035 + i * 0.12, 0), floor=0, bevel=0.010, name="Fold")
    k.box("steel_mid", (1.22, 0.03, L), (0, -0.012, -L / 2), 0.003, name="Floor")
    k.rbox("rubber", (0.96, 0.010, L - 0.02), (0, 0.006, -L / 2), r=0.01, bevel=0.002)
    for i in range(3):
        k.box("charcoal", (0.94, 0.005, 0.03), (0, 0.0125, -0.06 - i * 0.12), 0.001, 1, name="Hidden")
    k.rbox("glow_warm", (0.34, 0.014, 0.10), (0, 2.292, -L / 2), r=0.02, bevel=0.004)
    for sx in (-1, 1):
        k.tube("orange_soft", [(sx * 0.565, 1.02, 0.0), (sx * 0.565, 1.02, -L)], 0.014, 10, 1, name="Rail", smooth=False)
        k.box("steel_mid", (0.05, 0.03, 0.02), (sx * 0.588, 1.02, -L / 2), 0.004)


def dock_blank(k):
    """A dock nobody uses yet: the same frame, shut with a round port."""
    _frame(k)
    k.rbox("cream_dark", (OPEN_W + 0.02, OPEN_H, 0.05), (0, OPEN_H / 2, -0.045), r=0.01, axis="z", bevel=0.004, name="Plate")
    y = 1.22
    k.lathe("slate", [(0.0, 0.0), (0.42, 0.0), (0.43, 0.02, 0.01), (0.40, 0.05, 0.012), (0.0, 0.05)], (0, y, -0.022), Z, 48, name="Port", k=3)
    k.lathe("cream", [(0.0, 0.0), (0.335, 0.0), (0.33, 0.026, 0.012), (0.20, 0.045, 0.03), (0.0, 0.05)], (0, y, 0.026), Z, 48, name="Lid", k=4)
    k.torus("orange", 0.375, 0.013, (0, y, 0.030), Z, 56, 8)
    for i in range(8):
        a = TAU * i / 8 + 0.2
        k.bolt((math.cos(a) * 0.40, y + math.sin(a) * 0.40, 0.022), Z, 0.013, 0.010)
    k.torus("charcoal", 0.115, 0.014, (0, y, 0.105), Z, 36, 8)
    for i in range(3):
        with k.at((0, y, 0.098), roll=i * 60 + 15):
            k.rbox("charcoal", (0.23, 0.02, 0.014), (0, 0, 0), r=0.006, axis="z", bevel=0.003)
    k.cyl("orange", 0.032, 0.026, 0.07, (0, y, 0.085), Z, 24, 0.006)
    k.decal(k.sheet.draw(300, 60, K.stencil("BOŞ YUVA", INK)), (0.36, 0.072), (0, 0.55, -0.0195), Z, Y, "cream_dark")
    k.decal(k.sheet.draw(300, 42, K.hazard()), (OPEN_W - 0.1, 0.05), (0, 0.10, -0.0195), Z, Y, "cream_dark")


SIGNS = {"depo": "DEPO", "yatak": "YATAK ODASI", "sera": "SERA", "lab": "LABORATUVAR", "dron": "DRON HANGARI", "kubbe": "GÖZLEM KUBBESİ"}


def sign(rid):
    """Enamel plate over a door (wall plane z = 0, origin: its middle). All plates
    share one letter height; a plate is as long as its word."""
    px, high, cap = 580, 0.21, 0.092                     # print pixels per metre, plate height, letter height

    def fn(k):
        text = SIGNS[rid]
        f = K.font("BarlowCondensed-Bold", 400)
        q = f.getbbox("H")
        name = K.font("BarlowCondensed-Bold", 400 * cap * px * k.sheet.SS / (q[3] - q[1]))
        wide = max(0.44, name.getlength(text) / px / k.sheet.SS + 0.19)

        def art(d, w, h, im):
            d.rounded_rectangle((h * 0.09, h * 0.09, w - h * 0.09, h * 0.91), h * 0.16, outline=CREAM, width=int(h * 0.035))
            d.text((w / 2, h / 2 + cap * px * k.sheet.SS / 2), text, font=name, fill=CREAM, anchor="ms")
        k.rbox("sign_" + rid, (wide, high, 0.022), (0, 0, 0.016), r=0.035, axis="z", bevel=0.006, segs=3)
        k.decal(k.sheet.draw(int(wide * px), int(high * px), art), (wide, high), (0, 0, 0.0275), Z, Y, "sign_" + rid)
        for sx in (-1, 1):
            k.screw((sx * (wide / 2 - 0.028), 0.0, 0.0275), Z, 0.008)
    return fn


DOME_R, DOME_H = 1.95, 1.18


def dome(k):
    """Ceiling plate with a round opening and the ribs of the dome over it
    (origin: ceiling plane, middle; the plate is 4.32 x 5.04 m)."""
    hw, hd = 2.16, 2.52
    corner = math.atan2(hd, hw)

    def rim(a):                                            # where the ray at angle a leaves the plate
        c, s = math.cos(a), math.sin(a)
        t = min(hw / max(abs(c), 1e-6), hd / max(abs(s), 1e-6))
        return (c * t, s * t)
    for i in range(24):                                    # petals round the opening, so no face has a hole in it
        a0, a1 = TAU * i / 24, TAU * (i + 1) / 24
        pts = [(DOME_R * math.cos(a0 + (a1 - a0) * j / 4), DOME_R * math.sin(a0 + (a1 - a0) * j / 4)) for j in range(5)] + [rim(a1)]
        pts += [rim(c) for c in (corner, math.pi - corner, math.pi + corner, TAU - corner) if a0 + 1e-6 < c < a1 - 1e-6]
        k.prism("ceil", pts + [rim(a0)], 0.0, 0.08, "y", bevel=0.006, name="Overhead")
    k.lathe("cream", [(DOME_R - 0.03, 0.09), (DOME_R - 0.03, -0.05, 0.015), (DOME_R + 0.13, -0.05, 0.02), (DOME_R + 0.13, 0.06), (DOME_R + 0.05, 0.09), (DOME_R - 0.03, 0.09)], (0, 0, 0), Y, 96, name="Ring", k=4)
    k.torus("orange", DOME_R + 0.05, 0.014, (0, -0.052, 0), Y, 96, 8)
    k.torus("glow_warm", DOME_R - 0.035, 0.012, (0, 0.03, 0), Y, 96, 6)
    for i in range(24):
        a = TAU * i / 24
        k.bolt((math.cos(a) * (DOME_R + 0.095), -0.046, math.sin(a) * (DOME_R + 0.095)), (0, -1, 0), 0.011, 0.008)
    R = (DOME_R ** 2 + DOME_H ** 2) / (2 * DOME_H)
    cy = DOME_H - R
    top = math.asin(min(1.0, DOME_R / R))

    def on(a, th, r=R):
        return (math.cos(a) * math.sin(th) * r, cy + math.cos(th) * r, math.sin(a) * math.sin(th) * r)
    for i in range(12):
        a = TAU * i / 12
        k.tube("slate", [on(a, top * t) for t in (1.0, 0.8, 0.6, 0.4, 0.2, 0.09)], 0.026, 8, 5, name="Rib")
        k.tube("cream", [on(a, top * t, R - 0.026) for t in (1.0, 0.8, 0.6, 0.4, 0.2, 0.09)], 0.012, 8, 5, name="RibLine")
    for t, r in ((0.70, 0.022), (0.38, 0.020)):
        th = top * t
        k.torus("slate", math.sin(th) * R, r, (0, cy + math.cos(th) * R, 0), Y, 72, 8)
    k.lathe("slate", [(0.0, 0.03), (0.20, 0.02, 0.01), (0.22, -0.02, 0.01), (0.15, -0.05, 0.01), (0.0, -0.06)], (0, DOME_H, 0), Y, 36, name="Hub", k=3)
    k.cyl("glow_cyan", 0.035, 0.03, 0.014, (0, DOME_H - 0.064, 0), Y, 20, 0.004)


# --- storage room ----------------------------------------------------------------------------------

RACK_W, RACK_D = 1.92, 0.40
BOXES = ("KIRINTI", "PAMUK", "ETİKET")
RACK_ROWS = (0.62, 1.00, 1.38, 1.76)
RACK_X = tuple(-0.725 + 0.29 * i for i in range(6))


def stone_rack(k):
    """Show rack for 24 stones: drawers below, four lit shelves, a felt nest
    and a brass tag for every stone (wall piece)."""
    w, d = RACK_W, RACK_D
    k.rbox("navy", (w - 0.04, 0.07, d - 0.06), (0, 0.035, d / 2 - 0.01), r=0.03, bevel=0.01)
    k.rbox("cream", (w, 0.46, d), (0, 0.30, d / 2), r=0.05, bevel=0.016, segs=3)
    for i in range(3):
        x = -0.61 + i * 0.61
        k.rbox("cream_soft" if i != 1 else "orange_soft", (0.575, 0.36, 0.026), (x, 0.30, d + 0.006), r=0.03, axis="z", bevel=0.007)
        k.handle("charcoal", (x - 0.08, 0.40, d + 0.018), (x + 0.08, 0.40, d + 0.018), (0, 0, 0.03), 0.008)
        k.decal(k.sheet.draw(210, 60, K.stencil(BOXES[i], INK, like=BOXES)), (0.20, 0.057), (x, 0.25, d + 0.0195), Z, Y, "cream_soft" if i != 1 else "orange_soft")
    # back and sides
    k.rbox("navy", (w - 0.05, 1.56, 0.03), (0, 1.30, 0.016), r=0.03, axis="z", bevel=0.006)
    for sx in (-1, 1):
        k.rbox("cream", (0.055, 1.62, d), (sx * (w / 2 - 0.0275), 1.33, d / 2), r=0.05, axis="x", bevel=0.014, segs=3)
        k.box("orange", (0.012, 1.44, 0.012), (sx * (w / 2 - 0.0275), 1.32, d + 0.002), 0.003)
    k.rbox("cream", (w + 0.022, 0.085, d + 0.022), (0, 2.150, (d + 0.022) / 2), r=0.05, bevel=0.018, segs=3)
    k.decal(k.sheet.draw(520, 64, K.stencil("KUŞAKTAN GELENLER", INK)), (0.52, 0.064), (0, 2.150, d + 0.0225), Z, Y, "cream")
    for i, y in enumerate(RACK_ROWS):
        k.rbox("wood", (w - 0.115, 0.030, d - 0.05), (0, y - 0.015, d / 2), r=0.012, bevel=0.006)
        k.box("steel_mid", (w - 0.13, 0.024, 0.008), (0, y + 0.016, d - 0.034), 0.002)
        k.box("glow_warm", (w - 0.24, 0.007, 0.03), (0, y + 0.335 if i < 3 else 2.103, 0.075), 0.002)
        k.box("slate", (w - 0.20, 0.014, 0.045), (0, (y + 0.346) if i < 3 else 2.108, 0.075), 0.003)
        for j, x in enumerate(RACK_X):
            k.lathe("felt", [(0.0, 0.004), (0.046, 0.004), (0.060, 0.016, 0.006), (0.068, 0.010, 0.004), (0.070, 0.0)], (x, y, 0.20), Y, 24, name="Nest", k=2)
            k.rbox("brass", (0.066, 0.030, 0.004), (x, y - 0.015, d - 0.0225), r=0.005, axis="z", bevel=0.001, name="Bolt")
            k.decal(k.sheet.draw(64, 27, _tag_art("DCBA"[i] + str(j + 1))), (0.054, 0.0225), (x, y - 0.015, d - 0.0200), Z, Y, "brass")


def _tag_art(place):
    """The little card in a brass holder: which place on the rack this is."""
    def fn(d, w, h, im):
        d.rounded_rectangle((w * 0.02, h * 0.04, w * 0.98, h * 0.96), h * 0.12, fill="#e9dfc9")
        K.text_fit(d, (w * 0.1, h * 0.17, w * 0.9, h * 0.83), place, "BarlowCondensed-Bold", INK, like=["A4"])
    return fn


CRATE = (0.60, 0.235, 0.42)


def stack_crate(k):
    """Stacking case for stones, open at the top (origin: bottom, middle)."""
    w, h, d = CRATE
    k.tub("navy_soft", (w, h, d), 0.020, 0.05, (0, 0, 0), taper=0.022, floor=0.02, bevel=0.006)
    k.tub("orange", (w + 0.026, 0.034, d + 0.026), 0.034, 0.06, (0, h - 0.032, 0), floor=0, bevel=0.007)
    k.rbox("cloth_cream", (w - 0.075, 0.05, d - 0.075), (0, 0.105, 0), r=0.03, bevel=0.012, segs=3)          # padding the stones lie on
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.rbox("navy", (0.05, h - 0.05, 0.05), (sx * (w / 2 - 0.035), h / 2 - 0.02, sz * (d / 2 - 0.035)), r=0.016, bevel=0.006, name="Post")
    for sz in (-1, 1):
        with k.at((0, 0, 0), yaw=0 if sz > 0 else 180):
            z = d / 2 - 0.004
            k.rbox("charcoal", (0.17, 0.040, 0.012), (0, h - 0.068, z), r=0.016, axis="z", bevel=0.004)
            k.rbox("cream", (0.20, 0.075, 0.006), (-0.09, h * 0.36, z - 0.010), r=0.010, axis="z", bevel=0.002)
            k.decal(k.sheet.draw(160, 60, _crate_label if sz > 0 else K.stencil("ÜST ÜSTE DİZ", INK)), (0.185, 0.066), (-0.09, h * 0.36, z - 0.0068), Z, Y, "cream")


def _crate_label(d, w, h, im):
    K.stone(im, (w * 0.02, h * 0.06, w * 0.32, h * 0.94), "ametist")
    K.text_fit(d, (w * 0.38, h * 0.10, w * 0.97, h * 0.60), "İSTİF", "BarlowCondensed-Bold", INK, "lm")
    K.text_fit(d, (w * 0.38, h * 0.66, w * 0.97, h * 0.92), "10 taş alır", "Barlow-Medium", "#53617a", "lm")


def hand_truck(k):
    """Two-wheeled hand truck, leaning a little."""
    for sx in (-1, 1):
        k.wheel((sx * 0.24, 0.115, -0.05), 0.115, 0.055, X, "orange")
    k.tube("steel_soft", [(-0.24, 0.115, -0.05), (0.24, 0.115, -0.05)], 0.011, 10, 1, smooth=False)
    with k.at((0, 0.03, 0.03), pitch=-9):
        k.rbox("steel_mid", (0.44, 0.012, 0.22), (0, 0.0, 0.10), r=0.02, bevel=0.003)
        for sx in (-1, 1):
            k.tube("cloth_orange", [(sx * 0.17, 0.0, 0.0), (sx * 0.17, 0.35, 0.0), (sx * 0.17, 0.80, 0.0), (sx * 0.165, 1.10, -0.02), (sx * 0.13, 1.20, -0.10), (sx * 0.05, 1.23, -0.13), (0.0, 1.23, -0.13)], 0.0165, 12, 6, name="Frame")
        for y in (0.16, 0.42, 0.68, 0.92):
            k.tube("steel_soft", [(-0.17, y, 0.0), (0, y, 0.022), (0.17, y, 0.0)], 0.010, 9, 6)
        k.tube("rubber", [(-0.07, 1.228, -0.128), (0.07, 1.228, -0.128)], 0.021, 12, 1, smooth=False)
        k.rbox("cream", (0.22, 0.11, 0.008), (0, 0.55, 0.014), r=0.015, axis="z", bevel=0.002)
        k.decal(k.sheet.draw(200, 96, K.stencil("YAVAŞ KALDIR", INK)), (0.20, 0.09), (0, 0.55, 0.0185), Z, Y, "cream")
    for sx in (-1, 1):
        k.tube("steel_mid", [(sx * 0.17, 0.42, -0.03), (sx * 0.19, 0.25, -0.07), (sx * 0.20, 0.115, -0.05)], 0.009, 8, 4)


def tag_desk(k):
    """Standing desk of the storage room: sloped top with the stock book, a
    label roll, a little balance and hanging tags."""
    w, d, h = 0.86, 0.52, 0.94
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.rbox("wood", (0.05, h - 0.10, 0.05), (sx * (w / 2 - 0.05), (h - 0.10) / 2, sz * (d / 2 - 0.05)), r=0.014, bevel=0.006)
    k.rbox("wood", (w - 0.06, 0.025, d - 0.06), (0, 0.22, 0), r=0.02, bevel=0.006)
    k.rbox("cream", (w, 0.16, d), (0, h - 0.12, 0), r=0.04, bevel=0.013, segs=3)
    k.rbox("wood_dark", (w + 0.03, 0.032, d + 0.03), (0, h - 0.028, 0), r=0.05, bevel=0.010, segs=3)
    k.rbox("orange_soft", (0.36, 0.10, 0.018), (-0.18, h - 0.12, d / 2 + 0.006), r=0.02, axis="z", bevel=0.005)
    P.knob(k, (-0.18, h - 0.12, d / 2 + 0.014), Z, 0.016, 0.016)
    # the stock book on a slope
    with k.at((-0.16, h + 0.030, 0.03), pitch=14):
        k.rbox("wood", (0.44, 0.018, 0.32), (0, 0, 0), r=0.015, bevel=0.005)
        k.box("cloth_navy", (0.40, 0.012, 0.27), (0, 0.016, 0), 0.003)
        for sx in (-1, 1):
            k.rbox("paper", (0.19, 0.016, 0.25), (sx * 0.097, 0.030, 0), r=0.006, bevel=0.004)
            k.decal(k.sheet.draw(190, 250, _stock_page(sx)), (0.175, 0.235), (sx * 0.097, 0.0382, 0), Y, (0, 0, -1), "paper")
        k.tube("orange", [(0.02, 0.046, 0.10), (0.16, 0.046, 0.02)], 0.0045, 8, 1, smooth=False)
    k.prism("wood", [(-0.155, 0.0), (0.155, 0.0), (0.155, 0.078), (-0.155, 0.012)], -0.20, 0.20, "x", (-0.16, h - 0.012, 0.02), 0.004)
    # balance on the right
    bx = 0.27
    k.lathe("brass", [(0, 0), (0.052, 0, 0.004), (0.050, 0.014, 0.006), (0.014, 0.022, 0.008), (0.009, 0.15), (0.014, 0.158, 0.004), (0.0, 0.17)], (bx, h - 0.012, 0.02), Y, 26, k=3)
    k.tube("brass", [(bx - 0.095, h + 0.128, 0.02), (bx, h + 0.142, 0.02), (bx + 0.095, h + 0.114, 0.02)], 0.0045, 8, 5)
    for sx, y in ((-1, 0.128), (1, 0.114)):
        for q in (-1, 1):
            k.tube("steel_soft", [(bx + sx * 0.095, h + y, 0.02), (bx + sx * 0.095 + q * 0.026, h + y - 0.075, 0.02)], 0.0011, 5, 1, smooth=False)
        k.lathe("brass", [(0, 0.0), (0.026, 0.004, 0.004), (0.036, 0.014), (0.034, 0.015), (0.024, 0.006), (0, 0.003)], (bx + sx * 0.095, h + y - 0.090, 0.02), Y, 22, k=2)
    P.rock(k, (bx + 0.095, h + 0.042, 0.02), 0.018, 5)
    # label roll and strings of tags at the front
    k.lathe("paper", [(0.014, 0), (0.042, 0, 0.002), (0.042, 0.035, 0.002), (0.014, 0.035)], (0.12, h - 0.012, 0.17), Y, 24, k=2)
    for i in range(5):
        x = 0.10 + i * 0.058
        z = d / 2 + 0.020
        k.tube("cloth_cream", [(x, h - 0.045, z), (x + 0.004, h - 0.09, z + 0.004)], 0.0012, 5, 1, smooth=False)
        with k.at((x + 0.004, h - 0.125, z + 0.004), roll=(-8, 5, -3, 9, -6)[i]):
            k.prism(("paper", "powder_amber", "paper", "powder_teal", "paper")[i], K.fillet([(-0.017, -0.036, 0.003), (0.017, -0.036, 0.003), (0.017, 0.022, 0.0), (0.0, 0.036, 0.0), (-0.017, 0.022, 0.0)]), -0.001, 0.001, "z", bevel=0.0)
    # rolled sheets and a box on the lower shelf
    k.rbox("navy_soft", (0.34, 0.20, 0.30), (-0.18, 0.335, 0), r=0.03, bevel=0.010)
    k.rbox("cream", (0.355, 0.045, 0.315), (-0.18, 0.445, 0), r=0.035, bevel=0.009)
    k.rbox("cream", (0.16, 0.085, 0.006), (-0.18, 0.330, 0.1515), r=0.010, axis="z", bevel=0.002)
    k.decal(k.sheet.draw(200, 100, K.stencil("SİPARİŞ", INK)), (0.15, 0.075), (-0.18, 0.330, 0.1548), Z, Y, "cream")
    for i in range(4):
        k.cyl("paper", 0.022, 0.022, 0.38, (0.14 + (i % 2) * 0.05, 0.257 + (i // 2) * 0.042, 0), Z, 16, 0.002, tint=0.96 + 0.03 * i)


def _stock_page(side):
    """The stock book: a stone, its name, how many, counted in strokes."""
    def fn(d, w, h, im):
        rows = [("ametist", 7), ("kuvars", 12), ("sitrin", 4), ("lapis", 2)] if side < 0 else [("turkuaz", 5), ("malahit", 3), ("yakut", 1), ("pembe kuvars", 6)]
        K.hand(d, (w * 0.09, h * 0.03, w * 0.9, h * 0.15), ["*Rafta" if side < 0 else "*İstifte"], INK, seed=side + 3)
        for i, (name, n) in enumerate(rows):
            y = h * (0.20 + i * 0.195)
            K.stone(im, (w * 0.06, y, w * 0.25, y + h * 0.15), name)
            K.hand(d, (w * 0.30, y - h * 0.004, w * 0.66, y + h * 0.07), [name.replace("pembe kuvars", "pembe")], INK, seed=i)
            for q in range(n):
                g, j = divmod(q, 5)
                x = w * (0.31 + g * 0.21) + j * w * 0.032
                if j < 4:
                    d.line((x, y + h * 0.085, x - w * 0.004, y + h * 0.142), fill=INK, width=int(h * 0.007))
                else:
                    d.line((x - w * 0.148, y + h * 0.134, x - w * 0.008, y + h * 0.092), fill=INK, width=int(h * 0.007))
            d.line((w * 0.06, y + h * 0.17, w * 0.94, y + h * 0.17), fill="#cdbfa3", width=max(1, int(h * 0.004)))
    return fn


# --- bedroom ----------------------------------------------------------------------------------------

def bunk(k):
    """Bed built into a rounded shell: patchwork quilt, a shelf of small things,
    a reading light, a curtain tied to one side (wall piece, 2.10 m wide)."""
    w, d, h = 2.10, 0.98, 1.86
    k.rbox("navy", (w - 0.06, 0.08, d - 0.08), (0, 0.04, d / 2), r=0.05, bevel=0.012)
    k.rbox("cream", (w, 0.36, d), (0, 0.26, d / 2), r=0.07, bevel=0.018, segs=3, name="Base")
    for i in range(3):
        x = -0.66 + i * 0.66
        k.rbox("cream_soft", (0.62, 0.24, 0.024), (x, 0.25, d + 0.004), r=0.035, axis="z", bevel=0.007)
        k.rbox("charcoal", (0.16, 0.026, 0.014), (x, 0.31, d + 0.018), r=0.010, axis="z", bevel=0.004)
    # shell: back, two ends with a round window cut look, a roof
    k.rbox("cloth_navy", (w - 0.10, 1.36, 0.05), (0, 1.11, 0.027), r=0.06, axis="z", bevel=0.010)
    for sx in (-1, 1):
        k.rbox("cream", (0.07, 1.42, d), (sx * (w / 2 - 0.035), 1.13, d / 2), r=0.16, axis="x", bevel=0.018, segs=3, k=7)
        k.lathe("orange", [(0.13, 0.0), (0.155, 0.0, 0.004), (0.155, 0.010, 0.004), (0.13, 0.010), (0.13, 0.0)], (sx * (w / 2 + 0.001), 1.20, d * 0.55), (sx, 0, 0), 40, k=2)
        k.cyl("tint_glass", 0.13, 0.13, 0.006, (sx * (w / 2 + 0.003), 1.20, d * 0.55), (sx, 0, 0), 36, 0.0)
    k.rbox("cream", (w + 0.024, 0.09, d + 0.014), (0, 1.830, (d + 0.014) / 2), r=0.09, bevel=0.022, segs=3)
    k.box("orange", (w - 0.16, 0.020, 0.012), (0, 1.812, d + 0.014), 0.004)
    k.box("glow_warm", (0.70, 0.010, 0.05), (-0.52, 1.765, 0.30), 0.003)
    # mattress, pillow, quilt
    k.blob("cloth_cream", (w - 0.17, 0.20, d - 0.09), (0, 0.51, d / 2 + 0.01), 0.30, 0.22, 44, 14, name="Mattress")
    k.blob("cloth_cream", (0.40, 0.15, 0.62), (-0.76, 0.665, d / 2), 0.62, 0.42, 30, 14, rot=rz(-9), name="Pillow")
    k.blob("cloth_rose", (0.30, 0.13, 0.34), (-0.58, 0.700, d / 2 + 0.10), 0.62, 0.45, 26, 12, rot=rz(-26), name="Pillow")
    rnd = random.Random(5)
    kinds = ("cloth_orange", "cloth_cream", "cloth_teal", "cloth_navy", "cloth_rose", "cloth_green", "felt")
    n, m = 8, 6
    x0, x1, z0, z1 = -0.34, 0.93, 0.09, d + 0.012
    dx, dz = (x1 - x0) / n, (z1 - z0) / m

    def lie(p):
        """The quilt lies on the mattress and folds over the front edge."""
        x, y, z = p
        edge = z1 - 0.055
        over = max(0.0, z - edge)
        wave = 0.021 + 0.010 * math.sin(x * 9.0 + 1.3) + 0.008 * math.sin(z * 13.0 + x * 5.0)      # never lower than the mattress
        if over > 0.0:
            return Vector((x + 0.006 * math.sin(x * 21), 0.602 + wave - over * 0.98 + y, edge + 0.018 + min(over, 0.03) + 0.006 * math.sin(x * 16)))
        return Vector((x, 0.612 + wave + y - 0.012 * max(0.0, (x - 0.78) / 0.15), z))
    for i in range(n):
        for j in range(m + 1):
            a, b = x0 + i * dx, z0 + j * dz * 0.985
            bm = bmesh.new()
            q = 5
            grid = [[bm.verts.new(lie((a + dx * (u / q) * 0.985, 0.012 * (1 - (2 * u / q - 1) ** 4) * (1 - (2 * v / q - 1) ** 4), b + dz * (v / q) * 0.985))) for v in range(q + 1)] for u in range(q + 1)]
            for u in range(q):
                for v in range(q):
                    bm.faces.new((grid[u][v], grid[u][v + 1], grid[u + 1][v + 1], grid[u + 1][v]))
            k.add(bm, kinds[(i * 3 + j * 5 + rnd.randint(0, 1)) % 7], "Patch", 0.0, tint=rnd.uniform(0.92, 1.05))
    k.tube("cloth_navy", [tuple(lie((x0 - 0.004, 0.006, z0 + (z1 + 0.10 - z0) * t / 12))) for t in range(13)], 0.011, 7, 1, name="Hem", smooth=False)
    # shelf over the feet end with a few things, photos over the pillow
    k.rbox("wood", (0.92, 0.024, 0.17), (0.52, 1.36, 0.135), r=0.02, bevel=0.006)
    for x in (0.16, 0.88):
        P.bracket(k, x, 1.348, 0.14)
    for i, (kind, bw, bh) in enumerate((("cloth_orange", 0.032, 0.18), ("cloth_navy", 0.040, 0.20), ("cloth_green", 0.028, 0.165), ("cloth_cream", 0.036, 0.19), ("cloth_teal", 0.030, 0.175))):
        k.rbox(kind, (bw, bh, 0.13), (0.17 + sum((0.032, 0.040, 0.028, 0.036, 0.030)[:i]) + i * 0.004 + bw / 2, 1.373 + bh / 2, 0.13), r=0.005, bevel=0.003, segs=1)
    k.rbox("cloth_orange", (0.030, 0.185, 0.13), (0.405, 1.458, 0.13), r=0.005, bevel=0.003, segs=1, tint=0.9)
    P.plant_pot(k, (0.60, 1.372, 0.13), 0.042, "terracotta", 9, 12, 1.0)
    k.lathe("brass", [(0, 0), (0.045, 0, 0.004), (0.045, 0.055, 0.012), (0.0, 0.062)], (0.80, 1.402, 0.12), (0.0, 0.35, 1), 30, k=3)
    k.cyl("paper", 0.036, 0.036, 0.004, (0.80, 1.4225, 0.179), (0.0, 0.35, 1), 26, 0.0)
    for sx in (-1, 1):
        k.blob("brass", (0.03, 0.022, 0.03), (0.80 + sx * 0.026, 1.452, 0.128), seg=12, rings=8)
    for i, (x, y, r) in enumerate(((-0.80, 1.24, -5), (-0.62, 1.30, 4), (-0.44, 1.22, -2), (-0.72, 1.05, 7), (-0.50, 1.02, -6))):
        with k.at((x, y, 0.0535), roll=r):
            k.box("paper", (0.135, 0.155, 0.003), (0, 0, 0), 0.0)
            k.decal(k.sheet.draw(130, 150, (P.photo_card, _snap(1), _snap(2), _snap(3), _snap(4))[i]), (0.13, 0.15), (0, 0, 0.0018), Z, Y, "paper")
            k.box("powder_amber", (0.05, 0.018, 0.001), (0, 0.076, 0.0032), 0.0, rot=rz(r * 3))
    # curtain, tied back at the feet end
    pts = []
    for i in range(40):
        t = i / 39
        pts.append((0.76 + 0.24 * t, 0.030 * math.sin(t * TAU * 5.5)))
    bm = bmesh.new()
    rows = []
    for j in range(15):
        y = 1.76 - j * 0.080
        tie = 0.42 + 0.58 * min(1.0, abs(j - 8.5) / 6.0)
        rows.append([bm.verts.new((1.0 - (1.0 - px) * tie, y, d - 0.035 + pz * tie)) for px, pz in pts])
    for a, b in zip(rows, rows[1:]):
        for i in range(len(pts) - 1):
            bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.004)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    k.add(bm, "cloth_teal", "Curtain", 0.0)
    k.tube("brass", [(-0.98, 1.762, d - 0.035), (0.98, 1.762, d - 0.035)], 0.008, 10, 1, smooth=False)
    k.torus("cloth_orange", 0.062, 0.010, (0.945, 1.075, d - 0.035), Y, 24, 8)


SNAPS = {1: "deniz, ağustos", 2: "Kömür", 3: "bizim sokak", 4: "iki çay"}


def _snap(n):
    """Instant photos with a word under them: a sea, a cat on a chair, a street, two mugs."""
    def fn(d, w, h, im):
        d.rectangle((0, 0, w, h), fill="#efe7d6")
        a, b, c, e = w * 0.08, h * 0.07, w * 0.92, h * 0.78
        if n == 1:
            d.rectangle((a, b, c, e), fill="#b9d3d6")
            d.rectangle((a, h * 0.42, c, e), fill="#4a7f86")
            d.ellipse((w * 0.58, h * 0.16, w * 0.78, h * 0.33), fill="#e8b27a")
            d.polygon([(w * 0.24, h * 0.44), (w * 0.52, h * 0.44), (w * 0.46, h * 0.52), (w * 0.30, h * 0.52)], fill="#c96f40")
            d.polygon([(w * 0.38, h * 0.18), (w * 0.38, h * 0.42), (w * 0.53, h * 0.42)], fill="#f3ecdc")
        elif n == 2:
            d.rectangle((a, b, c, e), fill="#d9a86c")
            d.rectangle((w * 0.17, h * 0.50, w * 0.83, h * 0.56), fill="#7d583c")
            for x in (0.22, 0.74):
                d.rectangle((w * x, h * 0.56, w * (x + 0.04), e), fill="#6a4a34")
            _draw_cat(d, w * 0.25, h * 0.16, w * 0.79, h * 0.505, "#33425c")
        elif n == 3:
            d.rectangle((a, b, c, e), fill="#e8cfa6")
            for i, col in enumerate(("#c96f40", "#6d7f63", "#4a7f86", "#a97a50")):
                x = a + (c - a) * i / 4
                d.rectangle((x, h * (0.30 + 0.05 * (i % 2)), x + (c - a) / 4 - 2, e), fill=col)
                d.polygon([(x - 1, h * (0.30 + 0.05 * (i % 2))), (x + (c - a) / 8, h * (0.18 + 0.05 * (i % 2))), (x + (c - a) / 4, h * (0.30 + 0.05 * (i % 2)))], fill="#33425c")
        else:
            d.rectangle((a, b, c, e), fill="#8fa6ad")
            d.rectangle((a, h * 0.58, c, e), fill="#a97a50")
            for x, col in ((0.24, "#c96f40"), (0.54, "#f3ecdc")):
                d.rounded_rectangle((w * x, h * 0.38, w * (x + 0.2), h * 0.62), w * 0.03, fill=col)
                d.arc((w * (x + 0.16), h * 0.43, w * (x + 0.27), h * 0.56), -90, 90, fill=col, width=int(w * 0.03))
        K.text_fit(d, (w * 0.1, h * 0.80, w * 0.9, h * 0.96), SNAPS[n], "PatrickHand-Regular", INK, like=list(SNAPS.values()))
    return fn


def wardrobe(k):
    """Two-door wardrobe with a mirror, a coat on its side and boxes on top."""
    w, h, d = 1.06, 1.92, 0.54
    k.rbox("navy", (w - 0.05, 0.08, d - 0.06), (0, 0.04, d / 2), r=0.04, bevel=0.010)
    k.rbox("cream", (w, h - 0.08, d), (0, 0.08 + (h - 0.08) / 2, d / 2), r=0.09, bevel=0.020, segs=3, k=6)
    for sx in (-1, 1):
        k.rbox("wood", (w / 2 - 0.045, h - 0.24, 0.026), (sx * (w / 4 - 0.004), 1.0, d + 0.006), r=0.05, axis="z", bevel=0.008)
        k.rbox("orange_soft", (0.022, 0.30, 0.026), (sx * 0.045, 1.02, d + 0.028), r=0.010, axis="z", bevel=0.006)
        for i in range(4):
            k.rbox("wood_dark", (0.22, 0.010, 0.006), (sx * (w / 4 - 0.004), 0.32 + i * 0.030, d + 0.0195), r=0.004, axis="z", bevel=0.001)
    k.rbox("steel_soft", (0.30, 0.98, 0.010), (w / 4 - 0.004, 1.22, d + 0.021), r=0.12, axis="z", bevel=0.003, k=7)
    k.rbox("tint_glass", (0.272, 0.95, 0.006), (w / 4 - 0.004, 1.22, d + 0.026), r=0.11, axis="z", bevel=0.002, k=7, tint=1.12)
    for i, (x, y, r, fn) in enumerate(((-0.33, 1.62, -8, P.cat_sticker), (-0.20, 1.52, 9, P.trader_sticker))):
        with k.at((x, y, d + 0.0193), roll=r):
            k.decal(k.sheet.draw(130, 130, fn), (0.13, 0.13), (0, 0, 0), Z, Y, "wood", r=0.03)
    # on top
    k.rbox("navy_soft", (0.44, 0.20, 0.36), (-0.24, h + 0.10, d / 2), r=0.04, bevel=0.012)
    k.rbox("cream", (0.455, 0.05, 0.375), (-0.24, h + 0.205, d / 2), r=0.045, bevel=0.010)
    k.blob("cloth_orange", (0.34, 0.13, 0.30), (0.27, h + 0.062, d / 2), 0.75, 0.6, 28, 14, name="Bag")
    k.tube("cloth_orange", [(0.16, h + 0.10, d / 2 + 0.03), (0.22, h + 0.17, d / 2 + 0.05), (0.33, h + 0.17, d / 2 + 0.05), (0.39, h + 0.10, d / 2 + 0.03)], 0.010, 8, 5)
    # a coat on the side hook, seen from its side: hanging folds, sleeves, collar
    x = w / 2
    k.cyl("brass", 0.010, 0.008, 0.05, (x + 0.025, 1.66, d * 0.5), X, 12, 0.002)
    k.blob("brass", (0.022, 0.022, 0.022), (x + 0.052, 1.66, d * 0.5), seg=12, rings=8)
    n, m = 56, 22
    bm = bmesh.new()
    rows = []
    for j in range(m + 1):
        t = j / m
        y = 1.615 - 0.80 * t
        half = 0.055 + 0.105 * min(1.0, t * 5.2) ** 0.55 + 0.055 * t
        deep = 0.036 + 0.036 * min(1.0, t * 5.0) + 0.016 * t
        row = []
        for i in range(n):
            a = TAU * i / n
            fold = 1 + (0.03 + 0.13 * t) * math.sin(a * 7 + 0.8 + 1.4 * t) * (0.4 + 0.6 * abs(math.sin(a)))
            row.append(bm.verts.new((x + 0.066 + math.cos(a) * deep * fold, y + 0.012 * math.sin(a * 3) * t, d * 0.5 + math.sin(a) * half * fold)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    k.add(bm, "cloth_teal", "Coat", 0.0)
    for sz in (-1, 1):
        k.tube("cloth_teal", [(x + 0.066, 1.545, d * 0.5 + sz * 0.105), (x + 0.074, 1.44, d * 0.5 + sz * 0.190), (x + 0.078, 1.24, d * 0.5 + sz * 0.232), (x + 0.084, 1.045, d * 0.5 + sz * 0.236)], 0.047, 14, 7, name="Sleeve", rfn=lambda t: 0.92 + 0.10 * math.sin(t * 22) * t)
        k.lathe("cloth_cream", [(0.0, -0.028), (0.050, -0.028, 0.006), (0.052, 0.020, 0.006), (0.0, 0.020)], (x + 0.084, 1.040, d * 0.5 + sz * 0.236), Y, 20, k=2, name="Cuff")
        k.rbox("cloth_teal", (0.012, 0.13, 0.12), (x + 0.139, 1.06, d * 0.5 + sz * 0.085), r=0.012, axis="x", bevel=0.004, tint=0.94)
    k.torus("cloth_cream", 0.060, 0.024, (x + 0.068, 1.600, d * 0.5), (0.25, 1, 0), 24, 10)
    k.box("cloth_teal", (0.010, 0.66, 0.022), (x + 0.134, 1.18, d * 0.5), 0.003, tint=0.86)
    for i in range(4):
        k.cyl("wood", 0.012, 0.012, 0.007, (x + 0.142, 1.44 - i * 0.15, d * 0.5), X, 14, 0.002)


def write_desk(k):
    """Small desk with letters, a lamp and the photo of home (wall piece)."""
    w, d, h = 1.18, 0.60, 0.75
    for sx in (-1, 1):
        k.tube("steel_soft", [(sx * (w / 2 - 0.09), h - 0.03, 0.10), (sx * (w / 2 - 0.05), 0.012, 0.06)], 0.014, 12, 1, smooth=False)
        k.tube("steel_soft", [(sx * (w / 2 - 0.09), h - 0.03, d - 0.10), (sx * (w / 2 - 0.05), 0.012, d - 0.05)], 0.014, 12, 1, smooth=False)
        for z in (0.06, d - 0.05):
            k.cyl("rubber", 0.021, 0.021, 0.02, (sx * (w / 2 - 0.05), 0.010, z), Y, 14, 0.004)
        k.tube("steel_soft", [(sx * (w / 2 - 0.066), 0.27, 0.075), (sx * (w / 2 - 0.066), 0.27, d - 0.066)], 0.009, 10, 1, smooth=False)
    k.rbox("wood", (w, 0.034, d), (0, h - 0.017, d / 2), r=0.07, bevel=0.010, segs=3)
    k.rbox("cream", (0.62, 0.11, d - 0.10), (0.18, h - 0.09, d / 2), r=0.03, bevel=0.010)
    k.rbox("cream_soft", (0.56, 0.082, 0.018), (0.18, h - 0.09, d - 0.044), r=0.02, axis="z", bevel=0.005)
    P.knob(k, (0.18, h - 0.09, d - 0.036), Z, 0.015, 0.018, "orange")
    # things: lamp, letters, frame, pencils, a paper boat
    lx = -0.42
    k.lathe("navy", [(0, 0), (0.075, 0, 0.006), (0.070, 0.020, 0.008), (0.016, 0.028, 0.006), (0.012, 0.045)], (lx, h, 0.19), Y, 30, k=3)
    k.tube("brass", [(lx, h + 0.03, 0.19), (lx - 0.015, h + 0.17, 0.185), (lx + 0.02, h + 0.30, 0.195), (lx + 0.10, h + 0.37, 0.22)], 0.008, 10, 7)
    k.lathe("orange", [(0.016, 0.0), (0.034, -0.012, 0.01), (0.086, -0.088, 0.010), (0.090, -0.098), (0.080, -0.088), (0.030, -0.018)], (lx + 0.115, h + 0.385, 0.224), (-0.35, 1, -0.1), 32, k=3)
    k.blob("glow_warm", (0.05, 0.05, 0.05), (lx + 0.138, h + 0.322, 0.232), seg=14, rings=9)
    for i in range(5):
        with k.at((-0.05 + 0.006 * i, h + 0.0025 + i * 0.0032, 0.30 - 0.004 * i), yaw=(7, -4, 12, 3, -9)[i]):
            k.box("paper", (0.21, 0.003, 0.145), (0, 0, 0), 0.0, tint=(1.0, 0.94, 1.02, 0.97, 1.0)[i])
            if i == 4:
                k.decal(k.sheet.draw(230, 156, _envelope), (0.205, 0.14), (0, 0.0016, 0), Y, (0, 0, -1), "paper")
    k.tube("charcoal", [(0.10, h + 0.012, 0.42), (0.24, h + 0.007, 0.36)], 0.0055, 8, 1, smooth=False)
    k.lathe("cream", [(0, 0), (0.034, 0, 0.004), (0.036, 0.09, 0.004), (0.031, 0.09), (0.030, 0.01), (0, 0.01)], (0.47, h, 0.15), Y, 24, k=2)
    for i, kind in enumerate(("orange", "powder_teal", "powder_amber", "wood")):
        a = i * 1.7
        k.tube(kind, [(0.47 + math.cos(a) * 0.010, h + 0.012, 0.15 + math.sin(a) * 0.010), (0.47 + math.cos(a) * 0.036, h + 0.15 + 0.012 * i, 0.15 + math.sin(a) * 0.036)], 0.004, 7, 1, smooth=False)
    with k.at((0.24, h, 0.13), yaw=-12, pitch=-14):
        k.rbox("wood_dark", (0.20, 0.155, 0.014), (0, 0.080, 0), r=0.010, axis="z", bevel=0.004)
        k.decal(k.sheet.draw(200, 150, _snap(3)), (0.17, 0.1275), (0, 0.080, 0.0073), Z, Y, "wood_dark")
        k.box("wood_dark", (0.03, 0.12, 0.006), (0, 0.062, -0.034), 0.002, rot=rx(-28))
    with k.at((-0.18, h, 0.13), yaw=28):
        k.prism("paper", [(-0.07, 0.030), (-0.035, 0.0), (0.035, 0.0), (0.07, 0.030)], -0.013, 0.013, "z", bevel=0.002)
        k.prism("paper", [(-0.028, 0.012), (0.028, 0.012), (0.0, 0.066)], -0.004, 0.004, "z", bevel=0.001, tint=0.95)


def _envelope(d, w, h, im):
    d.line((0, 0, w * 0.5, h * 0.50, w, 0), fill="#b9ae9a", width=max(2, int(h * 0.012)))
    x0, y0, x1, y1 = w * 0.79, h * 0.08, w * 0.94, h * 0.37                     # the stamp: toothed edge, the ship's badge
    n = 7
    for i in range(n):
        q = (i + 0.5) / n
        for x, y in ((x0 + (x1 - x0) * q, y0), (x0 + (x1 - x0) * q, y1), (x0, y0 + (y1 - y0) * q), (x1, y0 + (y1 - y0) * q)):
            d.ellipse((x - h * 0.014, y - h * 0.014, x + h * 0.014, y + h * 0.014), fill="#f0e7d3")
    d.rectangle((x0, y0, x1, y1), fill="#f0e7d3")
    d.rectangle((x0 + h * 0.022, y0 + h * 0.022, x1 - h * 0.022, y1 - h * 0.022), fill=ORANGE)
    r = (x1 - x0) * 0.27
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=CREAM)
    d.ellipse((cx - r * 0.62, cy - r * 0.86, cx + r * 1.1, cy + r * 0.86), fill=INK)
    K.hand(d, (w * 0.16, h * 0.54, w * 0.70, h * 0.92), ["Eve,", "ilk gemiyle"], INK, seed=2)


# --- greenhouse -----------------------------------------------------------------------------------------

def _bush(k, p, r, seed, leaves=54, fruit=None):
    """A clipped tea bush: a ball of leaves on a short stem."""
    rnd = random.Random(seed)
    c = Vector(p) + Vector((0, r * 1.05, 0))
    k.tube("wood_dark", [p, (p[0] + 0.01, p[1] + r * 0.5, p[2]), tuple(c)], r * 0.09, 7, 3, name="Stem")
    k.blob("leaf_dark", (r * 1.35, r * 1.25, r * 1.35), tuple(c), seg=14, rings=9, name="Core", tint=0.8)
    for i in range(leaves):
        t = (i + 0.5) / leaves
        y = 1 - 1.75 * t
        a = i * 2.39996 + rnd.uniform(-0.2, 0.2)
        q = math.sqrt(max(0.0, 1 - y * y))
        n = Vector((q * math.cos(a), y, q * math.sin(a)))
        kind = "leaf_light" if y > 0.45 and rnd.random() < 0.7 else rnd.choice(["leaf", "leaf", "leaf_dark"])
        k.leaf(kind, tuple(c + n * r * 0.52), n + Vector((0, 0.35, 0)), r * rnd.uniform(0.52, 0.74), r * rnd.uniform(0.27, 0.36), rnd.uniform(0.3, 1.0), 4)
    for i in range(3 if fruit else 0):
        a = i * 2.2 + seed
        k.blob(fruit, (0.03, 0.03, 0.03), tuple(c + Vector((math.cos(a), 0.1, math.sin(a))) * r * 0.95), seg=12, rings=8)


def plant_bed(k):
    """Raised bed: four tea bushes in front, tomatoes on strings behind them."""
    w, d, h = 1.80, 0.76, 0.62
    for sx in (-1, 1):
        k.rbox("navy", (0.10, 0.10, d - 0.10), (sx * (w / 2 - 0.16), 0.05, 0), r=0.03, bevel=0.010)
    k.tub("cream", (w, h - 0.08, d), 0.045, 0.12, (0, 0.08, 0), taper=0.03, floor=0.05, bevel=0.012, k=6)
    k.tub("wood", (w + 0.03, 0.045, d + 0.03), 0.075, 0.13, (0, h - 0.035, 0), floor=0, bevel=0.010, k=6)
    k.rbox("soil", (w - 0.12, 0.03, d - 0.12), (0, h - 0.055, 0), r=0.07, bevel=0.006)
    rnd = random.Random(3)
    for i in range(26):
        k.blob("soil", (0.05, 0.022, 0.045), (rnd.uniform(-0.8, 0.8), h - 0.04, rnd.uniform(-0.28, 0.28)), seg=8, rings=5, tint=rnd.uniform(0.85, 1.2))
    for i in range(4):
        _bush(k, (-0.63 + i * 0.42, h - 0.05, 0.13), 0.175 + 0.012 * (i % 2), 5 + i)
    # drip hose
    k.tube("charcoal", [(-0.90, h - 0.02, 0.30), (-0.82, h - 0.022, 0.29), (0.0, h - 0.025, 0.295), (0.82, h - 0.022, 0.29)], 0.009, 8, 6)
    # trellis with tomatoes
    for sx in (-1, 1):
        k.tube("wood", [(sx * 0.84, h - 0.08, -0.27), (sx * 0.84, h + 1.02, -0.27)], 0.012, 9, 1, smooth=False)
    k.tube("wood", [(-0.86, h + 1.0, -0.27), (0.86, h + 1.0, -0.27)], 0.011, 9, 1, smooth=False)
    for i in range(6):
        x = -0.70 + i * 0.28
        k.tube("cloth_cream", [(x, h - 0.05, -0.27), (x, h + 1.0, -0.27)], 0.0016, 5, 1, smooth=False)
        top = 0.62 + 0.30 * ((i * 37) % 5) / 4
        path = [(x + 0.02 * math.sin(t * 9 + i), h - 0.05 + top * t, -0.27 + 0.02 * math.cos(t * 9 + i)) for t in [j / 8 for j in range(9)]]
        k.tube("leaf", path, 0.006, 6, 2, name="Vine", rfn=lambda t: 1.0 - 0.6 * t)
        for j in range(9):
            t = (j + 0.8) / 9.5
            a = j * 2.5 + i
            y = h - 0.05 + top * t
            k.leaf(rnd.choice(["leaf", "leaf_light", "leaf_dark"]), (x, y, -0.27), (math.cos(a), 0.45, math.sin(a) * 0.8), 0.15 - 0.05 * t, 0.085, 1.2, 5)
        for j in range(3):
            a = j * 2.1 + i * 1.3
            y = h + 0.16 + top * 0.24 * j
            k.blob("tomato" if (i + j) % 4 else "powder_green", (0.046, 0.042, 0.046), (x + math.cos(a) * 0.045, y, -0.27 + abs(math.sin(a)) * 0.05), seg=14, rings=9, name="Fruit")
    k.decal(k.sheet.draw(300, 72, K.stencil("ÇAY VE DOMATES", "#5f7d4d")), (0.42, 0.10), (-0.52, 0.34, d / 2 - 0.0155), (0, -0.0555, 1), Y, "cream")
    k.cyl("cream_soft", 0.045, 0.045, 0.016, (0.66, 0.36, d / 2 - 0.004), Z, 26, 0.004)
    k.decal(k.sheet.draw(90, 90, K.gauge(0.62, "#5f7d4d")), (0.076, 0.076), (0.66, 0.36, d / 2 + 0.0042), Z, Y, "cream", r=0.0379)


def water_tank(k):
    """Water tank with a sight glass, a pump and a coiled hose."""
    r, h = 0.29, 1.46
    k.lathe("navy", [(0, 0), (r + 0.04, 0, 0.01), (r + 0.04, 0.10, 0.015), (0, 0.10)], (0, 0, 0), Y, 44, k=3)
    k.lathe("cream", [(0, 0.10), (r, 0.10, 0.02), (r, h - 0.10, 0.10), (0.11, h, 0.03), (0, h)], (0, 0, 0), Y, 48, name="Tank", k=6)
    for y in (0.30, 1.20):
        k.torus("orange", r + 0.002, 0.012, (0, y, 0), Y, 48, 8)
    k.lathe("charcoal", [(0, 0), (0.085, 0, 0.004), (0.08, 0.05, 0.010), (0, 0.055)], (0, h - 0.005, 0), Y, 28, k=3)
    # sight glass
    k.tube("tint_glass", [(0, 0.36, r + 0.024), (0, 1.14, r + 0.024)], 0.016, 12, 1, smooth=False)
    k.tube("water", [(0, 0.36, r + 0.026), (0, 0.92, r + 0.026)], 0.0165, 12, 1, smooth=False)
    for y in (0.34, 1.16):
        k.rbox("brass", (0.05, 0.045, 0.06), (0, y, r + 0.014), r=0.012, bevel=0.005)
    k.wrap(k.sheet.draw(60, 260, _levels), (0.075, 0.325), r, (0, 0.75, 0), Y, (0.268, 0, 1), "cream", segs=6)
    # pump
    with k.at((0.40, 0, 0.12)):
        k.rbox("slate", (0.20, 0.05, 0.30), (0, 0.025, 0), r=0.03, bevel=0.008)
        k.cyl("orange", 0.080, 0.080, 0.20, (0, 0.135, 0.0), Z, 32, 0.012)
        for i in range(7):
            k.torus("orange_soft", 0.080, 0.005, (0, 0.135, -0.075 + i * 0.025), Z, 32, 6)
        k.lathe("slate", [(0, 0), (0.066, 0, 0.008), (0.050, 0.05, 0.014), (0, 0.05)], (0, 0.135, 0.10), Z, 28, k=3)
        k.tube("copper", [(0, 0.20, -0.03), (0, 0.31, -0.03), (-0.04, 0.38, -0.05), (-0.14, 0.40, -0.10)], 0.017, 12, 7)
    k.coil("cloth_green", (-0.02, 0.76, -r - 0.03), 0.17, 0.014, 4, Z)
    k.rbox("charcoal", (0.03, 0.10, 0.09), (-0.02, 0.93, -r - 0.03), r=0.01, bevel=0.004)
    k.tube("copper", [(-0.20, h - 0.10, 0.0), (-0.24, h + 0.10, 0.0), (-0.24, h + 0.42, -0.03), (-0.24, h + 0.62, -0.06)], 0.015, 12, 6)


def _levels(d, w, h, im):
    for i in range(11):
        y = h * (0.04 + 0.092 * i)
        d.line((0, y, w * (0.75 if i % 5 == 0 else 0.42), y), fill=INK, width=max(2, int(h * 0.010)))


def dry_rack(k):
    """Rack where tea dries: four wire trays, bundles hanging from the top bar."""
    w, d, h = 0.92, 0.42, 1.62
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.rbox("wood", (0.042, h, 0.042), (sx * (w / 2 - 0.03), h / 2, sz * (d / 2 - 0.03)), r=0.012, bevel=0.006)
        k.rbox("wood", (0.030, 0.042, d), (sx * (w / 2 - 0.03), h - 0.03, 0), r=0.010, bevel=0.005)
    k.tube("wood_dark", [(-w / 2 - 0.02, h - 0.02, 0), (w / 2 + 0.02, h - 0.02, 0)], 0.014, 10, 1, smooth=False)
    rnd = random.Random(12)
    for i in range(4):
        y = 0.16 + i * 0.24
        with k.at((0, y, 0.0), pitch=6):
            k.tub("wood", (w - 0.10, 0.045, d - 0.04), 0.018, 0.02, (0, 0, 0), floor=0, bevel=0.004)
            k.box("steel_soft", (w - 0.13, 0.004, d - 0.07), (0, 0.006, 0), 0.0, name="Mesh", tint=0.8)
            k.blob("tea_leaf", (w - 0.17, 0.045, d - 0.11), (0, 0.018, 0), 0.5, 0.45, 40, 8, name="Tea", fn=lambda p, s=i: Vector((p.x, p.y * (1 + 0.5 * math.sin(p.x * 23 + s) * math.cos(p.z * 31)), p.z)))
            for j in range(64):
                a = rnd.uniform(0, TAU)
                k.leaf(rnd.choice(["tea_leaf", "leaf_dark", "leaf", "soil"] if i > 1 else ["leaf", "leaf_dark", "leaf_light"]), (rnd.uniform(-0.36, 0.36), 0.036, rnd.uniform(-0.13, 0.13)), (math.cos(a), rnd.uniform(0.15, 0.6), math.sin(a)), rnd.uniform(0.06, 0.09), 0.026, 1.0, 3)
    for i in range(6):
        x = -0.35 + i * 0.14
        k.tube("cloth_orange", [(x, h - 0.02, 0.0), (x, h - 0.09, 0.0)], 0.003, 6, 1, smooth=False)
        k.torus("cloth_orange", 0.018, 0.005, (x, h - 0.105, 0), Y, 16, 6)
        for j in range(12):
            a = j * 2.4 + i
            k.leaf(("leaf", "tea_leaf", "leaf_dark", "cloth_rose", "leaf_light", "alien_violet")[(i + (j % 3 == 0) * i) % 6], (x, h - 0.10, 0), (math.cos(a) * 0.30, -1.0, math.sin(a) * 0.30), 0.20 + 0.03 * (j % 3), 0.030, 0.0, 4)
    k.rbox("cream", (0.30, 0.09, 0.008), (0, h + 0.03, d / 2 - 0.026), r=0.015, axis="z", bevel=0.002)
    k.decal(k.sheet.draw(260, 78, K.stencil("KURUYOR", "#5f7d4d")), (0.28, 0.084), (0, h + 0.03, d / 2 - 0.0215), Z, Y, "cream")


def grow_lamp(k):
    """Long plant lamp on two cords (origin: ceiling)."""
    k.rbox("cream", (1.46, 0.075, 0.24), (0, -0.72, 0), r=0.05, bevel=0.018, segs=3)
    k.rbox("cloth_green", (1.30, 0.020, 0.20), (0, -0.680, 0), r=0.04, bevel=0.005)
    for sz in (-1, 1):
        k.box("glow_warm", (1.32, 0.012, 0.055), (0, -0.7605, sz * 0.055), 0.003)
    for sx in (-1, 1):
        k.tube("charcoal", [(sx * 0.55, -0.68, 0), (sx * 0.52, -0.35, 0), (sx * 0.50, 0.0, 0)], 0.005, 7, 4)
        k.lathe("slate", [(0, 0), (0.05, 0, 0.004), (0.045, -0.025, 0.008), (0, -0.03)], (sx * 0.50, 0, 0), Y, 22, k=2)


# --- laboratory ----------------------------------------------------------------------------------------------

def crystal_reader(k):
    """The reader for memory stones: a stepped foot, a cradle in a wide tilted
    ring, three lens barrels looking at the stone, a desk with the trace."""
    k.lathe("navy", [(0, 0), (0.60, 0, 0.015), (0.60, 0.08, 0.02), (0, 0.08)], (0, 0, 0), Y, 64, k=4)
    k.lathe("cream", [(0, 0.08), (0.54, 0.08, 0.01), (0.52, 0.15, 0.03), (0.34, 0.20, 0.05), (0.25, 0.52, 0.10), (0.30, 0.84, 0.04), (0.32, 0.90, 0.02), (0, 0.90)], (0, 0, 0), Y, 64, name="Foot", k=6)
    k.torus("orange", 0.53, 0.011, (0, 0.115, 0), Y, 64, 8)
    k.torus("glow_cyan", 0.292, 0.011, (0, 0.80, 0), Y, 56, 8)
    k.lathe("slate", [(0, 0.90), (0.285, 0.90, 0.01), (0.275, 0.935, 0.012), (0, 0.935)], (0, 0, 0), Y, 56, k=3)
    k.torus("glow_cyan", 0.150, 0.008, (0, 0.937, 0), Y, 44, 8)
    # cradle: four brass claws round an empty place (the game puts the stone there)
    k.lathe("brass", [(0, 0.935), (0.085, 0.935, 0.004), (0.075, 0.965, 0.010), (0.045, 0.975), (0, 0.970)], (0, 0, 0), Y, 36, k=3)
    for i in range(4):
        a = TAU * i / 4 + TAU / 8
        c, s = math.cos(a), math.sin(a)
        k.tube("brass", [(c * 0.055, 0.955, s * 0.055), (c * 0.105, 1.00, s * 0.105), (c * 0.110, 1.07, s * 0.110), (c * 0.078, 1.115, s * 0.078)], 0.0085, 9, 6, rfn=lambda t: 1.1 - 0.5 * t)
        k.blob("rubber", (0.022, 0.022, 0.022), (c * 0.078, 1.115, s * 0.078), seg=10, rings=7)
    # the ring on its arm
    cy, R = 1.13, 0.46
    ax = Vector((0.0, 0.94, 0.34)).normalized()
    b = K.basis_from(ax)

    def rim(t, r=R, up=0.0):
        return Vector((0, cy, 0)) + b @ Vector((math.cos(t) * r, up, math.sin(t) * r))
    k.lathe("cream", [(R - 0.040, -0.030, 0.012), (R + 0.033, -0.030, 0.006), (R + 0.033, 0.030, 0.006), (R - 0.034, 0.030, 0.012), (R - 0.040, -0.030)], (0, cy, 0), tuple(ax), 72, name="Ring", k=4)
    k.torus("brass", R + 0.030, 0.007, tuple(Vector((0, cy, 0)) - ax * 0.031), tuple(ax), 72, 8)
    k.torus("glow_cyan", R - 0.041, 0.006, (0, cy, 0), tuple(ax), 72, 6)
    k.wrap(k.sheet.draw(1200, 39, _tone_ring), (1.40, 0.046), R + 0.0335, (0, cy, 0), tuple(ax), (0, -0.2, 1), "cream", segs=60)
    k.tube("slate", [(0, 0.30, -0.30), (0, 0.62, -0.50), (0, 0.98, -0.585), tuple(rim(math.pi / 2, R + 0.05))], 0.040, 16, 8, name="Arm", rfn=lambda t: 1.25 - 0.35 * t)
    k.rbox("slate", (0.20, 0.16, 0.13), tuple(rim(math.pi / 2, R + 0.03)), r=0.04, bevel=0.014)
    k.rbox("charcoal", (0.26, 0.20, 0.18), (0, 0.27, -0.33), r=0.05, bevel=0.014)
    # lens barrels
    stone = Vector((0, 1.05, 0))
    for i, t in enumerate((math.radians(166), math.radians(14), math.radians(92))):
        p = rim(t, R - 0.03)
        dirn = (stone - p).normalized()
        k.lathe("slate", [(0.0, -0.075), (0.040, -0.075, 0.006), (0.046, 0.0, 0.006), (0.040, 0.075, 0.006), (0.032, 0.150, 0.005), (0.026, 0.152), (0.024, 0.135), (0.0, 0.133)], tuple(p), tuple(dirn), 30, name="Barrel", k=3)
        for q, kind in ((-0.03, "brass"), (0.05, "orange"), (0.10, "brass")):
            k.torus(kind, 0.044 if q < 0.06 else 0.038, 0.005, tuple(p + dirn * q), tuple(dirn), 28, 7)
        k.lathe("glow_cyan", [(0, 0.140), (0.022, 0.137)], tuple(p), tuple(dirn), 22, k=1)
    # desk with the trace, on the right
    with k.at((0.60, 0, 0.30), yaw=-32):
        k.tube("slate", [(0, 0.02, 0), (0, 0.45, 0), (0, 0.86, -0.02)], 0.030, 14, 5)
        k.lathe("navy", [(0, 0), (0.16, 0, 0.008), (0.15, 0.03, 0.012), (0, 0.035)], (0, 0, 0), Y, 36, k=3)
        with k.at((0, 0.95, 0.0), pitch=-28):
            k.rbox("cream", (0.46, 0.31, 0.06), (0, 0, 0), r=0.05, axis="z", bevel=0.014, segs=3)
            k.rbox("charcoal", (0.36, 0.205, 0.010), (0, 0.030, 0.030), r=0.025, axis="z", bevel=0.003)
            k.decal(k.sheet.draw(460, 260, _trace_art), (0.345, 0.190), (0, 0.030, 0.0352), Z, Y, "screen", r=0.018)
            for i, kind in enumerate(("glow_yellow", "orange", "cream_dark", "cream_dark")):
                P.button(k, (-0.14 + i * 0.052, -0.112, 0.030), Z, 0.014, kind, 0.010)
            P.knob(k, (0.125, -0.112, 0.030), Z, 0.022, 0.018)
    k.cable([(0.56, 0.06, 0.22), (0.50, 0.03, 0.10), (0.56, 0.02, -0.10), (0.36, 0.03, -0.40), (0.10, 0.16, -0.40)], 0.012, "cloth_orange")
    with k.at((0, 0.70, 0.272), pitch=6):
        k.rbox("navy", (0.30, 0.075, 0.018), (0, 0, 0.008), r=0.018, axis="z", bevel=0.004)
        k.decal(k.sheet.draw(360, 84, K.stencil("KRİSTAL OKUYUCU", CREAM)), (0.28, 0.065), (0, 0, 0.0175), Z, Y, "navy")


def _tone_ring(d, w, h, im):
    """Round the reader: the notes a stone may hum, half steps between them."""
    names = ["DO", "RE", "Mİ", "FA", "SOL", "LA", "Sİ", "DO"]
    step = w * 0.13
    for i, name in enumerate(names):
        x = w * 0.045 + step * i
        K.text_fit(d, (x - step * 0.3, h * 0.10, x + step * 0.3, h * 0.90), name, "BarlowCondensed-Bold", INK, like=names)
        for q in range(1, 6 if i < 7 else 1):
            tx = x + step * (0.23 + 0.09 * q)
            d.line((tx, h * (0.22 if q == 3 else 0.40), tx, h * 0.80), fill=ORANGE if q == 3 else INK, width=int(h * 0.075))


def _trace_art(d, w, h, im):
    d.rectangle((0, 0, w, h), fill=SLATE)
    for i in range(1, 8):
        d.line((w * i / 8, h * 0.08, w * i / 8, h * 0.92), fill="#46515f", width=int(h * 0.005))
    for i in range(1, 5):
        d.line((w * 0.03, h * i / 5, w * 0.97, h * i / 5), fill="#46515f", width=int(h * 0.005))
    pts = []
    for i in range(300):
        t = i / 299
        a = math.exp(-((t - 0.34) / 0.13) ** 2) + 0.65 * math.exp(-((t - 0.72) / 0.09) ** 2)
        pts.append((w * (0.04 + 0.92 * t), h * (0.44 - 0.32 * a * math.sin(t * 96) * (0.7 + 0.3 * math.sin(t * 17)))))
    d.line(pts, fill=CYAN, width=max(2, int(h * 0.013)), joint="curve")
    d.line([(w * (0.04 + 0.92 * i / 60), h * (0.80 - 0.07 * math.sin(i * 0.33) - 0.03 * math.sin(i * 0.9))) for i in range(61)], fill=YELLOW, width=max(2, int(h * 0.010)), joint="curve")


def lab_bench(k):
    """Laboratory bench: microscope, a flask over a burner, tubes, a sink."""
    w, d, h = 1.80, 0.66, 0.92
    k.rbox("navy", (w - 0.08, 0.09, d - 0.10), (0, 0.045, d / 2 - 0.02), r=0.03, bevel=0.010)
    k.rbox("cream", (w, h - 0.13, d - 0.03), (0, 0.09 + (h - 0.13) / 2, (d - 0.03) / 2), r=0.05, bevel=0.016, segs=3)
    k.rbox("slate", (w + 0.04, 0.045, d + 0.01), (0, h - 0.0225, d / 2), r=0.05, bevel=0.012, segs=3)
    for i in range(4):
        x = -0.66 + i * 0.44
        if i in (0, 3):
            for y, hh in ((0.72, 0.17), (0.52, 0.17), (0.27, 0.27)):
                k.rbox("cream_soft" if y > 0.3 else "navy_soft", (0.405, hh, 0.022), (x, y, d - 0.022), r=0.02, axis="z", bevel=0.006)
                k.rbox("orange_soft", (0.12, 0.020, 0.018), (x, y + hh * 0.18, d - 0.006), r=0.008, axis="z", bevel=0.004)
        else:
            k.rbox("cream_soft", (0.405, 0.64, 0.022), (x, 0.47, d - 0.022), r=0.03, axis="z", bevel=0.006)
            k.rbox("orange_soft", (0.020, 0.16, 0.018), (x + (0.15 if i == 1 else -0.15), 0.62, d - 0.006), r=0.008, axis="z", bevel=0.004)
    # back rail with bottles
    k.rbox("cream", (w - 0.10, 0.028, 0.15), (0, h + 0.30, 0.080), r=0.02, bevel=0.007)
    for x in (-0.80, 0.0, 0.80):
        k.box("slate", (0.022, 0.30, 0.10), (x, h + 0.145, 0.07), 0.004)
    rnd = random.Random(17)
    labels = P.jar_labels(k)
    x = -0.80
    i = 0
    while x < 0.80:
        r = rnd.choice((0.024, 0.030, 0.036))
        x += r + 0.008
        if abs(x) > 0.035:
            powder = K.POWDERS[(i * 3) % 8]
            P.jar(k, (x, h + 0.314, 0.080), r, rnd.choice((0.10, 0.13, 0.16)), powder, rnd.uniform(0.3, 0.8), ("cream", "charcoal", "orange", "wood")[i % 4], labels[powder] if r > 0.03 else None)
        x += r
        i += 1
    # microscope
    with k.at((-0.52, h, 0.33), yaw=18):
        k.rbox("cream", (0.17, 0.030, 0.23), (0, 0.015, 0.01), r=0.04, bevel=0.009)
        k.tube("cream", [(0, 0.03, -0.08), (0, 0.15, -0.105), (0, 0.27, -0.085), (0, 0.335, -0.02)], 0.024, 14, 8, name="Arm")
        k.rbox("charcoal", (0.13, 0.012, 0.12), (0, 0.125, 0.025), r=0.015, bevel=0.003)
        k.cyl("slate", 0.030, 0.034, 0.10, (0, 0.26, 0.022), Y, 24, 0.005)
        k.lathe("charcoal", [(0, 0), (0.042, 0, 0.004), (0.036, -0.022, 0.006), (0, -0.026)], (0, 0.213, 0.022), Y, 26, k=2)
        for q in range(3):
            a = q * TAU / 3 + math.pi / 2
            k.cyl("brass", 0.008, 0.010, 0.040, (math.cos(a) * 0.018, 0.176, 0.022 + math.sin(a) * 0.018), (math.cos(a) * 0.3, 1, math.sin(a) * 0.3), 14, 0.002)
        for sx in (-1, 1):
            k.cyl("slate", 0.013, 0.015, 0.095, (sx * 0.026, 0.355, 0.060), (sx * 0.10, 0.80, 0.60), 18, 0.003)
            k.cyl("rubber", 0.017, 0.015, 0.018, (sx * 0.0308, 0.393, 0.0885), (sx * 0.10, 0.80, 0.60), 18, 0.004)
            k.cyl("orange", 0.026, 0.026, 0.016, (sx * 0.032, 0.115, -0.092), X, 22, 0.004)
        k.cyl("glow_yellow", 0.014, 0.012, 0.010, (0, 0.036, 0.025), Y, 16, 0.002)
        P.rock(k, (0.004, 0.136, 0.026), 0.010, 3)
    # flask over a burner
    with k.at((0.02, h, 0.34)):
        k.lathe("brass", [(0, 0), (0.045, 0, 0.004), (0.040, 0.012, 0.004), (0.012, 0.020, 0.004), (0.011, 0.075), (0.015, 0.080), (0, 0.080)], (0, 0, 0), Y, 24, k=2)
        k.lathe("glow_cyan", [(0, 0.0), (0.009, 0.012, 0.006), (0.0, 0.045)], (0, 0.080, 0), Y, 14, k=3)
        k.torus("steel_soft", 0.048, 0.0035, (0, 0.135, 0), Y, 28, 7)
        for q in range(3):
            a = q * TAU / 3
            k.tube("steel_soft", [(math.cos(a) * 0.048, 0.135, math.sin(a) * 0.048), (math.cos(a) * 0.075, 0.0, math.sin(a) * 0.075)], 0.0035, 7, 1, smooth=False)
        k.lathe("powder_violet", [(0, 0.140), (0.036, 0.145, 0.02), (0.058, 0.185, 0.02), (0.052, 0.205), (0, 0.206)], (0, 0, 0), Y, 28, k=5)
        k.lathe("tint_glass", [(0.053, 0.206), (0.045, 0.228, 0.02), (0.016, 0.262, 0.02), (0.015, 0.33), (0.020, 0.336, 0.002), (0.011, 0.336)], (0, 0, 0), Y, 28, k=4)
        k.tube("tint_glass", [(0, 0.325, 0), (0.01, 0.375, 0), (0.07, 0.395, 0), (0.16, 0.36, 0.01), (0.19, 0.28, 0.01), (0.19, 0.16, 0.01)], 0.006, 8, 7)
        k.lathe("tint_glass", [(0, 0.004), (0.036, 0.004, 0.006), (0.034, 0.10, 0.01), (0.022, 0.13, 0.008), (0.020, 0.15)], (0.19, 0, 0.01), Y, 24, k=3)
        k.lathe("powder_teal", [(0, 0.008), (0.034, 0.008, 0.004), (0.0335, 0.050), (0, 0.050)], (0.19, 0, 0.01), Y, 22, k=2)
    # tubes
    with k.at((0.44, h, 0.22), yaw=-8):
        k.rbox("wood", (0.25, 0.018, 0.07), (0, 0.009, 0), r=0.01, bevel=0.004)
        k.rbox("wood", (0.25, 0.014, 0.07), (0, 0.085, 0), r=0.01, bevel=0.003)
        for sx in (-1, 1):
            k.box("wood", (0.012, 0.09, 0.06), (sx * 0.118, 0.045, 0), 0.003)
        for i in range(6):
            tx = -0.09 + i * 0.036
            k.cyl("tint_glass", 0.010, 0.010, 0.125, (tx, 0.083, 0), Y, 14, 0.003)
            k.cyl(K.POWDERS[(i * 5 + 1) % 8], 0.0104, 0.0104, 0.045 + 0.008 * (i % 3), (tx, 0.045, 0), Y, 14, 0.003)
    # sink and tap at the right end
    k.tub("steel_soft", (0.32, 0.03, 0.30), 0.022, 0.05, (0.70, h - 0.006, 0.36), floor=0, bevel=0.006)
    k.rbox("charcoal", (0.29, 0.006, 0.27), (0.70, h + 0.002, 0.36), r=0.04, bevel=0.0)
    k.tube("steel_soft", [(0.70, h, 0.17), (0.70, h + 0.20, 0.17), (0.70, h + 0.255, 0.215), (0.70, h + 0.245, 0.285), (0.70, h + 0.205, 0.30)], 0.011, 12, 8)
    k.rbox("orange", (0.06, 0.012, 0.02), (0.735, h + 0.05, 0.17), r=0.006, bevel=0.003)
    # open notes
    with k.at((-0.16, h + 0.002, 0.53), yaw=-14):
        k.rbox("paper", (0.19, 0.006, 0.14), (0, 0.003, 0), r=0.004, bevel=0.001)
        k.decal(k.sheet.draw(220, 160, K.note("3. taş: su sesi.", "Kısık. Yarın", "bir daha dinle.", bg="#e9dfc9")), (0.185, 0.135), (0, 0.0066, 0), Y, (0, 0, -1), "paper")


def _cabinet(k, title):
    """The case both glazed cabinets share (wall piece). Returns the heights of
    its three shelves."""
    w, h, d = 1.00, 1.96, 0.42
    k.rbox("navy", (w - 0.05, 0.08, d - 0.05), (0, 0.04, d / 2), r=0.03, bevel=0.010)
    k.rbox("cream", (w, 0.52, d), (0, 0.34, d / 2), r=0.05, bevel=0.016, segs=3)
    for sx in (-1, 1):
        k.rbox("cream_soft", (w / 2 - 0.05, 0.42, 0.022), (sx * (w / 4 - 0.006), 0.34, d + 0.004), r=0.03, axis="z", bevel=0.006)
        P.knob(k, (sx * 0.05, 0.40, d + 0.014), Z, 0.014, 0.018, "orange")
        k.rbox("cream", (0.05, 1.36, d), (sx * (w / 2 - 0.025), 1.26, d / 2), r=0.03, axis="x", bevel=0.012, segs=3)
    k.rbox("cream", (w + 0.022, 0.09, d + 0.022), (0, 1.925, (d + 0.022) / 2), r=0.05, bevel=0.018, segs=3)
    k.decal(k.sheet.draw(560, 40, K.stencil(title, INK, "BarlowCondensed-Bold", CABINETS)), (0.56, 0.040), (0, 1.925, d + 0.022), Z, Y, "cream")
    k.rbox("cloth_teal", (w - 0.09, 1.30, 0.014), (0, 1.24, 0.010), r=0.02, axis="z", bevel=0.003)
    k.box("glow_warm", (w - 0.20, 0.008, 0.03), (0, 1.866, d - 0.07), 0.002)
    ys = (0.61, 1.04, 1.45)
    for y in ys:
        k.rbox("wood", (w - 0.10, 0.022, d - 0.05), (0, y - 0.011, d / 2 - 0.01), r=0.01, bevel=0.004)
    # door frames, glass is left out so nothing hides what is inside
    for sx in (-1, 1):
        cx = sx * (w / 4 - 0.008)
        for x in (cx - w / 4 + 0.032, cx + w / 4 - 0.032):
            k.rbox("wood_dark", (0.026, 1.26, 0.020), (x, 1.24, d + 0.002), r=0.007, axis="z", bevel=0.004)
        for y in (0.623, 1.857):
            k.rbox("wood_dark", (w / 2 - 0.050, 0.026, 0.016), (cx, y, d + 0.002), r=0.007, axis="z", bevel=0.004)
    P.knob(k, (-0.036, 1.20, d + 0.012), Z, 0.010, 0.014, "brass")
    P.knob(k, (0.030, 1.20, d + 0.012), Z, 0.010, 0.014, "brass")
    return ys


CABINETS = ("KUŞAK TAŞLARI", "TAŞLARIN ARASINDAN")


def _half_of_zuva(turn, reach):
    """Half of Zuva as the windows show it: a disc round the middle of that half,
    its rim `reach` radians away."""
    def fn(d, w, h, im):
        src = np.asarray(Image.open(os.path.join(K.REPO, "assets", "space", "zuva_albedo.png")).convert("RGB"))
        y, x = np.mgrid[0:h, 0:w]
        u, v = (x + 0.5) / w * 2 - 1, 1 - (y + 0.5) / h * 2
        t, a = np.minimum(np.hypot(u, v), 1.0) * reach, np.arctan2(v, u)
        lon = np.arctan2(np.sin(t) * np.cos(a), np.cos(t)) + turn
        lat = np.arcsin(np.sin(t) * np.sin(a))
        at = (((lon / TAU + 0.5) % 1.0) * src.shape[1]).astype(int) % src.shape[1]
        im.paste(Image.fromarray(src[np.clip(((0.5 - lat / math.pi) * src.shape[0]).astype(int), 0, src.shape[0] - 1), at]), (0, 0))
    return fn


def zuva_globe(k, p, r):
    """Table globe of the planet outside, its wound turned to the front."""
    x, y, z = p
    k.lathe("wood_dark", [(0, 0), (0.056, 0, 0.004), (0.052, 0.014, 0.006), (0.012, 0.024, 0.006), (0.010, 0.05)], p, Y, 30, k=3)
    c = Vector((x, y + 0.062 + r, z))
    lean = Matrix.Rotation(math.radians(-21), 4, "Z")
    reach, s = math.radians(96), float(k.sheet.size)
    for half in range(2):
        x0, y0, x1, y1 = k.sheet.draw(300, 300, _half_of_zuva(0.42 + math.pi * half, reach))
        bm = bmesh.new()
        n, m = 40, 11
        pole = bm.verts.new((0, 0, r))
        rows = [[bm.verts.new((r * math.sin(t) * math.cos(TAU * i / n), r * math.sin(t) * math.sin(TAU * i / n), r * math.cos(t))) for i in range(n)]
                for t in (math.pi / 2 * (j + 1) / m for j in range(m))]
        for i in range(n):
            bm.faces.new((pole, rows[0][i], rows[0][(i + 1) % n]))
            for a, b in zip(rows, rows[1:]):
                bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))

        def uv(co, x0=x0, y0=y0, x1=x1, y1=y1):
            t, a = math.acos(max(-1.0, min(1.0, co.z / r))) / reach, math.atan2(co.y, co.x)
            u, v = 0.5 + 0.5 * t * math.cos(a), 0.5 + 0.5 * t * math.sin(a)
            return ((x0 + (x1 - x0) * u) / s, 1.0 - (y1 + (y0 - y1) * v) / s)
        k.add(bm, "cream", "Painted", 0.0, print_uv=uv, local=Matrix.Translation(c) @ lean @ Matrix.Rotation(math.pi * half, 4, "Y"))
    axis = lean @ Vector((0, 1, 0))
    k.torus("brass", r + 0.013, 0.0048, tuple(c), tuple((axis.cross(Vector((1, 0, 0.35)))).normalized()), 48, 8)
    for sy in (-1, 1):
        k.cyl("brass", 0.0055, 0.0055, 0.020, tuple(c + axis * sy * (r + 0.007)), tuple(axis), 12, 0.001)


def glass_cabinet(k):
    """Glazed cabinet: stones of the belt with their cards, powders, Zuva as a globe."""
    ys = _cabinet(k, CABINETS[0])
    words = (("ikisi de aynı", "kökten çıktı"), ("içi boş,", "yine de ağır"), ("soğukta rengi", "biraz atıyor"), ("paslı, sessiz,", "neden bilmem"))
    for i, x in enumerate((-0.342, -0.150, 0.150, 0.342)):
        k.rbox("wood_dark", (0.12, 0.020, 0.10), (x, ys[0] + 0.010, 0.18), r=0.01, bevel=0.004)
        if i % 2 == 0:
            for q in range(6):
                a = q * 2.4 + i
                shard(k, ("powder_violet", "powder_teal", "powder_amber")[(i // 2 + (q == 2)) % 3], (x + math.cos(a) * 0.022, ys[0] + 0.018, 0.18 + math.sin(a) * 0.022), (math.cos(a) * 0.45, 1.0, math.sin(a) * 0.45), 0.013, 0.10 + 0.025 * (q % 3), 6, a)
        else:
            P.rock(k, (x, ys[0] + 0.075, 0.18), 0.058, 4 + i)
        P.card(k, x, ys[0], 0.325 + 0.012 * (i % 2), *words[i], w=0.172, yaw=(4, -3, 2, -5)[i])
    labels = P.jar_labels(k)
    x = -0.40
    for i, (r, hh) in enumerate(((0.050, 0.20), (0.040, 0.15), (0.054, 0.23), (0.040, 0.18))):
        powder = K.POWDERS[(i * 3 + 1) % 8]
        P.jar(k, (x + r, ys[1], 0.21 + 0.03 * (i % 2)), r, hh, powder, 0.62, ("wood", "brass", "cream", "charcoal")[i], labels[powder])
        x += r * 2 + 0.022
    zuva_globe(k, (0.27, ys[1], 0.20), 0.088)
    for i, (kind, bw, bh) in enumerate((("cloth_navy", 0.050, 0.26), ("cloth_orange", 0.040, 0.24), ("cloth_cream", 0.055, 0.27), ("cloth_green", 0.042, 0.23), ("cloth_teal", 0.046, 0.255))):
        k.rbox(kind, (bw, bh, 0.19), (-0.40 + i * 0.056, ys[2] + bh / 2, 0.20), r=0.006, bevel=0.004, segs=1)
        k.decal(k.sheet.draw(40, 90, P.spine(i + 2)), (bw * 0.62, 0.085), (-0.40 + i * 0.056, ys[2] + bh * 0.62, 0.2953), Z, Y, kind)
    P.plant_pot(k, (0.02, ys[2], 0.20), 0.052, "terracotta", 14, 12, 0.9)
    k.rbox("navy_soft", (0.24, 0.12, 0.22), (0.30, ys[2] + 0.06, 0.20), r=0.03, bevel=0.008)
    k.decal(k.sheet.draw(230, 60, K.tape("İNCE KESİTLER", CREAM, INK, 4)), (0.15, 0.039), (0.30, ys[2] + 0.062, 0.31), Z, Y, "navy_soft")
    k.rbox("orange_soft", (0.18, 0.09, 0.17), (0.30, ys[2] + 0.165, 0.20), r=0.025, bevel=0.007)
    k.decal(k.sheet.draw(160, 60, K.tape("BÜYÜTEÇ", CREAM, INK, 6)), (0.105, 0.039), (0.30, ys[2] + 0.165, 0.285), Z, Y, "orange_soft")


def _potsherd(k, profile, a0, a1, region, seed, thick=0.007, n=30):
    """What is left of a turned jug: the profile [(radius, height)] swept from a0
    to a1 (radians, 0 = +z, toward +x), its edges broken unevenly, painted all round."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    rows = []
    top = [rnd.uniform(-0.014, 0.010) for _ in range(n // 3 + 2)]
    for j, (r, y) in enumerate(profile):
        lo, hi = a0 + rnd.uniform(-0.13, 0.13), a1 + rnd.uniform(-0.13, 0.13)
        row = []
        for i in range(n + 1):
            a = lo + (hi - lo) * i / n
            jag = 0.0 if j < len(profile) - 1 else top[i // 3] * (1 - i % 3 / 3) + top[i // 3 + 1] * (i % 3 / 3)
            row.append(bm.verts.new((r * math.sin(a), y + jag, r * math.cos(a))))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thick)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    x0, y0, x1, y1 = region
    s, y_lo, y_hi = float(k.sheet.size), profile[0][1] - 0.02, profile[-1][1] + 0.02

    def uv(co):
        u = (math.atan2(co.x, co.z) - a0 + 0.2) / (a1 - a0 + 0.4)
        v = (co.y - y_lo) / (y_hi - y_lo)
        return ((x0 + (x1 - x0) * min(1.0, max(0.0, u))) / s, 1.0 - (y1 + (y0 - y1) * min(1.0, max(0.0, v))) / s)
    return k.add(bm, "terracotta", "Painted", 0.0, print_uv=uv)


def _jug_paint(d, w, h, im):
    """Clay with a painted band: waves between two lines, a row of drops."""
    rnd = random.Random(12)
    d.rectangle((0, 0, w, h), fill="#b4693f")
    for _ in range(60):
        x, y, r = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(0.004, 0.012) * w
        d.ellipse((x - r, y - r * 0.6, x + r, y + r * 0.6), fill=rnd.choice(("#a75f39", "#bd7347", "#ad6540")))
    d.rectangle((0, h * 0.34, w, h * 0.66), fill="#e6d3ae")
    for y in (0.34, 0.655):
        d.rectangle((0, h * (y - 0.012), w, h * (y + 0.012)), fill="#2f6d76")
    for k_, tone in ((0.44, "#2f6d76"), (0.56, "#4d8f94")):
        d.line([(w * t / 90, h * (k_ + 0.030 * math.sin(t * 0.62))) for t in range(91)], fill=tone, width=int(h * 0.030), joint="curve")
    for i in range(17):
        x, r = w * (i + 0.5) / 17, h * 0.026
        d.ellipse((x - r, h * 0.745 - r, x + r, h * 0.745 + r), fill="#e6d3ae")
        d.polygon([(x - r * 0.9, h * 0.735), (x, h * 0.735 - r * 2.4), (x + r * 0.9, h * 0.735)], fill="#e6d3ae")
    for _ in range(9):                                                               # worn spots
        x, y, r = rnd.uniform(0, w), rnd.uniform(h * 0.34, h * 0.66), rnd.uniform(0.008, 0.022) * w
        d.polygon([(x + math.cos(a) * r * rnd.uniform(0.5, 1), y + math.sin(a) * r * rnd.uniform(0.4, 0.8)) for a in (TAU * i / 7 for i in range(7))], fill="#b98055")


def _door_paint(d, w, h, im):
    """Yellow paint on a board, a new coat every spring: where it chipped, all the old ones show."""
    rnd = random.Random(5)
    d.rectangle((0, 0, w, h), fill="#d9a83d")
    for i in range(26):
        x = rnd.uniform(0, w)
        d.line([(x, 0), (x + rnd.uniform(-0.02, 0.02) * w, h)], fill=rnd.choice(("#d3a138", "#deae46")), width=max(1, int(w * rnd.uniform(0.004, 0.014))))
    coats = ("#c8932f", "#e3bd62", "#cf8f3a", "#ecd08a", "#c97f35", "#e9dcb8", "#8a5a3a")
    for cx, cy, r in ((0.80, 0.10, 0.30), (0.12, 0.42, 0.20), (0.74, 0.66, 0.17), (0.30, 0.93, 0.26), (0.40, 0.20, 0.09)):
        bumps = [rnd.uniform(0.72, 1.12) for _ in range(11)]
        for j, tone in enumerate(coats):
            q = r * (1 - j * 0.115)
            pts = []
            for i in range(44):
                a, f = TAU * i / 44, i / 4
                b = bumps[int(f) % 11] * (1 - f % 1) + bumps[(int(f) + 1) % 11] * (f % 1)
                pts.append((w * cx + math.cos(a) * w * q * b, h * cy + math.sin(a) * w * q * b * 1.25))
            d.polygon(pts, fill=tone)


def _carved(letter):
    """One letter of the Zuva script cut into stone by a child: a little crooked."""
    def fn(d, w, h, im):
        for off, tone in ((0.022, "#aab2bd"), (-0.012, "#2f3947"), (0.004, "#3d4959")):
            K.text_fit(d, (w * (0.10 + off), h * (0.10 + off), w * (0.90 + off), h * (0.90 + off)), letter, "Zuva", tone)
    return fn


def find_cabinet(k):
    """Glazed cabinet: what turned up among the stones. Every piece belongs to one
    of the memories (scripts/game/memory_data.gd), nobody aboard knows that yet."""
    ys = _cabinet(k, CABINETS[1])
    # bread stone: flat, a hollow worn into its middle; and a stone with one letter
    k.lathe("stone_sand", [(0, 0.016), (0.040, 0.017, 0.02), (0.078, 0.032, 0.02), (0.112, 0.038, 0.012), (0.128, 0.022, 0.012), (0.118, 0.0, 0.006), (0, 0.0)], (-0.24, ys[0], 0.18), Y, 34, k=4, bumps=(5, 0.018), tint=0.86)
    k.lathe("soot", [(0, 0.0168), (0.038, 0.0178), (0.060, 0.0248), (0.0605, 0.0240), (0, 0.0150)], (-0.24, ys[0], 0.18), Y, 30, k=2, bumps=(7, 0.05))
    P.card(k, -0.24, ys[0], 0.335, "yassı taş,", "ortası aşınmış", yaw=3)
    k.rbox("wood_dark", (0.17, 0.018, 0.10), (0.21, ys[0] + 0.009, 0.19), r=0.01, bevel=0.004)
    k.rbox("wood_dark", (0.17, 0.022, 0.012), (0.21, ys[0] + 0.024, 0.236), r=0.005, axis="z", bevel=0.003)
    with k.at((0.21, ys[0] + 0.018, 0.205), pitch=-16, roll=3):
        slab = k.blob("stone_blue", (0.155, 0.178, 0.034), (0, 0.087, 0), 0.34, 0.42, 30, 18, name="Slab")
        k.drape(k.sheet.draw(180, 180, _carved("z")), (0.118, 0.118), (0, 0.090, 0.03), Z, (0.06, 1, 0), slab, "stone_blue", lift=0.0006)
    P.card(k, 0.22, ys[0], 0.335, "tek harf kazınmış,", "çocuk eli gibi", yaw=-4)
    # half a jug, its handle whole; and a bell in a frame somebody made for it
    paint = k.sheet.draw(420, 260, _jug_paint)
    pot = [(0.050, 0.0), (0.071, 0.024), (0.086, 0.056), (0.090, 0.092), (0.083, 0.126), (0.064, 0.152), (0.045, 0.170), (0.040, 0.196), (0.046, 0.216)]
    with k.at((-0.25, ys[1], 0.18), yaw=14):
        _potsherd(k, pot, -1.75, 1.35, paint, 3)
        k.lathe("terracotta", [(0, 0), (0.050, 0.0, 0.004), (0.056, 0.007, 0.002), (0, 0.007)], (0, 0, 0), Y, 28, tint=0.86)
        k.tube("terracotta", [(-0.040, 0.198, 0.008), (-0.082, 0.214, 0.010), (-0.128, 0.186, 0.012), (-0.128, 0.140, 0.012), (-0.086, 0.106, 0.010)], 0.0105, 10, 8, tint=0.95)
    with k.at((-0.052, ys[1], 0.226), yaw=-38):                                    # a splinter that fits nowhere
        _potsherd(k, [(0.088, 0.0), (0.090, 0.022), (0.086, 0.046)], -0.42, 0.30, paint, 9, n=12)
    P.card(k, -0.27, ys[1], 0.335, "testi, kulpu", "sağlam kalmış", yaw=2)
    for sx in (-1, 1):
        k.rbox("wood", (0.018, 0.215, 0.022), (0.24 + sx * 0.082, ys[1] + 0.1075, 0.19), r=0.005, bevel=0.003)
    k.rbox("wood", (0.206, 0.020, 0.026), (0.24, ys[1] + 0.222, 0.19), r=0.006, axis="z", bevel=0.004)
    k.rbox("wood", (0.206, 0.016, 0.09), (0.24, ys[1] + 0.008, 0.19), r=0.010, bevel=0.004)
    k.tube("cloth_rose", [(0.230, ys[1] + 0.214, 0.19), (0.234, ys[1] + 0.186, 0.193), (0.24, ys[1] + 0.176, 0.19), (0.246, ys[1] + 0.186, 0.187), (0.250, ys[1] + 0.214, 0.19)], 0.0030, 7, 4)
    k.torus("brass", 0.0095, 0.0032, (0.24, ys[1] + 0.168, 0.19), X, 20, 7)
    k.lathe("brass", [(0, 0.128), (0.017, 0.127, 0.005), (0.030, 0.116, 0.010), (0.036, 0.101, 0.004), (0.036, 0.077, 0.012), (0.044, 0.044, 0.014), (0.058, 0.030, 0.004), (0.058, 0.026, 0.002), (0.050, 0.030), (0.036, 0.046), (0.028, 0.080), (0, 0.112)], (0.24, ys[1] + 0.030, 0.19), Y, 34, k=4)
    k.wrap(k.sheet.draw(300, 60, lambda d, w, h, im: [d.line([(w * t / 60, h * (y + 0.16 * math.sin(t * 0.63 + y * 9))) for t in range(61)], fill="#4c8f86", width=int(h * 0.13)) for y in (0.28, 0.72)]),
           (0.100, 0.018), 0.0361, (0.24, ys[1] + 0.119, 0.19), Y, Z, "brass", lift=0.0008)
    k.tube("brass", [(0.24, ys[1] + 0.135, 0.19), (0.242, ys[1] + 0.045, 0.192)], 0.0028, 7, 1)
    k.blob("brass", (0.019, 0.019, 0.019), (0.242, ys[1] + 0.043, 0.192), seg=14, rings=9)
    P.card(k, 0.24, ys[1], 0.335, "küçük çan, sesi", "su gibi", yaw=-3)
    # a board of a yellow door with its hinge; and a key on a cushion
    k.box("wood_dark", (0.20, 0.040, 0.12), (-0.24, ys[2] + 0.020, 0.17), 0.006)
    with k.at((-0.24, ys[2] + 0.040, 0.175), pitch=-13, roll=-5):
        k.prism("wood", [(-0.062, 0.0), (0.064, 0.003), (0.063, 0.205), (0.040, 0.232), (0.028, 0.214), (0.010, 0.252), (-0.012, 0.226), (-0.036, 0.240), (-0.061, 0.196)], -0.012, 0.012, "z", (0, 0, 0), 0.0025, 1, name="Board")
        k.decal(k.sheet.draw(190, 300, _door_paint), (0.120, 0.192), (0.001, 0.101, 0.012), Z, Y, "wood", lift=0.0012)
        k.rbox("gasket", (0.076, 0.026, 0.005), (-0.020, 0.058, 0.0155), r=0.008, axis="z", bevel=0.0018)
        k.cyl("gasket", 0.0075, 0.0075, 0.036, (-0.063, 0.058, 0.0165), Y, 14, 0.002)
        for x in (-0.036, 0.004):
            k.bolt((x, 0.058, 0.018), Z, 0.0055, 0.004, "steel_mid")
    P.card(k, -0.24, ys[2], 0.335, "tahta, sarı boya,", "en az on kat", yaw=4)
    k.box("wood_dark", (0.21, 0.040, 0.15), (0.24, ys[2] + 0.020, 0.17), 0.006)
    with k.at((0.24, ys[2] + 0.052, 0.18), pitch=34):
        k.blob("cloth_navy", (0.185, 0.045, 0.145), (0, 0.022, 0), 0.55, 0.40, 30, 14, name="Cushion")
        with k.at((0, 0.049, 0), yaw=24):
            k.torus("brass", 0.0190, 0.0046, (-0.043, 0, 0), Y, 28, 8)
            k.cyl("brass", 0.0046, 0.0046, 0.082, (0.018, 0, 0), X, 12, 0.001)
            k.lathe("brass", [(0.004, 0), (0.0082, 0.001, 0.001), (0.0082, 0.007, 0.001), (0.004, 0.008)], (-0.022, 0, 0), X, 16)
            for x, deep in ((0.040, 0.020), (0.051, 0.014)):
                k.box("brass", (0.0065, 0.0055, deep), (x, 0, deep / 2 + 0.002), 0.001)
            k.tube("cloth_orange", [(-0.058, 0.001, -0.004), (-0.080, 0.000, -0.030), (-0.050, -0.001, -0.052), (0.010, -0.002, -0.050), (0.052, -0.004, -0.044), (0.074, -0.008, -0.020)], 0.0022, 7, 8)
    P.card(k, 0.24, ys[2], 0.335, "anahtar, hiçbir", "kapıya uymadı", yaw=-3)


# --- drone hangar ---------------------------------------------------------------------------------------------

## The chart of the drone's parts: what the thing is called, what to do about it,
## and where its number stands in the picture (shares of width and height).
CHART = (
    ("Göz", "Bulanık görüyorsa merceği sil.", ((0.668, 0.016),)),
    ("Motor", "Yana çekiyorsa ızgarayı çıkar, tozu fırçala.", ((0.020, 0.465), (0.200, 0.590), (0.700, 0.250), (0.880, 0.385))),
    ("Pil", "Çabuk bitiyorsa uçlarındaki pası sil.", ((0.195, 0.045),)),
    ("Kablo kutusu", "Tarayıcı çalışmıyorsa fişlerin yerine bak.", ((0.492, 0.055),)),
    ("Kollar", "Taşı zor tutuyorsa ekleme yağ damlat.", ((0.900, 0.575),)),
    ("Sepet", "Üç taş alır. Uzun sepete beş taş sığar.", ((0.800, 0.900),)),
)


def _disc(d, x, y, r, n):
    d.ellipse((x - r, y - r, x + r, y + r), fill=INK)
    K.text_fit(d, (x - r * 0.62, y - r * 0.62, x + r * 0.62, y + r * 0.62), str(n), "BarlowCondensed-Bold", CREAM, "mm")


def chart_art(d, w, h, im):
    d.rectangle((0, 0, w, h), fill="#ece3cf")
    e, lw = w * 0.016, max(2, int(h * 0.0035))
    d.rectangle((e, e, w - e, h - e), outline=INK, width=lw)
    K.text_fit(d, (w * 0.042, h * 0.055, w * 0.60, h * 0.150), "DRONUN PARÇALARI", "BarlowCondensed-Bold", INK, "lm")
    bs = int(h * 0.085)
    badge = Image.new("RGBA", (bs, bs), (0, 0, 0, 0))
    K.eclipse(INK)(ImageDraw.Draw(badge), bs, bs, badge)
    im.alpha_composite(badge, (int(w * 0.958 - bs), int(h * 0.058)))
    d.line((w * 0.042, h * 0.178, w * 0.958, h * 0.178), fill=INK, width=lw)
    # the drone pulled apart; its name is written where the small print loses it
    x0, y0, x1, y1 = w * 0.040, h * 0.215, w * 0.640, h * 0.945
    pic = Image.open(os.path.join(K.PICS, "drone_chart.png")).convert("RGBA")
    pic = pic.crop(pic.getchannel("A").point(lambda q: 255 if q > 40 else 0).getbbox())
    q = min((x1 - x0) / pic.width, (y1 - y0) / pic.height)
    pw, ph = pic.width * q, pic.height * q
    px, py = (x0 + x1 - pw) / 2, (y0 + y1 - ph) / 2
    im.alpha_composite(pic.resize((round(pw), round(ph)), Image.LANCZOS), (round(px), round(py)))
    name = Image.new("RGBA", (int(pw * 0.060), int(ph * 0.040)), (222, 212, 193, 255))
    K.text_fit(ImageDraw.Draw(name), (name.width * 0.04, 0, name.width * 0.96, name.height), "EKLİPS", "BarlowCondensed-Bold", INK, "mm")
    name = name.rotate(9, expand=True, resample=Image.BICUBIC)
    im.alpha_composite(name, (round(px + pw * 0.6525 - name.width / 2), round(py + ph * 0.3440 - name.height / 2)))
    # from the lid to the box it belongs on
    for i in range(7):
        t = 0.10 + i * 0.13
        ax, ay = px + pw * (0.415 + 0.010 * t), py + ph * (0.185 + 0.085 * t)
        d.ellipse((ax - lw, ay - lw, ax + lw, ay + lw), fill=INK)
    r = h * 0.0235
    for n, (_, _, at) in enumerate(CHART):
        for u, v in at:
            _disc(d, px + pw * u, py + ph * v, r, n + 1)
    # the list
    top, step = h * 0.215, h * 0.1235
    f1, f2 = K.font("BarlowCondensed-Bold", h * 0.052), K.font("Barlow-Medium", h * 0.0300)
    for n, (what, tip, _) in enumerate(CHART):
        y = top + n * step
        _disc(d, w * 0.664, y + h * 0.030, r * 1.12, n + 1)
        d.text((w * 0.690, y + h * 0.050), what, font=f1, fill=INK, anchor="ls")
        words, lines = tip.split(" "), [""]
        for t in words:
            longer = (lines[-1] + " " + t).strip()
            if d.textlength(longer, font=f2) > w * 0.270:
                lines.append(t)
            else:
                lines[-1] = longer
        for i, t in enumerate(lines):
            d.text((w * 0.690, y + h * (0.0835 + 0.0335 * i)), t, font=f2, fill=INK, anchor="ls")


def parts_chart(k):
    """The wall chart over the way between the two lifts: it rolls down from
    its case like a map in a school, a lamp shines on it."""
    w, h, top = 1.72, 1.13, 2.36
    k.cyl("navy", 0.062, 0.062, w + 0.10, (0, top + 0.055, 0.078), X, 32, 0.010, name="Case")
    for s in (-1, 1):
        k.lathe("orange", [(0, 0), (0.070, 0, 0.010), (0.070, 0.045, 0.012), (0, 0.045)], (s * (w / 2 + 0.040), top + 0.055, 0.078), (s, 0, 0), 32, k=3, name="Cap")
        k.rbox("slate", (0.050, 0.150, 0.020), (s * (w / 2 - 0.16), top + 0.075, 0.012), r=0.014, axis="z", bevel=0.005)
        k.tube("slate", [(s * (w / 2 - 0.16), top + 0.006, 0.018), (s * (w / 2 - 0.16), top - 0.012, 0.070), (s * (w / 2 - 0.16), top + 0.020, 0.140), (s * (w / 2 - 0.16), top + 0.075, 0.150)], 0.0085, 9, 6, name="Hook")
        k.bolt((s * (w / 2 - 0.16), top + 0.130, 0.022), Z, 0.008)
        k.bolt((s * (w / 2 - 0.16), top + 0.020, 0.022), Z, 0.008)
    # the cloth, its rod, the ring it is pulled by
    k.rbox("cloth_cream", (w, h + 0.04, 0.005), (0, top - h / 2, 0.034), r=0.004, axis="z", bevel=0.001)
    k.decal(k.sheet.draw(1560, 1025, chart_art), (w, h), (0, top - h / 2 - 0.004, 0.0366), Z, Y, "cloth_cream")
    k.cyl("wood", 0.017, 0.017, w + 0.02, (0, top - h - 0.026, 0.036), X, 20, 0.004, name="Rod")
    for s in (-1, 1):
        k.lathe("orange", [(0, 0), (0.024, 0, 0.004), (0.024, 0.026, 0.006), (0, 0.028)], (s * (w / 2 + 0.006), top - h - 0.026, 0.036), (s, 0, 0), 20, k=3)
    k.rbox("cloth_orange", (0.026, 0.080, 0.0035), (0, top - h - 0.056, 0.0545), r=0.004, axis="z", bevel=0.001)
    k.torus("brass", 0.026, 0.0045, (0, top - h - 0.114, 0.052), Z, 28, 8)
    # picture lamp on two bent arms
    y = top + 0.30
    for s in (-1, 1):
        k.cyl("brass", 0.022, 0.022, 0.012, (s * 0.30, y, 0.006), Z, 20, 0.003)
        k.tube("brass", [(s * 0.30, y, 0.008), (s * 0.30, y + 0.035, 0.11), (s * 0.30, y + 0.015, 0.25), (s * 0.30, y - 0.030, 0.300)], 0.0075, 10, 5)
    k.lathe("navy", [(0.030, -0.40), (0.048, -0.40, 0.006), (0.048, 0.40, 0.006), (0.030, 0.40)], (0, y - 0.040, 0.300), X, 28, k=2, name="Shade")
    k.rbox("glow_warm", (0.74, 0.012, 0.030), (0, y - 0.088, 0.298), r=0.005, axis="x", bevel=0.002)


def _bin_front(text):
    return lambda d, w, h, im: K.text_fit(d, (w * 0.05, h * 0.08, w * 0.95, h * 0.92), text, "BarlowCondensed-Bold", INK, "mm", like=("SÜZGEÇ",))


def parts_rack(k):
    """What the drones need, on one rack (wall piece, 2.10 m wide): a cage and
    motors below, small things in bins, batteries on the charger at hand height."""
    w, d = 2.10, 0.46
    for x in (-w / 2 + 0.03, 0.0, w / 2 - 0.03):
        for z in (0.035, d - 0.035):
            k.rbox("navy", (0.050, 1.98, 0.050), (x, 0.99, z), r=0.010, bevel=0.005)
        for y in (0.10, 0.60, 1.78):
            k.box("navy", (0.036, 0.030, d - 0.10), (x, y - 0.016, d / 2), 0.004)
    for y in (0.10, 0.60, 1.78):
        k.rbox("cream", (w + 0.02, 0.034, d), (0, y + 0.017, d / 2), r=0.020, bevel=0.007)
        k.rbox("orange", (w - 0.02, 0.014, 0.010), (0, y + 0.017, d + 0.002), r=0.004, axis="z", bevel=0.002)
    for x in (-w / 2 + 0.03, 0.0, w / 2 - 0.03):
        for z in (0.035, d - 0.035):
            k.cyl("rubber", 0.032, 0.028, 0.022, (x, 0.011, z), Y, 20, 0.004)
    # bottom shelf: a spare cage, two motors in a padded tray
    with k.at((-0.55, 0.134 + 0.272, 0.235), yaw=90), k.coarse():
        D.drone_cage(k)
    k.rbox("slate", (0.80, 0.10, 0.36), (0.53, 0.134 + 0.050, 0.235), r=0.030, bevel=0.010)
    k.rbox("cloth_orange", (0.74, 0.012, 0.30), (0.53, 0.134 + 0.100, 0.235), r=0.024, bevel=0.003, tint=0.92)
    for i, (x, roll, grill) in enumerate(((0.30, 0.0, True), (0.53, 180.0, False), (0.76, 0.0, True))):
        with k.at((x, 0.134 + 0.176, 0.215), roll=roll), k.coarse():
            D.drone_jet(k)
            if grill:
                with k.at((0, 0, 0.112)):
                    D.jet_grill(k)
    # second shelf: open bins with a word on each
    for i, (x, kind, word) in enumerate(((-0.78, "orange", "ÇENE"), (-0.28, "cream_soft", "IZGARA"), (0.28, "navy_soft", "SÜZGEÇ"), (0.78, "orange", "GÖZ"))):
        y = 0.634
        _open_bin(k, kind, x, y)
        k.rbox("cream", (0.19, 0.056, 0.006), (x, y + 0.072, 0.4185), r=0.010, axis="z", bevel=0.002)
        k.decal(k.sheet.draw(300, 84, _bin_front(word)), (0.176, 0.049), (x, y + 0.072, 0.4218), Z, Y, "cream")
    y = 0.650
    for i, (dx, z, yaw) in enumerate(((-0.10, 0.17, 12), (0.02, 0.21, -8), (0.12, 0.16, 20))):
        with k.at((-0.78 + dx, y + 0.055 + 0.03 * i, z + 0.10), yaw=yaw, pitch=16), k.coarse():
            D.jaw(k, 1 if i % 2 else -1)
    for i in range(5):
        with k.at((-0.28 + (-0.09, 0.08, -0.03, 0.10, -0.10)[i], y + 0.018 + 0.020 * i, 0.24 + (0.02, -0.03, 0.05, 0.04, -0.05)[i]), pitch=-90 + (4, -7, 6, -4, 9)[i], roll=(5, -9, 14, 0, -6)[i]), k.coarse(0.5):
            D.jet_grill(k)
    for i in range(4):
        with k.at((0.28 + (-0.10, 0.07, -0.04, 0.10)[i], y + 0.092 + 0.022 * i, 0.24 + (0.03, -0.04, -0.03, 0.05)[i]), pitch=90 + (6, -8, 10, -5)[i]), k.coarse(0.5):
            D.jet_guard(k)
    for i, (dx, z, yaw) in enumerate(((-0.10, 0.20, 160), (0.07, 0.26, 205))):
        with k.at((0.78 + dx, y + 0.012, z), yaw=yaw), k.coarse():
            D.drone_eye(k)
            if i:
                with k.at((0, 0.036, -0.060)):
                    D.eye_lens(k)
    # the charger: four nests, one of them empty
    y0 = 1.02
    k.rbox("cream", (w - 0.02, 0.46, 0.13), (0, y0 + 0.23, 0.085), r=0.050, axis="z", bevel=0.014, segs=3)
    k.rbox("navy", (w - 0.16, 0.30, 0.018), (0, y0 + 0.205, 0.152), r=0.036, axis="z", bevel=0.006)
    k.decal(k.sheet.draw(360, 78, K.stencil("PİLLER", INK)), (0.30, 0.065), (-0.80, y0 + 0.402, 0.1507), Z, Y, "cream")
    k.box("orange", (1.18, 0.010, 0.006), (0.37, y0 + 0.402, 0.151), 0.002)
    for i, x in enumerate((-0.735, -0.245, 0.245, 0.735)):
        k.rbox("slate", (0.300, 0.200, 0.022), (x, y0 + 0.205, 0.168), r=0.030, axis="z", bevel=0.006)
        k.rbox("cream_dark", (0.300, 0.030, 0.130), (x, y0 + 0.098, 0.225), r=0.012, bevel=0.006)
        if i != 2:
            with k.at((x, y0 + 0.205, 0.182)), k.coarse(0.7):
                D.drone_cell(k)
                on = (4, 4, 0, 2)[i]
                for q in range(4):
                    with k.at((-0.057 + q * 0.038, -0.026, 0.120)):
                        k.rbox("glow_green" if q < on else "screen_off", (0.030, 0.024, 0.005), (0, 0, 0.0025), r=0.005, axis="z", bevel=0.0018)
                with k.at((0, 0.0775, 0.062)):
                    D.drone_latch(k)
        else:
            k.rbox("gasket", (0.250, 0.150, 0.008), (x, y0 + 0.205, 0.180), r=0.036, axis="z", bevel=0.002)
            for cx in (-0.050, 0.0, 0.050):
                k.rbox("gold", (0.018, 0.018, 0.008), (x + cx, y0 + 0.223, 0.186), r=0.004, axis="z", bevel=0.001)
        k.lathe("glow_green" if i < 2 else "glow_yellow" if i == 3 else "screen_off", [(0.013, 0), (0.012, 0.008, 0.004), (0, 0.012)], (x + 0.112, y0 + 0.345, 0.150), Z, 18, k=3)
    k.cable([(w / 2 - 0.10, y0 + 0.02, 0.075), (w / 2 - 0.085, 0.86, 0.060), (w / 2 - 0.095, 0.40, 0.055), (w / 2 - 0.080, 0.16, 0.040)], 0.010, "cloth_orange")
    # top shelf: cowls, a coil of cable, a box
    y = 1.814
    for x, roll in ((-0.86, 0), (-0.66, 45)):
        with k.at((x, y + 0.104, 0.23), roll=roll), k.coarse(0.6):
            D.jet_strong(k)
    for i in range(4):
        k.torus("cloth_orange", 0.118 - 0.004 * (i % 2), 0.012, (-0.22, y + 0.014 + i * 0.021, 0.23), Y, 40, 8)
    k.rbox("kraft", (0.52, 0.24, 0.32), (0.34, y + 0.120, 0.225), r=0.010, bevel=0.006)
    k.box("cream_dark", (0.060, 0.244, 0.324), (0.34, y + 0.120, 0.225), 0.002)
    for sx in (-1, 1):
        k.decal(k.sheet.draw(300, 96, K.stencil(("YEDEK", "GÖVDE")[(sx + 1) // 2], INK, like=("GÖVDE",))), (0.17, 0.054), (0.34 + sx * 0.142, y + 0.125, 0.3857), Z, Y, "kraft")
    k.rbox("navy_soft", (0.30, 0.16, 0.28), (0.82, y + 0.080, 0.23), r=0.030, bevel=0.010)
    k.rbox("orange", (0.31, 0.030, 0.29), (0.82, y + 0.150, 0.23), r=0.030, bevel=0.008)
    k.handle("charcoal", (0.76, y + 0.164, 0.23), (0.88, y + 0.164, 0.23), (0, 0.034, 0), 0.008)


def _open_bin(k, kind, x, y):
    """A bin with a low front; the things in it can be seen."""
    w, h, d, z = 0.42, 0.17, 0.34, 0.245
    t = 0.012
    k.rbox(kind, (w, t, d), (x, y + t / 2, z), r=0.020, bevel=0.004)
    k.rbox(kind, (w, h, t), (x, y + h / 2, z - d / 2 + t / 2), r=0.016, axis="z", bevel=0.004)
    k.rbox(kind, (w, h * 0.70, t), (x, y + h * 0.35, z + d / 2 - t / 2), r=0.016, axis="z", bevel=0.004)
    for s in (-1, 1):
        k.prism(kind, K.fillet([(-d / 2, 0.0, 0.006), (d / 2, 0.0, 0.006), (d / 2, h * 0.70, 0.016), (d / 2 - 0.10, h, 0.030), (-d / 2, h, 0.014)]), x + s * (w / 2 - t / 2) - t / 2, x + s * (w / 2 - t / 2) + t / 2, "x", (0, y, z), 0.004, 2, name="Side")


def drone_bench(k):
    """Table for small repairs: a motor in a clamp with its grill off, a scanner
    head taken apart, an arm; behind it the board with the tools."""
    w, d, h = 1.46, 0.66, 0.90
    for sx in (-1, 1):
        k.rbox("slate", (0.06, h - 0.05, d - 0.10), (sx * (w / 2 - 0.09), (h - 0.05) / 2, d / 2), r=0.02, bevel=0.007)
    k.rbox("navy_soft", (0.46, 0.44, d - 0.12), (-0.34, 0.60, d / 2), r=0.04, bevel=0.012)
    for i in range(3):
        k.rbox("cream_soft", (0.41, 0.12, 0.02), (-0.34, 0.735 - i * 0.137, d - 0.054), r=0.015, axis="z", bevel=0.005)
        k.rbox("orange", (0.12, 0.016, 0.016), (-0.34, 0.755 - i * 0.137, d - 0.040), r=0.006, axis="z", bevel=0.003)
    k.box("slate", (w - 0.24, 0.04, 0.04), (0, 0.20, 0.12), 0.006)
    k.rbox("wood", (w, 0.05, d), (0, h - 0.025, d / 2), r=0.05, bevel=0.012, segs=3)
    k.rbox("rubber", (0.84, 0.008, 0.44), (0.06, h + 0.003, 0.37), r=0.03, bevel=0.002)
    # a motor in a padded clamp, its bell to the light; grill and dust beside it
    m = h + 0.007
    k.lathe("slate", [(0, 0), (0.075, 0, 0.006), (0.070, 0.022, 0.008), (0.026, 0.030, 0.008), (0.020, 0.075, 0.004), (0, 0.075)], (-0.16, m, 0.37), Y, 34, k=3)
    k.tube("orange", [(-0.236, m + 0.140, 0.37), (-0.234, m + 0.095, 0.37), (-0.16, m + 0.070, 0.37), (-0.086, m + 0.095, 0.37), (-0.084, m + 0.140, 0.37)], 0.011, 10, 8, name="Clamp")
    with k.at((-0.16, m + 0.150, 0.37), yaw=24, pitch=-34):
        D.drone_jet(k)
    with k.at((0.035, m + 0.005, 0.47), pitch=-90, roll=20):
        D.jet_grill(k)
    for i in range(16):
        a, r = k.rnd.uniform(0, TAU), 0.055 * k.rnd.random() ** 0.6
        q = k.rnd.uniform(0.006, 0.014)
        k.blob("dust_rock", (q, q * 0.7, q), (-0.045 + math.cos(a) * r, m + q * 0.28, 0.515 + math.sin(a) * r * 0.6), 0.8, 0.8, 10, 7, tint=k.rnd.uniform(0.8, 1.1), name="Grit")
    # a scanner head and its lens on a cloth
    k.rbox("cloth_orange", (0.30, 0.005, 0.24), (0.30, m + 0.002, 0.40), r=0.02, bevel=0.001, tint=0.95)
    with k.at((0.255, m + 0.010, 0.37), yaw=158):
        D.drone_eye(k)
    with k.at((0.385, m + 0.005, 0.455), pitch=-90):
        D.eye_lens(k)
    # an arm, stretched out
    with k.at((0.52, m + 0.019, 0.24), yaw=196):
        D.arm(k, 1)
        with k.at((0, 0, -D.FORE), yaw=32):
            D.jaw(k, 1)
    # oil can, cloth and a dish of screws
    with k.at((-0.40, h + 0.036, 0.40), yaw=-38), k.at(pitch=-52), k.at((0, -0.020, -0.030)):
        T.drone_oil(k)
    k.lathe("steel_soft", [(0, 0.002), (0.042, 0.002, 0.004), (0.052, 0.018), (0.049, 0.018), (0.039, 0.006), (0, 0.005)], (-0.53, h, 0.50), Y, 24, k=2)
    for i in range(5):
        with k.at((-0.53 + 0.020 * math.cos(i * 1.3), h + 0.010, 0.50 + 0.020 * math.sin(i * 1.3)), yaw=i * 70, pitch=80), k.coarse(0.5):
            D.drone_screw(k)
    # the board: every tool and part has its painted shadow
    k.rbox("cream", (w - 0.06, 0.62, 0.03), (0, h + 0.50, 0.016), r=0.05, axis="z", bevel=0.009)
    k.rbox("cloth_orange", (w - 0.16, 0.50, 0.010), (0, h + 0.485, 0.032), r=0.03, axis="z", bevel=0.002, tint=0.94)
    for i, (x, piece) in enumerate(((-0.50, "grill"), (-0.29, "guard"), (-0.06, "strong"))):
        k.cyl("navy", 0.094, 0.094, 0.0016, (x, h + 0.545, 0.0375), Z, 40, 0.0, name="Shadow")
        k.tube("steel_soft", [(x, h + 0.620, 0.036), (x, h + 0.620, 0.090), (x, h + 0.628, 0.096)], 0.0050, 8, 2)
        if piece == "grill":
            with k.at((x, h + 0.545, 0.048)), k.coarse(0.7):
                D.jet_grill(k)
        elif piece == "guard":
            with k.at((x, h + 0.550, 0.118 - 0.170), yaw=180), k.coarse(0.7):
                D.jet_guard(k)
        else:
            with k.at((x, h + 0.535, 0.042 + 0.078), roll=45), k.coarse(0.7):
                D.jet_strong(k)
    for i, (x, tool) in enumerate(((0.19, T.drone_driver), (0.31, T.drone_brush))):
        k.tube("steel_soft", [(x, h + 0.700, 0.036), (x, h + 0.700, 0.062)], 0.0045, 8, 1, smooth=False)
        with k.at((x, h + 0.545, 0.062)):
            tool(k)
    # lower row: two jaws, a ring of thin cable, a roll of tape
    y = h + 0.375
    for x, side in ((-0.52, 1), (-0.42, -1)):
        k.tube("steel_soft", [(x, y + 0.012, 0.036), (x, y + 0.012, 0.074), (x, y + 0.020, 0.080)], 0.0045, 8, 2)
        with k.at((x, y, 0.058), pitch=-90), k.coarse(0.7):
            D.jaw(k, side)
    k.tube("steel_soft", [(-0.18, y + 0.030, 0.036), (-0.18, y + 0.030, 0.082), (-0.18, y + 0.038, 0.088)], 0.0045, 8, 2)
    for i in range(3):
        k.torus("cloth_orange" if i != 1 else "navy", 0.066 - 0.003 * i, 0.0052, (-0.18, y - 0.030 + 0.003 * i, 0.047 + i * 0.0104), Z, 34, 7)
    k.tube("steel_soft", [(0.06, y + 0.010, 0.036), (0.06, y + 0.010, 0.092), (0.06, y + 0.018, 0.098)], 0.0045, 8, 2)
    k.lathe("cream_dark", [(0.024, -0.017), (0.048, -0.017, 0.002), (0.048, 0.017, 0.002), (0.024, 0.017), (0.024, -0.017)], (0.06, y - 0.010, 0.058), Z, 32, k=2)
    k.decal(k.sheet.draw(300, 200, K.note("Fırçayı işin", "bitince yerine as.")), (0.180, 0.120), (0.525, h + 0.600, 0.0378), Z, (0.04, 1, 0), "cloth_orange")
    k.decal(k.sheet.draw(300, 40, K.stencil("ONARIM", INK)), (0.26, 0.035), (-0.02, h + 0.774, 0.0315), Z, Y, "cream")


# --- the dome ----------------------------------------------------------------------------------------------------

def telescope(k):
    """Big telescope on a pier: cream tube, brass rings, two hand wheels."""
    k.lathe("navy", [(0, 0), (0.40, 0, 0.012), (0.40, 0.06, 0.018), (0, 0.06)], (0, 0, 0), Y, 56, k=4)
    k.lathe("cream", [(0, 0.06), (0.30, 0.06, 0.02), (0.17, 0.16, 0.06), (0.125, 0.55, 0.06), (0.135, 0.90, 0.02), (0.16, 0.93, 0.01), (0.16, 0.98, 0.01), (0, 0.98)], (0, 0, 0), Y, 48, name="Pier", k=6)
    k.torus("orange", 0.300, 0.012, (0, 0.072, 0), Y, 56, 8)
    for i in range(6):
        a = TAU * i / 6
        k.bolt((math.cos(a) * 0.35, 0.060, math.sin(a) * 0.35), Y, 0.016, 0.012)
    # fork
    k.lathe("slate", [(0, 0), (0.19, 0, 0.01), (0.18, 0.06, 0.015), (0, 0.06)], (0, 0.98, 0), Y, 44, k=3)
    piv = Vector((0, 1.40, 0))
    for sx in (-1, 1):
        k.prism("slate", K.fillet([(-0.13, 1.02, 0.02), (0.13, 1.02, 0.02), (0.075, 1.40, 0.06), (0.06, 1.47, 0.05), (-0.06, 1.47, 0.05), (-0.075, 1.40, 0.06)]), sx * 0.205 - 0.022, sx * 0.205 + 0.022, "x", (0, 0, 0), 0.010, 3, name="Fork")
        k.lathe("brass", [(0, 0), (0.060, 0, 0.004), (0.055, 0.022, 0.008), (0, 0.026)], tuple(piv + Vector((sx * 0.227, 0, 0))), (sx, 0, 0), 32, k=3)
    k.torus("orange", 0.085, 0.011, (0.285, 1.40, 0), X, 34, 8)
    for i in range(3):
        a = TAU * i / 3
        k.tube("orange", [(0.283, 1.40, 0), (0.285, 1.40 + math.sin(a) * 0.082, math.cos(a) * 0.082)], 0.006, 7, 1, smooth=False)
    k.cyl("brass", 0.014, 0.014, 0.05, (0.262, 1.40, 0), X, 16, 0.003)
    # tube, looking up and out (toward -z)
    ax = Vector((0, math.sin(math.radians(52)), -math.cos(math.radians(52))))
    at = lambda t: tuple(piv + ax * t)  # noqa: E731
    k.lathe("cream", [(0.0, -0.62), (0.115, -0.62, 0.01), (0.135, -0.56, 0.02), (0.135, 0.20, 0.01), (0.165, 0.26, 0.02), (0.165, 0.92, 0.004), (0.150, 0.92), (0.150, 0.30), (0.0, 0.29)], tuple(piv), tuple(ax), 56, name="Tube", k=4)
    for t, r in ((-0.54, 0.136), (-0.10, 0.137), (0.10, 0.137), (0.285, 0.166), (0.60, 0.166), (0.905, 0.167)):
        k.torus("brass", r, 0.008, at(t), tuple(ax), 56, 8)
    k.lathe("slate", [(0.138, -0.13), (0.158, -0.13, 0.008), (0.158, 0.13, 0.008), (0.138, 0.13)], tuple(piv), tuple(ax), 56, name="Saddle", k=3)
    k.lathe("tint_glass", [(0, 0.34), (0.148, 0.33)], tuple(piv), tuple(ax), 40, k=1, tint=0.7)
    # eyepiece with a bend, finder, counterweight
    up = Vector((0, ax.z, -ax.y)) * -1.0
    e0 = piv + ax * -0.62
    k.tube("charcoal", [tuple(e0), tuple(e0 - ax * 0.08), tuple(e0 - ax * 0.13 + up * 0.03), tuple(e0 - ax * 0.14 + up * 0.12)], 0.036, 16, 7, name="Focus")
    k.lathe("rubber", [(0.030, 0), (0.046, 0.03, 0.01), (0.040, 0.045, 0.006), (0.026, 0.040)], tuple(e0 - ax * 0.14 + up * 0.115), tuple(up), 24, k=3)
    for sx in (-1, 1):
        k.cyl("brass", 0.024, 0.024, 0.018, tuple(e0 - ax * 0.055 + Vector((sx * 0.052, 0, 0))), X, 22, 0.004)
    f0 = piv + up * 0.205 - ax * 0.10
    k.lathe("slate", [(0, -0.17), (0.020, -0.17, 0.003), (0.024, 0.0, 0.003), (0.030, 0.15, 0.004), (0.024, 0.15), (0, 0.13)], tuple(f0), tuple(ax), 24, k=2)
    for t in (-0.09, 0.07):
        k.tube("brass", [tuple(f0 + ax * t), tuple(f0 + ax * t - up * 0.075)], 0.007, 8, 1, smooth=False)
    k.decal(k.sheet.draw(300, 60, K.stencil("UZAĞI GÖRÜR", INK)), (0.30, 0.060), tuple(piv + ax * 0.45 + up * 0.1652), tuple(up), tuple(ax.cross(up)), "cream")


def chart_table(k):
    """Round table with the lit map of the belt; three brass markers on it."""
    r, h = 0.66, 0.90
    k.lathe("navy", [(0, 0), (0.42, 0, 0.012), (0.40, 0.06, 0.02), (0, 0.065)], (0, 0, 0), Y, 56, k=4)
    k.lathe("cream", [(0, 0.06), (0.30, 0.06, 0.03), (0.15, 0.24, 0.08), (0.15, 0.56, 0.08), (0.44, 0.78, 0.06), (0.62, 0.82, 0.02), (0.62, 0.84), (0, 0.84)], (0, 0, 0), Y, 64, name="Foot", k=6)
    k.lathe("wood", [(0.52, h - 0.055), (r, h - 0.055, 0.012), (r, h, 0.014), (0.575, h, 0.006), (0.565, h - 0.018), (0.0, h - 0.018)], (0, 0, 0), Y, 72, name="Rim", k=4)
    k.torus("brass", 0.572, 0.007, (0, h - 0.002, 0), Y, 72, 8)
    k.decal(k.sheet.draw(900, 900, _belt_art), (1.13, 1.13), (0, h - 0.0172, 0), Y, (0, 0, -1), "screen", r=0.5649, k=18)
    for i, (x, z, kind) in enumerate(((0.40, -0.17, "brass"), (-0.31, -0.29, "orange"), (0.20, 0.38, "alien_violet"))):
        k.lathe(kind, [(0, 0), (0.026, 0, 0.003), (0.020, 0.012, 0.004), (0.006, 0.022, 0.004), (0.005, 0.060), (0.014, 0.070, 0.006), (0, 0.082)], (x, h - 0.0165, z), Y, 22, k=3)
    for i in range(3):
        a = math.radians(60 + i * 28)
        P.button(k, (math.cos(a) * 0.617, h, math.sin(a) * 0.617), Y, 0.016, ("orange", "glow_cyan", "cream")[i], 0.010)
    k.torus("orange", 0.302, 0.010, (0, 0.070, 0), Y, 56, 8)


BELT = {"Kehribar\nKıyı": (315, "#d9a05c"), "Mavi\nSayfalar": (45, "#7fb0d8"), "Demir\nBoğaz": (135, "#c17c6a"), "Gri\nAkıntı": (225, "#aab6c5")}


def _belt_art(d, w, h, im):
    """The belt seen from above, as DriftScreen draws it: four stretches with
    their names, a printed scale, Zuva in the middle with its open side."""
    c, r = w / 2, w / 2
    d.rectangle((0, 0, w, h), fill="#263042")
    rnd = random.Random(9)
    for i in range(300):
        x, y, q = rnd.uniform(0, w), rnd.uniform(0, h), rnd.choice((1, 1, 2)) * w / 1800
        d.ellipse((x - q, y - q, x + q, y + q), fill=rnd.choice(("#55627a", "#7c89a0", "#46536a")))
    d.ellipse((c - r * 0.955, c - r * 0.955, c + r * 0.955, c + r * 0.955), outline="#8d9bb2", width=int(w * 0.003))
    for i in range(72):
        a = TAU * i / 72
        r1 = 0.975 if i % 6 else 0.99
        d.line((c + math.cos(a) * r * 0.955, c + math.sin(a) * r * 0.955, c + math.cos(a) * r * r1, c + math.sin(a) * r * r1), fill="#8d9bb2", width=int(w * 0.003))
    for name, (turn, col) in BELT.items():
        tint = tuple(int(col[i:i + 2], 16) for i in (1, 3, 5))
        band = [(0.92, turn - 41 + i * 82 / 24) for i in range(25)] + [(0.60, turn + 41 - i * 82 / 24) for i in range(25)]
        pts = [(c + math.cos(math.radians(a)) * r * q, c + math.sin(math.radians(a)) * r * q) for q, a in band]
        d.polygon(pts, fill=tuple(int(0.16 * t + 0.84 * g) for t, g in zip(tint, (38, 48, 66))))
        d.line(pts + pts[:1], fill=tuple(int(0.55 * t + 0.45 * g) for t, g in zip(tint, (38, 48, 66))), width=int(w * 0.0025), joint="curve")
        for _ in range(230):
            a = math.radians(turn + max(-39.5, min(39.5, rnd.gauss(0, 19))))
            q = rnd.uniform(0.625, 0.895)
            s = (1.6 + 6.2 * rnd.random() ** 3) * w / 1100
            k = rnd.uniform(0.72, 1.0)
            x, y = c + math.cos(a) * r * q, c + math.sin(a) * r * q
            d.ellipse((x - s, y - s, x + s, y + s), fill=tuple(int(t * k) for t in tint))
        x, y = c + math.cos(math.radians(turn)) * r * 0.435, c + math.sin(math.radians(turn)) * r * 0.435
        d.multiline_text((x, y), name, font=K.font("BarlowCondensed-Bold", w * 0.036), fill="#e4dccb", anchor="mm", align="center", spacing=w * 0.004)
    _zuva(im, c, c, r * 0.17)
    d.text((c, c + r * 0.235), "Zuva", font=K.font("BarlowCondensed-Bold", w * 0.036), fill="#e4dccb", anchor="mm")


def _zuva(im, cx, cy, r):
    """The planet as the windows show it: green sea and land, and the open side
    with its layers round a violet heart."""
    ball = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ball)
    d.rectangle((cx - r, cy - r, cx + r, cy + r), fill="#4f908c")
    rnd = random.Random(5)
    for x, y, s in ((-0.62, -0.42, 0.30), (-0.30, -0.80, 0.26), (-0.82, 0.18, 0.24), (-0.42, 0.62, 0.32), (0.05, 0.92, 0.22)):
        pts = [(cx + r * (x + s * (1 + rnd.uniform(-0.3, 0.3)) * math.cos(TAU * i / 11)), cy + r * (y + s * (0.8 + rnd.uniform(-0.25, 0.25)) * math.sin(TAU * i / 11))) for i in range(11)]
        d.polygon(pts, fill="#8aa468")
    ox, oy = cx + r * 0.62, cy + r * 0.10
    for q, col in ((1.00, "#e9d9b4"), (0.90, "#c4673a"), (0.76, "#3b2b30"), (0.69, "#dd9a5c"), (0.56, "#7a3f35"), (0.44, "#4a3a63"), (0.33, "#8a6cb4"), (0.18, "#d9c8f2")):
        pts = [(ox + r * q * (1 + 0.035 * math.sin(7 * a + q * 9) + 0.02 * math.sin(13 * a)) * math.cos(a), oy + r * q * (1 + 0.035 * math.sin(6 * a + q * 5)) * math.sin(a)) for a in [TAU * i / 80 for i in range(80)]]
        d.polygon(pts, fill=col)
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    im.paste(ball, (0, 0), mask)
    d = ImageDraw.Draw(im)
    for x, y, s in ((1.14, -0.30, 0.055), (1.22, 0.05, 0.075), (1.10, 0.36, 0.05), (1.36, -0.12, 0.04), (1.33, 0.27, 0.045), (1.02, 0.62, 0.035)):
        d.regular_polygon((cx + r * x, cy + r * y, r * s), 6, rotation=int(x * 100), fill="#c4673a" if s > 0.05 else "#e9d9b4")


def recliner(k):
    """Low chair to lie back in and look up."""
    prof = [(-0.86, 0.60), (-0.56, 0.40), (-0.24, 0.30), (0.05, 0.36), (0.32, 0.44), (0.58, 0.36), (0.80, 0.24)]
    path = K.smooth_path([(0, y, z) for z, y in prof], 6)

    def sheet(kind, half, t0, t1, off, name, puff=0.0):
        bm = bmesh.new()
        n = len(path)
        rows = []
        for i in range(n):
            a = Vector(path[min(i + 1, n - 1)]) - Vector(path[max(i - 1, 0)])
            nrm = Vector((0, a.z, -a.y)).normalized()
            if nrm.y < 0:
                nrm = -nrm
            q = i / (n - 1)
            wd = half * (1 - 0.18 * abs(2 * q - 1) ** 6)
            seam = puff * (0.5 + 0.5 * abs(math.sin(q * math.pi * 6)))
            rows.append([bm.verts.new(Vector(path[i]) + nrm * (off + (t1 + seam * (1 - (x / wd) ** 4)) * s + t0 * (1 - s)) + Vector((x, 0, 0))) for s in (1, 0) for x in ([wd * (-1 + 2 * u / 10) for u in range(11)] if s else [wd * (1 - 2 * u / 10) for u in range(11)])])
        for a, b in zip(rows, rows[1:]):
            m = len(a)
            for j in range(m):
                bm.faces.new((a[j], a[(j + 1) % m], b[(j + 1) % m], b[j]))
        bm.faces.new(rows[0])
        bm.faces.new(list(reversed(rows[-1])))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return k.add(bm, kind, name, 0.008, 2)
    sheet("cream", 0.33, -0.030, 0.0, 0.0, "Shell")
    sheet("cloth_navy", 0.295, 0.0, 0.040, 0.0, "Cushion", 0.026)
    k.blob("cloth_orange", (0.40, 0.10, 0.17), (0, 0.655, -0.76), 0.6, 0.45, 28, 14, rot=rx(34), name="Pillow")
    for sx in (-1, 1):
        k.tube("wood", [(sx * 0.27, 0.014, -0.52), (sx * 0.27, 0.030, 0.0), (sx * 0.27, 0.014, 0.56)], 0.017, 12, 6, name="Skid")
        for z, y in ((-0.38, 0.30), (0.34, 0.40)):
            k.tube("wood", [(sx * 0.27, 0.024, z * 0.9), (sx * 0.27, y, z)], 0.014, 10, 1, smooth=False)
    # folded blanket at the feet
    for i, kind in enumerate(("cloth_rose", "cloth_cream", "cloth_teal")):
        k.blob(kind, (0.50, 0.035, 0.20), (0.0, 0.385 + i * 0.026, 0.55), 0.35, 0.3, 26, 8, rot=rx(20), name="Blanket")


def star_globe(k):
    """Dark globe of the sky in a brass ring, on three legs."""
    y, r = 0.80, 0.235
    for i in range(3):
        a = TAU * i / 3 + 0.4
        k.tube("wood", [(math.cos(a) * 0.05, 0.40, math.sin(a) * 0.05), (math.cos(a) * 0.16, 0.24, math.sin(a) * 0.16), (math.cos(a) * 0.27, 0.012, math.sin(a) * 0.27)], 0.016, 11, 7, rfn=lambda t: 1.2 - 0.35 * t)
    k.lathe("wood_dark", [(0, 0.36), (0.055, 0.37, 0.012), (0.065, 0.42, 0.012), (0.028, 0.47, 0.02), (0.022, 0.53), (0, 0.53)], (0, 0, 0), Y, 30, k=4)
    k.torus("brass", r + 0.035, 0.010, (0, y, 0), Z, 56, 9)
    k.lathe("wood", [(r + 0.018, -0.012, 0.004), (r + 0.095, -0.012, 0.006), (r + 0.095, 0.012, 0.006), (r + 0.018, 0.012, 0.004), (r + 0.018, -0.012)], (0, y, 0), Y, 56, k=2)
    k.lathe("navy", [(r * math.sin(math.pi * i / 24), -r * math.cos(math.pi * i / 24)) for i in range(25)], (0, y, 0), (0.38, 1, 0), 48, k=1, name="Globe", tint=0.85)
    rnd = random.Random(4)
    for i in range(90):
        v = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
        s = 0.0032 + 0.0035 * rnd.random() ** 3
        k.cyl("glow_yellow" if i % 5 else "glow_cyan", s, s * 0.8, 0.0016, tuple(Vector((0, y, 0)) + v * (r + 0.0008)), tuple(v), 7, 0.0, name="Bolt")
    for sy in (-1, 1):
        p = Vector((0, y, 0)) + Vector((0.38, 1, 0)).normalized() * sy * (r + 0.018)
        k.blob("brass", (0.030, 0.030, 0.030), tuple(p), seg=14, rings=9)


# --- what fills the walls and floors ----------------------------------------------------------------

def _brackets(k, xs, y, depth):
    for x in xs:
        k.rbox("orange", (0.030, 0.035, depth - 0.04), (x, y - 0.030, (depth - 0.04) / 2 + 0.004), r=0.008, axis="z", bevel=0.005)
        k.prism("orange", [(0.0, 0.0), (-0.030, 0.0), (-depth * 0.70, 0.155), (-depth * 0.70, 0.17), (0.0, 0.17)], x - 0.009, x + 0.009, "x", (0, y - 0.205, 0.004), 0.003)
        k.rbox("orange", (0.045, 0.24, 0.010), (x, y - 0.12, 0.006), r=0.012, axis="z", bevel=0.003)
        k.bolt((x, y - 0.20, 0.011), Z, 0.008)


ARCHIVE = ("KAYIT 1", "KAYIT 2", "YEDEK")


def _archive_box(k, x, y, w, h, d, kind, label, lid="cream", z=0.17):
    k.rbox(kind, (w, h, d), (x, y + h / 2, z), r=0.018, bevel=0.008)
    k.rbox(lid, (w + 0.012, h * 0.26, d + 0.012), (x, y + h * 0.88, z), r=0.022, bevel=0.007)
    k.rbox("cream", (w * 0.62, h * 0.30, 0.006), (x, y + h * 0.40, z + d / 2 + 0.001), r=0.008, axis="z", bevel=0.002)
    k.decal(k.sheet.draw(200, 76, K.stencil(label, INK, like=ARCHIVE)), (w * 0.56, h * 0.25), (x, y + h * 0.40, z + d / 2 + 0.0045), Z, Y, "cream")


def high_shelf_a(k):
    """High shelf of the working rooms: archive boxes, tins, a coil, a helmet."""
    w, y, d = 1.92, 2.34, 0.34
    _brackets(k, (-0.80, 0.0, 0.80), y, d)
    k.rbox("wood", (w, 0.030, d), (0, y, d / 2 + 0.002), r=0.012, bevel=0.007)
    t = y + 0.016
    _archive_box(k, -0.76, t, 0.32, 0.22, 0.26, "navy_soft", "KAYIT 1")
    _archive_box(k, -0.40, t, 0.32, 0.22, 0.26, "orange_soft", "KAYIT 2")
    _archive_box(k, -0.66, t + 0.236, 0.30, 0.17, 0.25, "cream", "YEDEK", "navy_soft")
    for i, (kind, h) in enumerate((("powder_teal", 0.15), ("cream", 0.19), ("orange", 0.13))):
        x = -0.13 + i * 0.125
        k.lathe(kind, [(0, 0), (0.052, 0, 0.006), (0.052, h, 0.006), (0.040, h + 0.012, 0.004), (0, h + 0.012)], (x, t, 0.15 + 0.03 * (i % 2)), Y, 26, k=3)
        k.lathe("steel_soft", [(0.030, h + 0.010), (0.030, h + 0.026, 0.004), (0, h + 0.026)], (x, t, 0.15 + 0.03 * (i % 2)), Y, 20, k=2)
    k.coil("cloth_orange", (0.44, t + 0.030, 0.17), 0.115, 0.014, 4, Y, 1.05, 22)
    k.coil("cloth_cream", (0.44, t + 0.120, 0.17), 0.090, 0.011, 3, Y, 1.05, 20)
    P.helmet(k, (0.77, t + 0.150, 0.17), 0.145)


def high_shelf_b(k):
    """High shelf of the living rooms: books, rolled charts, a trailing plant, a little rocket."""
    w, y, d = 1.92, 2.34, 0.30
    _brackets(k, (-0.80, 0.0, 0.80), y, d)
    k.rbox("wood", (w, 0.030, d), (0, y, d / 2 + 0.002), r=0.012, bevel=0.007)
    t = y + 0.016
    rnd = random.Random(21)
    x = -0.88
    for i in range(11):
        bw, bh = rnd.uniform(0.026, 0.046), rnd.uniform(0.17, 0.25)
        kind = ("cloth_navy", "cloth_orange", "cloth_cream", "cloth_teal", "cloth_green")[i * 2 % 5]
        lean = 13 if i == 10 else 0
        with k.at((x + bw / 2 + (0.022 if lean else 0), t, 0.15), roll=lean):
            k.rbox(kind, (bw, bh, 0.17), (0, bh / 2, 0), r=0.006, bevel=0.004)
            k.box("paper", (bw * 0.72, bh * 0.96, 0.006), (0, bh / 2, -0.084), 0.001)
            if i % 2 == 0:
                k.box("cream", (bw * 1.01, bh * 0.05, 0.172), (0, bh * 0.76, 0), 0.0)
        x += bw + 0.002
    for i in range(3):
        k.rbox(("cloth_orange", "cloth_navy", "cloth_cream")[i], (0.25 - 0.02 * i, 0.034, 0.18), (-0.27, t + 0.017 + 0.035 * i, 0.15), r=0.006, bevel=0.005)
    # a little rocket on a stand
    k.lathe("brass", [(0, 0), (0.045, 0, 0.004), (0.043, 0.010, 0.004), (0.006, 0.016, 0.004), (0.005, 0.06), (0, 0.06)], (-0.27, t + 0.106, 0.15), Y, 24, k=3)
    k.lathe("cream", [(0.022, 0.055), (0.036, 0.085, 0.02), (0.038, 0.15, 0.03), (0.024, 0.215, 0.03), (0.0, 0.255)], (-0.27, t + 0.106, 0.15), Y, 26, k=5)
    for i in range(3):
        a = TAU * i / 3 + 0.5
        k.leaf("orange", (-0.27 + math.cos(a) * 0.028, t + 0.19, 0.15 + math.sin(a) * 0.028), (math.cos(a), -0.9, math.sin(a)), 0.07, 0.032, 0.2, 3)
    # rolled charts
    for i in range(5):
        k.cyl("paper", 0.021, 0.021, 0.27, (0.06 + (i % 3) * 0.045 + (0.022 if i > 2 else 0), t + 0.022 + (0.038 if i > 2 else 0), 0.155), Z, 16, 0.002, tint=0.95 + 0.03 * (i % 3))
        k.torus("orange" if i % 2 else "navy", 0.0215, 0.0025, (0.06 + (i % 3) * 0.045 + (0.022 if i > 2 else 0), t + 0.022 + (0.038 if i > 2 else 0), 0.155), Z, 18, 6)
    # a plant that hangs over the edge
    px = 0.44
    k.lathe("terracotta", [(0, 0), (0.060, 0, 0.006), (0.082, 0.115, 0.004), (0.090, 0.115, 0.004), (0.090, 0.135, 0.004), (0.074, 0.135)], (px, t, 0.16), Y, 28, k=3)
    k.cyl("soil", 0.074, 0.074, 0.02, (px, t + 0.115, 0.16), Y, 24, 0.0)
    for i in range(13):
        a = i * 2.4
        k.leaf(("leaf", "leaf_light", "leaf_dark")[i % 3], (px, t + 0.12, 0.16), (math.cos(a), 1.3 - 0.07 * i, math.sin(a) * 0.8 + 0.2), 0.17, 0.07, 1.0, 5)
    for j in range(3):
        ln = (0.42, 0.62, 0.30)[j]
        pts = [(px - 0.05 + 0.055 * j, t + 0.13, 0.20), (px - 0.06 + 0.07 * j, t + 0.14, 0.31), (px - 0.07 + 0.075 * j, t - ln * 0.4, 0.335), (px - 0.06 + 0.08 * j, t - ln, 0.325)]
        k.tube("leaf", pts, 0.0035, 6, 6, name="Vine")
        for i in range(int(ln * 20)):
            q = i / (ln * 20)
            k.leaf(("leaf", "leaf_light")[i % 2], (px - 0.07 + 0.077 * j + 0.004 * math.sin(i), t + 0.05 - (ln + 0.03) * q, 0.332), (math.cos(i * 2.3), -0.35, 0.65 + 0.3 * math.sin(i)), 0.062, 0.038, 0.6, 4)
    # a picture of home, a small box
    with k.at((0.76, t, 0.13), pitch=-9):
        k.rbox("wood_dark", (0.27, 0.21, 0.018), (0, 0.105, 0), r=0.008, axis="z", bevel=0.005)
        k.decal(k.sheet.draw(260, 200, _home), (0.225, 0.165), (0, 0.105, 0.0098), Z, Y, "wood_dark")


def _home(d, w, h, im):
    """A small painted picture: a house under a walnut tree by the water."""
    d.rectangle((0, 0, w, h), fill="#e7c58e")
    d.ellipse((w * 0.62, h * 0.10, w * 0.80, h * 0.10 + w * 0.18), fill="#efe0c2")
    d.polygon([(0, h * 0.55), (w * 0.3, h * 0.36), (w * 0.62, h * 0.52), (w, h * 0.40), (w, h), (0, h)], fill="#6d8f8c")
    d.rectangle((0, h * 0.70, w, h), fill="#4d6f8a")
    for i in range(6):
        d.line((w * (0.08 + 0.15 * i), h * (0.78 + 0.05 * (i % 3)), w * (0.18 + 0.15 * i), h * (0.78 + 0.05 * (i % 3))), fill="#c9d8d4", width=max(2, int(h * 0.012)))
    d.polygon([(0, h * 0.62), (w * 0.58, h * 0.66), (w * 0.50, h * 0.76), (0, h * 0.80)], fill="#7d8a4e")
    d.rectangle((w * 0.30, h * 0.47, w * 0.46, h * 0.66), fill="#ede4d3")
    d.polygon([(w * 0.28, h * 0.48), (w * 0.38, h * 0.36), (w * 0.48, h * 0.48)], fill="#b85a2c")
    d.rectangle((w * 0.36, h * 0.55, w * 0.41, h * 0.66), fill="#26344a")
    d.rectangle((w * 0.135, h * 0.40, w * 0.165, h * 0.66), fill="#6a4a34")
    for x, y, r in ((0.15, 0.30, 0.13), (0.08, 0.38, 0.09), (0.23, 0.37, 0.09)):
        d.ellipse((w * (x - r), h * y - w * r * 0.7, w * (x + r), h * y + w * r * 0.7), fill="#55713f")


def wall_garden(k):
    """Upright garden: pockets on a frame, every row another kind of leaf, a drip line on top."""
    w, y0, y1 = 1.56, 0.62, 2.42
    k.rbox("cream", (w, y1 - y0, 0.035), (0, (y0 + y1) / 2, 0.020), r=0.05, axis="z", bevel=0.010, segs=3)
    k.rbox("navy_soft", (w - 0.10, y1 - y0 - 0.10, 0.012), (0, (y0 + y1) / 2, 0.041), r=0.035, axis="z", bevel=0.004)
    for sx in (-1, 1):
        for y in (y0 + 0.035, y1 - 0.035):
            k.bolt((sx * (w / 2 - 0.035), y, 0.038), Z, 0.010)
    k.tube("charcoal", [(-w / 2 + 0.06, y1 - 0.08, 0.085), (w / 2 - 0.06, y1 - 0.08, 0.085)], 0.013, 10, 1, smooth=False)
    k.tube("charcoal", [(w / 2 - 0.06, y1 - 0.08, 0.085), (w / 2 + 0.03, y1 - 0.09, 0.07), (w / 2 + 0.035, y1 - 0.5, 0.045), (w / 2 + 0.035, 0.30, 0.045)], 0.013, 10, 6)
    rnd = random.Random(8)
    rows = 5
    for j in range(rows):
        y = y0 + 0.10 + j * 0.325
        n = 5 if j % 2 == 0 else 4
        for i in range(n):
            x = (i - (n - 1) / 2) * 0.285
            k.prism("terracotta" if (i + j) % 3 else "cream", [(0.0, 0.0), (-0.085, 0.045), (-0.125, 0.150), (0.0, 0.150)], x - 0.105, x + 0.105, "x", (0, y, 0.047), 0.010, 2)
            k.box("soil", (0.185, 0.014, 0.085), (x, y + 0.146, 0.100), 0.002)
            base = (x, y + 0.145, 0.105)
            kind = (i * 3 + j * 2) % 5
            if kind == 0:                                        # grassy tuft
                for q in range(15):
                    a = q * 2.4
                    k.leaf("leaf_light", (x + 0.05 * math.cos(a), base[1], 0.105 + 0.02 * math.sin(a)), (0.55 * math.cos(a), 1.3, 0.45 * math.sin(a) + 0.35), rnd.uniform(0.13, 0.20), 0.016, 1.1, 4)
            elif kind == 1:                                      # broad leaves
                for q in range(8):
                    a = q * 2.4
                    k.leaf("leaf", (x + 0.03 * math.cos(a), base[1], 0.105), (math.cos(a), 0.75, 0.5 * math.sin(a) + 0.55), rnd.uniform(0.13, 0.17), 0.090, 1.0, 5)
            elif kind == 2:                                      # trailing down
                for q in range(9):
                    a = -1.2 + 2.4 * q / 8
                    k.leaf("leaf_dark" if q % 2 else "leaf", (x + 0.07 * a, base[1], 0.150), (0.5 * a, 0.25, 1.0), rnd.uniform(0.12, 0.17), 0.055, 2.0, 6)
            elif kind == 3:                                      # herbs
                for q in range(16):
                    a = q * 2.4
                    r = 0.055 * math.sqrt(q / 16)
                    k.leaf("leaf_light" if q % 3 else "leaf", (x + r * math.cos(a) * 1.3, base[1] + 0.03 + 0.04 * (1 - q / 16), 0.108 + r * math.sin(a) * 0.7), (math.cos(a), 0.9, math.sin(a) + 0.3), 0.075, 0.042, 0.7, 4)
            else:                                                # red leaves
                for q in range(9):
                    a = q * 2.4
                    k.leaf("cloth_rose" if q % 3 == 0 else "tomato", (x + 0.03 * math.cos(a), base[1], 0.105), (math.cos(a) * 0.9, 1.0, 0.45 * math.sin(a) + 0.4), rnd.uniform(0.11, 0.15), 0.060, 0.9, 5)
    k.decal(k.sheet.draw(200, 46, K.stencil("SALATALIK", "#5f7d4d")), (0.156, 0.036), (-0.60, y1 - 0.030, 0.0375), Z, Y, "cream")


def light_string(k):
    """Small warm lamps on a cord, pinned to the wall in three swags."""
    w, y = 2.70, 2.46
    n = 3
    for i in range(n + 1):
        x = -w / 2 + w * i / n
        k.cyl("brass", 0.010, 0.010, 0.030, (x, y, 0.015), Z, 12, 0.002)
        k.blob("brass", (0.026, 0.026, 0.016), (x, y, 0.032), seg=12, rings=8)
    pts = []
    for i in range(n):
        for j in range(8):
            t = j / 8
            pts.append((-w / 2 + w * (i + t) / n, y - 0.17 * (1 - (2 * t - 1) ** 2), 0.034))
    pts.append((w / 2, y, 0.034))
    k.tube("charcoal", pts, 0.0042, 7, 2)
    k.tube("charcoal", [(w / 2, y, 0.034), (w / 2 + 0.03, y - 0.5, 0.02), (w / 2 + 0.01, y - 1.1, 0.02)], 0.0042, 7, 6)
    for i in range(1, len(pts) - 1, 2):
        x, yy, z = pts[i]
        k.cyl("charcoal", 0.0105, 0.0085, 0.022, (x, yy - 0.012, z), Y, 12, 0.002)
        k.blob("glow_warm", (0.032, 0.046, 0.032), (x, yy - 0.045, z), seg=14, rings=10, name="Glow")


def sconce(k):
    """Small wall lamp: a round plate, a brass arm, a shade that glows below."""
    y = 1.92
    k.cyl("cream", 0.062, 0.062, 0.018, (0, y, 0.009), Z, 34, 0.005)
    k.tube("brass", [(0, y, 0.018), (0, y + 0.012, 0.075), (0, y + 0.055, 0.115), (0, y + 0.050, 0.150), (0, y + 0.010, 0.155)], 0.0075, 10, 6)
    k.lathe("orange", [(0.016, 0.030, 0.004), (0.030, 0.028, 0.006), (0.088, -0.062, 0.006), (0.082, -0.064, 0.002), (0.026, 0.018, 0.004), (0.016, 0.018), (0.016, 0.030)], (0, y, 0.155), Y, 36, k=3)
    k.blob("glow_warm", (0.062, 0.062, 0.062), (0, y - 0.028, 0.155), seg=20, rings=14, name="Glow")


def picture_wall(k):
    """Five framed pictures of the bedroom."""
    frames = [(-0.36, 1.72, 0.44, 0.56, "wood", P.poster_ship, (300, 390)), (0.10, 1.90, 0.34, 0.26, "wood_dark", _home, (300, 220)), (0.09, 1.56, 0.32, 0.36, "cream", _planet, (270, 310)),
              (0.47, 1.76, 0.30, 0.40, "wood_dark", _leafs, (240, 330)), (0.45, 1.43, 0.26, 0.20, "wood", _cat, (260, 200))]
    for i, (x, y, w, h, kind, art, px) in enumerate(frames):
        with k.at((x, y, 0.0), roll=(0.0, 0.6, -0.8, 0.0, 1.2)[i]):
            k.rbox(kind, (w, h, 0.022), (0, 0, 0.012), r=0.010, axis="z", bevel=0.006)
            k.box("paper", (w - 0.05, h - 0.05, 0.004), (0, 0, 0.0235), 0.001)
            k.decal(k.sheet.draw(px[0], px[1], art), (w - 0.09, h - 0.09), (0, 0, 0.0257), Z, Y, "paper")


def _planet(d, w, h, im):
    """A striped planet with its ring, on a night sky."""
    d.rectangle((0, 0, w, h), fill="#26344a")
    rnd = random.Random(2)
    for _ in range(46):
        x, y, r = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(0.6, 2.0) * w / 270
        d.ellipse((x - r, y - r, x + r, y + r), fill="#ede4d3")
    cx, cy, r = w * 0.5, h * 0.52, w * 0.27
    ring = (cx - r * 1.62, cy - r * 0.44, cx + r * 1.62, cy + r * 0.44)
    d.arc(ring, 180, 360, fill="#b9ab90", width=int(r * 0.13))
    ball = Image.new("RGBA", im.size, (0, 0, 0, 0))
    b = ImageDraw.Draw(ball)
    b.rectangle((cx - r, cy - r, cx + r, cy + r), fill="#c9824b")
    for y, t, col in ((-0.74, 0.20, "#e0a86a"), (-0.30, 0.13, "#b06a3c"), (0.02, 0.24, "#e7bd86"), (0.52, 0.12, "#b06a3c"), (0.80, 0.20, "#a35c33")):
        b.line([(cx - r * 1.1 + 2.2 * r * i / 24, cy + r * (y + 0.07 * (1 - ((i - 12) / 12) ** 2))) for i in range(25)], fill=col, width=int(r * t), joint="curve")
    shade = Image.new("RGBA", im.size, (0, 0, 0, 0))
    q = ImageDraw.Draw(shade)
    q.ellipse((cx - r * 1.1, cy - r * 1.1, cx + r * 1.1, cy + r * 1.1), fill=(38, 52, 74, 120))
    q.ellipse((cx - r * 1.32, cy - r * 1.25, cx + r * 0.72, cy + r * 0.95), fill=(0, 0, 0, 0))
    ball.alpha_composite(shade)
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    im.paste(ball, (0, 0), mask)
    d.arc(ring, 0, 180, fill="#ede4d3", width=int(r * 0.13))


def _leaf_pts(x, y, ang, ln, wd):
    """Outline of a leaf from its stalk (x, y), pointing along `ang`."""
    ux, uy = math.cos(ang), math.sin(ang)
    side = [(t, wd * math.sin(math.pi * t ** 0.72) * (1 - 0.25 * t)) for t in [i / 14 for i in range(15)]]
    return [(x + ux * ln * t - uy * q, y + uy * ln * t + ux * q) for t, q in side] + [(x + ux * ln * t + uy * q, y + uy * ln * t - ux * q) for t, q in reversed(side)]


def _leafs(d, w, h, im):
    """A pressed tea sprig, as in a plant book."""
    d.rectangle((0, 0, w, h), fill="#ece2cd")

    def stem(t):                                                                 # 0 at the foot, 1 at the tip
        return w * (0.47 + 0.05 * math.sin(t * 2.6)), h * (0.84 - 0.70 * t)
    d.line([stem(i / 30) for i in range(31)], fill="#55713f", width=max(3, int(w * 0.014)), joint="curve")
    for i in range(9):
        t = 0.06 + 0.105 * i
        x, y = stem(t)
        sx = -1 if i % 2 else 1
        ln = w * (0.40 - 0.026 * i)
        a = -math.pi / 2 + sx * (1.12 - 0.05 * i)
        d.polygon(_leaf_pts(x, y, a, ln, ln * 0.21), fill=("#6f8a4e", "#55713f", "#7d9a58")[i % 3])
        d.line((x, y, x + math.cos(a) * ln * 0.9, y + math.sin(a) * ln * 0.9), fill="#b9c795", width=max(2, int(w * 0.006)))
        for q in range(1, 5):                                                    # veins
            vx, vy = x + math.cos(a) * ln * q * 0.19, y + math.sin(a) * ln * q * 0.19
            for s in (-1, 1):
                d.line((vx, vy, vx + math.cos(a + s * 0.75) * ln * 0.13, vy + math.sin(a + s * 0.75) * ln * 0.13), fill="#b9c795", width=max(1, int(w * 0.004)))
    x, y = stem(1.0)
    d.polygon(_leaf_pts(x, y, -math.pi / 2 - 0.12, w * 0.17, w * 0.028), fill="#8fae66")
    K.text_fit(d, (w * 0.2, h * 0.875, w * 0.8, h * 0.955), "çay, ilk sürgün", "PatrickHand-Regular", INK)


def _smooth(pts, n=10):
    """Closed curve through the points."""
    out = []
    m = len(pts)
    for i in range(m):
        a, b, c, e = pts[i - 1], pts[i], pts[(i + 1) % m], pts[(i + 2) % m]
        for j in range(n):
            t = j / n
            out.append(tuple(0.5 * (2 * b[q] + (c[q] - a[q]) * t + (2 * a[q] - 5 * b[q] + 4 * c[q] - e[q]) * t * t + (3 * b[q] - a[q] - 3 * c[q] + e[q]) * t ** 3) for q in (0, 1)))
    return out


def _draw_cat(d, x0, y0, x1, y1, ink="#26344a", eye="#e7c25e", nose="#c96f40"):
    """A dark cat lying down with its paws tucked in, looking at us."""
    w, h = x1 - x0, y1 - y0

    def at(*q):
        return [(x0 + w * x, y0 + h * y) for x, y in q]
    d.polygon(_smooth(at((0.55, 0.36), (0.40, 0.28), (0.22, 0.37), (0.10, 0.60), (0.09, 0.84), (0.18, 0.96), (0.50, 0.97), (0.82, 0.97), (0.93, 0.92), (0.90, 0.80), (0.86, 0.62), (0.80, 0.42))), fill=ink)
    tail = _smooth(at((0.24, 0.74), (0.14, 0.79), (0.01, 0.86), (0.06, 0.985), (0.28, 1.015), (0.53, 0.985)))[10:51]
    d.line(tail, fill=ink, width=int(w * 0.055), joint="curve")
    for x, y in (tail[0], tail[-1]):                                             # round ends
        d.ellipse((x - w * 0.027, y - w * 0.027, x + w * 0.027, y + w * 0.027), fill=ink)
    d.polygon(_smooth(at((0.56, 0.42), (0.545, 0.26), (0.62, 0.16), (0.72, 0.145), (0.82, 0.16), (0.895, 0.26), (0.88, 0.42), (0.80, 0.52), (0.72, 0.54), (0.64, 0.52))), fill=ink)
    d.polygon(at((0.547, 0.27), (0.555, 0.02), (0.68, 0.15)), fill=ink)
    d.polygon(at((0.893, 0.27), (0.885, 0.02), (0.76, 0.15)), fill=ink)
    for sx in (-1, 1):
        cx, cy = x0 + w * (0.72 + sx * 0.072), y0 + h * 0.315
        d.polygon([(cx - w * 0.040, cy - sx * h * 0.012), (cx, cy - h * 0.045), (cx + w * 0.040, cy + sx * h * 0.012), (cx, cy + h * 0.036)], fill=eye)
        d.ellipse((cx - w * 0.009, cy - h * 0.036, cx + w * 0.009, cy + h * 0.030), fill=ink)
        for j in (-1, 1):
            d.line((x0 + w * (0.72 + sx * 0.05), y0 + h * (0.425 + 0.012 * j), x0 + w * (0.72 + sx * 0.23), y0 + h * (0.415 + 0.05 * j)), fill="#8d9bb2", width=max(1, int(w * 0.005)))
    d.polygon(at((0.700, 0.395), (0.740, 0.395), (0.72, 0.425)), fill=nose)


def _cat(d, w, h, im):
    """The cat at home on its rug."""
    d.rectangle((0, 0, w, h), fill="#d9b27c")
    d.rectangle((0, h * 0.74, w, h), fill="#b9714a")
    d.line((0, h * 0.80, w, h * 0.80), fill="#e4c9a0", width=max(2, int(h * 0.012)))
    _draw_cat(d, w * 0.15, h * 0.13, w * 0.87, h * 0.86)


# floor paint: flat shapes 2 mm high
FP = 0.002


def _flat(k, kind, pts, y=FP):
    """A painted patch from (x, z) corners."""
    bm = bmesh.new()
    top = [bm.verts.new((x, y, z)) for x, z in pts]
    bm.faces.new(top)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.faces[:][0].normal.y < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    k.add(bm, kind, "Paint")


def _ring(k, kind, r0, r1, a0=0.0, a1=360.0, c=(0, 0)):
    n = max(3, int(abs(a1 - a0) / 5))
    for i in range(n):
        a, b = (math.radians(a0 + (a1 - a0) * (i + q) / n) for q in (0, 1))
        _flat(k, kind, [(c[0] + r0 * math.cos(a), c[1] + r0 * math.sin(a)), (c[0] + r1 * math.cos(a), c[1] + r1 * math.sin(a)), (c[0] + r1 * math.cos(b), c[1] + r1 * math.sin(b)), (c[0] + r0 * math.cos(b), c[1] + r0 * math.sin(b))])


def _bar(k, kind, a, b, w):
    a, b = Vector(a), Vector(b)
    n = Vector((-(b - a).y, (b - a).x)).normalized() * w / 2
    _flat(k, kind, [tuple(a + n), tuple(b + n), tuple(b - n), tuple(a - n)])


def _words(k, kind, text, height, at, yaw=0.0):
    """Stencil letters lying on the floor, read from +z."""
    with k.at((at[0], FP, at[1]), yaw=yaw):
        with k.at((0, 0, 0), pitch=-90):
            P.letters(k, text, kind, height, (0, 0, -0.0005), 0.0012, 0.0)


def mark_depo(k):
    """Storage room: a hatched frame round the pallets, the room's name, lanes."""
    x, z0, z1, w = 1.42, -2.44, -1.40, 0.06
    for a, b in (((-x, z1), (x, z1)), ((-x, z0), (-x, z1)), ((x, z0), (x, z1))):
        _bar(k, "paint_orange", a, b, w)
    n = 17
    for i in range(n):
        q = -x + 0.10 + (2 * x - 0.2) * i / (n - 1)
        _flat(k, "paint_orange", [(q - 0.05, z1 + 0.06), (q + 0.01, z1 + 0.06), (q + 0.07, z1 + 0.17), (q + 0.01, z1 + 0.17)])
    _words(k, "paint_cream", "\u0130ST\u0130F", 0.24, (0, -0.83))
    for sx in (-1, 1):
        for i in range(5):
            _bar(k, "paint_cream", (sx * 2.55, -0.10 + 0.46 * i), (sx * 2.55, 0.16 + 0.46 * i), 0.05)


def mark_lab(k):
    """Laboratory: a measured ring round the reader."""
    c = (0.0, -0.42)
    _ring(k, "paint_teal", 1.10, 1.15, c=c)
    _ring(k, "paint_cream", 1.27, 1.29, c=c)
    for i in range(48):
        a = TAU * i / 48
        r = 1.36 if i % 4 else 1.44
        _bar(k, "paint_cream", (c[0] + 1.29 * math.cos(a), c[1] + 1.29 * math.sin(a)), (c[0] + r * math.cos(a), c[1] + r * math.sin(a)), 0.014 if i % 4 else 0.026)
    _words(k, "paint_cream", "SESS\u0130Z OL", 0.17, (0, 1.36))


def mark_lifts(k):
    """Drone room: a ring round each lift with its number, a lane along the
    doors. The lifts stand where scripts/station/room_sets.gd puts them."""
    for n, (x, side) in enumerate(((-1.44, 1), (1.44, -1))):
        c = (x, -0.36)
        _ring(k, "paint_cream", 0.735, 0.755, 0, 360, c)
        for i in range(4):
            a = math.radians(45 + 90 * i)
            for q in (-1, 1):
                b = a + q * 0.115
                _bar(k, "paint_orange", (c[0] + 0.80 * math.cos(b), c[1] + 0.80 * math.sin(b)), (c[0] + 0.90 * math.cos(b), c[1] + 0.90 * math.sin(b)), 0.045)
        _words(k, "paint_cream", str(n + 2), 0.30, (x + side * 1.05, -0.21))
    for i in range(9):
        x = -3.05 + 0.72 * i
        _bar(k, "paint_cream", (x, -1.98), (x + 0.36, -1.98), 0.045)


def mark_kubbe(k):
    """Dome: a compass rose with the ring of the belt round it."""
    _ring(k, "paint_cream", 1.86, 1.885)
    _ring(k, "paint_cream", 1.64, 1.655)
    for i in range(72):
        a = TAU * i / 72
        r0 = 1.655 if i % 6 == 0 else 1.76
        _bar(k, "paint_cream", (r0 * math.cos(a), r0 * math.sin(a)), (1.86 * math.cos(a), 1.86 * math.sin(a)), 0.022 if i % 6 == 0 else 0.010)
    for ring, (n, r, wd, off) in enumerate(((8, 0.98, 0.20, 22.5), (4, 1.52, 0.26, 0.0))):
        for i in range(n):
            a = math.radians(off + 360 * i / n)
            tip = (r * math.cos(a), r * math.sin(a))
            for s, kind in ((-1, "paint_cream"), (1, "paint_orange" if ring else "paint_teal")):
                b = a + s * math.pi / (4 if ring else 8)
                q = (wd * 1.25 * math.cos(b), wd * 1.25 * math.sin(b))
                _flat(k, kind, [(0, 0), tip, q] if s > 0 else [(0, 0), q, tip], FP + 0.0015 * ring)
    rnd = random.Random(9)
    for i in range(26):
        a, r = rnd.uniform(0, TAU), rnd.uniform(1.0, 1.58)
        s = rnd.uniform(0.010, 0.026)
        x, z = r * math.cos(a), r * math.sin(a)
        _flat(k, "paint_cream", [(x, z - s * 1.8), (x + s * 0.5, z - s * 0.5), (x + s * 1.8, z), (x + s * 0.5, z + s * 0.5), (x, z + s * 1.8), (x - s * 0.5, z + s * 0.5), (x - s * 1.8, z), (x - s * 0.5, z - s * 0.5)])


def duckboard(k):
    """Slatted walkway of the greenhouse, 1.60 x 0.62."""
    for sz in (-1, 0, 1):
        k.box("wood_dark", (1.58, 0.022, 0.05), (0, 0.011, sz * 0.24), 0.004)
    for i in range(13):
        k.rbox("wood", (0.092, 0.020, 0.62), (-0.744 + i * 0.124, 0.031, 0), r=0.008, bevel=0.005, tint=0.94 + 0.03 * (i * 7 % 5))


def pipe_wall(k):
    """Pipes along the top of a wall with a valve and a gauge, 2.88 long."""
    w, y = 2.88, 2.62
    for i, (kind, r, dy) in enumerate((("cream", 0.050, 0.0), ("orange", 0.030, -0.125), ("steel_mid", 0.022, -0.205))):
        k.tube(kind, [(-w / 2, y + dy, 0.085), (w / 2, y + dy, 0.085)], r, 18 if i == 0 else 14, 1, smooth=False)
        for x in (-1.44 + 0.02, -0.48, 0.48, 1.42):
            k.torus(kind if i else "cream_dark", r + 0.004, 0.007, (x, y + dy, 0.085), X, 24, 8)
    for x in (-0.98, 0.0, 0.98):
        k.rbox("navy", (0.055, 0.34, 0.020), (x, y - 0.090, 0.012), r=0.018, axis="z", bevel=0.005)
        for dy, r in ((0.0, 0.050), (-0.125, 0.030), (-0.205, 0.022)):
            k.torus("navy", r + 0.008, 0.009, (x, y + dy, 0.085), X, 24, 7)
        k.bolt((x, y + 0.060, 0.022), Z, 0.008)
        k.bolt((x, y - 0.240, 0.022), Z, 0.008)
    # valve on the orange pipe, gauge on the big one
    k.cyl("brass", 0.036, 0.036, 0.075, (-0.52, y - 0.125, 0.085), X, 20, 0.006)
    k.tube("brass", [(-0.52, y - 0.125, 0.10), (-0.52, y - 0.125, 0.165)], 0.009, 10, 1, smooth=False)
    k.torus("orange", 0.048, 0.007, (-0.52, y - 0.125, 0.165), Z, 28, 8)
    for i in range(3):
        a = TAU * i / 3
        k.tube("orange", [(-0.52, y - 0.125, 0.165), (-0.52 + 0.046 * math.cos(a), y - 0.125 + 0.046 * math.sin(a), 0.165)], 0.0045, 7, 1, smooth=False)
    k.cyl("steel_mid", 0.012, 0.012, 0.05, (0.50, y, 0.150), Z, 12, 0.002)
    k.cyl("cream_soft", 0.055, 0.055, 0.026, (0.50, y, 0.178), Z, 32, 0.006)
    k.torus("brass", 0.054, 0.005, (0.50, y, 0.190), Z, 32, 7)
    k.decal(k.sheet.draw(110, 110, K.gauge(0.44, INK)), (0.090, 0.090), (0.50, y, 0.1918), Z, Y, "cream", r=0.0448)


KITS = {
    "props_dock": ({"RoomDoor": room_door, "RoomLeaf": room_leaf, "Collar": collar, "DockBlank": dock_blank, "Dome": dome,
                    **{"Sign_" + r: sign(r) for r in SIGNS}}, 2048,
                   dict(density={"Dome": 0.8, "Collar": 0.8, **{"Sign_" + r: 1.5 for r in SIGNS}}, edge_r=0.005)),
    "props_living": ({"StoneRack": stone_rack, "StackCrate": stack_crate, "HandTruck": hand_truck, "TagDesk": tag_desk,
                      "Bunk": bunk, "Wardrobe": wardrobe, "WriteDesk": write_desk}, 2048,
                     dict(density={"TagDesk": 1.35, "WriteDesk": 1.35, "StackCrate": 1.2}, edge_r=0.005)),
    "props_growing": ({"PlantBed": plant_bed, "WaterTank": water_tank, "DryRack": dry_rack, "GrowLamp": grow_lamp,
                       "CrystalReader": crystal_reader, "LabBench": lab_bench, "GlassCabinet": glass_cabinet, "FindCabinet": find_cabinet}, 2048,
                      dict(density={"CrystalReader": 1.35, "LabBench": 1.25, "GlassCabinet": 1.2, "FindCabinet": 1.2}, edge_r=0.004)),
    "props_flying": ({"Telescope": telescope, "ChartTable": chart_table, "Recliner": recliner, "StarGlobe": star_globe}, 2048,
                     dict(density={"ChartTable": 1.35, "StarGlobe": 1.3}, edge_r=0.005)),
    "props_drones": ({"PartsChart": parts_chart, "PartsRack": parts_rack, "DroneBench": drone_bench, "MarkLifts": mark_lifts}, 2048,
                     dict(density={"PartsRack": 1.1, "DroneBench": 1.1, "MarkLifts": 0.45}, edge_r=0.004)),
    "props_dress": ({"HighShelfA": high_shelf_a, "HighShelfB": high_shelf_b, "WallGarden": wall_garden, "LightString": light_string, "Sconce": sconce,
                     "PictureWall": picture_wall, "PipeWall": pipe_wall, "Duckboard": duckboard,
                     "MarkDepo": mark_depo, "MarkLab": mark_lab, "MarkKubbe": mark_kubbe}, 2048,
                    dict(density={"MarkDepo": 0.5, "MarkLab": 0.5, "MarkKubbe": 0.5, "PictureWall": 1.3, "LightString": 1.2, "Sconce": 1.4}, edge_r=0.005)),
}


if __name__ == "__main__":
    P.KITS.clear()
    P.KITS.update(KITS)
    P.main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
