class_name DroneHud
extends CanvasLayer
## What the pilot has in front of them while the drone flies: an enamel
## instrument plate with the battery, a round radar, the cage and the bin; the
## compass with the way home; the claws that close round a stone; and the
## stones the scanner found, with name, weight and distance.

const TELL_TIME := 3.8
const PLATE := Vector2(596, 116)
const DISH := 62.0                              # the radar's glass
const DISH_Y := -76.0
const RANGE := 46.0                             # metres from the middle of the radar to its rim
const TAPE := Vector2(452, 30)
const TAPE_SPAN := 100.0                        # degrees across the tape
const NAMED := 6                                # so many found stones get a label, the nearest first
const SLIDE := 260.0                            # an arrow moves this far along the edge to stand clear
const GLASS := Color("10293a")
const FAINT := Color("2c5166")
const LINE := Color("a8e6ea")
const WARM := Color("f0b35c")
const VIOLET := Color("c3a4f4")
const ALARM := Color("d8562e")
## The steps of the first flight: [key, words]. {q} and the like are the player's own keys.
const GUIDE := [
	["{w}", "Fareyle etrafa bak, {w} ile o yöne uç."],
	["{m}", "Haritayı aç, almak istediğin taşa tıkla."],
	["Sağ tık", "Tarayıcıyı çalıştır. Taşlar birkaç saniye parlar."],
	["", "Parlayan bir taşa yaklaş."],
	["Sol tık", "Basılı tut, kollar taşı alsın."],
	["{q}", "Taş sepette. Bir tane daha al, sonra {q} ile eve dön."],
]
const KEYS_FLIGHTS := 4                         # the slip with the keys stays for the first flights

var station: DroneStation
var root: Control
var glass: ColorRect
var marks: Control
var ground: Control
var plate: Control
var tape: Control
var card: PanelContainer
var told: PanelContainer
var lesson: PanelContainer
var keys: PanelContainer
var _told_label: Label
var _told_left := 0.0
var _card_key := ""
var _sweep := 0.0
var _flash := 0.0                               # the plate's lamp after a scan
var _outline := PackedVector2Array()
var _outline_k := 0.0
var _slip: StyleBox
var _labels: Array[Rect2] = []
var _taken: Array[Rect2] = []                   # what no label may cover: the rings, the instruments, the drone
var _spots := {}                                # where the label of a stone stood last (it stays there while it can)
var _arrows: Array[Vector2] = []


func _init() -> void:
	layer = 5
	name = "DroneHud"


func setup(p_station: DroneStation) -> void:
	station = p_station
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	glass = ColorRect.new()
	glass.name = "Glass"
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Kept.shader("drone_glass")
	glass.material = m
	glass.visible = false
	root.add_child(glass)
	_slip = UiKit.slip_box(Vector2.ZERO, 16.0)
	marks = _sheet("Marks", _draw_marks)
	tape = _sheet("Tape", _draw_tape)
	ground = _sheet("PlateGround", _draw_ground)
	plate = _sheet("Plate", _draw_plate)
	card = UiKit.boxed(UiKit.slip_box(Vector2(14, 9)), Control.new())
	card.visible = false
	root.add_child(card)
	_told_label = UiKit.text("", 20, UiKit.INK, UiKit.STRONG)
	told = _low_slip(UiKit.boxed(UiKit.slip_box(Vector2(22, 9), 20.0), _told_label), -168.0)
	told.visible = false
	if int(station.state.stats["flights"]) < KEYS_FLIGHTS:
		_build_keys()
	step(0.0)


func _sheet(n: String, paint: Callable) -> Control:
	var c := Control.new()
	c.name = n
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(paint)
	root.add_child(c)
	return c


func _low_slip(p: PanelContainer, y: float) -> PanelContainer:
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_top = y * UiKit.text_scale
	p.offset_bottom = y * UiKit.text_scale
	root.add_child(p)
	return p


## The keys, for as long as they are new.
func _build_keys() -> void:
	var c := UiKit.column(5)
	var move := UiKit.row(4)
	for a: String in ["move_forward", "move_left", "move_back", "move_right"]:
		move.add_child(UiKit.key(KeyMap.name_of(a), 14))
	c.add_child(_key_row(move, "Uç"))
	c.add_child(_key_row(UiKit.row(4, [UiKit.key(KeyMap.name_of("drone_up"), 14), UiKit.key(KeyMap.name_of("drone_down"), 14)]), "Yüksel, alçal"))
	c.add_child(_key_row(UiKit.key(KeyMap.name_of("sprint"), 14), "Hızlan"))
	c.add_child(_key_row(UiKit.key("Sağ tık", 14), "Tara"))
	c.add_child(_key_row(UiKit.key("Sol tık", 14), "Taşı al"))
	c.add_child(_key_row(UiKit.key(KeyMap.name_of("map"), 14), "Harita"))
	c.add_child(_key_row(UiKit.key(KeyMap.name_of("view"), 14), "Dronun gözü"))
	c.add_child(_key_row(UiKit.key(KeyMap.name_of("leave_bench"), 14), "Eve dön"))
	keys = UiKit.boxed(UiKit.slip_box(Vector2(14, 10)), c)
	keys.name = "Keys"
	keys.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	keys.offset_left = 24
	keys.offset_top = -20
	keys.offset_bottom = -20
	root.add_child(keys)


static func _key_row(caps: Control, what: String) -> Control:
	caps.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return UiKit.row(9, [caps, UiKit.text(what, 16)])


# --- what the station tells it ----------------------------------------------------------------

func tell(s: String) -> void:
	_told_label.text = s
	_told_left = TELL_TIME
	told.visible = true
	told.modulate.a = 1.0
	told.reset_size()


