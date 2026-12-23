class_name RockFill
extends Node3D
## The rock that fills one half of a geode, with the crystal stuck in it. It is a
## height field in the half's own space (y up, the seam at y = 0): dig() takes
## strips off it, the crystal comes out little by little, and freedom() says how
## much of the rock round the crystal is gone. RockFill draws the rock itself; the
## crystal is a normal model that stands in it.
##
## Each shell has its own filling (KINDS): clay peels off in curls, sand slides
## back into the hole, slate breaks away in sheets, the iron's crust hardly
## gives way to a hand tool.

const N := 176                           # cells across
const REACH := 0.88                      # of the geode's radius: the disc ends inside the shell's wall
const MESH := 150                        # squares across the drawn disc
const FAR := -1.0                        # "no crystal here"
const BARE := 0.0013                     # an uncovered crystal: the rock lies this far under its skin
const RIM := -0.0013                     # the rock meets the shell just under the cut lip
const RING := 0.0052                     # the rock this close round the crystal holds it
const SECTORS := 24
const KINDS := {
	"standart_gri": {"fill": "clay", "bite": 0.0018, "speed": 0.26, "way": "peel", "near": 0.55,
		"band": Color("6f5042"), "band_every": 0.0082, "band_mix": 0.30, "cut": Color("d6cbc6"), "crumb": [Color("8a6f60"), Color("a58b78"), Color("d2c3ad")]},
	"kumtasi_kehribar": {"fill": "sand", "bite": 0.0020, "speed": 0.30, "way": "grain", "near": 0.5, "slump": 1.15,
		"band": Color("b4693f"), "band_every": 0.0060, "band_mix": 0.55, "cut": Color("e2d3bd"), "crumb": [Color("d8ba86"), Color("bf7f4e"), Color("f0dfb8")]},
	"arduvaz_mavi": {"fill": "slate", "bite": 0.0017, "speed": 0.22, "way": "sheet", "near": 0.5, "leaf": 0.0017,
		"band": Color("44525f"), "band_every": 0.0072, "band_mix": 0.35, "cut": Color("d3dbe0"), "crumb": [Color("526070"), Color("7b8b98"), Color("a9bac2")]},
	"demir_murdum": {"fill": "crust", "bite": 0.0008, "speed": 0.10, "way": "dust", "near": 0.5,
		"band": Color("4d3033"), "band_every": 0.0064, "band_mix": 0.45, "cut": Color("d4c2bb"), "crumb": [Color("6a453f"), Color("98665a"), Color("5b5157")]},
	"buz_kabuk": {"fill": "frost", "bite": 0.0017, "speed": 0.22, "way": "peel", "near": 0.5,
		"band": Color("a9cad5"), "band_every": 0.0090, "band_mix": 0.35, "cut": Color("c9d4d8"), "crumb": [Color("66737f"), Color("8f9ca6"), Color("e4edee")]},
}
## Half width of the edge (m), how much of the rock's bite it takes, and at least
## how much it takes even off hard rock.
const TOOLS := {
	"scraper": {"half": 0.0046, "bite": 1.0, "least": 0.0},
	"needle": {"half": 0.0015, "bite": 0.62, "least": 0.0007},
	"airpen": {"half": 0.0026, "bite": 1.0, "least": 0.0024},
}

var shell := ""
var kind := {}
var radius := 0.063
var side := 0.111                        # width of the field (m)
var cell := 0.00063
var field := PackedFloat32Array()        # two values a cell: top of the rock, 0 old .. 1 fresh cut
var first := PackedFloat32Array()        # how high the rock stood before digging
var top := PackedFloat32Array()          # top of the crystal over each cell, FAR beside it
var low := PackedFloat32Array()          # and its underside
var ground := PackedFloat32Array()       # the shell's hollow
var grip := 1.0                          # how tightly the rock holds this crystal (Minerals): close to it the edge bites that much less
var goal := 0.0                          # dug down to here, the rock no longer holds the crystal
var revealed := 0                        # cells of the crystal that are bare
var footprint := 0                       # cells it has in all

var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _tex: ImageTexture
var _hidden_tex: ImageTexture
var _dirty := false
var _ring := PackedInt32Array()          # cells close round the crystal
var _ring_sector := PackedInt32Array()
var _held := PackedByteArray()           # 1: rock close to the crystal, or over it
var _sector_free := PackedFloat32Array()
var _free := 0.0
var _free_old := true
var _blade := 0.0                        # height of the edge in this stroke
var _run := 0.0                          # how far this stroke has gone (m)
var _wave := 0.0
var _seed := 0
var _rng := RandomNumberGenerator.new()

static var _disc: ArrayMesh
static var _hollows := {}                # shell -> ground at radius 1 cell grid


func _init() -> void:
	name = "RockFill"
	_mi = MeshInstance3D.new()
	_mi.name = "Rock"
	_mi.mesh = _disc_mesh()
	_mat = ShaderMaterial.new()
	_mat.shader = Kept.shader("rock_fill")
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


