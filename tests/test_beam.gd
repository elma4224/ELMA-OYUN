extends RefCounted
## The tractor beam at the window (scripts/station/beam_station.gd) and what
## moves in the hangar by itself (room_life.gd).

const ROOM := "res://scenes/workshop_room.tscn"
const STEP := 1.0 / 60.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _room() -> WorkshopRoom:
	var state := GameState.new()
	state.character = "kaan"
	var r := (load(ROOM) as PackedScene).instantiate() as WorkshopRoom
	r.state = state
	_tree().root.add_child(r)
	return r


## Sits down at the beam with only the given stone outside.
func _sit(r: WorkshopRoom, at := Vector3(-4.32, 1.6, -8.4), shell := "standart_gri", grams := 80, memory := "") -> Dictionary:
	r.beam.set_process(false)
	r.beam.enter()
	for i in 60:
		r.beam.step(STEP)
	for s in r.beam.stones.duplicate():
		r.beam._remove(s)
	r.beam._next = 99.0
	var s := r.beam.add_stone_at({"shell": shell, "dusty": false, "grams": grams, "memory": memory}, at)
	s["vel"] = Vector3.ZERO
	return s


func _aim_at(b: BeamStation, s: Dictionary) -> void:
	b.aim = ((s["pos"] as Vector3) - (BeamStation.VIEW[0] as Vector3)).normalized()


## A careful player: follows the stone and lets go when the ring turns red.
func _careful(b: BeamStation, s: Dictionary, seconds: float, done: Callable) -> bool:
	for i in int(seconds / STEP):
		_aim_at(b, s)
		if b.strain > 0.72:
			b.hold(false)
		elif b.strain < 0.25 and not b.pulling:
			b.hold(true)
		b.step(STEP)
		if done.call():
			return true
	return false


func test_sitting_down_and_standing_up() -> bool:
	var r := _room()
	await _tree().process_frame
	var before := r.camera.transform
	r.beam.set_process(false)
	r.beam.enter()
	var ok := _check(r.player.busy and r.beam.is_open() and r.beam.hud != null, "sitting down should hold the player")
	for i in 60:
		r.beam.step(STEP)
	ok = _check(r.beam.mode == BeamStation.Mode.ON and r.camera.transform.is_equal_approx(BeamStation.view_transform()), "the camera did not reach the window") and ok
	ok = _check(r.beam.stones.size() >= 3, "nothing drifts outside") and ok
	var told := [false]
	r.beam.closed.connect(func() -> void: told[0] = true)
	r.beam.leave()
	for i in 60:
		r.beam.step(STEP)
	ok = _check(told[0] and not r.player.busy and not r.beam.is_open() and r.beam.stones.is_empty(), "standing up left something behind") and ok
	ok = _check(r.camera.transform.origin.distance_to(before.origin) < 0.02, "the camera did not come back") and ok
	r.queue_free()
	return ok


func test_a_careful_pull_brings_the_stone_in() -> bool:
	var r := _room()
	await _tree().process_frame
	var ok := true
	for shell in ["standart_gri", "demir_murdum", "buz_kabuk"]:
		var s := _sit(r, Vector3(-4.0, 1.9, -8.6), shell, 110)
		var had: int = r.state.stats["caught"]
		var got: Array = []
		var take := func(info: Dictionary) -> void: got.append(info)
		r.beam.stone_caught.connect(take)
		var done := _careful(r.beam, s, 14.0, func() -> bool: return not got.is_empty())
		ok = _check(done and int(r.state.stats["caught"]) == had + 1 and got[0]["shell"] == shell, "a careful pull lost the %s" % shell) and ok
		r.beam.stone_caught.disconnect(take)
		r.beam.hold(false)
		r.beam.leave()
		for i in 60:
			r.beam.step(STEP)
	r.queue_free()
	return ok


