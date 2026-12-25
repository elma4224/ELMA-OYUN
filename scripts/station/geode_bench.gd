class_name GeodeBench
extends Node3D
## The work mat with its turntable: where a geode is split, its crystal brushed
## out of the sand and cleaned.
##   IDLE -> CRACKING -> OPENING -> DIGGING -> CLEANING -> REVEALED -> COLLECTING -> IDLE
## This node looks after the geodes: which one lies on the turntable, who waits
## behind it, how whole the crystal inside still is, how the halves come apart
## and how the stone gets to the tray. The hand's work is done by its helpers:
##   SplitWork  tapping, blows, the crack that runs round the seam
##   FineWork   the sand round the crystal, the tongs, cleaning it in the hand
##   BenchTools the tool rail (dust, ice, listener, drill, the humming stone)
## Geodes come in shells (SHELLS): each has its own colours and pattern, its own
## weak place, and holds stones from its own weighted pool. Mistakes cost
## `integrity`; what is left of it at the end is the stone's quality (QUALITY).
## The mineral is rolled when a geode comes onto the turntable: the sand round
## it (SandFill) is worked out in another thread while the shell is split.
## Which geode comes next is asked from `supply`: a dictionary {shell, dusty,
## grams, memory} from the ore bin, or {} when it is empty (then the turntable
## stays bare until refill()). Without a supply the shells are rolled by weight.
## "Geode space" below is the space of the closed geode: it turns with the
## turntable. This node must sit at the room origin: it works in the room's
## coordinates.

signal geode_hit(hit_index: int, max_hits: int, is_sweet_spot: bool, geode_tier: String, rarity_tier: String, world_pos: Vector3)
signal geode_opened(mineral_id: String, geode_tier: String, rarity_tier: String, integrity: int, quality_tier: String, value_multiplier: float, world_pos: Vector3)
signal mineral_collected(mineral_id: String, geode_tier: String, rarity_tier: String, integrity: int, quality_tier: String, value_multiplier: float)
signal state_changed(new_state: int)
signal geode_changed                                  ## another geode lies on the mat, or something about it changed
signal said(text: String)                             ## one short line for the player
signal memory_opened(memory_id: String, world_pos: Vector3)
signal memory_taken(memory_id: String)

enum State { IDLE, CRACKING, OPENING, DIGGING, CLEANING, REVEALED, COLLECTING }

