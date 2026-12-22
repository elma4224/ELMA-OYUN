class_name GameSettings
extends RefCounted
## What the player set once and for all games: picture, sound, comfort. Kept
## in user://ayarlar.cfg; apply() puts it to work.

const FILE := "user://ayarlar.cfg"
const DEFAULTS := {
	"quality": 1, "fullscreen": false, "vsync": true,
	"volume_all": 0.9, "volume_music": 0.7, "volume_effects": 0.9, "volume_room": 0.8,
	"mouse": 1.0, "bob": true, "text": 1.0,
}
const BUSES := {"volume_music": "Muzik", "volume_effects": "Efekt", "volume_room": "Ortam"}
const MOUSE_BASE := 0.0022
const TEXT_SIZES := [1.0, 1.15, 1.3]

static var values := DEFAULTS.duplicate()
## Where the file lives (tests point it somewhere else).
static var file := FILE


static func get_value(key: String) -> Variant:
	return values[key]


static func set_value(key: String, v: Variant) -> void:
	values[key] = v


static func load_file() -> void:
	values = DEFAULTS.duplicate()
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


static func apply_text() -> void:
	UiKit.text_scale = float(values["text"])


static func apply_room(room: WorkshopRoom) -> void:
	if room == null or room.player == null:
		return
	room.light.set_quality(int(values["quality"]))
	room.player.mouse_sensitivity = MOUSE_BASE * float(values["mouse"])
	room.player.head_bob_enabled = bool(values["bob"])


static func apply(room: WorkshopRoom = null) -> void:
	apply_sound()
	apply_window()
	apply_text()
	apply_room(room)
