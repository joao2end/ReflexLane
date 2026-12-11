class_name CameraFollow
extends Node
## D-086 (replaces the fixed clearing view of D-074): LoL-style camera of the Kiting map.
## The isometric camera (D-003, fixed angle) keeps a focus point (ground point at the
## center of the view). Locked (default): the focus eases toward the player everywhere,
## no fixed view anywhere. toggle_camera_lock (Y, remappable) switches to the free camera:
## the focus stays put, the mouse at a screen edge pans it (edge pan, speed in
## res://data/camera_kiting.tres) and dragging with the middle button moves it. Holding
## center_camera (space, D-033) centers on the player while held; on release the focus
## stays where it is. The focus never leaves `bounds` shrunk by `margin`.
## Runs on physics frames (the player moves there too). No allocation per frame.

const ACTION_CENTER: StringName = &"center_camera"
const ACTION_TOGGLE: StringName = &"toggle_camera_lock"
const ACTION_DRAG: StringName = &"camera_drag"

var _cam: Camera3D
var _follow: Node3D
var _params: CameraKitingParams
## Camera position minus its focus point.
var _offset: Vector3 = Vector3.ZERO
var _focus: Vector3 = Vector3.ZERO
var _lo: Vector2 = Vector2.ZERO
var _hi: Vector2 = Vector2.ZERO
var _locked: bool = true
var _dragging: bool = false
## Test pointer (set_pointer_for_test): replaces the real mouse for the edge pan.
var _test_pointer: bool = false
var _pointer: Vector2 = Vector2.ZERO
var _pointer_view: Vector2 = Vector2.ZERO


## Adds the controller under `parent`. `home` is the ground point the camera frames now
## (it defines the camera offset); the camera then starts on the player.
static func attach(parent: Node, cam: Camera3D, follow: Node3D, home: Vector3, bounds: Rect2,
		margin: float) -> CameraFollow:
	var c: CameraFollow = CameraFollow.new()
	c.name = "CameraFollow"
	c._cam = cam
	c._follow = follow
	c._params = CameraKitingParams.load_default()
	c._offset = cam.position - home
	var inner: Rect2 = bounds.grow(-margin)
	if inner.size.x < 0.0 or inner.size.y < 0.0:
		inner = Rect2(bounds.get_center(), Vector2.ZERO)
	c._lo = inner.position
	c._hi = inner.end
	parent.add_child(c)
	c.snap()
	return c


func is_locked() -> bool:
	return _locked


func set_locked(locked: bool) -> void:
	_locked = locked
	_dragging = false


## Kept for older callers: true while the camera tracks the player.
func is_following() -> bool:
	return _locked or Input.is_action_pressed(ACTION_CENTER)


func set_pointer_for_test(pos: Vector2, view_size: Vector2) -> void:
	_test_pointer = true
	_pointer = pos
	_pointer_view = view_size


func clear_pointer_for_test() -> void:
	_test_pointer = false


## Jumps straight to the player (match start).
func snap() -> void:
	if _cam == null or _follow == null:
		return
	_focus = _clamped(_follow.global_position)
	_cam.position = _focus + _offset
	# Physics interpolation (bug "camera tremendo"): a jump is not smeared over a tick.
	_cam.reset_physics_interpolation()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_TOGGLE, false):
		set_locked(not _locked)
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and (mb.button_index == MOUSE_BUTTON_MIDDLE or event.is_action(ACTION_DRAG)):
		_dragging = mb.pressed and not _locked
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm == null or not _dragging:
		return
	if (mm.button_mask & MOUSE_BUTTON_MASK_MIDDLE) == 0 or _locked:
		_dragging = false
		return
	_drag_by(mm.relative)


func _physics_process(delta: float) -> void:
	if _cam == null or _follow == null:
		return
	if _locked or Input.is_action_pressed(ACTION_CENTER):
		var target: Vector3 = _clamped(_follow.global_position)
		_focus = _focus.lerp(target, 1.0 - exp(-_params.follow_rate * delta))
	else:
		_edge_pan(delta)
	_cam.position = _focus + _offset


func _edge_pan(delta: float) -> void:
	var pos: Vector2 = _pointer
	var view: Vector2 = _pointer_view
	if not _test_pointer:
		var vp: Viewport = get_viewport()
		view = vp.get_visible_rect().size
		pos = vp.get_mouse_position()
		if not get_window().has_focus():
			return
	if not Rect2(Vector2.ZERO, view).grow(0.5).has_point(pos):
		return
	var m: float = _params.edge_pan_margin_px
	var sx: float = 0.0
	var sy: float = 0.0
	if pos.x >= view.x - m:
		sx = 1.0
	elif pos.x <= m:
		sx = -1.0
	if pos.y <= m:
		sy = 1.0
	elif pos.y >= view.y - m:
		sy = -1.0
	if sx == 0.0 and sy == 0.0:
		return
	var b: Basis = _cam.global_transform.basis
	var right: Vector2 = Vector2(b.x.x, b.x.z).normalized()
	var up: Vector2 = Vector2(-b.z.x, -b.z.z).normalized()
	var dir: Vector2 = (right * sx + up * sy).normalized() * _params.edge_pan_speed * delta
	_focus = _clamped(_focus + Vector3(dir.x, 0.0, dir.y))


## Middle drag: the camera goes the way the mouse went, the ground under the pointer
## moving as far as the pointer did (times drag_sensitivity).
func _drag_by(rel: Vector2) -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var px: float = _cam.size / maxf(view.x if _cam.keep_aspect == Camera3D.KEEP_WIDTH else view.y, 1.0)
	var b: Basis = _cam.global_transform.basis
	var v: Vector3 = (b.x * rel.x - b.y * rel.y) * px * _params.drag_sensitivity
	var fwd: Vector3 = -b.z
	if absf(fwd.y) > 0.001:
		v -= fwd * (v.y / fwd.y)
	_focus = _clamped(_focus + Vector3(v.x, 0.0, v.z))


func _clamped(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, _lo.x, _hi.x), p.y, clampf(p.z, _lo.y, _hi.y))
