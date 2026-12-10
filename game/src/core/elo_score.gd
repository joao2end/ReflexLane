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

## Wave Control (D-012, D-050): meeting no objective = ferro. Otherwise
## band = WAVE_MET_BASE + floor(fraction_met * speed), where speed counts the
## thresholds (s) the match time is within: all met at once = desafiante,
## met in the last second = bronze. Monotonic in objectives met and in time.
const WAVE_MET_BASE: int = 1
const WAVE_TIME_THRESHOLDS: PackedFloat64Array = [30.0, 45.0, 60.0, 75.0, 90.0, 120.0, 150.0, 210.0]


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


static func rate_wave(objectives_met: int, objectives_total: int, seconds: float) -> String:
	if objectives_total <= 0 or objectives_met <= 0:
		return Rules.ELOS[0]
	var fraction: float = float(mini(objectives_met, objectives_total)) / float(objectives_total)
	var t: float = maxf(seconds, 0.0)
	var speed: int = 0
	for limit: float in WAVE_TIME_THRESHOLDS:
		if t <= limit:
			speed += 1
	return _elo_at(WAVE_MET_BASE + floori(fraction * float(speed)))


static func _elo_at(band: int) -> String:
	return Rules.ELOS[clampi(band, 0, Rules.ELOS.size() - 1)]
