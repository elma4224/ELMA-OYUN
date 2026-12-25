class_name Tutor
extends Control
## The tutorial a new game begins with: one card high in the middle that says
## what to do now, with every key it needs as a cap that lights up when it is
## pressed, and a pin over the place it happens at. A step is over when the
## player has done it, however they got there. The pause page shuts it or begins
## it anew; GameState.tutor remembers the step. After it a tool that comes
## later still gets one card the first time a stone asks for it (LATER), and
## the pin still stands over a place of the story nobody has used yet. The first
## flight has its own lessons (DroneHud.GUIDE).

const LAST := 12.0                        # seconds the last card stays
const RISE := 0.24
const CHEER := 0.7                        # a step just done: so long its card shows the tick
const PATIENCE := 20.0                    # who walks and looks round need not try every key
const WIDE := 590.0                       # the text and the caps wrap here
## id, words, [[keys, what they do, seconds until it gets its tick] ...]; `at`: what
## the pin stands over (interact id); `sit`: done at the bench. {e} and the
## like are the player's own keys (KeyMap.SHORT).
const STEPS := [
	{"id": "walk", "text": "Önce şu tuşları bir dene.", "rows": [["{w} {a} {s} {d}", "yürü", 0.5], ["Fare", "etrafına bak", 0.9], ["{shift}", "yürürken basılı tut, hızlan", 0.4], ["{space}", "zıpla", 0.01]]},
	{"id": "sit", "text": "Taşlar tezgâhta kırılıyor. Önüne git, {e} tuşuna bas.", "rows": [["{e}", "tezgâha otur"]], "at": "workbench"},
	{"id": "listen", "text": "Taşa kısa kısa tıkla, sesini dinle. Boş ses gelen yeri ara.", "rows": [["Sol tık", "kısa tıkla: dinle", 0.01], ["{a} {d}", "taşı çevir", 0.25]], "sit": true},
	{"id": "strike", "text": "Boş yeri buldun. Sol tuşu orada basılı tut, gösterge turuncuya gelince bırak.", "rows": [["Sol tık", "basılı tut, bırak: vur"]], "sit": true},
	{"id": "split", "text": "Şimdi çatlağın ucuna vur, çatlak uzasın. İki ucu birleşince taş açılır.", "rows": [["Sol tık", "basılı tut, bırak: vur"], ["{a} {d}", "taşı çevir", 0.25]], "sit": true},
	{"id": "sweep", "text": "Taş açıldı. Kristalin çevresindeki kumu süpür.", "rows": [["Sol tık", "basılı tut, gezdir", 0.6], ["{a} {d}", "taşı çevir", 0.25]], "sit": true},
	{"id": "pull", "text": "Kristal gevşedi. Kıskacı al, kristali tut, yukarı çek.", "rows": [["4", "kıskacı al", 0.01], ["Sol tık", "basılı tut, yukarı çek"]], "sit": true},
	{"id": "clean", "text": "Kristali elinde çevir, her yanını fırçala.", "rows": [["Sol tık", "basılı tut, fırçala", 0.6], ["{w} {a} {s} {d}", "elinde çevir", 0.4], ["Boşluk", "su sık", 0.01]], "sit": true},
	{"id": "tray", "text": "Kristal temizlendi. {e} tuşuna bas, tepsiye koy.", "rows": [["{e}", "tepsiye koy"]], "sit": true},
	{"id": "fly", "text": "Yeni taşlar dışarıda. Sol pencerenin önündeki kumandaya git, {e} tuşuna bas.", "rows": [["{e}", "kumandaya otur"]], "at": "drone_desk"},
	{"id": "sell", "text": "Terminale git, {e} tuşuna bas. Orada bir kristal sat.", "rows": [["{e}", "terminali aç"]], "at": "trade_kiosk"},
	{"id": "tablet", "text": "Tabletini çıkar. Saat de siparişler de onun içinde.", "rows": [["{tab}", "tableti çıkar, kaldır"]]},
	{"id": "end", "text": "Sıradaki iş hep sol üstte yazıyor. Bir tuşu unutursan {h} tuşuna bas.", "rows": [["{h}", "bütün tuşlar"]]},
]
## Told once each, the first time the stone on the mat asks for it.
const LATER := [
	{"id": "hum", "text": "Bu taş uğulduyor, buna vurulmaz. Çatalı al, taşta yavaşça gezdir. Çubuk dolunca orada bekle.", "rows": [["8", "çatalı al", 0.01], ["Fare", "taşta gezdir"]], "sit": true},
	{"id": "dust", "text": "Kabuk tozlu, deseni görünmüyor. Fırçayı al, tozunu süpür.", "rows": [["5", "fırçayı al", 0.01], ["Sol tık", "basılı tut, gezdir", 0.6]], "sit": true},
	{"id": "ice", "text": "Kabuk buz tutmuş, keski kayar. Isı tabancasını al, buzu erit.", "rows": [["7", "ısı tabancasını al", 0.01], ["Sol tık", "basılı tut, gezdir", 0.6]], "sit": true},
	{"id": "iron", "text": "Bu kabukta demir damarı var. Matkapla oraya delik aç, çatlak oradan yürür.", "rows": [["6", "matkabı al", 0.01], ["Sol tık", "damarda basılı tut", 0.6]], "sit": true},
]
const LATER_FOR := {"fork": "hum", "brush": "dust", "heat_gun": "ice"}
## In between, when the next step cannot be done from here.
const BETWEEN := [
	{"id": "up", "text": "Sıradaki taşı da kırabilirsin. Kalkmak için {q} tuşuna bas.", "rows": [["{q}", "kalk"]]},
	{"id": "empty", "text": "Tezgâhta taş kalmadı. {q} tuşuna bas, kalk.", "rows": [["{q}", "kalk"]]},
	{"id": "fetch", "text": "Kıracak taş kalmadı. Önce dronla birkaç taş getir.", "rows": [["{e}", "kumandaya otur"]], "at": "drone_desk"},
]

