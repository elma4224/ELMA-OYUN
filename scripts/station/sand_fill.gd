class_name SandFill
extends Node3D
## The sand that fills one half of a geode, with the crystal stuck in it. It is a
## height field in the half's own space (y up, the seam at y = 0): sweep() brushes
## a soft furrow into it, blow() a hollow, and settle() lets it slide until every
## slope is gentle. The crystal comes out little by little, and freedom() says how
## much of the sand round it is gone. Nothing here can hurt the crystal. SandFill
## draws the sand itself; the crystal is a normal model that stands in it.

const N := 176                           # cells across
const REACH := 0.88                      # of the geode's radius: the disc ends inside the shell's wall
const MESH := 150                        # squares across the drawn disc
const FAR := -1.0                        # "no crystal here"
const BARE := 0.0013                     # an uncovered crystal: the sand lies this far under its skin
const RIM := -0.0013                     # the sand meets the shell just under the cut lip
const RING := 0.0046                     # the sand this close round the crystal holds it
const SECTORS := 24
const LID_LEVEL := -0.42                 # of the radius: so low lies what is left in the lid
const STEEP := 0.95                      # rise over run: the slope loose sand can keep
const SLIDE := 4.0                       # seconds it slides at most after a stroke
## What each shell is filled with: its sand from dark to bright, the odd grain
## that catches the light, and what flies up as dust.
const KINDS := {
	"standart_gri": {"dark": Color("9a8470"), "light": Color("d9c8ae"), "spark": Color("f6ecd9"), "dust": Color("cdbca4")},
	"kumtasi_kehribar": {"dark": Color("bd9560"), "light": Color("f0dcb6"), "spark": Color("fff0c9"), "dust": Color("e6d0aa")},
	"arduvaz_mavi": {"dark": Color("66798a"), "light": Color("b9c8d1"), "spark": Color("e6f0f4"), "dust": Color("a9b9c4")},
	"demir_murdum": {"dark": Color("83483a"), "light": Color("d09677"), "spark": Color("f0c9ab"), "dust": Color("bd8269")},
	"buz_kabuk": {"dark": Color("a8bccb"), "light": Color("eef5f7"), "spark": Color("ffffff"), "dust": Color("dde9ee")},
}
## How far a brush reaches (m) and how deep it goes over a centimetre of its way.
const TOOLS := {
	"scraper": {"half": 0.0092, "bite": 0.0036},
	"needle": {"half": 0.0132, "bite": 0.0042},
	"airpen": {"half": 0.0150, "bite": 0.0500},      # a second in one place
}

var shell := ""
var kind := {}
var radius := 0.063
var side := 0.111                        # width of the field (m)
var cell := 0.00063
var field := PackedFloat32Array()        # two values a cell: top of the sand, 0 as it lay .. 1 just moved
var first := PackedFloat32Array()        # how high the sand stood at first
var top := PackedFloat32Array()          # top of the crystal over each cell, FAR beside it
var low := PackedFloat32Array()          # and its underside
var ground := PackedFloat32Array()       # the shell's hollow
var grip := 1.0                          # how firmly the sand sits round this crystal (Minerals)
var goal := 0.0                          # brushed down to here, the sand no longer holds the crystal
var revealed := 0                        # cells of the crystal that are bare
var footprint := 0                       # cells it has in all

var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _tex: ImageTexture
var _hidden_tex: ImageTexture
var _dirty := false
var _ring := PackedInt32Array()          # cells close round the crystal
var _ring_sector := PackedInt32Array()
var _held := PackedByteArray()           # 1: sand close to the crystal, or over it
var _sector_free := PackedFloat32Array()
var _free := 0.0
var _free_old := true
var _streaks := 0.0                      # where the hairs of this stroke run
var _turn := 0                           # of settle(): which rows, how wide a step
var _sliding := {}                       # {at, half, t}: where it still slides
var _seed := 0
var _rng := RandomNumberGenerator.new()

static var _disc: ArrayMesh
static var _hollows := {}                # shell -> ground at radius 1 cell grid


func _init() -> void:
	name = "SandFill"
	_mi = MeshInstance3D.new()
	_mi.name = "Sand"
	_mi.mesh = _disc_mesh()
	_mat = ShaderMaterial.new()
	_mat.shader = Kept.shader("sand_fill")
	_mi.material_override = _mat
	add_child(_mi)


