"""Sounds of the game, built from recordings (metal, wood, stone, skin) and a
little shaped noise for paper and air. Usage: sfx.py <assets/audio> [group ...]
groups: ui bench fine room gifts drone jets film voice"""
import os
import re
import subprocess
import sys

import numpy as np
import soundfile as sf
from scipy import ndimage, signal

import engine as E
from engine import SR, SAMPLES, hall, hz

V1 = "vsco/VSCO 1 Percussion/"
M1 = "vsco/Miscellania Raw/Misc 1/"
PC = "vsco/Percussion/"
MET = V1 + "varMetal/various/"
WOOD = V1 + "varWood/"
SKIN = V1 + "drums/other/ethnic/giant/hand/"
GONG = V1 + "varMetal/Gong/"


def rng(seed):
    return np.random.default_rng(seed)


def fade(x, a=0.002, b=0.03):
    x = x.copy()
    i, j = max(1, int(a * SR)), max(1, int(b * SR))
    i, j = min(i, len(x)), min(j, len(x))
    x[:i] *= np.linspace(0, 1, i)[:, None]
    x[-j:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, j)))[:, None]
    return x


def cut(x, lo=None, hi=None, order=2):
    if lo:
        x = signal.sosfilt(signal.butter(order, lo / (SR / 2), btype="high", output="sos"), x, axis=0)
    if hi:
        x = signal.sosfilt(signal.butter(order, min(0.98, hi / (SR / 2)), output="sos"), x, axis=0)
    return x.astype(np.float32)


def rec(path, dur=0.5, semi=0.0, lo=None, hi=None, gain=1.0, start=0.0, a=0.001, b=None, whole=False):
    """A piece of a recording, from its first sound on."""
    x, sr = E.load(os.path.join(SAMPLES, path if path.endswith(".wav") else path + ".wav"))
    if not whole:
        e = np.abs(x).max(axis=1)
        x = x[max(0, int(np.argmax(e > e.max() * 0.04)) - int(0.002 * sr)):]
    x = x[int(start * sr):]
    y = E._repitch(x, 2 ** (semi / 12) * sr / SR, int(dur * SR))
    y = cut(y, lo, hi)
    y = y / (np.abs(y).max() + 1e-9) * gain
    return fade(y, a, b if b else min(dur * 0.5, 0.25))


def noise(dur, lo, hi, r, env, tilt=0.0):
    """Shaped noise: `env` is a list of (time share, level)."""
    n = int(dur * SR)
    w = r.normal(0, 1, (n, 2)) * 0.7 + r.normal(0, 1, (n, 1)) * 0.7
    y = cut(w, lo, hi)
    t = np.linspace(0, 1, n)
    y = y * np.interp(t, [k for k, _ in env], [v for _, v in env])[:, None]
    return (y / (np.abs(y).max() + 1e-9)).astype(np.float32)


def crackle(dur, rate, r, lo=1500, hi=7000):
    """Loose little ticks, as paper and dry stone make them."""
    n = int(dur * SR)
    y = np.zeros((n, 2), np.float32)
    for _ in range(r.poisson(rate * dur)):
        i = int(r.uniform(0, n - 200))
        k = int(r.uniform(12, 90))
        y[i:i + k] += (r.normal(0, 1, (k, 2)) * np.exp(-np.arange(k) / (k / 4))[:, None] * r.uniform(0.2, 1.0)).astype(np.float32)
    y = cut(y, lo, hi)
    return y / (np.abs(y).max() + 1e-9)


def lay(dur, *parts):
    """parts: (seconds, level, sound)"""
    out = np.zeros((int(dur * SR), 2), np.float32)
    for at, g, x in parts:
        i = int(at * SR)
        n = min(len(x), len(out) - i)
        if n > 0:
            out[i:i + n] += x[:n] * g
    return out


_rooms = {}


def room(x, wet=0.16, secs=0.9, tail=0.5, bright=0.5, pre=0.006, seed=5):
    k = (secs, bright, pre, seed)
    if k not in _rooms:
        _rooms[k] = hall(secs, seed, bright, pre)
    x = np.vstack([x, np.zeros((int(tail * SR), 2), np.float32)])
    y = signal.oaconvolve(x, _rooms[k], axes=0)[: len(x)]
    return fade((x + y * wet * (np.abs(x).max() / (np.abs(y).max() + 1e-9)) * 1.6).astype(np.float32), 0.0005, min(tail, 0.3))


def tone(dur, f0, f1, parts=(1.0,), env=((0, 0), (0.05, 1), (1, 0)), wob=0.0, r=None):
    n = int(dur * SR)
    t = np.linspace(0, 1, n)
    f = f0 * (f1 / f0) ** t
    if wob:
        f = f * (1 + wob * np.sin(2 * np.pi * 5.1 * t * dur))
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = sum(a * np.sin(ph * (k + 1)) for k, a in enumerate(parts))
    y *= np.interp(t, [e[0] for e in env], [e[1] for e in env])
    return np.stack([y, y], axis=1).astype(np.float32)


def looped(x, over=0.6):
    """The end melts into the beginning."""
    k = int(over * SR)
    y = x[:-k].copy()
    up = np.sqrt(np.linspace(0, 1, k))[:, None]
    y[:k] = x[:k] * up + x[-k:] * up[::-1]
    return y.astype(np.float32)


# --- paper, stamps, crystals --------------------------------------------------------------

def paper(dur, r, env, lo=700, hi=6500, rough=60):
    a = noise(dur, lo, hi, r, env)
    k = crackle(dur, rough, r) * np.interp(np.linspace(0, 1, len(a)), [e[0] for e in env], [e[1] for e in env])[:, None]
    return a * 0.7 + k * 0.5


def shaken():
    """The air filter: two latches, the tray slides out, four shakes with the
    dust trickling off, back in, home. Timed with RoomLife.shake_filter()."""
    r = rng(61)
    latch = lambda s: lay(0.16, (0, 0.8, rec(M1 + "metal_hit11", 0.12, 9 + s, 900, 6500)), (0.004, 0.7, rec(WOOD + "wood_click_mp", 0.08, 1 + s, 250, 4200)))
    slide = lambda up: lay(0.34, (0, 0.75, rec(M1 + "brick_scrape2", 0.32, -1 + up, 220, 3000, a=0.05, b=0.10)), (0, 0.35, noise(0.32, 500, 3600, r, ((0, 0), (0.3, 1), (0.8, 0.7), (1, 0)))))
    flap = lambda i: lay(0.22, (0, 1.0, noise(0.19, 170, 1500 + 260 * (i % 2), r, ((0, 0), (0.22, 1), (0.5, 0.35), (1, 0)))), (0.028, 0.55, rec(SKIN + "EthnicLargeHand_brush_1", 0.12, 4 - i % 2 * 2, 80, 1700)), (0.03, 0.40, paper(0.12, r, ((0, 0.2), (0.25, 1), (1, 0)), 900, 5200)))
    dust = crackle(1.25, 95, r, 1900, 7000) * np.interp(np.linspace(0, 1, int(1.25 * SR)), (0, 0.12, 0.6, 1), (0, 1, 0.8, 0))[:, None]
    return room(lay(2.0, (0, 0.55, latch(0)), (0.06, 0.45, latch(2)), (0.10, 0.60, slide(0)), *[(0.50 + 0.20 * i, (0.95, 0.85, 0.9, 0.7)[i], flap(i)) for i in range(4)], (0.55, 0.13, dust), (1.38, 0.55, slide(2)),
                         (1.68, 0.85, rec(PC + "LogDrumLo_MedM_v1_rr2_Sum", 0.16, 0, 60, 1000)), (1.69, 0.45, rec(M1 + "metal_hit7", 0.24, 0, 80, 2200)), (1.76, 0.42, latch(1))), 0.10, 0.8, 0.3)