static func own_keys(s: String) -> String:
	return s.replace("{w}", KeyMap.name_of("move_forward")).replace("{q}", KeyMap.name_of("leave_bench")).replace("{m}", KeyMap.name_of("map"))


## Shows one step of the first flight.
func guide(i: int) -> void:
	if lesson != null:
		lesson.queue_free()
		lesson = null
	if i < 0 or i >= GUIDE.size():
		return
	var row := UiKit.row(12)
	if GUIDE[i][0] != "":
		row.add_child(UiKit.key(own_keys(GUIDE[i][0]), 17))
	row.add_child(UiKit.text(own_keys(GUIDE[i][1]), 21))
	row.add_child(UiKit.gap(4.0))
	var dots := Control.new()
	dots.custom_minimum_size = Vector2(GUIDE.size() * 13.0, 12)
	dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dots.draw.connect(func() -> void:
		for k in GUIDE.size():
			var c := Vector2(6.0 + 13.0 * k, 6.0)
			if k <= i:
				dots.draw_circle(c, 4.0, UiKit.ORANGE_FILL if k == i else UiKit.INK, true, -1.0, true)
			else:
				dots.draw_arc(c, 3.6, 0.0, TAU, 20, UiKit.INK, 1.4, true))
	row.add_child(dots)
	lesson = UiKit.boxed(UiKit.slip_box(Vector2(20, 10)), row)
	lesson.name = "Lesson"
	lesson.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lesson.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lesson.offset_top = 96.0 * UiKit.text_scale
	root.add_child(lesson)
	UiSounds.play("write")


func caught(info: Dictionary) -> void:
	tell("Uğuldayan taş! Bunu kırma, dinle." if info["memory"] != "" else "%s, %d gram." % [GeodeBench.SHELL_NAMES[info["shell"]], int(info["grams"])])


func scanned() -> void:
	_flash = 1.0


func found(_stone: Dictionary) -> void:
	UiSounds.play("found")


func view_changed() -> void:
	tell("Dronun gözünden." if station.own_eye else "Dronun arkasından.")


# --- every frame --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_sweep = fposmod(_sweep + delta * 1.9, TAU)
	_flash = maxf(0.0, _flash - delta * 0.8)
	var m := glass.material as ShaderMaterial
	var fault: String = station.drone()["fault"]
	var weak := maxf(station.noise * 0.9, station.knock * 0.35)
	glass.visible = weak > 0.02 or fault == "lens" or station.own_eye
	if glass.visible:
		m.set_shader_parameter("weak", weak)
		m.set_shader_parameter("grime", 1.0 if fault == "lens" else 0.0)
		m.set_shader_parameter("eye", 1.0 if station.own_eye else 0.0)
		m.set_shader_parameter("aspect", root.size.x / maxf(root.size.y, 1.0))
	for c: Control in [marks, plate, tape]:
		c.queue_redraw()
	_show_card()
	if _told_left > 0.0:
		_told_left -= delta
		if _told_left <= 0.0:
			told.visible = false
		elif _told_left < 0.4:
			told.modulate.a = _told_left / 0.4


## The stone between the claws: its picture, its name and what it weighs.
func _show_card() -> void:
	var s := station.aim
	card.visible = not s.is_empty() and station.mode == DroneStation.Mode.FLY
	if not card.visible:
		return
	var info: Dictionary = s["info"]
	var key := "%s%d" % [info["shell"], info["grams"]]
	if key != _card_key:
		_card_key = key
		UiKit.clear(card)
		card.add_child(UiKit.row(9, [UiKit.image(UiKit.pic("shell_" + String(info["shell"])), 44), UiKit.column(0, [
			UiKit.text(GeodeBench.SHELL_NAMES[info["shell"]], 19, UiKit.PURPLE if info["memory"] != "" else UiKit.INK, UiKit.STRONG),
			UiKit.text("%d gr" % int(info["grams"]), 17, UiKit.INK_SOFT)])]))
		card.reset_size()
	var p := _on_screen(s["at"])
	var r := _claw_radius(s)
	var gap := _ring(r) + 12.0
	var x := p.x + gap
	if x + card.size.x > root.size.x - 16.0:
		x = p.x - gap - card.size.x
	card.position = Vector2(x, clampf(p.y - card.size.y / 2.0, 90.0, root.size.y - card.size.y - 170.0))


func _camera() -> Camera3D:
	return station.room.camera


## Where a point of the belt is in the picture; INF when it is behind.
func _on_screen(p: Vector3) -> Vector2:
	var cam := _camera()
	if not cam.is_inside_tree() or cam.is_position_behind(p):
		return Vector2.INF
	return cam.unproject_position(p)


func _claw_radius(s: Dictionary) -> float:
	var cam := _camera()
	var d := maxf(0.3, cam.global_position.distance_to(s["at"]))
	return clampf(float(s["r"]) / d / tan(deg_to_rad(cam.fov) / 2.0) * root.size.y / 2.0, 14.0, root.size.y * 0.26)


## The ring round a stone of this size that fills while the claws close.
static func _ring(r: float) -> float:
	return r + minf(r * 0.9, 54.0) + 9.0


