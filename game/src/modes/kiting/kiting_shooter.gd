class_name KitingShooter
extends KitingEnemy
## Kiting shooter (enemy_type "ranged", D-030). Walks until the player is within
## ranged_attack_range, then stops (it does not back away). Attacks in two steps:
## a windup of ranged_windup seconds (D-131: no ground line, only the attack animation
## toward the player) and then a projectile aimed at where the player is at the
## moment of firing. The mode owns the projectiles (signal fired).
## Model: the Imp (D-040/D-042), smaller and with a void tint to tell it apart.
## D-105: base of the Gosmento (KitingGooThrower) and the Atordoador (KitingStunner), which
## attack the same way (walk into range, telegraph, release at where she is) with their own
## numbers (_load_attack), tint, size and telegraph (_look).

## Emitted when the projectile is released: start point and aimed point (ground).
signal fired(from: Vector3, aim: Vector3)

const MODEL_SCALE: float = 0.85
## Line on the ground shown during the windup (length = attack range).
const TELEGRAPH_WIDTH: float = 0.12
const TELEGRAPH_HEIGHT: float = 0.03 # unused since D-131
const TELEGRAPH_ALPHA: float = 0.55
const TINT_ALPHA: float = 0.35
## D-138: the fan-out point stands at this fraction of the attack range; closer than this (m) it
## has arrived.
const SPREAD_RANGE_FRACTION: float = 0.85
const SPREAD_ARRIVED_M: float = 0.3
## D-105: a small glowing emblem floating over the head tells the ranged types apart at the
## Kiting camera distance (shooter: void diamond, Gosmento: goo drop, Atordoador: magenta ring).
const EMBLEM_NODE: String = "Emblem"
const EMBLEM_LIFT: float = 0.55
const EMBLEM_ENERGY: float = 2.2
const EMBLEM_SHOOTER: Mesh = preload("res://assets/models/emblemas/emblema_atirador.tres")
const EMBLEM_GOO: Mesh = preload("res://assets/models/emblemas/emblema_gosmento.tres")
const EMBLEM_STUNNER: Mesh = preload("res://assets/models/emblemas/emblema_atordoador.tres")

## enemy_type -> [tint material, telegraph line material, line mesh] (shared by every unit
## of that type; the mode prewarm lists them).
static var _looks: Dictionary = {}

var attack_range: float = 5.0
var windup: float = 0.7
var projectile_speed: float = 8.0
var projectile_radius: float = 0.3
## D-138: fanning out of a one-sided formation (target point, seconds left).
var _spread_to: Vector3 = Vector3.ZERO
var _spread_left: float = 0.0


func configure(p: EloParams, player: Player) -> void:
	super.configure(p, player)
	_load_attack(p)


## Attack numbers of this type (the shooter: ranged_*).
func _load_attack(p: EloParams) -> void:
	enemy_type = KitingRun.ENEMY_RANGED
	attack_cooldown = p.ranged_attack_cooldown
	attack_range = p.ranged_attack_range
	windup = p.ranged_windup
	projectile_speed = p.ranged_projectile_speed
	projectile_radius = p.ranged_projectile_radius


func _body_height() -> float:
	return BODY_HEIGHT * _model_scale() * size_mult


## D-134: the telegraph of this type (windup) times `mult`.
func _scale_windup(mult: float) -> void:
	windup *= mult


func _model_scale() -> float:
	return MODEL_SCALE


## Shared tint and telegraph materials (same objects every shooter uses; mode prewarm lists).
static func shared_materials() -> Array[Material]:
	return materials_for(KitingRun.ENEMY_RANGED)


## Shared tint, telegraph and emblem materials of `type` ("ranged", "goo" or "stunner").
static func materials_for(type: String) -> Array[Material]:
	var look: Array = _look(type)
	return [look[0] as Material, look[3] as Material]


## [tint color, tint alpha, telegraph color, telegraph width, emblem mesh] of each type (D-105:
## the Gosmento toxic green, the Atordoador electric magenta, both readable on the dark map).
static func _look_spec(type: String) -> Array:
	match type:
		KitingRun.ENEMY_GOO:
			return [Palette.PLANTA_BASE, 0.55, Palette.PLANTA_BASE, 0.16, EMBLEM_GOO]
		KitingRun.ENEMY_STUNNER:
			return [Palette.VAZIO_ACENTO, 0.5, Palette.VAZIO_ACENTO, 0.24, EMBLEM_STUNNER]
	return [Palette.VAZIO_BASE, TINT_ALPHA, Palette.TIME_INIMIGO, TELEGRAPH_WIDTH, EMBLEM_SHOOTER]


