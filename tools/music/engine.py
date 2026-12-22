"""Plays scores with recorded instruments (see get-samples.sh) and mixes them.

A piece fills a Mix: every note goes onto the track of its instrument, at its
place, with its loudness curve. The recordings are measured first, so that all
of them agree on one tuning whatever their file names say.
"""
import glob
import json
import os
import re

import numpy as np
import soundfile as sf
from scipy import ndimage, signal

SR = 44100
SAMPLES = os.environ.get("JK_SAMPLES", "/tmp/jk_samples")
CACHE = os.environ.get("JK_SAMPLE_CACHE", os.path.join(SAMPLES, "measured.json"))
NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
VSCO = "vsco/"

# files, how the layer is written in the name, what the octave numbers mean
SETS = {
    "piano": ("piano/v*/package/audio/*.ogg", r"([A-G]#?)(\d)v(\d+)", 1),
    "cello": (VSCO + "Strings/Cello Section/susvib/*.wav", r"susvib_([A-G]#?)(\d)_v(\d)", 2),
    "viola": (VSCO + "Strings/Viola Section/susvib/*.wav", r"susvib_([A-G]#?)(\d)_v(\d)", 2),
    "violin": (VSCO + "Strings/Violin Section/susVib/*.wav", r"susVib_([A-G]#?)(\d)_v(\d)", 2),
    "bass": (VSCO + "Strings/Solo Contrabass/SusNV/*.wav", r"SusNV_([A-G]#?)(\d)_v(\d)", 2),
    "harp": (VSCO + "Strings/Harp/*.wav", r"KSHarp_([A-G]#?)(\d)_(m?[pf]+)", 1),
    "pizz": (VSCO + "Strings/Cello Section/pizzT/*.wav", r"pizzT_([A-G]#?)(\d)_v(\d)", 2),
    "flute": (VSCO + "Woodwinds/Flute/susNV/*.wav", r"susNV_([A-G]#?)(\d)_v(\d)", 2),
    "clarinet": (VSCO + "Woodwinds/Clarinet/susLong/*.wav", r"susLong_([A-G]#?)(\d)_v(\d)", 2),
    "horn": (VSCO + "Brass/F Horn/sus/*.wav", r"sus_([A-G]#?)(\d)_v(\d)", 2),
    "glock": (VSCO + "Percussion/Glock/*.wav", r"medium_([A-G]#?)(\d)()", 1),
    "marimba": (VSCO + "Percussion/Marimba/*.wav", r"Outrigger_([A-G]#?)(\d)_(loud)", 1),
    "organ": (VSCO + "Keys/Organ/Quiet/*.wav", r"(Man3Quiet|PedalQuiet)_(\d+)_()", 0),
}


def load(path):
    x, sr = sf.read(path, dtype="float32", always_2d=True)
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    return x[:, :2], sr


def hz(m):
    return 440.0 * 2.0 ** ((m - 69.0) / 12.0)


def midi(f):
    return 69.0 + 12.0 * np.log2(f / 440.0)


# --- measuring the recordings ------------------------------------------------------

