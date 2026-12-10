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

static var _sphere_mesh: SphereMesh
static var _materials: Dictionary = {}

var target: Node3D = null
var to_player: bool = false
var damage: float = 0.0
var speed: float = 16.0
var team: String = ""

var _sphere: MeshInstance3D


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
	add_child(_sphere)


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
func launch(from: Vector3, at: Node3D, hit_player: bool, dmg: float, spd: float, side: String) -> void:
	position = from
	target = at
	to_player = hit_player
	damage = dmg
	speed = spd
	team = side
	_sphere.material_override = _material(Palette.TIME_ALIADO if side == WaveTower.TEAM_ALLY else Palette.TIME_INIMIGO)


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
