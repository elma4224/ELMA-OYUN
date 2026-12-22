"""Turns the player's sculpted suit and heads into light, rigged .glb files.

    bash tools/people/get-human.sh <human>
    /opt/pyenv/bin/python tools/people/player.py <folder> --game
    /opt/pyenv/bin/python tools/people/faces.py <human>/src/mpfb/data <folder> --game
    bash tools/blender/blender.sh tools/blender/bake_player.py -- --src <folder> [--only suit,head_deniz]
        [--size 2048] [--out assets/models/people]

One suit serves everybody; the heads hang on the same bones (matched by name).
Left and right parts of the suit share their piece of the texture, so nothing
with letters may be a twin. The game colours the surfaces Suit, Plate, Accent
and Glove by itself (painted 0.80 grey), draws on Wrist (the screen) and Name
(the plate on the pack) and turns the panes of the helmet (Glass).

All bones are unturned, except the hands: their axes are the ones of hands.py,
so the finger poses of the first person fit here too.
"""

import argparse
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402
import build_workbench as W  # noqa: E402
import kit as K  # noqa: E402
from build_people import _back, _through_emission, lin, mesh_obj  # noqa: E402

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(REPO, "assets", "models", "people")
METAL = {"metal": 0.85}
APART = 3.0                                          # metres between the parts while they are baked
REACH = 0.0045                                       # how far the light mesh may lie from the sculpt

# triangles of the light meshes; anything else gets 160 + 5200 per square metre
LOW = {"Torso": 2600, "Waist": 1900, "Arm": 1100, "Elbow": 900, "Thigh": 1500, "Knee": 1200, "Calf": 900, "Chest": 2200, "Cap": 1700, "CapMark": 420, "Badge": 260,
       "Fore": 1100, "Watch": 900, "Belt": 900, "KneeCap": 520, "Shin": 1000, "Sole": 1500, "Boot": 1100, "Toe": 600, "Pack": 2200, "PackCore": 1300, "Tank": 800, "Shell": 2400,
       "Lining": 1100, "Bead": 900, "Cup": 420, "Pod": 700, "PodRing": 420, "GlassFront": 1500, "GlassTop": 900, "RimFront": 900, "RimTop": 700, "Collar": 1100, "NeckBellows": 1000,
       "H_Glove": 4600, "H_Palm": 420, "H_Shield": 460, "Hose": 1300, "Control": 700}
# more or less room in the texture than the size asks for
ROOM = {"Chest": 1.25, "Pack": 1.3, "PackCore": 1.3, "Cap": 1.15, "Shell": 1.2, "H_": 1.35, "Badge": 5.0, "Fore": 1.25, "Watch": 1.6, "Control": 1.5, "Display": 1.8, "Pod": 1.3, "Tank": 1.15,
        "Torso": 0.75, "Waist": 0.8, "NeckBellows": 0.7, "Lining": 0.6, "Sole": 0.75, "Knee": 0.85, "Elbow": 0.85, "Bead": 0.8, "Yoke": 0.7,
        "Face": 2.3, "Eye_": 3.2, "Brow": 2.0, "Lash": 0.5, "Hair": 0.9, "Beard": 1.1}
ONE_SIDE = ("Watch",)
FREE = ("Glass", "Name", "Wrist")                    # surfaces without a baked texture


def pick(table, name, fallback=None):
    """The entry of the longest key `name` starts with."""
    keys = [k for k in table if name.startswith(k)]
    return table[max(keys, key=len)] if keys else fallback


# --- prints ------------------------------------------------------------------------------------

def art_ship(d, w, h, im):
    e = Image.new("RGBA", (h, h), (0, 0, 0, 0))
    K.eclipse(K.INK)(ImageDraw.Draw(e), h, h, e)
    im.alpha_composite(e, (0, 0))
    K.text_fit(d, (int(h * 1.25), 0, w, h), "EKLİPS", "BarlowCondensed-Bold", K.INK, align="lm", pad=0.04)


def art_line(text):
    return lambda d, w, h, im: K.text_fit(d, (0, 0, w, h), text, "BarlowCondensed-SemiBold", K.INK, pad=0.06)


def art_badge(d, w, h, im):
    """The ship's eclipse without its outer ring: the metal rim is that ring."""
    m, r, light = w / 2, w / 2, "#f1e4c6"
    d.ellipse((0, 0, w, h), fill="#202b42")
    big, dark, off = r * 0.74, r * 0.53, r * 0.085
    d.ellipse((m - big, m - big, m + big, m + big), fill=light)
    d.ellipse((m - off - dark, m + off - dark, m - off + dark, m + off + dark), fill="#202b42")
    k = r * 0.66 * math.sqrt(0.5)
    d.polygon(K.star4(m + k, m - k, r * 0.62, r * 0.46, r * 0.13, -math.pi / 4), fill="#202b42")
    d.polygon(K.star4(m + k, m - k, r * 0.52, r * 0.38, r * 0.10, -math.pi / 4), fill=light)


