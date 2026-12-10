class_name Minion
extends Unit
## Lane minion the player last hits (D-007). Marches along -x to its slot
## (stop_x) when `marching` is on. Set max_hp before add_child.

const BODY_RADIUS: float = 0.35
## Height of the Puglin model (puglin.manifest.json), used to place the health bar.
const BODY_HEIGHT: float = 0.95
const MODEL: PackedScene = preload("res://assets/models/puglin.glb")

var move_speed: float = 0.0
var stop_x: float = 0.0
var marching: bool = false


func body_radius() -> float:
	return BODY_RADIUS


func _body_height() -> float:
	return BODY_HEIGHT


func _build_visuals() -> void:
	_attach_model(MODEL, Palette.TIME_INIMIGO)


func _unit_physics(delta: float) -> void:
	if not marching or _dead:
		return
	var dx: float = stop_x - position.x
	if is_zero_approx(dx):
		return
	position.x += signf(dx) * minf(absf(dx), move_speed * delta)
