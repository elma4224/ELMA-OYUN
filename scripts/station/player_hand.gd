class_name PlayerHand
extends Node3D
## One gloved hand of the player with the sleeve of the suit
## (assets/models/people/hand.glb, sculpted by tools/people/hands.py). This
## node is the wrist: fingers toward -Z, back of the hand up, thumb at -X (of
## the right hand; the left one is its mirror image).
##   set_pose()  bends the fingers toward one of POSES
##   around()    where the wrist must be for the closed hand to hold a bar
##   aim_arm()   points the sleeve at the elbow
##   wear()      puts the wrist screen on the sleeve

const MODEL := "res://assets/models/people/hand.glb"
const FINGERS := ["index", "middle", "ring", "pinky", "thumb"]
## Which way each finger points (hands.py, FINGERS). The hands of this model are
## sculpted with the fingers farther apart by OPEN, so that no two of them share
## cloth; POSES are counted from the hand without it.
const SPLAY := {"index": -5.0, "middle": -1.0, "ring": 4.0, "pinky": 10.0}
const OPEN := {"index": -9.0, "middle": -3.0, "ring": 4.0, "pinky": 10.0}
## Per finger: spread, then how far the three joints close; the thumb has three
## turns (x, y, z) per joint. Degrees. Printed by tools/people/hand_poses.py.
const POSES := {
	"easy": {"index": [0.0, 4.0, 8.0, 6.0], "middle": [0.0, 10.0, 13.0, 9.0], "ring": [0.0, 16.0, 17.0, 12.0], "pinky": [2.0, 20.0, 20.0, 14.0], "thumb": [-6.0, 8.0, -4.0, -4.0, 6.0, 0.0, -8.0, 6.0, 0.0]},
	"open": {"index": [3.0, -14.0, -13.0, -9.0], "middle": [0.0, -13.0, -14.0, -9.0], "ring": [-2.0, -12.0, -13.0, -9.0], "pinky": [-4.0, -11.0, -12.0, -8.0], "thumb": [4.0, -22.0, 4.0, 2.0, -10.0, 0.0, 4.0, -8.0, 0.0]},
	"point": {"index": [0.0, -9.0, -10.0, -6.0], "middle": [0.0, 58.0, 62.0, 40.0], "ring": [0.0, 62.0, 64.0, 42.0], "pinky": [0.0, 62.0, 62.0, 42.0], "thumb": [-20.0, -12.0, 46.0, 10.0, -4.0, 0.0, 14.0, -30.0, 0.0]},
	"fist": {"index": [0.0, 55.1, 25.3, 27.9], "middle": [0.0, 58.4, 25.5, 31.1], "ring": [0.0, 46.6, 28.9, 29.8], "pinky": [0.0, 20.8, 26.1, 23.4], "thumb": [-29.0, 2.1, 56.2, 4.8, -6.4, -2.1, 25.1, -27.9, -1.9]},
	"grip": {"index": [0.0, 58.9, 38.1, 36.5], "middle": [0.0, 62.4, 38.2, 40.0], "ring": [0.0, 50.7, 41.5, 38.0], "pinky": [0.0, 22.2, 38.6, 29.9], "thumb": [-17.7, -16.2, 55.2, 12.7, -3.6, -0.1, 16.7, -14.5, -0.8]},
	"pistol": {"index": [2.0, 34.0, 30.0, 22.0], "middle": [0.0, 58.8, 32.5, 35.7], "ring": [0.0, 49.7, 34.4, 33.9], "pinky": [0.0, 25.7, 32.5, 25.9], "thumb": [-2.9, -17.8, -36.5, -23.7, -4.0, 0.3, -27.5, -22.3, 1.9]},
	"can": {"index": [0.0, 31.0, 16.0, 17.6], "middle": [0.0, 39.2, 14.4, 19.8], "ring": [0.0, 31.7, 14.8, 18.5], "pinky": [0.0, 24.0, 17.0, 20.0], "thumb": [-34.0, 13.0, 53.5, -0.4, 6.8, 2.0, 9.3, -26.3, -2.6]},
	"pinch": {"index": [7.3, -36.0, 75.7, 42.1], "middle": [-6.3, -2.9, 69.0, 38.3], "ring": [0.0, 50.0, 48.0, 26.0], "pinky": [2.0, 56.0, 50.0, 28.0], "thumb": [-2.9, -16.8, 14.0, -4.0, 9.1, 0.4, 4.4, 0.4, -0.3]},
	"cup": {"index": [2.0, 14.0, 16.0, 8.0], "middle": [0.0, 18.0, 18.0, 10.0], "ring": [-1.0, 20.0, 20.0, 12.0], "pinky": [-3.0, 20.0, 22.0, 12.0], "thumb": [-10.0, -12.0, 0.0, -6.0, 2.0, 0.0, -8.0, 4.0, 0.0]},
	"tablet": {"index": [-0.1, -10.1, -8.3, -6.1], "middle": [-0.1, -9.5, -9.2, -7.1], "ring": [-0.1, -11.7, -8.7, -5.9], "pinky": [-0.1, -15.9, -7.5, -3.5], "thumb": [-34.1, -8.1, 23.7, 0.7, -2.3, -4.7, 44.7, -30.7, -1.7]},
}
## Where a bar lies in the closed right hand: a point of its axis, and the way
## from the thumb's side to the little finger's along it.
const BARS := {
	"fist": [Vector3(0.0, -0.0387, -0.074), Vector3(0.988, 0.0, -0.156)],
	"grip": [Vector3(0.0, -0.0327, -0.0765), Vector3(0.990, 0.0, -0.139)],
	"pistol": [Vector3(0.0, -0.0355, -0.076), Vector3(0.998, 0.0, -0.070)],
	"can": [Vector3(0.0, -0.0515, -0.080), Vector3(0.999, 0.0, -0.035)],
	"pinch": [Vector3(-0.032, -0.043, -0.130), Vector3(0.127, -0.527, -0.840)],
}
## The right hand's fingertip in "point" and the way that finger goes; the
## middle of the palm.
const TIP := Vector3(-0.0380, -0.0105, -0.1850)
const TIP_WAY := Vector3(-0.085, -0.276, -0.957)
const PALM := Vector3(0.0, -0.0180, -0.0780)
const GREY := 0.80                       # the cloth is painted this light; colours are multiplied in
const MAX_BEND := deg_to_rad(68.0)       # of the wrist
const SLEEVE := 0.60                     # length of the sleeve (m); it is drawn out to reach the elbow
const SLIM := 0.74                       # and kept slim, so close to the eyes
const POSE_RATE := 15.0                  # how fast the fingers follow (1/s)
## The wrist screen on the sleeve, over its stripe: read with the forearm held
## across the body, so its upper edge lies toward the little finger.
const WATCH_AT := Vector3(-0.0056, 0.065, 0.1375)
const WATCH_TURN := Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP)
const WATCH_SIZE := 0.80
const NEAR := 0.42                       # so close to the eye the hands are drawn while they are near

