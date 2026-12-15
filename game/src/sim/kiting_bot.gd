class_name KitingBot
extends RefCounted
## D-029/D-055: honest Kiting bot (tests/CONTRATO_balanceamento.md). Plays only through
## the Player's public commands (command_move / command_attack) and public reads.
## Same strategy for any reaction: stutter step (fire when the attack is ready and an
## enemy is in range, then keep moving), keep away from chasers, stay on the walkable ground and
## step out of the line of projectiles and telegraphs it saw.
## Reaction: it sees the enemies and projectiles as they were r ms ago (r drawn per
## command, normal around reaction_ms); its own position and attack timer are current.
## Accuracy: each command is lost with probability 1 - accuracy (tried again later).
## D-105: it also sees the goos in flight (landing point, puddle radius, time left: the mark on
## the ground) and the puddles, keeps out of both, and treats the Gosmento and the Atordoador
## as ranged enemies (their telegraph line, their stunning bolts are projectiles it dodges).

const REACTION_JITTER: float = 0.2
const REACTION_MIN_FACTOR: float = 0.5
const REACTION_MAX_FACTOR: float = 1.5
const MAX_ENEMIES: int = 8
const MAX_PROJECTILES: int = 16
## D-105: goos in flight and puddles it keeps track of.
const MAX_GOO: int = 8
const MAX_PUDDLES: int = 12
## Extra room (m) it keeps from a landing zone or a puddle, and the cost of being in one.
const GOO_MARGIN: float = 0.35
const GOO_PENALTY: float = 6.0
## Seconds between movement decisions (a human clicks about this often).
const MOVE_PERIOD: float = 0.2
## Seconds before an attack command that did not fire is tried again.
const ATTACK_RETRY: float = 0.1
## Candidate movement directions evaluated per decision.
const DIRECTIONS: int = 12
## How far ahead a move click lands (m).
const CLICK_DISTANCE: float = 2.0
## Seconds ahead the bot imagines when scoring a direction.
const HORIZON: float = 0.35
## Clearance (m) the bot wants from a chaser / from a shooter body.
const MELEE_DANGER: float = 2.4
const SHOOTER_DANGER: float = 3.0
## Room the bot keeps from a shooter body when planning its run (point-blank shots).
const SHOOTER_ESCAPE_DANGER: float = 1.8
## Clearance above this does not make a direction better (no running for nothing).
const CLEARANCE_CAP: float = 0.2
## Second look further ahead (s) against chasers, so the bot does not get cornered.
const LONG_STEP: float = 0.45
const LONG_STEPS: int = 4
const LONG_CAP: float = 1.5
const LONG_WEIGHT: float = 0.7
## D-115 (open world, no arena circle): the ground the bot reads is the mode's TerrainMap
## (is_walkable); a move is marched in MARCH_STEPS and stops at the last walkable point, and
## the run it would lose against a wall costs WALL_WEIGHT per meter.
const MARCH_STEPS: int = 3
const WALL_WEIGHT: float = 2.0
## The bot fights where the fight starts: it keeps within FIGHT_RADIUS (m) of where it stood
## when it first saw the enemies of a phase (circling, not running off across the world);
## leaving that circle costs WALL_WEIGHT per meter like a wall.
const FIGHT_RADIUS: float = 12.0
## Projectile avoidance: own body radius, extra margin, look-ahead (s), penalty.
const BODY_RADIUS: float = 0.4
const DODGE_MARGIN: float = 0.3
const DODGE_SECONDS: float = 1.2
## Points along the bot's own path checked against projectile lines (every step s).
const DODGE_SAMPLES: int = 4
const DODGE_SAMPLE_STEP: float = 0.15
const DODGE_PENALTY: float = 10.0
## Telegraph: penalty for standing or moving along the shooter-player line while it winds up.
const TELEGRAPH_WEIGHT: float = 1.0
## Preference for keeping the current direction (avoids jitter between moves).
const KEEP_DIRECTION_BONUS: float = 0.02
## Moving must look at least this much better than standing still.
const MOVE_THRESHOLD: float = 0.05
## Attack only enemies this much inside the attack range (as seen).
const RANGE_MARGIN: float = 0.15
## Do not stop to fire when a seen projectile reaches the bot within this (s).
const DODGE_BEFORE_FIRE: float = 0.35
## Frames over which the seen speed of an enemy is measured.
const SPEED_WINDOW: int = 6
## A seen speed above this (m/s) means the enemy was placed again, not that it walked.
const MAX_SEEN_SPEED: float = 10.0
const FLAG_RANGED: int = 1
const FLAG_WINDING: int = 2

