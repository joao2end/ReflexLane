class_name WaveMinion
extends Unit
## Lane minion of the Wave Control mode (D-048). team "ally" walks from the
## allied tower toward the enemy one, "enemy" the other way. With `ai` on it
## locks on the nearest enemy minion within aggro range and hits it in melee;
## with nothing to fight it marches until minion_tower_stop from the enemy tower
## (inside its range: it "hits" the indestructible tower). The mode owns the
## lists of minions (`foes` is the other team's living list) and the geometry.

const TEAM_ALLY: String = "ally"
const TEAM_ENEMY: String = "enemy"
const BODY_RADIUS: float = 0.35
## Height of the Puglin model (puglin.manifest.json), used to place the health bar.
const BODY_HEIGHT: float = 0.95
const MODEL: PackedScene = preload("res://assets/models/puglin.glb")
## D-065: kinds. The siege minion ("cerco", the cannon) is a bigger, tougher Puglin.
const KIND_NORMAL: String = "normal"
const KIND_SIEGE: String = "cerco"
const SIEGE_SCALE: float = 1.4

var team: String = TEAM_ENEMY
## KIND_NORMAL or KIND_SIEGE (set before add_child; see make_siege).
var kind: String = KIND_NORMAL
var ai: bool = true
## Other team's living minions (shared array owned by the mode).
var foes: Array[Unit] = []
## Lane direction this minion walks (XZ, normalized) and the tower it walks to.
var lane_dir: Vector3 = Vector3.RIGHT
var goal_tower: Vector3 = Vector3.ZERO
var move_speed: float = 3.0
var damage: float = 10.0
var attack_interval: float = 1.2
var attack_range: float = 1.3
var aggro_range: float = 4.0
var tower_stop: float = 2.5

var _cooldown: float = 0.0


func configure(p: WaveParams, side: String, dir: Vector3, tower: Vector3, enemies: Array[Unit]) -> void:
	team = side
	lane_dir = dir
	goal_tower = tower
	foes = enemies
	max_hp = p.minion_max_hp
	move_speed = p.minion_speed
	damage = p.minion_damage
	attack_interval = p.minion_attack_interval
	attack_range = p.minion_attack_range
	aggro_range = p.minion_aggro_range
	tower_stop = p.minion_tower_stop


## Turns this minion into a siege minion (call after configure, before add_child).
func make_siege(hp: float, dmg: float, range_m: float, interval: float) -> void:
	kind = KIND_SIEGE
	max_hp = hp
	damage = dmg
	attack_range = range_m
	attack_interval = interval


func is_siege() -> bool:
	return kind == KIND_SIEGE


func body_radius() -> float:
	return BODY_RADIUS * SIEGE_SCALE if is_siege() else BODY_RADIUS


func _body_height() -> float:
	return BODY_HEIGHT * SIEGE_SCALE if is_siege() else BODY_HEIGHT


func _team_color() -> Color:
	return Palette.TIME_ALIADO if team == TEAM_ALLY else Palette.TIME_INIMIGO


func _build_visuals() -> void:
	_attach_model(MODEL, _team_color())
	if is_siege():
		_model.model.scale = Vector3.ONE * SIEGE_SCALE
	_model.face(lane_dir)


## Team colored bar (the base class draws every bar in the enemy color).
func _build_health_bar() -> void:
	_bar = HealthBar.attach(self, _body_height() + BAR_OFFSET, _team_color())


func _unit_physics(delta: float) -> void:
	if not ai or _dead:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	var target: Unit = _nearest_foe()
	if target != null:
		var to: Vector3 = target.global_position - global_position
		to.y = 0.0
		var dist: float = to.length()
		if dist > attack_range:
			_step(to, dist - attack_range, delta)
			return
		_model.face(to)
		if _cooldown <= 0.0:
			_cooldown = attack_interval
			_model.play_attack(attack_interval)
			target.take_damage(damage, false)
		return
	var to_tower: Vector3 = goal_tower - global_position
	to_tower.y = 0.0
	var left: float = to_tower.length() - tower_stop
	if left > 0.0:
		_step(to_tower, left, delta)
	elif _cooldown <= 0.0:
		# Hits the tower (towers are not destroyed in this mode).
		_cooldown = attack_interval
		_model.face(to_tower)
		_model.play_attack(attack_interval)


func _step(to: Vector3, max_step: float, delta: float) -> void:
	var len: float = to.length()
	if len <= 0.0:
		return
	var step: float = minf(move_speed * delta, max_step)
	global_position += to * (step / len)
	_model.face(to)


func _nearest_foe() -> Unit:
	var best: Unit = null
	var best_d: float = aggro_range
	var at: Vector3 = global_position
	for u: Unit in foes:
		if u.is_dead():
			continue
		var d: float = Vector2(u.global_position.x - at.x, u.global_position.z - at.z).length()
		if d <= best_d:
			best_d = d
			best = u
	return best
