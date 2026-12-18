class_name ImpactFeedback
extends Node
## D-143: feedback when the heroine hits an enemy: a 2-3 frame hit-stop (no camera shake
## since D-148). D-148: when the heroine TAKES damage (Player.hit_taken), a camera shake
## (CameraFollow.shake, respects the camera_shake option) and a red edge vignette
## (DamageVignette, not tied to the option), both growing with the damage up to a cap.
## The white flash lives in Unit (it starts inside take_damage). The hit-stop is presentation only: the hit enemy's AnimationPlayer
## freezes (speed_scale 0) and goes back to its old speed; Engine.time_scale, the tree, physics
## and the match clock are untouched. It runs in _process only, so a hand-stepped simulation
## (BalanceRunner: mode disabled) is never changed. No allocation per hit or per frame (D-002).
## Contracts: tests/CONTRATO_impacto_d143.md, tests/CONTRATO_dano_d148.md.

var _camera: CameraFollow
var _vignette: DamageVignette
var _player: Player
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
	f._vignette = DamageVignette.attach(parent)
	return f


## D-148: the red edge vignette shown when the heroine takes damage.
func get_vignette() -> DamageVignette:
	return _vignette


## D-148: listens to the damage the heroine takes (call once).
func watch_player(player: Player) -> void:
	_player = player
	player.hit_taken.connect(_on_player_hit)


## D-148: shake + vignette for `amount` of damage on the heroine. Strength grows with the
## damage (fraction of her max hp) up to the cap; hits in a row never add up, and a hit weaker
## than what is still shaking does not restart the shake (damage in ticks, like the goo, keeps
## a light shake and only re-lights the vignette).
func on_player_hit(amount: float) -> void:
	if amount <= 0.0 or not can_process():
		return
	var p: ImpactParams = ImpactParams.get_params()
	var full: float = p.damage_full_fraction * (_player.max_hp if _player != null else 0.0)
	var t: float = clampf(amount / full, 0.0, 1.0) if full > 0.0 else 1.0
	if _camera != null:
		var amp: float = lerpf(p.shake_amplitude, maxf(p.shake_amplitude_max, p.shake_amplitude), t)
		if amp > _camera.get_shake_amplitude():
			_camera.shake(amp, p.shake_seconds, p.shake_frequency_hz)
	if _vignette != null:
		var peak: float = minf(lerpf(p.vignette_alpha_min, p.vignette_alpha_max, t), p.vignette_alpha_max)
		_vignette.flash(peak, p.vignette_seconds, p.vignette_color)


func _on_player_hit(amount: float, _kind: String) -> void:
	on_player_hit(amount)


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
