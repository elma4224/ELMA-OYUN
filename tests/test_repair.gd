extends RefCounted
## The drones' repair stand (scripts/station/drone_work.gd) and its hand book:
## every fault and every part is worked through with the pointer, on the real
## model. Headless.

const STEP := 1.0 / 40.0
const Hand := preload("res://tools/balance/repair_hand.gd")
const Gap := preload("res://tools/balance/hand_gap.gd")

var _deep := {"deep": -INF, "what": ""}          # the worst moment of the two hands so far


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _room(state: GameState) -> WorkshopRoom:
	_tree().root.size = Vector2i(1280, 720)
	var r := (load("res://scenes/workshop_room.tscn") as PackedScene).instantiate() as WorkshopRoom
	r.state = state
	_tree().root.add_child(r)
	r.work.set_process(false)
	return r


## No work at the stand puts one hand into the other.
func _hands_apart() -> bool:
	return _check(_deep["deep"] < 0.002, "the hands are %.0f mm in each other: %s" % [float(_deep["deep"]) * 1000.0, _deep["what"]])


func _away(r: WorkshopRoom) -> void:
	r.free()
	_tree().root.size = Vector2i(64, 64)


func _tick(w: DroneWork) -> void:
	if w.stand != null:
		w.stand.step(STEP)
		if w.model != null:
			w.model.step(STEP)
	w.step(STEP)
	w.room.hands.step(STEP)
	if w.open:
		var h := w.room.hands
		var o := Gap.overlap(Gap.shapes(h.right), Gap.shapes(h.left))
		if o["deep"] > _deep["deep"]:
			_deep = {"deep": o["deep"], "what": "%s at step %d of %s, right %s, left %s" % [o["what"], w.at_step, w.job, h.right.position, h.left.position]}


## Works like a player until the job is over.
func _play(w: DroneWork, seconds := 60.0, until := Callable()) -> bool:
	var hand := Hand.new()
	for i in int(seconds / STEP):
		var a := hand.next(w, STEP)
		if a.has("tool"):
			w.pick(a["tool"])
		w.move_to(a["at"], a["at"] - w.mouse)
		if a["down"] and not w.pressing:
			w.press()
		elif not a["down"] and w.pressing:
			w.release()
		_tick(w)
		if w.over or until.is_valid() and until.call():
			return true
	return false


func _rest(w: DroneWork, seconds: float) -> void:
	for i in int(seconds / STEP):
		_tick(w)


## Where every piece of a drone is, seen from its hull.
func _places(m: DroneModel) -> Dictionary:
	var out := {}
	for id: String in m.pieces:
		if id.contains("Lamp"):
			continue
		out[id] = [(m.pieces[id] as Node3D).transform, (m.pieces[id] as Node3D).visible]
	return out


func _same(a: Dictionary, b: Dictionary, but := []) -> String:
	for id: String in a:
		if id in but:
			continue
		if (a[id][0] as Transform3D).origin.distance_to((b[id][0] as Transform3D).origin) > 0.0005 or a[id][1] != b[id][1]:
			return id
	return ""


func test_the_book_knows_only_what_there_is() -> bool:
	var m := DroneModel.new()
	m.build()
	var ok := true
	var jobs := RepairData.JOBS.keys()
	for id: String in DroneData.FAULTS.keys() + DroneData.PARTS.keys():
		ok = _check(id in jobs, "no page about %s" % id) and ok
	jobs.append("kit")
	for job: String in jobs:
		var steps := RepairData.steps(job, DroneData.KIT)
		ok = _check(not steps.is_empty() and RepairData.title(job) != "", "%s has no steps" % job) and ok
		for s: Dictionary in steps:
			ok = _check(DroneWork.VIEWS.has(RepairData.view(job, s)) and RepairData.HOW.has(s["do"]) and String(s["text"]).ends_with("."), "a step of %s: %s" % [job, s]) and ok
			ok = _check(not s.has("tool") or s["tool"] in RepairData.TOOLS and DroneStand.TOOLS.has(s["tool"]), "%s needs a tool nobody has" % job) and ok
			for id: String in s["what"]:
				ok = _check(m.pieces.has(id) or m.joints.has(id) or id in ["Link", "Screen"], "%s is about %s" % [job, id]) and ok
	m.free()
	return ok


func test_every_fault_is_mended_by_hand() -> bool:
	var state := GameState.new(7)
	var r := _room(state)
	var w := r.work
	var ok := true
	var whole := _places(r.flight.stand.model)
	var n := 0
	for kind: String in DroneData.FAULTS:
		state.break_drone(0, kind)
		ok = _check(w.begin(0) and r.player.busy and w.book != null, "%s: the book does not open" % kind) and ok
		if n == 0:
			ok = _check(w.job == kind, "the first time the book opens at %s" % w.job) and ok
		else:
			ok = _check(w.job == "", "the player should look the page up") and ok
			w.start(kind)
		var good := _play(w)
		ok = _check(good, "%s: stuck at step %d (%s), aim %s, tool %s" % [kind, w.at_step, w.now(), w.aim, w.tool]) and ok
		n += 1
		ok = _check(state.drones[0]["fault"] == "" and int(state.stats["mended"]) == n, "%s is not mended" % kind) and ok
		_rest(w, 1.5)
		var off := _same(whole, _places(w.model))
		ok = _check(off == "", "%s: %s is not where it was" % [kind, off]) and ok
		w.leave()
		_rest(w, 1.0)
		ok = _check(not w.open and not r.player.busy and w.book == null and r.camera.global_position.distance_to(r.player.eye_transform().origin) < 0.02, "%s: the player does not get up" % kind) and ok
	ok = _hands_apart() and ok
	_away(r)
	return ok