# --- geode shells ---------------------------------------------------------------
## outer / inner / rim: shell colours. pattern + pattern_col: what tells the
## shell apart at a glance. max_hits: good blows needed at best (SplitWork.RUN).
## weight: chance (of 100) that the queue brings this shell. pool: weighted
## stones inside (of 100). sweet: where the weak place lies and how it shows;
## sweet_mult scales sweet_spot_angle_deg.
const SHELLS := {
	"standart_gri": {
		"outer": Color("74767c"), "inner": Color("55585e"), "rim": Color("a4a6ab"),
		"pattern": "seam", "pattern_col": Color("a4a6ab"),
		"max_hits": 4, "weight": 50, "sweet": "seam", "sweet_mult": 1.1,
		"pool": {&"quartz": 48, &"amethyst": 17, &"agate": 14, &"citrine": 9, &"rose_quartz": 8, &"fluorite": 4},
	},
	"kumtasi_kehribar": {
		"outer": Color("9c8d78"), "inner": Color("695c4c"), "rim": Color("beb09a"),
		"pattern": "cross_veins", "pattern_col": Color("c29b5b"),
		"max_hits": 5, "weight": 25, "sweet": "vein_knot", "sweet_mult": 1.0,
		"pool": {&"rose_quartz": 24, &"agate": 18, &"turquoise": 18, &"selenite": 18, &"citrine": 14, &"opal": 8},
	},
	"arduvaz_mavi": {
		"outer": Color("4e5c6e"), "inner": Color("3d4652"), "rim": Color("8d99a6"),
		"pattern": "specks", "pattern_col": Color("7fa3b0"),
		"max_hits": 5, "weight": 15, "sweet": "wandering", "sweet_mult": 0.95,
		"pool": {&"pyrite": 24, &"fluorite": 22, &"malachite": 20, &"lapis": 14, &"amethyst": 12, &"emerald": 8},
	},
	"demir_murdum": {
		"outer": Color("5c494e"), "inner": Color("46393d"), "rim": Color("9b8a8e"),
		"pattern": "thin_vein", "pattern_col": Color("9e4b49"),
		"max_hits": 6, "weight": 10, "sweet": "on_vein", "sweet_mult": 0.9,
		"pool": {&"olivine": 24, &"malachite": 18, &"pyrite": 16, &"bismuth": 14, &"ruby": 12, &"crocoite": 9, &"diamond": 7},
	},
	"buz_kabuk": {
		"outer": Color("6d7f8d"), "inner": Color("4b5966"), "rim": Color("b4c6d0"),
		"pattern": "frost", "pattern_col": Color("d6e3e8"),
		"max_hits": 4, "weight": 0, "sweet": "frost", "sweet_mult": 1.0,
		"pool": {&"selenite": 20, &"turquoise": 18, &"lapis": 16, &"tourmaline": 16, &"quartz": 14, &"opal": 10, &"zuvanite": 6},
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
## Quality of a stone from its integrity: [lowest integrity, quality tier, value multiplier].
const QUALITY := [
	[95, "kusursuz", 1.2],
	[70, "temiz", 1.0],
	[40, "catlak", 0.75],
	[0, "kirik", 0.25],
]
## Where the baked patterns lie, as [azimuth deg (0 = +Z, + = toward +X), elevation deg].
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

# --- tuning ------------------------------------------------------------------------
@export_group("Weak place")
@export var sweet_spot_angle_deg := 12.0   ## how close to it a blow must land (x shell sweet_mult)
@export var sweet_glow := 0.22             ## faint warm glow of the slate's glint

@export_group("Timing (seconds)")
@export var open_time := 0.62          ## the lid comes off, turns over and lies down
@export var collect_time := 0.65       ## stone arcs into the sorting tray
@export var halves_fade_time := 0.45
@export var roll_time := 0.8           ## next geode rolls onto the mat
@export var queue_shift_time := 0.45
@export var drop_time := 0.55          ## a fresh geode drops in at the back
@export var spot_fade_in := 0.25       ## the slate's glint appears

@export_group("Strength")
@export var shake_pos := 0.0032        ## the picture's nudge at a blow, metres
@export var hint_glow := 0.35          ## inner glow before the opening (low, never neon)
@export var stone_size := 0.5          ## stone size, in geode radii
@export var stone_out := 0.0045        ## its highest point stands this far over the seam (m)
@export var lid_at := Vector3(0.158, 0.0, 0.012)      ## where the lid lies, from the turntable
@export var turn_speed := 2.1          ## of the turntable, radians per second

@export_group("Sound")
@export var sound_enabled := true:
	set(v):
		sound_enabled = v
		if _sfx:
			_sfx.enabled = v
		if sounds:
			sounds.enabled = v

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
## The chisel leans aside, across the line of sight: over the picture its handle
## points this way (degrees, 90 up, 180 to the left), so that neither the hands
## nor the hammer behind it stand between the eyes and the place.
const CHISEL_TURN := Vector2(160.0, 126.0)     # on the left side of the stone, on the right side
const CHISEL_TURN_LOW := 178.0                  # below the seam it comes from the side
const CHISEL_TRY := [0.0, 14.0, -14.0, 28.0, -28.0, 44.0]
const CHISEL_LEAN := [66.0, 76.0, 56.0]        # degrees from the shell's normal
const CHISEL_TWIST := [0.0, 40.0, -40.0, 80.0]
const CHISEL_SIGHT := 0.42                      # of its length it may point at the eyes
const HAMMER_AWAY := 8.0                        # degrees its handle leans away from the eyes
const CHISEL_NEAR := 0.0022            # so far over the rock its tip may stay
const CHISEL_FAR := 0.0055             # farther off than this it looks for another way
## Straight at the viewer from the geode: in front and above (the camera).
const FRONT := Vector3(0.0, 0.5, 0.8660254)
## The turntable (tools/blender/build_fine.py): the geode rests on a rubber ring.
const TABLE_MODEL := "res://assets/models/tools/fine_tools.glb"
const RING_R := 0.0322
const RING_TOP := 0.0290
const PLATE_R := 0.066
const PLATE_TOP := 0.0178
const ICE_THICK := 0.004
## The camera's place for each kind of work: from where and toward what,
## measured from the turntable's foot, and its angle.
const VIEWS := {
	"split": [Vector3(0.050, 0.392, 0.570), Vector3(-0.010, 0.122, 0.0), 36.5],
	"dig": [Vector3(0.004, 0.415, 0.205), Vector3(0.007, 0.088, 0.004), 31.0],
	"hand": [Vector3(0.050, 0.430, 0.560), Vector3(0.030, 0.165, -0.02), 40.0],
}
## Physics layer of the click sphere: only the bench's own click ray looks at
## it, so the player body and the interaction ray never touch it.
const CLICK_LAYER := 1 << 4
const CRACK_COL := Color("23211f")
const SPARK_COL := StationMats.LED_YELLOW
const DUST_COL := Color("8f8071")      # rock dust that was left on a stone
const MISS_DUST := Color("6b6e74")
## The seam between the halves is a groove 2-3 mm deep and about 1.5 degrees
## wide. Directions closer to it than this (as sin of the elevation) aim at its
## outer edge: blows, marks and cracks sit on the shell, never down in the groove.
const SEAM_EDGE := 0.0175
const DECOR_LIFT := 0.0008             # crack lines sit this far off the shell
const RIM_POINTS := 120

var state := State.IDLE
var active: Node3D                      # the geode on the turntable
var queue: Array[Node3D] = []           # closed geodes waiting at the back
var shell := ""                         # shell of the active geode
var max_hits := 3
var hit_index := 0                      # good blows so far
var integrity := 100
var mineral: StringName = &""           # what is in it
var specimen: Node3D
var quality := ""                       # set when the stone is done
var value_multiplier := 1.0
var cleaned := 1.0                      # how clean the stone is that was just collected
var yaw := 0.0                          # how far the turntable has turned the geode
var rolling := false                    # a geode is on its way onto the turntable

var hammer: Node3D
var chisel: Node3D
var tray: Node3D
var plate: Node3D                       # the turntable's plate
var surface_y := 0.0                    # top of the work mat
var bench_y := 0.0                      # top of the bench (the queue rests here)
var slot := Vector3.ZERO                # the turntable's place on the mat (x, z)
var queue_slots: Array[Vector3] = []
var split: SplitWork
var fine: FineWork
var crumbs: Crumbs
var sounds: ToolSfx                     # the hand's sounds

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
var _whole := 100.0                     # integrity, with its fractions
var _seat := 0.0                        # height the active geode stands at
var _kick := 0.0                        # 1 .. 0 after a blow
var _kick_soft := false                 # squash and wobble, else a dull shudder
var _kick_clock := 0.0
var _tasks: Array[int] = []             # threads that work out the sand
var _leaning := ""                      # the view asked for
var _lid_lies := false
var _spin_push := 0.0
## Off while the player walks the room (or the camera is moving): clicks, Space
## and presses are then ignored. On by default (tests, tools).
var input_enabled := true
static var _mattes := {}
static var _glint_mat: StandardMaterial3D

## Next geode from the ore bin: func() -> Dictionary ({} = none). Unset: rolled.
var supply := Callable()
## Free places on the sorting tray: func() -> int. Unset: always room.
var tray_room := Callable()
## Takes back a geode that was put aside while others wait in the ore bin:
## func(info). Without it such a geode is gone.
var put_back := Callable()
var memory_waits := Callable()                        ## whether a humming stone lies in the ore bin
## Where the next stone lands: func() -> Vector3 in tray space. Unset: any compartment.
var tray_target := Callable()
## Moves the player's eyes closer: func(view: Transform3D, fov: float); called
## with fov 0 the player sits back again.
var lean := Callable()
var tools: BenchTools                    # tool rail and the held tool, when the room has one
const DUST_BLOCKS := 0.3                 # with more dust than this the weak place stays hidden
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
	sounds = ToolSfx.new()
	sounds.name = "HandSfx"
	sounds.enabled = sound_enabled
	add_child(sounds)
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
	var foot := Vector3(slot.x, surface_y, slot.z)
	var base := GlbModels.mesh_instance(TABLE_MODEL, "TurnBase", "TurnBase")
	add_child(base)
	base.position = foot
	plate = Node3D.new()
	plate.name = "TurnPlate"
	plate.add_child(GlbModels.mesh_instance(TABLE_MODEL, "TurnPlate", "Model"))
	add_child(plate)
	plate.position = foot
	crumbs = Crumbs.new()
	crumbs.ground = ground_at
	add_child(crumbs)
	split = SplitWork.new()
	add_child(split)
	split.setup(self)
	fine = FineWork.new()
	add_child(fine)
	fine.setup(self)
	refill(false)


## Reads from the graphics card what the work needs, and what would stop the
## picture for a moment in the middle of the game. The room calls it while it
## loads.
func warm_up() -> void:
	for id: String in SHELLS:
		SandFill.hollow_of(id)
	for m: StringName in Minerals.ids():
		for model: StringName in [m, Minerals.model_of(m, "kirik")]:
			GemDirt.spots(model)
			StoneHold.middle(model)


## The workshop turns hand input on only at the bench (BENCH mode). Turning it
## off drops a waiting press.
func set_input_enabled(on: bool) -> void:
	if input_enabled == on:
		return
	input_enabled = on
	fine.pause(not on)
	if on:
		if state == State.DIGGING:
			look("dig")
		else:
			call_memory()
		return
	_pending = {}
	_spin_push = 0.0


func _exit_tree() -> void:
	_wait_for_sand()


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
			for i in queue.size():
				queue[i].position = Vector3(queue_slots[i].x, queue[i].position.y, queue_slots[i].z)
		else:
			active = _next_geode(Vector3(slot.x, 0, slot.z), surface_y)
		if active != null:
			_activate(active)
			_drop_in(active, animate)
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
	var fall := func(t: float) -> void: g.position.y = y + 0.12 * (1.0 - _bounce(t))
	fall.call(0.0)
	g.create_tween().tween_method(fall, 0.0, 1.0, drop_time)      # its own: it ends with a stone that is taken away


## What the ore bin said about a geode: {shell, dusty, grams, memory}, and what
## the work here added to it: whole (0 .. 100), mineral.
func info_of(g: Node3D) -> Dictionary:
	return g.get_meta("info", {}) if g != null else {}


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
	var turned := g.basis
	_retire(g)
	rolling = true
	var m := _move_up()
	var next: Node3D = m[0]
	var fresh: Node3D = m[1]
	var to_bin := fresh != null
	var from := g.position
	var to := Vector3(slot.x - 1.15, from.y + 0.16, slot.z - 0.30)          # out of the picture, toward the bin
	if not to_bin:
		var last := queue_slots[mini(queue.size(), queue_slots.size() - 1)]
		to = Vector3(last.x, _low_y(g, bench_y), last.z)
	var axis := Vector3.UP.cross(Vector3(to.x - from.x, 0, to.z - from.z).normalized())
	var away := func(t: float) -> void:
		var e := smoothstep(0.0, 1.0, t)
		g.position = from.lerp(to, e) + Vector3(0, sin(PI * e) * 0.17, 0)
		g.basis = Basis(axis, TAU * e) * turned
	var done := func() -> void:
		g.basis = turned
		if to_bin:
			if put_back.is_valid():
				put_back.call(info_of(g))
			_dispose(g)
		else:
			queue.append(g)
		if fresh:
			queue.append(fresh)
		active = next
		rolling = false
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


## With the fork at hand a humming stone does not wait behind the others: it
## comes onto the mat in place of the closed geode there.
func call_memory() -> void:
	if tools == null or not "fork" in tools.owned or _busy or shell == MEMORY or not can_set_aside():
		return
	var at := _in_row()
	if at < 0 and memory_waits.is_valid() and memory_waits.call():
		var last: Node3D = queue.pop_back()                # it lies in the bin: the last of the row makes room
		put_back.call(info_of(last))
		_dispose(last)
		refill(false)
		at = _in_row()
	if at < 0:
		return
	var g := queue[at]
	queue.remove_at(at)
	queue.push_front(g)
	for i in queue.size():
		queue[i].position = Vector3(queue_slots[i].x, queue[i].position.y, queue_slots[i].z)
	set_aside()


## Where in the row a humming stone lies, -1: nowhere.
func _in_row() -> int:
	return queue.find_custom(func(g: Node3D) -> bool: return info_of(g).get("memory", "") != "")


## What happens behind the mat when it becomes free. The next closed geode rolls
## onto it, the rest of the row moves up, a fresh one drops in at the back:
## [next, fresh, roll, shift, drop], the last three as func(t 0..1).
func _move_up() -> Array:
	var next: Node3D = queue.pop_front() if not queue.is_empty() else null
	var n_start := next.position if next else Vector3(slot.x, bench_y, slot.z - 0.01)
	var turned := next.basis if next else Basis()
	var n_end := Vector3(slot.x, _seat_y(next) if next else n_start.y, slot.z)
	var move := Vector3(n_end.x - n_start.x, 0, n_end.z - n_start.z)
	var roll_axis := Vector3.UP.cross(move.normalized())
	var roll := func(t: float) -> void:
		if next == null:
			return
		var e := smoothstep(0.0, 1.0, t)
		next.position = n_start.lerp(n_end, e) + Vector3(0, sin(PI * e) * 0.035, 0)
		next.basis = Basis(roll_axis, TAU * e) * turned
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
		_retire(active)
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
		y1 = _seat_y(g)
		ice.visible = true
	var end := func() -> void:
		for h in ["Bottom/Shell", "Top/Shell"]:
			(g.get_node(h) as MeshInstance3D).material_overlay = null
		if ice:
			_dispose(ice)
		g.position.y = y1
		_seat = y1
	if instant:
		end.call()
	else:
		var tw := create_tween()
		tw.tween_method(func(t: float) -> void:
			c.fade(t)
			_seat = lerpf(y0, y1, smoothstep(0.0, 1.0, t)), 0.0, 1.0, 0.35)
		tw.tween_callback(end)
	_remove_marker(g)
	_place_marker(g, sweet_dir(), true)
	said.emit("Kabuk ortaya çıktı." if c.kind == ShellCover.DUST else "Buz çözüldü. Artık keski tutar.")
	geode_changed.emit()


## The drill's pilot hole at `dir`: the crack starts there by itself.
func push_crack(dir: Vector3) -> void:
	if active == null or split.started or not (state in [State.IDLE, State.CRACKING]):
		return
	start_cracking()
	hit_index += 1
	split.drive(deg_to_rad(SplitWork.DRILL_RUN), 0, dir)
	split.settle()
	geode_changed.emit()


## The three notes are found: the memory stone opens like a locket.
func open_memory_stone() -> void:
	if active == null or shell != MEMORY or _busy:
		return
	var g := active
	hit_index = max_hits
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


## The next step done well: a good blow, the crystal out of its rock, the
## crystal clean, the stone on the tray (tests, fast-forward).
func press() -> void:
	_request({"good": true})


## A blow of the right force at a world point on the active geode.
func press_at(world_pos: Vector3) -> void:
	_request({"point": world_pos})


## A blow where it belongs or far from there (tests, tools).
func press_hit(good: bool) -> void:
	_request({"good": good})


## Swaps the waiting geode on the mat for a fresh one of `shell_id` (tests, tools).
func set_active_shell(shell_id: String, info := {}) -> void:
	if _busy or state != State.IDLE or not (SHELLS.has(shell_id) or shell_id == MEMORY):
		return
	if active != null:
		_retire(active)
		_dispose(active)
	active = _new_geode(Vector3(slot.x, 0, slot.z), surface_y, shell_id, info)
	_activate(active)


## The weak place of the active geode, as a direction from its centre.
func sweet_dir() -> Vector3:
	return active.get_meta("sweet")


func sweet_tolerance_deg() -> float:
	var t := sweet_spot_angle_deg * float(shell_data(shell)["sweet_mult"])
	if tools != null and tools.head() == "mallet" and shell == "kumtasi_kehribar":
		t *= 1.2
	if covered(ShellCover.DUST) > DUST_BLOCKS:
		t *= 0.5                       # striking blind through the dust
	return t


func is_sweet_dir(dir: Vector3) -> bool:
	return rad_to_deg(dir.normalized().angle_to(sweet_dir())) <= sweet_tolerance_deg()


## Direction (geode space) from the middle of the active geode to a bench point.
func dir_of(p: Vector3) -> Vector3:
	return (active.transform.affine_inverse() * p).normalized()


func _request(action: Dictionary) -> void:
	if not input_enabled:
		return
	if active == null:
		said.emit("Cevher kutusu boş. Dronla taş topla.")
		return
	if _busy or rolling or split.is_running():
		_pending = action           # at most one press waits; newer replaces older
		return
	match state:
		State.IDLE, State.CRACKING:
			if may_strike():
				var dir := split.next_dir()
				if action.has("point"):
					dir = dir_of(_from_world(action["point"]))
				elif not action["good"]:
					dir = _miss_dir()
				split.strike(dir, split.good_force())
		State.DIGGING, State.CLEANING:
			fine.skip()
		State.REVEALED:
			collect()


## The stone goes to the tray, clean or not, if there is room for it.
func collect() -> void:
	if _busy or not state in [State.CLEANING, State.REVEALED]:
		return
	if not has_tray_room():
		said.emit("Tepsi dolu. Taşları depoya kaldır ya da sat.")
		return
	_collect()


## Whether the stone of this geode finds a place on the tray (a memory needs none).
func has_tray_room() -> bool:
	return not tray_room.is_valid() or int(tray_room.call()) > 0 or info_of(active).get("memory", "") != ""


## Whether the hammer may come down on this geode now; says why not.
func may_strike() -> bool:
	if shell == MEMORY:
		said.emit("Bu taşa vurulmaz. Önce dinle." if workable() else "Bu taşa vurulmaz. Şimdilik kenara koy.")
		return false
	if covered(ShellCover.ICE) > ICE_BLOCKS:
		said.emit("Buz keskiyi kaydırıyor. Önce erit." if workable() else "Buz keskiyi kaydırıyor. Eritecek alet alana kadar kenara koy.")
		return false
	return true


## The same without a word.
func may_work() -> bool:
	return active != null and shell != MEMORY and covered(ShellCover.ICE) <= ICE_BLOCKS


## A tool made for another shell bounces off: no harm, no progress.
func is_dud() -> bool:
	if tools == null:
		return false
	return not (ToolData.fits(tools.head(), shell) and ToolData.fits(tools.blade(), shell))


func say_wrong_tool() -> void:
	var wrong: String = tools.head() if not ToolData.fits(tools.head(), shell) else tools.blade()
	said.emit("Tokmak bu kabuğa yumuşak geldi." if wrong == "mallet" else "Kama burada tutunmuyor, katman yok.")


## Whether the pointer is on the closed geode.
func points_at_geode(mouse: Vector2) -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or active == null or not state in [State.IDLE, State.CRACKING]:
		return false
	return _ray_geode(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse)) != null


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	var used := false
	if fine.is_open():
		used = fine.handle(event)
	elif tools != null and tools.handle_input(event) or _turn_input(event):
		used = true
	elif event.is_action_pressed("put_aside"):
		used = true
		if not set_aside() and not _busy and active != null:
			said.emit("Arkada başka kaya yok." if queue.is_empty() else "Bu kabuk çatladı, artık açılması gerek.")
	elif state == State.REVEALED:
		used = _take_input(event)
	else:
		used = split.handle(event)
	if used:
		get_viewport().set_input_as_handled()


## The opened memory stone: a click on it or Space takes it.
func _take_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept"):
		collect()
		return true
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var from := cam.project_ray_origin(event.position)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(event.position) * 10.0, CLICK_LAYER))
	if hit.is_empty() or hit.collider != _click:
		return false
	collect()
	return true


