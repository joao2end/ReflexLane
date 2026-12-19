class_name ClickFeedback
extends Node3D
## D-155: MOBA-style command feedback of the match. (1) The click marker on the ground: when the
## Player accepts a mouse order (signal order_marked) a small translucent marker appears at the
## clicked point, sitting on the relief (get_ground_height, D-117), and shrinks and fades in
## marker_duration_s. Move = leaf-green double ring; attack = warm red diamond with corner ticks,
## following the enemy when the order has a target. One marker at a time, from a pool built up
## front (no node per click, no allocation per frame, D-002); no collider, no Control, no shadow.
## (2) The game cursor during the match: "alvo" over an enemy the right click would attack
## (Player.pick_target_at_screen, same rule as the click) and while attack-move is armed;
## "padrao" otherwise, on pause (D-102) and when the mode leaves the tree.
## Contract: tests/CONTRATO_cursor_d155.md.

const KIND_MOVE: String = "mover"
const KIND_ATTACK: String = "ataque"
const NODE_NAME: String = "ClickFeedback"
## Marker texture side (px) and the shapes, as fractions of the side.
const TEXTURE_SIZE: int = 128
const OUTLINE_PX: float = 4.0
const MOVE_RINGS: PackedFloat32Array = [0.40, 0.22]
const MOVE_RING_HALF_WIDTH: float = 0.035
const ATTACK_DIAMOND: float = 0.30
const ATTACK_DIAMOND_HALF_WIDTH: float = 0.045
const ATTACK_TICK_FROM: float = 0.36
const ATTACK_TICK_TO: float = 0.45
const ATTACK_TICK_HALF_WIDTH: float = 0.035
const ATTACK_DOT: float = 0.07
## Mouse-over target check while the mouse stays still (enemies move under it), in seconds.
const HOVER_RECHECK_S: float = 0.1
## Draw over everything transparent (marker stays visible on a slope or under the heroine's feet).
const RENDER_PRIORITY: int = 10

static var _painted: Dictionary = {}
static var _paint_mutex: Mutex = Mutex.new()

var _params: ClickFeedbackParams
var _player: Player
var _ground_height: Callable
var _pool: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _colors: Array[Color] = []
var _active: int = -1
var _kind: String = ""
var _target: Node3D
var _point: Vector3 = Vector3.ZERO
var _time_left: float = 0.0
var _scale: float = 1.0
var _color: Color = Color.TRANSPARENT
var _mouse: Vector2 = Vector2.ZERO
var _has_mouse: bool = false
var _hovering_enemy: bool = false
var _recheck_left: float = 0.0
var _cursor_state: String = GameCursor.STATE_DEFAULT


## Builds the feedback under `mode`, listening to the player's mouse orders.
static func attach(mode: Node, player: Player, ground_height: Callable) -> ClickFeedback:
	var f: ClickFeedback = ClickFeedback.new()
	f.name = NODE_NAME
	f._player = player
	f._ground_height = ground_height
	mode.add_child(f)
	return f


func _init() -> void:
	_params = ClickFeedbackParams.get_default()
	var imgs: Array[Image] = prepaint(_params)
	var move_img: Image = imgs[0]
	var attack_img: Image = imgs[1]
	_add_marker("MoveMarker", ImageTexture.create_from_image(move_img), _params.cor_mover)
	_add_marker("AttackMarker", ImageTexture.create_from_image(attack_img), _params.cor_ataque)


## D-160: the two marker images for `params`, painted once and kept (the loading screen paints
## them on a worker thread, so the match entry does not). Safe off the main thread.
static func prepaint(params: ClickFeedbackParams) -> Array[Image]:
	var key: String = "%s|%s|%s" % [params.cor_mover.to_html(), params.cor_ataque.to_html(), params.cor_contorno.to_html()]
	_paint_mutex.lock()
	var got: Variant = _painted.get(key)
	_paint_mutex.unlock()
	if got != null:
		return got
	var imgs: Array[Image] = [
		GameCursor.paint(TEXTURE_SIZE, _move_sdf, params.cor_mover, params.cor_contorno, OUTLINE_PX),
		GameCursor.paint(TEXTURE_SIZE, _attack_sdf, params.cor_ataque, params.cor_contorno, OUTLINE_PX),
	]
	_paint_mutex.lock()
	_painted[key] = imgs
	_paint_mutex.unlock()
	return imgs


