class_name BenchTools
extends Node3D
## The tools of the bench: they hang on the tool rail behind the mat (each in
## front of its painted shadow) and one of them is in use.
##
##   hammer, mallet     swing at the chisel (GeodeBench strikes with them)
##   wedge              takes the chisel's place
##   brush, probe, drill, heat_gun, fork
##                      are held against the geode while the left button is down
##
## Choosing: number keys, the mouse wheel, or a click on the tool itself.
## The node works in bench space (room origin), like GeodeBench.

signal tool_changed(id: String)
signal working(id: String, amount: float)     ## held tool at work, 0 .. 1 toward its end
signal belt_changed(ids: Array)              ## what hangs on the player's belt now

const MODEL := "res://assets/models/tools/bench_tools.glb"
## Hook of each tool on the rail (x, height) and how far the tool hangs below
## it: the same numbers as RAIL / hook_offset in build_hangar_props.py.
const HOOKS := {
	"mallet": Vector2(-0.715, 1.372), "wedge": Vector2(-0.555, 1.31), "probe": Vector2(-0.455, 1.355), "brush": Vector2(-0.335, 1.36),
	"drill": Vector2(-0.235, 1.33), "heat_gun": Vector2(0.01, 1.31), "fork": Vector2(0.275, 1.355),
}
const HANG := {"mallet": 0.153, "wedge": 0.080, "probe": 0.166, "brush": 0.169, "drill": 0.100, "heat_gun": 0.048, "fork": 0.150}
## How far a tool reaches behind its own origin plane when it hangs.
const BACK := {"wedge": 0.015, "heat_gun": 0.002}
const RAIL_Z := -0.415
const TIP := Vector3(-0.125, 0.0, 0.0)        # working end of the hand tools
## Height of each tool's own axis above its origin plane (it lies at y = 0).
const AXIS_Y := {"probe": 0.024, "brush": 0.008, "drill": 0.034, "heat_gun": 0.038, "fork": 0.012}
## How the player's hands hold each tool (PlayerHand.BARS): the shape of the
## closed hand, the middle of the grip and the way along it from the thumb to
## the little finger, in the tool's own space.
const GRIPS := {
	"hammer": ["fist", Vector3(0.095, 0.034, 0.0), Vector3.RIGHT],
	"mallet": ["grip", Vector3(0.080, 0.044, 0.034), Vector3.RIGHT],
	"chisel": ["grip", Vector3(0.012, 0.018, 0.0), Vector3.LEFT],
	"wedge": ["grip", Vector3(0.020, 0.018, 0.0), Vector3.LEFT],
	"probe": ["grip", Vector3(0.105, 0.022, 0.0), Vector3.RIGHT],
	"drill": ["pistol", Vector3(0.058, 0.036, 0.083), Vector3(0.242, 0.0, 0.970)],
	"heat_gun": ["pistol", Vector3(0.058, 0.042, 0.083), Vector3(0.242, 0.0, 0.970)],
	"brush": ["pinch", Vector3(-0.004, 0.020, 0.0), Vector3.LEFT],
	"fork": ["pinch", Vector3(0.048, 0.023, 0.0), Vector3.LEFT],
}
## Where the hands keep hammer and chisel ready while the player sits at the
## bench: the middle of the grip (above the bench) and the way the tool points
## (its handle, and for the hammer the side it strikes with).
const HOLD_HEAD := [Vector3(0.470, 0.150, 0.430), Vector3(0.42, 0.16, 0.89), Vector3(-0.62, -0.70, 0.36)]
const HOLD_BLADE := [Vector3(-0.275, 0.150, 0.455), Vector3(-0.28, 0.34, 0.90)]
const PISTOLS := ["drill", "heat_gun"]
## While at work the handle points this way, at most LEAN degrees off the
## shell's normal.
const SIDE := Vector3(0.88, 0.40, 0.26)
const LEAN := {"brush": 60.0, "probe": 62.0, "fork": 60.0, "heat_gun": 55.0, "drill": 34.0}
## Resting beside the mat, tip toward the geode.
const READY := Vector3(0.24, 0.1, 0.2)
const FLY_TIME := 0.32
## Tools that go with the player, besides hammer and chisel; and where they go
## out of sight and come from: the player's belt behind the bench's edge.
const POCKET := ["brush", "probe"]
const BELT_AT := Vector3(0.20, -0.30, 0.98)
const BRUSH_RATE := 2.2                 # cover wiped per second under the brush
const HEAT_RATE := 1.7
const DRILL_TIME := 1.5
const PROBE_TIME := 0.55
const NOTE_TIME := 0.65                 # a note must be held this long
const NOTE_GAP := 0.10                  # and this close (tone runs 0 .. 1 across the stone)
const NOTES := 3
const SHOW_AFTER := 3.0                 # seconds of searching until the stone shows where the note sits ...
const SHOW_IN := 2.5                    # ... and until that is as bright as it gets
const SINGS_ON := 1.6                   # a fork that nobody moves falls silent, unless it is on the note
const SONG_SHADER := preload("res://assets/shaders/shell_song.gdshader")

