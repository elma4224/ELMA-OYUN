class_name DriftScreen
extends UiScreen
## The belt map in the dome. The moon the ship stands on goes round Zuva
## through the belt; the map says which stretch it is in and what floats there.
## Pick another one, read what its rocks are, and wait until the moon is there.

const TINT := {"akinti": Color("7f8d9f"), "kiyi": Color("c08a4e"), "sayfa": Color("4f7596"), "bogaz": Color("8d5548")}
const TURN := {"akinti": 225.0, "kiyi": 315.0, "sayfa": 45.0, "bogaz": 135.0}      # middle of each stretch (degrees)
const SPAN := 41.0                      # half of a stretch
const R_IN := 0.60                      # of the map's half width
const R_OUT := 0.92
const MAP := 430.0

var state: GameState
var zone := ""                          # the stretch looked at
var _hover := ""
var _map: Control
var _side: VBoxContainer
var _dots := {}


func setup(p_state: GameState) -> void:
	state = p_state
	zone = state.zone
	make_sheet("Kuşak haritası", Vector2(1020, 590))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for id: String in TINT:
		var list := []
		for i in 150:
			var a := deg_to_rad(float(TURN[id]) + clampf(rng.randfn(0.0, 20.0), -SPAN, SPAN))
			var r := lerpf(R_IN + 0.03, R_OUT - 0.03, rng.randf())
			list.append([Vector2(cos(a), sin(a)) * r, 0.6 + 3.4 * pow(rng.randf(), 3.0), rng.randf()])
		_dots[id] = list
	_map = Control.new()
	_map.name = "Map"
	_map.custom_minimum_size = Vector2(MAP, MAP)
	_map.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_map.focus_mode = Control.FOCUS_ALL
	_map.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_on_map_input)
	_map.focus_entered.connect(_map.queue_redraw)
	_map.focus_exited.connect(_map.queue_redraw)
	_map.mouse_exited.connect(func() -> void:
		_hover = ""
		_map.queue_redraw())
	_side = UiKit.column(10)
	_side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(UiKit.fill(UiKit.row(34, [_map, UiKit.grow(_side)])))
	refresh()


func refresh() -> void:
	UiKit.clear(_side)
	var z: Dictionary = GameState.ZONES[zone]
	var here := zone == state.zone
	_side.add_child(UiKit.row(14, [UiKit.heading(z["name"], 34)] + ([UiKit.badge("Buradayız", UiKit.GREEN, 18, "pin")] if here else [])))
	if _named():
		_side.add_child(UiKit.row(14, [UiKit.text(String(z["old"][0]).to_lower(), 25, UiKit.PURPLE, UiKit.ZUVA), UiKit.hand("%s, yani %s" % [z["old"][0], z["old"][1]], 22, UiKit.PURPLE)]))
	_side.add_child(UiKit.para(z["text"], 20))
	_side.add_child(UiKit.rule())
	_side.add_child(UiKit.text("Buradaki kayalar", 18, UiKit.INK_SOFT))
	var share := state.shell_share(zone)
	for id: String in share:
		_side.add_child(_shell_row(id, share[id]))
	_side.add_child(UiKit.gap())
	if here:
		_side.add_child(UiKit.para("Üstünde durduğumuz uydu kuşağın içinde dönüyor. Başka bir bölgeye tıklarsan orada ne çıktığını görürsün.", 18, UiKit.INK_SOFT))
	else:
		var why := state.zone_block(zone)
		_side.add_child(UiKit.para("Beklerken enerjinin beşte biri gider." if why == "" else why + ".", 18, UiKit.INK_SOFT if why == "" else UiKit.ORANGE))
		var b := UiKit.button("Burayı bekle", _go)
		b.name = "Go"
		b.disabled = why != ""
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.custom_minimum_size.x = 210
		_side.add_child(b)
	_map.queue_redraw()


## Whether Ziravi already wrote the old names on the map.
func _named() -> bool:
	return "sokaklar" in state.visits


