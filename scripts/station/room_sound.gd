class_name RoomSound
extends Node3D
## What the hangar sounds like when nobody does anything: the ventilation, now
## and then the hull settling somewhere far off, the power unit, a drone going
## by, the laser at work, and the player's own steps on the deck.

const DIR := "res://assets/audio/room/%s.ogg"
const CREAKS := 6
const STEPS := 5
const CREAK_GAP := Vector2(24, 70)
## Where the hull may speak from: outside the walls, above and below.
const FAR := [Vector3(-11, 5, 2), Vector3(12, 4, 3), Vector3(0, 9, -3), Vector3(-6, -3, 9), Vector3(9, 2, -9), Vector3(-10, 1, -8)]

var room: WorkshopRoom
var state: GameState
var _hum: AudioStreamPlayer
var _creak: AudioStreamPlayer3D
var _step: AudioStreamPlayer
var _laser: AudioStreamPlayer3D
var _drone: AudioStreamPlayer3D
var _wait := 18.0
var _last_step := 0
var _landed := -1000                      # when a jump last ended (ms)
var _air := 1.0


func setup(p_room: WorkshopRoom, p_state: GameState) -> void:
	room = p_room
	state = p_state
	name = "Sound"
	_hum = AudioStreamPlayer.new()
	_hum.name = "Hum"
	_hum.bus = _bus("Ortam")
	_hum.stream = looped("hum")
	_hum.volume_db = -13.0
	add_child(_hum)
	_creak = _spot("Creak", null, -9.0, 14.0)
	_step = AudioStreamPlayer.new()
	_step.name = "Step"
	_step.bus = _bus("Efekt")
	_step.volume_db = -17.0
	add_child(_step)
	_laser = _spot("Laser", looped("laser"), -80.0, 2.2)
	_laser.position = WorkshopRoom.LASER_AT + Vector3(0, 0.8, 0)
	_drone = _spot("DroneSound", looped("drone"), -80.0, 3.0)
	room.player.body.stepped.connect(func(_foot: String, hard: float) -> void:
		if room.player.mode == WorkshopPlayer.WALK and not room.player.away:
			foot(hard))


func _bus(n: String) -> StringName:
	return StringName(n) if AudioServer.get_bus_index(n) >= 0 else &"Master"


static func looped(n: String) -> AudioStream:
	if not ResourceLoader.exists(DIR % n):
		return null
	var s := load(DIR % n) as AudioStreamOggVorbis
	s.loop = true
	return s


func _spot(n: String, s: AudioStream, db: float, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = n
	p.stream = s
	p.volume_db = db
	p.unit_size = unit
	p.bus = _bus("Ortam")
	p.attenuation_filter_db = -10.0
	add_child(p)
	return p


func _ready() -> void:
	if DisplayServer.get_name() != "headless" and _hum.stream != null:
		_hum.play(randf() * 20.0)


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if state != null:
		_air = lerpf(_air, state.air, 1.0 - exp(-delta * 0.6))
	# tired filters are heard before they are read: the fan slows and drones
	_hum.pitch_scale = lerpf(0.72, 1.0, clampf(_air * 2.0, 0.0, 1.0))
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(CREAK_GAP.x, CREAK_GAP.y)
		_groan()
	_follow(_laser, room.life != null and room.life.is_lasing(), -10.0, delta)
	if room.life != null and room.life.drone != null:
		_drone.position = room.life.drone.position
		_follow(_drone, room.life.drone.visible, -13.0, delta)


func _groan() -> void:
	var path := DIR % ("creak_%d" % randi_range(1, CREAKS))
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	_creak.stream = load(path)
	_creak.position = FAR[randi() % FAR.size()]
	_creak.pitch_scale = randf_range(0.82, 1.12)
	_creak.volume_db = randf_range(-17.0, -9.0)
	_creak.play()


## A boot comes down on the deck (1: a full step, more: out of a jump), never the
## same sample twice running.
func foot(hard := 1.0) -> void:
	if hard > 1.0 and Time.get_ticks_msec() - _landed < 90:                 # both boots at once are one thud
		return
	if hard > 1.0:
		_landed = Time.get_ticks_msec()
	var n := (_last_step + randi_range(1, STEPS - 1)) % STEPS
	_last_step = n
	var path := DIR % ("step_%d" % (n + 1))
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	_step.stream = load(path)
	_step.pitch_scale = randf_range(0.84, 0.95) * lerpf(1.0, 0.80, clampf(hard - 1.0, 0.0, 1.0))            # heavy boots
	_step.volume_db = randf_range(-19.0, -16.0) + linear_to_db(clampf(hard, 0.2, 2.0))
	_step.play()


func _follow(p: AudioStreamPlayer3D, on: bool, db: float, delta: float) -> void:
	if p.stream == null or DisplayServer.get_name() == "headless":
		return
	if on and not p.playing:
		p.volume_db = -50.0
		p.play()
	p.volume_db = move_toward(p.volume_db, db if on else -52.0, delta * 60.0)
	if not on and p.playing and p.volume_db <= -51.0:
		p.stop()
