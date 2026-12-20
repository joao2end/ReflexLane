class_name KitingPuddle
extends Node3D
## D-105: the goo puddle left where a Gosmento's goo lands (tests/CONTRATO_monstros_escudo.md).
## A flat pool of `radius` that lasts goo_puddle_seconds; KitingHazards counts its time, checks
## whether the heroine stands in it and slows/ticks her. Always drawn (also in the fog: a warning
## on the ground). Pooled.
## D-167 (tests/CONTRATO_acido_d167.md): realistic toxic water. One mesh, `Water`: a disc with an
## irregular rim (one of AcidParams.shape_variants shapes, turned), the farthest rim point exactly
## at `radius` (the drawn area is the hit area), the rim never coming in more than
## edge_irregularity of it. One shared ShaderMaterial (res://src/core/acido.gdshader): the ripple
## runs on the GPU, the puddle has no per-frame code.

const HEIGHT: float = 0.03
## Depth (shader COLOR.r) of the middle ring and where it sits (fraction of the rim).
const MID_RING: float = 0.82
const MID_DEPTH: float = 0.75
## Turn of each new puddle shape (golden angle: neighbours never look alike).
const TURN_STEP: float = 2.39996

const SHADER: Shader = preload("res://src/core/acido.gdshader")

static var _material: ShaderMaterial
static var _goo_material: ShaderMaterial
static var _shapes: Array[ArrayMesh] = []
static var _turns: int = 0

var radius: float = 1.0
## Name of the thrower (take_hit source of the ticks).
var source: String = ""

var _left: float = 0.0
var _water: MeshInstance3D


static func shared_materials() -> Array[Material]:
	return [material(), goo_material()]


## The one puddle material (every puddle of every match).
static func material() -> ShaderMaterial:
	if _material == null:
		_material = _acid(true)
	return _material


## The goo in flight: the same acid on a sphere (mesh UV and tangents).
static func goo_material() -> ShaderMaterial:
	if _goo_material == null:
		_goo_material = _acid(false)
	return _goo_material


static func _acid(planar: bool) -> ShaderMaterial:
	var a: AcidParams = AcidParams.get_default()
	var w: WaterParams = WaterParams.get_default()
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	if w != null:
		m.set_shader_parameter(&"normal_texture", w.normal_texture_a)
		m.set_shader_parameter(&"normal_texture_b", w.normal_texture_b)
	m.set_shader_parameter(&"deep_color", a.deep_color)
	m.set_shader_parameter(&"shallow_color", a.shallow_color)
	m.set_shader_parameter(&"scum_color", a.scum_color)
	m.set_shader_parameter(&"scum_amount", a.scum_amount)
	m.set_shader_parameter(&"opacity", Vector2(a.opacity_deep, a.opacity_rim))
	m.set_shader_parameter(&"roughness", a.roughness)
	m.set_shader_parameter(&"specular", a.specular)
	m.set_shader_parameter(&"fresnel_power", a.fresnel_power)
	m.set_shader_parameter(&"tile_m", a.normal_tile_m)
	m.set_shader_parameter(&"normal_strength", a.normal_strength)
	m.set_shader_parameter(&"ripple_speed", a.ripple_speed)
	m.set_shader_parameter(&"ripple_cross", a.ripple_cross)
	m.set_shader_parameter(&"ripple_shade", a.ripple_shade)
	m.set_shader_parameter(&"sheen_color", a.sheen_color)
	m.set_shader_parameter(&"sheen_amount", a.sheen_amount)
	m.set_shader_parameter(&"emission_energy", a.emission_energy)
	m.set_shader_parameter(&"planar", 1.0 if planar else 0.0)
	return m


## The rim shapes (unit radius, built once).
static func _ensure_shapes() -> void:
	if not _shapes.is_empty():
		return
	var a: AcidParams = AcidParams.get_default()
	for v: int in maxi(a.shape_variants, 1):
		_shapes.append(_shape_mesh(a, v))


## A disc whose rim wanders between 1 - edge_irregularity and exactly 1 (sum of a few slow waves
## with seeded phases), with a middle ring for the depth shading.
static func _shape_mesh(a: AcidParams, variant: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([a.shape_seed, variant])
	var n: int = maxi(a.rim_points, 36)
	var waves: Array[Vector3] = []  # (frequency, phase, weight)
	for f: int in [2, 3, 5, 7]:
		waves.append(Vector3(float(f), rng.randf() * TAU, rng.randf_range(0.4, 1.0) / sqrt(float(f))))
	var raw: PackedFloat32Array = PackedFloat32Array()
	raw.resize(n)
	var lo: float = 1.0e9
	var hi: float = -1.0e9
	for k: int in n:
		var th: float = TAU * float(k) / float(n)
		var s: float = 0.0
		for wv: Vector3 in waves:
			s += wv.z * sin(wv.x * th + wv.y)
		raw[k] = s
		lo = minf(lo, s)
		hi = maxf(hi, s)
	var span: float = maxf(hi - lo, 0.0001)
	var verts: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var normals: PackedVector3Array = PackedVector3Array()
	verts.append(Vector3.ZERO)
	colors.append(Color.WHITE)
	for k: int in n:
		var th: float = TAU * float(k) / float(n)
		var r: float = 1.0 - a.edge_irregularity * (hi - raw[k]) / span
		var dir: Vector3 = Vector3(cos(th), 0.0, sin(th))
		verts.append(dir * r * MID_RING)
		colors.append(Color.WHITE.darkened(1.0 - MID_DEPTH))
		verts.append(dir * r)
		colors.append(Color.BLACK)
	for i: int in verts.size():
		normals.append(Vector3.UP)
	var idx: PackedInt32Array = PackedInt32Array()
	for k: int in n:
		var k2: int = (k + 1) % n
		var m0: int = 1 + 2 * k
		var r0: int = m0 + 1
		var m1: int = 1 + 2 * k2
		var r1: int = m1 + 1
		# Clockwise seen from above (Godot front faces).
		idx.append_array([0, m0, m1, m0, r0, r1, m0, r1, m1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _init() -> void:
	_ensure_shapes()
	name = "Puddle"
	_water = MeshInstance3D.new()
	_water.name = "Water"
	_water.mesh = _shapes[0]
	_water.material_override = material()
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)


## Sets up a puddle of `p_radius` m at `at` (ground point) for `seconds`; call before add_child.
func launch(at: Vector3, p_radius: float, seconds: float, by: String) -> void:
	radius = p_radius
	source = by
	_left = maxf(seconds, 0.0)
	position = Vector3(at.x, at.y + HEIGHT, at.z)
	# Another shape and turn each time (look only; no draw from the match RNG).
	_water.mesh = _shapes[_turns % _shapes.size()]
	_water.rotation = Vector3(0.0, fposmod(float(_turns) * TURN_STEP, TAU), 0.0)
	_turns += 1
	_water.scale = Vector3(radius, 1.0, radius)
	reset_physics_interpolation()


## Counts down; returns false once it is over.
func advance(delta: float) -> bool:
	_left = maxf(_left - delta, 0.0)
	return _left > KitingGoo.FLOAT_EPS


func get_time_left() -> float:
	return _left


## Ground distance from the center to `p`.
func ground_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()
