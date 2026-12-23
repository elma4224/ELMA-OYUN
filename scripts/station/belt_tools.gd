class_name BeltTools
extends BoneAttachment3D
## The tools the player carries, on the steel clips of the suit's belt: a
## hammer in its loop, a chisel in its sheath, brush and probe in sprung clips.
## They are the tools of the bench (BenchTools): what hangs here is not lying
## there. Each one swings on its clip and gives way to the leg behind it.

const GEAR := "res://assets/models/tools/belt_gear.glb"
const BONE := "hips"
## The belt goes round the hips as an ellipse; the clips stand on it.
const ROUND := Vector2(0.1895, 0.1635)
const HEIGHT := 0.948
const BACK := -0.004
## place -> [side: +1 the own left, angle from the front]
const PLACES := {"head": [-1.0, 2.18], "blade": [1.0, 2.18], "brush": [-1.0, 0.92], "probe": [1.0, 0.92]}
## tool -> [place, what holds it, the tool's origin in the clip's frame (x along
## the belt, y up, z away from the body), whether the handle points up, length
## below the clip]
const HANGS := {
	"hammer": ["head", "BeltLoop", Vector3(0.0, -0.188, 0.012), false, 0.37],
	"mallet": ["head", "BeltLoop", Vector3(0.0345, -0.2105, 0.002), false, 0.37],
	"chisel": ["blade", "BeltSheath", Vector3(0.0, -0.052, 0.019), true, 0.18],
	"wedge": ["blade", "BeltSheathWide", Vector3(0.0, -0.042, 0.019), true, 0.17],
	"brush": ["brush", "BeltClip", Vector3(0.0, -0.1355, 0.013), true, 0.26],
	"probe": ["probe", "BeltClip", Vector3(0.0, -0.0905, 0.011), true, 0.22],
}
const SWING := 7.6                       # rad/s, a tool on a short strap
const DRAG := 0.30
const FREE := 0.018                      # room between the tool and the leg (m)
const TOP := 0.75                        # rad
const STIFF := {"BeltClip": 0.45}        # how much of the swing is left


class Hung:
	var id := ""
	var node: Node3D
	var frame: Transform3D
	var out := 0.0                       # rad, the lower end away from the body
	var side := 0.0                      # and along the belt
	var out_v := 0.0
	var side_v := 0.0

	func still() -> void:
		out = 0.0
		side = 0.0
		out_v = 0.0
		side_v = 0.0


var hung := {}                           # place -> Hung
var _made := {}                          # tool -> Hung: made once, hidden while the player does not carry it
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "BeltTools"
	bone_name = BONE


## The tools of `ids` hang on the belt, the others are out of sight. All of
## them are made at the first call and stay: a tool that comes and goes takes
## its shaders with it, and the graphics card builds them anew at every rise
## from the bench.
func carry(ids: Array) -> void:
	if _made.is_empty():
		for id: String in HANGS:
			_made[id] = _hang(id)
	var want := {}
	for id: String in ids:
		if HANGS.has(id):
			want[HANGS[id][0]] = id
	for p: String in hung.keys():
		if want.get(p, "") != (hung[p] as Hung).id:
			(hung[p] as Hung).node.hide()
			hung.erase(p)
	for p: String in want:
		if not hung.has(p):
			var h: Hung = _made[want[p]]
			h.still()
			h.node.show()
			hung[p] = h
	_pose()


func tools() -> Array:
	return hung.values().map(func(h: Hung) -> String: return h.id)


## The clip of a place in the hips' frame.
static func clip(place: String) -> Transform3D:
	var side: float = PLACES[place][0]
	var a: float = PLACES[place][1]
	var n := Vector3(side * sin(a) / ROUND.x, 0.0, cos(a) / ROUND.y).normalized()
	return Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), Vector3(side * sin(a) * ROUND.x, HEIGHT, cos(a) * ROUND.y + BACK))


static func model(id: String) -> Node3D:
	if id == "hammer":
		return BenchProps.hammer()
	if id == "chisel":
		return BenchProps.chisel()
	return GlbModels.mesh_instance(BenchTools.MODEL, ToolData.info(id)["mesh"], "Model")


func _hang(id: String) -> Hung:
	var row: Array = HANGS[id]
	var h := Hung.new()
	h.id = id
	h.frame = clip(row[0])
	h.frame.origin.y -= _hips_at().y
	h.node = Node3D.new()
	h.node.name = id.to_pascal_case()
	h.node.add_child(GlbModels.mesh_instance(GEAR, row[1], "Holder"))
	var tool := model(id)
	# the flat side of a tool looks away from the body
	var x := Vector3.UP if row[3] else Vector3.DOWN
	tool.transform = Transform3D(Basis(x, Vector3.BACK, x.cross(Vector3.BACK)), row[2])
	h.node.add_child(tool)
	h.node.hide()
	add_child(h.node)
	return h


func _hips_at() -> Vector3:
	var sk := get_parent() as Skeleton3D
	return sk.get_bone_global_rest(sk.find_bone(BONE)).origin if sk != null else Vector3(0, 0.93, 0)


## One frame. `hips` is how the hips are turned in the body, `push` the body's
## acceleration in its own axes, `legs` the thighs' turn against the hips
## ({"l", "r"}: Quaternion).
func step(delta: float, hips: Basis, push: Vector3, legs: Dictionary) -> void:
	var down := hips.transposed() * (Vector3.DOWN * 9.8 - push)
	for p: String in hung:
		var h: Hung = hung[p]
		var row: Array = HANGS[h.id]
		var n := h.frame.basis.z
		var most := float(STIFF.get(row[1], 1.0))
		var deep: float = row[4]
		var out_to := atan2(down.dot(n), -down.y) * most
		var side_to := atan2(down.dot(h.frame.basis.x), -down.y) * most
		h.out_v += ((out_to - h.out) * SWING * SWING - 2.0 * DRAG * SWING * h.out_v) * delta
		h.side_v += ((side_to - h.side) * SWING * SWING - 2.0 * DRAG * SWING * h.side_v) * delta
		h.out += h.out_v * delta
		h.side = clampf(h.side + h.side_v * delta, -TOP, TOP)
		# the thigh takes its room
		var leg: Quaternion = legs["l" if float(PLACES[p][0]) > 0.0 else "r"]
		var way := leg * Vector3(0, -deep, 0) + Vector3(0, deep, 0)
		var least := atan2(maxf(0.0, way.dot(n) - FREE), deep)
		if h.out < least:
			h.out = least
			h.out_v = maxf(h.out_v, 0.0)
		h.out = minf(h.out, TOP)
	_pose()


## A boot comes down: everything on the belt gets a small knock.
func knock(hard: float) -> void:
	for h: Hung in hung.values():
		h.out_v += _rng.randf_range(0.1, 0.55) * hard
		h.side_v += _rng.randf_range(-0.5, 0.5) * hard


func settle() -> void:
	for h: Hung in hung.values():
		h.still()
	_pose()


func _pose() -> void:
	for h: Hung in hung.values():
		h.node.transform = h.frame * Transform3D(Basis(Vector3.BACK, h.side) * Basis(Vector3.RIGHT, -h.out), Vector3.ZERO)
