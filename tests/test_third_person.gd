extends RefCounted
## The player seen from behind the shoulder: where the camera is, what the
## centre dot reaches, a wall behind the player, the change of views, and the
## figure itself (its boots stay put, it turns the way it goes, the helmet).

const STEP := 1.0 / 60.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(ok: bool, what: String) -> bool:
	if not ok:
		printerr(what)
	return ok


func _room() -> WorkshopRoom:
	var room := WorkshopRoom.new()
	_tree().root.add_child(room)
	for i in 3:
		await _tree().physics_frame
	room.player.set_physics_process(false)
	room.player.set_process(false)
	room.player.set_third(true, true)
	return room


func _stand(p: WorkshopPlayer, at: Vector3, to: Vector3) -> void:
	p.position = at
	p.velocity = Vector3.ZERO
	p._trail = Vector3.ZERO
	p._seen_at = at
	p.look_at_point(to)
	p.body.place(at, p.yaw + PI)
	for i in 90:
		p._follow(STEP)
		p.move_body(STEP)


func test_the_camera_stands_behind_the_right_shoulder() -> bool:
	var room := await _room()
	var p := room.player
	_stand(p, Vector3(2.6, 0, 1.0), Vector3(2.6, 1.3, -4.0))
	var c := p.camera.position
	var ok := _check(c.z > 2.6 and c.z < 3.4 and c.x > 2.9 and c.x < 3.3, "the camera stands at %s" % c)
	ok = _check(is_equal_approx(p.camera.fov, p.chase_fov), "angle %.1f" % p.camera.fov) and ok
	# the figure stands left of the centre dot, in the picture from head to waist, and never on the dot
	var inv := p.camera.transform.affine_inverse()
	for q: Vector3 in [p.body.head_point(), Vector3(2.6, 1.0, 1.0)]:
		var v := inv * q
		var half := tan(deg_to_rad(p.camera.fov) * 0.5)
		var x := v.x / -v.z / (half * 16.0 / 9.0)
		var y := v.y / -v.z / half
		ok = _check(v.z < 0.0 and x < -0.06 and x > -0.45 and absf(y) < 0.9, "%s is at %.2f %.2f in the picture" % [q, x, y]) and ok
	room.hands.step(STEP)
	ok = _check(p.body.visible and not room.hands.visible, "the figure and the hands of the other view") and ok
	room.queue_free()
	return ok


func test_a_wall_behind_the_player_never_swallows_the_camera() -> bool:
	var room := await _room()
	var p := room.player
	var ok := true
	var inside := AABB(Vector3(-Hangar.HALF_W, 0.0, Hangar.WIN_Z), Vector3(Hangar.HALL_W, Hangar.HALL_H, Hangar.HALL_D)).grow(-0.05)
	for at: Array in [[Vector3(0, 0, 6.0), Vector3(0, 1.4, 0)], [Vector3(6.6, 0, 1.9), Vector3(0, 1.4, 1.9)], [Vector3(-2.2, 0, -4.6), Vector3(-2.2, 1.4, 3.0)], [Vector3(1.0, 0, 1.0), Vector3(1.0, 0.2, 4.0)], [Vector3(2.9, 0, 3.4), Vector3(2.9, 4.6, 0.0)]]:
		_stand(p, at[0], at[1])
		ok = _check(inside.has_point(p.camera.position), "from %s the camera is at %s" % [at[0], p.camera.position]) and ok
		# the figure is not drawn when the camera sits in its helmet
		var near := p.camera.position.distance_to(p.body.head_point()) < p.chase_near
		var shadow: bool = p.body.body.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		ok = _check(near == shadow, "from %s: near %s, only a shadow %s" % [at[0], near, shadow]) and ok
	room.queue_free()
	return ok


