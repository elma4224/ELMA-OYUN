class_name FlightMap
extends UiScreen
## The pilot's map: the ground round the ship from above, with every stone the
## belt laid out for this flight. One the scanner has met stands where it is;
## of the others the map knows the kind and roughly the place. A click marks a
## stone, and the compass out there points to it. The second page says which
## stones float in which stretch of the belt and what comes out of them.

const MAP := Vector2(540, 500)
const LEAST := 118.0                     # metres from the map's top to its foot, at least
const AROUND := 13.0                     # metres of ground round what lies farthest out
const PIC := 27.0                       # a stone's picture on the map
const APART := 35.0                     # two of them stand this far apart
const PATCH := BeltField.GUESS + 2.0    # metres: somewhere in here
const LINE := DroneHud.LINE
const GLASS := DroneHud.GLASS
const ROWS := ["standart_gri", "kumtasi_kehribar", "arduvaz_mavi", "demir_murdum", "buz_kabuk"]

var station: DroneStation
var state: GameState
var kind := ""                          # the shell looked at in the list
var view := Rect2()                     # what the map shows, metres (x, z)
var _marks: Control
var _pages: Control
var _here: Control
var _note: VBoxContainer
var _rows := {}                         # shell -> its line in the list
var _places := []                       # [stone, where it is (map), where its picture stands]
var _rocks := []                        # [outline, floats]
var _hover := {}
var _clock := 0.0


func setup(p_station: DroneStation) -> void:
	station = p_station
	state = station.state
	make_sheet("Harita", Vector2(1150, 590))
	make_tabs([["near", "Bu bölge"], ["belt", "Bütün kuşak"]], _show)
	_frame_ground()
	_lay_places()
	_lay_rocks()
	if not station.mark.is_empty():
		kind = station.mark["info"]["shell"]
	pick_tab("near")
	_show("near")


func _show(id: String) -> void:
	UiKit.clear(body)
	_rows.clear()
	_marks = null
	body.add_child(_near_page() if id == "near" else _belt_page())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		close()
		return
	super(event)


func _process(delta: float) -> void:
	_clock += delta
	if _marks != null and not station.mark.is_empty():
		_marks.queue_redraw()                  # the mark's ring breathes


# --- the ground round the ship ---------------------------------------------------------------------------

func _near_page() -> Control:
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.custom_minimum_size = MAP
	ground.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ground.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var m := ShaderMaterial.new()
	m.shader = Kept.shader("flight_map")
	MoonGround._ground_in(m)
	m.set_shader_parameter("view", Vector4(view.position.x, view.position.y, view.size.x, view.size.y))
	m.set_shader_parameter("size", MAP)
	m.set_shader_parameter("signal", Vector3(BeltField.HOME.x, BeltField.HOME.z, BeltField.REACH))
	ground.material = m
	_marks = Control.new()
	_marks.name = "Marks"
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_STOP
	_marks.clip_contents = true
	_marks.draw.connect(_draw_map)
	_marks.gui_input.connect(_on_map_input)
	_marks.mouse_exited.connect(func() -> void: _hover_at(Vector2.INF))
	ground.add_child(_marks)
	var side := UiKit.column(8)
	var all := station.belt.stones.size()
	var known := station.belt.stones.filter(func(s: Dictionary) -> bool: return s["known"]).size()
	side.add_child(UiKit.row(12, [UiKit.heading(GameState.ZONES[state.zone]["name"], 28), UiKit.gap(),
		UiKit.text("%d taş, %d tanesi tarandı" % [all, known] if known > 0 else "%d taş, hiçbiri taranmadı" % all, 17, UiKit.INK_SOFT)]))
	var list := kinds()
	for id: String in list:
		side.add_child(_kind_row(id, list[id]))
	if list.is_empty():
		side.add_child(UiKit.para("Buradaki taşların hepsini topladın. Bir dahaki uçuşta yenileri gelir.", 19, UiKit.INK_SOFT))
	side.add_child(UiKit.gap())
	_note = UiKit.column(6)
	side.add_child(_note)
	_show_note()
	return UiKit.row(26, [ground, UiKit.grow(side)])


## Shell -> its stones out here, the nearest first.
func kinds() -> Dictionary:
	var out := {}
	for id: String in ["ani_tasi"] + ROWS:
		var some := station.belt.stones.filter(func(s: Dictionary) -> bool: return s["info"]["shell"] == id)
		if not some.is_empty():
			some.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _far(a) < _far(b))
			out[id] = some
	return out


