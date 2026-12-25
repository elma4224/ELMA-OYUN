class_name GameRoot
extends Node
## The whole game: the cover menu over the live hangar, starting and opening
## playthroughs, the station's clock, which page a hook opens, and saving. The
## rules live in GameState, the places in WorkshopRoom, the pages in scripts/ui.

signal started

const AUTOSAVE_EVERY := 120.0
const SAVE_GAP := 8.0                  # never two automatic saves closer than this
## The cover's camera drifts slowly between these: position, look-at.
const MENU_VIEWS := [
	[Vector3(-0.25, 1.72, 5.15), Vector3(-0.35, 1.38, -1.2)],
	[Vector3(0.15, 1.50, 4.55), Vector3(-0.15, 1.42, -2.2)],
]
const MENU_DRIFT := 46.0               # seconds there and back
const DRIVER_WORKS := 4.0              # the cover stood this long: the way of drawing works here

var state: GameState
var room: WorkshopRoom
var hud: GameHud
var layer: CanvasLayer                 # the pages
var stack: Array[UiScreen] = []
var in_menu := true
var music: MusicBox
var scope: TelescopeView
var dressing: DressingStage            # the figure behind the cover
var film: OpeningFilm                  # while it plays, before the first minute of a new game
var _curtain: ColorRect
var _watch := FrameWatch.new()
var _watching := false                 # a real graphics card, not a test or a picture in software
var _pace := -1                        # pictures a second asked for at the moment
var _menu_time := 0.0
var _since_save := 0.0
var _save_soon := false
var _dim := 1.0
var _tablet_page := "log"              # the page the tablet showed last
var _tablet_soon := ""                 # asked for in the middle of a jump


func _ready() -> void:
	randomize()
	KeyMap.apply()
	GameSettings.load_file()
	if OS.has_feature("template"):
		GameSettings.try_driver()
	GameSettings.apply()
	get_window().size_changed.connect(_on_resized)
	_watching = DisplayServer.get_name() != "headless" and RenderingServer.get_video_adapter_type() != RenderingDevice.DEVICE_TYPE_CPU
	layer = CanvasLayer.new()
	layer.name = "Pages"
	layer.layer = 10
	add_child(layer)
	var top := CanvasLayer.new()
	top.name = "CurtainLayer"
	top.layer = 20
	add_child(top)
	_curtain = ColorRect.new()
	_curtain.name = "Curtain"
	_curtain.color = Color("26344a")
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_curtain)
	music = MusicBox.new()
	add_child(music)
	open_menu()


## A new playthrough: three rocks already wait in the bin.
static func fresh(seed_value := 0, look := {}, player_name := "") -> GameState:
	var s := GameState.new(seed_value)
	s.look = CharacterData.look(String(look.get("who", "")), String(look.get("suit", "")))
	s.player_name = CharacterData.clean_name(player_name)
	for g: Dictionary in [{"shell": "standart_gri", "dusty": false, "grams": 104, "memory": ""}, {"shell": "kumtasi_kehribar", "dusty": false, "grams": 92, "memory": ""},
			{"shell": "standart_gri", "dusty": false, "grams": 126, "memory": ""}]:
		s.bin.append(g)
	s.tutor = 0
	return s


# --- the world ----------------------------------------------------------------------------

func _load_room(s: GameState) -> void:
	if hud != null:
		hud.queue_free()
		hud = null
	if room != null:
		remove_child(room)
		room.queue_free()
	state = s
	film = null
	room = WorkshopRoom.new()
	room.name = "Room"
	room.state = s
	add_child(room)
	move_child(room, 0)
	GameSettings.apply_room(room)
	_watch.restart()
	_dim = 1.0 if s.energy >= GameState.LOW else 0.0
	room.light.set_power(_dim)


func open_menu() -> void:
	_curtain.color.a = 1.0
	_close_all()
	in_menu = true
	var slot := SaveStore.latest()
	var s := SaveStore.load_state(slot) if slot != "" else null
	_load_room(s if s != null else GameRoot.fresh(7))
	room.player.set_busy(true)
	room.player.hud.visible = false
	dressing = DressingStage.new()
	room.add_child(dressing)
	dressing.setup(room)
	_menu_time = 0.0
	_menu_camera(0.0)
	_push(_menu_page())
	_raise_curtain()