## Backing up to a wall the camera comes close: it moves in behind the figure,
## and what is drawn of it stays in the picture.
func test_backed_against_a_wall_the_figure_stays_in_the_picture() -> bool:
	var size := _tree().root.size
	_tree().root.size = Vector2i(1280, 720)
	var room := await _room()
	var p := room.player
	var ok := true
	var close := 0
	var drawn := 0
	for i in 30:
		_stand(p, Vector3(0.0, 0, 3.6 + i * 0.1), Vector3(0, 1.3, 0))
		if p.body.body.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			close += 1
			continue
		drawn += 1
		var view := p.camera.get_viewport().get_visible_rect().size
		for q: Vector3 in [p.body.head_point(), p.body.head_point() + Vector3(-0.2, -0.3, 0), p.body.head_point() + Vector3(0.2, -0.3, 0)]:
			var at := p.camera.unproject_position(q) / view
			ok = _check(not p.camera.is_position_behind(q) and at.x > 0.0 and at.x < 1.0, "%.1f m from the middle a shoulder is at %.2f" % [p.position.z, at.x]) and ok
	ok = _check(drawn > 15 and close > 0, "drawn %d times, too close %d times" % [drawn, close]) and ok
	room.queue_free()
	_tree().root.size = size
	return ok


func test_the_centre_dot_reaches_from_the_player_not_from_the_camera() -> bool:
	var room := await _room()
	var p := room.player
	_stand(p, Vector3(0.2, 0, 1.35), Vector3(0.0, 0.95, 0.0))
	var ok := _check(p.current_target() == "workbench", "in front of the bench the dot is on '%s'" % p.current_target())
	_stand(p, Vector3(0.2, 0, 3.6), Vector3(0.0, 0.95, 0.0))
	ok = _check(p.current_target() == "", "from far away it still reaches '%s'" % p.current_target()) and ok
	# what lies between the camera and the figure's back is not used
	_stand(p, Vector3(0.45, 0, -1.6), Vector3(0.45, 1.2, -5.0))
	ok = _check(p.current_target() != "workbench", "the bench behind the player is used") and ok
	room.queue_free()
	return ok


func test_v_changes_the_view_and_the_game_remembers_it() -> bool:
	var before := GameSettings.values.duplicate()
	var file := GameSettings.file
	GameSettings.file = "user://test_bakis.cfg"
	GameSettings.values["third"] = true
	var g := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameRoot
	_tree().root.add_child(g)
	await _tree().process_frame
	g.start(GameRoot.fresh(1, {"who": "asya", "suit": "bordo"}, "Ada"))
	await _tree().process_frame
	var p := g.room.player
	var ok := _check(p.third and p.is_outside() and p.body.who == "asya", "a new game starts behind the shoulder of %s" % p.body.who)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_V
	ev.keycode = KEY_V
	ev.pressed = true
	g.get_viewport().push_input(ev)
	ok = _check(not p.third and not GameSettings.get_value("third"), "V does not change the view") and ok
	for i in 60:
		p._process(STEP)
	ok = _check(not p.is_outside() and p.camera.position.distance_to(p.position + Vector3(0, p.eye_height, 0)) < 0.06, "the camera is not in the eyes: %s" % p.camera.position) and ok
	g.room.hands.step(STEP)
	ok = _check(g.room.hands.visible and p.body.body.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "through its own eyes: the hands, and of the figure only the shadow") and ok
	g.queue_free()
	GameSettings.values = before
	GameSettings.file = file
	DirAccess.remove_absolute("user://test_bakis.cfg")
	return ok


