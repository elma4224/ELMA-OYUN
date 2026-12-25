class_name GameHud
extends CanvasLayer
## What lies over the picture while playing: the goal (upper left), the clock,
## the purse and the two station gauges (upper right), news that come and go
## under them, the keys that work right now (lower left), and at the bench the
## tool strip and the geode's own card. Few words, large type, nothing that
## blinks.

const SLOW := 0.2                                       # seconds between two looks at what changes slowly
const NOTE_TIME := 5.5
const SAID_TIME := 3.6
const STEPS := ["Yar", "Süpür", "Temizle"]                # what is done to a stone at the bench ...
const STEP_GAUGE := ["Çatlak", "Gevşedi", "Temiz"]      # ... and what tells how far it is

var state: GameState
var room: WorkshopRoom
var root: Control
var goal: PanelContainer
var purse: PanelContainer
var strip: PanelContainer
var geode: PanelContainer
var said: PanelContainer
var keys: KeySlip
var _goal_box: VBoxContainer
var _goal_id := ""
var _clock: Label
var _money: Label
var _money_shown := 0.0
var _energy: Control
var _air: Control
var _notes: VBoxContainer
var _tools: HBoxContainer
var _tool_name: Label
var _geode_box: VBoxContainer
var _strip_ids: Array = []
var _ring: StyleBox
var _work_gauge: Control
var _whole_gauge: Control
var marks: HandMarks
var tutor: Tutor
var _said_label: Label
var _said_left := 0.0
var _slow := 0.0


func _init() -> void:
	layer = 4
	name = "GameHud"


func setup(p_state: GameState, p_room: WorkshopRoom) -> void:
	state = p_state
	room = p_room
	root = Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	marks = HandMarks.new()
	root.add_child(marks)
	marks.setup(room.geode_bench)
	tutor = Tutor.new()
	root.add_child(tutor)
	tutor.setup(state, room)
	_build_goal()
	_build_purse()
	_build_bench()
	_build_said()
	_build_keys()
	state.money_changed.connect(_on_money)
	state.notice.connect(note)
	state.story_changed.connect(_on_story)
	state.visitor_waiting.connect(func(_on: bool) -> void: _show_goal())
	state.orders_changed.connect(_refresh_slow)
	state.tool_added.connect(func(id: String) -> void:
		note("Yeni alet: %s" % ToolData.info(id)["name"], "check")
		_show_strip())
	state.trust_changed.connect(func(who: String, level: int, up: bool) -> void:
		if up:
			note("%s: %s" % [VisitData.who(who)["name"], GameState.TRUST_NAMES[level]], "cups"))
	state.research_done.connect(func(id: String) -> void: note(ResearchScreen.gives_text(id), "gear"))
	state.memory_changed.connect(func(_id: String, st: String) -> void:
		if st == "found":
			note("Taş sustu. Sesi çok kısık, okuyucu lazım.", "page"))
	state.gift_added.connect(func(id: String) -> void: note("%s hava kilidinin yanındaki rafta." % GiftData.info(id)["name"], "", "gift_" + id))
	state.order_done.connect(func(o: Dictionary, on_time: bool) -> void:
		note("Sipariş teslim edildi: %d zerre" % (int(o["pay"]) + (int(o["bonus"]) if on_time else 0)), "check"))
	var gb := room.geode_bench
	gb.said.connect(func(text: String) -> void:
		if not (tutor.speaks() and text == FineWork.LOOSE):          # (its card says so already)
			say(text))
	gb.geode_changed.connect(_show_geode)
	gb.fine.changed.connect(func() -> void:
		_show_strip()
		_show_geode())
	state.bin_changed.connect(func() -> void: _show_geode.call_deferred())          # another rock may wait now
	gb.state_changed.connect(func(_s: int) -> void: _show_geode())
	gb.geode_hit.connect(func(_i: int, _m: int, _sweet: bool, _t: String, _r: String, _p: Vector3) -> void: _show_geode.call_deferred())
	room.tools.tool_changed.connect(func(_id: String) -> void: _show_strip())
	room.player.mode_changed.connect(func(_m: String) -> void: show_mode())
	_money_shown = state.money
	_show_money()
	_show_goal()
	_show_strip()
	_show_geode()
	_refresh_slow()
	show_mode()


# --- the goal ----------------------------------------------------------------------------

