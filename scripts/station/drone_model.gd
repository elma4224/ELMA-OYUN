class_name DroneModel
extends Node3D
## The drone put together from its Blender pieces (tools/blender/build_drone.py):
## jets that swivel and burn, a head that looks round, two arms that bring a
## stone into the cage, battery lamps, and everything that can be bought, come
## loose or get dirty. Its nose points to -Z. Knows nothing of flying or
## repairing: DroneStation and DroneStand move it.

const BODY := "res://assets/models/drone/drone_body.glb"
const KIT := "res://assets/models/drone/drone_parts.glb"
## Where the pieces turn or sit: the same numbers as MOUNTS in build_drone.py.
const MOUNTS := {
	"JetFL": Vector3(-0.345, -0.012, -0.175), "JetFR": Vector3(0.345, -0.012, -0.175), "JetBL": Vector3(-0.345, -0.012, 0.185), "JetBR": Vector3(0.345, -0.012, 0.185),
	"DroneEye": Vector3(0.0, 0.098, -0.135),
	"ArmL": Vector3(-0.085, -0.108, -0.185), "ArmR": Vector3(0.085, -0.108, -0.185),
	"DroneCage": Vector3(0.0, -0.118, 0.035),
	"DroneCell": Vector3(0.0, 0.004, 0.268),
	"DroneAntenna": Vector3(-0.120, 0.090, 0.165),
	"DroneSecondEye": Vector3(0.0, -0.030, -0.292),
}
const JETS := ["JetFL", "JetFR", "JetBL", "JetBR"]
const FORE := 0.150                             # shoulder to elbow
const LENS := Vector3(0, 0.036, -0.060)         # in the eye
const LENS_WIDE := Vector3(0.038, 0.046, -0.0525)   # the wide eye has two, this one gets dirty
const GRILL := Vector3(0, 0, 0.112)             # in a jet
const LAMP_STEP := 0.038
const LAMPS := Vector3(-0.057, -0.026, 0.120)   # the first of four, in the battery
const LAMPS_BIG := 0.1735                       # their depth on the long battery
const LATCH := Vector3(0, 0.0775, 0.062)
const RUST := Vector3(0, 0, 0.271)
## Rows of the hull where the lid is screwed down, and the sockets of the bay.
const SCREWS := [Vector2(63, 14), Vector2(121, 14), Vector2(66, 56), Vector2(118, 56)]
const SCREW_GROW := 0.0118
const BAY := [92.0, 35.0, -0.037]
const PLUGS := {"PlugOrange": Vector3(-0.034, -0.024, 0.012), "PlugBlue": Vector3(0.0, -0.024, 0.012), "PlugAmber": Vector3(0.034, -0.024, 0.012)}
const LID_OPEN := 112.0                         # degrees
const CARD := Vector3(0.028, 0.026, 0.016)      # the autopilot's slot in the bay
const ARM_SHUT := 62.0                          # degrees; the elbow folds back by JAW_SHUT
const JAW_SHUT := 118.0
const ARM_OPEN := -4.0
const JAW_OPEN := -10.0
## Resting places in the cage (drone space). They fill from the back to the
## mouth, or the stones would go through each other; the long cage has two more.
const CARGO := [Vector3(0.0, -0.246, 0.130), Vector3(-0.125, -0.253, -0.070), Vector3(0.128, -0.248, -0.050)]
const CARGO_LONG := [Vector3(-0.124, -0.250, 0.325), Vector3(0.126, -0.248, 0.335)]
const STONE := 0.112                            # radius of a stone in the cage
const MOUTH := Vector3(0, -0.122, -0.425)       # the middle of a stone between the claws
const TIP := Vector2(0.024, 0.138)              # the rubber tip seen from the elbow: inward, forward
const WIDE := Vector2(0.178, 0.255)             # the tips waiting for a stone: aside, before the shoulders
const HOLD := 0.268                             # the tips on a stone: before the shoulders
const DIP := 30.0                               # degrees the arms go down to hand it to the cage
const LENGTH := 0.42                            # radius of the drone among rocks