var gb: GeodeBench
var owned: Array[String] = ["hammer"]
var held := "hammer"
var nodes := {}                         # tool id -> Node3D
var pressing := false
var tone := 0.5                         # fork: where the player holds it
var target_tone := 0.5
var notes := 0                          # notes found on this stone
var progress := 0.0                     # of the job in hand (drill, probe, note)
var nearness := 0.0                     # fork: 0 .. 1, how close to the note
var seated := false                     # the player sits at the bench, the tools are in the hands
var has_belt := false                   # there is a player who takes the small tools along
var lent := ""                          # the tool a visitor holds just now
var laid := false                       # out of the hands: FineWork has them
var _at_once := false

var _hammer: Node3D
var _chisel: Node3D
var _rest_head: Transform3D
var _rest_blade: Transform3D
var _point := Vector3.ZERO              # where the tool touches, bench space
var _normal := Vector3.UP
var _on := false                        # the pointer is on the geode
var _wiggle := 0.0
var _job_done := false
var _tick := 0.0
var _song: Array[ShaderMaterial] = []
var _searched := 0.0                    # seconds spent on this note
var _idle := 0.0                        # since the fork was last moved
var _glow: OmniLight3D
var _sfx: ToolSfx
var _flying := {}                       # node -> tween
var _places := {}                       # node -> where it belongs now
var _view: Camera3D
var _belt: Array[String] = []
var _lengths := {}                      # node -> how far it reaches along its handle


func setup(bench: GeodeBench) -> void:
	gb = bench
	gb.tools = self
	_hammer = gb.hammer
	_chisel = gb.chisel
	_rest_head = _hammer.transform
	_rest_blade = _chisel.transform
	_places = {_hammer: _rest_head, _chisel: _rest_blade}
	for tool: Node3D in [_hammer, _chisel]:
		_lengths[tool] = _length_of(tool)
	nodes["hammer"] = _hammer
	for id in ToolData.TOOLS:
		var mesh: String = ToolData.info(id)["mesh"]
		if mesh == "" or not HOOKS.has(id):
			continue
		var n := Node3D.new()
		n.name = mesh
		n.add_child(GlbModels.mesh_instance(MODEL, mesh, "Model"))
		if id == "drill":
			var bit := GlbModels.mesh_instance(MODEL, "DrillBit", "Bit")
			n.add_child(bit)
		add_child(n)
		n.transform = hook_transform(id)
		n.visible = false
		nodes[id] = n
		_places[n] = n.transform
	_glow = OmniLight3D.new()
	_glow.name = "HeatGlow"
	_glow.light_color = Color("ff9a4d")
	_glow.omni_range = 0.35
	_glow.light_energy = 0.0
	_glow.visible = false
	add_child(_glow)
	_sfx = ToolSfx.new()
	_sfx.name = "ToolSfx"
	add_child(_sfx)
	gb.geode_changed.connect(_on_geode)
	_on_geode()


## Hanging on the rail: handle up, flat side to the board. `end` is the length
## from the origin to the handle's end when another tool hangs there.
static func hook_transform(id: String, end := -1.0) -> Transform3D:
	var h: Vector2 = HOOKS[id]
	var b := Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)          # tool x -> up, y -> out of the board, z -> right
	return Transform3D(b, Vector3(h.x, h.y - (float(HANG[id]) if end < 0.0 else end), RAIL_Z + 0.002 + (float(BACK.get(id, 0.0)) if end < 0.0 else 0.0)))


