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


static func _elo_at(band: int) -> String:
	return Rules.ELOS[clampi(band, 0, Rules.ELOS.size() - 1)]
