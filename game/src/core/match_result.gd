class_name MatchResult
extends RefCounted
## D-009/D-036/D-047: what a finished match produced, as a plain Dictionary the
## result screen shows. Pure functions; the rating always comes from EloScore.

const MODE_FARM: String = "farm"
const MODE_KITING: String = "kiting"
const MODE_WAVE: String = "wave"
const MODE_COMBOS: String = "combos"
const MODE_REFLEXO: String = "reflexo"
const SECONDS_PER_MINUTE: float = 60.0


## D-065: `objectives` = the Farm objectives at the end (id, name, done, failed, ...).
static func farm(elo_played: String, cs: int, seconds: float, hp_ratio: float, objectives: Array = []) -> Dictionary:
	var cpm: float = 0.0
	if seconds > 0.0:
		cpm = float(cs) / (seconds / SECONDS_PER_MINUTE)
	return {
		"mode": MODE_FARM,
		"elo_played": elo_played,
		"seconds": seconds,
		"cs": cs,
		"cs_per_min": cpm,
		"hp_ratio": hp_ratio,
		"rating": EloScore.rate(cpm, hp_ratio, seconds),
		"objectives": objectives.duplicate(true),
	}


static func kiting(elo_played: String, state: String, phases_cleared: int, restarts: int, seconds: float) -> Dictionary:
	return {
		"mode": MODE_KITING,
		"elo_played": elo_played,
		"seconds": seconds,
		"state": state,
		"phases_cleared": phases_cleared,
		"restarts": restarts,
		"rating": EloScore.rate_kiting(phases_cleared, restarts, seconds),
	}


static func wave(elo_played: String, objective: String, met: bool, seconds: float) -> Dictionary:
	return {
		"mode": MODE_WAVE,
		"elo_played": elo_played,
		"objective": objective,
		"met": met,
		"seconds": seconds,
		"rating": EloScore.rate_wave(1 if met else 0, 1, seconds),
	}


## D-049: hit_rate = successes / attempts (0 without attempts).
static func combos(elo_played: String, exercise: String, attempts: int, successes: int,
		avg_seconds: float, seconds: float) -> Dictionary:
	var hit_rate: float = float(successes) / float(attempts) if attempts > 0 else 0.0
	return {
		"mode": MODE_COMBOS,
		"elo_played": elo_played,
		"exercise": exercise,
		"attempts": attempts,
		"successes": successes,
		"hit_rate": hit_rate,
		"avg_seconds": avg_seconds,
		"seconds": seconds,
		"rating": EloScore.rate_combos(hit_rate, avg_seconds),
	}


## D-051: dodge rate is 0 with no skill resolved.
static func reflexo(elo_played: String, state: String, dodged: int, hit: int, avg_reaction_ms: float,
		seconds: float) -> Dictionary:
	var total: int = dodged + hit
	return {
		"mode": MODE_REFLEXO,
		"elo_played": elo_played,
		"seconds": seconds,
		"state": state,
		"dodged": dodged,
		"hit": hit,
		"dodge_rate": float(dodged) / float(total) if total > 0 else 0.0,
		"avg_reaction_ms": avg_reaction_ms,
		"rating": EloScore.rate_reflexo(dodged, hit, avg_reaction_ms),
	}
