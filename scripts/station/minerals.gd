class_name Minerals
extends RefCounted
## Natural stone system: 8 minerals built from 4 procedural archetypes.
##   CLUSTER  hexagonal prism bunch on a small matte rock socket
##   CHUNK    raw fractured lump with large facets
##   MATRIX   dark host rock with blunt dodecahedral crystals sticking out
##   NODULE   rounded nodule, banded cut face or veined skin (procedural textures)
## Crystal faces are flat shaded with low roughness so facets catch the light;
## host rock is rough and matte.

enum Archetype { CLUSTER, CHUNK, MATRIX, NODULE }

const HOST_ROCK := Color("7d7a74")     # small matte rock socket under clusters
const MATRIX_ROCK := Color("4f5258")   # dark grey host rock for garnet

## Weight = chance when a geode is cracked (relative to the sum, 100).
const DATA := {
	&"quartz": {"tr": "Beyaz Kuvars", "en": "White Quartz", "archetype": Archetype.CLUSTER,
		"base": Color("d9dcd8"), "tip": Color("f7f8f5"), "rough": 0.2, "glow": 0.04,
		"count": [7, 9], "slender": 0.17, "weight": 30},
	&"amethyst": {"tr": "Ametist", "en": "Amethyst", "archetype": Archetype.CLUSTER,
		"base": Color("4a2a78"), "tip": Color("a77fdc"), "rough": 0.22, "glow": 0.05,
		"count": [7, 9], "slender": 0.24, "weight": 18},
	&"citrine": {"tr": "Sitrin", "en": "Citrine", "archetype": Archetype.CLUSTER,
		"base": Color("a8591c"), "tip": Color("f2b545"), "rough": 0.22, "glow": 0.05,
		"count": [6, 8], "slender": 0.3, "weight": 14},
	&"rose_quartz": {"tr": "Pembe Kuvars", "en": "Rose Quartz", "archetype": Archetype.CHUNK,
		"base": Color("d98a9c"), "tip": Color("efb6c3"), "rough": 0.24, "glow": 0.03,
		"pattern": "cloud", "weight": 14},
	&"turquoise": {"tr": "Turkuaz", "en": "Turquoise", "archetype": Archetype.NODULE,
		"base": Color("3fa9a3"), "tip": Color("6cc9bf"), "rough": 0.5, "glow": 0.0,
		"pattern": "veins", "weight": 9},
	&"malachite": {"tr": "Malahit", "en": "Malachite", "archetype": Archetype.NODULE,
		"base": Color("1d5a3c"), "tip": Color("3fa36b"), "rough": 0.6, "glow": 0.0,
		"pattern": "bands", "weight": 7},
	&"lapis": {"tr": "Lapis Lazuli", "en": "Lapis Lazuli", "archetype": Archetype.CHUNK,
		"base": Color("22398a"), "tip": Color("3553a8"), "rough": 0.35, "glow": 0.0,
		"pattern": "pyrite", "weight": 5},
	&"ruby": {"tr": "Ham Yakut", "en": "Raw Ruby", "archetype": Archetype.MATRIX,
		"base": Color("7a0f22"), "tip": Color("c4223d"), "rough": 0.18, "glow": 0.04,
		"weight": 3},
}

## Main tone of each stone: the faint glow that leaks through the second crack.
const HINT := {
	&"quartz": Color("d9dcd8"),
	&"amethyst": Color("a77fdc"),
	&"citrine": Color("f2b545"),
	&"rose_quartz": Color("e3a0b0"),
	&"turquoise": Color("5fc2b9"),
	&"malachite": Color("3fa36b"),
	&"lapis": Color("3553a8"),
	&"ruby": Color("c4223d"),
}

static var _mats := {}


static func ids() -> Array:
	return DATA.keys()


static func hint_color(id: StringName) -> Color:
	return HINT[id]


static func info(id: StringName) -> Dictionary:
	return DATA[id]


## Stable rarity tier for code and signals: common, uncommon, rare, very_rare.
static func rarity_tier(id: StringName) -> String:
	var w: int = DATA[id]["weight"]
	if w >= 15:
		return "common"
	if w >= 8:
		return "uncommon"
	if w >= 5:
		return "rare"
	return "very_rare"


## Turkish rarity label for display.
static func rarity(id: StringName) -> String:
	return {"common": "Yaygın", "uncommon": "Sık", "rare": "Nadir", "very_rare": "Çok nadir"}[rarity_tier(id)]