func _build_goal() -> void:
	_goal_box = UiKit.column(0)
	goal = UiKit.boxed(UiKit.slip_box(Vector2(20, 14), 20.0), _goal_box)
	goal.name = "Goal"
	goal.position = Vector2(26, 24)
	goal.custom_minimum_size.x = 290
	root.add_child(goal)


func _show_goal() -> void:
	UiKit.clear(_goal_box)
	var s := StoryData.current(state)
	goal.visible = not s.is_empty()
	if s.is_empty():
		return
	_goal_id = s["id"]
	var pr := StoryData.progress_text(s, state)
	_goal_box.add_child(UiKit.row(8, [UiKit.grow(UiKit.heading(StoryData.title(s, state), 23)), UiKit.text(pr, 18, UiKit.ORANGE, UiKit.STRONG)]))
	var p := UiKit.para(StoryData.goal(s, state), 17.5, UiKit.INK)
	p.custom_minimum_size.x = 254
	_goal_box.add_child(p)
	goal.reset_size()


func _on_story() -> void:
	var s := StoryData.current(state)
	if not s.is_empty() and s["id"] == _goal_id:
		_show_goal()
		return
	UiSounds.play("write")
	if not is_inside_tree():
		_show_goal()
		return
	var t := create_tween()
	t.tween_property(goal, "position:x", -340.0, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	t.tween_callback(_show_goal)
	t.tween_property(goal, "position:x", 26.0, 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


# --- purse and gauges --------------------------------------------------------------------

func _build_purse() -> void:
	_clock = UiKit.text(UiKit.clock_text(state.play_time), 22, UiKit.INK, UiKit.STRONG)
	_clock.custom_minimum_size.x = 56.0 * UiKit.text_scale          # the digits differ in width, the slip should not
	_money = UiKit.text("0", 27, UiKit.INK, UiKit.STRONG)
	_energy = UiKit.gauge(1.0, 92, GameState.LOW)
	_air = UiKit.gauge(1.0, 92, GameState.LOW)
	var money := UiKit.row(6, [UiKit.mark("shard", 26, UiKit.PURPLE), _money])
	money.custom_minimum_size.x = 92
	var row := UiKit.row(18, [UiKit.row(6, [UiKit.mark("clock", 21), _clock]), money, UiKit.row(5, [UiKit.mark("bolt", 21), _energy]), UiKit.row(5, [UiKit.mark("air", 21), _air])])
	purse = UiKit.boxed(UiKit.slip_box(Vector2(20, 10), 24.0), row)
	purse.name = "Purse"
	purse.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	purse.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	purse.offset_right = -26
	purse.offset_left = -26
	purse.offset_top = 24
	root.add_child(purse)
	_notes = UiKit.column(10)
	_notes.name = "Notes"
	_notes.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_notes.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notes.offset_right = -26
	_notes.offset_left = -26
	_notes.offset_top = 96
	_notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_notes)


func _on_money(_value: int, delta: int) -> void:
	if delta > 0:
		UiSounds.play("coin")
	if not is_inside_tree():
		_money_shown = state.money
		_show_money()


func _show_money() -> void:
	_money.text = str(roundi(_money_shown))


## A small card that comes in from the side, stays a while and goes. `pic`: a
## picture from the catalogue in place of the sign.
func note(s: String, mark := "page", pic := "") -> void:
	while _notes.get_child_count() >= 3:
		var old := _notes.get_child(0)
		_notes.remove_child(old)
		old.queue_free()
	var l := UiKit.para(s, 18)
	l.custom_minimum_size.x = 272
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var dot := UiKit.boxed(UiKit.block_box(UiKit.TINT, Vector2(9, 9) if pic == "" else Vector2(5, 5), 20.0), UiKit.mark(mark, 22, UiKit.ORANGE) if pic == "" else UiKit.picture(pic, 58))
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var p := UiKit.boxed(UiKit.slip_box(Vector2(13, 11), 22.0), UiKit.row(12, [dot, l]))
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	_notes.add_child(p)
	UiSounds.play("write")
	if not is_inside_tree():
		return
	p.modulate.a = 0.0
	var t := p.create_tween()
	t.tween_property(p, "modulate:a", 1.0, 0.22)
	t.tween_interval(NOTE_TIME)
	t.tween_property(p, "modulate:a", 0.0, 0.35)
	t.tween_callback(p.queue_free)


# --- the bench ---------------------------------------------------------------------------

func _build_bench() -> void:
	_tools = UiKit.row(4)
	_tool_name = UiKit.text("", 18, UiKit.INK, UiKit.STRONG)
	_tool_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip = UiKit.boxed(UiKit.slip_box(Vector2(12, 9), 22.0), UiKit.column(2, [_tools, _tool_name]))
	strip.name = "ToolStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_STOP
	strip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	strip.offset_bottom = -20
	strip.offset_top = -20
	root.add_child(strip)
	_geode_box = UiKit.column(4)
	geode = UiKit.boxed(UiKit.slip_box(Vector2(18, 13), 20.0), _geode_box)
	geode.name = "GeodeSlip"
	geode.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	geode.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	geode.grow_vertical = Control.GROW_DIRECTION_BEGIN
	geode.offset_right = -26
	geode.offset_left = -26
	geode.offset_bottom = -20
	geode.offset_top = -20
	geode.custom_minimum_size.x = 236
	root.add_child(geode)


## The tools for what lies on the turntable: the rail, or the little rack.
func _show_strip() -> void:
	var fine := room.geode_bench.fine
	var held := fine.held if fine.is_open() else room.tools.held
	var ids: Array = fine.choice() if fine.is_open() else room.tools.available()
	if ids != _strip_ids:
		_strip_ids = ids.duplicate()
		UiKit.clear(_tools)
		var all: Array = ToolData.RAIL if not fine.is_open() else (FineWork.DIGGERS if fine.stage == FineWork.Stage.DIG else FineWork.CLEANERS)
		for id: String in ids:
			_tools.add_child(_tool_button(id, all.find(id) + 1))
	for i in _tools.get_child_count():
		_mark_held(_tools.get_child(i), ids[i] == held)
	_tool_name.text = ToolData.info(held)["name"] if held != "" else ""
	strip.reset_size()
	if room.player != null:
		show_mode()


func _mark_held(b: Button, on: bool) -> void:
	for box: String in ["normal", "hover", "pressed"]:
		if on:
			b.add_theme_stylebox_override(box, _held_box())
		else:
			b.remove_theme_stylebox_override(box)


func _held_box() -> StyleBox:
	if _ring == null:
		_ring = SoftBox.card(UiKit.TINT, 14.0, Vector2(4, 4), UiKit.ORANGE_FILL, 2.5)
	return _ring


func _tool_button(id: String, number: int) -> Button:
	var b := Button.new()
	b.theme_type_variation = "RowButton"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(62, 62)
	UiHint.give(b, ToolData.info(id)["job"])
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func() -> void:
		if room.geode_bench.fine.is_open():
			room.geode_bench.fine.choose(id)
		else:
			room.tools.choose(id))
	var im := UiKit.image(UiKit.pic("tool_" + id), 50)
	im.set_anchors_preset(Control.PRESET_FULL_RECT)
	im.offset_left = 5
	im.offset_right = -5
	im.offset_top = 7
	im.offset_bottom = -3
	b.add_child(im)
	var n := UiKit.text(str(number), 14, UiKit.INK_SOFT, UiKit.STRONG)
	n.position = Vector2(8, 2)
	b.add_child(n)
	return b