func test_the_boots_stay_where_they_stand() -> bool:
	var body := PlayerBody.new()
	_tree().root.add_child(body)
	body.setup(CharacterData.colours(CharacterData.look("kemal")), 3)
	body.place(Vector3.ZERO, 0.0)
	var ok := true
	var at := Vector3.ZERO
	var v := Vector3.ZERO
	var steps := [0]
	body.stepped.connect(func(_f: String, _h: float) -> void: steps[0] += 1)
	var last := {}
	var slid := 0.0
	var hip := body._hip_y
	var fell := 0.0
	for i in 600:
		var goal := Vector3(0, 0, 1.9) if i < 240 else (Vector3(1.9, 0, 0) if i < 420 else Vector3.ZERO)
		v = v.move_toward(goal, 6.5 * STEP)
		at += v * STEP
		var want := atan2(v.x, v.z) if v.length() > 0.3 else body.heading
		body.walk_with(STEP, at, v, want, Basis(Vector3.UP, want).z)
		fell = maxf(fell, absf(body._hip_y - hip) / STEP)
		hip = body._hip_y
		for s: String in PlayerBody.SIDES:
			var f: PlayerBody.Foot = body._feet[s]
			# (a boot that turns along with the body does so on its ball or its heel)
			if f.t < 0.0 and last.has(s) and is_equal_approx(f.yaw, last[s][1]):
				slid = maxf(slid, f.at.distance_to(last[s][0]))
			if f.t < 0.0:
				last[s] = [f.at, f.yaw]
			else:
				last.erase(s)
			# the leg reaches its boot: the ankle bone is where the boot is, in the air more or less
			var bone := body.skeleton.get_bone_global_pose(body._bones["foot_" + s])
			var far := (body.transform * bone.origin).distance_to(body._ankle(f))
			if far > (0.032 if f.t < 0.0 else 0.14):
				ok = _check(false, "frame %d: the %s boot (%.2f) is %.3f from its ankle" % [i, s, f.t, far])
	ok = _check(slid < 0.0001, "a standing boot slid %.4f m" % slid) and ok
	ok = _check(fell < 1.4, "the hips jump at %.2f m/s" % fell) and ok
	ok = _check(steps[0] >= 14 and steps[0] <= 30, "%d steps" % steps[0]) and ok
	ok = _check(absf(wrapf(body.heading - PI * 0.5, -PI, PI)) < 0.08, "it looks to %.2f after the turn" % body.heading) and ok
	# standing: both boots on the floor beside each other
	var l: PlayerBody.Foot = body._feet["l"]
	var r: PlayerBody.Foot = body._feet["r"]
	ok = _check(l.t < 0.0 and r.t < 0.0 and l.at.distance_to(r.at) < 0.45, "it does not come to rest") and ok
	body.free()
	return ok


## Every way the keys can send it, and every sudden change between them.
func test_the_boots_never_meet_and_point_where_the_body_goes() -> bool:
	var body := PlayerBody.new()
	_tree().root.add_child(body)
	body.setup(CharacterData.colours(CharacterData.look("deniz")), 3)
	var ok := true
	var ways: Array[Vector2] = [Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1)]
	for speed: float in [1.9, 3.4]:
		for turn in range(1, 8):                  # 45, 90 .. 180 .. 315 degrees at once
			for early in 4:                         # begun at another moment of the step
				body.place(Vector3.ZERO, PI)
				var at := Vector3.ZERO
				var v := Vector3.ZERO
				var near := 9.0
				var twist := 0.0
				for i in 110 + early * 7:
					var w := ways[0 if i < 50 + early * 7 else turn].normalized() * speed
					v = v.move_toward(Vector3(w.x, 0, w.y), 6.5 * STEP)
					at += v * STEP
					var want := atan2(v.x, v.z) if v.length() > 0.3 else body.heading
					body.walk_with(STEP, at, v, want, Basis(Vector3.UP, want).z)
					near = minf(near, body.boots_apart())
					for s: String in PlayerBody.SIDES:
						var f: PlayerBody.Foot = body._feet[s]
						twist = maxf(twist, absf(wrapf(f.yaw - body.heading, -PI, PI)))
				if near < 0.0 or twist > deg_to_rad(50.0):
					ok = _check(false, "%.1f m/s, turning %d degrees: the boots are %.3f m apart, one points %.0f degrees away" % [speed, turn * 45, near, rad_to_deg(twist)])
	body.free()
	return ok


