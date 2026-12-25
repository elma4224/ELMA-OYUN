class_name GameSettings
extends RefCounted
## What the player set once and for all games: picture, sound, comfort. Kept
## in user://ayarlar.cfg; apply() puts it to work.

const FILE := "user://ayarlar.cfg"
## Read by the engine before the first frame (project_settings_override), so
## the window opens the way the player left it.
const SCREEN_FILE := "user://ekran.cfg"
## `auto`: nobody chose the quality by hand yet, so the game may lower it on a
## slow computer. `saver`: even "Hızlı" was slow, draw fewer lines still.
const DEFAULTS := {
	"quality": 1, "auto": true, "saver": false, "fullscreen": false, "vsync": true, "fps": 60,
	"volume_all": 0.9, "volume_music": 0.7, "volume_effects": 0.9, "volume_room": 0.8,
	"mouse": 1.0, "bob": true, "third": true, "text": 1.0, "keys": {}, "key_help": true, "driver": "vulkan",
}
const DRIVER_KEY := "rendering_device/driver.windows"
const BUSES := {"volume_music": "Muzik", "volume_effects": "Efekt", "volume_room": "Ortam"}
const MOUSE_BASE := 0.0022
const TEXT_SIZES := [1.0, 1.15, 1.3]
## The 3D picture is drawn with at most this many lines and sharpened up to the
## window; the pages always have the window's own.
const LINES := [720, 1440, 4320]
const SAVER_LINES := 540
## At most so many pictures a second ("fps"; 0: as many as the screen shows).
## Without it a 165 Hz screen has the card draw 165 of them, and a laptop
## runs hot for a difference hardly anybody sees in a calm game.
const REST_FPS := 30                 # on the pause page, and while another window is in front

static var values := DEFAULTS.duplicate()
## Where the file lives (tests point it somewhere else).
static var file := FILE
static var screen_file := SCREEN_FILE


static func get_value(key: String) -> Variant:
	return values[key]


static func set_value(key: String, v: Variant) -> void:
	values[key] = v


static func load_file() -> void:
	values = DEFAULTS.duplicate()
	values["fullscreen"] = OS.has_feature("template")          # the game as people get it, not a run from the project
	var c := ConfigFile.new()
	if c.load(file) != OK:
		return
	for k: String in DEFAULTS:
		var v: Variant = c.get_value("oyun", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]):
			values[k] = v
		elif DEFAULTS[k] is float and v is int:
			values[k] = float(v)


static func save_file() -> void:
	var c := ConfigFile.new()
	for k: String in values:
		c.set_value("oyun", k, values[k])
	c.save(file)
	if file == FILE:
		_save_screen(String(values["driver"]))


static func _save_screen(driver: String) -> void:
	var w := ConfigFile.new()
	w.set_value("display", "window/size/mode.template", DisplayServer.WINDOW_MODE_FULLSCREEN if values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)
	w.set_value("rendering", DRIVER_KEY, driver)
	w.save(screen_file)


## Direct3D is only tried: until the game has run for a moment (keep_driver) the
## file says Vulkan, so a start that fails is not repeated. A start that finds
## it so goes back to Vulkan for good.
static func try_driver() -> void:
	if values["driver"] == "vulkan":
		return
	var w := ConfigFile.new()
	if w.load(screen_file) == OK and w.get_value("rendering", DRIVER_KEY, "vulkan") == "vulkan":
		values["driver"] = "vulkan"
		save_file()
		return
	_save_screen("vulkan")


static func keep_driver() -> void:
	if values["driver"] != "vulkan":
		_save_screen(String(values["driver"]))


## One step lighter for a computer that cannot keep up. Answers false when
## there is nothing left to give, or the player chose the quality by hand.
static func ease_picture() -> bool:
	var q := int(values["quality"])
	if q > 0 and values["auto"]:
		values["quality"] = q - 1
	elif q == 0 and not values["saver"]:
		values["saver"] = true
	else:
		return false
	save_file()
	return true


## The three sound groups under the master bus.
static func make_buses() -> void:
	for k: String in BUSES:
		var n: String = BUSES[k]
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, n)
			AudioServer.set_bus_send(i, &"Master")


static func apply_sound() -> void:
	make_buses()
	_level(0, float(values["volume_all"]))
	for k: String in BUSES:
		_level(AudioServer.get_bus_index(BUSES[k]), float(values[k]))


static func _level(bus: int, v: float) -> void:
	AudioServer.set_bus_mute(bus, v <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v * v, 0.0001)))


static func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
	var now := DisplayServer.window_get_mode()
	var is_full := now == DisplayServer.WINDOW_MODE_FULLSCREEN or now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if is_full != bool(values["fullscreen"]):
		DisplayServer.window_set_mode(want)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values["vsync"] else DisplayServer.VSYNC_DISABLED)


## `want` pictures a second as an even share of what the screen shows, the
## nearest one (144 Hz: 72, 165 Hz: 55): every picture then stays up equally
## long and moving things do not stutter. 0: no limit.
static func pace(want: int, refresh: float) -> int:
	if want <= 0 or refresh < 1.0:             # a screen that does not tell
		return maxi(want, 0)
	var share := 1
	for k in range(2, 17):
		if absf(log(refresh / k / want)) < absf(log(refresh / share / want)):
			share = k
	return roundi(refresh / share) if share > 1 else ceili(refresh) + 1          # the screen itself keeps time; this only holds a window nobody draws


## How many pixels the 3D picture gets.
static func apply_picture() -> void:
	var w := (Engine.get_main_loop() as SceneTree).root
	var q := int(values["quality"])
	var saver: bool = q == 0 and values["saver"]
	var k := clampf(float(SAVER_LINES if saver else LINES[q]) / maxf(w.size.y, 1.0), 0.4, 1.0)
	w.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if k < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	w.scaling_3d_scale = k
	w.fsr_sharpness = 1.2          # at the default (0.2) every wall seam turned into a row of black dots
	w.msaa_3d = Viewport.MSAA_DISABLED if saver else (Viewport.MSAA_2X if q == 0 else Viewport.MSAA_4X)
	w.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if saver else Viewport.SCREEN_SPACE_AA_DISABLED


static func apply_text() -> void:
	UiKit.text_scale = float(values["text"])


static func apply_room(room: WorkshopRoom) -> void:
	if room == null or room.player == null:
		return
	room.light.set_quality(int(values["quality"]))
	room.player.mouse_sensitivity = MOUSE_BASE * float(values["mouse"])
	room.player.head_bob_enabled = bool(values["bob"])
	room.player.set_third(bool(values["third"]), true)


static func apply(room: WorkshopRoom = null) -> void:
	apply_sound()
	apply_window()
	apply_picture()
	apply_text()
	KeyMap.apply()
	apply_room(room)
