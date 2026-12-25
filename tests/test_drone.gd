extends RefCounted
## The drone the player flies (scripts/station/drone_station.gd), the belt it
## flies through, its scanner and claws, and the rules around it: wear,
## breakdowns, parts, drones that fly on their own. Headless.

const STEP := 1.0 / 60.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _room(state: GameState) -> WorkshopRoom:
	var r := (load("res://scenes/workshop_room.tscn") as PackedScene).instantiate() as WorkshopRoom
	r.state = state
	_tree().root.add_child(r)
	r.flight.set_process(false)
	return r


func _until(f: DroneStation, seconds: float, done: Callable) -> bool:
	for i in int(seconds / STEP):
		f.step(STEP)
		if done.call():
			return true
	return false


## Out of the hatch, until the player has it.
func _launch(r: WorkshopRoom) -> bool:
	r.flight.enter()
	return _until(r.flight, 8.0, func() -> bool: return r.flight.mode == DroneStation.Mode.FLY)


## In front of a stone, on the free side of what it lies on.
func _place_before(f: DroneStation, s: Dictionary, back := 2.0) -> void:
	var goal: Vector3 = s["at"]
	var n: Vector3 = f.belt.near(goal, 2.0).get("n", Vector3.BACK)
	f.at = goal + n * back
	f.vel = Vector3.ZERO
	var to := goal - f.at
	f.yaw = atan2(-to.x, -to.z)
	f.pitch = asin(clampf(to.normalized().y, -1.0, 1.0))
	f.facing = Vector2(f.yaw, f.pitch)


func test_the_pieces_turn_where_blender_put_them() -> bool:
	var src := FileAccess.get_file_as_string("res://tools/blender/build_drone.py")
	src = src.substr(src.find("\nMOUNTS = {"), 900)
	var rx := RegEx.create_from_string("\"(\\w+)\": \\((-?[\\d.]+), (-?[\\d.]+), (-?[\\d.]+)\\)")
	var seen := 0
	var ok := true
	for m in rx.search_all(src.left(src.find("}"))):
		seen += 1
		var at := Vector3(float(m.get_string(2)), float(m.get_string(3)), float(m.get_string(4)))
		ok = _check(DroneModel.MOUNTS.has(m.get_string(1)) and at.distance_to(DroneModel.MOUNTS[m.get_string(1)]) < 0.0005, "%s is at %s in Blender" % [m.get_string(1), at]) and ok
	return _check(seen == DroneModel.MOUNTS.size(), "found %d of %d places" % [seen, DroneModel.MOUNTS.size()]) and ok


func test_a_flight_out_and_home() -> bool:
	var state := GameState.new(4)
	var r := _room(state)
	var f := r.flight
	var over := [0]
	f.closed.connect(func() -> void: over[0] += 1)
	var ok := _check(f.stand.model != null, "the drone is not on its stand")
	var said := func() -> String: return f.stand.screen.status()[0]
	f.enter()
	ok = _check(said.call() == "Kapağa iniyor", "the computer beside it says %s" % said.call()) and ok
	ok = _check(_until(f, 8.0, func() -> bool: return f.mode == DroneStation.Mode.FLY), "the drone does not get out") and ok
	ok = _check(said.call() == "Dışarıda", "out there the computer says %s" % said.call()) and ok
	ok = _check(r.player.busy and f.stand.model == null and state.drone_out and r.camera.environment != null and not r.light.sun.visible, "outside is not outside") and ok
	var from := f.at
	f.wish = Vector3(0, 0, -1)
	for i in 120:
		f.step(STEP)
	ok = _check(f.at.distance_to(from) > 8.0, "W does not fly: %.1f m" % f.at.distance_to(from)) and ok
	# Q counts with W still held; only a new push takes the drone back
	f.call_home()
	for i in 10:
		f.step(STEP)
	ok = _check(f.mode == DroneStation.Mode.HOME, "Q does nothing while W is held") and ok
	f.wish = Vector3.ZERO
	f.step(STEP)
	f.wish = Vector3(0, 0, -1)
	f.step(STEP)
	ok = _check(f.mode == DroneStation.Mode.FLY, "the pilot cannot take it back") and ok
	f.wish = Vector3.ZERO
	f.call_home()
	ok = _check(_until(f, 25.0, func() -> bool: return f.stand.model != null) and said.call() == "Geri geldi", "on its lift again, the computer says %s" % said.call()) and ok
	ok = _check(_until(f, 8.0, func() -> bool: return not f.is_open()) and said.call() == "Uçuşa hazır", "it does not come home (%s)" % said.call()) and ok
	ok = _check(over[0] == 1 and not r.player.busy and f.stand.model != null and f.belt == null and not state.drone_out and r.camera.environment == null and r.light.sun.visible, "the hall is not as it was") and ok
	ok = _check(state.stats["flights"] == 1 and f.stand.model.position.distance_to(Vector3.ZERO) < 2.0, "the flight does not count") and ok
	# out a second time: everything is lit again
	state.drones[0]["cell"] = 1.0
	ok = _check(_launch(r) and f.sun.visible and f.sun.light_cull_mask == BeltField.LAYER and f.model.headlight.light_cull_mask == BeltField.LAYER and f.hull.glow.light_cull_mask == BeltField.LAYER, "the second flight is dark") and ok
	r.free()
	return ok