func test_the_helmet_shuts_and_the_hands_answer() -> bool:
	var body := PlayerBody.new()
	_tree().root.add_child(body)
	body.setup(CharacterData.colours(CharacterData.look("deniz")), 5)
	body.place(Vector3.ZERO, 0.0)
	var idle := func(n: int) -> void:
		for i in n:
			body.walk_with(STEP, Vector3.ZERO, Vector3.ZERO, 0.0, Vector3(0, 0, 1))
	idle.call(30)
	var glass := func() -> float: return rad_to_deg(body.skeleton.get_bone_pose_rotation(body._bones["glass_a"]).get_angle())
	var ok := _check(glass.call() > 150.0, "the open visor is turned %.0f" % glass.call())
	body.shut_visor(true)
	idle.call(60)
	ok = _check(body.visor == 1.0 and glass.call() < 1.0, "the shut visor is turned %.0f" % glass.call()) and ok
	var hand := func(s: String) -> Vector3: return body.transform * body.skeleton.get_bone_global_pose(body._bones["hand_" + s]).origin
	var rest: Vector3 = hand.call("r")
	body.gesture("wave", 2.0)
	idle.call(60)
	ok = _check((hand.call("r") as Vector3).y > 1.35 and (hand.call("l") as Vector3).y < 1.1, "waving, the hands are at %s and %s" % [hand.call("r"), hand.call("l")]) and ok
	idle.call(180)
	ok = _check((hand.call("r") as Vector3).distance_to(rest) < 0.10, "the hand does not come back") and ok
	var to := Vector3(-0.15, 1.25, 0.55)
	body.reach(to)
	var near := 9.0
	for i in 40:
		idle.call(1)
		near = minf(near, (hand.call("r") as Vector3).distance_to(to))
	ok = _check(near < 0.12, "reaching, the hand stays %.2f away" % near) and ok
	body.look_at_wrist()
	idle.call(60)
	var watch := body.transform * body.skeleton.get_bone_global_pose(body._bones["fore_l"])
	ok = _check((hand.call("l") as Vector3).y > 1.1 and watch.is_finite(), "the arm with the screen does not come up: %s" % hand.call("l")) and ok
	body.free()
	return ok


func test_every_look_has_its_head_its_picture_and_its_colours() -> bool:
	var ok := true
	for who: String in CharacterData.LOOKS:
		ok = _check(ResourceLoader.exists(PlayerBody.HEAD % who), "no head for " + who) and ok
		ok = _check(CharacterScreen.face(who) != null, "no picture for " + who) and ok
		var c := CharacterData.colours(CharacterData.look(who))
		var body := PlayerBody.new()
		_tree().root.add_child(body)
		body.setup(c, 1)
		for n: String in ["Suit", "Plate", "Accent", "Glove", "Fixed", "Light", "Wrist", "Name"]:
			ok = _check(body.material(n) != null, "%s: no surface %s" % [who, n]) and ok
		# the skeleton's names are what the figure moves
		for b: String in ["hips", "spine", "chest", "helmet", "head", "glass_a", "glass_b", "arm_l", "fore_l", "hand_l", "thigh_l", "shin_l", "foot_l", "arm_r", "fore_r", "hand_r", "thigh_r", "shin_r", "foot_r"]:
			ok = _check(body._bones.has(b), "no bone " + b) and ok
		ok = _check(body._face.find_blend_shape_by_name("blink_l") >= 0, who + " cannot blink") and ok
		body.free()
	return ok


func test_the_wrist_shows_what_the_station_has_and_the_pack_the_name() -> bool:
	var s := GameState.new(1)
	s.player_name = "İpek"
	s.money = 57
	s.air = 0.413
	s.energy = 0.9
	var w := WristScreen.new()
	_tree().root.add_child(w)
	w.setup(s)
	s.play_time = 42.0 * 60.0 + 5.0
	var ok := _check(w.values() == [42, 90, 57, "08:42"], "the wrist shows %s" % [w.values()])
	s.money = 60
	w.step()
	ok = _check(w._shown[2] == 60, "the wrist does not follow") and ok
	ok = _check(WristScreen.capitals("Işıl İpek ıtır iris") == "IŞIL İPEK ITIR İRİS", "capitals: " + WristScreen.capitals("Işıl İpek ıtır iris")) and ok
	w.free()
	return ok
