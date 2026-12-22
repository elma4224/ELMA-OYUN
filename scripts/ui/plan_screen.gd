class_name PlanScreen
extends UiScreen
## The station plan: a printed ground plan of the Eklips with room to grow.
## Pick a room card, then a free place on the plan; the button docks it.

signal picked_place(room: String, cell: Vector2i)

const CELL := Vector2(128, 93)          # one plan cell, 7.92 x 5.76 m
const ROOM := Vector2(116, 81)          # the room inside it (the rest is the docking collar)

var state: GameState
var room := ""                          # the room card in hand
var cell := Vector2i(99, 99)            # the chosen place
var _hover := Vector2i(99, 99)
var _plan: Control
var _cards: HBoxContainer
var _bar: HBoxContainer
var _money: HBoxContainer


func setup(p_state: GameState) -> void:
	state = p_state
	make_sheet("İstasyon planı", Vector2(1136, 640))
	_money = UiKit.row(6)
	title_row.add_child(_money)
	title_row.move_child(_money, 2)
	_plan = Control.new()
	_plan.custom_minimum_size = Vector2(CELL.x * 8.0, CELL.y * 2.0 + 48.0)
	_plan.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_plan.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_plan.draw.connect(_draw_plan)
	_plan.gui_input.connect(_on_plan_input)
	_plan.mouse_exited.connect(func() -> void:
		_hover = Vector2i(99, 99)
		_plan.queue_redraw())
	body.add_child(_plan)
	_bar = UiKit.row(14)
	_bar.custom_minimum_size.y = 46
	body.add_child(_bar)
	_cards = UiKit.row(10)
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_cards)
	refresh()


func refresh() -> void:
	UiKit.clear(_money)
	_money.add_child(UiKit.text("Kasan", 18, UiKit.INK_SOFT))
	_money.add_child(UiKit.money(state.money, 24))
	UiKit.clear(_cards)
	for id: String in RoomData.ROOMS:
		_cards.add_child(_room_card(id))
	_show_bar()
	_plan.queue_redraw()


func _room_card(id: String) -> Control:
	var d := RoomData.info(id)
	var built := state.has_room(id)
	var open: bool = id in state.buildable_rooms()
	var b := UiKit.button("", func() -> void: take(id))
	b.theme_type_variation = "CardButton"
	b.toggle_mode = true
	b.set_pressed_no_signal(room == id)
	b.disabled = built or not open
	b.custom_minimum_size = Vector2(166, 190)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := UiKit.column(4)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 10
	v.offset_bottom = -10
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := UiKit.INK if open or built else Color(UiKit.INK, 0.62)
	var name_l := UiKit.heading(d["name"], 23, dim)
	v.add_child(name_l)
	var bar := ColorRect.new()
	bar.color = Color(d["colour"] as Color, 1.0 if open or built else 0.45)
	bar.custom_minimum_size = Vector2(0, 5)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	var p := UiKit.para(d["text"], 15.5, dim if open or built else Color(UiKit.INK, 0.72))
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(p)
	if built:
		v.add_child(UiKit.stamp("Kuruldu", UiKit.GREEN, -4.0, 19))
	elif open:
		v.add_child(UiKit.money(int(d["price"]), 22, UiKit.INK if state.money >= int(d["price"]) else UiKit.ORANGE))
	else:
		v.add_child(UiKit.row(5, [UiKit.mark("lock", 17, UiKit.INK_SOFT), UiKit.text(_needs(id), 15, UiKit.INK_SOFT)]))
	b.add_child(v)
	if room == id:
		b.draw.connect(func() -> void:
			b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(2.0), UiKit.ORANGE_FILL, false, 2.5, true))
	return UiKit.grow(b)


func _needs(id: String) -> String:
	for r: String in ResearchData.NODES:
		if (ResearchData.info(r)["gives"] as Dictionary).get("room", "") == id:
			return ResearchData.info(r)["name"]
	return ""


func take(id: String) -> void:
	UiSounds.play("page")
	room = "" if room == id else id
	if room != "" and not state.can_place(cell):
		cell = _first_free()
	refresh()