var reaction_ms: float = 0.0
var accuracy: float = 1.0
var seed: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _mode: Node
## D-115: the walkable ground of the match (null: everything is walkable).
var _map: TerrainMap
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
## D-105 history: goo landing zones (point, radius, time left as seen) and puddles.
var _goo: Array[KitingGoo] = []
var _puddles: Array[KitingPuddle] = []
var _g_count: PackedInt32Array = PackedInt32Array()
var _g_pos: PackedVector2Array = PackedVector2Array()
var _g_r: PackedFloat32Array = PackedFloat32Array()
var _g_left: PackedFloat32Array = PackedFloat32Array()
var _d_count: PackedInt32Array = PackedInt32Array()
var _d_pos: PackedVector2Array = PackedVector2Array()
var _d_r: PackedFloat32Array = PackedFloat32Array()
# Own state.
var _prev_shots: int = 0
var _last_fire: float = -INF
var _last_attack_cmd: float = -INF
var _next_move: float = 0.0
var _dir: Vector3 = Vector3.ZERO
## Where the current fight started (set when enemies show up, cleared when none are seen).
var _anchor: Vector2 = Vector2.ZERO
var _anchored: bool = false
var _restarts: int = 0
var _last_threats: int = 0
# Scratch (reused, no allocation per step).
var _view_vel: PackedVector3Array = PackedVector3Array()
## Seen flight direction of each projectile (toward the bot when just fired).
var _view_dir: PackedVector3Array = PackedVector3Array()
var _view_speed: PackedFloat32Array = PackedFloat32Array()
var _dirs: PackedVector2Array = PackedVector2Array()
var _sim_e: PackedVector2Array = PackedVector2Array()
# Per decision: what the bot sees, flattened to the ground plane.
var _c_me: Vector2 = Vector2.ZERO
var _c_speed_me: float = 0.0
var _c_n: int = 0
var _c_m: int = 0
var _c_pos: PackedVector2Array = PackedVector2Array()
var _c_ranged: PackedByteArray = PackedByteArray()
var _c_winding: PackedByteArray = PackedByteArray()
var _c_ppos: PackedVector2Array = PackedVector2Array()
var _c_pdir: PackedVector2Array = PackedVector2Array()
var _c_pneed: PackedFloat32Array = PackedFloat32Array()
var _c_g: int = 0
var _c_gpos: PackedVector2Array = PackedVector2Array()
var _c_gneed: PackedFloat32Array = PackedFloat32Array()


func _init(reaction_ms: float, accuracy: float, seed: int) -> void:
	self.reaction_ms = maxf(reaction_ms, 0.0)
	self.accuracy = clampf(accuracy, 0.0, 1.0)
	self.seed = seed
	_rng.seed = seed
	_dirs.resize(DIRECTIONS)
	for i: int in DIRECTIONS:
		var a: float = TAU * float(i) / float(DIRECTIONS)
		_dirs[i] = Vector2(cos(a), sin(a))
	_view_vel.resize(MAX_PROJECTILES)
	_view_dir.resize(MAX_PROJECTILES)
	_view_speed.resize(MAX_ENEMIES)
	_sim_e.resize(MAX_ENEMIES)
	_c_pos.resize(MAX_ENEMIES)
	_c_ranged.resize(MAX_ENEMIES)
	_c_winding.resize(MAX_ENEMIES)
	_c_ppos.resize(MAX_PROJECTILES)
	_c_pdir.resize(MAX_PROJECTILES)
	_c_pneed.resize(MAX_PROJECTILES)
	_c_gpos.resize(MAX_GOO + MAX_PUDDLES)
	_c_gneed.resize(MAX_GOO + MAX_PUDDLES)


