class_name GeodeBench
extends Node3D
## Hands-on geode cracking on the work mat.
##   IDLE -> CRACKING (blow 1 .. max_hits-1) -> OPENING -> REVEALED -> COLLECTING -> IDLE
## Geodes come in four shells (SHELLS). Each has its own colours and pattern,
## needs its own number of good blows (max_hits) and holds stones from its own
## weighted pool. Every geode has a sweet spot on the side that faces the
## viewer. A blow there (HIT_SWEET) moves the crack on; a blow on the thick
## plain shell (HIT_MISS) only chips it and costs integrity, which sets the
## quality of the stone that comes out (QUALITY). Two misses in a row still
## move the crack on, so the player is never stuck.
## Left click strikes where the cursor is on the geode; Space always strikes
## the sweet spot. The chisel is set on the struck point and the hammer hits
## its butt. The mineral is rolled from the shell's pool when cracking starts,
## so the glow that leaks out one blow before the opening already belongs to
## the stone inside. When it opens, the lid flips over to the right, the bottom
## half leans left with its inside toward the viewer and the whole stone rests
## in it. One more press sends the stone into the sorting tray, the empty
## halves shrink away and the next closed geode rolls in from the queue.
## Which geode comes next is asked from `supply`: a dictionary {shell, dusty,
## grams, memory} from the ore bin, or {} when it is empty (then the mat stays
## bare until refill()). Without a supply the shells are rolled by weight.
## Some geodes need another tool first (BenchTools): belt dust hides the weak
## spot, an ice crust turns the chisel away, a memory stone must not be struck.
## This node must sit at the room origin: it works in the room's coordinates.

signal geode_hit(hit_index: int, max_hits: int, is_sweet_spot: bool, geode_tier: String, rarity_tier: String, world_pos: Vector3)
signal geode_opened(mineral_id: String, geode_tier: String, rarity_tier: String, integrity: int, quality_tier: String, value_multiplier: float, world_pos: Vector3)
signal mineral_collected(mineral_id: String, geode_tier: String, rarity_tier: String, integrity: int, quality_tier: String, value_multiplier: float)
signal state_changed(new_state: int)
signal geode_changed                                  ## another geode lies on the mat, or its cover changed
signal said(text: String)                             ## one short line for the player
signal memory_opened(memory_id: String, world_pos: Vector3)
signal memory_taken(memory_id: String)

enum State { IDLE, CRACKING, OPENING, REVEALED, COLLECTING }

# --- geode shells ---------------------------------------------------------------
## outer / inner / rim: shell colours. pattern + pattern_col: what tells the
## shell apart at a glance. max_hits: good blows needed. weight: chance (of 100)
## that the queue brings this shell. pool: weighted stones inside (of 100).
## sweet: how the sweet spot behaves; sweet_mult scales sweet_spot_angle_deg.
const SHELLS := {
	"standart_gri": {
		"outer": Color("74767c"), "inner": Color("55585e"), "rim": Color("a4a6ab"),
		"pattern": "seam", "pattern_col": Color("a4a6ab"),
		"max_hits": 3, "weight": 50, "sweet": "seam", "sweet_mult": 1.1,
		"pool": {&"quartz": 56, &"amethyst": 28, &"citrine": 10, &"rose_quartz": 6},
	},
	"kumtasi_kehribar": {
		"outer": Color("9c8d78"), "inner": Color("695c4c"), "rim": Color("beb09a"),
		"pattern": "cross_veins", "pattern_col": Color("c29b5b"),
		"max_hits": 4, "weight": 25, "sweet": "vein_knot", "sweet_mult": 1.0,
		"pool": {&"citrine": 36, &"rose_quartz": 36, &"turquoise": 22, &"amethyst": 6},
	},
	"arduvaz_mavi": {
		"outer": Color("4e5c6e"), "inner": Color("3d4652"), "rim": Color("8d99a6"),
		"pattern": "specks", "pattern_col": Color("7fa3b0"),
		"max_hits": 5, "weight": 15, "sweet": "wandering", "sweet_mult": 0.95,
		"pool": {&"amethyst": 20, &"turquoise": 26, &"malachite": 30, &"lapis": 24},
	},
	"demir_murdum": {
		"outer": Color("5c494e"), "inner": Color("46393d"), "rim": Color("9b8a8e"),
		"pattern": "thin_vein", "pattern_col": Color("9e4b49"),
		"max_hits": 5, "weight": 10, "sweet": "on_vein", "sweet_mult": 0.9,
		"pool": {&"malachite": 30, &"lapis": 40, &"ruby": 30},
	},
	"buz_kabuk": {
		"outer": Color("6d7f8d"), "inner": Color("4b5966"), "rim": Color("b4c6d0"),
		"pattern": "frost", "pattern_col": Color("d6e3e8"),
		"max_hits": 4, "weight": 0, "sweet": "frost", "sweet_mult": 1.0,
		"pool": {&"quartz": 18, &"rose_quartz": 26, &"turquoise": 28, &"lapis": 28},
	},
}
## The humming stone: never struck, it opens to the tuning fork (three notes).
const MEMORY := "ani_tasi"
const MEMORY_SHELL := {
	"outer": Color("544d66"), "inner": Color("3a3450"), "rim": Color("9d8fbe"),
	"pattern": "engraved", "pattern_col": Color("c8b6ea"),
	"max_hits": 3, "weight": 0, "sweet": "tone", "sweet_mult": 1.0, "pool": {},
}
const SHELL_NAMES := {
	"standart_gri": "Gri taş", "kumtasi_kehribar": "Kumtaşı", "arduvaz_mavi": "Arduvaz", "demir_murdum": "Demir damarlı",
	"buz_kabuk": "Buzlu taş", "ani_tasi": "Uğuldayan taş",
}
## Opening quality from integrity: [lowest integrity, quality tier, value multiplier].
const QUALITY := [
	[100, "kusursuz", 1.2],
	[70, "temiz", 1.0],
	[40, "catlak", 0.75],
]
## Fixed sweet spots, as [azimuth deg (0 = toward the viewer, + = right), elevation deg].
const SEAM_SPOT := Vector2(-20.0, 0.0)
const KNOT_SPOT := Vector2(15.0, 25.0)
const VEIN_SPOT := Vector2(-12.0, 14.0)
const FROST_SPOT := Vector2(-16.0, 24.0)

# --- miss mark (HIT_MISS): a small matte two-layer chisel scuff ------------------
# It lies on the shell along the hit normal: an outer dusty ring and an inner
# dark chisel notch. Dark shells get a pale dust ring; the light sandstone gets a
# darker dusty edge, a dark notch and a pale fresh chisel line. Matte, low
# specular and never glowing, so it reads under the lamp without shining.
const SCUFF_RING_RADIUS := 0.0105       # outer edge of the dust ring (m), ragged by +-20 %
const SCUFF_RING_INNER := 0.0041        # inner edge of the dust ring (m)
const SCUFF_NOTCH_RADIUS := 0.0039      # chisel notch half-width (m)
const SCUFF_NOTCH_STRETCH := 1.55       # notch length / width: a short level bite
const SCUFF_LINE_WIDTH := 0.0019        # pale chisel line on light shells (m)
const SCUFF_LINE_REACH := 0.85          # line half-length, as a share of SCUFF_RING_RADIUS
const SCUFF_LIFT := 0.0011              # ring offset out along the hit normal (m)
const SCUFF_NOTCH_LIFT := 0.0013        # notch sits just above the ring
const SCUFF_LINE_LIFT := 0.0015         # pale line sits on top of the notch
const SCUFF_ROUGH := 0.95
const SCUFF_SPECULAR := 0.1
const SCUFF_RING_COL := Color("c4beb3")         # pale dust (standart_gri, arduvaz_mavi, demir_murdum)
const SCUFF_NOTCH_COL := Color("383e46")
const SCUFF_LIGHT_SHELLS := ["kumtasi_kehribar"]
const SCUFF_RING_COL_LIGHT := Color("665849")   # darker dusty edge on the light sandstone
const SCUFF_NOTCH_COL_LIGHT := Color("594d3f")
const SCUFF_LINE_COL_LIGHT := Color("e2d9c9")   # pale fresh chisel line

# --- tuning: every tolerance, weight, duration and strength lives here ----------
@export_group("Sweet spot")
@export var sweet_spot_angle_deg := 38.0   ## how close to the sweet spot a blow must land (x shell sweet_mult)
@export var hover_probe_mult := 1.6        ## demir_murdum: cursor this many tolerances away starts probing
@export var probe_cooldown := 0.35         ## seconds between probing ticks
@export var wander_min_deg := 45.0         ## arduvaz_mavi: next spot at least this far from the last
@export var front_cone_deg := 55.0         ## sweet spots stay this close to facing the viewer
@export var sweet_glow := 0.18             ## faint warm glow on the standart_gri seam notch

@export_group("Integrity")
@export var integrity_start := 100
@export var miss_damage := 15              ## integrity lost per miss
@export var integrity_floor := 40          ## never lower: the stone always survives
@export var miss_advances_stage := false   ## every miss also moves the crack on
@export var max_consecutive_misses_before_advance := 2

