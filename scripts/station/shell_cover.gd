class_name ShellCover
extends RefCounted
## What lies over a geode before it can be worked: belt dust (brushed away) or
## an ice crust (melted by the heat gun). The cover is kept for 42 directions
## around the stone; the shaders blend between them, so it goes exactly where
## the tool was.

const N := 42
const DUST := "dust"
const ICE := "ice"
const ICE_MODEL := "res://assets/models/geodes/buz_ortu.glb"
const DUST_SHADER := preload("res://assets/shaders/shell_dust.gdshader")
const ICE_SHADER := preload("res://assets/shaders/shell_ice.gdshader")
## Directions within this angle of the viewer count: the back is out of reach.
const REACH_DEG := 78.0

static var _dirs := PackedVector3Array()

var kind := DUST
var left := PackedFloat32Array()        # 1 covered .. 0 bare, per direction
var materials: Array[ShaderMaterial] = []
var _front := PackedInt32Array()


static func dirs() -> PackedVector3Array:
	if _dirs.is_empty():
		for i in N:
			var y := 1.0 - 2.0 * (i + 0.5) / N
			var a := i * 2.39996323
			var r := sqrt(1.0 - y * y)
			_dirs.append(Vector3(cos(a) * r, y, sin(a) * r))
	return _dirs


func _init(p_kind: String, front: Vector3) -> void:
	kind = p_kind
	left.resize(N)
	left.fill(1.0)
	for i in N:
		if rad_to_deg(dirs()[i].angle_to(front)) <= REACH_DEG:
			_front.append(i)


## Dust: an overlay on both shell halves (their baked material stays).
func lay_dust(halves: Array) -> void:
	for mi: MeshInstance3D in halves:
		var m := _material(DUST_SHADER)
		mi.material_overlay = m


## Ice: its own crust mesh, scaled to the geode's radius.
func lay_ice(geode: Node3D, radius: float) -> MeshInstance3D:
	var mesh: Mesh = GlbModels.meshes(ICE_MODEL).get("Ice")
	var mi := MeshInstance3D.new()
	mi.name = "Ice"
	mi.mesh = mesh
	mi.scale = Vector3.ONE * (radius / GeodeModels.SHELL_R0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _material(ICE_SHADER)
	var src := (mesh.surface_get_material(0) if mesh else null) as BaseMaterial3D
	if src:
		m.set_shader_parameter("ice_albedo", src.albedo_texture)
		m.set_shader_parameter("ice_normal", src.normal_texture)
		m.set_shader_parameter("ice_rough", src.roughness_texture)
	mi.material_override = m
	geode.add_child(mi)
	return mi


func _material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("dirs", dirs())
	m.set_shader_parameter("cover", left)
	materials.append(m)
	return m


## Wipes or melts around `dir`; `amount` is taken off right under the tool and
## less toward `reach_deg`. Returns how much came off.
func rub(dir: Vector3, amount: float, reach_deg := 34.0) -> float:
	var off := 0.0
	var dn := dir.normalized()
	for i in N:
		var a := rad_to_deg(dirs()[i].angle_to(dn))
		if a >= reach_deg * 1.6 or left[i] <= 0.0:
			continue
		var cut := minf(left[i], amount * (1.0 if a <= reach_deg * 0.6 else 1.0 - smoothstep(reach_deg * 0.6, reach_deg * 1.6, a)))
		left[i] -= cut
		off += cut
	_push()
	return off


## 1 = fully covered, 0 = the side the player sees is clean.
func remaining() -> float:
	var s := 0.0
	for i in _front:
		s += left[i]
	return s / maxi(1, _front.size())


## How much lies right at `dir`.
func at(dir: Vector3) -> float:
	var s := 0.0
	var w := 0.0001
	for i in N:
		var k := pow(maxf(dirs()[i].dot(dir.normalized()), 0.0), 26.0)
		s += k * left[i]
		w += k
	return s / w


func fade(t: float) -> void:
	for i in N:
		left[i] = minf(left[i], 1.0 - t)
	_push()


func _push() -> void:
	for m in materials:
		m.set_shader_parameter("cover", left)