## Dragging with the right button turns the turntable.
func _turn_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and split.phase in [SplitWork.Phase.SET, SplitWork.Phase.RAISE]:
			return false                       # it calls the blow off
		_dragging = event.pressed and active != null
		return _dragging
	if event is InputEventMouseMotion and _dragging:
		turn(event.relative.x * 0.0085)
		split.handle(event)
		return true
	return false


var _dragging := false


## The turntable turns what stands on it by `by` radians.
func turn(by: float) -> void:
	if active == null or rolling or not state in [State.IDLE, State.CRACKING, State.DIGGING]:
		return
	if absf(by) > 0.0001 and input_enabled:
		lean_in()
	yaw = wrapf(yaw + by, -PI, PI)
	active.set_meta("yaw", yaw)
	plate.rotation.y += by
	_spin_push = maxf(_spin_push, minf(1.0, absf(by) * 30.0))
	_pose_active()


func _process(delta: float) -> void:
	if input_enabled and tools != null and tools.seated and state in [State.IDLE, State.CRACKING, State.DIGGING]:
		var keys := Input.get_axis("move_left", "move_right")
		if keys != 0.0:
			turn(keys * turn_speed * delta)
	if _spin_push > 0.02:
		sounds.loop("turn", 0.9 + 0.2 * _spin_push, _spin_push)
		_spin_push *= exp(-delta * 12.0)
	if _kick > 0.0:
		_kick = maxf(0.0, _kick - delta / (0.20 if _kick_soft else 0.13))
		_kick_clock += delta
	if active != null and not rolling:
		_pose_active()


