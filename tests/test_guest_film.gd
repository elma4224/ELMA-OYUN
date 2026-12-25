extends RefCounted
## The short films in between (GuestFilm, FilmData): nobody walks through a
## stone, the camera stands clear and sees who it looks at, and afterwards the
## game goes on as if nothing had been moved.

const STEP := 1.0 / 20.0


func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
	return ok


func _room(state: GameState) -> WorkshopRoom:
	var r := WorkshopRoom.new()
	r.state = state
	r.build()
	(Engine.get_main_loop() as SceneTree).root.add_child(r)
	return r


func test_every_guest_of_the_story_has_a_film() -> bool:
	var ok := _check(FilmData.has("ayak"), "nobody stands on the hill")
	for s: Dictionary in StoryData.STEPS:
		if s.has("visit"):
			ok = _check(FilmData.has(s["visit"]), "%s just comes in" % s["visit"]) and ok
			var who := []
			for shot: Dictionary in FilmData.FILMS[s["visit"]]:
				for w: String in shot.get("folk", {}):
					if not w in who:
						who.append(w)
			for w: String in VisitData.SCENES[s["visit"]]["who"]:
				ok = _check(w in who, "%s comes in but is not in the film %s" % [w, s["visit"]]) and ok
			ok = _check(who.size() == VisitData.SCENES[s["visit"]]["who"].size(), "%s shows somebody else" % s["visit"]) and ok
	for id: String in FilmData.FILMS:
		ok = _check(FilmData.length(id) > 8.0 and FilmData.length(id) < 28.0, "%s takes %.0f s" % [id, FilmData.length(id)]) and ok
		for shot: Dictionary in FilmData.FILMS[id]:
			for l: Array in shot.get("say", []):
				ok = _check(float(l[1]) - float(l[0]) > 2.3 and float(l[1]) <= float(shot["time"]) + float(shot.get("work", 0)) * GuestFilm.TURN, "%s: no time to read “%s”" % [id, l[2]]) and ok
	return ok


var _shapes := []                               # [name, where, TriangleMesh] of the ship and of what stands round it


func _look_at_the_shapes(r: WorkshopRoom) -> void:
	r.outside.build()
	for root: Node in [r.outside.hull, r.hangar.space.moon]:
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if not (mi.name.begins_with("Near") or mi.name.begins_with("Far") or mi.name.begins_with("Stone")):
				_shapes.append([mi.name, mi.global_transform.affine_inverse(), mi.mesh.generate_triangle_mesh()])


## Whether something stands between two points or round the second one.
func _hit(a: Vector3, b: Vector3) -> String:
	for q in MoonGround.rocks():
		var near := Geometry3D.get_closest_point_to_segment(q["at"], a, b)
		if near.distance_to(q["at"]) < float(q["size"]) * 0.95:
			return "a boulder at %s" % q["at"]
	for s: Array in _shapes:
		if not (s[2] as TriangleMesh).intersect_segment((s[1] as Transform3D) * a, (s[1] as Transform3D) * b).is_empty():
			return "the %s" % s[0]
	for i in 41:
		var p := a.lerp(b, i / 40.0)
		if p.y < MoonGround.height(p.x, p.z) + (0.12 if i < 38 else -0.2):
			return "the ground at %s" % p
	return ""


