class_name Unit
extends Node3D
## Base for anything the player can attack (kiting enemies, farm minions).
## Set max_hp before add_child; hp starts at max_hp on _ready.
## Also owns crowd control from the player's kit (D-031): knockback slide and
## stun. While either is active the unit neither moves nor attacks: subclasses
## put their per-frame logic in _unit_physics, which is skipped then.

signal damaged(amount: float, by_player: bool)
signal died(by_player: bool)

const BAR_WIDTH: float = 1.0
const BAR_HEIGHT: float = 0.08
const BAR_DEPTH: float = 0.14
const BAR_MIN_SCALE: float = 0.01
const DEFAULT_BODY_RADIUS: float = 0.4
const STUN_MARK_SIZE: Vector3 = Vector3(0.35, 0.35, 0.35)
const STUN_MARK_OFFSET: float = 0.45

static var _bar_mesh: BoxMesh
static var _bar_material: StandardMaterial3D
static var _stun_mesh: BoxMesh
static var _stun_material: StandardMaterial3D

var max_hp: float = 100.0
var hp: float = 0.0:
	set = _set_hp

var _dead: bool = false
## Seconds left of the death animation; the node frees itself when it ends.
var _death_left: float = -1.0
## Animated model (set by subclasses in _build_visuals via _attach_model), or null.
var _model: UnitModel
var _bar: MeshInstance3D
var _stun_mark: MeshInstance3D
var _stun_left: float = 0.0
var _knock_from: Vector3 = Vector3.ZERO
var _knock_to: Vector3 = Vector3.ZERO
var _knock_total: float = 0.0
var _knock_elapsed: float = 0.0
var _knock_stun: float = 0.0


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
		_death_left = _model.play_death() if _model != null else 0.0
		died.emit(by_player)
		return true
	if _model != null:
		_model.play_hit()
	return false


func is_dead() -> bool:
	return _dead


func is_stunned() -> bool:
	return _stun_left > 0.0


func is_knocked_back() -> bool:
	return _knock_total > 0.0


## Ground radius of the body, used to stop a knockback against a wall.
func body_radius() -> float:
	return DEFAULT_BODY_RADIUS


## Slides to `dest` over `seconds`; when it arrives, stuns for `stun_seconds` (0 = no stun).
func knock_back(dest: Vector3, seconds: float, stun_seconds: float) -> void:
	if _dead:
		return
	_knock_from = global_position
	_knock_to = dest
	_knock_elapsed = 0.0
	_knock_stun = stun_seconds
	_knock_total = maxf(seconds, 0.0)
	if _knock_total <= 0.0:
		_end_knockback()


func stun(seconds: float) -> void:
	_stun_left = maxf(_stun_left, seconds)
	if _stun_mark != null:
		_stun_mark.visible = true


## A dead unit is already out of the target lists (the mode removes it on `died`);
## its body stays until the death animation ends, then frees itself.
func _physics_process(delta: float) -> void:
	if _dead:
		_death_left -= delta
		if _death_left <= 0.0:
			queue_free()
		return
	if not _tick_crowd_control(delta):
		_unit_physics(delta)
	# _unit_physics may have taken this unit out of the tree (e.g. its hit restarted the phase).
	if _model != null and is_inside_tree():
		_model.tick(delta)


## Per-frame behavior of the subclass (skipped while knocked back or stunned).
func _unit_physics(_delta: float) -> void:
	pass


## Returns true while the unit is knocked back or stunned.
func _tick_crowd_control(delta: float) -> bool:
	if _knock_total > 0.0:
		_knock_elapsed += delta
		if _knock_elapsed >= _knock_total:
			_end_knockback()
		else:
			global_position = _knock_from.lerp(_knock_to, _knock_elapsed / _knock_total)
		return true
	if _stun_left > 0.0:
		_stun_left = maxf(_stun_left - delta, 0.0)
		if _stun_left <= 0.0 and _stun_mark != null:
			_stun_mark.visible = false
		return true
	return false


func _end_knockback() -> void:
	_knock_total = 0.0
	global_position = _knock_to
	if _knock_stun > 0.0:
		stun(_knock_stun)
	_knock_stun = 0.0


## Height of the body, used to place the health bar. Override in subclasses.
func _body_height() -> float:
	return 1.0


## Override to add the body (usually _attach_model with a .glb from res://assets/models).
func _build_visuals() -> void:
	pass


## Instances the animated model and the team ring (D-042).
func _attach_model(scene: PackedScene, team: Color) -> void:
	_model = UnitModel.attach(self, scene, team, body_radius())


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
	# Placeholder stun indicator: a small diamond above the health bar.
	if _stun_mesh == null:
		_stun_mesh = BoxMesh.new()
		_stun_mesh.size = STUN_MARK_SIZE
		_stun_material = Arena.material(Palette.CRISTAL_BASE, true)
	_stun_mark = MeshInstance3D.new()
	_stun_mark.name = "StunMark"
	_stun_mark.mesh = _stun_mesh
	_stun_mark.material_override = _stun_material
	_stun_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stun_mark.position = Vector3(0.0, _body_height() + STUN_MARK_OFFSET, 0.0)
	_stun_mark.rotation_degrees = Vector3(45.0, 0.0, 45.0)
	_stun_mark.visible = false
	add_child(_stun_mark)


func _set_hp(value: float) -> void:
	hp = value
	if _bar == null:
		return
	var ratio: float = hp / max_hp if max_hp > 0.0 else 0.0
	_bar.visible = ratio > 0.0
	_bar.scale = Vector3(maxf(ratio, BAR_MIN_SCALE), 1.0, 1.0)