## Which piece shows which part of a drone that is still being built.
const PIECES := {"cage": "Cage", "jet_fl": "JetFL", "jet_fr": "JetFR", "jet_bl": "JetBL", "jet_br": "JetBR", "arm_l": "ArmL", "arm_r": "ArmR", "eye": "Eye", "cell": "Cell"}

var hull: Node3D                                # everything; it leans into the turns
var joints := {}                                # name -> Node3D
var pieces := {}                                # name -> MeshInstance3D
var parts: Array = []
var fault := ""
var open := 0.0                                 # 0 arms folded, 1 open
var touch := Vector2(0.106, 0.106)              # half the stone's width where the tips meet it, left and right
var slip := Vector3.ZERO                        # how far the stone is from the middle of the mouth
var cargo: Array[Node3D] = []
var headlight: SpotLight3D
var claw_lamp: OmniLight3D                      # a little light on the claws while they work
var held := {}                                  # jet -> degrees: somebody works on it, it does not swing
var _flames: Array[ShaderMaterial] = []
var _jet_angle := {}
var _lamp_mats: Array[StandardMaterial3D] = []
var _thrust := Vector3.ZERO
var _turn := 0.0
var _look := Vector2.ZERO
var _charge := 1.0
var _t := 0.0


func _init() -> void:
	name = "DroneModel"


func build(p_parts: Array = [], p_fault := "") -> void:
	hull = Node3D.new()
	hull.name = "Hull"
	add_child(hull)
	_mesh(hull, BODY, "DroneBody")
	_mesh(hull, BODY, "DroneCover")
	for i in SCREWS.size():
		_mesh(hull, BODY, "DroneScrew", "Screw%d" % i).transform = frame_at(SCREWS[i].x, SCREWS[i].y, SCREW_GROW)
	var bay := bay_frame()
	for p: String in PLUGS:
		_mesh(hull, BODY, p).transform = bay * Transform3D(Basis.IDENTITY, PLUGS[p])
	_mesh(hull, KIT, "PilotCard").transform = bay * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), CARD)
	for n: String in JETS:
		_build_jet(n)
	var eye := _joint("Eye", hull, MOUNTS["DroneEye"])
	_mesh(eye, KIT, "DroneEye")
	_mesh(eye, KIT, "EyeLens").position = LENS
	_mesh(eye, KIT, "EyeGrime").position = LENS
	_mesh(eye, KIT, "EyeWide")
	for s: String in ["L", "R"]:
		var arm := _joint("Arm" + s, hull, MOUNTS["Arm" + s])
		_mesh(arm, KIT, "Arm" + s)
		var elbow := _joint("Elbow" + s, arm, Vector3(0, 0, -FORE))
		_mesh(elbow, KIT, "Jaw" + s)
	_mesh(joints["ElbowR"], KIT, "JawPebble").position = Vector3(0.012, 0.020, -0.012)
	var cage := _joint("Cage", hull, MOUNTS["DroneCage"])
	_mesh(cage, KIT, "DroneCage")
	_mesh(cage, KIT, "CageLong")
	_mesh(hull, BODY, "CellRust").position = RUST
	var cell := _joint("Cell", hull, MOUNTS["DroneCell"])
	_mesh(cell, BODY, "DroneCell")
	_mesh(cell, KIT, "CellBig")
	_mesh(cell, BODY, "DroneLatch").position = LATCH
	for i in 4:
		var lamp := _mesh(cell, BODY, "CellLamp", "Lamp%d" % i)
		var m := lamp.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		lamp.material_override = m
		_lamp_mats.append(m)
	_mesh(hull, BODY, "DroneAntenna").position = MOUNTS["DroneAntenna"]
	_mesh(hull, KIT, "DroneSecondEye").position = MOUNTS["DroneSecondEye"]
	headlight = SpotLight3D.new()
	headlight.name = "Headlight"
	headlight.position = Vector3(0, 0.03, -0.30)
	headlight.rotation_degrees.x = -4.0
	headlight.light_color = Color("ffe9c8")
	headlight.light_energy = 0.0
	headlight.spot_range = 26.0
	headlight.spot_angle = 34.0
	headlight.spot_attenuation = 0.8
	headlight.visible = false
	hull.add_child(headlight)
	claw_lamp = OmniLight3D.new()
	claw_lamp.name = "ClawLamp"
	claw_lamp.light_color = Color("ffe9c8")
	claw_lamp.omni_range = 1.0
	claw_lamp.omni_attenuation = 1.2
	claw_lamp.visible = false
	hull.add_child(claw_lamp)
	fit(p_parts)
	show_fault(p_fault)
	set_arms(0.0)
	set_charge(1.0)


