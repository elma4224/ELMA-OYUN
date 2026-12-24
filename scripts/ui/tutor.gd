class_name Tutor
extends Control
## The tutorial a new game begins with: one card high in the middle that says
## what to do now and with which keys, and a pin over the place it happens at.
## A step is over when the player has done it, however they got there; who
## knows it all already shuts it on the pause page. GameState.tutor remembers
## the step; saves from before there was a tutorial have none. The first flight
## has its own lessons (DroneHud.GUIDE).

signal moved                              ## another card shows, or none any more

const LAST := 9.0                         # seconds the last card stays
const RISE := 0.24
## id, words, [[key, words] ...]; `at`: what the pin stands over (interact id);
## `sit`: done at the bench. {e} and the like are the player's own keys.
const STEPS := [
	{"id": "walk", "text": "Biraz yürü, fareyle etrafına bak.", "keys": [["{w} {a} {s} {d}", "yürü"], ["{shift}", "hızlan"], ["{space}", "zıpla"]]},
	{"id": "sit", "text": "Taşlar tezgâhta kırılıyor. Yanına git, otur.", "keys": [["{e}", "otur"]], "at": "workbench"},
	{"id": "listen", "text": "Taşa kısa tıklayıp dinle. Boş ses gelen yeri bul.", "keys": [["Sol tık", "dinle"], ["{a} {d}", "taşı çevir"]], "sit": true},
	{"id": "strike", "text": "Şimdi oraya vur. Gösterge turuncuya gelince tuşu bırak.", "keys": [["Sol tık", "basılı tut, bırak"]], "sit": true},
	{"id": "split", "text": "Çatlağın ucuna vurdukça çatlak uzar. İki ucu birleşince taş açılır.", "keys": [["Sol tık", "basılı tut, bırak"], ["{a} {d}", "taşı çevir"]], "sit": true},
	{"id": "sweep", "text": "Kristalin çevresindeki kumu süpür.", "keys": [["Sol tık", "basılı tut, süpür"], ["{a} {d}", "taşı çevir"]], "sit": true},
	{"id": "pull", "text": "Kristal gevşedi. Kıskacı al, kristali tutup yukarı çek.", "keys": [["4", "kıskaç"], ["Sol tık", "basılı tut, çek"]], "sit": true},
	{"id": "clean", "text": "Üstündeki kiri temizle.", "keys": [["Sol tık", "fırçala"], ["Boşluk", "su sık"], ["Sağ tık", "elinde çevir"]], "sit": true},
	{"id": "tray", "text": "Kristal temiz. Tepsiye bırak.", "keys": [["{e}", "tepsiye koy"]], "sit": true},
	{"id": "fly", "text": "Yeni taşlar dışarıda. Dronu sol pencerenin önünden uçur.", "keys": [["{e}", "kumandaya otur"]], "at": "drone_desk"},
	{"id": "sell", "text": "Terminalde bir kristal sat.", "keys": [["{e}", "terminali aç"]], "at": "trade_kiosk"},
	{"id": "end", "text": "Sıradaki iş hep sol üstte yazıyor. Eskilerine defterden bakarsın.", "keys": [["{j}", "defter"]]},
]

var state: GameState
var room: WorkshopRoom
var card: PanelContainer
var pin: Control
var _shown := ""                          # which card that is
var _walked := 0.0
var _turned := 0.0
var _was := Vector3.INF
var _look := Vector2.ZERO
var _left := LAST
var _places := {}
var _clock := 0.0


func setup(p_state: GameState, p_room: WorkshopRoom) -> void:
	state = p_state
	room = p_room
	name = "Tutor"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pin = Control.new()
	pin.name = "Pin"
	pin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pin.draw.connect(_draw_pin)
	add_child(pin)


## What a new one needs to go on where this one stood (another text size).
func whereabouts() -> Dictionary:
	return {"shown": _shown, "walked": _walked, "turned": _turned, "left": _left}


func go_on(d: Dictionary) -> void:
	_walked = d["walked"]
	_turned = d["turned"]
	_left = d["left"]
	if d["shown"] != "":
		_show(d["shown"], false)


