class_name FilmFrame
extends CanvasLayer
## What lies over the picture in the opening film: two dark bars, the words in
## the lower one, the player's eyelids, black, and how to get past it.

const DARK := Color("0d121b")
const WORDS := Color("f3e9d6")
const BAR := 0.118                      # of the height
const FADE := 0.45                      # seconds a line takes to come and to go
const HINT_STAYS := 4.0

var _bars: Array[ColorRect] = []
var _black: ColorRect
var _lids: ColorRect
var _words: Label
var _hint: HBoxContainer
var _hint_left := 0.0
var _open := 0.0


func _init() -> void:
	name = "FilmFrame"
	layer = 8


func _ready() -> void:
	_lids = _sheet("Lids")
	var m := ShaderMaterial.new()
	m.shader = Kept.shader("film_lids")
	m.set_shader_parameter("dark", DARK)
	_lids.material = m
	_black = _sheet("Black")
	_black.color = DARK
	for n: String in ["Upper", "Lower"]:
		var b := _sheet(n)
		b.color = DARK
		_bars.append(b)
	_words = UiKit.text("", 26, WORDS, UiKit.STRONG)
	_words.name = "Words"
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bars[1].add_child(_words)
	_words.offset_left = 60
	_words.offset_right = -60
	_words.offset_bottom = -6
	_words.modulate.a = 0.0
	_hint = UiKit.row(8, [UiKit.key("Esc", 15, WORDS), UiKit.text("Geç", 17, WORDS)])
	_hint.name = "Hint"
	_hint.modulate.a = 0.0
	_bars[0].add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 28)
	set_bars(0.0)
	set_eyes(1.0)
	set_black(0.0)


func _sheet(n: String) -> ColorRect:
	var r := ColorRect.new()
	r.name = n
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(r)
	return r


## 0 outside the picture .. 1 where they belong.
func set_bars(k: float) -> void:
	_open = clampf(k, 0.0, 1.0)
	_bars[0].anchor_bottom = BAR * _open
	_bars[1].anchor_top = 1.0 - BAR * _open
	for b in _bars:
		b.visible = _open > 0.0


func set_black(k: float) -> void:
	_black.color.a = clampf(k, 0.0, 1.0)
	_black.visible = k > 0.0


## The eyelids: 0 shut .. 1 open. `swim`: how unclear the edge is.
func set_eyes(k: float, swim := 0.0) -> void:
	_lids.visible = k < 0.999
	(_lids.material as ShaderMaterial).set_shader_parameter("open", clampf(k, 0.0, 1.0))
	(_lids.material as ShaderMaterial).set_shader_parameter("swim", swim)


## `lines`: [from, to, words] in seconds of the scene; `t` is where it is.
func say(lines: Array, t: float) -> void:
	var a := 0.0
	for l: Array in lines:
		if t >= l[0] and t <= l[1]:
			if _words.text != l[2]:
				_words.text = l[2]
			a = minf(smoothstep(0.0, FADE, t - float(l[0])), smoothstep(0.0, FADE, float(l[1]) - t))
	_words.modulate.a = a


func words() -> String:
	return _words.text if _words.modulate.a > 0.01 else ""


## Any key shows it again.
func show_hint() -> void:
	_hint_left = HINT_STAYS


func step(delta: float) -> void:
	_hint_left = maxf(0.0, _hint_left - delta)
	_hint.modulate.a = move_toward(_hint.modulate.a, 0.85 if _hint_left > 0.0 else 0.0, delta * 2.2)
