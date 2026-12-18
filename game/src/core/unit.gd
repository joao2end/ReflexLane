class_name Unit
extends Node3D
## Base for anything the player can attack (kiting enemies).
## Set max_hp before add_child; hp starts at max_hp on _ready.
## Also owns crowd control from the player's kit (D-031): knockback slide and
## stun. While either is active the unit neither moves nor attacks: subclasses
## put their per-frame logic in _unit_physics, which is skipped then.

signal damaged(amount: float, by_player: bool)
signal died(by_player: bool)

## Health bar height above the top of the body (m).
const BAR_OFFSET: float = 0.35
const DEFAULT_BODY_RADIUS: float = 0.4
const STUN_MARK_SIZE: Vector3 = Vector3(0.35, 0.35, 0.35)
const STUN_MARK_OFFSET: float = 0.45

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
var _bar: HealthBar
var _stun_mark: MeshInstance3D
var _stun_left: float = 0.0
var _knock_from: Vector3 = Vector3.ZERO
var _knock_to: Vector3 = Vector3.ZERO
var _knock_total: float = 0.0
var _knock_elapsed: float = 0.0
var _knock_stun: float = 0.0
## D-116: slow on this unit (speed x _slow_factor while _slow_left > 0).
var _slow_factor: float = 1.0
var _slow_left: float = 0.0
## D-143: white flash: start (Time.get_ticks_usec, wall time) and length in seconds.
var _flash_start_us: int = 0
var _flash_total: float = 0.0


func _ready() -> void:
	set_process(false)
	_build_visuals()
	_build_health_bar()
	hp = max_hp


## Returns true when this hit killed the unit. Ignored once dead.
func take_damage(amount: float, by_player: bool) -> bool:
	if _dead or amount <= 0.0:
		return false
	hp = maxf(hp - amount, 0.0)
	if by_player:
		_start_flash()
	damaged.emit(amount, by_player)
	if hp <= 0.0:
		_dead = true
		_death_left = _model.play_death() if _model != null else 0.0
		# D-072: the body must not look alive (no bar or stun mark over the corpse).
		if _bar != null:
			_bar.visible = false
		if _stun_mark != null:
			_stun_mark.visible = false
		died.emit(by_player)
		return true
	if _model != null:
		_model.play_hit()
	return false


func is_dead() -> bool:
	return _dead


## D-143: flash strength now, 0..1 (1 right after a player hit, fading to 0 in wall time).
func get_flash_amount() -> float:
	if _flash_total <= 0.0:
		return 0.0
	return clampf(get_flash_left() / _flash_total, 0.0, 1.0)


func get_flash_left() -> float:
	if _flash_total <= 0.0:
		return 0.0
	var elapsed: float = float(Time.get_ticks_usec() - _flash_start_us) / 1000000.0
	return clampf(_flash_total - elapsed, 0.0, _flash_total)


func _start_flash() -> void:
	var p: ImpactParams = ImpactParams.get_params()
	if p.flash_seconds <= 0.0 or p.flash_strength <= 0.0:
		return
	_flash_total = p.flash_seconds
	_flash_start_us = Time.get_ticks_usec()
	_apply_flash()
	set_process(true)


func _apply_flash() -> void:
	if _model != null:
		_model.set_flash(get_flash_amount() * ImpactParams.get_params().flash_strength)


## Only runs while a flash is fading (set_process is off otherwise).
func _process(_delta: float) -> void:
	_apply_flash()
	if get_flash_left() <= 0.0:
		_flash_total = 0.0
		set_process(false)


## Animated model of this unit (D-072), or null.
func get_model() -> UnitModel:
	return _model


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


## Back to the start of a phase (D-037) for a living unit its mode places again
## instead of building a new one (D-002): full hp, no crowd control, model idle.
func reset_state() -> void:
	_flash_total = 0.0
	_apply_flash()
	hp = max_hp
	_stun_left = 0.0
	_knock_total = 0.0
	_knock_elapsed = 0.0
	_knock_stun = 0.0
	_slow_left = 0.0
	_slow_factor = 1.0
	if _stun_mark != null:
		_stun_mark.visible = false
	if _bar != null and not _dead:
		_bar.visible = true
	if _model != null:
		_model.reset()


## D-116 (Lanca de Geada, Vento R trail): walks at `factor` x its speed for `seconds`; a new
## slow renews it (latest factor and time), never stacks.
func apply_slow(factor: float, seconds: float) -> void:
	if _dead:
		return
	_slow_factor = clampf(factor, 0.0, 1.0)
	_slow_left = maxf(seconds, 0.0)


func is_slowed() -> bool:
	return _slow_left > 0.0


## Speed multiplier now (1 without a slow).
func get_slow_factor() -> float:
	return _slow_factor if _slow_left > 0.0 else 1.0


func stun(seconds: float) -> void:
	_stun_left = maxf(_stun_left, seconds)
	if _stun_mark != null:
		_stun_mark.visible = true


## A dead unit is already out of the target lists (the mode removes it on `died`);
## its body stays until the death animation ends (holding and sinking, D-072), then frees itself.
func _physics_process(delta: float) -> void:
	if _dead:
		_death_left -= delta
		if _death_left <= 0.0:
			_death_finished()
		elif _model != null and can_process():
			_model.tick(delta)
		return
	if _slow_left > 0.0:
		_slow_left = maxf(_slow_left - delta, 0.0)
	if not _tick_crowd_control(delta):
		_unit_physics(delta)
	# _unit_physics may have taken this unit out of the tree (e.g. its hit restarted the phase).
	# A hand-stepped simulation (BalanceRunner: mode disabled, can_process() false) skips the
	# purely visual model animation.
	if _model != null and can_process():
		_model.tick(delta)


## The death animation ended: the body goes away (D-134: a pooled boss leaves the tree instead).
func _death_finished() -> void:
	_death_left = -1.0
	queue_free()


## D-134: a dead pooled unit comes back alive (full hp, model up, bar shown).
func revive() -> void:
	_dead = false
	_death_left = -1.0
	if _model != null:
		_model.revive()
	reset_state()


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
	UnitRim.apply(_model.model, team)  # D-104: team-colored rim overlay (shared per team)


func _build_health_bar() -> void:
	_bar = HealthBar.attach(self, _body_height() + BAR_OFFSET, Palette.TIME_INIMIGO)
	# Placeholder stun indicator: a small diamond above the health bar.
	_stun_mark = MeshInstance3D.new()
	_stun_mark.name = "StunMark"
	_stun_mark.material_override = stun_material()
	_stun_mark.mesh = _stun_mesh
	_stun_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stun_mark.position = Vector3(0.0, _body_height() + BAR_OFFSET + STUN_MARK_OFFSET, 0.0)
	_stun_mark.rotation_degrees = Vector3(45.0, 0.0, 45.0)
	_stun_mark.visible = false
	add_child(_stun_mark)


## Shared material of the stun mark (the same object every unit uses; mode prewarm lists).
static func stun_material() -> StandardMaterial3D:
	if _stun_mesh == null:
		_stun_mesh = BoxMesh.new()
		_stun_mesh.size = STUN_MARK_SIZE
		_stun_material = Arena.material(Palette.CRISTAL_BASE, true)
	return _stun_material


func _set_hp(value: float) -> void:
	hp = value
	if _bar == null:
		return
	_bar.set_ratio(hp / max_hp if max_hp > 0.0 else 0.0)