func set_owned(list: Array) -> void:
	owned.assign(list.filter(func(id: String) -> bool: return nodes.has(id)))
	for id in nodes:
		(nodes[id] as Node3D).visible = id in owned and not _on_belt(nodes[id])
	if not held in owned:
		choose("hammer")
	_send()


## The tools on the rail that the player has, in number-key order.
func available() -> Array:
	return ToolData.RAIL.filter(func(id: String) -> bool: return id in owned)


## What hangs on the player's belt while nobody sits here (BeltTools).
func carried() -> Array[String]:
	var out: Array[String] = []
	if has_belt and not seated:
		out.assign([head(), blade()] + POCKET.filter(func(id: String) -> bool: return id in owned))
		out.erase(lent)
	return out


## A visitor has this tool in hand for now ("" gives it back).
func lend(id: String) -> void:
	lent = id
	_at_once = true                         # nobody sees it change hands
	_send()
	_at_once = false


## Tells the bench that there is a player with a belt.
func give_belt() -> void:
	has_belt = true
	_send()


func _node(id: String) -> Node3D:
	return _chisel if id == "chisel" else nodes[id]


func _on_belt(n: Node3D) -> bool:
	return carried().any(func(id: String) -> bool: return _node(id) == n)


func head() -> String:
	return "mallet" if held == "mallet" else "hammer"


func blade() -> String:
	return "wedge" if held == "wedge" else "chisel"


func is_touch() -> bool:
	return ToolData.info(held)["use"] == "touch"


## Takes `id` in hand; the tool used before goes back to its place.
func choose(id: String) -> bool:
	if id == held or not id in owned or gb.is_busy():
		return false
	release()
	held = id
	gb.hammer = nodes[head()]
	gb.chisel = nodes["wedge"] if blade() == "wedge" else _chisel
	_send()
	_sfx.pick()
	tool_changed.emit(id)
	return true


## The player sits down at the bench (the tools come into the hands) or gets up
## (they are put down).
func sit(on: bool) -> void:
	if seated == on:
		return
	seated = on
	release()
	_send()


## The tools leave the hands and lie down beside the mat; or come back.
func lay_down(on: bool) -> void:
	if laid == on:
		return
	laid = on
	release()
	_send()


func is_flying(n: Node3D) -> bool:
	return _flying.has(n) and (_flying[n] as Tween).is_valid() and (_flying[n] as Tween).is_running()


## Where a tool belongs now (bench space).
func place_of(n: Node3D) -> Transform3D:
	return _places.get(n, n.transform)


## Sends every tool where it belongs: in the hand, on the bench, on the rail.
func _send() -> void:
	var places := {}
	for id: String in nodes:
		if id != "hammer":
			places[nodes[id]] = hook_transform(id)
	# the everyday tool waits on the hook the other one left
	if head() == "mallet":
		places[_hammer] = _on_hook_of("mallet", _hammer)
	if blade() == "wedge":
		places[_chisel] = _on_hook_of("wedge", _chisel)
	if seated and not is_touch() and not laid:
		places[gb.hammer] = _held_transform(head(), HOLD_HEAD)
		places[gb.chisel] = _held_transform(blade(), HOLD_BLADE)
	else:
		places[gb.hammer] = _rest_head if gb.hammer == _hammer else _seated_transform(gb.hammer, _rest_head)
		places[gb.chisel] = _rest_blade if gb.chisel == _chisel else _seated_transform(gb.chisel, _rest_blade)
	if is_touch() and seated and not laid:
		places[nodes[held]] = ready_transform()
	var gone := carried()
	for i in gone.size():
		var side := 1.0 if i % 2 == 0 else -1.0
		places[_node(gone[i])] = Transform3D(Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), Vector3(BELT_AT.x * side, gb.surface_y + BELT_AT.y, BELT_AT.z))
	gb._hammer_rest = places[gb.hammer]
	gb._chisel_rest = places[gb.chisel]
	if gone != _belt:
		_belt = gone
		belt_changed.emit(gone)
	for n: Node3D in places:
		if not (_places.get(n, Transform3D()) as Transform3D).is_equal_approx(places[n]) or n.transform != places[n]:
			_places[n] = places[n]
			_fly(n, places[n])
		else:
			_show_tool(n)


## A tool is seen when the player has it and it is not on the belt.
func _show_tool(n: Node3D) -> void:
	n.visible = not _on_belt(n) and (n == _chisel or nodes.find_key(n) in owned) and (lent == "" or n != _node(lent))


