class_name RoomLife
extends Node
## What moves in the hangar by itself: the wall fan, the needles of the power
## unit and the air filter, the burning crystals, the filter's tray when it is
## shaken, the beacon over the airlock when somebody waits outside, the laser
## platform at work, and the drones passing the windows.

const FAN_SPIN := 3.4                          # rad/s with clean air
const NEEDLE := Vector2(135.0, -135.0)         # dial needle at empty and at full (degrees)
const BEACON := Color("ffb15c")
const LASER_SPIN := 0.55
const LASER_AT := Vector3(0, 0.70, 0)          # where the three lasers meet (platform space)
const TRAY_AT := Vector3(0, 0.735, 0.104)      # the filter tray in its housing
const TRAY_OUT := Vector3(0, -0.03, 0.24)      # how far it comes out to be shaken
const SHAKES := 4
const SHAKE := 0.2                             # seconds each (the "filter" sound keeps the same time)
const GRIME := Color("8a7d6a")                 # what a clogged filter's paper looks like
const FLIGHT_TIME := 9.0
const FLIGHT: Array[Vector3] = [Vector3(9.5, 3.6, -12.5), Vector3(0.4, 2.4, -8.6), Vector3(-3.6, -1.6, -6.6)]      # belt -> hatch

var room: WorkshopRoom
var state: GameState
var calling := false                           # somebody waits at the airlock
var fan: Node3D
var needle: Node3D
var air_needle: Node3D
var tray: Node3D
var arms: Node3D
var drone: DroneModel
var _crystals: StandardMaterial3D
var _crystal_light: OmniLight3D
var _paper: StandardMaterial3D
var _clean := 1.0                              # how clean the filter looks: follows the air slowly
var _shaking: Tween
var _dust: CPUParticles3D
var _dome: StandardMaterial3D
var _dome_light: OmniLight3D
var _beams: Array[MeshInstance3D] = []
var ear: Decal                                 # what Ubzum drew on the platform with chalk
var _laser_stone: Node3D
var _laser_shell := ""
var _t := 0.0
var _dressed := ""                      # the parts the passing drone has on
var _carried := ""                      # and the shell in its cage


func setup(p_room: WorkshopRoom, p_state: GameState) -> void:
	room = p_room
	state = p_state
	name = "Life"
	var pieces := room.props.pieces
	fan = _part(pieces["WallFan"], "props_upper", "FanBlades", Vector3(0, 0, 0.06))
	var unit := pieces["PowerUnit"] as Node3D
	var crystals := _part(unit, "props_machines", "PowerCrystals", Vector3.ZERO)
	_crystals = _own_material(crystals)
	_part(unit, "props_machines", "PowerGlass", Vector3.ZERO)
	needle = _part(unit, "props_machines", "PowerNeedle", Vector3(0.27, 0.64, 0.4375))
	_crystal_light = room.light.omni("Burner", Color("d9efe9"), 0.5, 1.3, Vector3(-0.24, 0.55, 0.62), unit)
	var filter := pieces["AirFilter"] as Node3D
	air_needle = _part(filter, "props_machines", "PowerNeedle", Vector3(-0.235, 1.275, 0.1195))
	tray = _part(filter, "props_air", "FilterTray", TRAY_AT)
	_paper = _own_material(_part(tray, "props_air", "FilterPleats", Vector3.ZERO))
	_dust = _dust_puff()
	tray.add_child(_dust)
	_clean = 1.0 if state == null else state.air
	var beacon := pieces["DockBeacon"] as Node3D
	var dome := _part(beacon, "props_upper", "BeaconDome", Vector3(0.19, 0, 0.077))
	_dome = _own_material(dome)
	_dome_light = room.light.omni("Beacon", BEACON, 0.0, 5.0, Vector3(0.19, 0.0, 0.35), beacon)
	var laser := room.machines["laser"] as Node3D
	arms = _part(laser, "props_machines", "LaserArms", Vector3.ZERO)
	for i in 3:
		var a := TAU * i / 3.0
		var head := Vector3(sin(a) * 0.25, 1.0, cos(a) * 0.25)
		_beams.append(_beam_mesh(arms, head, LASER_AT))
	ear = _chalk_ear(laser)
	drone = DroneModel.new()
	room.add_child(drone)
	drone.build()
	drone.set_burning(true)
	drone.name = "PassingDrone"
	drone.visible = false
	_show()


