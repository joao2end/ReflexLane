class_name FormationTelegraph
extends RefCounted
## D-138 (Complemento): the visual warnings of the strong formation actions, built once per
## enemy when it takes its role (pool, never per frame), hidden until used:
##  - the charge glow of the wedge tip (cunha "ponta"): an emissive sphere on its chest that
##    grows while it crouches and charges, gone when it dashes;
##  - the channel circle of an escort (escolta): a ring on the ground at the full blast radius,
##    where she stood, with a filled disc growing inside it until it explodes.
## Shared meshes and materials (the mode prewarm lists them). Contract:
## tests/CONTRATO_formacoes_d138.md.

const GLOW_NODE: String = "CargaBrilho"
const CIRCLE_NODE: String = "CirculoCanalizacao"
## Glow: sphere radius (m) at full charge, size at the start (fraction), lift over the body
## middle, emission energy and alpha.
const GLOW_RADIUS: float = 0.55
const GLOW_START: float = 0.25
const GLOW_LIFT: float = 0.55
const GLOW_ENERGY: float = 3.0
const GLOW_ALPHA: float = 0.75
## Circle: outer ring thickness (fraction of the radius), height over the ground, alphas and
## energies of the ring and of the growing fill; the fill starts at this fraction.
const RING_INNER: float = 0.9
const CIRCLE_HEIGHT: float = 0.04
const RING_ALPHA: float = 0.85
const RING_ENERGY: float = 2.2
const FILL_ALPHA: float = 0.4
const FILL_ENERGY: float = 0.8
const FILL_START: float = 0.1
const SEGMENTS: int = 40

static var _glow_mesh: SphereMesh
static var _ring_mesh: TorusMesh
static var _fill_mesh: CylinderMesh
static var _glow_mat: StandardMaterial3D
static var _ring_mat: StandardMaterial3D
static var _fill_mat: StandardMaterial3D


static func shared_materials() -> Array[Material]:
	_ensure()
	return [_glow_mat, _ring_mat, _fill_mat]


static func _ensure() -> void:
	if _glow_mesh != null:
		return
	_glow_mesh = SphereMesh.new()
	_glow_mesh.radius = GLOW_RADIUS
	_glow_mesh.height = GLOW_RADIUS * 2.0
	_glow_mesh.radial_segments = 12
	_glow_mesh.rings = 6
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = RING_INNER
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = SEGMENTS
	_ring_mesh.ring_segments = 6
	_fill_mesh = CylinderMesh.new()
	_fill_mesh.top_radius = 1.0
	_fill_mesh.bottom_radius = 1.0
	_fill_mesh.height = 0.01
	_fill_mesh.radial_segments = SEGMENTS
	_fill_mesh.rings = 1
	_glow_mat = _emissive(Palette.CRISTAL_BASE, GLOW_ALPHA, GLOW_ENERGY)
	_ring_mat = _emissive(Palette.DANO, RING_ALPHA, RING_ENERGY)
	_fill_mat = _emissive(Palette.DANO, FILL_ALPHA, FILL_ENERGY)


static func _emissive(color: Color, alpha: float, energy: float) -> StandardMaterial3D:
	var c: Color = color
	c.a = alpha
	var m: StandardMaterial3D = Arena.material(c, true)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func _mi(mesh: Mesh, mat: Material, node_name: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The charge glow of a unit `height` tall (child of the unit, hidden).
static func build_glow(height: float) -> Node3D:
	_ensure()
	var g: MeshInstance3D = _mi(_glow_mesh, _glow_mat, GLOW_NODE)
	g.position = Vector3(0.0, height * 0.5 + GLOW_LIFT * 0.5, 0.0)
	g.visible = false
	return g


## The channel circle (world placed: top_level, hidden). Child 0 = fill, child 1 = ring.
static func build_circle() -> Node3D:
	_ensure()
	var c: Node3D = Node3D.new()
	c.name = CIRCLE_NODE
	c.top_level = true
	c.add_child(_mi(_fill_mesh, _fill_mat, "Fill"))
	c.add_child(_mi(_ring_mesh, _ring_mat, "Ring"))
	c.visible = false
	return c


## Glow at `progress` (0..1) of the charge: grows from GLOW_START to full size.
static func show_glow(g: Node3D, progress: float) -> void:
	var s: float = lerpf(GLOW_START, 1.0, clampf(progress, 0.0, 1.0))
	g.scale = Vector3(s, s, s)
	g.visible = true


## Circle of `radius` at `at` (ground), its fill at `progress` (0..1) of the channel.
static func show_circle(c: Node3D, at: Vector3, radius: float, progress: float) -> void:
	c.global_position = Vector3(at.x, at.y + CIRCLE_HEIGHT, at.z)
	c.scale = Vector3(radius, 1.0, radius)
	var fill: Node3D = c.get_child(0) as Node3D
	var k: float = lerpf(FILL_START, 1.0, clampf(progress, 0.0, 1.0))
	fill.scale = Vector3(k, 1.0, k)
	if not c.visible:
		c.visible = true
		c.reset_physics_interpolation()
