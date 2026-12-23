class_name HandMarks
extends Control
## What the hand has to feel, drawn beside the pointer at the bench: how high
## the hammer is held (with the part of the arc this shell wants), and how far
## the tongs have pulled. Nothing is drawn while the hands are at rest.

const RADIUS := 37.0
const THICK := 10.0
const FROM := deg_to_rad(-205.0)                         # the arc's two ends, no force .. all of it
const TO := deg_to_rad(25.0)
const PULL_AT := Vector2(46, -46)
const PULL_SIZE := Vector2(13, 78)

var gb: GeodeBench
var _mouse := Vector2.ZERO
var _shown := 0.0
var _arc := false
var _power := 0.0
var _pull := 0.0


func setup(bench: GeodeBench) -> void:
	gb = bench
	name = "HandMarks"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if gb == null:
		return
	var up := gb.split.phase == SplitWork.Phase.RAISE
	var pulling := gb.fine.is_pulling()
	if up or pulling:
		_arc = up
		_power = gb.split.power
		_pull = gb.fine.pull_share()
		_mouse = gb.split._mouse if up else gb.fine._mouse
	var was := _shown
	_shown = move_toward(_shown, 1.0 if up or pulling else 0.0, delta * (9.0 if up or pulling else 4.0))
	if _shown > 0.0 or was > 0.0:
		queue_redraw()


func _draw() -> void:
	if _shown <= 0.0:
		return
	if _arc:
		_draw_power()
	else:
		_draw_pull()


func _tone(c: Color) -> Color:
	return Color(c, c.a * _shown)


func _angle(v: float) -> float:
	return lerpf(FROM, TO, v)


func _draw_power() -> void:
	var band := gb.split.band()
	_band(0.0, 1.0, THICK + 7.0, Color(UiKit.INK, 0.16), Vector2(0, 2.5))
	_band(0.0, 1.0, THICK + 5.0, UiKit.CARD)
	_band(0.0, 1.0, THICK, UiKit.SEAM)
	_band(band.x, band.y, THICK, UiKit.ORANGE_FILL)
	var a := _angle(_power)
	var at := _mouse + Vector2(cos(a), sin(a)) * RADIUS
	draw_circle(at, 8.5, _tone(UiKit.CARD), true, -1.0, true)
	draw_circle(at, 6.0, _tone(UiKit.INK), true, -1.0, true)


## A piece of the arc with round ends.
func _band(a: float, b: float, thick: float, colour: Color, off := Vector2.ZERO) -> void:
	var c := _tone(colour)
	var n := maxi(3, int(40.0 * (b - a)))
	draw_arc(_mouse + off, RADIUS, _angle(a), _angle(b), n, c, thick, true)
	if colour.a >= 0.99:
		for v: float in [a, b]:
			var t := _angle(v)
			draw_circle(_mouse + off + Vector2(cos(t), sin(t)) * RADIUS, thick * 0.5, c, true, -1.0, true)


## The tongs: up means out.
func _draw_pull() -> void:
	var r := Rect2(_mouse + PULL_AT, PULL_SIZE)
	UiKit.patch(self, r.grow(3.0), _tone(UiKit.CARD), r.size.x * 0.5 + 3.0)
	UiKit.patch(self, r, _tone(UiKit.SEAM), r.size.x * 0.5)
	var h := maxf(r.size.x, r.size.y * clampf(_pull, 0.0, 1.0))
	UiKit.patch(self, Rect2(r.position + Vector2(0, r.size.y - h), Vector2(r.size.x, h)), _tone(UiKit.ORANGE_FILL), r.size.x * 0.5)
	var top := r.position + Vector2(r.size.x * 0.5, -16.0)
	draw_colored_polygon(PackedVector2Array([top + Vector2(0, -7), top + Vector2(8, 4), top + Vector2(-8, 4)]), _tone(UiKit.CARD))