var state: GameState
var room: WorkshopRoom
var card: PanelContainer
var pin: Control
var _shown := ""                          # which card that is
var _held: Array[float] = []              # seconds each of its keys was held
var _since := 0.0                         # seconds it has been there
var _walked := 0.0
var _turned := 0.0
var _was := Vector3.INF
var _look := Vector2.ZERO
var _left := LAST
var _cheer := 0.0
var _tablet_was := 0                      # how often the tablet had been out when this began
var _stone := 0                           # the one a later lesson is about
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


## From the first card again, whatever was done before.
func restart() -> void:
	state.begin_tutor()
	_walked = 0.0
	_turned = 0.0
	_left = LAST
	_cheer = 0.0
	_tablet_was = room.tablet.times
	_show("")


## What a new one needs to go on where this one stood (another text size).
func whereabouts() -> Dictionary:
	return {"shown": _shown, "held": _held.duplicate(), "since": _since, "walked": _walked, "turned": _turned, "left": _left, "tablet": _tablet_was, "stone": _stone}


func go_on(d: Dictionary) -> void:
	_walked = d["walked"]
	_turned = d["turned"]
	_left = d["left"]
	_tablet_was = d["tablet"]
	_stone = d["stone"]
	if d["shown"] != "":
		_show(d["shown"], false)
		_held.assign(d["held"])
		_since = d["since"]
		_tick()


## A card about the bench shows now: what is said there about the same work is
## not needed twice.
func speaks() -> bool:
	return _shown != "" and card_of(_shown).get("sit", false)


static func card_of(id: String) -> Dictionary:
	for list: Array in [STEPS, LATER, BETWEEN]:
		for q: Dictionary in list:
			if q["id"] == id:
				return q
	return {}


## The step the player is at ({}: over).
func _now() -> Dictionary:
	return STEPS[state.tutor] if state.tutor >= 0 and state.tutor < STEPS.size() else {}


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if state == null or not is_visible_in_tree():
		return
	_clock += delta
	pin.queue_redraw()
	if _cheer > 0.0:
		_cheer -= delta
		if _cheer > 0.0:
			return
	_feel(delta)
	var done := false
	if state.tutor >= 0:
		if _now()["id"] == "end" and _shown == "end":
			_left -= delta
		while state.tutor >= 0 and _done(_now()["id"]):
			done = done or _now()["id"] == _shown and _shown != "end"
			state.tutor = state.tutor + 1 if state.tutor + 1 < STEPS.size() else -1
	_learn()
	var want := _wanted()
	if want == _shown:
		return
	if done and is_inside_tree() and DisplayServer.get_name() != "headless":
		_praise()
	else:
		_show(want)


