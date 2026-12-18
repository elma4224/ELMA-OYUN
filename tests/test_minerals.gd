extends RefCounted
## The stone system: 8 minerals over 4 archetypes, each builds a real mesh,
## sits flat on a surface, and the crack roll follows the weight table.

const TOLERANCE := 0.001


func test_eight_minerals_cover_four_archetypes() -> bool:
	var ids := Minerals.ids()
	var by_type := {}
	for id in ids:
		var a: int = Minerals.info(id)["archetype"]
		by_type[a] = by_type.get(a, 0) + 1
	return ids.size() == 8 and by_type.size() == 4 \
		and by_type[Minerals.Archetype.CLUSTER] == 3 and by_type[Minerals.Archetype.CHUNK] == 2 \
		and by_type[Minerals.Archetype.MATRIX] == 1 and by_type[Minerals.Archetype.NODULE] == 2


func test_every_specimen_builds_and_rests_flat() -> bool:
	var ok := true
	for id in Minerals.ids():
		var holder := Node3D.new()
		var sp := Minerals.specimen(id, 0.04, 7)
		holder.add_child(sp)
		var mi := sp.get_node("Stone") as MeshInstance3D
		if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
			push_error("%s has no mesh" % id)
			ok = false
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(s) == null:
				push_error("%s surface %d has no material" % [id, s])
				ok = false
		MeshKit.rest_on(sp, 0.5)
		if absf(MeshKit.lowest_y(sp) - 0.5) > TOLERANCE:
			ok = false
		holder.free()
	return ok


func test_roll_follows_weights() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var counts := {}
	var n := 20000
	for i in n:
		var id := Minerals.roll(rng)
		counts[id] = counts.get(id, 0) + 1
	var total := 0
	for id in Minerals.ids():
		total += int(Minerals.info(id)["weight"])
	var ok := counts.size() == 8
	for id in Minerals.ids():
		var want := float(Minerals.info(id)["weight"]) / total
		var got := float(counts.get(id, 0)) / n
		if absf(got - want) > 0.015:
			push_error("%s rolled %.3f, expected %.3f" % [id, got, want])
			ok = false
	return ok


func test_rarity_labels() -> bool:
	return Minerals.rarity(&"quartz") == "Yaygın" and Minerals.rarity(&"ruby") == "Çok nadir"
