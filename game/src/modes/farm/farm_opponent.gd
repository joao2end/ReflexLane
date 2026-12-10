class_name FarmOpponent
extends Unit
## Enemy laner of the Farm lane (D-065): an Imp with its own color that farms our
## minions (melee last hit, `cs`), pokes the player with a shot every
## harass_interval when she is within attack_range, never steps into the allied
## tower range, and below retreat_hp_ratio walks back under its tower to heal.
## The player can attack it (it is a Unit); it does not die for good: the mode
## brings a fresh one back at its tower (it never frees itself here).

const MODEL: PackedScene = preload("res://assets/models/imp.glb")
const MODEL_SCALE: float = 1.0
const BODY_RADIUS: float = 0.45
## Height of the Imp model (as KitingEnemy), used to place the health bar.
const BODY_HEIGHT: float = 1.7
## Ring, bar and poke color: different from the minions' team color.
const COLOR: Color = Palette.VAZIO_ACENTO
const TEAM: String = WaveMinion.TEAM_ENEMY
## Waits for the last hit while other enemies are hurting the target (m).
const HELPER_RADIUS: float = 2.5
## Keeps this far outside the allied tower range (m).
const TOWER_MARGIN: float = 0.5
## Where it stands under its tower when retreating (fraction of the tower range).
const RETREAT_DEPTH: float = 0.4
## Waits this far in front of its tower when there is nothing to do (m).
const IDLE_AHEAD: float = 7.0
## Shot leaves from this height (m).
const MUZZLE_HEIGHT: float = 1.0
const ARRIVE_EPSILON: float = 0.05

var cs: int = 0
var ai: bool = true
var attack_range: float = 4.0
var harass_interval: float = 3.5
var harass_damage: float = 30.0
var retreat_hp_ratio: float = 0.35
var resume_hp_ratio: float = 0.9
var regen_per_second: float = 40.0
var poke_aggro: float = 7.0
var move_speed: float = 3.4
var farm_damage: float = 45.0
var farm_interval: float = 1.0
var farm_range: float = 1.4
var projectile_speed: float = 12.0
## When false it never damages minions (Farm knob wave_damage_enabled).
var farms: bool = true

## Allied minions (what it farms) and enemy minions (its wave), shared arrays of the mode.
var prey: Array[Unit] = []
var friends: Array[Unit] = []
var player: Player
var shots: TowerShots
var allied_tower: Vector3 = Vector3.ZERO
var allied_tower_range: float = 6.0
var home_tower: Vector3 = Vector3.ZERO
var home_tower_range: float = 6.0

var _farm_cd: float = 0.0
var _harass_cd: float = 0.0
var _retreating: bool = false


func configure(p: FarmParams, elo: EloParams) -> void:
	max_hp = p.opponent_max_hp
	move_speed = p.opponent_speed
	farm_damage = p.opponent_farm_damage
	farm_interval = p.opponent_farm_interval
	farm_range = p.opponent_farm_range
	attack_range = p.opponent_attack_range
	harass_interval = p.opponent_harass_interval
	harass_damage = elo.opponent_harass_damage
	projectile_speed = p.opponent_projectile_speed
	retreat_hp_ratio = p.opponent_retreat_hp_ratio
	resume_hp_ratio = p.opponent_resume_hp_ratio
	regen_per_second = p.opponent_regen_per_second
	poke_aggro = p.opponent_poke_aggro


func body_radius() -> float:
	return BODY_RADIUS


func _body_height() -> float:
	return BODY_HEIGHT


func _build_visuals() -> void:
	_attach_model(MODEL, COLOR)
	_model.model.scale = Vector3.ONE * MODEL_SCALE
	_model.face(allied_tower - home_tower)


## Own colored bar (the base class draws every bar in the enemy color).
func _build_health_bar() -> void:
	_bar = HealthBar.attach(self, _body_height() + BAR_OFFSET, COLOR)


func is_retreating() -> bool:
	return _retreating


