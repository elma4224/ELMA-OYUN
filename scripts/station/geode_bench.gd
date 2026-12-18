class_name GeodeBench
extends Node3D
## Hands-on geode cracking on the work mat, three blows by hand:
##   IDLE -> CRACK_1 -> CRACK_2 -> OPENING -> REVEALED -> COLLECTING -> IDLE
## Each press (left click on the active geode, or Space/Enter) sets the chisel
## on the geode's seam and the hammer strikes it. The mineral is rolled from
## Minerals' weight table when cracking starts, so the faint glow seen through
## the second crack already belongs to the stone inside. On the third blow the
## shell splits: the lid flips over to the right, the bottom half leans a little
## to the left with its inside toward the viewer, and the whole stone resting in
## it lifts slightly and settles back. One more press sends the stone into the
## sorting tray, the empty halves shrink away and the next closed geode rolls
## in from the queue at the back.
## This node must sit at the room origin: it works in the room's coordinates.

signal geode_hit(stage: int, rarity_tier: String, world_pos: Vector3)
signal geode_opened(mineral_id: String, rarity_tier: String, world_pos: Vector3)
signal mineral_collected(mineral_id: String, rarity_tier: String)
signal state_changed(new_state: int)

enum State { IDLE, CRACK_1, CRACK_2, OPENING, REVEALED, COLLECTING }

# --- tuning: every duration and strength lives here ---------------------------
@export_group("Timing (seconds)")
@export var lift_time := 0.12          ## hammer raise and chisel placement (ease-out)
@export var strike_time := 0.075       ## hammer coming down (ease-in)
@export var hitstop := 0.03            ## freeze at the moment of impact
@export var hitstop_rare := 0.07       ## third blow on a rare / very rare stone
@export var return_time := 0.18        ## tools back to rest (ease-out)
@export var squash_time := 0.16        ## geode squash, wobble and recovery
@export var open_time := 0.3           ## the two halves lean aside and settle
@export var reveal_time := 0.35        ## stone lifts in the open shell and settles (soft overshoot)
@export var reveal_up_part := 0.4      ## share of reveal_time spent rising
@export var chip_life_min := 0.6       ## crumbs fade out within min..max
@export var chip_life_max := 0.9
@export var halo_time := 0.6           ## dust halo / sparkles / warm ring
@export var collect_time := 0.65       ## stone arcs into the sorting tray
@export var halves_fade_time := 0.45
@export var roll_time := 0.8           ## next geode rolls onto the mat
@export var queue_shift_time := 0.45
@export var drop_time := 0.55          ## a fresh geode drops in at the back
@export var shake_time := 0.15         ## camera micro shake decay

@export_group("Strength")
@export var windup_deg := 28.0         ## how far the hammer swings back
@export var squash := 0.06             ## 5-8 % squash on impact
@export var wobble_deg := 3.0          ## sideways wobble on impact
@export var shake_pos := 0.003         ## camera micro shake, metres
@export var shake_deg := 0.25          ## camera micro shake, degrees (keep < 0.3)
@export var hint_glow := 0.35          ## inner glow at CRACK_2 (low, never neon)
@export var reveal_rise := 0.02        ## how high the stone lifts in the shell before settling, metres
@export var reveal_pop := 0.08         ## brief size overshoot while it lifts
@export var stone_size := 0.55         ## stone size, in geode radii
@export var bowl_shift := 0.45         ## bottom half (with the stone) moves left, in geode radii
@export var bowl_tilt_deg := 10.0      ## and leans left
@export var lid_spread := 2.0          ## top half lands this far right, in geode radii
@export var lid_tilt_deg := 22.0       ## and leans right
@export var halves_face_deg := 16.0    ## both halves tip toward the viewer to show the inside

@export_group("Sound")
@export var sound_enabled := true:
	set(v):
		sound_enabled = v
		if _sfx:
			_sfx.enabled = v

## Finish every step at once without animation (tests, fast-forward).
var instant := false