def art_arrow(d, w, h, im):
    """Which way the valve opens: the same from both sides."""
    m, t = w / 2, w * 0.10
    d.polygon([(m, 0), (w, h * 0.34), (0, h * 0.34)], fill="#f1e4c6")
    d.rectangle((m - t, h * 0.44, m + t, h), fill="#f1e4c6")


FRONT, BEHIND = ((1, 0, 0), (0, 1, 0), (0, 0, 1)), ((-1, 0, 0), (0, 1, 0), (0, 0, -1))
# part: (drawing, pixels, middle, (right, up, out), metres)
PRINTS = {
    "Pack": [(art_ship, (1000, 200), (0, 1.056, -0.302), BEHIND, (0.180, 0.036)), (art_line("YAŞAM DESTEĞİ"), (720, 80), (0, 1.385, -0.305), BEHIND, (0.108, 0.012))],
    "Chest": [(art_line("JEOLOJİ"), (520, 110), (-0.088, 1.330, 0.16), FRONT, (0.066, 0.014))],
    "Shell": [(lambda d, w, h, im: K.eclipse(K.INK)(d, w, h, im), (300, 300), (0, 1.560, -0.18), BEHIND, (0.052, 0.052))],
    "Tank": [(art_arrow, (120, 240), (0.215, 1.205, -0.255), ((-0.62, 0, -0.785), (0, 1, 0), (0.785, 0, -0.62)), (0.018, 0.036))],
}


def print_image(i, fn, px):
    im = Image.new("RGBA", (px[0] * 2, px[1] * 2), (0, 0, 0, 0))
    fn(ImageDraw.Draw(im), px[0] * 2, px[1] * 2, im)
    im = K._premultiplied_resize(im, px)
    a = np.asarray(im, np.float32) / 255.0
    img = bpy.data.images.new("print_%d" % i, width=px[0], height=px[1], alpha=True)
    img.alpha_mode = "CHANNEL_PACKED"
    img.pixels.foreach_set(a[::-1].ravel())
    img.update()
    return img


# --- the sculpt ----------------------------------------------------------------------------------

def surface(p, prints):
    """The sculpt's look: its painted colour, the grain of its material, prints."""
    m = bpy.data.materials.new(p["name"] + "_hi")
    m.use_nodes = True
    t = W.Nodes(m)
    out = t.n("ShaderNodeOutputMaterial")
    out.name = "OUT"
    b = t.n("ShaderNodeBsdfPrincipled")
    b.name = "BSDF"
    t.link(b.outputs[0], out.inputs["Surface"])
    a, r = t.n("ShaderNodeAttribute"), t.n("ShaderNodeAttribute")
    a.attribute_name, r.attribute_name = "Paint", "Rest"
    pos, col, kind = r.outputs["Vector"], a.outputs["Color"], p["kind"]
    for img, at, (u, v, n), (w, h) in prints:
        def along(axis, size):
            q = t.n("ShaderNodeVectorMath", Vector=pos)
            q.operation = "SUBTRACT"
            q.inputs[1].default_value = at
            dot = t.n("ShaderNodeVectorMath")
            dot.operation = "DOT_PRODUCT"
            t.link(q.outputs["Vector"], dot.inputs[0])
            dot.inputs[1].default_value = axis
            return t.math("ADD", t.math("DIVIDE", dot.outputs["Value"], size), 0.5)
        uv = t.n("ShaderNodeCombineXYZ")
        t.link(along(u, w), uv.inputs[0])
        t.link(along(v, h), uv.inputs[1])
        tex = t.n("ShaderNodeTexImage", Vector=uv.outputs[0])
        tex.image, tex.extension, tex.interpolation = img, "CLIP", "Cubic"
        near = t.math("LESS_THAN", t.math("ABSOLUTE", t.math("SUBTRACT", along(n, 0.10), 0.5)), 0.5)
        mx = t.n("ShaderNodeMixRGB")
        t.link(t.math("MULTIPLY", tex.outputs["Alpha"], near), mx.inputs["Fac"])
        t.link(col, mx.inputs["Color1"])
        t.link(tex.outputs["Color"], mx.inputs["Color2"])
        col = mx.outputs[0]
    t.link(col, C._socket(b, "Base Color"))
    rough = t.math("ADD", p["rough"], t.math("MULTIPLY", t.math("SUBTRACT", t.noise(pos, 70.0, 3.0), 0.5), 0.12 if kind != "eye" else 0.0), clamp=True)
    t.link(rough, C._socket(b, "Roughness"))
    C._socket(b, "Metallic").default_value = METAL.get(kind, 0.0)
    if kind == "cloth":
        sep = t.n("ShaderNodeSeparateXYZ", Vector=pos)
        weave = t.math("MULTIPLY", t.math("SINE", t.math("MULTIPLY", t.math("ADD", sep.outputs[0], sep.outputs[2]), 1500.0)), t.math("SINE", t.math("MULTIPLY", sep.outputs[1], 1500.0)))
        h, strength, dist = t.math("ADD", t.math("MULTIPLY", weave, 0.35), t.noise(pos, 110.0, 4.0)), 0.40, 0.0011
    elif kind == "plate":
        h, strength, dist = t.noise(pos, 240.0, 2.0), 0.05, 0.0004
    elif kind == "skin":
        pores = t.n("ShaderNodeTexVoronoi", Vector=pos, Scale=900.0)
        h, strength, dist = t.math("ADD", t.math("MULTIPLY", pores.outputs["Distance"], 0.8), t.noise(pos, 260.0, 3.0)), 0.16, 0.0004
    elif kind == "eye":
        return m
    else:
        h, strength, dist = t.noise(pos, 170.0, 3.0), 0.10, 0.0005
    bump = t.n("ShaderNodeBump", Height=h)
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = strength, dist
    t.link(bump.outputs["Normal"], C._socket(b, "Normal"))
    return m


