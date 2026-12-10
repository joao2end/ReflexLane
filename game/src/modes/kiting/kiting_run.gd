class_name KitingRun
extends RefCounted
## Pure rules of the Kiting mode (D-006, D-008). No scene, no nodes.

signal ended(state: String)

const STATE_RUNNING: String = "running"
const STATE_FAILED: String = "failed"
const STATE_WON: String = "won"
const STATE_TIME_UP: String = "time_up"

## Accepted readings (tests/CONTRATO_kiting_farm.md, "Leituras"). Change here.
## 1) Any hit taken ends the run as failed (instead of restarting the phase).
const HIT_ENDS_RUN: bool = true
## 2) Phase n has n enemies; clearing the phase with the max count wins.
const LAST_PHASE: int = Rules.KITING_MAX_ENEMIES

var elo: String
var phase: int = 1
var hits_taken: int = 0
var state: String = STATE_RUNNING
var clock: MatchClock = MatchClock.new()


func _init(p_elo: String = "bronze", start_phase: int = 1) -> void:
	elo = p_elo
	phase = clampi(start_phase, 1, LAST_PHASE)


static func enemies_for_phase(p: int) -> int:
	return clampi(p, Rules.KITING_MIN_ENEMIES, Rules.KITING_MAX_ENEMIES)


func enemy_count() -> int:
	return enemies_for_phase(phase)


func is_running() -> bool:
	return state == STATE_RUNNING


func on_player_hit() -> void:
	if not is_running():
		return
	hits_taken += 1
	if HIT_ENDS_RUN:
		_end(STATE_FAILED)


func on_phase_cleared() -> void:
	if not is_running():
		return
	if phase >= LAST_PHASE:
		_end(STATE_WON)
		return
	phase += 1


func tick(delta: float) -> void:
	if not is_running():
		return
	clock.tick(delta)
	if clock.is_over():
		_end(STATE_TIME_UP)


func _end(final_state: String) -> void:
	state = final_state
	ended.emit(state)
