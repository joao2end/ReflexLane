class_name KitingRun
extends RefCounted
## Pure rules of the Kiting mode (D-006, D-008, D-023, D-024, D-025). No scene, no nodes.

## D-030: the Kiting enemy types; D-105 adds the Gosmento (goo puddles) and the Atordoador
## (stunning projectile).
const ENEMY_MELEE: String = "melee"
const ENEMY_RANGED: String = "ranged"
const ENEMY_GOO: String = "goo"
const ENEMY_STUNNER: String = "stunner"
## Fallback shooters in phase n (index n - 1) when the data has no list for a submode.
const RANGED_PER_PHASE: Array[int] = [0, 0, 1, 1, 2]

## D-096 submodes: Misto (today's Kiting), Range (only shooters), Melee (only melee) and
## Survivor (endless spawns, ends on death).
const SUBMODE_MISTO: String = "misto"
const SUBMODE_RANGE: String = "range"
const SUBMODE_MELEE: String = "melee"
const SUBMODE_SURVIVOR: String = "survivor"
const SUBMODES: Array[String] = [SUBMODE_MISTO, SUBMODE_RANGE, SUBMODE_MELEE, SUBMODE_SURVIVOR]

## D-023: a hit restarts the current phase (same phase, enemies back to start).
signal phase_restarted(phase: int)
## Emitted once, only on win or time up (Survivor: on death).
signal ended(state: String)
## D-134: the regulars of the phase are down; the boss of `phase` comes in.
signal boss_called(phase: int)

const STATE_RUNNING: String = "running"
const STATE_WON: String = "won"
const STATE_TIME_UP: String = "time_up"
## D-096: the Survivor ends when the heroine dies.
const STATE_DEAD: String = "dead"

## D-025: any enemy damage counts as a hit.
const HIT_AUTO: String = "auto"
const HIT_PROJECTILE: String = "projectile"
const HIT_ABILITY: String = "ability"

## D-023: a hit restarts the current phase instead of ending the run.
const HIT_RESTARTS_PHASE: bool = true
## D-024: phase n has n enemies; clearing the phase with the max count wins.
const LAST_PHASE: int = Rules.KITING_MAX_ENEMIES

## D-136: difficulty level played (Difficulty.levels()).
var level: String
## D-096: one of SUBMODES (unknown = misto).
var submode: String = SUBMODE_MISTO
var phase: int = 1
var hits_taken: int = 0
var phase_restarts: int = 0
var state: String = STATE_RUNNING
var clock: MatchClock = MatchClock.new()
## D-134: true while the boss of the phase is the last thing between the heroine and the
## next phase.
var _boss_stage: bool = false


func _init(p_level: String = Difficulty.DEFAULT_LEVEL, start_phase: int = 1, duration_s: float = Rules.MAX_MATCH_SECONDS,
		p_submode: String = SUBMODE_MISTO) -> void:
	level = p_level
	submode = p_submode if SUBMODES.has(p_submode) else SUBMODE_MISTO
	# D-096: the Survivor clock never runs out (elapsed = seconds survived).
	clock.duration = INF if is_survivor() else duration_s
	phase = clampi(start_phase, 1, LAST_PHASE)


func is_survivor() -> bool:
	return submode == SUBMODE_SURVIVOR


static func enemies_for_phase(p: int) -> int:
	return clampi(p, Rules.KITING_MIN_ENEMIES, Rules.KITING_MAX_ENEMIES)


## Enemy types of phase `p` (deterministic). D-105: the Misto and the Range read them from
## res://data/kiting_submodos.tres (phase_types); the Melee is all melee.
static func enemy_types_for_phase(p: int, p_submode: String = SUBMODE_MISTO) -> Array[String]:
	var n: int = enemies_for_phase(p)
	var sub: String = p_submode if p_submode == SUBMODE_RANGE or p_submode == SUBMODE_MELEE else SUBMODE_MISTO
	var table: Dictionary = KitingSubmodes.get_default().phase_types
	if sub != SUBMODE_MELEE and table.has(sub):
		var phases: Array = table[sub] as Array
		var idx: int = clampi(p, 1, LAST_PHASE) - 1
		if idx < phases.size():
			var listed: Array[String] = []
			for t: Variant in phases[idx] as Array:
				listed.append(str(t))
			return listed
	var ranged: int = clampi(RANGED_PER_PHASE[clampi(p, 1, RANGED_PER_PHASE.size()) - 1], 0, n)
	if p_submode == SUBMODE_RANGE:
		ranged = n
	elif p_submode == SUBMODE_MELEE:
		ranged = 0
	var out: Array[String] = []
	for i: int in n:
		out.append(ENEMY_RANGED if i >= n - ranged else ENEMY_MELEE)
	return out


## D-134: the boss type of phase `p` (res://data/kiting_submodos.tres, boss_types).
static func boss_type_for_phase(p: int, p_submode: String = SUBMODE_MISTO) -> String:
	var sub: String = p_submode if p_submode == SUBMODE_RANGE or p_submode == SUBMODE_MELEE else SUBMODE_MISTO
	var table: Dictionary = KitingSubmodes.get_default().boss_types
	if table.has(sub):
		var list: Array = table[sub] as Array
		var idx: int = clampi(p, 1, LAST_PHASE) - 1
		if idx < list.size():
			return str(list[idx])
	return enemy_types_for_phase(p, sub)[0]


func is_boss_stage() -> bool:
	return _boss_stage


## D-134: the regulars of the phase are down: the boss stage starts (the phase does not end).
func on_regulars_cleared() -> void:
	if not is_running() or is_survivor() or _boss_stage:
		return
	_boss_stage = true
	boss_called.emit(phase)


## D-134: the boss fell: the phase ends (next phase, or the win on the last one).
func on_boss_defeated() -> void:
	if not _boss_stage:
		return
	_boss_stage = false
	on_phase_cleared()


func enemy_count() -> int:
	return enemies_for_phase(phase)


func is_running() -> bool:
	return state == STATE_RUNNING


## `kind`: HIT_AUTO, HIT_PROJECTILE or HIT_ABILITY; all count the same (D-025).
func on_player_hit(_kind: String = HIT_AUTO) -> void:
	if not is_running():
		return
	hits_taken += 1
	if HIT_RESTARTS_PHASE and not is_survivor():
		# D-134: the whole phase restarts, the boss leaves with it.
		_boss_stage = false
		phase_restarts += 1
		phase_restarted.emit(phase)


## D-096: the Survivor heroine died (hp 0): the run ends. Nothing outside the Survivor.
func on_player_died() -> void:
	if not is_running() or not is_survivor():
		return
	_end(STATE_DEAD)


func on_phase_cleared() -> void:
	if not is_running() or is_survivor():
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
