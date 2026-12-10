class_name ReflexoSkill
extends Node3D
## One enemy skill of the Reflexo mode (D-051): a telegraphed warning in enemy red
## (line for skillshot/dash, circle for area) whose fill grows until the impact,
## then the projectile / charge travels (circle: detonates). D-064 "bolha": a
## translucent slow bubble waits at `from` during its warning, then drifts to `to`. Pure state + visuals:
## the mode advances it, checks hits against the player and pools the nodes
## (no allocation per skill after the first ones, D-002).

const TYPE_SKILLSHOT: String = "skillshot"
const TYPE_CIRCLE: String = "circle"
const TYPE_DASH: String = "dash"
const TYPE_BOLHA: String = "bolha"
const TYPES: PackedStringArray = [TYPE_SKILLSHOT, TYPE_CIRCLE, TYPE_DASH, TYPE_BOLHA]

## Heights above the ground of the telegraph layers (avoid z-fighting).
const AREA_HEIGHT: float = 0.02
const FILL_HEIGHT: float = 0.03
const EDGE_HEIGHT: float = 0.04
const LAYER_THICKNESS: float = 0.01
const EDGE_WIDTH: float = 0.08
const AREA_ALPHA: float = 0.18
const FILL_ALPHA: float = 0.42
const EDGE_ALPHA: float = 0.9
const RING_SEGMENTS: int = 48
## Smallest scale used for an empty fill (a zero scale breaks the basis).
const MIN_SCALE: float = 0.001
## Skillshot projectile: glowing sphere flying at this height, radius = width x factor.
const PROJECTILE_HEIGHT: float = 1.0
const PROJECTILE_RADIUS_FACTOR: float = 0.4
const GLOW_ENERGY: float = 2.0
## Dash: a block that charges along the line.
const CHARGE_HEIGHT: float = 0.9
const CHARGE_LENGTH: float = 1.4
const CHARGE_WIDTH_FACTOR: float = 0.7
## Bolha: light translucent sphere (reads over every arena floor), center this many radii up.
const BUBBLE_HEIGHT_FACTOR: float = 1.0
const BUBBLE_ALPHA: float = 0.55
const BUBBLE_GLOW_ENERGY: float = 0.5
## The bubble path telegraph is tinted like the bubble (not enemy red) and fainter.
const BUBBLE_PATH_AREA_ALPHA: float = 0.07
const BUBBLE_PATH_FILL_ALPHA: float = 0.14
const BUBBLE_SEGMENTS: int = 24
const BUBBLE_RINGS: int = 12
## Seconds the end of the warning counts as reached (float accumulation).
const TIME_EPSILON: float = 0.0001

static var _box_mesh: BoxMesh
static var _disc_mesh: CylinderMesh
static var _ring_mesh: TorusMesh
static var _sphere_mesh: SphereMesh
static var _area_material: StandardMaterial3D
static var _fill_material: StandardMaterial3D
static var _edge_material: StandardMaterial3D
static var _body_material: StandardMaterial3D
static var _bubble_mesh: SphereMesh
static var _bubble_material: StandardMaterial3D
static var _bubble_area_material: StandardMaterial3D
static var _bubble_fill_material: StandardMaterial3D
static var _bubble_edge_material: StandardMaterial3D

var id: int = -1
var type: String = TYPE_SKILLSHOT
var origin: Vector3 = Vector3.ZERO
var target: Vector3 = Vector3.ZERO
var warn_seconds: float = 1.0
var speed: float = 1.0
## Line width (skillshot/dash) or circle radius.
var size: float = 1.0
## Game time since the warning.
var elapsed: float = 0.0
## Physics frame of the warning and of the player's first command after it (-1 = none).
var warn_frame: int = 0
var reaction_frame: int = -1

var _dir: Vector3 = Vector3.FORWARD
var _length: float = 0.0
## Distance the front traveled along the line (0 during the warning).
var _traveled: float = 0.0
var _area_line: MeshInstance3D
var _fill_line: MeshInstance3D
var _edge_left: MeshInstance3D
var _edge_right: MeshInstance3D
var _area_disc: MeshInstance3D
var _fill_disc: MeshInstance3D
var _ring: MeshInstance3D
var _projectile: MeshInstance3D
var _charge: MeshInstance3D
var _bubble: MeshInstance3D