## A card about the bench shows now: what the geode's own slip says about the
## keys is not needed twice.
func speaks() -> bool:
	return _shown != "" and _now().get("sit", false)


## The step the player is at ({}: over).
func _now() -> Dictionary:
	return STEPS[state.tutor] if state.tutor >= 0 and state.tutor < STEPS.size() else {}


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if state == null:
		return
	if state.tutor < 0:
		if _shown != "":
			_show("")
		return
	if not is_visible_in_tree():
		return
	_clock += delta
	_feel_walk()
	if _now()["id"] == "end":
		_left -= delta
	while state.tutor >= 0 and _done(_now()["id"]):
		state.tutor = state.tutor + 1 if state.tutor + 1 < STEPS.size() else -1
	var want := ""
	if state.tutor >= 0:
		want = _now()["id"]
		var seated := room.player.mode == WorkshopPlayer.BENCH
		if _now().get("sit", false) and not seated:
			want = "sit"                                    # up again in the middle of it
		elif _now().has("at") and seated and want != "sit":
			want = _rest_card()
		if room.player.is_transitioning() and _shown != "":
			want = _shown
	if want != _shown:
		_show(want)
	pin.queue_redraw()


## Still seated though the next step is elsewhere: another rock may be cracked
## first, and while that goes on the card keeps quiet.
func _rest_card() -> String:
	var gb := room.geode_bench
	if gb.active == null:
		return "empty"
	return "" if gb.fine.is_open() or gb.split.started or gb.split.taps > 0 else "up"


func _feel_walk() -> void:
	var p := room.player
	if _was != Vector3.INF:
		_walked += Vector2(p.position.x - _was.x, p.position.z - _was.z).length()
		_turned += absf(angle_difference(_look.x, p.yaw)) + absf(_look.y - p.pitch)
	_was = p.position
	_look = Vector2(p.yaw, p.pitch)


## Whether a step needs no more telling. What lies further on in the work also
## settles everything before it.
func _done(id: String) -> bool:
	var gb := room.geode_bench
	var first := int(state.stats["cracked"]) >= 1
	var stage := gb.fine.stage if gb.fine.is_open() else FineWork.Stage.OFF
	match id:
		"walk":
			return _walked > 1.6 and _turned > 0.9 or room.player.mode == WorkshopPlayer.BENCH or first
		"sit":
			return room.player.mode == WorkshopPlayer.BENCH or first
		"listen":
			return gb.split.heard >= SplitWork.HEARD or gb.split.started or stage != FineWork.Stage.OFF or first
		"strike":
			return gb.split.started or stage != FineWork.Stage.OFF or first
		"split":
			return stage != FineWork.Stage.OFF or first
		"sweep":
			return stage > FineWork.Stage.DIG or stage == FineWork.Stage.DIG and gb.fine.share >= FineWork.EASY or first
		"pull":
			return stage > FineWork.Stage.DIG or first
		"clean":
			return stage == FineWork.Stage.SHOW or first
		"tray":
			return first
		"fly":
			return int(state.stats["caught"]) >= 1
		"sell":
			return int(state.stats["sold"]) >= 1
		"end":
			return _left <= 0.0
	return true


# --- the card -------------------------------------------------------------------------------------------

static func own_keys(s: String) -> String:
	for k: Array in [["{w}", "move_forward"], ["{a}", "move_left"], ["{s}", "move_back"], ["{d}", "move_right"], ["{shift}", "sprint"], ["{space}", "drone_up"], ["{e}", "interact"], ["{q}", "leave_bench"], ["{j}", "notebook"]]:
		s = s.replace(k[0], KeyMap.name_of(k[1]))
	return s