static func _write(c: Control, at: Vector2, s: String, size: float, colour: Color, f := UiKit.HEAD, align := 0.0) -> float:
	var font := UiKit.font(f)
	var px := roundi(size)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	c.draw_string(font, at - Vector2(w * align, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)
	return w


# --- the claws and the found stones -----------------------------------------------------------------

func _draw_marks() -> void:
	if station.mode != DroneStation.Mode.FLY:
		return
	_labels.clear()
	_arrows.clear()
	var rest := 1.0 - station.at_work()                         # nothing else while the claws are watched
	_draw_found(rest)
	_draw_picked(rest)
	var mid := root.size / 2.0
	if station.own_eye:
		_draw_level(mid, rest)
	var s := station.aim
	if s.is_empty():
		if rest < 1.0:
			return
		if not station.own_eye:
			mid = _on_screen(station.sight())
			if mid == Vector2.INF:
				return
		_draw_claws(mid, 24.0, 0.0, Color(UiKit.FACE, 0.80))
		marks.draw_circle(mid, 2.2, Color(UiKit.FACE, 0.95), true, -1.0, true)
		return
	var p := _on_screen(s["at"])
	if p == Vector2.INF:
		return
	var r := _claw_radius(s)
	var g := station.grab
	_draw_claws(p, r + lerpf(minf(r * 0.75, 44.0), minf(r * 0.12, 10.0), g) + 5.0, g, UiKit.FACE)
	if g > 0.0:
		var ring := _ring(r)
		marks.draw_arc(p, ring, -PI / 2.0, -PI / 2.0 + TAU * g, 64, UiKit.INK, 7.0, true)
		marks.draw_arc(p, ring, -PI / 2.0, -PI / 2.0 + TAU * g, 64, UiKit.ORANGE_FILL, 4.0, true)
	elif not station.pressing and lesson == null and keys != null:
		var y := p.y - r * 1.8 - 22.0 - 28.0 * UiKit.text_scale
		var w := UiKit.font(UiKit.STRONG).get_string_size("Sol tık: basılı tut", HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.px(16)).x
		var box := Rect2(p.x - w / 2.0 - 12.0, y, w + 24.0, 28.0 * UiKit.text_scale)
		marks.draw_style_box(_slip, box)
		_write(marks, Vector2(p.x, y + 20.0 * UiKit.text_scale), "Sol tık: basılı tut", UiKit.px(16), UiKit.INK, UiKit.STRONG, 0.5)


## Three hooked fingers round a point; they turn a little as they close.
func _draw_claws(at: Vector2, r: float, close: float, colour: Color) -> void:
	for i in 3:
		var a := -PI / 2.0 + TAU * i / 3.0 + close * 0.5
		var pts := PackedVector2Array()
		for k in 9:
			var t := lerpf(-0.50, 0.50, k / 8.0)
			pts.append(at + Vector2.from_angle(a + t) * r)
		var n := pts.size() - 1
		var tip_a := at + Vector2.from_angle(a - 0.50) * (r * 0.80)
		var tip_b := at + Vector2.from_angle(a + 0.50) * (r * 0.80)
		var line := PackedVector2Array([tip_a]) + pts + PackedVector2Array([tip_b])
		marks.draw_polyline(line, Color(UiKit.INK, colour.a * 0.75), 5.5, true)
		marks.draw_polyline(line, colour, 2.6, true)
		marks.draw_line(pts[n / 2], at + Vector2.from_angle(a) * (r + 7.0), Color(UiKit.INK, colour.a * 0.75), 5.5, true)
		marks.draw_line(pts[n / 2], at + Vector2.from_angle(a) * (r + 7.0), colour, 2.6, true)


## A ladder that shows how far the eye looks up or down.
func _draw_level(mid: Vector2, show: float) -> void:
	var cam := _camera()
	var per := root.size.y / cam.fov
	var x := mid.x + 168.0
	for d in range(-80, 81, 10):
		var y := mid.y - (d - rad_to_deg(station.pitch)) * per
		if absf(y - mid.y) > 150.0:
			continue
		var fade := (1.0 - smoothstep(90.0, 150.0, absf(y - mid.y))) * show
		var long := 30.0 if d == 0 else (18.0 if d % 30 == 0 else 11.0)
		marks.draw_line(Vector2(x, y), Vector2(x + long, y), Color(UiKit.INK, 0.6 * fade), 4.0)
		marks.draw_line(Vector2(x, y), Vector2(x + long, y), Color(UiKit.FACE, 0.9 * fade), 1.8)
		if d % 30 == 0:
			_write(marks, Vector2(x + long + 8.0, y + 5.0), str(d), 15.0, Color(UiKit.FACE, 0.9 * fade))


## A ring round every stone that still glows; the nearest also carry a label.
## Those outside the picture show as an arrow at its edge, clear of the labels.
func _draw_found(show: float) -> void:
	var lit: Array[Dictionary] = []
	for s in station.belt.stones:
		if float(s["seen"]) > 0.0 and s != station.aim:
			lit.append(s)
	if lit.is_empty():
		_spots.clear()
		return
	lit.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return station.at.distance_squared_to(a["at"]) < station.at.distance_squared_to(b["at"]))
	var outside: Array[Dictionary] = []
	var named: Array[Dictionary] = []
	var hidden := _instruments()
	_taken = hidden.duplicate()
	if not station.own_eye:
		_taken.append(_drone_box())
	for c: Control in [card, told, lesson, keys]:
		if c != null and c.visible:
			_taken.append(c.get_rect())
	for i in lit.size():
		var s := lit[i]
		var a := smoothstep(0.0, 0.6, float(s["seen"])) * show
		if a <= 0.0:
			continue
		var memory: bool = s["info"]["memory"] != ""
		var colour := Color(VIOLET if memory else WARM, a)
		var p := _on_screen(s["at"])
		var far := station.at.distance_to(s["at"])
		if p == Vector2.INF or not Rect2(Vector2.ZERO, root.size).has_point(p) or hidden.any(func(o: Rect2) -> bool: return o.has_point(p)):
			if i < NAMED:
				outside.append({"at": s["at"], "colour": colour, "far": far, "a": a})
			continue
		var r := _claw_radius(s) + 7.0
		marks.draw_arc(p, r, 0.0, TAU, 40, Color(UiKit.INK, 0.55 * a), 5.0, true)
		marks.draw_arc(p, r, 0.0, TAU, 40, colour, 2.4, true)
		_taken.append(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0))
		if i < NAMED:
			named.append({"p": p, "r": r, "s": s, "line": "%d gr, %d m" % [int(s["info"]["grams"]), roundi(far)], "memory": memory, "a": a})
	for n in named:                                             # once every ring is known
		_label(n["p"], n["r"], n["s"], n["line"], n["memory"], n["a"])
	for o in outside:
		_draw_edge_arrow(o["at"], o["colour"], o["far"], o["a"])


