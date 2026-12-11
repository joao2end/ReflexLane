class_name EloScore
extends RefCounted
## D-009/D-036: match result shown as an elo (index into Rules.ELOS).
## D-077: only Kiting and Reflexo remain.
## Kiting: 2 bands per phase cleared, minus 1 per 2 phase restarts,
## plus 1 for winning all phases fast. Clamped to the ladder.

## D-036 Kiting.
const KITING_BANDS_PER_PHASE: int = 2
const KITING_RESTARTS_PER_BAND: int = 2
const KITING_FAST_WIN_SECONDS: float = 180.0
const KITING_FAST_WIN_BONUS: int = 1
## D-094: reference training length, fast-win fraction of the length and float slack.
const KITING_BASE_SECONDS: float = Rules.MAX_MATCH_SECONDS
const KITING_FAST_WIN_FRACTION: float = 0.6
const KITING_EPSILON: float = 0.000001

## D-051 Reflexo: average reaction (ms) at or below which reaction costs nothing...
const REFLEXO_FAST_MS: float = 150.0
## ...and at or above which it keeps only REFLEXO_SLOW_FACTOR of the dodge rate.
const REFLEXO_SLOW_MS: float = 1000.0
const REFLEXO_SLOW_FACTOR: float = 0.5
## Float slack so an exact score (100% at 150 ms) lands on its band.
const REFLEXO_EPSILON: float = 0.000001


## D-094: the score is normalized by the training length. `duration_s` = 300 is the
## D-036 formula unchanged. Restarts scale by 300 / duration (per-minute rate); phases
## scale by max(1, 300 / duration), so a short training raises the phase rate and a
## long one is not penalized. The fast-win bonus needs all phases (raw) in less than
## min(0.6 x duration, KITING_FAST_WIN_SECONDS).
static func rate_kiting(phases_cleared: int, restarts: int, seconds: float,
		duration_s: float = KITING_BASE_SECONDS) -> String:
	var phases: int = clampi(phases_cleared, 0, Rules.KITING_MAX_ENEMIES)
	var dur: float = maxf(duration_s, 1.0)
	var k_restarts: float = KITING_BASE_SECONDS / dur
	var k_phases: float = maxf(1.0, k_restarts)
	var scaled_phases: float = minf(float(phases) * k_phases, float(Rules.KITING_MAX_ENEMIES))
	var scaled_restarts: float = float(maxi(restarts, 0)) * k_restarts
	var band: int = floori(float(KITING_BANDS_PER_PHASE) * scaled_phases + KITING_EPSILON) \
		- floori(scaled_restarts + KITING_EPSILON) / KITING_RESTARTS_PER_BAND
	var fast: float = minf(KITING_FAST_WIN_FRACTION * dur, KITING_FAST_WIN_SECONDS)
	if phases == Rules.KITING_MAX_ENEMIES and seconds < fast:
		band += KITING_FAST_WIN_BONUS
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