@export_group("Timing (seconds)")
@export var lift_time := 0.12          ## hammer raise and chisel placement (ease-out)
@export var strike_time := 0.075       ## hammer coming down (ease-in)
@export var hitstop := 0.03            ## freeze at a sweet-spot blow
@export var hitstop_rare := 0.07       ## the opening blow on a rare / very rare stone
@export var miss_hitstop := 0.0        ## a miss does not freeze
@export var return_time := 0.18        ## tools back to rest (ease-out)
@export var squash_time := 0.16        ## geode squash, wobble and recovery (sweet)
@export var vibrate_time := 0.12       ## sideways shudder (miss)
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
@export var shake_time := 0.15         ## camera micro shake decay (sweet)
@export var miss_shake_time := 0.08    ## shorter for a miss
@export var spot_fade_out := 0.12      ## arduvaz_mavi: old spot dims away
@export var spot_fade_in := 0.25       ## and the new one softly appears

@export_group("Strength")
@export var windup_deg := 28.0         ## how far the hammer swings back
@export var squash := 0.06             ## 5-8 % squash on a sweet blow
@export var wobble_deg := 3.0          ## sideways wobble on a sweet blow
@export var vibrate_dist := 0.0015     ## sideways shudder on a miss, metres
@export var shake_pos := 0.003         ## camera micro shake, metres
@export var shake_deg := 0.25          ## camera micro shake, degrees (keep < 0.3)
@export var miss_shake_mult := 0.5     ## a miss shakes the camera less
@export var hint_glow := 0.35          ## inner glow one blow before opening (low, never neon)
@export var reveal_rise := 0.02        ## how high the stone lifts in the shell before settling, metres
@export var reveal_pop := 0.08         ## brief size overshoot while it lifts
@export var stone_size := 0.62         ## stone size, in geode radii
@export var bowl_shift := 0.45         ## bottom half (with the stone) moves left, in geode radii
@export var bowl_tilt_deg := 6.0       ## and leans left
@export var lid_spread := 2.0          ## top half lands this far right, in geode radii
@export var lid_tilt_deg := 22.0       ## and leans right
@export var halves_face_deg := 26.0    ## both halves tip toward the viewer to show the inside
@export var cracked_rough_add := 0.18  ## a "catlak" stone looks this much rougher

@export_group("Sound")
@export var sound_enabled := true:
	set(v):
		sound_enabled = v
		if _sfx:
			_sfx.enabled = v

## Finish every step at once without animation (tests, fast-forward).
var instant := false

# Tool geometry, in each tool's own space (BenchProps.hammer / chisel, the
# Blender models keep these origins: tools/blender/build_workbench.py).
const CHISEL_TIP := Vector3(-0.125, 0.018, 0.0)
const CHISEL_BUTT := Vector3(0.08, 0.018, 0.0)
const HAMMER_FACE := Vector3(-0.17, 0.035, 0.099)
## Blade and shaft-end corners of the chisel (chisel space): the points that can
## touch the shell when it is set on a pit or beside a facet ridge.
const CHISEL_PROBE := [
	Vector3(-0.125, 0.0188, 0.0112), Vector3(-0.125, 0.0172, -0.0112), Vector3(-0.125, 0.0172, 0.0112), Vector3(-0.125, 0.0188, -0.0112),
	Vector3(-0.1075, 0.0205, 0.0112), Vector3(-0.1075, 0.0155, 0.0112), Vector3(-0.1075, 0.0205, -0.0112), Vector3(-0.1075, 0.0155, -0.0112),
	Vector3(-0.09, 0.0222, 0.0112), Vector3(-0.09, 0.0138, 0.0112), Vector3(-0.09, 0.0222, -0.0112), Vector3(-0.09, 0.0138, -0.0112),
	Vector3(-0.088, 0.024, 0.0), Vector3(-0.088, 0.012, 0.0), Vector3(-0.088, 0.018, 0.006), Vector3(-0.088, 0.018, -0.006),
]
const HAMMER_GRIP := Vector3(0.18, 0.034, 0.0)
## Straight at the viewer from the geode: in front and above (the camera).
const FRONT := Vector3(0.0, 0.5, 0.8660254)
## Where the arduvaz_mavi spot may wander (azimuth range, elevation range in
## degrees): the front, below the lamp-lit crown where a glint would wash out.
const WANDER_AZ := Vector2(-70.0, 70.0)
const WANDER_EL := Vector2(-5.0, 44.0)
## Physics layer of the click sphere: only the bench's own click ray looks at
## it, so the player body and the interaction ray never touch it.
const CLICK_LAYER := 1 << 4
const CRACK_COL := StationMats.CHARCOAL
const SPARK_COL := StationMats.LED_YELLOW
const MISS_DUST := Color("6b6e74")
const DECOR_LIFT := 0.0008             # crack lines sit this far off the shell
## The seam between the halves is a groove 2-3 mm deep and about 1.5 degrees
## wide. Directions closer to it than this (as sin of the elevation) aim at its
## outer edge: blows, marks and cracks sit on the shell, never down in the groove.
const SEAM_EDGE := 0.0175

var state := State.IDLE
var active: Node3D                      # closed geode on the mat
var queue: Array[Node3D] = []           # closed geodes waiting at the back
var shell := ""                         # shell of the active geode
var max_hits := 3
var hit_index := 0                      # good blows so far (and advances from misses)
var integrity := 100
var misses_in_row := 0
var mineral: StringName = &""           # rolled when cracking starts
var specimen: Node3D
var quality := ""                       # set when the geode opens
var value_multiplier := 1.0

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
var _pending := {}
var _rng := RandomNumberGenerator.new()
var _seed := 500
var _sfx: GeodeSfx
var _click: StaticBody3D
var _shake_tween: Tween
var _cam_base: Transform3D
var _last_probe := -1000.0
## Off while the player walks the room (or the camera is moving): clicks, Space,
## probing and presses are then ignored. On by default (tests, tools).
var input_enabled := true
var _scuff_mat: StandardMaterial3D

## Next geode from the ore bin: func() -> Dictionary ({} = none). Unset: rolled.
var supply := Callable()
## Free places on the sorting tray: func() -> int. Unset: always room.
var tray_room := Callable()
## Takes back a geode that was put aside while others wait in the ore bin:
## func(info). Without it such a geode is gone.
var put_back := Callable()
## Where the next stone lands: func() -> Vector3 in tray space. Unset: any compartment.
var tray_target := Callable()
var tools: BenchTools                    # tool rail and the held tool, when the room has one
var tolerance_mult := 1.0                # the player's own knack (CharacterData)
var miss_mult := 1.0
const DUST_BLOCKS := 0.3                 # with more dust than this the weak spot stays hidden
const ICE_BLOCKS := 0.2                  # with more ice than this the chisel slips
const COVER_GOES := 0.2                  # what is left below this goes by itself (the rim by the mat is hard to reach)


static func shell_data(id: String) -> Dictionary:
	return MEMORY_SHELL if id == MEMORY else SHELLS[id]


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
	_click.collision_layer = CLICK_LAYER
	_click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.13
	shape.shape = sphere
	_click.add_child(shape)
	_click.position = Vector3(slot.x, surface_y + 0.07, slot.z)
	add_child(_click)
	refill(false)


## The workshop turns hand input on only at the bench (BENCH mode). Turning it
## off drops a waiting press and settles any camera shake at once.
func set_input_enabled(on: bool) -> void:
	input_enabled = on
	if on:
		return
	_pending = {}
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam:
			cam.transform = _cam_base


func has_geode() -> bool:
	return active != null


## Fills the empty places on the mat and behind it from the supply. New ones
## drop in when `animate`. Called when the ore bin gets another geode.
func refill(animate := true) -> void:
	if _busy:
		return
	if active == null:
		if not queue.is_empty():
			active = queue.pop_front()
			active.position = Vector3(slot.x, active.position.y + surface_y - bench_y, slot.z)
			for i in queue.size():
				queue[i].position = Vector3(queue_slots[i].x, queue[i].position.y, queue_slots[i].z)
		else:
			active = _next_geode(Vector3(slot.x, 0, slot.z), surface_y)
			_drop_in(active, animate)
		if active != null:
			_activate(active)
	while active != null and queue.size() < queue_slots.size():
		var g := _next_geode(queue_slots[queue.size()], bench_y)
		if g == null:
			break
		queue.append(g)
		_drop_in(g, animate)


func _next_geode(pos: Vector3, rest_y: float) -> Node3D:
	if not supply.is_valid():
		return _new_geode(pos, rest_y)
	var info: Dictionary = supply.call()
	return null if info.is_empty() else _new_geode(pos, rest_y, info["shell"], info)


func _drop_in(g: Node3D, animate: bool) -> void:
	if g == null or not animate or instant:
		return
	var y := g.position.y
	var fall := func(t: float) -> void:
		if is_instance_valid(g):
			g.position.y = y + 0.12 * (1.0 - _bounce(t))
	fall.call(0.0)
	create_tween().tween_method(fall, 0.0, 1.0, drop_time)


