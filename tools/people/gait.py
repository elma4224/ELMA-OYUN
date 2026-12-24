"""Measures how people walk and run and writes it down as scripts/station/gait.gd.

  bash tools/people/get-motions.sh <folder>
  python tools/people/gait.py <folder>             writes gait.gd
  python tools/people/gait.py <folder> --jumps     prints what the recorded jumps
                                                   do (PlayerBody.AIR_* follow that)

Every recording is cut into strides (from one touch of a heel to the next), the
strides are averaged, and about ten recordings make one gait. Lengths are
measured in legs, so it does not matter how tall somebody was.
Needs numpy and scipy.
"""
import json
import pathlib
import sys

import numpy as np
from scipy.signal import find_peaks
from scipy.spatial.transform import Rotation

OUT = pathlib.Path(__file__).resolve().parents[2] / "scripts/station/gait.gd"
N = 60                                   # points of an averaged stride
GAITS = {                                # recordings by number; @ is a clip of the animation library
    "slow": ["16_15", "16_31", "16_32", "16_47", "35_10", "35_12", "07_04", "07_05", "@Walk_Loop"],
    "walk": ["16_21", "16_22", "02_02", "07_10", "07_11", "08_01", "08_03", "08_06", "16_58"],
    "run": ["35_17", "35_18", "35_19", "35_20", "35_22", "35_23", "35_25", "16_35", "16_36", "16_56", "02_03"],
}
JUMPS = ["16_01", "16_03", "16_05", "118_01", "13_11", "13_39"]


def unit(a):
    return a / np.linalg.norm(a, axis=-1, keepdims=True)


# --- the recordings, all in one description: joints (m), and how pelvis, chest and feet turn ---------------

def about(axis, a):
    c, s, z, o = np.cos(a), np.sin(a), np.zeros_like(a), np.ones_like(a)
    m = {"X": [[o, z, z], [z, c, -s], [z, s, c]], "Y": [[c, z, s], [z, o, z], [-s, z, c]], "Z": [[c, -s, z], [s, c, z], [z, z, o]]}[axis]
    return np.moveaxis(np.array(m), -1, 0)


def read_bvh(path):
    """joint -> places, joint -> turns, seconds per frame."""
    lines = path.read_text().split("\n")
    stack, joints, i, pend = [], [], 0, None
    while not lines[i].startswith("MOTION"):
        w = lines[i].split()
        if w and w[0] in ("ROOT", "JOINT"):
            joints.append({"name": w[1], "up": stack[-1] if stack else -1, "ways": []})
            pend = len(joints) - 1
        elif w and w[0] == "End":
            pend = None
        elif w and w[0] == "{":
            stack.append(-9 if pend is None else pend)
        elif w and w[0] == "}":
            stack.pop()
        elif w and w[0] == "OFFSET" and stack[-1] != -9:
            joints[stack[-1]]["off"] = np.array([float(x) for x in w[1:4]])
        elif w and w[0] == "CHANNELS":
            joints[stack[-1]]["ways"] = w[2:]
        i += 1
    count, dt = int(lines[i + 1].split()[1]), float(lines[i + 2].split()[2])
    data = np.array([[float(x) for x in s.split()] for s in lines[i + 3:i + 3 + count]])[1:]          # the first frame is a T
    at, turn, k, scale = {}, {}, 0, 0.0254 / 0.45
    for j in joints:
        r, o = np.tile(np.eye(3), (len(data), 1, 1)), np.tile(j["off"], (len(data), 1))
        for way in j["ways"]:
            v = data[:, k]
            k += 1
            if way.endswith("position"):
                o[:, "XYZ".index(way[0])] += v
            else:
                r = r @ about(way[0], np.radians(v))
        if j["up"] < 0:
            at[j["name"]], turn[j["name"]] = o * scale, r
        else:
            up = joints[j["up"]]["name"]
            at[j["name"]] = at[up] + np.einsum("nij,nj->ni", turn[up], o * scale)
            turn[j["name"]] = turn[up] @ r
    return at, turn, dt