## Whoever flies the drone sits at its desk: it walks there from where the
## player stands, takes the sticks, can be seen through the window from out
## there, and is back at the player's place when the drone is home.
func test_the_pilot_sits_at_the_desk_and_is_seen_from_outside() -> bool:
	var ok := true
	for start: Vector3 in [Vector3(-3.35, 0, -2.75), Vector3(-5.3, 0, -2.9), Vector3(-4.3, 0, -2.4)]:
		var r := _room(GameState.new(4))
		var f := r.flight
		var p := r.player
		var b := p.body
		p.position = start
		p.look_at_point(Vector3(-4.32, 0.9, -4.4))
		p.facing = p.yaw + PI
		b.place(start, p.facing)
		var leap := [0.0]
		var was := [b.head_point()]
		var count := func() -> void:
			leap[0] = maxf(leap[0], b.head_point().distance_to(was[0]))
			was[0] = b.head_point()
		f.enter()
		ok = _check(_until(f, 8.0, func() -> bool: count.call(); return f.mode == DroneStation.Mode.FLY), "the drone does not get out") and ok
		ok = _check(leap[0] < 0.075, "on its way to the seat the figure leaps %.0f mm" % (leap[0] * 1000.0)) and ok
		for i in 40: f.step(STEP)
		var seat := (r.props.pieces["PilotSeat"] as Node3D).position
		var head := b.head_point()
		ok = _check(Vector2(head.x - seat.x, head.z - seat.z).length() < 0.35 and head.y > 1.05 and head.y < 1.40, "from %s: the head is at %s, the seat at %s" % [start, head, seat]) and ok
		ok = _check(absf(wrapf(b.heading - PI, -PI, PI)) < 0.02, "it does not look out of the window") and ok
		var desk := (r.props.pieces["DroneDesk"] as Node3D).transform
		for s: String in ["l", "r"]:
			var sk := b.skeleton
			var in_room := b.transform * (sk.global_transform.affine_inverse() * sk.global_transform)
			var finger := in_room * sk.get_bone_global_pose(sk.find_bone("middle2_" + s)).origin
			var stick := desk * (PilotPlace.STICK * Vector3(1.0 if s == "r" else -1.0, 1, 1))
			ok = _check(finger.distance_to(stick) < 0.07, "%s: the fingers are %.0f mm from the stick" % [s, finger.distance_to(stick) * 1000.0]) and ok
			var boot := in_room * sk.get_bone_global_pose(sk.find_bone("foot_" + s)).origin
			ok = _check(boot.y > 0.10 and boot.y < 0.25, "%s: the boot is %.2f m up" % [s, boot.y]) and ok
		# from the drone: whole, not faded out, and behind the glass
		p._process(STEP)
		ok = _check(b.visible and b.body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and b.body.visibility_range_end > 60.0, "nobody is seen in there") and ok
		for from: Vector3 in [Vector3(-4.0, 1.6, -9.0), Vector3(-2.5, 2.2, -16.0), Vector3(-6.0, 2.6, -14.0)]:
			var k := (Hangar.WIN_Z - from.z) / (head.z - from.z)
			var at := from.lerp(head, k)
			ok = _check(at.x > Hangar.WINDOWS[0].x + 0.16 and at.x < Hangar.WINDOWS[0].y - 0.16 and absf(at.y - Hangar.WIN_CY) < Hangar.FRAME.y * 0.5 - 0.10, "from %s the frame hides the face (%s)" % [from, at]) and ok
		f.call_home()
		f.call_home()
		leap[0] = 0.0
		ok = _check(_until(f, 12.0, func() -> bool: count.call(); return not f.is_open()), "it does not come home") and ok
		ok = _check(leap[0] < 0.075, "on its way back the figure leaps %.0f mm" % (leap[0] * 1000.0)) and ok
		ok = _check(Vector2(b.position.x - start.x, b.position.z - start.z).length() < 0.03 and not p.led, "afterwards it stands at %s, led %s" % [b.position, p.led]) and ok
		var here := b.position
		for i in 30: p._process(STEP)
		ok = _check(b.position.distance_to(here) < 0.03 and b._sits == 0.0 and b.head_point().y > 1.55, "the figure does not stay with the player") and ok
		r.free()
	return ok


func test_the_claws_bring_stones_home() -> bool:
	var state := GameState.new(4)
	state.bin.clear()
	var r := _room(state)
	var f := r.flight
	var ok := _launch(r)
	var want := int(f.numbers["cage"])
	var had := state.on_bench.size()                          # the bench helps itself from the bin
	for i in want:
		var s: Dictionary = f.belt.stones[i]
		_place_before(f, s)
		f.step(STEP)
		ok = _check(not f.aim.is_empty(), "stone %d is not seen from two metres" % i) and ok
		var have := f.cage.size()
		f.pressing = true
		ok = _check(_until(f, 4.0, func() -> bool: return not f._coming.is_empty()), "stone %d is not taken" % i) and ok
		if not f._coming.is_empty():
			var off := (f._coming["from"] as Transform3D).origin.distance_to(DroneModel.MOUTH)
			ok = _check(off < 0.07, "stone %d is %.2f m beside the claws when they have it" % [i, off]) and ok
		ok = _check(_until(f, 3.0, func() -> bool: return f.cage.size() > have), "stone %d never reaches the cage" % i) and ok
	ok = _check(f.cage.size() == want and state.on_board == want and f.model.cargo.size() == want, "%d stones in the cage" % f.cage.size()) and ok
	_place_before(f, f.belt.stones[0])
	f.step(STEP)
	ok = _check(f.aim.is_empty(), "a full cage still takes stones") and ok
	f.call_home()
	f.call_home()                                             # Q twice: at once
	ok = _check(_until(f, 12.0, func() -> bool: return not f.is_open()), "it does not come home") and ok
	var home := state.bin.size() + state.on_bench.size() - had
	ok = _check(home == want and state.stats["caught"] == want and f.cage.is_empty() and state.on_board == 0, "%d stones came home" % home) and ok
	r.free()
	return ok


