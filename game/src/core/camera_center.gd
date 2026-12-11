class_name CameraCenter
extends Node
## D-033: while the center_camera action (space) is held, the isometric camera
## (D-003) follows the player; on release it goes back to the fixed arena view.

const ACTION_CENTER: StringName = &"center_camera"

var _cam: Camera3D
var _follow: Node3D
var _home: Vector3 = Vector3.ZERO
var _offset: Vector3 = Vector3.ZERO
var _centered: bool = false


## Adds the helper under `parent`. `home` is the arena point the camera frames by default.
static func attach(parent: Node, cam: Camera3D, follow: Node3D, home: Vector3) -> CameraCenter:
	var c: CameraCenter = CameraCenter.new()
	c.name = "CameraCenter"
	c._cam = cam
	c._follow = follow
	c._home = home
	c._offset = cam.position - home
	parent.add_child(c)
	return c


func is_centered() -> bool:
	return _centered


## Physics frames (the player moves there too): with physics interpolation the drawn camera
## stays as smooth as the drawn player. Pressing or releasing jumps without smearing.
func _physics_process(_delta: float) -> void:
	if _cam == null or _follow == null:
		return
	var held: bool = Input.is_action_pressed(ACTION_CENTER)
	if held:
		var p: Vector3 = _follow.global_position
		_cam.position = Vector3(p.x, _home.y, p.z) + _offset
	elif _centered:
		_cam.position = _home + _offset
	if held != _centered:
		_cam.reset_physics_interpolation()
	_centered = held