## Fills the half of `shell_id`. `stone` holds the crystal's triangles where it
## stands (empty: nothing in it, like the lid).
func fill(shell_id: String, p_radius: float, stone: PackedVector3Array, seed_value: int) -> void:
	work_out(shell_id, p_radius, stone, seed_value)
	show_it()


## The slow half of fill(), about a tenth of a second: it may run in another
## thread as long as nobody else touches this node. hollow_of() must have been
## asked for this shell before.
func work_out(shell_id: String, p_radius: float, stone: PackedVector3Array, seed_value: int) -> void:
	_seed = seed_value
	shell = shell_id
	kind = KINDS[shell_id]
	radius = p_radius
	side = 2.0 * REACH * radius
	cell = side / N
	_rng.seed = seed_value
	ground = hollow_of(shell_id)
	for i in ground.size():
		ground[i] *= radius
	var maps := raster(stone, side)
	top = maps[0]
	low = maps[1]
	_lay(seed_value)
	_find_ring(stone)
	field = PackedFloat32Array()
	field.resize(N * N * 2)
	for i in N * N:
		field[i * 2] = first[i]
	revealed = 0
	footprint = 0
	for i in N * N:
		if top[i] > FAR:
			footprint += 1
			if first[i] <= top[i]:
				revealed += 1
	_free_old = true
	_sliding = {}


## The quick half: the maps go to the graphics card.
func show_it() -> void:
	_look(_seed)
	_upload()


## How it lies at first: poured in and shaken flat, soft waves, a low mound over
## the crystal with its highest points showing.
func _lay(seed_value: int) -> void:
	var waves := FastNoiseLite.new()
	waves.seed = seed_value
	waves.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	waves.frequency = 1.0
	waves.fractal_type = FastNoiseLite.FRACTAL_NONE
	first = PackedFloat32Array()
	first.resize(N * N)
	var peak := FAR
	for t in top:
		peak = maxf(peak, t)
	var over := _blurred(top, 10, RIM)
	var lie := waves.get_noise_1d(3.7) * PI
	var way := Vector2(cos(lie), sin(lie))
	for j in N:
		var z := ((j + 0.5) / N - 0.5) * side
		for i in N:
			var x := ((i + 0.5) / N - 0.5) * side
			var k := j * N + i
			var r := sqrt(x * x + z * z) / (0.8 * radius)
			var soft := waves.get_noise_2d(x * 34.0, z * 34.0)
			var y := RIM - 0.0006 + 0.0015 * soft
			y += 0.00022 * sin((x * way.x + z * way.y) * 980.0 + 5.0 * waves.get_noise_2d(x * 60.0 + 9.0, z * 60.0)) * (0.5 + 0.5 * soft)
			if peak > FAR:
				y = maxf(y, minf(over[k] + 0.0012, peak - 0.0030))
				first[k] = lerpf(y, RIM, smoothstep(0.86, 1.02, r))
			else:                                    # the lid: a little sand in the bottom of a bowl
				first[k] = LID_LEVEL * radius + 2.2 * (y - RIM) if ground[k] < LID_LEVEL * radius + 0.0030 else FAR


## Box blur of a height map over the crystal; beside it `flat` counts.
func _blurred(src: PackedFloat32Array, r: int, flat: float) -> PackedFloat32Array:
	var a := src.duplicate()
	for i in a.size():
		a[i] = maxf(a[i], flat)
	var b := a.duplicate()
	for turn in 2:
		for line in N:
			var sum := 0.0
			var at := line * N if turn == 0 else line
			var step := 1 if turn == 0 else N
			for q in range(-r, r + 1):
				sum += a[at + clampi(q, 0, N - 1) * step]
			for q in N:
				b[at + q * step] = sum / (2 * r + 1)
				sum += a[at + mini(q + r + 1, N - 1) * step] - a[at + maxi(q - r, 0) * step]
		a = b.duplicate()
	return a


## The crystal broke: `stone` is what is left of it in the same place.
func reshape(stone: PackedVector3Array) -> void:
	var maps := raster(stone, side)
	top = maps[0]
	low = maps[1]
	var deep := goal
	_find_ring(stone)
	goal = deep
	_free_old = true
	_hidden_tex.update(Image.create_from_data(N, N, false, Image.FORMAT_RF, top.to_byte_array()))
	_dirty = true
	flush()