func _far(s: Dictionary) -> float:
	return station.at.distance_to(BeltField.place(s))


func _kind_row(id: String, some: Array) -> Button:
	var b := Button.new()
	b.name = id
	b.toggle_mode = true
	b.button_pressed = id == kind
	UiKit.tighten(b, Vector2(12, 5))
	for look: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(look, UiKit.card_box(Vector2(12, 5), UiKit.TINT, UiKit.ORANGE_FILL))
	var words := UiKit.column(0, [UiKit.text(GeodeBench.SHELL_NAMES[id], 19, UiKit.PURPLE if id == "ani_tasi" else UiKit.INK, UiKit.STRONG),
		UiKit.text("%d tane, en yakını %d m" % [some.size(), roundi(_far(some[0]))] if some.size() > 1 else "%d m uzakta" % roundi(_far(some[0])), 16, UiKit.INK_SOFT)])
	words.custom_minimum_size.x = 172
	var line := UiKit.row(9, [UiKit.picture("shell_" + id, 46), words, UiKit.gap()])
	if id != "ani_tasi":
		var inside := UiKit.row(5)
		for min_: StringName in GeodeBench.SHELLS[id]["pool"]:
			inside.add_child(_crystal(min_, 25))
		line.add_child(inside)
	UiKit.lay_on(b, line, Vector2(12, 5))
	b.pressed.connect(func() -> void: pick(some[0] if kind != id else {}))
	_rows[id] = b
	return b


