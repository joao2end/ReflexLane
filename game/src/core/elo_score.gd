class_name EloScore
extends RefCounted
## D-009: match result shown as an elo. The exact formula is still an open
## question (docs/design.md, Questao aberta 1); this is the provisional version
## encoding the tested anchors: 0 CS/min + 0 HP = ferro, 12 CS/min + full HP =
## desafiante, monotonic in CS/min and HP. Time is not weighted yet.

## CS/min that counts as a perfect farm score.
const CS_PER_MIN_TOP: float = 12.0
const WEIGHT_CS: float = 0.7
const WEIGHT_HP: float = 0.3


static func rate(cs_per_min: float, hp_ratio: float, _seconds: float) -> String:
	var cs: float = clampf(cs_per_min / CS_PER_MIN_TOP, 0.0, 1.0)
	var hp: float = clampf(hp_ratio, 0.0, 1.0)
	var score: float = (WEIGHT_CS * cs + WEIGHT_HP * hp) / (WEIGHT_CS + WEIGHT_HP)
	var n: int = Rules.ELOS.size()
	var idx: int = clampi(int(floor(score * n)), 0, n - 1)
	return Rules.ELOS[idx]