static func _look(type: String) -> Array:
	if _looks.has(type):
		return _looks[type]
	var spec: Array = _look_spec(type)
	var tint: Color = spec[0]
	tint.a = spec[1]
	# D-104: the tint rides on the team rim overlay (one material_overlay slot).
	var tint_mat: ShaderMaterial = UnitRim.overlay(Palette.TIME_INIMIGO, tint)
	var glow: Color = spec[0]
	var emblem_mat: StandardMaterial3D = Arena.material(glow, true)
	emblem_mat.emission_enabled = true
	emblem_mat.emission = glow
	emblem_mat.emission_energy_multiplier = EMBLEM_ENERGY
	var look: Array = [tint_mat, null, null, emblem_mat, spec[4]]
	_looks[type] = look
	return look


func _build_visuals() -> void:
	super._build_visuals()
	var look: Array = _look(enemy_type)
	_model.model.scale = Vector3.ONE * _model_scale() * size_mult
	for g: Node in _model.model.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).material_overlay = look[0] as Material
	var emblem: MeshInstance3D = MeshInstance3D.new()
	emblem.name = EMBLEM_NODE
	emblem.mesh = look[4] as Mesh
	emblem.material_override = look[3] as Material
	emblem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emblem.position = Vector3(0.0, _body_height() + EMBLEM_LIFT, 0.0)
	add_child(emblem)


## A dying shooter drops its telegraph (dead units skip _unit_physics).
func take_damage(amount: float, by_player: bool) -> bool:
	var killed: bool = super.take_damage(amount, by_player)
	if killed:
		_cancel_windup()
	return killed


func _cancel_windup() -> void:
	super._cancel_windup()


func _unit_physics(delta: float) -> void:
	if not active or passive or _dead or _player == null:
		if _windup_left >= 0.0:
			_cancel_windup()
		return
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	var to: Vector3 = _player.global_position - global_position
	to.y = 0.0
	var dist: float = to.length()
	if _windup_left >= 0.0:
		_tick_windup(delta, to)
		return
	# D-138: holding a formation (or channeling an escort blast): the formation drives it.
	if in_formation_control():
		_formation_physics(delta)
		return
	if _spread_left > 0.0:
		_spread_step(delta)
		return
	if dist > attack_range + RANGE_EPSILON:
		_chase(minf(move_speed * delta, dist - attack_range), delta)
	else:
		_model.face(to)
		if _cooldown_left <= 0.0 and not _player.is_stealthed() and _on_beat(delta):
			_windup_left = windup
			_model.play_attack(windup / ATTACK_HIT_FRACTION)
			_log_attack_start()


## The windup counts down facing her; at its end the shot leaves, aimed where she is now.
func _tick_windup(delta: float, to: Vector3) -> void:
	_model.face(to)
	_windup_left -= delta
	if _windup_left <= 0.0:
		_cancel_windup()
		_cooldown_left = attack_cooldown
		# Aim locks at the moment of firing: where the player is now.
		fired.emit(global_position, _player.global_position)


## D-138 barrier volley: winds up `seconds` together with the rest of the back rank, then fires.
func start_volley(seconds: float) -> void:
	_windup_left = seconds
	_model.play_attack(seconds / ATTACK_HIT_FRACTION)
	_log_attack_start()


## D-138: leaving a formation that came from one side (barrier, wedge), a shooter first fans out
## to her flank (ranged_spread_deg around her, at its range) before it starts shooting, so the
## shots do not all come along her escape line; it gives up after ranged_spread_max_s.
func _on_leave_formation() -> void:
	if formation_id != EnemyFormations.BARREIRA and formation_id != EnemyFormations.CUNHA:
		return
	var table: EnemyFormations = EnemyFormations.get_default()
	var her: Vector3 = _player.global_position
	var v: Vector3 = global_position - her
	v.y = 0.0
	if v.length_squared() < 0.0001:
		return
	var sgn: float = 1.0 if (get_index() % 2 == 0) else -1.0
	var a: float = atan2(v.z, v.x) + deg_to_rad(table.ranged_spread_deg) * sgn
	var r: float = attack_range * SPREAD_RANGE_FRACTION
	_spread_to = Vector3(her.x + cos(a) * r, her.y, her.z + sin(a) * r)
	_spread_left = table.ranged_spread_max_s


func reset_state() -> void:
	super.reset_state()
	_spread_left = 0.0


func _spread_step(delta: float) -> void:
	_spread_left -= delta
	var to: Vector3 = _spread_to - global_position
	to.y = 0.0
	var d: float = to.length()
	if d <= SPREAD_ARRIVED_M:
		_spread_left = 0.0
		return
	_walk_to(_spread_to, minf(move_speed * delta, d), delta)


## D-138: holding a formation slot, it stops once she is inside its attack range (and the slot
## would take it closer to her).
func _holds_range() -> bool:
	var to_her: Vector3 = _player.global_position - global_position
	to_her.y = 0.0
	if to_her.length() > attack_range:
		return false
	var to_slot: Vector3 = _slot - global_position
	to_slot.y = 0.0
	return to_slot.dot(to_her) > 0.0


## D-138: can join a volley now (alive, not already winding up, attack ready).
func volley_ready() -> bool:
	return not _dead and _windup_left < 0.0 and _cooldown_left <= 0.0
