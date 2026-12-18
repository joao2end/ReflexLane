class_name KitingFormation
extends RefCounted
## D-138: one wave of the Kiting standing in a formation (res://data/formacoes.tres): it keeps
## the slots of its enemies around the heroine every frame (EnemyFormations.write_slots, no
## allocation) and moves them its own way (Complemento):
##  - cerco: slow synchronized pace, the ring closes on her at close_rate down to min_radius,
##    always leaving the gap;
##  - barreira: the melee line (guard up) advances in short steps with pauses, the ranged rank
##    behind it fires in volleys after a charge; when the line falls the ranged reposition;
##  - cunha: the wedge walks in; with her in range the tip crouches and charges (growing glow)
##    and then dashes straight and very fast; the flanks hold until she comes;
##  - pinca: the two groups run in arcs along her flanks and meet;
##  - escolta: the guards walk around the boss; the ranged ones channel a growing circle on the
##    ground where she stood, which explodes.
## Melee hold their slot until she enters engage_range (then they leave the formation); after
## hold_max_seconds everyone still holding engages. The mode ticks it before the enemies move.
## Contract: tests/CONTRATO_formacoes_d138.md.

## Turn rate (deg/s) of the formation facing toward its members (she runs around it).
const TOWARD_TURN_DEG_S: float = 40.0
## The advancing formations stop when their anchor gets this close (fraction of engage_range).
const STOP_FRACTION: float = 0.5
## Escort: a melee guard she left this many engage ranges behind goes back to its slot.
const ESCORT_TETHER: float = 2.0

var id: String = ""
var data: EnemyFormation
var phase: int = 0
var submode: String = ""
var player: Player
## The boss of an escort (its slots move with it).
var boss: KitingEnemy
## Untyped: a member may be freed while the formation lives (read it with _member()).
var members: Array = []
var roles: PackedStringArray = PackedStringArray()
var slots: PackedVector3Array = PackedVector3Array()
## Where it came from (spawn values: get_formation_info) and where it stands now.
var anchor: Vector3 = Vector3.ZERO
var toward0: Vector3 = Vector3(1.0, 0.0, 0.0)
var radius0: float = 13.0
var toward: Vector3 = Vector3(1.0, 0.0, 0.0)
var radius: float = 13.0
var closing: float = 0.0
var elapsed: float = 0.0
## The point its slots are laid around (follows her at the formation pace).
var center: Vector3 = Vector3.ZERO

## Behavior numbers at the level of the match (EnemyFormations.behavior).
var engage_range: float = 0.0
var pace_mult: float = 1.0
var close_rate: float = 0.0
var step_distance: float = 0.0
var step_pause_s: float = 0.0
var volley_charge_s: float = 0.0
var volley_window_s: float = 0.0
var charge_seconds: float = 0.0
var dash_speed: float = 0.0
var dash_distance: float = 0.0
var dash_half_width: float = 0.0
var recover_seconds: float = 0.0
var arc_speed_mult: float = 1.0
var channel_seconds: float = 0.0
var aoe_radius: float = 0.0
var aoe_cooldown_s: float = 0.0
var hp_mult: float = 1.0

var _base_speed: float = 0.0
var _hold_max: float = 0.0
var _catchup: float = 1.0
var _min_radius: float = 0.0
var _half0: float = 0.0
var _half1: float = 0.0
var _half: float = 0.0
var _step_left: float = 0.0
var _pause_left: float = 0.0
var _volley_left: float = -1.0
var _volley_cd: float = 0.0
var _volley_shooters: int = 0
var _aoe_cd: float = 0.0
var _had_guards: bool = false
var _broken: bool = false
var _timed_out: bool = false
var _stagger: float = 0.0
var _shooter_gate: float = 0.0
var _tip_busy: bool = false
var _block_engaged: bool = false