## Where the active geode stands: on the ring, turned, trembling after a blow.
func _pose_active() -> void:
	var b := Basis(Vector3.UP, yaw)
	var at := Vector3(slot.x, _seat, slot.z)
	if _kick > 0.0:
		var k := _kick * _kick * _kick_size
		if _kick_soft:
			var s := 0.045 * k * cos(_kick_clock * 32.0)
			b = Basis(Vector3.BACK, 0.040 * k * sin(_kick_clock * 47.0)) * Basis.from_scale(Vector3(1.0 + s * 0.6, 1.0 - s, 1.0 + s * 0.6)) * b
			at.y += (surface_y + RING_TOP - _seat) * s
		else:
			at += Vector3(sin(_kick_clock * 170.0), 0.0, 0.35 * sin(_kick_clock * 122.0)) * 0.0016 * k
	active.transform = Transform3D(b, at)
	split.follow(active.transform)


var _kick_size := 1.0


## A blow shakes the geode: `soft` squashes and wobbles it, else it shudders.
func kick(size: float, soft: bool) -> void:
	if instant:
		return
	_kick = 1.0
	_kick_size = size
	_kick_soft = soft
	_kick_clock = 0.0


## The crystal inside suffers from a blow, a brittle one more (Minerals).
func hurt(by: float) -> void:
	if mineral != &"":
		by *= float(Minerals.info(mineral)["brittle"])
	var before := _whole
	_whole = maxf(0.0, _whole - by)
	integrity = roundi(_whole)
	if active != null:
		active.set_meta("whole", _whole)
		if active.has_meta("info"):
			info_of(active)["whole"] = _whole          # it stays so in the ore bin and in the save
	if before >= 40.0 and _whole < 40.0:
		sounds.once("break", 1.0, -5.0)
		said.emit("İçeriden kırılma sesi geldi. Artık ucuz parçalar çıkar." if state in [State.IDLE, State.CRACKING] else "Kristal kırıldı. Elinde ucuz parçalar kaldı.")
		_break()
	elif before >= 70.0 and _whole < 70.0:
		said.emit("Kristal çatladı, değeri düştü. Daha yavaş.")
	if roundi(before) != integrity:
		geode_changed.emit()


## One mistake too many: the crystal's broken twin takes its place.
func _break() -> void:
	if specimen == null or shell == MEMORY:
		return
	var model := Minerals.model_of(mineral, "kirik")
	var mi := specimen.get_node("Stone") as MeshInstance3D
	mi.mesh = GeodeModels.mineral_mesh(model)
	if instant:
		return
	if state in [State.IDLE, State.CRACKING]:              # nobody has seen it yet
		_lay_sand(active, model)
		return
	fine.broke(model)
	var at := specimen.get_parent_node_3d().global_transform * specimen.transform * Vector3(0, 0.02, 0)
	var tone := Minerals.hint_color(mineral)
	crumbs.chips(_from_world(at), Vector3.UP, 16, 0.0012, 0.0042, [tone, tone.lightened(0.25), tone.darkened(0.25)], 1.3, 0.55, 2.0)
	shake(0.5)


# --- the player's eyes ---------------------------------------------------------------------

func view_of(id: String) -> Array:
	var v: Array = VIEWS[id]
	var foot := Vector3(slot.x, surface_y, slot.z)
	var from := foot + (v[0] as Vector3)
	return [Transform3D(Basis.looking_at(foot + (v[1] as Vector3) - from, Vector3.UP), from), v[2]]


## The player bends closer over the work.
func look(id: String) -> void:
	_leaning = id
	if lean.is_valid():
		var v := view_of(id)
		lean.call(v[0], v[1])


func lean_in() -> void:
	if _leaning == "" and state in [State.IDLE, State.CRACKING]:
		look("split")


func sit_back() -> void:
	if _leaning != "":
		_leaning = ""
		if lean.is_valid():
			lean.call(Transform3D(), 0.0)


func leaning() -> String:
	return _leaning


## The player got up, or sits down: the eyes are nowhere near the work.
func sat_up() -> void:
	_leaning = ""


## E and Q belong to the crystal while it lies in the hand.
func takes_key(event: InputEvent) -> bool:
	return fine != null and fine.holds_stone() and event is InputEventKey \
		and (event.is_action_pressed("interact") or event.is_action_pressed("leave_bench")) and fine.handle(event)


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
	var total := 0.0
	for id: StringName in pool:
		total += float(pool[id])
	var pick := rng.randf() * total
	for id: StringName in pool:
		pick -= float(pool[id])
		if pick <= 0.0:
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
	g.set_meta("rim", GeodeModels.rim_points(outer, radius, RIM_POINTS))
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
		if info.has("whole"):
			g.set_meta("whole", float(info["whole"]))
		if info.get("dusty", false) or shell_id == "buz_kabuk":
			var cover := ShellCover.new(ShellCover.ICE if shell_id == "buz_kabuk" else ShellCover.DUST)
			if cover.kind == ShellCover.ICE:
				cover.lay_ice(g, radius)
			else:
				cover.lay_dust([bottom.get_node("Shell"), top.get_node("Shell")])
			g.set_meta("cover", cover)
	g.set_meta("yaw", _rng.randf_range(-PI, PI))
	add_child(g)
	g.transform = Transform3D(Basis(Vector3.UP, float(g.get_meta("yaw"))), pos)
	MeshKit.rest_on(g, rest_y)
	return g


## The geode on the turntable becomes the one being worked: its weak place is
## set, its stone is rolled and the sand round it gets worked out.
func _activate(g: Node3D) -> void:
	shell = g.get_meta("shell")
	max_hits = SplitWork.blows(shell) if SHELLS.has(shell) else int(shell_data(shell)["max_hits"])
	hit_index = 0
	_whole = g.get_meta("whole", 100.0)
	integrity = roundi(_whole)
	quality = ""
	value_multiplier = 1.0
	mineral = &""
	specimen = null
	yaw = g.get_meta("yaw")
	_seat = _seat_y(g)
	_kick = 0.0
	_lid_lies = false
	g.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(slot.x, _seat, slot.z))
	if not g.has_meta("sweet"):
		g.set_meta("sweet", _weak_place(shell_data(shell)["sweet"]))
	split.begin()
	if SHELLS.has(shell):
		_put_stone_in(g)
	_place_marker(g, sweet_dir(), false)
	geode_changed.emit()


## The geode leaves the turntable unopened.
func _retire(g: Node3D) -> void:
	_remove_marker(g)
	_wait_for_sand()
	for h: String in ["Bottom", "Top"]:
		for c in _half(g, h).get_children():
			if String(c.name).begins_with("ChalkDot"):
				_dispose(c)
	if specimen != null and is_instance_valid(specimen) and g.is_ancestor_of(specimen):
		_dispose(specimen)
	specimen = null
	mineral = &""