## The quick half: the maps go to the graphics card.
func show_it() -> void:
	_look(_seed)
	_upload()


## The first face of the rock: broken flat across, a little higher over the
## crystal, with its highest points showing.
func _lay(seed_value: int) -> void:
	var rough := FastNoiseLite.new()
	rough.seed = seed_value
	rough.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rough.frequency = 1.0
	rough.fractal_octaves = 3
	first = PackedFloat32Array()
	first.resize(N * N)
	var peak := FAR
	for t in top:
		peak = maxf(peak, t)
	var over := _blurred(top, 7, RIM)
	for j in N:
		var z := ((j + 0.5) / N - 0.5) * side
		for i in N:
			var x := ((i + 0.5) / N - 0.5) * side
			var k := j * N + i
			var r := sqrt(x * x + z * z) / (0.8 * radius)
			var y := RIM + 0.0012 * rough.get_noise_2d(x * 55.0, z * 55.0) + 0.0005 * rough.get_noise_2d(x * 210.0 + 40.0, z * 210.0)
			y -= 0.0012 * (1.0 - smoothstep(0.75, 1.0, r)) if peak <= FAR else 0.0
			if peak > FAR:
				y = maxf(y, minf(over[k] + 0.0016 + 0.0008 * rough.get_noise_2d(x * 130.0, z * 130.0), peak - 0.0030))
			first[k] = lerpf(y, RIM, smoothstep(0.90, 1.02, r))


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


## The cells round the crystal that hold it, and how deep they must go.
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
	goal = lo + 0.34 * (hi - lo)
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


## 0 .. 1 per sector round the crystal: how much of the rock there is gone.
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


# --- digging ---------------------------------------------------------------------------------

func cell_at(p: Vector3) -> int:
	var i := int((p.x / side + 0.5) * N)
	var j := int((p.z / side + 0.5) * N)
	return j * N + i if i >= 0 and j >= 0 and i < N and j < N else -1


func height(x: float, z: float) -> float:
	var i := clampi(int((x / side + 0.5) * N), 0, N - 1)
	var j := clampi(int((z / side + 0.5) * N), 0, N - 1)
	return field[(j * N + i) * 2]


## Where a ray (this node's space) meets rock or crystal:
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
			var rock := field[k * 2]
			var gem := top[k]
			if p.y <= rock or p.y <= gem:
				if p.x * p.x + p.z * p.z > pow(0.83 * radius, 2):
					return {}
				return {"point": p, "normal": normal_at(p.x, p.z), "crystal": gem >= rock}
		p += step
	return {}


## What a finger would feel there: the rock, or the crystal where it stands out.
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


func begin_stroke(p: Vector3) -> void:
	_blade = height(p.x, p.z)
	_run = 0.0
	_wave = _rng.randf_range(0.0, TAU)


## The edge of `tool` goes from `a` to `b` over the rock. Returns
## {cut: rock taken (mm3), bare: metres over bare crystal, shown: cells of the
## crystal that came out, depth: how deep the edge bit (m)}.
func dig(a: Vector3, b: Vector3, tool: String, force := 1.0) -> Dictionary:
	var out := {"cut": 0.0, "bare": 0.0, "shown": 0, "depth": 0.0}
	var way := Vector2(b.x - a.x, b.z - a.z)
	var length := way.length()
	if length < 0.00005:
		return out
	var t: Dictionary = TOOLS[tool]
	var half: float = t["half"]
	var bite: float = maxf(float(kind["bite"]) * float(t["bite"]), t["least"]) * force
	var dir := way / length
	var sheet: float = kind.get("leaf", 0.0) if tool != "needle" else 0.0
	var steps := maxi(1, int(ceil(length / (cell * 1.8))))
	var ds := length / steps
	for s in steps:
		var c := Vector2(a.x, a.z) + dir * ds * (s + 1)
		_run += ds
		_pass(c, dir, ds, half, bite * smoothstep(0.0, 0.004, _run), sheet, out)
	if float(kind.get("slump", 0.0)) > 0.0:
		_slump(Vector2(b.x, b.z), half + 0.006, kind["slump"])
	if out["cut"] > 0.0:
		_dirty = true
		_free_old = true
	return out