## What the instruments cover of the picture.
func _instruments() -> Array[Rect2]:
	var k := UiKit.text_scale
	var o := Vector2(root.size.x / 2.0, root.size.y - 16.0)
	return [Rect2(o - Vector2(PLATE.x / 2.0, PLATE.y) * k, PLATE * k), Rect2(o + Vector2(-DISH - 12.0, DISH_Y - DISH - 12.0) * k, Vector2.ONE * (DISH + 12.0) * 2.0 * k)]


## Where the drone itself is in the picture, seen from behind.
func _drone_box() -> Rect2:
	var p := _on_screen(station.at)
	if p == Vector2.INF:
		return Rect2()
	var half := absf(_on_screen(station.at + _camera().global_basis.x * 0.6).x - p.x)
	return Rect2(p - Vector2(half, half * 0.7), Vector2(half * 2.0, half * 1.4))


## Room for a label of this size by a ring: above it, beside it, below it,
## wherever it covers nothing. An empty one when there is none.
func _room_for(key: int, p: Vector2, r: float, size: Vector2) -> Rect2:
	var top := 78.0 * UiKit.text_scale
	var free := Rect2(12.0, top, root.size.x - 24.0, root.size.y - top - 12.0)
	var x := clampf(p.x - size.x / 2.0, free.position.x, free.end.x - size.x)
	var spots := [Vector2(x, p.y - r - 16.0 - size.y), Vector2(p.x + r + 14.0, p.y - size.y / 2.0), Vector2(p.x - r - 14.0 - size.x, p.y - size.y / 2.0),
		Vector2(x, p.y + r + 16.0), Vector2(x, p.y - r - 24.0 - size.y * 2.0), Vector2(x, p.y - r - 32.0 - size.y * 3.0)]
	var order := range(spots.size())
	if _spots.has(key):
		order.push_front(_spots[key])
	for i: int in order:
		var box := Rect2(spots[i], size)
		var covers := func(o: Rect2) -> bool: return o.grow(4.0).intersects(box)
		if free.encloses(box) and not _labels.any(covers) and not _taken.any(covers):
			_spots[key] = i
			return box
	return Rect2()


func _label(p: Vector2, r: float, s: Dictionary, line: String, memory: bool, a: float) -> void:
	var k := UiKit.text_scale
	var title: String = GeodeBench.SHELL_NAMES[s["info"]["shell"]]
	var w := maxf(UiKit.font(UiKit.STRONG).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.px(16)).x, UiKit.font(UiKit.BODY).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.px(15)).x) + 20.0
	var h := 44.0 * k
	var box := _room_for((s["node"] as Node).get_instance_id(), p, r, Vector2(w, h))
	if not box.has_area():
		return
	_labels.append(box)
	var to := Vector2(clampf(p.x, box.position.x + 8.0, box.end.x - 8.0), box.end.y if box.end.y < p.y else box.position.y)
	if p.y > box.position.y and p.y < box.end.y:                # beside the ring
		to = Vector2(box.position.x if box.position.x > p.x else box.end.x, p.y)
	marks.draw_line(p + (to - p).normalized() * r, to, Color(UiKit.FACE, 0.9 * a), 2.0, true)
	marks.draw_set_transform(Vector2.ZERO)
	marks.draw_style_box(SoftBox.card(Color(UiKit.FACE, a), 11.0, Vector2.ZERO, Color(UiKit.PURPLE if memory else UiKit.RIM, a), 2.0), box)
	_write(marks, box.position + Vector2(10, 18.0 * k), title, UiKit.px(16), Color(UiKit.PURPLE if memory else UiKit.INK, a), UiKit.STRONG)
	_write(marks, box.position + Vector2(10, 36.0 * k), line, UiKit.px(15), Color(UiKit.INK_SOFT, a), UiKit.BODY)


func _draw_edge_arrow(world: Vector3, colour: Color, far: float, a: float) -> void:
	var cam := _camera()
	var v := world * cam.global_transform                       # camera space
	var dir := Vector2(v.x, -v.y)
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	var frame := _frame()
	var mid := frame.get_center()
	var half := frame.size / 2.0
	var t := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var p := mid + dir * t
	if _arrows.any(func(o: Vector2) -> bool: return o.distance_to(p) < 46.0):       # a nearer stone lies the same way
		return
	_arrows.append(p)
	p = _free_place(p, dir, frame)
	if p == Vector2.INF:
		return
	_taken.append(_arrow_box(p, dir))
	var side := dir.orthogonal()
	var tri := PackedVector2Array([p + dir * 14.0, p - dir * 5.0 + side * 10.0, p - dir * 5.0 - side * 10.0])
	marks.draw_colored_polygon(tri, colour)
	marks.draw_polyline(tri + PackedVector2Array([tri[0]]), Color(UiKit.INK, 0.8 * a), 1.8, true)
	var at := p - dir * 26.0 + Vector2(0, 6)
	marks.draw_string_outline(UiKit.font(UiKit.HEAD), at - Vector2(16, 0), "%d m" % roundi(far), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.px(16), 5, Color(UiKit.INK, 0.8 * a))
	_write(marks, at - Vector2(16, 0), "%d m" % roundi(far), UiKit.px(16), Color(UiKit.FACE, a))


