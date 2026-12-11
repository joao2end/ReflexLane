class_name KitingProjectile
extends Node3D
## Shooter projectile (D-030). A small glowing sphere that flies in a straight
## line (it does not follow the player) at a fixed speed, with a shadow on the
## ground. Pure motion: the mode moves it (advance) and checks hits/misses,
## and pools the nodes (no allocation per shot after the first ones).

const FLIGHT_HEIGHT: float = 1.0
const SHADOW_HEIGHT: float = 0.02
const SHADOW_ALPHA: float = 0.5
const SPHERE_SEGMENTS: int = 12
const SPHERE_RINGS: int = 6
const GLOW_ENERGY: float = 2.0
## The projectile that misses disappears after flying this x the attack range.
const MAX_TRAVEL_FACTOR: float = 1.5
## D-073: a fireball (ProjectileVfx flame: glowing core, ribbon trail, embers) replaces the
## plain sphere; its bright core reads as the hit radius. The mode shows the hit flash.
const VFX_STYLE: int = ProjectileVfx.STYLE_FLAME
const VFX_STYLES: PackedInt32Array = [ProjectileVfx.STYLE_FLAME]
const IMPACT_POOL: int = 5

static var _sphere_mesh: SphereMesh
static var _sphere_material: StandardMaterial3D
static var _shadow_mesh: CylinderMesh
static var _shadow_material: StandardMaterial3D

## Hit radius (m), ranged_projectile_radius.
var hit_radius: float = 0.3
var speed: float = 8.0
var damage: float = 0.0
## Name of the shooter (log/take_hit source).
var source: String = ""

var _dir: Vector3 = Vector3.FORWARD
var _traveled: float = 0.0
var _max_travel: float = 0.0
var _sphere: MeshInstance3D
var _shadow: MeshInstance3D
var _vfx: ProjectileVfx


## Shared sphere and shadow materials (same objects every projectile uses; mode prewarm lists).
static func shared_materials() -> Array[Material]:
	_ensure_shared()
	return [_sphere_material, _shadow_material]


static func _ensure_shared() -> void:
	if _sphere_mesh != null:
		return
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 1.0
	_sphere_mesh.height = 2.0
	_sphere_mesh.radial_segments = SPHERE_SEGMENTS
	_sphere_mesh.rings = SPHERE_RINGS
	_sphere_material = Arena.material(Palette.TIME_INIMIGO, true)
	_sphere_material.emission_enabled = true
	_sphere_material.emission = Palette.TIME_INIMIGO
	_sphere_material.emission_energy_multiplier = GLOW_ENERGY
	_shadow_mesh = CylinderMesh.new()
	_shadow_mesh.top_radius = 1.0
	_shadow_mesh.bottom_radius = 1.0
	_shadow_mesh.height = SHADOW_HEIGHT
	_shadow_mesh.radial_segments = SPHERE_SEGMENTS
	var shade: Color = Palette.NEUTRO_ESCURO
	shade.a = SHADOW_ALPHA
	_shadow_material = Arena.material(shade, true)
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func _init() -> void:
	_ensure_shared()
	name = "Projectile"
	_sphere = MeshInstance3D.new()
	_sphere.name = "Sphere"
	_sphere.mesh = _sphere_mesh
	_sphere.material_override = _sphere_material
	_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sphere.position = Vector3(0.0, FLIGHT_HEIGHT, 0.0)
	# The fireball draws the body; the sphere only anchors it (hit radius scale).
	_sphere.visible = false
	add_child(_sphere)
	_vfx = ProjectileVfx.new()
	add_child(_vfx)
	_shadow = MeshInstance3D.new()
	_shadow.name = "Shadow"
	_shadow.mesh = _shadow_mesh
	_shadow.material_override = _shadow_material
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.position = Vector3(0.0, SHADOW_HEIGHT, 0.0)
	add_child(_shadow)


## Sets up a shot from `from` toward `aim` (ground points); call before add_child.
func launch(from: Vector3, aim: Vector3, p: EloParams, shooter: String) -> void:
	hit_radius = p.ranged_projectile_radius
	speed = p.ranged_projectile_speed
	damage = p.enemy_attack_damage
	source = shooter
	_max_travel = MAX_TRAVEL_FACTOR * p.ranged_attack_range
	_traveled = 0.0
	position = Vector3(from.x, 0.0, from.z)
	var d: Vector3 = Vector3(aim.x - from.x, 0.0, aim.z - from.z)
	_dir = d.normalized() if d.length_squared() > 0.0 else Vector3.FORWARD
	_sphere.scale = Vector3.ONE * hit_radius
	_shadow.scale = Vector3(hit_radius, 1.0, hit_radius)
	_vfx.launch(_sphere, VFX_STYLE, vfx_size(), Vector3(from.x, FLIGHT_HEIGHT, from.z))
	reset_physics_interpolation()


## Size of the fireball (x the ProjectileVfx base size): its core matches the hit radius.
func vfx_size() -> float:
	return hit_radius / ProjectileVfx.CORE_RADIUS


## Moves along the straight line; returns false once it flew its max distance.
func advance(delta: float) -> bool:
	var step: float = speed * delta
	position += _dir * step
	_traveled += step
	return _traveled < _max_travel


## Ground (x, z) distance to `point`.
func ground_distance(point: Vector3) -> float:
	var at: Vector3 = global_position
	return Vector2(point.x - at.x, point.z - at.z).length()