func _first_free() -> Vector2i:
	for c: Vector2i in [Vector2i(-1, 0), Vector2i(2, 0), Vector2i(-1, 1), Vector2i(2, 1)]:
		if state.can_place(c):
			return c
	for x in range(RoomData.COLS.x, RoomData.COLS.y + 1):
		for y in range(RoomData.ROWS.x, RoomData.ROWS.y + 1):
			if state.can_place(Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(99, 99)


func _show_bar() -> void:
	UiKit.clear(_bar)
	if room == "":
		var tip := "Aşağıdan bir oda seç, sonra planda yerini göster."
		if state.buildable_rooms().is_empty():
			tip = "Şu an kurulabilecek oda yok. Yeni odalar araştırmayla açılır."
		var l := UiKit.hand(tip, 22)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_bar.add_child(l)
		return
	var d := RoomData.info(room)
	var why := state.room_block(room, cell)
	_bar.add_child(UiKit.grow(UiKit.text("%s, işaretli yere kenetlenecek." % d["name"] if why == "" else why + ".", 19, UiKit.INK if why == "" else UiKit.ORANGE)))
	_bar.add_child(UiKit.money(int(d["price"]), 24))
	var b := UiKit.button("Odayı kur", _build)
	b.name = "Build"
	b.disabled = why != ""
	b.custom_minimum_size.x = 170
	_bar.add_child(b)


func _build() -> void:
	var id := room
	var at := cell
	if state.build_room(id, at):
		UiSounds.play("stamp")
		room = ""
		cell = Vector2i(99, 99)
		picked_place.emit(id, at)
	refresh()


# --- the drawing -------------------------------------------------------------------------

func _origin() -> Vector2:
	return Vector2(-RoomData.COLS.x * CELL.x, 24.0)


func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(_origin() + Vector2(c) * CELL + (CELL - ROOM) / 2.0, ROOM)


func cell_at(p: Vector2) -> Vector2i:
	var q := (p - _origin()) / CELL
	return Vector2i(floori(q.x), floori(q.y))


func _on_plan_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var c := cell_at(ev.position)
		if c != _hover:
			_hover = c
			_plan.queue_redraw()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var c := cell_at(ev.position)
		if room != "" and state.can_place(c):
			UiSounds.play("press")
			cell = c
			refresh()


func _draw_plan() -> void:
	var p := _plan
	var faint := Color(UiKit.INK, 0.13)
	# squared paper
	var step := CELL.y / 8.0
	var x := 0.0
	while x <= p.size.x:
		p.draw_line(Vector2(x, 0), Vector2(x, p.size.y), faint, 1.0)
		x += step
	var y := 0.0
	while y <= p.size.y:
		p.draw_line(Vector2(0, y), Vector2(p.size.x, y), faint, 1.0)
		y += step
	p.draw_rect(Rect2(Vector2.ZERO, p.size), Color(UiKit.INK, 0.55), false, 1.5)
	# free places
	for cx in range(RoomData.COLS.x, RoomData.COLS.y + 1):
		for cy in range(RoomData.ROWS.x, RoomData.ROWS.y + 1):
			var c := Vector2i(cx, cy)
			if not state.can_place(c):
				continue
			var r := cell_rect(c)
			if room != "":
				var here := c == cell
				p.draw_rect(r, Color(UiKit.ORANGE_FILL, 0.30 if here else (0.20 if c == _hover else 0.09)))
				_dashed_rect(r, UiKit.ORANGE_FILL, 2.5 if here else 1.5)
				if here or c == _hover:
					_room_label(r, RoomData.info(room)["name"], UiKit.INK)
			else:
				_dashed_rect(r, Color(UiKit.INK, 0.35), 1.2)
	# the hangar and the rooms
	_draw_hangar()
	for c: Vector2i in state.rooms:
		_draw_room(c, state.rooms[c])
	# north arrow and scale
	var f := UiKit.font(UiKit.BODY)
	p.draw_string(f, Vector2(10, 17), "Pencere tarafı", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiKit.INK_SOFT)
	p.draw_string(f, Vector2(10, p.size.y - 7), "Kapı tarafı", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiKit.INK_SOFT)
	var m := CELL.x / 7.92
	var a := Vector2(p.size.x - 20.0 - 5.0 * m, p.size.y - 11.0)
	p.draw_line(a, a + Vector2(5.0 * m, 0), UiKit.INK_SOFT, 1.5)
	for i in 6:
		p.draw_line(a + Vector2(i * m, 0), a + Vector2(i * m, -6 if i % 5 == 0 else -3.5), UiKit.INK_SOFT, 1.5)
	p.draw_string(f, a + Vector2(-34, 4), "5 m", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiKit.INK_SOFT)


func _dashed_rect(r: Rect2, col: Color, w: float) -> void:
	var q := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		_plan.draw_dashed_line(q[i], q[(i + 1) % 4], col, w, 7.0)


func _room_label(r: Rect2, s: String, col: Color) -> void:
	_plan.draw_string(UiKit.font(UiKit.HEAD), Vector2(r.position.x, r.position.y + r.size.y / 2.0 + 7.0), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, col)


func _wall(a: Vector2, b: Vector2) -> void:
	_plan.draw_line(a, b, UiKit.INK, 4.0)


func _draw_hangar() -> void:
	var p := _plan
	var r := cell_rect(Vector2i(0, 0)).merge(cell_rect(Vector2i(1, 1)))
	p.draw_rect(r, UiKit.SLIP)
	p.draw_rect(r, UiKit.INK, false, 4.0)
	# windows, door, bench, kiosk, console
	var m := r.size.x / Hangar.HALL_W
	var o := Vector2(r.get_center().x, r.position.y - Hangar.WIN_Z * m * (r.size.y / (Hangar.HALL_D * m)))
	var sy := r.size.y / Hangar.HALL_D
	for w: Vector2 in Hangar.WINDOWS:
		p.draw_line(Vector2(o.x + w.x * m, r.position.y), Vector2(o.x + w.y * m, r.position.y), Color("7fb0b6"), 5.0)
	p.draw_line(Vector2(o.x + Hangar.DOOR_SPAN.x * m, r.end.y), Vector2(o.x + Hangar.DOOR_SPAN.y * m, r.end.y), UiKit.ORANGE_FILL, 5.0)
	var bench := Rect2(o + Vector2(-0.8 * m, -0.4 * sy), Vector2(1.6 * m, 0.8 * sy))
	p.draw_rect(bench, UiKit.ORANGE_FILL)
	p.draw_rect(bench, UiKit.INK, false, 1.5)
	p.draw_rect(Rect2(r.position.x + 3, o.y - 2.0 * sy, 0.7 * m, 1.9 * sy), Color(UiKit.INK, 0.35))
	p.draw_rect(Rect2(r.end.x - 3 - 0.7 * m, o.y - 2.0 * sy, 0.7 * m, 1.4 * sy), Color(UiKit.INK, 0.35))
	p.draw_string(UiKit.font(UiKit.HEAD), Vector2(r.position.x, o.y + 2.6 * sy), "Atölye", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, UiKit.INK)


func _draw_room(c: Vector2i, id: String) -> void:
	var p := _plan
	var r := cell_rect(c)
	var d := RoomData.info(id)
	var col: Color = d["colour"]
	# collars to its neighbours
	for n in RoomData.neighbours(c):
		if not (n in RoomData.HANGAR or state.rooms.has(n)):
			continue
		var dir := Vector2(n - c)
		var mid := r.get_center() + dir * (CELL / 2.0)
		if dir.x != 0.0:                             # side doors stand off the middle, toward the outer wall
			mid.y += RoomSets.DOOR_AT * (1.0 if c.y == 0 else -1.0) * CELL.y / 5.76
		var half := Vector2(absf(dir.x) * (CELL.x - ROOM.x) / 2.0 + absf(dir.y) * 9.0, absf(dir.y) * (CELL.y - ROOM.y) / 2.0 + absf(dir.x) * 9.0)
		p.draw_rect(Rect2(mid - half, half * 2.0), UiKit.INK)
	p.draw_rect(r, col.lerp(UiKit.PAPER, 0.55))
	p.draw_rect(r, UiKit.INK, false, 3.5)
	_room_label(r, d["name"], UiKit.INK)