## The card that belongs here now, "" for none.
func _wanted() -> String:
	var seated := room.player.mode == WorkshopPlayer.BENCH
	if room.player.is_transitioning() and _shown != "":
		return _shown
	var later := _later()
	if later != "":
		return later
	if state.tutor < 0:
		return ""
	var gb := room.geode_bench
	var now := _now()
	if now.get("sit", false) or now["id"] == "sit":
		if gb.active == null and not gb.is_busy() and state.bin.is_empty():
			return "empty" if seated else "fetch"
		if not seated:
			return "sit"                                     # up again in the middle of it
		if gb.shell == GeodeBench.MEMORY:
			return ""                                        # nothing to do with it yet: its slip says so
	elif now.has("at") and seated:
		return _rest_card()
	return now["id"]


## Still seated though the next step is elsewhere: another rock may be cracked
## first, and while that goes on the card keeps quiet.
func _rest_card() -> String:
	var gb := room.geode_bench
	if gb.active == null:
		return "empty"
	return "" if gb.fine.is_open() or gb.split.started or gb.split.taps > 0 else "up"


# --- what comes later -----------------------------------------------------------------------------------

## The lesson about a tool the stone on the mat needs, if it was never told.
## While the tutorial itself is at the bench it is told again.
func _later() -> String:
	var gb := room.geode_bench
	if room.player.mode != WorkshopPlayer.BENCH or gb.active == null or gb.fine.is_open() or gb.state > GeodeBench.State.CRACKING:
		return ""
	var id: String = LATER_FOR.get(KeySlip.first_tool(gb), "")
	if id == "" and gb.shell == "demir_murdum" and "drill" in room.tools.owned and not gb.active.has_meta("drilled"):
		id = "iron"
	return id if id != "" and (not state.flags.get("ders_" + id, false) or _now().get("sit", false)) else ""


## A later lesson is learnt when its work on that very stone is done.
func _learn() -> void:
	var gb := room.geode_bench
	if room.player.mode != WorkshopPlayer.BENCH or gb.active == null:
		return
	var here := int(gb.active.get_instance_id())
	if here == _stone and _later() == "" and LATER.any(func(q: Dictionary) -> bool: return q["id"] == _shown):
		state.flags["ders_" + _shown] = true
	if _later() != "":
		_stone = here


# --- what the player does ---------------------------------------------------------------------------------

func _feel(delta: float) -> void:
	_since += delta
	var p := room.player
	if _was != Vector3.INF:
		_walked += Vector2(p.position.x - _was.x, p.position.z - _was.z).length()
		_turned += absf(angle_difference(_look.x, p.yaw)) + absf(_look.y - p.pitch)
	_was = p.position
	_look = Vector2(p.yaw, p.pitch)
	if card == null:
		return
	KeyHelp.light(card)
	var rows: Array = card_of(_shown)["rows"]
	for i in rows.size():
		if rows[i][0] == "Fare":
			_held[i] = _turned
		elif Array((rows[i][0] as String).split(" ") if "{" in rows[i][0] else [rows[i][0]]).any(KeyHelp.is_down):
			_held[i] += delta
	_tick()


## Whether the player has tried every key of the card.
func _tried(from := 0, to := 99) -> bool:
	var rows: Array = card_of(_shown).get("rows", [])
	for i in range(from, mini(to, rows.size())):
		if rows[i].size() > 2 and _held[i] < rows[i][2]:
			return false
	return not rows.is_empty()


## Whether a step needs no more telling. What lies further on in the work also
## settles everything before it.
func _done(id: String) -> bool:
	var gb := room.geode_bench
	var first := _more("cracked")
	var stage := gb.fine.stage if gb.fine.is_open() else FineWork.Stage.OFF
	match id:
		"walk":
			var some := _walked > 1.6 and _turned > 0.9
			return some and _shown == "walk" and (_tried() or _since > PATIENCE) or room.player.mode == WorkshopPlayer.BENCH or first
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
			return _more("caught")
		"sell":
			return _more("sold")
		"tablet":
			return room.tablet.times > _tablet_was
		"end":
			return _left <= 0.0
	return true


## Whether one more of these was done since the tutorial began.
func _more(stat: String) -> bool:
	return int(state.stats[stat]) > int(state.tutor_from.get(stat, 0))


# --- the card -------------------------------------------------------------------------------------------

