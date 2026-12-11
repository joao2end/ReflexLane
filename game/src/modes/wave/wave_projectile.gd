class_name WaveProjectile
extends Node3D
## Tower shot (D-048): a glowing sphere in the tower's team color that homes in
## on its target and lands when it reaches it. Same pooled pattern as
## KitingProjectile: the mode moves it (advance), applies the hit and recycles
## the node (no allocation per shot after the first ones).

const RADIUS: float = 0.35
const SPHERE_SEGMENTS: int = 12
const SPHERE_RINGS: int = 6
const GLOW_ENERGY: float = 2.5
## Aim at the body, not at the feet (m above the target's origin).
const AIM_HEIGHT: float = 0.6
const ARRIVE_DISTANCE: float = 0.25
## D-073: an energy bolt (ProjectileVfx: glowing core, ribbon trail, sparks) in the owner's
## hue replaces the plain sphere: flame for the enemy tower, team blue for the ally tower,
## void for the Farm opponent's poke. The core reads as RADIUS.
const VFX_SIZE: float = RADIUS / ProjectileVfx.CORE_RADIUS

static var _sphere_mesh: SphereMesh
static var _materials: Dictionary = {}

var target: Node3D = null
var to_player: bool = false
var damage: float = 0.0
var speed: float = 16.0
var team: String = ""
## Names the hit on the player (Player.take_hit source).
var source: String = ""

var _sphere: MeshInstance3D
var _vfx: ProjectileVfx
## ProjectileVfx style of the current shot (the hit flash uses it too).
var vfx_style: int = ProjectileVfx.STYLE_FLAME


func _init() -> void:
	if _sphere_mesh == null:
		_sphere_mesh = SphereMesh.new()
		_sphere_mesh.radius = RADIUS
		_sphere_mesh.height = RADIUS * 2.0
		_sphere_mesh.radial_segments = SPHERE_SEGMENTS
		_sphere_mesh.rings = SPHERE_RINGS
	name = "TowerShot"
	_sphere = MeshInstance3D.new()
	_sphere.name = "Sphere"
	_sphere.mesh = _sphere_mesh
	_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The bolt draws the body; the sphere stays as the (hidden) reference of the shot.
	_sphere.visible = false
	add_child(_sphere)
	_vfx = ProjectileVfx.new()
	add_child(_vfx)


## ProjectileVfx style of a shot of `side` (`color` alpha > 0: the Farm opponent's poke).
static func style_for(side: String, color: Color = Color.TRANSPARENT) -> int:
	if color.a > 0.0:
		return ProjectileVfx.STYLE_POKE
	return ProjectileVfx.STYLE_ALLY if side == WaveTower.TEAM_ALLY else ProjectileVfx.STYLE_FLAME


## Shared shot material of `color` (same object every shot of that color uses).
static func material_for(color: Color) -> StandardMaterial3D:
	return _material(color)


static func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var m: StandardMaterial3D = Arena.material(color, true)
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = GLOW_ENERGY
		_materials[color] = m
	return _materials[color] as StandardMaterial3D


## Sets up a shot from `from` (world point) at `at`; call before add_child.
## `color` (alpha > 0) overrides the team color (e.g. the Farm opponent's poke).
func launch(from: Vector3, at: Node3D, hit_player: bool, dmg: float, spd: float, side: String,
		color: Color = Color.TRANSPARENT) -> void:
	position = from
	target = at
	to_player = hit_player
	damage = dmg
	speed = spd
	team = side
	var c: Color = color
	if c.a <= 0.0:
		c = Palette.TIME_ALIADO if side == WaveTower.TEAM_ALLY else Palette.TIME_INIMIGO
	_sphere.material_override = _material(c)
	vfx_style = style_for(side, color)
	_vfx.launch(self, vfx_style, VFX_SIZE, from)


## Flies toward the target; returns true when it arrived (the mode applies the hit).
func advance(delta: float) -> bool:
	var aim: Vector3 = target.global_position + Vector3(0.0, AIM_HEIGHT, 0.0)
	var to: Vector3 = aim - position
	var dist: float = to.length()
	var step: float = speed * delta
	if dist <= maxf(step, ARRIVE_DISTANCE):
		position = aim
		return true
	position += to * (step / dist)
	return false