## What the ore bin said about a geode: {shell, dusty, grams, memory}.
func info_of(g: Node3D) -> Dictionary:
	return g.get_meta("info", {}) if g != null else {}


## Geodes lying here that came from the supply (the game saves them with the bin).
func waiting() -> Array:
	var out := []
	for g: Node3D in ([active] if active != null else []) + queue:
		if not info_of(g).is_empty() and not (g == active and state in [State.REVEALED, State.COLLECTING, State.OPENING]):
			out.append(info_of(g))
	return out


## Whether the geode on the mat can make room for the next one: it is still
## whole and another one waits.
func can_set_aside() -> bool:
	return active != null and state == State.IDLE and not queue.is_empty()


## Whether the player has what this geode needs to be worked at all: ice wants
## the heat gun, a humming stone the fork.
func workable() -> bool:
	if active == null or tools == null:
		return true
	if shell == MEMORY:
		return "fork" in tools.owned
	return covered(ShellCover.ICE) <= ICE_BLOCKS or "heat_gun" in tools.owned


## Takes the untouched geode off the mat: back into the ore bin when others wait
## there, else to the end of the row. The next one rolls onto the mat.
func set_aside() -> bool:
	if _busy or not can_set_aside():
		return false
	_begin()
	if tools != null:
		tools.release()
		tools.knock()
	var g := active
	_remove_marker(g, false)
	var m := _move_up()
	var next: Node3D = m[0]
	var fresh: Node3D = m[1]
	var to_bin := fresh != null
	var from := g.position
	var to := Vector3(slot.x - 1.15, from.y + 0.16, slot.z - 0.30)          # out of the picture, toward the bin
	if not to_bin:
		var last := queue_slots[mini(queue.size(), queue_slots.size() - 1)]
		to = Vector3(last.x, from.y - (surface_y - bench_y), last.z)
	var axis := Vector3.UP.cross(Vector3(to.x - from.x, 0, to.z - from.z).normalized())
	var away := func(t: float) -> void:
		var e := smoothstep(0.0, 1.0, t)
		g.position = from.lerp(to, e) + Vector3(0, sin(PI * e) * 0.17, 0)
		g.basis = Basis(axis, TAU * e)
	var done := func() -> void:
		g.basis = Basis()
		if to_bin:
			if put_back.is_valid():
				put_back.call(info_of(g))
			_dispose(g)
		else:
			queue.append(g)
		if fresh:
			queue.append(fresh)
		active = next
		next.basis = Basis()
		_activate(next)
		_end()
		refill()
	if instant:
		for f: Callable in [away, m[2], m[3], m[4]]:
			f.call(1.0)
		done.call()
		return true
	var tw := create_tween()
	tw.tween_method(away, 0.0, 1.0, 0.5)
	tw.parallel().tween_method(m[2], 0.0, 1.0, roll_time).set_delay(0.12)
	tw.parallel().tween_method(m[3], 0.0, 1.0, queue_shift_time).set_delay(0.25)
	tw.parallel().tween_method(m[4], 0.0, 1.0, drop_time).set_delay(0.45)
	tw.tween_callback(done)
	return true


## What happens behind the mat when it becomes free. The next closed geode rolls
## onto it, the rest of the row moves up, a fresh one drops in at the back:
## [next, fresh, roll, shift, drop], the last three as func(t 0..1).
func _move_up() -> Array:
	var next: Node3D = queue.pop_front() if not queue.is_empty() else null
	var n_start := next.position if next else Vector3(slot.x, bench_y, slot.z - 0.01)
	var n_end := Vector3(slot.x, n_start.y + (surface_y - bench_y), slot.z)
	var move := Vector3(n_end.x - n_start.x, 0, n_end.z - n_start.z)
	var roll_axis := Vector3.UP.cross(move.normalized())
	var roll := func(t: float) -> void:
		if next == null:
			return
		var e := smoothstep(0.0, 1.0, t)
		next.position = n_start.lerp(n_end, e) + Vector3(0, sin(PI * e) * 0.035, 0)
		next.basis = Basis(roll_axis, TAU * e)
	var row := queue.duplicate()
	var q_start := []
	for q in row:
		q_start.append(q.position)
	var fresh := _next_geode(queue_slots[mini(queue.size(), queue_slots.size() - 1)], bench_y)
	var fresh_y := fresh.position.y if fresh else 0.0
	if fresh:
		fresh.scale = Vector3.ONE * 0.01
	var shift := func(t: float) -> void:
		var e := smoothstep(0.0, 1.0, t)
		for i in row.size():
			var p: Vector3 = q_start[i]
			row[i].position = p.lerp(Vector3(queue_slots[i].x, p.y, queue_slots[i].z), e) + Vector3(0, sin(PI * e) * 0.02, 0)
	var drop := func(t: float) -> void:
		if fresh == null:
			return
		fresh.scale = Vector3.ONE
		fresh.position.y = fresh_y + 0.12 * (1.0 - _bounce(t))
	return [next, fresh, roll, shift, drop]


## Lifts a geode away without opening it (a visitor took the humming stone).
func take_away(memory_id: String) -> void:
	while _busy and is_inside_tree():             # something still rolls into place
		await get_tree().process_frame
	for g: Node3D in queue.duplicate():
		if info_of(g).get("memory", "") == memory_id:
			queue.erase(g)
			_dispose(g)
	if active != null and info_of(active).get("memory", "") == memory_id and state == State.IDLE:
		_dispose(active)
		active = null
	for i in queue.size():
		queue[i].position = Vector3(queue_slots[i].x, queue[i].position.y, queue_slots[i].z)
	refill()


func cover_of(g: Node3D) -> ShellCover:
	return g.get_meta("cover") if g != null and g.has_meta("cover") else null


## 1 = the dust or ice still lies thick on the side facing the player.
func covered(kind: String) -> float:
	var c := cover_of(active)
	return c.remaining() if c != null and c.kind == kind else 0.0


## The brush or the heat gun worked at `dir`. When little is left the rest goes
## by itself: then the weak spot shows, or the geode settles out of its ice.
func work_cover(dir: Vector3, amount: float, reach_deg := 34.0) -> void:
	var c := cover_of(active)
	if c == null:
		return
	c.rub(dir, amount, reach_deg)
	if c.remaining() > COVER_GOES:
		geode_changed.emit()
		return
	var g := active
	g.remove_meta("cover")
	var ice := g.get_node_or_null("Ice") as Node3D
	var y0 := g.position.y
	var y1 := y0
	if ice:
		ice.name = "IceMelting"
		ice.visible = false
		MeshKit.rest_on(g, surface_y)
		y1 = g.position.y
		g.position.y = y0
		ice.visible = true
	var end := func() -> void:
		for h in ["Bottom/Shell", "Top/Shell"]:
			(g.get_node(h) as MeshInstance3D).material_overlay = null
		if ice:
			_dispose(ice)
		g.position.y = y1
	if instant:
		end.call()
	else:
		var tw := create_tween()
		tw.tween_method(func(t: float) -> void:
			c.fade(t)
			g.position.y = lerpf(y0, y1, smoothstep(0.0, 1.0, t)), 0.0, 1.0, 0.35)
		tw.tween_callback(end)
	_remove_marker(g, false)
	_place_marker(g, sweet_dir(), true)
	said.emit("Desen ortaya çıktı." if c.kind == ShellCover.DUST else "Buz çözüldü. Artık keski tutar.")
	geode_changed.emit()


## Moves the crack on without a blow (the drill's pilot hole); never opens it.
func push_crack(steps: int, dir: Vector3) -> void:
	if active == null or not (state in [State.IDLE, State.CRACKING]):
		return
	if state == State.IDLE:
		_start_cracking()
		_set_state(State.CRACKING)
	hit_index = mini(hit_index + steps, max_hits - 1)
	_branch(active, dir)
	_crack_progress(active)
	geode_changed.emit()


## The three notes are found: the memory stone opens like a locket.
func open_memory_stone() -> void:
	if active == null or shell != MEMORY or _busy:
		return
	var g := active
	hit_index = max_hits
	integrity = integrity_start
	mineral = &"amethyst"
	specimen = GeodeModels.memory_crystal(float(g.get_meta("radius")) * 0.72)
	_half(g, "Bottom").add_child(specimen)
	_rest_in_shell(specimen, g.get_meta("inner_tree"))
	_set_state(State.OPENING)
	_sfx.play_split()
	_open(g)


func is_busy() -> bool:
	return _busy


func has_pending() -> bool:
	return not _pending.is_empty()


## Space / keyboard: a blow on the sweet spot, or collect the revealed stone.
func press() -> void:
	_request({"sweet": true})


## A blow at a world point on the active geode (the mouse), or collect.
func press_at(world_pos: Vector3) -> void:
	_request({"point": world_pos})


## A blow that is a sweet-spot hit or a plain-shell miss (tests, tools).
func press_hit(sweet: bool) -> void:
	_request({"sweet": sweet})


## Swaps the waiting geode on the mat for a fresh one of `shell_id` (tests, tools).
func set_active_shell(shell_id: String, info := {}) -> void:
	if _busy or state != State.IDLE or not (SHELLS.has(shell_id) or shell_id == MEMORY):
		return
	if active != null:
		_dispose(active)
	active = _new_geode(Vector3(slot.x, 0, slot.z), surface_y, shell_id, info)
	_activate(active)