func _add_marker(marker_name: String, tex: Texture2D, color: Color) -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.render_priority = RENDER_PRIORITY
	mat.albedo_texture = tex
	mat.albedo_color = Color.WHITE
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2.ONE * (_params.marker_radius_m * 2.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = marker_name
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	_pool.append(mi)
	_materials.append(mat)
	_colors.append(color)


func _ready() -> void:
	set_as_top_level(true)
	if _player != null:
		_player.order_marked.connect(_on_order_marked)
	set_process(true)


func _exit_tree() -> void:
	_cursor_state = GameCursor.STATE_DEFAULT
	GameCursor.reset_to_default()


func _notification(what: int) -> void:
	# D-102: the pause disables every child of the mode; the cursor goes back to the default.
	if what == NOTIFICATION_DISABLED:
		_cursor_state = GameCursor.STATE_DEFAULT
		GameCursor.apply(GameCursor.STATE_DEFAULT)
	elif what == NOTIFICATION_ENABLED:
		_recheck_left = 0.0


## The marker nodes, built up front (one per kind).
func get_pool() -> Array:
	return _pool.duplicate()


func show_move(point: Vector3) -> void:
	_show(0, KIND_MOVE, point, null)


func show_attack(point: Vector3, target: Node3D = null) -> void:
	_show(1, KIND_ATTACK, point, target)


func is_marker_visible() -> bool:
	return _active >= 0


func get_marker_kind() -> String:
	return _kind


func get_marker_position() -> Vector3:
	return _pool[_active].global_position if _active >= 0 else _point


func get_marker_target() -> Node3D:
	return _target if _active >= 0 and is_instance_valid(_target) else null


func get_marker_time_left() -> float:
	return _time_left if _active >= 0 else 0.0


func get_marker_scale() -> float:
	return _scale if _active >= 0 else 0.0


func get_marker_color() -> Color:
	return _color


func get_active_count() -> int:
	return 1 if _active >= 0 else 0


## The cursor state the match asks for (applied to GameCursor while the mode plays).
func get_cursor_state() -> String:
	return _cursor_state


func _on_order_marked(kind: String, point: Vector3, target: Node3D) -> void:
	if not CursorSettings.is_marker_enabled():
		return
	if kind == KIND_ATTACK:
		# D-075: an enemy hidden by the fog of war is never revealed by the marker (the
		# attack-move of D-053 may pick one far away): the marker stays on the clicked point.
		var shown: Node3D = target if is_instance_valid(target) and target.is_visible_in_tree() else null
		show_attack(point, shown)
	else:
		show_move(point)


func _show(index: int, kind: String, point: Vector3, target: Node3D) -> void:
	if _active >= 0 and _active != index:
		_pool[_active].visible = false
	_active = index
	_kind = kind
	_target = target
	_point = point
	_time_left = _params.marker_duration_s
	_pool[index].visible = true
	_update_marker()


func _input(event: InputEvent) -> void:
	# Motion and clicks both say where the mouse is (never consumed here).
	var mouse: InputEventMouse = event as InputEventMouse
	if mouse == null:
		return
	_mouse = mouse.position
	_has_mouse = true
	_check_hover()


func _check_hover() -> void:
	_recheck_left = HOVER_RECHECK_S
	_hovering_enemy = _has_mouse and _player != null and _player.pick_target_at_screen(_mouse) != null


func _process(delta: float) -> void:
	if _active >= 0:
		_time_left -= delta
		if _time_left <= 0.0:
			_hide_marker()
		else:
			_update_marker()
	if _has_mouse:
		_recheck_left -= delta
		if _recheck_left <= 0.0:
			_check_hover()
	var armed: bool = _player != null and _player.is_attack_move_armed()
	var want: String = GameCursor.STATE_TARGET if armed or _hovering_enemy else GameCursor.STATE_DEFAULT
	if want != _cursor_state or GameCursor.get_applied_state() != want:
		_cursor_state = want
		GameCursor.apply(want)


func _hide_marker() -> void:
	if _active >= 0:
		_pool[_active].visible = false
	_active = -1
	_kind = ""
	_target = null
	_time_left = 0.0
	_color = Color.TRANSPARENT


func _update_marker() -> void:
	var dur: float = maxf(_params.marker_duration_s, 0.001)
	var t: float = clampf(1.0 - _time_left / dur, 0.0, 1.0)
	_scale = lerpf(1.0, _params.marker_end_scale, t)
	var at: Vector3 = _point
	if is_instance_valid(_target) and _target.is_inside_tree():
		at = _target.global_position
		_point = at
	var y: float = float(_ground_height.call(at.x, at.z)) if _ground_height.is_valid() else at.y
	var mi: MeshInstance3D = _pool[_active]
	mi.global_position = Vector3(at.x, y + _params.marker_lift_m, at.z)
	mi.scale = Vector3.ONE * _scale
	_color = _colors[_active]
	_color.a = _params.marker_alpha * (1.0 - t * t)
	var white: Color = Color.WHITE
	white.a = _color.a
	_materials[_active].albedo_color = white


static func _move_sdf(at: Vector2) -> float:
	var q: Vector2 = at - Vector2.ONE * (TEXTURE_SIZE * 0.5)
	var d: float = INF
	for r: float in MOVE_RINGS:
		d = minf(d, absf(q.length() - r * TEXTURE_SIZE) - MOVE_RING_HALF_WIDTH * TEXTURE_SIZE)
	return d


static func _attack_sdf(at: Vector2) -> float:
	var q: Vector2 = at - Vector2.ONE * (TEXTURE_SIZE * 0.5)
	var side: float = TEXTURE_SIZE
	var diamond: float = (absf(q.x) + absf(q.y)) * 0.70710678
	var d: float = absf(diamond - ATTACK_DIAMOND * side * 0.70710678) - ATTACK_DIAMOND_HALF_WIDTH * side
	d = minf(d, (absf(q.x) + absf(q.y)) * 0.70710678 - ATTACK_DOT * side)
	for dir: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		d = minf(d, GameCursor.segment_sdf(q, dir * ATTACK_TICK_FROM * side, dir * ATTACK_TICK_TO * side,
			ATTACK_TICK_HALF_WIDTH * side))
	return d
