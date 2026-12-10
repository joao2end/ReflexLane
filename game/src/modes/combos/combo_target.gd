class_name ComboTarget
extends Unit
## Passive drill target of the Combos mode (D-049): never moves nor attacks;
## takes the kit's crowd control like any Unit. reset_to() puts it back between attempts.

const BODY_RADIUS: float = 0.45
## Height of the Imp model (imp.manifest.json), used to place the health bar.
const BODY_HEIGHT: float = 1.7
const MODEL: PackedScene = preload("res://assets/models/imp.glb")


func body_radius() -> float:
	return BODY_RADIUS


func _body_height() -> float:
	return BODY_HEIGHT


func _build_visuals() -> void:
	_attach_model(MODEL, Palette.TIME_INIMIGO)


## Back to `pos` with full hp, no knockback and no stun.
func reset_to(pos: Vector3) -> void:
	_knock_total = 0.0
	_knock_elapsed = 0.0
	_knock_stun = 0.0
	_stun_left = 0.0
	if _stun_mark != null:
		_stun_mark.visible = false
	position = Vector3(pos.x, 0.0, pos.z)
	hp = max_hp