## Sweet spot of the active geode, as a direction from its centre.
func sweet_dir() -> Vector3:
	return active.get_meta("sweet")


func sweet_tolerance_deg() -> float:
	var t := sweet_spot_angle_deg * float(shell_data(shell)["sweet_mult"]) * tolerance_mult
	if tools != null and tools.head() == "mallet" and shell == "kumtasi_kehribar":
		t *= 1.2
	if covered(ShellCover.DUST) > DUST_BLOCKS:
		t *= 0.5                       # striking blind through the dust
	return t


func is_sweet_dir(dir: Vector3) -> bool:
	return rad_to_deg(dir.normalized().angle_to(sweet_dir())) <= sweet_tolerance_deg()


## demir_murdum: the cursor at `world_pos` feels for the hidden spot. Near it
## (hover_probe_mult x tolerance) a little dust trembles and a quiet tick
## sounds, at most once per probe_cooldown. Returns whether it answered.
func probe_at(world_pos: Vector3, now := -1.0) -> bool:
	if not input_enabled or _busy or active == null or not (state in [State.IDLE, State.CRACKING]) or shell_data(shell)["sweet"] != "on_vein":
		return false
	var dir := (_from_world(world_pos) - active.position).normalized()
	if rad_to_deg(dir.angle_to(sweet_dir())) > hover_probe_mult * sweet_tolerance_deg():
		return false
	var t := now if now >= 0.0 else Time.get_ticks_msec() / 1000.0
	if t - _last_probe < probe_cooldown:
		return false
	_last_probe = t
	_sfx.play_probe()
	_probe_fx(dir)
	return true


func _request(action: Dictionary) -> void:
	if not input_enabled:
		return
	if active == null:
		said.emit("Cevher kutusu boş. Çekim ışınıyla kaya yakala.")
		return
	if _busy:
		_pending = action           # at most one press waits; newer replaces older
		return
	match state:
		State.IDLE, State.CRACKING:
			if _may_strike():
				_blow(action)
		State.REVEALED:
			if tray_room.is_valid() and int(tray_room.call()) <= 0 and info_of(active).get("memory", "") == "":
				said.emit("Tepsi dolu. Taşları depoya kaldır ya da sat.")
				return
			_collect()


## Whether the hammer may come down on this geode now; says why not.
func _may_strike() -> bool:
	if shell == MEMORY:
		said.emit("Bu taşa vurulmaz. Önce dinle." if workable() else "Bu taşa vurulmaz. Şimdilik kenara koy.")
		return false
	if covered(ShellCover.ICE) > ICE_BLOCKS:
		said.emit("Buz keskiyi kaydırıyor. Önce erit." if workable() else "Buz keskiyi kaydırıyor. Eritecek alet gelene dek kenarda dursun.")
		return false
	return true


## A tool made for another shell bounces off: no harm, no progress.
func _is_dud() -> bool:
	if tools == null:
		return false
	return not (ToolData.fits(tools.head(), shell) and ToolData.fits(tools.blade(), shell))


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if tools != null and tools.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		get_viewport().set_input_as_handled()
		if not set_aside() and not _busy and active != null:
			said.emit("Arkada başka kaya yok." if queue.is_empty() else "Bu kabuk çatladı, artık açılması gerek.")
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var from := cam.project_ray_origin(event.position)
		var dir := cam.project_ray_normal(event.position)
		if state == State.REVEALED or state == State.COLLECTING or state == State.OPENING:
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 10.0, CLICK_LAYER))
			if hit and hit.collider == _click:
				get_viewport().set_input_as_handled()
				press()
			return
		var on_geode: Variant = _ray_geode(from, dir)
		if on_geode != null:
			get_viewport().set_input_as_handled()
			press_at(on_geode)
	elif event is InputEventMouseMotion:
		if active == null or shell == "" or shell_data(shell)["sweet"] != "on_vein" or _busy:
			return
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var on_geode: Variant = _ray_geode(cam.project_ray_origin(event.position), cam.project_ray_normal(event.position))
		if on_geode != null:
			probe_at(on_geode)
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		press()


func _set_state(s: State) -> void:
	if state == s:
		return
	state = s
	state_changed.emit(s)


func _rarity() -> String:
	return Minerals.rarity_tier(mineral)


# --- geodes -------------------------------------------------------------------

func _roll_shell() -> String:
	var total := 0
	for id in SHELLS:
		total += int(SHELLS[id]["weight"])
	var pick := _rng.randi_range(1, total)
	for id in SHELLS:
		pick -= int(SHELLS[id]["weight"])
		if pick <= 0:
			return id
	return SHELLS.keys()[0]


static func roll_pool(pool: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var total := 0
	for id in pool:
		total += int(pool[id])
	var pick := rng.randi_range(1, total)
	for id in pool:
		pick -= int(pool[id])
		if pick <= 0:
			return id
	return pool.keys()[0]


## A closed geode: the two halves of its Blender shell meeting at the seam
## plane (the node origin). Colour and pattern are baked into the model.
func _new_geode(pos: Vector3, rest_y: float, shell_id := "", info := {}) -> Node3D:
	_seed += 1
	if shell_id == "":
		shell_id = _roll_shell()
	var radius := _rng.randf_range(0.058, 0.068)
	if info.has("grams"):
		radius = lerpf(0.057, 0.07, clampf((float(info["grams"]) - 60.0) / 110.0, 0.0, 1.0))
	var g := Node3D.new()
	g.name = "Geode"
	g.set_meta("radius", radius)
	g.set_meta("seed", _seed)
	g.set_meta("shell", shell_id)
	# the Blender shell (assets/models/geodes): both halves, scaled to this radius;
	# aiming, marks and the stone's seat read the same triangles
	var geo := GeodeModels.shell_geometry(shell_id, radius)
	var outer := MeshKit.tree(geo["outer"])
	g.set_meta("outer", geo["outer"])
	g.set_meta("outer_tree", outer)
	g.set_meta("inner", geo["inner"])
	g.set_meta("inner_tree", MeshKit.tree(geo["inner"]))
	g.set_meta("rim", GeodeModels.rim_points(outer, radius))
	var bottom := Node3D.new()
	bottom.name = "Bottom"
	g.add_child(bottom)
	bottom.add_child(GeodeModels.shell_half(shell_id, GeodeModels.LOWER, radius))
	var top := Node3D.new()
	top.name = "Top"
	g.add_child(top)
	top.add_child(GeodeModels.shell_half(shell_id, GeodeModels.UPPER, radius))
	if not info.is_empty():
		g.set_meta("info", info)
		if info.get("dusty", false) or shell_id == "buz_kabuk":
			var cover := ShellCover.new(ShellCover.ICE if shell_id == "buz_kabuk" else ShellCover.DUST, FRONT)
			if cover.kind == ShellCover.ICE:
				cover.lay_ice(g, radius)
			else:
				cover.lay_dust([bottom.get_node("Shell"), top.get_node("Shell")])
			g.set_meta("cover", cover)
	add_child(g)
	g.position = pos
	MeshKit.rest_on(g, rest_y)
	return g


## The geode on the mat becomes the one being worked: its sweet spot is set.
func _activate(g: Node3D) -> void:
	shell = g.get_meta("shell")
	max_hits = int(shell_data(shell)["max_hits"])
	hit_index = 0
	integrity = integrity_start
	misses_in_row = 0
	var dir: Vector3
	match shell_data(shell)["sweet"]:
		"tone":
			dir = FRONT
		"frost":
			dir = _dir(FROST_SPOT)
		"seam":
			dir = _dir(SEAM_SPOT)
		"vein_knot":
			dir = _dir(KNOT_SPOT)
		"on_vein":
			dir = _dir(VEIN_SPOT)
		_:
			dir = _wander_dir(Vector3.ZERO)
	g.set_meta("sweet", dir)
	_place_marker(g, dir, false)
	geode_changed.emit()


func _half(g: Node3D, which: String) -> Node3D:
	return g.get_node(which) as Node3D


## Half that holds the shell point in direction `dir` (geode space).
func _half_for(g: Node3D, dir: Vector3) -> Node3D:
	return _half(g, "Top" if dir.y > 0.0 else "Bottom")


static func _dir(az_el: Vector2) -> Vector3:
	var az := deg_to_rad(az_el.x)
	var el := deg_to_rad(az_el.y)
	return Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))


## A fresh direction facing the viewer, at least wander_min_deg from `prev`.
func _wander_dir(prev: Vector3) -> Vector3:
	var best := FRONT
	var best_gap := -1.0
	for i in 200:
		var az := _rng.randf_range(WANDER_AZ.x, WANDER_AZ.y)
		var el := _rng.randf_range(WANDER_EL.x, WANDER_EL.y)
		var d := _dir(Vector2(az, el))
		if rad_to_deg(d.angle_to(FRONT)) > front_cone_deg:
			continue
		if prev == Vector3.ZERO:
			return d
		var gap := rad_to_deg(d.angle_to(prev))
		if gap >= wander_min_deg:
			return d
		if gap > best_gap:
			best_gap = gap
			best = d
	return best


