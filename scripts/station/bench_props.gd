class_name BenchProps
extends RefCounted
## Factory for the small objects on the workbench. Each builder returns a Node3D
## whose origin is near its base; the room seats it with MeshKit.rest_on().


const MAT_THICK := 0.012


## Dark slate work mat with a soft grey technical grid and a chamfered frame.
static func work_mat(size := Vector2(0.72, 0.44)) -> Node3D:
	var root := Node3D.new()
	root.name = "WorkMat"
	var thick := MAT_THICK
	MeshKit.add_box(root, Vector3(size.x, thick, size.y), Vector3(0, thick / 2.0, 0), StationMats.MAT_SLATE, StationMats.mat_rubber(), 0.006, "MatBody")
	var plane := PlaneMesh.new()
	plane.size = size - Vector2(0.014, 0.014)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _grid_texture(size)
	m.roughness = StationMats.MAT_ROUGH
	m.metallic_specular = StationMats.MATTE_SPECULAR
	MeshKit.add_mesh(root, plane, m, Vector3(0, thick + 0.0006, 0), "MatGrid")
	return root


static func _grid_texture(size: Vector2) -> ImageTexture:
	var ppm := 800.0  # pixels per metre
	var w := int(size.x * ppm)
	var h := int(size.y * ppm)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(StationMats.MAT_SLATE)
	var minor := StationMats.MAT_SLATE.lerp(StationMats.MAT_GRID, 0.7)
	var major := StationMats.MAT_GRID
	var step := int(0.05 * ppm)
	for x in range(step, w, step):
		img.fill_rect(Rect2i(x, 0, 2, h), minor)
	for y in range(step, h, step):
		img.fill_rect(Rect2i(0, y, w, 2), minor)
	var inset := 14
	img.fill_rect(Rect2i(inset, inset, w - 2 * inset, 3), major)
	img.fill_rect(Rect2i(inset, h - inset - 3, w - 2 * inset, 3), major)
	img.fill_rect(Rect2i(inset, inset, 3, h - 2 * inset), major)
	img.fill_rect(Rect2i(w - inset - 3, inset, 3, h - 2 * inset), major)
	# corner crop marks
	for c in [Vector2i(inset + 10, inset + 10), Vector2i(w - inset - 40, inset + 10), Vector2i(inset + 10, h - inset - 14), Vector2i(w - inset - 40, h - inset - 14)]:
		img.fill_rect(Rect2i(c.x, c.y, 30, 4), major)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Industrial construction hammer lying on its side. Handle along +X.
static func hammer() -> Node3D:
	var root := Node3D.new()
	root.name = "Hammer"
	var steel := StationMats.metal()
	var bolts := []
	# heavy faceted dark-steel head, long axis across the handle
	MeshKit.add_box(root, Vector3(0.07, 0.07, 0.17), Vector3(-0.17, 0.035, 0), StationMats.STEEL_DARK, steel, 0.016, "Head")
	MeshKit.add_box(root, Vector3(0.078, 0.06, 0.022), Vector3(-0.17, 0.035, 0.088), StationMats.ALU, steel, 0.008, "StrikeFace")
	# bolted white upper body where head meets handle
	MeshKit.add_box(root, Vector3(0.07, 0.074, 0.07), Vector3(-0.11, 0.037, 0), StationMats.WHITE, StationMats.polymer(), 0.012, "Body")
	bolts.append([Vector3(-0.11, 0.074, 0.018), Vector3.UP])
	bolts.append([Vector3(-0.11, 0.074, -0.018), Vector3.UP])
	# black-yellow hazard collar
	var collar := MeshKit.add_mesh(root, MeshKit.cylinder(0.029, 0.029, 0.028, 16), StationMats.hazard(), Vector3(-0.062, 0.034, 0), "HazardCollar")
	collar.rotation_degrees = Vector3(0, 0, 90)
	# ridged orange rubber grip
	var grip := MeshKit.add_mesh(root, MeshKit.cylinder(0.024, 0.024, 0.21, 16), StationMats.solid(StationMats.ORANGE, 0.62), Vector3(0.06, 0.034, 0), "Grip")
	grip.rotation_degrees = Vector3(0, 0, 90)
	for i in 8:
		var r := MeshKit.add_mesh(root, MeshKit.cylinder(0.0265, 0.0265, 0.008, 16), StationMats.solid(StationMats.ORANGE_DARK, 0.62), Vector3(-0.025 + 0.022 * i, 0.034, 0))
		r.rotation_degrees = Vector3(0, 0, 90)
	var cap := MeshKit.add_mesh(root, MeshKit.cylinder(0.028, 0.026, 0.02, 16), StationMats.solid(StationMats.ANTHRACITE, 0.45, 0.7), Vector3(0.172, 0.034, 0), "EndCap")
	cap.rotation_degrees = Vector3(0, 0, 90)
	MeshKit.add_bolts(root, bolts, 0.007, 0.005)
	return root