## The stone picked on the map: a pin over it, or an arrow at the picture's edge.
func _draw_picked(show: float) -> void:
	var s := station.mark
	if s.is_empty() or s == station.aim or show <= 0.0:
		return
	var at := BeltField.place(s)
	var far := station.at.distance_to(at)
	var p := _on_screen(at)
	if p == Vector2.INF or not Rect2(Vector2.ZERO, root.size).has_point(p) or _instruments().any(func(o: Rect2) -> bool: return o.has_point(p)):
		_draw_edge_arrow(at, Color(UiKit.ORANGE_FILL, show), far, show)
		return
	var over := _claw_radius(s) + 14.0 if s["known"] else 0.0
	UiKit.draw_pin(marks, p - Vector2(0, over), 1.25 * UiKit.text_scale, show)
	if float(s["seen"]) <= 0.0:                                 # one that glows has its label already
		FlightMap.words(marks, p - Vector2(0, over) + Vector2(14.0, -12.0) * UiKit.text_scale, "%d m" % roundi(far), 17, Color(UiKit.FACE, show), 0.0)


## The arrows to the stones outside the picture stand along this edge.
func _frame() -> Rect2:
	var top := 84.0 * UiKit.text_scale
	return Rect2(46.0, top, root.size.x - 92.0, minf(root.size.y - 166.0, _instruments()[0].position.y - 26.0) - top)


## The place on the edge nearest to p where an arrow and its distance cover
## nothing. INF when all of the edge near it is taken.
func _free_place(p: Vector2, dir: Vector2, frame: Rect2) -> Vector2:
	var upright := absf(p.x - frame.position.x) < 1.0 or absf(p.x - frame.end.x) < 1.0
	var along := Vector2.DOWN if upright else Vector2.RIGHT
	var box := _arrow_box(p, dir)
	var ways: Array[float] = [0.0]
	var blocks: Array[Rect2] = []
	for o: Rect2 in _labels + _taken:
		var b := o.grow(4.0)
		var strip := Rect2(box.position.x, b.position.y, box.size.x, b.size.y) if upright else Rect2(b.position.x, box.position.y, b.size.x, box.size.y)
		if o.has_area() and b.intersects(strip):
			blocks.append(b.grow(-0.01))
			ways.append((b.position - box.end).dot(along))
			ways.append((b.end - box.position).dot(along))
	ways.sort_custom(func(x: float, y: float) -> bool: return absf(x) < absf(y))
	for way in ways:
		var q := p + along * way
		if absf(way) > SLIDE or not frame.grow(1.0).has_point(q):
			continue
		var there := Rect2(box.position + along * way, box.size)
		if not blocks.any(func(o: Rect2) -> bool: return o.intersects(there)):
			return q
	return Vector2.INF


## What an arrow and its distance cover.
static func _arrow_box(p: Vector2, dir: Vector2) -> Rect2:
	var text := p - dir * 26.0 + Vector2(-16, 6)
	return Rect2(text - Vector2(0, 16.0 * UiKit.text_scale), Vector2(46, 20) * UiKit.text_scale).merge(Rect2(p - Vector2(12, 12), Vector2(24, 24)))


# --- the compass tape ----------------------------------------------------------------------------------

func _draw_tape() -> void:
	var k := UiKit.text_scale
	var size := TAPE * k
	var o := Vector2(root.size.x / 2.0, 18.0)
	var box := Rect2(o.x - size.x / 2.0, o.y, size.x, size.y)
	tape.draw_style_box(_slip, box.grow_individual(10.0, 4.0, 10.0, 4.0))
	var per := size.x / TAPE_SPAN
	var look := -rad_to_deg(station.yaw)
	for d in range(floori((look - TAPE_SPAN / 2.0) / 5.0) * 5, ceili((look + TAPE_SPAN / 2.0) / 5.0) * 5 + 1, 5):
		var x := (d - look) * per
		if absf(x) > size.x / 2.0 - 2.0:
			continue
		var big := posmod(d, 30) == 0
		tape.draw_line(Vector2(o.x + x, box.end.y), Vector2(o.x + x, box.end.y - (13.0 if big else 7.0) * k), UiKit.INK, 1.6 if big else 1.2)
		if big and absf(x) < size.x / 2.0 - 14.0:
			_write(tape, Vector2(o.x + x, o.y + 14.0 * k), "%d°" % posmod(d, 360), UiKit.px(14), UiKit.INK_SOFT, UiKit.HEAD, 0.5)
	# stones that were found, then the ship above them
	for s in station.belt.stones:
		if s["known"]:
			var x := _bearing(s["at"], look) * per
			if absf(x) < size.x / 2.0 - 4.0:
				tape.draw_circle(Vector2(o.x + x, box.end.y - 4.0 * k), 3.6 * k, UiKit.PURPLE if s["info"]["memory"] != "" else UiKit.ORANGE_FILL, true, -1.0, true)
	if not station.mark.is_empty():
		var x := clampf(_bearing(BeltField.place(station.mark), look) * per, -size.x / 2.0 + 6.0, size.x / 2.0 - 6.0)
		UiKit.draw_pin(tape, Vector2(o.x + x, box.end.y - 1.0), 0.95 * k)
	var home := _bearing(DroneStation.DOOR, look)
	var hx := clampf(home * per, -size.x / 2.0 + 8.0, size.x / 2.0 - 8.0)
	var hp := Vector2(o.x + hx, box.end.y + 13.0 * k)
	_draw_ship(tape, hp, 8.0 * k, UiKit.FACE, UiKit.INK)
	if absf(home * per) > size.x / 2.0 - 8.0:
		var way := Vector2.RIGHT if home > 0.0 else Vector2.LEFT
		var tip := hp + way * 22.0 * k
		tape.draw_colored_polygon(PackedVector2Array([tip, tip - way * 9.0 * k + Vector2(0, 6.0 * k), tip - way * 9.0 * k - Vector2(0, 6.0 * k)]), UiKit.FACE)
	var far := "Eklips %d m" % roundi(station.at.distance_to(DroneStation.DOOR))
	var f := UiKit.font(UiKit.HEAD)
	var w := f.get_string_size(far, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.px(18)).x
	var tx := hp.x + 18.0 * k if hx < 0.0 or absf(hx) < size.x / 2.0 - w - 40.0 else hp.x - 18.0 * k - w
	if home > 0.0 and absf(home * per) > size.x / 2.0 - 8.0:
		tx = hp.x - 18.0 * k - w
	elif absf(home * per) > size.x / 2.0 - 8.0:
		tx = hp.x + 16.0 * k
	var at := Vector2(tx, hp.y + 6.0 * k)
	tape.draw_string_outline(f, at, far, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.px(18), 6, Color(UiKit.INK, 0.85))
	tape.draw_string(f, at, far, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.px(18), UiKit.FACE)
	# the notch in the middle: straight ahead
	tape.draw_colored_polygon(PackedVector2Array([Vector2(o.x - 7.0 * k, o.y - 5.0), Vector2(o.x + 7.0 * k, o.y - 5.0), Vector2(o.x, o.y + 6.0 * k)]), UiKit.ORANGE_FILL)


