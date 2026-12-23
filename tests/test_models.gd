extends RefCounted
## Paket 1: the Blender models (.glb) of the bench load with their baked PBR
## materials, the shells split cleanly at the equator, and the bench reads its
## aiming, marks and the stone's seat from the same shell triangles.

const SHELL_TRIS := Vector2i(1500, 2800)
const MINERAL_TRIS := Vector2i(500, 3300)


func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		n += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


func _baked(m: BaseMaterial3D, size: int, specular: float) -> bool:
	if m == null or m.albedo_texture == null or m.roughness_texture == null or m.normal_texture == null:
		return false
	var ok := m.albedo_texture.get_width() == size and m.normal_texture.get_width() == size
	ok = ok and m.albedo_texture.get_image().has_mipmaps()
	ok = ok and is_equal_approx(m.metallic_specular, specular)
	ok = ok and m.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return ok


func test_four_shells_load_as_two_halves_split_at_the_equator() -> bool:
	var ok := true
	for id in GeodeBench.SHELLS:
		var m := GeodeModels.meshes(GeodeModels.SHELL_PATH % id)
		var up := m.get(GeodeModels.UPPER) as Mesh
		var low := m.get(GeodeModels.LOWER) as Mesh
		if up == null or low == null:
			push_error("%s: halves missing (%s)" % [id, m.keys()])
			ok = false
			continue
		var total := _tris(up) + _tris(low)
		ok = ok and total >= SHELL_TRIS.x and total <= SHELL_TRIS.y
		# pivot at the equator centre: the halves meet on y = 0, outer radius ~ R0
		var a := up.get_aabb()
		var b := low.get_aabb()
		ok = ok and absf(a.position.y) < 0.0002 and absf(b.end.y) < 0.0002
		for box in [a, b]:
			ok = ok and absf(box.get_center().x) < 0.006 and absf(box.get_center().z) < 0.006
			ok = ok and box.size.x > GeodeModels.SHELL_R0 * 1.8 and box.size.x < GeodeModels.SHELL_R0 * 2.2
		for mesh in [up, low]:
			ok = ok and _baked(mesh.surface_get_material(0), 1024, 0.26)
		if not ok:
			push_error("%s: shell model off (tris %d, up %s, low %s)" % [id, total, a, b])
	return ok


func test_the_minerals_and_the_chips_load_with_baked_materials() -> bool:
	var ok := true
	for id in Minerals.ids():
		var stone := GeodeModels.mineral_stone(id, 0.04)
		var mesh := stone.mesh
		if mesh == null:
			push_error("%s: no model" % id)
			stone.free()
			ok = false
			continue
		var n := _tris(mesh)
		ok = ok and n >= MINERAL_TRIS.x and n <= MINERAL_TRIS.y
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s) as BaseMaterial3D
			var spec := float(m.get_meta("extras", {}).get("jk_specular", -1.0))
			if String(m.resource_name).ends_with("_crystal"):
				ok = ok and spec >= 0.5                # a crystal shines, its rock hardly does
			ok = ok and _baked(m, m.albedo_texture.get_width(), spec) and m.albedo_texture.get_width() in [512, 1024] and stone.material_override == null
		# base on y = 0, about R0 across
		var box := mesh.get_aabb()
		ok = ok and absf(box.position.y) < 0.0005 and maxf(box.size.x, box.size.z) <= GeodeModels.MINERAL_R0 * 2.0 + 0.0005
		if not ok:
			push_error("%s: mineral model off (%d tris, %s)" % [id, n, box])
		stone.free()
	var chips := GeodeModels.meshes(GeodeModels.CHIP_PATH)
	ok = ok and chips.size() == 2
	for k in chips:
		var cm := (chips[k] as Mesh).surface_get_material(0) as BaseMaterial3D
		ok = ok and _baked(cm, 256, 0.26)
	return ok