def helmet(shut):
    """The visor of the suit, timed with PlayerBody.VISOR_TIME: the latch, the
    glass running in its groove, and the soft seal with a breath of air."""
    r = rng(67 if shut else 71)
    latch = lay(0.12, (0, 0.8, rec(M1 + "metal_hit11", 0.10, 12, 1100, 7500)), (0.004, 0.6, rec(WOOD + "wood_click_mp", 0.07, 5, 300, 4600)))
    up, down = ((0, 0), (0.12, 0.8), (0.75, 1.0), (1, 0.0)), ((0, 0), (0.12, 1.0), (0.7, 0.6), (1, 0))
    glass = lay(0.72, (0, 0.55, noise(0.70, 700, 4200, r, up if shut else down)), (0, 0.30, rec(M1 + "brick_scrape2", 0.68, 5, 900, 5200, a=0.08, b=0.12)),
                (0, 0.26, tone(0.70, 172 if shut else 236, 236 if shut else 168, (1, 0.45, 0.22, 0.1), ((0, 0), (0.1, 1), (0.85, 0.9), (1, 0)), 0.006)))
    seal = lay(0.5, (0, 1.0, rec(SKIN + "EthnicLargeHand_hit_mp_1", 0.20, -1, 50, 900)), (0.002, 0.45, rec(PC + "LogDrumLo_MedM_v1_rr2_Sum", 0.14, 3, 80, 1300)), (0.03, 0.30, noise(0.42, 2200, 9000, r, ((0, 0.9), (0.2, 0.5), (1, 0)))))
    if shut:
        return room(lay(1.35, (0, 0.40, latch), (0.02, 0.55, glass), (0.68, 1.0, seal), (0.74, 0.30, latch)), 0.10, 0.6, 0.3)
    air = noise(0.30, 1800, 8500, r, ((0, 0), (0.06, 1), (0.4, 0.4), (1, 0)))
    return room(lay(1.1, (0, 0.55, latch), (0.02, 0.55, air), (0.05, 0.55, glass), (0.72, 0.45, latch)), 0.10, 0.6, 0.3)


def ui():
    r = rng(5)
    clink = lambda s, g, d=0.7: lay(d, (0, 0.55 * g, rec(MET + "Fing_Cymb", d, s, 1200, 9000, b=0.5)), (0, 0.6 * g, rec(PC + "temp/Triangle3-HitFM_v1_rr1_Sum", d, s - 5, 900, 9000, b=0.4)), (0.001, 0.35 * g, rec(M1 + "glass_break2", 0.09, s - 4, 1500, 9000)))
    out = {
        "hover": lay(0.06, (0, 1.0, rec(WOOD + "claves_pp1", 0.05, -14, 300, 3500)), (0, 0.25, noise(0.03, 1500, 6000, r, ((0, 1), (1, 0))))),
        "press": lay(0.16, (0, 1.0, rec(WOOD + "wood_click_pp_1", 0.10, -5, 120, 3800)), (0.002, 0.35, paper(0.07, r, ((0, 1), (0.3, 0.4), (1, 0))))),
        "open": lay(0.42, (0, 0.85, paper(0.30, r, ((0, 0), (0.25, 0.55), (0.62, 1.0), (1, 0)))), (0.23, 0.55, rec(SKIN + "EthnicLargeHand_hit_ppp_1", 0.16, 5, 60, 900)), (0.235, 0.35, paper(0.10, r, ((0, 1), (1, 0)), 400, 3500))),
        "close": lay(0.34, (0, 0.8, paper(0.24, r, ((0, 0.1), (0.3, 1.0), (0.7, 0.45), (1, 0)), 600, 5200)), (0.17, 0.4, rec(SKIN + "EthnicLargeHand_hit_ppp_2", 0.14, 3, 60, 800))),
        "page": lay(0.50, (0, 0.55, paper(0.16, r, ((0, 0), (0.4, 1), (1, 0.1)), 1100, 7000, 90)), (0.15, 0.9, paper(0.24, r, ((0, 0.1), (0.35, 0.5), (0.72, 1.0), (1, 0)), 500, 5500, 80)), (0.36, 0.45, rec(SKIN + "EthnicLargeHand_brush_1", 0.10, 9, 90, 1500))),
        "stamp": room(lay(0.40, (0, 1.0, rec(PC + "Conga-Tap1_v1_rr1_Sum", 0.14, -7, 50, 2600)), (0.001, 0.9, rec(SKIN + "EthnicLargeHand_hit_mp_4", 0.22, -2, 45, 700)), (0.004, 0.5, rec(WOOD + "wood_click_mp", 0.08, -9, 200, 3000)), (0.16, 0.16, paper(0.10, r, ((0, 0.2), (0.5, 1), (1, 0))))), 0.10, 0.6, 0.25),
        "coin": lay(0.95, (0, 0.9, clink(3, 1.0)), (0.062, 0.65, clink(6.5, 1.0)), (0.137, 0.45, clink(1.2, 1.0)), (0.23, 0.22, clink(8, 1.0))),
        "deny": lay(0.32, (0, 0.8, rec(PC + "LogDrumLo_MedM_v1_rr1_Sum", 0.16, 3, 60, 900)), (0.13, 1.0, rec(PC + "LogDrumLo_MedM_v1_rr2_Sum", 0.18, -1, 60, 800))),
        "charge": room(lay(1.6, (0, 0.5, clink(-5, 1.0, 0.5)), (0.07, 0.4, clink(-2, 1.0, 0.5)), (0.12, 0.55, tone(1.3, 82, 128, (1, 0.45, 0.2, 0.08), ((0, 0), (0.35, 0.9), (0.7, 0.7), (1, 0)))), (0.2, 0.16, rec(MET + "windchimes_fastAsc1", 1.2, -9, 700, 7000, b=0.7))), 0.12, 0.9, 0.4),
        "polish": lay(0.95, *[(0.02 + 0.215 * i, 0.55 + 0.1 * (i % 2), noise(0.25, 350 + 120 * (i % 2), 2600 + 500 * (i % 2), r, ((0, 0), (0.45, 1), (1, 0)))) for i in range(4)]),
        "write": lay(0.85, *[(t, g, lay(d, (0, 0.8, noise(d, 1500, 6500, r, ((0, 0), (0.2, 1), (0.8, 0.8), (1, 0)))), (0, 0.6, crackle(d, 260, r, 900, 5000)))) for t, d, g in ((0.0, 0.10, .8), (0.13, 0.07, .6), (0.23, 0.15, .9), (0.43, 0.06, .5), (0.52, 0.09, .7), (0.66, 0.13, .8))]),
        "unload": room(lay(1.2, (0, 0.9, rec(M1 + "metal_hit7", 0.6, -4, 40, 1500)), (0.05, 0.6, rec(M1 + "brick_scrape2", 0.45, -5, 120, 3200)), (0.10, 0.35, noise(0.6, 900, 6000, r, ((0, 1), (0.2, 0.6), (1, 0)))), (0.36, 0.55, rec(PC + "BrakeDrum1_Hammer_v1_Sum", 0.5, -7, 90, 2400))), 0.16, 1.1, 0.5),
        "door": room(lay(2.3, (0, 0.45, noise(0.75, 1400, 8000, r, ((0, 0), (0.05, 1), (0.35, 0.45), (1, 0)))), (0.03, 0.8, rec(M1 + "metal_hit7", 0.7, -5, 35, 900)), (0.26, 0.34, rec(M1 + "chaingrindLoop", 1.35, -7, 50, 900, start=1.0, a=0.25, b=0.4)), (0.26, 0.22, tone(1.35, 58, 74, (1, 0.6, 0.4, 0.2), ((0, 0), (0.2, 1), (0.85, 1), (1, 0)), 0.01)),
                         (1.62, 0.95, rec(M1 + "metal_hit6", 0.6, -7, 35, 1100)), (1.66, 0.2, noise(0.4, 1500, 7000, r, ((0, 1), (1, 0))))), 0.22, 1.5, 0.8, 0.45),
        "filter": shaken(),
        "visor": helmet(True),
        "visor_open": helmet(False),
        "knock": room(lay(1.5, *[(t, g, lay(0.5, (0, 1.0, rec(M1 + "metal_hit11", 0.5, -3 + d, 40, 1300)), (0, 0.35, rec(PC + "LogDrumLo_MedM_v2_rr2_Sum", 0.3, 4 + d, 60, 1200)))) for t, g, d in ((0.0, 0.85, 0), (0.44, 1.0, 0.4), (0.90, 0.7, -0.3))]), 0.30, 1.8, 0.9, 0.35),
    }
    return {k: (v, {"hover": -14, "press": -8, "write": -9, "polish": -10, "visor": -7, "visor_open": -9}.get(k, -4)) for k, v in out.items()}


# --- the bench ---------------------------------------------------------------------------------

