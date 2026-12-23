class_name DroneScreen
extends SubViewport
## The computer beside a drone's cradle: battery, what is mounted, what is
## wrong, whether it flies on its own. Drawn again only when something changed.
## While somebody works on the drone, DroneWork puts its own lines on it.

const PIXELS := Vector2i(544, 344)
const DARK := Color("10293a")
const FAINT := Color("2a4d62")
const TEXT := Color("bfe6ea")
const WARM := Color("e9b45c")
const ALARM := Color("f08a5a")

var state: GameState
var index := 0
var page := ""                                  # "" the drone's state, else what DroneWork shows: "test", "sharp", "load"
var amount := 0.0                               # of the page: 0 .. 1
var over := ""                                  # button under the pointer
var way := ""                                   # said while the lift takes the player's drone down or up
var _shown := []
var _face: Control
var _mat: StandardMaterial3D
var _pic: TextureRect


func setup(p_state: GameState, p_index: int) -> void:
	name = "DroneScreen"
	state = p_state
	index = p_index
	size = PIXELS
	disable_3d = true
	transparent_bg = false
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_face = Control.new()
	_face.size = Vector2(PIXELS)
	_face.draw.connect(_draw_face)
	add_child(_face)
	step()


## The lit glass, for the mesh of the screen.
func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color.BLACK
		_mat.roughness = 0.35
		_mat.emission_enabled = true
		_mat.emission = Color.BLACK
		_mat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		_mat.emission_texture = get_texture()
		_mat.emission_energy_multiplier = 0.95
	return _mat


func _process(_delta: float) -> void:
	step()


func step() -> void:
	var now := values()
	if now == _shown:
		return
	_shown = now
	_face.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE


func values() -> Array:
	if index >= state.drones.size():
		return ["", page, over]
	var d := state.drones[index]
	return [ceili(float(d["cell"]) * 100.0), d["fault"], (d["parts"] as Array).duplicate(), d["auto"], state.drone_away(index), (d["missing"] as Array).size(), index == 0 and state.drone_out, way, page, snappedf(amount, 0.01), over,
		snappedf(_trip(), 0.02), state.bin_room() <= 0, state.auto_room() <= 0]


## How far the next stone of a drone that flies on its own has come: 0 .. 1.
func _trip() -> float:
	var d := state.drones[index]
	return clampf(1.0 - float(d["trip"]) / (float(d["trip"]) + maxf(1.0, state.trip_gone(index))), 0.0, 1.0) if d["auto"] and state.drone_whole(index) else 0.0


## A line of the state in plain words.
func status() -> Array:
	if index >= state.drones.size():
		return ["Yuva boş", FAINT.lightened(0.3)]
	var d := state.drones[index]
	if way != "":
		return [way, WARM]
	if index == 0 and state.drone_out:
		return ["Dışarıda", WARM]
	if not (d["missing"] as Array).is_empty():
		return ["%d parçası eksik" % (d["missing"] as Array).size(), WARM]
	if d["fault"] != "":
		return ["Arızalı", ALARM]
	if state.drone_away(index):
		return ["Dışarıda taş arıyor", WARM]
	if d["auto"]:
		return ["Cevher kutusu dolu" if state.bin_room() <= 0 else ("Kalan yer senin" if state.auto_room() <= 0 else "Otopilot açık"), TEXT]
	return ["Uçuşa hazır" if float(d["cell"]) >= 0.3 else "Şarj oluyor", TEXT]


