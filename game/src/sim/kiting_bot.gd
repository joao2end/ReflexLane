class_name KitingBot
extends RefCounted
## D-029/D-055: honest Kiting bot (tests/CONTRATO_balanceamento.md). Plays only through
## the Player's public commands (command_move / command_attack) and public reads.
## Same strategy for any reaction: stutter step (fire when the attack is ready and an
## enemy is in range, then keep moving), keep away from chasers, stay in the arena and
## step out of the line of projectiles and telegraphs it saw.
## Reaction: it sees the enemies and projectiles as they were r ms ago (r drawn per
## command, normal around reaction_ms); its own position and attack timer are current.
## Accuracy: each command is lost with probability 1 - accuracy (tried again later).

const REACTION_JITTER: float = 0.2
const REACTION_MIN_FACTOR: float = 0.5
const REACTION_MAX_FACTOR: float = 1.5
const MAX_ENEMIES: int = 8
const MAX_PROJECTILES: int = 16
## Seconds between movement decisions (a human clicks about this often).
const MOVE_PERIOD: float = 0.1
## Seconds before an attack command that did not fire is tried again.
const ATTACK_RETRY: float = 0.1
## Candidate movement directions evaluated per decision.
const DIRECTIONS: int = 16
## How far ahead a move click lands (m).
const CLICK_DISTANCE: float = 2.0
## Seconds ahead the bot imagines when scoring a direction.
const HORIZON: float = 0.35
## Clearance (m) the bot wants from a chaser / from a shooter body.
const MELEE_DANGER: float = 2.4
const SHOOTER_DANGER: float = 3.0
## Clearance above this does not make a direction better (no running for nothing).
const CLEARANCE_CAP: float = 0.2
## The bot keeps within this radius of the arena center (m).
const ARENA_RADIUS: float = 10.0
const ARENA_WEIGHT: float = 2.0
## Projectile avoidance: own body radius, extra margin, look-ahead (s), penalty.
const BODY_RADIUS: float = 0.4
const DODGE_MARGIN: float = 0.3
const DODGE_SECONDS: float = 1.2
const DODGE_PENALTY: float = 10.0
## Telegraph: penalty for moving along the shooter-player line while it winds up.
const TELEGRAPH_WEIGHT: float = 1.0
## Preference for keeping the current direction (avoids jitter between moves).
const KEEP_DIRECTION_BONUS: float = 0.02
## Moving must look at least this much better than standing still.
const MOVE_THRESHOLD: float = 0.05
## Attack only enemies this much inside the attack range (as seen).
const RANGE_MARGIN: float = 0.15
## Do not stop to fire when a seen projectile reaches the bot within this (s).
const DODGE_BEFORE_FIRE: float = 0.35
## Shooters out of range are approached only when no chaser is closer than this
## beyond the attack range (m).
const APPROACH_SAFE_EXTRA: float = 1.5
## Seen speed estimate window (frames) and the displacement that means a new object.
const SPEED_WINDOW: int = 6
const FLAG_RANGED: int = 1
const FLAG_WINDING: int = 2

var reaction_ms: float = 0.0
var accuracy: float = 1.0
var seed: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _mode: Node
var _player: Player
var _run: KitingRun
## The mode's own lists (mutated in place by the mode, never reassigned).
var _enemies: Array[Unit] = []
var _shots: Array[KitingProjectile] = []
var _tps: float = 60.0
var _hist: int = 2
var _frame: int = -1
var _lag: int = 0
var _time: float = 0.0
# History ring: per frame, enemies and projectiles as they were.
var _e_count: PackedInt32Array = PackedInt32Array()
var _e_pos: PackedVector3Array = PackedVector3Array()
var _e_flags: PackedInt32Array = PackedInt32Array()
var _e_ref: Array[Object] = []
var _p_count: PackedInt32Array = PackedInt32Array()
var _p_pos: PackedVector3Array = PackedVector3Array()
var _p_radius: PackedFloat32Array = PackedFloat32Array()
var _p_ref: Array[Object] = []
# Own state.
var _prev_shots: int = 0
var _last_fire: float = -INF
var _last_attack_cmd: float = -INF
var _next_move: float = 0.0
var _dir: Vector3 = Vector3.ZERO
var _restarts: int = 0
# Scratch (reused, no allocation per step).
var _view_vel: PackedVector3Array = PackedVector3Array()
var _view_speed: PackedFloat32Array = PackedFloat32Array()
var _dirs: PackedVector3Array = PackedVector3Array()


