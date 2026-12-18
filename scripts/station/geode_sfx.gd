class_name GeodeSfx
extends Node
## Placeholder sounds synthesised in code (no audio files): a dull stone "tık"
## for hits, a soft split for the opening, and a calm "tın" chime that gets
## higher and richer with rarity. Samples are generated once into AudioStreamWAV
## buffers. Turn off with `enabled = false`; silent and safe when headless or
## outside the scene tree.

const RATE := 22050

## Chime notes per rarity tier: [frequency Hz, start delay s].
const CHIMES := {
	"common": [[523.25, 0.0]],
	"uncommon": [[659.25, 0.0], [987.77, 0.09]],
	"rare": [[783.99, 0.0], [1174.66, 0.1], [1567.98, 0.2]],
	"very_rare": [[880.0, 0.0], [1108.73, 0.09], [1318.51, 0.18], [1760.0, 0.28]],
}

var enabled := true
var volume_db := -9.0
var _players: Array[AudioStreamPlayer] = []
var _next := 0

static var _cache := {}


func _ready() -> void:
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = volume_db
		add_child(p)
		_players.append(p)


func play_hit(stage: int) -> void:
	_play(hit_stream(stage), randf_range(0.96, 1.04))


func play_split() -> void:
	_play(split_stream())


func play_chime(tier: String) -> void:
	_play(chime_stream(tier))


func _play(stream: AudioStream, pitch := 1.0) -> void:
	if not enabled or not is_inside_tree() or _players.is_empty():
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = pitch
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


## Short dull stone knock: low-passed noise burst, a small click and a thump.
static func hit_stream(stage: int) -> AudioStreamWAV:
	var key := "hit%d" % stage
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + stage
	var n := int(RATE * 0.2)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var thump := 140.0 + stage * 22.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		lp += 0.3 * (x - lp)
		var body := lp * exp(-t * 45.0)
		var click := (x - lp) * exp(-t * 160.0) * 0.35
		var low := sin(TAU * thump * t) * exp(-t * 28.0) * 0.7
		out[i] = body + click + low
	_cache[key] = _wav(out)
	return _cache[key]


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