func test_nothing_stands_in_the_way() -> bool:
	var ok := true
	var r := _room(GameState.new(5))
	_look_at_the_shapes(r)
	var f := r.film
	f.set_process(false)
	for id: String in FilmData.FILMS:
		f.begin(id)
		f.pressing = true
		var last := -1
		var seen := {}
		var hidden := {}                           # "picture who" -> [steps hidden, steps, by what]
		var n := 0
		while f.playing and n < 1200:
			n += 1
			f.step(STEP)
			if not f.playing:
				break
			if f.shot != last:
				last = f.shot
				seen = {}
			var eye := r.camera.position
			var where := "%s, picture %d" % [id, f.shot + 1]
			var folk_here: Dictionary = f.shots[f.shot].get("folk", {})
			for who: String in folk_here:
				var v := f.folk[who] as Visitor
				var head := v.head_point()
				var blocked := _hit(eye, head)
				var p := r.camera.global_transform.affine_inverse() * head
				var up := tan(deg_to_rad(r.camera.fov / 2.0)) * -p.z * (1.0 - 2.0 * FilmFrame.BAR)
				if p.z > -0.2 or absf(p.y) > up or absf(p.x) > tan(deg_to_rad(r.camera.fov / 2.0)) * -p.z * 16.0 / 9.0:
					blocked = "the edge of the picture"
				var h: Array = hidden.get_or_add("%s: %s" % [where, who], [0, 0, ""])
				h[0] += int(blocked != "")
				h[1] += 1
				if blocked != "":
					h[2] = blocked
				var over := v.position.y - MoonGround.height(v.position.x, v.position.z)
				ok = _check(over > -0.05 and (over < 0.06 or id == "dinle") or seen.has(who + "y"), "%s: %s walks %.2f m over the ground" % [where, who, over]) and ok
				if over < -0.05 or over > 0.06:
					seen[who + "y"] = true
				for w: String in f.folk:
					if w < who and folk_here.has(w):
						ok = _check(v.position.distance_to((f.folk[w] as Visitor).position) > 0.75, "%s: %s and %s walk into each other" % [where, who, w]) and ok
			ok = _check(eye.y > MoonGround.height(eye.x, eye.z) + 0.3, "%s: the camera is in the ground" % where) and ok
		ok = _check(not f.playing and n > 100, "%s does not end" % id) and ok
		for h: String in hidden:
			var share := float(hidden[h][0]) / float(hidden[h][1])
			if not h.begins_with("ayak, picture 1:") and not h.begins_with("ayak, picture 6:"):          # nobody has seen them yet; they go away behind the hill
				ok = _check(share < 0.3, "%s cannot be seen for %.0f %% of it, because of %s" % [h, share * 100.0, hidden[h][2]]) and ok
	r.free()
	return ok


func test_the_bolt_waits_for_the_player() -> bool:
	var r := _room(GameState.new(5))
	var f := r.film
	f.set_process(false)
	f.begin("ayak")
	for i in 400:
		f.step(STEP)
	var ok := _check(f.shot == 1 and f.turned == 0.0, "the bolt turns by itself") and _check(f.frame._task.visible, "nobody says what to do")
	f.pressing = true
	for i in 30:
		f.step(STEP)
	ok = _check(f.turned > 1.0 and f.turned < 1.6, "it turns %.2f times" % f.turned) and ok
	f.pressing = false
	var was := f.turned
	for i in 30:
		f.step(STEP)
	ok = _check(f.turned == was, "it goes on when the button is let go") and ok
	f.pressing = true
	for i in 90:
		f.step(STEP)
	ok = _check(f.shot > 1 and not f.frame._task.visible, "the film does not go on") and ok
	f.skip()
	r.free()
	return ok


func test_everything_is_put_back() -> bool:
	var r := _room(GameState.new(5))
	var f := r.film
	f.set_process(false)
	var body := r.player.body
	var layers := {}
	for mi: GeometryInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
		layers[mi] = mi.layers
	var kids := f.get_child_count()
	var at := r.player.position
	var ok := true
	for id: String in ["ayak", "sofra"]:
		f.begin(id)
		ok = _check(r.outside.open and r.player.busy, "%s does not begin" % id) and ok
		for i in 40:
			f.step(STEP)
		f.skip()
		ok = _check(not r.outside.open and not r.player.busy and r.player.is_processing(), "%s leaves the game outside" % id) and ok
		ok = _check(r.camera.environment == null and r.hands.visible and r.player.hud.visible and not f.frame.visible, "%s leaves something behind" % id) and ok
		ok = _check(r.player.position == at and body.visor_shut == false, "%s moves the player" % id) and ok
		for mi: GeometryInstance3D in layers:
			ok = _check(mi.layers == layers[mi], "%s: %s stays on another layer" % [id, mi.name]) and ok
	ok = _check(f.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size() == kids, "things are left lying outside") and ok
	r.free()
	return ok