def _pitch(x, sr, guesses):
    """The fundamental near one of the guessed notes, by how well its partials
    stand out."""
    m = x.mean(axis=1)
    e = np.abs(signal.hilbert(m[: sr * 4]))
    start = int(np.argmax(ndimage.uniform_filter1d(e, sr // 20))) + sr // 8
    seg = m[start:start + int(sr * 1.6)]
    if len(seg) < sr // 3:
        seg = m[: sr]
    n = 1 << 18
    sp = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n))
    fr = sr / n
    best = (-1.0, guesses[0])
    for g in guesses:
        for c in np.arange(-40, 41, 2.0):
            f = hz(g + c / 100.0)
            s = 0.0
            for k in range(1, 7):
                i = int(round(f * k / fr))
                if i < len(sp) - 2:
                    s += sp[i - 1:i + 2].max() / k ** 0.35
            # an octave too low also hits every partial: the odd ones must be there
            odd = sum(sp[int(round(f * k / fr))] for k in (1, 3) if f * k / fr < len(sp) - 1)
            s *= 0.35 + min(1.0, odd / (sp[int(round(f * 2 / fr))] + 1e-9)) * 0.65
            if s > best[0]:
                best = (s, g + c / 100.0)
    return best[1]


def measure():
    out = {}
    for inst, (pattern, rx, octave) in SETS.items():
        zones = []
        for p in sorted(glob.glob(os.path.join(SAMPLES, pattern))):
            m = re.search(rx, os.path.basename(p))
            if not m:
                continue
            x, sr = load(p)
            a = np.abs(x).max(axis=1)
            peak = float(a.max())
            if peak < 1e-4:
                continue
            on = int(np.argmax(a > peak * 0.02))
            if octave == 0:
                # the numbers are key codes of the two divisions of the organ
                root, layer = _pitch(x, sr, [int(m.group(2)) - (86 if m.group(1).startswith("Man") else 28)]), 1
            else:
                nominal = NAMES[m.group(1)] + 12 * (int(m.group(2)) + octave)
                root = float(nominal) if inst in ("piano", "marimba", "glock") else _pitch(x, sr, [nominal])
                g = m.group(3)
                layer = int(g) if g.isdigit() else 1
            loud = float(np.sqrt((x[on:on + sr * 2] ** 2).mean()))
            zones.append({"file": os.path.relpath(p, SAMPLES), "root": round(float(root), 3), "layer": layer, "on": round(on / sr, 4),
                          "rms": loud, "len": round(len(x) / sr, 2)})
        out[inst] = zones
    with open(CACHE, "w") as f:
        json.dump(out, f, indent=0)
    return out


_zones = None
_loaded = {}


def zones(inst):
    global _zones
    if _zones is None:
        _zones = json.load(open(CACHE)) if os.path.exists(CACHE) else measure()
    return _zones[inst]


def _sample(z):
    k = z["file"]
    if k not in _loaded:
        _loaded[k] = load(os.path.join(SAMPLES, k))
    return _loaded[k]


def _repitch(x, ratio, need):
    """Reads `x` at `ratio` times its speed, `need` output samples at most."""
    n = min(need, int((len(x) - 4) / ratio))
    if n <= 8:
        return np.zeros((0, 2), np.float32)
    src = x[: int(n * ratio) + 8]
    if ratio > 1.02:                       # keep what would fold back out of the way
        sos = signal.butter(6, min(0.98, 0.92 / ratio), output="sos")
        src = signal.sosfiltfilt(sos, src, axis=0).astype(np.float32)
    t = np.arange(n) * ratio
    return np.stack([ndimage.map_coordinates(src[:, c], [t], order=3, mode="nearest") for c in (0, 1)], axis=1).astype(np.float32)


def _nearest(inst, note, layer=None, skip=0):
    zs = zones(inst)
    if layer is not None:
        layers = sorted({z["layer"] for z in zs})
        want = layers[min(len(layers) - 1, max(0, layer))]
        zs = [z for z in zs if z["layer"] == want]
    zs = sorted(zs, key=lambda z: abs(z["root"] - note))
    return zs[min(skip, len(zs) - 1)]


# --- notes -------------------------------------------------------------------------------

def struck(inst, note, dur, vel, rng, layer=0, release=0.5, tone=None):
    """A note that is hit or plucked and rings by itself."""
    z = _nearest(inst, note, layer)
    x, sr = _sample(z)
    a = max(0, int((z["on"] - 0.006) * sr))
    cents = rng.normal(0, 1.2)
    y = _repitch(x[a:], 2 ** ((note + cents / 100 - z["root"]) / 12) * sr / SR, int((dur + release) * SR))
    y = y / (z["rms"] + 1e-6) * 0.1 * vel
    n = len(y)
    f = min(int(0.004 * SR), n)
    y[:f] *= np.linspace(0, 1, f)[:, None]
    r = min(int(release * SR), n)
    y[-r:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, r)))[:, None]
    if tone:
        y = signal.sosfilt(signal.butter(2, tone / (SR / 2), output="sos"), y, axis=0).astype(np.float32)
    return y


