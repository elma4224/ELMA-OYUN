class_name GuestCorner
extends Node3D
## The visitors' corner left of the airlock (tools/blender/build_gifts.py): the
## shelf where their presents stand, and, as long as a list is open, their
## crate with the stones that went in and the list above it. E on a present
## does one small thing. Origin: the floor at the foot of the wall, front to +z.

const KIT := "res://assets/models/hangar_props/props_gifts.glb"
const FROM_WALL := 0.112                  # middle of a board
## present -> where it stands. The first one of every visitor is at eye level.
const SPOTS := {
	"lantern": Vector3(-0.48, 1.68, FROM_WALL), "bird": Vector3(-0.215, 1.68, FROM_WALL + 0.024), "chime": Vector3(0.095, 1.68, FROM_WALL),
	"bowl": Vector3(-0.15, 1.30, FROM_WALL), "doorstone": Vector3(0.12, 1.30, FROM_WALL), "quilt": Vector3(0.435, 1.30, FROM_WALL),
	"scales": Vector3(-0.095, 2.06, FROM_WALL), "beads": Vector3(0.185, 2.06, FROM_WALL), "whistle": Vector3(0.46, 2.06, FROM_WALL),
}
## Its solid box, wider than the thing itself: E finds it from an arm's length.
const BOXES := {
	"lantern": Vector2(0.18, 0.33), "bird": Vector2(0.2, 0.26), "chime": Vector2(0.26, 0.3),
	"bowl": Vector2(0.24, 0.17), "doorstone": Vector2(0.2, 0.17), "quilt": Vector2(0.25, 0.3),
	"scales": Vector2(0.27, 0.3), "beads": Vector2(0.24, 0.31), "whistle": Vector2(0.24, 0.26),
}
const BOX_DEEP := 0.35                    # out past the solid face of the airlock wall (Hangar.DOOR_CLEAR)
const LIST_AT := Vector3(0, 1.186, 0)
const CRATE_BOX := AABB(Vector3(-0.41, 0, 0.24), Vector3(0.82, 0.58, 0.28))      # what stands in front of the solid wall (Hangar.DOOR_CLEAR)
const BED := 0.236                        # what the stones lie on
const HEAP := Vector2i(6, 3)              # stones in a layer
const PITCH := Vector2(0.1, 0.108)
const STONE := 0.052                      # their radius
const LAMP := Color("ffc075")
const LAMP_ENERGY := 0.55

var state: GameState
var life := {}                            # present -> {part name: Node3D}
var lit := true                           # the lantern
var _gifts := {}                          # present -> Node3D
var _solid := {}                          # present -> CollisionShape3D
var _crate: Node3D
var _crate_solid: CollisionShape3D
var _list: Node3D
var _stones: Array[MeshInstance3D] = []
var _glow: StandardMaterial3D
var _line: StandardMaterial3D
var _lamp: OmniLight3D
var _moves := {}                          # present -> its running tween


func setup(light: RoomLight, player: WorkshopPlayer) -> void:
	name = "GuestCorner"
	_part(self, "GuestShelf", Vector3.ZERO)
	for id: String in SPOTS:
		var g := Node3D.new()
		g.name = id.capitalize()
		g.position = SPOTS[id]
		g.visible = false
		add_child(g)
		_gifts[id] = g
		var size := Vector3(BOXES[id].x, BOXES[id].y, BOX_DEEP)
		var low := 0.2 if id == "quilt" else 0.0
		_solid[id] = _body("gift:" + id, AABB(Vector3(SPOTS[id].x - size.x / 2.0, SPOTS[id].y - low, 0.0), size))
		player.hints["gift:" + id] = GiftData.label(id) + " [E]"
	_build_gifts(light)
	_crate = _part(self, "GuestCrate", Vector3.ZERO)
	_crate_solid = _body("guest_crate", CRATE_BOX)
	_list = _part(self, "ListSheet", LIST_AT)
	for i in GuestList.MOST * 6:
		var mi := MeshInstance3D.new()
		mi.name = "Stone%d" % i
		var layer := int(i / float(HEAP.x * HEAP.y))
		var n := i % (HEAP.x * HEAP.y)
		var at := Vector2((n % HEAP.x) - (HEAP.x - 1) / 2.0, int(n / float(HEAP.x)) - (HEAP.y - 1) / 2.0) * PITCH * (1.0 - 0.12 * layer)
		mi.position = Vector3(at.x + 0.012 * sin(i * 5.1), BED + 0.062 * layer, 0.28 + at.y + 0.01 * sin(i * 3.3))
		mi.rotation = Vector3(0.24 * sin(i * 2.7), i * 2.4, 0.22 * sin(i * 1.9 + 1.0))
		mi.visible = false
		add_child(mi)
		_stones.append(mi)
	show_list({})


