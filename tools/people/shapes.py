"""Hard and padded shapes for the player's suit, on top of sdf.py: rounded
boxes, rods, hoops, outlines, limbs with a drawn profile and plates that follow
whatever lies under them. Everything is a signed distance (numpy, metres)."""

import numpy as np

import sdf as S
from sdf import V, su


PLAIN = [False]             # True: without grooves and rings, for the light mesh of the game


def smax(a, b, k):
    """Smooth intersection: a rounded edge of about k / 2."""
    return -su(-a, -b, k)


def smin_all(ds, k):
    d = ds[0]
    for e in ds[1:]:
        d = su(d, e, k)
    return d


def _local(p, c, m):
    q = p - V(*c)
    return q if m is None else q @ m


def rbox(p, c, half, r, m=None):
    """Box with rounded edges; m turns box space into body space."""
    d = np.abs(_local(p, c, m)) - (V(*half) - r)
    return np.sqrt((np.maximum(d, 0) ** 2).sum(1)) + np.minimum(d.max(1), 0) - r


def _round2(a, b, r):
    """Rounded corner of two distances."""
    a, b = a + r, b + r
    return np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - r


def rod(p, a, b, R, r):
    """Cylinder from a to b with rounded rims."""
    a, b = V(*a), V(*b)
    ln = float(np.linalg.norm(b - a))
    ax = (b - a) / ln
    q = p - (a + b) * 0.5
    t = q @ ax
    rad = np.sqrt(np.maximum((q * q).sum(1) - t * t, 0))
    return _round2(rad - R, np.abs(t) - ln * 0.5, r)


def hoop(p, c, R, wide, high, r, m=None, sx=1.0, sz=1.0):
    """Ring round the local y axis: `wide` across (radial) and `high` along the
    axis, both half sizes; sx, sz squeeze it into an oval."""
    q = _local(p, c, m)
    k = np.sqrt((q[:, 0] / sx) ** 2 + (q[:, 2] / sz) ** 2)
    return _round2(np.abs(k - R) - wide, np.abs(q[:, 1]) - high, r)


def outline(x, y, pts, r=0.0):
    """Signed distance to a closed outline in a plane, corners rounded by r."""
    P = np.asarray(pts, np.float32)
    n = len(P)
    best = np.full(len(x), 1e9, np.float32)
    inside = np.zeros(len(x), bool)
    j = n - 1
    for i in range(n):
        ax, ay = P[i]
        bx, by = P[j]
        ex, ey = bx - ax, by - ay
        wx, wy = x - ax, y - ay
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-12), 0, 1)
        dx, dy = wx - ex * t, wy - ey * t
        best = np.minimum(best, dx * dx + dy * dy)
        cross = ((ay > y) != (by > y)) & (x < (bx - ax) * (y - ay) / (by - ay + 1e-12) + ax)
        inside ^= cross
        j = i
    d = np.sqrt(best)
    return np.where(inside, -d, d) - r


