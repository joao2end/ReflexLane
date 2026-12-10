class_name ObjectiveTracker
extends RefCounted
## D-050: an objective is met when its condition holds WITHOUT interruption for
## hold_seconds. Breaking it before that resets the count; once met it stays met.

signal met

var hold_seconds: float = 1.0
var held: float = 0.0
var _met: bool = false


func _init(hold: float = 1.0) -> void:
	hold_seconds = hold


func tick(delta: float, ok: bool) -> void:
	if _met:
		return
	if not ok:
		held = 0.0
		return
	held += maxf(delta, 0.0)
	if held > 0.0 and held >= hold_seconds:
		held = hold_seconds
		_met = true
		met.emit()


func progress() -> float:
	if _met:
		return 1.0
	if hold_seconds <= 0.0:
		return 0.0
	return clampf(held / hold_seconds, 0.0, 1.0)


func is_met() -> bool:
	return _met
