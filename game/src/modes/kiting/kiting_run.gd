class_name KitingRun
extends RefCounted
## Pure rules of the Kiting mode (D-006, D-008, D-023, D-024, D-025). No scene, no nodes.

## D-030: the two Kiting enemy types.
const ENEMY_MELEE: String = "melee"
const ENEMY_RANGED: String = "ranged"
## Shooters in phase n (index n - 1); the rest of the phase is melee (D-024: n enemies).
const RANGED_PER_PHASE: Array[int] = [0, 0, 1, 1, 2]

## D-023: a hit restarts the current phase (same phase, enemies back to start).
signal phase_restarted(phase: int)
## Emitted once, only on win or time up.
signal ended(state: String)

const STATE_RUNNING: String = "running"
const STATE_WON: String = "won"
const STATE_TIME_UP: String = "time_up"

## D-025: any enemy damage counts as a hit.
const HIT_AUTO: String = "auto"
const HIT_PROJECTILE: String = "projectile"
const HIT_ABILITY: String = "ability"

## D-023: a hit restarts the current phase instead of ending the run.
const HIT_RESTARTS_PHASE: bool = true
## D-024: phase n has n enemies; clearing the phase with the max count wins.
const LAST_PHASE: int = Rules.KITING_MAX_ENEMIES

var elo: String
var phase: int = 1
var hits_taken: int = 0
var phase_restarts: int = 0
var state: String = STATE_RUNNING
var clock: MatchClock = MatchClock.new()


func _init(p_elo: String = "bronze", start_phase: int = 1, duration_s: float = Rules.MAX_MATCH_SECONDS) -> void:
	elo = p_elo
	clock.duration = duration_s
	phase = clampi(start_phase, 1, LAST_PHASE)


static func enemies_for_phase(p: int) -> int:
	return clampi(p, Rules.KITING_MIN_ENEMIES, Rules.KITING_MAX_ENEMIES)


## Enemy types of phase `p`, melee first then shooters (deterministic).
static func enemy_types_for_phase(p: int) -> Array[String]:
	var n: int = enemies_for_phase(p)
	var ranged: int = clampi(RANGED_PER_PHASE[clampi(p, 1, RANGED_PER_PHASE.size()) - 1], 0, n)
	var out: Array[String] = []
	for i: int in n:
		out.append(ENEMY_RANGED if i >= n - ranged else ENEMY_MELEE)
	return out


func enemy_count() -> int:
	return enemies_for_phase(phase)


func is_running() -> bool:
	return state == STATE_RUNNING


## `kind`: HIT_AUTO, HIT_PROJECTILE or HIT_ABILITY; all count the same (D-025).
func on_player_hit(_kind: String = HIT_AUTO) -> void:
	if not is_running():
		return
	hits_taken += 1
	if HIT_RESTARTS_PHASE:
		phase_restarts += 1
		phase_restarted.emit(phase)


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
