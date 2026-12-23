class_name StationRooms
extends Node3D
## The rooms that grew onto the workshop: docks every room of the station plan,
## opens the doors when the player comes near, keeps out of sight what nobody
## can see, and shows what the game keeps in them (stones on the racks and in
## the cases, the crystal in the reader, the stands of the drones).

signal way_opened(at: Vector3)

const NEAR := 1.75                      # doors open when the player is this close to the way
const OPEN_TIME := 0.55
const COLLAR := 0.36
const STONE := 0.078                    # stones on the racks, radius
const CASE_STONE := 0.053               # stones in the cases
const READ_TIME := 2.2
const NOWHERE := Transform3D(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001), Vector3(0, -5, 0))

var room: WorkshopRoom
var state: GameState
var rooms := {}                         # cell -> StationRoom
var ways: Array[Dictionary] = []        # {a, b: cell or HALL, from, to: Vector3, doors, open, bounds, glow, moving}
var here := HALL                        # where the player is
var hall_shown := true
var _all := false                       # the drone is outside: show every room
var _hall: Array[Node3D] = []
var _shown_shelf := []
var _shown_stack := []
var stands: Array[DroneStand] = []      # of the second and the third drone, in the drone room
var laid := {}                          # "shelf", "stack" -> {stone id: {at (its foot, world), size, mesh, i}}
var _lifted := -1                       # the stone the player has in the hand
var _crystal: Node3D
var _crystal_id := ""
var _reading := -1.0
var _on_read := Callable()
var _door_sound: AudioStreamPlayer3D
var _t := 0.0

const HALL := Vector2i(99, 99)


func setup(p_room: WorkshopRoom, p_state: GameState) -> void:
	room = p_room
	state = p_state
	name = "Rooms"
	for g in room.hangar.get_children():
		if g is Node3D and g != room.hangar.space:
			_hall.append(g)
	_hall.append(room.light.hall)
	for c in room.get_children():
		if c is Node3D and not c in [room.hangar, room.light, room.camera, room.player, self] and not c is PhysicsBody3D:
			_hall.append(c)
	_door_sound = AudioStreamPlayer3D.new()
	_door_sound.name = "DoorSound"
	_door_sound.bus = &"Efekt" if AudioServer.get_bus_index("Efekt") >= 0 else &"Master"
	_door_sound.unit_size = 2.6
	_door_sound.volume_db = -7.0
	add_child(_door_sound)
	if state == null:
		return
	for cell: Vector2i in state.rooms:
		add_room(state.rooms[cell], cell)
	state.room_added.connect(func(id: String, cell: Vector2i) -> void: add_room(id, cell))
	state.stones_changed.connect(show_stones)
	state.memory_changed.connect(func(_id: String, _status: String) -> void: show_crystal())
	show_stones()
	show_crystal()
	_shade()
	step(0.0)


## The shadow of all this on the ground out there.
func _shade() -> void:
	room.hangar.space.moon.set_ship(ShipHull.boxes_of(self))


## Docks one room: to the workshop if it stands beside it, and to every room
## that is already there.
func add_room(id: String, cell: Vector2i) -> StationRoom:
	var r := StationRoom.new()
	add_child(r)
	r.build(id, cell, room.hangar, room.light)
	rooms[cell] = r
	var bay := RoomSets.bay(cell)
	if bay != "":
		_join_hall(r, bay)
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		if rooms.has(cell + d):
			_join(r, rooms[cell + d], d)
	match id:
		"depo":
			show_stones()
		"lab":
			show_crystal()
		"dron":
			_build_drones(r)
	_shade()
	_see()
	return r


func room_of(id: String) -> StationRoom:
	for r: StationRoom in rooms.values():
		if r.id == id:
			return r
	return null


# --- the ways between them -----------------------------------------------------------

func _join_hall(r: StationRoom, bay: String) -> void:
	room.props.open_bay(bay)
	var out := RoomDoor.new()
	out.build(r.id)
	var from := room.hangar.transform * room.hangar.open_dock(bay, out)
	var s := RoomSets.side(r.cell, Vector2i(1, 0) if bay[0] == "L" else Vector2i(-1, 0))
	var inner := r.open_side(s, "")
	_way(HALL, r.cell, from, [out, inner], 1.08, Hangar.SIDE_CLEAR, StationRoom.CLEAR)
	room.open_side_wall(bay)