## Where a deliberate miss lands: the front point farthest from the sweet spot.
func _miss_dir() -> Vector3:
	var s := sweet_dir()
	var best := FRONT
	var best_gap := -1.0
	for az in range(-60, 61, 10):
		for el in range(0, 51, 10):
			var d := _dir(Vector2(az, el))
			if rad_to_deg(d.angle_to(FRONT)) > front_cone_deg + 10.0:
				continue
			var gap := d.angle_to(s)
			if gap > best_gap:
				best_gap = gap
				best = d
	return best


## The shell's outside straight out along `dir` (geode space): [point, normal].
func _surface(g: Node3D, dir: Vector3) -> Array:
	var r: float = g.get_meta("radius")
	var dm := dir.normalized()
	if absf(dm.y) < SEAM_EDGE:          # beside the seam groove, on the half `dir` points at
		dm = Vector3(dm.x, SEAM_EDGE if dir.y > 0.0 else -SEAM_EDGE, dm.z).normalized()
	# a ray straight through a shared edge or vertex can slip between the two
	# triangles: then nudge it a hair (a few hundredths of a millimetre)
	var side := dm.cross(Vector3.UP if absf(dm.y) < 0.9 else Vector3.RIGHT).normalized()
	for nudge in [Vector3.ZERO, side * 0.0004, side.cross(dm) * 0.0004, -side * 0.0004]:
		var hit := _surface_hit(g, (dm + nudge).normalized(), r)
		if not hit.is_empty():
			return hit
	return [dir.normalized() * r, dir.normalized()]


## Outermost shell point straight in along `dm` from outside: [point, normal] or [].
func _surface_hit(g: Node3D, dm: Vector3, r: float) -> Array:
	var hit := MeshKit.ray_tree(g.get_meta("outer_tree"), dm * r * 2.0, -dm)
	if hit.is_empty() or (hit["point"] as Vector3).dot(dm) < 0.0:    # slipped through to the far side
		return []
	return [hit["point"], hit["normal"]]


## Nearest point where a world ray meets the active geode, or null.
func _ray_geode(from_world: Vector3, dir_world: Vector3) -> Variant:
	var g := active
	var from := _from_world(from_world) - g.position
	var dir := (global_transform.basis.inverse() * dir_world) if is_inside_tree() else dir_world
	var hit := GeodeModels.shell_ray(g.get_meta("outer_tree"), from, dir)
	if hit.is_empty():
		return null
	return _world(g.position + (hit["point"] as Vector3))


# --- marks on the shell ----------------------------------------------------------

func _surface_tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## A ribbon along shell points [[point, normal], ...], lifted off the shell.
func _strip(st: SurfaceTool, pts: Array, width: float, col: Color, taper: bool, lift := DECOR_LIFT) -> void:
	if st == null or pts.size() < 2:
		return
	var sides: Array = []
	for i in pts.size():
		var a: Vector3 = pts[maxi(i - 1, 0)][0]
		var c: Vector3 = pts[mini(i + 1, pts.size() - 1)][0]
		var n: Vector3 = pts[i][1]
		var w := width * (1.0 - 0.75 * float(i) / (pts.size() - 1) if taper else 1.0)
		sides.append((c - a).cross(n).normalized() * w * 0.5)
	for i in pts.size() - 1:
		var p0: Vector3 = pts[i][0] + pts[i][1] * lift
		var p1: Vector3 = pts[i + 1][0] + pts[i + 1][1] * lift
		var s0: Vector3 = sides[i]
		var s1: Vector3 = sides[i + 1]
		MeshKit._poly(st, [p0 - s0, p0 + s0, p1 + s1, p1 - s1], col, pts[i][1])


## A small flat polygon on the shell at `p` (normal `n`), lifted off it.
## `along` stretches it along a direction (a notch); vertices are made
## relative to `origin` so the patch can scale about its own centre.
func _patch(st: SurfaceTool, p: Vector3, n: Vector3, radius: float, sides: int, col: Color, lift: float, along := Vector3.ZERO, stretch := 1.0, origin := Vector3.ZERO) -> void:
	var u := along.normalized() if along != Vector3.ZERO else n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u).normalized()
	var c := p + n * lift - origin
	var ring: Array = []
	for i in sides:
		var a := TAU * float(i) / sides
		ring.append(c + u * cos(a) * radius * stretch + v * sin(a) * radius)
	MeshKit._poly(st, ring, col, n)


static func _band(rim: PackedVector3Array, y0: float, y1: float, grow: float, col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rim.size():
		var a := rim[j] * grow
		var b := rim[(j + 1) % rim.size()] * grow
		MeshKit._poly(st, [a + Vector3(0, y0, 0), b + Vector3(0, y0, 0), b + Vector3(0, y1, 0), a + Vector3(0, y1, 0)], col, (a + b) * 0.5)
	return st.commit()


func _matte(col: Color, rough := 0.92, specular := StationMats.MATTE_SPECULAR) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	m.roughness = rough
	m.metallic_specular = specular
	return m


## Visible mark of the sweet spot: a pale notch across the seam groove with a
## faint warm glow (standart_gri) or a soft warm glint (arduvaz_mavi). The
## knot where the amber veins cross (kumtasi_kehribar) is carved into the
## Blender shell itself, and the thin red vein of demir_murdum has none: the
## cursor has to feel for it.
func _place_marker(g: Node3D, dir: Vector3, fade_in: bool) -> void:
	var d := shell_data(g.get_meta("shell"))
	if not (d["sweet"] in ["seam", "wandering"]) or cover_of(g) != null:
		return
	var sp := _seam_point(g, dir) if d["sweet"] == "seam" else _surface(g, dir)
	var p: Vector3 = sp[0]
	var n: Vector3 = sp[1]
	var st := _surface_tool()
	var mat := _matte(Color.WHITE, 0.8)
	match d["sweet"]:
		"seam":
			_patch(st, p, n, 0.0034, 6, (d["rim"] as Color).lerp(SPARK_COL, 0.12), 0.0016, Vector3.UP.cross(n), 2.1, p)
			mat.emission_enabled = true
			mat.emission = SPARK_COL
			mat.emission_energy_multiplier = sweet_glow
		"wandering":
			# warm, so it never reads as one of the cool pale specks
			_patch(st, p, n, 0.0058, 8, (d["pattern_col"] as Color).lerp(SPARK_COL, 0.6), 0.0012, Vector3.ZERO, 1.0, p)
			_patch(st, p, n, 0.0024, 6, SPARK_COL.lightened(0.15), 0.0016, Vector3.ZERO, 1.0, p)
			mat.emission_enabled = true
			mat.emission = SPARK_COL
			mat.emission_energy_multiplier = sweet_glow
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshKit.add_mesh(_half_for(g, dir), st.commit(), mat, p, "SweetSpot")
	if fade_in and not instant:
		mi.scale = Vector3.ONE * 0.01
		mat.albedo_color.a = 0.0
		var tw := create_tween()
		tw.tween_property(mi, "scale", Vector3.ONE, spot_fade_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mat, "albedo_color:a", 1.0, spot_fade_in)


## Point on the seam (y = 0) in the flat direction of `dir`, standing just in
## front of the cut lip so a marker bridges the groove: [point, normal].
func _seam_point(g: Node3D, dir: Vector3) -> Array:
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	var reach := 0.0
	for el in [-0.06, -0.03, 0.03, 0.06]:
		var p: Vector3 = _surface(g, (flat * cos(el) + Vector3.UP * sin(el)).normalized())[0]
		reach = maxf(reach, Vector2(p.x, p.z).length())
	return [flat * reach, flat]


func _remove_marker(g: Node3D, fade: bool) -> void:
	for half in ["Bottom", "Top"]:
		var mi := g.get_node_or_null(half + "/SweetSpot") as MeshInstance3D
		if mi == null:
			continue
		if not fade or instant:
			_dispose(mi)
			continue
		mi.name = "SweetSpotFading"
		var mat := mi.material_override as StandardMaterial3D
		var tw := create_tween()
		tw.tween_property(mi, "scale", Vector3.ONE * 0.01, spot_fade_out).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		if mat:
			tw.parallel().tween_property(mat, "albedo_color:a", 0.0, spot_fade_out)
		tw.tween_callback(mi.queue_free)


## arduvaz_mavi: after a good blow the spot dims away and softly reappears
## somewhere else on the side facing the viewer.
func _relocate_sweet(g: Node3D) -> void:
	var dir := _wander_dir(sweet_dir())
	g.set_meta("sweet", dir)
	_remove_marker(g, true)
	if instant:
		_place_marker(g, dir, false)
		return
	var tw := create_tween()
	tw.tween_interval(spot_fade_out)
	tw.tween_callback(func() -> void:
		if is_instance_valid(g) and g == active and state == State.CRACKING:
			_place_marker(g, dir, true))


# --- cracking -----------------------------------------------------------------

func _start_cracking() -> void:
	mineral = roll_pool(SHELLS[shell]["pool"], _rng)
	integrity = integrity_start
	hit_index = 0
	misses_in_row = 0
	quality = ""
	value_multiplier = 1.0
	var g := active
	var r: float = g.get_meta("radius")
	specimen = Minerals.specimen(mineral, r * stone_size, _rng.randi())
	var bottom := _half(g, "Bottom")
	bottom.add_child(specimen)
	specimen.rotation.y = _rng.randf_range(0.0, TAU)
	_rest_in_shell(specimen, g.get_meta("inner_tree"))   # hidden until the shell opens


## Sets `sp` (centred in the bottom shell) down onto the shell's hollow: the
## lowest height at which no vertex dips below the inside surface.
func _rest_in_shell(sp: Node3D, hollow: TriangleMesh) -> void:
	sp.position = Vector3.ZERO
	var need := -INF
	for v in MeshKit.points(sp):
		var h := MeshKit.height_tree(hollow, v.x, v.z)
		if is_finite(h):
			need = maxf(need, h - v.y)
	sp.position.y = need


func _remove(g: Node3D, path: String) -> void:
	var n := g.get_node_or_null(path)
	if n:
		n.get_parent().remove_child(n)
		n.free()


## A sweet hit moves the crack on; a miss costs integrity, and enough misses
## in a row move it on anyway.
func _score(sweet: bool) -> void:
	if sweet:
		hit_index += 2 if tools != null and tools.blade() == "wedge" and shell == "arduvaz_mavi" else 1
		misses_in_row = 0
		return
	var soft := 0.4 if tools != null and tools.head() == "mallet" else 1.0
	integrity = maxi(integrity_floor, integrity - roundi(miss_damage * miss_mult * soft))
	misses_in_row += 1
	if miss_advances_stage or misses_in_row >= max_consecutive_misses_before_advance:
		hit_index += 1
		misses_in_row = 0


func _blow(action: Dictionary) -> void:
	if state == State.IDLE:
		_start_cracking()
	var g := active
	var dir: Vector3
	var sweet: bool
	if action.has("point"):
		dir = (_from_world(action["point"]) - g.position).normalized()
		sweet = is_sweet_dir(dir)
	else:
		sweet = action["sweet"]
		dir = sweet_dir() if sweet else _miss_dir()
	var surf := _surface(g, dir)
	var before := hit_index
	var dud := _is_dud()
	if dud:
		sweet = false
	else:
		_score(sweet)
	_strike({"sweet": sweet, "dir": dir, "p": surf[0], "n": surf[1], "dud": dud,
		"advanced": hit_index > before, "opens": hit_index >= max_hits})


## Chisel set on the struck point and the hammer poses for one blow.
func _plan(g: Node3D, blow: Dictionary) -> Dictionary:
	var half := _half_for(g, blow["dir"])
	var p: Vector3 = blow["p"]
	var nl: Vector3 = blow["n"]
	var n := (half.basis * nl).normalized()
	var tip_at := g.position + half.transform * p + n * 0.002
	var tdir := (-n * 0.65 + Vector3.DOWN * 0.75).normalized()
	if tdir.y > -0.45:                   # keep the chisel's butt well above its tip
		tdir = Vector3(tdir.x, -0.45, tdir.z).normalized()
	var cx := -tdir
	var cy := (Vector3.UP - cx * Vector3.UP.dot(cx)).normalized()
	var cb := Basis(cx, cy, cx.cross(cy))
	var hold := Transform3D(cb, tip_at - cb * CHISEL_TIP)
	# a pit or a facet ridge can be narrower than the blade: lift the chisel
	# along the normal until its blade rests on the rim instead of in the stone
	for i in 3:
		var pen := _chisel_depth(g, hold)
		if pen <= 0.0002:
			break
		hold.origin += n * (pen + 0.0006)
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
		"side": Vector3(n.x, 0.0, n.z).normalized() if Vector2(n.x, n.z).length() > 0.05 else Vector3.BACK,
	}


