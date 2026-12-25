extends SceneTree
## Plays the real game with nothing but key presses and mouse movements, the way
## somebody at the keyboard would: walks to a thing, looks at it, presses E,
## clicks what stands on the page. It finds what the rule tests cannot see: a
## place nobody can reach, a button under another one, a page that does not
## close, a stone that cannot be hit.
##
##   godot --headless --fixed-fps 30 --path . -s res://tools/balance/robot.gd -- [minutes] [new|late|visits|monkey] [seed]
##     new     from the cover: menu, choosing the look, first rocks
##     late    from the middle of a game: every tool, five rooms
##     visits  every scene of the story one after the other, small talk, an ending
##     monkey  opens pages and presses whatever is there, at random
##     a .json file: goes on from that save
## With ROBOT_SAVES=<folder> the game is written there every ten minutes, so a
## long run can be taken up again from any point.
##
## Every line starts with the game's own clock. FAIL lines are what to look at;
## the last line counts them. Script errors are fails too, one for each place.

const STEP := 0.24                     # walking grid, metres
const LOOK := 90.0                     # mouse pixels a frame when turning
const TOOL_KEYS := {"hammer": 1, "mallet": 2, "wedge": 3, "probe": 4, "brush": 5, "drill": 6, "heat_gun": 7, "fork": 8}

var g: GameRoot
var rng := RandomNumberGenerator.new()
var fails := 0
var mouse := Vector2(640, 360)
var did := {}                          # what was done how often
var until := 0.0
var _touched := {}                     # presents it has picked up
var _sat := 0                           # times at the bench since anything else was done
var _hand := BenchHand.new()             # splits, digs and cleans
var errors := Errors.new()


## The engine only prints a script error and goes on; this one keeps count.
class Errors extends Logger:
	var places := {}                   # "file:line  what" -> how often
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		if kind != ERROR_TYPE_SCRIPT:
			return
		_lock.lock()
		var k := "%s:%d  %s" % [file, line, rationale if rationale != "" else code]
		places[k] = int(places.get(k, 0)) + 1
		_lock.unlock()

	func many() -> bool:
		return places.values().any(func(n: int) -> bool: return n > 500)


const RepairHand := preload("res://tools/balance/repair_hand.gd")
const BenchHand := preload("res://tools/balance/bench_hand.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(errors)
	var a := OS.get_cmdline_user_args()
	until = (float(a[0]) if a.size() > 0 else 12.0) * 60.0
	var how: String = a[1] if a.size() > 1 else "new"
	var s := int(a[2]) if a.size() > 2 else 1
	seed(s)
	rng.seed = s
	SaveStore.folder = "user://robot_%d" % OS.get_process_id()
	GameSettings.file = "user://robot_%d.cfg" % OS.get_process_id()
	g = (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameRoot
	root.add_child(g)
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	await frames(5)
	if root.get_visible_rect().size != Vector2(1280, 720):
		say("the picture is %s" % root.get_visible_rect().size)
	if how == "new":
		await _from_the_cover()
	elif how.ends_with(".json"):
		g.start(GameState.from_dict(JSON.parse_string(FileAccess.get_file_as_string(how))))
		until += g.state.play_time
		await frames(20)
	else:
		g.start(_late(s))
		until += g.state.play_time
		await frames(20)
	if how == "visits":
		await _all_visits(s)
	elif how == "monkey":
		await _monkey()
	else:
		await _play()
		if not g.in_menu:
			await _pages()
			await _save_and_load()
	say("money %d, stones %d, tools %s, rooms %s, story %s" % [g.state.money, g.state.stones.size(), g.state.tools, g.state.rooms.values(), g.state.story_done])
	say("did %s" % [did])
	for k: String in errors.places:
		fail("script error, %d times: %s" % [errors.places[k], k])
	print("ROBOT %s: %d fails" % [how, fails])
	for f in SaveStore.SLOTS:
		SaveStore.erase(f)
	for left: String in [SaveStore.folder, GameSettings.file]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(left))
	OS.kill(OS.get_process_id())


func _play() -> void:
	var stuck := 0
	var saves := OS.get_environment("ROBOT_SAVES")
	var next_save := g.state.play_time + 600.0
	while g.state != null and g.state.ending == "" and g.state.play_time < until and stuck < 6 and not errors.many():
		var t := g.state.play_time
		if saves != "" and t >= next_save:
			next_save = t + 600.0
			var f := FileAccess.open(saves.path_join("m%04d.json" % int(t / 60.0)), FileAccess.WRITE)
			f.store_string(JSON.stringify(g.state.to_dict()))
			f.close()
		var busy_with := await _turn()
		if busy_with == "ending":
			did["ending"] = 1
			await _decide("kal" if rng.seed % 2 == 1 else "git")
			return
		if busy_with == "":
			stuck += 1
			await frames(60)
		else:
			stuck = 0
			did[busy_with] = int(did.get(busy_with, 0)) + 1
		if g.state.play_time - t > 400.0:
			fail("%s took %d seconds" % [busy_with, g.state.play_time - t])
	if stuck >= 6:
		fail("nothing left to do: bin %s, bench %s, tray free %d" % [g.state.bin, g.state.on_bench, g.state.tray_free()])


## Every scene of the story, small talk with each of them, then the gate.
func _all_visits(s: int) -> void:
	var st := g.state
	for id: String in VisitData.SCENES:
		if id == "kapi":
			continue
		st.caller = "story:" + id
		if await _visit() == "":
			return
	for who: String in ["zib", "zub", "zab"]:
		for lv in 5:
			st.trust[who] = GameState.TRUST_STEPS[lv] if lv < GameState.TRUST_STEPS.size() else 99
			st.caller = "talk:" + who
			if await _visit() == "":
				return
	st.story_done.assign(StoryData.STEPS.map(func(x: Dictionary) -> String: return x["id"]).filter(func(x: String) -> bool: return x != "karar"))
	for id: String in MemoryData.ORDER:
		st.memories[id] = "open"
	st.flags["gate"] = true
	st.caller = "story:kapi"
	if await _visit() != "ending":
		fail("the gate does not lead to the ending")
		return
	await _decide("kal" if s % 2 == 1 else "git")


## The last choice and its pages; then either the cover or the workshop again.
func _decide(how: String) -> void:
	var st := g.state
	await push(button(how), how)
	for i in 8:
		if button("Next") == null:
			break
		await push(button("Next"), "Next")
		await frames(10)
	await frames(60)
	if how == "git":
		if not page() is MainMenu:
			fail("going home does not end at the cover")
		else:
			say("went home")
		return
	for i in 30 * 12:
		await process_frame
		if not g.room.player.busy:
			break
	if g.room.player.busy or g.in_menu:
		fail("staying does not go on")
		return
	say("stayed")
	until = st.play_time + 60.0
	st.ending = "kal"
	await use("workbench")
	await frames(30)
	await tap(KEY_Q)
	await frames(30)


## Presses anything: the pages must stand it.
func _monkey() -> void:
	var hooks := ["station_plan", "research_desk", "trade_kiosk", "storage_crates", "geode_crate", "power_unit", "machine_stand", "laser", "air_filter", "stone_rack", "order_desk", "save_desk",
		"tea_rack", "crystal_reader", "drone_stand_1", "drone_stand_2", "drift_map", "airlock_door", "drone_desk", "drone_stand", "telescope", "tablet", "pause", "workbench"]
	while g.state.play_time < until and did.size() < 100000:
		var h: String = hooks[rng.randi_range(0, hooks.size() - 1)]
		if g.in_menu:
			fail("landed on the cover")
			return
		if g.room.player.busy or g.room.player.mode != WorkshopPlayer.WALK or not g.stack.is_empty():
			await frames(20)
			await _calm()
			continue
		did[h] = int(did.get(h, 0)) + 1
		match h:
			"tablet":
				await tap([KEY_TAB, KEY_J, KEY_P, KEY_L, KEY_U, KEY_K, KEY_N, KEY_T, KEY_H][rng.randi_range(0, 8)])
			"pause":
				await tap(KEY_ESCAPE)
			"workbench":
				g.room.player.position = Vector3(0, 0, 1.4)
				g.room.player.look_at_point(Vector3(0, 0.9, 0))
				await frames(3)
				await tap(KEY_E)
				await frames(30)
			_:
				g.room.player.player_interacted.emit(h)
		await frames(6)
		for i in rng.randi_range(3, 22):
			if g.in_menu:
				break
			var r := rng.randf()
			var all: Array[Button] = []
			for b: Button in root.find_children("*", "Button", true, false):
				if b.is_visible_in_tree() and not b.disabled and not b.name in ["quit", "menu", "Quit"] and not words(b) in ["Sil", "Evet, sil"]:
					all.append(b)
			if r < 0.72 and not all.is_empty():
				await click(all[rng.randi_range(0, all.size() - 1)].get_global_rect().get_center())
			elif r < 0.86:
				var at := Vector2(rng.randf_range(20, 1260), rng.randf_range(20, 700))
				if not root.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.is_visible_in_tree() and b.name in ["quit", "menu", "Quit"] and b.get_global_rect().has_point(at)):
					await click(at)
			else:
				await tap([KEY_Q, KEY_E, KEY_R, KEY_SPACE, KEY_1, KEY_2, KEY_4, KEY_5, KEY_8, KEY_TAB, KEY_ENTER, KEY_P, KEY_H][rng.randi_range(0, 12)])
			await frames(rng.randi_range(1, 14))
		await _calm()
		g.state.money = maxi(g.state.money, 700)
		if g.state.bin.size() < 3:
			g.state.add_geode(g.state.roll_geode())