## A formation `p_id` for the enemy types `types` (members join with add_member), seen from
## `p_anchor` (her position at the spawn) toward `p_toward` at `p_radius`.
func _init(p_id: String, types: Array[String], p_toward: Vector3, p_radius: float, p_anchor: Vector3,
		level: String, p_phase: int, p_submode: String, p_player: Player, base_speed: float) -> void:
	id = p_id
	data = EnemyFormations.get_formation(p_id)
	phase = p_phase
	submode = p_submode
	player = p_player
	anchor = p_anchor
	center = p_anchor
	var t: Vector3 = Vector3(p_toward.x, 0.0, p_toward.z)
	toward0 = t.normalized() if t.length_squared() > 0.000001 else Vector3(1.0, 0.0, 0.0)
	toward = toward0
	radius0 = p_radius
	radius = p_radius
	_base_speed = base_speed
	roles = EnemyFormations.roles(p_id, types)
	slots.resize(roles.size())
	members.resize(roles.size())
	for r: String in roles:
		if r == EnemyFormations.ROLE_GUARD:
			_had_guards = true
	var table: EnemyFormations = EnemyFormations.get_default()
	_hold_max = table.hold_max_seconds
	_catchup = table.hold_catchup
	_stagger = table.ranged_stagger_s
	var b: Dictionary = EnemyFormations.behavior(p_id, level)
	if b.is_empty() and data != null:
		# Unknown level: the neutral base numbers (never another level's tuning).
		b = data.behavior.duplicate()
	# Balance of this submode at this level (EnemyFormations.submode_tuning).
	var tune: Dictionary = EnemyFormations.tuning(p_submode, level)
	for k: Variant in tune:
		var key: String = str(k)
		var v: float = float(tune[k])
		if key == "hold_max_seconds":
			_hold_max = v
		elif key == "ranged_stagger_s":
			_stagger = v
		elif key.contains("."):
			var parts: PackedStringArray = key.split(".")
			if parts[0] != p_id or data == null:
				continue
			if b.has(parts[1]):
				b[parts[1]] = float(b[parts[1]]) * v
			elif data.layout.has(parts[1]):
				# A layout rule of this submode and level (a copy, the shared data stays).
				var own: EnemyFormation = data.duplicate() as EnemyFormation
				own.layout = data.layout.duplicate()
				own.layout[parts[1]] = v
				data = own
		elif b.has(key):
			b[key] = float(b[key]) * v
	engage_range = float(b.get("engage_range", 0.0))
	pace_mult = float(b.get("pace_mult", 1.0))
	close_rate = float(b.get("close_rate", 0.0))
	step_distance = float(b.get("step_distance", 0.0))
	step_pause_s = float(b.get("step_pause_s", 0.0))
	volley_charge_s = float(b.get("volley_charge_s", 0.0))
	volley_window_s = float(b.get("volley_window_s", 0.0))
	charge_seconds = float(b.get("charge_seconds", 0.0))
	dash_speed = float(b.get("dash_speed", 0.0))
	dash_distance = float(b.get("dash_distance", 0.0))
	dash_half_width = float(b.get("dash_half_width", 0.0))
	recover_seconds = float(b.get("recover_seconds", 0.0))
	arc_speed_mult = float(b.get("arc_speed_mult", 1.0))
	channel_seconds = float(b.get("channel_seconds", 0.0))
	aoe_radius = float(b.get("aoe_radius", 0.0))
	aoe_cooldown_s = float(b.get("aoe_cooldown_s", 0.0))
	hp_mult = float(b.get("hp_mult", 1.0))
	# The escort's first blast waits aoe_warmup_s after it comes in (the boss arrives first).
	_aoe_cd = float(b.get("aoe_warmup_s", 0.0))
	if data != null:
		_min_radius = data.lay("min_radius")
		_half0 = deg_to_rad(data.lay("flank_angle_deg")) * 0.5
		_half1 = deg_to_rad(data.lay("meet_angle_deg")) * 0.5
	_half = _half0
	_step_left = step_distance


## Enemy `e` takes slot `index` (its role from roles()).
func add_member(e: KitingEnemy, index: int) -> void:
	if index < 0 or index >= members.size():
		return
	members[index] = e
	var group: int = 1 if roles[index] == EnemyFormations.ROLE_PINCER_B else 0
	e.join_formation(self, roles[index], group)
	# The members come in with this share of their life (behavior "hp_mult", e.g. the escort).
	if hp_mult > 0.0 and hp_mult < 1.0:
		e.hp = e.max_hp * hp_mult
	if data != null:
		var hero: Vector3 = player.global_position if player.is_inside_tree() else player.position
		EnemyFormations.write_slots(data, roles, hero if id == EnemyFormations.ESCOLTA else center,
				toward, radius, closing, slots)
	e.set_formation_slot(slots[index], _hold_speed())


