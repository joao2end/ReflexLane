class_name HeroArmor
extends RefCounted
## D-116: Q, W, E, R and the passive of the armors other than the Traje da Mare (the Traje is the
## kit of D-031/D-038/D-056/D-069/D-105, coded in Player). Numbers from ArmorDef.params
## (res://data/arsenal.tres). Every armor keeps D Flash and F Heal of the kit and a Q that moves
## her (two dodge tools). No Ressaca outside the Traje (Player checks is_traje()).
## Contract: tests/CONTRATO_arsenal_d116.md, "Armaduras novas".
##   Vento: Q slide with charges, W speed + walks through units, E short immune step, R cooldowns
##     cut + slowing trail, passive: each near miss cuts the running cooldowns.
##   Pedra: Q charge that shoves who is in front, W less damage taken, E shield that reflects the
##     shots, R immune to crowd control + more life, passive: ignores one hit every n s.
##   Relampago: Q blink that empowers (Q back if that attack lands), W attacks chain, E shield that
##     strikes the shooter, R attacks stun, passive: n-th hit in a row on a target hits around it.
## Nothing here allocates per frame (D-002): the Vento trail is a fixed ring of points.

const VENTO: String = "armadura_vento"
const PEDRA: String = "armadura_pedra"
const RELAMPAGO: String = "armadura_relampago"
## Block reactions of the E shields (KitingMode reads them when a shot is blocked).
const BLOCK_NONE: String = ""
const BLOCK_REFLECT: String = "reflect"
const BLOCK_BOLT: String = "bolt"
## Vento E: seconds the short step takes.
const STEP_SECONDS: float = 0.12
## Vento R trail: a point every TRAIL_PERIOD s, at most TRAIL_POINTS kept; slow renewed for
## TRAIL_SLOW_SECONDS while an enemy stands on it.
const TRAIL_PERIOD: float = 0.1
const TRAIL_POINTS: int = 48
const TRAIL_SLOW_SECONDS: float = 1.0
## Pedra Q: how far past the charge (m) the shove still reaches, and the push slide time.
const PUSH_REACH_EXTRA: float = 1.5
const PUSH_SECONDS_DEFAULT: float = 0.25
const LOG_CAT: String = "combat"

var armor: ArmorDef
var _p: Player
var _id: String = ""
## Seconds left of W / E / R of this armor.
var _w_left: float = 0.0
var _e_left: float = 0.0
var _r_left: float = 0.0
## Vento: Q charges.
var _charges: int = 0
var _max_charges: int = 0
## Pedra passive: seconds until it ignores a hit again (0 = ready). Base max hp before R.
var _passive_left: float = 0.0
var _hp_before_r: float = 0.0
## Relampago: the empowered attack came from Q; consecutive hits on the same target.
var _q_armed: bool = false
var _streak_target: Unit = null
var _streak: int = 0
## Vento R trail (ring buffer of ground points and their ages).
var _trail_pts: PackedVector3Array = PackedVector3Array()
var _trail_age: PackedFloat32Array = PackedFloat32Array()
var _trail_head: int = 0
var _trail_count: int = 0
var _trail_clock: float = 0.0


static func create(player: Player, def: ArmorDef) -> HeroArmor:
	var a: HeroArmor = HeroArmor.new()
	a.armor = def
	a._p = player
	a._id = def.id
	if a._id == VENTO:
		a._max_charges = maxi(int(def.param("q_charges", 1.0)), 1)
		a._charges = a._max_charges
		a._trail_pts.resize(TRAIL_POINTS)
		a._trail_age.resize(TRAIL_POINTS)
	return a


func get_id() -> String:
	return _id


func param(key: String) -> float:
	return armor.param(key)


# --- queries ------------------------------------------------------------------------

## Base cooldown (s) of Q, W, E or R of this armor (before the multipliers); -1 = the kit's.
func base_cooldown(slot: String) -> float:
	match slot:
		"q":
			return param("q_charge_seconds") if _id == VENTO else param("q_cooldown")
		"w":
			return param("w_cooldown")
		"e":
			return param("e_cooldown")
		"r":
			return param("r_cooldown")
	return -1.0