func _draw_face() -> void:
	var w := float(PIXELS.x)
	_face.draw_rect(Rect2(Vector2.ZERO, Vector2(PIXELS)), DARK)
	var bold := UiKit.font(UiKit.HEAD_BOLD)
	var semi := UiKit.font(UiKit.HEAD)
	var title: String = DroneData.NAMES[index]
	_face.draw_string(bold, Vector2(26, 58), WristScreen.capitals(title), HORIZONTAL_ALIGNMENT_LEFT, -1, 46, TEXT)
	_face.draw_line(Vector2(26, 76), Vector2(w - 26, 76), FAINT, 3.0)
	if index >= state.drones.size():
		_face.draw_string(semi, Vector2(26, 130), "Yuva boş", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, TEXT)
		return
	match page:
		"load":
			_draw_load(bold, semi)
			return
		"sharp":
			_draw_sharp(semi)
			return
	var d := state.drones[index]
	var st := status()
	_face.draw_string(semi, Vector2(26, 122), st[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 40, st[1])
	if d["auto"] and state.drone_whole(index):                  # nobody waits for its battery, but for its stone
		_face.draw_string(semi, Vector2(26, 176), "SIRADAKİ TAŞ", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, TEXT)
		_face.draw_rect(Rect2(232, 150, w - 258, 28), FAINT)
		_face.draw_rect(Rect2(232, 150, (w - 258) * _trip(), 28), WARM)
		_draw_parts(semi, d["parts"])
		return
	# battery: four cells like the lamps on the drone
	var share: float = d["cell"]
	_face.draw_string(semi, Vector2(26, 176), "PİL", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, TEXT)
	for i in 4:
		var r := Rect2(92 + i * 64, 150, 56, 28)
		_face.draw_rect(r, FAINT)
		var k := clampf(share * 4.0 - i, 0.0, 1.0)
		if k > 0.0:
			_face.draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), ALARM if share < 0.25 else WARM)
	_face.draw_string(bold, Vector2(360, 176), "%%%d" % ceili(share * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, TEXT)
	if d["fault"] != "":                                        # what one notices: the hand book starts from here
		_face.draw_multiline_string(semi, Vector2(26, 228), DroneData.FAULTS[d["fault"]]["sign"], HORIZONTAL_ALIGNMENT_LEFT, w - 52.0, 36, 3, ALARM)
		return
	_draw_parts(semi, d["parts"])


## What is mounted.
func _draw_parts(semi: Font, parts: Array) -> void:
	var y := 224.0
	var names := parts.map(func(p: String) -> String: return DroneData.info(p)["name"])
	if names.is_empty():
		names = ["Ek parça yok"]
	for i in names.size():
		var x := 26.0 + 250.0 * (i % 2)
		_face.draw_circle(Vector2(x + 7, y - 11 + 32.0 * (i / 2)), 5.0, FAINT if parts.is_empty() else WARM)
		_face.draw_string(semi, Vector2(x + 24, y + 32.0 * (i / 2)), names[i], HORIZONTAL_ALIGNMENT_LEFT, 220, 30, TEXT)


## The autopilot on its way into the drone.
func _draw_load(bold: Font, semi: Font) -> void:
	var w := float(PIXELS.x)
	_face.draw_string(semi, Vector2(26, 130), "Otopilot yükleniyor" if amount > 0.0 else "Otopilot kartı bulundu", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, TEXT)
	if amount <= 0.0:
		var r := button_rect()
		_face.draw_rect(r, WARM if over == "load" else TEXT)
		var s := "YÜKLE"
		var sz := bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 48)
		_face.draw_string(bold, r.position + Vector2((r.size.x - sz.x) / 2.0, r.size.y / 2.0 + 17), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, DARK)
		return
	_face.draw_rect(Rect2(26, 176, w - 52, 40), FAINT)
	_face.draw_rect(Rect2(26, 176, (w - 52) * clampf(amount, 0.0, 1.0), 40), WARM)
	_face.draw_string(bold, Vector2(26, 284), "%%%d" % floori(amount * 100.0) if amount < 1.0 else "TAMAM", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, TEXT)


## What the drone's eye sees while its ring is turned: blurred until it is right.
func _draw_sharp(semi: Font) -> void:
	var tex := UiKit.pic("min_amethyst")
	var c := Vector2(PIXELS.x * 0.5, 206)
	var off := (1.0 - amount) * 34.0
	if tex != null:
		var n := 1 if off < 1.0 else 9
		for i in n:
			var a := TAU * i / n
			var p := c + Vector2(cos(a), sin(a)) * off * (0.0 if n == 1 else 1.0)
			_face.draw_texture_rect(tex, Rect2(p - Vector2(84, 84), Vector2(168, 168)), false, Color(1, 1, 1, 1.0 if n == 1 else 0.16))
	_face.draw_string(semi, Vector2(26, 322), "Net" if amount > 0.985 else "Bulanık", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, WARM)


static func button_rect() -> Rect2:
	return Rect2(142, 176, 260, 92)