## Spawn values (get_formation_info of the mode).
func info() -> Dictionary:
	return {"id": id, "toward": toward0, "radius": radius0, "anchor": anchor, "phase": phase}


## Everyone still holding leaves the formation (a new Survivor wave took over).
func release() -> void:
	for k: int in members.size():
		var e: KitingEnemy = _member(k)
		if _mine(e) and e.formation_state == KitingEnemy.FS_HOLD:
			e.formation_engage()


## The members still on the field in this formation.
func _member(i: int) -> KitingEnemy:
	var v: Variant = members[i]
	if not is_instance_valid(v):
		return null
	return v as KitingEnemy


func _mine(e: KitingEnemy) -> bool:
	return e != null and is_instance_valid(e) and not e.is_dead() and e.is_inside_tree() and e._formation == self


## How fast (m/s) its slots move by themselves (the members may walk up to _catchup times it).
func _hold_speed() -> float:
	var pace: float = pace_mult * _base_speed
	match id:
		EnemyFormations.CERCO:
			return maxf(pace, close_rate) * _catchup
		EnemyFormations.PINCA:
			return pace * sqrt(1.0 + arc_speed_mult * arc_speed_mult) * _catchup
		EnemyFormations.ESCOLTA:
			if boss != null and is_instance_valid(boss):
				return maxf(pace, boss.move_speed) * _catchup
	return pace * _catchup


## One frame: the formation moves its slots, then each member gets its slot and its state.
func tick(delta: float) -> void:
	if data == null or player == null:
		return
	elapsed += delta
	var hero: Vector3 = player.global_position
	_advance_center(delta, hero)
	_advance(delta, hero)
	var base: Vector3 = hero if id == EnemyFormations.ESCOLTA else center
	EnemyFormations.write_slots(data, roles, base, toward, radius, closing, slots)
	var speed: float = _hold_speed()
	var timeout: bool = elapsed >= _hold_max and id != EnemyFormations.ESCOLTA
	var guards: int = 0
	var channeling: bool = false
	for i: int in members.size():
		var e: KitingEnemy = _member(i)
		if not _mine(e):
			continue
		e.set_formation_slot(slots[i], speed)
		if roles[i] == EnemyFormations.ROLE_GUARD:
			guards += 1
		if e.formation_state == KitingEnemy.FS_CHANNEL:
			channeling = true
	if _had_guards and guards == 0 and not _broken:
		_break_line()
	if timeout and not _timed_out:
		_timed_out = true
		# The barrier's back rank keeps firing in volleys while its line stands.
		for k: int in members.size():
			var e: KitingEnemy = _member(k)
			if _mine(e) and e.formation_state == KitingEnemy.FS_HOLD and e.formation_role != EnemyFormations.ROLE_VOLLEY \
					and e.enemy_type == KitingRun.ENEMY_MELEE:
				_engage(e)
	_tick_members(delta, hero, channeling)
	if id == EnemyFormations.BARREIRA:
		_tick_volley(delta, hero)


## Formation movement: the ring closes, the line steps, the wedge walks, the pincer arcs, the
## escort follows its boss; the facing turns slowly toward the members.
func _advance(delta: float, hero: Vector3) -> void:
	var pace: float = pace_mult * _base_speed
	var stop: float = maxf(engage_range * STOP_FRACTION, 1.0)
	match id:
		EnemyFormations.CERCO:
			var span: float = maxf(radius0 - _min_radius, 0.01)
			closing = minf(closing + close_rate * delta / span, 1.0)
		EnemyFormations.BARREIRA:
			if _pause_left > 0.0:
				_pause_left -= delta
			else:
				var mv: float = pace * delta
				radius = maxf(radius - mv, stop)
				_step_left -= mv
				if _step_left <= 0.0:
					_step_left = step_distance
					_pause_left = step_pause_s
		EnemyFormations.CUNHA:
			# The wedge waits behind its tip while the tip charges and dashes.
			if not _tip_busy:
				radius = maxf(radius - pace * delta, stop)
		EnemyFormations.PINCA:
			radius = maxf(radius - pace * delta, stop)
			_half = maxf(_half - pace * arc_speed_mult * delta / maxf(radius, 1.0), _half1)
			closing = clampf((_half0 - _half) / maxf(_half0 - _half1, 0.001), 0.0, 1.0)
		EnemyFormations.ESCOLTA:
			if boss != null and is_instance_valid(boss) and boss.is_inside_tree():
				var v: Vector3 = boss.global_position - hero
				v.y = 0.0
				radius = v.length()
				if radius > 0.001:
					toward = v / radius
			return
	# The ring has no front: it keeps its facing (turning it to its own middle would make the
	# whole ring spin when the gap is narrow).
	if id != EnemyFormations.CERCO:
		_advance_facing(delta, center)