## Where this geode gives way (geode space): on the seam, at the knot, on the
## red vein or in the frost star, as its shell has it.
func _weak_place(kind: String) -> Vector3:
	match kind:
		"tone":
			return FRONT
		"frost":
			return _dir(FROST_SPOT)
		"vein_knot":
			return _dir(KNOT_SPOT)
		"on_vein":
			for i in 40:
				var d := vein_point(_rng.randf_range(0.0, TAU))
				if d.y > sin(deg_to_rad(-9.0)) and d.y < sin(deg_to_rad(42.0)):
					return d
			return vein_point(0.0)
	return _dir(Vector2(_rng.randf_range(-180.0, 180.0), 0.0))


## A point of the iron shell's red vein (tools/blender/build_geodes.py, _vein_mask).
static func vein_point(a: float) -> Vector3:
	var through := _dir(VEIN_SPOT)
	var east := Vector3.UP.cross(through).normalized()
	var north := through.cross(east)
	var t := east * cos(deg_to_rad(72.0)) + north * sin(deg_to_rad(72.0))
	var axis := through.cross(t)
	return (through * cos(a) + t * sin(a) + axis * 0.09 * sin(3.0 * a)).normalized()


## The crystal, already stuck in the closed geode.
func _put_stone_in(g: Node3D) -> void:
	var info := info_of(g)
	mineral = StringName(info.get("mineral", ""))
	if not SHELLS[shell]["pool"].has(mineral):
		mineral = roll_pool(SHELLS[shell]["pool"], _rng)
	if not info.is_empty():
		info["mineral"] = String(mineral)              # a game closed in the middle of the work finds the same stone again
	var model := Minerals.model_of(mineral, quality_for(integrity)[0])
	specimen = Minerals.specimen(model, float(g.get_meta("radius")) * stone_size)
	specimen.visible = false
	_half(g, "Bottom").add_child(specimen)
	specimen.basis = Basis.from_euler(Vector3(_rng.randf_range(-0.14, 0.14), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.14, 0.14)))
	if not instant:
		_lay_sand(g, model)


## The sand round the crystal, worked out beside the game.
func _lay_sand(g: Node3D, model: StringName) -> void:
	# its highest point stands a little over the seam
	specimen.position.y = 0.0
	var place := specimen.transform * (specimen.get_node("Stone") as Node3D).transform
	var tris := place * GemDirt.tris(model)
	var hi := -INF
	for p in tris:
		hi = maxf(hi, p.y)
	specimen.position.y = stone_out - hi
	tris = Transform3D(Basis(), specimen.position) * tris
	_wait_for_sand()
	SandFill.hollow_of(shell)
	var r: float = g.get_meta("radius")
	fine.fill.grip = Minerals.info(mineral)["grip"]
	var seed_low := _rng.randi() % 100000
	var seed_lid := _rng.randi() % 100000
	_tasks.append(WorkerThreadPool.add_task(fine.fill.work_out.bind(shell, r, tris, seed_low), true, "sand"))
	_tasks.append(WorkerThreadPool.add_task(fine.lid_fill.work_out.bind(shell, r, PackedVector3Array(), seed_lid), false, "lid"))


func _wait_for_sand() -> void:
	for t in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()


## How high a geode's middle is when it stands on the turntable's ring.
func _seat_y(g: Node3D) -> float:
	var outer: TriangleMesh = g.get_meta("outer_tree")
	var low := INF
	for i in 24:
		low = minf(low, MeshKit.under_tree(outer, RING_R * cos(TAU * i / 24.0), RING_R * sin(TAU * i / 24.0)))
	if not is_finite(low):
		low = -float(g.get_meta("radius")) * 0.85
	var c := cover_of(g)
	return surface_y + RING_TOP - low + (ICE_THICK if c != null and c.kind == ShellCover.ICE else 0.0)


## How high its middle is when it lies on the table at `y`.
func _low_y(g: Node3D, y: float) -> float:
	return g.position.y + y - MeshKit.lowest_y(g)


## How high grains and crumbs can lie at `p`: on the sand, on the
## turntable, on the mat.
func ground_at(p: Vector3) -> float:
	var d := Vector2(p.x - slot.x, p.z - slot.z).length()
	if active != null and state >= State.DIGGING and state <= State.REVEALED and d < float(active.get_meta("radius")) * 0.93:
		if fine.half != null and fine.fill.visible and d < float(active.get_meta("radius")) * 0.80:
			var place := fine.half_place()
			var q := place.affine_inverse() * p
			return (place * Vector3(q.x, fine.fill.skin_at(q.x, q.z), q.z)).y
		return _seat
	if _lid_lies and active != null and Vector2(p.x - slot.x - lid_at.x, p.z - slot.z - lid_at.z).length() < float(active.get_meta("radius")) * 0.95:
		return surface_y + float(active.get_meta("radius")) * 0.86
	return surface_y + PLATE_TOP if d < PLATE_R else surface_y


func _half(g: Node3D, which: String) -> Node3D:
	return g.get_node(which) as Node3D


## Half that holds the shell point in direction `dir` (geode space).
func _half_for(g: Node3D, dir: Vector3) -> Node3D:
	return _half(g, "Top" if dir.y > 0.0 else "Bottom")


static func _dir(az_el: Vector2) -> Vector3:
	var az := deg_to_rad(az_el.x)
	var el := deg_to_rad(az_el.y)
	return Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))


## Where a deliberate miss lands: far from every good place.
func _miss_dir() -> Vector3:
	var good: Array[Vector3] = [sweet_dir()]
	if split.started:
		good = [split.end_dir(-1), split.end_dir(1)]
	var best := FRONT
	var best_gap := -1.0
	for az in range(0, 360, 20):
		for el in [0, 30, 50]:
			var d := _dir(Vector2(az, el))
			var gap := INF
			for s in good:
				gap = minf(gap, d.angle_to(s))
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
	var inv := g.transform.affine_inverse()
	var dir := (global_transform.basis.inverse() * dir_world) if is_inside_tree() else dir_world
	var hit := GeodeModels.shell_ray(g.get_meta("outer_tree"), inv * _from_world(from_world), (inv.basis * dir).normalized())
	if hit.is_empty():
		return null
	return _world(g.transform * (hit["point"] as Vector3))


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


## A matte material for marks and crumbs, coloured by the vertices. Every kind
## is made once and kept: nothing new to compile in the middle of the work.
static func kept_matte(rough := 0.92, specular := StationMats.MATTE_SPECULAR) -> StandardMaterial3D:
	var key := Vector2(rough, specular)
	if not _mattes.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = rough
		m.metallic_specular = specular
		_mattes[key] = m
	return _mattes[key]


static func _glint_material() -> StandardMaterial3D:
	if _glint_mat == null:
		_glint_mat = StandardMaterial3D.new()
		_glint_mat.vertex_color_use_as_albedo = true
		_glint_mat.roughness = 0.6
		_glint_mat.emission_enabled = true
		_glint_mat.emission = SPARK_COL
	return _glint_mat


## The slate shows where it gives way: a small warm glint in its seam. The
## other shells keep it to themselves, or carry it in their baked pattern.
func _place_marker(g: Node3D, dir: Vector3, fade_in: bool) -> void:
	var d := shell_data(g.get_meta("shell"))
	if d["sweet"] != "wandering" or cover_of(g) != null:
		return
	var sp := _seam_point(g, dir)
	var p: Vector3 = sp[0]
	var n: Vector3 = sp[1]
	var st := _surface_tool()
	_patch(st, p, n, 0.0046, 8, (d["pattern_col"] as Color).lerp(SPARK_COL, 0.55), 0.0022, Vector3.UP.cross(n), 1.35, p)
	_patch(st, p, n, 0.0020, 6, SPARK_COL.lightened(0.15), 0.0027, Vector3.UP.cross(n), 1.5, p)
	var mat := _glint_material()
	mat.emission_energy_multiplier = sweet_glow
	var mi := MeshKit.add_mesh(_half(g, "Bottom"), st.commit(), mat, p, "SweetSpot")
	if fade_in and not instant:
		mi.scale = Vector3.ONE * 0.01
		mi.create_tween().tween_property(mi, "scale", Vector3.ONE, spot_fade_in).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Point on the seam (y = 0) in the flat direction of `dir`, standing just in
