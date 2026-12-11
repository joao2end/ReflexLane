class_name KitingEnemy
extends Unit
## Kiting chaser (enemy_type "melee"). Walks to the player and, in melee range, winds
## up an attack; the hit lands only if the player is still close at the end of
## the windup (so good kiting dodges it). Stats from EloParams.
## Base of the shooter too (KitingShooter, enemy_type "ranged", D-030).

const BODY_RADIUS: float = 0.45
## Height of the Imp model (imp.manifest.json), used to place the health bar.
const BODY_HEIGHT: float = 1.7
const ATTACK_RANGE: float = 1.6
const ATTACK_WINDUP: float = 0.25
## The windup still lands if the player is within ATTACK_RANGE * this.
const WINDUP_LEASH: float = 1.25
## Float tolerance when deciding "in range" after walking up to ATTACK_RANGE.
const RANGE_EPSILON: float = 0.01
## Where the "hit" event sits in the attack clip (art/blender/assets/imp.py): the
## clip is sped up so the swing lands when the windup ends.
const ATTACK_HIT_FRACTION: float = 0.45
const MODEL: PackedScene = preload("res://assets/models/imp.glb")

## KitingRun.ENEMY_MELEE or KitingRun.ENEMY_RANGED.
var enemy_type: String = KitingRun.ENEMY_MELEE
var move_speed: float = 0.0
var attack_damage: float = 0.0
var attack_cooldown: float = 1.0
var active: bool = true
## Test/drill setup (kiting key enemies_passive): never moves nor attacks.
var passive: bool = false

var _player: Player
var _cooldown_left: float = 0.0
var _windup_left: float = -1.0


func configure(p: EloParams, player: Player) -> void:
	max_hp = p.enemy_max_hp
	move_speed = p.enemy_move_speed
	attack_damage = p.enemy_attack_damage
	attack_cooldown = p.enemy_attack_cooldown
	_player = player


func body_radius() -> float:
	return BODY_RADIUS


func _body_height() -> float:
	return BODY_HEIGHT


func _build_visuals() -> void:
	_attach_model(MODEL, Palette.TIME_INIMIGO)


func is_winding_up() -> bool:
	return _windup_left >= 0.0


## Interrupts a windup when crowd controlled (stunned units do not attack).
func stun(seconds: float) -> void:
	super.stun(seconds)
	_cancel_windup()


func knock_back(dest: Vector3, seconds: float, stun_seconds: float) -> void:
	super.knock_back(dest, seconds, stun_seconds)
	_cancel_windup()


func _cancel_windup() -> void:
	_windup_left = -1.0


## Phase restart (D-037): back to full hp, no attack under way, active again.
func reset_state() -> void:
	super.reset_state()
	_cooldown_left = 0.0
	_cancel_windup()
	active = true


func _unit_physics(delta: float) -> void:
	if not active or passive or _dead or _player == null:
		return
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	var to: Vector3 = _player.global_position - global_position
	to.y = 0.0
	var dist: float = to.length()
	if _windup_left >= 0.0:
		_windup_left -= delta
		if _windup_left <= 0.0:
			_windup_left = -1.0
			_cooldown_left = attack_cooldown
			if dist <= ATTACK_RANGE * WINDUP_LEASH:
				_player.take_hit(attack_damage, str(name))
		return
	if dist > ATTACK_RANGE + RANGE_EPSILON:
		var step: float = minf(move_speed * delta, dist - ATTACK_RANGE)
		global_position += to * (step / dist)
	else:
		_model.face(to)
		if _cooldown_left <= 0.0 and not _player.is_stealthed():
			_windup_left = ATTACK_WINDUP
			_model.play_attack(ATTACK_WINDUP / ATTACK_HIT_FRACTION)