## The rubber tips meet the skin of light and heavy stones of every kind, and
## nothing else of the claws goes into them.
func test_the_claws_hold_a_stone_by_its_sides() -> bool:
	var ok := true
	var m := DroneModel.new()
	_tree().root.add_child(m)
	m.build()
	for shell: String in GeodeBench.SHELL_NAMES:
		for r: float in [BeltField.STONE_R.x, BeltField.STONE_R.y]:
			var stone := HangarProps.whole_geode(shell, r, 40)
			m.hull.add_child(stone)
			stone.position = DroneModel.mouth()
			m.feel(stone)
			m.reach(1.0, 1.0)
			var skin := _points(stone)
			for s: String in ["L", "R"]:
				var elbow := m.joints["Elbow" + s] as Node3D
				var tip := elbow.global_transform * Vector3(DroneModel.TIP.x * (1.0 if s == "L" else -1.0), 0, -DroneModel.TIP.y)
				var near := INF
				for v in skin:
					near = minf(near, v.distance_to(tip))
				ok = _check(near < 0.022, "%s %.3f: tip %s is %.3f m off the stone" % [shell, r, s, near]) and ok
				var deep := INF
				for v in _points(m.pieces["Jaw" + s]):
					deep = minf(deep, v.distance_to(stone.global_position))
				ok = _check(deep > r * 0.88, "%s %.3f: jaw %s is %.3f m from its middle" % [shell, r, s, deep]) and ok
			stone.free()
	m.free()
	return ok


## On its way into the cage a stone goes through neither the hull nor the ones
## that lie there.
func test_a_stone_goes_into_the_cage_the_free_way() -> bool:
	var ok := true
	var m := DroneModel.new()
	_tree().root.add_child(m)
	m.build()
	var body := _points(m.pieces["DroneBody"])
	for parts: Array in [[], ["big_cage"]]:
		m.fit(parts)
		for i in int(DroneData.numbers(parts, "")["cage"]):
			var before := DroneModel.MOUTH
			for step in 26:
				var p := m.hand_over(step / 25.0, m.cargo_place(i))
				ok = _check(p.distance_to(before) < 0.10, "stone %d jumps at %d" % [i, step]) and ok
				before = p
				for j in i:
					ok = _check(p.distance_to(m.cargo_place(j)) > DroneModel.STONE * 2.0 - 0.015, "stone %d goes through %d" % [i, j]) and ok
				if i > 0 or step % 5 > 0:
					continue
				var free := INF
				for v in body:
					free = minf(free, v.distance_squared_to(p))
				ok = _check(sqrt(free) > DroneModel.STONE * 0.95, "the stone is %.3f m from the hull at %d" % [sqrt(free), step]) and ok
			ok = _check(before.distance_to(m.cargo_place(i)) < 0.001 and m.open < 0.01, "stone %d does not arrive" % i) and ok
	m.free()
	return ok