def path(x, y, pts):
    """Distance to an open line in a plane."""
    P = np.asarray(pts, np.float32)
    best = np.full(len(x), 1e9, np.float32)
    for i in range(len(P) - 1):
        ax, ay = P[i]
        ex, ey = P[i + 1] - P[i]
        wx, wy = x - ax, y - ay
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-12), 0, 1)
        best = np.minimum(best, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
    return np.sqrt(best)


def line(dist, width=0.0016, deep=0.0022):
    """What to add to a distance to cut a fine groove where dist is 0."""
    if PLAIN[0]:
        return dist * 0.0
    return deep * np.exp(-((dist / width) ** 2))


def curve(t, keys):
    """Smooth value through (t, value) keys (monotone cubic)."""
    from scipy.interpolate import PchipInterpolator
    k = np.asarray(keys, float)
    return PchipInterpolator(k[:, 0], k[:, 1], extrapolate=False)(np.clip(t, k[0, 0], k[-1, 0])).astype(np.float32)


class Limb:
    """Frame of an arm or a leg from a to b. at(p) gives the way along it
    (metres from a), the distance from its axis and the angle round it
    (radians, 0 in front, + toward +x)."""

    def __init__(self, a, b, front=(0, 0, 1)):
        self.a, self.b = np.array(a, np.float64), np.array(b, np.float64)
        self.len = float(np.linalg.norm(self.b - self.a))
        self.y = (self.b - self.a) / self.len
        z = np.array(front, np.float64)
        z = z - self.y * (z @ self.y)
        self.z = z / np.linalg.norm(z)
        self.x = np.cross(-self.y, self.z)

    def at(self, p):
        q = p - self.a.astype(np.float32)
        t, x, z = q @ self.y.astype(np.float32), q @ self.x.astype(np.float32), q @ self.z.astype(np.float32)
        return t, np.sqrt(x * x + z * z), np.arctan2(x, z)

    def flat(self, p):
        """(along, sideways, forward) of the points."""
        q = p - self.a.astype(np.float32)
        return q @ self.y.astype(np.float32), q @ self.x.astype(np.float32), q @ self.z.astype(np.float32)

    def point(self, t, r=0.0, ang=0.0):
        return self.a + self.y * t + (self.x * np.sin(ang) + self.z * np.cos(ang)) * r

    def matrix(self):
        """Columns: across, against the limb (up), forward."""
        return np.stack([self.x, -self.y, self.z], 1).astype(np.float32)

    def body(self, p, keys, t0, t1, edge, bump=None):
        """A turned shape with the profile `keys` between t0 and t1."""
        t, r, a = self.at(p)
        R = curve(t, keys)
        if bump is not None:
            R = R + bump(t, a, p)
        return smax((r - R) * 0.94, np.maximum(t0 - t, t - t1), edge)


def march(fn, start, way, far=0.6):
    """First point of the surface from `start` along `way`, and its normal."""
    q = np.array(start, np.float64)
    w = np.array(way, np.float64)
    w /= np.linalg.norm(w)
    gone = 0.0
    for _ in range(160):
        d = float(fn(q[None].astype(np.float32))[0])
        if d < 0.0001 or gone > far:
            break
        q = q + w * max(d * 0.7, 0.0002)
        gone += max(d * 0.7, 0.0002)
    e = 0.0015
    g = np.array([float(fn((q + e * u)[None].astype(np.float32))[0]) - float(fn((q - e * u)[None].astype(np.float32))[0]) for u in np.eye(3)])
    return q, g / (np.linalg.norm(g) + 1e-12)


def frame(n, up=(0, 1, 0)):
    """Rotation whose third column is n: x across, y up the surface."""
    n = np.asarray(n, np.float64)
    u = np.asarray(up, np.float64)
    if abs(n @ u) > 0.97:
        u = np.array([0.0, 0.0, 1.0])
    x = np.cross(u, n)
    x /= np.linalg.norm(x)
    return np.stack([x, np.cross(n, x), n], 1).astype(np.float32)


def ribs(t, step, high, a=0.0, sharp=1.6):
    """Bellows: rounded rings along t."""
    if PLAIN[0]:
        return t * 0.0 + 0.22 * high
    s = 0.5 + 0.5 * np.cos(2 * np.pi * t / step + a)
    return high * (s ** (1.0 / sharp) * 2.0 - 1.0)


def merge(meshes):
    """Several (v, f) as one."""
    vs, fs, n = [], [], 0
    for v, f in meshes:
        vs.append(v)
        fs.append(f + n)
        n += len(v)
    return np.vstack(vs).astype(np.float32), np.vstack(fs).astype(np.int32)


__all__ = ["PLAIN", "smax", "smin_all", "rbox", "rod", "hoop", "outline", "path", "line", "curve", "Limb", "march", "frame", "ribs", "merge", "S"]
