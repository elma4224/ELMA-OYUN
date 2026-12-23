class_name ToolSfx
extends Node
## Sounds of the bench tools: a wooden click when a tool is taken, the
## listener's tick, three working loops (bristles, burner, drill) and the two
## tones of the tuning fork. Recorded ones from assets/audio/bench come first
## (see GeodeSfx.take); the tones of the fork are always synthesised, because
## they have to beat exactly.

const RATE := 22050
const LOOP_DB := {"brush": -20.0, "heat": -21.0, "drill": -19.0, "peel": -13.0, "grain": -13.0, "sheet": -13.0, "dust": -14.0,
	"airpen": -16.0, "squeak": -15.0, "teeth": -15.0, "wet": -14.0, "turn": -15.0}
const TONE_LOW := 196.0                 # Hz at the left edge of the stone
const TONE_SPAN := 1.0                  # octaves across it

static var _cache := {}

var enabled := true
var _hits: Array[AudioStreamPlayer] = []
var _next := 0
var _loops := {}
var _stone: AudioStreamPlayer
var _fork: AudioStreamPlayer
var _quiet := 0
var _asked := {}                        # loop -> frames since somebody asked for it


func _ready() -> void:
	for i in 4:
		_hits.append(_player("Hit%d" % i))
	for id in LOOP_DB:
		_loops[id] = _player("Loop_" + id)
	_stone = _player("StoneTone")
	_fork = _player("ForkTone")


