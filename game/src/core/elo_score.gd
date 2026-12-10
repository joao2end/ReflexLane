class_name EloScore
extends RefCounted
## D-009/D-036: match result shown as an elo (index into Rules.ELOS).
## Farm: base band from CS/min thresholds, then remaining HP shifts the band.
## Kiting (no CS): 2 bands per phase cleared, minus 1 per 2 phase restarts,
## plus 1 for winning all phases fast. Both clamped to the ladder.

## D-036: CS/min where each band starts (index 0 = ferro below the first).
const CS_THRESHOLDS: PackedFloat64Array = [5.0, 5.5, 6.3, 7.0, 7.4, 8.0, 9.0, 10.0, 11.0]
## Remaining HP below this drops 2 bands.
const HP_VERY_LOW: float = 0.25
const HP_VERY_LOW_SHIFT: int = -2
## Remaining HP below this drops 1 band.
const HP_LOW: float = 0.5
const HP_LOW_SHIFT: int = -1
## Remaining HP above this raises 1 band.
const HP_HIGH: float = 0.9
const HP_HIGH_SHIFT: int = 1

## D-036 Kiting.
const KITING_BANDS_PER_PHASE: int = 2
const KITING_RESTARTS_PER_BAND: int = 2
const KITING_FAST_WIN_SECONDS: float = 180.0
const KITING_FAST_WIN_BONUS: int = 1

## D-049 Combos (proposal, pending the user's ok like D-036): band = floor(hit_rate *
## COMBO_HIT_BANDS), minus 1 band per COMBO_SECONDS_PER_BAND of average execution
## time above COMBO_FAST_SECONDS (at most COMBO_MAX_TIME_PENALTY bands); no hit = ferro.
const COMBO_HIT_BANDS: float = 9.0
const COMBO_FAST_SECONDS: float = 1.0
const COMBO_SECONDS_PER_BAND: float = 1.0
const COMBO_MAX_TIME_PENALTY: int = 3

## D-051 Reflexo: average reaction (ms) at or below which reaction costs nothing...
const REFLEXO_FAST_MS: float = 150.0
## ...and at or above which it keeps only REFLEXO_SLOW_FACTOR of the dodge rate.
const REFLEXO_SLOW_MS: float = 1000.0
const REFLEXO_SLOW_FACTOR: float = 0.5
## Float slack so an exact score (100% at 150 ms) lands on its band.
const REFLEXO_EPSILON: float = 0.000001


static func rate(cs_per_min: float, hp_ratio: float, _seconds: float) -> String:
	var band: int = 0
	for t: float in CS_THRESHOLDS:
		if cs_per_min >= t:
			band += 1
	if hp_ratio < HP_VERY_LOW:
		band += HP_VERY_LOW_SHIFT
	elif hp_ratio < HP_LOW:
		band += HP_LOW_SHIFT
	elif hp_ratio > HP_HIGH:
		band += HP_HIGH_SHIFT
	return _elo_at(band)


static func rate_kiting(phases_cleared: int, restarts: int, seconds: float) -> String:
	var phases: int = clampi(phases_cleared, 0, Rules.KITING_MAX_ENEMIES)
	var band: int = KITING_BANDS_PER_PHASE * phases - maxi(restarts, 0) / KITING_RESTARTS_PER_BAND
	if phases == Rules.KITING_MAX_ENEMIES and seconds < KITING_FAST_WIN_SECONDS:
		band += KITING_FAST_WIN_BONUS
	return _elo_at(band)


static func rate_combos(hit_rate: float, avg_seconds: float) -> String:
	var h: float = clampf(hit_rate, 0.0, 1.0)
	if h <= 0.0:
		return _elo_at(0)
	var band: int = floori(h * COMBO_HIT_BANDS)
	var slow: float = maxf(maxf(avg_seconds, 0.0) - COMBO_FAST_SECONDS, 0.0)
	band -= mini(floori(slow / COMBO_SECONDS_PER_BAND), COMBO_MAX_TIME_PENALTY)
	return _elo_at(band)


## D-051 Reflexo: score = dodge rate x reaction factor, spread over the ladder
## (score 1 = desafiante). The factor is 1 at REFLEXO_FAST_MS or faster and falls
## linearly to REFLEXO_SLOW_FACTOR at REFLEXO_SLOW_MS or slower; no reaction
## sample (< 0) counts as the slowest. No dodge = ferro.
static func rate_reflexo(dodged: int, hit: int, avg_reaction_ms: float) -> String:
	var total: int = maxi(dodged, 0) + maxi(hit, 0)
	if dodged <= 0 or total <= 0:
		return _elo_at(0)
	var rate: float = float(dodged) / float(total)
	var slow: float = 1.0
	if avg_reaction_ms >= 0.0:
		slow = clampf((avg_reaction_ms - REFLEXO_FAST_MS) / (REFLEXO_SLOW_MS - REFLEXO_FAST_MS), 0.0, 1.0)
	var factor: float = lerpf(1.0, REFLEXO_SLOW_FACTOR, slow)
	var top: int = Rules.ELOS.size() - 1
	return _elo_at(floori(rate * factor * float(top) + REFLEXO_EPSILON))


static func _elo_at(band: int) -> String:
	return Rules.ELOS[clampi(band, 0, Rules.ELOS.size() - 1)]