func test_bench_aims_on_the_glb_shell_and_the_stone_fits_its_hollow() -> bool:
	var ok := true
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var gb := GeodeBench.new()
	gb.instant = true
	root.add_child(gb)
	for id in GeodeBench.SHELLS:
		var g := gb._new_geode(Vector3.ZERO, 0.0, id)
		gb.active = g
		var r: float = g.get_meta("radius")
		var k := r / GeodeModels.SHELL_R0
		# the shell halves are the model scaled to the geode, no mirror
		var low := g.get_node("Bottom/Shell") as MeshInstance3D
		ok = ok and low.scale.is_equal_approx(Vector3.ONE * k) and g.get_node_or_null("Top/Mirror") == null
		# ray-surface: a ray from outside toward the centre and the bench's ray
		# test both land on the glb's own outer triangles
		# (-20, 8) and (40, -30) run exactly along a column of shell edges
		for az_el in [Vector2(-20, 8), GeodeBench.KNOT_SPOT, GeodeBench.VEIN_SPOT, Vector2(40, -30), Vector2(-50, 20)]:
			var dir := GeodeBench._dir(az_el)
			var sp: Array = gb._surface(g, dir)
			var p: Vector3 = sp[0]
			ok = ok and p.length() > r * 0.85 and p.length() < r * 1.15 and (sp[1] as Vector3).dot(dir) > 0.3
			# it stands turned on the turntable
			var hit: Variant = gb._ray_geode(gb._world(g.transform * (dir * r * 3.0)), gb.global_transform.basis * g.basis * -dir)
			if hit == null or (g.transform.affine_inverse() * gb._from_world(hit)).distance_to(p) > 0.0015:
				push_error("%s %s: click ray %s, surface %s" % [id, az_el, hit, p])
				ok = false
		# rim points ring the outside of the cut lip
		var rim: PackedVector3Array = g.get_meta("rim")
		ok = ok and rim.size() >= 24
		for q in rim:
			ok = ok and absf(q.y) < 0.0001 and q.length() > r * 0.85 and q.length() < r * 1.15
		# a stone of stone_size x radius rests on the hollow, inside the rim
		var stone := Minerals.specimen(&"amethyst", r * gb.stone_size)
		g.get_node("Bottom").add_child(stone)
		var inner: PackedVector3Array = g.get_meta("inner")
		gb._rest_in_shell(stone, g.get_meta("inner_tree"))
		var gap := INF
		for v in MeshKit.points(stone):
			var h := MeshKit.height_on(inner, v.x, v.z)
			if not is_finite(h):
				push_error("%s: stone past the rim" % id)
				ok = false
				break
			gap = minf(gap, v.y - h)
		ok = ok and gap > -0.0005 and gap < 0.002
		g.free()
	root.free()
	return ok


## The search tree the bench uses gives the same answers as testing every
## triangle one by one: nearest hits from outside and from the centre, and the
## height of the hollow under a point. The one-by-one test runs in millimetres
## too: in metres the engine skips some of the tiny triangles.
func test_the_search_tree_matches_every_triangle() -> bool:
	var ok := true
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mm := Transform3D(Basis.from_scale(Vector3.ONE * 1000.0), Vector3.ZERO)
	for id in GeodeBench.SHELLS:
		var geo := GeodeModels.shell_geometry(id, 0.063)
		var outer: PackedVector3Array = mm * (geo["outer"] as PackedVector3Array)
		var inner: PackedVector3Array = geo["inner"]
		var tree := MeshKit.tree(geo["outer"])
		var hollow := MeshKit.tree(inner)
		var off := 0
		for i in 150:
			var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var from := d * 0.2 + Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.02, 0.02), rng.randf_range(-0.02, 0.02))
			for ray in [[from, -d], [Vector3.ZERO, d]]:
				var a := MeshKit.ray_tris(outer, ray[0] * 1000.0, ray[1])
				var b := MeshKit.ray_tree(tree, ray[0], ray[1])
				if a.is_empty() != b.is_empty() or (not a.is_empty() and (absf(float(a["distance"]) / 1000.0 - float(b["distance"])) > 0.00005 or (a["normal"] as Vector3).dot(b["normal"]) < 0.0)):
					off += 1
			var x := rng.randf_range(-0.05, 0.05)
			var z := rng.randf_range(-0.05, 0.05)
			var h0 := MeshKit.height_on(inner, x, z)
			var h1 := MeshKit.height_tree(hollow, x, z)
			if is_finite(h0) != is_finite(h1) or (is_finite(h0) and absf(h0 - h1) > 0.00005):
				off += 1
		# exactly on a shared edge or on the rim either method may slip; that stays rare
		if off > 2:
			push_error("%s: %d of 450 answers differ" % [id, off])
			ok = false
	return ok


func test_decor_geode_halves_reuse_the_models() -> bool:
	var half := BenchProps.geode_half(0.08, 8, &"quartz")
	var shell := half.get_node("Shell") as MeshInstance3D
	var ok := shell.mesh == GeodeModels.shell_mesh(half.get_meta("shell"), GeodeModels.LOWER)
	var stone := half.get_node("Specimen_quartz/Stone") as MeshInstance3D
	ok = ok and stone.mesh == GeodeModels.mineral_stone(&"quartz", 0.04).mesh
	ok = ok and half.find_children("Crystals", "", true, false).is_empty()
	half.free()
	return ok