func bind(p_state: GameState) -> void:
	state = p_state
	state.list_changed.connect(func() -> void: show_list(state.guest_list))
	state.gift_added.connect(func(_id: String) -> void: show_gifts(state.gifts))
	show_list(state.guest_list)
	show_gifts(state.gifts)


## The presents that stand on the shelf.
func show_gifts(ids: Array) -> void:
	for id: String in _gifts:
		var here := id in ids
		(_gifts[id] as Node3D).visible = here
		(_solid[id] as CollisionShape3D).disabled = not here
	_lamp.visible = "lantern" in ids and lit


## The crate and what lies in it; {} = no list, no crate.
func show_list(l: Dictionary) -> void:
	_crate.visible = not l.is_empty()
	_list.visible = _crate.visible
	_crate_solid.disabled = l.is_empty()
	var n := 0
	for line: Dictionary in l.get("lines", []):
		for i in int(line["have"]):
			if n < _stones.size():
				_stones[n].mesh = GeodeModels.mineral_mesh(StringName(line["mineral"]))
				_stones[n].scale = Vector3.ONE * (STONE / GeodeModels.MINERAL_R0)
				_stones[n].visible = true
				n += 1
	for i in range(n, _stones.size()):
		_stones[i].visible = false


func stones_shown() -> int:
	return _stones.filter(func(m: MeshInstance3D) -> bool: return m.visible).size()


