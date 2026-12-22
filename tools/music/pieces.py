"""The music of the Eklips: six pieces and three short figures, written for this
game. They share one tune (a fifth up, a step back, then the long way down),
and the Zuva pieces use the overtone row, because on Zuva the stones sing.

Usage: pieces.py <folder> [name ...]
"""
import sys
import time

import numpy as np

from engine import SR, Mix, load, write, SAMPLES, hz
import os

LETTER = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def N(s):
    """'Bb3' -> midi, C4 = 60."""
    v = LETTER[s[0]]
    i = 1
    while s[i] in "#b":
        v += 1 if s[i] == "#" else -1
        i += 1
    return v + 12 * (int(s[i:]) + 1)


def L(s):
    return [N(x) for x in s.split()]


class Clock:
    """Beats to seconds. A phrase leans forward a little in its middle and
    takes its time at the end, like somebody playing for nobody."""

    def __init__(self, bpm, meter, bars, phrase=4, lean=0.022, breath=0.075, slow=()):
        n = int(bars * meter * 16) + 16
        b = np.arange(n) / 16.0
        w = (b / (phrase * meter)) % 1.0
        f = 1.0 + lean * np.sin(np.pi * w) - breath * np.clip((w - 0.80) / 0.20, 0, 1) ** 2
        for a, z, k in slow:                       # bars a..z slow down to k
            x = np.clip((b / meter - a) / max(1e-6, z - a), 0, 1)
            f *= 1.0 + (k - 1.0) * x * x * (3 - 2 * x) * (b / meter < z)
        self.t = np.concatenate([[0.0], np.cumsum(60.0 / (bpm * f) / 16.0)])
        self.meter = meter

    def at(self, bar, beat=0.0):
        return float(np.interp((bar * self.meter + beat) * 16.0, np.arange(len(self.t)), self.t))

    def span(self, bar, beat, beats):
        return self.at(bar, beat + beats) - self.at(bar, beat)


def tune(m, c, bar, line, inst="piano", up=0, vel=0.62, legato=1.25, layer=1, shape=None, swell=None, **kw):
    """`line`: one string per bar, 'D4:1 A4:2'; '-:1' is a rest."""
    total = len(line)
    for i, s in enumerate(line):
        beat = 0.0
        for w in s.split():
            p, d = w.split(":")
            d = float(d)
            if p != "-":
                x = (i + beat / c.meter) / max(1, total)
                v = vel * (0.80 + 0.28 * np.sin(np.pi * min(1.0, x * 1.12))) if shape is None else vel * float(np.interp(x, np.linspace(0, 1, len(shape)), shape))
                v *= 1.05 if beat == 0 or d >= 2 else 0.90
                v *= 1.0 + m.rng.normal(0, 0.035)
                t, dur = c.at(bar + i, beat), c.span(bar + i, beat, d) * legato
                if inst in ("piano", "harp", "pizz", "glock", "marimba"):
                    m.hit(inst, N(p) + up, t, dur, v, layer=layer, release=0.9, tone=(1500 + 2600 * v) if inst == "piano" else None)
                else:
                    m.hold(inst, N(p) + up, t, dur, [v * k for k in (swell or [0.75, 1.0, 0.85])], **kw)
            beat += d


def roll(m, c, bar, chords, pattern, inst="piano", vel=0.34, ring=1.0, layer=0):
    """Broken chords. A pattern names which note of the chord falls on which beat."""
    for i, ch in enumerate(chords):
        notes = L(ch)
        pat = pattern[i % len(pattern)]
        for beat, k in pat:
            if k < len(notes):
                v = vel * (1.12 if beat == 0 else 0.86) * (1.0 + m.rng.normal(0, 0.05))
                t = c.at(bar + i, beat)
                m.hit(inst, notes[k], t, (c.at(bar + i + 1) - t) * ring, v, layer=layer, release=1.1, tone=(1200 + 2000 * v) if inst == "piano" else None)


def pad(m, c, bar, chords, voices, beats=None, curve=None, peak=0.6, attack=1.0, release=1.7, breath=0.30):
    """Held chords: `voices` says which instrument plays which note. Every chord
    swells and gives way (`breath`); a note that stays in the next chord is not
    struck again but only breathes."""
    n = len(chords)
    at = 0.0
    for i, ch in enumerate(chords):
        d = beats[i] if beats else c.meter
        notes = L(ch)
        a = np.interp(i / max(1, n), np.linspace(0, 1, len(curve)), curve) if curve else 1.0
        b = np.interp((i + 1) / max(1, n), np.linspace(0, 1, len(curve)), curve) if curve else 1.0
        for k, inst in enumerate(voices):
            if k >= len(notes) or inst is None:
                continue
            t = c.at(bar, at)
            top = peak * (a + b) * 0.55
            m.hold(inst, notes[k], t, c.span(bar, at, d) + 0.45, [peak * a * (1 - breath), top * 0.95, top, peak * b * (1 - breath)], attack=attack * (2.2 if i == 0 else 1.0), release=release)
        at += d