## Degrees to the right of where the pilot looks.
func _bearing(p: Vector3, look: float) -> float:
	var rel := p - station.at
	return wrapf(rad_to_deg(atan2(rel.x, -rel.z)) - look, -180.0, 180.0)


## The ship from the front: vaulted roof, feet of the hull.
static func _draw_ship(c: Control, at: Vector2, r: float, fill: Color, edge: Color) -> void:
	var pts := PackedVector2Array()
	for p in [Vector2(-1.15, 0.75), Vector2(-1.15, -0.25), Vector2(-0.70, -0.85), Vector2(0.70, -0.85), Vector2(1.15, -0.25), Vector2(1.15, 0.75)]:
		pts.append(at + p * r)
	c.draw_colored_polygon(pts, fill)
	c.draw_polyline(pts + PackedVector2Array([pts[0]]), edge, 1.8, true)
	c.draw_line(at + Vector2(-0.70, 0.05) * r, at + Vector2(0.70, 0.05) * r, edge, 2.4)


# --- the instrument plate ---------------------------------------------------------------------------------

## The plate's outline: a long rounded plate with the round of the radar on it.
func _plate_shape(k: float) -> PackedVector2Array:
	if is_equal_approx(k, _outline_k):
		return _outline
	_outline_k = k
	var rect := PackedVector2Array()
	var r := 22.0
	var half := PLATE / 2.0
	for c: Array in [[Vector2(half.x - r, -r), 0.0], [Vector2(-half.x + r, -r), PI / 2.0], [Vector2(-half.x + r, -PLATE.y + r), PI], [Vector2(half.x - r, -PLATE.y + r), PI * 1.5]]:
		for i in 9:
			rect.append(((c[0] as Vector2) + Vector2.from_angle(float(c[1]) + PI / 2.0 * i / 8.0) * r) * k)
	var round_ := PackedVector2Array()
	for i in 64:
		round_.append((Vector2(0, DISH_Y) + Vector2.from_angle(TAU * i / 64.0) * (DISH + 12.0)) * k)
	var all := Geometry2D.merge_polygons(rect, round_)
	_outline = all[0]
	return _outline


## The ground of the plate: a card like the others, in this shape. It is drawn
## again only when the window or the size of the letters changes.
func _draw_ground() -> void:
	var k := UiKit.text_scale
	var o := _foot()
	var shape := _plate_shape(k)
	for i in 6:                                    # the soft shadow
		_fill(ground, shape, 2.0 + i * 2.2, o + Vector2(0, 4), Color(0.10, 0.07, 0.06, 0.075))
	_fill(ground, shape, 0.0, o, UiKit.RIM)
	var melt := 7
	for i in melt:
		_fill(ground, shape, -2.5 - i, o, UiKit.FACE.lerp(UiKit.RIM, 0.42 * (1.0 - float(i) / (melt - 1.0))))
	for side: float in [-1.0, 1.0]:
		UiKit.bar(ground, Rect2(o + Vector2(side * 185.0 - 97.0, -45.0) * k, Vector2(194.0 * k, 2.0)), UiKit.SEAM)


## The outline `by` pixels wider (or narrower), filled, its edge smoothed.
func _fill(c: Control, shape: PackedVector2Array, by: float, o: Vector2, colour: Color) -> void:
	for part in Geometry2D.offset_polygon(shape, by, Geometry2D.JOIN_ROUND) if by != 0.0 else [shape]:
		var at := PackedVector2Array()
		for p: Vector2 in part:
			at.append(p + o)
		c.draw_colored_polygon(at, colour)
		if colour.a >= 1.0:
			c.draw_polyline(at + PackedVector2Array([at[0]]), colour, 1.0, true)


func _foot() -> Vector2:
	return Vector2(root.size.x / 2.0, root.size.y - 18.0)