func _menu_page() -> MainMenu:
	var m := MainMenu.new()
	m.setup(SaveStore.latest() != "")
	m.chosen.connect(_on_menu)
	return m


## `with_film`: a new playthrough begins with how it all came about.
func start(s: GameState, with_film := false) -> void:
	if with_film:
		SaveStore.make_room()          # a new game: the one before it stays in the list
	_curtain.color.a = 1.0
	_close_all()
	in_menu = false
	_load_room(s)
	var p := room.player
	p.hud.visible = true
	p.on_escape = open_pause
	room.flight.on_escape = open_pause
	room.flight.on_map = open_map
	p.player_interacted.connect(_on_used)
	p.view_changed.connect(func(on: bool) -> void:
		GameSettings.set_value("third", on)
		GameSettings.save_file())
	room.flight.closed.connect(func() -> void:
		hud.set_shown(true)
		hud.show_mode()
		_save_soon = true)
	room.work.closed.connect(func() -> void:
		hud.set_shown(true)
		hud.show_mode()
		_save_soon = true)
	room.hold.opened.connect(func() -> void: hud.set_shown(false))
	room.hold.closed.connect(func() -> void:
		hud.set_shown(true)
		hud.show_mode())
	room.tablet.closed.connect(func() -> void:
		if stack.is_empty() and not in_menu:
			_go_on())
	scope = TelescopeView.new()
	room.add_child(scope)
	scope.setup(room)
	scope.closed.connect(func() -> void:
		hud.set_shown(true)
		hud.show_mode())
	s.room_added.connect(_on_room_added)
	room.visit.finished.connect(_on_visit_over)
	room.visit.ending_reached.connect(_on_ending)
	room.film.finished.connect(_on_outside_over)
	s.story_changed.connect(_show_door_hint)
	s.visitor_waiting.connect(_on_waiting)
	_new_hud()
	_connect_state()
	p.enter_mode(WorkshopPlayer.WALK)
	if with_film:
		_play_film()
	else:
		_raise_curtain()
		_begin()


func _new_hud() -> void:
	hud = GameHud.new()
	add_child(hud)
	hud.setup(state, room)


## From here on the station's clock runs.
func _begin() -> void:
	_since_save = 0.0
	state.check_story()
	_on_waiting(state.caller != "", false)
	started.emit()


func _play_film() -> void:
	hud.set_shown(false)
	film = OpeningFilm.new()
	room.add_child(film)
	film.setup(room)
	film.struck.connect(music.hush)
	film.finished.connect(_on_film_over)
	film.begin()
	_curtain.color.a = 0.0             # the film brings its own dark


func _on_film_over(skipped: bool) -> void:
	film.queue_free()
	film = null
	_watch.restart()
	room.player.set_busy(false)
	hud.set_shown(true)
	hud.show_mode()
	if skipped:
		_curtain.color.a = 1.0
		_raise_curtain()
	_begin()


func _raise_curtain() -> void:
	if DisplayServer.get_name() == "headless":
		_curtain.color.a = 0.0
		return
	var t := create_tween()
	t.tween_interval(0.12)
	t.tween_property(_curtain, "color:a", 0.0, 0.6).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)


func _menu_camera(delta: float) -> void:
	dressing.step(minf(delta, 0.05))
	if dressing.on:
		return
	_menu_time += delta
	var k := 0.5 - 0.5 * cos(TAU * _menu_time / MENU_DRIFT)
	var a: Array = MENU_VIEWS[0]
	var b: Array = MENU_VIEWS[1]
	var at: Vector3 = (a[0] as Vector3).lerp(b[0], k)
	var to: Vector3 = (a[1] as Vector3).lerp(b[1], k)
	room.camera.transform = Transform3D(Basis.looking_at(to - at, Vector3.UP), at)
	room.camera.fov = 58.0


