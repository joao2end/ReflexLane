class_name KitingProjectile
extends Node3D
## Straight projectile of a Kiting monster: the shooter's fire shot (D-030, kind "fire") or the
## Atordoador's stunning bolt (D-105, kind "stun"). A small glowing sphere that flies in a straight
## line (it does not follow the player) at a fixed speed, with a shadow on the
## ground. Pure motion: the mode moves it (advance) and checks hits/misses,
## and pools the nodes (no allocation per shot after the first ones).

const FLIGHT_HEIGHT: float = 1.0
const SHADOW_HEIGHT: float = 0.02
## D-117: the node flies this far above the ground under it (the relief); the sphere and the
## shadow keep their heights over the ground.
const GROUND_LIFT: float = 0.1
const SHADOW_ALPHA: float = 0.5
const SPHERE_SEGMENTS: int = 12
const SPHERE_RINGS: int = 6
const GLOW_ENERGY: float = 2.0
## The projectile that misses disappears after flying this x the attack range.
const MAX_TRAVEL_FACTOR: float = 1.5
## D-073: a fireball (ProjectileVfx flame: glowing core, ribbon trail, embers) replaces the
## plain sphere; its bright core reads as the hit radius. The mode shows the hit flash.
const VFX_STYLE: int = ProjectileVfx.STYLE_FLAME
const VFX_STYLE_STUN: int = ProjectileVfx.STYLE_STUN
const VFX_STYLES: PackedInt32Array = [ProjectileVfx.STYLE_FLAME, ProjectileVfx.STYLE_STUN]
const KIND_FIRE: String = "fire"
const KIND_STUN: String = "stun"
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
## KIND_FIRE (damage, D-030) or KIND_STUN (stuns, no damage, D-105).
var kind: String = KIND_FIRE
## ProjectileVfx style of this shot (fire or stun).
var style: int = VFX_STYLE

## D-117: the ground it follows (null = flat at y = 0).
var terrain: TerrainMap = null
## D-116: smallest ground distance (m) to the heroine's centre so far (near miss), where it was
## fired from (Relampago E bolt) and whether a Pedra E shield sent it back (it then hurts enemies).
var closest: float = INF
var origin: Vector3 = Vector3.ZERO
var reflected: bool = false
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
	_sphere.position = Vector3(0.0, FLIGHT_HEIGHT - GROUND_LIFT, 0.0)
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
	_shadow.position = Vector3(0.0, SHADOW_HEIGHT - GROUND_LIFT, 0.0)
	add_child(_shadow)


## Sets up a fire shot from `from` toward `aim` (ground points); call before add_child.
func launch(from: Vector3, aim: Vector3, p: EloParams, shooter: String) -> void:
	kind = KIND_FIRE
	style = VFX_STYLE
	_start(from, aim, p.ranged_projectile_radius, p.ranged_projectile_speed, p.enemy_attack_damage,
		p.ranged_attack_range, shooter)


## D-105: sets up a stunning bolt (no damage) from `from` toward `aim`; call before add_child.
func launch_stun(from: Vector3, aim: Vector3, p: EloParams, shooter: String) -> void:
	kind = KIND_STUN
	style = VFX_STYLE_STUN
	_start(from, aim, p.stun_projectile_radius, p.stun_projectile_speed, 0.0, p.stun_attack_range, shooter)


func _start(from: Vector3, aim: Vector3, radius: float, p_speed: float, p_damage: float, reach: float,
		shooter: String) -> void:
	hit_radius = radius
	speed = p_speed
	damage = p_damage
	source = shooter
	_max_travel = MAX_TRAVEL_FACTOR * reach
	_traveled = 0.0
	closest = INF
	origin = from
	reflected = false
	position = Vector3(from.x, _ground(from.x, from.z) + GROUND_LIFT, from.z)
	var d: Vector3 = Vector3(aim.x - from.x, 0.0, aim.z - from.z)
	_dir = d.normalized() if d.length_squared() > 0.0 else Vector3.FORWARD
	_sphere.scale = Vector3.ONE * hit_radius
	_shadow.scale = Vector3(hit_radius, 1.0, hit_radius)
	_vfx.launch(_sphere, style, vfx_size(), Vector3(from.x, position.y - GROUND_LIFT + FLIGHT_HEIGHT, from.z))
	reset_physics_interpolation()


## Size of the fireball (x the ProjectileVfx base size): its core matches the hit radius.
func vfx_size() -> float:
	return hit_radius / ProjectileVfx.CORE_RADIUS


## D-116 Pedra E: flies back the way it came, now hurting the first enemy it touches.
func reflect(new_damage: float) -> void:
	reflected = true
	damage = new_damage
	_dir = -_dir
	_traveled = 0.0
	_vfx.aim(_dir)


## Moves along the straight line; returns false once it flew its max distance.
func advance(delta: float) -> bool:
	var step: float = speed * delta
	position += _dir * step
	position.y = _ground(position.x, position.z) + GROUND_LIFT
	_traveled += step
	return _traveled < _max_travel


func _ground(x: float, z: float) -> float:
	return terrain.get_ground_height(x, z) if terrain != null else 0.0


## Ground (x, z) distance to `point`.
func ground_distance(point: Vector3) -> float:
	var at: Vector3 = global_position
	return Vector2(point.x - at.x, point.z - at.z).length()