var left := false
var pose := ""
var skeleton: Skeleton3D
var mesh: MeshInstance3D

var _now := {}                           # finger -> its angles
var _arm := -1
var _bones := {}                         # finger -> three bone numbers
var _mats: Array[BaseMaterial3D] = []
var _watch: Node3D
var _near := false

static var _left_mesh: ArrayMesh


func setup(p_left: bool, glove: Color, sleeve: Color) -> void:
	left = p_left
	name = "LeftHand" if left else "RightHand"
	add_child(Kept.scene(MODEL).instantiate())
	skeleton = find_children("*", "Skeleton3D", true, false)[0]
	mesh = find_children("*", "MeshInstance3D", true, false)[0]
	mesh.extra_cull_margin = 0.3
	if left:
		_make_left()
	_arm = skeleton.find_bone("arm")
	for f: String in FINGERS:
		_bones[f] = [skeleton.find_bone(f + "1"), skeleton.find_bone(f + "2"), skeleton.find_bone(f + "3")]
	for i in mesh.mesh.get_surface_count():
		var m := mesh.mesh.surface_get_material(i).duplicate() as BaseMaterial3D
		var tint := {"Glove": glove, "Sleeve": sleeve}.get(mesh.mesh.surface_get_material(i).resource_name, Color.WHITE) as Color
		if tint != Color.WHITE:
			m.albedo_color = Color(minf(1.0, tint.r / GREY), minf(1.0, tint.g / GREY), minf(1.0, tint.b / GREY))
		mesh.set_surface_override_material(i, m)
		_draws_near(m)
	set_pose("easy", true)


