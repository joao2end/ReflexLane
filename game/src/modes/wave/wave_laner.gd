class_name WaveLaner
extends Node3D
## Enemy laner of the "deny" objective (Negar farm, D-012): a dummy that walks to
## the nearest living allied minion and last hits it (each kill adds to `cs`).
## It never steps into the allied tower range, so keeping the allied wave under
## our tower denies its farm. Not a target of the player in v1.

const MODEL: PackedScene = preload("res://assets/models/imp.glb")
const MODEL_SCALE: float = 0.8
const BODY_RADIUS: float = 0.4
## Waits for the last hit while other enemies are hurting the target (m).
const HELPER_RADIUS: float = 2.5
## Keeps this far outside the allied tower range (m).
const TOWER_MARGIN: float = 0.5

var cs: int = 0
var ai: bool = true
## Allied minions (shared array owned by the mode): what the laner farms.
var prey: Array[Unit] = []
## Enemy minions (its own team): when one is next to the target, it waits for the last hit.
var friends: Array[Unit] = []
var allied_tower: Vector3 = Vector3.ZERO
var allied_tower_range: float = 0.0
var move_speed: float = 3.5
var damage: float = 45.0
var attack_interval: float = 1.0
var attack_range: float = 1.6

var _cooldown: float = 0.0
var _model: UnitModel


func configure(p: WaveParams, allies: Array[Unit], enemies: Array[Unit], tower: Vector3, tower_range: float) -> void:
	prey = allies
	friends = enemies
	allied_tower = tower
	allied_tower_range = tower_range
	move_speed = p.laner_speed
	damage = p.laner_damage
	attack_interval = p.laner_attack_interval
	attack_range = p.laner_attack_range


func _ready() -> void:
	_model = UnitModel.attach(self, MODEL, Palette.TIME_INIMIGO, BODY_RADIUS)
	_model.model.scale = Vector3.ONE * MODEL_SCALE


func _physics_process(delta: float) -> void:
	if ai:
		_think(delta)
	_model.tick(delta)


func _think(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	var target: Unit = _nearest(prey, global_position, INF)
	if target == null:
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	var dist: float = to.length()
	if dist > attack_range:
		var step: float = minf(move_speed * delta, dist - attack_range)
		var next: Vector3 = global_position + to * (step / dist)
		if _outside_tower(next) or not _outside_tower(global_position):
			global_position = next
		_model.face(to)
		return
	_model.face(to)
	if _cooldown > 0.0:
		return
	# Last hit: strike when the hit kills, or when nobody else is softening the target.
	if target.hp > damage and _nearest(friends, target.global_position, HELPER_RADIUS) != null:
		return
	_cooldown = attack_interval
	_model.play_attack(attack_interval)
	if target.take_damage(damage, false):
		cs += 1
		Log.event("wave", "laner_last_hit", {"cs": cs})


func _outside_tower(p: Vector3) -> bool:
	return WaveObjectives.flat_distance(p, allied_tower) > allied_tower_range + TOWER_MARGIN


static func _nearest(list: Array[Unit], at: Vector3, radius: float) -> Unit:
	var best: Unit = null
	var best_d: float = radius
	for u: Unit in list:
		if u.is_dead():
			continue
		var d: float = WaveObjectives.flat_distance(u.global_position, at)
		if d <= best_d:
			best_d = d
			best = u
	return best
