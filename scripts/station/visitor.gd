class_name Visitor
extends Node3D
## One of the people of Zuva in the station: walks, looks around, breathes,
## blinks, speaks and gestures. Nothing is a stored animation. Every bone
## follows its goal on a soft spring, the head first, the shoulders after it,
## hands and cloth last, so no two moments are alike.
##
## The model (assets/models/people/<id>.glb, tools/people) has unturned bones:
## a bone's pose is an ordinary rotation in the person's own axes, +Z ahead.

signal arrived

const DIR := "res://assets/models/people/%s.glb"
const VOICE := "res://assets/audio/voice/%s_%s.ogg"
## speed m/s, stride m, bob and sway while walking, breaths per second, how far
## the lids rest over the eye, the eye's own turn (yaw, roll) and its height in
## the opening (degrees), what the arms do at rest.
const LOOKS := {
	"zib": {"speed": 0.86, "stride": 0.74, "bob": 0.010, "sway": 2.0, "breath": 0.21, "lid": 0.20, "eye": Vector2(27, 17), "open": 31.4, "nod": 1.0, "head": 1.80,
		"arm": Vector3(5, 0, 6), "fore": Vector3(24, 22, 0), "hand": Vector3(4, 0, 0), "voice": 1.0},
	"zub": {"speed": 0.70, "stride": 0.56, "bob": 0.016, "sway": 4.6, "breath": 0.16, "lid": 0.36, "eye": Vector2(22, -9), "open": 36.4, "nod": 0.8, "head": 1.50,
		"arm": Vector3(6, 0, 4), "fore": Vector3(30, 14, 0), "hand": Vector3(12, 0, 0), "voice": 0.72},
	"zab": {"speed": 0.92, "stride": 0.44, "bob": 0.011, "sway": 2.4, "breath": 0.27, "lid": 0.10, "eye": Vector2(27, 10), "open": 49.1, "nod": 1.2, "head": 1.09,
		"arm": Vector3(9, 0, 8), "fore": Vector3(24, 16, 0), "hand": Vector3(0, 0, 0), "voice": 1.32},
}
## bone -> [quickness, damping]: cloth and petals overshoot a little.
const SPRING := {
	"hips": [4.2, 0.9], "chest": [4.8, 0.85], "neck": [6.4, 0.85], "head": [7.4, 0.82], "jaw": [26.0, 0.9],
	"arm_l": [4.6, 0.8], "arm_r": [4.6, 0.8], "fore_l": [5.4, 0.76], "fore_r": [5.4, 0.76], "hand_l": [6.6, 0.68], "hand_r": [6.6, 0.68],
	"hem_f": [4.4, 0.42], "hem_b": [3.6, 0.40], "hem_l": [4.0, 0.42], "hem_r": [4.0, 0.42],
	"petal_l": [5.6, 0.30], "petal_r": [5.6, 0.30], "petal_b": [4.8, 0.30], "beard_l": [6.6, 0.34], "beard_r": [6.2, 0.34],
}
const GESTURE_TIME := {"look": 3.4, "count": 3.2, "wrap": 3.6, "nod": 2.2, "listen": 3.8, "point": 2.8, "weigh": 5.2}
const LID_CAP := 92.8                    # how far down the lid reaches when it is not turned (degrees)
const VOWELS := "aeiou"
const PALM_UP := deg_to_rad(-112.0)      # a tool lies on the open palm: the arm turns that far about itself

var id := "zib"
var skeleton: Skeleton3D
var look: Dictionary
var gaze := Vector3(0, 1.6, 4)           # what the person looks at (parent space)
var sitting := false
var walking := false
var act := ""
var _act_t := 0.0
var _bones := {}
var _rest := {}
var _pose := {}
var _speed := {}
var _t := 0.0
var _sink := 0.0
var _path: Curve3D
var _along := 0.0
var _velocity := 0.0
var _phase := 0.0
var _face := 0.0                         # yaw the body turns to
var _turn := 0.0                         # its speed
var _blink := -1.0
var _next_blink := 1.5
var _glance := Vector2.ZERO
var _next_glance := 1.0
var _said: Array[Dictionary] = []        # syllables still to be spoken {at, vowel}
var _say_t := 0.0
var _mouth := 0.0
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _voice: AudioStreamPlayer3D
var _held: Node3D
var _palm := 0.0                         # 0 the hand hangs .. 1 its palm is turned up under a tool