## The point the formation is laid around follows her at the formation pace: she outruns it,
## and walking at it brings her closer to its enemies (it never backs away from her).
func _advance_center(delta: float, hero: Vector3) -> void:
	if _tip_busy and id == EnemyFormations.CUNHA:
		return
	var v: Vector3 = Vector3(hero.x - center.x, 0.0, hero.z - center.z)
	var d: float = v.length()
	var mv: float = pace_mult * _base_speed * delta
	if d <= mv or d < 0.0001:
		center = hero
	else:
		center = Vector3(center.x + v.x / d * mv, hero.y, center.z + v.z / d * mv)


## Turns `toward` (at most TOWARD_TURN_DEG_S) to the members still holding, seen from `hero`
## (the formation center).
func _advance_facing(delta: float, hero: Vector3) -> void:
	var c: Vector3 = Vector3.ZERO
	var n: int = 0
	for k: int in members.size():
		var e: KitingEnemy = _member(k)
		if _mine(e) and e.formation_state == KitingEnemy.FS_HOLD:
			c += e.global_position
			n += 1
	if n == 0:
		return
	var v: Vector3 = c / float(n) - hero
	v.y = 0.0
	if v.length_squared() < 0.01:
		return
	var want: float = atan2(v.z, v.x)
	var now: float = atan2(toward.z, toward.x)
	var diff: float = angle_difference(now, want)
	var limit: float = deg_to_rad(TOWARD_TURN_DEG_S) * delta
	var a: float = now + clampf(diff, -limit, limit)
	toward = Vector3(cos(a), 0.0, sin(a))


## Each holding member: does she come close enough to break the hold?
func _tick_members(delta: float, hero: Vector3, channeling: bool) -> void:
	_aoe_cd = maxf(_aoe_cd - delta, 0.0)
	_shooter_gate = maxf(_shooter_gate - delta, 0.0)
	var tip_busy: bool = false
	for i: int in members.size():
		var e: KitingEnemy = _member(i)
		if not _mine(e):
			continue
		var p: Vector3 = e.global_position
		var d: float = Vector2(p.x - hero.x, p.z - hero.z).length()
		var r: String = roles[i]
		var melee: bool = e.enemy_type == KitingRun.ENEMY_MELEE
		if r == EnemyFormations.ROLE_ESCORT:
			if melee:
				if e.formation_state == KitingEnemy.FS_HOLD and d <= engage_range:
					_engage(e)
				elif e.formation_state == KitingEnemy.FS_ENGAGE and d > engage_range * ESCORT_TETHER:
					e.formation_hold()
			elif e.formation_state == KitingEnemy.FS_HOLD and not channeling and _aoe_cd <= 0.0 \
					and d <= engage_range and not player.is_stealthed():
				channeling = true
				_aoe_cd = aoe_cooldown_s + channel_seconds
				e.start_channel(Vector3(hero.x, e.global_position.y, hero.z), channel_seconds)
			continue
		if r == EnemyFormations.ROLE_TIP and e.formation_state != KitingEnemy.FS_HOLD:
			tip_busy = e.formation_state != KitingEnemy.FS_ENGAGE
		if e.formation_state != KitingEnemy.FS_HOLD:
			continue
		# A shooter (outside the barrier's volley rank) leaves the formation once she is in its
		# range: it does not wait for her at the melee engage distance.
		var reach: float = engage_range
		var shooter: bool = not melee and r != EnemyFormations.ROLE_VOLLEY
		if shooter:
			reach = maxf(engage_range, (e as KitingShooter).attack_range)
		if d > reach and not ((_timed_out or _block_engaged) and shooter):
			continue
		# The shooters of one formation open fire one after the other (ranged_stagger_s apart),
		# never all at once from every side.
		if shooter:
			if _shooter_gate > 0.0:
				continue
			_shooter_gate = _stagger
		if r == EnemyFormations.ROLE_TIP:
			if not player.is_stealthed():
				e.start_charge(hero - p, charge_seconds)
				tip_busy = true
				_engage_block()
		elif r != EnemyFormations.ROLE_VOLLEY:
			_engage(e)
	_tip_busy = tip_busy