func _show_geode() -> void:
	if room.geode_bench == null:
		return
	var gb := room.geode_bench
	UiKit.clear(_geode_box)
	_work_gauge = null
	_whole_gauge = null
	if gb.state == GeodeBench.State.COLLECTING:
		return
	if not gb.has_geode():
		_geode_box.add_child(UiKit.heading("Mat boş", 23))
		_geode_box.add_child(_geode_tip("Dronla taş topla."))
		geode.reset_size()
		return
	var memory := gb.shell == GeodeBench.MEMORY
	var inside := gb.fine.is_open()
	var title: String = "Uğuldayan taş" if memory else (Minerals.info(gb.mineral)["tr"] if inside else GeodeBench.SHELL_NAMES.get(gb.shell, gb.shell))
	_geode_box.add_child(UiKit.heading(title, 24, UiKit.PURPLE if memory else UiKit.INK))
	if not memory:
		_geode_box.add_child(_steps(clampi(gb.fine.stage - 1, 1, 3) if inside else 0))
	if gb.fine.stage == FineWork.Stage.SHOW:
		_show_finished(gb)
		return
	var tip := ""
	if memory and not gb.workable():
		tip = "Vurma, dinlemek lazım. Aleti sende yok, kenara koy."
	elif memory:
		tip = "Çatalı taşta gezdir. Çubuk dolunca orada bekle." if room.tools.held == "fork" else "Buna vurulmaz. Rezonans çatalını al."
	elif gb.covered(ShellCover.DUST) > GeodeBench.DUST_BLOCKS:
		tip = "Toz deseni örtüyor."
	elif gb.covered(ShellCover.ICE) > GeodeBench.ICE_BLOCKS:
		tip = "Buzlu. Keski kayar." if gb.workable() else "Buzlu. Isı tabancası lazım."
	elif inside:
		var habits := Minerals.habits(gb.mineral)            # what to watch out for with this one
		if not habits.is_empty():
			tip = habits[0] + ("" if habits.size() < 2 else ", " + habits[1].to_lower()) + "."
	if tip != "":
		_geode_box.add_child(_geode_tip(tip))
	if memory and gb.workable():
		_add_tuning()
	if not memory:
		_work_gauge = UiKit.gauge(_work_done(), 118, 0.0, UiKit.ORANGE_FILL)
		_whole_gauge = UiKit.gauge(gb.integrity / 100.0, 118, 0.0)
		_geode_box.add_child(UiKit.row(8, [UiKit.grow(UiKit.text(STEP_GAUGE[clampi(gb.fine.stage - 1, 1, 2) if inside else 0], 16, UiKit.INK_SOFT)), _work_gauge]))
		_geode_box.add_child(UiKit.row(8, [UiKit.grow(UiKit.text("Sağlamlık", 16, UiKit.INK_SOFT)), _whole_gauge]))
	if gb.can_set_aside():
		var b := UiKit.button("Kenara koy", func() -> void: gb.set_aside(), "quiet")
		b.name = "Aside"
		b.focus_mode = Control.FOCUS_NONE                  # Space belongs to the hammer
		UiHint.give(b, "Sıradaki kaya mata gelsin")
		_geode_box.add_child(UiKit.seam())
		_geode_box.add_child(UiKit.row(7, [UiKit.key(KeyMap.name_of("put_aside"), 15), b, UiKit.gap()]))
	geode.reset_size()