# Tool geometry, in each tool's own space (see BenchProps.hammer / chisel).
const CHISEL_TIP := Vector3(-0.125, 0.018, 0.0)
const CHISEL_BUTT := Vector3(0.08, 0.018, 0.0)
const HAMMER_FACE := Vector3(-0.17, 0.035, 0.099)
const HAMMER_GRIP := Vector3(0.18, 0.034, 0.0)
## Side of the geode the chisel is set against (toward the viewer, left).
const CHISEL_SIDE := Vector3(-0.55, 0.0, 0.83)
const CRACK_COL := StationMats.CHARCOAL
const DUST_A := StationMats.ROCK
const DUST_B := StationMats.ROCK_RIM

var state := State.IDLE
var active: Node3D                      # closed geode on the mat
var queue: Array[Node3D] = []           # closed geodes waiting at the back
var mineral: StringName = &""           # rolled when cracking starts
var specimen: Node3D

var hammer: Node3D
var chisel: Node3D
var tray: Node3D
var surface_y := 0.0                    # top of the work mat
var bench_y := 0.0                      # top of the bench (the queue rests here)
var slot := Vector3.ZERO                # active geode position on the mat (x, z)
var queue_slots: Array[Vector3] = []

var _hammer_rest: Transform3D
var _chisel_rest: Transform3D
var _anims := 0
var _busy := false
var _pending := false
var _rng := RandomNumberGenerator.new()
var _seed := 500
var _sfx: GeodeSfx
var _click: StaticBody3D
var _shake_tween: Tween
var _cam_base: Transform3D


func setup(p_hammer: Node3D, p_chisel: Node3D, p_tray: Node3D, p_surface_y: float, p_bench_y: float, p_slot: Vector3, p_queue: Array, seed_value := 1) -> void:
	hammer = p_hammer
	chisel = p_chisel
	tray = p_tray
	surface_y = p_surface_y
	bench_y = p_bench_y
	slot = p_slot
	for q in p_queue:
		queue_slots.append(q)
	_rng.seed = seed_value
	_seed = seed_value * 100
	_hammer_rest = hammer.transform
	_chisel_rest = chisel.transform
	_sfx = GeodeSfx.new()
	_sfx.name = "Sfx"
	_sfx.enabled = sound_enabled
	add_child(_sfx)
	_click = StaticBody3D.new()
	_click.name = "ClickArea"
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.1
	shape.shape = sphere
	_click.add_child(shape)
	_click.position = Vector3(slot.x, surface_y + 0.07, slot.z)
	add_child(_click)
	active = _new_geode(Vector3(slot.x, 0, slot.z), surface_y)
	for q in queue_slots:
		queue.append(_new_geode(q, bench_y))


func is_busy() -> bool:
	return _busy


## One press: strike, or collect the revealed stone. Presses that arrive while
## an animation runs fold into one queued press, so the tools never pile up.
func press() -> void:
	if _busy:
		_pending = true
		return
	match state:
		State.IDLE:
			_start_cracking()
			_strike(1)
		State.CRACK_1:
			_strike(2)
		State.CRACK_2:
			_strike(3)
		State.REVEALED:
			_collect()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var from := cam.project_ray_origin(event.position)
		var to := from + cam.project_ray_normal(event.position) * 10.0
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		if hit and hit.collider == _click:
			get_viewport().set_input_as_handled()
			press()
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		press()


func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)


func _tier() -> String:
	return Minerals.rarity_tier(mineral)


# --- geodes -------------------------------------------------------------------