func _init(reaction_ms: float, accuracy: float, seed: int) -> void:
	self.reaction_ms = maxf(reaction_ms, 0.0)
	self.accuracy = clampf(accuracy, 0.0, 1.0)
	self.seed = seed
	_rng.seed = seed
	_dirs.resize(DIRECTIONS)
	for i: int in DIRECTIONS:
		var a: float = TAU * float(i) / float(DIRECTIONS)
		_dirs[i] = Vector3(cos(a), 0.0, sin(a))
	_view_vel.resize(MAX_PROJECTILES)
	_view_speed.resize(MAX_ENEMIES)


## Binds the bot to a Kiting mode (its player, enemies and projectiles).
func attach(mode: Node) -> void:
	_mode = mode
	_player = mode.call(&"get_player") as Player
	_run = mode.call(&"get_run") as KitingRun
	_enemies = mode.call(&"get_enemies")
	_shots = mode.call(&"get_projectiles")
	_tps = float(Engine.physics_ticks_per_second)
	_hist = int(ceil(reaction_ms * REACTION_MAX_FACTOR / 1000.0 * _tps)) + SPEED_WINDOW + 2
	_e_count.resize(_hist)
	_e_pos.resize(_hist * MAX_ENEMIES)
	_e_flags.resize(_hist * MAX_ENEMIES)
	_e_ref.resize(_hist * MAX_ENEMIES)
	_p_count.resize(_hist)
	_p_pos.resize(_hist * MAX_PROJECTILES)
	_p_radius.resize(_hist * MAX_PROJECTILES)
	_p_ref.resize(_hist * MAX_PROJECTILES)
	_prev_shots = _player.get_fx().active_shots()
	_restarts = _run.phase_restarts
	_draw_reaction()


func step(delta: float) -> void:
	if _player == null or not _run.is_running():
		return
	_time += delta
	_record()
	_track_self()
	var view: int = maxi(_frame - _lag, maxi(0, _frame - _hist + 1))
	var vs: int = view % _hist
	var pos: Vector3 = _player.global_position
	var fired_now: bool = _time - _last_fire < delta * 0.5
	var ready: bool = _time - _last_fire >= _player.attack_cooldown
	var estimated: bool = false
	if ready and _time - _last_attack_cmd >= ATTACK_RETRY:
		var target: Object = _target_in_range(vs, pos)
		if target != null:
			_estimate(view)
			estimated = true
			if _threat_time(vs, pos) > DODGE_BEFORE_FIRE:
				_last_attack_cmd = _time
				if _send():
					_player.command_attack(target as Unit)
				return
	if fired_now or _time >= _next_move:
		_next_move = _time + MOVE_PERIOD
		if not estimated:
			_estimate(view)
		_decide_move(vs, pos, ready)


# --- perception ------------------------------------------------------------------

func _record() -> void:
	_frame += 1
	var s: int = _frame % _hist
	var n: int = mini(_enemies.size(), MAX_ENEMIES)
	_e_count[s] = n
	for i: int in n:
		var e: Unit = _enemies[i]
		var k: int = s * MAX_ENEMIES + i
		_e_pos[k] = e.global_position
		_e_ref[k] = e
		var f: int = 0
		var ke: KitingEnemy = e as KitingEnemy
		if ke != null:
			if ke.enemy_type == KitingRun.ENEMY_RANGED:
				f |= FLAG_RANGED
			if ke.is_winding_up():
				f |= FLAG_WINDING
		_e_flags[k] = f
	var m: int = mini(_shots.size(), MAX_PROJECTILES)
	_p_count[s] = m
	for i: int in m:
		var pr: KitingProjectile = _shots[i]
		var k: int = s * MAX_PROJECTILES + i
		_p_pos[k] = pr.global_position
		_p_radius[k] = pr.hit_radius
		_p_ref[k] = pr