## The humming stone and the fork: how near the note is, how many were found.
func _add_tuning() -> void:
	if room.tools.held != "fork":
		_geode_box.add_child(UiKit.row(7, [UiKit.key(ToolData.number("fork"), 15), UiKit.text("Rezonans çatalı", 17, UiKit.INK)]))
		return
	_work_gauge = UiKit.gauge(_work_done(), 118, 0.0, UiKit.PURPLE)
	_geode_box.add_child(UiKit.row(8, [UiKit.grow(UiKit.text("Ses", 16, UiKit.INK_SOFT)), _work_gauge]))
	_geode_box.add_child(UiKit.row(8, [UiKit.grow(UiKit.text("Tutan ses", 16, UiKit.INK_SOFT)), UiKit.text("%d / %d" % [room.tools.notes, BenchTools.NOTES], 17, UiKit.INK, UiKit.STRONG)]))


## Split, dig out, clean: where the work stands (3 = all of it is done).
func _steps(now: int) -> Control:
	var r := UiKit.row(5)
	for i in STEPS.size():
		var on := i == now
		var done := i < now
		var box := SoftBox.card(UiKit.TINT if on else UiKit.CARD, 11.0, Vector2(9, 3), UiKit.ORANGE_FILL if on else UiKit.SEAM, 1.5)
		var l := UiKit.text(STEPS[i], 15, UiKit.ORANGE if on else (UiKit.GREEN if done else UiKit.INK_SOFT), UiKit.STRONG)
		r.add_child(UiKit.boxed(box, UiKit.row(4, [UiKit.mark("check", 13, UiKit.GREEN), l]) if done else l))
	return r


## 0 .. 1 of the step the player is at.
func _work_done() -> float:
	var gb := room.geode_bench
	if gb.shell == GeodeBench.MEMORY:
		return 0.62 * room.tools.nearness + 0.38 * room.tools.progress
	if not gb.fine.is_open():
		return gb.split.share()
	return clampf(gb.fine.freedom() / FineWork.EASY, 0.0, 1.0) if gb.fine.stage == FineWork.Stage.DIG else gb.fine.clean()


