class_name Unit
extends Node3D
## Base for anything the player can attack (kiting enemies, farm minions).
## Set max_hp before add_child; hp starts at max_hp on _ready.

signal damaged(amount: float, by_player: bool)
signal died(by_player: bool)

const BAR_WIDTH: float = 1.0
const BAR_HEIGHT: float = 0.08
const BAR_DEPTH: float = 0.14
const BAR_MIN_SCALE: float = 0.01

static var _bar_mesh: BoxMesh
static var _bar_material: StandardMaterial3D

var max_hp: float = 100.0
var hp: float = 0.0:
	set = _set_hp

var _dead: bool = false
var _bar: MeshInstance3D


func _ready() -> void:
	_build_visuals()
	_build_health_bar()
	hp = max_hp


## Returns true when this hit killed the unit. Ignored once dead.
func take_damage(amount: float, by_player: bool) -> bool:
	if _dead or amount <= 0.0:
		return false
	hp = maxf(hp - amount, 0.0)
	damaged.emit(amount, by_player)
	if hp <= 0.0:
		_dead = true
		died.emit(by_player)
		return true
	return false


func is_dead() -> bool:
	return _dead


## Height of the body, used to place the health bar. Override in subclasses.
func _body_height() -> float:
	return 1.0


## Override to add the body mesh.
func _build_visuals() -> void:
	pass


func _build_health_bar() -> void:
	if _bar_mesh == null:
		_bar_mesh = BoxMesh.new()
		_bar_mesh.size = Vector3(BAR_WIDTH, BAR_HEIGHT, BAR_DEPTH)
		_bar_material = Arena.material(Palette.VIDA, true)
	_bar = MeshInstance3D.new()
	_bar.name = "HealthBar"
	_bar.mesh = _bar_mesh
	_bar.material_override = _bar_material
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.position = Vector3(0.0, _body_height() + BAR_HEIGHT * 4.0, 0.0)
	add_child(_bar)


func _set_hp(value: float) -> void:
	hp = value
	if _bar == null:
		return
	var ratio: float = hp / max_hp if max_hp > 0.0 else 0.0
	_bar.visible = ratio > 0.0
	_bar.scale = Vector3(maxf(ratio, BAR_MIN_SCALE), 1.0, 1.0)