## How deep the chisel blade (CHISEL_PROBE) held at `hold` sits inside the shell.
func _chisel_depth(g: Node3D, hold: Transform3D) -> float:
	var outer: TriangleMesh = g.get_meta("outer_tree")
	var pen := 0.0
	for v in CHISEL_PROBE:
		var q: Vector3 = hold * v - g.position
		var d := q.length()
		var hit := MeshKit.ray_tree(outer, Vector3.ZERO, q / d)
		if not hit.is_empty():
			pen = maxf(pen, float(hit["distance"]) - d)
	return pen


static func _about(t: Transform3D, pivot: Vector3, axis: Vector3, ang: float) -> Transform3D:
	var r := Basis(axis.normalized(), ang)
	return Transform3D(r * t.basis, pivot + r * (t.origin - pivot))


func _strike(blow: Dictionary) -> void:
	_begin()
	var plan := _plan(active, blow)
	if instant:
		_impact(blow, plan)
		if blow["opens"]:
			_open(active)
		_end()
		return
	var pause := miss_hitstop
	if blow["opens"]:
		pause = hitstop_rare if _rarity() in ["rare", "very_rare"] else hitstop
	elif blow["sweet"]:
		pause = hitstop
	var jolt := clampf(pause, 0.015, 0.03)
	var tw := create_tween()
	tw.tween_property(chisel, "transform", plan["hold"], lift_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(hammer, "transform", plan["windup"], lift_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(hammer, "transform", plan["strike"], strike_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_impact.bind(blow, plan))
	tw.tween_property(chisel, "transform", plan["jolt"], jolt)
	tw.tween_interval(maxf(pause - jolt, 0.0))
	if blow["opens"]:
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


func _impact(blow: Dictionary, plan: Dictionary) -> void:
	var g := active
	var contact: Vector3 = plan["contact"]
	var side: Vector3 = plan["side"]
	var d := shell_data(shell)
	var f := float(hit_index) / max_hits
	_set_state(State.OPENING if blow["opens"] else State.CRACKING)
	if blow.get("dud", false):
		_sfx.play_strike(false)
		_vibrate(g)
		var wrong: String = tools.head() if not ToolData.fits(tools.head(), shell) else tools.blade()
		said.emit("Tokmak bu kabuğa yumuşak geldi." if wrong == "mallet" else "Kama burada tutunmuyor, katman yok.")
		return
	if blow["sweet"]:
		_sfx.play_strike(true, f)
		_chips(contact, side, _rng.randi_range(6, 10), 0.004 + 0.002 * f, 0.008 + 0.003 * f, [d["outer"], d["rim"]])
		_sparks(contact, side)
		_shake(1.0, shake_time)
		if not blow["opens"]:
			_squash(g)
			_branch(g, blow["dir"])
	else:
		_sfx.play_strike(false)
		_chips(contact, side, _rng.randi_range(3, 5), 0.002, 0.0045, [MISS_DUST])
		_shake(miss_shake_mult, miss_shake_time)
		if not blow["opens"]:
			_scuff(g, blow)
			_vibrate(g)
	if blow["opens"]:
		_sfx.play_split()
		for n in ["CrackBand", "Hint", "Seam", "Bottom/LipLow", "Top/LipHigh"]:
			_remove(g, n)
		_remove_marker(g, false)
	elif blow["advanced"]:
		_crack_progress(g)
		if blow["sweet"] and d["sweet"] == "wandering":
			_relocate_sweet(g)
	geode_hit.emit(hit_index, max_hits, blow["sweet"], shell, _rarity(), _world(contact))


## The crack grows with hit_index / max_hits: a thin dark line that widens,
## then the seam opens a little; one blow before opening the stone's own
## colour glows faintly through it.
func _crack_progress(g: Node3D) -> void:
	var r: float = g.get_meta("radius")
	var rim: PackedVector3Array = g.get_meta("rim")
	var f := float(hit_index) / max_hits
	for n in ["CrackBand", "Hint", "Bottom/LipLow", "Top/LipHigh"]:
		_remove(g, n)
	var top := _half(g, "Top")
	var gap := 0.0
	if f < 0.5:
		var hh := lerpf(0.0014, 0.003, f / 0.5)
		MeshKit.add_mesh(g, _band(rim, -hh, hh, 1.012, CRACK_COL), _matte(Color.WHITE), Vector3.ZERO, "CrackBand")
	else:
		gap = lerpf(0.0025, 0.0045, (f - 0.5) / 0.5)
		MeshKit.add_mesh(_half(g, "Bottom"), _band(rim, -0.004, 0.0, 1.014, CRACK_COL), _matte(Color.WHITE), Vector3.ZERO, "LipLow")
		MeshKit.add_mesh(top, _band(rim, 0.0, 0.004, 1.014, CRACK_COL), _matte(Color.WHITE), Vector3.ZERO, "LipHigh")
	top.position.y = gap
	top.rotation.z = deg_to_rad(1.4) * f if gap > 0.0 else 0.0
	if hit_index == max_hits - 1:
		var tone := Minerals.hint_color(mineral)
		var glow := StandardMaterial3D.new()
		glow.albedo_color = tone.darkened(0.2)
		glow.roughness = 0.4
		glow.emission_enabled = true
		glow.emission = tone
		glow.emission_energy_multiplier = hint_glow
		MeshKit.add_mesh(g, _band(rim, -0.0025, gap + 0.002, 0.985, Color.WHITE), glow, Vector3.ZERO, "Hint")


## A short dark crack running from a good blow toward the seam.
func _branch(g: Node3D, dir: Vector3) -> void:
	var start := dir.normalized()
	var flat := Vector3(start.x, 0.0, start.z).normalized()
	var end: Vector3
	if absf(start.y) < 0.12:              # struck on the seam: the crack climbs from it
		end = (flat * cos(0.3) + Vector3.UP * sin(0.3)).normalized()
		start = flat
	else:
		var toward := (flat * 0.998 + Vector3(0, SEAM_EDGE * 1.15 * signf(start.y), 0)).normalized()
		end = start.slerp(toward, minf(1.0, deg_to_rad(30.0) / maxf(start.angle_to(toward), 0.001)))
	var side := start.cross(end).normalized()
	var pts: Array = []
	var steps := 7
	for i in steps + 1:
		var k := float(i) / steps
		var jitter := side * _rng.randf_range(-0.035, 0.035) * (0.0 if i == 0 else 1.0)
		pts.append(_surface(g, (start.slerp(end, k) + jitter).normalized()))
	var half := _half_for(g, end)
	var st := _surface_tool()
	_strip(st, pts, 0.0017, CRACK_COL, true, 0.001)
	MeshKit.add_mesh(half, st.commit(), _matte(Color.WHITE), Vector3.ZERO, "Branch")


## A miss leaves a small matte two-layer chisel mark on the struck half (see
## SCUFF_*). Its layers hug the shell facets and stand off along the hit normal;
## the mark goes away with the shell when it is collected or replaced.
func _scuff(g: Node3D, blow: Dictionary) -> void:
	var p: Vector3 = blow["p"]
	var n: Vector3 = (blow["n"] as Vector3).normalized()
	var half := _half_for(g, blow["dir"])
	var light := SCUFF_LIGHT_SHELLS.has(shell)
	var earlier := 0
	for c in half.get_children():
		if c.has_meta("miss_mark"):
			earlier += 1
	var stack := 0.00004 * mini(earlier, 10)    # later marks sit a hair higher: no flicker where they overlap
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()   # level, across the shell
	var v := n.cross(u).normalized()
	var seed_value := posmod(hash(Vector3i(p * 100000.0)), 100000)
	var mark := Node3D.new()
	mark.name = "Scuff"
	mark.set_meta("miss_mark", true)
	half.add_child(mark, true)
	# outer layer: a ragged dust ring
	var sides := 14
	var inner := []
	var outer := []
	for i in sides:
		var a := TAU * i / sides
		var w := u * cos(a) + v * sin(a)
		var jag := 0.8 + 0.4 * float(posmod(hash(seed_value * 31 + i), 1000)) / 999.0
		inner.append(_on_shell(g, p, n, p + w * SCUFF_RING_INNER, SCUFF_LIFT + stack))
		outer.append(_on_shell(g, p, n, p + w * SCUFF_RING_RADIUS * jag, SCUFF_LIFT + stack))
	var st := _surface_tool()
	for i in sides:
		var j := (i + 1) % sides
		MeshKit._poly(st, [inner[i], outer[i], outer[j], inner[j]], SCUFF_RING_COL_LIGHT if light else SCUFF_RING_COL, n)
	MeshKit.add_mesh(mark, st.commit(), _scuff_material(), Vector3.ZERO, "Ring")
	# inner layer: the dark chisel notch, a short level bite
	var notch := []
	for i in 12:
		var a := TAU * i / 12
		var q := p + u * cos(a) * SCUFF_NOTCH_RADIUS * SCUFF_NOTCH_STRETCH + v * sin(a) * SCUFF_NOTCH_RADIUS
		notch.append(_on_shell(g, p, n, q, SCUFF_NOTCH_LIFT + stack))
	st = _surface_tool()
	MeshKit._poly(st, notch, SCUFF_NOTCH_COL_LIGHT if light else SCUFF_NOTCH_COL, n)
	MeshKit.add_mesh(mark, st.commit(), _scuff_material(), Vector3.ZERO, "Notch")
	if not light:
		return
	# the light sandstone also shows a pale fresh chisel line across the mark
	var half_len := SCUFF_RING_RADIUS * SCUFF_LINE_REACH
	var lo := []
	var hi := []
	for k in 5:
		var t := lerpf(-half_len, half_len, k / 4.0)
		lo.append(_on_shell(g, p, n, p + u * t - v * SCUFF_LINE_WIDTH * 0.5, SCUFF_LINE_LIFT + stack))
		hi.append(_on_shell(g, p, n, p + u * t + v * SCUFF_LINE_WIDTH * 0.5, SCUFF_LINE_LIFT + stack))
	st = _surface_tool()
	for k in 4:
		MeshKit._poly(st, [lo[k], lo[k + 1], hi[k + 1], hi[k]], SCUFF_LINE_COL_LIGHT, n)
	MeshKit.add_mesh(mark, st.commit(), _scuff_material(), Vector3.ZERO, "Line")


## Point `q` (near the hit point `p`, geode space) dropped onto the shell
## straight toward the geode centre, then lifted `lift` out along the hit
## normal. It stays on the struck half, off the seam.
func _on_shell(g: Node3D, p: Vector3, n: Vector3, q: Vector3, lift: float) -> Vector3:
	var d := q.normalized()
	if p.y > 0.0:
		d.y = maxf(d.y, SEAM_EDGE)
	else:
		d.y = minf(d.y, -SEAM_EDGE)
	var sp := _surface(g, d.normalized())
	return (sp[0] as Vector3) + n * lift


## A chalk ring round the hidden spot: the listener has found it.
func mark_found() -> void:
	var g := active
	var sp := _surface(g, sweet_dir())
	var n: Vector3 = (sp[1] as Vector3).normalized()
	_ring_mark(g, sp[0], n, 0.0088, 0.0112, Color("e4dccb"), 0.0010, "ChalkRing", 0.22)


## The drill's pilot hole: a dark round hole with a bright metal edge.
func mark_drilled(dir: Vector3) -> void:
	var g := active
	var sp := _surface(g, dir)
	var n: Vector3 = (sp[1] as Vector3).normalized()
	_ring_mark(g, sp[0], n, 0.0026, 0.0040, Color("a08a80"), 0.0012, "DrillRim", 0.1)
	_ring_mark(g, sp[0], n, 0.0, 0.0028, Color("262129"), 0.0014, "DrillHole", 0.0)


## A flat ring (or disc, r0 = 0) laid on the shell, its edge a little uneven.
func _ring_mark(g: Node3D, p: Vector3, n: Vector3, r0: float, r1: float, col: Color, lift: float, node_name: String, ragged: float) -> void:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u).normalized()
	var sides := 22
	var inner := []
	var outer := []
	for i in sides:
		var a := TAU * i / sides
		var w := u * cos(a) + v * sin(a)
		var j := 1.0 + ragged * (float(posmod(hash(i * 17 + 5), 1000)) / 999.0 - 0.5)
		inner.append(_on_shell(g, p, n, p + w * r0 / j, lift))
		outer.append(_on_shell(g, p, n, p + w * r1 * j, lift))
	var st := _surface_tool()
	if r0 <= 0.0:
		MeshKit._poly(st, outer, col, n)
	else:
		for i in sides:
			var k := (i + 1) % sides
			MeshKit._poly(st, [inner[i], outer[i], outer[k], inner[k]], col, n)
	MeshKit.add_mesh(_half_for(g, p.normalized()), st.commit(), _scuff_material(), Vector3.ZERO, node_name)


func _scuff_material() -> StandardMaterial3D:
	if _scuff_mat == null:
		_scuff_mat = _matte(Color.WHITE, SCUFF_ROUGH, SCUFF_SPECULAR)
	return _scuff_mat


# --- opening ------------------------------------------------------------------

## Opening blow: the lid flips over to the right, the bottom half leans left
## with its inside toward the viewer, both seated on the mat; the stone in it
## lifts slightly, turns to catch the lamp and settles back.
func _open(g: Node3D) -> void:
	_begin()
	_set_quality()
	_apply_quality_look(specimen)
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


static func quality_for(value: int) -> Array:
	for q in QUALITY:
		if value >= int(q[0]):
			return [q[1], q[2]]
	return [QUALITY[-1][1], QUALITY[-1][2]]


func _set_quality() -> void:
	var q := quality_for(integrity)
	quality = q[0]
	value_multiplier = q[1]


## A "catlak" stone is still one whole stone, just a little rougher and duller:
## a duplicate of its baked material, the textures kept. The roughness map is
## multiplied by the material's roughness, so the multiplier is raised until
## the map's mean lands cracked_rough_add higher.
func _apply_quality_look(sp: Node3D) -> void:
	sp.set_meta("quality", quality)
	if quality != "catlak":
		return
	var mi := sp.get_node("Stone") as MeshInstance3D
	var looks: Array[Material] = []
	sp.set_meta("cracked_materials", looks)    # outlive the stone's mesh instance when it is freed
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if m == null:
			continue
		var c := m.duplicate() as BaseMaterial3D
		looks.append(c)
		var mean := GeodeModels.rough_mean(m) * m.roughness
		c.roughness = m.roughness * minf(1.0, mean + cracked_rough_add) / maxf(mean, 0.01)
		c.albedo_color = m.albedo_color.darkened(0.08)
		if c.emission_enabled:
			c.emission_energy_multiplier = m.emission_energy_multiplier * 0.5
		mi.set_surface_override_material(i, c)


func _opened(stone_at: Vector3) -> void:
	if shell == MEMORY:
		_sfx.play_chime("very_rare")
		_rarity_fx(stone_at, "uncommon")
		memory_opened.emit(info_of(active).get("memory", ""), _world(stone_at))
		return
	var rare := _rarity()
	_sfx.play_chime(rare)
	_rarity_fx(stone_at, rare)
	geode_opened.emit(String(mineral), shell, rare, integrity, quality, value_multiplier, _world(stone_at))


# --- collecting ---------------------------------------------------------------

func _collect() -> void:
	_begin()
	_set_state(State.COLLECTING)
	var g := active
	var sp := specimen
	var result := [String(mineral), shell, _rarity(), integrity, quality, value_multiplier]
	var memory: String = info_of(g).get("memory", "") if shell == MEMORY else ""
	# the stone moves out of the shell, keeping its place
	var xf := _local(sp)
	sp.get_parent().remove_child(sp)
	add_child(sp)
	sp.transform = xf
	var spot: Vector3 = tray_target.call() if tray_target.is_valid() else BenchProps.tray_slot(_rng.randi_range(0, 3))
	var target := tray.transform * (spot + Vector3(0, 0.027, 0))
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
	# the next closed geode rolls onto the mat, the row moves up behind it
	var m := _move_up()
	var next: Node3D = m[0]
	var fresh: Node3D = m[1]
	var roll: Callable = m[2]
	var shift: Callable = m[3]
	var drop: Callable = m[4]
	var done := func() -> void:
		if memory != "":
			memory_taken.emit(memory)
		else:
			mineral_collected.emit(result[0], result[1], result[2], result[3], result[4], result[5])
		_dispose(sp)
		_dispose(g)
		if fresh:
			queue.append(fresh)
		active = next
		specimen = null
		mineral = &""
		quality = ""
		value_multiplier = 1.0
		if next:
			next.basis = Basis()
			_activate(next)
		else:
			geode_changed.emit()
		_set_state(State.IDLE)
		_end()
		refill()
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
func _chips(at: Vector3, side: Vector3, n: int, size_min: float, size_max: float, cols: Array) -> void:
	if instant:
		return
	var base_ang := atan2(side.z, side.x)
	for i in n:
		var cr := _rng.randf_range(size_min, size_max)
		var ang := base_ang + _rng.randf_range(-1.3, 1.3)
		var dist := _rng.randf_range(0.03, 0.09)
		_crumb(at, Vector3(at.x + cos(ang) * dist, surface_y + cr * 0.6, at.z + sin(ang) * dist), cr, cols[i % cols.size()])


func _crumb(from: Vector3, land: Vector3, cr: float, col: Color) -> void:
	var chip := GeodeModels.chip(_rng.randi(), cr, col)
	add_child(chip)
	chip.position = from
	var spin := Vector3(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8), 0)
	var hop := func(t: float) -> void:
		chip.position = from.lerp(land, t) + Vector3(0, sin(PI * t) * 0.025, 0)
		chip.rotation = spin * t
	var life := _rng.randf_range(chip_life_min, chip_life_max)
	var tw := create_tween()
	tw.tween_method(hop, 0.0, 1.0, 0.26)
	tw.tween_property(chip, "scale", chip.scale * 0.01, life - 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(chip.queue_free)


## Tiny glowing mote that drifts from `from` to `to` and fades.
func _mote(from: Vector3, to: Vector3, col: Color, radius: float, energy: float, life: float) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var s := MeshKit.add_mesh(self, m, mat, from, "Mote")
	var tw := create_tween()
	tw.tween_property(s, "position", to, life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(s.queue_free)


## A good blow: a few small, dim warm sparks.
func _sparks(at: Vector3, side: Vector3) -> void:
	if instant:
		return
	for i in _rng.randi_range(3, 5):
		var a := atan2(side.z, side.x) + _rng.randf_range(-1.0, 1.0)
		var to := at + Vector3(cos(a) * _rng.randf_range(0.02, 0.045), _rng.randf_range(0.01, 0.035), sin(a) * _rng.randf_range(0.02, 0.045))
		_mote(at, to, SPARK_COL, 0.0018, 0.4, _rng.randf_range(0.18, 0.28))


## demir_murdum probing: two or three motes of dust tremble on the shell.
func _probe_fx(dir: Vector3) -> void:
	if instant or active == null:
		return
	var sp := _surface(active, dir)
	var at := active.position + (sp[0] as Vector3) + (sp[1] as Vector3) * 0.003
	for i in 3:
		var jitter := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1), _rng.randf_range(-1, 1)) * 0.004
		_mote(at, at + jitter, StationMats.ROCK_RIM, 0.0012, 0.0, 0.3)