func test_haste_snaps_the_beam_and_looking_away_loses_the_stone() -> bool:
	var r := _room()
	await _tree().process_frame
	var why: Array = []
	r.beam.stone_lost.connect(func(w: String) -> void: why.append(w))
	var s := _sit(r, Vector3(-4.6, 1.8, -9.0), "demir_murdum", 160)
	r.beam.hold(true)
	for i in 600:
		_aim_at(r.beam, s)
		r.beam.step(STEP)
		if not why.is_empty():
			break
	var ok := _check(why == ["snap"] and r.beam.held.is_empty() and int(r.state.stats["caught"]) == 0, "pulling without a pause should snap the beam: %s" % [why])
	r.beam.hold(true)
	ok = _check(not r.beam.pulling, "the beam needs a moment after it snapped") and ok
	for i in 120:
		r.beam.step(STEP)
	why.clear()
	s["pos"] = Vector3(-4.5, 1.7, -8.6)
	s["vel"] = Vector3.ZERO
	_aim_at(r.beam, s)
	r.beam.hold(true)
	for i in 60:
		r.beam.step(STEP)
	ok = _check(r.beam.held == s, "the beam did not take the stone in the ring") and ok
	r.beam.hold(false)
	r.beam.aim = (Vector3(-2.0, 3.0, -8.0) - (BeamStation.VIEW[0] as Vector3)).normalized()
	for i in 90:
		r.beam.step(STEP)
		s["pos"] = Vector3(-4.5, 1.7, -8.0)
	ok = _check(why == ["slip"], "a stone outside the ring should slip away: %s" % [why]) and ok
	r.queue_free()
	return ok


func test_a_full_bin_and_a_stone_too_far_away() -> bool:
	var r := _room()
	await _tree().process_frame
	var s := _sit(r, Vector3(-4.32, 1.7, -8.2))
	while r.state.bin.size() < r.state.bin_size():
		r.state.add_geode({"shell": "standart_gri", "dusty": false, "grams": 80, "memory": ""})
	_aim_at(r.beam, s)
	r.beam.step(STEP)
	r.beam.hold(true)
	var ok := _check(not r.beam.pulling, "a full bin should stop the beam")
	r.state.bin.clear()
	s["pos"] = Vector3(-4.32, 1.8, -3.42 - r.beam.reach() - 1.0)
	_aim_at(r.beam, s)
	r.beam.hold(true)
	for i in 90:
		r.beam.step(STEP)
	ok = _check(r.beam.held.is_empty(), "the beam reaches too far") and ok
	r.beam.hold(false)
	var narrow := r.beam.ring_angle()
	r.state.flags["strong_beam"] = true
	ok = _check(r.beam.ring_angle() > narrow, "the strong beam should open the ring") and ok
	r.queue_free()
	return ok


func test_the_hangar_moves_by_itself() -> bool:
	var r := _room()
	await _tree().process_frame
	r.life.set_process(false)
	var spin := r.life.fan.rotation.z
	r.life.step(0.2)
	var ok := _check(r.life.fan.rotation.z != spin, "the wall fan stands still")
	var full := r.life.needle.rotation.z
	r.state.energy = 0.1
	r.life.step(0.01)
	ok = _check(r.life.needle.rotation.z > full + 1.0, "the needle does not follow the energy") and ok
	# the filter: its dial and its paper tell how it is, "E" shakes the tray
	r.life._clean = 1.0
	r.life.step(0.01)
	var fresh := r.life.air_needle.rotation.z
	r.state.air = 0.1
	for i in 30:
		r.life.step(0.1)
	ok = _check(r.life.air_needle.rotation.z > fresh + 1.0, "the filter's needle does not follow the air") and ok
	ok = _check(r.life._paper.albedo_color.v < 0.7, "a clogged filter looks clean") and ok
	r.life.shake_filter()
	r.life._shaking.custom_step(0.6)
	ok = _check(r.life.tray.position.z > RoomLife.TRAY_AT.z + 0.15, "the filter's tray does not come out") and ok
	r.life._shaking.custom_step(3.0)
	ok = _check(not r.life.is_shaking() and r.life.tray.position.distance_to(RoomLife.TRAY_AT) < 0.001 and is_zero_approx(r.life.tray.rotation.x), "the tray does not go back in") and ok
	r.state.air = 1.0
	ok = _check(not r.life.drone.visible, "a drone flies before one was built") and ok
	r.life.calling = true
	r.life._t = 0.0
	r.life.step(PI / 2.4)
	ok = _check(r.life._dome_light.light_energy > 1.0, "the beacon does not call") and ok
	r.life.calling = false
	r.life.step(0.01)
	ok = _check(r.life._dome_light.light_energy < 0.01, "the beacon does not stop") and ok
	# the laser platform shows itself when it is bought, and takes a rock from the bin
	ok = _check(not (r.machines["laser"] as Node3D).visible, "the laser stands there before it was bought") and ok
	for i in 6:                                # the bench takes some for itself
		r.state.add_geode({"shell": "kumtasi_kehribar", "dusty": false, "grams": 90, "memory": ""})
	r.state.give_tool("laser")
	r.life.step(0.01)
	ok = _check((r.machines["laser"] as Node3D).visible and r.life._laser_stone != null, "the laser does not work") and ok
	r.queue_free()
	return ok
