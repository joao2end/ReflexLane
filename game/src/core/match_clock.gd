class_name MatchClock
extends RefCounted
## D-008: a match lasts at most Rules.MAX_MATCH_SECONDS. Driven by tick(delta).

signal finished

var duration: float = Rules.MAX_MATCH_SECONDS
var elapsed: float = 0.0
var _over: bool = false


func tick(delta: float) -> void:
	if _over:
		return
	elapsed = minf(elapsed + delta, duration)
	if elapsed >= duration:
		_over = true
		finished.emit()


func remaining() -> float:
	return maxf(duration - elapsed, 0.0)


func is_over() -> bool:
	return _over