# --- time ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if room == null:
		return
	if _watching:
		_keep_pace()
		if film == null:
			_watch_picture()
	music.set_mood(_mood())
	if film != null:
		return
	if in_menu:
		if _menu_time < DRIVER_WORKS and _menu_time + delta >= DRIVER_WORKS and OS.has_feature("template"):
			GameSettings.keep_driver()
		_menu_camera(delta)
		return
	if room.film.playing:
		return
	if _tablet_soon != "" and room.player.leap == "":
		var page := _tablet_soon
		_tablet_soon = ""
		if stack.is_empty() and not room.player.busy:
			open_tablet(page)
	if stack.is_empty():
		state.tick(delta)
		_since_save += delta
		if _since_save >= AUTOSAVE_EVERY or (_save_soon and _since_save >= SAVE_GAP):
			autosave()
	var want := 1.0 if state.energy >= GameState.LOW else state.energy / GameState.LOW
	if not is_equal_approx(want, _dim):
		_dim = move_toward(_dim, want, delta * 0.6)
		room.light.set_power(_dim)


## How many pictures a second are worth drawing right now.
func _wanted_pace() -> int:
	var most := int(GameSettings.get_value("fps"))
	var rest := not get_window().has_focus() or not stack.is_empty() and stack[-1] is PauseScreen
	return most if not rest else GameSettings.REST_FPS


func _keep_pace() -> void:
	var want := _wanted_pace()
	if want == _pace:
		return
	_pace = want
	var screen := DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	Engine.max_fps = GameSettings.pace(want, screen)
	_watch.refresh = Engine.max_fps if Engine.max_fps > 0 else 60.0
	_watch.restart()


## A slow computer gets a lighter picture by itself, a step at a time.
func _watch_picture() -> void:
	if not get_window().has_focus():
		_watch.restart()
		return
	if _watch.frame(Time.get_ticks_usec() / 1000000.0):
		ease_picture()


func ease_picture() -> void:
	if not GameSettings.ease_picture():
		_watching = false              # nothing left to give
		return
	GameSettings.apply_picture()
	GameSettings.apply_room(room)
	if hud != null:
		hud.note("Bilgisayar zorlandı, grafik bir kademe düştü. Ayarlar'dan değiştirebilirsin.", "gear")


## Which music fits what is going on.
func _mood() -> String:
	if in_menu:
		return "menu"
	if film != null:
		return film.mood()
	if room.film.playing:
		return room.film.mood()
	if room.visit.is_open():
		return "gate" if room.visit.visit.get("id", "") == "kapi" else "visit"
	if room.flight.is_open() or scope != null and is_instance_valid(scope) and scope.open:
		return "window"
	return "bench" if room.player.mode == WorkshopPlayer.BENCH else "walk"


func autosave() -> void:
	_since_save = 0.0
	_save_soon = false
	if state.ending != "git" and not room.visit.is_open():
		SaveStore.write("auto", state)


func _connect_state() -> void:
	var soon := func(_a: Variant = null, _b: Variant = null) -> void: _save_soon = true
	state.tool_added.connect(soon)
	state.research_done.connect(soon)
	state.room_added.connect(soon)
	state.order_done.connect(soon)
	state.story_changed.connect(soon)
	state.memory_changed.connect(func(_id: String, status: String) -> void:
		if status == "open":
			music.figure("ani"))
	state.research_done.connect(func(_id: String) -> void: music.figure("bulgu"))
	state.order_done.connect(func(_o: Dictionary, _on_time: bool) -> void: music.figure("teslim"))


# --- pages ---------------------------------------------------------------------------------

## Lays a page over the game (or over the page below it).
func _push(s: UiScreen) -> void:
	if not stack.is_empty():
		stack[-1].visible = false
	stack.append(s)
	layer.add_child(s)
	s.closed.connect(func() -> void: _pop(s))


func _pop(s: UiScreen) -> void:
	stack.erase(s)
	s.queue_free()
	if not stack.is_empty():
		stack[-1].visible = true
		return
	if not in_menu and room.flight.is_open():
		room.flight.set_still(false)
	elif not in_menu and not room.visit.is_open():
		room.tablet.put_away()
		if not room.tablet.open and room.player.busy:
			_go_on()


## The last page is shut: the player has the game again.
func _go_on() -> void:
	room.player.set_busy(false)
	hud.set_shown(true)
	hud.show_mode()


func _close_all() -> void:
	for s in stack:
		s.queue_free()
	stack.clear()