## Back to walking, whatever is open.
func _calm() -> void:
	for i in 90:
		if g.stack.is_empty() and not g.room.player.busy and g.room.player.mode == WorkshopPlayer.WALK and not g.room.player.is_transitioning() or g.in_menu:
			return
		if g.room.film.playing:
			await tap(KEY_ESCAPE)
		elif g.room.visit.is_open():
			if g.room.visit.hud != null and g.room.visit.hud.has_choices():
				await tap(KEY_1)
			else:
				await tap(KEY_SPACE)
			await frames(12)
		elif not g.stack.is_empty():
			await tap(KEY_ESCAPE)
		else:
			await tap(KEY_Q)
		await frames(20)
	fail("cannot get back to walking (stack %s, busy %s, mode %s, visit %s, drone %s)" % [g.stack, g.room.player.busy, g.room.player.mode, g.room.visit.phase, g.room.flight.mode])


## The middle of a game: every tool but the laser, all rooms but the dome.
func _late(s: int) -> GameState:
	var st := GameRoot.fresh(s)
	st.money = 900
	st.tools.assign(ToolData.TOOLS.keys())
	st.research.assign(ResearchData.NODES.keys().filter(func(id: String) -> bool: return id != "gate"))
	st.rooms = {Vector2i(-1, 0): "depo", Vector2i(-1, 1): "sera", Vector2i(2, 0): "lab", Vector2i(2, 1): "yatak", Vector2i(-2, 0): "dron"}
	for r in ["standart_gri", "kumtasi_kehribar", "arduvaz_mavi", "demir_murdum", "buz_kabuk"]:
		st.bin.append({"shell": r, "dusty": r != "buz_kabuk", "grams": 90 + st.bin.size() * 7, "memory": ""})
	st.bin.append({"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": "su_canlari"})
	for f in ["flown", "repairs", "drone_two"]:
		st.flags[f] = true
	st.add_drone()                                     # still in its box
	for m: StringName in Economy.PRICE:
		st.add_stone(m)
	st.stats["cracked"] = 160
	st.stats["visits"] = 12
	st.play_time = 5.0 * 3600.0
	st.trust["zub"] = 12
	st.gifts.assign(["lantern", "bowl", "doorstone"])
	st.guest_list = GuestList.make(st, "zub", st.rng)
	return st


func say(s: String) -> void:
	var t: float = g.state.play_time if g != null and g.state != null else 0.0
	print("%3d:%02d  %s" % [int(t) / 60, int(t) % 60, s])


func fail(s: String) -> void:
	fails += 1
	say("FAIL " + s)


func frames(n: int) -> void:
	for i in n:
		await process_frame


# --- hands ------------------------------------------------------------------------------

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(2)


