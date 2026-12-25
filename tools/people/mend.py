"""Takes the dark, jagged marks out of a baked texture.

    /opt/pyenv/bin/python tools/people/mend.py assets/models/people/hand.glb

While baking, a ray that starts beside the rim of a cuff can pass over it and
hit the wall inside. The texel then holds the shade of the inner side and a
normal that points into its own surface. Such texels are filled from the good
ones around them, never across the border of a UV island; an island that is
wrong all over (an inner wall nobody sees) stays as it is. build_people.py calls
mend() after every bake; the command above does it to a finished model. Run the
import afterwards.
"""

import io
import os
import sys

import numpy as np

EDGE = 2          # so many texels round a mark are mixed with it
MARGIN = 9        # the bake's own border round an island, a little more


def cover(tris, w, h):
    """Which texels lie on a triangle. `tris`: (n, 3, 2) in texels, row 0 where v is 0."""
    on = np.zeros((h, w), bool)
    for p in tris:
        x0, y0 = np.maximum(np.floor(p.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(p.max(0)).astype(int), (w - 1, h - 1))
        d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
        if x1 < x0 or y1 < y0 or abs(d) < 1e-9:
            continue
        x, y = np.arange(x0, x1 + 1)[None] + 0.5 - p[2, 0], np.arange(y0, y1 + 1)[:, None] + 0.5 - p[2, 1]
        a = ((p[1, 1] - p[2, 1]) * x + (p[2, 0] - p[1, 0]) * y) / d
        b = ((p[2, 1] - p[0, 1]) * x + (p[0, 0] - p[2, 0]) * y) / d
        on[y0:y1 + 1, x0:x1 + 1] |= (a >= 0) & (b >= 0) & (a + b <= 1)
    return on


def grown(m, n):
    for _i in range(n):
        q = m.copy()
        q[1:] |= m[:-1]
        q[:-1] |= m[1:]
        q[:, 1:] |= m[:, :-1]
        q[:, :-1] |= m[:, 1:]
        m = q
    return m


def _fill(maps, hole, known):
    """Lets the known texels grow into the hole, ring by ring. Returns what was filled."""
    h, w = hole.shape
    known = known.copy()
    done = np.zeros_like(hole)
    y, x = np.nonzero(hole)
    while len(y):
        ny = np.stack([np.maximum(y - 1, 0), np.minimum(y + 1, h - 1), y, y])
        nx = np.stack([x, x, np.maximum(x - 1, 0), np.minimum(x + 1, w - 1)])
        k = known[ny, nx].astype(np.float32)
        n = k.sum(0)
        now = n > 0
        if not now.any():
            break
        new = [(m[ny[:, now], nx[:, now]] * k[:, now, None]).sum(0) / n[now][:, None] for m in maps]
        for m, v in zip(maps, new):
            m[y[now], x[now]] = v
        known[y[now], x[now]] = done[y[now], x[now]] = True
        y, x = y[~now], x[~now]
    return done


def mend(maps, tris):
    """`maps`: {"normal": (h, w, c), …}, all 0..1 and of one size, changed in place. Returns the number of filled texels."""
    h, w = maps["normal"].shape[:2]
    on = cover(tris, w, h)
    bad = on & (maps["normal"][..., 2] < 0.49)
    hole = grown(bad, EDGE) & on
    done = _fill(list(maps.values()), hole, on & ~hole)
    rim = grown(done, MARGIN) & ~on
    _fill(list(maps.values()), rim, on & ~(hole & ~done))
    return int(done.sum())


def main():
    from PIL import Image

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from skin_tone import accessor, read, write
    path = sys.argv[1]
    j, body = read(path)
    views = [body[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in j["bufferViews"]]
    maps, at = {}, {}
    for im in j["images"]:
        kind = im["name"].rsplit("_", 1)[-1]
        at[kind] = im["bufferView"]
        maps[kind] = np.asarray(Image.open(io.BytesIO(views[at[kind]])).convert("RGB"), np.float32) / 255
    h, w = maps["normal"].shape[:2]
    tris = []
    for prim in (q for me in j["meshes"] for q in me["primitives"]):
        uv = accessor(j, body, prim["attributes"]["TEXCOORD_0"]) * [w, h]
        tris.append(uv[accessor(j, body, prim["indices"]).reshape(-1, 3).astype(np.int64)])
    old = {k: m.copy() for k, m in maps.items()}
    n = mend(maps, np.vstack(tris))
    for k, m in maps.items():
        px = np.uint8(np.clip(m, 0, 1) * 255 + 0.5)
        same = (np.abs(m - old[k]) < 1e-6).all(-1).mean()
        b = io.BytesIO()
        Image.fromarray(px).save(b, "PNG", compress_level=7)
        views[at[k]] = b.getvalue()
        print(k, "%.2f%% of it as before" % (100 * same))
    write(path, j, views)
    print(os.path.basename(path), n, "texels filled")


if __name__ == "__main__":
    main()