func _join(a: StationRoom, b: StationRoom, dir: Vector2i) -> void:
	var one := a.open_side(RoomSets.side(a.cell, dir), b.id)
	var two := b.open_side(RoomSets.side(b.cell, -dir), a.id)
	var from := a.transform * RoomSets.dock(RoomSets.side(a.cell, dir))
	_way(a.cell, b.cell, from, [one, two], 0.72, StationRoom.CLEAR, StationRoom.CLEAR)


## The tunnel behind a door: `from` is the door's place, its -Z points along the
## way, `length` metres to the next wall. The solid sides start where the solid
## faces of the two rooms stand (`near`, `far` in front of their walls).
func _way(a: Vector2i, b: Vector2i, from: Transform3D, doors: Array, length: float, near: float, far: float) -> void:
	var g := Node3D.new()
	g.name = "Way%d" % ways.size()
	add_child(g)
	g.transform = from
	for i in roundi(length / COLLAR):
		var c := GlbModels.mesh_instance(RoomDoor.KIT, "Collar", "Collar")
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.position.z = -COLLAR * i
		g.add_child(c, true)
	# keeps the sun out of the tunnel (the hulls of the two rooms end before it)
	var hull := MeshInstance3D.new()
	hull.name = "SunBlocker%d" % ways.size()
	hull.mesh = RoomLight.hull_mesh(AABB(Vector3(-0.95, -0.3, -length + 0.1), Vector3(1.9, 3.2, length - 0.2)), [])
	hull.layers = RoomLight.BLOCKER_LAYER
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	hull.transform = from
	add_child(hull)
	var glow := room.light.lamp("Glow", Color("ffe2b8"), 0.7, 1.7, Vector3(0, 1.9, -length / 2.0), g)
	var body := StaticBody3D.new()
	body.name = "Bounds"
	body.collision_layer = WorkshopPlayer.LAYER_WORLD
	body.collision_mask = 0
	g.add_child(body)
	var t := StationRoom.T
	var half := RoomDoor.OPEN.x / 2.0 - 0.02
	var z0 := -length - far
	var deep := length + near + far
	StationRoom._box(body, "SideA", AABB(Vector3(-half - t, -t, z0), Vector3(t, 3.0, deep)))
	StationRoom._box(body, "SideB", AABB(Vector3(half, -t, z0), Vector3(t, 3.0, deep)))
	StationRoom._box(body, "Top", AABB(Vector3(-half - t, RoomDoor.OPEN.y, z0), Vector3(2.0 * (half + t), t, deep)))
	StationRoom._box(body, "Floor", AABB(Vector3(-half - t, -t, z0), Vector3(2.0 * (half + t), t, deep)))
	ways.append({"a": a, "b": b, "from": from.origin, "to": from * Vector3(0, 0, -length), "doors": doors, "open": 0.0, "node": g, "glow": glow, "moving": false})
	way_opened.emit(from.origin)


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_t += delta
	var at := room.player.position
	for w: Dictionary in ways:
		var p := Geometry3D.get_closest_point_to_segment(at, w["from"], w["to"])
		var want := 1.0 if Vector2(at.x - p.x, at.z - p.z).length() < NEAR and not room.player.busy else 0.0
		var now: float = w["open"]
		if is_equal_approx(now, want):
			w["moving"] = false
			continue
		if not w["moving"]:
			w["moving"] = true
			if delta > 0.0:
				_slide_sound(p)
		w["open"] = move_toward(now, want, delta / OPEN_TIME)
		for d: RoomDoor in w["doors"]:
			d.open(w["open"])
	here = where(at)
	_see()
	_animate(delta)


func _slide_sound(at: Vector3) -> void:
	var path := UiSounds.path_of("door")
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	_door_sound.stream = load(path)
	_door_sound.pitch_scale = randf_range(0.96, 1.05)
	_door_sound.position = at + Vector3(0, 1.4, 0)
	_door_sound.play()


## The cell the player stands in (HALL = the workshop).
func where(p: Vector3) -> Vector2i:
	for cell: Vector2i in rooms:
		var c := RoomSets.centre(cell)
		if absf(p.x - c.x) <= RoomSets.W / 2.0 + 0.54 and absf(p.z - c.z) <= RoomSets.D / 2.0 + 0.36:
			return cell
	return HALL


## Seen from the drone every window is lit: nothing is hidden then.
func show_everything(on: bool) -> void:
	_all = on
	_see()