func _part(parent: Node3D, kit: String, mesh: String, at: Vector3) -> Node3D:
	var n := GlbModels.mesh_instance("res://assets/models/hangar_props/%s.glb" % kit, mesh, mesh)
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


## A copy of the baked material, so only its glow can change here.
func _own_material(n: Node3D) -> StandardMaterial3D:
	var mi := n as MeshInstance3D
	var m := mi.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	mi.set_surface_override_material(0, m)
	return m


## The ear on the round body of the laser platform, beside its name: the sign
## of the promise that it never touches a humming stone (visit "makine").
func _chalk_ear(laser: Node3D) -> Decal:
	var d := Decal.new()
	d.name = "ChalkEar"
	d.texture_albedo = load("res://assets/ui/pics/chalk_ear.png")
	d.size = Vector3(0.17, 0.12, 0.17)
	d.upper_fade = 0.02
	d.lower_fade = 0.02
	d.normal_fade = 0.3
	var out := Vector3(0, 0.10, 1).normalized().rotated(Vector3.UP, deg_to_rad(33.0))
	var right := Vector3.UP.cross(out).normalized()
	d.transform = Transform3D(Basis(right, out, right.cross(out)), out * 0.484 + Vector3(0, 0.225, 0))
	laser.add_child(d)
	return d


## The dust that comes off the filter: a few soft grey puffs that sink and thin out.
func _dust_puff() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Dust"
	p.emitting = false
	p.one_shot = true
	p.amount = 34
	p.lifetime = 1.9
	p.explosiveness = 0.45
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.24, 0.17, 0.01)
	p.position = Vector3(0, -0.03, 0.03)
	p.direction = Vector3(0, -0.35, 1)
	p.spread = 38.0
	p.gravity = Vector3(0, -0.16, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.20
	p.damping_min = 0.05
	p.damping_max = 0.12
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	var soft := Gradient.new()
	soft.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	soft.colors = PackedColorArray([Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0)])
	var round_tex := GradientTexture2D.new()
	round_tex.gradient = soft
	round_tex.fill = GradientTexture2D.FILL_RADIAL
	round_tex.fill_from = Vector2(0.5, 0.5)
	round_tex.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("b3a68f")
	m.albedo_texture = round_tex
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.roughness = 1.0
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.05
	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Pull, shake, push back: what "E" on the air filter looks like.