## Calm cue at the opening, by rarity, softened for a "catlak" stone:
##   common    - a clean ring of stone dust
##   uncommon  - plus a few small sparkles in the stone's colour
##   rare+     - plus a faint warm dust ring spreading over the mat
##   kusursuz  - plus a thin warm trail of motes rising from the stone
func _rarity_fx(stone: Vector3, rare: String) -> void:
	if instant:
		return
	var r: float = active.get_meta("radius")
	var foot := Vector3(stone.x, surface_y, stone.z)      # under the open shell
	var plain := quality == "catlak"
	var dust := [shell_data(shell)["outer"], shell_data(shell)["rim"]]
	var n := 10
	for i in n:
		# around the shell's left, front and back: the lid lies on the right
		var a := lerpf(0.45 * PI, 1.55 * PI, (i + 0.5) / n) + _rng.randf_range(-0.1, 0.1)
		var cr := _rng.randf_range(0.003, 0.006)
		var d := r * _rng.randf_range(1.2, 1.5)
		var land := foot + Vector3(cos(a) * d, cr * 0.6, sin(a) * d)
		_crumb(stone + Vector3(0, 0.015, 0), land, cr, dust[i % 2])
	if quality == "kusursuz":
		for i in 7:
			var a := TAU * i / 7.0
			var p0 := stone + Vector3(cos(a) * 0.012, 0.012, sin(a) * 0.012)
			var p1 := stone + Vector3(cos(a + 1.4) * 0.022, 0.06 + 0.008 * i, sin(a + 1.4) * 0.022)
			_mote(p0, p1, SPARK_COL, 0.0014, 0.35, halo_time * 1.3)
	if rare == "common":
		return
	var tone := Minerals.hint_color(mineral)
	for i in (2 if plain else 5):
		var a := TAU * i / 5.0 + _rng.randf()
		var p0 := stone + Vector3(cos(a) * 0.025, 0.02, sin(a) * 0.025)
		var p1 := p0 + Vector3(cos(a) * 0.03, _rng.randf_range(0.05, 0.08), sin(a) * 0.03)
		_mote(p0, p1, tone, 0.0035, 0.8, halo_time)
	if rare == "uncommon":
		return
	var ring := TorusMesh.new()
	ring.inner_radius = r * 1.05
	ring.outer_radius = r * 1.05 + 0.008
	ring.rings = 32
	ring.ring_segments = 4
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(StationMats.LAMP_AMBER, 0.22 if plain else 0.45)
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


