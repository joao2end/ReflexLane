class_name Vagalumes
extends Node3D
## D-104 (estilo B): sparse fireflies around the Kiting map at night. A fixed pool of
## GPUParticles3D emitters (built once, never recreated: phase restarts keep them), each a
## thin box running along one side of the map, out past the walls, so no firefly ever
## drifts over a walkable cell (gravity 0, slow drift). Small unshaded billboards that fade
## in and out (color ramp). Contract: tests/CONTRATO_estilo_b.md.

const NODE_NAME: String = "Vagalumes"
## Emitters per side of the map, fireflies per emitter (total = 4 x PER_SIDE x AMOUNT).
const PER_SIDE: int = 2
const AMOUNT: int = 7
## Distance (m) of the emitter boxes past the map edge (the walls fill the first 2 m) and
## their half sizes: along the side (fraction of the half side), across, up.
const OUT: float = 4.5
const ALONG_FRACTION: float = 0.9
const HALF_ACROSS: float = 1.2
const HALF_UP: float = 0.9
const BASE_HEIGHT: float = 1.6
const LIFETIME: float = 5.0
const SPEED_MIN: float = 0.05
const SPEED_MAX: float = 0.25
const SIZE: float = 0.13
const EMISSION_ENERGY: float = 2.2
const PREPROCESS: float = 4.0

static var _process_mat: ParticleProcessMaterial
static var _draw_mesh: QuadMesh


## Builds the fireflies under `parent` around the map rect `bounds` (x, z). Returns the node.
static func attach(parent: Node3D, bounds: Rect2) -> Vagalumes:
	_ensure_shared()
	var v: Vagalumes = Vagalumes.new()
	v.name = NODE_NAME
	var c: Vector2 = bounds.get_center()
	var half: Vector2 = bounds.size * 0.5
	var k: int = 0
	# Sides: +X, -X (boxes along Z) and +Z, -Z (boxes along X).
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var along_x: bool = absf(side.z) > 0.5
		var half_side: float = half.x if along_x else half.y
		var reach: float = (half.y if along_x else half.x) + OUT
		for i: int in PER_SIDE:
			var t: float = (float(i) + 0.5) / float(PER_SIDE) * 2.0 - 1.0
			var e: GPUParticles3D = GPUParticles3D.new()
			e.name = "Enxame%d" % k
			k += 1
			e.amount = AMOUNT
			e.lifetime = LIFETIME
			e.preprocess = PREPROCESS
			e.one_shot = false
			e.explosiveness = 0.0
			e.randomness = 0.6
			e.fixed_fps = 30
			e.process_material = _process_mat
			e.draw_pass_1 = _draw_mesh
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var box_half: float = half_side / float(PER_SIDE) * ALONG_FRACTION
			var pos: Vector3 = Vector3(c.x, BASE_HEIGHT, c.y) + side * reach
			if along_x:
				pos.x += t * half_side
			else:
				pos.z += t * half_side
			# The shared material's box is along local X: turn the X-side emitters 90 degrees.
			var basis: Basis = Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5)
			e.transform = Transform3D(basis, pos)
			e.visibility_aabb = AABB(Vector3(-box_half - 2.0, -HALF_UP - 2.0, -HALF_ACROSS - 2.0),
				Vector3(2.0 * box_half + 4.0, 2.0 * HALF_UP + 4.0, 2.0 * HALF_ACROSS + 4.0))
			v.add_child(e)
	parent.add_child(v)
	# The box extents live in the shared material: every emitter has the same along size.
	_process_mat.emission_box_extents = Vector3(minf(half.x, half.y) / float(PER_SIDE) * ALONG_FRACTION, HALF_UP, HALF_ACROSS)
	return v


## Shared process material and draw mesh (prewarm lists).
static func shared_materials() -> Array:
	_ensure_shared()
	return [_process_mat, _draw_mesh.material]


static func _ensure_shared() -> void:
	if _process_mat != null:
		return
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(8.0, HALF_UP, HALF_ACROSS)
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = SPEED_MIN
	pm.initial_velocity_max = SPEED_MAX
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var g: Gradient = Gradient.new()
	var on: Color = Palette.AGUA_ACENTO
	var off: Color = on
	off.a = 0.0
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([off, on, off.lerp(on, 0.3), on, off])
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = g
	pm.color_ramp = ramp
	_process_mat = pm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Palette.AGUA_ACENTO.lerp(Palette.AGUA_BASE, 0.35)
	m.emission_enabled = true
	m.emission = Palette.AGUA_ACENTO.lerp(Palette.AGUA_BASE, 0.35)
	m.emission_energy_multiplier = EMISSION_ENERGY
	m.disable_receive_shadows = true
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(SIZE, SIZE)
	q.material = m
	_draw_mesh = q