def bowed(inst, note, dur, curve, rng, attack=0.5, release=1.0, layers=(0, 1), skip=0):
    """A held note of any length. `curve` is its loudness over its length
    (list of values 0..1); the loud recording is mixed in as it grows."""
    total = int((dur + release) * SR)
    out = np.zeros((total, 2), np.float32)
    c = np.interp(np.linspace(0, len(curve) - 1, total), np.arange(len(curve)), curve).astype(np.float32)
    cents = rng.normal(0, 2.5)
    use = sorted(set(layers))
    for i, l in enumerate(use):
        z = _nearest(inst, note, l, skip)
        x, sr = _sample(z)
        a = max(0, int((z["on"] - 0.01) * sr))
        ratio = 2 ** ((note + cents / 100 - z["root"]) / 12) * sr / SR
        y = _held(x[a:], ratio, total)
        g = 1.0 if len(use) == 1 else (np.clip(1.25 - c * 1.25, 0, 1) ** 0.5 if i == 0 else np.clip(c * 1.25 - 0.25, 0, 1) ** 0.5)
        out += y / (z["rms"] + 1e-6) * 0.1 * (g[:, None] if np.ndim(g) else g)
    out *= c[:, None]
    f = min(int(attack * SR), total)
    out[:f] *= (np.sin(np.linspace(0, np.pi / 2, f)) ** 2)[:, None]
    r = min(int(release * SR), total)
    out[-r:] *= (np.cos(np.linspace(0, np.pi / 2, r)) ** 2)[:, None]
    return out