## Multiplier on every cooldown (Vento R: Ventania; never on R itself).
func cooldown_mult(slot: String) -> float:
	if _id == VENTO and _r_left > 0.0 and slot != "r":
		return param("r_cooldown_mult")
	return 1.0


func has_charges() -> bool:
	return _max_charges > 0


func get_q_charges() -> int:
	return _charges


## Move speed multiplier of the armor's W (Vento: w_speed_mult while it lasts).
func speed_mult() -> float:
	if _id == VENTO and _w_left > 0.0:
		return param("w_speed_mult")
	return 1.0


func is_w_active() -> bool:
	return _w_left > 0.0


func passes_through_units() -> bool:
	return _id == VENTO and _w_left > 0.0


## Vento E: immune to hits, shots, stun and slow.
func is_immune() -> bool:
	return _id == VENTO and _e_left > 0.0


## Pedra R (Muralha): immune to stun, slow and goo.
func ignores_crowd_control() -> bool:
	return is_immune() or (_id == PEDRA and _r_left > 0.0)


func is_shield_up() -> bool:
	return (_id == PEDRA or _id == RELAMPAGO) and _e_left > 0.0


func shield_left() -> float:
	return _e_left if is_shield_up() else 0.0


## What the E shield does to a blocked shot.
func block_reaction() -> String:
	if not is_shield_up():
		return BLOCK_NONE
	return BLOCK_REFLECT if _id == PEDRA else BLOCK_BOLT


func block_damage() -> float:
	var mult: float = param("e_reflect_damage_mult") if _id == PEDRA else param("e_bolt_damage_mult")
	return _p.attack_damage() * mult


# --- casts --------------------------------------------------------------------------

func cast_q(point: Vector3) -> void:
	if _id == VENTO:
		if _charges <= 0:
			return
		_charges -= 1
		if _p._cooldowns[Player.SLOT_Q] <= 0.0:
			_p._cooldowns[Player.SLOT_Q] = _p._slot_cooldown(Player.SLOT_Q)
		_p._start_dash(point, param("q_distance"), param("q_seconds"))
	else:
		if _p._cooldowns[Player.SLOT_Q] > 0.0:
			return
		_p._cooldowns[Player.SLOT_Q] = _p._slot_cooldown(Player.SLOT_Q)
		if _id == PEDRA:
			var dir: Vector3 = _p._ground_dir_to(point)
			_shove(dir)
			_p._start_dash(point, param("q_charge_distance"), param("q_charge_seconds"))
		else:
			_p._blink(point, param("q_blink_distance"))
			_p._empowered_left = _p.kit.q_empower_seconds
			_q_armed = true
	_p._announce_cast("q")


func cast_w() -> void:
	if _p._cooldowns[Player.SLOT_W] > 0.0:
		return
	_p._cooldowns[Player.SLOT_W] = _p._slot_cooldown(Player.SLOT_W)
	_w_left = param("w_seconds")
	_p._fx.show_w(true)
	_p._announce_cast("w")


func cast_e(target: Variant) -> void:
	if _p._cooldowns[Player.SLOT_E] > 0.0:
		return
	_p._cooldowns[Player.SLOT_E] = _p._slot_cooldown(Player.SLOT_E)
	if _id == VENTO:
		_e_left = param("e_immune_seconds")
		var point: Vector3 = _p.global_position + _p._facing
		if target is Vector3:
			point = target as Vector3
		elif target is Node3D:
			point = (target as Node3D).global_position
		_p._start_dash(point, param("e_step_distance"), STEP_SECONDS)
		_p._fx.glow(HeroFx.GLOW_WATER)
	else:
		_e_left = param("e_reflect_seconds") if _id == PEDRA else param("e_shield_seconds")
		_p._fx.show_shield(true)
	_p._announce_cast("e")


func cast_r() -> void:
	if _p._cooldowns[Player.SLOT_R] > 0.0:
		return
	_p._cooldowns[Player.SLOT_R] = _p._slot_cooldown(Player.SLOT_R)
	_r_left = param("r_seconds")
	if _id == PEDRA:
		if _hp_before_r <= 0.0:
			_hp_before_r = _p.max_hp
			var mult: float = param("r_hp_mult")
			_p.max_hp = _hp_before_r * mult
			_p.hp = _p.hp * mult
		_p._stun_left = 0.0
		_p._fx.show_stun(false)
	elif _id == VENTO:
		_trail_count = 0
		_trail_clock = 0.0
		_push_trail_point()
	_p._fx.show_r(true)
	_p._announce_cast("r")