## Binds the bot to a Kiting mode (its player, enemies and projectiles).
func attach(mode: Node) -> void:
	_mode = mode
	if mode.has_method(&"get_terrain_map"):
		_map = mode.call(&"get_terrain_map") as TerrainMap
	_player = mode.call(&"get_player") as Player
	_run = mode.call(&"get_run") as KitingRun
	_enemies = mode.call(&"get_enemies")
	_shots = mode.call(&"get_projectiles")
	if mode.has_method(&"get_goo_throws"):
		_goo = mode.call(&"get_goo_throws")
		_puddles = mode.call(&"get_puddles")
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
	_g_count.resize(_hist)
	_g_pos.resize(_hist * MAX_GOO)
	_g_r.resize(_hist * MAX_GOO)
	_g_left.resize(_hist * MAX_GOO)
	_d_count.resize(_hist)
	_d_pos.resize(_hist * MAX_PUDDLES)
	_d_r.resize(_hist * MAX_PUDDLES)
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
	# A new threat seen (a telegraph starts, a projectile appears) is an event the bot
	# reacts to at once; otherwise it re-decides every MOVE_PERIOD.
	var threats: int = _threat_signature(vs)
	var new_threat: bool = threats > _last_threats
	_last_threats = threats
	if fired_now or new_threat or _time >= _next_move:
		_next_move = _time + MOVE_PERIOD
		if not estimated:
			_estimate(view)
		_decide_move(vs, pos, ready)


# --- perception ------------------------------------------------------------------

## Seen telegraphs + projectiles + goos in frame slot `vs` (grows when a new threat shows up).
func _threat_signature(vs: int) -> int:
	var n: int = _p_count[vs] + _g_count[vs]
	for i: int in _e_count[vs]:
		if (_e_flags[vs * MAX_ENEMIES + i] & FLAG_WINDING) != 0:
			n += 1
	return n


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
			# Shooter, Gosmento and Atordoador all attack from range with a telegraph.
			if ke.enemy_type != KitingRun.ENEMY_MELEE:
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
	var g: int = mini(_goo.size(), MAX_GOO)
	_g_count[s] = g
	for i: int in g:
		var t: KitingGoo = _goo[i]
		var at: Vector3 = t.get_landing_point()
		var k: int = s * MAX_GOO + i
		_g_pos[k] = Vector2(at.x, at.z)
		_g_r[k] = t.radius
		_g_left[k] = t.get_time_left()
	var d: int = mini(_puddles.size(), MAX_PUDDLES)
	_d_count[s] = d
	for i: int in d:
		var pd: KitingPuddle = _puddles[i]
		var k: int = s * MAX_PUDDLES + i
		_d_pos[k] = Vector2(pd.global_position.x, pd.global_position.z)
		_d_r[k] = pd.radius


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
	var me: Vector3 = _player.global_position
	var prev: int = view - 1
	var oldest: int = maxi(0, _frame - _hist + 1)
	for i: int in _p_count[vs]:
		_view_vel[i] = Vector3.ZERO
		# Just fired (no earlier sighting): it comes at the bot.
		var at: Vector3 = me - _p_pos[vs * MAX_PROJECTILES + i]
		at.y = 0.0
		_view_dir[i] = at.normalized() if at.length_squared() > 0.0001 else Vector3.FORWARD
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
					if d.length_squared() > 0.000001:
						_view_dir[i] = d.normalized()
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
				var v: float = d.length() * _tps / float(view - back)
				# A jump (the enemy was placed again by a restart) is not a speed.
				_view_speed[i] = v if v < MAX_SEEN_SPEED else 0.0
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
	# D-105: a goo landing on it, or a puddle under it.
	var me: Vector2 = Vector2(pos.x, pos.z)
	for i: int in _g_count[vs]:
		var k: int = vs * MAX_GOO + i
		if me.distance_to(_g_pos[k]) < _g_r[k] + BODY_RADIUS + GOO_MARGIN:
			best = minf(best, _g_left[k])
	for i: int in _d_count[vs]:
		var k: int = vs * MAX_PUDDLES + i
		if me.distance_to(_d_pos[k]) < _d_r[k] + BODY_RADIUS + GOO_MARGIN:
			best = 0.0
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
		_anchored = false
		return
	if not _anchored:
		_anchored = true
		_anchor = Vector2(pos.x, pos.z)
	_prepare(vs, pos)
	# Attack ready: walk toward the nearest enemy while that looks safe right now.
	if ready:
		var target: int = _approach_target()
		if target >= 0:
			var d: Vector2 = (_c_pos[target] - _c_me).normalized()
			if _short(d, false) - _penalty(d) > 0.0:
				_move(pos, Vector3(d.x, 0.0, d.y))
				return
	var best_dir: Vector2 = Vector2.ZERO
	var best_score: float = -INF
	var spin: float = _rng.randf() * TAU / float(DIRECTIONS)
	var cur: Vector2 = Vector2(_dir.x, _dir.z)
	for d0: Vector2 in _dirs:
		var d: Vector2 = d0.rotated(spin)
		var s: float = _score(d) + KEEP_DIRECTION_BONUS * d.dot(cur)
		if s > best_score:
			best_score = s
			best_dir = d
	if best_score <= _score(Vector2.ZERO) + MOVE_THRESHOLD:
		if _dir != Vector3.ZERO and _send():
			_player.stop()
			_dir = Vector3.ZERO
		return
	_move(pos, Vector3(best_dir.x, 0.0, best_dir.y))