## A miss: a short, dull sideways shudder instead of a squash.
func _vibrate(g: Node3D) -> void:
	if instant:
		return
	var base := g.position
	var f := func(t: float) -> void:
		g.position = base + Vector3(sin(t * PI * 7.0), 0.0, 0.35 * sin(t * PI * 5.0)) * vibrate_dist * (1.0 - t)
	var tw := create_tween()
	tw.tween_method(f, 0.0, 1.0, vibrate_time)
	tw.tween_callback(func() -> void: g.position = base)


## Tiny, quickly damped camera nudge (a few millimetres, under 0.3 degrees).
func _shake(strength: float, time: float) -> void:
	if instant or not is_inside_tree() or not input_enabled:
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
		var k := (1.0 - t) * sin(t * PI * 5.0) * strength
		var rot := Basis(base.basis.x.normalized(), deg_to_rad(shake_deg) * k * dir.y) * Basis(base.basis.y.normalized(), deg_to_rad(shake_deg) * k * dir.x)
		cam.transform = Transform3D(rot * base.basis, base.origin + base.basis * Vector3(dir.x, dir.y, 0) * shake_pos * k)
	_shake_tween = create_tween()
	_shake_tween.tween_method(f, 0.0, 1.0, time)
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
	if not _pending.is_empty():
		var action := _pending
		_pending = {}
		_request(action)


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


func _from_world(p: Vector3) -> Vector3:
	return global_transform.affine_inverse() * p if is_inside_tree() else transform.affine_inverse() * p


func _dispose(n: Node) -> void:
	if n.get_parent():
		n.get_parent().remove_child(n)
	if n.is_inside_tree():
		n.queue_free()
	else:
		n.free()