## Shows and hides them all as it should be, after something else had the whole
## room hidden for a while (the opening film).
func refresh() -> void:
	for n: Node3D in nodes.values() + [_chisel]:
		_show_tool(n)


func _on_hook_of(hook: String, everyday: Node3D) -> Transform3D:
	return hook_transform(hook, _lengths[everyday] - 0.012)


## How far a tool reaches along its handle. Only for setup(): its points are
## read back from the graphics card, which stops the picture for a moment.
static func _length_of(tool: Node3D) -> float:
	var end := 0.0
	for p in MeshKit.points(tool):
		end = maxf(end, (tool.transform.affine_inverse() * p).x)
	return end


## In the hand: the middle of the grip at hold[0], the handle along hold[1],
## the striking side toward hold[2].
func _held_transform(id: String, hold: Array) -> Transform3D:
	var x := (hold[1] as Vector3).normalized()
	var z: Vector3 = hold[2] if hold.size() > 2 else Vector3.DOWN.cross(x)
	z = (z - x * z.dot(x)).normalized()
	var b := Basis(x, z.cross(x), z)
	var at: Vector3 = hold[0]
	return Transform3D(b, Vector3(at.x, gb.surface_y + at.y, at.z) - b * (GRIPS[id][1] as Vector3))


## `rest` moved up or down until the tool lies on the bench at the same height
## as the everyday one did.
func _seated_transform(n: Node3D, rest: Transform3D) -> Transform3D:
	var keep := n.transform
	n.transform = rest
	var on_mat: bool = n == nodes.get("wedge")
	var y := gb.surface_y if on_mat else gb.bench_y
	var out := rest
	out.origin.y += y - MeshKit.lowest_y(n)
	n.transform = keep
	return out


func _fly(n: Node3D, to: Transform3D) -> void:
	if _flying.has(n) and (_flying[n] as Tween).is_valid():
		(_flying[n] as Tween).kill()
	if gb.instant or _at_once or not is_inside_tree():
		n.transform = to
		_show_tool(n)
		return
	n.visible = n == _chisel or nodes.find_key(n) in owned
	var from := n.transform
	var qa := from.basis.get_rotation_quaternion()
	var qb := to.basis.get_rotation_quaternion()
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		n.transform = Transform3D(Basis(qa.slerp(qb, t)), from.origin.lerp(to.origin, t) + Vector3(0, 0.05, 0.05) * sin(PI * t)), 0.0, 1.0, FLY_TIME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_show_tool.bind(n))
	_flying[n] = tw


## Held beside the mat, pointing at the geode.
func ready_transform() -> Transform3D:
	var at := gb.slot + Vector3(READY.x, gb.surface_y + READY.y, READY.z)
	var aim := Vector3(gb.slot.x, gb.surface_y + 0.06, gb.slot.z)
	return _aimed(at, (at - aim).normalized(), held)


## A transform whose working tip sits at `tip` with the handle along `out`.
func _aimed(tip: Vector3, out: Vector3, id: String) -> Transform3D:
	var x := out.normalized()
	var up := Vector3.UP if absf(x.y) < 0.95 else Vector3.FORWARD
	if id in PISTOLS:                                  # the grip hangs down toward the hand
		up = Vector3(0.30, -0.80, 0.52).cross(x)
	var y := (up - x * up.dot(x)).normalized()
	var b := Basis(x, y, x.cross(y))
	return Transform3D(b, tip - b * (TIP + Vector3(0, float(AXIS_Y.get(id, 0.0)), 0)))


# --- input ----------------------------------------------------------------------------

## Number keys, wheel, clicks on tools, and the held button of a touch tool.
## Returns whether the event was used.
func handle_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		var n := int(event.physical_keycode) - KEY_1
		if n >= 0 and n < ToolData.RAIL.size():
			var id: String = ToolData.RAIL[n]
			if not id in owned:
				gb.said.emit("%s henüz sende değil." % ToolData.info(id)["short"])
				return true
			choose(id)
			return true
		return false
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var list := available()
		var at := list.find(held)
		choose(list[posmod(at + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), list.size())])
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			var was := pressing
			release()
			return was
		var picked := "" if gb.points_at_geode(event.position) else _pick(event.position)
		if picked != "" and picked != held:
			choose(picked)
			return true
		if is_touch() and gb.has_geode() and gb.state in [GeodeBench.State.IDLE, GeodeBench.State.CRACKING]:
			pressing = _aim(event.position)
			_job_done = false
			gb.lean_in()
			return true
	if event is InputEventMouseMotion and is_touch():
		_aim(event.position)
		_idle = 0.0
		return false
	return false