func test_every_part_is_mounted_by_hand() -> bool:
	var state := GameState.new(8)
	var r := _room(state)
	var w := r.work
	var ok := true
	for id: String in DroneData.SHELF:
		state.parts.append(id)
		state.drones_changed.emit()
		ok = _check(w.begin(0), "%s: the book does not open" % id) and ok
		w.start(id)
		ok = _check(_play(w, 90.0), "%s: stuck at step %d (%s), aim %s, amount %s, where %s" % [id, w.at_step, w.now(), w.aim, w.amount, w._where]) and ok
		ok = _check(id in state.drones[0]["parts"] and not id in state.parts, "%s is not on the drone" % id) and ok
		_rest(w, 1.0)
		w.leave()
		_rest(w, 1.0)
		var fresh := DroneModel.new()
		fresh.build(state.drones[0]["parts"])
		var off := _same(_places(fresh), _places(r.flight.stand.model))
		ok = _check(off == "", "after %s: %s is not where it belongs" % [id, off]) and ok
		fresh.free()
	ok = _check(state.drones[0]["auto"], "with the pilot loaded it flies on its own") and ok
	for kind: String in DroneData.FAULTS:                       # and with everything on it, all of it can still break
		state.break_drone(0, kind)
		w.begin(0)
		w.start(kind)
		ok = _check(_play(w), "%s with all parts: stuck at step %d (%s)" % [kind, w.at_step, w.now()]) and ok
		w.leave()
		_rest(w, 1.0)
	ok = _hands_apart() and ok
	_away(r)
	return ok


func test_a_new_drone_is_built_piece_by_piece() -> bool:
	var state := GameState.new(9)
	state.drones[0]["missing"] = DroneData.KIT.duplicate()
	var r := _room(state)
	var w := r.work
	var ok := _check(w.begin(0) and w.job == "kit" and w.steps.size() == DroneData.KIT.size(), "the box is not opened: %s" % w.job)
	ok = _check(_play(w, 60.0, func() -> bool: return w.at_step == 3), "stuck at piece %d" % w.at_step) and ok
	w.leave()
	_rest(w, 1.0)
	ok = _check((state.drones[0]["missing"] as Array).size() == DroneData.KIT.size() - 3, "three pieces were on") and ok
	ok = _check(w.begin(0) and w.steps.size() == DroneData.KIT.size() - 3, "it goes on where it was left") and ok
	ok = _check(_play(w, 90.0), "stuck at piece %d of the rest" % w.at_step) and ok
	ok = _check(state.drone_whole(0), "the new drone is not whole") and ok
	ok = _hands_apart() and ok
	_away(r)
	return ok


func test_half_a_job_is_put_back() -> bool:
	var state := GameState.new(10)
	var r := _room(state)
	var w := r.work
	var ok := true
	for kind: String in ["cell", "cable", "jet"]:
		state.break_drone(0, kind)
		state.stats["mended"] = 1
		var before := _places(r.flight.stand.model)
		w.begin(0)
		w.start(kind)
		var last := w.steps.size() - 1
		ok = _check(_play(w, 60.0, func() -> bool: return w.at_step == last), "%s: stuck at step %d" % [kind, w.at_step]) and ok
		w.leave()
		_rest(w, 1.0)
		ok = _check(state.drones[0]["fault"] == kind and int(state.stats["mended"]) == 1, "%s was not finished" % kind) and ok
		var off := _same(before, _places(r.flight.stand.model))
		ok = _check(off == "", "%s: %s stayed off" % [kind, off]) and ok
		state.drones[0]["fault"] = ""
	_away(r)
	return ok


func test_the_wrong_tool_the_wrong_page_the_wrong_colour() -> bool:
	var state := GameState.new(11)
	var r := _room(state)
	var w := r.work
	state.break_drone(0, "cable")
	w.begin(0)
	var ok := _check(w.job == "cable", "opened at %s" % w.job)
	w.start("jet")
	_rest(w, 2.0)
	ok = _check(w.healthy and w.targets().is_empty(), "there is nothing to do on the wrong page") and ok
	w.start("cable")
	_rest(w, 2.0)
	var t: Dictionary = w.targets()[0]
	w.pick("brush")
	w.move_to(r.camera.unproject_position(t["at"]))
	_rest(w, 0.2)
	w.press()
	_rest(w, 1.0)
	w.release()
	ok = _check(w.done.is_empty() and w.book._said.visible, "a brush turns no screw") and ok
	ok = _check(_play(w, 60.0, func() -> bool: return w.now().get("do", "") == "plug"), "stuck at %s" % w.now()) and ok
	_rest(w, 2.0)
	w.move_to(r.camera.unproject_position(w._target_now("PlugOrange")["at"]))
	_rest(w, 0.1)
	w.press()
	w.release()
	_rest(w, 0.3)
	ok = _check(w.plug == "PlugOrange", "the plug is not in the hand: %s" % w.plug) and ok
	w.move_to(r.camera.unproject_position(w._target_now("PlugAmber")["at"]), Vector2(60, 0))
	_rest(w, 0.3)
	w.press()
	w.release()
	_rest(w, 0.4)
	ok = _check(w.done.is_empty() and w.plug == "PlugOrange", "an orange plug fits no yellow socket") and ok
	ok = _check(_play(w), "after a mistake it goes on") and ok
	_away(r)
	return ok
