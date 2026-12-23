class_name StoneHold
extends Node3D
## The player takes a stone in the hand and looks at it closely: from the tray
## and the mat on the bench, from the racks and the cases of the storage room.
## The left hand fetches it and carries it in the open palm before the eyes;
## the mouse turns it, the wheel brings it nearer, a card says what it is.
## Then it goes back to where it lay.
##   at the bench   a click on the stone takes it, dragging turns it
##   on foot        E takes the stone the centre dot is on

signal opened
signal closed

const REACH_TIME := 0.20                 # the hand on its way to the stone
const TAKE_TIME := 0.46                  # and back with it
const BACK_TIME := 0.40
const SEE_TIME := 0.34                   # the camera into the player's own eyes
const HAND_SIZE := 0.047                 # radius of a stone in the hand (m)
const AT := Vector2(-0.040, -0.004)      # where it is held, camera space (x, y)
const NEAR := 0.225                      # how close it comes, how far it goes
const FAR := 0.52
const START := 0.325
const TURN := 0.0085                     # radians per mouse pixel
const SLOW := 4.5                        # a stone that was given a push stops soon (1/s)
const PALM_UP := Vector3(0.10, 0.88, 0.42)               # the palm looks up and a little at the player (camera space)
const ELBOW := Vector3(-0.32, -0.50, 0.02)
const REST := Vector3(0.34, -0.62, -0.30)                # the other hand, out of the way
const GRAB := 0.55                       # how steeply the fingers come down on a stone that lies
const AHEAD := 0.60                      # free room the player wants before the eyes
const DOT_REACH := 0.007                 # the centre dot may miss a stone by this much (m)
const CLICK_REACH := 0.012

var room: WorkshopRoom
var state: GameState
var open := false
var leaving := false
var list: Array[Dictionary] = []         # what lies in the same place: {id, mineral, at, size, ...}
var index := 0
var hovered := {}                        # the stone under the pointer (at the bench)
var card: PanelContainer
var layer: CanvasLayer

var _node: Node3D                        # the stone in the hand
var _points := PackedVector3Array()      # its outline, for resting on the palm
var _turn := Basis.IDENTITY              # how it is turned (camera space)
var _push := Vector2.ZERO                # it turns on for a moment
var _dist := START
var _show_dist := START
var _t := 0.0                            # of the way in or back, seconds
var _going: Array[Dictionary] = []       # stones on their way back: {node, entry, t, from}
var _from := Transform3D.IDENTITY        # the camera
var _to := Transform3D.IDENTITY
var _from_fov := 60.0
var _to_fov := 60.0
var _see := 0.0
var _hand_from := Transform3D.IDENTITY   # the left hand when it set out (camera space)
var _dragging := false
var _moved := 0.0
var _light: OmniLight3D
var _label: PanelContainer
var _label_text: Label
var _hints: Control

static var _outlines := {}               # mineral -> corner points of its model at size 1


func setup(p_room: WorkshopRoom, p_state: GameState) -> void:
	room = p_room
	state = p_state
	name = "StoneHold"
	_light = OmniLight3D.new()
	_light.name = "Glint"
	_light.light_color = Color("fff1dc")
	_light.omni_range = 0.9
	_light.light_energy = 0.0
	_light.visible = false
	room.camera.add_child(_light)
	_light.position = Vector3(0.22, 0.26, -0.12)
	room.player.finder = find_ahead
	room.player.player_interacted.connect(func(id: String) -> void:
		if id == "stone":
			take(_ahead))
	layer = CanvasLayer.new()
	layer.name = "Layer"
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	layer.add_child(root)
	_label_text = UiKit.text("", 18, UiKit.INK, UiKit.STRONG)
	_label = UiKit.boxed(UiKit.slip_box(Vector2(13, 5), 14.0), _label_text)
	_label.name = "Name"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visible = false
	root.add_child(_label)


# --- what can be taken ------------------------------------------------------------------------