func point(to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = to
	e.global_position = to
	e.relative = to - mouse
	mouse = to
	Input.parse_input_event(e)


func press(down: bool, what := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = what
	e.pressed = down
	e.position = mouse
	e.global_position = mouse
	Input.parse_input_event(e)


func click(at: Vector2) -> void:
	point(at)
	await frames(2)
	press(true)
	await frames(2)
	press(false)
	await frames(2)


## Turns the head by moving the mouse.
func turn(yaw: float, pitch: float, most := LOOK) -> float:
	var p := g.room.player
	var dy := wrapf(yaw - p.yaw, -PI, PI)
	var dp := pitch - p.pitch
	var e := InputEventMouseMotion.new()
	e.position = mouse
	e.global_position = mouse
	e.relative = Vector2(-dy / p.mouse_sensitivity, -dp / p.mouse_sensitivity).limit_length(most)
	Input.parse_input_event(e)
	return maxf(absf(dy), absf(dp))


# --- pages ------------------------------------------------------------------------------

func page() -> UiScreen:
	return g.stack[-1] if not g.stack.is_empty() else null


func words(b: Control) -> String:
	if b is Button and (b as Button).text != "":
		return (b as Button).text
	var out := ""
	for l in b.find_children("*", "Label", true, false):
		out += (l as Label).text + " "
	return out.strip_edges()


## A button that shows `caption` (or has that name) and can be pressed.
func button(caption: String, under: Node = null) -> Button:
	var from: Node = under if under != null else page()
	if from == null:
		return null
	for b: Button in from.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (b.name == caption or words(b) == caption or words(b).begins_with(caption + " ")):
			return b
	return null


## Presses a button with the mouse. The wheel brings it into view first.
func push(b: Button, what: String) -> bool:
	if b == null:
		fail("no button: " + what)
		return false
	var box: Control = b.get_parent_control()
	while box != null and not box is ScrollContainer:
		box = box.get_parent_control()
	if box != null:
		for i in 40:
			var r := box.get_global_rect()
			var c := b.get_global_rect().get_center()
			if c.y > r.position.y + 8.0 and c.y < r.end.y - 8.0:
				break
			point(r.get_center())
			var way := MOUSE_BUTTON_WHEEL_DOWN if c.y > r.get_center().y else MOUSE_BUTTON_WHEEL_UP
			press(true, way)
			press(false, way)
			await frames(2)
	var hit := [false]
	var on := func() -> void: hit[0] = true
	b.pressed.connect(on)
	var at := b.get_global_rect().get_center()
	if not root.get_visible_rect().has_point(at):
		fail("%s lies outside the picture at %s" % [what, at])
	await click(at)
	if is_instance_valid(b) and b.pressed.is_connected(on):
		b.pressed.disconnect(on)
	if not hit[0]:
		fail("clicking %s at %s does nothing" % [what, at])
	return hit[0]


## Every open page away again, with Esc.
func shut() -> void:
	for i in 6:
		if g.stack.is_empty():
			return
		await tap(KEY_ESCAPE)
		await frames(6)
	if not g.stack.is_empty():
		fail("%s does not close with Esc" % page().get_script().get_global_name())
		page().close()


# --- walking ----------------------------------------------------------------------------

func free_at(p: Vector3, shape: Shape3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.98, 0))
	q.collision_mask = WorkshopPlayer.LAYER_WORLD | WorkshopPlayer.LAYER_PROPS
	return g.room.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## The nearest place on foot from where `id` can be used: [way, point to look at].
func way_to(id: String) -> Array:
	var body: CollisionObject3D
	for b: CollisionObject3D in g.room.find_children("*", "CollisionObject3D", true, false):
		if b.has_meta("interact_id") and b.get_meta("interact_id") == id and b.collision_layer != 0:
			body = b
	if body == null:
		return []
	var marks: Array[Vector3] = []
	for c: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
		marks.append(c.global_position)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.6
	var start := g.room.player.global_position
	var from := Vector2i(roundi(start.x / STEP), roundi(start.z / STEP))
	var came := {from: from}
	var open: Array[Vector2i] = [from]
	var at := 0
	while at < open.size() and at < 40000:
		var c := open[at]
		at += 1
		var here := Vector3(c.x * STEP, start.y, c.y * STEP)
		for m in marks:
			var eye := here + Vector3(0, g.room.player.eye_height, 0)
			if Vector2(m.x - here.x, m.z - here.z).length() > 2.6 or c == from and at > 1:
				continue
			var q := PhysicsRayQueryParameters3D.create(eye, eye + (m - eye).normalized() * (g.room.player.interact_distance - 0.24))
			q.collision_mask = WorkshopPlayer.LAYER_WORLD | WorkshopPlayer.LAYER_PROPS
			q.exclude = [g.room.player.get_rid()]
			var hit := g.room.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit["collider"] == body:
				var way: Array[Vector3] = []
				var k := c
				while k != from:
					way.push_front(Vector3(k.x * STEP, start.y, k.y * STEP))
					k = came[k]
				return [way, m]
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n := c + d
			if came.has(n) or not free_at(Vector3(n.x * STEP, start.y, n.y * STEP), shape):
				continue
			if d.x != 0 and d.y != 0 and not (free_at(Vector3(n.x * STEP, start.y, c.y * STEP), shape) and free_at(Vector3(c.x * STEP, start.y, n.y * STEP), shape)):
				continue
			came[n] = c
			open.append(n)
	return []


func walk(way: Array) -> bool:
	var p := g.room.player
	var i := 0
	var slow := 0
	var held := false
	while i < way.size():
		# cut corners as long as the straight line stays short
		var to: Vector3 = way[i]
		var d := to - p.global_position
		d.y = 0.0
		if d.length() < 0.20:
			i += 1
			continue
		var err := absf(wrapf(atan2(-d.x, -d.z) - p.yaw, -PI, PI))
		turn(atan2(-d.x, -d.z), 0.0, 260.0)
		var go := err < 0.35
		if go != held:
			key(KEY_W, go)
			held = go
		var before := p.global_position
		await physics_frame
		await process_frame
		if go and before.distance_to(p.global_position) < 0.004:
			slow += 1
			if slow > 45:
				if held:
					key(KEY_W, false)
				fail("stuck on the way at %s, wanted %s" % [p.global_position.snappedf(0.01), to.snappedf(0.01)])
				return false
		else:
			slow = maxi(0, slow - 1)
	if held:
		key(KEY_W, false)
	for k in 12:
		await physics_frame
	return true


## Walks to a thing, looks at it and presses E.
func use(id: String) -> bool:
	var p := g.room.player
	if p.busy or p.mode != WorkshopPlayer.WALK:
		fail("not free to walk to %s" % id)
		return false
	if rng.randf() < 0.1:                               # now and then the other view, for a while
		var was := p.is_outside()
		await tap(KEY_V)
		await frames(30)
		if p.is_outside() == was:
			fail("V does not change the view")
	var plan := way_to(id)
	if plan.is_empty():
		fail("no way to %s from %s" % [id, p.global_position.snappedf(0.01)])
		return false
	if not await walk(plan[0]):
		return false
	var m: Vector3 = plan[1]
	for i in 90:                                        # behind the shoulder the camera swings round while it turns
		var d := m - (p.camera.global_position if p.is_outside() else p.global_position + Vector3(0, p.eye_height, 0))
		if turn(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length())) < 0.02:
			break
		await process_frame
	await frames(4)
	if p.target != id:
		var c := p.ray.get_collider() as Node
		fail("the dot is on '%s', not on '%s' (%s in the way, %.2f of %.2f m, at %s%s)" % [p.target, id, c.get_path() if c != null else ^"nothing", p.ray.global_position.distance_to(m), p.ray.target_position.length(), p.global_position.snappedf(0.01), ", from behind" if p.is_outside() else ""])
		return false
	await tap(KEY_E)
	await frames(6)
	return true


# --- what to do next --------------------------------------------------------------------