def bench():
    r = rng(17)
    out = {}
    for i in range(4):
        d = (-0.7, 0.3, 1.1, -0.2)[i]
        # steel on steel, the stone under it gives a dry crack
        out["strike_sweet_%d" % (i + 1)] = (room(lay(0.55, (0, 0.85, rec(PC + "Anvil_Hit1_v%d_Sum" % (1 + i % 2), 0.32, -7 + d, 700, 7500, b=0.26)), (0.001, 0.9, rec(M1 + "glass_break%d" % (3 + i), 0.12, -13 + d, 350, 5200)), (0, 0.75, rec(PC + "Claves1_Hit_v2_rr%d_Sum" % (1 + i % 2), 0.10, -6 + d, 250, 5000)),
                                                       (0.002, 0.7, rec(SKIN + "EthnicLargeHand_hit_mp_%d" % (1 + i), 0.20, 4 + d, 50, 700)), (0.03, 0.35, crackle(0.32, 90, r, 900, 6500) * np.linspace(1, 0, int(0.32 * SR))[:, None])), 0.09, 0.7, 0.3), -4)
        out["strike_dull_%d" % (i + 1)] = (room(lay(0.4, (0, 0.95, rec(PC + "LogDrumLo_MedM_v%d_rr1_Sum" % (1 + i % 3), 0.18, -1 + d, 50, 1100)), (0, 0.6, rec(M1 + "metal_hit%d" % (5, 7, 8, 9)[i], 0.16, 2 + d, 80, 1500)), (0.004, 0.25, rec(M1 + "brick_scrape", 0.12, -2 + d, 300, 3500, start=0.2 + 0.1 * i))), 0.08, 0.6, 0.25), -7)
        out["probe_%d" % (i + 1)] = (lay(0.09, (0, 1.0, rec(WOOD + ("claves_mp", "claves_mf_2", "claves_mf_3", "claves_mf")[i], 0.05, -11 + d, 400, 5000)), (0, 0.4, rec(WOOD + "wood_click_pp_%d" % (1 + i % 3), 0.06, 2, 200, 3000))), -10)
        out["wood_%d" % (i + 1)] = (lay(0.2, (0, 1.0, rec(WOOD + ("wood_click_mp", "wood_click_pp_1", "wood_click_pp_2", "wood_click_pp_3")[i], 0.12, -7 + d, 120, 3200)), (0.012, 0.35, rec(PC + "BrakeDrum1_Hammer_v1_Sum", 0.14, -2 + d, 500, 4000)), (0, 0.3, noise(0.08, 500, 3000, r, ((0, 1), (1, 0))))), -8)
        out["tap_%d" % (i + 1)] = (lay(0.12, (0, 1.0, rec(WOOD + ("claves_mf", "claves_mp", "claves_mf_2", "claves_mf_3")[i], 0.08, -16 + d, 250, 3200)), (0, 0.4, rec(SKIN + "EthnicLargeHand_hit_ppp_%d" % (1 + i % 2), 0.10, 9, 90, 900))), -10)
    for i in range(3):
        d = (0, -1.2, 0.9)[i]
        out["split_%d" % (i + 1)] = (room(lay(1.0, (0, 0.8, rec(M1 + "glass_break%d" % (5 + i), 0.20, -15 + d, 200, 4600)), (0.0, 0.8, rec(SKIN + "EthnicLargeHand_hit_mp_2", 0.3, 0 + d, 45, 800)), (0.02, 0.75, rec(M1 + "brick_scrape", 0.62, -4 + d, 120, 4200, start=0.05)), (0.05, 0.4, crackle(0.75, 55, r, 700, 6000) * np.linspace(1, 0, int(0.75 * SR))[:, None]), (0.34, 0.5, rec(PC + "LogDrumLo_MedM_v1_rr2_Sum", 0.2, 5 + d, 70, 1300))), 0.12, 0.9, 0.4), -4)
    # what a crystal is worth can be heard: more notes, higher, all from the tune's own row
    mix = E.Mix
    for name, notes in {"common": [(62, 0)], "uncommon": [(62, 0), (69, .10)], "rare": [(62, 0), (69, .10), (74, .21)], "very_rare": [(62, 0), (69, .09), (74, .19), (79.5, .31), (86, .46)]}.items():
        m = mix(3.6, 7)
        for k, (p, t) in enumerate(notes):
            m.hit("harp", p, 0.012 + t, 2.4, 0.42, release=0.9, late=0.0)
            m.hit("glass", p + 12, 0.012 + t, 2.6, 0.30, release=0.6, late=0.0)
            m.hit("glock", p + 24 if p + 24 < 97 else p + 12, 0.014 + t, 1.6, 0.10, release=0.6, late=0.0)
        x, _ = m.finish(wet=0.75, room=2.4, fade_out=1.2)
        out["chime_" + name] = (x, -6)
    # working loops
    n = 2.4
    bristle = lay(n + 0.6, *[(0.02 + 0.25 * i, 0.8 + 0.1 * (i % 2), noise(0.30, 1300 + 250 * (i % 2), 6500, r, ((0, 0), (0.35, 1), (0.7, 0.6), (1, 0)))) for i in range(12)])
    out["loop_brush"] = (looped(bristle + crackle(n + 0.6, 40, r, 1500, 6000) * 0.12), -9)
    flame = noise(n + 0.6, 90, 1400, r, ((0, 1), (1, 1))) * (0.8 + 0.2 * ndimage.gaussian_filter1d(r.normal(0, 1, int((n + 0.6) * SR)), 900)[:, None] * 30).clip(0.4, 1.4) + noise(n + 0.6, 1800, 6000, r, ((0, 1), (1, 1))) * 0.18
    out["loop_heat"] = (looped(flame.astype(np.float32)), -9)
    dur = n + 0.6
    whirr = tone(dur, 212, 212, (0.5, 0.35, 0.22, 0.16, 0.12, 0.05), ((0, 1), (1, 1)), 0.012)
    out["loop_drill"] = (looped(whirr * 0.6 + noise(dur, 700, 5200, r, ((0, 1), (1, 1))) * 0.35 + crackle(dur, 70, r, 500, 4500) * 0.35), -9)
    return out


# --- listening to the rock, digging the crystal out, cleaning it ------------------------------------

