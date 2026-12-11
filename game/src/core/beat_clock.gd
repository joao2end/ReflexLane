class_name BeatClock
extends RefCounted
## D-080: pure beat clock. Works only from the match time it is given (sum of fixed
## physics deltas), so the same match always gives the same beats. Contract:
## tests/CONTRATO_musica.md (section 2).

## Float error tolerated when a time sits on a beat/grid point (sums of physics deltas).
const EPSILON: float = 1e-6
const SECONDS_PER_MINUTE: float = 60.0

var bpm: float = 120.0
var subdivision: int = 1


func _init(p_bpm: float = 120.0, p_subdivision: int = 1) -> void:
	bpm = maxf(p_bpm, 1.0)
	subdivision = maxi(p_subdivision, 1)


static func from_params(p: MusicParams) -> BeatClock:
	return BeatClock.new(p.bpm, p.attack_subdivision)


func seconds_per_beat() -> float:
	return SECONDS_PER_MINUTE / bpm


func grid_seconds() -> float:
	return seconds_per_beat() / float(subdivision)


## Beat under way at time t.
func beat_at(t: float) -> int:
	return floori((t + EPSILON) / seconds_per_beat())


## Grid step under way at time t.
func grid_index_at(t: float) -> int:
	return floori((t + EPSILON) / grid_seconds())


## Smallest grid point >= t (a point within EPSILON before t counts as t).
func next_grid_time(t: float) -> float:
	var g: float = grid_seconds()
	return float(ceili((t - EPSILON) / g)) * g


## Seconds until the next beat, in [0, seconds_per_beat); 0 on a beat.
func time_to_next_beat(t: float) -> float:
	var spb: float = seconds_per_beat()
	var next: float = float(ceili((t - EPSILON) / spb)) * spb
	return maxf(next - t, 0.0)


## Distance from t to the nearest grid point <= tolerance.
func is_on_grid(t: float, tolerance: float) -> bool:
	var g: float = grid_seconds()
	return absf(t - roundf(t / g) * g) <= tolerance


## A grid point lies in (t - delta, t]: true on the physics step that reaches it.
func crossed_grid(t: float, delta: float) -> bool:
	return grid_index_at(t) != grid_index_at(t - delta)