## Own attack timer (a new shot in flight = the attack went off) and phase restarts.
func _track_self() -> void:
	var shots: int = _player.get_fx().active_shots()
	if shots > _prev_shots:
		_last_fire = _time
	_prev_shots = shots
	if _run.phase_restarts != _restarts:
		_restarts = _run.phase_restarts
		_last_fire = -INF
		_dir = Vector3.ZERO


## Seen velocity of each projectile and seen speed of each enemy in frame `view`.
func _estimate(view: int) -> void:
	var vs: int = view % _hist
	var prev: int = view - 1
	var oldest: int = maxi(0, _frame - _hist + 1)
	for i: int in _p_count[vs]:
		_view_vel[i] = Vector3.ZERO
		if prev < oldest:
			continue
		var ps: int = prev % _hist
		var ref: Object = _p_ref[vs * MAX_PROJECTILES + i]
		for j: int in _p_count[ps]:
			if _p_ref[ps * MAX_PROJECTILES + j] == ref:
				var d: Vector3 = _p_pos[vs * MAX_PROJECTILES + i] - _p_pos[ps * MAX_PROJECTILES + j]
				d.y = 0.0
				# A pooled projectile launched again jumps: not a velocity.
				if d.length() < 1.0:
					_view_vel[i] = d * _tps
				break
	var back: int = maxi(view - SPEED_WINDOW, oldest)
	var bs: int = back % _hist
	for i: int in _e_count[vs]:
		_view_speed[i] = 0.0
		if back >= view:
			continue
		var ref: Object = _e_ref[vs * MAX_ENEMIES + i]
		for j: int in _e_count[bs]:
			if _e_ref[bs * MAX_ENEMIES + j] == ref:
				var d: Vector3 = _e_pos[vs * MAX_ENEMIES + i] - _e_pos[bs * MAX_ENEMIES + j]
				d.y = 0.0
				_view_speed[i] = d.length() * _tps / float(view - back)
				break


## Seconds until the first seen projectile reaches the bot standing still (INF if none).
func _threat_time(vs: int, pos: Vector3) -> float:
	var best: float = INF
	for i: int in _p_count[vs]:
		var v: Vector3 = _view_vel[i]
		if v.length_squared() < 0.0001:
			continue
		var t: float = _closest_time(_p_pos[vs * MAX_PROJECTILES + i] - pos, v, DODGE_SECONDS)
		var w: Vector3 = _p_pos[vs * MAX_PROJECTILES + i] - pos + v * t
		w.y = 0.0
		if w.length() < _p_radius[vs * MAX_PROJECTILES + i] + BODY_RADIUS + DODGE_MARGIN:
			best = minf(best, t)
	return best


## Nearest seen enemy inside the attack range, or null.
func _target_in_range(vs: int, pos: Vector3) -> Object:
	var best: Object = null
	var best_d: float = _player.attack_range - RANGE_MARGIN
	for i: int in _e_count[vs]:
		var k: int = vs * MAX_ENEMIES + i
		var ref: Object = _e_ref[k]
		# Only an enemy still on the field can be clicked.
		if not is_instance_valid(ref) or not (ref as Node).is_inside_tree():
			continue
		var d: float = _ground(_e_pos[k] - pos)
		if d <= best_d:
			best_d = d
			best = ref
	return best


# --- movement --------------------------------------------------------------------

func _decide_move(vs: int, pos: Vector3, ready: bool) -> void:
	var n: int = _e_count[vs]
	if n == 0:
		if _ground(pos) > ARENA_RADIUS * 0.5:
			_move(pos, -pos.normalized())
		return
	# Approach a shooter (or anything, when no chaser is near) to get it in range.
	if ready:
		var target: int = _approach_target(vs, pos)
		if target >= 0:
			var tp: Vector3 = _e_pos[vs * MAX_ENEMIES + target]
			var to: Vector3 = tp - pos
			to.y = 0.0
			if _score(vs, pos, to.normalized()) > 0.0:
				_move(pos, to.normalized())
				return
	var best_dir: Vector3 = Vector3.ZERO
	var best_score: float = -INF
	for d: Vector3 in _dirs:
		var s: float = _score(vs, pos, d) + KEEP_DIRECTION_BONUS * d.dot(_dir)
		if s > best_score:
			best_score = s
			best_dir = d
	if best_score <= _score(vs, pos, Vector3.ZERO) + MOVE_THRESHOLD:
		if _dir != Vector3.ZERO and _send():
			_player.stop()
			_dir = Vector3.ZERO
		return
	_move(pos, best_dir)