## The cells round the crystal that hold it, and how deep the sand must go.
func _find_ring(stone: PackedVector3Array) -> void:
	_ring = PackedInt32Array()
	_ring_sector = PackedInt32Array()
	_held = PackedByteArray()
	_held.resize(N * N)
	if stone.is_empty():
		return
	var lo := INF
	var hi := -INF
	for p in stone:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	goal = lo + 0.50 * (hi - lo)
	var r := int(ceil(RING / cell))
	var near := PackedByteArray()
	near.resize(N * N)
	for j in N:
		for i in N:
			if top[j * N + i] <= FAR:
				continue
			# only the outline spreads
			if i > 0 and j > 0 and i < N - 1 and j < N - 1 and top[j * N + i - 1] > FAR and top[j * N + i + 1] > FAR and top[(j - 1) * N + i] > FAR and top[(j + 1) * N + i] > FAR:
				continue
			for dj in range(maxi(-r, -j), mini(r, N - 1 - j) + 1):
				var w := int(sqrt(float(r * r - dj * dj)))
				for di in range(maxi(-w, -i), mini(w, N - 1 - i) + 1):
					near[(j + dj) * N + i + di] = 1
	for k in N * N:
		_held[k] = 1 if near[k] == 1 or top[k] > FAR else 0
		if near[k] == 1 and top[k] <= FAR and ground[k] < goal + 0.004:
			_ring.append(k)
			var a := atan2(float(k / N) - N * 0.5, float(k % N) - N * 0.5)
			_ring_sector.append(posmod(int(floor((a / TAU + 0.5) * SECTORS)), SECTORS))


## 0 .. 1 per sector round the crystal: how much of the sand there is gone.
## Sector 0 begins at -X and they go round toward -Z.
func sectors() -> PackedFloat32Array:
	if not _free_old and _sector_free.size() == SECTORS:
		return _sector_free
	var sum := PackedFloat32Array()
	var n := PackedInt32Array()
	sum.resize(SECTORS)
	n.resize(SECTORS)
	for q in _ring.size():
		var k := _ring[q]
		var from := first[k]
		var to := maxf(goal, ground[k])
		var s := _ring_sector[q]
		sum[s] += 1.0 if from - to < 0.001 else clampf((from - field[k * 2]) / (from - to), 0.0, 1.0)
		n[s] += 1
	_sector_free = sum
	_free = 0.0
	for s in SECTORS:
		_sector_free[s] = smoothstep(0.30, 0.86, sum[s] / n[s]) if n[s] > 0 else 1.0
		_free += _sector_free[s] / SECTORS
	_free_old = false
	return _sector_free


## 0: stuck fast, 1: nothing holds the crystal any more.
func freedom() -> float:
	if _ring.is_empty():
		return 1.0
	sectors()
	return _free


# --- brushing --------------------------------------------------------------------------------

func cell_at(p: Vector3) -> int:
	var i := int((p.x / side + 0.5) * N)
	var j := int((p.z / side + 0.5) * N)
	return j * N + i if i >= 0 and j >= 0 and i < N and j < N else -1


func height(x: float, z: float) -> float:
	var i := clampi(int((x / side + 0.5) * N), 0, N - 1)
	var j := clampi(int((z / side + 0.5) * N), 0, N - 1)
	return field[(j * N + i) * 2]


## Where a ray (this node's space) meets sand or crystal:
## {point, normal, crystal}, or {} beside the stone.
func hit(from: Vector3, dir: Vector3) -> Dictionary:
	if dir.y > -0.02:
		return {}
	var ceiling := 0.022
	var p := from + dir * ((ceiling - from.y) / dir.y) if from.y > ceiling else from
	var step := dir * (0.0006 / maxf(-dir.y, 0.35))
	for n in 170:
		var k := cell_at(p)
		if k >= 0:
			var sand := field[k * 2]
			var gem := top[k]
			if p.y <= sand or p.y <= gem:
				if p.x * p.x + p.z * p.z > pow(0.83 * radius, 2):
					return {}
				return {"point": p, "normal": normal_at(p.x, p.z), "crystal": gem >= sand}
		p += step
	return {}


## What a finger would feel there: the sand, or the crystal where it stands out.
func skin_at(x: float, z: float) -> float:
	var k := cell_at(Vector3(x, 0, z))
	return maxf(field[k * 2], top[k]) if k >= 0 else 0.0