# --- hits on her ----------------------------------------------------------------------

## Damage of a hit after the armor (-1 = ignored: no hp, no count, no phase restart).
func filter_hit(amount: float, source: String, kind: String) -> float:
	if is_immune():
		return -1.0
	if _id == PEDRA:
		if _passive_left <= 0.0:
			_passive_left = param("passive_hit_cooldown")
			Log.event(LOG_CAT, "hit_ignored", {"by": source, "kind": kind})
			_p._fx.glow(HeroFx.GLOW_WATER)
			return -1.0
		if _w_left > 0.0:
			return amount * param("w_damage_taken_mult")
	return amount


## Vento passive: a near miss takes passive_cdr_seconds off every running cooldown.
func on_near_miss() -> void:
	if _id != VENTO:
		return
	var cut: float = param("passive_cdr_seconds")
	for i: int in _p._cooldowns.size():
		if _p._cooldowns[i] > 0.0:
			_p._cooldowns[i] = maxf(_p._cooldowns[i] - cut, 0.0)


# --- her attacks ------------------------------------------------------------------------

## A basic attack landed on `target` (after its damage).
func on_attack_landed(target: Unit, empowered: bool) -> void:
	if _id != RELAMPAGO:
		return
	if empowered and _q_armed:
		_q_armed = false
		_p._cooldowns[Player.SLOT_Q] = 0.0
	if _r_left > 0.0 and not target.is_dead():
		target.stun(param("r_stun_seconds"))
	if _w_left > 0.0:
		_chain(target)
	if target != _streak_target:
		_streak_target = target
		_streak = 0
	_streak += 1
	if _streak >= int(param("passive_hits")):
		_streak = 0
		_area(target)


## Relampago W: up to w_chain_count other living enemies (nearest first) within w_chain_radius.
func _chain(target: Unit) -> void:
	var left: int = int(param("w_chain_count"))
	var radius: float = param("w_chain_radius")
	var dmg: float = _p.attack_damage() * param("w_chain_damage_mult")
	var c: Vector3 = target.global_position
	var done: Array[Unit] = [target]
	while left > 0:
		var best: Unit = null
		var best_d: float = radius
		for u: Unit in _p.targets:
			if u == null or u.is_dead() or done.has(u):
				continue
			var d: float = Player._ground_distance_between(u.global_position, c)
			if d <= best_d:
				best_d = d
				best = u
		if best == null:
			break
		done.append(best)
		left -= 1
		_p._fx_hit(best.global_position)
		best.take_damage(dmg, true)


## Relampago passive: every other living enemy within passive_aoe_radius of the target.
func _area(target: Unit) -> void:
	var r: float = param("passive_aoe_radius")
	var dmg: float = _p.attack_damage() * param("passive_aoe_damage_mult")
	var c: Vector3 = target.global_position
	if _p.can_process():
		_p._fx.splash(c, r)
	var i: int = _p.targets.size() - 1
	while i >= 0:
		var u: Unit = _p.targets[i] if i < _p.targets.size() else null
		i -= 1
		if u == null or u == target or u.is_dead():
			continue
		if Player._ground_distance_between(u.global_position, c) <= r:
			u.take_damage(dmg, true)


## Pedra Q: who stands ahead within q_push_width of the line is shoved q_push_distance.
func _shove(dir: Vector3) -> void:
	var from: Vector3 = _p.global_position
	var reach: float = param("q_charge_distance") + PUSH_REACH_EXTRA
	var half: float = param("q_push_width")
	var push: float = param("q_push_distance")
	var secs: float = param("q_push_seconds") if armor.params.has("q_push_seconds") else PUSH_SECONDS_DEFAULT
	for u: Unit in _p.targets:
		if u == null or u.is_dead():
			continue
		var to: Vector3 = u.global_position - from
		to.y = 0.0
		var along: float = to.dot(dir)
		if along <= 0.0 or along > reach:
			continue
		var side: float = (to - dir * along).length()
		if side > half:
			continue
		var dest: Vector3 = u.global_position + dir * push
		if _p.terrain != null:
			dest = _p.terrain.blink_landing(u.global_position, dest)
		u.knock_back(dest, secs, 0.0)


