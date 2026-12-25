class_name WristScreen
extends SubViewport
## The little screen on the player's left wrist: the time, the station's air and
## charge and the money, the numbers the game itself keeps. It is drawn again
## only when one of them has changed.

const PIXELS := Vector2i(488, 520)       # the glass is 61 x 65 mm
const DARK := Color("0f2a33")
const FAINT := Color("24505a")
const TEXT := Color("a8e6ea")
const WARM := Color("e9b45c")
const ALARM := Color("f08a5a")

var state: GameState
var _shown := []
var _face: Control


func setup(p_state: GameState) -> void:
	name = "WristScreen"
	state = p_state
	size = PIXELS
	disable_3d = true
	transparent_bg = false
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_face = Control.new()
	_face.size = Vector2(PIXELS)
	_face.draw.connect(_draw_face)
	add_child(_face)
	step()


func _process(_delta: float) -> void:
	step()


func step() -> void:
	var now := values()
	if now == _shown:
		return
	_shown = now
	_face.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE


## [air in percent, charge in percent, money, the time]
func values() -> Array:
	return [100, 100, 0, UiKit.clock_text(0.0)] if state == null else [ceili(state.air * 100.0), ceili(state.energy * 100.0), state.money, UiKit.clock_text(state.play_time)]


func _draw_face() -> void:
	var w := float(PIXELS.x)
	_face.draw_rect(Rect2(Vector2.ZERO, Vector2(PIXELS)), DARK)
	var low := GameState.LOW * 100.0
	var f := UiKit.font(UiKit.HEAD_BOLD)
	_face.draw_string(f, Vector2(0, 122), _shown[3], HORIZONTAL_ALIGNMENT_CENTER, w, 138, TEXT)
	_face.draw_line(Vector2(32, 150), Vector2(w - 32, 150), FAINT, 4.0)
	_gauge(162.0, "HAVA", _shown[0], TEXT, _shown[0] < low)
	_gauge(274.0, "ENERJİ", _shown[1], WARM, _shown[1] < low)
	_face.draw_line(Vector2(32, 390), Vector2(w - 32, 390), FAINT, 4.0)
	var s := str(_shown[2])
	var px := mini(118, int(118.0 * 340.0 / maxf(340.0, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 118).x)))
	var shard := UiKit.art("sign_shard")
	_face.draw_texture_rect(shard, Rect2(34, 410, 84, 84), false, TEXT)
	_face.draw_string(f, Vector2(132, 494), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, TEXT)


func _gauge(y: float, caption: String, percent: int, colour: Color, low: bool) -> void:
	var w := float(PIXELS.x) - 64.0
	var c := ALARM if low else colour
	_face.draw_string(UiKit.font(UiKit.HEAD), Vector2(32, y + 54), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 60, c)
	_face.draw_string(UiKit.font(UiKit.HEAD_BOLD), Vector2(32, y + 54), str(percent), HORIZONTAL_ALIGNMENT_RIGHT, w, 60, c)
	_face.draw_rect(Rect2(32, y + 68, w, 30), FAINT)
	_face.draw_rect(Rect2(32, y + 68, w * clampf(percent / 100.0, 0.0, 1.0), 30), c)


# --- the name on the pack ---------------------------------------------------------------------------

const PLATE_PIXELS := Vector2i(604, 188)


## Capital letters the Turkish way.
static func capitals(s: String) -> String:
	return s.replace("i", "İ").replace("ı", "I").to_upper()


## A printed plate with a name on it, drawn once.
static func name_plate(who: String) -> SubViewport:
	var v := SubViewport.new()
	v.name = "NamePlate"
	v.size = PLATE_PIXELS
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Control.new()
	c.size = Vector2(PLATE_PIXELS)
	c.draw.connect(func() -> void:
		var f := UiKit.font(UiKit.HEAD_BOLD)
		var s := capitals(who)
		var z := c.size
		c.draw_rect(Rect2(Vector2.ZERO, z), Color("e6dcc8"))
		var px := 150
		var wide := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if wide > z.x - 70.0:
			px = int(px * (z.x - 70.0) / wide)
			wide = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		c.draw_string(f, Vector2((z.x - wide) * 0.5, z.y * 0.5 + 0.355 * px), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UiKit.INK))
	v.add_child(c)
	return v