func normal_at(x: float, z: float) -> Vector3:
	var d := cell * 3.0
	return Vector3(height(x - d, z) - height(x + d, z), 2.0 * d, height(x, z - d) - height(x, z + d)).normalized()


## Whether the crystal lies bare at `p`.
func is_bare(p: Vector3) -> bool:
	var k := cell_at(p)
	return k >= 0 and top[k] > FAR and field[k * 2] <= top[k]


func begin_stroke() -> void:
	_streaks = _rng.randf_range(0.0, TAU)


## The brush `tool` goes from `a` to `b` over the sand: most of it flies off, a
## little is pushed along. Returns {moved: sand taken (mm3), shown: cells of the
## crystal that came out}.
func sweep(a: Vector3, b: Vector3, tool: String, force := 1.0) -> Dictionary:
	var out := {"moved": 0.0, "shown": 0}
	var way := Vector2(b.x - a.x, b.z - a.z)
	var length := way.length()
	if length < 0.00005:
		return out
	var t: Dictionary = TOOLS[tool]
	var half: float = t["half"]
	var dir := way / length
	var steps := maxi(1, int(ceil(length / (half * 0.30))))
	var ds := length / steps
	var bite: float = float(t["bite"]) * force * ds / 0.010
	for s in steps:
		_brush(Vector2(a.x, a.z) + dir * ds * (s + 1), dir, half, bite, out)
	_moved(Vector2(b.x, b.z), half, out)
	return out


## Air blows into the sand at `p` for `delta` seconds.
func blow(p: Vector3, tool: String, delta: float) -> Dictionary:
	var out := {"moved": 0.0, "shown": 0}
	var half: float = TOOLS[tool]["half"]
	_brush(Vector2(p.x, p.z), Vector2.ZERO, half, float(TOOLS[tool]["bite"]) * delta, out)
	_moved(Vector2(p.x, p.z), half, out)
	return out


func _moved(at: Vector2, half: float, out: Dictionary) -> void:
	if out["moved"] <= 0.0:
		return
	_dirty = true
	_free_old = true
	_sliding = {"at": at, "half": half, "t": SLIDE}


## One short piece of a stroke: a round soft head at `c`, going along `dir` (or
## standing still, with air).
func _brush(c: Vector2, dir: Vector2, half: float, bite: float, out: Dictionary) -> void:
	var k_of := N / side
	var i0 := maxi(0, int((c.x - half) * k_of + N * 0.5))
	var i1 := mini(N - 1, int((c.x + half) * k_of + N * 0.5) + 1)
	var j0 := maxi(0, int((c.y - half) * k_of + N * 0.5))
	var j1 := mini(N - 1, int((c.y + half) * k_of + N * 0.5) + 1)
	var limit2 := pow(0.86 * radius, 2)
	var mid := height(c.x, c.y)
	var taken := 0.0
	var shown := 0
	var still := dir == Vector2.ZERO
	var firm := lerpf(1.0, grip, 0.25)
	for j in range(j0, j1 + 1):
		var z := ((j + 0.5) / N - 0.5) * side
		var ez := (z - c.y) / half
		for i in range(i0, i1 + 1):
			var x := ((i + 0.5) / N - 0.5) * side
			var ex := (x - c.x) / half
			var d2 := ex * ex + ez * ez
			if d2 >= 1.0 or x * x + z * z > limit2:
				continue
			var k := j * N + i
			var h := field[k * 2]
			var gem := top[k]
			if gem > FAR and h <= gem:
				continue
			var w := (1.0 - d2) * (1.0 - d2)
			var along := ex * dir.x + ez * dir.y
			if along > 0.62 and not still:              # the heap it pushes along
				if h < first[k] + 0.0015:
					field[k * 2] = h + bite * 0.35 * (along - 0.62) * (1.0 - d2)
					field[k * 2 + 1] = 1.0
				continue
			if not still:                              # the hairs leave fine streaks
				w *= 1.0 + 0.30 * sin((ex * dir.y - ez * dir.x) * half * 2400.0 + _streaks)
			w *= clampf(1.0 + (h - mid) / 0.0035, 0.35, 2.0)     # humps go first
			if _held[k] == 1:
				w /= firm
			var to := maxf(h - bite * w, ground[k] - 0.0016)
			if gem > FAR and to < gem + 0.0004:
				to = gem - BARE
				shown += 1
				revealed += 1
			if to < h:
				taken += h - to
				field[k * 2] = to
				field[k * 2 + 1] = 1.0
	out["shown"] = int(out["shown"]) + shown
	out["moved"] = float(out["moved"]) + taken * cell * cell * 1e9