def read(src, name):
    z = np.load(os.path.join(src, name + ".npz"))
    with open(os.path.join(src, name + ".json")) as f:
        meta = json.load(f)
    for i, p in enumerate(meta["parts"]):
        k = "p%03d_" % i
        for n in ("v", "f", "c", "w", "low_v", "low_f"):
            if k + n in z:
                p[n] = z[k + n]
        p["morph"] = {n: z[k + "m_" + n] for n in p.get("morph", [])}
        if p["name"] == "WatchGlass":
            p["slot"] = "Wrist"
        elif p["name"] == "NamePlate":
            p["slot"] = "Name"
    return meta


def sculpt(p, pictures):
    o = mesh_obj(p["name"] + "_hi", p["v"], p["f"])
    col = lin(np.clip(p["c"], 0, 1)).astype(np.float32)
    a = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.hstack([col, np.ones((len(col), 1), np.float32)]).ravel())
    r = o.data.attributes.new("Rest", "FLOAT_VECTOR", "POINT")
    r.data.foreach_set("vector", p["v"].astype(np.float32).ravel())
    o.data.materials.append(surface(p, pictures))
    return o


# --- the light mesh ------------------------------------------------------------------------------

def light_mesh(p, hi):
    if p["morph"]:                                       # a face: its light mesh carries the shapes, as it is
        return mesh_obj(p["name"], p["low_v"], p["low_f"])
    v, f = p.get("low_v", p["v"]), p.get("low_f", p["f"])
    # flat faces on the grid of the sculpt leave points on top of each other
    _, first, inv = np.unique(np.round(v / 0.00016).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    f = inv.reshape(-1)[f]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    o = mesh_obj(p["name"], v[first], f)
    area = sum(q.area for q in o.data.polygons)
    want = p.get("low") or pick(LOW, p["name"], 0) or int(160 + 5200 * area)
    if want < len(o.data.polygons):
        d = o.modifiers.new("Thin", "DECIMATE")
        d.ratio = want / float(len(o.data.polygons))
        C.select_only([o])
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="Thin")
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
    bmesh.ops.dissolve_degenerate(bm, dist=0.0001, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    loose = [q for q in bm.verts if not q.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    o.data.validate()
    o.data.polygons.foreach_set("use_smooth", np.ones(len(o.data.polygons), bool))
    return o


def points(o):
    a = np.empty(len(o.data.vertices) * 3, np.float32)
    o.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def corners(o):
    a = np.empty(len(o.data.loops), np.int32)
    o.data.loops.foreach_get("vertex_index", a)
    return a.reshape(-1, 3)


def flipped(v, f):
    return v * np.array([-1, 1, 1], np.float32), f[:, ::-1]


def drop_hidden(parts):
    """Takes away what no eye can reach: the insides of plates, cloth under them."""
    v, f, at, n = [], [], [], 0
    for p in parts:
        if p["slot"] == "Glass":
            continue
        a, b = points(p["lo"]), corners(p["lo"])
        for q, g in ((a, b), flipped(a, b)) if p["twin"] else ((a, b),):
            v.append(q)
            f.append(g + n)
            n += len(q)
    tree = BVHTree.FromPolygons(np.concatenate(v).tolist(), np.concatenate(f).tolist(), all_triangles=True)
    rng = np.random.default_rng(3)
    dirs = rng.normal(size=(56, 3))
    dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
    before = after = 0
    for p in parts:
        a, b = points(p["lo"]), corners(p["lo"])
        before += len(b)
        if p["slot"] == "Glass":                                  # the outer skin of a pane is enough
            mid = a[b].mean(1)
            nrm = np.cross(a[b[:, 1]] - a[b[:, 0]], a[b[:, 2]] - a[b[:, 0]])
            keep = (nrm * (mid - np.array([0, 0.006, 1.605]))).sum(1) > 0
        else:
            t = a[b]
            nrm = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
            nrm /= np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-12
            seen = np.zeros(len(b), bool)
            for spot in ((1 / 3, 1 / 3, 1 / 3), (0.7, 0.15, 0.15), (0.15, 0.7, 0.15), (0.15, 0.15, 0.7)):
                mid = (t * np.array(spot)[None, :, None]).sum(1) + nrm * 0.0012
                for i in np.nonzero(~seen)[0]:
                    o, m = Vector(mid[i]), nrm[i]
                    for d in dirs:
                        w = d if d @ m > 0 else -d
                        if tree.ray_cast(o, Vector(w), 0.9)[0] is None:
                            seen[i] = True
                            break
            keep = seen
            for _ in range(2):                                        # and two rows around it
                ok = np.zeros(len(a), bool)
                ok[b[keep].ravel()] = True
                keep = keep | ok[b].any(1)
        after += int(keep.sum())
        if keep.all():
            continue
        if not keep.any():
            p["gone"] = True
            continue
        used = np.unique(b[keep])
        back = np.full(len(a), -1, np.int32)
        back[used] = np.arange(len(used))
        g = np.stack([a[used][:, 0], a[used][:, 2], -a[used][:, 1]], 1)       # back to Godot axes
        old = p["lo"]
        p["lo"] = mesh_obj(p["name"], g, back[b[keep]])
        for d in p["morph"]:
            p["morph"][d] = p["morph"][d][used]
        bpy.data.objects.remove(old, do_unlink=True)
    print("SEEN", after, "of", before, "triangles", flush=True)
    return [p for p in parts if not p.get("gone")]


def bones_on(p):
    """The light mesh follows the bones as the sculpt under it does."""
    lo, names = p["lo"], p["bones"]
    n = len(lo.data.vertices)
    if len(names) == 1:
        lo.vertex_groups.new(name=names[0]).add(list(range(n)), 1.0, "REPLACE")
        return
    v = p["v"]
    tree = KDTree(len(v))
    for i, q in enumerate(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)):
        tree.insert(q, i)
    tree.balance()
    near = np.array([tree.find(q)[1] for q in points(lo)])
    w = p["w"][near].copy()
    order = np.argsort(-w, 1)[:, 4:]                                 # four bones a point are enough
    np.put_along_axis(w, order, 0.0, 1)
    w[w < 0.01] = 0.0
    w /= w.sum(1, keepdims=True)
    for k, name in enumerate(names):
        g = lo.vertex_groups.new(name=name)
        for i in np.nonzero(w[:, k] > 0)[0]:
            g.add([int(i)], float(w[i, k]), "REPLACE")


def charts(o, cone=68.0, least=0.035):
    """Cuts a light mesh into a few pieces that bend little (seams on their
    borders), so that each can be laid flat almost without stretching."""
    import heapq
    me = o.data
    v, f = points(o), corners(o)
    n = len(f)
    nrm = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    area = np.linalg.norm(nrm, axis=1)
    e = np.sort(np.stack([f, np.roll(f, -1, 1)], -1).reshape(-1, 2), 1)
    edges, inv, cnt = np.unique(e, axis=0, return_inverse=True, return_counts=True)
    inv = inv.reshape(-1)
    order = np.argsort(inv, kind="stable")
    first = np.concatenate([[0], np.cumsum(cnt)])[:-1]
    two = np.nonzero(cnt == 2)[0]
    fa, fb = order[first[two]] // 3, order[first[two] + 1] // 3
    ln = np.linalg.norm(v[edges[two, 0]] - v[edges[two, 1]], axis=1)
    near = [[] for _ in range(n)]
    for a, b, q in zip(fa.tolist(), fb.tolist(), ln.tolist()):
        near[a].append((b, q))
        near[b].append((a, q))
    s = nrm.copy()
    for _ in range(3):                                   # the bend of the surface, not of single triangles
        t = s.copy()
        np.add.at(t, fa, s[fb])
        np.add.at(t, fb, s[fa])
        s = t
    s /= np.linalg.norm(s, axis=1, keepdims=True) + 1e-12
    lim = math.cos(math.radians(cone))
    unit = s.tolist()
    seeds = [int(np.argmax(area))]
    for turn in range(5):
        lab = np.full(n, -1, np.int32)
        heap, proxy = [], [unit[i] for i in seeds]
        for k, i in enumerate(seeds):
            heapq.heappush(heap, (-1.0, i, k))
        i0 = 0
        rank = np.argsort(-area)
        while True:
            while heap:
                c, i, k = heapq.heappop(heap)
                if lab[i] >= 0:
                    continue
                lab[i] = k
                p = proxy[k]
                for j, q in near[i]:
                    if lab[j] < 0:
                        u = unit[j]
                        d = u[0] * p[0] + u[1] * p[1] + u[2] * p[2]
                        if d > lim:
                            heapq.heappush(heap, (1.0 - d, j, k))
            while i0 < n and lab[rank[i0]] >= 0:
                i0 += 1
            if i0 >= n:
                break
            seeds.append(int(rank[i0]))
            proxy.append(unit[rank[i0]])
            heapq.heappush(heap, (-1.0, int(rank[i0]), len(proxy) - 1))
        # small pieces join the neighbour they share the longest border with
        while True:
            size = np.bincount(lab, area, minlength=lab.max() + 1)
            some = np.nonzero((size > 0) & (size < least * area.sum()))[0]
            done = True
            for k in some[np.argsort(size[some])]:
                on = (lab[fa] == k) != (lab[fb] == k)
                if not on.any():
                    continue
                other = np.where(lab[fa[on]] == k, lab[fb[on]], lab[fa[on]])
                lab[lab == k] = int(np.argmax(np.bincount(other, ln[on])))
                done = False
                break
            if done:
                break
        if turn == 4:
            break
        seeds = []
        for k in np.unique(lab):                         # start again from the middle of every piece
            on = np.nonzero(lab == k)[0]
            m = (s[on] * area[on, None]).sum(0)
            m /= np.linalg.norm(m) + 1e-12
            seeds.append(int(on[np.argmax((s[on] @ m) + 1e-3 * area[on] / area.max())]))
    # a ring lies flat with a big hole in it: cut it into three bows
    top = int(lab.max()) + 1
    mid = v[f].mean(1)
    for k in np.unique(lab):
        on = np.nonzero(lab == k)[0]
        inner = ((lab[fa] == k) & (lab[fb] == k)).sum()
        if len(np.unique(f[on])) - (3 * len(on) - inner) + len(on) > 0:
            continue                                     # a sheet without a hole
        m = (mid[on] * area[on, None]).sum(0) / area[on].sum()
        _, _, ax = np.linalg.svd((mid[on] - m) * np.sqrt(area[on, None]), full_matrices=False)
        q = (mid[on] - m) @ ax.T
        far = np.hypot(q[:, 0], q[:, 1])
        if np.median(far) < 0.55 * far.max():
            continue                                     # a sheet with a small hole
        part = np.floor((np.arctan2(q[:, 1], q[:, 0]) / math.tau + 0.5) * 3).astype(int) % 3
        for j in (1, 2):
            lab[on[part == j]] = top
            top += 1
    return lab


def seams(o, lab):
    """Marks the borders between the pieces."""
    f = corners(o)
    e = np.sort(np.stack([f, np.roll(f, -1, 1)], -1).reshape(-1, 2), 1)
    edges, inv, cnt = np.unique(e, axis=0, return_inverse=True, return_counts=True)
    inv = inv.reshape(-1)
    own = np.repeat(lab, 3)
    lo, hi = np.full(len(edges), 1 << 30), np.full(len(edges), -1)
    np.minimum.at(lo, inv, own)
    np.maximum.at(hi, inv, own)
    lut = {(int(a), int(b)): bool(c) for (a, b), c in zip(edges, (cnt != 2) | (lo != hi))}
    for q in o.data.edges:
        a, b = q.vertices
        q.use_seam = lut[(min(a, b), max(a, b))]


def halved(o, lab, bad):
    """Cuts every piece that has a triangle of `bad` in two."""
    v, f = points(o), corners(o)
    mid, top = v[f].mean(1), int(lab.max()) + 1
    for k in np.unique(lab[bad]):
        on = np.nonzero(lab == k)[0]
        if len(on) < 2:
            continue
        m = mid[on] - mid[on].mean(0)
        _, _, ax = np.linalg.svd(m, full_matrices=False)
        far = m @ ax[0]
        lab[on[far > np.median(far)]] = top
        top += 1
    return lab


def turned_over(me):
    """The triangles that lie face down in the texture."""
    uv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers[0].data.foreach_get("uv", uv)
    t = uv.reshape(-1, 3, 2)
    a, b = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    k = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]
    return np.nonzero(k < -1e-4 * np.abs(k).mean())[0]


