class_name CsCounter
extends RefCounted
## D-007: only the player's last hit counts as CS.

const SECONDS_PER_MINUTE: float = 60.0

var cs: int = 0


func register_kill(by_player: bool) -> void:
	if by_player:
		cs += 1


func cs_per_min(elapsed_seconds: float) -> float:
	if elapsed_seconds <= 0.0:
		return 0.0
	return float(cs) * SECONDS_PER_MINUTE / elapsed_seconds