## Loose sand goes on sliding until it lies gently. Answers whether it still does.
func settle(delta: float) -> bool:
	if _sliding.is_empty():
		return false
	# the longer it slides, the farther out it comes from. Wide steps and narrow
	# ones take turns: alone, the narrow ones would need half a minute
	var far: float = float(_sliding["half"]) + 0.007 + 0.010 * (1.0 - float(_sliding["t"]) / SLIDE)
	_turn = (_turn + 1) % 4
	var worst := _slump(_sliding["at"], far, 1 if _turn < 2 else 4)
	_sliding["t"] = float(_sliding["t"]) - delta
	if worst < 0.10 * STEEP and _turn == 0 or float(_sliding["t"]) <= 0.0:
		_sliding = {}
	return true


## Sand slides downhill where it lies steeper than STEEP, `step` cells at once.
## Every other row at a time: half the work. Answers how much too steep it was.
func _slump(c: Vector2, reach: float, step: int) -> float:
	var i0 := maxi(step, int((((c.x - reach) / side) + 0.5) * N))
	var i1 := mini(N - 1 - step, int((((c.x + reach) / side) + 0.5) * N))
	var j0 := maxi(step, int((((c.y - reach) / side) + 0.5) * N))
	var j1 := mini(N - 1 - step, int((((c.y + reach) / side) + 0.5) * N))
	var drop := STEEP * cell * step
	var most := 0.0
	for j in range(j0 + _turn % 2, j1 + 1, 2):
		for i in range(i0, i1 + 1):
			var k := j * N + i
			var h := field[k * 2]
			var gem := top[k]
			if gem > FAR and h <= gem:
				continue
			var was := h
			for o: int in [step, -step, N * step, -N * step]:
				var m := k + o
				var other := field[m * 2]
				var over := h - other - drop
				if over > 0.0 and (top[m] <= FAR or other > top[m]):
					var move := over * 0.25
					most = maxf(most, over)
					h -= move
					field[m * 2] = other + move
					field[m * 2 + 1] = minf(1.0, field[m * 2 + 1] + 0.25)
			if h != was:
				if gem > FAR and h < gem + 0.0002:
					h = gem - BARE
					revealed += 1
				field[k * 2] = h
	if most > 0.0:
		_dirty = true
		_free_old = true
	return most / (cell * step)


## The crystal is out: the hole it leaves slides shut.
func imprint() -> void:
	for k in N * N:
		if low[k] > FAR:
			field[k * 2] = clampf(minf(field[k * 2], low[k]), ground[k] - 0.0016, 1.0)
			field[k * 2 + 1] = 1.0
			top[k] = FAR
			low[k] = FAR
	_ring = PackedInt32Array()
	_sliding = {"at": Vector2.ZERO, "half": 0.030, "t": SLIDE}
	_hidden_tex.update(Image.create_from_data(N, N, false, Image.FORMAT_RF, top.to_byte_array()))
	_dirty = true
	flush()


## Sends what changed to the picture (once a frame).
func flush() -> void:
	if not _dirty:
		return
	_dirty = false
	_tex.update(Image.create_from_data(N, N, false, Image.FORMAT_RGF, field.to_byte_array()))


# --- the picture --------------------------------------------------------------------------------

func _look(seed_value: int) -> void:
	_mat.set_shader_parameter("grains", load("res://assets/rock/sand_detail.png"))
	_mat.set_shader_parameter("side", side)
	_mat.set_shader_parameter("bottom", FAR if footprint > 0 else LID_LEVEL * radius - 0.006)
	for c: String in ["dark", "light", "spark"]:
		_mat.set_shader_parameter(c + "_col", kind[c])
	_mat.set_shader_parameter("turn", Vector2(fposmod(seed_value * 0.371, 1.0), fposmod(seed_value * 0.713, 1.0)))
	_mi.custom_aabb = AABB(Vector3(-side * 0.5, -radius, -side * 0.5), Vector3(side, radius * 1.5, side))


