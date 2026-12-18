class_name ImpactFeedback
extends Node
## D-143: feedback when the heroine hits an enemy: camera shake (CameraFollow.shake, respects
## the camera_shake option) and a 2-3 frame hit-stop. The white flash lives in Unit (it starts
## inside take_damage). The hit-stop is presentation only: the hit enemy's AnimationPlayer
## freezes (speed_scale 0) and goes back to its old speed; Engine.time_scale, the tree, physics
## and the match clock are untouched. It runs in _process only, so a hand-stepped simulation
## (BalanceRunner: mode disabled) is never changed. No allocation per hit or per frame (D-002).
## Contract: tests/CONTRATO_impacto_d143.md.

var _camera: CameraFollow
var _left: int = 0
var _cooldown: int = 0
var _frozen: Unit
var _saved_speed: float = 1.0


## Adds the feedback under `parent`; `camera` receives the shakes.
static func attach(parent: Node, camera: CameraFollow) -> ImpactFeedback:
	var f: ImpactFeedback = ImpactFeedback.new()
	f.name = "ImpactFeedback"
	f._camera = camera
	parent.add_child(f)
	return f


## Listens to the hits of `unit` (call once per unit, when it is created).
func watch(unit: Unit) -> void:
	unit.damaged.connect(_on_damaged.bind(unit))


func is_hit_stop_active() -> bool:
	return _left > 0


func get_hit_stop_frames_left() -> int:
	return _left


func on_enemy_hit(unit: Unit, amount: float, by_player: bool) -> void:
	if not by_player or amount <= 0.0 or not can_process():
		return
	var p: ImpactParams = ImpactParams.get_params()
	if _camera != null:
		_camera.shake(p.shake_amplitude, p.shake_seconds, p.shake_frequency_hz)
	if _left > 0 or _cooldown > 0 or p.hit_stop_frames <= 0:
		return
	var model: UnitModel = unit.get_model() if unit != null else null
	if model == null or model.player == null:
		return
	_frozen = unit
	_saved_speed = model.player.speed_scale
	_left = mini(p.hit_stop_frames, maxi(p.hit_stop_max_frames, 0))
	_cooldown = p.hit_stop_cooldown_frames
	model.player.speed_scale = 0.0


func _on_damaged(amount: float, by_player: bool, unit: Unit) -> void:
	on_enemy_hit(unit, amount, by_player)


func _process(_delta: float) -> void:
	if _cooldown > 0:
		_cooldown -= 1
	if _left <= 0:
		return
	_left -= 1
	var model: UnitModel = _frozen.get_model() if is_instance_valid(_frozen) else null
	if model == null or model.player == null:
		_left = 0
		_frozen = null
		return
	if _left > 0:
		# A killing blow starts the death clip (speed 1) right after the hit: hold it too.
		model.player.speed_scale = 0.0
	else:
		model.player.speed_scale = _saved_speed
		_frozen = null