func _show(id: String, fresh := true) -> void:
	_shown = id
	_since = 0.0
	_held.clear()
	if card != null:
		card.queue_free()
		card = null
	if id == "":
		return
	var s := card_of(id)
	var words := UiKit.text(KeyMap.own_keys(s["text"]), 21, UiKit.INK, UiKit.STRONG)
	words.name = "Words"
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var rows := HFlowContainer.new()
	rows.name = "Rows"
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("h_separation", 26)
	rows.add_theme_constant_override("v_separation", 8)
	var all := -26.0
	for r: Array in s["rows"]:
		_held.append(0.0)
		var row := UiKit.row(9, [KeyHelp.caps(r[0], 19), UiKit.text(r[1], 18, UiKit.INK_SOFT)])
		if r.size() > 2:
			var tick := UiKit.mark("check", 18, UiKit.GREEN)
			tick.modulate.a = 0.0
			row.add_child(tick)
		rows.add_child(row)
		all += row.get_combined_minimum_size().x + 26.0
	var at := -1
	for i in STEPS.size():
		if STEPS[i]["id"] == id:
			at = i
	var head: Control = words
	var side := 0.0
	if at >= 0:
		var pill := UiKit.badge("%d / %d" % [at + 1, STEPS.size()], UiKit.ORANGE, 16, "")
		pill.name = "Pill"
		pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		side = pill.get_combined_minimum_size().x + 13.0
		head = UiKit.row(13, [pill, words])
	var line := UiKit.font(UiKit.STRONG).get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.px(21)).x + 2.0
	var wide := maxf(minf(line, WIDE - side) + side, minf(all, WIDE))
	words.custom_minimum_size.x = wide - side
	rows.custom_minimum_size.x = wide
	var v := UiKit.column(12, [head, rows])
	if state.tutor == 0:
		v.add_child(UiKit.row(8, [UiKit.key("Esc", 14), UiKit.text("Öğreticiyi istemezsen buradan kapat.", 16, UiKit.INK_SOFT)]))
	card = UiKit.boxed(UiKit.slip_box(Vector2(22, 15), 22.0), v)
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


## The rows whose keys were tried get their tick.
func _tick() -> void:
	var rows: Array = card_of(_shown).get("rows", [])
	if card == null or rows.is_empty():
		return
	var flow := card.find_child("Rows", true, false)
	for i in rows.size():
		if rows[i].size() > 2 and _held[i] >= rows[i][2]:
			var row := flow.get_child(i)
			(row.get_child(2) as Control).modulate.a = 1.0
			(row.get_child(1) as Label).add_theme_color_override("font_color", UiKit.GREEN)


## Done: the card says so for a moment before the next one comes.
func _praise() -> void:
	_cheer = CHEER
	for i in _held.size():
		_held[i] = INF
	_tick()
	var pill := card.find_child("Pill", true, false) as Control if card != null else null
	if pill == null:
		return
	var box := pill.get_parent()
	var wide := pill.size.x
	pill.free()
	var good := UiKit.badge("", UiKit.GREEN, 16, "check")
	good.custom_minimum_size.x = wide
	good.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box.add_child(good)
	box.move_child(good, 0)
	UiSounds.play("found")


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
		if not any:                                 # its room is not built yet
			return Vector3.INF
		_places[id] = Vector3(all.get_center().x, minf(all.end.y, 1.0) + 0.12, all.get_center().z)
	return _places[id]


## What the pin stands over: the place on the card, or the one the story sends
## the player to for the first time.
func goal_place() -> String:
	if _shown != "":
		return card_of(_shown).get("at", "")
	if state.tutor >= 0 or room.player.mode == WorkshopPlayer.BENCH:
		return ""
	var id := StoryData.place(StoryData.current(state), state)
	return "" if id == "" or state.flags.get("yer_" + id, false) else id


func _draw_pin() -> void:
	if state == null or room.player.busy or room.player.is_transitioning():
		return
	var id := goal_place()
	if id == "" or room.player.current_target() == id:
		return
	var at := place_of(id)
	if at == Vector3.INF:
		return
	var k := 1.7 * UiKit.text_scale
	var cam := room.camera
	var view := Rect2(Vector2.ZERO, size)
	var frame := view.grow_individual(-54.0, -210.0 * UiKit.text_scale, -54.0, -280.0 * UiKit.text_scale)          # between the cards above and below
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