func _draw_plate() -> void:
	var k := UiKit.text_scale
	var o := _foot()
	_draw_battery(o + Vector2(-276, 0) * k, k)
	_draw_drone(o + Vector2(-276, 0) * k, k)
	_draw_cage(o + Vector2(90, 0) * k, k)
	_draw_bin(o + Vector2(90, 0) * k, k)
	_draw_dish(o + Vector2(0, DISH_Y) * k, k)


func _draw_battery(o: Vector2, k: float) -> void:
	var share: float = station.drone()["cell"]
	var low := share < DroneStation.LOW_CELL
	_write(plate, o + Vector2(0, -88) * k, "Pil", 17.0 * k, UiKit.INK_SOFT)
	_write(plate, o + Vector2(186, -88) * k, "%%%d" % ceili(share * 100.0), 19.0 * k, UiKit.ORANGE if low else UiKit.INK, UiKit.HEAD_BOLD, 1.0)
	var blink := 0.55 + 0.45 * sin(station._clock * 7.0) if low else 1.0
	for i in 4:
		var r := Rect2(o + Vector2(i * 46.0, -81.0) * k, Vector2(41, 25) * k)
		UiKit.patch(plate, r, UiKit.SEAM, 7.0 * k)
		var fill := clampf(share * 4.0 - i, 0.0, 1.0)
		if fill > 0.0:
			UiKit.patch(plate, Rect2(r.position, Vector2(maxf(8.0 * k, r.size.x * fill), r.size.y)), Color(ALARM, blink) if low else UiKit.TEAL, 7.0 * k)
	UiKit.patch(plate, Rect2(o + Vector2(181.0, -74.0) * k, Vector2(5, 11) * k), UiKit.SEAM, 2.0 * k)


## The drone from above: which jets push, and how fast it goes.
func _draw_drone(o: Vector2, k: float) -> void:
	var c := o + Vector2(24, -22) * k
	var fault: String = station.drone()["fault"]
	UiKit.patch(plate, Rect2(c - Vector2(9, 13) * k, Vector2(18, 26) * k), UiKit.INK_SOFT, 7.0 * k)
	plate.draw_circle(c + Vector2(0, -8) * k, 3.0 * k, LINE, true, -1.0, true)
	var push := station.push
	for i in 4:
		var side := Vector2(-1 if i % 2 == 0 else 1, 1 if i < 2 else -1)       # BL BR FL FR
		var p := c + Vector2(17, 9) * side * k
		var burn := clampf(0.18 + push.length() * 0.9 + push.x * -side.x * 0.35, 0.0, 1.0)
		var dead := fault == "jet" and i == 0
		plate.draw_circle(p, 6.6 * k, GLASS, true, -1.0, true)
		plate.draw_circle(p, 4.6 * k * (0.35 if dead else 1.0), Color(ALARM if dead else WARM, 1.0 if dead else 0.25 + 0.75 * burn), true, -1.0, true)
	var v := station.vel.length()
	var w := _write(plate, o + Vector2(56, -13) * k, ("%.1f" % v).replace(".", ","), 27.0 * k, UiKit.INK, UiKit.HEAD_BOLD)
	_write(plate, o + Vector2(56, -13) * k + Vector2(w + 5.0 * k, 0), "m/sn", 15.0 * k, UiKit.INK_SOFT)
	# the scanner's lamp
	var lamp := o + Vector2(176, -22) * k
	var works := float(station.numbers.get("scan", 0.0)) > 0.0
	var ready := station.scan_ready()
	plate.draw_circle(lamp, 9.0 * k, GLASS, true, -1.0, true)
	if works:
		plate.draw_circle(lamp, 6.4 * k * ready, Color(WARM, 1.0 if ready >= 1.0 else 0.5), true, -1.0, true)
		if _flash > 0.0:
			plate.draw_arc(lamp, (9.0 + 9.0 * (1.0 - _flash)) * k, 0.0, TAU, 28, Color(UiKit.ORANGE_FILL, _flash), 2.0, true)
	else:
		for t: float in [PI / 4.0, -PI / 4.0]:
			plate.draw_line(lamp - Vector2.from_angle(t) * 5.0 * k, lamp + Vector2.from_angle(t) * 5.0 * k, ALARM, 2.4, true)
	_write(plate, lamp + Vector2(-14, 5) * k, "Tara", 15.0 * k, UiKit.INK_SOFT if works else UiKit.ORANGE, UiKit.HEAD, 1.0)


## One round socket per stone the cage takes.
func _draw_cage(o: Vector2, k: float) -> void:
	var room_for := int(station.numbers.get("cage", 3))
	var all := 5 if "big_cage" in station.drone()["parts"] else 3
	_write(plate, o + Vector2(0, -88) * k, "Sepet", 17.0 * k, UiKit.INK_SOFT)
	_write(plate, o + Vector2(186, -88) * k, "%d / %d" % [station.cage.size(), all], 19.0 * k, UiKit.INK, UiKit.HEAD_BOLD, 1.0)
	var gap := 186.0 / all
	for i in all:
		var c := o + Vector2(gap * (i + 0.5), -67.0) * k
		var r := 15.5 * k
		plate.draw_circle(c, r, UiKit.SEAM if i < room_for else UiKit.SHADE, true, -1.0, true)
		if i < station.cage.size():
			var tex := UiKit.pic("shell_" + String(station.cage[i]["shell"]))
			if tex != null:
				var sz := tex.get_size() * (r * 1.78 / maxf(tex.get_size().x, tex.get_size().y))
				plate.draw_texture_rect(tex, Rect2(c - sz / 2.0, sz), false)
		elif i >= room_for:                                     # the bin has no room for this one
			plate.draw_line(c - Vector2(5, 0) * k, c + Vector2(5, 0) * k, Color(UiKit.INK, 0.5), 2.0)
		if i < station.cage.size():
			plate.draw_arc(c, r, 0.0, TAU, 32, UiKit.ORANGE_FILL, 2.0, true)