def unwrap(parts, size):
    pieces = 0
    for p in parts:
        me = p["lo"].data
        while me.uv_layers:
            me.uv_layers.remove(me.uv_layers[0])
        me.uv_layers.new(name="UVMap")
        if p["slot"] in ("Name", "Wrist"):
            flat_uv(p)
            continue
        if p["slot"] == "Glass":
            continue
        plain = p["name"][:4] == "Lash"
        lab = None if plain else charts(p["lo"])
        C.select_only([p["lo"]])
        bpy.context.view_layer.objects.active = p["lo"]
        for turn in range(12):
            if not plain:
                seams(p["lo"], lab)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            if plain:
                bpy.ops.uv.smart_project(angle_limit=math.radians(72), island_margin=0.0, area_weight=0.5, correct_aspect=True, scale_to_bounds=False)
            else:
                bpy.ops.uv.unwrap(method="ANGLE_BASED", fill_holes=True, correct_aspect=True, margin=0.0)
            bpy.ops.uv.average_islands_scale()
            bpy.ops.object.mode_set(mode="OBJECT")
            bad = [] if plain else turned_over(me)
            if len(bad) == 0:
                break
            lab = halved(p["lo"], lab, bad)                 # folded somewhere: smaller pieces
        if len(bad):
            print("FOLDED", p["name"], len(bad), flush=True)
        pieces += 0 if plain else len(np.unique(lab))
        area3 = sum(q.area for q in me.polygons)
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers[0].data.foreach_get("uv", uv)
        t = uv.reshape(-1, 3, 2)
        a, b = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
        area2 = 0.5 * np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum()
        me.uv_layers[0].data.foreach_set("uv", uv * math.sqrt(area3 / max(area2, 1e-12)) * pick(ROOM, p["name"], 1.0))
    textured = [p for p in parts if p["slot"] not in FREE]
    one = joined([copy_of(p["lo"]) for p in textured])
    C.select_only([one])
    bpy.context.view_layer.objects.active = one
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin_method="FRACTION", margin=3.0 / size)
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(one.data.loops) * 2, np.float32)
    one.data.uv_layers[0].data.foreach_get("uv", uv)
    at = 0
    for p in textured:
        n = len(p["lo"].data.loops)
        p["lo"].data.uv_layers[0].data.foreach_set("uv", uv[at * 2:(at + n) * 2])
        at += n
    t = uv.reshape(-1, 3, 2)
    a, b = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    turn = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]
    print("ROOM %.0f %% of the texture used, %d pieces, %d triangles turned over" % (50 * np.abs(turn).sum(), pieces, (turn < -1e-9).sum()), flush=True)
    bpy.data.objects.remove(one, do_unlink=True)