func _shell_row(id: String, part: float) -> Control:
	var line := UiKit.row(12, [UiKit.picture("shell_" + id, 46), UiKit.text(GeodeBench.SHELL_NAMES[id], 19)])
	(line.get_child(1) as Control).custom_minimum_size.x = 142
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(150, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.draw.connect(func() -> void:
		UiKit.bar(bar, Rect2(0, 2, bar.size.x, 10), UiKit.SEAM)
		UiKit.bar(bar, Rect2(0, 2, maxf(10.0, bar.size.x * part), 10), TINT[zone]))
	line.add_child(UiKit.grow(bar))
	var share := UiKit.text("%d / 100" % roundi(part * 100.0), 17, UiKit.INK_SOFT)
	share.custom_minimum_size.x = 68
	share.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(share)
	return line


func _go() -> void:
	if state.set_zone(zone):
		UiSounds.play("stamp")
	refresh()


func look(id: String) -> void:
	if zone != id:
		UiSounds.play("page")
	zone = id
	refresh()


# --- the map -----------------------------------------------------------------------------

func zone_at(p: Vector2) -> String:
	var q := (p - Vector2.ONE * MAP / 2.0) / (MAP / 2.0)
	if q.length() < R_IN - 0.05 or q.length() > R_OUT + 0.06:
		return ""
	for id: String in TURN:
		if absf(angle_difference(q.angle(), deg_to_rad(TURN[id]))) <= PI / 4.0:
			return id
	return ""


func _on_map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var id := zone_at(ev.position)
		if id != _hover:
			_hover = id
			_map.queue_redraw()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if zone_at(ev.position) != "":
			look(zone_at(ev.position))
	elif ev.is_action_pressed("ui_left") or ev.is_action_pressed("ui_right"):
		var ids := TURN.keys()
		look(ids[posmod(ids.find(zone) + (1 if ev.is_action_pressed("ui_right") else -1), ids.size())])
		_map.accept_event()


func _arc_shape(id: String, inner: float, outer: float) -> PackedVector2Array:
	var c := Vector2.ONE * MAP / 2.0
	var out := PackedVector2Array()
	for i in 25:
		out.append(c + Vector2.from_angle(deg_to_rad(float(TURN[id]) + lerpf(-SPAN, SPAN, i / 24.0))) * outer * MAP / 2.0)
	for i in 25:
		out.append(c + Vector2.from_angle(deg_to_rad(float(TURN[id]) + lerpf(SPAN, -SPAN, i / 24.0))) * inner * MAP / 2.0)
	return out


func _draw_map() -> void:
	var m := _map
	var c := Vector2.ONE * MAP / 2.0
	var h := MAP / 2.0
	for i in 72:                                     # the printed scale round the edge
		var d := Vector2.from_angle(TAU * i / 72.0)
		m.draw_line(c + d * h * 0.965, c + d * h * (0.985 if i % 6 else 0.998), Color(UiKit.INK, 0.55), 1.5)
	m.draw_arc(c, h * 0.965, 0, TAU, 120, Color(UiKit.INK, 0.55), 1.5, true)
	for id: String in TINT:
		var picked := id == zone
		var col: Color = TINT[id]
		var shape := _arc_shape(id, R_IN, R_OUT)
		m.draw_colored_polygon(shape, Color(col, 0.34 if picked else (0.24 if id == _hover else 0.14)))
		for d: Array in _dots[id]:
			m.draw_circle(c + (d[0] as Vector2) * h, float(d[1]), Color(col.darkened(0.25 * float(d[2])), 0.95), true, -1.0, true)
		shape.append(shape[0])
		m.draw_polyline(shape, UiKit.INK if picked else Color(UiKit.INK, 0.45), 2.5 if picked else 1.2, true)
		var at := c + Vector2.from_angle(deg_to_rad(TURN[id])) * h * 0.435
		var f := UiKit.font(UiKit.HEAD)
		var words: PackedStringArray = (GameState.ZONES[id]["name"] as String).split(" ")
		for i in words.size():
			m.draw_string(f, at + Vector2(-60, 2.0 + 19.0 * (i - 0.5)), words[i], HORIZONTAL_ALIGNMENT_CENTER, 120, 19, UiKit.INK if picked else UiKit.INK_SOFT)
		if _named():
			# on the side of the planet, where the ring leaves room
			m.draw_string(UiKit.font(UiKit.ZUVA), at + Vector2(-60, -25.0 if at.y > c.y else 32.0), String(GameState.ZONES[id]["old"][0]).to_lower(), HORIZONTAL_ALIGNMENT_CENTER, 120, 15, UiKit.PURPLE)
	# Zuva in the middle, its open side toward the belt
	m.draw_circle(c, h * 0.17, Color("8a6cb4"), true, -1.0, true)
	var bite := PackedVector2Array([c + Vector2(2, 0)])
	for i in 9:
		bite.append(c + Vector2.from_angle(lerpf(-0.9, 0.55, i / 8.0)) * h * (0.185 - 0.05 * (i % 2)))
	m.draw_colored_polygon(bite, UiKit.FACE)
	m.draw_arc(c, h * 0.17, 0.62, TAU - 0.97, 60, UiKit.INK, 2.0, true)
	m.draw_string(UiKit.font(UiKit.HEAD), c + Vector2(-60, h * 0.17 + 19.0), "Zuva", HORIZONTAL_ALIGNMENT_CENTER, 120, 19, UiKit.INK)
	# the moon with the ship on it
	var way := deg_to_rad(TURN[state.zone])
	var s := c + Vector2.from_angle(way) * h * (R_IN + R_OUT) / 2.0
	if zone != state.zone:
		var steps := 26
		for i in range(1, steps, 2):
			var a0 := lerp_angle(way, deg_to_rad(TURN[zone]), (i - 1) / float(steps))
			var a1 := lerp_angle(way, deg_to_rad(TURN[zone]), i / float(steps))
			var r := h * (R_IN + R_OUT) / 2.0
			m.draw_line(c + Vector2.from_angle(a0) * r, c + Vector2.from_angle(a1) * r, UiKit.ORANGE_FILL, 3.0, true)
	m.draw_circle(s, 15.0, Color("cfc3b9"), true, -1.0, true)
	for q: Vector3 in [Vector3(-7.0, -5.0, 3.0), Vector3(7.5, 6.0, 2.4), Vector3(-5.5, 8.0, 1.8), Vector3(6.0, -8.5, 1.6)]:
		m.draw_circle(s + Vector2(q.x, q.y), q.z, Color("a4958f"), true, -1.0, true)
	m.draw_arc(s, 15.0, 0, TAU, 36, UiKit.INK, 2.5, true)
	m.draw_circle(s, 4.6, UiKit.ORANGE_FILL, true, -1.0, true)
	if m.has_focus():
		m.draw_arc(c, h * 0.998, 0, TAU, 120, UiKit.ORANGE_FILL, 2.0, true)
