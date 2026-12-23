extends RefCounted
## The twenty crystals: each has its model and a broken twin, sits flat on a
## surface, comes out of some shell and behaves in its own way at the bench.

const TOLERANCE := 0.001


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func test_twenty_kinds_each_with_its_own_table_row() -> bool:
	var ids := Minerals.ids()
	var ok := _check(ids.size() == 20, "%d kinds" % ids.size())
	var names := {}
	var notes := {}
	var tones := {}
	for id: StringName in ids:
		var d := Minerals.info(id)
		names[d["tr"]] = true
		notes[d["note"]] = true
		tones[d["tone"]] = true
		ok = _check(Economy.PRICE.has(id), "%s has no price" % id) and ok
		for k: String in ["hard", "grip", "dirt", "brittle"]:
			ok = _check(float(d[k]) >= 0.5 and float(d[k]) <= 3.0, "%s: %s %.2f" % [id, k, float(d[k])]) and ok
		for m: Array in Minerals.marks(id):
			ok = _check(int(m[1]) in [1, 2, 3, 4, 5], "%s: %s is %d" % [id, m[0], int(m[1])]) and ok
		ok = _check(Minerals.habits(id).size() <= 2, "%s has too many habits" % id) and ok
	return _check(names.size() == 20 and notes.size() == 20 and tones.size() == 20, "two of them are alike") and ok


func test_every_specimen_builds_and_rests_flat() -> bool:
	var ok := true
	for id: StringName in Minerals.ids():
		for quality: String in ["temiz", "kirik"]:
			var holder := Node3D.new()
			var sp := Minerals.specimen(Minerals.model_of(id, quality), 0.04)
			holder.add_child(sp)
			ok = _check(sp.get_meta("mineral") == id, "%s forgot its name" % id) and ok
			var mi := sp.get_node("Stone") as MeshInstance3D
			if not _check(mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0, "%s %s has no mesh" % [id, quality]):
				holder.free()
				return false
			for s in mi.mesh.get_surface_count():
				ok = _check(mi.mesh.surface_get_material(s) != null, "%s surface %d has no material" % [id, s]) and ok
			MeshKit.rest_on(sp, 0.5)
			ok = _check(absf(MeshKit.lowest_y(sp) - 0.5) < TOLERANCE, "%s %s does not rest" % [id, quality]) and ok
			holder.free()
	return ok


## What is left of a broken crystal lies in the same place, is no bigger and
## wears the same textures.
func test_the_broken_twin_is_the_same_stone_with_less_of_it() -> bool:
	var ok := true
	for id: StringName in Minerals.ids():
		var whole := GeodeModels.mineral_mesh(id)
		var left := GeodeModels.mineral_mesh(Minerals.model_of(id, "kirik"))
		ok = _check(left != null and left != whole and Minerals.model_of(id, "catlak") == id, "%s has no twin" % id) and ok
		var a := whole.get_aabb()
		var b := left.get_aabb()
		ok = _check(a.grow(0.0006).encloses(b), "%s: the twin %s sticks out of %s" % [id, b, a]) and ok
		ok = _check(whole.surface_get_material(0) == left.surface_get_material(0) or whole.surface_get_material(0).resource_name == left.surface_get_material(0).resource_name,
			"%s: the twin wears something else" % id) and ok
	return ok


func test_every_stone_comes_out_of_some_shell_and_the_rare_ones_only_out_of_the_hard_ones() -> bool:
	var ok := true
	for id: StringName in Minerals.ids():
		var homes := GeodeBench.SHELLS.keys().filter(func(s: String) -> bool: return (GeodeBench.SHELLS[s]["pool"] as Dictionary).has(id))
		ok = _check(not homes.is_empty(), "%s is nowhere" % id) and ok
		if int(Minerals.info(id)["tier"]) == 3:
			ok = _check(not "standart_gri" in homes and not "kumtasi_kehribar" in homes, "%s is too easy to come by" % id) and ok
	# dearer stones are rarer
	var last := 0
	for id: StringName in Economy.PRICE:
		ok = _check(int(Minerals.info(id)["tier"]) >= last, "%s breaks the order" % id) and ok
		last = int(Minerals.info(id)["tier"])
	return ok


## Nobody waits for a rare stone for ever: the longer it stays away, the likelier.
func test_a_stone_that_stays_away_grows_likelier() -> bool:
	var st := GameState.new(3)
	var worst := 0
	var got := {}
	var since := 0
	var n := 6000
	for i in n:
		var m := st.pick_stone("buz_kabuk")
		got[m] = int(got.get(m, 0)) + 1
		since = 0 if m == &"zuvanite" else since + 1
		worst = maxi(worst, since)
	var pool: Dictionary = GeodeBench.SHELLS["buz_kabuk"]["pool"]
	var ok := _check(worst < 60, "no zuvanite for %d shells" % worst)
	for m: StringName in pool:
		var share := float(got.get(m, 0)) / n * 100.0
		ok = _check(absf(share - float(pool[m])) < 3.0, "%s came up %.1f times in a hundred, not %d" % [m, share, pool[m]]) and ok
	# the count goes into the save
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	return _check(is_equal_approx(back.owed[&"zuvanite"], st.owed[&"zuvanite"]), "the save forgot what is owed") and ok


func test_rarity_labels() -> bool:
	return Minerals.rarity(&"quartz") == "Yaygın" and Minerals.rarity(&"ruby") == "Çok nadir" and Minerals.rarity_tier(&"opal") == "rare"