func _joint(n: String, parent: Node3D, at: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = n
	j.position = at
	parent.add_child(j)
	joints[n] = j
	return j


func _mesh(parent: Node3D, kit: String, mesh: String, n := "") -> MeshInstance3D:
	var mi := GlbModels.mesh_instance(kit, mesh, n)
	parent.add_child(mi)
	pieces[String(mi.name)] = mi
	return mi


## A jet hangs on its arm and turns about the cross axis. The left ones are the
## same model rolled over; what sits on it carries the jet's name in front.
func _build_jet(n: String) -> void:
	var j := _joint(n, hull, MOUNTS[n])
	var body := Node3D.new()
	body.name = "Body"
	body.rotation_degrees.z = 180.0 if n.ends_with("L") else 0.0
	j.add_child(body)
	for m: String in ["DroneJet", "JetGrill", "JetDust", "JetGuard", "JetStrong"]:
		var mi := _mesh(body, KIT, m, n + m.trim_prefix("Drone").trim_prefix("Jet"))
		if m == "JetGrill":
			mi.position = GRILL
	for f: Array in [["Flame", "jet_flame"], ["Glow", "jet_glow"]]:
		var card := QuadMesh.new()
		card.size = Vector2.ONE if f[0] == "Flame" else Vector2.ONE * 0.112
		var flame := MeshInstance3D.new()
		flame.name = f[0]
		flame.mesh = card
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/%s.gdshader" % f[1])
		mat.set_shader_parameter("seed", _flames.size() * 0.85)
		flame.material_override = mat
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.visible = false
		if f[0] == "Flame":
			flame.rotation_degrees.x = 90.0             # its foot stands in the bell, it reaches back (+Z)
			flame.custom_aabb = AABB(Vector3(-0.2, -0.5, -0.2), Vector3(0.4, 1.0, 0.4))
		else:
			flame.position.z = 0.058
		j.add_child(flame)
		_flames.append(mat)
	_jet_angle[n] = 0.0


# --- the hull as a surface ----------------------------------------------------------

const HALF := Vector3(0.230, 0.108, 0.300)
const E1 := 0.60
const E2 := 0.68
const FLAT := 0.235


static func _pw(c: float, e: float) -> float:
	return signf(c) * pow(absf(c), e)


static func _hull(az: float, el: float) -> Vector3:
	var a := deg_to_rad(az)
	var b := deg_to_rad(el)
	var x := HALF.x * _pw(cos(b), E1) * _pw(sin(a), E2)
	var y := HALF.y * _pw(sin(b), E1)
	var z := -HALF.z * _pw(cos(b), E1) * _pw(cos(a), E2)
	var t := maxf(0.0, -z / HALF.z)
	x *= 1.0 - 0.30 * t * t
	y = y * (1.0 - 0.24 * t * t) - 0.010 * t * t
	var s := maxf(0.0, z / HALF.z)
	x *= 1.0 - 0.10 * s * s
	y *= 1.0 - 0.06 * s * s
	if z > FLAT:
		z = FLAT + 0.028 * tanh((z - FLAT) / 0.028)
	return Vector3(x, y, z)


## A place on the hull (azimuth 0 = nose, 90 = right side) with +Z standing out
## of it and +Y up along it, `grow` metres off the skin: frame_at() of the builder.
static func frame_at(az: float, el: float, grow := 0.0) -> Transform3D:
	var d := 0.8
	var u := _hull(az + d, el) - _hull(az - d, el)
	var v := _hull(az, el + d) - _hull(az, el - d)
	var n := u.cross(v).normalized()
	var p := _hull(az, el)
	if n.dot(p) < 0.0:
		n = -n
	var x := Vector3.UP.cross(n).normalized()
	return Transform3D(Basis(x, n.cross(x), n), p + n * grow)


static func bay_frame() -> Transform3D:
	return frame_at(BAY[0], BAY[1], BAY[2])


## The lid of the wiring bay turned open by `k` (0 shut, 1 open) about its upper edge.
static func lid_open(k: float) -> Transform3D:
	var a := _hull(57.0, 66.0)
	var b := _hull(127.0, 66.0)
	var turn := Basis((b - a).normalized(), deg_to_rad(LID_OPEN) * k)
	return Transform3D(turn, a - turn * a)


# --- what it is made of ---------------------------------------------------------------

## Shows the bought parts in the places of the old ones.
func fit(p_parts: Array) -> void:
	parts = p_parts.duplicate()
	var wide := "wide_eye" in parts
	pieces["DroneEye"].visible = not wide
	pieces["EyeWide"].visible = wide
	pieces["EyeLens"].position = lens_at()
	pieces["EyeGrime"].position = lens_at()
	pieces["DroneCage"].visible = not "big_cage" in parts
	pieces["CageLong"].visible = "big_cage" in parts
	var long := "long_cell" in parts
	pieces["DroneCell"].visible = not long
	pieces["CellBig"].visible = long
	for i in 4:
		pieces["Lamp%d" % i].position = Vector3(LAMPS.x + i * LAMP_STEP, LAMPS.y, LAMPS_BIG if long else LAMPS.z)
	pieces["DroneSecondEye"].visible = "near_eye" in parts
	pieces["PilotCard"].visible = "pilot" in parts
	for n: String in JETS:
		pieces[n + "Guard"].visible = "dust_caps" in parts
		pieces[n + "Strong"].visible = "strong_jets" in parts


func lens_at() -> Vector3:
	return LENS_WIDE if "wide_eye" in parts else LENS


## A drone still in pieces shows only what is on it.
func show_missing(missing: Array) -> void:
	for id: String in PIECES:
		(joints[PIECES[id]] as Node3D).visible = not id in missing


## What a fault looks like from outside.
func show_fault(kind: String) -> void:
	fault = kind
	for n: String in JETS:
		pieces[n + "Dust"].visible = kind == "jet" and n == "JetBL"
	pieces["CellRust"].visible = kind == "cell"
	pieces["JawPebble"].visible = kind == "claw"
	pieces["EyeGrime"].visible = kind == "lens"
	for i in _flames.size():                          # two for every jet
		_flames[i].set_shader_parameter("choke", 1.0 if kind == "jet" and JETS[i / 2] == "JetBL" else 0.0)


func _set_glow(m: StandardMaterial3D, on: float) -> void:
	m.emission_energy_multiplier = lerpf(0.05, 2.6, on)
	m.albedo_color = Color.WHITE.lerp(Color("5a5248"), 1.0 - on)


## The four lamps of the battery (0 .. 1); the last one blinks when it is low.
func set_charge(share: float) -> void:
	_charge = clampf(share, 0.0, 1.0)
	for i in _lamp_mats.size():
		var on := clampf(_charge * 4.0 - i, 0.0, 1.0)
		if i == 0 and _charge < 0.25:
			on = 1.0 if fmod(_t, 0.9) < 0.5 else 0.0
		_set_glow(_lamp_mats[i], 1.0 if on > 0.02 else 0.0)


## A soft light on the claws, from the side they are watched from.
func light_claws(k: float, side: float) -> void:
	claw_lamp.visible = k > 0.01
	claw_lamp.light_energy = 0.55 * k
	claw_lamp.position = MOUTH + Vector3(0.30 * side, 0.26, 0.02)


func set_headlight(on: bool) -> void:
	headlight.visible = on
	headlight.light_energy = 9.0 if on else 0.0
	if not on:
		claw_lamp.visible = false


# --- moving parts -----------------------------------------------------------------------

## What the jets have to do: `thrust` in drone space (-1 .. 1), `turn` -1 .. 1.
func drive(thrust: Vector3, turn := 0.0) -> void:
	_thrust = thrust.limit_length(1.5)
	_turn = turn


## Where the head looks, in degrees round and up from straight ahead.
func look(yaw: float, pitch := 0.0) -> void:
	_look = Vector2(clampf(yaw, -80.0, 80.0), clampf(pitch, -20.0, 25.0))


func set_arms(k: float) -> void:
	open = clampf(k, 0.0, 1.0)
	for side: float in [-1.0, 1.0]:
		_pose_arm(side, Vector2(ARM_SHUT, JAW_SHUT).lerp(Vector2(ARM_OPEN, JAW_OPEN), open), 0.0)


## The arms at work: `k` 0 folded, 1 spread wide before the nose. `shut` closes
## them on the stone they felt, `dip` 0 .. 1 takes it down to the cage.
func reach(k: float, shut := 0.0, dip := 0.0) -> void:
	open = clampf(k, 0.0, 1.0)
	for side: float in [-1.0, 1.0]:
		var turn := Vector2(ARM_SHUT, JAW_SHUT).lerp(arm_for(WIDE.x, WIDE.y), open)
		var aside := (touch.x if side < 0.0 else touch.y) + slip.x * side
		_pose_arm(side, turn.lerp(arm_for(aside, HOLD - slip.z), shut), DIP * dip)


## Where the claws have a stone (hull space).
static func mouth(dip := 0.0) -> Vector3:
	var shoulders: Vector3 = (MOUNTS["ArmR"] as Vector3) * Vector3(0, 1, 1)
	return shoulders + Basis(Vector3.RIGHT, deg_to_rad(-DIP * dip)) * (MOUTH - shoulders)


## The way of a stone from the claws into the cage, `k` 0 .. 1: held, taken
## down before the cage, let go, and in it slides while the arms fold. `from`
## is how far it was from the middle of the mouth. Moves the arms and returns
## where the stone is (hull space).
func hand_over(k: float, place: Vector3, from := Vector3.ZERO) -> Vector3:
	var dip := smoothstep(0.10, 0.48, k)
	var gone := smoothstep(0.50, 0.95, k)
	slip = from * (1.0 - smoothstep(0.0, 0.2, k))
	reach(1.0 - smoothstep(0.62, 1.0, k), 1.0 - smoothstep(0.46, 0.60, k), dip * (1.0 - smoothstep(0.62, 0.95, k)))
	return (mouth(dip) + slip).lerp(place, gone)


## Measures the stone the claws reach for: where it is, and how far aside its
## skin is where the tips will meet it.
func feel(stone: Node3D) -> void:
	slip = (hull.global_transform.affine_inverse() * stone.global_position - MOUTH).limit_length(0.06)
	var to_hull := Transform3D(hull.global_transform.basis.orthonormalized(), stone.global_position).affine_inverse()
	var tip: Vector3 = (MOUNTS["ArmR"] as Vector3) + Vector3.FORWARD * HOLD - MOUTH
	var far := Vector2.ZERO
	for mi: MeshInstance3D in stone.find_children("*", "MeshInstance3D", true, false):
		var xf := to_hull * mi.global_transform
		for i in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var p := xf * v
				if absf(p.y - tip.y) < 0.030 and absf(p.z - tip.z) < 0.024:
					far = Vector2(maxf(far.x, -p.x), maxf(far.y, p.x))
	touch = Vector2(0.106, 0.106) if minf(far.x, far.y) < 0.04 else far


## Turns of a shoulder and its elbow (like ARM_OPEN and JAW_OPEN) that bring the
## rubber tip `aside` of the middle and `ahead` of the shoulders.
static func arm_for(aside: float, ahead: float) -> Vector2:
	var to := Vector2(aside - (MOUNTS["ArmR"] as Vector3).x, ahead)
	var jaw := TIP.length()
	var far := minf(to.length(), (FORE + jaw) * 0.998)
	var arm := atan2(to.x, to.y) + acos(clampf((FORE * FORE + far * far - jaw * jaw) / (2.0 * FORE * far), -1.0, 1.0))
	var rest := to.normalized() * far - Vector2(sin(arm), cos(arm)) * FORE
	var hand := atan2(rest.x, rest.y) + atan2(TIP.x, TIP.y)
	return Vector2(-rad_to_deg(arm), rad_to_deg(hand - arm))


func _pose_arm(side: float, turn: Vector2, dip: float) -> void:
	var s := "L" if side < 0.0 else "R"
	(joints["Arm" + s] as Node3D).basis = Basis(Vector3.RIGHT, deg_to_rad(-dip)) * Basis(Vector3.UP, deg_to_rad(side * turn.x))
	(joints["Elbow" + s] as Node3D).rotation_degrees.y = -side * turn.y


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if hull == null:
		return
	_t += delta
	var ease := 1.0 - exp(-9.0 * delta)
	for i in JETS.size():
		var n: String = JETS[i]
		var side := -1.0 if n.ends_with("L") else 1.0
		var front := -1.0 if n.begins_with("JetF") else 1.0
		# every jet pushes the hull along `thrust`, the two sides against each other in a turn
		var push := Vector3(0, _thrust.y, _thrust.z + side * _turn * 0.55)
		var power := push.length()
		var angle: float = _jet_angle[n]
		if held.has(n):
			angle = lerp_angle(angle, deg_to_rad(held[n]), ease * 0.6)
		elif power > 0.05:
			angle = lerp_angle(angle, atan2(push.y, -push.z), ease)
		else:
			angle = lerp_angle(angle, deg_to_rad(24.0 + 5.0 * front), ease * 0.4)
			power = 0.10 + 0.04 * sin(_t * 2.1 + i * 1.9)
		_jet_angle[n] = angle
		var j := joints[n] as Node3D
		j.rotation.x = angle
		var flame := j.get_node("Flame") as MeshInstance3D
		if flame.visible:
			var long := 0.12 + 0.46 * minf(power, 1.4)
			flame.scale = Vector3(1.0, long, 1.0)
			flame.position.z = 0.066 + long / 2.0
			_flames[i * 2].set_shader_parameter("power", 0.25 + 1.05 * minf(power, 1.3))
			_flames[i * 2 + 1].set_shader_parameter("power", 0.30 + 1.10 * minf(power, 1.2))
	var eye := joints["Eye"] as Node3D
	eye.rotation.y = lerp_angle(eye.rotation.y, deg_to_rad(_look.x), ease * 0.7)
	eye.rotation.x = lerp_angle(eye.rotation.x, deg_to_rad(_look.y), ease * 0.7)
	if _charge < 0.25:
		set_charge(_charge)


func set_burning(on: bool) -> void:
	for n: String in JETS:
		(joints[n] as Node3D).get_node("Flame").visible = on
		(joints[n] as Node3D).get_node("Glow").visible = on


# --- the cage -----------------------------------------------------------------------------

## Where the next stone lies, in drone space.
func cargo_place(i: int) -> Vector3:
	var places: Array = CARGO_LONG + CARGO if "big_cage" in parts else CARGO
	return places[clampi(i, 0, places.size() - 1)]


## A caught stone belongs to the cage now. One that hangs nowhere yet is put
## into the next free place.
func add_cargo(node: Node3D) -> void:
	if node.get_parent() == null:
		hull.add_child(node)
		node.position = cargo_place(cargo.size())
	cargo.append(node)


func clear_cargo() -> void:
	for n in cargo:
		if is_instance_valid(n):
			n.queue_free()
	cargo.clear()


## Moves everything to the render layers `mask` (the room's lamps and the sun
## outside each see only their own).
func set_layers(mask: int) -> void:
	for n in find_children("*", "VisualInstance3D", true, false):
		if n is Light3D:
			(n as Light3D).light_cull_mask = mask
		else:
			(n as VisualInstance3D).layers = mask
