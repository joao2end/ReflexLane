class_name Minion
extends Unit
## Lane minion the player last hits (D-007). Marches along -x to its slot
## (stop_x) when `marching` is on. Set max_hp before add_child.

const BODY_RADIUS: float = 0.35
const BODY_HEIGHT: float = 0.9

static var _mesh: CapsuleMesh
static var _material: StandardMaterial3D

var move_speed: float = 0.0
var stop_x: float = 0.0
var marching: bool = false


func body_radius() -> float:
	return BODY_RADIUS


func _body_height() -> float:
	return BODY_HEIGHT


func _build_visuals() -> void:
	if _mesh == null:
		_mesh = Arena.capsule(BODY_RADIUS, BODY_HEIGHT)
		_material = Arena.material(Palette.TIME_INIMIGO)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _mesh
	body.material_override = _material
	body.position = Vector3(0.0, BODY_HEIGHT * 0.5, 0.0)
	add_child(body)


func _unit_physics(delta: float) -> void:
	if not marching or _dead:
		return
	var dx: float = stop_x - position.x
	if is_zero_approx(dx):
		return
	position.x += signf(dx) * minf(absf(dx), move_speed * delta)