## E on a present. Returns the name of its sound.
func touch(id: String) -> String:
	if not _gifts.has(id) or not (_gifts[id] as Node3D).visible:
		return ""
	if _moves.has(id) and (_moves[id] as Tween).is_valid():
		(_moves[id] as Tween).kill()
		_rest(id)
	var parts: Dictionary = life[id]
	var t := create_tween()
	_moves[id] = t
	match id:
		"lantern":
			lit = not lit
			_lamp.visible = lit
			_glow.emission_energy_multiplier = 1.0 if lit else 0.0
			_nod(t, _gifts[id], "rotation:z", 0.05, 0.5, 3)
		"scales":
			t.tween_method(_weigh, 0.0, 1.0, 3.2)
		"quilt":
			_nod(t, _gifts[id], "scale:y", 0.05, 0.35, 2)
		"bird":
			var head: Node3D = parts["head"]
			for to: float in [0.85, 0.85, -0.7, -0.7, 0.0]:
				t.tween_property(head, "rotation:y", to, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		"bowl":
			_nod(t, _gifts[id], "position:x", 0.0011, 0.07, 14)
		"doorstone":
			var g: Node3D = _gifts[id]
			var y: float = SPOTS[id].y
			t.tween_property(g, "position:y", y + 0.05, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.parallel().tween_property(_line, "emission_energy_multiplier", 1.6, 0.7)
			t.tween_interval(0.9)
			t.tween_property(g, "position:y", y, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.tween_property(_line, "emission_energy_multiplier", 0.0, 1.4)
		"chime":
			t.tween_method(_swing_glasses, 0.0, 1.0, 4.2)
		"beads":
			_nod(t, parts["string"], "rotation:x", 0.2, 0.62, 5)
		"whistle":
			var pipes: Node3D = parts["pipes"]
			var from: Vector3 = parts["at"]
			t.tween_property(pipes, "position", from + Vector3(0, 0.03, 0.035), 0.35).set_trans(Tween.TRANS_SINE)
			t.tween_interval(1.5)
			t.tween_property(pipes, "position", from, 0.5).set_trans(Tween.TRANS_SINE)
	return "gift_" + id


## A swing that dies away on one property.
func _nod(t: Tween, n: Node3D, property: String, far: float, beat: float, times: int) -> void:
	var base := n.get_indexed(property) as float
	for i in times:
		t.tween_property(n, property, base + far * (1.0 - float(i) / times) * (1.0 if i % 2 == 0 else -1.0), beat / 2.0).set_trans(Tween.TRANS_SINE)
	t.tween_property(n, property, base, beat / 2.0).set_trans(Tween.TRANS_SINE)


## Everything of a present back in its place.
func _rest(id: String) -> void:
	var g: Node3D = _gifts[id]
	g.position = SPOTS[id]
	g.rotation = Vector3.ZERO
	g.scale = Vector3.ONE
	match id:
		"scales": _weigh(1.0)
		"chime": _swing_glasses(1.0)
		"bird": (life[id]["head"] as Node3D).rotation = Vector3.ZERO
		"beads": (life[id]["string"] as Node3D).rotation = Vector3.ZERO
		"whistle": (life[id]["pipes"] as Node3D).position = life[id]["at"]
		"doorstone": _line.emission_energy_multiplier = 0.0


## The beam rocks and settles a little askew: one pan is always the heavier one.
func _weigh(at: float) -> void:
	var beam: Node3D = life["scales"]["beam"]
	var a := 0.075 + 0.3 * sin(at * 15.0) * pow(1.0 - at, 2.0)
	beam.rotation.z = a
	for s: float in [-1.0, 1.0]:
		var pan: Node3D = life["scales"]["pan%d" % int(s)]
		pan.position = beam.position + Vector3(s * 0.087 * cos(a), s * 0.087 * sin(a) - 0.006, 0)


func _swing_glasses(at: float) -> void:
	for i in 3:
		(life["chime"]["glass%d" % i] as Node3D).rotation = Vector3(0.12 * sin(at * (24.0 + 3.0 * i) + i), 0, 0.3 * sin(at * (22.0 + 2.6 * i) + 0.8 * i)) * pow(1.0 - at, 1.7)


func _build_gifts(light: RoomLight) -> void:
	for id: String in SPOTS:
		life[id] = {}
	_gift("lantern", "Lantern")
	var pane := _gift("lantern", "LanternGlow")
	_glow = _own_material(pane)
	_lamp = light.omni("Lantern", LAMP, LAMP_ENERGY, 1.5, Vector3(0, 0.12, 0.13), _gifts["lantern"])
	_lamp.visible = false
	_gift("scales", "Scales")
	life["scales"]["beam"] = _gift("scales", "ScalesBeam", Vector3(0, 0.236, 0.013))
	life["scales"]["pan-1"] = _gift("scales", "ScalesPan")
	life["scales"]["pan1"] = _gift("scales", "ScalesPan")
	_weigh(1.0)
	_gift("quilt", "Quilt")
	_gift("bird", "Bird").rotation.y = 0.0
	life["bird"]["head"] = _gift("bird", "BirdHead", Vector3(0, 0.142, 0.044))
	_gift("bowl", "Bowl")
	_gift("doorstone", "Doorstone")
	_line = _own_material(_gift("doorstone", "DoorstoneLine"))
	_line.emission_energy_multiplier = 0.0
	_gift("chime", "Chime")
	for i in 3:
		life["chime"]["glass%d" % i] = _gift("chime", ["ChimeA", "ChimeB", "ChimeC"][i], Vector3(-0.056 + 0.056 * i, 0.194, 0))
	_gift("beads", "Beads")
	life["beads"]["string"] = _gift("beads", "BeadsString", Vector3(0, 0.262, 0))
	_gift("whistle", "Whistle")
	life["whistle"]["at"] = Vector3(0, 0.094, 0.004)
	life["whistle"]["pipes"] = _gift("whistle", "WhistlePipes", life["whistle"]["at"])


func _gift(id: String, mesh: String, at := Vector3.ZERO) -> MeshInstance3D:
	return _part(_gifts[id], mesh, at)


func _part(parent: Node3D, mesh: String, at: Vector3) -> MeshInstance3D:
	var mi := GlbModels.mesh_instance(KIT, mesh)
	mi.position = at
	parent.add_child(mi, true)
	return mi


func _own_material(mi: MeshInstance3D) -> StandardMaterial3D:
	var m := mi.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	mi.material_override = m
	return m


## A solid box that E finds; off until the thing is there.
func _body(id: String, box: AABB) -> CollisionShape3D:
	var b := StaticBody3D.new()
	b.name = id.replace(":", "_").capitalize().replace(" ", "") + "Body"
	b.collision_layer = WorkshopPlayer.LAYER_PROPS
	b.collision_mask = 0
	b.set_meta("interact_id", id)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	cs.shape = shape
	cs.position = box.get_center()
	cs.disabled = true
	b.add_child(cs)
	add_child(b)
	return cs