## Index of the seen enemy to walk toward, or -1: the nearest when it is a shooter
## or when no chaser is within attack range + APPROACH_SAFE_EXTRA.
func _approach_target(vs: int, pos: Vector3) -> int:
	var nearest: int = -1
	var nearest_d: float = INF
	var chaser_d: float = INF
	for i: int in _e_count[vs]:
		var k: int = vs * MAX_ENEMIES + i
		var d: float = _ground(_e_pos[k] - pos)
		if d < nearest_d:
			nearest_d = d
			nearest = i
		if _e_flags[k] & FLAG_RANGED == 0:
			chaser_d = minf(chaser_d, d)
	if nearest < 0 or nearest_d <= _player.attack_range - RANGE_MARGIN:
		return -1
	if chaser_d < _player.attack_range + APPROACH_SAFE_EXTRA:
		return -1
	return nearest


## How good moving along `d` (zero = standing) looks, from what the bot sees.
func _score(vs: int, pos: Vector3, d: Vector3) -> float:
	var speed: float = _player.current_move_speed()
	var q: Vector3 = pos + d * speed * HORIZON
	var clearance: float = CLEARANCE_CAP
	var penalty: float = 0.0
	for i: int in _e_count[vs]:
		var k: int = vs * MAX_ENEMIES + i
		var pe: Vector3 = _e_pos[k]
		var to: Vector3 = q - pe
		to.y = 0.0
		var dist: float = to.length()
		var reach: float = minf(_view_speed[i] * HORIZON, maxf(dist - 0.01, 0.0))
		var after: float = dist - reach
		var ranged: bool = _e_flags[k] & FLAG_RANGED != 0
		clearance = minf(clearance, after - (SHOOTER_DANGER if ranged else MELEE_DANGER))
		if ranged and _e_flags[k] & FLAG_WINDING != 0 and d != Vector3.ZERO:
			var line: Vector3 = pos - pe
			line.y = 0.0
			if line.length_squared() > 0.0001:
				penalty += TELEGRAPH_WEIGHT * absf(d.dot(line.normalized()))
	var out: float = _ground(q) - ARENA_RADIUS
	if out > 0.0:
		penalty += ARENA_WEIGHT * out
	for i: int in _p_count[vs]:
		var v: Vector3 = _view_vel[i]
		if v.length_squared() < 0.0001:
			continue
		var w: Vector3 = _p_pos[vs * MAX_PROJECTILES + i] - pos
		var g: Vector3 = v - d * speed
		var t: float = _closest_time(w, g, DODGE_SECONDS)
		var miss: Vector3 = w + g * t
		miss.y = 0.0
		var need: float = _p_radius[vs * MAX_PROJECTILES + i] + BODY_RADIUS + DODGE_MARGIN
		var m: float = miss.length()
		if m < need:
			penalty += DODGE_PENALTY + (need - m) * DODGE_PENALTY
	return clearance - penalty


func _move(pos: Vector3, d: Vector3) -> void:
	_dir = d
	if _send():
		_player.command_move(pos + d * CLICK_DISTANCE)


# --- helpers ---------------------------------------------------------------------

## A command attempt: draws the next reaction and whether the click went through.
func _send() -> bool:
	_draw_reaction()
	return _rng.randf() < accuracy


func _draw_reaction() -> void:
	var r: float = 0.0
	if reaction_ms > 0.0:
		r = clampf(_rng.randfn(reaction_ms, REACTION_JITTER * reaction_ms),
				REACTION_MIN_FACTOR * reaction_ms, REACTION_MAX_FACTOR * reaction_ms)
	_lag = roundi(r / 1000.0 * _tps)


## Time in [0, limit] when w + g t is closest to zero (ground plane).
static func _closest_time(w: Vector3, g: Vector3, limit: float) -> float:
	var gg: float = g.x * g.x + g.z * g.z
	if gg < 0.000001:
		return 0.0
	return clampf(-(w.x * g.x + w.z * g.z) / gg, 0.0, limit)


static func _ground(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