def fine():
    r = rng(83)
    out = {}
    ring = lambda s, g=1.0: lay(0.75, (0, 0.62 * g, rec(WOOD + "claves_mf", 0.10, -7 + s, 400, 5200)), (0.001, 1.0 * g, rec(V1 + "varMetal/various/agogoBell2_mp_1", 0.7, -9 + s, 500, 5200, b=0.55)), (0, 0.30 * g, rec(PC + "LogDrumHi_MedM_v1_rr1_Sum", 0.22, 4 + s, 200, 3000)))
    for i in range(3):
        d = (0, 0.5, -0.6)[i]
        # solid rock swallows the tap, a hollow one answers
        out["knock_dull_%d" % (i + 1)] = (lay(0.16, (0, 1.0, rec(PC + "Conga-Tap1_v1_rr%d_Sum" % (1 + i % 2), 0.10, -9 + d, 60, 1100)), (0, 0.45, rec(M1 + "metal_hit11", 0.06, 3 + d, 300, 3000)), (0.001, 0.30, rec(M1 + "brick_scrape", 0.05, -3 + d, 200, 1800, start=0.3))), -9)
        out["knock_ring_%d" % (i + 1)] = (room(ring(d), 0.10, 0.7, 0.3), -8)
        out["snap_%d" % (i + 1)] = (lay(0.12, (0, 1.0, rec(M1 + "glass_break%d" % (3 + i), 0.05, -9 + 2 * d, 700, 5200)), (0.002, 0.6, crackle(0.10, 160, r, 900, 5200) * np.linspace(1, 0, int(0.10 * SR))[:, None])), -13)
        out["skip_%d" % (i + 1)] = (lay(0.22, (0, 1.0, rec(M1 + "metal_hit%d" % (11, 13, 14)[i], 0.16, 5 + d, 700, 6000)), (0.018, 0.35, rec(M1 + "metal_hit11", 0.10, 8 + d, 900, 7000))), -12)
    out["grip"] = (lay(0.14, (0, 0.8, rec(M1 + "metal_hit11", 0.08, 11, 900, 7000)), (0.01, 0.8, rec(SKIN + "EthnicLargeHand_hit_ppp_1", 0.10, 9, 90, 1200))), -10)
    out["creak"] = (lay(0.45, (0, 0.8, rec(WOOD + "guiro_short", 0.40, -14, 120, 2200)), (0.05, 0.4, rec(M1 + "brick_scrape2", 0.34, -6, 150, 1800, a=0.05))), -9)
    out["come"] = (room(lay(0.95, (0, 0.9, rec(SKIN + "EthnicLargeHand_hit_mp_1", 0.16, 6, 70, 1200)), (0.0, 0.55, rec(M1 + "brick_scrape", 0.26, -1, 200, 3600, start=0.1)), (0.06, 0.8, ring(3, 0.8)), (0.10, 0.35, crackle(0.55, 60, r, 900, 6000) * np.linspace(1, 0, int(0.55 * SR))[:, None])), 0.12, 0.8, 0.35), -5)
    out["break"] = (room(lay(1.2, (0, 1.0, rec(M1 + "glass_break6", 0.55, -5, 200, 7000, b=0.35)), (0, 0.7, rec(M1 + "glass_break3", 0.20, -12, 150, 4200)), (0.0, 0.7, rec(SKIN + "EthnicLargeHand_hit_mp_3", 0.22, 3, 60, 800)), (0.12, 0.35, crackle(0.8, 45, r, 1500, 8000) * np.linspace(1, 0, int(0.8 * SR))[:, None])), 0.12, 0.8, 0.35), -4)
    for i in range(2):
        out["spray_%d" % (i + 1)] = (lay(0.34, (0, 0.35, rec(WOOD + "wood_click_pp_%d" % (1 + i), 0.05, 3, 300, 4000)), (0.012, 1.0, noise(0.27, 2200, 9500, r, ((0, 0), (0.10, 1), (0.45, 0.75), (1, 0)))), (0.02, 0.35, noise(0.22, 500, 2200, r, ((0, 0), (0.2, 1), (1, 0))))), -10)
    # loops: what the edge does in each kind of rock, then the other hands' work
    n = 2.0
    dur = n + 0.6
    flow = lambda lo, hi, slow=0.35: noise(dur, lo, hi, r, ((0, 1), (1, 1))) * (1 - slow + slow * (ndimage.gaussian_filter1d(r.normal(0, 1, int(dur * SR)), 1500)[:, None] * 50).clip(-1, 1)).astype(np.float32)
    rough = lambda s, lo, hi: np.concatenate([rec(M1 + "brick_scrape", 0.7, s + d, lo, hi, start=0.05 + 0.1 * k, a=0.08, b=0.12) for k, d in enumerate((0, 0.8, -0.6, 0.3, -0.2))])[:int(dur * SR)]
    fit = lambda x: np.pad(x, ((0, max(0, int(dur * SR) - len(x))), (0, 0)))[:int(dur * SR)]
    out["loop_peel"] = (looped((flow(250, 1900) * 0.75 + fit(rough(-7, 150, 1800)) * 0.45).astype(np.float32)), -12)
    out["loop_grain"] = (looped((flow(1500, 7500) * 0.8 + crackle(dur, 420, r, 1800, 8000) * 0.6).astype(np.float32)), -13)
    out["loop_sheet"] = (looped((fit(rough(-1, 500, 5200)) * 0.7 + crackle(dur, 130, r, 900, 5200) * 0.8).astype(np.float32)), -12)
    out["loop_dust"] = (looped((fit(rough(4, 900, 7000)) * 0.85 + flow(1500, 6000) * 0.35).astype(np.float32)), -13)
    saw = tone(dur, 96, 96, tuple(0.9 / (k + 1) for k in range(14)), ((0, 1), (1, 1)), 0.004)
    out["loop_airpen"] = (looped((cut(saw, 180, 5200) * 0.5 + flow(2500, 9000, 0.1) * 0.28 + crackle(dur, 95, r, 700, 4200) * 0.45).astype(np.float32)), -11)
    squeal = tone(dur, 2350, 2350, (0.6, 0.25, 0.1), ((0, 1), (1, 1)), 0.03)
    out["loop_squeak"] = (looped((squeal * (0.55 + 0.45 * (ndimage.gaussian_filter1d(r.normal(0, 1, int(dur * SR)), 700)[:, None] * 40).clip(-1, 1)) * 0.5 + fit(rough(9, 1500, 8000)) * 0.4).astype(np.float32)), -15)
    teeth = lambda lo, hi: lay(dur, *[(0.13 * i, 0.75 + 0.2 * (i % 2), noise(0.16, lo + 300 * (i % 2), hi, r, ((0, 0), (0.4, 1), (0.7, 0.7), (1, 0)))) for i in range(int(dur / 0.13))])
    out["loop_teeth"] = (looped(teeth(1700, 7500)), -13)
    out["loop_wet"] = (looped((teeth(700, 4200) * 0.85 + fit(np.concatenate([rec(M1 + "bubbles2", 1.4, 5, 300, 3000, a=0.1, b=0.3, whole=True)] * 2)) * 0.18).astype(np.float32)), -13)
    whirr = tone(dur, 118, 118, (0.8, 0.5, 0.28, 0.16, 0.08), ((0, 1), (1, 1)), 0.006)
    out["loop_turn"] = (looped((whirr * 0.7 + flow(250, 1500, 0.15) * 0.18).astype(np.float32)), -20)
    return out


# --- the room --------------------------------------------------------------------------------------

def roomy():
    r = rng(29)
    out = {}
    # the ventilation: the blower of an old organ, very low, with a second one behind it
    x, sr = E.load(os.path.join(SAMPLES, "vsco/Keys/Organ/Rode_Blower.wav"))
    a = E._repitch(x[int(2 * sr):], 2 ** (-5 / 12) * sr / SR, int(41 * SR))
    b = E._repitch(x[int(4 * sr):][::-1].copy(), 2 ** (-9 / 12) * sr / SR, int(41 * SR))
    n = min(len(a), len(b))
    y = cut(a[:n], 30, 700) * 1.0 + cut(b[:n], 30, 420) * 0.8
    t = np.arange(n) / SR
    y *= (1 + 0.14 * np.sin(2 * np.pi * t / 13.0) + 0.08 * np.sin(2 * np.pi * t / 5.7))[:, None]
    out["hum"] = (looped(y.astype(np.float32), 4.0), -12)
    # the hull works: far away, slow, never the same twice
    src = [(GONG + "gong_hit_pppp", -14, 5.0, 420), (M1 + "metal_hit6", -17, 2.6, 520), (M1 + "cymbgong_pp", -12, 3.4, 480), (M1 + "metal_hit8", -20, 2.8, 430), (GONG + "gong_scrape_1", -26, 3.0, 700), (M1 + "vibraring2", -19, 2.6, 500)]
    for i, (p, s, d, hi) in enumerate(src):
        z = rec(p, d, s, 35, hi, a=0.03 + 0.05 * (i % 3), b=d * 0.6)
        out["creak_%d" % (i + 1)] = (room(z, 0.75, 3.4, 2.2, 0.35, 0.05, 9 + i), -9)
    # steps on the deck: a soft sole, the plate under it answers
    for i in range(5):
        d = (0, -0.8, 0.7, 1.3, -1.4)[i]
        s = lay(0.34, (0, 0.95, rec(SKIN + "EthnicLargeHand_hit_%s" % ("ppp_1", "pp_1", "ppp_2", "pp_3", "pp_2")[i], 0.20, 3 + d, 45, 700)), (0.004, 0.30, rec(PC + "Quinto-Tap1_v1_rr%d_Sum" % (1 + i % 2), 0.08, -5 + d, 250, 2200)), (0.006, 0.16, rec(M1 + "metal_hit%d" % (9, 10, 11, 5, 7)[i], 0.22, -2 + d, 90, 900)), (0.05, 0.10, noise(0.09, 500, 3000, r, ((0, 0.4), (0.4, 1), (1, 0)))))
        out["step_%d" % (i + 1)] = (room(s, 0.10, 0.9, 0.3, 0.4), -10)
    # paper and wood when something is put down or taken
    out["put"] = (lay(0.26, (0, 0.9, rec(PC + "LogDrumLo_MedM_v1_rr2_Sum", 0.14, 4, 70, 1000)), (0, 0.4, rec(M1 + "brick_scrape2", 0.16, -3, 250, 3000))), -8)
    out["drone"] = (looped(tone(3.6, 128, 128, (0.5, 0.4, 0.3, 0.15, 0.1), ((0, 1), (1, 1)), 0.02) * 0.6 + noise(3.6, 300, 1800, r, ((0, 1), (1, 1))) * 0.25), -10)
    out["laser"] = (looped(tone(3.6, 98, 98, (0.6, 0.2, 0.3, 0.1, 0.18), ((0, 1), (1, 1)), 0.004) * 0.6 + crackle(3.6, 26, r, 1200, 7000) * 0.35 + noise(3.6, 2400, 7000, r, ((0, 1), (1, 1))) * 0.10), -10)
    return out


