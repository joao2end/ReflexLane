class_name MotionBlurDriver
extends Node
## D-071 (refines D-063): drives MotionBlurEffect.intensity from the heroine's horizontal
## speed. 0 standing still, the base (graficos.tres motion_blur_intensity) at the normal
## speed (Player.move_speed), stronger above it up to motion_blur_max, changing at most
## motion_blur_change_per_second. Built by SceneEnvironment (one per mode); with the
## option off it does not process at all (SceneEnvironment calls set_active).
## Contract: tests/CONTRATO_motion_blur_velocidade.md.

const NODE_NAME: String = "MotionBlurDriver"

var _params: GraphicsParams
var _effect: MotionBlurEffect
var _target: Node3D
var _active: bool = false
var _has_last: bool = false
var _last: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _intensity: float = 0.0


## Blur intensity for `speed` (m/s) when `normal_speed` gives `base`: linear, capped at `cap`.
static func target_intensity(speed: float, normal_speed: float, base: float, cap: float) -> float:
	if speed <= 0.0 or normal_speed <= 0.0:
		return 0.0
	return minf(base * speed / normal_speed, cap)


## Moves `current` toward `target` by at most `rate * delta` (no overshoot).
static func smooth(current: float, target: float, delta: float, rate: float) -> float:
	if delta <= 0.0 or rate <= 0.0:
		return current
	return move_toward(current, target, rate * delta)


static func create(effect: MotionBlurEffect) -> MotionBlurDriver:
	var d: MotionBlurDriver = MotionBlurDriver.new()
	d.name = NODE_NAME
	d._effect = effect
	return d


func _init() -> void:
	_params = GraphicsParams.get_params()


func _ready() -> void:
	set_process(false)
	set_physics_process(_active)
	if _target == null:
		set_target(_find_player())


func _physics_process(delta: float) -> void:
	# Nothing to blur in a hand-stepped simulation (BalanceRunner: can_process() false).
	if can_process():
		step(delta)


## The heroine of the mode this driver belongs to (first ancestor with get_player()).
func _find_player() -> Node3D:
	var n: Node = get_parent()
	while n != null:
		if n.has_method(&"get_player"):
			return n.call(&"get_player") as Node3D
		n = n.get_parent()
	return null


## Option on/off (GraphicsSettings motion_blur). Either way the blur restarts from 0 and
## the position measure is reset (what she walked while off never becomes a spike).
func set_active(on: bool) -> void:
	_active = on
	set_physics_process(on)
	set_process(false)
	_reset()


func is_active() -> bool:
	return _active


func set_target(n: Node3D) -> void:
	_target = n
	_has_last = false
	_speed = 0.0


func get_target() -> Node3D:
	return _target


func get_speed() -> float:
	return _speed


func get_intensity() -> float:
	return _intensity


func get_effect() -> CompositorEffect:
	return _effect


## One frame: measure the horizontal speed, aim at its intensity, move there smoothly.
func step(delta: float) -> void:
	if not _active or delta <= 0.0:
		return
	var normal: float = 0.0
	_speed = 0.0
	if _target != null and is_instance_valid(_target) and _target.is_inside_tree():
		var p: Vector3 = _target.global_position
		if _has_last:
			var dx: float = p.x - _last.x
			var dz: float = p.z - _last.z
			_speed = sqrt(dx * dx + dz * dz) / delta
		_last = p
		_has_last = true
		if _target is Player:
			normal = (_target as Player).move_speed
	else:
		_has_last = false
	var goal: float = target_intensity(_speed, normal, _params.motion_blur_intensity, _params.motion_blur_max)
	_intensity = smooth(_intensity, goal, delta, _params.motion_blur_change_per_second)
	if _effect != null:
		_effect.intensity = _intensity


func _reset() -> void:
	_has_last = false
	_speed = 0.0
	_intensity = 0.0
	if _effect != null:
		_effect.intensity = 0.0