def flat_uv(p):
    """A picture straight on the face of a plate: 0..1 over its front."""
    me = p["lo"].data
    v = points(p["lo"])
    if p["slot"] == "Name":
        u, w = -v[:, 0], v[:, 2]
    else:
        m, c = np.array(p["frame"][1]), np.array(p["frame"][0])
        q = (np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1) - c) @ m
        u, w = q[:, 0], q[:, 1]
    k = [(q - q.min()) / (q.max() - q.min()) for q in (u, w)]
    li = corners(p["lo"]).ravel()
    me.uv_layers[0].data.foreach_set("uv", np.stack([k[0][li], k[1][li]], 1).astype(np.float32).ravel())


def copy_of(o):
    c = o.copy()
    c.data = o.data.copy()
    bpy.context.scene.collection.objects.link(c)
    return c


def joined(objs):
    C.select_only(objs)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    return objs[0]


def mirrored(o):
    """The other side of the body, with the same piece of the texture."""
    c = copy_of(o)
    c.data.transform(Matrix.Scale(-1, 4, Vector((1, 0, 0))))
    c.data.flip_normals()
    for g in c.vertex_groups:
        if g.name.endswith("_l"):
            g.name = g.name[:-2] + "_r"
    return c


# --- baking --------------------------------------------------------------------------------------