## Weighted random mineral for a freshly cracked geode.
static func roll(rng: RandomNumberGenerator) -> StringName:
	var total := 0
	for id in DATA:
		total += int(DATA[id]["weight"])
	var pick := rng.randi_range(1, total)
	for id in DATA:
		pick -= int(DATA[id]["weight"])
		if pick <= 0:
			return id
	return DATA.keys()[0]


## A whole natural specimen about `size` metres in radius, base at y = 0.
static func specimen(id: StringName, size := 0.04, seed_value := 1) -> Node3D:
	var d: Dictionary = DATA[id]
	var root := Node3D.new()
	root.name = "Specimen_%s" % id
	root.set_meta("mineral", id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mesh: ArrayMesh
	match d["archetype"]:
		Archetype.CLUSTER:
			mesh = _cluster(id, d, size, rng)
		Archetype.CHUNK:
			mesh = _chunk(id, d, size, rng)
		Archetype.MATRIX:
			mesh = _matrix(id, d, size, rng)
		Archetype.NODULE:
			mesh = _nodule(id, d, size, rng)
	var mi := MeshInstance3D.new()
	mi.name = "Stone"
	mi.mesh = mesh
	root.add_child(mi)
	return root


# --- materials --------------------------------------------------------------

## Glassy crystal faces: vertex colours carry the base-to-tip gradient.
static func crystal_material(id: StringName) -> StandardMaterial3D:
	var key := "crystal_%s" % id
	if not _mats.has(key):
		var d: Dictionary = DATA[id]
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = d["rough"]
		m.metallic = 0.0
		m.metallic_specular = 0.7
		if float(d["glow"]) > 0.0:
			m.emission_enabled = true
			m.emission = (d["tip"] as Color)
			m.emission_energy_multiplier = d["glow"]
		_mats[key] = m
	return _mats[key]


static func rock_material() -> StandardMaterial3D:
	if not _mats.has("rock"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.88
		_mats["rock"] = m
	return _mats["rock"]


## Stone with a procedural pattern, projected triplanar (no UVs needed).
static func _pattern_material(id: StringName, tex: Texture2D, rough: float, scale: float) -> StandardMaterial3D:
	var key := "pattern_%s" % id
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		m.roughness = rough
		m.metallic_specular = 0.6
		_mats[key] = m
	return _mats[key]


# --- textures ---------------------------------------------------------------

static func _noise_img(seed_value: int, freq: float, size: int, kind := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = kind
	n.frequency = freq
	return n.get_seamless_image(size, size, false, false, 0.1, true)


## Deep indigo with mottling, faint calcite streaks and gold pyrite flecks.
static func _lapis_texture() -> ImageTexture:
	var s := 256
	var mott := _noise_img(3, 0.02, s)
	var streak := _noise_img(8, 0.012, s)
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var deep := Color("1b2f78")
	var light := Color("3557b5")
	for y in s:
		for x in s:
			var c := deep.lerp(light, mott.get_pixel(x, y).r * 0.8)
			var st := streak.get_pixel(x, y).r
			if st > 0.78:
				c = c.lerp(Color("8f9bc0"), (st - 0.78) * 2.0)
			img.set_pixel(x, y, c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 90:
		var p := Vector2i(rng.randi_range(1, s - 4), rng.randi_range(1, s - 4))
		var gold := Color("d9b44a").lerp(Color("f3dc8a"), rng.randf())
		var r := rng.randi_range(1, 3)
		img.fill_rect(Rect2i(p, Vector2i(r, r)), gold)
		if r > 1:
			img.set_pixelv(p + Vector2i(r, 0), gold.darkened(0.25))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Soft milky clouds for rose quartz.
static func _cloud_texture(base: Color, light: Color) -> ImageTexture:
	var s := 128
	var n := _noise_img(12, 0.03, s)
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	for y in s:
		for x in s:
			img.set_pixel(x, y, base.lerp(light, n.get_pixel(x, y).r))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Turquoise: calm teal with a thin dark matrix web. The web is the edge set
## of a tileable jittered Voronoi diagram (F2 - F1 small), slightly warped.
static func _turquoise_texture() -> ImageTexture:
	var s := 256
	var g := 7
	var cell := float(s) / g
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var pts := []
	for cy in g:
		for cx in g:
			pts.append(Vector2(cx + rng.randf_range(0.15, 0.85), cy + rng.randf_range(0.15, 0.85)) * cell)
	var warp := FastNoiseLite.new()
	warp.seed = 2
	warp.frequency = 0.03
	var mott := _noise_img(9, 0.025, s)
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var a := Color("2f9e99")
	var b := Color("6fcfc3")
	var vein := Color("5e5246")
	for y in s:
		for x in s:
			var p := Vector2(x, y) + Vector2(warp.get_noise_2d(x, y), warp.get_noise_2d(x + 300, y)) * 6.0
			var gx := int(p.x / cell)
			var gy := int(p.y / cell)
			var f1 := 1e9
			var f2 := 1e9
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var cx := gx + ox
					var cy := gy + oy
					var q: Vector2 = pts[posmod(cy, g) * g + posmod(cx, g)]
					q += Vector2(floori(float(cx) / g), floori(float(cy) / g)) * s
					var dd := p.distance_to(q)
					if dd < f1:
						f2 = f1
						f1 = dd
					elif dd < f2:
						f2 = dd
			var c := a.lerp(b, mott.get_pixel(x, y).r)
			var e := f2 - f1
			if e < 2.2:
				c = c.lerp(vein, 1.0 - e / 2.2 * 0.6)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Malachite cut face: wavy concentric bands of greens around the centre.
static func _malachite_bands() -> ImageTexture:
	var s := 256
	var warp := FastNoiseLite.new()
	warp.seed = 17
	warp.frequency = 0.012
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var cols := [Color("0b3d27"), Color("15653f"), Color("2f9a62"), Color("63c48d"), Color("1a7449")]
	for y in s:
		for x in s:
			var p := Vector2(x - s / 2.0, y - s / 2.0)
			var r := p.length() + warp.get_noise_2d(x, y) * 26.0 + 9.0 * sin(p.angle() * 3.0)
			var t := fmod(r / 7.5, float(cols.size()))
			var i := int(t)
			var c: Color = (cols[i] as Color).lerp(cols[(i + 1) % cols.size()], smoothstep(0.75, 1.0, t - i))
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- geometry ---------------------------------------------------------------

## Flat polygon with per-vertex colours (gradient across a flat facet).
static func _poly_c(st: SurfaceTool, pts: Array, cols: Array, outward: Vector3) -> void:
	for i in range(1, pts.size() - 1):
		var idx := [0, i, i + 1]
		var a: Vector3 = pts[0]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var g := (b - a).cross(c - a)
		if g.length_squared() < 1e-16:
			continue
		if g.dot(outward) > 0.0:
			idx = [0, i + 1, i]
			g = -g
		var n := -g.normalized()
		for k in idx:
			st.set_color(cols[k])
			st.set_normal(n)
			st.add_vertex(pts[k])


## One hexagonal prism with a six-sided pointed termination, rooted at `base`.
static func add_prism(st: SurfaceTool, base: Vector3, axis: Vector3, length: float, radius: float, c_base: Color, c_tip: Color, rng: RandomNumberGenerator) -> void:
	var bas := MeshKit.basis_y(axis).rotated(axis.normalized(), rng.randf() * TAU)
	var y_top := length * rng.randf_range(0.62, 0.74)
	var apex := Vector3(rng.randf_range(-0.12, 0.12) * radius, length, rng.randf_range(-0.12, 0.12) * radius)
	var ring_b := []
	var ring_t := []
	for k in 6:
		var a := TAU * k / 6.0
		var w := radius * rng.randf_range(0.88, 1.08)
		ring_b.append(Vector3(cos(a) * w, 0, sin(a) * w))
		ring_t.append(Vector3(cos(a) * w * 0.96, y_top, sin(a) * w * 0.96))
	var c_mid := c_base.lerp(c_tip, 0.55)
	for k in 6:
		var k2 := (k + 1) % 6
		var shade := rng.randf_range(0.92, 1.08)
		var cb := MeshKit._tint(c_base, shade)
		var cm := MeshKit._tint(c_mid, shade)
		var ct := MeshKit._tint(c_tip, shade * rng.randf_range(0.97, 1.06))
		var p := [bas * ring_b[k] + base, bas * ring_b[k2] + base, bas * ring_t[k2] + base, bas * ring_t[k] + base]
		var mid: Vector3 = (ring_b[k] + ring_b[k2]) * 0.5
		_poly_c(st, p, [cb, cb, cm, cm], bas * Vector3(mid.x, 0, mid.z))
		var q := [bas * ring_t[k] + base, bas * ring_t[k2] + base, bas * apex + base]
		var out: Vector3 = (ring_t[k] + ring_t[k2] + apex) / 3.0 - Vector3(0, y_top, 0)
		_poly_c(st, q, [cm, cm, ct], bas * out)


static func _rock_surface(mesh: ArrayMesh, radius: float, seed_value: int, col: Color, squash: float, lat := 4, lon := 7, rough_amt := 0.22, offset := Vector3.ZERO) -> void:
	var rock := MeshKit.faceted_rock(radius, seed_value, col, squash, lat, lon, rough_amt)
	var arrays := rock.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i] += offset
	arrays[Mesh.ARRAY_VERTEX] = verts
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, rock_material())


## Archetype A: 6-9 prisms, tallest in the middle, others shorter and splayed.
static func _cluster(id: StringName, d: Dictionary, size: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	_rock_surface(mesh, size * 0.75, rng.randi(), HOST_ROCK, 0.42, 4, 8, 0.25)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := rng.randi_range(d["count"][0], d["count"][1])
	var slender: float = d["slender"]
	var tall := size * 1.9
	add_prism(st, Vector3(0, size * 0.05, 0), Vector3(rng.randf_range(-0.08, 0.08), 1, rng.randf_range(-0.08, 0.08)), tall, tall * slender * 0.5, d["base"], d["tip"], rng)
	for i in n - 1:
		var ang := TAU * i / (n - 1) + rng.randf_range(-0.3, 0.3)
		var r := size * rng.randf_range(0.25, 0.6)
		var foot := Vector3(cos(ang) * r, size * 0.08, sin(ang) * r)
		var lean := rng.randf_range(0.25, 0.75)
		var axis := Vector3(cos(ang) * lean, 1.0, sin(ang) * lean)
		var length := tall * rng.randf_range(0.42, 0.78)
		add_prism(st, foot, axis, length, length * slender * 0.5, d["base"], d["tip"], rng)
	mesh = st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, crystal_material(id))
	return mesh


## Archetype B: a raw lump with big irregular facets.
static func _chunk(id: StringName, d: Dictionary, size: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var rock := MeshKit.faceted_rock(size, rng.randi(), Color.WHITE, 0.82, 4, 7, 0.3)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rock.surface_get_arrays(0))
	var tex: Texture2D
	if d.get("pattern", "") == "pyrite":
		tex = _lapis_texture()
	else:
		tex = _cloud_texture(d["base"], d["tip"])
	mesh.surface_set_material(0, _pattern_material(id, tex, d["rough"], 3.0 if d.get("pattern", "") == "pyrite" else 5.0))
	return mesh


## Archetype C: dark faceted host rock with 4-5 blunt crystal nodules.
static func _matrix(id: StringName, d: Dictionary, size: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	_rock_surface(mesh, size, rng.randi(), MATRIX_ROCK, 0.7, 4, 8, 0.25)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := rng.randi_range(4, 5)
	for i in n:
		var ang := TAU * i / n + rng.randf_range(-0.4, 0.4)
		var up := rng.randf_range(0.25, 1.1) if i > 0 else 1.45
		var dir := Vector3(cos(ang), up, sin(ang)).normalized()
		var s := size * (0.42 if i == 0 else rng.randf_range(0.24, 0.36))
		_dodecahedron(st, dir * size * Vector3(1, 0.7, 1) * 0.82, s, d["base"], d["tip"], rng)
	mesh = st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, crystal_material(id))
	return mesh


## Rhombic dodecahedron (garnet habit): 12 rhombic faces.
static func _dodecahedron(st: SurfaceTool, centre: Vector3, s: float, c_base: Color, c_tip: Color, rng: RandomNumberGenerator) -> void:
	var bas := Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf() * TAU)
	var k := s * 0.5
	for a in 3:
		for b in range(a + 1, 3):
			var c := 3 - a - b
			for sa in [-1.0, 1.0]:
				for sb in [-1.0, 1.0]:
					var pa := Vector3.ZERO
					pa[a] = 2.0 * sa
					var pb := Vector3.ZERO
					pb[b] = 2.0 * sb
					var q1 := Vector3.ZERO
					q1[a] = sa
					q1[b] = sb
					q1[c] = 1.0
					var q2 := q1
					q2[c] = -1.0
					var nrm := Vector3.ZERO
					nrm[a] = sa
					nrm[b] = sb
					var pts := [bas * pa * k + centre, bas * q1 * k + centre, bas * pb * k + centre, bas * q2 * k + centre]
					var lit := clampf(0.5 + 0.5 * (bas * nrm).normalized().y, 0.0, 1.0)
					var col := c_base.lerp(c_tip, lit * rng.randf_range(0.6, 1.0))
					_poly_c(st, pts, [col, col, col, col], bas * nrm)


## Archetype D: rounded, slightly irregular nodule with smooth shading.
## Malachite is cut open on its front (+Z) showing the banded face.
static func _nodule(id: StringName, d: Dictionary, size: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 1.1
	var lat := 9
	var lon := 14
	var squash := 0.78
	var cut := size * 0.55 if d.get("pattern", "") == "bands" else INF
	var verts := []
	for i in lat + 1:
		var th := -PI / 2.0 + PI * float(i) / lat
		var row := []
		for j in lon:
			var ph := TAU * float(j) / lon
			var dir := Vector3(cos(th) * cos(ph), sin(th), cos(th) * sin(ph))
			var k := 1.0 + 0.13 * noise.get_noise_3dv(dir * 1.3)
			var p := Vector3(dir.x * k, dir.y * k * squash, dir.z * k) * size
			row.append(p)
		verts.append(row)
	var crust := SurfaceTool.new()
	crust.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_c: Color = d["base"]
	var crust_c := base_c if cut == INF else MeshKit._tint(base_c, 0.85)
	for i in lat:
		for j in lon:
			var j2 := (j + 1) % lon
			for tri in [[verts[i][j], verts[i][j2], verts[i + 1][j]], [verts[i][j2], verts[i + 1][j2], verts[i + 1][j]]]:
				var all_cut := true
				var pts := []
				for v in tri:
					var p: Vector3 = v
					if p.z > cut:
						p.z = cut
					else:
						all_cut = false
					pts.append(p)
				if all_cut:
					_add_face_tri(face, pts, size)
				else:
					_add_smooth_tri(crust, pts, crust_c, cut, size)
	var mesh := crust.commit()
	var crust_mat: StandardMaterial3D
	if d.get("pattern", "") == "veins":
		crust_mat = _pattern_material(id, _turquoise_texture(), d["rough"], 3.5)
	else:
		crust_mat = _mats.get("crust_%s" % id)
		if crust_mat == null:
			crust_mat = StandardMaterial3D.new()
			crust_mat.vertex_color_use_as_albedo = true
			crust_mat.roughness = d["rough"]
			_mats["crust_%s" % id] = crust_mat
	mesh.surface_set_material(0, crust_mat)
	if cut != INF:
		mesh = face.commit(mesh)
		var face_mat: StandardMaterial3D = _mats.get("face_%s" % id)
		if face_mat == null:
			face_mat = StandardMaterial3D.new()
			face_mat.albedo_texture = _malachite_bands()
			face_mat.roughness = 0.3
			face_mat.metallic_specular = 0.7
			_mats["face_%s" % id] = face_mat
		mesh.surface_set_material(1, face_mat)
	return mesh


static func _add_smooth_tri(st: SurfaceTool, pts: Array, col: Color, cut: float, size: float) -> void:
	var a: Vector3 = pts[0]
	var b: Vector3 = pts[1]
	var c: Vector3 = pts[2]
	var g := (b - a).cross(c - a)
	if g.length_squared() < 1e-16:
		return
	var centre := (a + b + c) / 3.0
	var order := [a, b, c]
	if g.dot(centre) > 0.0:
		order = [a, c, b]
	for p in order:
		var n := (p as Vector3).normalized()
		if (p as Vector3).z >= cut - 1e-6:
			n = (n + Vector3(0, 0, 0.6)).normalized()
		st.set_color(MeshKit._tint(col, 0.94 + 0.1 * clampf((p as Vector3).y / size + 0.5, 0.0, 1.0)))
		st.set_normal(n)
		st.add_vertex(p)


static func _add_face_tri(st: SurfaceTool, pts: Array, size: float) -> void:
	var a: Vector3 = pts[0]
	var b: Vector3 = pts[1]
	var c: Vector3 = pts[2]
	var order := [a, b, c]
	if (b - a).cross(c - a).z > 0.0:
		order = [a, c, b]
	for p in order:
		var v := p as Vector3
		st.set_normal(Vector3.BACK)
		st.set_uv(Vector2(v.x, -v.y) / (size * 2.2) + Vector2(0.5, 0.5))
		st.add_vertex(v)