# --- the visitors' presents (scripts/station/guest_corner.gd keeps the same times) ---------------

def gifts():
    r = rng(61)
    out = {}
    down = lambda dur, p=1.0: (np.linspace(1, 0, int(dur * SR)) ** p)[:, None]
    # the lantern: its little door, then the flame takes
    out["gift_lantern"] = (room(lay(0.7, (0, 0.8, rec(M1 + "metal_hit11", 0.10, 6, 700, 7000)), (0.055, 0.6, rec(M1 + "metal_hit14", 0.12, 9, 900, 7500)), (0.10, 0.55, noise(0.5, 110, 1300, r, ((0, 0), (0.12, 1), (0.4, 0.35), (1, 0))))), 0.10, 0.7, 0.3), -9)
    # the scales: two pans that cannot agree
    pan = lambda s, g: (rec(V1 + "varMetal/various/agogoBell2_mp_1", 0.6, 7 + s, 900, 8000, b=0.5) * g).astype(np.float32)
    out["gift_scales"] = (room(lay(2.6, *[(0.02 + 0.41 * i * (1 - 0.03 * i), 0.9 * 0.72 ** i, pan((0, 1.4)[i % 2], 1.0)) for i in range(6)], (0, 0.35, rec(WOOD + "wood_click_pp_1", 0.08, -3, 200, 3000))), 0.12, 0.8, 0.4), -13)
    out["gift_quilt"] = (lay(0.75, (0, 0.8, noise(0.36, 260, 2600, r, ((0, 0), (0.3, 1), (1, 0)))), (0.26, 0.6, noise(0.42, 200, 2100, r, ((0, 0), (0.25, 1), (1, 0)))), (0.05, 0.5, rec(SKIN + "EthnicLargeHand_hit_ppp_2", 0.16, 2, 60, 700))), -13)
    # the bird turns its head on a stone neck: there, back, straight again
    turn = lambda k: rec(M1 + "brick_scrape2", 0.40, 3 + k, 300, 3800, start=0.12 * k, a=0.05, b=0.12)
    out["gift_bird"] = (lay(2.3, (0.0, 0.8, turn(0)), (0.84, 0.95, turn(1)), (1.68, 0.8, turn(2)), (2.05, 0.7, rec(WOOD + "claves_mf_2", 0.07, -12, 250, 3500))), -14)
    # the bowl: a dull knock, then the stone goes on by itself
    sing = rec(GONG + "gong_hit_pppp", 3.6, 9, 160, 2400, a=0.004, b=3.0)
    sing = sing * (1 + 0.22 * np.sin(2 * np.pi * 4.3 * np.arange(len(sing)) / SR))[:, None].astype(np.float32)
    out["gift_bowl"] = (room(lay(4.0, (0, 0.8, sing), (0, 0.5, rec(PC + "LogDrumHi_MedM_v1_rr1_Sum", 0.18, 2, 200, 2600)), (0.0, 0.42, tone(3.6, 293.7, 293.2, (1.0, 0.0, 0.32, 0.0, 0.08), ((0, 0), (0.004, 1), (0.25, 0.42), (1, 0)), 0.0008))), 0.22, 1.6, 0.8), -10)
    # the door stone hums as long as it is held
    hum = tone(3.7, 97.9, 98.0, (0.8, 0.45, 0.30, 0.10, 0.06), ((0, 0), (0.25, 1), (0.55, 0.9), (1, 0)), 0.003) + tone(3.7, 146.6, 147.2, (0.5, 0.2, 0.1), ((0, 0), (0.35, 1), (0.6, 0.8), (1, 0)), 0.004) * 0.6
    out["gift_doorstone"] = (room(lay(3.8, (0, 1.0, hum), (0, 0.22, rec(M1 + "brick_scrape2", 0.4, -5, 150, 1800, a=0.05)), (2.35, 0.3, rec(SKIN + "EthnicLargeHand_hit_ppp_1", 0.2, 2, 60, 900))), 0.2, 1.4, 0.5, 0.4), -13)
    # three glasses; the water in them bends the note
    def glass(p, dur, slosh):
        m = E.Mix(dur, 7)
        m.hit("glass", p, 0.0, dur - 0.3, 0.5, release=0.8, late=0.0)
        m.hit("glock", p + 12 if p + 12 < 97 else p, 0.0, 1.2, 0.06, release=0.6, late=0.0)
        x, _ = m.finish(wet=0.0, room=1.0, fade_out=0.6)
        n = len(x)
        t = np.arange(n) / SR
        at = np.clip(np.arange(n) + slosh * SR * np.sin(2 * np.pi * 2.3 * t) * np.exp(-t * 0.9), 0, n - 1)
        return np.stack([np.interp(at, np.arange(n), x[:, c]) for c in (0, 1)], axis=1).astype(np.float32)
    hits = [(0.0, 74, 1.0), (0.21, 79.5, 0.85), (0.47, 86, 0.7), (1.02, 79.5, 0.5), (1.4, 74, 0.5), (2.0, 86, 0.3), (2.7, 74, 0.2)]
    out["gift_chime"] = (room(lay(4.4, *[(a, g, glass(p, 2.2, 0.0011)) for a, p, g in hits], (0.1, 0.10, rec(M1 + "bubbles2", 1.6, 9, 500, 4500, a=0.2, b=0.6, whole=True))), 0.2, 1.4, 0.6), -11)
    ticks, a = [], 0.0
    for i in range(26):
        ticks.append((a, 0.9 * (1 - i / 30) * r.uniform(0.5, 1.0), rec(WOOD + ("wood_click_pp_1", "wood_click_pp_2", "wood_click_pp_3", "claves_mp")[i % 4], 0.05, r.uniform(5, 13), 900, 8000)))
        a += r.uniform(0.02, 0.075) + 0.10 * (i % 7 == 6) + 0.003 * i
    out["gift_beads"] = (lay(a + 0.2, *ticks), -14)
    # the reeds: a call of five notes, breath before every one
    m = E.Mix(2.9, 11)
    call = [(74, 0.00, 0.34), (77, 0.36, 0.20), (79.5, 0.58, 0.62), (74, 1.26, 0.24), (69, 1.52, 0.85)]
    for p, at, ln in call:
        m.hit("flute", p, 0.05 + at, ln, 0.5, release=0.18, late=0.0)
    x, _ = m.finish(wet=0.25, room=1.4, fade_out=0.5)
    puffs = [(0.02 + at, 0.14, noise(min(0.3, ln + 0.05), 1500, 7000, r, ((0, 0), (0.12, 1), (0.4, 0.3), (1, 0)))) for _, at, ln in call]
    out["gift_whistle"] = (lay(len(x) / SR, (0, 1.0 / (np.abs(x).max() + 1e-9), x), *puffs), -10)
    return out


# --- the drone: out there through its own microphone, and on its stand ----------------------