## Copies what the bot sees in frame slot `vs` into flat ground (x, z) scratch arrays.
func _prepare(vs: int, pos: Vector3) -> void:
	_c_me = Vector2(pos.x, pos.z)
	_c_speed_me = _player.current_move_speed()
	_c_n = _e_count[vs]
	for i: int in _c_n:
		var k: int = vs * MAX_ENEMIES + i
		var e: Vector3 = _e_pos[k]
		_c_pos[i] = Vector2(e.x, e.z)
		_c_ranged[i] = 1 if (_e_flags[k] & FLAG_RANGED) != 0 else 0
		_c_winding[i] = 1 if (_e_flags[k] & FLAG_RANGED) != 0 and (_e_flags[k] & FLAG_WINDING) != 0 else 0
	_c_m = _p_count[vs]
	for i: int in _c_m:
		var k: int = vs * MAX_PROJECTILES + i
		var pp: Vector3 = _p_pos[k]
		_c_ppos[i] = Vector2(pp.x, pp.z)
		_c_pdir[i] = Vector2(_view_dir[i].x, _view_dir[i].z)
		_c_pneed[i] = _p_radius[k] + BODY_RADIUS + DODGE_MARGIN
	_c_g = 0
	for i: int in _g_count[vs]:
		var k: int = vs * MAX_GOO + i
		_c_gpos[_c_g] = _g_pos[k]
		_c_gneed[_c_g] = _g_r[k] + BODY_RADIUS + GOO_MARGIN
		_c_g += 1
	for i: int in _d_count[vs]:
		var k: int = vs * MAX_PUDDLES + i
		_c_gpos[_c_g] = _d_pos[k]
		_c_gneed[_c_g] = _d_r[k] + BODY_RADIUS + GOO_MARGIN
		_c_g += 1


## Index of the nearest seen enemy when it is out of attack range, or -1.
func _approach_target() -> int:
	var nearest: int = -1
	var nearest_d: float = INF
	for i: int in _c_n:
		var d: float = _c_me.distance_to(_c_pos[i])
		if d < nearest_d:
			nearest_d = d
			nearest = i
	if nearest < 0 or nearest_d <= _player.attack_range - RANGE_MARGIN:
		return -1
	return nearest


## How good moving along `d` (zero = standing) looks, from what the bot sees: room
## right now, room a bit later (not getting cornered), minus projectile/telegraph costs.
func _score(d: Vector2) -> float:
	return _short(d, true) + LONG_WEIGHT * _escape(d) - _penalty(d)


## Smallest room (m) left to any seen enemy after HORIZON s of moving along `d`
## while every enemy walks toward the bot at its seen speed; capped at CLEARANCE_CAP.
func _short(d: Vector2, shooters: bool) -> float:
	var want: Vector2 = d * (_c_speed_me * HORIZON)
	var q: Vector2 = _march(_c_me, want)
	var out: float = want.length() - q.distance_to(_c_me)
	var rel: Vector2 = q - _anchor
	var over: float = rel.length() - FIGHT_RADIUS
	if over > 0.0:
		q -= rel.normalized() * over
		out += over
	var clearance: float = CLEARANCE_CAP
	for i: int in _c_n:
		var ranged: bool = _c_ranged[i] != 0
		if ranged and not shooters:
			continue
		var dist: float = q.distance_to(_c_pos[i])
		var after: float = dist - minf(_view_speed[i] * HORIZON, maxf(dist - 0.01, 0.0))
		clearance = minf(clearance, after - (SHOOTER_DANGER if ranged else MELEE_DANGER))
	return clearance - WALL_WEIGHT * maxf(out, 0.0)