def air(m, seconds, gain=-16.0):
    """The bellows of the organ, very far away: the room is never quite silent."""
    x, sr = load(os.path.join(SAMPLES, "vsco/Keys/Organ/Rode_Blower.wav"))
    x = x[int(2 * sr): int(34 * sr)]
    x = x / (np.sqrt((x ** 2).mean()) + 1e-9) * 0.1
    n = int(seconds * SR)
    f = int(3 * SR)
    out = np.zeros((n + len(x), 2), np.float32)
    at = 0
    up = np.linspace(0, 1, f)[:, None]
    while at < n:
        y = x.copy()
        y[:f] *= np.sqrt(up)
        y[-f:] *= np.sqrt(up[::-1])
        out[at:at + len(y)] += y
        at += len(y) - f
    out = out[:n]
    out[: 2 * f] *= np.linspace(0, 1, 2 * f)[:, None]
    m.seat("air", gain=gain).add(out, 0.0)


# --- the tune ---------------------------------------------------------------------------------

TUNE = ["D4:1 A4:2", "G4:2 E4:1", "F4:3", "E4:1 C4:2",
        "D4:1 A4:2", "C5:2 B4:1", "A4:3", "G4:2 -:1",
        "F4:1 C5:2", "B4:2 G4:1", "A4:1 E4:2", "F4:3",
        "G4:1 D4:2", "E4:2 C4:1", "D4:3", "-:3"]
LEFT = ["D2 A2 F3", "E2 C3 G3", "Bb1 F2 D3 A3", "A1 E2 C3 G3", "F2 A2 D3", "B1 G2 D3", "F2 C3 E3", "C2 G2 D3 E3",
        "F2 C3 A3", "G2 D3 G3", "A2 E3 G3", "Bb1 F2 D3 A3", "G1 D2 Bb2 A3", "C2 G2 E3", "D2 A2 E3", "D2 A2"]
STRINGS = ["F3 A3 D4", "E3 G3 C4", "D3 A3 D4", "E3 G3 C4", "F3 A3 D4", "D3 G3 D4", "E3 A3 C4", "E3 G3 D4",
           "F3 A3 C4", "G3 B3 D4", "E3 G3 C4", "F3 A3 D4", "G3 Bb3 D4", "E3 G3 C4", "E3 A3 D4", "D3 A3 D4"]
LOW = ["D2", "E2", "Bb1", "A1", "F2", "B1", "F2", "C2", "F2", "G2", "A1", "Bb1", "G1", "C2", "D2", "D2"]
P1 = [(0, 0), (0.5, 1), (1, 2)]
P2 = [(0, 0), (1, 1), (1.5, 2)]
P3 = [(0, 0), (0.5, 1), (1, 2), (2, 3), (2, 1)]
P4 = [(0, 0), (0.5, 1), (1, 2), (1.5, 3), (2.5, 1)]