## Only the place the player is in, and what an open door shows, is drawn.
func _see() -> void:
	var seen := {here: true}
	if _all:
		seen[HALL] = true
		for cell: Vector2i in rooms:
			seen[cell] = true
	for w: Dictionary in ways:
		var open: bool = w["open"] > 0.0
		(w["node"] as Node3D).visible = open
		if open:
			seen[w["a"]] = true
			seen[w["b"]] = true
	for cell: Vector2i in rooms:
		(rooms[cell] as Node3D).visible = seen.has(cell)
	var hall := seen.has(HALL)
	if hall != hall_shown:
		hall_shown = hall
		for n in _hall:
			if is_instance_valid(n):
				n.visible = hall


# --- what the game keeps here ----------------------------------------------------------

## Racks show the stones laid out for show, the cases what was packed away.
func show_stones() -> void:
	var depo := room_of("depo")
	if depo == null:
		return
	var shelf := _sorted("shelf")
	if shelf != _shown_shelf or not depo.has_node("Shown_shelf"):
		_shown_shelf = shelf
		var spots := []
		for i in mini(shelf.size(), GameState.SHELF_SIZE):
			spots.append([shelf[i][1], rack_spot(depo, i), STONE, int(shelf[i][0]), shelf[i][2]])
		_stones(depo, "Shown_shelf", spots)
	var stack := _sorted("stack")
	if stack != _shown_stack or not depo.has_node("Shown_stack"):
		_shown_stack = stack
		_show_cases(depo, stack)


## The stones of a place as [id, model, wear], kind by kind, the dearest kind first.
func _sorted(place: String) -> Array:
	var all := state.in_place(place).duplicate()
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: int = Economy.PRICE[StringName(a["mineral"])]
		var pb: int = Economy.PRICE[StringName(b["mineral"])]
		if pa != pb:
			return pa > pb
		return a["id"] < b["id"] if a["mineral"] == b["mineral"] else a["mineral"] < b["mineral"])
	return all.map(func(s: Dictionary) -> Array:
		var q := String(s.get("quality", "temiz"))
		return [s["id"], Minerals.model_of(StringName(s["mineral"]), q), GeodeBench.wear_of(q, float(s.get("clean", 1.0)))])


## Where stone `i` of the shelf lies (room space): west rack first, eye level first.
static func rack_spot(depo: StationRoom, i: int) -> Vector3:
	var rack := depo.pieces["RackWest" if i < 24 else "RackEast"] as Node3D
	var k := i % 24
	var row: float = RoomSets.RACK_ROWS[[2, 1, 3, 0][k / 6]]
	return rack.transform * Vector3(RoomSets.RACK_COLS[k % 6], row + 0.006, RoomSets.RACK_DEPTH)


static func cases_for(count: int) -> int:
	return clampi(ceili(count / float(RoomSets.PER_CRATE)), RoomSets.STACKS.size(), RoomSets.STACKS.size() * RoomSets.STACK_HIGH)


## Cases of ten, stacked level by level on the two pallets; the stones show in
## those with nothing on top.
func _show_cases(depo: StationRoom, stack: Array) -> void:
	if depo.has_node("Cases"):
		var old := depo.get_node("Cases")
		depo.remove_child(old)
		old.free()
	var g := Node3D.new()
	g.name = "Cases"
	depo.add_child(g)
	var n := cases_for(stack.size())
	var spots := []
	for i in n:
		var place: Vector3 = RoomSets.STACKS[i % 4]
		var c := GlbModels.mesh_instance(RoomSets.path_of({"kit": "living"}), "StackCrate", "Case")
		g.add_child(c, true)
		c.position = place + Vector3(0, RoomSets.CRATE.y * (i / 4), 0)
		c.rotation_degrees.y = 90.0 + [2.0, -1.5, 1.0, -2.5, 0.5][i % 5] + (180.0 if i % 3 == 1 else 0.0)
		if i + 4 < n:
			continue
		for k in RoomSets.PER_CRATE:
			var j := i * RoomSets.PER_CRATE + k
			if j >= stack.size():
				break
			var at := Vector3(-0.215 + 0.1075 * (k % 5), 0.128, -0.082 + 0.164 * (k / 5))
			spots.append([stack[j][1], c.transform * at, CASE_STONE, int(stack[j][0]), stack[j][2]])
	_stones(depo, "Shown_stack", spots)