func shake_filter() -> void:
	if _shaking != null and _shaking.is_running():
		return
	var out := TRAY_AT + TRAY_OUT
	_shaking = create_tween()
	_shaking.tween_interval(0.10)
	_shaking.tween_property(tray, "position", out, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_shaking.parallel().tween_property(tray, "rotation:x", 0.16, 0.32).set_trans(Tween.TRANS_SINE)
	_shaking.tween_interval(0.08)
	_shaking.tween_callback(_dust.restart)
	_shaking.tween_method(func(t: float) -> void:
		var s := sin(t * TAU) * (1.0 - 0.12 * t)
		tray.position = out + Vector3(0.022 * s, 0.010 * absf(s), 0.012 * sin(t * TAU * 2.0))
		tray.rotation.z = 0.055 * s, 0.0, float(SHAKES), SHAKES * SHAKE)
	_shaking.tween_interval(0.08)
	_shaking.tween_property(tray, "position", TRAY_AT, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_shaking.parallel().tween_property(tray, "rotation:x", 0.0, 0.26).set_trans(Tween.TRANS_SINE)


func is_shaking() -> bool:
	return _shaking != null and _shaking.is_running()


func _beam_mesh(parent: Node3D, from: Vector3, to: Vector3) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = 0.0035
	c.bottom_radius = 0.0035
	c.height = 1.0
	c.radial_segments = 8
	c.cap_top = false
	c.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.name = "Laser"
	mi.mesh = c
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/beam.gdshader")
	m.set_shader_parameter("colour", Color("ff8a5a"))
	m.set_shader_parameter("strained", Color("ff8a5a"))
	m.set_shader_parameter("power", 9.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var axis := to - from
	var b := Basis.IDENTITY
	b.y = axis.normalized()
	b.x = Vector3.UP.cross(b.y).normalized()
	b.z = b.x.cross(b.y)
	mi.transform = Transform3D(Basis(b.x, axis, b.z), (from + to) / 2.0)
	parent.add_child(mi)
	return mi


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_t += delta
	var air := 1.0 if state == null else state.air
	fan.rotation.z -= FAN_SPIN * lerpf(0.25, 1.0, clampf(air * 2.0, 0.0, 1.0)) * delta
	_clean = move_toward(_clean, air, delta * 0.9)
	_show()
	_fly()
	if _laser_on():
		arms.rotation.y += LASER_SPIN * delta


func _show() -> void:
	var energy := 1.0 if state == null else state.energy
	ear.visible = state != null and "makine" in state.visits
	needle.rotation.z = deg_to_rad(lerpf(NEEDLE.x, NEEDLE.y, energy) + 1.6 * sin(_t * 2.1) + 0.8 * sin(_t * 5.3))
	air_needle.rotation.z = deg_to_rad(lerpf(NEEDLE.x, NEEDLE.y, _clean) + 1.1 * sin(_t * 1.6) + 0.5 * sin(_t * 4.7))
	_paper.albedo_color = GRIME.lerp(Color.WHITE, smoothstep(0.0, 1.0, _clean))
	var burn := (0.25 + 1.5 * energy) * (1.0 + 0.10 * sin(_t * 1.7) + 0.05 * sin(_t * 4.1))
	_crystals.emission_energy_multiplier = burn
	_crystal_light.light_energy = 0.28 * burn
	# the beacon breathes, it does not flash
	var call := 0.5 - 0.5 * cos(_t * 2.4) if calling else 0.0
	_dome.emission_energy_multiplier = 0.15 + 2.4 * call
	_dome_light.light_energy = 1.6 * call
	_show_laser()


func is_lasing() -> bool:
	return _laser_on()


func _laser_on() -> bool:
	return state != null and state.has_tool("laser") and not state.bin.is_empty() and state.tray_free() > 0


## The next rock of the bin stands on the platform while the lasers work.
func _show_laser() -> void:
	var on := _laser_on()
	for b in _beams:
		b.visible = on and fmod(_t, 3.1) < 2.5
	var shell := ""
	if on:
		for g in state.bin:
			if g["shell"] != "ani_tasi":
				shell = g["shell"]
				break
	if shell == _laser_shell:
		return
	_laser_shell = shell
	if _laser_stone != null:
		_laser_stone.queue_free()
		_laser_stone = null
	if shell != "":
		_laser_stone = HangarProps.whole_geode(shell, 0.082, 40)
		_laser_stone.position = Vector3(0, 0.652, 0)
		(room.machines["laser"] as Node3D).add_child(_laser_stone)


## A drone that flies on its own passes the windows: up out of the hatch when
## its trip begins, and home at the end with the stone it found.
func _fly() -> void:
	var on := -1.0                               # 0 far out in the belt .. 1 at the hatch
	var who := -1
	var home := false
	for i in (state.drones.size() if state != null else 0):
		if on >= 0.0 or not state.drone_away(i):
			continue
		var left := float(state.drones[i]["trip"]) - GameState.DRONE_REST
		var gone := maxf(state.trip_gone(i) - DroneStand.LIFT_TIME, 0.0)
		home = left < FLIGHT_TIME
		if minf(left, gone) < FLIGHT_TIME and gone > 0.0:
			on = 1.0 - minf(left, gone) / FLIGHT_TIME
			who = i
	drone.visible = who >= 0
	if who < 0:
		return
	var d := state.drones[who]
	var dressed := str(d["parts"])
	if dressed != _dressed:
		_dressed = dressed
		drone.fit(d["parts"])
	var shell: String = (d.get("brings", {}) as Dictionary).get("shell", "") if home else ""
	if shell != _carried:
		_carried = shell
		drone.clear_cargo()
		if shell != "":
			drone.add_cargo(HangarProps.whole_geode(shell, DroneModel.STONE, 70 + who))
	var p := _way(on)
	var ahead := (_way(on + 0.02) - p).normalized() * (1.0 if home else -1.0)
	drone.position = p + Vector3(0, 0.08 * sin(_t * 2.0), 0)
	drone.basis = Basis.looking_at(ahead.lerp(Vector3(0, 0, -1), 0.25), Vector3.UP) * Basis(Vector3.BACK, 0.10 * sin(_t * 1.3))
	drone.drive(Vector3(0.2 * sin(_t * 0.9), 0.15 * sin(_t * 1.6), -0.8))


func _way(on: float) -> Vector3:
	return FLIGHT[0].lerp(FLIGHT[1], on).lerp(FLIGHT[1].lerp(FLIGHT[2], on), on)

