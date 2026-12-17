class_name MatchResult
extends RefCounted
## D-009/D-047/D-077/D-136: what a finished match (Kiting) produced, as a plain Dictionary the
## result screen shows. Pure functions. Since D-136 there is no rating: the result keeps the
## difficulty level played.

const MODE_KITING: String = "kiting"
## D-096: Kiting submodes (KitingRun.SUBMODES).
const SUBMODE_MISTO: String = "misto"
const SUBMODE_SURVIVOR: String = "survivor"
const STATE_DEAD: String = "dead"


static func kiting(level: String, state: String, phases_cleared: int, restarts: int, seconds: float,
		duration_s: float = Rules.MAX_MATCH_SECONDS, submode: String = SUBMODE_MISTO) -> Dictionary:
	return {
		"mode": MODE_KITING,
		"submode": submode,
		"level_played": level,
		"seconds": seconds,
		"duration_s": duration_s,
		"state": state,
		"phases_cleared": phases_cleared,
		"restarts": restarts,
	}


## D-096: a Survivor match: time survived and kills, no level, no duration.
static func survivor(seconds: float, kills: int) -> Dictionary:
	return {
		"mode": MODE_KITING,
		"submode": SUBMODE_SURVIVOR,
		"state": STATE_DEAD,
		"seconds": seconds,
		"kills": kills,
	}


## True for a Survivor result or record stats (D-096).
static func is_survivor(d: Dictionary) -> bool:
	return str(d.get("submode", "")) == SUBMODE_SURVIVOR