## A closed geode: two shell halves meeting at the seam plane (the node origin).
func _new_geode(pos: Vector3, rest_y: float) -> Node3D:
	_seed += 1
	var radius := _rng.randf_range(0.058, 0.068)
	var g := Node3D.new()
	g.name = "Geode"
	g.set_meta("radius", radius)
	g.set_meta("seed", _seed)
	var shell := MeshKit.geode_half(radius, _seed)
	var bottom := Node3D.new()
	bottom.name = "Bottom"
	g.add_child(bottom)
	MeshKit.add_mesh(bottom, shell, StationMats.stone(), Vector3.ZERO, "Shell")
	var top := Node3D.new()
	top.name = "Top"
	g.add_child(top)
	var mirror := Node3D.new()
	mirror.name = "Mirror"
	mirror.scale = Vector3(1, -1, 1)     # the same shell mirrored: the seams match exactly
	top.add_child(mirror)
	MeshKit.add_mesh(mirror, shell, StationMats.stone(), Vector3.ZERO, "Shell")
	add_child(g)
	g.position = pos
	MeshKit.rest_on(g, rest_y)
	return g


func _half(g: Node3D, which: String) -> Node3D:
	return g.get_node(which) as Node3D


static func _band(rim: PackedVector3Array, y0: float, y1: float, grow: float, col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rim.size():
		var a := rim[j] * grow
		var b := rim[(j + 1) % rim.size()] * grow
		MeshKit._poly(st, [a + Vector3(0, y0, 0), b + Vector3(0, y0, 0), b + Vector3(0, y1, 0), a + Vector3(0, y1, 0)], col, (a + b) * 0.5)
	return st.commit()


func _matte(col: Color, rough := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	m.roughness = rough
	return m


func _start_cracking() -> void:
	mineral = Minerals.roll(_rng)
	var g := active
	var r: float = g.get_meta("radius")
	specimen = Minerals.specimen(mineral, r * stone_size, _rng.randi())
	var bottom := _half(g, "Bottom")
	bottom.add_child(specimen)
	specimen.rotation.y = _rng.randf_range(0.0, TAU)
	_rest_in_shell(specimen, r, g.get_meta("seed"))   # hidden until the shell opens


## Sets `sp` (centred in the bottom shell) down onto the shell's hollow: the
## lowest height at which no vertex dips below the inside surface.
func _rest_in_shell(sp: Node3D, r: float, seed_value: int) -> void:
	var tris := MeshKit.geode_inner_tris(r, seed_value)
	sp.position = Vector3.ZERO
	var need := -INF
	for v in MeshKit.points(sp):
		var h := MeshKit.height_on(tris, v.x, v.z)
		if is_finite(h):
			need = maxf(need, h - v.y)
	sp.position.y = need


func _remove(g: Node3D, path: String) -> void:
	var n := g.get_node_or_null(path)
	if n:
		n.get_parent().remove_child(n)
		n.free()


# --- strikes ------------------------------------------------------------------

## Chisel hold pose on the seam and the hammer poses for one blow.
func _plan(g: Node3D) -> Dictionary:
	var rim := MeshKit.geode_rim(g.get_meta("radius"), g.get_meta("seed"))
	var side := CHISEL_SIDE.normalized()
	var reach := 0.0
	for p in rim:
		reach = maxf(reach, p.dot(side))
	var tip_at := g.position + side * (reach + 0.004) + Vector3(0, 0.002, 0)
	var tdir := (-side * 0.6 + Vector3.DOWN * 0.8).normalized()
	var cx := -tdir
	var cy := (Vector3.UP - cx * Vector3.UP.dot(cx)).normalized()
	var cb := Basis(cx, cy, cx.cross(cy))
	var hold := Transform3D(cb, tip_at - cb * CHISEL_TIP)
	var butt := hold * CHISEL_BUTT
	var hz := tdir
	var hint := Vector3(0.8, 0.25, 0.6)   # handle toward the right hand of the viewer
	var hx := (hint - hz * hint.dot(hz)).normalized()
	var hb := Basis(hx, hz.cross(hx), hz)
	var strike := Transform3D(hb, butt - tdir * 0.002 - hb * HAMMER_FACE)
	var grip := strike * HAMMER_GRIP
	return {
		"hold": hold,
		"jolt": Transform3D(cb, hold.origin + tdir * 0.003),
		"strike": strike,
		"windup": _about(strike, grip, hb.y, -deg_to_rad(windup_deg)),
		"lift": _about(strike, grip, hb.y, -deg_to_rad(windup_deg) * 0.8),
		"contact": tip_at,
		"side": side,
	}


static func _about(t: Transform3D, pivot: Vector3, axis: Vector3, ang: float) -> Transform3D:
	var r := Basis(axis.normalized(), ang)
	return Transform3D(r * t.basis, pivot + r * (t.origin - pivot))


func _strike(stage: int) -> void:
	_begin()
	var plan := _plan(active)
	if instant:
		_impact(stage, plan)
		if stage == 3:
			_open(active)
		_end()
		return
	var pause := hitstop_rare if stage == 3 and _tier() in ["rare", "very_rare"] else hitstop
	var tw := create_tween()
	tw.tween_property(chisel, "transform", plan["hold"], lift_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(hammer, "transform", plan["windup"], lift_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(hammer, "transform", plan["strike"], strike_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_impact.bind(stage, plan))
	tw.tween_property(chisel, "transform", plan["jolt"], minf(0.03, pause))
	tw.tween_interval(maxf(pause - 0.03, 0.0))
	if stage == 3:
		tw.tween_callback(func() -> void: _open(active))   # it splits once the freeze ends
	# back to rest: the hammer clears the geode with a short lift, then both settle
	var strike_xf: Transform3D = plan["strike"]
	var lift_xf: Transform3D = plan["lift"]
	var back := func(t: float) -> void:
		if t < 0.35:
			hammer.transform = strike_xf.interpolate_with(lift_xf, ease(t / 0.35, 0.5))
		else:
			# arc up and toward the viewer, clear of the opening halves
			var u := (t - 0.35) / 0.65
			var xf := lift_xf.interpolate_with(_hammer_rest, ease(u, -1.6))
			xf.origin += Vector3(0.0, 0.09, 0.04) * sin(PI * u)
			hammer.transform = xf
	tw.tween_method(back, 0.0, 1.0, return_time)
	tw.parallel().tween_property(chisel, "transform", _chisel_rest, return_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_end)


func _impact(stage: int, plan: Dictionary) -> void:
	var g := active
	var r: float = g.get_meta("radius")
	var rim := MeshKit.geode_rim(r, g.get_meta("seed"))
	var contact: Vector3 = plan["contact"]
	var side: Vector3 = plan["side"]
	match stage:
		1:
			_set_state(State.CRACK_1)
			MeshKit.add_mesh(g, _band(rim, -0.0025, 0.0025, 1.012, CRACK_COL), _matte(Color.WHITE), Vector3.ZERO, "CrackBand")
			_sfx.play_hit(1)
			_chips(contact, side, _rng.randi_range(6, 10), 0.004, 0.008)
		2:
			_set_state(State.CRACK_2)
			_remove(g, "CrackBand")
			# the seam opens a few millimetres: two dark lips and a faint inner glow
			MeshKit.add_mesh(_half(g, "Bottom"), _band(rim, -0.004, 0.0, 1.014, CRACK_COL), _matte(Color.WHITE), Vector3.ZERO, "LipLow")
			MeshKit.add_mesh(_half(g, "Top"), _band(rim, 0.0, 0.004, 1.014, CRACK_COL), _matte(Color.WHITE), Vector3.ZERO, "LipHigh")
			var top := _half(g, "Top")
			top.position.y = 0.0035
			top.rotation.z = deg_to_rad(1.2)
			var tone := Minerals.hint_color(mineral)
			var glow := StandardMaterial3D.new()
			glow.albedo_color = tone.darkened(0.2)
			glow.roughness = 0.4
			glow.emission_enabled = true
			glow.emission = tone
			glow.emission_energy_multiplier = hint_glow
			MeshKit.add_mesh(g, _band(rim, -0.0025, 0.006, 0.985, Color.WHITE), glow, Vector3.ZERO, "Hint")
			_sfx.play_hit(2)
			_chips(contact, side, _rng.randi_range(8, 12), 0.006, 0.011)
		3:
			_set_state(State.OPENING)
			for n in ["Hint", "Bottom/LipLow", "Top/LipHigh"]:
				_remove(g, n)
			_sfx.play_split()
			_chips(contact, side, _rng.randi_range(8, 12), 0.005, 0.01)
	if stage < 3:
		_squash(g)
	_shake()
	geode_hit.emit(stage, _tier(), _world(contact))


## Third blow: the stone pops up out of the shell while the halves part: the
## top flips over to the right, the bottom leans to the left, both seated on
## the mat, and the stone settles on the mat between them.
func _open(g: Node3D) -> void:
	_begin()
	var r: float = g.get_meta("radius")
	var floor_y := surface_y - g.position.y          # the mat, in geode space
	var face := deg_to_rad(halves_face_deg)
	var b_tilt := deg_to_rad(bowl_tilt_deg)
	var t_tilt := deg_to_rad(lid_tilt_deg)
	var bottom := _half(g, "Bottom")
	var top := _half(g, "Top")
	var sp := specimen                                 # stays in the bottom shell
	var b_start := bottom.transform
	var t_start := top.transform
	var b_rot := func(e: float) -> Basis:
		return Basis(Vector3.RIGHT, face * e) * Basis(Vector3.BACK, b_tilt * e)
	var t_rot := func(e: float) -> Basis:
		return Basis(Vector3.RIGHT, face * e) * Basis(Vector3.BACK, -t_tilt * e) * Basis(Vector3.FORWARD, PI * e)
	var b_end := _seated(bottom, b_rot.call(1.0) * b_start.basis, Vector3(-r * bowl_shift, 0, 0), floor_y)
	var t_end := _seated(top, t_rot.call(1.0) * t_start.basis, Vector3(r * lid_spread, 0, 0), floor_y)
	var s_rest := sp.transform
	var stone_at := g.transform * (b_end * s_rest.origin)
	var spin := deg_to_rad(25.0)
	var up := clampf(reveal_up_part, 0.05, 0.95)
	var move_bottom := func(t: float) -> void:
		var e := ease(t, -1.6)
		bottom.transform = Transform3D(b_rot.call(e) * b_start.basis, b_start.origin.lerp(b_end.origin, e))
	var move_top := func(t: float) -> void:
		var e := ease(t, -1.6)
		top.transform = Transform3D(t_rot.call(e) * t_start.basis, t_start.origin.lerp(t_end.origin, e) + Vector3(0, sin(PI * t) * r * 0.9, 0))
	# the stone lifts a little in its shell, turning to catch the lamp, then settles
	var rise := func(t: float) -> void:
		var lift: float
		var turn: float
		if t < up:
			lift = ease(t / up, 0.5)
			turn = 1.0 - ease(t / up, 0.6)
		else:
			lift = 1.0 - ease((t - up) / (1.0 - up), -2.0)
			turn = 0.0
		sp.transform = Transform3D(Basis(Vector3.UP, -spin * turn) * s_rest.basis, s_rest.origin + Vector3(0, reveal_rise * lift, 0))
		sp.scale = Vector3.ONE * (1.0 + reveal_pop * sin(PI * t))
	if instant:
		move_top.call(1.0)
		move_bottom.call(1.0)
		_opened(stone_at)
		rise.call(1.0)
		_set_state(State.REVEALED)
		_end()
		return
	var tw := create_tween()
	tw.tween_method(move_top, 0.0, 1.0, open_time)
	tw.parallel().tween_method(move_bottom, 0.0, 1.0, open_time)
	tw.parallel().tween_method(rise, 0.0, 1.0, reveal_time)
	tw.parallel().tween_callback(_opened.bind(stone_at)).set_delay(reveal_time * up)
	tw.tween_callback(_set_state.bind(State.REVEALED))
	tw.tween_callback(_end)


## Where `node` must sit for its lowest vertex to touch `floor_y`, given a basis.
func _seated(node: Node3D, basis: Basis, at: Vector3, floor_y: float) -> Transform3D:
	var keep := node.transform
	node.transform = Transform3D(basis, at)
	var low := MeshKit.lowest_y(node)
	node.transform = keep
	return Transform3D(basis, Vector3(at.x, at.y + floor_y - low, at.z))


func _opened(stone_at: Vector3) -> void:
	var tier := _tier()
	_sfx.play_chime(tier)
	_rarity_fx(stone_at, tier)
	geode_opened.emit(String(mineral), tier, _world(stone_at))


# --- collecting ---------------------------------------------------------------

func _collect() -> void:
	_begin()
	_set_state(State.COLLECTING)
	var g := active
	var sp := specimen
	var id := mineral
	var tier := _tier()
	# the stone moves out of the shell, keeping its place
	var xf := _local(sp)
	sp.get_parent().remove_child(sp)
	add_child(sp)
	sp.transform = xf
	var k := _rng.randi_range(0, 5)
	var target := tray.transform * Vector3((k % 3 - 1) * 0.32 / 3.0, 0.045, (0.5 if k >= 3 else -0.5) * 0.105)
	var sp_start := sp.position
	var arc := func(t: float) -> void:
		var e := ease(t, -1.6)
		sp.position = sp_start.lerp(target, e) + Vector3(0, sin(PI * t) * 0.15, 0)
		sp.scale = Vector3.ONE * maxf(0.01, 1.0 - ease(t, 2.2))
	# the empty halves slide apart a little and shrink away
	var halves := [_half(g, "Bottom"), _half(g, "Top")]
	var h_start := [halves[0].position, halves[1].position]
	var fade := func(t: float) -> void:
		for i in 2:
			var h: Node3D = halves[i]
			var p: Vector3 = h_start[i]
			h.position = p + Vector3(signf(p.x) if p.x != 0.0 else 1.0, 0, 0) * 0.04 * t
			h.scale = Vector3.ONE * maxf(0.01, 1.0 - t)
	# the next closed geode rolls from the queue onto the mat
	var next: Node3D = queue.pop_front()
	var n_start := next.position
	var n_end := Vector3(slot.x, next.position.y + (surface_y - bench_y), slot.z)
	var move := Vector3(n_end.x - n_start.x, 0, n_end.z - n_start.z)
	var roll_axis := Vector3.UP.cross(move.normalized())
	var roll := func(t: float) -> void:
		var e := smoothstep(0.0, 1.0, t)
		next.position = n_start.lerp(n_end, e) + Vector3(0, sin(PI * e) * 0.035, 0)
		next.basis = Basis(roll_axis, TAU * e)
	# the rest of the queue moves up and a fresh geode drops in at the back
	var q_start := []
	for q in queue:
		q_start.append(q.position)
	var fresh := _new_geode(queue_slots[queue_slots.size() - 1], bench_y)
	var fresh_y := fresh.position.y
	fresh.scale = Vector3.ONE * 0.01
	var shift := func(t: float) -> void:
		var e := smoothstep(0.0, 1.0, t)
		for i in queue.size():
			var p: Vector3 = q_start[i]
			queue[i].position = p.lerp(Vector3(queue_slots[i].x, p.y, queue_slots[i].z), e) + Vector3(0, sin(PI * e) * 0.02, 0)
	var drop := func(t: float) -> void:
		fresh.scale = Vector3.ONE
		fresh.position.y = fresh_y + 0.12 * (1.0 - _bounce(t))
	var done := func() -> void:
		mineral_collected.emit(String(id), tier)
		_dispose(sp)
		_dispose(g)
		queue.append(fresh)
		next.basis = Basis()
		active = next
		specimen = null
		mineral = &""
		_set_state(State.IDLE)
		_end()
	if instant:
		for f in [arc, fade, roll, shift, drop]:
			f.call(1.0)
		done.call()
		return
	var tw := create_tween()
	tw.tween_method(arc, 0.0, 1.0, collect_time)
	tw.parallel().tween_method(fade, 0.0, 1.0, halves_fade_time).set_delay(0.15)
	tw.parallel().tween_method(roll, 0.0, 1.0, roll_time).set_delay(0.3)
	tw.parallel().tween_method(shift, 0.0, 1.0, queue_shift_time).set_delay(0.5)
	tw.parallel().tween_method(drop, 0.0, 1.0, drop_time).set_delay(0.75)
	tw.tween_callback(done)


static func _bounce(t: float) -> float:
	var n := 7.5625
	var d := 2.75
	if t < 1.0 / d:
		return n * t * t
	if t < 2.0 / d:
		t -= 1.5 / d
		return n * t * t + 0.75
	if t < 2.5 / d:
		t -= 2.25 / d
		return n * t * t + 0.9375
	t -= 2.625 / d
	return n * t * t + 0.984375


# --- feedback -----------------------------------------------------------------

## Matte stone crumbs that hop onto the mat and fade within chip_life_min..max.
func _chips(at: Vector3, side: Vector3, n: int, size_min: float, size_max: float) -> void:
	if instant:
		return
	var base_ang := atan2(side.z, side.x)
	for i in n:
		var cr := _rng.randf_range(size_min, size_max)
		var col: Color = DUST_A if i % 2 == 0 else DUST_B
		var ang := base_ang + _rng.randf_range(-1.3, 1.3)
		var dist := _rng.randf_range(0.03, 0.09)
		_crumb(at, Vector3(at.x + cos(ang) * dist, surface_y + cr * 0.6, at.z + sin(ang) * dist), cr, col)


func _crumb(from: Vector3, land: Vector3, cr: float, col: Color) -> void:
	var chip := MeshKit.add_mesh(self, MeshKit.faceted_rock(cr, _rng.randi(), col, 0.8, 2, 4, 0.25), StationMats.stone(), from, "Chip")
	var spin := Vector3(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8), 0)
	var hop := func(t: float) -> void:
		chip.position = from.lerp(land, t) + Vector3(0, sin(PI * t) * 0.025, 0)
		chip.rotation = spin * t
	var life := _rng.randf_range(chip_life_min, chip_life_max)
	var tw := create_tween()
	tw.tween_method(hop, 0.0, 1.0, 0.26)
	tw.tween_property(chip, "scale", Vector3.ONE * 0.01, life - 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(chip.queue_free)


## Calm rarity cue at the opening:
##   common    - a clean ring of stone dust
##   uncommon  - plus a few small sparkles in the stone's colour
##   rare+     - plus a faint warm dust ring spreading over the mat
## `stone` is where the stone rests in its open shell.
func _rarity_fx(stone: Vector3, tier: String) -> void:
	if instant:
		return
	var r: float = active.get_meta("radius")
	var foot := Vector3(stone.x, surface_y, stone.z)      # under the open shell
	var n := 10
	for i in n:
		# around the shell's left, front and back: the lid lies on the right
		var a := lerpf(0.45 * PI, 1.55 * PI, (i + 0.5) / n) + _rng.randf_range(-0.1, 0.1)
		var cr := _rng.randf_range(0.003, 0.006)
		var d := r * _rng.randf_range(1.2, 1.5)
		var land := foot + Vector3(cos(a) * d, cr * 0.6, sin(a) * d)
		_crumb(stone + Vector3(0, 0.015, 0), land, cr, DUST_A if i % 2 == 0 else DUST_B)
	if tier == "common":
		return
	var tone := Minerals.hint_color(mineral)
	for i in 5:
		var spark := SphereMesh.new()
		spark.radius = 0.0035
		spark.height = 0.007
		spark.radial_segments = 6
		spark.rings = 3
		var m := StandardMaterial3D.new()
		m.albedo_color = tone
		m.emission_enabled = true
		m.emission = tone
		m.emission_energy_multiplier = 0.8
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var a := TAU * i / 5.0 + _rng.randf()
		var p0 := stone + Vector3(cos(a) * 0.025, 0.02, sin(a) * 0.025)
		var s := MeshKit.add_mesh(self, spark, m, p0, "Sparkle")
		var p1 := p0 + Vector3(cos(a) * 0.03, _rng.randf_range(0.05, 0.08), sin(a) * 0.03)
		var tw := create_tween()
		tw.tween_property(s, "position", p1, halo_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(m, "albedo_color:a", 0.0, halo_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(s.queue_free)
	if tier == "uncommon":
		return
	var ring := TorusMesh.new()
	ring.inner_radius = r * 1.05
	ring.outer_radius = r * 1.05 + 0.008
	ring.rings = 32
	ring.ring_segments = 4
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(StationMats.LAMP_AMBER, 0.45)
	rm.emission_enabled = true
	rm.emission = StationMats.LAMP_AMBER
	rm.emission_energy_multiplier = 0.5
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var halo := MeshKit.add_mesh(self, ring, rm, foot + Vector3(0, 0.004, 0), "WarmRing")
	halo.scale = Vector3(1.0, 0.15, 1.0)
	var tw := create_tween()
	tw.tween_property(halo, "scale", Vector3(2.2, 0.15, 2.2), halo_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rm, "albedo_color:a", 0.0, halo_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(halo.queue_free)


## Squash and a small damped sideways wobble; always ends exactly at rest.
func _squash(g: Node3D) -> void:
	if instant:
		return
	var w := deg_to_rad(wobble_deg)
	var base_y := g.position.y
	var low := MeshKit.lowest_y(g) - base_y            # keeps the bottom on the mat
	var f := func(t: float) -> void:
		var k := (1.0 - t)
		var s := squash * k * cos(t * PI * 2.0)
		g.scale = Vector3(1.0 + s * 0.6, 1.0 - s, 1.0 + s * 0.6)
		g.position.y = base_y + low * s
		g.rotation = Vector3(0, 0, w * k * sin(t * PI * 3.0))
	var tw := create_tween()
	tw.tween_method(f, 0.0, 1.0, squash_time)
	tw.tween_callback(func() -> void:
		g.scale = Vector3.ONE
		g.position.y = base_y
		g.rotation = Vector3.ZERO)


## Tiny, quickly damped camera nudge (a few millimetres, under 0.3 degrees).
func _shake() -> void:
	if instant or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
		cam.transform = _cam_base
	_cam_base = cam.transform
	var base := _cam_base
	var dir := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
	var f := func(t: float) -> void:
		var k := (1.0 - t) * sin(t * PI * 5.0)
		var rot := Basis(base.basis.x.normalized(), deg_to_rad(shake_deg) * k * dir.y) * Basis(base.basis.y.normalized(), deg_to_rad(shake_deg) * k * dir.x)
		cam.transform = Transform3D(rot * base.basis, base.origin + base.basis * Vector3(dir.x, dir.y, 0) * shake_pos * k)
	_shake_tween = create_tween()
	_shake_tween.tween_method(f, 0.0, 1.0, shake_time)
	_shake_tween.tween_callback(func() -> void: cam.transform = base)


# --- bookkeeping --------------------------------------------------------------

func _begin() -> void:
	_anims += 1
	_busy = true


func _end() -> void:
	_anims = maxi(_anims - 1, 0)
	if _anims > 0:
		return
	_busy = false
	if _pending:
		_pending = false
		press()


## Transform of a descendant node in this node's space.
func _local(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != self:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _world(p: Vector3) -> Vector3:
	return global_transform * p if is_inside_tree() else transform * p


func _dispose(n: Node) -> void:
	if n.get_parent():
		n.get_parent().remove_child(n)
	if n.is_inside_tree():
		n.queue_free()
	else:
		n.free()
