extends RefCounted
## What a player's hand would do next at the bench, from the closed geode to
## the clean crystal: where the pointer goes, which button and key is down. The
## robot, the tests and the pictures turn it into real events (drive() does it
## for a viewport). It uses only what a player can see or hear: the ring of a
## tap, the ends of the crack, the rock that is still there, the dirt in sight.
##   steady 1: a practised hand; lower: it aims, holds and stops less well.

const REACTION := 0.16                    # seconds between two things it does
const BRISK := 1500.0                     # pointer, picture widths (1280) a second when it travels

var steady := 1.0
var at := Vector2(640, 360)
var down := false
var right := false
var turn := 0                             # -1 / 1: the key that turns the turntable or the crystal
var did := {}                             # counts: taps, blows, strokes ...

var _t := 0.0
var _wait := 0.4
var _heard: Array = []                    # taps on this geode: [u, how it rang]
var _step := deg_to_rad(52.0)
var _of: Node3D                           # the geode _heard belongs to
var _blow := false
var _force := 0.6
var _was := 0.0
var _off := Vector3.ZERO
var _spot := Vector3.INF
var _way := Vector3.RIGHT
var _stroke := 0.0
var _keys: Array[int] = []
var _drag := 0.0
var _turn_left := 0.0
var _turn_way := 1
var _free := 0.0                          # how loose the crystal was at best
var _idle := 0                            # strokes since then: this way it does not go on
var rng := RandomNumberGenerator.new()


## Moves the hand on by one frame. Returns {"at", "down", "turn", "tap"}: `tap`
## is a key to press and let go now (0: none).
func next(gb: GeodeBench, delta: float) -> Dictionary:
	_t += delta
	_wait = maxf(0.0, _wait - delta)
	turn = 0
	var tap := 0
	var cam := gb.get_viewport().get_camera_3d()
	if gb.fine.is_open():
		match gb.fine.stage:
			FineWork.Stage.DIG:
				tap = _dig(gb, cam, delta)
			FineWork.Stage.CLEAN:
				tap = _clean(gb, cam, delta)
			FineWork.Stage.SHOW:
				down = false
				if _wait <= 0.0:
					_wait = 0.7
					tap = KEY_E
			_:
				down = false
				_wait = 0.25
	elif gb.has_geode() and gb.state in [GeodeBench.State.IDLE, GeodeBench.State.CRACKING] and gb.shell != GeodeBench.MEMORY:
		_split(gb, cam, delta)
	else:
		down = false
	return {"at": at, "down": down, "turn": turn, "tap": tap}


func _count(what: String) -> void:
	did[what] = int(did.get(what, 0)) + 1


## The pointer travels toward `to`; true when it is there.
func _go(to: Vector2, delta: float, speed := BRISK) -> bool:
	at = at.move_toward(to, speed * delta)
	return at.distance_to(to) < 1.5


# --- splitting --------------------------------------------------------------------------------

func _split(gb: GeodeBench, cam: Camera3D, delta: float) -> void:
	var s := gb.split
	if gb.active != _of:
		_of = gb.active
		_heard.clear()
		_step = deg_to_rad(52.0)
		_spot = Vector3.INF
		_wait = 0.5
	match s.phase:
		SplitWork.Phase.SET:
			down = _blow
			return
		SplitWork.Phase.RAISE:
			var near := absf(s.power - _force) < 0.035 or (s.power - _force) * (_was - _force) < 0.0
			_was = s.power
			if near:
				down = false
				_wait = REACTION
			return
		SplitWork.Phase.DOWN, SplitWork.Phase.BACK:
			_spot = Vector3.INF
			_wait = maxf(_wait, REACTION)
			return
	down = false
	if gb.rolling or gb.is_busy() or s.is_running() or _wait > 0.0:
		return
	if gb.tools != null and (gb.tools.is_flying(gb.hammer) or gb.tools.is_flying(gb.chisel) or gb.tools.is_touch()):
		return
	if _spot == Vector3.INF:
		_spot = _choose(gb)
		_off = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * deg_to_rad(lerpf(16.0, 3.0, steady))
		_force = clampf(s.good_force() + rng.randf_range(-1, 1) * lerpf(0.30, 0.06, steady), 0.05, 1.0)
		_was = 0.0
	var dir := (_spot + _off * (1.0 if _blow else 0.3)).normalized()
	if not _turn_to(gb, cam, dir):
		return
	var sp := gb._surface(gb.active, dir)
	if _go(cam.unproject_position(gb._world(gb.active.transform * (sp[0] as Vector3))), delta) and not s.aim.is_empty():
		_count("blows" if _blow else "taps")
		down = true