## Opens a page while playing: the player waits, the slips make room.
func show_page(s: UiScreen) -> void:
	room.player.set_busy(true)
	hud.set_shown(false)
	_push(s)


func open_pause() -> void:
	room.flight.set_still(true)
	show_page(_pause_page())


## The pilot's map: the flight waits under it.
func open_map() -> void:
	room.flight.set_still(true)
	var m := FlightMap.new()
	m.setup(room.flight)
	show_page(m)


func _pause_page() -> PauseScreen:
	var p := PauseScreen.new()
	p.setup(state)
	p.chosen.connect(_on_pause)
	return p


## The tablet with this page, "" for the one it showed last.
func open_tablet(first := "") -> void:
	var t := TabletScreen.new()
	t.turned.connect(func(id: String) -> void: _tablet_page = id)
	t.lesson_wanted.connect(func() -> void:
		hud.tutor.restart()
		t.close())
	t.setup(state, first if first != "" else _tablet_page, room.tablet)
	show_page(t)


## Its keys while playing. In the middle of a jump it comes once the boots are down.
func _wants_tablet(event: InputEvent) -> bool:
	if in_menu or not stack.is_empty() or room == null or film != null or room.film.playing or room.player.is_transitioning() or room.player.busy and not room.tablet.leaving:
		return false
	var id := TabletScreen.page_of(event)
	if id == "" and not event.is_action_pressed("tablet"):
		return false
	if room.player.leap != "":
		_tablet_soon = id if id != "" else _tablet_page
	else:
		open_tablet(id)
	return true


func _open_settings() -> void:
	var s := SettingsScreen.new()
	s.setup()
	s.changed.connect(func(key: String) -> void:
		GameSettings.apply(room)
		_pace = -1
		if key == "text":
			_new_text_size()
		if hud != null and key in ["keys", "key_help"]:
			hud.refresh_keys()
			room.flight.renew_hud())
	_push(s)


## Every line carries its own size, so what is already built is built again: the
## pages under the settings and the marks over the picture.
func _new_text_size() -> void:
	for i in stack.size() - 1:
		var old := stack[i]
		var page: UiScreen = null
		if old is PauseScreen:
			page = _pause_page()
		elif old is MainMenu:
			page = _menu_page()
		else:
			continue
		page.visible = false
		layer.add_child(page)
		layer.move_child(page, old.get_index())
		page.closed.connect(func() -> void: _pop(page))
		stack[i] = page
		old.queue_free()
	if in_menu or hud == null:
		return
	var before := hud.tutor.whereabouts()
	hud.free()
	_new_hud()
	hud.tutor.go_on(before)
	hud.set_shown(false)
	room.player.hud.refresh_size()
	room.flight.renew_hud()


func _open_saves(writing: bool) -> void:
	var s := SavesScreen.new()
	s.setup(writing)
	_wire_saves(s, writing)
	_push(s)


func _wire_saves(s: SavesScreen, writing: bool) -> void:
	s.picked.connect(func(slot: String) -> void:
		if writing:
			if SaveStore.write(slot, state):
				UiSounds.play("stamp")
				s.refresh()
		else:
			var loaded := SaveStore.load_state(slot)
			if loaded != null:
				start(loaded))


func _on_menu(what: String) -> void:
	match what:
		"continue":
			var s := SaveStore.load_state(SaveStore.latest())
			if s != null:
				start(s)
		"new":
			if SaveStore.read("auto").is_empty():
				_choose_player()
				return
			var q := NewGameScreen.new()
			q.setup()
			q.agreed.connect(func() -> void:
				_pop(q)
				_choose_player())
			_push(q)
		"saves":
			_open_saves(false)
		"settings":
			_open_settings()
		"quit":
			get_tree().quit()


## A new game begins with who plays it.
func _choose_player() -> void:
	var c := CharacterScreen.new()
	c.setup(state.look)
	c.changed.connect(dressing.wear)
	c.turned.connect(dressing.turn)
	c.visor.connect(func(on: bool) -> void:
		dressing.body.shut_visor(on)
		UiSounds.play("visor" if on else "visor_open"))
	c.close_up.connect(dressing.look_close)
	c.closed.connect(func() -> void:
		dressing.wear(state.look)
		dressing.end())
	c.chosen.connect(func(look: Dictionary, typed: String) -> void: start(GameRoot.fresh(0, look, typed), true))
	_push(c)
	dressing.begin(room.camera.transform, room.camera.fov)