func _turn() -> String:
	var st := g.state
	if not st.waiting().is_empty():
		return await _visit()
	if StoryData.current(st).get("id", "") == "ayak":
		return await _outside()
	if st.energy < 0.35 and (st.count(&"quartz") > 0 or st.powder > 3) or StoryData.current(st).get("id", "") == "bakim" and st.count(&"quartz") > 0 and st.energy < 0.97:
		return await _power()
	if st.air < 0.4:
		if await use("air_filter"):
			if st.air < 0.9:
				fail("the filter is still dirty")
			return "filter"
		return ""
	if st.has_room("lab") and g.room.rooms.waiting_crystal() != "":
		return await _read()
	for i in st.drones.size():
		if st.drones[i]["fault"] != "" or not (st.drones[i]["missing"] as Array).is_empty() or not st.parts_for(i).is_empty():
			return await _tend(i)
	var stones := st.tray_free() > 0 and not (st.on_bench.is_empty() and st.bin.is_empty()) and _can_open_something()
	if stones and _sat < 2:                          # the drones may keep the bin full for ever: other work gets its turn
		_sat += 1
		return await _crack()
	_sat = 0
	if st.orders.any(func(o: Dictionary) -> bool: return not st.stones_for(o).is_empty()):
		return await _deliver()
	if st.ready_for_list() > 1:
		return await _fill_crate()
	for id: String in st.gifts:
		if not _touched.has(id):
			return await _present(id)
	if st.in_place("tray").size() >= 4 or st.tray_free() <= 0 or st.stones.size() >= 14:
		var used := st.spoken_for()
		var spare := st.stones.any(func(x: Dictionary) -> bool: return not used.has(x["id"]))
		if not spare and st.has_room("depo") and not st.in_place("tray").is_empty() and st.in_place("shelf").size() < GameState.SHELF_SIZE:
			return await _store()
		if spare or st.tray_free() <= 0:
			return await _sell()
	for id: String in ToolData.TOOLS:
		if st.sells_tool(id) and not st.has_tool(id) and st.money >= int(ToolData.info(id)["price"]):
			return await _buy(id)
	for id: String in ResearchData.NODES:
		if st.research_block(id) == "" and not id in st.research:
			return await _research(id)
	for id: String in st.buildable_rooms():
		if not st.has_room(id) and st.money >= int(RoomData.info(id)["price"]):
			return await _build(id)
	if st.sells_kit() and st.money >= GameState.KIT_PRICE:
		return await _buy_part("kit")
	for id: String in DroneData.SHELF:
		if st.sells_part(id) and st.money >= int(DroneData.info(id)["price"]):
			return await _buy_part(id)
	if stones:
		return await _crack()
	if st.bin.size() < st.bin_size():
		return await _fly()
	if st.is_blocked():
		return await _release()
	return ""


func _can_open_something() -> bool:
	return (g.state.on_bench + g.state.bin).any(g.state.can_open)


## What the visitors' list asks for goes into their crate.
func _fill_crate() -> String:
	if not await _open_page("guest_crate", TerminalScreen):
		return ""
	var had := GuestList.filled(g.state.guest_list).x
	var lists := int(g.state.stats["lists"])
	await push(button("Fill"), "Elimdekileri koy")
	var now := GuestList.filled(g.state.guest_list).x if not g.state.guest_list.is_empty() else had
	if now <= had and int(g.state.stats["lists"]) == lists:
		fail("nothing went into the visitors' crate")
	elif int(g.state.stats["lists"]) == lists and g.room.guests.stones_shown() != now:
		fail("%d stones lie in the crate, not %d" % [g.room.guests.stones_shown(), now])
	say("crate: %d stones, lists done %d, presents %s" % [now, g.state.stats["lists"], g.state.gifts])
	await shut()
	return "list"


## A new present on the shelf wants to be picked up once.
func _present(id: String) -> String:
	_touched[id] = true
	if not await use("gift:" + id):
		return ""
	if not g.room.guests._moves.has(id):
		fail("the %s does nothing" % id)
	await frames(60)
	return "gift"


## The bin is full of rocks that wait for a tool: one of them goes back.
func _release() -> String:
	if not await _open_page("geode_crate", BinScreen):
		return ""
	var n := g.state.bin.size()
	await push(button("Geri bırak"), "Geri bırak")
	if g.state.bin.size() != n - 1:
		fail("the rock did not leave the bin")
	await shut()
	return "release"


func _from_the_cover() -> void:
	if not page() is MainMenu:
		fail("no cover at the start")
	await push(button("Yeni oyun"), "Yeni oyun")
	if not page() is CharacterScreen:
		fail("no page to choose the look")
		return
	var who: String = CharacterData.LOOKS[rng.randi_range(0, 3)]
	var suit: String = CharacterData.SUITS.keys()[rng.randi_range(0, CharacterData.SUITS.size() - 1)]
	await push(button("Face_" + who), "the face of " + who)
	await push(button("Suit_" + suit), "the suit " + suit)
	await push(button("Go"), "the start button")
	await frames(20)
	if g.state.look != {"who": who, "suit": suit} or g.in_menu:
		fail("the game did not start as %s in %s" % [who, suit])
	say("started as %s in %s" % [who, suit])
	if g.film == null:
		fail("no film at the start of a new game")
		return
	# every second player watches it to the end, the others press Esc somewhere on the way
	if rng.randf() < 0.5:
		var waited := 0
		while g.film != null and waited < 2400:
			await frames(10)
			waited += 10
		say("watched the film")
	else:
		await frames(rng.randi_range(1, 1300))
		await tap(KEY_E)                           # any other key only shows how to skip
		if g.film == null:
			fail("a key ended the film")
		await tap(KEY_ESCAPE)
		say("skipped the film")
	await frames(20)
	if g.film != null or page() != null or g.room.player.busy or not g.hud.visible:
		fail("the film did not hand over: film %s page %s busy %s hud %s" % [g.film, page(), g.room.player.busy, g.hud.visible])


func _crack() -> String:
	var gb := g.room.geode_bench
	if not await use("workbench"):
		return ""
	await frames(24)
	var p := g.room.player
	if p.mode != WorkshopPlayer.BENCH:
		fail("did not sit down at the bench")
		return ""
	var opened := 0
	var guard := 0
	while g.state.tray_free() > 0 and gb.has_geode() and guard < 14 and _can_open_something() and g.state.waiting().is_empty():
		guard += 1
		if await _open_one():
			opened += 1
		else:
			break
	say("opened %d, tray %d, bin %d" % [opened, g.state.in_place("tray").size(), g.state.bin.size()])
	await tap(KEY_Q)
	await frames(24)
	if p.mode != WorkshopPlayer.WALK:
		fail("Q does not leave the bench")
	return "crack" if opened > 0 else ""


func _take(id: String) -> void:
	var tools := g.room.tools
	if tools.held == id or not id in tools.owned:
		return
	await tap(KEY_1 + int(TOOL_KEYS[id]) - 1)
	await frames(16)
	if tools.held != id:
		fail("key %d does not take the %s" % [TOOL_KEYS[id], id])


## Where a point of the shell lies in the picture.
func seen(dir: Vector3) -> Vector2:
	var gb := g.room.geode_bench
	return g.room.camera.unproject_position(gb._world(gb.active.transform * (gb._surface(gb.active, dir)[0] as Vector3)))


## A or D until `dir` (on the shell) looks at the player.
func _face(dir: Vector3) -> void:
	var gb := g.room.geode_bench
	var way := 0
	for i in 200:
		var w := gb.active.basis * dir
		var eye := gb._from_world(g.room.camera.global_position) - gb.active.position
		var a := wrapf(atan2(w.x, w.z) - atan2(eye.x, eye.z), -PI, PI)
		var to := 0 if Vector2(w.x, w.z).length() < 0.35 or absf(a) < 0.7 else (KEY_A if a > 0.0 else KEY_D)
		if to != way:
			if way != 0:
				key(way, false)
			way = to
			if way != 0:
				key(way, true)
		if way == 0:
			return
		await process_frame
	key(way, false)
	fail("the turntable does not bring a place to the front")