def bake(name, parts, size):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.use_denoising = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    imgs = {n: C._bake_image("%s_%s" % (name, n), size, non_color=n != "albedo") for n in ("albedo", "roughness", "metallic", "normal", "ao")}
    imgs["normal"].generated_color = (0.5, 0.5, 1.0, 1.0)
    mat = bpy.data.materials.new(name + "_mat")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    mat.node_tree.nodes.active = node
    textured = [p for p in parts if p["slot"] not in FREE]
    # soft shade of the whole figure on itself. What only one arm wears must not
    # leave its shade on the piece of the texture both arms share
    scene.cycles.samples = 48
    scene.world.light_settings.distance = 0.14
    node.image = imgs["ao"]
    lone = [p for p in textured if p["name"] in ONE_SIDE]
    others = [mirrored(p["lo"]) for p in textured if p["twin"]]
    for turn, some in enumerate(([p for p in textured if p not in lone], lone)):
        if not some:
            continue
        whole = joined([copy_of(p["lo"]) for p in some])
        whole.data.materials.clear()
        whole.data.materials.append(mat)
        rest = [copy_of(p["lo"]) for p in textured if p not in some] if turn else []
        for o in bpy.data.objects:
            o.hide_render = o is not whole and o not in others and o not in rest
        C.select_only([whole])
        bpy.context.view_layer.objects.active = whole
        bpy.ops.object.bake(type="AO", margin=8, use_clear=turn == 0, use_selected_to_active=False)
        for o in rest + [whole]:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in others:
        bpy.data.objects.remove(o, do_unlink=True)
    # every part a few steps from the next one, so that no part gets the paint of another
    his, los = [], []
    for i, p in enumerate(textured):
        c = copy_of(p["lo"])
        c.data.materials.clear()
        c.data.materials.append(mat)
        for o in (c, p["hi"]):
            o.data.transform(Matrix.Translation((i * APART, 0, 0)))
        his.append(p["hi"])
        los.append(c)
    hi, lo = joined(his), joined(los)
    for o in bpy.data.objects:
        o.hide_render = o is not hi and o is not lo
    mats = [m for m in hi.data.materials]
    for channel, socket in (("albedo", "Base Color"), ("roughness", "Roughness"), ("metallic", "Metallic"), ("normal", None)):
        node.image = imgs[channel]
        undo = _through_emission(mats, socket) if socket else []
        scene.cycles.samples = 5 if socket else 8
        bpy.ops.object.select_all(action="DESELECT")
        hi.select_set(True)
        lo.select_set(True)
        bpy.context.view_layer.objects.active = lo
        kw = {} if socket else {"normal_space": "TANGENT", "normal_r": "POS_X", "normal_g": "POS_Y", "normal_b": "POS_Z"}
        bpy.ops.object.bake(type="EMIT" if socket else "NORMAL", margin=8, use_clear=True, use_selected_to_active=True, cage_extrusion=REACH, max_ray_distance=REACH * 3.0, **kw)
        _back(undo)
        print("BAKED", name, channel, flush=True)
    for o in (hi, lo):
        bpy.data.objects.remove(o, do_unlink=True)
    al, ao = C.image_array(imgs["albedo"]), C.image_array(imgs["ao"])
    k = np.clip(ao[..., :1], 0, 1) ** 0.9
    warm = np.array([1.0, 0.94, 0.92], np.float32)
    al[..., :3] = np.clip(al[..., :3] * (0.52 + 0.48 * k) * (warm + (1 - warm) * k), 0.03, 0.96)
    imgs["albedo"].pixels.foreach_set(al.ravel().astype(np.float32))
    imgs["albedo"].update()
    return mat, imgs


