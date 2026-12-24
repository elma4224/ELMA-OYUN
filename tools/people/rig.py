"""The bones of the player's figure: where they turn, how the soft parts follow
them, and a way to pose the sculpt itself for pictures (numpy, no Blender).

Turns are degrees (x, y, z) about the body's own axes, applied z, x, y: a
negative x lifts an arm or a leg forward, a negative y turns to the own right.
"""
import json
import os

import numpy as np
from scipy.spatial.transform import Rotation

import player as P
import sdf as S
from sdf import step01

SIDES = ("l", "r")
TOE = (0.007, -0.093, 0.076)             # from the ankle to where the sole gives, right behind the steel cap


def bones(suit, head=None, fingers=False):
    """[(name, parent, pivot), ...], parents first."""
    out = [("root", "", (0, 0, 0)), ("hips", "root", (0, 0.930, 0)), ("spine", "hips", (0, 1.000, 0)), ("chest", "spine", (0, 1.110, 0)),
           ("helmet", "chest", P.NECK), ("head", "chest", (0, 1.500, -0.024)), ("glass_a", "helmet", P.EAR), ("glass_b", "helmet", P.EAR)]
    for s in SIDES:
        k = np.array([1 if s == "l" else -1, 1, 1])
        eye = head.eye_c if head is not None else np.array([0.031, 1.6, 0.06])
        belt = suit.hip + np.array([0.050, 0.095, 0.0])
        out += [("eye_" + s, "head", eye * k), ("arm_" + s, "chest", suit.shoulder * k), ("cap_" + s, "chest", suit.shoulder * k),
                ("elbow_" + s, "arm_" + s, suit.elbow * k), ("fore_" + s, "arm_" + s, suit.elbow * k), ("hand_" + s, "fore_" + s, suit.wrist * k),
                ("thigh_" + s, "hips", suit.hip * k), ("tasset_" + s, "hips", belt * k), ("knee_" + s, "thigh_" + s, suit.knee * k),
                ("shin_" + s, "thigh_" + s, suit.knee * k), ("foot_" + s, "shin_" + s, suit.ankle * k), ("toe_" + s, "foot_" + s, (suit.ankle + np.array(TOE)) * k)]
        if fingers:
            import hands as H
            for f in list(H.FINGERS) + ["thumb"]:
                for i in range(3):
                    at = suit.hand_place(np.asarray(H.JOINTS[f][i]) * [-1, 1, 1]) * k
                    out.append(("%s%d_%s" % (f, i + 1, s), ("hand_" if i == 0 else "%s%d_" % (f, i)) + s, at))
    return [(n, p, np.array(at, float)) for n, p, at in out]


# bones that go part of the way with another one
FOLLOW = {"cap": ("arm", 0.45), "elbow": ("fore", 0.5), "knee": ("shin", 0.5), "tasset": ("thigh", 0.80)}


def toes(v):
    """How far a point of the boot goes with the toes: the edge leans back like the steel cap's."""
    return step01(v[:, 2] - 0.42 * np.maximum(v[:, 1] - 0.050, 0.0), 0.030, 0.080)


def weights(suit, part):
    """{bone: weight per point} of a part; hard parts hang on one bone."""
    v, w, name = part["v"], part["w"], part["name"]
    if "skin" in part:
        return part["skin"]
    if name in ("Torso", "Waist", "Yoke"):
        y = v[:, 1]
        a, b = step01(y, 0.945, 1.025), step01(y, 1.060, 1.150)
        return {"hips": 1 - a, "spine": a * (1 - b), "chest": a * b}
    side = name[-1]
    k = np.array([1 if side == "l" else -1, 1, 1], np.float32)
    if name[:-2] in ("Elbow", "Knee"):
        up, low, at, mine = (suit.arm, suit.fore, suit.elbow, ("arm_", "fore_")) if name[:-2] == "Elbow" else (suit.thigh, suit.shin, suit.knee, ("thigh_", "shin_"))
        m = up.y + low.y
        m = (m / np.linalg.norm(m)).astype(np.float32)
        reach = 0.052 if name[:-2] == "Elbow" else 0.066
        b = step01((v * k - at.astype(np.float32)) @ m, -reach, reach)
        return {mine[0] + side: 1 - b, mine[1] + side: b}
    if name[:-2] == "Thigh":
        t = suit.thigh.at(v * k)[0]
        b = step01(t, -0.085, 0.045)
        return {"hips": 1 - b, "thigh_" + side: b}
    if name[:-2] == "Boot":
        b = step01(v[:, 1], 0.165, 0.100)
        t = toes(v)
        return {"shin_" + side: 1 - b, "foot_" + side: b * (1 - t), "toe_" + side: b * t}
    if name[:-2] in ("Sole", "Instep"):
        t = toes(v)
        return {"foot_" + side: 1 - t, "toe_" + side: t}
    return {w: np.ones(len(v), np.float32)}


def frames(suit, turns, head=None, move=(0, 0, 0)):
    """{bone: (matrix, shift)} of every bone after the turns."""
    turns = dict(turns)
    for s in SIDES:
        for me, (other, much) in FOLLOW.items():
            if me + "_" + s not in turns and other + "_" + s in turns:
                r = Rotation.from_matrix(S.rot(*turns[other + "_" + s])).as_rotvec() * much
                turns[me + "_" + s] = Rotation.from_rotvec(r).as_matrix()
    out = {}
    for n, parent, at in bones(suit, head):
        r = turns.get(n, (0, 0, 0))
        r = np.asarray(r, float) if np.ndim(r) == 2 else S.rot(*r).astype(float)
        a, b = r, at - r @ at
        if n == "root":
            b = b + np.array(move, float)
        if parent:
            pa, pb = out[parent]
            a, b = pa @ a, pa @ b + pb
        out[n] = (a, b)
    return out