## Compact scraper / chisel: ridged orange grip, brushed dark-steel tip. Along +X.
static func chisel() -> Node3D:
	var root := Node3D.new()
	root.name = "Chisel"
	var y := 0.018
	var grip := MeshKit.add_mesh(root, MeshKit.cylinder(0.017, 0.015, 0.1, 14), StationMats.solid(StationMats.ORANGE, 0.62), Vector3(0.03, y, 0), "Grip")
	grip.rotation_degrees = Vector3(0, 0, 90)
	for i in 5:
		var r := MeshKit.add_mesh(root, MeshKit.cylinder(0.0185, 0.0185, 0.006, 14), StationMats.solid(StationMats.ORANGE_DARK, 0.62), Vector3(-0.005 + 0.018 * i, y, 0))
		r.rotation_degrees = Vector3(0, 0, 90)
	var ferrule := MeshKit.add_mesh(root, MeshKit.cylinder(0.013, 0.015, 0.016, 12), StationMats.solid(StationMats.ANTHRACITE, 0.4, 0.8), Vector3(-0.028, y, 0))
	ferrule.rotation_degrees = Vector3(0, 0, 90)
	var shaft := MeshKit.add_mesh(root, MeshKit.cylinder(0.006, 0.006, 0.06, 8), StationMats.solid(StationMats.ALU, 0.35, 0.85), Vector3(-0.066, y, 0))
	shaft.rotation_degrees = Vector3(0, 0, 90)
	MeshKit.add_box(root, Vector3(0.034, 0.007, 0.022), Vector3(-0.108, y, 0), StationMats.STEEL_DARK, StationMats.metal(), 0.003, "Blade")
	return root


const TRAY_MINERALS := [&"amethyst", &"quartz", &"turquoise", &"malachite", &"lapis", &"citrine"]


## Blue-grey sorting box: 3 x 2 compartments, bolted orange corner bumpers.
static func sorting_tray(seed_value := 4) -> Node3D:
	var root := Node3D.new()
	root.name = "SortingTray"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var w := 0.32
	var d := 0.21
	var h := 0.05
	var blue := StationMats.TRAY_BLUE
	var pl := StationMats.plastic()
	MeshKit.add_box(root, Vector3(w, 0.014, d), Vector3(0, 0.007, 0), blue, pl, 0.005, "Base")
	for sz in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(w, h, 0.014), Vector3(0, h / 2.0, sz * (d / 2.0 - 0.007)), blue, pl, 0.005)
	for sx in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(0.014, h, d), Vector3(sx * (w / 2.0 - 0.007), h / 2.0, 0), blue, pl, 0.005)
	MeshKit.add_box(root, Vector3(w - 0.02, h * 0.8, 0.008), Vector3(0, h * 0.4, 0), blue, pl, 0.003)
	for x in [-w / 6.0, w / 6.0]:
		MeshKit.add_box(root, Vector3(0.008, h * 0.8, d - 0.02), Vector3(x, h * 0.4, 0), blue, pl, 0.003)
	var bolts := []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (w / 2.0 - 0.012), 0.032, sz * (d / 2.0 - 0.012))
			MeshKit.add_box(root, Vector3(0.046, 0.064, 0.046), p, StationMats.ORANGE, pl, 0.01, "Bumper")
			bolts.append([p + Vector3(0, 0.032, 0), Vector3.UP])
	MeshKit.add_bolts(root, bolts, 0.006, 0.004)
	# one natural specimen per compartment, each a different mineral
	var kinds: Array = TRAY_MINERALS
	for k in kinds.size():
		var cx := k % 3
		var cz := k / 3
		var sp := Minerals.specimen(kinds[k], 0.024, seed_value * 10 + k)
		root.add_child(sp)
		sp.position = Vector3((cx - 1) * w / 3.0, 0.0, (cz - 0.5) * d / 2.0)
		sp.rotation_degrees.y = rng.randf_range(0, 360)
		MeshKit.rest_on(sp, 0.014)
	return root


## Half of a cracked geode for decoration, cut face y = 0: the lower half of
## a Blender shell (picked by `seed_value`) with the whole `mineral` stone
## resting in its hollow, the same models the bench cracks open.
static func geode_half(radius: float, seed_value: int, mineral: StringName) -> Node3D:
	var root := Node3D.new()
	root.name = "GeodeHalf"
	root.set_meta("mineral", mineral)
	var shells: Array = GeodeBench.SHELLS.keys()
	var shell_id: String = shells[posmod(seed_value, shells.size())]
	root.set_meta("shell", shell_id)
	root.add_child(GeodeModels.shell_half(shell_id, GeodeModels.LOWER, radius))
	var stone := Minerals.specimen(mineral, radius * 0.62, seed_value)
	root.add_child(stone)
	stone.rotation.y = float(posmod(seed_value * 37, 360))
	var tris: PackedVector3Array = GeodeModels.shell_geometry(shell_id, radius)["inner"]
	var need := -INF
	for v in MeshKit.points(stone):
		var h := MeshKit.height_on(tris, v.x, v.z)
		if is_finite(h):
			need = maxf(need, h - v.y)
	stone.position.y = need if is_finite(need) else 0.0
	return root


static func rock(radius: float, seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Rock"
	MeshKit.add_mesh(root, MeshKit.faceted_rock(radius, seed_value, StationMats.ROCK), StationMats.stone())
	return root