func _init() -> void:
	if _box_mesh == null:
		_build_shared()
	name = "Skill"
	_area_line = _part("AreaLine", _box_mesh, _area_material)
	_fill_line = _part("FillLine", _box_mesh, _fill_material)
	_edge_left = _part("EdgeLeft", _box_mesh, _edge_material)
	_edge_right = _part("EdgeRight", _box_mesh, _edge_material)
	_area_disc = _part("AreaDisc", _disc_mesh, _area_material)
	_fill_disc = _part("FillDisc", _disc_mesh, _fill_material)
	_ring = _part("Ring", _ring_mesh, _edge_material)
	_projectile = _part("Projectile", _sphere_mesh, _body_material)
	_charge = _part("Charge", _box_mesh, _body_material)
	_bubble = _part("Bubble", _bubble_mesh, _bubble_material)


## Shared area/fill/edge/body materials (same objects every skill uses; mode prewarm lists).
static func shared_materials() -> Array[Material]:
	if _box_mesh == null:
		_build_shared()
	return [_area_material, _fill_material, _edge_material, _body_material, _bubble_material,
		_bubble_area_material, _bubble_fill_material, _bubble_edge_material]


static func _build_shared() -> void:
	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3.ONE
	_disc_mesh = CylinderMesh.new()
	_disc_mesh.top_radius = 1.0
	_disc_mesh.bottom_radius = 1.0
	_disc_mesh.height = LAYER_THICKNESS
	_disc_mesh.radial_segments = RING_SEGMENTS
	_disc_mesh.rings = 1
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 1.0 - EDGE_WIDTH * 0.5
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = RING_SEGMENTS
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 1.0
	_sphere_mesh.height = 2.0
	_sphere_mesh.radial_segments = 12
	_sphere_mesh.rings = 6
	_area_material = _translucent(Palette.TIME_INIMIGO, AREA_ALPHA)
	_fill_material = _translucent(Palette.TIME_INIMIGO, FILL_ALPHA)
	_edge_material = _translucent(Palette.TIME_INIMIGO, EDGE_ALPHA)
	_bubble_area_material = _translucent(Palette.AGUA_BASE, BUBBLE_PATH_AREA_ALPHA)
	_bubble_fill_material = _translucent(Palette.AGUA_BASE, BUBBLE_PATH_FILL_ALPHA)
	_bubble_edge_material = _translucent(Palette.AGUA_BASE, EDGE_ALPHA)
	_body_material = Arena.material(Palette.TIME_INIMIGO, true)
	_body_material.emission_enabled = true
	_body_material.emission = Palette.TIME_INIMIGO
	_body_material.emission_energy_multiplier = GLOW_ENERGY
	_bubble_mesh = SphereMesh.new()
	_bubble_mesh.radius = 1.0
	_bubble_mesh.height = 2.0
	_bubble_mesh.radial_segments = BUBBLE_SEGMENTS
	_bubble_mesh.rings = BUBBLE_RINGS
	var bc: Color = Palette.AGUA_ACENTO
	bc.a = BUBBLE_ALPHA
	_bubble_material = Arena.material(bc, true)
	_bubble_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bubble_material.emission_enabled = true
	_bubble_material.emission = Palette.AGUA_BASE
	_bubble_material.emission_energy_multiplier = BUBBLE_GLOW_ENERGY


