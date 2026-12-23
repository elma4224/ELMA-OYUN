class_name FilmBits
extends MultiMeshInstance3D
## Smoke, dust or sparks of the opening film: one MultiMesh with a kept
## material that is there from the start. Where each bit is gets worked out
## here; the shaders (film_puff, film_streak) make it look like something.

var most := 0
var sparks := false                     # thin streaks along the way they fly, else puffs
var pull := Vector3.ZERO                # what draws them down (m/s²)
var _bits: Array[Dictionary] = []       # {at, vel, age, life, size, grow, drag, seed, glow, thick}
var _rng := RandomNumberGenerator.new()


func setup(n: String, p_most: int, p_sparks: bool, values := {}) -> void:
	name = n
	most = p_most
	sparks = p_sparks
	_rng.seed = hash(n)
	var card := QuadMesh.new()
	var mm := MultiMesh.new()
	mm.mesh = card
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.instance_count = most
	mm.visible_instance_count = 0
	multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = Kept.shader("film_streak" if sparks else "film_puff")
	if not sparks:
		m.set_shader_parameter("puffs", load("res://assets/space/puffs.png"))
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 1 | BeltField.LAYER
	custom_aabb = AABB(Vector3.ONE * -900.0, Vector3.ONE * 1800.0)


func dice(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


## A direction within `spread` (0 .. 1) of `way`.
func near(way: Vector3, spread: float) -> Vector3:
	var r := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
	return (way.normalized() + r * spread).normalized()


## `how`: size, grow (how many times its size it gains), drag (1/s), glow, thick.
func throw(at: Vector3, vel: Vector3, life: float, how: Dictionary) -> void:
	if _bits.size() >= most:
		_bits.pop_front()
	_bits.append({"at": at, "vel": vel, "age": 0.0, "life": life, "size": how.get("size", 1.0), "grow": how.get("grow", 1.0), "drag": how.get("drag", 0.0),
		"seed": _rng.randf(), "glow": how.get("glow", 0.0), "thick": how.get("thick", 1.0), "floor": how.get("floor", -INF)})


func clear() -> void:
	_bits.clear()
	multimesh.visible_instance_count = 0


func count() -> int:
	return _bits.size()


func step(delta: float, eye: Vector3) -> void:
	if _bits.is_empty():
		return
	for b in _bits:
		b["age"] = float(b["age"]) + delta
		b["vel"] = ((b["vel"] as Vector3) + pull * delta) * exp(-float(b["drag"]) * delta)
		b["at"] = (b["at"] as Vector3) + (b["vel"] as Vector3) * delta
		if (b["at"] as Vector3).y < float(b["floor"]):
			b["at"].y = b["floor"]
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["age"]) < float(b["life"]))
	if not sparks:                       # the far ones first: they are laid over one another
		_bits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["at"] as Vector3).distance_squared_to(eye) > (b["at"] as Vector3).distance_squared_to(eye))
	for i in _bits.size():
		var b := _bits[i]
		var k: float = b["age"] / b["life"]
		var at: Vector3 = b["at"]
		var size: float = b["size"]
		if sparks:
			var v: Vector3 = b["vel"]
			var way := v.normalized() if v.length() > 0.01 else Vector3.UP
			var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
			var long := clampf(v.length() * 0.035, size * 2.0, size * 60.0)
			multimesh.set_instance_transform(i, Transform3D(Basis(side * size, way * long, side.cross(way)), at))
			multimesh.set_instance_custom_data(i, Color(k, b["seed"], b["thick"], 0.0))
		else:
			size *= 1.0 + float(b["grow"]) * (1.0 - pow(1.0 - k, 2.2))
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), at))
			multimesh.set_instance_custom_data(i, Color(k, b["seed"], float(b["glow"]) * maxf(0.0, 1.0 - k * 2.6), b["thick"]))
	multimesh.visible_instance_count = _bits.size()