# --- putting it together ---------------------------------------------------------------------------

def materials(parts, mat, imgs):
    keep = {k: imgs[k] for k in ("albedo", "roughness", "metallic", "normal")}
    for i in keep.values():
        i.pack()
    C._rebuild_textured(mat, keep, {"specular": 0.4, "emission_strength": 0.0})
    out = {}
    for p in parts:
        s = p["slot"] if p["kind"] not in ("skin", "hair", "eye") else p["kind"].capitalize()
        p["mat"] = s
        if s in out:
            continue
        if s in FREE:
            m = bpy.data.materials.new(s)
            m.use_nodes = True
            b = m.node_tree.nodes["Principled BSDF"]
            look = {"Glass": ("b9d9dc", 0.05, 0.16), "Name": ("d9cfbb", 0.55, 1.0), "Wrist": ("0f2a33", 0.12, 1.0)}[s]
            C._socket(b, "Base Color").default_value = C.hex_rgba(look[0])
            C._socket(b, "Roughness").default_value = look[1]
            if look[2] < 1.0:
                b.inputs["Alpha"].default_value = look[2]
                m.blend_method = "BLEND"
        else:
            m = mat.copy()
            m.name = s
            if s == "Light":
                b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
                pic = next(n for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image == imgs["albedo"])
                m.node_tree.links.new(pic.outputs["Color"], C._socket(b, "Emission Color", "Emission"))
                b.inputs["Emission Strength"].default_value = 1.0
        out[s] = m
    return out