## The model is a right hand; the left one is its mirror image, mesh and bones
## (a negative scale would turn the lighting of a skinned mesh inside out).
func _make_left() -> void:
	if _left_mesh == null:
		_left_mesh = _mirrored_mesh(mesh.mesh)
	mesh.mesh = _left_mesh
	var skin := mesh.skin.duplicate() as Skin
	for i in skin.get_bind_count():
		skin.set_bind_pose(i, _mirrored(skin.get_bind_pose(i)))
	mesh.skin = skin
	for i in skeleton.get_bone_count():
		skeleton.set_bone_rest(i, _mirrored(skeleton.get_bone_rest(i)))
		skeleton.reset_bone_pose(i)


static func _mirrored(t: Transform3D) -> Transform3D:
	var m := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
	return Transform3D(m * t.basis * m, m * t.origin)


static func _mirrored_mesh(from: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in from.get_surface_count():
		var a := from.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in v.size():
			v[i].x = -v[i].x
			n[i].x = -n[i].x
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		for i in range(0, t.size(), 4):
			t[i] = -t[i]
			t[i + 3] = -t[i + 3]
		a[Mesh.ARRAY_TANGENT] = t
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ids.size(), 3):
			var k := ids[i]
			ids[i] = ids[i + 1]
			ids[i + 1] = k
		a[Mesh.ARRAY_INDEX] = ids
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (from as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(s, from.surface_get_material(s))
	return out


## Near the eyes the hands would dip into walls and doors: drawn as if they
## were closer to the eye, and without a shadow of their own.
func set_near(on: bool) -> void:
	_near = on
	for m in _mats:
		m.z_clip_scale = NEAR if on else 1.0
	for mi in [mesh] + ([] if _watch == null else _watch.get_children()):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## `watch`: PlayerBody.watch().
func wear(watch: Node3D) -> void:
	_watch = watch
	add_child(watch)
	for mi: MeshInstance3D in watch.get_children():
		_draws_near(mi.get_surface_override_material(0) as BaseMaterial3D)
	set_near(_near)
	_seat_watch()


## The switch stays on for good and only the scale changes (1 is the hand's own
## place): with the switch the material would change its shader, and the
## graphics card built that anew whenever the player sat down or got up.
func _draws_near(m: BaseMaterial3D) -> void:
	m.use_z_clip_scale = true
	m.z_clip_scale = NEAR if _near else 1.0
	_mats.append(m)


func _seat_watch() -> void:
	var arm := skeleton.get_bone_global_pose(_arm)
	var at := WATCH_AT * Vector3(1, 1, skeleton.get_bone_pose_scale(_arm).z)       # the sleeve is drawn out, the stripe goes with it
	_watch.transform = skeleton.transform * Transform3D(arm.basis.orthonormalized(), arm.origin) * Transform3D(WATCH_TURN * WATCH_SIZE, at)


func set_pose(id: String, at_once := false) -> void:
	pose = id
	if at_once:
		for f: String in FINGERS:
			_now[f] = PackedFloat32Array(POSES[id][f])
			_bend(f)


## The fingers move on toward their pose.
func advance(delta: float) -> void:
	var k := 1.0 - exp(-delta * POSE_RATE)
	for f: String in FINGERS:
		var want: Array = POSES[pose][f]
		var now: PackedFloat32Array = _now[f]
		var off := 0.0
		for i in now.size():
			var d := float(want[i]) - now[i]
			off = maxf(off, absf(d))
			now[i] += d * k
		if off > 0.05:
			_now[f] = now
			_bend(f)


## The turn of joint `i` of a finger of the right hand bent by the row `a` of POSES.
## `wide`: the sculpt is the one with OPEN in it (the body's gloves are not).
static func bent(f: String, a: PackedFloat32Array, i: int, wide := false) -> Quaternion:
	if f == "thumb":
		return Basis.from_euler(Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2]) * (PI / 180.0)).get_rotation_quaternion()
	var more: float = OPEN[f] if wide else 0.0
	var q := Quaternion(Basis(Vector3.UP, -deg_to_rad(float(SPLAY[f]) + more)) * Vector3.RIGHT, -deg_to_rad(a[i + 1]))
	return Quaternion(Vector3.UP, -deg_to_rad(a[0] - more)) * q if i == 0 else q


