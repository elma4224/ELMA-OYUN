class_name BenchProps
extends RefCounted
## Factory for the small objects on the workbench. Each builder returns a Node3D
## whose origin is near its base; the room seats it with MeshKit.rest_on().


const BENCH_MODELS := "res://assets/models/bench/%s.glb"
const PROP_MODELS := "res://assets/models/props/%s.glb"
const MAT_THICK := 0.012
## Sorting tray (assets/models/props/sorting_tray.glb): size, floor height of
## the compartments (rubber pads + base), the stone each holds.
const TRAY_SIZE := Vector2(0.32, 0.21)
const TRAY_FLOOR := 0.018
const TRAY_MINERALS := [&"amethyst", &"lapis", &"turquoise", &"citrine"]
const TRAY_SPOTS := 16                 # stones shown in it: four in each compartment
const TRAY_STONE := 0.02               # their size (radius, m)


## Dark slate rubber work mat, 0.72 x 0.44 m: grid channels and a raised soft
## frame baked into its textures (work_mat.glb, mesh "MatBody").
static func work_mat() -> Node3D:
	var root := Node3D.new()
	root.name = "WorkMat"
	root.add_child(GlbModels.mesh_instance(BENCH_MODELS % "work_mat", "work_mat", "MatBody"))
	return root


## Hammer lying on its side, handle along +X, head at x = -0.17 with the strike
## face toward +Z (GeodeBench.HAMMER_FACE / HAMMER_GRIP use this frame).
static func hammer() -> Node3D:
	return _tool("Hammer", "hammer")


## Chisel along +X: flat-ground tip at x = -0.125, butt at x = 0.08
## (GeodeBench.CHISEL_TIP / CHISEL_BUTT).
static func chisel() -> Node3D:
	return _tool("Chisel", "chisel")


static func _tool(node_name: String, model: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.add_child(GlbModels.mesh_instance(BENCH_MODELS % model, model, "Model"))
	return root


## Centre of compartment `k` (0..3) of the 2 x 2 sorting tray, in tray space.
static func tray_slot(k: int) -> Vector3:
	return Vector3((posmod(k, 2) - 0.5) * TRAY_SIZE.x / 2.0, TRAY_FLOOR, (int(posmod(k, 4) / 2) - 0.5) * TRAY_SIZE.y / 2.0)


## Where stone `i` (0 .. TRAY_SPOTS - 1) lies, in tray space: one per
## compartment first, then the next round.
static func tray_spot(i: int) -> Vector3:
	var round_no := int(posmod(i, TRAY_SPOTS) / 4.0)
	var off: Vector2 = [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1)][round_no]
	return tray_slot(i) + Vector3(off.x * 0.034, 0, off.y * 0.022)


## The separate sorting tray (its own model): four compartments, with one
## natural specimen in each when `filled`.
static func sorting_tray(seed_value := 4, filled := true) -> Node3D:
	var root := Node3D.new()
	root.name = "SortingTray"
	root.add_child(GlbModels.mesh_instance(PROP_MODELS % "sorting_tray", "sorting_tray", "Model"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var kinds: Array = TRAY_MINERALS if filled else []
	for k in kinds.size():
		var sp := Minerals.specimen(kinds[k], 0.026, seed_value * 10 + k)
		root.add_child(sp)
		sp.position = tray_slot(k)
		sp.rotation_degrees.y = rng.randf_range(0, 360)
		MeshKit.rest_on(sp, TRAY_FLOOR)
	return root


## Crack guide: a small angled board clamped to the bench edge (the clamp's top
## jaw sits on the tabletop at y = 0, the board turns toward the BENCH view).
## Four rows of icons: seam notch, crossing vein knot, wandering warm spot,
## hidden vein heard as a click.
static func crack_guide_poster() -> Node3D:
	var root := Node3D.new()
	root.name = "CrackGuidePoster"
	GlbModels.add_all(root, PROP_MODELS % "crack_guide_poster")
	return root


## Half of a cracked geode for decoration, cut face y = 0: the lower half of
## a Blender shell (picked by `seed_value`) with the whole `mineral` stone
## resting in its hollow, the same models the bench cracks open.
static func geode_half(radius: float, seed_value: int, mineral: StringName) -> Node3D:
	var root := Node3D.new()
	root.name = "GeodeHalf"
	root.set_meta("mineral", mineral)
	var shells: Array = GeodeBench.SHELLS.keys().slice(0, 4)      # the everyday shells
	var shell_id: String = shells[posmod(seed_value, shells.size())]
	root.set_meta("shell", shell_id)
	root.add_child(GeodeModels.shell_half(shell_id, GeodeModels.LOWER, radius))
	var stone := Minerals.specimen(mineral, radius * 0.62, seed_value)
	root.add_child(stone)
	stone.rotation.y = float(posmod(seed_value * 37, 360))
	var hollow := MeshKit.tree(GeodeModels.shell_geometry(shell_id, radius)["inner"])
	var need := -INF
	for v in MeshKit.points(stone):
		var h := MeshKit.height_tree(hollow, v.x, v.z)
		if is_finite(h):
			need = maxf(need, h - v.y)
	stone.position.y = need if is_finite(need) else 0.0
	return root