def pose(suit, parts, turns, head=None, move=(0, 0, 0)):
    fr = frames(suit, turns, head, move)
    alias = {"toe": "foot"}
    for p in parts:
        v = p["v"].astype(np.float64)
        out = np.zeros_like(v)
        for b, w in weights(suit, p).items():
            if b not in fr:
                b = "head" if b[:4] in ("lid_", "low_", "brow") else alias.get(b[:-2], "root") + b[-2:]
            a, t = fr[b]
            out += (v @ a.T + t) * np.asarray(w)[:, None]
        p["v"] = out.astype(np.float32)
    return parts


# finger poses of the game's hand (player_hand.gd), as far as the pictures need them
FINGER_POSES = {
    "easy": {"index": [0.0, 4.0, 8.0, 6.0], "middle": [0.0, 10.0, 13.0, 9.0], "ring": [0.0, 16.0, 17.0, 12.0], "pinky": [2.0, 20.0, 20.0, 14.0], "thumb": [-6.0, 8.0, -4.0, -4.0, 6.0, 0.0, -8.0, 6.0, 0.0]},
    "grip": {"index": [0.0, 58.9, 38.1, 36.5], "middle": [0.0, 62.4, 38.2, 40.0], "ring": [0.0, 50.7, 41.5, 38.0], "pinky": [0.0, 22.2, 38.6, 29.9], "thumb": [-17.7, -16.2, 55.2, 12.7, -3.6, -0.1, 16.7, -14.5, -0.8]},
    "cup": {"index": [2.0, 14.0, 16.0, 8.0], "middle": [0.0, 18.0, 18.0, 10.0], "ring": [-1.0, 20.0, 20.0, 12.0], "pinky": [-3.0, 20.0, 22.0, 12.0], "thumb": [-10.0, -12.0, 0.0, -6.0, 2.0, 0.0, -8.0, 4.0, 0.0]},
}


def bend_fingers(v, name):
    """Points of the right hand (hands.py space) after closing the fingers."""
    import hand_poses as HP
    import hands as H
    w = H.weights(v)
    table = FINGER_POSES[name]
    out = v * (w["hand"] + w["arm"])[:, None]
    for f in list(H.FINGERS) + ["thumb"]:
        _pts, fr = HP.thumb(table[f]) if f == "thumb" else HP.finger(f, table[f])
        for i, (g, at) in enumerate(fr):
            j = np.asarray(H.JOINTS[f][i], float)
            out = out + ((v - j) @ g.T + at) * w[f + str(i + 1)][:, None]
    return out.astype(np.float32)


# --- for the game ------------------------------------------------------------------------------

def hand_frame(suit, side):
    """Axes of the hand (columns), so that finger turns are the ones of hands.py."""
    m = suit.hand_m
    if side == "l":
        return m
    k = np.diag([-1.0, 1.0, 1.0])
    return k @ m @ k


def store_game(out, name, suit, plain):
    """Unique parts (the right side is the left one mirrored), with weights and
    bones; `plain` is the same suit without grooves, for the light mesh."""
    arrays, meta, names = {}, [], {p["name"] for p in suit.parts}
    smooth = {p["name"]: p for p in plain.parts}
    for p in suit.parts:
        n = p["name"]
        twin = n.endswith("_l") and n[:-2] + "_r" in names
        if n.endswith("_r") and n[:-2] + "_l" in names:
            continue
        k = "p%03d_" % len(meta)
        w = weights(suit, p)
        use = [b for b, q in w.items() if np.max(q) > 0.004]
        arrays[k + "v"], arrays[k + "f"], arrays[k + "c"] = p["v"].astype(np.float32), p["f"].astype(np.int32), p["col"]
        arrays[k + "low_v"], arrays[k + "low_f"] = smooth[n]["v"].astype(np.float32), smooth[n]["f"].astype(np.int32)
        arrays[k + "w"] = np.stack([np.asarray(w[b], np.float32) * np.ones(len(p["v"]), np.float32) for b in use], 1)
        meta.append({**{q: p[q] for q in ("name", "kind", "slot", "rough", "glow")}, "bones": use, "twin": twin})
    joints = [[n, p, [float(a) for a in at], hand_frame(suit, n[-1]).tolist() if n[:5] == "hand_" or n[:-3] in HAND_BONES else None] for n, p, at in bones(suit, None, True)]
    np.savez(os.path.join(out, name + ".npz"), **arrays)
    with open(os.path.join(out, name + ".json"), "w") as f:
        json.dump({"parts": meta, "joints": joints, "open": OPEN, "frames": {n: [np.asarray(c, float).tolist(), np.asarray(m, float).tolist()] for n, (c, m) in (("Badge", suit.badge_at), ("WatchGlass", suit.screen_at))}}, f)


HAND_BONES = ("index", "middle", "ring", "pinky", "thumb")
OPEN = [-166.0, -58.0]                          # degrees about x that open the panes (glass_a, glass_b)