func _player(node_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = &"Efekt" if AudioServer.get_bus_index(&"Efekt") >= 0 else &"Master"
	add_child(p)
	return p


func _hit(stream: AudioStream, pitch: float, db: float) -> void:
	if stream == null or not enabled or not is_inside_tree() or _hits.is_empty():
		return
	var p := _hits[_next]
	_next = (_next + 1) % _hits.size()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = db
	p.play()


func pick() -> void:
	_hit(GeodeSfx.take("wood", _wood), randf_range(0.94, 1.06), -13.0)


func tick(pitch: float) -> void:
	_hit(GeodeSfx.take("tap", _tap), pitch, -13.0)


func found() -> void:
	var path := GeodeSfx.DIR + "chime_common.ogg"
	_hit(load(path) if ResourceLoader.exists(path) else GeodeSfx.chime_stream("common"), 1.5, -14.0)


## A sound from assets/audio/bench; one of its takes when it has several.
func once(id: String, pitch := 1.0, db := -9.0) -> void:
	_hit(GeodeSfx.take(id, func() -> AudioStream: return null), pitch * randf_range(0.97, 1.03), db)


## Keeps a working loop going, `loud` 0 .. 1; it stops by itself when no longer
## called.
func loop(id: String, pitch: float, loud := 1.0) -> void:
	if not enabled or not is_inside_tree():
		return
	var p: AudioStreamPlayer = _loops[id]
	if not p.playing:
		p.stream = _loop_stream(id)
		p.play()
	p.volume_db = float(LOOP_DB[id]) + linear_to_db(clampf(loud, 0.03, 1.0))
	p.pitch_scale = pitch
	_asked[id] = 0


## Both tones at once: the nearer the fork, the slower they beat.
func sing(tone: float, target: float) -> void:
	if not enabled or not is_inside_tree():
		return
	for pair: Array in [[_stone, target, -19.0], [_fork, tone, -17.0]]:
		var p: AudioStreamPlayer = pair[0]
		if not p.playing:
			p.stream = _hum()
			p.volume_db = pair[2]
			p.play()
		p.pitch_scale = pow(2.0, TONE_SPAN * float(pair[1]))
	_quiet = 3


func stop_all() -> void:
	_asked.clear()
	for id in _loops:
		(_loops[id] as AudioStreamPlayer).stop()
	if _stone:
		_stone.stop()
		_fork.stop()


func _process(delta: float) -> void:
	if _quiet > 0:
		_quiet -= 1
		if _quiet == 0:
			_stone.stop()
			_fork.stop()
	for id: String in _asked.keys():
		_asked[id] = int(_asked[id]) + 1
		if _asked[id] > 2:                  # it dies away in a moment, not with a click
			var p: AudioStreamPlayer = _loops[id]
			p.volume_db -= delta * 260.0
			if p.volume_db < -52.0:
				p.stop()
				_asked.erase(id)


# --- synthesis ------------------------------------------------------------------------

static func _looped(w: AudioStreamWAV) -> AudioStreamWAV:
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = w.data.size() / 2
	return w


static func _wood() -> AudioStreamWAV:
	if not _cache.has("wood"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var out := PackedFloat32Array()
		out.resize(int(RATE * 0.12))
		var lp := 0.0
		for i in out.size():
			var t := float(i) / RATE
			lp += 0.25 * (rng.randf_range(-1.0, 1.0) - lp)
			out[i] = lp * exp(-t * 120.0) + (sin(TAU * 410.0 * t) + 0.5 * sin(TAU * 983.0 * t)) * exp(-t * 62.0) * 0.6
		_cache["wood"] = GeodeSfx._wav(out)
	return _cache["wood"]


static func _tap() -> AudioStreamWAV:
	if not _cache.has("tap"):
		var out := PackedFloat32Array()
		out.resize(int(RATE * 0.05))
		for i in out.size():
			var t := float(i) / RATE
			out[i] = (sin(TAU * 1250.0 * t) + 0.4 * sin(TAU * 2610.0 * t)) * minf(t / 0.001, 1.0) * exp(-t * 110.0)
		_cache["tap"] = GeodeSfx._wav(out)
	return _cache["tap"]


## Seamless loops: the end is cross-faded into the start.
static func _loop_stream(id: String) -> AudioStream:
	if _cache.has(id):
		return _cache[id]
	var path := GeodeSfx.DIR + "loop_%s.ogg" % id
	if ResourceLoader.exists(path):
		var ogg := load(path) as AudioStreamOggVorbis
		ogg.loop = true
		_cache[id] = ogg
		return ogg
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var n := int(RATE * 1.2)
	var fade := int(RATE * 0.15)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp := 0.0
	var lp2 := 0.0
	var hp := 0.0
	var ph := 0.0
	for i in raw.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		match id:
			"brush":
				lp += 0.55 * (x - lp)
				hp += 0.18 * (lp - hp)
				raw[i] = (lp - hp) * (0.55 + 0.45 * sin(TAU * 5.0 * t))
			"heat":
				lp += 0.09 * (x - lp)
				lp2 += 0.02 * (x - lp2)
				raw[i] = lp * 1.3 + lp2 * 2.2
			_:
				ph += TAU * (212.0 + 3.0 * sin(TAU * 3.0 * t)) / RATE
				lp += 0.35 * (x - lp)
				raw[i] = (0.5 * sin(ph) + 0.28 * sin(ph * 2.0 + 0.6) + 0.2 * sin(ph * 5.0)) * 0.55 + lp * 0.22
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = raw[i] if i >= fade else raw[i] * (float(i) / fade) + raw[n + i] * (1.0 - float(i) / fade)
	_cache[id] = _looped(GeodeSfx._wav(out))
	return _cache[id]


## One second of a soft glassy hum; whole periods, so it loops without a click.
static func _hum() -> AudioStreamWAV:
	if not _cache.has("hum"):
		var out := PackedFloat32Array()
		out.resize(RATE)
		for i in RATE:
			var t := float(i) / RATE
			out[i] = sin(TAU * TONE_LOW * t) + 0.32 * sin(TAU * TONE_LOW * 2.0 * t) + 0.1 * sin(TAU * TONE_LOW * 3.0 * t)
		_cache["hum"] = _looped(GeodeSfx._wav(out))
	return _cache["hum"]
