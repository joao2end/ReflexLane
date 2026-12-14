class_name KitingGoo
extends Node3D
## D-105: one goo thrown by a Gosmento (tests/CONTRATO_monstros_escudo.md). It flies an arc
## from the thrower to a ground point in exactly goo_flight_seconds (any distance) while a
## mark on the ground shows where it lands and how wide the puddle will be (an outer ring of
## the puddle radius and an inner ring that closes in as the landing comes). Pure motion:
## KitingHazards moves it (advance) and turns the landing into a puddle; pooled.
## The flight look is a D-073 projectile (ProjectileVfx STYLE_GOO: glowing core, trail) around
## a small blob.

## Release height (m) and end height (the ground plus a bit) of the arc; extra arc height.
const RELEASE_HEIGHT: float = 1.1
const LAND_HEIGHT: float = 0.15
const ARC_HEIGHT: float = 2.2
const BLOB_RADIUS: float = 0.22
const VFX_SIZE: float = 0.75
const MARK_HEIGHT: float = 0.04
## Mark: outer ring (fraction of the puddle radius), translucent fill, closing inner ring.
const MARK_RING_INNER: float = 0.9
const MARK_FILL_ALPHA: float = 0.1
const MARK_RING_ALPHA: float = 0.85
const MARK_CLOSE_START: float = 1.0
const MARK_CLOSE_END: float = 0.12
const RING_SEGMENTS: int = 40
const RING_SIDES: int = 6
const FLOAT_EPS: float = 0.000001

static var _blob_mesh: SphereMesh
static var _blob_mat: StandardMaterial3D
static var _ring_mesh: TorusMesh
static var _fill_mesh: CylinderMesh
static var _ring_mat: StandardMaterial3D
static var _fill_mat: StandardMaterial3D
static var _close_mat: StandardMaterial3D

## Name of the thrower (logs, take_hit source of the puddle).
var source: String = ""
var radius: float = 1.0

var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _flight: float = 1.0
var _t: float = 0.0
var _blob: MeshInstance3D
var _vfx: ProjectileVfx
var _mark: Node3D
var _close: MeshInstance3D


static func shared_materials() -> Array[Material]:
	_ensure_shared()
	return [_blob_mat, _ring_mat, _fill_mat, _close_mat]


static func _ensure_shared() -> void:
	if _blob_mesh != null:
		return
	var goo: Color = ProjectileVfx.color_of(ProjectileVfx.STYLE_GOO)
	_blob_mesh = SphereMesh.new()
	_blob_mesh.radius = BLOB_RADIUS
	_blob_mesh.height = BLOB_RADIUS * 2.0
	_blob_mesh.radial_segments = 10
	_blob_mesh.rings = 5
	_blob_mat = Arena.material(goo, true)
	_blob_mat.emission_enabled = true
	_blob_mat.emission = goo
	_blob_mat.emission_energy_multiplier = 1.5
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = MARK_RING_INNER
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = RING_SEGMENTS
	_ring_mesh.ring_segments = RING_SIDES
	_fill_mesh = CylinderMesh.new()
	_fill_mesh.top_radius = 1.0
	_fill_mesh.bottom_radius = 1.0
	_fill_mesh.height = 0.01
	_fill_mesh.radial_segments = RING_SEGMENTS
	_fill_mesh.rings = 1
	_ring_mat = _glow(Palette.PLANTA_BASE, MARK_RING_ALPHA, 1.6)
	_fill_mat = _glow(Palette.PLANTA_BASE, MARK_FILL_ALPHA, 0.25)
	_close_mat = _glow(Palette.PLANTA_BASE.lerp(Color.WHITE, 0.35), MARK_RING_ALPHA, 2.0)


## Unshaded translucent emissive material (reads in the dark and under the fog).
static func _glow(color: Color, alpha: float, energy: float) -> StandardMaterial3D:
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


func _init() -> void:
	_ensure_shared()
	name = "Goo"
	_blob = _mi(_blob_mesh, _blob_mat, "Blob")
	add_child(_blob)
	_vfx = ProjectileVfx.new()
	add_child(_vfx)
	_mark = Node3D.new()
	_mark.name = "LandingMark"
	# World coordinates: the mark stays on the landing point while the goo flies.
	_mark.top_level = true
	_mark.add_child(_mi(_fill_mesh, _fill_mat, "Fill"))
	_mark.add_child(_mi(_ring_mesh, _ring_mat, "Ring"))
	_close = _mi(_ring_mesh, _close_mat, "Closing")
	_mark.add_child(_close)
	add_child(_mark)


## Sets up a throw from `from` (ground point of the thrower) landing on `to` after
## `flight_s`; call before add_child.
func launch(from: Vector3, to: Vector3, flight_s: float, puddle_radius: float, by: String, ground_y: float) -> void:
	source = by
	radius = puddle_radius
	_from = from
	_to = Vector3(to.x, ground_y, to.z)
	_flight = maxf(flight_s, 0.01)
	_t = 0.0
	position = _arc(0.0)
	_mark.position = Vector3(_to.x, _to.y + MARK_HEIGHT, _to.z)
	_mark.scale = Vector3(radius, 1.0, radius)
	_close.scale = Vector3.ONE * MARK_CLOSE_START
	_mark.visible = true
	_vfx.launch(_blob, ProjectileVfx.STYLE_GOO, VFX_SIZE, position)
	reset_physics_interpolation()
	_mark.reset_physics_interpolation()


## Moves along the arc; returns false on the step it lands.
func advance(delta: float) -> bool:
	_t += delta
	if _t >= _flight - FLOAT_EPS:
		_t = _flight
		position = _arc(1.0)
		return false
	var k: float = _t / _flight
	position = _arc(k)
	_close.scale = Vector3.ONE * lerpf(MARK_CLOSE_START, MARK_CLOSE_END, k)
	return true


func _arc(k: float) -> Vector3:
	var g: Vector3 = _from.lerp(_to, k)
	var base: float = lerpf(_from.y + RELEASE_HEIGHT, _to.y + LAND_HEIGHT, k)
	return Vector3(g.x, base + ARC_HEIGHT * 4.0 * k * (1.0 - k), g.z)


func stop() -> void:
	_vfx.stop()
	_mark.visible = false


func get_landing_point() -> Vector3:
	return _to


func get_time_left() -> float:
	return maxf(_flight - _t, 0.0)


func get_mark() -> Node3D:
	return _mark