func setup(who: String, seed_value := 0) -> void:
	id = who
	name = "Visitor_" + who
	look = LOOKS[who]
	_rng.seed = seed_value if seed_value != 0 else randi()
	_noise.seed = _rng.randi()
	_noise.frequency = 1.0
	_t = _rng.randf() * 40.0
	var scene := (load(DIR % who) as PackedScene).instantiate() as Node3D
	add_child(scene)
	skeleton = scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
		if m != null:
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		(mi as MeshInstance3D).extra_cull_margin = 0.6
	for b in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(b)
		_bones[n] = b
		_rest[n] = skeleton.get_bone_rest(b).origin
		if SPRING.has(n):
			_pose[n] = _goal(n)
			_speed[n] = Vector3.ZERO
	_voice = AudioStreamPlayer3D.new()
	_voice.name = "Voice"
	_voice.position = Vector3(0, look["head"], 0.1)
	_voice.unit_size = 3.0
	_voice.max_polyphony = 3
	if AudioServer.get_bus_index("Efekt") >= 0:
		_voice.bus = "Efekt"
	add_child(_voice)
	_face = rotation.y
	_show()


# --- what the others ask for ----------------------------------------------------------------

## Walks along the points (parent space); `arrived` when there.
func walk(points: Array) -> void:
	_path = Curve3D.new()
	var all := [position] + points
	for i in all.size():
		var before: Vector3 = all[maxi(0, i - 1)]
		var after: Vector3 = all[mini(all.size() - 1, i + 1)]
		var h := (after - before) / 6.0
		if i == 0 or i == all.size() - 1:
			h *= 0.6
		_path.add_point(all[i], -h, h)
	_along = 0.0
	walking = true


func is_walking() -> bool:
	return walking


## Turns the body toward a point (parent space).
func face(p: Vector3) -> void:
	_face = atan2(p.x - position.x, p.z - position.z)


## Puts the person somewhere at once.
func place(p: Vector3, toward: Vector3) -> void:
	position = p
	walking = false
	_velocity = 0.0
	face(toward)
	rotation.y = _face
	_turn = 0.0


func gesture(n: String) -> void:
	if n == "sit":
		sitting = true
		return
	act = n
	_act_t = 0.0


## Speaks one word: a soft sound for every vowel, the jaw follows.
func speak(word: String) -> float:
	var at := maxf(0.0, _say_t)
	if _said.is_empty():
		at = 0.0
		_say_t = 0.0
	var beat := 0.17 / lerpf(1.0, float(look["voice"]), 0.5)
	var n := 0
	for ch in word.to_lower():
		if ch in VOWELS:
			_said.append({"at": at + n * beat, "vowel": ch})
			n += 1
	return maxi(1, n) * beat


func is_speaking() -> bool:
	return not _said.is_empty() or _mouth > 0.05


## Something in the hands: "right" holds it, "both" carries it in front.
func hold(item: Node3D, where := "right", at := Transform3D.IDENTITY) -> void:
	drop()
	if item == null:
		return
	var a := BoneAttachment3D.new()
	a.name = "Held"
	skeleton.add_child(a)
	a.bone_name = "chest" if where == "both" else "hand_r"
	a.add_child(item)
	item.transform = at
	_held = a


func drop() -> void:
	if _held != null:
		_held.queue_free()
		_held = null


func is_holding() -> bool:
	return _held != null


## The middle of the face (parent space).
func head_point() -> Vector3:
	return transform * Vector3(0, float(look["head"]) - _sink, 0.05)


# --- motion ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	step(minf(delta, 0.05))


func step(delta: float) -> void:
	_t += delta
	_walk(delta)
	var turn_to := wrapf(_face - rotation.y, -PI, PI)
	var quick := 3.6 if id != "zub" else 2.7
	_turn += (turn_to * quick * quick - 2.0 * 0.95 * quick * _turn) * delta
	rotation.y += _turn * delta
	_talk(delta)
	_eyes(delta)
	if act != "":
		_act_t += delta
		if _act_t >= float(GESTURE_TIME.get(act, 2.0)):
			act = ""
	_sink = lerpf(_sink, (0.44 if id != "zab" else 0.26) if sitting else 0.0, 1.0 - exp(-delta * 2.6))
	_palm = move_toward(_palm, 1.0 if _held != null and not _held_both() else 0.0, delta / 0.8)
	for n in _pose:
		var s: Array = SPRING[n]
		var w: float = s[0]
		var v: Vector3 = _speed[n]
		v += ((_goal(n) - (_pose[n] as Vector3)) * w * w - v * 2.0 * float(s[1]) * w) * delta
		_speed[n] = v
		_pose[n] += v * delta
	_show()