func _draw_bin(o: Vector2, k: float) -> void:
	var have := station.state.bin.size()
	var all := station.state.bin_size()
	_write(plate, o + Vector2(0, -16) * k, "Kutu", 17.0 * k, UiKit.INK_SOFT)
	var x0 := 44.0
	var wide := 92.0
	var each := wide / all
	for i in all:
		var r := Rect2(o + Vector2(x0 + each * i, -29.0) * k, Vector2(each - (2.0 if all <= 12 else 1.2), 14.0) * k)
		var soon := i >= have and i < have + station.cage.size()
		UiKit.patch(plate, r, UiKit.TEAL if i < have else (UiKit.ORANGE_FILL if soon else UiKit.SEAM), minf(4.0 * k, r.size.x / 2.0))
	_write(plate, o + Vector2(186, -16) * k, "%d / %d" % [have, all], 19.0 * k, UiKit.INK, UiKit.HEAD_BOLD, 1.0)


## The radar: the pilot's look is up; boulders as they lie, found stones as
## lamps (a tick above or below: higher or lower), the ship, the scanner's ring.
func _draw_dish(c: Vector2, k: float) -> void:
	var r := DISH * k
	plate.draw_circle(c, r + 4.0 * k, UiKit.RIM, true, -1.0, true)
	plate.draw_circle(c, r, GLASS, true, -1.0, true)
	for q: float in [1.0 / 3.0, 2.0 / 3.0]:
		plate.draw_arc(c, r * q, 0.0, TAU, 40, FAINT, 1.2, true)
	plate.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), FAINT, 1.0)
	plate.draw_line(c - Vector2(0, r), c + Vector2(0, r), FAINT, 1.0)
	# what the eye takes in
	var half := deg_to_rad(_camera().fov * root.size.x / maxf(root.size.y, 1.0) / 2.0) * 0.85
	var fan := PackedVector2Array([c])
	for i in 13:
		fan.append(c + Vector2.from_angle(-PI / 2.0 + lerpf(-half, half, i / 12.0)) * r)
	plate.draw_colored_polygon(fan, Color(LINE, 0.10))
	var turn := station.yaw
	for rock in station.belt.rocks:
		if not rock["near"]:
			continue
		var p := _flat(rock["at"], turn) * (r / RANGE)
		var size := maxf(1.6 * k, float(rock["size"]) * r / RANGE * 0.9)
		if p.length() + size > r - 2.0:
			continue
		var level := absf((rock["at"] as Vector3).y - station.at.y)
		plate.draw_circle(c + p, size, Color(LINE, 0.34 * (1.0 - smoothstep(6.0, 22.0, level)) + 0.06), true, -1.0, true)
	if station.belt.is_scanning():
		var reach: float = station.belt.scan["reach"]
		if reach < RANGE:
			var from := _flat(station.belt.scan["from"], turn) * (r / RANGE)
			plate.draw_arc(c + from, clampf(reach / RANGE * r, 1.0, r - from.length()), 0.0, TAU, 48, Color(WARM, 0.9), 2.2, true)
	var beat := 0.75 + 0.25 * sin(station._clock * 5.0)
	for s in station.belt.stones:
		if not s["known"]:
			continue
		var p := _flat(s["at"], turn) * (r / RANGE)
		var out := p.length() > r - 7.0 * k
		if out:
			p = p.normalized() * (r - 6.0 * k)
		var col := VIOLET if s["info"]["memory"] != "" else WARM
		plate.draw_circle(c + p, (2.4 if out else 3.6) * k, Color(col, beat if s["seen"] > 0.0 else 0.8), true, -1.0, true)
		var up: float = (s["at"] as Vector3).y - station.at.y
		if absf(up) > 3.0 and not out:
			var y := -signf(up) * 7.5 * k
			plate.draw_polyline(PackedVector2Array([c + p + Vector2(-3.4 * k, y), c + p + Vector2(0, y - signf(up) * 3.4 * k), c + p + Vector2(3.4 * k, y)]), col, 1.6, true)
	var home := _flat(DroneStation.DOOR + Vector3(0, 0, 4.0), turn) * (r / RANGE)
	if home.length() > r - 9.0 * k:
		home = home.normalized() * (r - 9.0 * k)
	_draw_ship(plate, c + home, 5.6 * k, UiKit.FACE, GLASS)
	# the sweep and the drone itself
	var s_dir := Vector2.from_angle(_sweep)
	plate.draw_line(c, c + s_dir * (r - 1.0), Color(LINE, 0.55), 1.6, true)
	for i in 9:
		var a := _sweep - 0.07 * (i + 1)
		plate.draw_line(c, c + Vector2.from_angle(a) * (r - 1.0), Color(LINE, 0.20 * (1.0 - i / 9.0)), 3.0)
	plate.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7) * k, c + Vector2(5, 5) * k, c + Vector2(0, 2) * k, c + Vector2(-5, 5) * k]), LINE)
	plate.draw_arc(c, r, 0.0, TAU, 72, Color(LINE, 0.35), 1.4, true)
	# light on the glass
	plate.draw_arc(c, r - 5.0 * k, -2.5, -1.75, 16, Color(1, 1, 1, 0.16), 3.0 * k, true)


## A point seen from above, the pilot's look up.
func _flat(p: Vector3, turn: float) -> Vector2:
	var rel := p - station.at
	return Vector2(rel.x, rel.z).rotated(turn)