# --- per frame ------------------------------------------------------------------------

## Called after the kit cooldowns ticked.
func tick(delta: float) -> void:
	if _id == VENTO and _charges < _max_charges and _p._cooldowns[Player.SLOT_Q] <= 0.0:
		_charges += 1
		if _charges < _max_charges:
			_p._cooldowns[Player.SLOT_Q] = _p._slot_cooldown(Player.SLOT_Q)
	if _passive_left > 0.0:
		_passive_left = maxf(_passive_left - delta, 0.0)
	if _w_left > 0.0:
		_w_left = maxf(_w_left - delta, 0.0)
		if _w_left <= 0.0:
			_p._fx.show_w(false)
	if _e_left > 0.0:
		_e_left = maxf(_e_left - delta, 0.0)
		if _e_left <= 0.0 and _id != VENTO:
			_p._fx.show_shield(false)
			Log.event(LOG_CAT, "e_shield_end", {})
	if _r_left > 0.0:
		_r_left = maxf(_r_left - delta, 0.0)
		if _id == VENTO:
			_trail_clock += delta
			if _trail_clock >= TRAIL_PERIOD:
				_trail_clock = 0.0
				_push_trail_point()
		if _r_left <= 0.0:
			_end_r()
	if _id == VENTO and _trail_count > 0:
		_tick_trail(delta)


func _end_r() -> void:
	_p._fx.show_r(false)
	if _id == PEDRA and _hp_before_r > 0.0:
		_p.max_hp = _hp_before_r
		_p.hp = minf(_p.hp, _p.max_hp)
		_hp_before_r = 0.0


## Back to the phase start (D-037): every effect off, charges full, passive ready.
func reset() -> void:
	_w_left = 0.0
	_e_left = 0.0
	if _r_left > 0.0 or _hp_before_r > 0.0:
		_r_left = 0.0
		_end_r()
	_charges = _max_charges
	_passive_left = 0.0
	_q_armed = false
	_streak_target = null
	_streak = 0
	_trail_count = 0


func _push_trail_point() -> void:
	var g: Vector3 = _p.global_position
	_trail_pts[_trail_head] = Vector3(g.x, 0.0, g.z)
	_trail_age[_trail_head] = 0.0
	_trail_head = (_trail_head + 1) % TRAIL_POINTS
	_trail_count = mini(_trail_count + 1, TRAIL_POINTS)


## Ages the trail and slows every enemy within r_trail_width of it (her current spot included).
func _tick_trail(delta: float) -> void:
	var life: float = param("r_trail_seconds")
	var alive: int = 0
	for k: int in _trail_count:
		var i: int = posmod(_trail_head - 1 - k, TRAIL_POINTS)
		_trail_age[i] += delta
		if _trail_age[i] < life:
			alive = k + 1
	_trail_count = alive
	if _trail_count == 0 and _r_left <= 0.0:
		return
	var width: float = param("r_trail_width")
	var factor: float = param("r_trail_slow_factor")
	var here: Vector3 = _p.global_position
	here.y = 0.0
	for u: Unit in _p.targets:
		if u == null or u.is_dead():
			continue
		var q: Vector3 = u.global_position
		q.y = 0.0
		var prev: Vector3 = here if _r_left > 0.0 else Vector3.INF
		var hit: bool = false
		for k: int in _trail_count:
			var cur: Vector3 = _trail_pts[posmod(_trail_head - 1 - k, TRAIL_POINTS)]
			var d: float = q.distance_to(cur) if prev == Vector3.INF else _seg_dist(q, prev, cur)
			if d <= width:
				hit = true
				break
			prev = cur
		if hit:
			u.apply_slow(factor, TRAIL_SLOW_SECONDS)


static func _seg_dist(q: Vector3, a: Vector3, b: Vector3) -> float:
	var ab: Vector3 = b - a
	var len2: float = ab.length_squared()
	if len2 <= 0.000001:
		return q.distance_to(a)
	var t: float = clampf((q - a).dot(ab) / len2, 0.0, 1.0)
	return q.distance_to(a + ab * t)