func _walk(delta: float) -> void:
	var top: float = look["speed"]
	var want := 0.0
	if walking:
		var left := _path.get_baked_length() - _along
		want = minf(top, sqrt(maxf(0.0, 2.0 * 0.55 * left)) + 0.03)      # slows down before the end
		if left < 0.012:
			walking = false
			want = 0.0
			arrived.emit()
	_velocity = lerpf(_velocity, want, 1.0 - exp(-delta * 3.2))
	if walking:
		_along += _velocity * delta
		position = _path.sample_baked(_along, true)
		var ahead := _path.sample_baked(minf(_along + 0.25, _path.get_baked_length()), true) - position
		if ahead.length() > 0.05:
			_face = atan2(ahead.x, ahead.z)
	_phase += _velocity / float(look["stride"]) * PI * delta


func _talk(delta: float) -> void:
	_say_t += delta
	while not _said.is_empty() and float(_said[0]["at"]) <= _say_t:
		var v: String = _said.pop_front()["vowel"]
		_mouth = {"a": 1.0, "o": 0.75, "e": 0.65, "u": 0.45, "i": 0.38}[v]
		var path := VOICE % [id, v]
		if _voice.is_inside_tree() and ResourceLoader.exists(path) and DisplayServer.get_name() != "headless":
			_voice.stream = load(path)
			_voice.pitch_scale = _rng.randf_range(0.95, 1.06)
			_voice.play()
	_mouth = maxf(0.0, _mouth - delta * 6.5)


func _eyes(delta: float) -> void:
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = 0.0
		_next_blink = _rng.randf_range(2.2, 6.5) if _rng.randf() > 0.15 else 0.35     # sometimes twice
	if _blink >= 0.0:
		_blink += delta / (0.30 if id == "zub" else 0.20)
		if _blink >= 1.0:
			_blink = -1.0
	_next_glance -= delta
	if _next_glance <= 0.0:
		_next_glance = _rng.randf_range(1.6, 4.6)
		_glance = Vector2(_rng.randf_range(-9, 9), _rng.randf_range(-5, 6)) * (0.35 if is_speaking() else 1.0)


## Slow wandering, -1 .. 1, different for every channel.
func _drift(channel: float, rate := 0.23) -> float:
	return _noise.get_noise_2d(_t * rate, channel * 17.3) * 1.8


## 0 -> 1 -> 0 over a gesture: up in `a`, down over the last `b` seconds.
func _swell(a := 0.5, b := 0.8) -> float:
	var whole := float(GESTURE_TIME.get(act, 2.0))
	return smoothstep(0.0, a, _act_t) * (1.0 - smoothstep(whole - b, whole, _act_t))