## Points the held tool at the geode under the mouse. Returns whether it hit.
func _aim(mouse: Vector2) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not gb.has_geode():
		_on = false
		return false
	var hit: Variant = gb._ray_geode(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))
	_on = hit != null
	if _on:
		touch_at(hit)
	return _on


## The held tool touches the shell at a world point (mouse, tests).
func touch_at(world_pos: Vector3) -> void:
	_on = true
	_point = gb._from_world(world_pos)
	var g := gb.active
	_normal = (g.basis * (gb._surface(g, gb.dir_of(_point))[1] as Vector3)).normalized()
	var r: float = g.get_meta("radius")
	tone = clampf((_point.x - g.position.x) / (1.7 * r) + 0.5, 0.0, 1.0)


func release() -> void:
	pressing = false
	_glow.visible = false
	_sfx.stop_all()
	if held in ["drill", "probe", "fork"]:
		progress = 0.0


## A geode is moved out of the way.
func knock() -> void:
	_sfx.pick()


## The tool under the mouse: hanging on the rail or lying on the bench.
func _pick(mouse: Vector2) -> String:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return ""
	var from := gb._from_world(cam.project_ray_origin(mouse))
	var dir := gb.global_transform.basis.inverse() * cam.project_ray_normal(mouse)
	if absf(dir.z) > 0.001:
		var p := from + dir * ((RAIL_Z + 0.03 - from.z) / dir.z)
		var best := ""
		var best_d := 0.075
		for id in HOOKS:
			if not id in owned or id == held:
				continue
			var h: Vector2 = HOOKS[id]
			var d := Vector2((p.x - h.x), clampf(p.y, h.y - 0.3, h.y) - p.y).length()
			if d < best_d:
				best_d = d
				best = id
		if best != "":
			return best
	if held != "hammer" and dir.y < -0.05:
		var q := from + dir * ((gb.bench_y + 0.03 - from.y) / dir.y)
		if held != "mallet" and Vector2(q.x - _rest_head.origin.x, q.z - _rest_head.origin.z).length() < 0.11:
			return "hammer"
	return ""


# --- work -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if gb == null or not is_touch():
		return
	var n: Node3D = nodes[held]
	if seated and not is_flying(n):
		var want := _work_transform() if _on and gb.has_geode() and gb.input_enabled else ready_transform()
		var k := 1.0 - exp(-delta * 16.0)
		n.transform = Transform3D(Basis(n.transform.basis.get_rotation_quaternion().slerp(want.basis.get_rotation_quaternion(), k)), n.transform.origin.lerp(want.origin, k))
	work(delta)


## Where the held tool sits while it is at the shell.
func _work_transform() -> Transform3D:
	var gap := 0.03
	var tip := _point
	match held:
		"drill":
			gap = 0.05 if not pressing else 0.034 - 0.006 * progress
			if pressing:
				tip += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.0011
		"heat_gun":
			gap = 0.055
		"brush":
			gap = 0.004
			if pressing:
				var side := _normal.cross(Vector3.UP).normalized()
				tip += side * sin(_wiggle * 22.0) * 0.014
		"probe":
			gap = 0.002 if pressing else 0.02
		"fork":
			gap = 0.004 if pressing else 0.025
	return _aimed(tip + _normal * gap, _lean(LEAN[held]), held)


## The way the handle points: out to the player's right, so that neither the
## tool nor the hand hides the spot, but at most `limit` degrees off the shell's
## normal there (further over it would run into the stone).
func _lean(limit: float) -> Vector3:
	var side := SIDE.normalized()
	if rad_to_deg(_normal.angle_to(side)) <= limit:
		return side
	var off := side - _normal * side.dot(_normal)
	off = off.normalized() if off.length() > 0.05 else Vector3.UP
	return (_normal * cos(deg_to_rad(limit)) + off * sin(deg_to_rad(limit))).normalized()


