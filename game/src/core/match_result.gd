class_name MatchResult
extends RefCounted
## D-009/D-036/D-047/D-077: what a finished match (Kiting or Reflexo) produced, as a plain Dictionary the
## result screen shows. Pure functions; the rating always comes from EloScore.

const MODE_KITING: String = "kiting"
const MODE_REFLEXO: String = "reflexo"
## D-096: Kiting submodes (KitingRun.SUBMODES); the rating never depends on them.
const SUBMODE_MISTO: String = "misto"
const SUBMODE_SURVIVOR: String = "survivor"
const STATE_DEAD: String = "dead"


static func kiting(elo_played: String, state: String, phases_cleared: int, restarts: int, seconds: float,
		duration_s: float = EloScore.KITING_BASE_SECONDS, submode: String = SUBMODE_MISTO) -> Dictionary:
	return {
		"mode": MODE_KITING,
		"submode": submode,
		"elo_played": elo_played,
		"seconds": seconds,
		"duration_s": duration_s,
		"state": state,
		"phases_cleared": phases_cleared,
		"restarts": restarts,
		"rating": EloScore.rate_kiting(phases_cleared, restarts, seconds, duration_s),
	}


## D-096: a Survivor match: time survived and kills, no elo, no rating, no duration.
static func survivor(seconds: float, kills: int) -> Dictionary:
	return {
		"mode": MODE_KITING,
		"submode": SUBMODE_SURVIVOR,
		"state": STATE_DEAD,
		"seconds": seconds,
		"kills": kills,
	}


## True for a Survivor result or record stats (no rating, D-096).
static func is_survivor(d: Dictionary) -> bool:
	return str(d.get("submode", "")) == SUBMODE_SURVIVOR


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