def eklips():
    """Cover and quiet hours: the tune, first alone, then with the strings."""
    bars = 61
    c = Clock(54, 3, bars + 6, slow=((55, 61, 0.80),))
    m = Mix(c.at(bars) + 9.0, 11)
    air(m, c.at(bars) + 7)
    # intro: the first interval, again and again, and something high answers
    m.hold("bass", N("D2"), 0.4, c.at(8) + 1, [0.10, 0.34, 0.42, 0.30], attack=3.0, release=3.0, layers=(0,))
    m.hold("organ", N("D2"), c.at(2), c.at(8) - c.at(2) + 1, [0.05, 0.26, 0.24], attack=3.5, release=3.0)
    for b, s, v in ((1, "D4:1 A4:2", 0.50), (3, "G4:1 E4:2", 0.46), (5, "D4:1 A4:2", 0.52), (6, "C5:3", 0.44)):
        tune(m, c, b, [s], vel=v, legato=2.2, shape=[1, 1])
    for b, beat, p, v in ((2, 1.5, "A5", 0.30), (2, 2.5, "E6", 0.22), (4, 1.5, "G5", 0.26), (4, 2.5, "D6", 0.22), (7, 0.0, "A5", 0.24), (7, 1.0, "E5", 0.20)):
        m.hit("glass", N(p), c.at(b, beat), 4.0, v, late=0.03)
    # the tune
    tune(m, c, 8, TUNE, vel=0.64)
    roll(m, c, 8, LEFT, [P1, P2, P3, P1, P1, P2, P1, P3, P1, P2, P1, P4, P3, P1, P1, P2])
    for b, beat, p in ((22, 1.5, "E5"), (23, 0.5, "A5"), (23, 1.5, "G5")):
        m.hit("glass", N(p), c.at(b, beat), 4.5, 0.24, late=0.03)
    # the middle: the cellos have it, leaning on every bar
    mid = ["D4:3", "C4:2 A3:1", "Bb3:3", "A3:2 F3:1", "G3:2 Bb3:1", "D4:3", "F4:2 E4:1", "C4:3", "D4:1 F4:2", "E4:2 C4:1", "D4:3", "E4:3"]
    tune(m, c, 24, mid, inst="cello", vel=0.86, legato=1.08, swell=[0.72, 1.0, 0.82], attack=0.35, release=0.8)
    pad(m, c, 24, ["F3 A3 F4", "F3 A3 C4", "F3 Bb3 D4", "F3 A3 D4", "G3 Bb3 D4", "F3 Bb3 D4", "G3 Bb3 F4", "A3 C4 F4", "Bb3 D4 F4", "G3 C4 E4", "A3 D4 F4", "A3 D4 E4"],
        ["viola", "viola", "violin"], curve=[0.45, 0.62, 0.8, 1.0, 0.78], peak=0.62)
    pad(m, c, 24, ["Bb1", "A1", "G1", "F1", "Eb2", "D2", "C2", "F2", "Bb1", "C2", "D2", "A1"], ["bass"], curve=[0.5, 0.7, 1.0, 0.8], peak=0.6)
    pad(m, c, 24, ["Bb1 F2", "A1 F2", "G1 D2", "F1 C2", "Eb2 Bb2", "D2 Bb2", "C2 G2", "F2 C3", "Bb1 F2", "C2 G2", "D2 A2", "A1 E2"], ["organ", "organ"], curve=[0.2, 0.5, 0.9, 0.7], peak=0.42, attack=1.3)
    for i, p in enumerate(["A5", "F5", "G5", "A5", "D5", "F5", "Bb5", "A5", "F5", "G5", "A5", "E5"]):
        m.hit("piano", N(p), c.at(24 + i, 1.5 if i % 3 else 1.0), 3.0, 0.27 + 0.01 * i, layer=0, release=1.2, tone=2000)
        if i % 2:
            m.hit("piano", N(p) - 5 if p != "F5" else N("C5"), c.at(24 + i, 2.5), 2.6, 0.22, layer=0, release=1.2, tone=1900)
    # the tune again, an octave higher, carried by everybody, still quiet
    tune(m, c, 36, TUNE, up=12, vel=0.60, layer=1)
    tune(m, c, 36, TUNE[:14], inst="harp", vel=0.30, layer=0)
    roll(m, c, 36, LEFT, [P3, P1, P4, P1, P3, P1, P1, P3, P4, P1, P1, P4, P3, P1, P1, P2], vel=0.32)
    pad(m, c, 36, STRINGS, ["viola", "viola", "violin"], curve=[0.5, 0.66, 1.0, 0.7, 0.35], peak=0.60)
    pad(m, c, 36, LOW, ["bass"], curve=[0.5, 0.7, 1.0, 0.7, 0.4], peak=0.58)
    pad(m, c, 44, STRINGS[8:14], ["organ", "organ", "organ"], curve=[0.3, 1.0, 0.4], peak=0.34, attack=1.4)
    # and only the first interval is left
    m.hold("bass", N("D2"), c.at(52), c.at(60) - c.at(52), [0.30, 0.36, 0.20, 0.05], attack=2.0, release=4.0, layers=(0,))
    m.hold("cello", N("A2"), c.at(52), c.at(59) - c.at(52), [0.25, 0.34, 0.18, 0.05], attack=2.0, release=4.0, layers=(0,))
    for b, s, v in ((53, "D4:1 A4:2", 0.48), (55, "G4:1 E4:2", 0.40), (57, "D4:1 A4:2", 0.36)):
        tune(m, c, b, [s], vel=v, legato=2.4, shape=[1, 1])
    for k, p in enumerate(["D3", "A3", "E4", "A4"]):
        m.hit("piano", N(p), c.at(59, 0.28 * k), 7.0, 0.30 - 0.02 * k, layer=0, release=2.5, tone=1700)
    m.hit("glass", N("E6"), c.at(59, 2.4), 6.0, 0.18)
    return m.finish(wet=1.05, room=4.8, fade_out=5.0)