func _show(id: String, fresh := true) -> void:
	_shown = id
	if card != null:
		card.queue_free()
		card = null
	moved.emit()
	if id == "":
		return
	var s := {"text": "Sıradaki taşı da kırabilirsin. İşin bitince kalk." if id == "up" else "Tezgâhta taş kalmadı. Kalk.", "keys": [["{q}", "kalk"]]}
	for q: Dictionary in STEPS:
		if q["id"] == id:
			s = q
	var words := UiKit.text(s["text"], 21, UiKit.INK, UiKit.STRONG)
	var keys := UiKit.row(8)
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	for k: Array in s["keys"]:
		if keys.get_child_count() > 0:
			keys.add_child(UiKit.gap(8.0))
		for cap: String in own_keys(k[0]).split(" ") if "{" in k[0] else [k[0]]:
			keys.add_child(UiKit.key(cap, 15))
		keys.add_child(UiKit.text(k[1], 17, UiKit.INK_SOFT))
	if state.tutor == 0:
		keys.add_child(UiKit.gap(14.0))
		keys.add_child(UiKit.key("Esc", 15))
		keys.add_child(UiKit.text("öğreticiyi kapatmak istersen", 17, UiKit.INK_SOFT))
	card = UiKit.boxed(UiKit.slip_box(Vector2(24, 13), 20.0), UiKit.column(8, [words, keys]))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.name = "Card"
	card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_top = 104.0 * UiKit.text_scale
	add_child(card)
	if not fresh:
		return
	UiSounds.play("write")
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	card.modulate.a = 0.0
	var t := card.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(card, "modulate:a", 1.0, RISE)
	t.tween_property(card, "offset_top", card.offset_top, RISE).from(card.offset_top - 14.0)


# --- the pin --------------------------------------------------------------------------------------------

## A place over the middle of what E answers to, at the height of a table top.
func place_of(id: String) -> Vector3:
	if not _places.has(id):
		var all := AABB()
		var any := false
		for b: StaticBody3D in room.find_children("*", "StaticBody3D", true, false):
			if b.get_meta("interact_id", "") != id:
				continue
			for c: CollisionShape3D in b.find_children("*", "CollisionShape3D", true, false):
				if c.shape is BoxShape3D:
					var size := (c.shape as BoxShape3D).size
					var box := c.global_transform * AABB(-size / 2.0, size)
					all = all.merge(box) if any else box
					any = true
		_places[id] = Vector3(all.get_center().x, minf(all.end.y, 1.0) + 0.12, all.get_center().z) if any else Vector3.INF
	return _places[id]


func _draw_pin() -> void:
	if state.tutor < 0 or _shown in ["", "up", "empty"] or room.player.busy or room.player.is_transitioning():
		return
	var id := ""
	for q: Dictionary in STEPS:
		if q["id"] == _shown:
			id = q.get("at", "")
	if id == "" or room.player.current_target() == id:
		return
	var at := place_of(id)
	if at == Vector3.INF:
		return
	var k := 1.7 * UiKit.text_scale
	var cam := room.camera
	var view := Rect2(Vector2.ZERO, size)
	var frame := view.grow_individual(-54.0, -190.0 * UiKit.text_scale, -54.0, -70.0)
	var p := cam.unproject_position(at)
	if not cam.is_position_behind(at) and view.grow(-30.0).has_point(p):
		UiKit.draw_pin(pin, p + Vector2(0, 3.0 * sin(_clock * 3.2)), k)
		return
	var v := at * cam.global_transform
	var way := Vector2(v.x, -v.y).normalized() if absf(v.x) > 0.05 else Vector2.RIGHT
	way = Vector2(signf(way.x) * maxf(absf(way.x), 0.75), way.y).normalized()          # beside or behind: turn that way
	var t := minf(frame.size.x / 2.0 / maxf(absf(way.x), 0.001), frame.size.y / 2.0 / maxf(absf(way.y), 0.001))
	var e := frame.get_center() + way * t
	var side := way.orthogonal()
	var tri := PackedVector2Array([e + way * 17.0, e - way * 7.0 + side * 13.0, e - way * 7.0 - side * 13.0])
	pin.draw_colored_polygon(tri, UiKit.ORANGE_FILL)
	pin.draw_polyline(tri + PackedVector2Array([tri[0]]), Color(UiKit.INK, 0.9), 2.0, true)