func _on_pause(what: String) -> void:
	match what:
		"resume":
			stack[-1].close()
		"tutor":
			if state.tutor >= 0:
				state.tutor = -1
			else:
				hud.tutor.restart()
			stack[-1].close()
		"save":
			_open_saves(true)
		"settings":
			_open_settings()
		"menu":
			autosave()
			open_menu()
		"quit":
			autosave()
			get_tree().quit()


func _on_resized() -> void:
	GameSettings.apply_picture()


func _toggle_screen() -> void:
	GameSettings.set_value("fullscreen", not GameSettings.get_value("fullscreen"))
	GameSettings.save_file()
	GameSettings.apply_window()
	if not stack.is_empty() and stack[-1] is SettingsScreen:
		(stack[-1] as SettingsScreen).refresh()


## F11 (or Alt+Enter) works everywhere, over any page.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_F11 or event.physical_keycode == KEY_ENTER and event.alt_pressed):
		get_viewport().set_input_as_handled()
		_toggle_screen()
	elif event is InputEventKey and _wants_tablet(event):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state != null and not in_menu:
		autosave()


# --- hooks ----------------------------------------------------------------------------------

## What E does at each thing in the station.
func _on_used(id: String) -> void:
	if id.begins_with("gift:"):
		var gift := id.trim_prefix("gift:")
		var tone := room.guests.touch(gift)
		if tone != "":
			UiSounds.play(tone)
			hud.note(GiftData.info(gift)["text"], "door")
		return
	state.flags["yer_" + id] = true                 # the pin need not show the way there again
	match id:
		"trade_kiosk":
			var t := TerminalScreen.new()
			t.setup(state, "sell" if state.orders.is_empty() else "orders")
			show_page(t)
		"research_desk":
			var r := ResearchScreen.new()
			r.setup(state)
			show_page(r)
		"station_plan":
			var p := PlanScreen.new()
			p.setup(state)
			show_page(p)
		"storage_crates", "machine_stand", "stone_rack", "stone_stack":
			var s := StoresScreen.new()
			var first := "tray"
			if id.begins_with("stone_") and state.in_place("tray").is_empty():
				first = "shelf" if id == "stone_rack" else "stack"
			s.setup(state, first)
			show_page(s)
		"order_desk", "guest_crate":
			var o := TerminalScreen.new()
			o.setup(state, "orders" if id == "order_desk" else "list")
			show_page(o)
		"save_desk":
			var w := SavesScreen.new()
			w.setup(true)
			_wire_saves(w, true)
			show_page(w)
		"tea_rack":
			hud.note(_tea_text(), "air")
		"crystal_reader":
			_read_crystal()
		"drift_map":
			var d := DriftScreen.new()
			d.setup(state)
			show_page(d)
		"telescope":
			hud.set_shown(false)
			scope.enter()
		"geode_crate":
			var b := BinScreen.new()
			b.setup(state)
			show_page(b)
		"drone_desk":
			var why := room.flight.refusal()
			if why != "":
				UiSounds.play("deny")
				hud.note(why, "rock" if state.bin_room() <= 0 else "bolt")
			else:
				hud.set_shown(false)
				room.flight.enter()
		"drone_stand", "drone_stand_1", "drone_stand_2":
			_stand_work(0 if id == "drone_stand" else int(id.right(1)))
		"laser":
			hud.note(_laser_text(), "bolt")
		"power_unit":
			var u := PowerScreen.new()
			u.setup(state)
			show_page(u)
		"air_filter":
			if state.clean_air():
				UiSounds.play("filter")
				room.life.shake_filter()
				hud.note("Süzgeç temizlendi, hava açıldı.", "air")
			else:
				hud.note("Süzgeç temiz.", "air")
		"airlock_door":
			var v := state.waiting()
			if _goes_out():
				_play_outside("ayak")
			elif v.is_empty():
				hud.note("Dışarıda kimse yok.", "door")
			elif v["kind"] == "story" and FilmData.has(v["id"]):
				_play_outside(v["id"])
			else:
				_let_in(v)