## front of the cut lip so a marker bridges the groove: [point, normal].
func _seam_point(g: Node3D, dir: Vector3) -> Array:
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	var reach := 0.0
	for el in [-0.06, -0.03, 0.03, 0.06]:
		var p: Vector3 = _surface(g, (flat * cos(el) + Vector3.UP * sin(el)).normalized())[0]
		reach = maxf(reach, Vector2(p.x, p.z).length())
	return [flat * reach, flat]


func _remove_marker(g: Node3D) -> void:
	for half in ["Bottom", "Top"]:
		var mi := g.get_node_or_null(half + "/SweetSpot")
		if mi != null:
			mi.name = "GoneSpot"
			_dispose(mi)


# --- cracking -----------------------------------------------------------------

## The first time the chisel really comes down on this geode.
func start_cracking() -> void:
	look("split")


## The crack is there: the geode has to be opened now.
func crack_began(dir: Vector3) -> void:
	_set_state(State.CRACKING)
	if absf(dir.y) > 0.10:
		_branch(active, dir)


## The crack has stopped running: either there is nothing left to hold the
## halves together, or the next good end shows itself.
func crack_moved() -> void:
	tilt_lid(split.left, split.right, split.from)
	_remove_marker(active)
	if split.share() >= 0.995:
		_set_state(State.OPENING)
		_sfx.play_split()
		split.hide_crack()
		for h: String in ["Bottom", "Top"]:
			for c in _half(active, h).get_children():
				if c.name != "Shell" and c != specimen:
					(c as Node3D).visible = String(c.name).begins_with("Scuff")
		_open(active)
	else:
		if split.good_end != 0:
			_place_marker(active, split.end_dir(split.good_end), true)
		if split.share() > 0.6:
			_say_near_end()
	geode_changed.emit()
	_run_pending()


func _say_near_end() -> void:
	if not active.has_meta("near_end"):
		active.set_meta("near_end", true)
		said.emit("Çatlaktan renk sızıyor. Az kaldı.")


## The lid lifts on the side the crack has gone round.
func tilt_lid(l: float, r: float, from_az: float) -> void:
	var share := clampf((l + r) / TAU, 0.0, 1.0)
	var mid := from_az + (r - l) * 0.5
	var v := Vector3(cos(mid), 0, sin(mid))
	var a := deg_to_rad(2.6) * pow(share, 1.6)
	var far := -v * float(active.get_meta("radius")) * 0.98
	var b := Basis(v.cross(Vector3.UP).normalized(), a)
	_half(active, "Top").transform = Transform3D(b, far - b * far)


## A blow is over: whoever wants to know hears of it.
func hit_done(v: Dictionary, contact: Vector3) -> void:
	geode_hit.emit(hit_index, max_hits, v["place"] == "good" and v["feel"] != "soft" and not v["dud"], shell, _rarity() if mineral != &"" else "", _world(contact))
	geode_changed.emit()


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


## Chisel set on a point of the shell ({dir, p, n}, geode space) and the poses
## of the hammer over it, in bench space.
func plan(g: Node3D, blow: Dictionary) -> Dictionary:
	var place := g.transform * _half_for(g, blow["dir"]).transform
	var n := (place.basis * (blow["n"] as Vector3)).normalized()
	var tip_at := place * (blow["p"] as Vector3) + n * 0.002
	# the picture as the player sees it: to the eyes, to the right, up
	var eyes := ((view_of("split")[0] as Transform3D).origin - tip_at).normalized()
	var right := Vector3.UP.cross(eyes).normalized()
	var up := eyes.cross(right)
	var from := tip_at - g.transform.origin
	var r: float = g.get_meta("radius")
	var turn := lerpf(CHISEL_TURN.x, CHISEL_TURN.y, smoothstep(-0.10, 0.75, from.dot(right) / r))
	turn = lerpf(turn, CHISEL_TURN_LOW, smoothstep(0.10, -0.55, n.y))
	var tries := []
	for i in CHISEL_TRY.size() * CHISEL_LEAN.size():
		var phi := deg_to_rad(turn + float(CHISEL_TRY[i % CHISEL_TRY.size()]))
		var want := right * cos(phi) + up * sin(phi)
		var cx := n.slerp(want, minf(1.0, deg_to_rad(CHISEL_LEAN[i / CHISEL_TRY.size()]) / maxf(n.angle_to(want), 0.01))).normalized()
		if cx.y < 0.08:                  # its butt stays above its tip, or the hand would lie in the mat
			cx = Vector3(cx.x, 0.08, cx.z).normalized()
		# not at the eyes, and not over to the right: the left arm would reach across the stone
		tries.append([(maxf(0.0, cx.dot(eyes) - CHISEL_SIGHT) + maxf(0.0, cx.dot(right) - 0.10)) * 20.0 + i * 0.05, cx])
	tries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# where the rock is uneven its flat side would lie on a ridge, the tip in the
	# air: then the next way to hold it, until the tip touches the rock
	var hold := Transform3D()
	var gap := INF
	for twist: float in CHISEL_TWIST:
		if gap < CHISEL_FAR + 0.003:
			break                         # its edge lies along the seam unless the tip hangs too far off, or an arm is in the way
		for t: Array in (tries if twist == 0.0 else tries.slice(0, 8)):
			var there := _chisel_on(g, tip_at, n, t[1], twist)
			var far := (there * CHISEL_TIP).distance_to(tip_at)
			var off := far + float(t[0]) * 0.004 + maxf(0.0, far - CHISEL_FAR) * 6.0
			if off < gap - 0.0004:
				gap = off
				hold = there
			if far < CHISEL_NEAR:
				break
	var cb := hold.basis
	var tdir := -cb.x
	var butt := hold * CHISEL_BUTT
	var hz := tdir
	# its handle lies across the picture too, up and to the right hand, and never
	# comes toward the eyes
	var hx := eyes.cross(hz).normalized()
	if hx.dot(right * 0.80 + up * 0.62) < 0.0:
		hx = -hx
	hx = hx.rotated(hz, deg_to_rad(HAMMER_AWAY) * signf(hx.cross(-eyes).dot(hz)))
	var hb := Basis(hx, hz.cross(hx), hz)
	var strike := Transform3D(hb, butt - tdir * 0.002 - hb * HAMMER_FACE)
	return {
		"hold": hold,
		"jolt": Transform3D(cb, hold.origin + tdir * 0.003),
		"strike": strike,
		"grip": strike * HAMMER_GRIP,
		"axis": hb.y,
		"out": n,
		"contact": tip_at,
		"side": Vector3(n.x, 0.0, n.z).normalized() if Vector2(n.x, n.z).length() > 0.05 else Vector3.BACK,
	}


## The chisel leaning along `cx` with its tip at `tip_at` on the shell, its blade
## turned `twist` degrees off the seam's direction; as near as the rock lets it.
func _chisel_on(g: Node3D, tip_at: Vector3, n: Vector3, cx: Vector3, twist: float) -> Transform3D:
	var cz := Vector3.UP.cross(n) if absf(n.y) < 0.95 else Vector3.RIGHT      # the edge lies along the seam
	cz = (cz - cx * cz.dot(cx)).normalized()
	if cz.cross(cx).y < 0.0:
		cz = -cz
	cz = cz.rotated(cx, deg_to_rad(twist))
	var b := Basis(cx, cz.cross(cx), cz)
	var there := Transform3D(b, tip_at - b * CHISEL_TIP)
	# a pit can still be narrower than the blade: lift the chisel along the
	# normal until the blade rests on its rim instead of in the stone
	for i in 3:
		var pen := _chisel_depth(g, there)
		if pen <= 0.0002:
			break
		there.origin += n * (pen + 0.0006)
	return there


## The hammer raised `deg` over the chisel of a plan().
static func swung(p: Dictionary, deg: float) -> Transform3D:
	return _about(p["strike"], p["grip"], p["axis"], -deg_to_rad(deg))