## Turns the turntable until `dir` (geode space) looks at the player.
func _turn_to(gb: GeodeBench, cam: Camera3D, dir: Vector3) -> bool:
	var w := gb.active.basis * dir
	var eye := gb._from_world(cam.global_position) - gb.active.position
	var a := wrapf(atan2(w.x, w.z) - atan2(eye.x, eye.z), -PI, PI)
	if Vector2(w.x, w.z).length() < 0.35 or absf(a) < deg_to_rad(50.0):
		return true
	turn = -1 if a > 0.0 else 1
	return false


## Where to go now, and whether to listen there or to strike.
func _choose(gb: GeodeBench) -> Vector3:
	var s := gb.split
	_blow = true
	if s.started:
		if s.good_end != 0:
			return s.end_dir(s.good_end)
		var front := gb.active.basis.inverse() * Vector3.BACK
		return s.end_dir(1) if s.end_dir(1).angle_to(front) < s.end_dir(-1).angle_to(front) else s.end_dir(-1)
	var kind: String = GeodeBench.shell_data(gb.shell)["sweet"]
	if gb.active.has_meta("found") or kind in ["vein_knot", "wandering", "frost"]:
		return gb.sweet_dir()
	_blow = false
	var place := func(u: float) -> Vector3: return GeodeBench.vein_point(u) if kind == "on_vein" else Vector3(cos(u), 0.0, sin(u))
	if not _heard.is_empty():
		_heard[-1][1] = s.heard
	var best: Array = []
	for h: Array in _heard:
		if best.is_empty() or h[1] > best[1]:
			best = h
	var fresh := func(to: float, apart: float) -> bool:           # not underneath, not heard yet
		return (place.call(to) as Vector3).y > -0.25 and not _heard.any(func(h: Array) -> bool: return absf(wrapf(float(h[0]) - to, -PI, PI)) < apart)
	var u := 0.0
	if best.is_empty():
		var front := gb.active.basis.inverse() * Vector3.BACK
		u = atan2(front.z, front.x) if kind != "on_vein" else 0.0
	elif best[1] <= 0.01:
		u = float(_heard[-1][0]) + deg_to_rad(74.0)
		for i in 24:
			if fresh.call(u, deg_to_rad(24.0)):
				break
			u += deg_to_rad(20.0)
	else:
		u = INF
		while u == INF:
			for side: float in [1.0, -1.0]:
				var to := float(best[0]) + side * _step
				if u == INF and fresh.call(to, _step * 0.45):
					u = to
			if u == INF:
				_step *= 0.5
			if _step < 0.01:                                       # it was wrong somewhere: once more
				_heard.clear()
				_step = deg_to_rad(52.0)
				u = float(best[0]) + rng.randf_range(-0.3, 0.3)
	_heard.append([u, 0.0])
	return place.call(u)


# --- digging ------------------------------------------------------------------------------------

func _dig(gb: GeodeBench, cam: Camera3D, delta: float) -> int:
	var f := gb.fine
	var place := f.half_place()
	if f.is_pulling():
		down = true
		_go(at + Vector2(0, -400), delta, 420.0)
		return 0
	if f.freedom() < 0.05:
		_free = 0.0
		_idle = 0
	if f.freedom() >= lerpf(0.72, FineWork.EASY + 0.03, steady) or _idle > 14 and f.freedom() >= FineWork.LOOSE + 0.02:
		if f.held != "tongs":
			down = false
			if _wait <= 0.0:
				_wait = 0.4
				return KEY_4
			return 0
		var grip: Vector3 = f._grip["at"]
		if f.is_flying("tongs"):
			down = false
			_go(cam.unproject_position(gb._world(place * grip)), delta)
			return 0
		down = _go(cam.unproject_position(gb._world(place * grip)), delta) and _wait <= 0.0
		return 0
	var best := "airpen" if gb.shell == "demir_murdum" and "airpen" in f.owned else "scraper"
	if f.held != best or f.is_flying(best):
		down = false
		if f.held != best and _wait <= 0.0:
			_wait = 0.4
			return KEY_3 if best == "airpen" else KEY_1
		return 0
	if _wait > 0.0:
		return 0
	_stroke -= delta
	if _stroke <= 0.0 or _spot == Vector3.INF:
		_idle = 0 if f.freedom() > _free + 0.01 else _idle + 1
		_free = maxf(_free, f.freedom())
		_spot = _next_rock(f.fill)
		_stroke = 0.55
		_count("strokes")
	var p := _spot + _way * 0.0085 * sin(_t * 7.5) + _off * lerpf(0.05, 0.01, steady)
	p.y = f.fill.skin_at(p.x, p.z)
	down = _go(cam.unproject_position(gb._world(place * p)), delta) or down
	return 0