static func _translucent(color: Color, alpha: float) -> StandardMaterial3D:
	var c: Color = color
	c.a = alpha
	var m: StandardMaterial3D = Arena.material(c, true)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _part(part_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Sets up a skill (call before add_child). `skill_size`: width or radius.
func launch(skill_id: int, skill_type: String, from: Vector3, to: Vector3, warn: float,
		skill_speed: float, skill_size: float, frame: int) -> void:
	id = skill_id
	type = skill_type
	origin = Vector3(from.x, 0.0, from.z)
	target = Vector3(to.x, 0.0, to.z)
	warn_seconds = warn
	speed = skill_speed
	size = skill_size
	elapsed = 0.0
	warn_frame = frame
	reaction_frame = -1
	_traveled = 0.0
	var line: bool = is_line()
	_area_line.visible = line
	_fill_line.visible = line
	_edge_left.visible = line
	_edge_right.visible = line
	_area_disc.visible = not line
	_fill_disc.visible = not line
	_ring.visible = not line
	_projectile.visible = false
	_charge.visible = false
	var bubble: bool = type == TYPE_BOLHA
	_bubble.visible = bubble
	_area_line.material_override = _bubble_area_material if bubble else _area_material
	_fill_line.material_override = _bubble_fill_material if bubble else _fill_material
	_edge_left.material_override = _bubble_edge_material if bubble else _edge_material
	_edge_right.material_override = _bubble_edge_material if bubble else _edge_material
	if line:
		var d: Vector3 = target - origin
		_length = d.length()
		_dir = d / _length if _length > 0.0 else Vector3.FORWARD
		position = origin
		rotation = Vector3(0.0, atan2(_dir.x, _dir.z), 0.0)
		var width: float = line_width()
		_place_strip(_area_line, 0.0, _length, width, AREA_HEIGHT)
		var half: float = (width - EDGE_WIDTH) * 0.5
		_place_strip(_edge_left, 0.0, _length, EDGE_WIDTH, EDGE_HEIGHT, -half)
		_place_strip(_edge_right, 0.0, _length, EDGE_WIDTH, EDGE_HEIGHT, half)
	else:
		_length = 0.0
		position = target
		rotation = Vector3.ZERO
		_area_disc.position = Vector3(0.0, AREA_HEIGHT, 0.0)
		_area_disc.scale = Vector3(size, 1.0, size)
		_ring.position = Vector3(0.0, EDGE_HEIGHT, 0.0)
		_ring.scale = Vector3(size, LAYER_THICKNESS, size)
	if type == TYPE_BOLHA:
		_place_bubble()
	_update_fill()


## Travelers (skillshot, dash, bolha) move along from -> to; the circle detonates in place.
func is_line() -> bool:
	return type != TYPE_CIRCLE


## Distance from the hazard center (line axis / circle or bubble center) that touches.
func contact_radius() -> float:
	return size if type == TYPE_CIRCLE or type == TYPE_BOLHA else size * 0.5


## Width of the telegraphed path on the ground.
func line_width() -> float:
	return contact_radius() * 2.0


func is_warning() -> bool:
	return elapsed + TIME_EPSILON < warn_seconds


## Advances the game time. Line skills: fills `swept` with the segment the front
## swept this step [start, end] (left empty while warning). Circle: always empty.
func advance(delta: float, swept: PackedVector3Array) -> void:
	swept.clear()
	elapsed += delta
	_update_fill()
	if is_warning() or not is_line():
		return
	var before: float = _traveled
	_traveled = minf((elapsed - warn_seconds) * speed, _length)
	swept.append(origin + _dir * before)
	swept.append(origin + _dir * _traveled)
	if type == TYPE_BOLHA:
		_place_bubble()
		return
	var body: MeshInstance3D = _projectile if type == TYPE_SKILLSHOT else _charge
	body.visible = true
	if type == TYPE_SKILLSHOT:
		var r: float = size * PROJECTILE_RADIUS_FACTOR
		body.scale = Vector3(r, r, r)
		body.position = Vector3(0.0, PROJECTILE_HEIGHT, _traveled)
	else:
		body.scale = Vector3(size * CHARGE_WIDTH_FACTOR, CHARGE_HEIGHT, CHARGE_LENGTH)
		body.position = Vector3(0.0, CHARGE_HEIGHT * 0.5, maxf(_traveled - CHARGE_LENGTH * 0.5, 0.0))


## The bubble sits on the path at the traveled distance (0 during the warning).
func _place_bubble() -> void:
	_bubble.scale = Vector3(size, size, size)
	_bubble.position = Vector3(0.0, size * BUBBLE_HEIGHT_FACTOR, _traveled)


## True once the line front reached the end (line skills only).
func finished_travel() -> bool:
	return is_line() and not is_warning() and _traveled >= _length


## The warning fill grows from empty to full at the impact moment.
func _update_fill() -> void:
	var t: float = clampf(elapsed / warn_seconds, 0.0, 1.0) if warn_seconds > 0.0 else 1.0
	if is_line():
		_place_strip(_fill_line, 0.0, maxf(_length * t, MIN_SCALE), line_width(), FILL_HEIGHT)
	else:
		var r: float = maxf(size * t, MIN_SCALE)
		_fill_disc.position = Vector3(0.0, FILL_HEIGHT, 0.0)
		_fill_disc.scale = Vector3(r, 1.0, r)


## Flat strip along local +Z from `start` for `length` m, `width` wide, `side` m to the side.
func _place_strip(mi: MeshInstance3D, start: float, length: float, width: float, height: float,
		side: float = 0.0) -> void:
	mi.position = Vector3(side, height, start + length * 0.5)
	mi.scale = Vector3(width, LAYER_THICKNESS, maxf(length, MIN_SCALE))