## Barrier volley: when she is in range of the back rank, the ready shooters wind up together
## for volley_charge_s and fire at once; then volley_window_s until the next one.
func _tick_volley(delta: float, hero: Vector3) -> void:
	if _volley_left >= 0.0:
		_volley_left -= delta
		if _volley_left <= 0.0:
			_volley_left = -1.0
			_volley_cd = volley_window_s
			_log_volley_fired()
		return
	_volley_cd -= delta
	if _volley_cd > 0.0 or _broken or player.is_stealthed():
		return
	var ready: int = 0
	for i: int in members.size():
		if roles[i] == EnemyFormations.ROLE_VOLLEY and _volley_can(_member(i), hero):
			ready += 1
	if ready == 0:
		return
	for i: int in members.size():
		if roles[i] == EnemyFormations.ROLE_VOLLEY and _volley_can(_member(i), hero):
			(_member(i) as KitingShooter).start_volley(volley_charge_s)
	_volley_shooters = ready
	_volley_left = volley_charge_s
	_log_volley_telegraph(hero)


func _volley_can(e: KitingEnemy, hero: Vector3) -> bool:
	if not _mine(e) or e.formation_state != KitingEnemy.FS_HOLD:
		return false
	var s: KitingShooter = e as KitingShooter
	if s == null or not s.volley_ready():
		return false
	var p: Vector3 = e.global_position
	return Vector2(p.x - hero.x, p.z - hero.z).length() <= s.attack_range


func _engage(e: KitingEnemy) -> void:
	e.formation_engage()
	Log.event("formation", "engage", {"id": id, "role": e.formation_role})
	_engage_block()


## D-146 complement: the formation engages as a block. Once a member engages (or the tip starts
## its charge), every member still holding goes in too, each with its own warning: the wedge
## tip crouches and glows before its dash, the barrier's back rank keeps firing in volleys while
## its line stands, the escort's ranged guards channel their area at their own pace.
func _engage_block() -> void:
	if _block_engaged:
		return
	_block_engaged = true
	var hero: Vector3 = player.global_position
	for k: int in members.size():
		var o: KitingEnemy = _member(k)
		if not _mine(o) or o.formation_state != KitingEnemy.FS_HOLD:
			continue
		var r: String = o.formation_role
		if r == EnemyFormations.ROLE_VOLLEY:
			continue
		if r == EnemyFormations.ROLE_ESCORT and o.enemy_type != KitingRun.ENEMY_MELEE:
			continue
		if r == EnemyFormations.ROLE_TIP:
			if not player.is_stealthed():
				o.start_charge(hero - o.global_position, charge_seconds)
			continue
		# The shooters go in with the block too, one after the other (ranged_stagger_s), never
		# all firing at once from every side (_tick_members releases them).
		if o.enemy_type != KitingRun.ENEMY_MELEE:
			continue
		o.formation_engage()
		Log.event("formation", "engage", {"id": id, "role": r})


## The melee line fell: the ranged behind it reposition on their own.
func _break_line() -> void:
	_broken = true
	Log.event("formation", "broken", {"id": id})
	for k: int in members.size():
		var e: KitingEnemy = _member(k)
		if _mine(e) and e.formation_role == EnemyFormations.ROLE_VOLLEY and e.formation_state == KitingEnemy.FS_HOLD:
			e.formation_reposition()


func _log_volley_telegraph(hero: Vector3) -> void:
	Log.event("formation", "telegraph", {"id": id, "action": "volley", "x": hero.x, "z": hero.z,
		"seconds": volley_charge_s})


func _log_volley_fired() -> void:
	var c: Vector3 = Vector3.ZERO
	var n: int = 0
	for k: int in members.size():
		var e: KitingEnemy = _member(k)
		if _mine(e) and e.formation_role == EnemyFormations.ROLE_VOLLEY:
			c += e.global_position
			n += 1
	if n > 0:
		c /= float(n)
	Log.event("formation", "action", {"id": id, "action": "volley", "x": c.x, "z": c.z, "shooters": _volley_shooters})