## One step of the job in hand (called every frame; tests call it directly).
func work(delta: float) -> void:
	if not (pressing or _sings()) or not _on or not gb.has_geode() or not is_touch() or gb.is_busy():
		if _glow.visible:
			_glow.visible = false
		nearness = 0.0
		return
	_wiggle += delta
	var dir := gb.dir_of(_point)
	match held:
		"brush":
			_work_brush(delta, dir)
		"heat_gun":
			_work_heat(delta, dir)
		"probe":
			_work_probe(delta, dir)
		"drill":
			_work_drill(delta, dir)
		"fork":
			_work_fork(delta)


func _work_brush(delta: float, dir: Vector3) -> void:
	if gb.covered(ShellCover.DUST) <= 0.0:
		_say_once("Bu kabuk temiz." if gb.cover_of(gb.active) == null else "Fırça buzu almaz.")
		return
	_sfx.loop("brush", 0.9 + 0.2 * absf(sin(_wiggle * 9.0)))
	gb.work_cover(dir, BRUSH_RATE * delta)
	working.emit("brush", 1.0 - gb.covered(ShellCover.DUST))
	_tick -= delta
	if _tick <= 0.0 and not gb.instant:
		_tick = 0.07
		gb.crumbs.puff(_point + _normal * 0.004, _normal * 0.02 + Vector3(randf_range(-0.05, 0.05), randf_range(-0.01, 0.03), randf_range(0.0, 0.04)), 2, Color("b8ab92"), 0.0040, 0.6)


func _work_heat(delta: float, dir: Vector3) -> void:
	_glow.visible = true
	_glow.position = _point + _normal * 0.03
	_glow.light_energy = 0.5 + 0.08 * sin(_wiggle * 31.0)
	_sfx.loop("heat", 1.0)
	if gb.covered(ShellCover.ICE) <= 0.0:
		_say_once("Eritecek buz yok.")
		return
	gb.work_cover(dir, HEAT_RATE * delta, 30.0)
	working.emit("heat_gun", 1.0 - gb.covered(ShellCover.ICE))
	_tick -= delta
	if _tick <= 0.0 and not gb.instant:
		_tick = 0.16
		# a drop runs down and dries on the mat
		var foot := Vector3(_point.x, gb.surface_y + 0.001, _point.z) + Vector3(_normal.x, 0, _normal.z) * 0.01
		gb.crumbs.mote(_point, foot, Color("bcd3db"), 0.0017, 0.3, 0.4)


## The listener ticks faster the nearer the hidden spot; held there it draws a
## chalk ring round it.
func _work_probe(delta: float, dir: Vector3) -> void:
	if gb.shell != "demir_murdum":
		_say_once("Burada dinleyecek damar yok.")
		return
	if gb.active.has_meta("found"):
		_say_once("Nokta işaretli. Şimdi vur.")
		return
	var off := rad_to_deg(dir.angle_to(gb.sweet_dir())) / gb.sweet_tolerance_deg()
	var near := clampf(1.0 - off / 2.6, 0.0, 1.0)
	_tick -= delta
	if _tick <= 0.0:
		_tick = lerpf(0.55, 0.07, near)
		_sfx.tick(0.8 + 0.7 * near)
		gb._probe_fx(dir)
	progress = minf(1.0, progress + delta / PROBE_TIME) if off < 0.55 else maxf(0.0, progress - delta * 2.0)
	working.emit("probe", maxf(near * 0.6, progress))
	if progress >= 1.0:
		gb.active.set_meta("found", true)
		gb.mark_found()
		_sfx.found()
		gb.said.emit("Buldum. Damar burada inceliyor.")
		progress = 0.0