## Where a bone wants to be now (degrees in, radians out): standing, breathing,
## walking, looking and the gesture, one on top of the other.
func _goal(n: String) -> Vector3:
	var g := Vector3.ZERO
	var breath := sin(_t * TAU * float(look["breath"]))
	var pace := clampf(_velocity / float(look["speed"]), 0.0, 1.0)
	var swing := sin(_phase)
	var left := -1.0 if n.ends_with("_l") else 1.0
	var e := _swell() if act != "" else 0.0
	match n:
		"hips":
			g = Vector3(3.5 * pace + 0.6 * _drift(1), 5.0 * swing * pace + 2.0 * _drift(2, 0.11), float(look["sway"]) * swing * pace + 1.2 * _drift(3, 0.13))
		"chest":
			g = Vector3(1.0 * breath + 2.0 * pace, -4.0 * swing * pace, -0.7 * float(look["sway"]) * swing * pace + 1.0 * _drift(4, 0.12))
			g += _look_share(0.14)
			if act == "look":
				g += Vector3(5, 9 * sin(_act_t * 1.5), 0) * e
			elif act == "nod":
				g += Vector3(7, 0, 0) * e
			elif act == "listen":
				g += Vector3(5, 0, 5) * e
			elif act == "wrap":
				g += Vector3(8, 0, 0) * e
		"neck":
			g = _look_share(0.36) + Vector3(-0.6 * breath, 0, 1.4 * _drift(5, 0.17))
			if act == "look":
				g += Vector3(3, 13 * sin(_act_t * 1.5 + 0.35), 0) * e
			elif act == "listen":
				g += Vector3(4, 0, 9) * e
		"head":
			g = _look_share(0.50) + Vector3(1.2 * _drift(6, 0.3) + 5.0 * _mouth, 1.6 * _drift(7, 0.25), 2.4 * _drift(8, 0.2))
			if act == "nod":
				g += Vector3(17.0 * maxf(0.0, sin(_act_t / 2.2 * TAU * 1.5)) * float(look["nod"]), 0, 0) * e
			elif act == "count":
				g += Vector3(11 + 5.0 * sin(_act_t * 5.6), 0, 0) * e
			elif act == "listen":
				g += Vector3(6, -10, 15) * e
			elif act == "wrap":
				g += Vector3(17, 0, 0) * e
			elif act == "weigh":                                 # the eyes on the tool
				g += Vector3(15, 20, 4) * e
			elif act == "look":
				g += Vector3(2, 12 * sin(_act_t * 1.5 + 0.7), 5 * sin(_act_t * 0.9)) * e
		"jaw":
			g = Vector3((13.0 if id != "zab" else 9.0) * _mouth, 0, 0)
		"arm_l", "arm_r":
			var a: Vector3 = look["arm"]
			g = Vector3(a.x + 0.8 * breath, 0, a.z * left) + Vector3(-9.0 * swing * left * pace, 0, 0) + Vector3(1.8 * _drift(9 + left, 0.15), 0, 1.4 * _drift(11 + left, 0.13))
			if act == "point" and left > 0.0:
				g += Vector3(-46, 0, 10) * e
			elif act == "count" and left > 0.0:
				g += Vector3(-24, 0, 4) * e
			elif act == "listen" and left > 0.0:
				g += Vector3(-34, 0, 26) * e
			elif act == "wrap":
				g += Vector3(-15 + 6.0 * sin(_act_t * 4.2 + left), 0, 0) * e
			if _held != null and _held_both():
				g += Vector3(-7, 0, 0)
			elif _held != null and left > 0.0:                    # a tool is held up, not left hanging
				g += Vector3(-10, 0, 4)
		"fore_l", "fore_r":
			var f: Vector3 = look["fore"]
			g = Vector3(f.x, -f.y * left, 0) + Vector3(4.0 * swing * left * pace, 0, 0) + Vector3(2.4 * _drift(13 + left, 0.17), 2.4 * _drift(15 + left, 0.15), 0)
			if is_speaking() and act == "":                     # hands speak along, a little
				g += Vector3(-9.0 * _mouth - 6.0, 9.0 * left, 0)
			if act == "point" and left > 0.0:
				g += Vector3(10, 26, 0) * e
			elif act == "count" and left > 0.0:
				g += Vector3(-20 + 13.0 * sin(_act_t * 5.6), 12, 0) * e
			elif act == "listen" and left > 0.0:
				g += Vector3(-92, 30, 0) * e
			elif act == "wrap":
				g += Vector3(-12 + 9.0 * sin(_act_t * 4.2 + left * 1.4), (-9.0 + 9.0 * cos(_act_t * 4.2)) * left, 0) * e
			if _held != null and _held_both():
				g += Vector3(-14, 0, 0)
			elif _held != null and left > 0.0:
				g += Vector3(-62, 0, 0)
				if act == "weigh":                                   # up and down, to feel how heavy it is
					g += Vector3(-10 + 10.0 * sin(_act_t * 3.6), 0, 0) * e
		"hand_l", "hand_r":
			var h: Vector3 = look["hand"]
			g = Vector3(h.x + 2.0 * _drift(17 + left, 0.2), 0, 3.0 * _drift(19 + left, 0.2))
			if act == "point" and left > 0.0:
				g += Vector3(16, 0, 0) * e
			elif act == "count" and left > 0.0:
				g += Vector3(20.0 * sin(_act_t * 5.6 - 0.5), 0, 0) * e
			elif act == "weigh" and left > 0.0:
				g += Vector3(9.0 * sin(_act_t * 3.6 - 0.7), 0, 0) * e
		"hem_f", "hem_b", "hem_l", "hem_r":
			# the cloth trails behind, and a knee pushes it forward at each step
			var trail := 9.0 * pace
			match n:
				"hem_f": g = Vector3(trail * 0.35 - 7.0 * absf(swing) * pace, 0, 0)
				"hem_b": g = Vector3(trail * 1.25, 0, 0)
				_: g = Vector3(trail * 0.8 - 8.0 * swing * left * pace, 0, 2.0 * left * pace)
			g += Vector3(0.7 * _drift(21, 0.2), 0, 0.9 * _drift(22, 0.17) - rad_to_deg(_turn) * 0.05)
			if sitting:
				g += {"hem_f": Vector3(-17, 0, 0), "hem_b": Vector3(14, 0, 0)}.get(n, Vector3(0, 0, 15.0 * left))
		"petal_l", "petal_r", "petal_b":
			g = Vector3(5.0 * pace + 2.4 * _drift(24 + left, 0.35) - 1.6 * breath, 0, 1.8 * _drift(27 + left, 0.3)) - _head_lag(0.55)
		"beard_l", "beard_r":
			g = Vector3(3.0 * _drift(30 + left, 0.4) + 6.0 * _mouth, 0, 2.4 * _drift(33 + left, 0.35)) - _head_lag(0.45)
	return g * (PI / 180.0)


