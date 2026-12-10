class_name Player
extends Node3D
## Player champion (placeholder). Right click (action move_command, D-004) on
## the ground moves; on a target attacks it; S (action stop, D-033) stops.
## Stats come from EloParams.

## `kind`: "auto" | "projectile" | "ability" (D-025, see KitingRun.HIT_*).
signal hit_taken(amount: float, kind: String)
signal attack_landed(target: Unit)

const BODY_RADIUS: float = 0.4
const BODY_HEIGHT: float = 1.4
## How close (m, on the ground) a right click must be to a unit to target it.
const PICK_RADIUS: float = 1.2
const ARRIVE_EPSILON: float = 0.05
const MARKER_WIDTH: float = 0.08
const MARKER_HEIGHT: float = 0.02
const ACTION_MOVE: StringName = &"move_command"
const ACTION_STOP: StringName = &"stop"
const HIT_KIND_AUTO: String = "auto"

var max_hp: float = 1.0
var hp: float = 1.0
var move_speed: float = 0.0
var attack_damage: float = 0.0
var attack_range: float = 0.0
var attack_cooldown: float = 1.0
## Units that can be targeted by a right click (shared array owned by the mode).
var targets: Array[Unit] = []

var _move_target: Vector3 = Vector3.ZERO
var _moving: bool = false
var _attack_target: Unit = null
var _cooldown_left: float = 0.0
var _hits_taken: int = 0
var _pending_response: bool = false
var _active: bool = true
## Seconds left in which hits are ignored (grace after a phase restart).
var _invulnerable_left: float = 0.0

@onready var _body: MeshInstance3D = $Body
@onready var _marker: MeshInstance3D = $RangeMarker


func _ready() -> void:
	_body.mesh = Arena.capsule(BODY_RADIUS, BODY_HEIGHT)
	_body.material_override = Arena.material(Palette.AGUA_BASE)
	_body.position = Vector3(0.0, BODY_HEIGHT * 0.5, 0.0)
	_marker.material_override = Arena.material(Palette.ALCANCE, true)
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.position = Vector3(0.0, MARKER_HEIGHT, 0.0)


func configure(p: EloParams) -> void:
	max_hp = p.player_max_hp
	hp = max_hp
	move_speed = p.player_move_speed
	attack_damage = p.player_attack_damage
	attack_range = p.player_attack_range
	attack_cooldown = p.player_attack_cooldown
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = attack_range - MARKER_WIDTH
	ring.outer_radius = attack_range
	_marker.mesh = ring
	_marker.visible = p.show_range_markers


func set_active(active: bool) -> void:
	_active = active
	if not active:
		_moving = false
		_attack_target = null


## Cancels movement and the attack target (action stop, D-033).
func stop() -> void:
	_moving = false
	_attack_target = null


## Back to the phase start state (D-037): position, full hp, no target or
## pending move. Hit count and invulnerability are kept.
func reset_to(pos: Vector3) -> void:
	position = Vector3(pos.x, 0.0, pos.z)
	hp = max_hp
	_moving = false
	_attack_target = null
	_cooldown_left = 0.0
	_pending_response = false


## Ignores enemy hits for `seconds` (e.g. right after a phase restart).
func grant_invulnerability(seconds: float) -> void:
	_invulnerable_left = maxf(_invulnerable_left, seconds)


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


func get_hits_taken() -> int:
	return _hits_taken


func command_move(point: Vector3) -> void:
	if not _active:
		return
	_attack_target = null
	_move_target = Vector3(point.x, 0.0, point.z)
	_moving = true
	_pending_response = true


## Walks into range of `target` and attacks it (same as right clicking it).
func command_attack(target: Unit) -> void:
	if not _active or target == null or target.is_dead():
		return
	_attack_target = target
	_moving = false
	_pending_response = true


## Called by any enemy damage that lands: auto attack, projectile or ability (D-025).
func take_hit(amount: float, source: String, kind: String = HIT_KIND_AUTO) -> void:
	if not _active or is_invulnerable():
		return
	_hits_taken += 1
	hp = maxf(hp - amount, 0.0)
	Log.event("combat", "hit_taken", {"by": source, "dmg": amount, "hp": hp, "kind": kind})
	hit_taken.emit(amount, kind)


## Uses _input (not _unhandled_input) so overlay UI never swallows move orders;
## the HUD has no clickable controls.
func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed(ACTION_STOP):
		PerfProbe.mark_input(ACTION_STOP)
		stop()
		PerfProbe.mark_response(ACTION_STOP)
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed(ACTION_MOVE):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var origin: Vector3 = cam.project_ray_origin(mb.position)
	var dir: Vector3 = cam.project_ray_normal(mb.position)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)
	if hit == null:
		return
	var point: Vector3 = hit
	PerfProbe.mark_input(ACTION_MOVE)
	var target: Unit = _pick_target(point)
	if target != null:
		command_attack(target)
	else:
		command_move(point)
	get_viewport().set_input_as_handled()


func _pick_target(point: Vector3) -> Unit:
	var best: Unit = null
	var best_d: float = PICK_RADIUS
	for u: Unit in targets:
		if u.is_dead():
			continue
		var d: float = Vector2(u.global_position.x - point.x, u.global_position.z - point.z).length()
		if d <= best_d:
			best_d = d
			best = u
	return best


func _physics_process(delta: float) -> void:
	if not _active:
		return
	if _invulnerable_left > 0.0:
		_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	if _pending_response:
		_pending_response = false
		PerfProbe.mark_response(ACTION_MOVE)
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _attack_target != null:
		if not is_instance_valid(_attack_target) or _attack_target.is_dead():
			_attack_target = null
		else:
			var to: Vector3 = _attack_target.global_position - global_position
			to.y = 0.0
			if to.length() <= attack_range:
				if _cooldown_left <= 0.0:
					_attack()
			else:
				_step_towards(_attack_target.global_position, delta)
			return
	if _moving and _step_towards(_move_target, delta):
		_moving = false


## Moves toward `point` on the ground; returns true when arrived.
func _step_towards(point: Vector3, delta: float) -> bool:
	var to: Vector3 = point - global_position
	to.y = 0.0
	var dist: float = to.length()
	if dist <= ARRIVE_EPSILON:
		return true
	var step: float = move_speed * delta
	if step >= dist:
		global_position += to
		return true
	global_position += to * (step / dist)
	return false


func _attack() -> void:
	var target: Unit = _attack_target
	_cooldown_left = attack_cooldown
	Log.event("combat", "player_attack_landed", {"target": str(target.name), "dmg": attack_damage})
	attack_landed.emit(target)
	target.take_damage(attack_damage, true)