## The listener or the drill on the weak place until `mark` is on the stone.
func _touch(tool: String, mark: String, what: String) -> void:
	var gb := g.room.geode_bench
	if not g.state.has_tool(tool) or gb.active.has_meta(mark):
		return
	await _take(tool)
	await _face(gb.sweet_dir())
	point(seen(gb.sweet_dir()))
	press(true)
	for i in 160:
		await process_frame
		point(seen(gb.sweet_dir()))
		if gb.active.has_meta(mark):
			break
	press(false)
	if not gb.active.has_meta(mark):
		fail(what)


func _open_one() -> bool:
	var gb := g.room.geode_bench
	var st := g.state
	for i in 60:                                      # it drops onto the mat first
		if not gb.is_busy() and gb.state == GeodeBench.State.IDLE:
			break
		await process_frame
	var info := gb.info_of(gb.active)
	var before := st.stones.size()
	if gb.shell == GeodeBench.MEMORY:
		if not st.has_tool("fork"):
			return await _aside()
		await _take("fork")
		var id: String = info["memory"]
		if st.memories.has(id):
			fail("the humming stone %s came a second time" % id)
		for i in 900:
			if st.memories.has(id) or gb.active == null or gb.shell != GeodeBench.MEMORY:
				break
			var r: float = gb.active.get_meta("radius")
			var x := (g.room.tools.target_tone - 0.5) * 1.7 * r
			var dir := gb.active.basis.inverse() * Vector3(x, sqrt(maxf(0.0001, r * r - x * x)) * 0.8, 0.5 * r).normalized()
			point(seen(dir))
			if not g.room.tools.pressing:
				press(true)
			await process_frame
		press(false)
		await _pick_up()
		if not st.memories.has(id):
			fail("the humming stone %s did not open" % id)
			return false
		return true
	if gb.covered(ShellCover.ICE) > GeodeBench.ICE_BLOCKS:
		if not st.has_tool("heat_gun"):
			return await _aside()
		await _take("heat_gun")
		await _rub(ShellCover.ICE)
	if gb.covered(ShellCover.DUST) > 0.2 and st.has_tool("brush"):
		await _take("brush")
		await _rub(ShellCover.DUST)
	if gb.shell == "demir_murdum":
		await _touch("probe", "found", "the listener does not find the vein")
		await _touch("drill", "drilled", "the drill does not get through")
	var best: String = {"kumtasi_kehribar": "mallet", "arduvaz_mavi": "wedge"}.get(gb.shell, "hammer")
	await _take(best if st.has_tool(best) else "hammer")
	var shell := gb.shell
	var rock := gb.active
	var t := 0
	_hand.steady = rng.randf_range(0.45, 0.95)
	_hand.at = mouse
	while is_instance_valid(rock) and gb.active == rock and t < 30 * 600:
		_hand.drive(root, gb, get_root().get_process_delta_time())
		await process_frame
		t += 1
	_hand.rest(root)
	mouse = _hand.at
	did["bench seconds"] = float(did.get("bench seconds", 0.0)) + t / 30.0
	if is_instance_valid(rock) and gb.active == rock:
		fail("%s was not worked out in ten minutes (%s, %s)" % [shell, GeodeBench.State.keys()[gb.state], _hand.did])
		return false
	for i in 60:
		if not gb.is_busy():
			break
		await process_frame
	if st.stones.size() <= before:
		fail("the stone of %s did not reach the tray" % shell)
		return false
	say("%s in %.0f s, steady %.2f: %s %s, clean %.2f" % [shell, t / 30.0, _hand.steady, st.stones[-1]["mineral"], st.stones[-1]["quality"], float(st.stones[-1]["clean"])])
	return true


func _aside() -> bool:
	var gb := g.room.geode_bench
	var was := gb.active
	point(seen(gb.active.basis.inverse() * Vector3(0, 0.6, 0.8)))
	press(true)                                                  # a blow must not harm it
	await frames(20)
	press(false)
	await frames(16)
	if gb.active != was or gb.hit_index > 0:
		fail("a blow on %s without its tool changed something" % gb.shell)
	if rng.randf() < 0.5:
		await tap(KEY_R)
	else:
		await push(button("Aside", g.hud.root), "Kenara koy")
	await frames(40)
	if gb.active == was:
		fail("%s cannot be put aside" % gb.shell)
		return false
	did["aside"] = int(did.get("aside", 0)) + 1
	return true


## The memory stone lies open: a click takes it.
func _pick_up() -> void:
	var gb := g.room.geode_bench
	for i in 200:
		await process_frame
		if gb.state == GeodeBench.State.REVEALED and not gb.is_busy():
			break
	if gb.state == GeodeBench.State.REVEALED:
		var at := g.room.camera.unproject_position((gb._click as Node3D).global_position)
		await click(at)
	for i in 240:
		await process_frame
		if gb.state == GeodeBench.State.IDLE and not gb.is_busy():
			return
	if (gb.has_geode() or gb.state != GeodeBench.State.IDLE) and g.state.tray_free() > 0:
		fail("the opened stone was not taken (state %d)" % gb.state)


## Strokes the shell until the cover is gone, turning it as needed.
func _rub(kind: String) -> void:
	var gb := g.room.geode_bench
	press(false)
	point(seen(gb.active.basis.inverse() * Vector3(0, 0.5, 0.86)))
	await frames(2)
	var t := 0
	while gb.covered(kind) > 0.0 and t < 1500:
		# over to where the most is left of what can be seen
		var c := gb.cover_of(gb.active)
		var eye := gb.active.basis.inverse() * (gb._from_world(g.room.camera.global_position) - gb.active.position)
		var best := Vector3.ZERO
		var most := 0.0
		var hidden := Vector3.ZERO
		var worst := 0.0
		for i in ShellCover.N:
			var d := ShellCover.dirs()[i]
			if d.y <= -0.36:
				continue
			var left: float = c.left[i] * (1.2 - 0.3 * d.distance_to(gb.active.get_meta("at_dir", d)))
			if d.angle_to(eye) < deg_to_rad(62.0):
				if left > most:
					most = left
					best = d
			elif left > worst:
				worst = left
				hidden = d
		if best == Vector3.ZERO or most < 0.12 and worst > 0.3:
			if hidden == Vector3.ZERO:
				break
			press(false)
			await _face(hidden)
			await frames(1)
			t += 12
			continue
		if not g.room.tools.pressing:
			press(true)
		gb.active.set_meta("at_dir", best)
		var to := seen(best)
		for k in 9:
			point(mouse + (to - mouse) * 0.35)
			await process_frame
			t += 1
	press(false)
	await frames(2)
	say("%s off in %.1f s" % [kind, t / 30.0])
	if gb.covered(kind) > (GeodeBench.ICE_BLOCKS if kind == ShellCover.ICE else GeodeBench.DUST_BLOCKS):
		fail("%s does not come off (%.2f left)" % [kind, gb.covered(kind)])