## The clean stone in the hand: how it came out and what it is worth.
func _show_finished(gb: GeodeBench) -> void:
	var stone := {"mineral": String(gb.mineral), "quality": gb.quality, "grams": int(gb.info_of(gb.active).get("grams", 100)), "clean": 1.0}
	var tone: Color = {"kusursuz": UiKit.GREEN, "temiz": UiKit.INK}.get(gb.quality, UiKit.ORANGE)
	_geode_box.add_child(UiKit.row(8, [UiKit.grow(UiKit.text(Economy.QUALITY_NAME[gb.quality], 20, tone, UiKit.STRONG)), UiKit.money(state.price_of(stone), 23)]))
	if not state.found.has(gb.mineral):
		_geode_box.add_child(_geode_tip("Bunu ilk kez buldun, tablete yazdın."))
	_geode_box.add_child(UiKit.seam())
	_geode_box.add_child(UiKit.row(7, [UiKit.key(KeyMap.name_of("interact"), 15), UiKit.text("Tepsiye koy", 17, UiKit.INK)]))
	geode.reset_size()


## Its width is set, or the slip would be measured with one word per line.
func _geode_tip(s: String) -> Label:
	var l := UiKit.para(s, 17, UiKit.INK_SOFT)
	l.custom_minimum_size.x = 204
	return l


# --- short lines and key hints ---------------------------------------------------------------

func _build_said() -> void:
	_said_label = UiKit.text("", 20, UiKit.INK, UiKit.STRONG)
	said = UiKit.boxed(UiKit.slip_box(Vector2(22, 9), 20.0), _said_label)
	said.name = "Said"
	said.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	said.grow_horizontal = Control.GROW_DIRECTION_BOTH
	said.grow_vertical = Control.GROW_DIRECTION_BEGIN
	said.offset_bottom = -138
	said.offset_top = -138
	said.visible = false
	root.add_child(said)


## One short line low in the middle of the picture.
## A line at the bottom; "" takes the last one away.
func say(s: String) -> void:
	if s == "":
		said.visible = false
		return
	_said_label.text = s
	_said_left = SAID_TIME
	said.visible = true
	said.modulate.a = 1.0
	said.reset_size()


func _build_keys() -> void:
	keys = KeySlip.new()
	root.add_child(keys)
	keys.setup(room)


## The player gave the keys new places, or wants no lines about them.
func refresh_keys() -> void:
	keys.free()
	_build_keys()
	_show_geode()
	show_mode()
	if room.player.mode == WorkshopPlayer.BENCH and not room.player.busy:
		room.player.hud.show_bench()


## Which slips belong to the current mode.
func show_mode() -> void:
	var bench: bool = room.player.mode == WorkshopPlayer.BENCH and not room.player.is_transitioning()
	strip.visible = bench and _strip_ids.size() > 1
	geode.visible = bench and _geode_box.get_child_count() > 0
	keys.visible = KeySlip.wanted() and not room.player.busy
	room.player.hud.set_told(KeySlip.wanted())
	if keys.visible and not room.player.is_transitioning():
		keys.follow()


## Hides everything (visits, the drone, menus) or brings it back.
func set_shown(on: bool) -> void:
	visible = on


func _process(delta: float) -> void:
	if state == null:
		return
	if absf(_money_shown - state.money) > 0.5:
		var step := maxf(absf(state.money - _money_shown) * 5.0, 12.0) * delta
		_money_shown = move_toward(_money_shown, state.money, step)
		_show_money()
	elif _money_shown != state.money:
		_money_shown = state.money
		_show_money()
	if _said_left > 0.0:
		_said_left -= delta
		if _said_left <= 0.0:
			said.visible = false
		elif _said_left < 0.4:
			said.modulate.a = _said_left / 0.4
	if _work_gauge != null and geode.visible:
		UiKit.set_gauge(_work_gauge, _work_done())
		if _whole_gauge != null:                    # a humming stone has none
			UiKit.set_gauge(_whole_gauge, room.geode_bench.integrity / 100.0)
	_slow -= delta
	if _slow <= 0.0:
		_slow = SLOW
		_refresh_slow()


func _refresh_slow() -> void:
	if keys.visible and not room.player.is_transitioning():
		keys.follow()
	_clock.text = UiKit.clock_text(state.play_time)
	UiKit.set_gauge(_energy, state.energy)
	UiKit.set_gauge(_air, state.air)
	var s := StoryData.current(state)
	if not s.is_empty() and s["id"] == _goal_id:
		var pr := StoryData.progress_text(s, state)
		var l := _goal_box.get_child(0).get_child(1) as Label if _goal_box.get_child_count() > 0 else null
		if l != null and l.text != pr:
			l.text = pr