## Dead: plays the death clip, then hides (the mode replaces it after the respawn time).
func _physics_process(delta: float) -> void:
	if _dead:
		if _death_left > 0.0:
			_death_left -= delta
			if _model != null:
				_model.tick(delta)
			if _death_left <= 0.0:
				visible = false
		return
	super(delta)


func _unit_physics(delta: float) -> void:
	if not ai:
		return
	_farm_cd = maxf(_farm_cd - delta, 0.0)
	_harass_cd = maxf(_harass_cd - delta, 0.0)
	if hp < retreat_hp_ratio * max_hp:
		_retreating = true
	if _retreating:
		_retreat(delta)
		return
	_try_harass()
	var target: Unit = _farm_target()
	if target != null:
		_farm(target, delta)
		return
	if player != null and player.hp > 0.0 and _flat(player.global_position - global_position).length() <= poke_aggro \
			and _outside_tower(player.global_position):
		_walk_to(player.global_position, attack_range * 0.85, delta)
		return
	var lane: Vector3 = _flat(allied_tower - home_tower).normalized()
	_walk_to(home_tower + lane * IDLE_AHEAD, ARRIVE_EPSILON, delta)


func _retreat(delta: float) -> void:
	var lane: Vector3 = _flat(allied_tower - home_tower).normalized()
	var spot: Vector3 = home_tower + lane * (home_tower_range * RETREAT_DEPTH)
	if _walk_to(spot, ARRIVE_EPSILON, delta):
		hp = minf(hp + regen_per_second * delta, max_hp)
		if hp >= resume_hp_ratio * max_hp:
			_retreating = false


func _try_harass() -> void:
	if _harass_cd > 0.0 or player == null or shots == null or player.hp <= 0.0:
		return
	var to: Vector3 = _flat(player.global_position - global_position)
	if to.length() > attack_range:
		return
	_harass_cd = harass_interval
	_model.face(to)
	_model.play_attack(minf(harass_interval, farm_interval))
	shots.fire(global_position + Vector3(0.0, MUZZLE_HEIGHT, 0.0), player, harass_damage, projectile_speed,
		TEAM, "opponent", COLOR)
	Log.event("farm", "opponent_harass", {"dmg": harass_damage})


## Nearest living allied minion outside the allied tower range, or null.
func _farm_target() -> Unit:
	var best: Unit = null
	var best_d: float = INF
	for u: Unit in prey:
		if u.is_dead() or not _outside_tower(u.global_position):
			continue
		var d: float = _flat(u.global_position - global_position).length()
		if d < best_d:
			best_d = d
			best = u
	return best


func _farm(target: Unit, delta: float) -> void:
	var to: Vector3 = _flat(target.global_position - global_position)
	if to.length() > farm_range:
		_walk_to(target.global_position, farm_range, delta)
		return
	_model.face(to)
	if _farm_cd > 0.0 or not farms:
		return
	# Last hit: strike when the hit kills, or when nobody else is softening the target.
	if target.hp > farm_damage and WaveLaner._nearest(friends, target.global_position, HELPER_RADIUS) != null:
		return
	_farm_cd = farm_interval
	_model.play_attack(farm_interval)
	if target.take_damage(farm_damage, false):
		cs += 1
		Log.event("farm", "opponent_last_hit", {"cs": cs})


## Steps toward `point` until `stop` from it, never into the allied tower range.
## Returns true when within `stop`.
func _walk_to(point: Vector3, stop: float, delta: float) -> bool:
	var to: Vector3 = _flat(point - global_position)
	var dist: float = to.length()
	if dist <= stop:
		return true
	var step: float = minf(move_speed * delta, dist - stop)
	var next: Vector3 = global_position + to * (step / dist)
	if _outside_tower(next) or not _outside_tower(global_position):
		global_position = next
	_model.face(to)
	return false


func _outside_tower(p: Vector3) -> bool:
	return _flat(p - allied_tower).length() > allied_tower_range + TOWER_MARGIN


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