def drone():
    r = rng(83)
    rattle = lambda g, s=0: lay(0.55, *[(0.03 * i + 0.012 * (i % 3), g * (0.9 - 0.13 * i), rec(M1 + "metal_hit%d" % (9, 11, 10, 5, 11)[i], 0.16, 6 + s + i, 500, 6000)) for i in range(5)])
    click = lambda s, g=1.0: lay(0.10, (0, 0.8 * g, rec(M1 + "metal_hit11", 0.08, 10 + s, 1000, 7000)), (0.003, 0.7 * g, rec(WOOD + "wood_click_mp", 0.07, 2 + s, 260, 4300)))
    servo = lambda d, a, b: tone(d, a, b, (0.55, 0.35, 0.22, 0.12, 0.08), ((0, 0), (0.10, 1), (0.86, 0.9), (1, 0)), 0.01) * 0.6 + noise(d, 900, 4200, r, ((0, 0), (0.15, 1), (0.85, 0.8), (1, 0))) * 0.22
    thud = lambda s, g=1.0: lay(0.4, (0, 1.0 * g, rec(SKIN + "EthnicLargeHand_hit_mp_4", 0.34, -4 + s, 35, 520)), (0.001, 0.6 * g, rec(PC + "BrakeDrum1_Hammer_v1_Sum", 0.22, -11 + s, 70, 1500)))
    wipe = lambda d, lo, hi, up: noise(d, lo, hi, r, ((0, 0), (0.35, 1), (0.8, 0.7), (1, 0)) if up else ((0, 0), (0.2, 1), (0.6, 0.6), (1, 0)))
    notes = lambda *k: lay(0.95, *[(0.115 * i, 0.9, rec(PC + "Marimba/Marimba_hit_Outrigger_F3_loud_01", 0.6, s, 90, 3800, b=0.4)) for i, s in enumerate(k)])
    out = {
        # the lift under the stand: a latch, the motor, the platform sits down
        "lift": room(lay(2.1, (0, 0.55, click(-4)), (0.06, 0.55, servo(1.55, 74, 92)), (0.06, 0.30, rec(M1 + "chaingrindLoop", 1.5, -4, 60, 1100, start=0.6, a=0.2, b=0.4)), (1.58, 0.9, thud(-2)), (1.62, 0.35, click(-6))), 0.20, 1.4, 0.6, 0.45),
        # the scanner: one struck plate far away, its ring going out
        "scan": room(lay(2.0, (0, 0.75, rec(MET + "Fing_Cymb", 1.5, -19, 200, 4200, b=1.0)), (0, 0.42, tone(1.5, 415, 262, (1, 0.22, 0.10), ((0, 0), (0.015, 1), (0.4, 0.35), (1, 0)))), (0.02, 0.14, noise(1.7, 700, 3200, r, ((0, 0), (0.08, 1), (0.5, 0.35), (1, 0)))), (0.42, 0.22, rec(MET + "Fing_Cymb", 1.1, -19, 200, 3600, b=0.8))), 0.45, 2.2, 1.2, 0.5, 0.03),
        "found": room(lay(0.6, (0, 0.9, rec(PC + "temp/Triangle3-HitFM_v1_rr1_Sum", 0.5, -8, 500, 7000, b=0.4)), (0, 0.35, rec(WOOD + "claves_pp1", 0.05, -5, 500, 5000))), 0.25, 1.2, 0.4),
        "claws": lay(0.62, (0, 0.8, servo(0.50, 168, 236)), (0.47, 0.8, click(-3))),
        "grab": lay(0.45, (0, 0.9, rec(M1 + "metal_hit7", 0.22, 2, 90, 2400)), (0.004, 0.8, rec(M1 + "glass_break4", 0.12, -14, 300, 4200)), (0.03, 0.45, rec(M1 + "brick_scrape2", 0.24, -3, 200, 3200)), (0.05, 0.35, servo(0.2, 210, 170))),
        "cage": lay(0.75, (0, 0.8, rec(PC + "LogDrumLo_MedM_v1_rr2_Sum", 0.18, -2, 60, 900)), (0.004, 0.55, rattle(1.0)), (0.17, 0.35, rattle(0.8, 2)), (0.30, 0.30, click(-7))),
        "bump": room(lay(0.8, (0, 1.0, thud(0)), (0.006, 0.5, rattle(0.9, -5)), (0.01, 0.35, rec(M1 + "brick_scrape", 0.4, -5, 120, 2600, start=0.1))), 0.12, 0.8, 0.3),
        "low_cell": notes(0, -5),
        "fault": lay(1.1, (0, 0.8, click(-5)), (0.03, 0.55, rattle(0.8, -3)), (0.05, 0.75, tone(0.85, 190, 62, (0.6, 0.4, 0.3, 0.2, 0.1), ((0, 0), (0.06, 1), (0.3, 0.55), (0.42, 1), (0.6, 0.4), (1, 0)), 0.05)), (0.72, 0.45, click(-9))),
        # the repair stand
        "latch": lay(0.30, (0, 0.8, click(-2)), (0.10, 1.0, click(-6)), (0.10, 0.35, rec(PC + "BrakeDrum1_Hammer_v1_Sum", 0.14, -3, 200, 3000))),
        "slide": lay(0.62, (0, 0.8, rec(M1 + "brick_scrape2", 0.44, -2, 180, 2600, a=0.05, b=0.14)), (0, 0.30, wipe(0.44, 500, 3400, True)), (0.42, 0.75, rec(PC + "LogDrumLo_MedM_v2_rr1_Sum", 0.16, 1, 70, 1200)), (0.43, 0.4, click(-4))),
        "screw": lay(0.36, *[(0.055 * i, 0.45 + 0.08 * (i % 2), rec(M1 + "metal_hit11", 0.03, 15 + (i % 2), 1800, 8000)) for i in range(6)], (0, 0.35, wipe(0.34, 1300, 5200, False))),
        "lid": lay(0.34, (0, 0.8, rec(PC + "LogDrumHi_MedM_v1_rr1_Sum", 0.14, -3, 120, 2000)), (0.002, 0.7, click(-5)), (0.05, 0.25, wipe(0.2, 600, 3600, False))),
        "plug": lay(0.24, (0, 0.8, wipe(0.07, 700, 3800, True)), (0.06, 1.0, click(1)), (0.062, 0.6, rec(PC + "Conga-Tap1_v1_rr1_Sum", 0.08, 2, 90, 2000))),
        "bristle": lay(0.42, (0, 0.9, wipe(0.38, 1500, 6800, True)), (0, 0.30, crackle(0.38, 160, r, 1700, 6500)), (0.05, 0.25, rec(SKIN + "EthnicLargeHand_brush_1", 0.2, 7, 100, 1700))),
        "wipe": lay(0.42, (0, 0.9, wipe(0.38, 420, 3000, True)), (0.02, 0.30, rec(SKIN + "EthnicLargeHand_brush_1", 0.26, 2, 80, 1500)), (0.10, 0.07, tone(0.2, 900, 1250, (1, 0.3), ((0, 0), (0.4, 1), (1, 0)), 0.02))),
        "oil": lay(0.60, (0, 0.8, rec(M1 + "bubbles2", 0.20, 4, 250, 3800)), (0.02, 0.4, rec(M1 + "metal_hit10", 0.12, -3, 200, 1800)), (0.26, 0.7, rec(M1 + "bubbles2", 0.18, 6, 250, 3800, start=0.5)), (0.28, 0.35, rec(M1 + "metal_hit10", 0.12, -2, 200, 1800))),
        "pebble": lay(0.75, *[(t, g, lay(0.12, (0, 1.0, rec(M1 + "glass_break2", 0.05, -9 + d, 600, 7000)), (0, 0.6, rec(PC + "temp/Triangle3-HitFM_v1_rr1_Sum", 0.10, -13 + d, 400, 5000)))) for t, g, d in ((0, 1.0, 0), (0.16, 0.6, 1), (0.27, 0.4, 2), (0.34, 0.25, 2.5), (0.39, 0.15, 3))]),
        "servo": lay(0.80, (0, 0.8, servo(0.34, 150, 214)), (0.40, 0.8, servo(0.34, 214, 150)), (0.72, 0.5, click(-5))),
        "keys": lay(0.62, *[(t, g, lay(0.06, (0, 0.9, rec(WOOD + "wood_click_pp_%d" % (1 + i % 3), 0.05, 6 + i % 2, 500, 5200)), (0, 0.3, rec(M1 + "metal_hit11", 0.02, 16, 2500, 8000)))) for i, (t, g) in enumerate(((0, .8), (0.10, .6), (0.17, .9), (0.30, .7), (0.36, .6), (0.50, 1.0)))]),
        "mended": room(notes(0, 4, 7, 12), 0.18, 1.2, 0.5),
    }
    level = {"found": -9, "claws": -9, "screw": -10, "bristle": -9, "wipe": -9, "keys": -11, "servo": -9, "low_cell": -7, "mended": -6, "scan": -6, "plug": -7, "latch": -7}
    return {k: (v, level.get(k, -5)) for k, v in out.items()}


def loops():
    """The four jets as the pilot hears them: rumble in the hull, air at the bells."""
    r = rng(31)
    d = 6.0
    body = tone(d, 58.3, 58.3, (0.55, 0.42, 0.26, 0.16, 0.08), ((0, 1), (1, 1)), 0.004) + tone(d, 87.9, 87.9, (0.30, 0.22, 0.12), ((0, 1), (1, 1)), 0.006) * 0.8
    slow = ndimage.gaussian_filter1d(r.normal(0, 1, int(d * SR)), 2600)[:, None]
    slow = 1 + 0.22 * slow / (np.abs(slow).max() + 1e-9)
    y = body * 0.55 + noise(d, 70, 520, r, ((0, 1), (1, 1))) * 0.75 * slow + noise(d, 1100, 5200, r, ((0, 1), (1, 1))) * 0.20 * slow[::-1]
    return {"jets": (looped(y.astype(np.float32), 1.2), -9)}


