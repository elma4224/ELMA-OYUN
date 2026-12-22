class_name UiSounds
extends RefCounted
## Paper, stamp and key sounds of the menus (assets/audio/ui). They play on the
## "Efekt" bus from a small pool that hangs under the window.

const DIR := "res://assets/audio/ui/"
const VOICES := 5
const LEVEL := {"hover": -20.0, "press": -9.0, "open": -7.0, "close": -9.0, "page": -8.0, "stamp": -5.0, "coin": -7.0, "deny": -11.0, "write": -10.0, "visor": -7.0, "visor_open": -9.0,
	"lift": -8.0, "scan": -7.0, "found": -15.0, "claws": -12.0, "grab": -7.0, "cage": -7.0, "bump": -6.0, "low_cell": -8.0, "fault": -6.0,
	"latch": -9.0, "slide": -9.0, "screw": -12.0, "lid": -9.0, "plug": -8.0, "bristle": -12.0, "wipe": -12.0, "oil": -10.0, "pebble": -8.0, "servo": -12.0, "keys": -10.0, "mended": -7.0}

static func path_of(n: String) -> String:
	return DIR + n + ".ogg"


static var _pool: Array[AudioStreamPlayer] = []
static var _last_hover := 0


static func play(n: String, pitch := 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if n == "hover":                                # a fast mouse must not rattle
		var now := Time.get_ticks_msec()
		if now - _last_hover < 70:
			return
		_last_hover = now
	var path := path_of(n)
	if not ResourceLoader.exists(path):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if _pool.is_empty() or not is_instance_valid(_pool[0]):
		_pool.clear()
		for i in VOICES:
			var p := AudioStreamPlayer.new()
			p.name = "UiVoice%d" % i
			p.process_mode = Node.PROCESS_MODE_ALWAYS
			tree.root.add_child.call_deferred(p)
			_pool.append(p)
	for p in _pool:
		if p.is_inside_tree() and not p.playing:
			p.stream = load(path)
			p.volume_db = float(LEVEL.get(n, -8.0))
			p.pitch_scale = pitch * randf_range(0.97, 1.03)
			p.bus = &"Efekt" if AudioServer.get_bus_index(&"Efekt") >= 0 else &"Master"
			p.play()
			return