## A crystal that came out before, or a question mark in its place.
func _crystal(id: StringName, side: float) -> Control:
	if state.found.has(id):
		var pic := UiKit.picture("min_" + String(id), side)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return pic
	var c := Control.new()
	c.custom_minimum_size = Vector2(side, side)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.draw.connect(func() -> void:
		var mid := c.size / 2.0
		c.draw_circle(mid, side * 0.36, UiKit.SEAM, true, -1.0, true)
		var f := UiKit.font(UiKit.HEAD)
		var px := roundi(side * 0.56)
		var w := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		c.draw_string(f, mid + Vector2(-w / 2.0, px * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, px, UiKit.INK_SOFT))
	return c


## Marks a stone ({}: none any more).
func pick(s: Dictionary) -> void:
	station.set_mark(s)
	kind = "" if s.is_empty() else s["info"]["shell"]
	UiSounds.play("press" if s.is_empty() else "write")
	for id: String in _rows:
		(_rows[id] as Button).set_pressed_no_signal(id == kind)
	_show_note()
	_marks.queue_redraw()


func _show_note() -> void:
	UiKit.clear(_note)
	_note.add_child(UiKit.rule())
	var s := station.mark
	if s.is_empty():
		_note.add_child(UiKit.para("Bir taşa tıkla, pusula onu göstersin.", 18))
		_note.add_child(UiKit.row(8, [_ring_sample(true), UiKit.text("tarandı, yeri belli", 16, UiKit.INK_SOFT), UiKit.gap(10.0), _ring_sample(false), UiKit.text("aşağı yukarı burada", 16, UiKit.INK_SOFT)]))
		return
	var up := BeltField.place(s).y - station.at.y
	var where := "%d m uzakta" % roundi(_far(s))
	if absf(up) >= 3.0:
		where += ", %d m %s" % [roundi(absf(up)), "yukarıda" if up > 0.0 else "aşağıda"]
	var b := UiKit.button("İşareti kaldır", func() -> void: pick({}), "quiet")
	b.name = "Unmark"
	_note.add_child(UiKit.row(12, [UiKit.column(0, [UiKit.text("%s, %d gram" % [GeodeBench.SHELL_NAMES[s["info"]["shell"]], int(s["info"]["grams"])] if s["known"] else GeodeBench.SHELL_NAMES[s["info"]["shell"]], 19, UiKit.INK, UiKit.STRONG),
		UiKit.text(where if s["known"] else where + ". Yaklaşınca tara.", 17, UiKit.INK_SOFT)]), UiKit.gap(), b]))


func _ring_sample(sure: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(20, 20)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.draw.connect(func() -> void:
		if sure:
			c.draw_circle(c.size / 2.0, 9.0, GLASS, true, -1.0, true)
			c.draw_arc(c.size / 2.0, 8.0, 0.0, TAU, 28, UiKit.ORANGE_FILL, 2.4, true)
		else:
			_dashes(c, c.size / 2.0, 8.0, UiKit.ORANGE_FILL, 6, 2.2))
	return c


# --- where things stand on it -----------------------------------------------------------------------------

func on_map(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - view.position) / view.size * MAP


## The map shows what there is to fetch, the ship and the drone, no more.
func _frame_ground() -> void:
	var r := Rect2(BeltField.HOME.x - 14.0, BeltField.HOME.z - 14.0, 28.0, 34.0).expand(Vector2(station.at.x, station.at.z))
	for s in station.belt.stones:
		var p := BeltField.place(s)
		r = r.expand(Vector2(p.x, p.z))
	r = r.grow(AROUND)
	var high := maxf(maxf(r.size.y, r.size.x * MAP.y / MAP.x), LEAST)
	var wide := high * MAP.x / MAP.y
	view = Rect2(r.get_center() - Vector2(wide, high) / 2.0, Vector2(wide, high))


## Every stone's place, and its picture beside it where two would cover each other.
func _lay_places() -> void:
	_places.clear()
	for s in station.belt.stones:
		var at := on_map(BeltField.place(s))
		_places.append([s, at, at])
	for turn in 60:
		var moved := false
		for i in _places.size():
			for k in range(i + 1, _places.size()):
				var gap: Vector2 = _places[k][2] - _places[i][2]
				var d := gap.length()
				if d >= APART:
					continue
				var way := gap / d if d > 0.01 else Vector2.from_angle(i * 2.4)
				_places[i][2] -= way * (APART - d) * 0.5
				_places[k][2] += way * (APART - d) * 0.5
				moved = true
		for p: Array in _places:
			p[2] = (p[2] as Vector2).clamp(Vector2.ONE * 24.0, MAP - Vector2.ONE * 24.0)
		if not moved:
			break


## The outlines of the boulders as they lie, from above.
func _lay_rocks() -> void:
	_rocks.clear()
	for r in station.belt.rocks:
		if not r["near"] or float(r["size"]) < 0.8:
			continue
		var mid := on_map(r["at"])
		if not Rect2(Vector2.ZERO, MAP).grow(-float(r["size"]) * 4.0).has_point(mid):
			continue
		var pts := PackedVector2Array()
		for i in 14:
			var a := TAU * i / 14.0
			var dir := Vector3(cos(a), 0.0, sin(a))
			pts.append(mid + Vector2(dir.x, dir.z) * BeltField.radius(r["kind"], dir * (r["turn"] as Basis)) * float(r["size"]) * MAP.x / view.size.x)
		_rocks.append([pts, not r["ground"]])
	_rocks.sort_custom(func(a: Array, b: Array) -> bool: return not a[1] and b[1])        # what floats lies over the rest


func stone_at(p: Vector2) -> Dictionary:
	var best := {}
	var least := 21.0
	for e: Array in _places:
		var d := p.distance_to(e[2])
		if d < least:
			least = d
			best = e[0]
	return best


func _on_map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_hover_at(ev.position)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var s := stone_at(ev.position)
		if not s.is_empty():
			pick({} if is_same(s, station.mark) else s)


func _hover_at(p: Vector2) -> void:
	var s := {} if p == Vector2.INF else stone_at(p)
	_marks.mouse_default_cursor_shape = Control.CURSOR_ARROW if s.is_empty() else Control.CURSOR_POINTING_HAND
	if not is_same(s, _hover) and not (s.is_empty() and _hover.is_empty()):
		_hover = s
		_marks.queue_redraw()


# --- drawing ------------------------------------------------------------------------------------------------

func _draw_map() -> void:
	var m := _marks
	var per := MAP.x / view.size.x
	for r: Array in _rocks:
		var pts: PackedVector2Array = r[0]
		if r[1]:
			var under := PackedVector2Array()
			for p in pts:
				under.append(p + Vector2(2.5, 3.5))
			m.draw_colored_polygon(under, Color(0.02, 0.06, 0.09, 0.40))
		m.draw_colored_polygon(pts, Color("3f6474") if r[1] else Color("2b4c5c"))
		m.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(LINE, 0.42 if r[1] else 0.22), 1.1, true)
	# as far as the signal goes
	var home := on_map(BeltField.HOME)
	var reach := BeltField.REACH * per
	_dashes(m, home, reach, Color(LINE, 0.55), 72, 1.4)
	var top := home - Vector2(0, reach - 17.0)
	if top.y > 14.0:
		words(m, top, "sinyal burada biter", 14, Color(LINE, 0.85), 0.5)
	_draw_ship(m)
	for e: Array in _places:
		if not is_same(e[0], station.mark):
			_draw_stone(m, e, per)
	_draw_drone(m, per)
	for e: Array in _places:
		if is_same(e[0], station.mark):
			_draw_stone(m, e, per)
	# how far is twenty metres
	var foot := Vector2(20, MAP.y - 18)
	m.draw_polyline(PackedVector2Array([foot - Vector2(0, 5), foot, foot + Vector2(20.0 * per, 0), foot + Vector2(20.0 * per, -5)]), Color(LINE, 0.8), 1.4, true)
	words(m, foot + Vector2(20.0 * per + 8.0, 1), "20 m", 14, Color(LINE, 0.9), 0.0)


func _draw_stone(m: Control, e: Array, per: float) -> void:
	var s: Dictionary = e[0]
	var at: Vector2 = e[1]
	var pic: Vector2 = e[2]
	var memory: bool = s["info"]["memory"] != ""
	var marked := is_same(s, station.mark)
	var dim: bool = kind != "" and s["info"]["shell"] != kind
	var show := 0.42 if dim else 1.0
	var col := DroneHud.VIOLET if memory else DroneHud.WARM
	var r := PIC * 0.5 + 3.0
	if at.distance_to(pic) > 5.0:
		m.draw_line(at, pic, Color(col, 0.75 * show), 1.4, true)
		if s["known"]:
			m.draw_circle(at, 2.4, Color(col, show), true, -1.0, true)
	if s["known"]:
		m.draw_circle(pic, r, Color(GLASS, 0.92 if not dim else 0.55), true, -1.0, true)
		m.draw_arc(pic, r, 0.0, TAU, 40, Color(col, show), 2.2, true)
	else:
		m.draw_circle(at, PATCH * per, Color(col, 0.13 * show), true, -1.0, true)
		_dashes(m, at, PATCH * per, Color(col, 0.75 * show), 14, 1.4)
	var tex := UiKit.pic("shell_" + String(s["info"]["shell"]))
	if tex != null:
		var big := tex.get_size() * (PIC * (1.0 if s["known"] else 0.86) / maxf(tex.get_size().x, tex.get_size().y))
		m.draw_texture_rect(tex, Rect2(pic - big / 2.0, big), false, Color(1, 1, 1, (1.0 if s["known"] else 0.78) * show))
	if marked or is_same(s, _hover):
		m.draw_arc(pic, r + 4.0 + (1.2 * sin(_clock * 4.0) if marked else 0.0), 0.0, TAU, 40, UiKit.FACE if not marked else UiKit.ORANGE_FILL, 2.6, true)
	if marked:
		UiKit.draw_pin(m, pic + Vector2(0, -r - 5.0), 1.0)


## The ship from above: a room beside the other, the hatch on the side the
## drone comes out of.
func _draw_ship(m: Control) -> void:
	var rooms: Array[Rect2] = []
	for b: AABB in ShipHull.boxes_of(station.room.rooms):
		var a := on_map(b.position)
		rooms.append(Rect2(a, on_map(b.end) - a))
	for r in rooms:
		m.draw_rect(r.grow(2.2), Color("0b1c27"))
	var foot := 0.0
	for r in rooms:
		m.draw_rect(r.grow(0.7), UiKit.FACE)
		foot = maxf(foot, r.end.y)
	for r in rooms:
		m.draw_rect(r.grow(-2.5), UiKit.SEAM, false, 1.4)
	var gate := on_map(Vector3(DroneStation.HATCH.x, 0, -5.0))
	m.draw_line(Vector2(gate.x - 4.0, rooms[0].position.y), Vector2(gate.x + 4.0, rooms[0].position.y), UiKit.ORANGE_FILL, 4.0)
	words(m, Vector2(rooms[0].get_center().x, foot + 16.0), "Eklips", 15, UiKit.FACE, 0.5)


func _draw_drone(m: Control, per: float) -> void:
	var c := on_map(station.at)
	var look := -PI / 2.0 - station.yaw
	var fan := PackedVector2Array([c])
	for i in 11:
		fan.append(c + Vector2.from_angle(look + lerpf(-0.62, 0.62, i / 10.0)) * 22.0 * per)
	m.draw_colored_polygon(fan, Color(LINE, 0.13))
	var ahead := Vector2.from_angle(look)
	var side := ahead.orthogonal()
	var shape := PackedVector2Array([c + ahead * 13.0, c - ahead * 9.0 + side * 8.5, c - ahead * 4.5, c - ahead * 9.0 - side * 8.5])
	m.draw_colored_polygon(shape, LINE)
	m.draw_polyline(shape + PackedVector2Array([shape[0]]), Color("0b1c27"), 2.0, true)


static func _dashes(c: CanvasItem, mid: Vector2, r: float, colour: Color, count: int, width: float) -> void:
	for i in count:
		c.draw_arc(mid, r, TAU * i / count, TAU * (i + 0.58) / count, 4, colour, width, true)


static func words(c: CanvasItem, at: Vector2, s: String, size: float, colour: Color, align: float) -> void:
	var f := UiKit.font(UiKit.HEAD)
	var px := UiKit.px(size)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	c.draw_string_outline(f, at - Vector2(w * align, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.03, 0.09, 0.13, 0.8))
	c.draw_string(f, at - Vector2(w * align, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)


# --- the whole belt -------------------------------------------------------------------------------------------

const FIRST := 160.0
const EDGE := 12.0

## Which stone floats where, and what comes out of it: a column for every shell.
func _belt_page() -> Control:
	var out := UiKit.column(7)
	var head := UiKit.row(6, [_first(Control.new())])
	for id: String in ROWS:
		var pic := UiKit.picture("shell_" + id, 52)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		head.add_child(_cell(UiKit.column(0, [pic, UiKit.text(GeodeBench.SHELL_NAMES[id], 19, UiKit.INK, UiKit.STRONG)])))
	out.add_child(_inset(head))
	var most := 0.0
	for z: String in GameState.ZONES:
		for part: float in state.shell_share(z).values():
			most = maxf(most, part)
	for z: String in GameState.ZONES:
		var here := z == state.zone
		var name_ := UiKit.column(-3, [UiKit.heading(GameState.ZONES[z]["name"], 22)] + ([UiKit.text("Buradayız", 15, UiKit.GREEN, UiKit.STRONG)] if here else []))
		name_.alignment = BoxContainer.ALIGNMENT_CENTER
		var line := UiKit.row(6, [_first(name_)])
		var share := state.shell_share(z)
		for id: String in ROWS:
			line.add_child(_cell(_share_bar(float(share.get(id, 0.0)), most, DriftScreen.TINT[z])))
		var box := UiKit.boxed(UiKit.card_box(Vector2(EDGE, 3), UiKit.TINT if here else UiKit.CARD), line)
		box.name = z
		box.custom_minimum_size.y = 48
		out.add_child(box)
	out.add_child(UiKit.rule())
	var foot := UiKit.row(6, [_first(UiKit.text("İçinden çıkanlar", 17, UiKit.INK_SOFT))])
	(foot.get_child(0) as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for id: String in ROWS:
		var list := UiKit.column(0)
		list.name = "Out_" + id
		var unknown := 0
		for min_: StringName in GeodeBench.SHELLS[id]["pool"]:
			if state.found.has(min_):
				list.add_child(UiKit.row(7, [_crystal(min_, 22), UiKit.text(Minerals.info(min_)["tr"], 16)]))
			else:
				unknown += 1
		if unknown > 0:
			list.add_child(UiKit.row(7, [_crystal(&"", 22), UiKit.text("%d çeşit daha" % unknown, 16, UiKit.INK_SOFT)]))
		foot.add_child(_cell(list))
	out.add_child(_inset(foot))
	return out


## The five columns share what the first one leaves, so they stand under each
## other in every line.
static func _cell(c: Control) -> Control:
	c.custom_minimum_size.x = 100.0
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func _first(c: Control) -> Control:
	c.custom_minimum_size.x = FIRST
	return c


## In as far as the lines on their cards.
static func _inset(c: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", roundi(EDGE))
	m.add_theme_constant_override("margin_right", roundi(EDGE))
	m.add_child(c)
	return m


func _share_bar(part: float, most: float, colour: Color) -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.draw.connect(func() -> void:
		var mid := c.size.y / 2.0
		var f := UiKit.font(UiKit.HEAD)
		var px := UiKit.px(18)
		if part < 0.005:
			c.draw_string(f, Vector2(4, mid + px * 0.35), "henüz yok", HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.px(16), Color(UiKit.INK_SOFT, 0.75))
			return
		var wide := maxf(8.0, 96.0 * part / most)
		UiKit.bar(c, Rect2(2, mid - 6.0, wide, 12.0), colour)
		c.draw_string(f, Vector2(wide + 10.0, mid + px * 0.35), "%%%d" % maxi(1, roundi(part * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, px, UiKit.INK))
	return c