def bosluk():
    """Walking about: a slow chorale of strings, a horn far outside."""
    c = Clock(45, 6, 40, phrase=2, lean=0.012, breath=0.05)
    m = Mix(c.at(29) + 8.0, 23)
    air(m, c.at(29) + 6, -18)
    one = ["D2 A2 F3 D4 A4", "Bb1 Bb2 F3 D4 A4", "G1 Bb2 F3 D4 A4", "C2 G2 E3 C4 G4", "A1 C3 F3 C4 A4", "Eb2 Bb2 G3 D4 Bb4", "D2 Bb2 F3 D4 Bb4", "A1 A2 E3 D4 A4"]
    who = ["bass", "cello", "viola", "viola", "violin"]
    pad(m, c, 1, one, who, curve=[0.24, 0.45, 0.62, 0.85, 0.6, 1.0, 0.7, 0.38], peak=0.85, attack=1.9, release=2.6, breath=0.5)
    m.hold("bass", N("D2"), 0.3, c.at(1) + 1.5, [0.05, 0.3, 0.4], attack=3.0, release=2.0, layers=(0,))
    # the second time the cellos sing the tune at half speed, the harp counts the bars
    slow = ["D3:2 A3:4", "G3:4 E3:2", "F3:6", "E3:2 C3:4", "D3:2 A3:4", "C4:4 Bb3:2", "A3:6", "E3:6"]
    tune(m, c, 9, slow, inst="cello", vel=0.95, legato=1.06, swell=[0.7, 1.0, 0.8], attack=0.5, release=1.2)
    pad(m, c, 9, ["D2 F3 D4 A4", "C2 E3 C4 G4", "Bb1 F3 D4 A4", "A1 E3 C4 G4", "F1 F3 C4 A4", "Eb2 G3 Bb3 G4", "D2 F3 A3 F4", "A1 E3 A3 E4"],
        ["bass", "viola", "viola", "violin"], curve=[0.34, 0.62, 0.5, 0.8, 1.0, 0.75, 0.32], peak=0.62, attack=1.8, release=2.4, breath=0.45)
    for i, ps in enumerate(["D3 A4 E5", "C3 G4 D5", "Bb2 F4 A4", "A2 E4 G4", "F2 C4 A4", "Eb3 Bb4 D5", "D3 A4 F5", "A2 E4 B4"]):
        for k, p in enumerate(ps.split()):
            m.hit("harp", N(p), c.at(9 + i, [0, 1.5, 3.5][k]), 6.0, 0.36 - 0.05 * k, release=1.5, late=0.02)
    # out of the window: the chords step sideways where they do not belong
    far = ["D2 A2 F3 D4 A4", "Db2 Bb2 F3 Db4 Bb4", "Gb1 Bb2 F3 Db4 Bb4", "F1 C3 F3 C4 A4", "Eb2 Bb2 G3 D4 A4", "C2 G2 G3 D4 G4", "Bb1 Bb2 F3 D4 F4", "A1 A2 E3 C4 E4"]
    pad(m, c, 17, far, who, curve=[0.36, 0.7, 1.1, 0.8, 0.95, 0.55, 0.38, 0.25], peak=0.92, attack=1.8, release=2.6, breath=0.5)
    pad(m, c, 18, ["Db2", "Gb2", "F2", "Eb2"], ["organ"], curve=[0.4, 1.0, 0.8, 0.4], peak=0.42, attack=2.2, release=3.0)
    for b, beat, p, v in ((18, 3.0, "F5", 0.30), (19, 4.0, "Bb5", 0.26), (21, 3.0, "A5", 0.30), (22, 4.5, "D6", 0.22)):
        m.hit("glass", N(p), c.at(b, beat), 5.5, v, late=0.04)
    # the horn asks the first two notes of the tune
    m.hold("bass", N("D2"), c.at(25), c.at(29) - c.at(25) + 1, [0.32, 0.42, 0.34, 0.1], attack=2.0, release=4.5, layers=(0,))
    m.hold("cello", N("A2"), c.at(25), c.at(28) - c.at(25) + 2, [0.25, 0.4, 0.3, 0.1], attack=2.4, release=4.5, layers=(0,))
    m.hold("violin", N("E5"), c.at(25, 3), c.at(28) - c.at(25), [0.05, 0.22, 0.16, 0.04], attack=3.0, release=4.0, layers=(0,))
    for b, beat, p, d, v in ((25, 1, "D3", 1.4, 0.5), (25, 2.4, "A3", 4.5, 0.62), (27, 1, "D3", 1.4, 0.40), (27, 2.4, "G3", 5.0, 0.46)):
        m.hold("horn", N(p), c.at(b, beat), c.span(b, beat, d), [v * 0.7, v, v * 0.6], attack=0.25, release=1.6, layers=(0,))
    return m.finish(wet=1.2, room=5.6, fade_out=6.0, seed=7)


