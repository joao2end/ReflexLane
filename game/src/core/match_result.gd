class_name MatchResult
extends RefCounted
## D-009/D-036/D-047: what a finished match produced, as a plain Dictionary the
## result screen shows. Pure functions; the rating always comes from EloScore.

const MODE_FARM: String = "farm"
const MODE_KITING: String = "kiting"
const MODE_WAVE: String = "wave"
const SECONDS_PER_MINUTE: float = 60.0


static func farm(elo_played: String, cs: int, seconds: float, hp_ratio: float) -> Dictionary:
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