func _points(of: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var all := of.find_children("*", "MeshInstance3D", true, false)
	if of is MeshInstance3D:
		all.append(of)
	for mi: MeshInstance3D in all:
		for i in mi.mesh.get_surface_count():
			out.append_array(mi.global_transform * (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	return out


## Both cages fill from the back, so no stone goes through another on its way
## in, and none lies in another or sticks out.
func test_the_cage_fills_from_the_back() -> bool:
	var ok := true
	var m := DroneModel.new()
	_tree().root.add_child(m)
	m.build()
	for parts: Array in [[], ["big_cage"]]:
		m.fit(parts)
		var many := int(DroneData.numbers(parts, "")["cage"])
		var cage := m.pieces["CageLong" if many > 3 else "DroneCage"] as MeshInstance3D
		var box := m.hull.global_transform.affine_inverse() * cage.global_transform * cage.mesh.get_aabb()
		for i in many:
			var p := m.cargo_place(i)
			ok = _check(box.grow(0.02).encloses(AABB(p - Vector3.ONE * DroneModel.STONE, Vector3.ONE * DroneModel.STONE * 2.0)), "stone %d of %d sticks out of the cage" % [i, many]) and ok
			for j in i:
				var q := m.cargo_place(j)
				ok = _check(p.distance_to(q) > DroneModel.STONE * 2.0 - 0.01, "stones %d and %d lie in each other" % [i, j]) and ok
				ok = _check(p.z < q.z + 0.03, "stone %d has to pass stone %d" % [i, j]) and ok
	m.free()
	return ok


## The owner's wish: for three to five seconds the stones are easy to see.
func test_the_scanner_shows_the_stones_for_a_few_seconds() -> bool:
	var state := GameState.new(4)
	var r := _room(state)
	var f := r.flight
	var ok := _launch(r)
	f.step(STEP)
	var cell: float = state.drones[0]["cell"]
	f.scan()
	ok = _check(f.belt.is_scanning() and float(state.drones[0]["cell"]) < cell, "nothing goes out") and ok
	var lit := {}
	for i in int(2.0 / STEP):
		f.step(STEP)
		for s in f.belt.stones:
			if float(s["seen"]) > 0.0:
				lit[s["at"]] = true
	var reach := float(f.numbers["scan"])
	var there := f.belt.stones.filter(func(s: Dictionary) -> bool: return f.at.distance_to(s["at"]) < reach - 1.0)
	ok = _check(there.size() >= 3 and lit.size() >= there.size(), "%d of %d stones light up" % [lit.size(), there.size()]) and ok
	for i in int(6.0 / STEP):
		f.step(STEP)
	ok = _check(f.belt.stones.all(func(s: Dictionary) -> bool: return float(s["seen"]) <= 0.0) and f.belt.stones.any(func(s: Dictionary) -> bool: return s["known"]), "they glow for ever") and ok
	for parts: Array in [[], ["wide_eye"]]:
		var n := DroneData.numbers(parts)
		ok = _check(n["shown"] >= 3.0 and n["shown"] <= 5.0, "they glow for %.1f s" % n["shown"]) and ok
	ok = _check(DroneData.numbers(["wide_eye"])["scan"] > DroneData.numbers([])["scan"], "the wide eye sees no farther") and ok
	r.free()
	return ok


func test_boulders_and_the_ship_are_solid() -> bool:
	var state := GameState.new(4)
	var r := _room(state)
	var f := r.flight
	var ok := _launch(r)
	for seed_value: int in [3, 0]:                             # 3: a boulder with a deep dip on the way; 0: any
		var belt := BeltField.new()
		f.belt.get_parent().add_child(belt)
		belt.build("akinti", [], seed_value)
		f.belt.queue_free()
		f.belt = belt
		var near := belt.rocks.filter(func(q: Dictionary) -> bool: return q["near"] and float(q["size"]) > 2.0)
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return DroneStation.HOME.distance_to(a["at"]) < DroneStation.HOME.distance_to(b["at"]))
		for k in 2:
			var rock: Dictionary = near[k]
			var at: Vector3 = rock["at"]
			f.at = at + (DroneStation.HOME - at).normalized() * (float(rock["size"]) * 1.7 + 3.0)
			while float(belt.near(f.at, 4.0).get("d", 9.0)) < 1.5:       # not out of another one
				f.at += Vector3(0, 0.5, 0)
			f.vel = Vector3.ZERO
			var worst := INF
			for i in 120:
				var to := at - f.at
				f.yaw = atan2(-to.x, -to.z)
				f.pitch = asin(clampf(to.normalized().y, -1.0, 1.0))
				f.wish = Vector3(0, 0, -1)
				f.boost = true
				f.step(STEP)
				worst = minf(worst, float(belt.near(f.at, 6.0).get("d", 9.0)))
			ok = _check(worst > DroneModel.LENGTH * 0.8, "it sinks %.2f m into boulder %d (%d)" % [DroneModel.LENGTH - worst, k, seed_value]) and ok
	for from: Vector3 in [Vector3(6, 2.5, -13), Vector3(14, 0, 1), Vector3(0, 12, 0), Vector3(0, -5.0, 1)]:
		f.at = from
		f.vel = Vector3.ZERO
		f.wish = Vector3(0, 0, -1)
		var to := Vector3(0, 0, 1) - from
		f.yaw = atan2(-to.x, -to.z)
		f.pitch = asin(clampf(to.normalized().y, -1.0, 1.0))
		for i in 200:
			f.step(STEP)
			ok = _check(not ShipHull.HALL.has_point(f.at), "it flies into the ship from %s" % from) and ok
			if not ok:
				break
	# down onto the ground at full speed, on a flat place, a slope and into the crack
	for over: Vector2 in [Vector2(-3, -20), Vector2(-30, -26), Vector2(4, -43), Vector2(30, -50)]:
		f.at = Vector3(over.x, MoonGround.height(over.x, over.y) + 7.0, over.y)
		f.vel = Vector3.ZERO
		f.yaw = 0.3
		f.pitch = -1.25
		f.wish = Vector3(0, 0, -1)
		f.boost = true
		var least := INF
		for i in 150:
			f.step(STEP)
			least = minf(least, f.at.y - MoonGround.height(f.at.x, f.at.z))
		ok = _check(least > 0.12, "it sinks into the ground at %s: %.2f m" % [over, least]) and ok
		var eye := r.camera.position
		ok = _check(eye.y > MoonGround.height(eye.x, eye.z) + 0.02, "the picture is taken from under the ground at %s" % over) and ok
	r.free()
	return ok


## It leaves by one hatch and comes back in by the one beside it, and each has
## its name over it.
func test_one_hatch_out_and_one_in() -> bool:
	var state := GameState.new(4)
	var r := _room(state)
	var f := r.flight
	f.enter()
	var ok := _check(_until(f, 8.0, func() -> bool: return f.mode == DroneStation.Mode.LAUNCH and f._cut and f._t > 0.7), "it does not start")
	ok = _check(absf(f.at.x - ShipHull.HATCH.x) < 0.3 and f.hull.flap.rotation_degrees.x < -60.0 and f.hull.gate.rotation_degrees.x > -1.0, "it leaves at %s, flaps %d and %d" % [f.at, f.hull.flap.rotation_degrees.x, f.hull.gate.rotation_degrees.x]) and ok
	ok = _check(_until(f, 8.0, func() -> bool: return f.mode == DroneStation.Mode.FLY), "the drone does not get out") and ok
	f.at = DroneStation.HOME + Vector3(-3.0, 1.0, -16.0)
	f._flown = 9.0
	f.call_home()
	ok = _check(_until(f, 25.0, func() -> bool: return f.mode == DroneStation.Mode.DOCK and not f._cut and f._t > DroneStation.DOCK_OUT * 0.93), "it does not come back") and ok
	ok = _check(absf(f.at.x - ShipHull.GATE.x) < 0.3 and f.hull.gate.rotation_degrees.x < -60.0 and f.hull.flap.rotation_degrees.x > -1.0, "it comes in at %s, flaps %d and %d" % [f.at, f.hull.flap.rotation_degrees.x, f.hull.gate.rotation_degrees.x]) and ok
	var src := FileAccess.get_file_as_string("res://tools/blender/build_hull.py")
	ok = _check(src.contains("\"DRON ÇIKIŞI\"") and src.contains("\"DRON GİRİŞİ\"") and src.contains("HATCH = (%.1f, %.2f" % [ShipHull.HATCH.x, ShipHull.HATCH.y]) and src.contains("ENTRY_X = %.2f" % ShipHull.GATE.x), "the hatches are elsewhere in Blender") and ok
	r.free()
	return ok


## A room built after the first flight stands there, and is solid, the next time.
func test_a_new_room_is_seen_from_outside() -> bool:
	var state := GameState.new(4)
	var r := _room(state)
	r.outside.build()
	var before := r.outside.hull.boxes().size()
	var ok := _check(r.outside.hull.get_node_or_null("Shell_depo") == null, "the storage room is there before it is built")
	state.rooms["depo"] = Vector2i(2, 0)
	r.rooms.add_room("depo", Vector2i(2, 0))
	r.outside.build()
	var shell := r.outside.hull.get_node_or_null("Shell_depo") as Node3D
	ok = _check(shell != null and shell.position.is_equal_approx(RoomSets.centre(Vector2i(2, 0))), "the new room is missing outside") and ok
	ok = _check(r.outside.hull.boxes().size() > before and r.outside.hull.boxes().any(func(b: AABB) -> bool: return b.has_point(RoomSets.centre(Vector2i(2, 0)) + Vector3(0, 1.2, 0))), "one can fly through it") and ok
	r.outside.build()
	ok = _check(r.outside.hull.find_children("Shell_depo*", "", false, false).size() == 1, "it stands there twice") and ok
	r.free()
	return ok


## From the drone the ship is seen whole: no wall of the hall pokes through it.
func test_the_hall_stays_inside_the_ship() -> bool:
	var src := FileAccess.get_file_as_string("res://tools/blender/build_hull.py")
	src = src.substr(src.find("\nSHAPE = ["), 300)
	var skin := PackedVector2Array()
	for m in RegEx.create_from_string("\\((-?[\\d.]+), (-?[\\d.]+)\\)").search_all(src.left(src.find("]"))):
		skin.append(Vector2(float(m.get_string(1)), float(m.get_string(2))))
	var ok := _check(skin.size() == 8, "the outline has %d corners" % skin.size())
	var r := _room(GameState.new(4))
	var tight := Geometry2D.offset_polygon(skin, -0.12)[0]                 # the ends of the ship are round
	for g in r.hangar.get_children():
		if g == r.hangar.space:
			continue
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			var worst := Vector3.INF
			for v in mi.mesh.get_faces():
				var p := mi.global_transform * v
				if not Geometry2D.is_point_in_polygon(Vector2(p.x, p.y), tight):
					worst = p
			ok = _check(not worst.is_finite(), "%s/%s stands out of the ship at %s" % [g.name, mi.name, worst]) and ok
	r.free()
	return ok


func test_an_empty_battery_brings_it_home() -> bool:
	var state := GameState.new(4)
	var r := _room(state)
	var f := r.flight
	var ok := _launch(r)
	f.at = DroneStation.HOME + Vector3(0, 0.4, -24)
	f.cage.append(state.roll_geode())
	state.drones[0]["cell"] = 0.002
	f.wish = Vector3(0, 0, -1)
	ok = _check(_until(f, 2.0, func() -> bool: return f.mode == DroneStation.Mode.HOME), "an empty battery changes nothing") and ok
	f.wish = Vector3.ZERO
	ok = _check(_until(f, 40.0, func() -> bool: return not f.is_open()), "it stays out there") and ok
	ok = _check(state.stats["caught"] == 1, "the stone on board is lost") and ok
	ok = _check(f.refusal() != "", "it starts with an empty battery") and ok
	for i in 40:
		state.tick(1.0)
	ok = _check(float(state.drones[0]["cell"]) > 0.95 and f.refusal() == "", "the stand does not charge it") and ok
	while state.bin_room() > 0:
		state.add_geode(state.roll_geode())
	ok = _check(f.refusal() != "", "it starts though the bin is full") and ok
	r.free()
	return ok


## In every stretch of the belt: the way out is free and no stone is out of reach.
func test_every_stone_in_the_belt_can_be_reached() -> bool:
	var ok := true
	var state := GameState.new(4)
	for zone: String in BeltField.LOOK:
		for seed_value in range(3, 15):
			var infos := []
			for i in BeltField.STONES:
				infos.append(state.roll_geode())
			var b := BeltField.new()
			_tree().root.add_child(b)
			b.build(zone, infos, seed_value)
			ok = _check(b.clear_way(DroneStation.HOME, DroneStation.HOME + Vector3(0, 0.4, -26), 3.0) >= 1.0, "%s %d: something stands before the hatch" % [zone, seed_value]) and ok
			ok = _check(b.stones.size() >= BeltField.STONES - 1, "%s %d: only %d stones" % [zone, seed_value, b.stones.size()]) and ok
			var close := 0
			# nothing hangs in the air, and there are some on every side of the ship
			var sides := {"before": 0, "behind": 0, "left": 0, "right": 0}
			for s in b.stones:
				var ground := b.near(s["at"], 1.0)
				ok = _check(not ground.is_empty() and float(ground["d"]) < 0.2, "%s %d: a stone in the air at %s" % [zone, seed_value, s["at"]]) and ok
				ok = _check(not b._by_the_ship(s["at"], 2.0), "%s %d: a stone under the ship" % [zone, seed_value]) and ok
				var rel: Vector3 = s["at"] - BeltField.MIDDLE
				sides[("behind" if rel.z > 0.0 else "before") if absf(rel.z) > absf(rel.x) else ("left" if rel.x < 0.0 else "right")] += 1
			ok = _check(sides.values().min() >= 1 and sides["behind"] + sides["left"] + sides["right"] >= 6, "%s %d: %s" % [zone, seed_value, sides]) and ok
			for q in b.rocks:
				ok = _check((q["at"] as Vector3).y - MoonGround.height(q["at"].x, q["at"].z) < float(q["size"]) * 1.3, "%s %d: a boulder in the air at %s" % [zone, seed_value, q["at"]]) and ok
			for s in b.stones:
				var at: Vector3 = s["at"]
				if at.distance_to(DroneStation.HOME) < 36.0:
					close += 1
				var ground := b.near(at, 1.0)
				var out: Vector3 = ground.get("n", Vector3.UP)
				var place := at + out * DroneModel.MOUTH.length()
				ok = _check(float(b.near(place, 1.0).get("d", 1.0)) > DroneModel.LENGTH * 0.7, "%s %d: no room for the claws at %s" % [zone, seed_value, at]) and ok
				ok = _check(at.distance_to(DroneStation.HOME) < DroneStation.SIGNAL - 6.0, "%s %d: a stone beyond the signal" % [zone, seed_value]) and ok
			ok = _check(close >= 4, "%s %d: only %d stones close by" % [zone, seed_value, close]) and ok
			b.free()
	return ok


## From behind the ship and from both its sides Q brings the drone home: over
## the roof, not through it.
## From behind the ship, from the side where the mast stands in the way, from
## under the stair and from above the roof.
func test_it_comes_home_from_everywhere() -> bool:
	var r := _room(GameState.new(4))
	var f := r.flight
	var ok := _launch(r)
	for from: Vector3 in [Vector3(0, -3, 45), Vector3(38, -3, 8), Vector3(-30, -3, 22), Vector3(3, -4.6, 13), Vector3(0.5, 9, 3),
			Vector3(-29.3, -2.9, -8.9), Vector3(-55.1, -3.5, -12.4), Vector3(2.3, -2.4, 9.2)]:
		f.mode = DroneStation.Mode.FLY
		f.at = from
		f.at.y = maxf(from.y, MoonGround.height(from.x, from.z) + 1.0)
		f.vel = Vector3.ZERO
		f.call_home()
		var knocks := 0
		for i in int(60.0 / STEP):
			var was := f.knock
			f.step(STEP)
			knocks += 1 if f.knock > was else 0
			if f.mode != DroneStation.Mode.HOME:
				break
		ok = _check(f.mode == DroneStation.Mode.DOCK, "from %s it hangs at %s" % [from, f.at]) and ok
		ok = _check(knocks <= 1, "from %s it knocks %d times against something" % [from, knocks]) and ok
	r.free()
	return ok


func test_things_break_only_after_the_first_lesson() -> bool:
	var s := GameState.new(7)
	var ok := _check(s.wear_drone(0, 5.0) == "" and s.drones[0]["fault"] == "", "it breaks before the player knows how to mend it")
	s.break_drone(0, "jet")
	ok = _check(s.drones[0]["fault"] == "jet" and s.has_flag("repairs") and not s.drone_whole(0), "a broken drone is whole") and ok
	s.mend_drone(0)
	ok = _check(s.drone_whole(0) and s.stats["mended"] == 1, "the repair does not count") and ok
	var last := "jet"
	for i in 12:
		var kind := s.wear_drone(0, 3.0)
		ok = _check(DroneData.FAULTS.has(kind) and kind != last, "%s twice in a row" % kind) and ok
		last = kind
		s.mend_drone(0)
	# every fault can be felt, none of them grounds the drone
	var whole := DroneData.numbers([])
	for kind: String in DroneData.FAULTS:
		var n := DroneData.numbers([], kind)
		ok = _check(n["speed"] > 4.0 and n["battery"] > 50.0 and n["cage"] == whole["cage"], "%s grounds the drone" % kind) and ok
		ok = _check(kind == "lens" or n != whole, "%s changes nothing" % kind) and ok
	ok = _check(DroneData.numbers(["dust_caps"])["wear"] < whole["wear"], "dust caps keep nothing out") and ok
	return ok


func test_parts_are_bought_mounted_and_felt() -> bool:
	var s := GameState.new(7)
	s.money = 5000
	var ok := true
	for id: String in DroneData.SHELF:
		ok = _check(not s.sells_part(id) and not s.buy_part(id), "%s is sold before its card" % id) and ok
	s.research.assign(ResearchData.NODES.keys())
	s.flags["drone_two"] = true
	for id: String in DroneData.SHELF:
		var before := s.money
		ok = _check(s.buy_part(id) and s.money == before - int(DroneData.info(id)["price"]), "%s cannot be bought" % id) and ok
		ok = _check(not s.sells_part(id), "a second %s for one drone" % id) and ok
	ok = _check(s.set_auto(0, true) == false, "a drone without the card flies by itself") and ok
	var plain := s.trip_time(0)
	for id: String in DroneData.SHELF:
		ok = _check(s.mount_part(0, id) and not s.mount_part(0, id), "%s goes on twice" % id) and ok
	ok = _check(s.parts.is_empty() and s.trip_time(0) < plain and s.set_auto(0, true) and s.drone_works(0), "the parts change nothing") and ok
	# a drone from the box: nothing works before the last piece is on
	s.rooms[Vector2i(-1, 0)] = "dron"
	ok = _check(s.buy_kit() and s.drones.size() == 2 and not s.drone_whole(1), "the box holds a finished drone") and ok
	for i in DroneData.KIT.size():
		ok = _check(s.build_piece(1, DroneData.KIT[i]) == (i == DroneData.KIT.size() - 1), "piece %d ends it" % i) and ok
	return _check(s.drone_whole(1) and s.part_wanted("wide_eye") == 1, "the new drone lacks something") and ok


func test_a_drone_comes_back_from_the_file() -> bool:
	var s := GameState.new(7)
	s.flags["repairs"] = true
	s.break_drone(0, "claw")
	s.drones[0]["parts"].append("big_cage")
	s.drones[0]["cell"] = 0.4
	s.add_drone()
	s.build_piece(1, "cage")
	s.parts.append("wide_eye")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	var ok := _check(back.drones.size() == 2 and back.drones[0]["fault"] == "claw" and back.drones[0]["parts"] == ["big_cage"] and is_equal_approx(back.drones[0]["cell"], 0.4), "the first drone changed: %s" % [back.drones[0]])
	ok = _check(back.drones[1]["missing"].size() == DroneData.KIT.size() - 1 and back.parts == ["wide_eye"], "the box or the part is lost") and ok
	# games from before the player could fly it
	for old: Dictionary in [{}, {"dron": true}, {"dron": true, "drone_two": true}]:
		var d := GameState.new(7).to_dict()
		d.erase("drones")
		d.erase("parts")
		if old.has("dron"):
			d["rooms"] = GameState.new(7).to_dict()["rooms"]
			var t := GameState.new(7)
			t.rooms[Vector2i(-1, 0)] = "dron"
			d["rooms"] = t.to_dict()["rooms"]
		if old.has("drone_two"):
			(d["flags"] as Dictionary)["drone_two"] = true
		var g := GameState.from_dict(JSON.parse_string(JSON.stringify(d)))
		ok = _check(g.drones.size() >= 1 and g.drone_whole(0), "an old game has no drone: %s" % old) and ok
		ok = _check(g.drone_count() == old.size(), "an old game with %s has %d drones at work" % [old, g.drone_count()]) and ok
	return ok


## With the autopilot on a drone rides its lift down, comes home with a stone,
## unloads and leaves again; whoever wants to work on it gets it back up.
func test_a_drone_on_its_own_comes_and_goes() -> bool:
	var s := GameState.new(7)
	s.rooms = {Vector2i(-1, 0): "dron"}
	s.flags["drone_two"] = true
	s.bin.clear()
	for i in 2:
		s.add_drone()
	s.drones[1] = DroneData.fresh()
	s.drones[1]["parts"].append("pilot")
	s.set_auto(1, true)
	var r := _room(s)
	r.work.set_process(false)
	for k in r.rooms.stands:
		k.set_process(false)
	var st := r.stand_of(1)
	var box := r.stand_of(2)
	var ok := _check(st != null and box != null and st.model != null and box.crate != null, "the drone room lacks a stand, a drone or its box")
	var run := func(stand: DroneStand, seconds: float) -> void:
		for i in int(seconds / STEP):
			stand.step(STEP)
	s.tick(4.0)
	r.life.step(STEP)
	ok = _check(r.life.drone.visible and r.life.drone.cargo.is_empty() and r.life.drone.position.y < 0.5, "it is not seen leaving: %s" % r.life.drone.position) and ok
	run.call(st, 4.0)
	ok = _check(st.away == 1.0 and not st.model.visible and st.lift.position.y < -1.6 and st.screen.status()[0] == "Dışarıda taş arıyor", "it does not leave: %.2f, %s" % [st.away, st.screen.status()]) and ok
	var had := s.bin.size() + s.on_bench.size()                # the bench helps itself from the bin
	s.tick(12.0)
	r.life.step(STEP)
	ok = _check(not r.life.drone.visible, "it hangs about at the windows") and ok
	s.tick(float(s.drones[1]["trip"]) - GameState.DRONE_REST - 5.0)
	r.life.step(STEP)
	ok = _check(r.life.drone.visible and r.life.drone.cargo.size() == 1 and r.life.drone.position.x > -3.0, "it is not seen coming home: %s" % r.life.drone.position) and ok
	s.tick(6.0)
	run.call(st, 4.0)
	ok = _check(st.away == 0.0 and st.model.visible and st.lift.position.y == 0.0 and st.model.cargo.size() == 1 and s.bin.size() + s.on_bench.size() == had, "it does not come home with a stone") and ok
	s.tick(GameState.DRONE_REST)
	run.call(st, 4.0)
	ok = _check(st.away == 1.0 and st.model.cargo.is_empty() and s.bin.size() + s.on_bench.size() == had + 1, "the stone does not reach the bin") and ok
	# somebody wants to look at it
	ok = _check(r.work.begin(1) and r.work.targets().is_empty(), "it cannot be called up") and ok
	for i in int(6.0 / STEP):
		st.step(STEP)
		r.work.step(STEP)
	ok = _check(st.away == 0.0 and r.work.is_still() and s.held_drone == 1 and not s.drone_away(1), "it does not stay for the work") and ok
	r.work.leave()
	for i in int(6.0 / STEP):
		st.step(STEP)
		r.work.step(STEP)
	ok = _check(not r.work.open and s.held_drone == -1 and st.away == 1.0, "it does not go back to work") and ok
	# a full bin keeps it at home
	while s.bin_room() > 0:
		s.add_geode(s.roll_geode())
	run.call(st, 4.0)
	ok = _check(st.away == 0.0 and st.model.cargo.is_empty() and st.screen.status()[0] == "Cevher kutusu dolu", "it flies with a full bin") and ok
	# the box is empty once every piece is on
	for p: String in DroneData.KIT:
		s.build_piece(2, p)
	box.refresh()
	ok = _check(box.crate == null and s.drone_whole(2), "the box stays") and ok
	r.free()
	return ok


## The names of found stones stand beside their rings and cover nothing: not
## one another, not another ring, not the instruments.
func test_names_of_found_stones_cover_nothing() -> bool:
	var r := _room(GameState.new(5))
	var hud := DroneHud.new()
	r.flight.add_child(hud)
	hud.setup(r.flight)
	hud.root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.root.size = Vector2(1280, 720)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var ok := true
	var stood := 0
	for look in 60:
		hud._labels.clear()
		hud._spots.clear()
		hud._taken = hud._instruments()
		var at: Array[Vector2] = []
		while at.size() < 6:
			var p := Vector2(rng.randf_range(20, 1260), rng.randf_range(90, 700))
			if not hud._instruments().any(func(o: Rect2) -> bool: return o.has_point(p)):
				at.append(p)
				hud._taken.append(Rect2(p - Vector2(21, 21), Vector2(42, 42)))
		for i in at.size():
			var box := hud._room_for(i, at[i], 21.0, Vector2(92, 44))
			if not box.has_area():
				continue
			stood += 1
			ok = _check(Rect2(0, 0, 1280, 720).encloses(box), "a name leaves the picture: %s" % box) and ok
			ok = _check(not hud._labels.any(func(o: Rect2) -> bool: return o.intersects(box)), "a name covers another") and ok
			ok = _check(not hud._taken.any(func(o: Rect2) -> bool: return o.intersects(box)), "a name covers a ring or the instruments") and ok
			hud._labels.append(box)
			var spot: int = hud._spots[i]
			var again := hud._labels.pop_back() as Rect2
			hud._room_for(i, at[i], 21.0, Vector2(92, 44))
			ok = _check(hud._spots[i] == spot, "a name jumps about its ring") and ok
			hud._labels.append(again)
	ok = _check(stood > 330, "only %d of 360 stones have a name" % stood) and ok
	r.free()
	return ok


func test_arrows_to_stones_outside_the_picture_cover_nothing() -> bool:
	var r := _room(GameState.new(5))
	var hud := DroneHud.new()
	r.flight.add_child(hud)
	hud.setup(r.flight)
	hud.root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.root.size = Vector2(1280, 720)
	var ok := true
	for size: float in [1.0, 1.15, 1.3]:
		UiKit.text_scale = size
		var frame := hud._frame()
		var mid := frame.get_center()
		var drone := Rect2(543, 429, 194, 136)
		hud._labels = [Rect2(1100, 300, 120, 50), Rect2(50, 330, 100, 46)] as Array[Rect2]
		var all := hud._labels + hud._instruments() + ([drone] as Array[Rect2])
		var last := Vector2.INF
		var jumps := 0
		var stood := 0
		for i in 1440:
			var dir := Vector2.RIGHT.rotated(TAU * i / 1440.0)
			var t := minf(frame.size.x / 2.0 / maxf(absf(dir.x), 0.001), frame.size.y / 2.0 / maxf(absf(dir.y), 0.001))
			hud._taken = hud._instruments() + ([drone] as Array[Rect2])
			var p := hud._free_place(mid + dir * t, dir, frame)
			if p == Vector2.INF:
				last = p
				continue
			stood += 1
			var box := DroneHud._arrow_box(p, dir)
			ok = _check(not all.any(func(o: Rect2) -> bool: return o.intersects(box)), "an arrow at %s covers something (text %.2f)" % [p, size]) and ok
			ok = _check(Rect2(0, 60, 1280, 660).encloses(box), "an arrow leaves the picture: %s" % box) and ok
			if last != Vector2.INF and last.distance_to(p) > 24.0:
				jumps += 1
			last = p
		ok = _check(stood > 1400, "only %d of 1440 ways have an arrow (text %.2f)" % [stood, size]) and ok
		ok = _check(jumps <= 8, "an arrow jumps %d times on its way round (text %.2f)" % [jumps, size]) and ok
	UiKit.text_scale = 1.0
	r.free()
	return ok