## Everything that lies in `place`: "bench" (tray, samples, show pieces),
## "shelf" or "stack". An entry: {id, mineral, at (its foot, world), size
## (radius), place, stone, node}. id -1: not the player's own.
func stones_in(place: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if place == "bench":
		for id: int in room.tray_stones():
			var n: Node3D = room.tray_stones()[id][1]
			var s := state.stone(id) if state != null else {}
			if not s.is_empty():
				out.append({"id": id, "mineral": StringName(s["mineral"]), "at": n.global_transform, "size": BenchProps.TRAY_STONE, "place": "tray", "stone": s, "node": n})
		for n: Node3D in room.samples:
			out.append({"id": -1, "mineral": n.get_meta("mineral"), "at": n.global_transform, "size": WorkshopRoom.SPECIMEN_SIZE, "place": "mat", "stone": {}, "node": n})
		return out
	if room.rooms == null or state == null:
		return out
	var laid: Dictionary = room.rooms.laid.get(place, {})
	for id: int in laid:
		var s := state.stone(id)
		if not s.is_empty():
			var l: Dictionary = laid[id]
			out.append({"id": id, "mineral": StringName(s["mineral"]), "at": l["at"], "size": l["size"], "place": place, "stone": s})
	return out


## The stone nearest to the line of sight, {} when none is close enough.
static func nearest(entries: Array[Dictionary], from: Vector3, dir: Vector3, slack: float, reach := INF) -> Dictionary:
	var best := {}
	var best_d := INF
	for e in entries:
		var r: float = e["size"]
		var c := (e["at"] as Transform3D).origin + Vector3(0, r * 0.75, 0)
		var along := (c - from).dot(dir)
		if along < 0.05 or along > reach:
			continue
		var off := (from + dir * along).distance_to(c) - r
		if off < slack and off + along * 0.04 < best_d:
			best_d = off + along * 0.04
			best = e
	return best


var _ahead := {}


## WorkshopPlayer asks: is there a stone where the centre dot points? `id` is
## the thing the dot is on.
func find_ahead(id: String, from: Vector3, dir: Vector3, reach: float) -> bool:
	_ahead = {}
	var place: String = {"workbench": "bench", "stone_rack": "shelf", "stone_stack": "stack"}.get(id, "")
	if place == "" or open:
		return false
	_ahead = nearest(stones_in(place), from, dir, DOT_REACH, reach + 0.35)
	if _ahead.is_empty():
		return false
	room.player.hints["stone"] = "%s [E]" % Minerals.info(_ahead["mineral"])["tr"]
	return true


# --- taking and putting back ---------------------------------------------------------------------

func take(entry: Dictionary) -> bool:
	if entry.is_empty() or open or room.geode_bench.is_busy():
		return false
	open = true
	leaving = false
	list = stones_in("bench" if entry["place"] in ["tray", "mat"] else entry["place"]).filter(func(e: Dictionary) -> bool: return e["place"] == entry["place"])
	index = maxi(0, list.find_custom(func(e: Dictionary) -> bool: return e["id"] == entry["id"] and (e["id"] >= 0 or e.get("node") == entry.get("node"))))
	hovered = {}
	_label.visible = false
	_dist = START
	_show_dist = START
	_dragging = false
	_see = 0.0
	_from = room.camera.global_transform
	_from_fov = room.camera.fov
	var bench := room.player.mode == WorkshopPlayer.BENCH
	_to = _from if bench else standing_view()
	_to_fov = _from_fov if bench else room.player.walk_fov
	room.player.set_busy(true)
	room.player.away = true
	if not bench and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_fetch()
	_build_card()
	_light.visible = true
	UiSounds.play("pebble", 1.1)
	opened.emit()
	step(0.0)
	return true


func now() -> Dictionary:
	return list[index]


## The next stone of the same place (or the one before).
func other(by: int) -> void:
	if not open or leaving or list.size() < 2:
		return
	_send_back()
	index = posmod(index + by, list.size())
	_fetch()
	_build_card()
	UiSounds.play("pebble", 1.0)


func leave() -> void:
	if not open or leaving:
		return
	leaving = true
	_send_back()
	_see = 0.0
	_from = room.camera.global_transform
	_from_fov = room.camera.fov
	var bench := room.player.mode == WorkshopPlayer.BENCH
	_to = room.camera.global_transform if bench else room.player.eye_transform()
	_to_fov = _from_fov if bench else room.player.view_fov()
	if card != null:
		card.queue_free()
		card = null
	if _hints != null:
		_hints.queue_free()
		_hints = null
	UiSounds.play("pebble", 0.92)


func _finish() -> void:
	open = false
	leaving = false
	_light.visible = false
	room.player.away = false
	room.player.set_busy(false)
	closed.emit()


## The stone at `index` leaves its place.
func _fetch() -> void:
	var e := now()
	_t = 0.0
	_push = Vector2.ZERO
	_turn = Basis.from_euler(Vector3(0.42, -0.35, 0.0))
	_hand_from = room.hands.left.transform
	_node = Minerals.specimen(model_of(e), 1.0)
	_node.name = "Held"
	_dress(_node, e)
	add_child(_node)
	_points = outline(model_of(e))
	_hide(e, true)


## How the stone looks: a cracked one is duller, one that was left dirty dusty.
func _dress(n: Node3D, e: Dictionary) -> void:
	var s: Dictionary = e["stone"]
	if not s.is_empty():
		GeodeBench.apply_quality(n, s["quality"], float(s.get("clean", 1.0)))


func _send_back() -> void:
	if _node == null:
		return
	_going.append({"node": _node, "entry": now(), "t": 0.0, "from": _node.global_transform})
	_node = null


## The place looks empty while its stone is in the hand.
func _hide(e: Dictionary, on: bool) -> void:
	if e.has("node"):
		if is_instance_valid(e["node"]):
			(e["node"] as Node3D).visible = not on
	elif room.rooms != null:
		room.rooms.lift_stone(int(e["id"]) if on else -1, e["place"])


static func model_of(e: Dictionary) -> StringName:
	return Minerals.model_of(e["mineral"], (e["stone"] as Dictionary).get("quality", ""))


## The corner points of a mineral's model (Minerals.model_of), size 1 (radius), foot at 0.
static func outline(mineral: StringName) -> PackedVector3Array:
	if not _outlines.has(mineral):
		var n := Minerals.specimen(mineral, 1.0)
		var mi := n.get_node("Stone") as MeshInstance3D
		# not simplified: that would stop the picture for a tenth of a second
		var pts := (mi.mesh.create_convex_shape(true, false) as ConvexPolygonShape3D).points
		for i in pts.size():
			pts[i] = mi.transform * pts[i]
		_outlines[mineral] = pts
		n.free()
	return _outlines[mineral]


## How high its middle lies.
static func middle(mineral: StringName) -> Vector3:
	var box := AABB(outline(mineral)[0], Vector3.ZERO)
	for p in outline(mineral):
		box = box.expand(p)
	return box.get_center()


## The player's own eyes, with free room before them.
func standing_view() -> Transform3D:
	var p := room.player
	var b := Basis.from_euler(Vector3(clampf(p.pitch, deg_to_rad(-34.0), deg_to_rad(10.0)), p.yaw, 0))
	var at := p.position + Vector3(0, p.eye_height, 0)
	var short := AHEAD * (1.0 - p.free_way(at, -b.z * AHEAD))
	return Transform3D(b, at + b.z * short * p.free_way(at, b.z * maxf(short, 0.02)))


# --- every frame -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if open:
		step(minf(delta, 0.05))
	elif room != null and room.player.mode == WorkshopPlayer.BENCH:
		_show_label()


func step(delta: float) -> void:
	_see = minf(1.0, _see + delta / SEE_TIME)
	var k := smoothstep(0.0, 1.0, _see)
	if leaving and room.player.mode != WorkshopPlayer.BENCH:
		_to = room.player.eye_transform()
	room.camera.global_transform = _from.interpolate_with(_to, k)
	room.camera.fov = lerpf(_from_fov, _to_fov, k)
	_light.light_energy = move_toward(_light.light_energy, 0.0 if leaving else 0.85, delta * 3.0)
	_t += delta
	_show_dist = lerpf(_show_dist, _dist, 1.0 - exp(-delta * 9.0))
	if not _dragging and _push.length() > 0.0:
		_spin(_push * delta)
		_push *= exp(-delta * SLOW)
	if _node != null:
		_node.global_transform = _stone_place()
	for g: Dictionary in _going.duplicate():
		g["t"] = float(g["t"]) + delta / BACK_TIME
		var home := _home(g["entry"])
		if g["t"] >= 1.0:
			_going.erase(g)
			_hide(g["entry"], false)
			(g["node"] as Node3D).queue_free()
			continue
		(g["node"] as Node3D).global_transform = _way(g["from"], home, smoothstep(0.0, 1.0, g["t"]))
	if leaving and _going.is_empty() and _see >= 1.0:
		_finish()


func _spin(by: Vector2) -> void:
	_turn = (Basis(Vector3.UP, by.x) * Basis(Vector3.RIGHT, by.y) * _turn).orthonormalized()


## Where a stone lies when nobody holds it (its foot, scaled to its size there).
func _home(e: Dictionary) -> Transform3D:
	var t: Transform3D = e["at"]
	if e.has("node") and is_instance_valid(e["node"]):
		t = (e["node"] as Node3D).global_transform
	return Transform3D(t.basis.orthonormalized().scaled(Vector3.ONE * float(e["size"])), t.origin)


## In the hand: the middle of the stone stays where it is while it turns.
func held_place() -> Transform3D:
	var cam := room.camera.global_transform
	var b := (cam.basis.orthonormalized() * _turn).scaled(Vector3.ONE * HAND_SIZE)
	return Transform3D(b, cam * Vector3(AT.x, AT.y, -_show_dist) - b * middle(model_of(now())))


func _stone_place() -> Transform3D:
	var k := smoothstep(0.0, 1.0, clampf((_t - REACH_TIME) / TAKE_TIME, 0.0, 1.0))
	return held_place() if k >= 1.0 else _way(_home(now()), held_place(), k)


## From one place to another in a small bow upward.
static func _way(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)
	var size := lerpf(a.basis.get_scale().x, b.basis.get_scale().x, k)
	return Transform3D(Basis(q).scaled(Vector3.ONE * size), a.origin.lerp(b.origin, k) + Vector3(0, 0.07 * sin(PI * k), 0))


# --- the hands (PlayerHands asks) ----------------------------------------------------------------------

func place_hands(h: PlayerHands, delta: float) -> void:
	h.right.set_pose("easy")
	h._drift(h.right, Transform3D(Basis.from_euler(Vector3(0.3, 0.2, -0.6)), REST), delta)
	h.right.aim_arm(h.global_transform * Vector3(0.34, -0.72, 0.1))
	var cam := h.global_transform
	if _node == null:                                    # it lets go: the stone is on its way home
		h.left.set_pose("open" if leaving and _see < 0.5 else "easy")
		var away := Transform3D(Basis.from_euler(Vector3(0.3, -0.2, 0.6)), Vector3(-REST.x, REST.y, REST.z))
		h._drift(h.left, away, delta)
		h.left.aim_arm(cam * ELBOW)
		return
	var place := _node.global_transform
	var size := place.basis.get_scale().x
	var c := place * middle(model_of(now()))
	var k := smoothstep(0.0, 1.0, clampf((_t - REACH_TIME) / TAKE_TIME, 0.0, 1.0))
	# lying in the palm
	var up := (cam.basis * PALM_UP).normalized()
	var low := INF
	for p in _points:
		low = minf(low, (place * p - c).dot(up))
	var elbow := cam * ELBOW
	var carry := PlayerHand.flat(true, c + up * (low + 0.002), -up, elbow)
	# or taken from above between the fingers
	var way := ((c - elbow).normalized() + Vector3.DOWN * GRAB).normalized()
	var grab := PlayerHand.around("pinch", true, c - way * size * 0.35, way, elbow)
	var want := grab.interpolate_with(carry, smoothstep(0.15, 0.85, k))
	if _t < REACH_TIME:
		want = (cam * _hand_from).interpolate_with(grab, smoothstep(0.0, 1.0, _t / REACH_TIME))
	h.left.global_transform = want
	h.left.set_pose("open" if _t < REACH_TIME * 0.7 else ("pinch" if k < 0.45 else "cup"))
	h.left.aim_arm(elbow)


# --- input -----------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not open:
		_bench_input(event)
		return
	get_viewport().set_input_as_handled()
	if leaving:
		return
	var captured := room.player.mode != WorkshopPlayer.BENCH
	if event is InputEventMouseMotion:
		var d := (event as InputEventMouseMotion).relative
		if captured or _dragging:
			_moved += d.length()
			_spin(d * TURN * (0.5 if captured else 1.0))
			_push = (_push * 0.5 + d * TURN * 22.0).limit_length(5.0) if _dragging else Vector2.ZERO
		return
	if event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		match b.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_dist = maxf(NEAR, _dist - 0.03)
			MOUSE_BUTTON_WHEEL_DOWN:
				_dist = minf(FAR, _dist + 0.03)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				if b.pressed:
					_dragging = true
					_moved = 0.0
					_push = Vector2.ZERO
				elif _dragging:
					_dragging = false
					if _moved < 4.0 and not captured and b.button_index == MOUSE_BUTTON_LEFT and not _over_stone(b.position):
						leave()
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("leave_bench") or event.is_action_pressed("ui_cancel"):
		leave()
	elif event.is_action_pressed("move_left"):
		other(-1)
	elif event.is_action_pressed("move_right"):
		other(1)


## Whether the pointer is on the stone in the hand.
func _over_stone(mouse: Vector2) -> bool:
	if _node == null:
		return false
	var cam := room.camera
	var c := _node.global_transform * middle(model_of(now()))
	var from := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	return (from + dir * (c - from).dot(dir)).distance_to(c) < HAND_SIZE * 1.5


## At the bench: the pointer finds stones, a click takes one.
func _bench_input(event: InputEvent) -> void:
	if room == null or room.player.mode != WorkshopPlayer.BENCH or room.player.is_transitioning() or room.player.busy or not room.geode_bench.input_enabled \
			or room.geode_bench.leaning() != "":
		hovered = {}
		return
	if event is InputEventMouseMotion:
		hovered = under(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not room.tools.pressing:
		var e := under(event.position)
		if not e.is_empty() and take(e):
			get_viewport().set_input_as_handled()


## The stone under the pointer, unless the rock on the mat lies before it.
func under(mouse: Vector2) -> Dictionary:
	var cam := room.camera
	var from := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	var e := StoneHold.nearest(stones_in("bench"), from, dir, CLICK_REACH)
	if e.is_empty() or not room.geode_bench.has_geode():
		return e
	var rock := room.geode_bench.active
	var c := rock.global_position
	var near := (from + dir * (c - from).dot(dir)).distance_to(c) < float(rock.get_meta("radius")) * 1.02
	return {} if near else e


func _show_label() -> void:
	var on := not hovered.is_empty() and not room.player.busy and not room.player.is_transitioning() and not room.geode_bench.is_busy()
	_label.visible = on
	if not on:
		return
	var text: String = Minerals.info(hovered["mineral"])["tr"]
	if _label_text.text != text:
		_label_text.text = text
		_label.reset_size()
	var p := room.camera.unproject_position((hovered["at"] as Transform3D).origin + Vector3(0, float(hovered["size"]) * 1.9, 0))
	_label.position = (p - Vector2(_label.size.x * 0.5, _label.size.y + 8.0)).round()


# --- the card ---------------------------------------------------------------------------------------------

func _build_card() -> void:
	if card != null:
		card.queue_free()
	if _hints != null:
		_hints.queue_free()
	var e := now()
	var m: StringName = e["mineral"]
	var s: Dictionary = e["stone"]
	var v := UiKit.column(7)
	v.add_child(UiKit.heading(Minerals.info(m)["tr"], 30))
	v.add_child(UiKit.text(Minerals.rarity(m), 18, UiKit.ORANGE, UiKit.STRONG))
	v.add_child(UiKit.seam())
	if s.is_empty():
		var p := UiKit.para("Süs taşı, satılmaz.", 18, UiKit.INK_SOFT)
		p.custom_minimum_size.x = 250
		v.add_child(p)
	else:
		v.add_child(_line("Durumu", UiKit.text(Economy.QUALITY_NAME[s["quality"]], 19, UiKit.INK, UiKit.STRONG)))
		if s["polished"]:
			v.add_child(_line("Yüzü", UiKit.text("Parlatılmış", 19, UiKit.INK, UiKit.STRONG)))
		elif float(s.get("clean", 1.0)) < 0.9:
			v.add_child(_line("Yüzü", UiKit.text("Kirli", 19, UiKit.ORANGE, UiKit.STRONG)))
		if state.has_tool("scale"):
			v.add_child(_line("Ağırlığı", UiKit.text("%d gr" % int(s["grams"]), 19, UiKit.INK, UiKit.STRONG)))
		v.add_child(_line("Ederi", UiKit.money(state.price_of(s), 20)))
		v.add_child(_line("Sende", UiKit.text("%d tane" % state.count(m), 19)))
	card = UiKit.boxed(UiKit.sheet_box(Vector2(26, 20)), v)
	card.name = "Card"
	card.custom_minimum_size.x = 292
	card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.offset_right = -92
	card.offset_left = -92
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.get_node("Root").add_child(card)
	var row := UiKit.row(8, [UiKit.text("Fareyle çevir, tekerlekle yaklaştır" if room.player.mode != WorkshopPlayer.BENCH else "Basılı tutup çevir, tekerlekle yaklaştır", 17)])
	if list.size() > 1:
		row.add_child(UiKit.gap(6.0))
		row.add_child(UiKit.key(KeyMap.name_of("move_left"), 15))
		row.add_child(UiKit.key(KeyMap.name_of("move_right"), 15))
		row.add_child(UiKit.text("Diğer taşlar", 17))
	row.add_child(UiKit.gap(6.0))
	row.add_child(UiKit.key(KeyMap.name_of("interact"), 15))
	row.add_child(UiKit.text("Yerine koy", 17))
	_hints = UiKit.boxed(UiKit.slip_box(Vector2(17, 8), 20.0), row)
	_hints.name = "Hints"
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints.offset_bottom = -20
	_hints.offset_top = -20
	layer.get_node("Root").add_child(_hints)


static func _line(caption: String, value: Control) -> Control:
	return UiKit.row(8, [UiKit.grow(UiKit.text(caption, 18, UiKit.INK_SOFT)), value])
