class_name KitingShooter
extends KitingEnemy
## Kiting shooter (enemy_type "ranged", D-030). Walks until the player is within
## ranged_attack_range, then stops (it does not back away). Attacks in two steps:
## a telegraph of ranged_windup seconds (child Telegraph: a line on the ground
## toward the player) and then a projectile aimed at where the player is at the
## moment of firing. The mode owns the projectiles (signal fired).
## Model: the Imp (D-040/D-042), smaller and with a void tint to tell it apart.

## Emitted when the projectile is released: start point and aimed point (ground).
signal fired(from: Vector3, aim: Vector3)

const MODEL_SCALE: float = 0.85
## Line on the ground shown during the windup (length = attack range).
const TELEGRAPH_WIDTH: float = 0.12
const TELEGRAPH_HEIGHT: float = 0.03
const TELEGRAPH_ALPHA: float = 0.55
const TINT_ALPHA: float = 0.35
const TELEGRAPH_NODE: String = "Telegraph"

static var _tint_material: ShaderMaterial
static var _line_mesh: BoxMesh
static var _line_material: StandardMaterial3D

var attack_range: float = 5.0
var windup: float = 0.7
var projectile_speed: float = 8.0
var projectile_radius: float = 0.3

var _telegraph: Node3D


func configure(p: EloParams, player: Player) -> void:
	super.configure(p, player)
	enemy_type = KitingRun.ENEMY_RANGED
	attack_cooldown = p.ranged_attack_cooldown
	attack_range = p.ranged_attack_range
	windup = p.ranged_windup
	projectile_speed = p.ranged_projectile_speed
	projectile_radius = p.ranged_projectile_radius


func _body_height() -> float:
	return BODY_HEIGHT * MODEL_SCALE


## Shared tint and telegraph materials (same objects every shooter uses; mode prewarm lists).
static func shared_materials() -> Array[Material]:
	_ensure_shared()
	return [_tint_material, _line_material]


static func _ensure_shared() -> void:
	if _tint_material != null:
		return
	var tint: Color = Palette.VAZIO_BASE
	tint.a = TINT_ALPHA
	# D-104: the void tint rides on the team rim overlay (one material_overlay slot).
	_tint_material = UnitRim.overlay(Palette.TIME_INIMIGO, tint)
	var line: Color = Palette.TIME_INIMIGO
	line.a = TELEGRAPH_ALPHA
	_line_material = Arena.material(line, true)
	_line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mesh = BoxMesh.new()
	_line_mesh.size = Vector3(TELEGRAPH_WIDTH, TELEGRAPH_HEIGHT, 1.0)


func _build_visuals() -> void:
	super._build_visuals()
	_ensure_shared()
	_model.model.scale = Vector3.ONE * MODEL_SCALE
	for g: Node in _model.model.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).material_overlay = _tint_material
	_telegraph = Node3D.new()
	_telegraph.name = TELEGRAPH_NODE
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _line_mesh
	mi.material_override = _line_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Unit box along +Z from the shooter, stretched to the attack range.
	mi.position = Vector3(0.0, TELEGRAPH_HEIGHT, attack_range * 0.5)
	mi.scale = Vector3(1.0, 1.0, attack_range)
	_telegraph.add_child(mi)
	_telegraph.visible = false
	add_child(_telegraph)


## A dying shooter drops its telegraph (dead units skip _unit_physics).
func take_damage(amount: float, by_player: bool) -> bool:
	var killed: bool = super.take_damage(amount, by_player)
	if killed:
		_cancel_windup()
	return killed


func _cancel_windup() -> void:
	super._cancel_windup()
	if _telegraph != null:
		_telegraph.visible = false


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
		_aim_telegraph(to)
		_model.face(to)
		_windup_left -= delta
		if _windup_left <= 0.0:
			_cancel_windup()
			_cooldown_left = attack_cooldown
			# Aim locks at the moment of firing: where the player is now.
			fired.emit(global_position, _player.global_position)
		return
	if dist > attack_range + RANGE_EPSILON:
		_chase(minf(move_speed * delta, dist - attack_range), delta)
	else:
		_model.face(to)
		if _cooldown_left <= 0.0 and not _player.is_stealthed() and _on_beat(delta):
			_windup_left = windup
			_aim_telegraph(to)
			_telegraph.visible = true
			_model.play_attack(windup / ATTACK_HIT_FRACTION)
			_log_attack_start()


func _aim_telegraph(to: Vector3) -> void:
	if Vector2(to.x, to.z).length_squared() > RANGE_EPSILON * RANGE_EPSILON:
		_telegraph.rotation.y = atan2(to.x, to.z)
