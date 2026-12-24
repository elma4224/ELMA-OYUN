class_name SplitWork
extends Node3D
## Splitting a closed geode by hand. Somewhere on the shell is the place where
## it gives way (GeodeBench.sweet_dir): a light tap there rings hollow, beside
## it dull. The first good blow starts a crack that runs both ways along the
## seam; every other blow has to meet one of its two ends and drives that end
## on. When the ends meet the geode falls apart.
##   short press   a light tap, to listen (it leaves a chalk dot, warmer the
##                 nearer it was)
##   hold, let go  the hammer goes up and down while the button is held: how
##                 high it stands when it is let go is the force of the blow
## Each shell wants its own force (BANDS): too soft and the chisel bounces off,
## too hard and the crystal inside suffers.
## The chisel follows the pointer over the stone, the hammer stays ready over it.

signal cracked                                 ## the crack has stopped running

const TAP_TIME := 0.18                         # a shorter press only listens
const RISE_TIME := 0.72                        # the hammer from below to the top
const DOWN_TIME := 0.075
const BACK_TIME := 0.20
const LOW_DEG := 9.0                           # hammer raised for no force ..
const HIGH_DEG := 48.0                         # .. and for all of it
const HOVER := 0.0075                          # the chisel waits this far off the shell
const ASIDE := Vector3(2.5, 1.0, 0.0)          # out swings the hammer so far for each metre the chisel has to go ..
const ASIDE_MOST := 0.14                       # .. but for no more metres than this ..
const TURN_ASIDE := Vector3(0.056, 0.022, 0.0) # .. and so far for each radian it has to turn itself
const RUN_SPEED := 5.5                         # radians per second
const NEAR_END := 14.0                         # degrees: met the crack's end
const BESIDE := 28.0                           # degrees: only half
const OFF_SEAM := 24.0                         # degrees above or below the seam
const SLIP := 12.0                             # integrity a blow beside it costs
const DOTS := 10                               # chalk dots that stay
const HEARD := 0.93                            # so near, the place is found
## Force of a good blow, 0 .. 1, per shell and tool.
const BANDS := {
	"standart_gri": {"hammer": Vector2(0.55, 0.82)},
	"kumtasi_kehribar": {"hammer": Vector2(0.24, 0.44), "mallet": Vector2(0.35, 0.82)},
	"arduvaz_mavi": {"hammer": Vector2(0.48, 0.64), "wedge": Vector2(0.38, 0.80)},
	"demir_murdum": {"hammer": Vector2(0.88, 1.0), "drilled": Vector2(0.66, 0.92)},
	"buz_kabuk": {"hammer": Vector2(0.28, 0.50)},
}
## Degrees the crack runs at a good blow.
const RUN := {"standart_gri": 100.0, "kumtasi_kehribar": 80.0, "arduvaz_mavi": 72.0, "demir_murdum": 60.0, "buz_kabuk": 90.0}
const DRILL_RUN := 120.0

enum Phase { FREE, SET, RAISE, DOWN, BACK }

var gb: GeodeBench
var phase := Phase.FREE
var power := 0.0                               # 0 .. 1 while the hammer is up
var aim := {}                                  # {dir, p, n} (geode space) under the chisel
var started := false                           # there is a crack
var from := 0.0                                # where it began (azimuth, atan2(z, x))
var left := 0.0                                # how far it goes each way (radians)
var right := 0.0
var shown_left := 0.0                          # as far as it is drawn
var shown_right := 0.0
var good_end := 0                              # slate: the end that gives way (-1 / 1), 0: both
var taps := 0                                  # on this geode
var heard := 0.0                               # how the last tap rang, 0 .. 1

