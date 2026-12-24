extends RefCounted
## The walk against what was measured on people (Gait): how many steps, how far
## the legs swing, which arm goes with which leg.

const STEP := 1.0 / 60.0


func _check(ok: bool, what: String) -> bool:
	if not ok:
		printerr(what)
	return ok


func _figure() -> PlayerBody:
	var body := PlayerBody.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(body)
	body.setup(CharacterData.colours(CharacterData.look("kemal")), 3)
	body.place(Vector3.ZERO, 0.0)
	return body


## How far a bone points ahead (degrees): the way from one joint to the next.
func _ahead(b: PlayerBody, from: String, to: String) -> float:
	var d := b.skeleton.get_bone_global_pose(b._bones[to]).origin - b.skeleton.get_bone_global_pose(b._bones[from]).origin
	return rad_to_deg(atan2(d.z, -d.y))


func test_it_walks_and_runs_like_people_do() -> bool:
	var ok := true
	#           m/s, steps a second,   thigh behind, ahead, most of a knee
	for row: Array in [[1.6, 2.0, 2.5, -10.0, 28.0, 60.0], [3.3, 2.8, 3.4, -22.0, 32.0, 85.0]]:
		var b := _figure()
		var steps := [0]
		b.stepped.connect(func(_f: String, _h: float) -> void: steps[0] += 1)
		var v := Vector3.ZERO
		var at := Vector3.ZERO
		var low := 99.0
		var high := -99.0
		var knee := 0.0
		var straight := 99.0
		var with_leg := 0.0
		var toes := 0.0
		var hip := 0.0
		var fell := 0.0
		for i in 420:
			v = v.move_toward(Vector3(0, 0, row[0]), 6.5 * STEP)
			at += v * STEP
			b.walk_with(STEP, at, v, 0.0, Vector3(0, 0, 1))
			if i == 120:
				steps[0] = 0
			if i > 120:
				var thigh := _ahead(b, "thigh_l", "shin_l")
				low = minf(low, thigh)
				high = maxf(high, thigh)
				knee = maxf(knee, thigh - _ahead(b, "shin_l", "foot_l"))
				straight = minf(straight, thigh - _ahead(b, "shin_l", "foot_l"))
				with_leg += thigh * _ahead(b, "arm_l", "fore_l") - thigh * _ahead(b, "arm_r", "fore_r")
				toes = maxf(toes, rad_to_deg((b._feet["l"] as PlayerBody.Foot).bend))
				fell = maxf(fell, absf(b._hips_at.y - hip) / STEP)
			hip = b._hips_at.y
		var often: float = steps[0] / 5.0
		ok = _check(often > row[1] and often < row[2], "%.1f m/s: %.2f steps a second" % [row[0], often]) and ok
		ok = _check(low < row[3] and high > row[4], "%.1f m/s: the thigh goes from %.0f to %.0f" % [row[0], low, high]) and ok
		ok = _check(knee > row[5] and straight < 20.0, "%.1f m/s: the knee bends from %.0f to %.0f" % [row[0], straight, knee]) and ok
		ok = _check(with_leg < 0.0, "%.1f m/s: the arm goes with the leg of its own side" % row[0]) and ok
		ok = _check(toes > 15.0, "%.1f m/s: the boots stay stiff" % row[0]) and ok
		ok = _check(fell < 1.3, "%.1f m/s: the hips jump at %.2f m/s" % [row[0], fell]) and ok
		b.free()
	return ok


## In a turn the trouser legs do not go through each other.
func test_the_legs_stay_apart_in_a_turn() -> bool:
	var ok := true
	var b := _figure()
	for to: Vector2 in [Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0.6)]:
		for early in 5:
			b.place(Vector3.ZERO, 0.0)
			var v := Vector3.ZERO
			var at := Vector3.ZERO
			var near := 9.0
			for i in 170 + early * 6:
				var w := Vector2(0, 1.6) if i < 90 + early * 6 else to.normalized() * 1.6
				v = v.move_toward(Vector3(w.x, 0, w.y), 6.5 * STEP)
				at += v * STEP
				var want := atan2(v.x, v.z) if v.length() > 0.3 else b.heading
				b.walk_with(STEP, at, v, want, Basis(Vector3.UP, want).z)
				var p := {}
				for n: String in ["shin_l", "foot_l", "shin_r", "foot_r"]:
					p[n] = b.skeleton.get_bone_global_pose(b._bones[n]).origin
				var c := Geometry3D.get_closest_points_between_segments(p["shin_l"], p["foot_l"], p["shin_r"], p["foot_r"])
				near = minf(near, c[0].distance_to(c[1]))
			ok = _check(near > 0.11, "turning to %s, the shins come as close as %.3f m" % [to, near]) and ok
	b.free()
	return ok