def _held(x, ratio, total):
    """Repeats the steady middle of a recording with long crossfades."""
    y = _repitch(x, ratio, 1 << 40)
    # the end of a recording dies away: leave that part out
    e = ndimage.uniform_filter1d(np.abs(y).max(axis=1), SR // 4)
    steady = np.median(e[SR // 2: max(SR, len(e) // 2)])
    good = np.nonzero(e > steady * 0.55)[0]
    y = y[: max(int(good[-1]) - SR // 8, SR)] if len(good) else y
    if len(y) >= total:
        return y[:total]
    x_f = min(int(1.4 * SR), len(y) // 3)
    out = np.zeros((total + len(y), 2), np.float32)
    out[: len(y)] = y
    at = len(y) - x_f
    begin = min(int(0.9 * SR), len(y) // 4)
    up = np.sin(np.linspace(0, np.pi / 2, x_f))[:, None].astype(np.float32)
    down = np.cos(np.linspace(0, np.pi / 2, x_f))[:, None].astype(np.float32)
    piece = y[begin:]
    while at + x_f < total:
        out[at:at + x_f] *= down
        out[at:at + x_f] += piece[:x_f] * up
        out[at + x_f:at + len(piece)] = piece[x_f:]
        at += len(piece) - x_f
    return out[:total]


def glass(note, dur, vel, rng, attack=0.02, bow=False):
    """A struck or rubbed glass bowl; the only instrument here that is not a
    recording. Partials of a thin shell, each pair a little apart so it beats."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = hz(note)
    out = np.zeros((n, 2), np.float32)
    parts = [(1.0, 1.0, 1.0), (2.71, 0.34, 0.50), (5.15, 0.13, 0.26), (8.3, 0.05, 0.15)]
    for r, g, life in parts:
        if f * r > SR * 0.45:
            continue
        beat = rng.uniform(0.35, 0.9)
        for ch in (0, 1):
            ph = rng.uniform(0, 2 * np.pi, 2)
            w = np.sin(2 * np.pi * f * r * t + ph[0]) + 0.7 * np.sin(2 * np.pi * (f * r + beat) * t + ph[1])
            env = np.exp(-t * (0.9 if bow else 1.7) / (life * dur * 0.45))
            out[:, ch] += (w * env * g).astype(np.float32)
    a = max(1, int((0.35 * dur if bow else attack) * SR))
    out[:a] *= (np.sin(np.linspace(0, np.pi / 2, a)) ** 2)[:, None]
    r = min(n, int(0.3 * SR))
    out[-r:] *= np.linspace(1, 0, r)[:, None]
    if not bow:                            # the touch of the mallet
        k = int(0.012 * SR)
        tick = rng.normal(0, 1, (k, 2)) * np.exp(-np.arange(k) / (0.003 * SR))[:, None] * 0.05
        out[:k] += tick
    return out * 0.10 * vel


# --- the hall and the mix -------------------------------------------------------------------

def hall(seconds=4.6, seed=3, bright=0.62, pre=0.032):
    """An impulse response: a few early reflections, then a dense tail whose
    high notes die sooner."""
    rng = np.random.default_rng(seed)
    n = int(seconds * 1.25 * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    edges = [60, 180, 420, 900, 1800, 3600, 7000, 13000]
    life = [1.10, 1.08, 1.0, 0.92, 0.76, bright * 0.9, bright * 0.55]
    for i in range(len(edges) - 1):
        sos = signal.butter(3, [edges[i] / (SR / 2), edges[i + 1] / (SR / 2)], btype="band", output="sos")
        for ch in (0, 1):
            w = signal.sosfilt(sos, rng.normal(0, 1, n))
            env = np.exp(-6.9 * t / (seconds * life[i])) * (1 - np.exp(-t / 0.045))
            out[:, ch] += w * env * (0.95 ** i)
    out /= np.sqrt((out ** 2).sum(axis=0)).mean()
    for k in range(9):
        at = int((0.011 + 0.0082 * k ** 1.32 + rng.uniform(0, 0.003)) * SR)
        g = 0.16 * 0.80 ** k
        out[at, k % 2] += g
        out[at + int(rng.uniform(9, 31)), 1 - k % 2] += g * 0.6
    p = int(pre * SR)
    return np.vstack([np.zeros((p, 2)), out]).astype(np.float32)


class Track:
    def __init__(self, n, gain, pan, send, low, high, width):
        self.x = np.zeros((n, 2), np.float32)
        self.gain, self.pan, self.send, self.low, self.high, self.width = gain, pan, send, low, high, width

    def add(self, y, at):
        i = int(round(at * SR))
        if i < 0:
            y, i = y[-i:], 0
        n = min(len(y), len(self.x) - i)
        if n > 0:
            self.x[i:i + n] += y[:n]


class Mix:
    # gain dB, place from left -1 to right 1, share sent into the hall, low cut, high cut, stereo width
    SEATS = {
        "piano": (0.0, -0.08, 0.34, 45, 3400, 0.8), "cello": (-6.0, 0.30, 0.52, 50, 3000, 0.8), "viola": (-10.0, 0.12, 0.58, 110, 2900, 0.9),
        "violin": (-12.5, -0.32, 0.66, 170, 3300, 0.9), "bass": (-7.0, 0.22, 0.34, 32, 1800, 0.5), "harp": (-5.0, -0.40, 0.50, 80, 5200, 0.8),
        "pizz": (-6.0, 0.28, 0.45, 60, 4200, 0.7), "flute": (-7.0, -0.15, 0.62, 220, 6000, 0.6), "clarinet": (-6.0, 0.14, 0.58, 120, 5200, 0.6),
        "horn": (-7.0, 0.05, 0.80, 70, 2600, 0.7), "glock": (-13.0, -0.25, 0.70, 400, 8000, 0.8), "marimba": (-7.0, 0.20, 0.42, 60, 3800, 0.9),
        "organ": (-7.5, 0.0, 0.50, 34, 3600, 1.0), "glass": (3.0, -0.1, 0.72, 160, 9000, 1.0), "air": (-30.0, 0.0, 0.0, 60, 5000, 1.0),
        "metal": (-12.0, 0.1, 0.70, 60, 7000, 1.0),
    }

    def __init__(self, seconds, seed=1):
        self.n = int(seconds * SR)
        self.tracks = {}
        self.rng = np.random.default_rng(seed)

    def track(self, name):
        if name not in self.tracks:
            g, p, s, lo, hi, w = self.SEATS[name]
            self.tracks[name] = Track(self.n, g, p, s, lo, hi, w)
        return self.tracks[name]

    def seat(self, name, **kw):
        t = self.track(name)
        for k, v in kw.items():
            setattr(t, k, v)
        return t

    # notes in seconds; the pieces turn beats into seconds themselves
    def hit(self, inst, note, at, dur, vel, layer=0, release=0.6, tone=None, late=0.009):
        at += self.rng.normal(0, late)
        if inst == "glass":
            y = glass(note, dur + release, vel, self.rng)
        else:
            y = struck(inst, note, dur, vel, self.rng, layer, release, tone)
        self.track(inst).add(y, max(0.0, at))

    def hold(self, inst, note, at, dur, curve, attack=0.6, release=1.2, layers=(0, 1), skip=0):
        if inst == "glass":
            y = glass(note, dur + release, float(np.mean(curve)), self.rng, bow=True)
        else:
            y = bowed(inst, note, dur, curve, self.rng, attack, release, layers, skip)
        self.track(inst).add(y, max(0.0, at + self.rng.normal(0, 0.012)))

    def finish(self, wet=1.0, room=4.6, fade_out=4.0, seed=3, stems=False):
        ir = hall(room, seed)
        dry = np.zeros((self.n, 2), np.float32)
        send = np.zeros((self.n, 2), np.float32)
        levels = {}
        for name, t in self.tracks.items():
            x = t.x
            sos = np.vstack([signal.butter(2, t.low / (SR / 2), btype="high", output="sos"), signal.butter(2, min(0.95, t.high / (SR / 2)), output="sos")])
            x = signal.sosfilt(sos, x, axis=0)
            mid, side = x.mean(axis=1), (x[:, 0] - x[:, 1]) / 2 * t.width
            a = (t.pan + 1) * np.pi / 4
            y = np.stack([(mid + side) * np.cos(a), (mid - side) * np.sin(a)], axis=1) * 1.414 * 10 ** (t.gain / 20)
            levels[name] = 20 * np.log10(np.sqrt((y ** 2).mean()) + 1e-9)
            dry += (y * (1 - t.send * 0.55)).astype(np.float32)
            send += (y * t.send).astype(np.float32)
        back = signal.oaconvolve(send, ir, axes=0)[: self.n]
        out = dry + back * wet * 0.72
        f = int(fade_out * SR)
        out[-f:] *= (np.cos(np.linspace(0, np.pi / 2, f)) ** 2)[:, None]
        # a little warmth, never a clipped peak
        peak = np.abs(out).max() + 1e-9
        out = out / peak * 0.8
        out = np.tanh(out * 1.15) / np.tanh(1.15)
        return out.astype(np.float32), levels


def write(path, x, lufs=-21.0, quality=4):
    """Loudness-matched OGG by way of ffmpeg."""
    import subprocess
    wav = path[:-4] + "_raw.wav"
    sf.write(wav, x, SR, subtype="PCM_24")
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", wav, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    now = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", r)[-1])
    top = float(re.findall(r"Peak:\s+(-?[\d.]+) dBFS", r)[-1])
    gain = min(lufs - now, -1.2 - top)
    subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", wav, "-af", "volume=%.2fdB" % gain, "-c:a", "libvorbis", "-q:a", str(quality), path], check=True)
    os.remove(wav)
    return now + gain, top + gain


if __name__ == "__main__":
    for k, v in measure().items():
        print(k, len(v), "zones", " ".join("%s:%.2f/%d" % (os.path.basename(z["file"])[:22], z["root"], z["layer"]) for z in v[:40]))