## Out with the drone, as a player flies: scan, go to what shines, hold the
## button, home when the cage is full.
func _fly() -> String:
	var f := g.room.flight
	for i in 30 * 40:                                  # the stand still charges it
		if f.refusal() == "":
			break
		await process_frame
	if f.refusal() != "":
		fail("the drone cannot leave: %s" % f.refusal())
		return ""
	if not await use("drone_desk"):
		return ""
	for i in 30 * 9:
		await process_frame
		if f.mode == DroneStation.Mode.FLY:
			break
	if f.mode != DroneStation.Mode.FLY:
		fail("the drone does not get out")
		return ""
	var t := g.state.play_time
	var want := mini(int(f.numbers["cage"]), g.state.bin_room())
	var skip := {}
	var goal := {}
	var since := 0
	var held := {}
	var bumps := 0
	var hold := func(code: Key, down: bool) -> void:
		if bool(held.get(code, false)) != down:
			held[code] = down
			key(code, down)
	if rng.randf() < 0.3:                              # now and then through its own eye
		await tap(KEY_V)
	if int(g.state.stats["flights"]) <= 1 or rng.randf() < 0.3:
		await _look_at_map(f)
	while f.mode == DroneStation.Mode.FLY and f.cage.size() < want and g.state.play_time - t < 240.0:
		await process_frame
		if not g.state.waiting().is_empty() and not f.cage.is_empty():
			break
		if f.knock > 0.95:
			bumps += 1
		var had := f.cage.size()
		if goal.is_empty() or not f.belt.stones.any(func(s: Dictionary) -> bool: return is_same(s, goal)) or since > 30 * 22:
			if since > 30 * 22 and not goal.is_empty():
				skip[goal["at"]] = true
			goal = {}
			since = 0
			var best := INF
			for s: Dictionary in f.belt.stones:
				var d := f.at.distance_to(s["at"])
				if s["known"] and not skip.has(s["at"]) and d < best:
					best = d
					goal = s
			if goal.is_empty():
				hold.call(KEY_W, false)
				hold.call(KEY_SHIFT, false)
				if f.scan_ready() >= 1.0:
					press(true, MOUSE_BUTTON_RIGHT)
					press(false, MOUSE_BUTTON_RIGHT)
				await frames(20)
				continue
		since += 1
		if not f.aim.is_empty() and is_same(f.aim, goal):
			hold.call(KEY_W, false)
			hold.call(KEY_SHIFT, false)
			press(true)
			for i in 30 * 7:
				await process_frame
				if f.cage.size() > had or f.mode != DroneStation.Mode.FLY:
					break
			press(false)
			if f.cage.size() == had:
				skip[goal["at"]] = true
			goal = {}
			await frames(6)
			continue
		var stone: Vector3 = goal["at"]
		var out: Vector3 = f.belt.near(stone, 2.0).get("n", (f.at - stone).normalized())
		var to := stone if f.at.distance_to(stone) < 3.4 and f.belt.clear_way(f.at, stone + out * 0.3, 0.2) >= 1.0 else stone + out * 2.0
		var way := _free_way(f, to)
		var err := _steer(f, way if to != stone else (stone - f.at).normalized())
		var far := f.at.distance_to(to)
		hold.call(KEY_W, err < 0.4 and far > 0.5)
		hold.call(KEY_SHIFT, err < 0.2 and far > 14.0)
	for code: Key in held:
		hold.call(code, false)
	press(false)
	var got := f.cage.size()
	say("flew %d s, %d of %d stones, battery %d, %d knocks, out to %d m" % [g.state.play_time - t, got, want, float(f.drone()["cell"]) * 100, bumps, f.at.distance_to(DroneStation.HOME)])
	if got == 0 and g.state.waiting().is_empty():
		fail("nothing found in %d seconds (%d stones left, %d given up)" % [g.state.play_time - t, f.belt.stones.size() if f.belt != null else -1, skip.size()])
	if f.mode == DroneStation.Mode.FLY:
		await tap(KEY_Q)
	var hurry := rng.randf() < 0.5
	for i in 30 * 45:
		await process_frame
		if hurry and i == 60 and f.mode == DroneStation.Mode.HOME:
			await tap(KEY_Q)
		if not f.is_open():
			break
	await frames(3)
	if f.is_open() or g.room.player.busy:
		fail("the drone does not come home (mode %d)" % f.mode)
	return "flight"


## M in flight: marks a stone on the map with the mouse, looks at the other page
## and flies on.
func _look_at_map(f: DroneStation) -> void:
	await tap(KEY_M)
	await frames(6)
	var map := page() as FlightMap
	if map == null:
		fail("M does not open the map")
		return
	var was := f.at
	var e: Array = map._places[rng.randi() % map._places.size()]
	var want: Dictionary = map.stone_at(e[2])                       # (two may lie on one spot)
	await click(map._marks.get_global_transform() * (e[2] as Vector2))
	if f.mark.is_empty() or not is_same(f.mark, want):
		fail("a click on the map does not mark the stone")
	await push(button("Bütün kuşak", map), "the page of the whole belt")
	await tap(KEY_M)
	await frames(4)
	if not g.stack.is_empty() or g.room.player.busy and f.mode != DroneStation.Mode.FLY:
		fail("M does not close the map")
		await shut()
	elif f.at.distance_to(was) > 0.6:
		fail("the drone flew on behind the map (%.1f m)" % f.at.distance_to(was))
	say("marked a stone on the map, %d m off" % f.at.distance_to(want["at"]))


## The way to `to` round what stands between: a direction.
func _free_way(f: DroneStation, to: Vector3) -> Vector3:
	var straight := f._over_the_ship(to)                       # the ship may stand between
	var far := minf(f.at.distance_to(to), 9.0)
	var up := Vector3.UP if absf(straight.y) < 0.9 else Vector3.RIGHT
	var right := straight.cross(up).normalized()
	up = right.cross(straight)
	var best := straight
	var most := -1.0
	for a: float in [0.0, 0.35, 0.7, 1.05, 1.4]:
		for k in (1 if a == 0.0 else 8):
			var side := right * cos(k * PI / 4.0) + up * sin(k * PI / 4.0)
			var dir := straight * cos(a) + side * sin(a)
			var end := f.at + dir * far
			var free := f.belt.clear_way(f.at, end, 0.62)
			for b in f._boxes:
				if b.grow(0.7).intersects_segment(f.at, end) and not b.grow(0.7).has_point(f.at):
					free = 0.0
			if free >= 1.0:
				return dir
			if free - a * 0.3 > most:
				most = free - a * 0.3
				best = dir
	return best


## Turns the drone by moving the mouse. Returns how far off it still is.
func _steer(f: DroneStation, dir: Vector3) -> float:
	var dy := wrapf(atan2(-dir.x, -dir.z) - f.yaw, -PI, PI)
	var dp := clampf(asin(clampf(dir.y, -1.0, 1.0)), -1.3, 1.3) - f.pitch
	var e := InputEventMouseMotion.new()
	e.position = mouse
	e.global_position = mouse
	e.relative = (Vector2(-dy, -dp) / DroneStation.SENSITIVITY).limit_length(70.0)
	Input.parse_input_event(e)
	return maxf(absf(dy), absf(dp))