## One short piece of a stroke: the edge stands at `c` and moves along `dir`.
func _pass(c: Vector2, dir: Vector2, ds: float, half: float, bite: float, sheet: float, out: Dictionary) -> void:
	var reach := half + ds + cell
	var i0 := maxi(0, int((((c.x - reach) / side) + 0.5) * N))
	var i1 := mini(N - 1, int((((c.x + reach) / side) + 0.5) * N) + 1)
	var j0 := maxi(0, int((((c.y - reach) / side) + 0.5) * N))
	var j1 := mini(N - 1, int((((c.y + reach) / side) + 0.5) * N) + 1)
	var limit2 := pow(0.80 * radius, 2)
	# how high the rock stands before the edge, and what lies under its middle
	var sum := 0.0
	var n := 0
	var bare := 0
	var mid := 0
	var tight := 0
	var cells := PackedInt32Array()
	var across := PackedFloat32Array()
	for j in range(j0, j1 + 1):
		var z := ((j + 0.5) / N - 0.5) * side
		for i in range(i0, i1 + 1):
			var x := ((i + 0.5) / N - 0.5) * side
			var ex := x - c.x
			var ez := z - c.y
			var along := ex * dir.x + ez * dir.y
			if along < -ds - cell or along > cell * 0.8:
				continue
			var off := (ex * dir.y - ez * dir.x) / half
			if off < -1.0 or off > 1.0 or x * x + z * z > limit2 * 1.12:
				continue
			var k := j * N + i
			var h := field[k * 2]
			var gem := top[k]
			if absf(off) < 0.55:
				mid += 1
				if gem > FAR and h <= gem:
					bare += 1
				else:
					sum += h
					n += 1
					tight += _held[k]
			if not (gem > FAR and h <= gem):
				cells.append(k)
				across.append(off)
	if mid > 0 and bare * 2 > mid:
		out["bare"] = float(out["bare"]) + ds
		return
	if n == 0:
		return
	var face := sum / n
	var hold := lerpf(1.0, grip, float(tight) / n)
	bite /= hold
	_blade = lerpf(_blade, face - bite, clampf(ds / 0.0022, 0.0, 1.0))
	if sheet > 0.0:                          # slate: down to the next sheet
		_blade = (floorf((face - 0.0006) / sheet)) * sheet
	var most := bite * 2.6 if sheet <= 0.0 else (sheet + 0.0004) / hold
	var ripple := bite * 0.10
	var taken := 0.0
	for q in cells.size():
		var k := cells[q]
		var off := across[q]
		var edge := _blade + bite * 0.55 * off * off * off * off + ripple * sin(off * 7.0 + _wave)
		var h := field[k * 2]
		if h <= edge:
			continue
		var to := maxf(edge, h - most)
		to = maxf(to, ground[k] - 0.0016)
		if top[k] > FAR and to < top[k] + 0.0004:
			to = top[k] - BARE
			out["shown"] = int(out["shown"]) + 1
			revealed += 1
		if to < h:
			taken += h - to
			field[k * 2] = to
			field[k * 2 + 1] = 1.0
	out["cut"] = float(out["cut"]) + taken * cell * cell * 1e9
	out["depth"] = maxf(out["depth"], face - _blade)


## Dry sand slides into the hole until its slope is `steep` (rise over run).
func _slump(c: Vector2, reach: float, steep: float) -> void:
	var i0 := maxi(1, int((((c.x - reach) / side) + 0.5) * N))
	var i1 := mini(N - 2, int((((c.x + reach) / side) + 0.5) * N))
	var j0 := maxi(1, int((((c.y - reach) / side) + 0.5) * N))
	var j1 := mini(N - 2, int((((c.y + reach) / side) + 0.5) * N))
	var drop := steep * cell
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * N + i
			var h := field[k * 2]
			if top[k] > FAR and h <= top[k]:
				continue
			for o: int in [1, -1, N, -N]:
				var m := k + o
				var other := field[m * 2]
				var over := h - other - drop
				if over > 0.0 and other >= ground[m] - 0.0015:
					var move := over * 0.24
					h -= move
					if top[m] <= FAR or other > top[m]:
						field[m * 2] = other + move
						field[m * 2 + 1] = 1.0
			if top[k] > FAR and h < top[k] + 0.0002:
				h = top[k] - BARE
				revealed += 1
			field[k * 2] = h


## The crystal is out: what it stood in keeps its shape.
func imprint() -> void:
	for k in N * N:
		if low[k] > FAR:
			field[k * 2] = clampf(minf(field[k * 2], low[k]), ground[k] - 0.0016, 1.0)
			field[k * 2 + 1] = 0.6
			top[k] = FAR
			low[k] = FAR
	_ring = PackedInt32Array()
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
	var fill: String = kind["fill"]
	_mat.set_shader_parameter("skin", load("res://assets/rock/%s_albedo.png" % fill))
	_mat.set_shader_parameter("detail", load("res://assets/rock/%s_detail.png" % fill))
	_mat.set_shader_parameter("side", side)
	_mat.set_shader_parameter("near_mix", kind["near"])
	_mat.set_shader_parameter("band_col", kind["band"])
	_mat.set_shader_parameter("band_every", kind["band_every"])
	_mat.set_shader_parameter("band_mix", kind["band_mix"])
	_mat.set_shader_parameter("leaf_every", kind.get("leaf", 0.0))
	_mat.set_shader_parameter("cut_tint", kind["cut"])
	_mat.set_shader_parameter("turn", Vector2(fposmod(seed_value * 0.371, 1.0), fposmod(seed_value * 0.713, 1.0)))
	_mi.custom_aabb = AABB(Vector3(-side * 0.5, -radius, -side * 0.5), Vector3(side, radius * 1.5, side))


## The picture of this rock, for what flies off it.
func picture() -> Texture2D:
	return load("res://assets/rock/%s_albedo.png" % kind["fill"])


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
