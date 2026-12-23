class_name MusicBox
extends Node
## Plays the music of the Eklips the way a tape recorder in the next room would:
## one piece, then a long stretch of nothing but the station, then another.
## A visit, the window and the end have their own pieces. Turning the mood
## fades; it never cuts (but for hush()).

const DIR := "res://assets/audio/music/%s.ogg"
## mood -> pieces, and the silence (seconds) before the next one starts
const MOODS := {
	"menu": {"pieces": ["eklips"], "gap": Vector2(6, 9), "first": 0.6},
	"walk": {"pieces": ["eklips", "bosluk", "kusak", "tezgah"], "gap": Vector2(55, 120), "first": 14.0},
	"bench": {"pieces": ["tezgah", "eklips", "bosluk"], "gap": Vector2(45, 100), "first": 8.0},
	"window": {"pieces": ["kusak"], "gap": Vector2(20, 40), "first": 1.0},
	"visit": {"pieces": ["taslarin_dili"], "gap": Vector2(8, 14), "first": 1.5},
	"film": {"pieces": ["eklips"], "gap": Vector2(2, 3), "first": 0.2},
	"gate": {"pieces": ["kapi"], "gap": Vector2(10, 16), "first": 0.4},
	"off": {"pieces": [], "gap": Vector2(1, 1), "first": 1.0},
}
const FADE := 3.2                    # seconds
const LEVEL := {"visit": -7.0, "bench": -2.0}

var mood := "off"
var playing := ""
var _players: Array[AudioStreamPlayer] = []
var _front := 0
var _wait := 0.0
var _last := ""
var _level := 0.0


func _init() -> void:
	name = "MusicBox"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Deck%d" % i
		p.bus = &"Muzik" if AudioServer.get_bus_index(&"Muzik") >= 0 else &"Master"
		p.volume_db = -60.0
		add_child(p)
		_players.append(p)


## Changes what fits. A piece that also belongs to the new mood plays on.
func set_mood(m: String) -> void:
	if m == mood or not MOODS.has(m):
		return
	var old := mood
	mood = m
	_level = LEVEL.get(m, 0.0)
	if playing != "" and playing in MOODS[m]["pieces"]:
		return
	playing = ""
	_wait = MOODS[m]["first"]
	if old in ["walk", "bench"] and m in ["walk", "bench"]:
		_wait = maxf(_wait, 20.0)


## The one place where it does cut: the stone in the opening film.
func hush() -> void:
	mood = "off"
	playing = ""
	_wait = MOODS["off"]["first"]
	for p in _players:
		p.volume_db = -60.0
		p.stop()


## A short figure over everything else: a memory, a finding, a delivery.
func figure(n: String) -> void:
	var path := DIR % ("an_" + n)
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.bus = _players[0].bus
	p.stream = load(path)
	p.volume_db = -3.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func next_piece() -> String:
	var pool: Array = MOODS[mood]["pieces"].filter(func(n: String) -> bool: return n != _last)
	if pool.is_empty():
		pool = MOODS[mood]["pieces"]
	return "" if pool.is_empty() else str(pool[randi() % pool.size()])


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	var front := _players[_front]
	for i in 2:
		var p := _players[i]
		var on := i == _front and playing != ""
		var now := db_to_linear(p.volume_db)
		now = move_toward(now, db_to_linear(_level) if on else 0.0, delta / FADE)
		p.volume_db = linear_to_db(maxf(now, 0.0005))
		if not on and p.playing and now <= 0.001:
			p.stop()
	if playing != "":
		if not front.playing and front.is_inside_tree() and DisplayServer.get_name() != "headless":
			playing = ""                                   # it came to its end
			_wait = randf_range(MOODS[mood]["gap"].x, MOODS[mood]["gap"].y)
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var n := next_piece()
	if n == "":
		_wait = 1.0
		return
	_start(n)


func _start(n: String) -> void:
	playing = n
	_last = n
	_front = 1 - _front
	var p := _players[_front]
	if ResourceLoader.exists(DIR % n):
		p.stream = load(DIR % n)
		p.volume_db = linear_to_db(0.25 * db_to_linear(_level))   # the pieces begin softly themselves
		if DisplayServer.get_name() != "headless":
			p.play()