## What a drone needs, at its stand: a repair, the next pieces, a new part.
func _tend(i: int) -> String:
	var d := g.state.drones[i]
	var before := JSON.stringify([d["fault"], d["missing"], d["parts"]])
	if not await use("drone_stand" if i == 0 else "drone_stand_%d" % i):
		return ""
	await frames(20)
	if g.room.work.open:
		await _mend(g.room.work)
	if JSON.stringify([d["fault"], d["missing"], d["parts"]]) == before:
		fail("nothing happens at the stand of drone %d (%s)" % [i, before])
	say("drone %d: %s -> %s" % [i, before, JSON.stringify([d["fault"], d["missing"], d["parts"]])])
	return "drone"


## The hand book is open: finds the page that fits, does every step with the
## pointer, then whatever else waits for this drone.
func _mend(w: DroneWork) -> void:
	var st := g.state
	for job in 12:
		var d := st.drones[w.index]
		if not w.open or w.leaving:
			break
		if w.job == "":
			var tab := "repair" if d["fault"] != "" else "parts"
			var want: String = "kit" if not (d["missing"] as Array).is_empty() else (d["fault"] if tab == "repair" else (st.parts_for(w.index) + [""])[0])
			if want == "":
				break
			if w.book.page != tab:
				await push(w.book.root.find_child("Tab_" + tab, true, false), "the page " + tab)
			await push(w.book.root.find_child("Page_" + want, true, false), "the page of " + want)
			if w.job != want or w.healthy:
				fail("the book shows '%s', not '%s'" % [w.job, want])
				break
		var hand := RepairHand.new()
		var down := false
		for n in 3600:
			var a := hand.next(w, 1.0 / 30.0)
			if w.over or not w.open:
				break
			if a.has("tool"):
				await tap(KEY_1 + RepairData.TOOLS.find(a["tool"]))
				continue
			if a["at"] != w.mouse:
				point(a["at"])
			if a["down"] != down:
				down = a["down"]
				press(down)
			await process_frame
		if down:
			press(false)
		if not w.over:
			fail("stuck at '%s' step %d: %s (pointer on '%s', tool '%s')" % [w.job, w.at_step, w.now(), w.aim, w.tool])
			break
		say("done by hand: %s" % w.job)
		await frames(12)
		await push(w.book.root.find_child("Done", true, false), "the button below the last step")
		await frames(6)
	if w.open and not w.leaving:
		await tap(KEY_Q)
	for n in 90:
		if not w.open:
			return
		await process_frame
	fail("the hand book does not close")


func _buy_part(id: String) -> String:
	if not await _open_page("trade_kiosk", TerminalScreen):
		return ""
	await push(button("Dron parçaları"), "the tab Dron parçaları")
	var name_of: String = "Dron takımı" if id == "kit" else DroneData.info(id)["name"]
	var card: Control
	for l: Label in page().find_children("*", "Label", true, false):
		if l.text == name_of:
			card = l.get_parent_control().get_parent_control().get_parent_control()
	var before := g.state.money
	await push(button("Satın al", card), "Satın al (%s)" % id)
	if g.state.money >= before:
		fail("could not buy %s" % id)
	else:
		say("bought %s, money %d" % [id, g.state.money])
	await shut()
	return "part"


func _open_page(hook: String, kind: Variant) -> bool:
	if not await use(hook):
		return false
	await frames(8)
	if page() == null or not is_instance_of(page(), kind):
		fail("%s did not open its page" % hook)
		return false
	return true


func _sell() -> String:
	if not await _open_page("trade_kiosk", TerminalScreen):
		return ""
	await push(button("Taş sat"), "the tab Taş sat")
	var before := g.state.money
	if button("Hepsi") != null:
		await push(button("Hepsi"), "Hepsi")
	if button("Sell") == null:                       # everything is kept for orders: one of them must go
		var plus := button("+")
		if plus != null:
			await push(plus, "+")
	if button("Sell") != null:
		await push(button("Sell"), "Sat")
	if g.state.money <= before:
		fail("selling brought nothing")
	say("sold for %d, money %d" % [g.state.money - before, g.state.money])
	await shut()
	return "sell"


func _store() -> String:
	if not await _open_page("storage_crates", StoresScreen):
		return ""
	var n := g.state.in_place("tray").size()
	await push(button("Rafa diz"), "Rafa diz")
	if g.state.in_place("tray").size() >= n:
		fail("the tray did not go to the shelf")
	say("shelf %d" % g.state.in_place("shelf").size())
	await shut()
	return "store"


func _deliver() -> String:
	if not await _open_page("trade_kiosk", TerminalScreen):
		return ""
	if button("Siparişler") != null:
		await push(button("Siparişler"), "the tab Siparişler")
	var before := g.state.orders.size()
	await push(button("Teslim et"), "Teslim et")
	if g.state.orders.size() >= before:
		fail("the order was not delivered")
	say("order delivered, money %d" % g.state.money)
	await shut()
	return "order"


func _buy(id: String) -> String:
	if not await _open_page("trade_kiosk", TerminalScreen):
		return ""
	await push(button("Aletler"), "the tab Aletler")
	var card: Control
	for l: Label in page().find_children("*", "Label", true, false):
		if l.text == ToolData.info(id)["name"]:
			card = l.get_parent_control().get_parent_control().get_parent_control()
	await push(button("Satın al", card), "Satın al (%s)" % id)
	if not g.state.has_tool(id):
		fail("could not buy %s" % id)
	else:
		say("bought %s, money %d" % [id, g.state.money])
	await shut()
	return "tool"


func _research(id: String) -> String:
	if not await _open_page("research_desk", ResearchScreen):
		return ""
	await push(button(ResearchData.info(id)["name"]), "the card " + id)
	await push(button("Do"), "Araştır")
	if not id in g.state.research:
		fail("research %s did not happen" % id)
	else:
		say("research %s, money %d" % [id, g.state.money])
	await shut()
	return "research"


func _build(id: String) -> String:
	if not await _open_page("station_plan", PlanScreen):
		return ""
	var s := page() as PlanScreen
	await push(button(RoomData.info(id)["name"]), "the card of " + id)
	var free: Array[Vector2i] = []
	for x in range(RoomData.COLS.x, RoomData.COLS.y + 1):
		for y in range(RoomData.ROWS.x, RoomData.ROWS.y + 1):
			if g.state.can_place(Vector2i(x, y)):
				free.append(Vector2i(x, y))
	var c := free[rng.randi_range(0, free.size() - 1)]
	await click(s._plan.get_global_transform() * s.cell_rect(c).get_center())
	if s.cell != c:
		fail("clicking the plan at %s picked %s" % [c, s.cell])
	await push(button("Build"), "Odayı kur")
	if not g.state.has_room(id):
		fail("%s was not built at %s" % [id, c])
	else:
		say("built %s at %s, money %d" % [id, c, g.state.money])
	await shut()
	await frames(10)
	return "room"