def recorded(folder, name):
    who = name.split("_")[0]
    at, turn, dt = read_bvh(folder / "cmu/data" / who.zfill(3) / (name + ".bvh"))
    o = {}
    for s, w in (("L", "Left"), ("R", "Right")):
        for a, b in (("hip", "UpLeg"), ("knee", "Leg"), ("ankle", "Foot"), ("toe", "ToeBase"), ("shoulder", "Arm"), ("elbow", "ForeArm"), ("wrist", "Hand")):
            o[a + s] = at[w + b]
    o.update(hips=(o["hipL"] + o["hipR"]) / 2, pelvis=turn["Hips"], chest=turn["Spine1"])
    return o, dt


class Library:
    """The clips of the animation library (glTF)."""

    def __init__(self, folder):
        self.g = json.loads((folder / "uni/glTF/AnimationLibrary_Godot_Standard.gltf").read_text())
        self.bin = (folder / "uni/glTF/AnimationLibrary_Godot_Standard.bin").read_bytes()
        self.up = {c: i for i, n in enumerate(self.g["nodes"]) for c in n.get("children", [])}

    def numbers(self, i):
        a = self.g["accessors"][i]
        v = self.g["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        kind = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32, 5122: np.int16, 5120: np.int8}[a["componentType"]]
        return np.frombuffer(self.bin, kind, a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(a["count"], n).astype(float)

    def bones(self, name):
        clip = next(a for a in self.g["animations"] if a["name"] == name)
        tracks = {}
        for c in clip["channels"]:
            s = clip["samplers"][c["sampler"]]
            tracks[(c["target"]["node"], c["target"]["path"])] = (self.numbers(s["input"])[:, 0], self.numbers(s["output"]))
        t = np.arange(0, max(v[0][-1] for v in tracks.values()) - 1e-6, 1 / 60)
        done = {}

        def value(i, path, default):
            n = self.g["nodes"][i]
            if (i, path) not in tracks:
                return np.tile(np.array(n.get(path, default), float), (len(t), 1))
            when, v = tracks[(i, path)]
            if len(when) == 1:
                return np.tile(v[0], (len(t), 1))
            if path == "rotation":
                v = v.copy()
                for k in range(1, len(v)):
                    if v[k] @ v[k - 1] < 0:
                        v[k] *= -1
            return np.stack([np.interp(t, when, v[:, k]) for k in range(v.shape[1])], 1)

        def world(i):
            if i not in done:
                r = Rotation.from_quat(value(i, "rotation", [0, 0, 0, 1])).as_matrix() * value(i, "scale", [1, 1, 1])[:, None, :]
                o = value(i, "translation", [0, 0, 0])
                if i in self.up:
                    pr, po = world(self.up[i])
                    r, o = pr @ r, np.einsum("nij,nj->ni", pr, o) + po
                done[i] = (r, o)
            return done[i]

        return {n.get("name"): world(i) for i, n in enumerate(self.g["nodes"])}

    def walk(self, name, rounds=5):
        """The clip walks on the spot: here it goes at the speed that keeps the standing foot still."""
        bones, rest = self.bones(name), self.bones("A_TPose")
        o = {}

        def turn(n):
            u = [m / np.linalg.norm(m, axis=-2, keepdims=True) for m in (bones[n][0], rest[n][0][:1])]
            return u[0] @ np.swapaxes(u[1], -1, -2)

        for s in "LR":
            for a, b in (("hip", "thigh"), ("knee", "shin"), ("ankle", "foot"), ("toe", "toe"), ("shoulder", "upper_arm"), ("elbow", "forearm"), ("wrist", "hand")):
                o[a + s] = bones["DEF-%s.%s" % (b, s)][1]
        o.update(hips=(o["hipL"] + o["hipR"]) / 2, pelvis=turn("DEF-hips"), chest=turn("DEF-spine.003"))
        slides = []
        for s in "LR":
            low = o["toe" + s][:, 1] < np.percentile(o["toe" + s][:, 1], 30)
            slides.append(-np.median(np.gradient(o["ankle" + s][:, 2], 1 / 60)[low]))
        out = {}
        for k, x in o.items():
            y = np.concatenate([x] * rounds)
            if x.ndim == 2:
                y[:, 2] += np.mean(slides) * np.arange(len(y)) / 60
            out[k] = y
        return out, 1 / 60


# --- one averaged stride --------------------------------------------------------------------------------------

def stride(o, dt):
    leg = np.mean([np.linalg.norm(o["hip" + s] - o["knee" + s], axis=1).mean() + np.linalg.norm(o["knee" + s] - o["ankle" + s], axis=1).mean() for s in "LR"])
    d = o["hips"][-1] - o["hips"][0]
    speed = np.hypot(d[0], d[2]) / ((len(o["hips"]) - 1) * dt)
    along = Rotation.from_euler("Y", -np.arctan2(d[0], d[2])).as_matrix()              # so that everybody goes to +Z
    p = {k: np.einsum("ij,nj->ni", along, v) for k, v in o.items() if v.ndim == 2}
    turn = {k: np.degrees(Rotation.from_matrix(np.einsum("ij,njk->nik", along, v)).as_euler("YXZ")) for k, v in o.items() if v.ndim == 3}
    t = np.arange(len(p["hips"]))
    middle = np.polyval(np.polyfit(t, p["hips"][:, 0], 1), t)
    steady = np.polyval(np.polyfit(t, p["hips"][:, 2], 2), t)
    floor = min(np.percentile(p["ankle" + s][:, 1], 3) for s in "LR")
    ahead = lambda v: np.degrees(np.arctan2(v[:, 2], -v[:, 1]))
    got, cycles = {}, []
    for s, side in (("L", 1), ("R", -1)):
        arm, fore, foot = p["elbow" + s] - p["shoulder" + s], p["wrist" + s] - p["elbow" + s], p["toe" + s] - p["ankle" + s]
        y = {
            "foot": np.degrees(np.arctan2(-foot[:, 1], np.hypot(foot[:, 2], foot[:, 0]))),
            "ankle_z": (p["ankle" + s][:, 2] - p["hips"][:, 2]) / leg, "ankle_y": (p["ankle" + s][:, 1] - floor) / leg,
            "arm": ahead(arm), "elbow": np.degrees(np.arccos(np.clip((unit(arm) * unit(fore)).sum(1), -1, 1))),
            "sway": side * (p["hips"][:, 0] - middle) / leg, "surge": (p["hips"][:, 2] - steady) / leg, "height": (p["hips"][:, 1] - floor) / leg,
        }
        for n in ("pelvis", "chest"):
            y[n + "_yaw"], y[n + "_lean"], y[n + "_roll"] = side * turn[n][:, 0], turn[n][:, 1], side * turn[n][:, 2]
        heels, _ = find_peaks(p["ankle" + s][:, 2] - p["hips"][:, 2], distance=int(0.40 / dt), prominence=0.12)
        for i, j in zip(heels[:-1], heels[1:]):
            cycles.append((j - i) * dt)
            for k, v in y.items():
                got.setdefault(k, []).append(np.interp(np.linspace(i, j, N, endpoint=False), t, v))
    c = {k: np.mean(v, 0) for k, v in got.items()}
    c.update(leg=leg, length=speed * np.mean(cycles) / leg)
    return c


def smooth(v, waves):
    f = np.fft.rfft(v)
    f[waves + 1:] = 0
    return np.fft.irfft(f, len(v))


def parts(c):
    """The averaged stride cut into the time the foot stands and the time it flies."""
    p = np.arange(N) / N
    flat = (p > 0.12) & (p < 0.28)
    low = c["ankle_y"][flat].min()
    roll = smooth(c["foot"] - c["foot"][flat].mean(), 9)
    way = smooth(c["ankle_z"], 9) + c["length"] * p
    pace = np.gradient(way) * N
    stands = next(i for i in range(N // 4, N) if pace[i] > 0.55 * c["length"] and roll[i] > 25) / N
    span = lambda v, a, b, on=0.0: np.interp(a + (b - a) * np.linspace(0, 1, 17), np.arange(-N, 2 * N) / N, np.concatenate([v - on, v, v + on]))
    rise = smooth(c["ankle_y"], 9) - low
    far = span(way, stands, 1, c["length"])
    # the right half of a body does what the left did half a stride before
    both = lambda v, waves, sign: (smooth(v, waves) + sign * np.roll(smooth(v, waves), N // 2)) / 2
    out = {"stands": stands, "HEIGHT": both(c["height"], 6, 1) - low, "SWAY": both(c["sway"], 3, -1), "SURGE": both(c["surge"], 4, 1),
           "ARM": smooth(c["arm"], 5), "ELBOW": smooth(c["elbow"], 5), "STAND_ROLL": span(roll, 0, stands), "FLY_ROLL": span(roll, stands, 1),
           "FLY_RISE": span(rise, stands, 1), "FLY_WAY": (far - far[0]) / (far[-1] - far[0])}
    for name, n in (("HIP", "pelvis"), ("CHEST", "chest")):
        out[name + "_YAW"] = both(c[n + "_yaw"], 5, -1)
        out[name + "_LEAN"] = both(c[n + "_lean"] - c[n + "_lean"].mean(), 5, 1)
        out[name + "_ROLL"] = both(c[n + "_roll"], 5, -1)
    return out


# --- the script -------------------------------------------------------------------------------------------------

TABLES = [                               # name, digits, a ring of the stride or a span of 17, what it is
    ("HEIGHT", 4, True, "hip joints above the ankle of a standing boot"),
    ("SWAY", 4, True, "to the left; this and what follows for the body belong to the left boot's stride"),
    ("SURGE", 4, True, "ahead of the steady pace"),
    ("HIP_YAW", 2, True, "the hips"),
    ("HIP_LEAN", 2, True, "the hips lean ahead and back round their mean"),
    ("HIP_ROLL", 2, True, "the hips tilt, + the left side up"),
    ("CHEST_YAW", 2, True, "the chest, against the floor"),
    ("CHEST_LEAN", 2, True, "the chest leans ahead and back round its mean"),
    ("CHEST_ROLL", 2, True, "the chest tilts"),
    ("ARM", 1, True, "the upper arm of the boot's own side, + ahead"),
    ("ELBOW", 1, True, "how far that elbow is bent"),
    ("STAND_ROLL", 1, False, "the standing foot: - on its heel, + on its toes"),
    ("FLY_ROLL", 1, False, "the foot in the air"),
    ("FLY_RISE", 4, False, "its ankle above that of a standing foot"),
    ("FLY_WAY", 4, False, "how much of its way is behind it"),
]
HEAD = '''class_name Gait
## How people walk and run, measured. Written by tools/people/gait.py out of
## motion recordings that are free to use (see assets/models/people/KAYNAKLAR.md);
## do not edit the numbers here. (Not constants: nested packed arrays read as
## noughts then.) Three gaits, each the mean of about ten people's strides: a
## slow walk, a walk, a run. Lengths are in legs (hip joint to ankle), turns in
## degrees about the body's axes (+Z ahead, the own left +X).
##
## A stride begins when a boot's heel comes down (0) and ends when it does so
## again (1). Rings go round with the stride; spans run from the beginning of
## the time a boot stands (or flies) to its end.

const GAITS := 3

## part of the stride a boot stands
'''
TAIL = '''

## Shares of the three gaits at a speed, `at` being the speeds they belong to.
static func shares(speed: float, at: Vector3) -> Vector3:
	if speed <= at.y:
		var k := smoothstep(at.x, at.y, speed)
		return Vector3(1.0 - k, k, 0.0)
	var r := smoothstep(at.y, at.z, speed)
	return Vector3(0.0, 1.0 - r, r)


static func stands(mix: Vector3) -> float:
	return STANDS[0] * mix.x + STANDS[1] * mix.y + STANDS[2] * mix.z


## A ring at `p` of the stride.
static func ring(table: Array[PackedFloat32Array], p: float, mix: Vector3) -> float:
	var n := table[0].size()
	var x := fposmod(p, 1.0) * n
	var i := int(x) % n
	var out := 0.0
	for g in GAITS:
		if mix[g] > 0.0:
			var t := table[g]
			out += mix[g] * cubic_interpolate(t[i], t[(i + 1) % n], t[(i + n - 1) % n], t[(i + 2) % n], x - floorf(x))
	return out


## A span at `u`, 0 .. 1.
static func span(table: Array[PackedFloat32Array], u: float, mix: Vector3) -> float:
	var n := table[0].size() - 1
	var x := clampf(u, 0.0, 1.0) * n
	var i := mini(int(x), n - 1)
	var out := 0.0
	for g in GAITS:
		if mix[g] > 0.0:
			var t := table[g]
			out += mix[g] * cubic_interpolate(t[i], t[i + 1], t[maxi(i - 1, 0)], t[mini(i + 2, n)], x - i)
	return out
'''


def row(values, digits):
    words = [("%.*f" % (digits, x)).rstrip("0").rstrip(".") for x in values]
    return "[" + ", ".join("0" if w in ("-0", "") else w for w in words) + "]"


def write(folder):
    library = Library(folder)
    got = {}
    for gait, names in GAITS.items():
        all_ = [parts(stride(*(library.walk(n[1:]) if n.startswith("@") else recorded(folder, n)))) for n in names]
        got[gait] = {k: np.mean([a[k] for a in all_], 0) for k in all_[0]}
        print(gait, "stands %.3f of a stride" % got[gait]["stands"])
    text = HEAD + "const STANDS := %s\n" % row([g["stands"] for g in got.values()], 3)
    for name, digits, ring, what in TABLES:
        text += "## %s\nstatic var %s: Array[PackedFloat32Array] = [\n" % (what, name)
        for g in got.values():
            v = np.interp(np.arange(24) / 24 * N, np.arange(N + 1), np.append(g[name], g[name][0])) if ring else g[name]
            text += "\t%s,\n" % row(v, digits)
        text += "]\n"
    OUT.write_text(text + TAIL)
    print("->", OUT)


# --- jumps ------------------------------------------------------------------------------------------------------

def jumps(folder):
    for name in JUMPS:
        o, dt = recorded(folder, name)
        leg = np.mean([np.linalg.norm(o["hip" + s] - o["knee" + s], axis=1).mean() + np.linalg.norm(o["knee" + s] - o["ankle" + s], axis=1).mean() for s in "LR"])
        toes = min(np.percentile(o["toe" + s][:, 1], 5) for s in "LR")
        air = np.minimum(o["toeL"][:, 1], o["toeR"][:, 1]) - toes > 0.045
        edges = np.flatnonzero(np.diff(np.concatenate([[0], air.astype(int), [0]])))
        a, b = max(zip(edges[::2], edges[1::2]), key=lambda e: e[1] - e[0])
        way = unit(o["pelvis"][a] @ np.array([0, 0, 1.0]) * np.array([1, 0, 1]))
        ahead = lambda v: np.degrees(np.arctan2(v @ way, -v[:, 1]))
        out = np.cross([0, 1, 0], way)
        c = {}
        for s, side in (("L", 1), ("R", -1)):
            thigh, shin, foot, arm, fore = (o[j + s] - o[i + s] for i, j in (("hip", "knee"), ("knee", "ankle"), ("ankle", "toe"), ("shoulder", "elbow"), ("elbow", "wrist")))
            for k, v in (("thigh", ahead(thigh)), ("knee", ahead(thigh) - ahead(shin)), ("foot", 90 - ahead(foot)), ("arm", ahead(arm)),
                         ("out", np.degrees(np.arcsin(np.clip(side * unit(arm) @ out, -1, 1)))), ("elbow", np.degrees(np.arccos(np.clip((unit(arm) * unit(fore)).sum(1), -1, 1))))):
                c[k] = c.get(k, 0) + v / 2
        high = (o["hips"][:, 1] - min(np.percentile(o["ankle" + s][:, 1], 5) for s in "LR")) / leg
        print("%s: %.2f s in the air, the hips rise %.2f legs" % (name, (b - a) * dt, high[a:b].max() - high[a]))
        for when in (-0.35, -0.25, -0.15, -0.07, 0, 0.25, 0.5, 0.75, 1, 1.05, 1.15, 1.3, 1.6):
            i = a + int(round((when * (b - a) if 0 <= when <= 1 else (when if when < 0 else (b - a) * dt + when - 1) / dt)))
            if 0 <= i < len(high):
                print("  %5.2f hips %.2f |" % (when, high[i]), "  ".join("%s %4.0f" % (k, v[i]) for k, v in c.items()))


if __name__ == "__main__":
    where = pathlib.Path(sys.argv[1]).resolve()
    if "--jumps" in sys.argv:
        jumps(where)
    else:
        write(where)