## Loose parts stay behind when the head turns.
func _head_lag(much: float) -> Vector3:
	var v: Vector3 = _speed.get("head", Vector3.ZERO)
	return (v * (180.0 / PI) * 0.16 * much).limit_length(16.0)


func _held_both() -> bool:
	return (_held as BoneAttachment3D).bone_name == "chest"


## The part of turning toward the gaze point that one bone takes over.
func _look_share(part: float) -> Vector3:
	var p := transform.affine_inverse() * gaze - Vector3(0, float(look["head"]) - _sink, 0)
	if walking and _velocity > 0.3:
		p = p.lerp(Vector3(0, -0.25, 3.0), 0.45)
	var yaw := clampf(rad_to_deg(atan2(p.x, p.z)) + _glance.x, -68.0, 68.0)
	var pitch := clampf(rad_to_deg(-atan2(p.y, Vector2(p.x, p.z).length())) + _glance.y, -26.0, 34.0)
	return Vector3(pitch * part, yaw * part, 0)


func _show() -> void:
	for n in _pose:
		var q := Quaternion.from_euler(_pose[n])
		if _palm > 0.0 and (n == "fore_r" or n == "hand_r"):
			q *= Quaternion((_rest["hand_r"] as Vector3).normalized(), PALM_UP * 0.5 * smoothstep(0.0, 1.0, _palm))
		skeleton.set_bone_pose_rotation(_bones[n], q)
	var pace := clampf(_velocity / float(look["speed"]), 0.0, 1.0)
	var bob := float(look["bob"]) * (absf(cos(_phase)) - 0.6) * pace + 0.0022 * sin(_t * TAU * float(look["breath"]))
	skeleton.set_bone_pose_position(_bones["hips"], (_rest["hips"] as Vector3) + Vector3(0, bob - _sink, 0))
	# lids: turned back over the eye while it is open
	var e: float = look["open"]
	var shut := sin(PI * clampf(_blink, 0.0, 1.0)) if _blink >= 0.0 else 0.0
	if act == "nod" or act == "listen":
		shut = maxf(shut, 0.75 * _swell())
	var open := LID_CAP + e - 2.0 * e * float(look["lid"])
	var angle := deg_to_rad(lerpf(open, LID_CAP - e - 3.0, minf(shut * 1.15, 1.0)))
	for side in [-1.0, 1.0]:
		var eye: Vector2 = look["eye"]
		var axis := (Basis(Vector3.UP, deg_to_rad(eye.x * side)) * Basis(Vector3.BACK, deg_to_rad(eye.y * side))).x
		skeleton.set_bone_pose_rotation(_bones["lid_l" if side < 0.0 else "lid_r"], Quaternion(axis.normalized(), -angle))
