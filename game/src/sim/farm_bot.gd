class_name FarmBot
extends RefCounted
## D-029/D-055: honest last-hit bot for the Farm (tests/CONTRATO_balanceamento.md).
## Plays only through the Player's public commands and reads. It only takes last
## hits: it attacks a minion when, as it sees it, the minion's hp fits in one attack
## of the player; otherwise it stands in attack range of the front of the wave.
## Reaction: it sees the minions (hp, position) as they were r ms ago (r drawn per
## command, normal around reaction_ms); its own position and attack timer are current.
## Accuracy: each command is lost with probability 1 - accuracy (tried again later).

const REACTION_JITTER: float = 0.2
const REACTION_MIN_FACTOR: float = 0.5
const REACTION_MAX_FACTOR: float = 1.5
const MAX_MINIONS: int = 24
## Seconds between positioning decisions.
const MOVE_PERIOD: float = 0.25
## Seconds before a last-hit command that did not fire is tried again.
const ATTACK_RETRY: float = 0.1
## Where it stands: this far inside its attack range from the front minion (m).
const STAND_INSIDE_RANGE: float = 1.0
## Re-position only when this far from the chosen spot (m).
const STAND_TOLERANCE: float = 0.5

var reaction_ms: float = 0.0
var accuracy: float = 1.0
var seed: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _mode: Node
var _player: Player
## The mode's own minion list (mutated in place, never reassigned).
var _minions: Array[Unit] = []
var _tps: float = 60.0
var _hist: int = 2
var _frame: int = -1
var _lag: int = 0
var _time: float = 0.0
var _m_count: PackedInt32Array = PackedInt32Array()
var _m_pos: PackedVector3Array = PackedVector3Array()
var _m_hp: PackedFloat32Array = PackedFloat32Array()
var _m_ref: Array[Object] = []
var _prev_shots: int = 0
var _last_fire: float = -INF
var _last_attack_cmd: float = -INF
var _next_move: float = 0.0


func _init(reaction_ms: float, accuracy: float, seed: int) -> void:
	self.reaction_ms = maxf(reaction_ms, 0.0)
	self.accuracy = clampf(accuracy, 0.0, 1.0)
	self.seed = seed
	_rng.seed = seed


## Binds the bot to a Farm mode (its player and minions).
func attach(mode: Node) -> void:
	_mode = mode
	_player = mode.call(&"get_player") as Player
	_minions = mode.call(&"get_minions")
	_tps = float(Engine.physics_ticks_per_second)
	_hist = int(ceil(reaction_ms * REACTION_MAX_FACTOR / 1000.0 * _tps)) + 2
	_m_count.resize(_hist)
	_m_pos.resize(_hist * MAX_MINIONS)
	_m_hp.resize(_hist * MAX_MINIONS)
	_m_ref.resize(_hist * MAX_MINIONS)
	_prev_shots = _player.get_fx().active_shots()
	_draw_reaction()


func step(delta: float) -> void:
	if _player == null:
		return
	_time += delta
	_record()
	var shots: int = _player.get_fx().active_shots()
	if shots > _prev_shots:
		_last_fire = _time
	_prev_shots = shots
	var view: int = maxi(_frame - _lag, maxi(0, _frame - _hist + 1))
	var vs: int = view % _hist
	var n: int = _m_count[vs]
	if n == 0:
		return
	var ready: bool = _time - _last_fire >= _player.attack_cooldown
	if ready and _time - _last_attack_cmd >= ATTACK_RETRY:
		var dmg: float = _player.attack_damage()
		var target: Object = null
		var low: float = INF
		for i: int in n:
			var k: int = vs * MAX_MINIONS + i
			var hp: float = _m_hp[k]
			if hp > 0.0 and hp <= dmg and hp < low:
				low = hp
				target = _m_ref[k]
		if target != null and is_instance_valid(target) and (target as Node).is_inside_tree():
			_last_attack_cmd = _time
			if _send():
				_player.command_attack(target as Unit)
			return
	if _time >= _next_move and _time - _last_attack_cmd >= ATTACK_RETRY:
		_next_move = _time + MOVE_PERIOD
		_position(vs, n)


func _record() -> void:
	_frame += 1
	var s: int = _frame % _hist
	var n: int = mini(_minions.size(), MAX_MINIONS)
	_m_count[s] = n
	for i: int in n:
		var m: Unit = _minions[i]
		var k: int = s * MAX_MINIONS + i
		_m_pos[k] = m.global_position
		_m_hp[k] = m.hp
		_m_ref[k] = m


## Stands in attack range of the seen front minion (the one nearest to the player side).
func _position(vs: int, n: int) -> void:
	var pos: Vector3 = _player.global_position
	var front: Vector3 = _m_pos[vs * MAX_MINIONS]
	var best: float = _ground(front - pos)
	for i: int in range(1, n):
		var p: Vector3 = _m_pos[vs * MAX_MINIONS + i]
		var d: float = _ground(p - pos)
		if d < best:
			best = d
			front = p
	var reach: float = _player.attack_range - STAND_INSIDE_RANGE
	if best <= reach and best >= reach - STAND_TOLERANCE * 2.0:
		return
	var away: Vector3 = pos - front
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = Vector3.LEFT
	var spot: Vector3 = front + away.normalized() * reach
	if _send():
		_player.command_move(spot)


func _send() -> bool:
	_draw_reaction()
	return _rng.randf() < accuracy


func _draw_reaction() -> void:
	var r: float = 0.0
	if reaction_ms > 0.0:
		r = clampf(_rng.randfn(reaction_ms, REACTION_JITTER * reaction_ms),
				REACTION_MIN_FACTOR * reaction_ms, REACTION_MAX_FACTOR * reaction_ms)
	_lag = roundi(r / 1000.0 * _tps)


static func _ground(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