func _power() -> String:
	if not await _open_page("power_unit", PowerScreen):
		return ""
	var before := g.state.energy
	await push(button("Doldur"), "Doldur")
	if g.state.energy <= before:
		fail("the unit took nothing")
	say("energy %d -> %d" % [before * 100, g.state.energy * 100])
	await shut()
	return "power"


func _read() -> String:
	var id := g.room.rooms.waiting_crystal()
	if not await use("crystal_reader"):
		return ""
	for i in 30 * 14:
		await process_frame
		if page() is MemoryScreen:
			break
	if not page() is MemoryScreen:
		fail("the reader did not open %s" % id)
		return ""
	say("read the memory %s" % id)
	await frames(30)
	await shut()
	return "memory"


## Out to the loose bolt: the button is held until it is tight.
func _outside() -> String:
	if not await use("airlock_door"):
		return ""
	if not g.room.film.playing:
		fail("the airlock does not lead out")
		return ""
	if not await _film():
		return ""
	if not "ayak" in g.state.story_done or g.room.player.busy or not g.hud.visible:
		fail("the workshop is not back after the bolt")
	return "outside"


## Watches a film to its end; now and then it is skipped.
func _film() -> bool:
	var f := g.room.film
	var id := f.id
	var skips := rng.randf() < 0.25
	var i := 0
	while f.playing and i < 30 * 60:
		i += 1
		await process_frame
		var bolt := float(f.shots[f.shot].get("work", 0)) if f.playing else 0.0
		if f.turned < bolt and not f.pressing and i % 10 == 0:
			press(true)
		elif f.turned >= bolt and f.pressing:
			press(false)
		if skips and i == 60 and bolt == 0.0:
			await tap(KEY_ESCAPE)
	if f.pressing:
		press(false)
	if f.playing:
		fail("the film %s does not end" % id)
		return false
	say("film %s, %.0f s%s" % [id, i / 30.0, ", skipped" if skips else ""])
	await frames(3)
	return true


func _visit() -> String:
	var v := g.state.waiting()
	if not await use("airlock_door"):
		return ""
	if g.room.film.playing and not await _film():
		return ""
	var stage := g.room.visit
	if not stage.is_open():
		fail("the door did not open for %s" % v)
		return ""
	var i := 0
	var lines := 0
	while stage.is_open() and i < 30 * 400 and g.stack.is_empty():
		i += 1
		await process_frame
		if stage.hud == null or stage.phase != VisitStage.Phase.TALK:
			continue
		if stage.hud.has_choices():
			await frames(12)
			var n := stage.hud._choices.size()
			var k := rng.randi_range(0, n - 1)
			if rng.randf() < 0.5:
				await tap(KEY_1 + k)
			else:
				await click(stage.hud._choices[k].get_global_rect().get_center())
			await frames(6)
			if stage.hud != null and stage.hud.has_choices() and stage.hud._choices.size() == n and stage._options.size() == n:
				fail("answer %d of %d was not taken" % [k + 1, n])
		elif i % 40 == 0:
			lines += 1
			if rng.randf() < 0.5:
				await tap(KEY_SPACE)
			else:
				await click(Vector2(640, 300))
	if page() is EndingScreen:
		return await _the_end()
	if stage.is_open():
		fail("the visit %s does not end" % v)
		return ""
	await frames(10)
	if g.room.player.busy:
		fail("the player is not free after the visit")
	say("visit %s, %d lines" % [v.get("id", v.get("who", "")), lines])
	return "visit"


func _the_end() -> String:
	say("the ending is open")
	return "ending"


# --- at the end: every page once, saving, loading ----------------------------------------

func _pages() -> void:
	if g.state.ending != "" or g.room.visit.is_open():
		return
	await tap(KEY_J)
	await frames(6)
	if not page() is TabletScreen:
		fail("J does not open the tablet")
	else:
		for b: Button in (page() as UiScreen).find_children("*", "Button", true, false):
			if is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.theme_type_variation == "TabButton":
				await push(b, "the tab " + words(b))
		for p: Array in TabletScreen.PAGES:                     # and with the keys
			if (page() as TabletScreen).page != p[0]:
				await tap(KeyMap.key_of(p[2]) as Key)
				await frames(3)
			if not page() is TabletScreen or (page() as TabletScreen).page != p[0]:
				fail("%s does not turn to %s" % [KeyMap.name_of(p[2]), p[1]])
				break
		await tap(KEY_TAB)
		await frames(30)
		if not g.stack.is_empty():
			fail("Tab does not put the tablet away")
	await shut()
	for hook: String in ["station_plan", "research_desk", "trade_kiosk", "storage_crates", "geode_crate", "power_unit", "machine_stand", "laser", "air_filter", "airlock_door",
			"stone_rack", "stone_stack", "order_desk", "save_desk", "tea_rack", "crystal_reader", "drone_stand", "drone_stand_1", "drone_stand_2", "drift_map", "telescope"]:
		var there := false
		for b: CollisionObject3D in g.room.find_children("*", "CollisionObject3D", true, false):
			there = there or (b.has_meta("interact_id") and b.get_meta("interact_id") == hook and b.collision_layer != 0)
		if not there or (hook == "airlock_door" or hook == "crystal_reader") and not g.state.waiting().is_empty():
			continue
		if not await use(hook):
			continue
		await frames(20)
		if g.scope.open:
			await tap(KEY_Q)
			await frames(40)
			if g.scope.open:
				fail("Q does not leave the telescope")
		if hook == "crystal_reader":
			await frames(30 * 8)
		if g.room.film.playing:                              # the bolt is still loose
			await tap(KEY_ESCAPE)
		if g.room.work.open:                                # every tab of the hand book, then Esc
			for tab in ["Tab_parts", "Tab_computer", "Tab_repair"]:
				await push(g.room.work.book.root.find_child(tab, true, false), tab)
			await tap(KEY_ESCAPE)
			await frames(40)
			if g.room.work.open or not g.stack.is_empty():
				fail("Esc does not close the hand book")
		await shut()
		say("used %s" % hook)


func _save_and_load() -> void:
	if g.room.visit.is_open():
		return
	await tap(KEY_ESCAPE)
	await frames(8)
	if not page() is PauseScreen:
		fail("Esc does not pause")
		return
	await push(button("save"), "Kaydet")
	await frames(6)
	var slot: Button
	for b: Button in page().find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and slot == null and words(b) in ["Kaydet", "Üstüne yaz"]:
			slot = b
	await push(slot, "a slot")
	await tap(KEY_ESCAPE)
	await frames(6)
	var money := g.state.money
	await push(button("menu"), "Ana menü")
	await frames(20)
	if not page() is MainMenu:
		fail("no cover after leaving")
		return
	await push(button("continue"), "Devam et")
	await frames(20)
	if g.in_menu or g.state.money != money:
		fail("the save did not come back")
	else:
		say("saved, left and came back")