## Where the rock still holds the crystal most: a place beside it, and the way
## along its side.
func _next_rock(fill: RockFill) -> Vector3:
	var free := fill.sectors()
	var worst := 0
	for s in free.size():
		if free[s] < free[worst] - 0.02 or absf(free[s] - free[worst]) <= 0.02 and rng.randf() < 0.3:
			worst = s
	var sum := Vector3.ZERO
	var n := 0
	var mid := Vector3.ZERO
	for q in fill._ring.size():
		var k := fill._ring[q]
		var p := Vector3(((k % RockFill.N + 0.5) / RockFill.N - 0.5) * fill.side, 0, ((k / RockFill.N + 0.5) / RockFill.N - 0.5) * fill.side)
		mid += p / fill._ring.size()
		if fill._ring_sector[q] == worst and fill.field[k * 2] > maxf(fill.goal, fill.ground[k]) + 0.0008:
			sum += p
			n += 1
	var there := sum / maxi(1, n)
	var out := (there - mid).normalized()
	_way = Vector3(-out.z, 0, out.x)
	# the eye keeps the blade off the crystal where it shows
	var at_rest := there + out * lerpf(0.0005, 0.0020, steady)
	if _idle > 6:                          # it scrapes past it: from elsewhere, closer by
		return there + out * rng.randf_range(-0.001, 0.002) + _way * rng.randf_range(-0.004, 0.004)
	for i in 8:
		var seen := 0
		for k in range(-4, 5):
			var p := at_rest + _way * 0.0021 * k
			if fill.is_bare(p):
				seen += 1
		if seen == 0 or rng.randf() > steady:
			break
		at_rest += out * 0.0012
	return at_rest


# --- cleaning -------------------------------------------------------------------------------------

func _clean(gb: GeodeBench, cam: Camera3D, delta: float) -> int:
	var f := gb.fine
	if f.held != "toothbrush" or f.is_flying("toothbrush"):
		down = false
		return 0
	if f.dirt.wet < 0.1 and f.dirt.left() > 0.12 and _wait <= 0.0:
		down = false
		_wait = 0.6
		_count("sprays")
		return KEY_SPACE
	if _turn_left > 0.0:
		_turn_left -= delta
		turn = _turn_way
		down = false
		_spot = Vector3.INF
		return 0
	var m := f._model_place(f.stone.transform)
	_stroke -= delta
	if _stroke <= 0.0 or _spot == Vector3.INF:
		_stroke = 0.22
		_spot = f.dirt.worst(m.affine_inverse() * gb._from_world(cam.global_position))
		_count("rubs")
		if _spot == Vector3.INF:
			_turn_left = 0.45
			return 0
	var p := cam.unproject_position(gb._world(m * _spot)) + Vector2(cos(_t * 21.0), sin(_t * 17.0)) * 7.0
	down = _go(p, delta, 900.0) or down
	return 0


# --- as real events ----------------------------------------------------------------------------------

var _sent := {"down": false, "turn": 0}


## One frame of the hand as events for `vp` (coordinates of its picture).
func drive(vp: Viewport, gb: GeodeBench, delta: float) -> void:
	var before := at
	var a := next(gb, delta)
	if at != before:
		var e := InputEventMouseMotion.new()
		e.position = at
		e.global_position = at
		e.relative = at - before
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if _sent["down"] else 0
		vp.push_input(e, true)
	if a["down"] != _sent["down"]:
		_sent["down"] = a["down"]
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = a["down"]
		e.position = at
		e.global_position = at
		vp.push_input(e, true)
	if a["turn"] != _sent["turn"]:
		for way: Array in [[-1, "move_left"], [1, "move_right"]]:
			if a["turn"] == way[0]:
				Input.action_press(way[1])
			elif _sent["turn"] == way[0]:
				Input.action_release(way[1])
		_sent["turn"] = a["turn"]
	if a["tap"] != 0:
		for pressed: bool in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = a["tap"]
			e.keycode = a["tap"]
			e.pressed = pressed
			vp.push_input(e, true)


## Lets go of everything.
func rest(vp: Viewport) -> void:
	if _sent["down"]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = false
		e.position = at
		vp.push_input(e, true)
	for action: String in ["move_left", "move_right"]:
		Input.action_release(action)
	_sent = {"down": false, "turn": 0}