## The story sends the player out to the ship's foot.
func _goes_out() -> bool:
	return state.caller == "" and StoryData.current(state).get("id", "") == "ayak"


## A film of what happens before the door (GuestFilm).
func _play_outside(id: String) -> void:
	room.life.calling = false
	hud.set_shown(false)
	UiSounds.play("door")
	room.film.begin(id)


## It is over: the loose bolt is tight, or the guest from the film comes in.
func _on_outside_over(id: String, _skipped: bool) -> void:
	_curtain.color.a = 1.0
	_raise_curtain()
	_watch.restart()
	if id == "ayak":
		hud.set_shown(true)
		hud.show_mode()
		state.saw_somebody()
		_save_soon = true
	else:
		_let_in(state.waiting())


func _let_in(v: Dictionary) -> void:
	room.life.calling = false
	if v.is_empty():
		hud.set_shown(true)
		hud.show_mode()
		return
	room.visit.begin(v)
	hud.set_shown(false)


## A new room has docked: say where its door is.
func _on_room_added(id: String, cell: Vector2i) -> void:
	hud.note("%s kenetlendi. %s" % [RoomData.info(id)["name"], RoomData.way_to(cell)], "door")


## The reader in the laboratory opens the next quiet memory.
func _read_crystal() -> void:
	if room.rooms.waiting_crystal() == "":
		hud.note("Okuyucuda taş yok. Uğuldayan bir taş açınca kristali buraya gelir.", "bolt")
		return
	if not room.rooms.read(_on_memory_read):
		return
	UiSounds.play("charge", 0.8)


func _on_memory_read(id: String) -> void:
	if not state.open_memory(id) or not stack.is_empty() or room.player.busy:
		return
	var m := MemoryScreen.new()
	m.setup(state, id)
	show_page(m)


func _tea_text() -> String:
	if state.tea <= 0:
		return "Yapraklar kuruyor. İlk demlik %s sonra hazır." % UiKit.time_text(state.tea_wait)
	return "Rafta %d demlik çay var. Gelen misafire demlenir." % state.tea


## The repair stand of drone `i`: the hand book opens.
func _stand_work(i: int) -> void:
	if room.work.begin(i):
		hud.set_shown(false)
	elif i >= state.drones.size():
		hud.note("Üçüncü dronun yeri. %s" % ("Kutusu terminalde satılıyor." if state.sells_kit() else "Önce araştırma masasında açılması gerek."), "lock")


## Somebody knocks: the beacon breathes, the door's own line changes.
func _on_waiting(on: bool, tell := true) -> void:
	room.life.calling = on
	_show_door_hint()
	if on and tell:
		UiSounds.play("knock")
		hud.note("Hava kilidi: biri bekliyor.", "door")


func _show_door_hint() -> void:
	room.player.hints["airlock_door"] = "Dışarı çık" if _goes_out() else ("Kapıyı aç" if state.caller != "" else WorkshopPlayer.HINTS["airlock_door"])


func _on_visit_over(v: Dictionary) -> void:
	state.visit_over(v)
	hud.set_shown(true)
	hud.show_mode()
	_save_soon = true


func _on_ending() -> void:
	var e := EndingScreen.new()
	e.setup(state)
	e.decided.connect(_on_decided)
	e.closed.connect(func() -> void: _on_ending_read(e.how))
	_push(e)


## Stay or go. Going ends this playthrough with its pictures, staying goes on
## in the same station.
func _on_decided(how: String) -> void:
	state.finish(how)
	if how == "kal":
		SaveStore.write("auto", state)


func _on_ending_read(how: String) -> void:
	if how == "kal":
		room.visit.after_ending()
	else:
		open_menu()


func _laser_text() -> String:
	if state.tray_free() <= 0:
		return "Tepsi dolu. Lazer bekliyor."
	if state.bin.is_empty():
		return "Kutuda kaya yok. Lazer bekliyor."
	return "Sıradaki taş %d saniyeye çıkar." % maxi(1, ceili(state.laser_wait / state.machine_speed()))