## How deep the chisel blade (CHISEL_PROBE) held at `hold` sits inside the shell.
func _chisel_depth(g: Node3D, hold: Transform3D) -> float:
	var outer: TriangleMesh = g.get_meta("outer_tree")
	var inv := g.transform.affine_inverse() * hold
	var pen := 0.0
	for v in CHISEL_PROBE:
		var q: Vector3 = inv * (v as Vector3)
		var d := q.length()
		var hit := MeshKit.ray_tree(outer, Vector3.ZERO, q / d)
		if not hit.is_empty():
			pen = maxf(pen, float(hit["distance"]) - d)
	return pen


static func _about(t: Transform3D, pivot: Vector3, axis: Vector3, ang: float) -> Transform3D:
	var r := Basis(axis.normalized(), ang)
	return Transform3D(r * t.basis, pivot + r * (t.origin - pivot))


## The crack from a struck place down (or up) to the seam.
func _branch(g: Node3D, dir: Vector3) -> void:
	var start := dir.normalized()
	var flat := Vector3(start.x, 0.0, start.z).normalized()
	var end := (flat * 0.998 + Vector3(0, SEAM_EDGE * 1.15 * signf(start.y), 0)).normalized()
	var side := start.cross(end).normalized()
	var pts: Array = []
	var steps := maxi(7, int(rad_to_deg(start.angle_to(end)) / 3.0))
	for i in steps + 1:
		var k := float(i) / steps
		var jitter := side * _rng.randf_range(-0.032, 0.032) * (0.0 if i == 0 or i == steps else 1.0)
		pts.append(_surface(g, (start.slerp(end, k) + jitter).normalized()))
	var half := _half_for(g, end)
	var st := _surface_tool()
	_strip(st, pts, 0.0036, (shell_data(shell)["rim"] as Color).lightened(0.18), false, 0.0009)
	_strip(st, pts, 0.0020, CRACK_COL, false, 0.0012)
	MeshKit.add_mesh(half, st.commit(), kept_matte(), Vector3.ZERO, "Branch")


## A miss leaves a small matte two-layer chisel mark on the struck half (see
## SCUFF_*). Its layers hug the shell facets and stand off along the hit normal;
## the mark goes away with the shell when it is collected or replaced.
func scuff(g: Node3D, dir: Vector3, p: Vector3, normal: Vector3) -> void:
	var n := normal.normalized()
	var half := _half_for(g, dir)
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


## A chalk ring round the weak place: it has been found.
func mark_found() -> void:
	var g := active
	var sp := _surface(g, sweet_dir())
	ring_mark(g, sp[0], (sp[1] as Vector3).normalized(), 0.0072, 0.0092, Color("eee3cd"), 0.0012, "ChalkRing", 0.22)


## The drill's pilot hole: a dark round hole with a bright metal edge.
func mark_drilled(dir: Vector3) -> void:
	var g := active
	var sp := _surface(g, dir)
	var n: Vector3 = (sp[1] as Vector3).normalized()
	ring_mark(g, sp[0], n, 0.0026, 0.0040, Color("a08a80"), 0.0012, "DrillRim", 0.1)
	ring_mark(g, sp[0], n, 0.0, 0.0028, Color("262129"), 0.0014, "DrillHole", 0.0)


## A flat ring (or disc, r0 = 0) laid on the shell, its edge a little uneven.
func ring_mark(g: Node3D, p: Vector3, n: Vector3, r0: float, r1: float, col: Color, lift: float, node_name: String, ragged: float) -> MeshInstance3D:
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
	return MeshKit.add_mesh(_half_for(g, p.normalized()), st.commit(), _scuff_material(), Vector3.ZERO, node_name)


func _scuff_material() -> StandardMaterial3D:
	return kept_matte(SCUFF_ROUGH, SCUFF_SPECULAR)


# --- opening ------------------------------------------------------------------

## The crack has gone all the way round: the lid comes off, turns over to the
## right and lies there on its back. The lower half stays on the turntable, full
## of sand, the crystal's tips showing; most of the lid's runs out.
func _open(g: Node3D) -> void:
	_begin()
	_set_quality()
	var r: float = g.get_meta("radius")
	var bottom := _half(g, "Bottom")
	var top := _half(g, "Top")
	var memory := shell == MEMORY
	if not instant and not memory:
		_wait_for_sand()
		for pair: Array in [[fine.fill, bottom], [fine.lid_fill, top]]:
			var f: SandFill = pair[0]
			f.get_parent().remove_child(f)
			(pair[1] as Node3D).add_child(f)
			f.transform = Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO) if f == fine.lid_fill else Transform3D()
			f.show_it()
			f.set_near_colour(Minerals.hint_color(mineral).lerp(Color("d8cfc2"), 0.45))
			f.visible = true
	if specimen != null:
		specimen.visible = true
	# the lid in bench space, then back into the geode's
	var place := g.transform
	var inv := place.affine_inverse()
	var start := place * top.transform
	var q0 := start.basis.get_rotation_quaternion()
	var way := Basis(Vector3.RIGHT, 0.10) * Basis(Vector3.FORWARD, PI) * start.basis.orthonormalized()
	var q1 := way.get_rotation_quaternion()
	var q_mid := (Basis(Vector3.FORWARD, PI * 0.5) * start.basis.orthonormalized()).get_rotation_quaternion()
	var keep := top.transform
	top.transform = inv * Transform3D(way, Vector3(slot.x + lid_at.x, 0, slot.z + lid_at.z))
	var low := INF
	for v in MeshKit.corners((top.get_node("Shell") as MeshInstance3D).mesh):
		low = minf(low, (place * (top.transform * ((top.get_node("Shell") as Node3D).transform * v))).y)
	var end := Vector3(slot.x + lid_at.x, surface_y - low, slot.z + lid_at.z)
	top.transform = keep
	var move := func(t: float) -> void:
		var e := ease(t, -1.7)
		var q := q0.slerp(q_mid, e * 2.0) if e < 0.5 else q_mid.slerp(q1, e * 2.0 - 1.0)
		var at := start.origin.lerp(end, e) + Vector3(0, sin(PI * t) * r * 1.25, 0)
		top.transform = inv * Transform3D(Basis(q), at)
		if t > 0.04 and t < 0.62 and not instant and not memory:
			_lid_runs_out(at, r)
	var done := func() -> void:
		_lid_lies = true
		var at := _world(place * Vector3(0, 0.01, 0))
		if memory:
			_sfx.play_chime("very_rare")
			_sparkle(place * specimen.position, "uncommon")
			memory_opened.emit(info_of(active).get("memory", ""), at)
			_set_state(State.REVEALED)
		else:
			geode_opened.emit(String(mineral), shell, _rarity(), integrity, quality, value_multiplier, at)
			var model := Minerals.model_of(mineral, quality)
			if not instant:
				fine.dirt.lay(model, specimen, _crumb_colour(), int(g.get_meta("seed")))
			fine.open(bottom, specimen, model)
			_set_state(State.DIGGING)
		_end()
	look("dig")
	said.emit("")                             # what was said about the crack is over
	if tools != null:
		tools.lay_down(not memory)
	if instant:
		move.call(1.0)
		done.call()
		return
	var cols := [shell_data(shell)["outer"], shell_data(shell)["rim"], SandFill.KINDS[shell]["light"] if not memory else shell_data(shell)["inner"]]
	for i in 14:
		var a := TAU * i / 14.0
		var out := Vector3(cos(a), 0, sin(a))
		crumbs.chips(place * (out * r * 1.01), out, 1, 0.0010, 0.0030, cols, 0.8, 0.34)
	crumbs.puff(place * Vector3.ZERO, Vector3(0, 0.03, 0), 6, cols[1], 0.008, 0.8)
	var tw := create_tween()
	tw.tween_interval(0.10)
	tw.tween_method(move, 0.0, 1.0, open_time)
	tw.tween_callback(func() -> void:
		sounds.once("knock_dull", 0.8, -8.0)
		done.call())


