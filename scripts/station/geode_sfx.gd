class_name GeodeSfx
extends Node
## Sounds of the cracking: a clear bright "çıt" for a blow on the sweet spot, a
## dull low "tuk" on the plain shell, a very quiet probing "tık", a split for
## the opening, and a calm "tın" chime that gets higher and richer with rarity.
## They come from assets/audio/bench (built by tools/music/sfx.py from
## recordings, several takes each); if a file is missing, a simple synthesised
## one takes its place. Turn off with `enabled = false`; silent and safe when
## headless or outside the scene tree.

const RATE := 22050

## Chime notes per rarity tier: [frequency Hz, start delay s].
const CHIMES := {
	"common": [[523.25, 0.0]],
	"uncommon": [[659.25, 0.0], [987.77, 0.09]],
	"rare": [[783.99, 0.0], [1174.66, 0.1], [1567.98, 0.2]],
	"very_rare": [[880.0, 0.0], [1108.73, 0.09], [1318.51, 0.18], [1760.0, 0.28]],
}

const DIR := "res://assets/audio/bench/"

var enabled := true
var volume_db := -9.0
var _players: Array[AudioStreamPlayer] = []
var _next := 0

static var _cache := {}


func _ready() -> void:
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = volume_db
		p.bus = &"Efekt" if AudioServer.get_bus_index(&"Efekt") >= 0 else &"Master"
		add_child(p)
		_players.append(p)


## A blow: bright and a little higher as the crack grows (sweet spot), or dull.
func play_strike(sweet: bool, progress := 0.5) -> void:
	if sweet:
		_play(take("strike_sweet", sweet_stream), randf_range(0.97, 1.03) * (1.0 + 0.08 * progress))
	else:
		_play(take("strike_dull", miss_stream), randf_range(0.95, 1.02))


## Very quiet probing tick while the cursor feels for a hidden sweet spot.
func play_probe() -> void:
	_play(take("probe", probe_stream), randf_range(0.97, 1.05), -12.0)


func play_split() -> void:
	_play(take("split", split_stream))


func play_chime(tier: String) -> void:
	var path := DIR + "chime_%s.ogg" % tier
	_play(load(path) if ResourceLoader.exists(path) else chime_stream(tier), 1.0, 2.0)


static var _last_take := {}
static var _takes := {}                  # sound -> its recordings, read once


## One of the recorded takes of a sound, never the same one twice running.
static func take(n: String, instead: Callable) -> AudioStream:
	if not _takes.has(n):
		var found: Array[AudioStream] = []
		if ResourceLoader.exists(DIR + n + ".ogg"):
			found.append(load(DIR + n + ".ogg"))
		while ResourceLoader.exists(DIR + "%s_%d.ogg" % [n, found.size() + 1]):
			found.append(load(DIR + "%s_%d.ogg" % [n, found.size() + 1]))
		_takes[n] = found
	var list: Array[AudioStream] = _takes[n]
	if list.is_empty():
		return instead.call()
	var i: int = randi() % list.size()
	if list.size() > 1 and i == int(_last_take.get(n, -1)):
		i = (i + 1) % list.size()
	_last_take[n] = i
	return list[i]


func _play(stream: AudioStream, pitch := 1.0, volume_offset := 0.0) -> void:
	if not enabled or not is_inside_tree() or _players.is_empty():
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = volume_db + volume_offset
	p.play()


# --- synthesis ----------------------------------------------------------------

static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.0001
	for v in samples:
		peak = maxf(peak, absf(v))
	var gain := 0.7 / peak
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


## Sweet spot "çıt": a firm knock with a clear, quickly fading high ring.
static func sweet_stream() -> AudioStreamWAV:
	if _cache.has("sweet"):
		return _cache["sweet"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var n := int(RATE * 0.32)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lp += 0.3 * (x - lp)
		var body := lp * exp(-t * 50.0) * 0.8
		var click := (x - lp) * exp(-t * 170.0) * 0.45
		var low := sin(TAU * 175.0 * t) * exp(-t * 30.0) * 0.5
		var ring := (sin(TAU * 1880.0 * t) + 0.45 * sin(TAU * 2870.0 * t)) * exp(-t * 16.0) * 0.32
		out[i] = body + click + low + ring
	_cache["sweet"] = _wav(out)
	return _cache["sweet"]


## Plain-shell "tuk": short, muffled and low, no ring.
static func miss_stream() -> AudioStreamWAV:
	if _cache.has("miss"):
		return _cache["miss"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	var n := int(RATE * 0.15)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += 0.08 * (rng.randf_range(-1.0, 1.0) - lp)
		lp2 += 0.2 * (lp - lp2)
		var low := sin(TAU * 92.0 * t) * exp(-t * 38.0)
		out[i] = lp2 * exp(-t * 55.0) * 2.2 + low * 0.8
	_cache["miss"] = _wav(out)
	return _cache["miss"]


## Probing "tık": a tiny soft tap.
static func probe_stream() -> AudioStreamWAV:
	if _cache.has("probe"):
		return _cache["probe"]
	var n := int(RATE * 0.06)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(TAU * 2300.0 * t) * minf(t / 0.002, 1.0) * exp(-t * 90.0)
	_cache["probe"] = _wav(out)
	return _cache["probe"]


## Soft split: a longer, gentle crumble with a low falling tone.
static func split_stream() -> AudioStreamWAV:
	if _cache.has("split"):
		return _cache["split"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := int(RATE * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += 0.12 * (rng.randf_range(-1.0, 1.0) - lp)
		var env := minf(t / 0.012, 1.0) * exp(-t * 7.5)
		phase += TAU * lerpf(130.0, 78.0, t / 0.5) / RATE
		out[i] = lp * env * 1.4 + sin(phase) * exp(-t * 9.0) * 0.45
	_cache["split"] = _wav(out)
	return _cache["split"]


## Calm bell-like "tın": soft partials with long decay; rarer = more notes, higher.
static func chime_stream(tier: String) -> AudioStreamWAV:
	var key := "chime_%s" % tier
	if _cache.has(key):
		return _cache[key]
	var notes: Array = CHIMES.get(tier, CHIMES["common"])
	var length := 1.3 + 0.15 * notes.size()
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	var partials := [[1.0, 1.0], [2.0, 0.28], [3.01, 0.1], [4.2, 0.04 * notes.size()]]
	for note in notes:
		var f: float = note[0]
		var start := int(float(note[1]) * RATE)
		for i in range(start, n):
			var t := float(i - start) / RATE
			var env := minf(t / 0.006, 1.0) * exp(-t * 2.6)
			var v := 0.0
			for p in partials:
				v += sin(TAU * f * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[0]) * 0.8)
			out[i] += v * env
	_cache[key] = _wav(out)
	return _cache[key]