# --- the opening film (scripts/station/opening_film.gd plays them; a blow is always at 0) -----------------

def film():
    r = rng(97)
    boom = lambda s, d=2.4, n=7: rec(PC + "BDrumNewhit_v%d_rr1_Sum" % n, d, s, 24, 300, b=d * 0.6)
    plate = lambda s, d=1.4: rec(PC + "Anvil_Hit1_v3_Sum", d, s, 60, 2600, b=d * 0.7)
    drum = lambda s, d=1.0: rec(PC + "BrakeDrum1_Hammer_v3_Sum", d, s, 50, 2200, b=d * 0.7)
    hull = lambda s, d=3.2, hi=900: rec(GONG + "gong_hit_ff", d, s, 36, hi, a=0.004, b=d * 0.7)
    clunk = lambda s, g=1.0: lay(0.5, (0, 1.0 * g, rec(PC + "LogDrumLo_MedM_v3_rr1_Sum", 0.30, -7 + s, 45, 900)), (0.002, 0.7 * g, rec(M1 + "metal_hit11", 0.16, 1 + s, 300, 5200)), (0.004, 0.5 * g, rec(PC + "BrakeDrum1_Hammer_v1_Sum", 0.3, -9 + s, 70, 1700)))
    out = {}
    # the two big engines, close by: a blower far down and a body under it
    d = 10.0
    x, sr = E.load(os.path.join(SAMPLES, "vsco/Keys/Organ/Rode_Blower.wav"))
    air = cut(E._repitch(x[int(3 * sr):], 2 ** (-10 / 12) * sr / SR, int(d * SR)), 34, 900)
    slow = ndimage.gaussian_filter1d(r.normal(0, 1, int(d * SR)), 4200)[:, None]
    slow = 1 + 0.18 * slow / (np.abs(slow).max() + 1e-9)
    body = tone(d, 41.2, 41.2, (0.8, 0.55, 0.40, 0.22, 0.12, 0.06), ((0, 1), (1, 1)), 0.003) + tone(d, 61.7, 61.7, (0.45, 0.30, 0.16), ((0, 1), (1, 1)), 0.005) * 0.8
    y = body[: len(air)] * 0.42 + air / (np.abs(air).max() + 1e-9) * 0.8 * slow[: len(air)] + noise(d, 60, 460, r, ((0, 1), (1, 1)))[: len(air)] * 0.42 * slow[::-1][: len(air)]
    out["engines"] = (looped(y.astype(np.float32), 1.6), -9)
    # the stone from behind: the blow, the hull answers, pieces fly off
    bits = lay(2.6, *[(0.10 + 0.13 * i + 0.05 * (i % 3), 0.34 * 0.86 ** i, rec(M1 + "metal_hit%d" % (2, 3, 5, 9, 14, 4, 13, 7, 10)[i], 0.7, (-7, -3, -10, -1, -5, 2, -8, 0, -4)[i], 110, 4200)) for i in range(9)])
    shards = crackle(2.4, 95, r, 500, 5200) * np.interp(np.linspace(0, 1, int(2.4 * SR)), [0, 0.06, 0.4, 1], [0.5, 1, 0.3, 0])[:, None]
    out["hit"] = (room(lay(4.0, (0, 1.0, boom(-6)), (0, 0.62, plate(-13)), (0.003, 0.55, drum(-17)), (0.004, 0.45, rec(M1 + "glass_break3", 0.8, -14, 160, 4600)), (0.02, 0.50, hull(-9)), (0.04, 0.45, rec(M1 + "brick_scrape", 0.9, -9, 70, 2400)), (0.05, 0.55, bits), (0.03, 0.30, shards)), 0.30, 2.4, 1.2, 0.4, 0.02), -1.5)
    # an engine goes out: it coughs three times on its way down
    n = int(3.4 * SR)
    t = np.linspace(0, 1, n)
    cough = np.interp(t, [0, 0.08, 0.16, 0.22, 0.30, 0.38, 0.44, 0.52, 0.60, 0.68, 0.82, 1.0], [1, 0.9, 0.15, 1.0, 0.7, 0.1, 0.8, 0.45, 0.05, 0.4, 0.12, 0])[:, None]
    fall = tone(3.4, 74, 23, (0.8, 0.6, 0.42, 0.28, 0.16, 0.09), ((0, 1), (1, 1)), 0.03) * 0.6 + noise(3.4, 70, 1300, r, ((0, 1), (0.6, 0.7), (1, 0.2))) * 0.6
    out["dying"] = (room(lay(3.9, (0, 0.9, (fall * cough).astype(np.float32)), *[(k, g, rec(M1 + "timpsnare_fff", 0.5, -9, 45, 1500)) for k, g in ((0.62, 0.5), (1.40, 0.42), (2.22, 0.3))], (3.2, 0.5, clunk(-6))), 0.24, 1.8, 0.8, 0.35), -4)
    # the lamps go: four relays drop one after the other, the current runs down
    out["lights_out"] = (room(lay(2.8, (0, 0.95, clunk(0)), (0.42, 0.85, clunk(-1)), (0.78, 0.8, clunk(1)), (1.04, 0.9, clunk(-3)), (0.02, 0.34, tone(2.2, 208, 39, (0.6, 0.4, 0.26, 0.15), ((0, 0.9), (0.3, 0.7), (1, 0)), 0.004)), (0.02, 0.12, noise(1.6, 900, 4200, r, ((0, 0.8), (1, 0))))), 0.36, 1.9, 0.9, 0.4), -4)
    # the alarm: a small speaker in a big hall, two notes
    horn = lambda f: cut(tone(0.36, f, f * 0.985, (1.0, 0.45, 0.5, 0.18, 0.2), ((0, 0), (0.05, 1), (0.75, 0.9), (1, 0)), 0.002), 320, 2700)
    pair = lay(1.0, (0, 0.8, horn(440.0)), (0.42, 0.8, horn(349.2)))
    out["alarm"] = (room(lay(4.6, (0, 0.8, pair), (1.36, 0.75, pair), (2.72, 0.65, pair), (4.08, 0.35, horn(440.0)[: int(0.36 * SR)])), 0.55, 1.6, 0.8, 0.55, 0.012), -11)
    # falling: it grows until the ground
    up = lambda x, p: (x * (np.linspace(0, 1, len(x)) ** p)[:, None]).astype(np.float32)
    shake = lay(4.8, *[(0.35 * i + 0.09 * (i % 4), 0.10 + 0.055 * i, rec(M1 + "metal_hit%d" % (9, 5, 11, 7, 3, 14, 10, 2, 13, 4, 6, 9)[i], 0.6, (-10, -6, -12, -8, -4, -9, -11, -5, -7, -10, -13, -6)[i], 60, 2600)) for i in range(12)])
    out["fall"] = (lay(4.8, (0, 0.8, up(noise(4.7, 34, 330, r, ((0, 1), (1, 1))), 1.2)), (0, 0.34, up(tone(4.7, 38, 71, (0.8, 0.6, 0.4, 0.25, 0.12), ((0, 1), (1, 1)), 0.02), 1.4)), (0, 0.20, up(noise(4.7, 500, 2600, r, ((0, 1), (1, 1))), 2.2)), (0, 0.55, shake)), -3)
    # the ground: the blow, a long scrape over stone, gravel, and it stands
    grind = E._repitch(cut(E.load(os.path.join(SAMPLES, M1 + "chaingrindLoop.wav"))[0], 40, 1500), 2 ** (-11 / 12) * E.load(os.path.join(SAMPLES, M1 + "chaingrindLoop.wav"))[1] / SR, int(3.0 * SR))
    grind = grind / (np.abs(grind).max() + 1e-9) * np.interp(np.linspace(0, 1, len(grind)), [0, 0.05, 0.55, 0.85, 1], [0.3, 1, 0.75, 0.35, 0])[:, None]
    stone = lay(2.9, *[(0.36 * i, 0.8 * 0.88 ** i, rec(M1 + ("brick_scrape" if i % 2 else "brick_scrape2"), 0.9, -12 + (i % 3), 50, 2600, a=0.05, b=0.4)) for i in range(7)])
    gravel = crackle(4.6, 170, r, 700, 6000) * np.interp(np.linspace(0, 1, int(4.6 * SR)), [0, 0.03, 0.45, 0.62, 1], [0.6, 1, 0.55, 0.22, 0])[:, None]
    out["crash"] = (room(lay(6.4, (0, 1.0, boom(-8, 2.8)), (0.01, 0.62, plate(-16, 1.8)), (0.02, 0.55, hull(-12, 3.6, 700)), (0.0, 0.5, rec(M1 + "timpsnare_fff", 1.4, -12, 40, 900)), (0.10, 0.50, grind.astype(np.float32)), (0.06, 0.55, stone), (0.02, 0.36, gravel), (0.86, 0.45, boom(-5, 1.6, 6)), (2.62, 0.7, boom(-9, 2.0, 6)), (2.62, 0.45, plate(-18, 1.6)), (2.66, 0.3, hull(-15, 2.8, 520))), 0.34, 2.8, 1.6, 0.35, 0.02), -1.5)
    # coming to: a thin ring that goes, a slow heart, breath
    n = int(9.0 * SR)
    ring = np.sin(2 * np.pi * 3260 * np.arange(n) / SR) * np.exp(-np.arange(n) / SR / 2.6) + 0.5 * np.sin(2 * np.pi * 3271 * np.arange(n) / SR) * np.exp(-np.arange(n) / SR / 3.2)
    ring = np.stack([ring, ring], 1).astype(np.float32)
    beat = lay(0.6, (0, 0.9, rec(SKIN + "EthnicLargeHand_hit_mp_4", 0.3, -15, 26, 170)), (0.27, 0.62, rec(SKIN + "EthnicLargeHand_hit_mp_4", 0.28, -13, 26, 170)))
    puffs = lambda d, lo, hi: noise(d, lo, hi, r, ((0, 0), (0.45, 1), (0.7, 0.7), (1, 0)))
    out["coming_to"] = (lay(9.0, (0, 0.10, ring), *[(0.5 + 1.12 * i, 0.9 * 0.88 ** i, beat) for i in range(6)], *[(k, g, puffs(w, a, b)) for k, g, w, a, b in ((1.7, 0.16, 1.1, 500, 2300), (3.1, 0.22, 1.5, 260, 1300), (5.2, 0.14, 1.0, 500, 2300), (6.4, 0.18, 1.5, 260, 1300))]), -7)
    # a lamp comes back: the relay, two tries, then it hums
    n = int(1.3 * SR)
    t = np.arange(n) / SR
    buzz = tone(1.3, 100, 100, (0.5, 0.6, 0.3, 0.4, 0.2, 0.3, 0.1, 0.2), ((0, 1), (1, 1))) * np.interp(t, [0, 0.05, 0.10, 0.12, 0.24, 0.26, 0.34, 0.36, 0.5, 0.55, 1.3], [0, 0.9, 0.8, 0, 0, 1, 0.8, 0, 0, 0.8, 0])[:, None]
    out["lamp_on"] = (room(lay(1.5, (0, 0.9, clunk(1)), (0.06, 0.16, buzz.astype(np.float32)), (0.12, 0.10, rec(M1 + "glass_break4", 0.05, 3, 1500, 8000)), (0.32, 0.12, rec(M1 + "glass_break4", 0.05, 5, 1500, 8000))), 0.30, 1.6, 0.6, 0.5), -8)
    # up from the floor: the suit, a knee, a boot
    cloth = lambda d: noise(d, 260, 2100, r, ((0, 0), (0.3, 1), (0.6, 0.5), (0.8, 0.9), (1, 0)))
    out["rise"] = (room(lay(2.1, (0, 0.34, cloth(0.9)), (0.55, 0.8, rec(SKIN + "EthnicLargeHand_hit_pp_1", 0.26, -5, 40, 600)), (0.85, 0.30, cloth(0.7)), (1.45, 0.9, rec(SKIN + "EthnicLargeHand_hit_pp_3", 0.24, -2, 45, 760)), (1.455, 0.16, rec(M1 + "metal_hit11", 0.22, -8, 90, 900))), 0.18, 1.1, 0.5, 0.4), -9)
    return out