## Room (m) to the seen enemies while running along `d` for LONG_STEPS x LONG_STEP s (sliding
## on the walls of the ground) with the chasers following: the smallest room at each moment
## (capped at LONG_CAP), averaged over the run, so breaking out of a closing ring
## scores better than waiting inside it.
func _escape(d: Vector2) -> float:
	for i: int in _c_n:
		_sim_e[i] = _c_pos[i]
	var p: Vector2 = _c_me
	var step: Vector2 = d * (_c_speed_me * LONG_STEP)
	var total: float = 0.0
	for s: int in LONG_STEPS:
		p = _march(p, step)
		var rel: Vector2 = p - _anchor
		if rel.length() > FIGHT_RADIUS:
			p = _anchor + rel * (FIGHT_RADIUS / rel.length())
		var worst: float = LONG_CAP
		for i: int in _c_n:
			var to: Vector2 = p - _sim_e[i]
			var dist: float = to.length()
			var mv: float = minf(_view_speed[i] * LONG_STEP, maxf(dist - 0.01, 0.0))
			if dist > 0.0001:
				_sim_e[i] += to * (mv / dist)
			worst = minf(worst, dist - mv - (SHOOTER_ESCAPE_DANGER if _c_ranged[i] != 0 else MELEE_DANGER))
		total += worst
	return total / float(LONG_STEPS)


## Costs of moving along `d`: standing or running along a telegraph line (it aims at
## where the bot will be), staying on the line of a seen projectile (it flies straight;
## where it really is now is further along that line).
func _penalty(d: Vector2) -> float:
	var penalty: float = 0.0
	var moving: bool = d != Vector2.ZERO
	for i: int in _c_n:
		if _c_winding[i] != 0:
			if not moving:
				penalty += TELEGRAPH_WEIGHT
			else:
				var line: Vector2 = _c_me - _c_pos[i]
				if line.length_squared() > 0.0001:
					penalty += TELEGRAPH_WEIGHT * absf(d.dot(line.normalized()))
	var v: Vector2 = d * (_c_speed_me * DODGE_SAMPLE_STEP)
	for i: int in _c_m:
		var u: Vector2 = _c_pdir[i]
		var need: float = _c_pneed[i]
		var x: Vector2 = _c_me - _c_ppos[i]
		for k: int in DODGE_SAMPLES:
			var along: float = x.dot(u)
			if along >= -need:
				var lateral: float = (x - u * along).length()
				if lateral < need:
					penalty += (DODGE_PENALTY + (need - lateral) * DODGE_PENALTY) / float(DODGE_SAMPLES)
			x += v
	# D-105: landing zones and puddles: every sample of its path inside one costs.
	for i: int in _c_g:
		var c: Vector2 = _c_gpos[i]
		var need: float = _c_gneed[i]
		var q: Vector2 = _c_me
		for k: int in DODGE_SAMPLES + 1:
			var dist: float = q.distance_to(c)
			if dist < need:
				penalty += (GOO_PENALTY + (need - dist) * GOO_PENALTY) / float(DODGE_SAMPLES + 1)
			q += v
	return penalty


func _move(pos: Vector3, d: Vector3) -> void:
	_dir = d
	if _send():
		_player.command_move(pos + d * CLICK_DISTANCE)


# --- helpers ---------------------------------------------------------------------

## Where a move of `delta` from `from` ends on the ground: marched in MARCH_STEPS, it stops
## at the last walkable point (is_walkable of the match's TerrainMap).
func _march(from: Vector2, delta: Vector2) -> Vector2:
	if _map == null:
		return from + delta
	var p: Vector2 = from
	var part: Vector2 = delta / float(MARCH_STEPS)
	for i: int in MARCH_STEPS:
		var q: Vector2 = p + part
		if not _map.is_walkable(q.x, q.y):
			return p
		p = q
	return p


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