def tezgah():
    """Work: a small wheel of wood and harp that never lines up with itself."""
    bars = 50
    c = Clock(82, 5, bars + 4, phrase=4, lean=0.008, breath=0.012, slow=((46, 50, 0.86),))
    m = Mix(c.at(bars) + 8.0, 31)
    fields = ["D2 A2 D3 E3 G3 A3 D4 E4 G4 A4", "Bb1 F2 D3 F3 A3 C4 D4 F4 A4 C5", "G1 D2 D3 G3 A3 B3 D4 E4 A4 B4", "F1 C2 C3 G3 A3 C4 E4 G4 A4 C5",
              "D2 A2 D3 E3 A3 B3 D4 E4 A4 B4", "C2 G2 C3 E3 G3 B3 D4 E4 G4 B4"]
    order = [0, 0, 1, 2, 3, 0, 5, 1, 2, 4, 4, 0]
    wood = [(0, 0), (1.5, 2), (2.5, 4), (4, 3)]
    wood_b = [(0, 0), (1.0, 3), (2.5, 2), (3.5, 5)]
    harp = [(0.5, 5), (2.0, 7), (3.0, 6), (4.5, 8)]            # four against five
    harp_b = [(0.5, 6), (1.5, 8), (3.0, 5), (4.0, 7)]
    for b in range(bars - 2):
        f = L(fields[order[min(b // 4, len(order) - 1)]])
        grow = float(np.interp(b, [0, 6, 20, 30, 40, 47], [0.45, 0.8, 0.9, 1.0, 0.8, 0.4]))
        for beat, k in (wood if b % 4 < 3 else wood_b):
            m.hit("marimba", f[k], c.at(b, beat), 1.6, 0.50 * grow * (1.15 if beat == 0 else 0.85) * (1 + m.rng.normal(0, 0.10)), release=0.5, late=0.011)
        if b >= 4:
            for beat, k in (harp if b % 3 else harp_b):
                if m.rng.random() < 0.90:
                    m.hit("harp", f[k], c.at(b, beat), 2.6, 0.38 * grow * (1 + m.rng.normal(0, 0.12)), release=0.8, late=0.012)
        if b >= 12 and b % 2:
            m.hit("pizz", f[1], c.at(b, 2.0), 1.4, 0.42 * grow, layer=0, release=0.3)
        if b >= 8 and b % 4 == 3:
            m.hit("glass", f[9] + 12, c.at(b, 1.0 + (b % 3)), 4.0, 0.20, late=0.03)
    haze = ["D3 A3 E4", "D3 A3 E4", "F3 A3 D4", "G3 B3 D4", "E3 A3 C4", "D3 A3 E4", "E3 G3 D4", "F3 A3 C4", "D3 G3 B3", "E3 A3 D4", "E3 A3 B3", "D3 A3 E4"]
    pad(m, c, 4, haze[1:], ["cello", "viola", "violin"], beats=[20] * 11, curve=[0.2, 0.5, 0.6, 0.9, 1.0, 0.7, 0.3], peak=0.24, attack=4.5, release=4.0)
    pad(m, c, 8, ["Bb1", "G1", "F1", "D2", "C2", "Bb1", "G1", "D2", "D2"], ["bass"], beats=[20] * 9, curve=[0.4, 0.8, 1.0, 0.8, 0.4], peak=0.36, attack=2.5, release=3.0)
    # bits of the tune, thought about rather than played
    for b, s in ((9, ["-:1 D4:1 A4:3", "-:1 G4:1.5 E4:2.5"]), (17, ["-:2 F4:1 C5:2", "B4:2 G4:3", "-:1 A4:1 E4:3"]), (25, ["-:1 D5:1 A5:3", "-:1 G5:2 E5:2", "F5:5"]),
                 (33, ["-:1 G4:1 D4:3", "E4:2 C4:3", "D4:5"]), (41, ["-:1 D4:1 A4:3", "-:2 G4:3"])):
        tune(m, c, b, s, vel=0.56, legato=1.8, shape=[1.0, 0.9])
    for k, p in enumerate(["D2", "A2", "E3", "A3", "D4"]):
        m.hit("harp", N(p), c.at(48, 0.35 * k), 6.0, 0.36, release=2.0)
    m.hit("piano", N("A4"), c.at(48, 2.5), 6.0, 0.34, release=2.0, tone=1900)
    return m.finish(wet=0.9, room=3.8, fade_out=4.5, seed=11)


def over(k, base="D2"):
    """The k-th overtone of a low D: the row the stones of Zuva sing in."""
    return N(base) + 12.0 * np.log2(k)


def taslarin_dili():
    """Zuva: nothing here is tuned like a piano. A clarinet hums what Ziravi hums."""
    end = 186.0
    m = Mix(end + 8, 41)
    air(m, end + 4, -17)
    for a, b, g in ((0.5, 62, 0.42), (56, 124, 0.50), (118, end, 0.44)):
        m.hold("bass", over(1), a, b - a, [0.3 * g, g, g, 0.4 * g], attack=6.0, release=6.0, layers=(0,))
        m.hold("cello", over(3) - 12, a + 3, b - a - 3, [0.2 * g, 0.8 * g, 0.7 * g, 0.2 * g], attack=7.0, release=6.0, layers=(0,))
        m.hold("organ", over(2), a + 9, b - a - 12, [0.1 * g, 0.5 * g, 0.42 * g, 0.1 * g], attack=8.0, release=7.0)
    # bowls, rubbed: slow, never two at the same time for long
    t = 7.0
    for k, d, v in ((6, 9, .30), (9, 8, .24), (7, 10, .28), (11, 9, .22), (6, 9, .26), (10, 9, .22), (8, 9, .24), (13, 9, .17), (7, 11, .28), (11, 10, .22), (9, 9, .24), (12, 9, .18),
                    (6, 11, .28), (7, 9, .25), (10, 10, .22), (11, 10, .20), (9, 9, .22), (6, 12, .26)):
        m.hold("glass", over(k), t, d, [v])
        t += d * 0.93 + float(m.rng.uniform(0.4, 1.6))
    # the hummed line, in breaths; (overtone, seconds)
    lines = [(24.0, [(8, 1.1), (9, 0.7), (11, 2.6), (10, 0.9), (9, 3.4)]),
             (38.5, [(12, 1.3), (11, 0.8), (9, 2.4), (10, 0.8), (8, 3.8)]),
             (68.0, [(8, 0.9), (9, 0.7), (11, 1.9), (12, 1.0), (14, 2.8), (12, 0.8), (11, 3.2)]),
             (84.5, [(13, 1.4), (12, 0.8), (11, 0.8), (9, 2.6), (10, 0.9), (9, 0.6), (8, 4.2)]),
             (128.0, [(8, 1.1), (9, 0.8), (11, 2.8), (10, 0.9), (9, 1.4), (7, 1.1), (8, 4.6)]),
             (147.0, [(12, 1.4), (11, 0.9), (9, 1.1), (8, 5.4)])]
    for at, notes in lines:
        for i, (k, d) in enumerate(notes):
            v = 0.62 * (0.8 + 0.35 * np.sin(np.pi * (i + 0.6) / len(notes)))
            m.hold("clarinet", over(k, "D3"), at, d + 0.22, [v * 0.72, v, v * (0.35 if i == len(notes) - 1 else 0.85)], attack=0.16 if i else 0.4, release=0.35 if i < len(notes) - 1 else 1.4, layers=(0, 1))
            at += d * (1 + m.rng.normal(0, 0.05))
    # plucked stones answer in the pauses
    for at, ks in ((17, (8, 12, 11)), (34.2, (9, 14, 11, 12)), (50, (6, 8, 11, 14)), (60, (12, 11, 9)), (79.5, (8, 11, 14, 16)), (99, (7, 9, 11, 14, 16)), (108, (12, 9, 8)), (117, (6, 11, 9)),
                   (139.5, (8, 11, 12)), (158.5, (9, 11, 14, 16)), (170, (12, 11, 9, 8))):
        for i, k in enumerate(ks):
            m.hit("harp", over(k, "D3"), at + i * (0.62 + 0.08 * i), 5.0, 0.40 - 0.03 * i, release=1.6, late=0.03)
    # the big stone, three times
    for at, v in ((2.0, 0.30), (63.0, 0.34), (122.0, 0.30)):
        x, sr = load(os.path.join(SAMPLES, "vsco/VSCO 1 Percussion/varMetal/Gong/gong_hit_ppp.wav"))
        i = int(np.argmax(np.abs(x).max(axis=1) > np.abs(x).max() * 0.02))
        x = x[i:]
        x = x / np.abs(x).max() * v
        r = min(len(x), int(2.5 * SR))
        x[-r:] *= np.linspace(1, 0, r)[:, None]
        m.track("metal").add(x, at)
    # behind it the strings remember the tune, in the same strange tuning
    for at, k, d in ((100, 8, 7), (106.5, 12, 9), (115, 11, 7), (121.5, 9, 10)):
        m.hold("viola", over(k), at, d, [0.15, 0.40, 0.2], attack=2.4, release=2.6, layers=(0,))
        m.hold("violin", over(k, "D3"), at + 0.3, d, [0.1, 0.30, 0.14], attack=2.8, release=2.6, layers=(0,))
    return m.finish(wet=1.25, room=6.2, fade_out=7.0, seed=19)


def kusak():
    """The window and the belt: an organ breathing, almost nothing else."""
    c = Clock(40, 4, 34, phrase=2, lean=0.01, breath=0.04)
    m = Mix(c.at(27) + 9, 53)
    air(m, c.at(27) + 7, -13)
    ch = ["D2 A2 D3 F3 E4", "D2 A2 D3 F3 E4", "Bb1 Bb2 D3 F3 E4", "Bb1 Bb2 D3 A3 D4", "G1 G2 D3 Bb3 F4", "C2 G2 C3 Bb3 E4", "F1 A2 C3 A3 E4", "F1 A2 C3 A3 D4",
          "Eb2 Bb2 D3 G3 A4", "Eb2 Bb2 D3 G3 A4", "D2 A2 D3 A3 G4", "D2 A2 D3 F3 F4", "Bb1 F2 D3 A3 E4"]
    pad(m, c, 0, ch, ["organ"] * 5, beats=[8] * 13, curve=[0.25, 0.5, 0.6, 0.8, 1.0, 0.8, 0.5, 0.2], peak=0.52, attack=2.6, release=3.4)
    pad(m, c, 0, [x.split()[0] for x in ch], ["bass"], beats=[8] * 13, curve=[0.2, 0.6, 1.0, 0.7, 0.2], peak=0.42, attack=2.8, release=3.4)
    for b, beat, ps in ((3, 1, "D4:2 A4:5"), (7, 1, "G4:3 E4:4"), (11, 1, "D4:2 A4:2 C5:4"), (15, 2, "A4:6"), (19, 1, "D5:2 A4:5"), (23, 1, "G4:2 E4:2 D4:5")):
        for w in ps.split():
            p, d = w.split(":")
            m.hit("piano", N(p), c.at(b, beat), c.span(b, beat, float(d)) * 1.5, 0.44, layer=0, release=2.0, tone=1700, late=0.02)
            beat += float(d)
    for b, beat, p, v in ((5, 2, "A5", .22), (9, 3, "E6", .16), (13, 1, "D6", .18), (17, 2, "A5", .22), (17, 3.5, "G5", .18), (21, 2, "E6", .16)):
        m.hit("glass", N(p), c.at(b, beat), 6.0, v, late=0.05)
    for b, beat, p, d, v in ((9, 0, "D3", 2, .36), (9, 2, "A3", 7, .46), (20, 0, "D3", 2, .30), (20, 2, "A3", 6, .38)):
        m.hold("horn", N(p), c.at(b, beat), c.span(b, beat, d), [v * 0.6, v, v * 0.5], attack=0.4, release=2.2, layers=(0,))
    return m.finish(wet=1.15, room=6.4, fade_out=7.0, seed=29)


def kapi():
    """The last evening: the tune finds its major key and the organ starts to turn."""
    bars = 66
    c = Clock(62, 3, bars + 6, lean=0.02, breath=0.05, slow=((60, 66, 0.72),))
    m = Mix(c.at(bars) + 10, 61)
    air(m, c.at(bars) + 8, -16)
    major = ["D4:1 A4:2", "G4:2 E4:1", "F#4:3", "E4:1 C#4:2", "D4:1 A4:2", "C#5:2 B4:1", "A4:3", "G4:2 A4:1",
             "F#4:1 C#5:2", "B4:2 G4:1", "A4:1 E4:2", "F#4:3", "G4:1 D4:2", "E4:2 C#4:1", "D4:3", "-:3"]
    turn = ["D3 A3 D4 E4", "G2 D3 B3 E4", "F#2 D3 A3 D4", "A2 E3 A3 C#4", "B2 F#3 A3 D4", "G2 D3 B3 C#4", "F#2 D3 A3 D4", "G2 D3 A3 B3",
            "F#2 C#3 A3 C#4", "G2 D3 G3 B3", "A2 E3 A3 D4", "B2 F#3 A3 D4", "G2 D3 B3 D4", "A2 E3 G3 C#4", "D3 A3 D4 E4", "D3 A3 D4 E4"]
    low = ["D2", "G1", "F#1", "A1", "B1", "G1", "F#1", "G1", "F#1", "G1", "A1", "B1", "G1", "A1", "D2", "D2"]
    high = ["F#3 A3 D4", "G3 B3 E4", "F#3 A3 D4", "E3 A3 C#4", "F#3 B3 D4", "G3 B3 D4", "F#3 A3 D4", "G3 B3 D4", "F#3 A3 C#4", "G3 B3 D4", "E3 A3 D4", "F#3 B3 D4", "G3 B3 D4", "E3 G3 C#4", "F#3 A3 D4", "F#3 A3 D4"]
    wheel = [0, 1, 2, 3, 2, 1]

    def organ(bar, chords, v0, v1, up=0):
        for i, ch in enumerate(chords):
            n = L(ch)
            g = float(np.interp(i / max(1, len(chords) - 1), [0, 1], [v0, v1]))
            for e, k in enumerate(wheel):
                t = c.at(bar + i, e * 0.5)
                a = g * (1.0 if e == 0 else 0.78)
                m.hold("organ", n[k] + 12 + up, t, c.span(bar + i, e * 0.5, 0.5) + 0.10, [a, a * 0.9], attack=0.05, release=0.40)
    # it begins with the door humming
    m.hold("bass", N("D2"), 0.3, c.at(8), [0.1, 0.4, 0.5], attack=4.0, release=2.0, layers=(0,))
    organ(2, [turn[0]] * 2 + [turn[3]] + [turn[0]] + [turn[7]] + [turn[0]], 0.16, 0.30)
    tune(m, c, 8, major, vel=0.62)
    organ(8, turn, 0.26, 0.34)
    pad(m, c, 8, low, ["bass"], curve=[0.4, 0.6, 0.6], peak=0.60)
    pad(m, c, 16, high[8:], ["viola", "viola", "violin"], curve=[0.25, 0.6, 0.5], peak=0.50)
    # what was lost is not forgotten: the middle keeps its flat notes
    mid = ["D4:3", "C4:2 A3:1", "Bb3:3", "A3:2 F3:1", "G3:2 Bb3:1", "D4:3", "F4:2 E4:1", "C4:3", "D4:1 F4:2", "G4:2 E4:1", "F#4:3", "E4:3"]
    tune(m, c, 24, mid, inst="cello", vel=0.95, legato=1.08, swell=[0.7, 1.0, 0.85], attack=0.35, release=0.8)
    pad(m, c, 24, ["F3 A3 F4", "F3 A3 C4", "F3 Bb3 D4", "F3 A3 D4", "G3 Bb3 D4", "F3 Bb3 D4", "G3 Bb3 F4", "A3 C4 F4", "Bb3 D4 F4", "G3 C4 E4", "A3 D4 F#4", "A3 C#4 E4"],
        ["viola", "viola", "violin"], curve=[0.5, 0.7, 1.0], peak=0.66)
    pad(m, c, 24, ["Bb1", "A1", "G1", "F1", "Eb2", "D2", "C2", "F2", "Bb1", "C2", "D2", "A1"], ["bass"], curve=[0.6, 0.8, 1.0], peak=0.64)
    pad(m, c, 30, ["D2 Bb2", "C2 G2", "F2 C3", "Bb1 F2", "C2 G2", "D2 A2", "A1 E2"], ["organ", "organ"], curve=[0.3, 0.7, 1.0], peak=0.55, attack=1.2)
    for i, p in enumerate(["A5", "F5", "G5", "A5", "D5", "F5", "Bb5", "A5", "F5", "G5", "A5", "E5"]):
        m.hit("piano", N(p), c.at(24 + i, 1.5 if i % 3 else 1.0), 3.0, 0.30, layer=0, release=1.2, tone=2100)
    # everybody
    tune(m, c, 36, major, inst="violin", up=12, vel=0.90, legato=1.08, shape=[0.7, 0.9, 1.1, 1.0, 0.8], swell=[0.8, 1.0, 0.9], attack=0.22, release=0.8)
    tune(m, c, 36, major, inst="horn", vel=0.62, legato=1.06, shape=[0.5, 0.8, 1.1, 0.9, 0.6], swell=[0.8, 1.0, 0.8], attack=0.14, release=0.7, layers=(0, 1))
    tune(m, c, 36, major, up=12, vel=0.58)
    organ(36, turn, 0.36, 0.42)
    pad(m, c, 36, high, ["viola", "viola", "cello"], curve=[0.6, 0.85, 1.0, 0.85, 0.6], peak=0.85, attack=0.8)
    pad(m, c, 36, low, ["bass"], curve=[0.7, 1.0, 0.8], peak=0.80, attack=0.7)
    pad(m, c, 36, low, ["organ"], curve=[0.5, 1.0, 0.7], peak=0.50, attack=0.8)
    roll(m, c, 36, turn, [P1, P2, P3, P4], inst="harp", vel=0.34)
    # and lets go
    organ(52, [turn[7], turn[0], turn[5], turn[0], turn[7], turn[0]], 0.30, 0.10)
    pad(m, c, 52, ["G3 B3 D4", "F#3 A3 D4", "G3 B3 C#4", "F#3 A3 D4", "G3 B3 D4", "F#3 A3 D4", "F#3 A3 D4", "F#3 A3 E4"], ["cello", "viola", "violin"], curve=[0.7, 0.5, 0.3, 0.12], peak=0.6)
    pad(m, c, 52, ["G1", "D2", "G1", "D2", "G1", "D2", "D2", "D2"], ["bass"], curve=[0.7, 0.5, 0.2], peak=0.6)
    for b, s, v in ((54, "D4:1 A4:2", 0.42), (57, "G4:2 E4:1", 0.36), (58, "F#4:3", 0.34), (61, "D4:1 A4:2", 0.28)):
        tune(m, c, b, [s], vel=v, legato=2.0, shape=[1, 1])
    for k, p in enumerate(["D2", "A2", "F#3", "D4", "E4", "A4"]):
        m.hit("piano", N(p), c.at(63, 0.30 * k), 8.0, 0.20 - 0.01 * k, layer=0, release=3.0, tone=1700)
    m.hit("glass", N("A5"), c.at(64, 1.5), 6.0, 0.18)
    m.hit("glass", N("E6"), c.at(65, 0.5), 6.0, 0.14)
    return m.finish(wet=1.05, room=5.4, fade_out=6.0, seed=37)


# --- short figures for good moments ---------------------------------------------------------

def an_ani():
    """A memory opens."""
    m = Mix(8.5, 71)
    for i, (k, t) in enumerate(((6, 0.05), (8, 0.55), (11, 1.05), (9, 1.75), (16, 2.7))):
        m.hit("harp", over(k, "D3"), t, 5.0, 0.44 - 0.03 * i, release=1.5)
        m.hit("glass", over(k, "D3"), t + 0.02, 4.5, 0.18)
    m.hold("viola", over(8), 0.6, 4.6, [0.1, 0.34, 0.1], attack=1.4, release=2.0, layers=(0,))
    m.hold("cello", over(6) - 12, 0.6, 4.6, [0.1, 0.34, 0.1], attack=1.4, release=2.0, layers=(0,))
    return m.finish(wet=1.1, room=4.6, fade_out=2.0)


def an_bulgu():
    """Something was found out."""
    m = Mix(4.8, 73)
    for i, (p, t) in enumerate((("D4", 0.03), ("A4", 0.27), ("G4", 0.62), ("E5", 0.86))):
        m.hit("marimba", N(p), t, 1.6, 0.52 - 0.02 * i, release=0.6)
        m.hit("harp", N(p) + 12, t, 2.6, 0.34, release=1.0)
    m.hit("harp", N("A3"), 0.03, 3.0, 0.3, release=1.0)
    return m.finish(wet=0.85, room=3.2, fade_out=1.2)


def an_teslim():
    """An order went out."""
    m = Mix(3.4, 79)
    for i, (p, t) in enumerate((("A4", 0.03), ("D5", 0.20), ("E5", 0.42))):
        m.hit("harp", N(p), t, 2.0, 0.46, release=0.8)
        m.hit("glock", N(p) + 12, t, 1.6, 0.16, release=0.6)
    return m.finish(wet=0.7, room=2.6, fade_out=0.9)


PIECES = {"eklips": (eklips, -20.5), "bosluk": (bosluk, -22.0), "tezgah": (tezgah, -22.0), "taslarin_dili": (taslarin_dili, -22.5), "kusak": (kusak, -23.0), "kapi": (kapi, -19.5),
          "an_ani": (an_ani, -20.0), "an_bulgu": (an_bulgu, -20.0), "an_teslim": (an_teslim, -21.0)}

if __name__ == "__main__":
    folder = sys.argv[1]
    os.makedirs(folder, exist_ok=True)
    for n in sys.argv[2:] or PIECES:
        fn, lufs = PIECES[n]
        t0 = time.time()
        x, levels = fn()
        got = write(os.path.join(folder, n + ".ogg"), x, lufs)
        print("%s %.0f s, %.1f LUFS, peak %.1f dB, %s, took %.0f s" % (n, len(x) / SR, got[0], got[1], " ".join("%s %.0f" % kv for kv in sorted(levels.items())), time.time() - t0), flush=True)