def skeleton(name, joints):
    ad = bpy.data.armatures.new(name + "_bones")
    ao = bpy.data.objects.new("Bones", ad)
    bpy.context.scene.collection.objects.link(ao)
    C.select_only([ao])
    bpy.context.view_layer.objects.active = ao
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    axes = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))                 # Godot -> Blender
    for b, parent, at, turn in joints:
        e = ad.edit_bones.new(b)
        e.head = Vector((at[0], -at[2], at[1]))
        e.tail = e.head + Vector((0, 0, 0.05))
        e.roll = 0.0
        if turn is not None:
            m = (axes @ Matrix(turn)).to_4x4()
            m.translation = e.head
            e.matrix = m
        made[b] = e
        if parent:
            e.parent = made[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return ao


def build(src, name, out, size):
    C.clear_scene()
    meta = read(src, name)
    parts = meta["parts"]
    for n, (c, m) in meta.get("frames", {}).items():
        next(p for p in parts if p["name"] == n)["frame"] = (c, m)
    pictures = {n: [(print_image(i * 10 + j, q[0], q[1]),) + q[2:] for j, q in enumerate(some)] for i, (n, some) in enumerate(PRINTS.items())}
    if "Badge" in meta.get("frames", {}):
        c, m = meta["frames"]["Badge"]
        pictures["Badge"] = [(print_image(99, art_badge, (256, 256)), c, [[m[r][k] for r in range(3)] for k in range(3)], (0.0376, 0.0376))]
    for p in parts:
        p["hi"] = sculpt(p, pictures.get(p["name"].removesuffix("_l"), []))
        p["lo"] = light_mesh(p, p["hi"])
    print("LIGHT", sum(len(p["lo"].data.polygons) for p in parts), "triangles", flush=True)
    parts = drop_hidden(parts)
    for p in parts:
        bones_on(p)
    unwrap(parts, size)
    mat, imgs = bake(name, parts, size)
    mats = materials(parts, mat, imgs)
    whole = []
    for p in parts:
        lo = p["lo"]
        lo.data.materials.clear()
        lo.data.materials.append(mats[p["mat"]])
        if p["morph"]:
            lo.shape_key_add(name="Basis")
            v = points(lo)
            for n, d in p["morph"].items():
                key = lo.shape_key_add(name=n)
                key.data.foreach_set("co", (v + np.stack([d[:, 0], -d[:, 2], d[:, 1]], 1)).astype(np.float32).ravel())
        whole.append(lo)
        if p["twin"]:
            whole.append(mirrored(lo))
    whole.sort(key=lambda o: o.data.shape_keys is None)                  # the face first: it brings the shapes
    for o in list(bpy.data.objects):
        if o not in whole:
            bpy.data.objects.remove(o, do_unlink=True)
    body = joined(whole)
    body.name = body.data.name = "Body"
    body.hide_render = False
    arm = skeleton(name, meta["joints"])
    m = body.modifiers.new("Bones", "ARMATURE")
    m.object = arm
    body.parent = arm
    for k in ("lid", "open"):
        if k in meta:
            body["jk_" + k] = meta[k]
    os.makedirs(out, exist_ok=True)
    C.select_only([body, arm])
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                              export_materials="EXPORT", export_image_format="AUTO", export_texcoords=True, export_normals=True,
                              export_tangents=True, export_extras=True, export_cameras=False, export_lights=False,
                              export_skins=True, export_def_bones=False, export_animations=False, export_morph=bool(body.data.shape_keys),
                              export_morph_normal=True, export_morph_tangent=False, export_all_influences=False)
    print("PLAYER", name, [m.name for m in body.data.materials], len(body.data.polygons), "tris", os.path.getsize(path) // 1024, "KB", flush=True)


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--only", default="")
    ap.add_argument("--size", type=int, default=0)
    ap.add_argument("--out", default=OUT)
    a = ap.parse_args(argv)
    names = a.only.split(",") if a.only else sorted(f[:-4] for f in os.listdir(a.src) if f.endswith(".npz"))
    for n in names:
        build(a.src, n, a.out, a.size or (3072 if n == "suit" else 1024))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