func _bend(f: String) -> void:
	for i in 3:
		var q := bent(f, _now[f], i, true)
		if left:
			q = Quaternion(q.x, -q.y, -q.z, q.w)
		skeleton.set_bone_pose_rotation(_bones[f][i], q)


## The sleeve runs from the wrist to `elbow` (world), as far as a wrist bends.
func aim_arm(elbow: Vector3) -> void:
	var d := skeleton.global_transform.affine_inverse() * elbow - skeleton.get_bone_pose_position(_arm)
	if d.length() < 0.01:
		return
	var q := Quaternion(Vector3.BACK, d.normalized())
	if q.get_angle() > MAX_BEND:
		q = Quaternion(q.get_axis().normalized(), MAX_BEND)
	skeleton.set_bone_pose_rotation(_arm, q)
	skeleton.set_bone_pose_scale(_arm, Vector3(SLIM, SLIM, clampf(d.length() / SLEEVE, 0.8, 2.2)))
	if _watch != null:
		_seat_watch()


## Where the wrist is when the hand closed as `bar` holds something at `at`
## whose axis runs along `along` (from thumb to little finger). The hand is
## turned round the bar until the arm comes from the elbow. World space.
static func around(bar: String, is_left: bool, at: Vector3, along: Vector3, elbow: Vector3) -> Transform3D:
	var c: Vector3 = BARS[bar][0]
	var d: Vector3 = (BARS[bar][1] as Vector3).normalized()
	if is_left:
		c.x = -c.x
		d.x = -d.x
	var z := (Vector3.BACK - d * d.z).normalized()
	var to := along.normalized()
	var arm := elbow - at
	arm -= to * arm.dot(to)
	if arm.length() < 0.001:
		arm = to.cross(Vector3.UP if absf(to.y) < 0.9 else Vector3.RIGHT)
	arm = arm.normalized()
	var b := Basis(to, arm, to.cross(arm)) * Basis(d, z, d.cross(z)).transposed()
	return Transform3D(b, at - b * c)


## Where the wrist is when the palm lies on a place `at` that looks `out`; the
## fingers point away from the elbow. World space.
static func flat(is_left: bool, at: Vector3, out: Vector3, elbow: Vector3) -> Transform3D:
	var y := out.normalized()
	var z := elbow - at
	z -= y * z.dot(y)
	if z.length() < 0.001:
		z = y.cross(Vector3.RIGHT)
	z = z.normalized()
	var b := Basis(y.cross(z), y, z)
	return Transform3D(b, at - b * (Vector3(-PALM.x, PALM.y, PALM.z) if is_left else PALM))


## Where the wrist is when the forefinger of "point" touches `at` along `way`,
## the back of the hand toward `up`. World space.
static func pointing(is_left: bool, at: Vector3, way: Vector3, up: Vector3) -> Transform3D:
	var tip := TIP
	var f := TIP_WAY.normalized()
	if is_left:
		tip.x = -tip.x
		f.x = -f.x
	var to := Basis.looking_at(way, up)
	var own := Basis.looking_at(f, Vector3.UP)
	var b := to * own.transposed()
	return Transform3D(b, at - b * tip)