# --- the visitors speak --------------------------------------------------------------------------------

VOWELS = {"a": (820, 1250, 2700), "e": (480, 1850, 2650), "i": (300, 2250, 3050), "o": (500, 880, 2500), "u": (330, 760, 2300)}
MOUTHS = {
    # instrument, its note, mouth size, length, how far the note falls, breath
    "zib": ([("clarinet", 57, 1.0), ("flute", 69, 0.28)], 0.94, 0.40, -1.6, 0.05),
    "zub": ([("bass", 40, 1.0), ("horn", 52, 0.75)], 0.70, 0.52, -2.4, 0.03),
    "zab": ([("flute", 76, 1.0), ("violin", 64, 0.40)], 1.34, 0.30, 2.2, 0.06),
}


def voice():
    """An instrument with a mouth: a held note, bent like speech and shaped by
    the hollows of a throat that opens and closes."""
    out = {}
    r = rng(43)
    for who, (players, size, dur, bend, breath) in MOUTHS.items():
        for vi, (v, forms) in enumerate(VOWELS.items()):
            n = int(dur * SR)
            t = np.linspace(0, 1, n)
            y = np.zeros((n, 2), np.float32)
            for inst, note, g in players:
                z = E._nearest(inst, note, 0)
                x, sr = E._sample(z)
                a = int((z["on"] + 1.1 + 0.23 * vi) * sr)
                semi = note - z["root"] + bend * (t ** 1.4) + 1.3 * np.exp(-t * 14) * (-1 if bend > 0 else 1) + 0.12 * np.sin(2 * np.pi * 5.6 * t * dur) + (vi - 2) * 0.35
                pos = a + np.cumsum(2 ** (semi / 12) * sr / SR)
                s = np.stack([ndimage.map_coordinates(x[:, c], [pos], order=3, mode="nearest") for c in (0, 1)], axis=1)
                y += (s / (np.sqrt((s ** 2).mean()) + 1e-9) * g).astype(np.float32)
            y += r.normal(0, 1, (n, 2)).astype(np.float32) * breath
            # the throat: three hollows, from almost shut to the vowel and back
            opened = np.zeros_like(y)
            shut = np.zeros_like(y)
            for fi, f in enumerate(forms):
                for tgt, ff, q in ((opened, f * size, (5, 9, 11)[fi]), (shut, (260, 820, 2300)[fi] * size, 4)):
                    b, a2 = signal.iirpeak(min(ff, SR * 0.45) / (SR / 2), q)
                    tgt += signal.lfilter(b, a2, y, axis=0) * (1.0, 0.85, 0.5)[fi]
            k = np.clip(np.interp(t, [0, 0.16, 0.7, 1.0], [0.0, 1.0, 0.9, 0.25]), 0, 1)[:, None]
            w = opened * k + shut * (1 - k) + y * 0.05
            w *= np.interp(t, [0, 0.07, 0.35, 0.72, 1.0], [0, 1.0, 0.85, 0.55, 0.0])[:, None]
            out["%s_%s" % (who, v)] = (room(w.astype(np.float32), 0.07, 0.7, 0.18, 0.5), -5)
    return out


GROUPS = {"ui": ("ui", ui, 5), "bench": ("bench", bench, 5), "fine": ("bench", fine, 5), "room": ("room", roomy, 4), "gifts": ("ui", gifts, 5), "drone": ("ui", drone, 5), "jets": ("room", loops, 5), "film": ("film", film, 5), "voice": ("voice", voice, 5)}


def save(path, x, peak_db, q):
    x = x - x.mean(axis=0)
    x = x / (np.abs(x).max() + 1e-9) * 10 ** (peak_db / 20)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    wav = path[:-4] + "_raw.wav"
    sf.write(wav, x, SR, subtype="PCM_24")
    subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", str(q), path], check=True)
    os.remove(wav)


if __name__ == "__main__":
    for g in sys.argv[2:] or GROUPS:
        folder, fn, q = GROUPS[g]
        for name, (x, db) in fn().items():
            save(os.path.join(sys.argv[1], folder, name + ".ogg"), x, db, q)
            print("%s/%s %.2f s" % (folder, name, len(x) / SR), flush=True)