## Lays stones out as one MultiMesh per model and wear.
## `spots`: [model, position, radius, seed, wear (GeodeBench.wear_of)]
func _stones(parent: Node3D, n: String, spots: Array) -> void:
	if parent.has_node(n):
		var old := parent.get_node(n)
		parent.remove_child(old)
		old.free()
	var g := Node3D.new()
	g.name = n
	parent.add_child(g)
	var here := {}
	laid[n.trim_prefix("Shown_")] = here
	var by := {}
	for s: Array in spots:
		by.get_or_add([s[0], s[4]], []).append(s)
	for kind: Array in by:
		var list: Array = by[kind]
		var model: StringName = kind[0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = GeodeBench.worn_mesh(model, GeodeModels.mineral_mesh(model), kind[1])
		mm.instance_count = list.size()
		for i in list.size():
			var s: Array = list[i]
			var turn := Basis(Vector3.UP, float(posmod(int(s[3]) * 67, 360)) * PI / 180.0)
			var t := Transform3D(turn.scaled(Vector3.ONE * float(s[2]) / GeodeModels.MINERAL_R0), s[1])
			here[s[3]] = {"at": g.global_transform * Transform3D(turn, s[1]), "size": float(s[2]), "mesh": mm, "i": i, "own": t}
			mm.set_instance_transform(i, NOWHERE if int(s[3]) == _lifted else t)
		var mi := MultiMeshInstance3D.new()
		mi.name = String(model)
		mi.multimesh = mm
		g.add_child(mi, true)


## Stone `id` of a place is in the player's hand (-1: it lies there again).
func lift_stone(id: int, place: String) -> void:
	var here: Dictionary = laid.get(place, {})
	for one: int in [_lifted, id]:
		if here.has(one):
			var l: Dictionary = here[one]
			(l["mesh"] as MultiMesh).set_instance_transform(l["i"], NOWHERE if one == id else l["own"])
	_lifted = id


## The next unread memory waits in the reader.
func show_crystal() -> void:
	var lab := room_of("lab")
	if lab == null:
		return
	var found := state.memories_with(["found"])
	var id: String = found[0] if not found.is_empty() else ""
	if id == _crystal_id and (_crystal != null) == (id != ""):
		return
	_crystal_id = id
	if _crystal != null:
		_crystal.queue_free()
		_crystal = null
	if id == "":
		return
	_crystal = Node3D.new()
	_crystal.name = "Crystal"
	var c := GeodeModels.memory_crystal(0.062)
	_crystal.add_child(c)
	_crystal.position = RoomSets.CRADLE
	(lab.pieces["CrystalReader"] as Node3D).add_child(_crystal)
	room.light.lamp("CrystalGlow", Color("c9a6ff"), 0.55, 0.9, Vector3(0, 0.16, 0), _crystal)


func waiting_crystal() -> String:
	return _crystal_id


## The reader reads for a moment, then `done` is called with the memory's id.
func read(done: Callable) -> bool:
	if _crystal_id == "" or _reading >= 0.0:
		return false
	_reading = 0.0
	_on_read = done
	return true


func is_reading() -> bool:
	return _reading >= 0.0


## The stands of the second and the third drone. A drone that is not there yet
## leaves its lift empty.
func _build_drones(r: StationRoom) -> void:
	stands.clear()
	for i in RoomSets.STANDS.size():
		var d: Dictionary = RoomSets.STANDS[i]
		var s := DroneStand.new()
		s.crate_at = Transform3D(Basis(Vector3.UP, deg_to_rad(d["crate_yaw"])), d["crate"])
		r.add_child(s)
		s.setup(room, state, i + 1, d["at"])
		s.rotation_degrees.y = d["yaw"]
		r.lift_tile(d["at"])
		stands.append(s)


func _animate(delta: float) -> void:
	if _crystal != null:
		var k := 0.0
		if _reading >= 0.0:
			_reading += delta
			k = sin(PI * clampf(_reading / READ_TIME, 0.0, 1.0))
		_crystal.rotation.y += delta * (0.35 + 5.0 * k)
		_crystal.position = RoomSets.CRADLE + Vector3(0, 0.05 * k + 0.004 * sin(_t * 1.4), 0)
		var glow := _crystal.get_node("CrystalGlow") as OmniLight3D
		glow.light_energy = 0.45 + 0.12 * sin(_t * 1.7) + 3.2 * k
		if _reading >= READ_TIME:
			_reading = -1.0
			var id := _crystal_id
			var done := _on_read
			_on_read = Callable()
			if done.is_valid():
				done.call(id)
