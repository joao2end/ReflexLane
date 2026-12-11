class_name CameraFollow
extends Node
## D-074: the isometric camera (D-003, fixed angle) over a map larger than the screen.
## While the player is inside the home area (the central clearing) it frames the home
## point, as the fixed arena view always did; once she leaves it, the camera follows
## her. Holding center_camera (space, D-033) always centers on her. The focus (ground
## point at the center of the view, at the player's height) eases toward its target and
## stays inside `bounds` shrunk by `margin`. No allocation per frame.

const ACTION_CENTER: StringName = &"center_camera"
## Ease rate (1/s): the focus closes ~1 - e^(-RATE * t) of the gap in t seconds.
const RATE: float = 7.0
## Back to the home view only this far (m) inside the home area (no flicker on its edge).
const HOME_HYSTERESIS: float = 2.0

var _cam: Camera3D
var _follow: Node3D
## Camera position minus its focus point.
var _offset: Vector3 = Vector3.ZERO
var _home: Vector3 = Vector3.ZERO
var _home_area: Rect2 = Rect2()
var _lo: Vector2 = Vector2.ZERO
var _hi: Vector2 = Vector2.ZERO
var _following: bool = false


## Adds the follower under `parent`. `home` is the point the camera frames now and while
## the player stays inside `home_area` (x, z).
static func attach(parent: Node, cam: Camera3D, follow: Node3D, home: Vector3, home_area: Rect2,
		bounds: Rect2, margin: float) -> CameraFollow:
	var c: CameraFollow = CameraFollow.new()
	c.name = "CameraFollow"
	c._cam = cam
	c._follow = follow
	c._home = home
	c._home_area = home_area
	c._offset = cam.position - home
	var inner: Rect2 = bounds.grow(-margin)
	if inner.size.x < 0.0 or inner.size.y < 0.0:
		inner = Rect2(bounds.get_center(), Vector2.ZERO)
	c._lo = inner.position
	c._hi = inner.end
	parent.add_child(c)
	c.snap()
	return c


func is_following() -> bool:
	return _following


## Jumps straight to the current target (match start).
func snap() -> void:
	if _cam != null and _follow != null:
		_cam.position = _target()


func _process(delta: float) -> void:
	if _cam == null or _follow == null:
		return
	_cam.position = _cam.position.lerp(_target(), 1.0 - exp(-RATE * delta))


func _target() -> Vector3:
	var p: Vector3 = _follow.global_position
	var flat: Vector2 = Vector2(p.x, p.z)
	if _following:
		_following = not _home_area.grow(-HOME_HYSTERESIS).has_point(flat)
	else:
		_following = not _home_area.has_point(flat)
	var f: Vector3 = _home
	if _following or Input.is_action_pressed(ACTION_CENTER):
		f = Vector3(clampf(p.x, _lo.x, _hi.x), p.y, clampf(p.z, _lo.y, _hi.y))
	return f + _offset
