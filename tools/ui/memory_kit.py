"""Building blocks for the remembered scenes on the memory cards: simple solid
shapes, the houses, wells and bells of Zuva, and its people in any pose.
Blender axes: x to the right, y away from the viewer, z up; metres.

Every material is an ink (a name in the scene's palette) plus the way its
gouge marks run ("grain"); print_memories.py turns that into a print.
"""
import json
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
import common as C  # noqa: E402

ZUVA_TTF = os.path.join(REPO, "assets", "fonts", "Zuva.ttf")
AXES = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))          # Godot -> Blender


class Scene:
    """One picture: its objects, its inks, its light and its camera."""

    def __init__(self, name, seed=1):
        C.clear_scene()
        old = bpy.data.collections.get("people")
        if old:                                              # emptied with the scene before
            bpy.data.collections.remove(old)
        self.name = name
        self.rnd = random.Random(seed)
        self.mats = {}
        self.info = {"name": name, "mats": {}, "sky": {}, "inks": {}}
        self.people = 0
        r = bpy.context.scene.render
        r.resolution_x, r.resolution_y, r.resolution_percentage = 1320, 1200, 100

    # --- inks -------------------------------------------------------------------------------

    def ink(self, name, grain="wrap", axis=(0.12, 0.10, 1.0), centre=None, tone=1.0, line=1.0, lift=0.0, pattern=0.0, emit=0.0, edge=True):
        """Material of an ink. grain: wrap (lines round the shape, square to
        `axis`), ring (circles round `centre` with `axis` as pole), flat, eye
        (dark, with a spark of light), look (human eyes toward `centre`).
        edge False: no dark outline round it."""
        key = (name, grain, tuple(axis), tuple(centre) if centre else None, tone, line, lift, pattern, emit, edge)
        if key in self.mats:
            return self.mats[key]
        m = bpy.data.materials.new("%s_%d" % (name, len(self.mats) + 1))
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1)
        b.inputs["Roughness"].default_value = 1.0
        b.inputs["Specular IOR Level"].default_value = 0.0
        if emit > 0.0:
            b.inputs["Emission Color"].default_value = (1, 1, 1, 1)
            b.inputs["Emission Strength"].default_value = emit
        m.pass_index = len(self.mats) + 1
        self.mats[key] = m
        self.info["mats"][str(m.pass_index)] = {"ink": name, "grain": grain, "axis": list(axis), "centre": list(centre) if centre else None,
                                                "tone": tone, "line": line, "lift": lift, "pattern": pattern, "emit": emit, "edge": edge}
        return m

    # --- solids -----------------------------------------------------------------------------

    def add(self, me, m, at=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), smooth=True, name="o"):
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        o.location = at
        o.rotation_euler = Euler([math.radians(a) for a in rot])
        o.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
        me.materials.clear()
        me.materials.append(m)
        if smooth:
            me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        return o

    def mesh(self, verts, faces, name="m"):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(v) for v in verts], [], faces)
        me.validate()
        me.update()
        return me

    def mesh_np(self, v, f, name="m"):
        """Mesh from numpy arrays: points (N, 3), triangles (M, 3)."""
        me = bpy.data.meshes.new(name)
        f = np.asarray(f, np.int32)
        me.vertices.add(len(v))
        me.vertices.foreach_set("co", np.asarray(v, np.float32).ravel())
        me.loops.add(f.size)
        me.loops.foreach_set("vertex_index", f.ravel())
        me.polygons.add(len(f))
        me.polygons.foreach_set("loop_start", np.arange(0, f.size, 3, dtype=np.int32))
        me.polygons.foreach_set("loop_total", np.full(len(f), 3, np.int32))
        me.validate()
        me.update()
        return me

    def lathe(self, profile, m, at=(0, 0, 0), n=56, rot=(0, 0, 0), scale=1.0, wob=0.0, seed=0):
        """Turned shape from (radius, height) points; wob makes it hand-made."""
        r = random.Random(seed)
        ph = [r.uniform(0, 6.28) for _ in range(4)]
        vs, fs = [], []
        for j, (rad, z) in enumerate(profile):
            for i in range(n):
                a = 2 * math.pi * i / n
                k = 1.0 + wob * (0.6 * math.sin(2 * a + ph[0] + z * 1.3) + 0.4 * math.sin(3 * a + ph[1]) + 0.35 * math.sin(5 * a + ph[2] + z * 4))
                vs.append((rad * k * math.cos(a), rad * k * math.sin(a), z))
        for j in range(len(profile) - 1):
            for i in range(n):
                k = (i + 1) % n
                fs.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
        if profile[0][0] > 1e-4:
            fs.append(tuple(reversed(range(n))))
        if profile[-1][0] > 1e-4:
            fs.append(tuple((len(profile) - 1) * n + i for i in range(n)))
        me = self.mesh(vs, fs)
        o = self.add(me, m, at, rot, scale)
        return self.crease(o, 40)

    def crease(self, o, deg=35):
        """Smooth shading that keeps sharp corners."""
        me = o.data
        me.use_auto_smooth = True
        me.auto_smooth_angle = math.radians(deg)
        return o

    def box(self, size, m, at=(0, 0, 0), rot=(0, 0, 0), bevel=0.02, seg=2, wob=0.0):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=size, verts=bm.verts)
        if wob > 0:
            for v in bm.verts:
                v.co += Vector([self.rnd.uniform(-wob, wob) for _ in range(3)])
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=seg, affect="EDGES", profile=0.6)
        me = bpy.data.meshes.new("box")
        bm.to_mesh(me)
        bm.free()
        return self.crease(self.add(me, m, at, rot))

    def ball(self, r, m, at=(0, 0, 0), squash=(1, 1, 1), rot=(0, 0, 0), sub=4):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
        me = bpy.data.meshes.new("ball")
        bm.to_mesh(me)
        bm.free()
        return self.add(me, m, at, rot, squash)

    def cyl(self, r, h, m, at=(0, 0, 0), r2=None, rot=(0, 0, 0), n=40, bevel=0.012):
        r2 = r if r2 is None else r2
        b = min(bevel, h * 0.4, r * 0.4)
        return self.lathe([(1e-5, 0), (r - b, 0), (r, b), (r2, h - b), (r2 - b, h), (1e-5, h)], m, at, n, rot)

    def tube(self, pts, r, m, closed=False, n=10, taper=None):
        cu = bpy.data.curves.new("tube", "CURVE")
        cu.dimensions = "3D"
        cu.bevel_depth = r
        cu.bevel_resolution = max(1, n // 4)
        cu.use_fill_caps = True
        sp = cu.splines.new("NURBS" if len(pts) > 2 else "POLY")
        sp.points.add(len(pts) - 1)
        for i, p in enumerate(pts):
            sp.points[i].co = (*p, 1)
            sp.points[i].radius = taper[i] if taper else 1.0
        if len(pts) > 2:
            sp.order_u = min(4, len(pts))
            sp.use_endpoint_u = not closed
            sp.use_cyclic_u = closed
            sp.resolution_u = 8
        o = bpy.data.objects.new("tube", cu)
        bpy.context.scene.collection.objects.link(o)
        return self._to_mesh(o, m)

    def _to_mesh(self, o, m):
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        mw = o.matrix_world.copy()
        bpy.data.objects.remove(o)
        n = self.add(me, m)
        n.matrix_world = mw
        return n

    def slab(self, outline, depth, m, at=(0, 0, 0), rot=(90, 0, 0), holes=(), bevel=0.01):
        """A flat shape (x, y points) with thickness; rot 90 about x stands it up facing the viewer."""
        cu = bpy.data.curves.new("slab", "CURVE")
        cu.dimensions = "2D"
        cu.fill_mode = "BOTH"
        cu.extrude = max(0.0005, depth / 2 - bevel)
        cu.bevel_depth = bevel
        cu.bevel_resolution = 1
        for pts in [outline] + list(holes):
            sp = cu.splines.new("POLY")
            sp.points.add(len(pts) - 1)
            for i, p in enumerate(pts):
                sp.points[i].co = (p[0], p[1], 0, 1)
            sp.use_cyclic_u = True
        o = bpy.data.objects.new("slab", cu)
        bpy.context.scene.collection.objects.link(o)
        o.location = at
        o.rotation_euler = Euler([math.radians(a) for a in rot])
        bpy.context.view_layer.update()
        return self.crease(self._to_mesh(o, m), 30)

    def text(self, s, size, m, at=(0, 0, 0), rot=(90, 0, 0), depth=0.03, font=ZUVA_TTF, bevel=0.004):
        cu = bpy.data.curves.new("text", "FONT")
        cu.body = s
        cu.font = bpy.data.fonts.load(font, check_existing=True)
        cu.size = size
        cu.extrude = depth / 2
        cu.bevel_depth = bevel
        cu.align_x = "CENTER"
        cu.align_y = "CENTER"
        o = bpy.data.objects.new("text", cu)
        bpy.context.scene.collection.objects.link(o)
        o.location = at
        o.rotation_euler = Euler([math.radians(a) for a in rot])
        bpy.context.view_layer.update()
        return self.crease(self._to_mesh(o, m), 30)

    def land(self, fn, x, y, m, n=(160, 160)):
        """Ground z = fn(x, y) over the ranges x, y."""
        xs = np.linspace(x[0], x[1], n[0])
        ys = np.linspace(y[0], y[1], n[1])
        vs = [(a, b, fn(a, b)) for b in ys for a in xs]
        fs = [(j * n[0] + i, j * n[0] + i + 1, (j + 1) * n[0] + i + 1, (j + 1) * n[0] + i) for j in range(n[1] - 1) for i in range(n[0] - 1)]
        return self.add(self.mesh(vs, fs), m)

    def rough(self, o, much, size, seed=0):
        """Hand-hewn: pushes the surface about by a soft noise."""
        t = bpy.data.textures.new("n", "CLOUDS")
        t.noise_scale = size
        e = bpy.data.objects.new("off", None)
        bpy.context.scene.collection.objects.link(e)
        e.location = (seed * 3.7, seed * 1.9, seed * 5.3)
        d = o.modifiers.new("Hewn", "DISPLACE")
        d.texture = t
        d.strength = much
        d.mid_level = 0.5
        d.texture_coords = "OBJECT"
        d.texture_coords_object = e
        return o

    def dense(self, o, level=2):
        s = o.modifiers.new("Fine", "SUBSURF")
        s.subdivision_type = "SIMPLE"
        s.levels = s.render_levels = level
        return o

    # --- things of Zuva ---------------------------------------------------------------------

    def bell(self, r, m, at, clap="key", yoke=None):
        """Hangs from `at`; r is the radius of its mouth."""
        h = r * 1.9
        prof = [(1e-5, 0), (r * 0.30, -0.01 * r), (r * 0.46, -h * 0.10), (r * 0.54, -h * 0.30), (r * 0.60, -h * 0.55), (r * 0.72, -h * 0.80), (r, -h), (r * 0.90, -h * 1.005), (r * 0.62, -h * 0.80),
                (r * 0.45, -h * 0.4), (1e-5, -h * 0.3)]
        o = self.lathe(prof, m, (at[0], at[1], at[2] - r * 0.35), 44)
        self.tube([(at[0], at[1], at[2] + 0.02), (at[0], at[1], at[2] - r * 0.4)], r * 0.09, self.ink(clap, "flat"))
        self.ball(r * 0.19, self.ink(clap, "flat"), (at[0], at[1], at[2] - r * 0.35 - h * 1.04), sub=3)
        for z in (0.62, 0.86):
            self.lathe([(r * (0.63 if z < 0.7 else 0.80), -h * z - r * 0.05), (r * (0.69 if z < 0.7 else 0.86), -h * z), (r * (0.63 if z < 0.7 else 0.80), -h * z + r * 0.05)], m, (at[0], at[1], at[2] - r * 0.35), 44)
        return o

    def jug(self, s, m, at, rot=(0, 0, 0), kind=0):
        prof = [[(0.10, 0), (0.17, 0.05), (0.22, 0.17), (0.20, 0.29), (0.11, 0.38), (0.075, 0.44), (0.09, 0.50), (0.10, 0.515), (0.075, 0.50), (0.06, 0.42)],
                [(0.08, 0), (0.12, 0.04), (0.14, 0.16), (0.12, 0.34), (0.07, 0.46), (0.05, 0.56), (0.075, 0.64), (0.08, 0.65), (0.055, 0.63), (0.04, 0.54)],
                [(0.13, 0), (0.20, 0.05), (0.235, 0.13), (0.20, 0.22), (0.13, 0.27), (0.12, 0.31), (0.15, 0.345), (0.155, 0.355), (0.12, 0.33), (0.10, 0.28)]][kind]
        o = self.lathe([(1e-5, 0)] + prof, m, at, 48, rot, s, wob=0.01)
        r = Matrix.Rotation(math.radians(rot[2]), 3, "Z") @ Matrix.Rotation(math.radians(rot[1]), 3, "Y") @ Matrix.Rotation(math.radians(rot[0]), 3, "X")
        top = prof[6][1]
        for sx in (-1, 1):
            pts = [Vector((sx * prof[5][0], 0, top - 0.02)), Vector((sx * (prof[2][0] + 0.03), 0, top - 0.01)), Vector((sx * (prof[2][0] + 0.05), 0, prof[3][1] + 0.02)), Vector((sx * (prof[3][0] - 0.01), 0, prof[3][1] - 0.02))]
            self.tube([tuple(Vector(at) + r @ (p * s)) for p in pts], 0.016 * s, m)
        return o

    def stones(self, r, rows, size, m, at=(0, 0, 0), n=16, seed=3, wob=0.02):
        """A round wall of laid stones (a well, a hearth)."""
        rnd = random.Random(seed)
        for j in range(rows):
            for i in range(n):
                a = 2 * math.pi * (i + 0.5 * (j % 2)) / n
                w = 2 * math.pi * r / n
                self.box((w * rnd.uniform(0.86, 0.95), size[0], size[1] * rnd.uniform(0.90, 0.97)), m,
                         (at[0] + r * math.cos(a), at[1] + r * math.sin(a), at[2] + size[1] * (j + 0.5)), (0, 0, math.degrees(a) + 90 + rnd.uniform(-2, 2)), min(size) * 0.22, 2, wob)

    def house(self, at, r, h, m, dark, door=None, windows=(), dome=0.55, turn=0.0, seed=0, rim=None, chimney=True):
        """A round clay house with a soft dome. windows: (angle, height, radius); angle 0 looks at the viewer."""
        prof = [(r * 1.04, 0), (r * 1.02, h * 0.3), (r, h * 0.8), (r * 1.05, h * 0.86), (r * 1.05, h * 0.92), (r * 0.97, h * 0.95)]
        for i in range(1, 9):
            a = math.pi / 2 * i / 8
            prof.append((max(1e-5, r * 0.97 * math.cos(a)), h * 0.95 + r * dome * math.sin(a)))
        self.lathe(prof, m, at, 72, (0, 0, turn), wob=0.012, seed=seed)
        for a, z, wr in windows:
            self.hole(at, r * 1.0, a + turn, z, wr, dark, rim or m)
        if door:
            self.arch_door((at[0], at[1], at[2]), r * 1.01, door.get("angle", 0) + turn, door["w"], door["h"], door["m"], rim or m)
        if chimney:
            self.cyl(r * 0.13, r * 0.42, m, (at[0] + r * 0.4, at[1] + r * 0.1, at[2] + h * 0.95 + r * dome * 0.78))

    def hole(self, at, r, ang, z, wr, dark, rim):
        a = math.radians(ang)
        d = Vector((math.sin(a), -math.cos(a), 0))
        p = Vector(at) + d * r + Vector((0, 0, z))
        rot = (90, 0, ang)
        self.cyl(wr, 0.05, dark, tuple(p - d * 0.01), rot=(90, 0, ang), bevel=0.001)
        pts = []
        side = Vector((math.cos(a), math.sin(a), 0))
        for i in range(20):
            t = 2 * math.pi * i / 20
            pts.append(tuple(p + d * 0.045 + side * wr * 1.06 * math.cos(t) + Vector((0, 0, wr * 1.06 * math.sin(t)))))
        self.tube(pts, wr * 0.13, rim, closed=True)
        return rot

    def arch(self, w, h, n=18):
        """Outline of a round-topped opening, bottom middle at the origin."""
        r = w / 2
        out = [(-r, 0), (r, 0), (r, h - r)]
        out += [(r * math.cos(math.pi * i / n), h - r + r * math.sin(math.pi * i / n)) for i in range(1, n)]
        return out + [(-r, h - r)]

    def arch_door(self, at, r, ang, w, h, m, rim):
        a = math.radians(ang)
        d = Vector((math.sin(a), -math.cos(a), 0))
        p = Vector(at) + d * r
        self.slab(self.arch(w * 1.26, h * 1.10), 0.10, rim, tuple(p), (90, 0, ang), [self.arch(w, h)])
        self.slab(self.arch(w, h), 0.06, m, tuple(p + d * 0.02), (90, 0, ang))

    def tree(self, at, s, leaf, trunk, seed=1):
        """Umbrella trees: a bent trunk, flat round crowns on two levels."""
        r = random.Random(seed)
        lean = r.uniform(-0.25, 0.25)
        top = Vector((at[0] + lean * s, at[1], at[2] + 1.6 * s))
        self.tube([at, (at[0] + 0.1 * s, at[1], at[2] + 0.6 * s), (at[0] + lean * 0.4 * s, at[1], at[2] + 1.1 * s), tuple(top)], 0.075 * s, trunk, taper=[1.5, 1.0, 0.8, 0.6])
        for i in range(4):
            a = r.uniform(0, 6.28)
            q = top + Vector((math.cos(a) * 0.5 * s * (i > 0), math.sin(a) * 0.3 * s * (i > 0), (0.16 - 0.17 * i) * s))
            k = (0.95 - 0.13 * i) * s
            self.ball(k * 0.62, leaf, tuple(q), (1.0, 0.9, 0.30), (0, r.uniform(-8, 8), 0))
            if i:
                self.tube([tuple(top - Vector((0, 0, 0.5 * s))), tuple(q)], 0.03 * s, trunk)

    # --- people -----------------------------------------------------------------------------

    def person(self, pid, at, face=0.0, scale=1.0, pose=None, inks=None, skip=(), head=1.0, sink=0.0, shut=0.0):
        """One of the people of Zuva. face: 0 looks at the viewer, 90 to the
        right. pose: bone -> (x, y, z) degrees in the person's own axes (see
        Visitor). inks: part name (or its start) -> material; "" is the rest.
        shut: 0 eyes open, 1 closed."""
        src = bpy.data.collections.get("people") or _people()
        ad = src.objects[pid + "_bones"]
        rig = bpy.data.objects.new("rig", ad.data)
        bpy.context.scene.collection.objects.link(rig)
        rig.location = (at[0], at[1], (at[2] if len(at) > 2 else 0.0) - sink)
        rig.rotation_euler = (0, 0, math.radians(face))
        rig.scale = (scale,) * 3
        bpy.context.view_layer.update()
        look = dict(REST[pid])
        look.update(pose or {})
        for bone, (x, y, z) in look.items():
            pb = rig.pose.bones.get(bone)
            if pb is None:
                continue
            g = Euler([math.radians(a) for a in (x, y, z)], "ZXY").to_matrix()         # as Godot's YXZ order
            r = AXES @ g @ AXES.transposed()
            m = pb.bone.matrix_local.to_3x3()
            pb.matrix_basis = (m.transposed() @ r @ m).to_4x4()
        yaw, roll, e, rest = LIDS[pid]
        wide = 92.8 + e - 2.0 * e * rest * 0.6
        ang = math.radians(wide + (92.8 - e - 3.0 - wide) * min(1.0, shut))
        for side, bone in ((-1.0, "lid_l"), (1.0, "lid_r")):
            pb = rig.pose.bones[bone]
            ax = (Matrix.Rotation(math.radians(yaw * side), 3, "Y") @ Matrix.Rotation(math.radians(roll * side), 3, "Z")) @ Vector((1, 0, 0))
            r = AXES @ Matrix.Rotation(-ang, 3, ax) @ AXES.transposed()
            m = pb.bone.matrix_local.to_3x3()
            pb.matrix_basis = (m.transposed() @ r @ m).to_4x4()
        if head != 1.0:
            pb = rig.pose.bones["head"]
            pb.scale = (head,) * 3
        ink = inks or {}
        self.people += 1
        for o in src.objects:
            if not o.name.startswith(pid + ":"):
                continue
            part = o.name.split(":")[1]
            if any(part.startswith(s) for s in skip):
                continue
            m = None
            for k in sorted(ink, key=len, reverse=True):
                if part.startswith(k):
                    m = ink[k]
                    break
            n = bpy.data.objects.new(part, o.data.copy())
            bpy.context.scene.collection.objects.link(n)
            for g in o.vertex_groups:
                n.vertex_groups.new(name=g.name)
            n.data.materials.clear()
            n.data.materials.append(m)
            n.pass_index = self.people
            mod = n.modifiers.new("Bones", "ARMATURE")
            mod.object = rig
            n.parent = rig
        return rig

    def grip(self, rig, bone="hand_r", off=(0, -0.09, 0.03)):
        """World place of a hand (off in the person's axes: x, up, ahead)."""
        bpy.context.view_layer.update()
        pb = rig.pose.bones[bone]
        m = pb.matrix @ pb.bone.matrix_local.to_3x3().transposed().to_4x4()
        return rig.matrix_world @ (m @ (AXES @ Vector(off)))

    def prop(self, path, mesh, at, rot=(0, 0, 0), scale=1.0, inks=(), grain="wrap", axis=(0.1, 0.1, 1.0), line=0.8):
        """A model of the game itself; its painted colours go to the nearest of `inks`."""
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(REPO, "assets", "models", path))
        new = [o for o in bpy.data.objects if o not in before]
        keep = None
        for o in new:
            if o.type == "MESH" and (mesh is None or o.name.split(".")[0] == mesh):
                keep = o
        m = self.ink("*" + "|".join(inks), grain, axis, line=line)
        src = keep.data.materials[0]
        tex = [n for n in src.node_tree.nodes if n.type == "TEX_IMAGE" and n.outputs["Color"].links and any(l.to_socket.name == "Base Color" or l.to_node.type in ("MIX", "MIX_RGB") for l in n.outputs["Color"].links)]
        c = m.copy()
        c.pass_index = m.pass_index
        if tex:
            t = c.node_tree.nodes.new("ShaderNodeTexImage")
            t.image = tex[0].image
            c.node_tree.links.new(t.outputs["Color"], c.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
        keep.parent = None
        keep.data.materials.clear()
        keep.data.materials.append(c)
        keep.matrix_world = Matrix.Translation(Vector(at)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Scale(scale, 4)
        for o in new:
            if o is not keep:
                bpy.data.objects.remove(o)
        return keep

    def steps(self, fn, x, y, step, top, side, n=(260, 200)):
        """Terraced land: the height fn(x, y) cut into flat steps; walls get their own ink."""
        xs, ys = np.linspace(x[0], x[1], n[0]), np.linspace(y[0], y[1], n[1])
        X, Y = np.meshgrid(xs, ys)
        h = np.vectorize(fn)(X, Y) / step
        f = np.floor(h)
        t = np.clip((h - f) / 0.16, 0, 1)                    # a steep little wall, then a flat field
        z = (f - 1 + t) * step
        vs = np.stack([X, Y, z], -1).reshape(-1, 3)
        fs = [(j * n[0] + i, j * n[0] + i + 1, (j + 1) * n[0] + i + 1, (j + 1) * n[0] + i) for j in range(n[1] - 1) for i in range(n[0] - 1)]
        me = self.mesh(vs, fs)
        o = self.add(me, top, smooth=False)
        me.materials.append(side)
        nz = np.empty(len(me.polygons) * 3, np.float32)
        me.polygons.foreach_get("normal", nz)
        me.polygons.foreach_set("material_index", (np.abs(nz.reshape(-1, 3)[:, 2]) < 0.80).astype(np.int32))
        return o

    # --- light, camera, passes ----------------------------------------------------------------

    def sun(self, d, energy=3.0, size=1.0):
        """Light coming from direction d."""
        l = bpy.data.lights.new("sun", "SUN")
        l.energy = energy
        l.angle = math.radians(size)
        o = bpy.data.objects.new("sun", l)
        bpy.context.scene.collection.objects.link(o)
        o.rotation_euler = Vector(d).to_track_quat("Z", "Y").to_euler()

    def lamp(self, at, energy, r=0.1):
        l = bpy.data.lights.new("lamp", "POINT")
        l.energy = energy
        l.shadow_soft_size = r
        o = bpy.data.objects.new("lamp", l)
        bpy.context.scene.collection.objects.link(o)
        o.location = at

    def camera(self, eye, at, fov=40.0, roll=0.0):
        cam = bpy.data.cameras.new("cam")
        cam.angle = math.radians(fov)
        cam.clip_end = 2000
        o = bpy.data.objects.new("cam", cam)
        bpy.context.scene.collection.objects.link(o)
        o.location = eye
        q = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y")
        o.rotation_euler = (q @ Euler((0, 0, math.radians(roll))).to_quaternion()).to_euler()
        bpy.context.scene.camera = o
        self.info["eye"] = list(eye)

    def to_picture(self, p):
        """Where a point of the scene lands in the picture (0..1 from the upper left)."""
        from bpy_extras.object_utils import world_to_camera_view
        bpy.context.view_layer.update()
        q = world_to_camera_view(bpy.context.scene, bpy.context.scene.camera, Vector(p))
        return [q.x, 1.0 - q.y]

    def shoot(self, out, size, ambient=0.35, samples=14):
        sc = bpy.context.scene
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = samples
        sc.cycles.use_denoising = False
        sc.cycles.max_bounces = 2
        sc.cycles.diffuse_bounces = 1
        sc.render.film_transparent = True
        sc.render.resolution_x, sc.render.resolution_y = size
        sc.render.resolution_percentage = 100
        if sc.world is None:
            sc.world = bpy.data.worlds.new("w")
        sc.world.use_nodes = True
        bg = sc.world.node_tree.nodes["Background"]
        bg.inputs[0].default_value = (1, 1, 1, 1)
        bg.inputs[1].default_value = ambient
        vl = sc.view_layers[0]
        vl.use_pass_normal = vl.use_pass_z = vl.use_pass_diffuse_direct = vl.use_pass_diffuse_indirect = vl.use_pass_diffuse_color = True
        vl.use_pass_material_index = vl.use_pass_object_index = vl.use_pass_position = True
        sc.use_nodes = True
        nt = sc.node_tree
        nt.nodes.clear()
        rl = nt.nodes.new("CompositorNodeRLayers")
        fo = nt.nodes.new("CompositorNodeOutputFile")
        tmp = os.path.join(out, "_tmp_" + self.name)
        fo.base_path = tmp
        fo.format.file_format = "OPEN_EXR"
        fo.format.color_depth = "32"
        fo.format.color_mode = "RGBA"
        fo.file_slots.clear()
        want = {"Alpha": 1, "Normal": 3, "Depth": 1, "DiffDir": 3, "DiffInd": 3, "DiffCol": 3, "IndexMA": 1, "IndexOB": 1, "Position": 3}
        for s in want:
            fo.file_slots.new(s)
            nt.links.new(rl.outputs[s], fo.inputs[s])
        sc.frame_set(1)
        bpy.ops.render.render(write_still=False)
        data = {}
        w, h = size
        for s, ch in want.items():
            img = bpy.data.images.load(os.path.join(tmp, s + "0001.exr"))
            a = np.empty(w * h * 4, np.float32)
            img.pixels.foreach_get(a)
            a = a.reshape(h, w, 4)[::-1]
            data[s] = a[..., :3].copy() if ch == 3 else a[..., 0].copy()
            bpy.data.images.remove(img)
        cam = sc.camera
        data["axes"] = np.array(cam.matrix_world.to_3x3().transposed())
        np.savez(os.path.join(out, self.name + ".npz"), **data)
        with open(os.path.join(out, self.name + ".json"), "w") as f:
            json.dump(self.info, f)
        print("SHOT", self.name, flush=True)


REST = {
    "zib": {"arm_l": (5, 0, -6), "arm_r": (5, 0, 6), "fore_l": (24, 22, 0), "fore_r": (24, -22, 0), "hand_l": (4, 0, 0), "hand_r": (4, 0, 0)},
    "zub": {"arm_l": (6, 0, -4), "arm_r": (6, 0, 4), "fore_l": (30, 14, 0), "fore_r": (30, -14, 0), "hand_l": (12, 0, 0), "hand_r": (12, 0, 0)},
    "zab": {"arm_l": (9, 0, -8), "arm_r": (9, 0, 8), "fore_l": (24, 16, 0), "fore_r": (24, -16, 0), "hand_l": (0, 0, 0), "hand_r": (0, 0, 0)},
}
## The eye's own turn (yaw, roll), the height of its opening and how far the lid rests over it (as in visitor.gd).
LIDS = {"zib": (27, 17, 31.4, 0.20), "zub": (22, -9, 36.4, 0.36), "zab": (27, 10, 49.1, 0.10)}
PEOPLE_BLEND = ""


def _people():
    """Loads the light copies of the sculpts (made once by memories.py --people)."""
    with bpy.data.libraries.load(PEOPLE_BLEND) as (src, dst):
        dst.collections = ["people"]
    return dst.collections[0]


def make_people(folder, path):
    """Light, weighted copies of the sculpted parts, kept in one .blend."""
    C.clear_scene()
    col = bpy.data.collections.new("people")
    bpy.context.scene.collection.children.link(col)
    for pid in ("zib", "zub", "zab"):
        z = np.load(os.path.join(folder, pid + ".npz"))
        with open(os.path.join(folder, pid + ".json")) as f:
            meta = json.load(f)
        ad = bpy.data.armatures.new(pid + "_bones")
        rig = bpy.data.objects.new(pid + "_bones", ad)
        col.objects.link(rig)
        bpy.context.view_layer.objects.active = rig
        rig.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        made = {}
        for b, (parent, at) in meta["joints"].items():
            e = ad.edit_bones.new(b)
            e.head = Vector((at[0], -at[2], at[1]))
            e.tail = e.head + Vector((0, 0, 0.05))
            e.roll = 0.0
            made[b] = e
            if parent:
                e.parent = made[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        rig.select_set(False)
        for i, p in enumerate(meta["parts"]):
            k = "p%02d_" % i
            v, f, w = z[k + "v"], z[k + "f"], z[k + "w"]
            me = bpy.data.meshes.new(p["name"])
            me.from_pydata(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).tolist(), [], f.tolist())
            me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
            o = bpy.data.objects.new(pid + ":" + p["name"], me)
            col.objects.link(o)
            for n, b in enumerate(p["bones"]):
                g = o.vertex_groups.new(name=b)
                q = np.round(w[:, n], 2)
                for val in np.unique(q):
                    if val > 0.004:
                        g.add(np.nonzero(q == val)[0].tolist(), float(val), "REPLACE")
            goal = 9000 if p["name"] == "Head" else 5200 if p["kind"] == "cloth" else 3000 if p["name"].startswith("Arm") else 500
            if len(me.polygons) > goal * 1.3:
                d = o.modifiers.new("Thin", "DECIMATE")
                d.ratio = goal / len(me.polygons)
                bpy.context.view_layer.objects.active = o
                o.select_set(True)
                bpy.ops.object.modifier_apply(modifier="Thin")
                o.select_set(False)
        print("PEOPLE", pid, sum(len(o.data.polygons) for o in col.objects if o.name.startswith(pid + ":")), flush=True)
    bpy.data.libraries.write(path, {col}, fake_user=True)