func _work_drill(delta: float, dir: Vector3) -> void:
	if gb.shell != "demir_murdum":
		_say_once("Matkap bu kabuğu dağıtır, onu demir damarlıda kullan.")
		return
	if gb.active.has_meta("drilled"):
		_say_once("Kılavuz delik açık. Çekiçle devam et.")
		return
	_sfx.loop("drill", 0.92 + 0.16 * progress)
	if not gb.is_sweet_dir(dir):
		progress = minf(0.3, progress + delta * 0.5)
		working.emit("drill", progress)
		if progress >= 0.3:
			_say_once("Burada kabuk kalın. Damarı ara.")
		return
	progress = minf(1.0, progress + delta / DRILL_TIME)
	working.emit("drill", progress)
	_tick -= delta
	if _tick <= 0.0 and not gb.instant:
		_tick = 0.05
		gb.crumbs.chip(_point, _normal * 0.35 + Vector3(randf_range(-0.2, 0.2), randf_range(0.0, 0.3), randf_range(0.0, 0.2)), 0.0008, Color("9e4b49"), 0.8, 0.9)
	if progress >= 1.0:
		gb.active.set_meta("drilled", true)
		gb.mark_drilled(dir)
		gb.push_crack(dir)
		_sfx.stop_all()
		gb.said.emit("Delik açıldı, çatlak yürüdü.")
		progress = 0.0


## The fork needs no button: it answers as soon as it is over the humming stone.
func _sings() -> bool:
	return held == "fork" and seated and gb.input_enabled and gb.shell == GeodeBench.MEMORY and gb.state == GeodeBench.State.IDLE and (_idle < SINGS_ON or nearness > 0.7)


## Two tones sound together: the stone's own and the fork's. The nearer they
## are the slower they beat; held still on the note the lines light up. Whoever
## searches for long sees the place glimmer on the stone.
func _work_fork(delta: float) -> void:
	if gb.shell != GeodeBench.MEMORY:
		_say_once("Bu taştan ses gelmiyor.")
		return
	var off := absf(tone - target_tone)
	_idle += delta
	_searched += delta
	_sfx.sing(tone, target_tone)
	var near := clampf(1.0 - maxf(0.0, off - NOTE_GAP) / 0.35, 0.0, 1.0)
	nearness = near
	progress = minf(1.0, progress + delta / NOTE_TIME) if off <= NOTE_GAP else maxf(0.0, progress - delta * 0.8)
	_set_song(0.15 + 0.85 * near * near + 0.35 * progress + 0.12 * notes, 1.0 - near)
	_set_place(maxf(near * near * near, clampf((_searched - SHOW_AFTER) / SHOW_IN, 0.0, 1.0)))
	working.emit("fork", progress)
	if progress >= 1.0:
		progress = 0.0
		notes += 1
		_sfx.found()
		if notes >= NOTES:
			_set_song(1.4, 0.0)
			release()
			gb.open_memory_stone()
		else:
			_new_note()
			gb.said.emit("Bir ses tuttu. %s" % ("İki tane daha var, başka yerlerde." if notes == 1 else "Son bir ses kaldı."))
		gb.geode_changed.emit()


func _new_note() -> void:
	var last := target_tone
	_searched = 0.0
	_set_place(0.0)
	for i in 20:
		target_tone = randf_range(0.12, 0.88)
		if absf(target_tone - last) > 0.22:
			return


func _say_once(text: String) -> void:
	_sfx.stop_all()
	if not _job_done:
		_job_done = true
		gb.said.emit(text)


func _set_song(glow: float, beat: float) -> void:
	for m in _song:
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("beat", beat)


## Lights the strip of the stone the note sits in.
func _set_place(k: float) -> void:
	if _song.is_empty() or gb.active == null:
		return
	var r: float = gb.active.get_meta("radius")
	var mid := gb._world(gb.active.position + Vector3((target_tone - 0.5) * 1.7 * r, 0, 0))
	for m in _song:
		m.set_shader_parameter("place", mid)
		m.set_shader_parameter("across", gb.global_transform.basis.x.normalized())
		m.set_shader_parameter("wide", NOTE_GAP * 1.7 * r)
		m.set_shader_parameter("shown", k)


## A new geode lies on the mat (or its cover changed).
func _on_geode() -> void:
	if gb.active == null or gb.shell != GeodeBench.MEMORY:
		_song.clear()
		return
	if gb.active.has_meta("song"):
		return
	gb.active.set_meta("song", true)
	notes = 0
	progress = 0.0
	target_tone = 0.5
	_new_note()
	_song.clear()
	for h in ["Bottom/Shell", "Top/Shell"]:
		var mi := gb.active.get_node(h) as MeshInstance3D
		var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
		var m := ShaderMaterial.new()
		m.shader = SONG_SHADER
		m.set_shader_parameter("shell_albedo", src.albedo_texture if src else null)
		m.set_shader_parameter("glow", 0.12)
		mi.material_overlay = m
		_song.append(m)