var _mouse := Vector2.ZERO
var _t := 0.0
var _tapping := false
var _plan := {}
var _raised := 0.0                             # degrees the hammer comes down from
var _verdict := {}
var _dots: Array[Node3D] = []
var _said := {}
var _edge: MeshInstance3D                      # broken, pale edge of the crack
var _gap: MeshInstance3D                       # the dark in it
var _glow: MeshInstance3D                      # the stone's colour shining through, near the end
var _glow_mat: StandardMaterial3D
var _awake := false
var _dust := 0.0
var _rng := RandomNumberGenerator.new()


func setup(bench: GeodeBench) -> void:
	gb = bench
	name = "SplitWork"
	_edge = _part("Edge", GeodeBench.kept_matte(0.92))
	_gap = _part("Gap", GeodeBench.kept_matte(0.92))
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.roughness = 0.4
	_glow_mat.emission_enabled = true
	_glow_mat.emission_energy_multiplier = 0.0
	_glow = _part("Hint", _glow_mat)


func _part(n: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = ArrayMesh.new()
	mi.material_override = mat
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Another geode lies on the turntable.
func begin() -> void:
	started = false
	left = 0.0
	right = 0.0
	shown_left = 0.0
	shown_right = 0.0
	good_end = 0
	taps = 0
	power = 0.0
	phase = Phase.FREE
	aim = {}
	_verdict = {}
	_dots.clear()                               # they go with their shell
	_said.clear()
	for mi: MeshInstance3D in [_edge, _gap, _glow]:
		mi.visible = false


static func azimuth(dir: Vector3) -> float:
	return atan2(dir.z, dir.x)


## Which entry of BANDS counts now.
func tool_key() -> String:
	if gb.shell == "demir_murdum":
		return "drilled" if gb.active != null and gb.active.has_meta("drilled") else "hammer"
	if gb.tools != null:
		for id: String in [gb.tools.head(), gb.tools.blade()]:
			if BANDS[gb.shell].has(id) and id != "hammer":
				return id
	return "hammer"


func band() -> Vector2:
	return BANDS[gb.shell][tool_key()] if BANDS.has(gb.shell) else Vector2(0.5, 0.8)


## Radians a good blow drives the crack on.
func run_length() -> float:
	return deg_to_rad(RUN.get(gb.shell, 100.0)) * (2.0 if tool_key() == "wedge" else 1.0)


## How many good blows this shell needs at best.
static func blows(shell: String) -> int:
	return ceili(360.0 / float(RUN.get(shell, 100.0)) - 0.01)


## 0 .. 1 of the way round.
func share() -> float:
	return clampf((left + right) / TAU, 0.0, 1.0)


func is_running() -> bool:
	return shown_left < left or shown_right < right


## The two ends of the crack as directions (geode space).
func end_dir(side: int) -> Vector3:
	var a := from + right if side > 0 else from - left
	return Vector3(cos(a), 0.0, sin(a))


# --- listening ----------------------------------------------------------------------------------

## 1 on the spot itself, 0 far from it. Once there is a crack the shell rings at
## its ends: that is where the next blow belongs. (Slate: more at the one that
## gives way.)
func nearness(dir: Vector3) -> float:
	if not started:
		return _ring_of(dir, gb.sweet_dir())
	var near := 0.0
	for side: int in [-1, 1]:
		near = maxf(near, _ring_of(dir, end_dir(side)) * (0.6 if good_end == -side else 1.0))
	return near


static func _ring_of(dir: Vector3, spot: Vector3) -> float:
	return 1.0 - smoothstep(4.0, 80.0, rad_to_deg(dir.angle_to(spot)))


## A light tap at `dir` (geode space). Returns how near it was, 0 .. 1.
func tap(dir: Vector3) -> float:
	taps += 1
	var near := nearness(dir)
	heard = near
	var hollow := pow(near, 1.6)
	gb.sounds.once("knock_dull", 0.94 + 0.10 * near, linear_to_db(maxf(0.05, 1.0 - 0.85 * hollow)) - 6.0)
	if hollow > 0.02:
		gb.sounds.once("knock_ring", 0.86 + 0.26 * near, linear_to_db(hollow) - 3.0)
	gb.kick(0.10, false)
	_dot(dir, near)
	if started:
		_once("end" if near >= HEARD else "ends", "Çatlağın ucu burada, ses boş geliyor. Buraya vur." if near >= HEARD else "Damar çatlağın ucunda sürüyor. Ucuna yaklaştıkça ses tınlar.")
	elif near >= HEARD and not gb.active.has_meta("found"):
		gb.active.set_meta("found", true)
		gb.mark_found()
		gb.sounds.once("knock_ring", 1.22, -9.0)
		gb.said.emit("Burası boş ses veriyor. Şimdi vur.")
	elif taps == 1:
		gb.said.emit("Ses tok. Damarın yanında ses tınlar, biraz öteyi dinle." if near < 0.55 else "Tınlamaya başladı, damar yakın.")
	return near


## A chalk dot where the hammer tapped, grey to orange.
func _dot(dir: Vector3, near: float) -> void:
	if gb.instant:
		return
	var sp := gb._surface(gb.active, dir)
	var col := Color("b9b4aa").lerp(Color("dd7a3f"), smoothstep(0.25, 0.95, near))
	var mi := gb.ring_mark(gb.active, sp[0], (sp[1] as Vector3).normalized(), 0.0, lerpf(0.0016, 0.0030, near), col, 0.0011, "ChalkDot", 0.5)
	_dots.append(mi)
	if _dots.size() > DOTS:
		var old: Node3D = _dots.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## The first crack shakes the chalk off: the next dots speak of its ends.
func _drop_dots() -> void:
	for d: Node3D in _dots:
		if is_instance_valid(d):
			d.queue_free()
	_dots.clear()


# --- a blow ------------------------------------------------------------------------------------------

## What a blow at `dir` (geode space) with `force` 0 .. 1 does:
## {dir, force, dud, place "good" / "weak" / "off", feel "soft" / "good" /
## "hard", end -1 / 0 / 1, run (radians), hurt}.
func judge(dir: Vector3, force: float) -> Dictionary:
	var v := {"dir": dir, "force": force, "dud": gb.is_dud(), "place": "off", "feel": "good", "end": 0, "run": 0.0, "hurt": 0.0}
	if v["dud"]:
		return v
	var b := band()
	v["feel"] = "soft" if force < b.x else ("hard" if force > b.y else "good")
	if not started:
		if gb.is_sweet_dir(dir):
			v["place"] = "good"
	elif absf(rad_to_deg(asin(clampf(dir.normalized().y, -1.0, 1.0)))) <= OFF_SEAM:
		var best := INF
		for side: int in [-1, 1]:
			var e := absf(rad_to_deg(wrapf(azimuth(dir) - azimuth(end_dir(side)), -PI, PI)))
			if e < best:
				best = e
				v["end"] = side
		v["place"] = "good" if best <= NEAR_END else ("weak" if best <= BESIDE else "off")
	if v["feel"] == "soft":
		return v                                 # it bounces: nothing gained, nothing lost
	if v["place"] == "off":
		v["end"] = 0
		var soft := 0.4 if gb.tools != null and gb.tools.head() == "mallet" else 1.0
		v["hurt"] = SLIP * soft * lerpf(0.5, 1.0, force) * (1.0 if _said.has("off") else 0.5)
		return v
	var run := run_length()
	if v["place"] == "weak":
		run *= 0.5
		v["hurt"] = 4.0
	if good_end != 0 and v["end"] != 0 and v["end"] != good_end:
		run *= 0.5
	if v["feel"] == "hard":
		run *= 1.15
		v["hurt"] = float(v["hurt"]) + lerpf(4.0, 12.0, clampf((force - b.y) / maxf(1.0 - b.y, 0.05), 0.0, 1.0))
	v["run"] = run
	return v


## The whole blow at once, without the player's hand (tests, GeodeBench.press).
func strike(dir: Vector3, force: float) -> Dictionary:
	var sp := gb._surface(gb.active, dir)
	aim = {"dir": dir, "p": sp[0], "n": sp[1]}
	_plan = gb.plan(gb.active, aim)
	var v := judge(dir, force)
	if gb.instant:
		_land(v)
		return v
	_verdict = v
	_tapping = false
	_raised = lerpf(LOW_DEG, HIGH_DEG, force)
	gb.chisel.transform = _plan["hold"]
	_come_down()
	return v


## The force right in the middle of what this shell wants.
func good_force() -> float:
	return (band().x + band().y) * 0.5


## Where the next good blow belongs (geode space).
func next_dir() -> Vector3:
	if not started:
		return gb.sweet_dir()
	return end_dir(good_end if good_end != 0 else 1)


## The hammer has come down on the chisel.
func _land(v: Dictionary) -> void:
	var g := gb.active
	var contact: Vector3 = _plan["contact"]
	var side: Vector3 = _plan["side"]
	var d := GeodeBench.shell_data(gb.shell)
	gb.start_cracking()
	if v["dud"]:
		gb._sfx.play_strike(false)
		gb.kick(0.5, false)
		gb.say_wrong_tool()
		gb.hit_done(v, contact)
		return
	if v["feel"] == "soft":
		gb.sounds.once("skip", 1.0, -9.0)
		gb.kick(0.18, false)
		_once("soft", "Vuruş zayıf kaldı, keski sekti. Biraz daha basılı tut.")
		gb.hit_done(v, contact)
		return
	if float(v["hurt"]) > 0.0:
		gb.hurt(v["hurt"])
	if v["place"] == "off":
		gb._sfx.play_strike(false)
		gb.crumbs.chips(contact, side, _rng.randi_range(3, 5), 0.0015, 0.0040, [GeodeBench.MISS_DUST, d["outer"]])
		gb.crumbs.puff(contact, side * 0.02, 2, GeodeBench.MISS_DUST, 0.004)
		gb.kick(0.7, false)
		gb.shake(0.5)
		gb.scuff(g, v["dir"], aim["p"], aim["n"])
		_once("off", "Burada kabuk kalın. Önce hafif hafif vurup damarı dinle." if not started else "Çatlağın ucu burada değil. Çatlağı takip et, ucuna vur.")
		gb.hit_done(v, contact)
		return
	gb.hit_index += 1
	var f := share()
	gb._sfx.play_strike(true, f)
	gb.crumbs.chips(contact, side, _rng.randi_range(6, 10), 0.0022 + 0.001 * f, 0.0060 + 0.002 * f, [d["outer"], d["rim"], d["inner"]])
	gb.crumbs.puff(contact, side * 0.03, 3, (d["rim"] as Color), 0.005)
	gb.sparks(contact, side)
	gb.kick(1.0, true)
	gb.shake(0.7 + 0.5 * float(v["force"]))
	if v["feel"] == "hard":
		_once("hard", "Fazla sert vurdun, içerisi zarar görüyor. Çekici daha alçaktan bırak.")
	elif v["place"] == "weak":
		_once("weak", "Ucun yanına geldi, çatlak az yürüdü.")
	else:
		gb.said.emit("")                      # "vur" has been done
	drive(v["run"], v["end"], v["dir"])
	gb.hit_done(v, contact)
	settle()


## The crack runs on: from `dir` both ways when it is new, else at one end.
## settle() comes after it.
func drive(run: float, side: int, dir: Vector3) -> void:
	if not started:
		started = true
		_drop_dots()
		from = azimuth(dir)
		left = run * 0.5
		right = run * 0.5
		gb.crack_began(dir)
	elif side < 0:
		left += run
	else:
		right += run
	var over := left + right - TAU
	if over > 0.0 or TAU - left - right < 0.05:
		if side < 0:
			left -= over
		else:
			right -= over
	good_end = 0
	if GeodeBench.shell_data(gb.shell)["sweet"] == "wandering" and share() < 0.995:
		good_end = 1 if _rng.randf() < 0.5 else -1


## Without animations the crack is there at once.
func settle() -> void:
	if not gb.instant:
		return
	shown_left = left
	shown_right = right
	draw_crack()
	_after_run()


func _after_run() -> void:
	gb.crack_moved()
	cracked.emit()


func _once(id: String, text: String) -> void:
	if not _said.has(id):
		_said[id] = true
		gb.said.emit(text)


# --- the hand's work, frame by frame ----------------------------------------------------------------------

func _process(delta: float) -> void:
	if gb != null:
		step(minf(delta, 0.05))


## Whether hammer and chisel are in the hands and there is something to split.
func awake() -> bool:
	return gb.input_enabled and gb.has_geode() and gb.state in [GeodeBench.State.IDLE, GeodeBench.State.CRACKING] \
		and (gb.tools == null or gb.tools.seated and not gb.tools.is_touch()) and not gb.rolling


func step(delta: float) -> void:
	if is_running():
		_run_on(delta)
	var on := awake()
	if on != _awake:
		_awake = on
		if not on and phase in [Phase.SET, Phase.RAISE]:
			phase = Phase.FREE
	if gb.instant or not (on or phase in [Phase.DOWN, Phase.BACK]):
		return
	if gb.tools != null and (gb.tools.is_flying(gb.hammer) or gb.tools.is_flying(gb.chisel)):
		return
	_t += delta
	match phase:
		Phase.FREE:
			_look_for_place()
			_ready_tools(delta)
		Phase.SET:
			_bring(_plan["hold"], _hammer_at(LOW_DEG), delta, 40.0, 26.0)
			if _t >= TAP_TIME:
				phase = Phase.RAISE
				_t = 0.0
		Phase.RAISE:
			var k := fposmod(_t / RISE_TIME, 2.0)
			power = k if k <= 1.0 else 2.0 - k
			gb.chisel.transform = _plan["hold"]
			_go(gb.hammer, _hammer_at(lerpf(LOW_DEG, HIGH_DEG, power)), delta, 45.0)
		Phase.DOWN:
			var time := 0.045 if _tapping else DOWN_TIME
			var k := clampf(_t / time, 0.0, 1.0)
			gb.hammer.transform = _hammer_at(_raised * (1.0 - k * k))
			if k >= 1.0:
				phase = Phase.BACK
				_t = 0.0
				if _tapping:
					tap(aim["dir"])
				else:
					gb.chisel.transform = _plan["jolt"]
					_land(_verdict)
		Phase.BACK:
			var k := clampf(_t / (0.10 if _tapping else BACK_TIME), 0.0, 1.0)
			gb.hammer.transform = _hammer_at((5.0 if _tapping else 17.0) * sin(PI * 0.5 * k))
			if k >= 1.0:
				phase = Phase.FREE
				power = 0.0
				if not _tapping:
					gb._end()
				if _down:                           # the button is already down again
					press()


func _hammer_at(deg: float) -> Transform3D:
	return GeodeBench.swung(_plan, deg)


static func _go(n: Node3D, to: Transform3D, delta: float, rate: float) -> void:
	var k := 1.0 - exp(-delta * rate)
	n.transform = Transform3D(Basis(n.transform.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), n.transform.origin.lerp(to.origin, k))


## The place under the pointer.
func _look_for_place() -> void:
	var cam := gb.get_viewport().get_camera_3d() if gb.is_inside_tree() else null
	aim = {}
	if cam == null or gb.shell == GeodeBench.MEMORY:
		return
	var hit: Variant = gb._ray_geode(cam.project_ray_origin(_mouse), cam.project_ray_normal(_mouse))
	if hit == null:
		return
	var dir := gb.dir_of(gb._from_world(hit))
	var sp := gb._surface(gb.active, dir)
	aim = {"dir": dir, "p": sp[0], "n": sp[1]}


func _ready_tools(delta: float) -> void:
	if aim.is_empty():
		_go(gb.chisel, gb._chisel_rest, delta, 9.0)
		_go(gb.hammer, gb._hammer_rest, delta, 9.0)
		return
	_plan = gb.plan(gb.active, aim)
	var hold: Transform3D = _plan["hold"]
	hold.origin += (_plan["out"] as Vector3) * HOVER
	var up := _hammer_at(20.0)
	up.origin += (_plan["out"] as Vector3) * HOVER + Vector3(0.016, 0.018, 0.010)
	_bring(hold, up, delta, 17.0, 13.0)


## Both tools on their way to a place. The hammer swings out to the side as long
## as the chisel is not there yet or it has to turn far itself: its arm would go
## through the other one.
func _bring(hold: Transform3D, up: Transform3D, delta: float, quick: float, slow: float) -> void:
	var far := gb.chisel.transform.origin.distance_to(hold.origin)
	var turn := gb.hammer.transform.basis.get_rotation_quaternion().angle_to(up.basis.get_rotation_quaternion())
	_go(gb.chisel, hold, delta, quick)
	_go(gb.hammer, up.translated(ASIDE * minf(far, ASIDE_MOST) + TURN_ASIDE * maxf(0.0, turn - 0.5)), delta, slow)


var _down := false


## Returns whether the event was used.
func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position
		return false
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_mouse = button.position
		_down = button.pressed
		if button.pressed:
			return press()
		return release()
	if button != null and button.button_index == MOUSE_BUTTON_RIGHT and button.pressed and phase in [Phase.SET, Phase.RAISE]:
		phase = Phase.FREE                          # thought better of it
		power = 0.0
		return true
	if event.is_action_pressed("ui_accept"):
		_down = true
		return press()
	if event.is_action_released("ui_accept"):
		_down = false
		return release()
	return false


## The button goes down: the chisel is set where the pointer is.
func press() -> bool:
	if not awake() or phase != Phase.FREE or is_running():
		return false
	_look_for_place()
	if aim.is_empty() or not gb.may_strike():
		return false
	_plan = gb.plan(gb.active, aim)
	phase = Phase.SET
	_t = 0.0
	power = 0.0
	gb.lean_in()
	return true


func release() -> bool:
	if phase == Phase.SET:
		_tapping = true
		_raised = LOW_DEG
		phase = Phase.DOWN
		_t = 0.0
		return true
	if phase == Phase.RAISE:
		_tapping = false
		_raised = lerpf(LOW_DEG, HIGH_DEG, power)
		_verdict = judge(aim["dir"], power)
		_come_down()
		return true
	return false


func _come_down() -> void:
	gb._begin()
	phase = Phase.DOWN
	_t = 0.0


# --- the crack -----------------------------------------------------------------------------------------------

func _run_on(delta: float) -> void:
	shown_left = move_toward(shown_left, left, RUN_SPEED * delta)
	shown_right = move_toward(shown_right, right, RUN_SPEED * delta)
	gb.tilt_lid(shown_left, shown_right, from)
	draw_crack()
	_dust -= delta
	if _dust <= 0.0 and gb.has_geode():
		_dust = 0.03
		for side: int in [-1, 1]:
			if side < 0 and shown_left >= left or side > 0 and shown_right >= right:
				continue
			var a := from + shown_right if side > 0 else from - shown_left
			var p := gb.active.transform * _rim_at(a, 1.03)
			gb.crumbs.chips(p, gb.active.basis * Vector3(cos(a), 0, sin(a)), 1, 0.0007, 0.0018, [GeodeBench.shell_data(gb.shell)["rim"]], 0.8, 0.30)
	if not is_running():
		_after_run()


## A point on the shell's cut lip at azimuth `a`, a little further out.
func _rim_at(a: float, grow: float, y := 0.0) -> Vector3:
	var rim: PackedVector3Array = gb.active.get_meta("rim")
	var k := fposmod(a / TAU, 1.0) * rim.size()
	var i := int(k) % rim.size()
	var p := rim[i].lerp(rim[(i + 1) % rim.size()], k - floorf(k))
	return Vector3(p.x * grow, y, p.z * grow)


## The crack belongs to the geode: wherever that turns, shakes or squashes, it goes along.
func follow(place: Transform3D) -> void:
	for mi: MeshInstance3D in [_edge, _gap, _glow]:
		mi.transform = place


## The crack as far as it has run: a jagged dark gap with a pale broken edge.
func draw_crack() -> void:
	var g := gb.active
	if g == null or not started:
		return
	for mi: MeshInstance3D in [_edge, _gap, _glow]:
		mi.visible = true
	follow(g.transform)
	var d := GeodeBench.shell_data(gb.shell)
	var long := shown_left + shown_right
	var width := lerpf(0.0009, 0.0021, smoothstep(0.05, 0.9, long / TAU))
	_ribbon(_edge, 1.0125, width * 1.9, 0.75, (d["rim"] as Color).lightened(0.18), 11, 0.0)
	_ribbon(_gap, 1.0150, width, 0.55, GeodeBench.CRACK_COL, 29, 0.0)
	var glow := smoothstep(0.55, 0.95, long / TAU)
	_glow.visible = glow > 0.0 and gb.mineral != &""
	if _glow.visible:
		var tone := Minerals.hint_color(gb.mineral)
		_glow_mat.albedo_color = tone.darkened(0.25)
		_glow_mat.emission = tone
		_glow_mat.emission_energy_multiplier = gb.hint_glow * 1.6 * glow
		_ribbon(_glow, 1.0165, width * 0.42, 0.3, Color.WHITE, 47, 0.18)


## A strip along the seam over the cracked part, `half` high to both sides
## (the lid's side follows the lid), ragged by `rough`, pointed at its ends.
func _ribbon(mi: MeshInstance3D, grow: float, half_high: float, rough: float, col: Color, salt: int, inset: float) -> void:
	var a0 := from - shown_left + inset
	var a1 := from + shown_right - inset
	var mesh := mi.mesh as ArrayMesh
	mesh.clear_surfaces()
	if a1 - a0 < 0.02:
		mi.visible = false
		return
	var closed := a1 - a0 > TAU - 0.02
	var n := clampi(int((a1 - a0) / 0.045), 4, 150)
	var lid := (gb.active.get_node("Top") as Node3D).transform
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		var taper := 1.0 if closed else minf(1.0, minf(a - a0, a1 - a) / 0.22 + 0.06)
		var h := half_high * taper
		var cell := int(roundf(a * 70.0))
		var up := h * (1.0 + rough * (_jag(cell * 7 + salt) - 0.35))
		var low := h * (1.0 + rough * (_jag(cell * 13 + salt + 3) - 0.35))
		var out := Vector3(cos(a), 0, sin(a))
		v.append(lid * _rim_at(a, grow, up))
		v.append(_rim_at(a, grow, -low))
		for k in 2:
			nrm.append(out)
			c.append(col)
		if i > 0:
			var b := i * 2
			idx.append_array([b - 2, b - 1, b, b - 1, b + 1, b])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


static func _jag(i: int) -> float:
	return float(posmod(hash(i * 7919 + 13), 1000)) / 999.0


## The geode fell apart: nothing is left of the crack, and the hammer is not
## swung any further.
func hide_crack() -> void:
	if phase in [Phase.DOWN, Phase.BACK] and not _tapping:
		gb._end()
	phase = Phase.FREE
	power = 0.0
	for mi: MeshInstance3D in [_edge, _gap, _glow]:
		mi.visible = false