## The sand that was in the lid falls out while it is lifted and turned over.
func _lid_runs_out(at: Vector3, r: float) -> void:
	var kind: Dictionary = SandFill.KINDS[shell]
	for i in 3:
		var a := _rng.randf() * TAU
		var p := at + Vector3(cos(a), 0, sin(a)) * r * sqrt(_rng.randf()) * 0.62
		crumbs.chip(p, Vector3(_rng.randf_range(-0.05, 0.05), -0.15, _rng.randf_range(-0.05, 0.05)), _rng.randf_range(0.0004, 0.0010), kind["light"] if i > 0 else kind["dark"], 0.9, 1.5)
	if _rng.randf() < 0.5:
		crumbs.puff(at + Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4)) * r, Vector3(0, -0.035, 0), 1, kind["dust"], 0.0070, 0.9, 0.06)


func _crumb_colour() -> Color:
	return SandFill.KINDS[shell]["dark"]


static func quality_for(value: int) -> Array:
	for q in QUALITY:
		if value >= int(q[0]):
			return [q[1], q[2]]
	return [QUALITY[-1][1], QUALITY[-1][2]]


func _set_quality() -> void:
	var q := quality_for(integrity)
	quality = q[0]
	value_multiplier = q[1]


## How a stone of this quality looks (Minerals.specimen).
static func apply_quality(sp: Node3D, q: String, clean := 1.0) -> void:
	sp.set_meta("quality", q)
	var w := wear_of(q, clean)
	if w != Vector2.ZERO:
		dull(sp, w.x, w.y)


## (how much rougher, how much dirt lies on it): nothing for a whole, clean stone.
static func wear_of(q: String, clean: float) -> Vector2:
	var dusty := snappedf(clampf((0.9 - clean) / 0.6, 0.0, 1.0), 0.25)      # what the brush left on it
	return Vector2(float({"catlak": 0.18, "kirik": 0.32}.get(q, 0.0)) + 0.30 * dusty, dusty)


static var _worn := {}


## The mesh of a stone with that wear, for the many on the shelves (made once).
static func worn_mesh(model: StringName, mesh: Mesh, wear: Vector2) -> Mesh:
	if wear == Vector2.ZERO:
		return mesh
	var key := [model, wear]
	if not _worn.has(key):
		var m := mesh.duplicate() as Mesh
		for i in m.get_surface_count():
			var look := m.surface_get_material(i) as BaseMaterial3D
			if look != null:
				m.surface_set_material(i, _worn_look(look, wear.x, wear.y))
		_worn[key] = m
	return _worn[key]


## A cracked stone is still one whole stone, just a little rougher and duller:
## a duplicate of its baked material, the textures kept. The roughness map is
## multiplied by the material's roughness, so the multiplier is raised until
## the map's mean lands `more` higher. `dusty` (0..1) lays rock dust over it.
static func dull(sp: Node3D, more: float, dusty := 0.0) -> void:
	var mi := sp.get_node("Stone") as MeshInstance3D
	var looks: Array[Material] = []
	sp.set_meta("cracked_materials", looks)    # outlive the stone's mesh instance when it is freed
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if m == null:
			continue
		var c := _worn_look(m, more, dusty)
		looks.append(c)
		mi.set_surface_override_material(i, c)


static func _worn_look(m: BaseMaterial3D, more: float, dusty: float) -> BaseMaterial3D:
	var c := m.duplicate() as BaseMaterial3D
	var mean := GeodeModels.rough_mean(m) * m.roughness
	c.roughness = m.roughness * minf(1.0, mean + more) / maxf(mean, 0.01)
	c.albedo_color = m.albedo_color.darkened(0.08).lerp(DUST_COL, 0.62 * dusty)
	if c.emission_enabled:
		c.emission_energy_multiplier = m.emission_energy_multiplier * 0.5
	return c


# --- out of the sand, clean, on the tray -----------------------------------------------

## FineWork: the tongs have pulled the crystal out.
func _crystal_out() -> void:
	_set_state(State.CLEANING)
	look("hand")
	var rare := _rarity()
	_sfx.play_chime(rare)
	if not instant:
		_sparkle(specimen.position + Vector3(0, 0.02, 0), rare)


## FineWork: there is no dirt left on it.
func _crystal_clean() -> void:
	_set_quality()
	_set_state(State.REVEALED)


## A few sparks in the stone's colour, more for a rare one.
func _sparkle(at: Vector3, rare: String) -> void:
	if instant:
		return
	var tone := Minerals.hint_color(mineral)
	var n: int = {"common": 4, "uncommon": 8, "rare": 12, "very_rare": 18}.get(rare, 4)
	for i in n:
		var a := TAU * i / n + _rng.randf() * 0.5
		var p0 := at + Vector3(cos(a) * 0.022, 0.004, sin(a) * 0.022)
		crumbs.mote(p0, p0 + Vector3(cos(a) * 0.028, _rng.randf_range(0.03, 0.07), sin(a) * 0.028), tone.lerp(SPARK_COL, 0.35), 0.0022, 0.9, _rng.randf_range(0.5, 0.9))


func _collect() -> void:
	_begin()
	_set_quality()
	cleaned = fine.clean() if fine.is_open() else 1.0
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
	if fine.is_open():
		fine.close()
	sit_back()
	if tools != null:
		tools.lay_down(false)
	rolling = true
	var spot: Vector3 = tray_target.call() if tray_target.is_valid() else BenchProps.tray_slot(_rng.randi_range(0, 3))
	var target := tray.transform * (spot + Vector3(0, 0.027, 0))
	var sp_start := sp.position
	var big := sp.scale.x
	var arc := func(t: float) -> void:
		var e := ease(t, -1.6)
		sp.position = sp_start.lerp(target, e) + Vector3(0, sin(PI * t) * 0.15, 0)
		sp.scale = Vector3.ONE * maxf(0.01, 1.0 - ease(t, 2.2)) * big
	# the empty halves slide apart a little and shrink away
	var halves := [_half(g, "Bottom"), _half(g, "Top")]
	var h_start := [halves[0].position, halves[1].position]
	var h_turn := [halves[0].basis, halves[1].basis]
	_lid_lies = false
	crumbs.sweep()
	var fade := func(t: float) -> void:
		for i in 2:
			var h: Node3D = halves[i]
			var p: Vector3 = h_start[i]
			h.transform = Transform3D((h_turn[i] as Basis).scaled(Vector3.ONE * maxf(0.01, 1.0 - t)), p)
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
			_wait_for_sand()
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
		rolling = false
		if next:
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

## A good blow: a few small warm sparks.
func sparks(at: Vector3, side: Vector3) -> void:
	for i in _rng.randi_range(3, 6):
		var a := atan2(side.z, side.x) + _rng.randf_range(-1.0, 1.0)
		var to := at + Vector3(cos(a) * _rng.randf_range(0.02, 0.05), _rng.randf_range(0.01, 0.04), sin(a) * _rng.randf_range(0.02, 0.05))
		crumbs.mote(at, to, SPARK_COL, 0.0013, 1.0, _rng.randf_range(0.18, 0.30))


## Two or three motes of dust tremble on the shell where the listener is.
func _probe_fx(dir: Vector3) -> void:
	if instant or active == null:
		return
	var sp := _surface(active, dir)
	var at := active.transform * ((sp[0] as Vector3) + (sp[1] as Vector3) * 0.003)
	for i in 3:
		var jitter := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1), _rng.randf_range(-1, 1)) * 0.004
		crumbs.mote(at, at + jitter, StationMats.ROCK_RIM, 0.0012, 0.0, 0.3)


## The picture gives a tiny, quickly damped nudge.
func shake(strength: float) -> void:
	if instant or not is_inside_tree() or not input_enabled:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	var dir := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
	var f := func(t: float) -> void:
		var k := (1.0 - t) * sin(t * PI * 5.0) * strength * shake_pos
		cam.h_offset = dir.x * k
		cam.v_offset = dir.y * k
	_shake_tween = create_tween()
	_shake_tween.tween_method(f, 0.0, 1.0, 0.16)


# --- bookkeeping --------------------------------------------------------------

func _begin() -> void:
	_anims += 1
	_busy = true


func _end() -> void:
	_anims = maxi(_anims - 1, 0)
	if _anims > 0:
		return
	_busy = false
	_run_pending()


func _run_pending() -> void:
	if _pending.is_empty() or _busy or rolling or split.is_running():
		return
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