func set_near_colour(c: Color) -> void:
	_mat.set_shader_parameter("near_col", c)


func _upload() -> void:
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RGF, field.to_byte_array())
	var gem := Image.create_from_data(N, N, false, Image.FORMAT_RF, top.to_byte_array())
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
		_hidden_tex = ImageTexture.create_from_image(gem)
		_mat.set_shader_parameter("field", _tex)
		_mat.set_shader_parameter("hidden", _hidden_tex)
	else:
		_tex.update(img)
		_hidden_tex.update(gem)
	_dirty = false


## A flat round grid, 1 wide; the shader lifts it.
static func _disc_mesh() -> ArrayMesh:
	if _disc != null:
		return _disc
	var pts := PackedVector3Array()
	var number := {}
	var idx := PackedInt32Array()
	for j in MESH:
		for i in MESH:
			var x := (i + 0.5) / MESH - 0.5
			var z := (j + 0.5) / MESH - 0.5
			if x * x + z * z > 0.249:
				continue
			var q := PackedInt32Array()
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var key := (j + o.y) * (MESH + 1) + i + o.x
				if not number.has(key):
					number[key] = pts.size()
					pts.append(Vector3(float(i + o.x) / MESH - 0.5, 0, float(j + o.y) / MESH - 0.5))
				q.append(number[key])
			# the short diagonals run round the middle: no saw teeth
			if (x > 0.0) == (z > 0.0):
				idx.append_array([q[0], q[1], q[3], q[1], q[2], q[3]])
			else:
				idx.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	var normals := PackedVector3Array()
	normals.resize(pts.size())
	normals.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_INDEX] = idx
	_disc = ArrayMesh.new()
	_disc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _disc


# --- maps -----------------------------------------------------------------------------------------

## Top and underside of triangles over an N x N grid that is `width` wide.
static func raster(tris: PackedVector3Array, width: float) -> Array[PackedFloat32Array]:
	var hi := PackedFloat32Array()
	var lo := PackedFloat32Array()
	hi.resize(N * N)
	lo.resize(N * N)
	hi.fill(FAR)
	lo.fill(1.0)
	var k := N / width
	for t in range(0, tris.size(), 3):
		var a := tris[t]
		var b := tris[t + 1]
		var c := tris[t + 2]
		var ax := (a.x * k) + N * 0.5 - 0.5
		var az := (a.z * k) + N * 0.5 - 0.5
		var bx := (b.x * k) + N * 0.5 - 0.5
		var bz := (b.z * k) + N * 0.5 - 0.5
		var cx := (c.x * k) + N * 0.5 - 0.5
		var cz := (c.z * k) + N * 0.5 - 0.5
		var den := (bx - ax) * (cz - az) - (cx - ax) * (bz - az)
		if absf(den) < 1e-9:
			continue
		var j0 := maxi(0, int(ceil(minf(az, minf(bz, cz)))))
		var j1 := mini(N - 1, int(floor(maxf(az, maxf(bz, cz)))))
		var i0 := maxi(0, int(ceil(minf(ax, minf(bx, cx)))))
		var i1 := mini(N - 1, int(floor(maxf(ax, maxf(bx, cx)))))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var u := ((i - ax) * (cz - az) - (cx - ax) * (j - az)) / den
				var v := ((bx - ax) * (j - az) - (i - ax) * (bz - az)) / den
				if u < -0.0001 or v < -0.0001 or u + v > 1.0001:
					continue
				var y := a.y + u * (b.y - a.y) + v * (c.y - a.y)
				var q := j * N + i
				if y > hi[q]:
					hi[q] = y
				if y < lo[q]:
					lo[q] = y
	for q in N * N:
		if hi[q] <= FAR:
			lo[q] = FAR
	return [hi, lo]


## The hollow of a shell's lower half for radius 1, on the grid that belongs to
## that radius. Beside the hollow (in the wall) it lies at the seam.
static func hollow_of(shell_id: String) -> PackedFloat32Array:
	if not _hollows.has(shell_id):
		var r0 := GeodeModels.SHELL_R0
		var map := raster(GeodeModels.shell_geometry(shell_id, r0)["inner"], 2.0 * REACH * r0)[0]
		for i in map.size():
			map[i] = map[i] / r0 if map[i] > FAR else 0.0
		_hollows[shell_id] = map
	return (_hollows[shell_id] as PackedFloat32Array).duplicate()
