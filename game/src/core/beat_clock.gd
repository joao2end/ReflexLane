class_name BeatClock
extends RefCounted
## D-080: pure beat clock. Works only from the time it is given (match time, or since D-124
## the time inside the track playing), so the same times always give the same beats.
## Contracts: tests/CONTRATO_musica.md (section 2), tests/CONTRATO_playlist_d124.md (section 4).

## Float error tolerated when a time sits on a beat/grid point (sums of physics deltas).
const EPSILON: float = 1e-6
const SECONDS_PER_MINUTE: float = 60.0

var bpm: float = 120.0
var subdivision: int = 1
## D-124: seconds from time 0 (start of the track file) to the first beat.
var offset: float = 0.0
## D-124: beats in a bar (3 in a 3/4 track).
var beats_per_bar: int = 4


func _init(p_bpm: float = 120.0, p_subdivision: int = 1, p_offset: float = 0.0, p_beats_per_bar: int = 4) -> void:
	configure(p_bpm, p_subdivision, p_offset, p_beats_per_bar)


## D-124: changes the clock in place (no allocation).
func configure(p_bpm: float, p_subdivision: int, p_offset: float = 0.0, p_beats_per_bar: int = 4) -> void:
	bpm = maxf(p_bpm, 1.0)
	subdivision = maxi(p_subdivision, 1)
	offset = p_offset
	beats_per_bar = maxi(p_beats_per_bar, 1)


static func from_params(p: MusicParams) -> BeatClock:
	return BeatClock.new(p.bpm, p.attack_subdivision)


## D-124: the grid of a playlist track (its bpm, first beat and bar).
static func from_track(t: PlaylistTrack, p_subdivision: int) -> BeatClock:
	return BeatClock.new(t.bpm, p_subdivision, t.first_beat_offset, t.beats_per_bar)


func seconds_per_beat() -> float:
	return SECONDS_PER_MINUTE / bpm


func grid_seconds() -> float:
	return seconds_per_beat() / float(subdivision)


## Beat under way at time t (negative before the first beat).
func beat_at(t: float) -> int:
	return floori((t - offset + EPSILON) / seconds_per_beat())


## D-124: bar under way at time t.
func bar_at(t: float) -> int:
	return floori(float(beat_at(t)) / float(beats_per_bar))


## D-124: beat inside its bar (0-based).
func beat_in_bar_at(t: float) -> int:
	return posmod(beat_at(t), beats_per_bar)


## Grid step under way at time t.
func grid_index_at(t: float) -> int:
	return floori((t - offset + EPSILON) / grid_seconds())


## Smallest grid point (offset + k * grid) >= t (a point within EPSILON before t counts as t).
func next_grid_time(t: float) -> float:
	var g: float = grid_seconds()
	return offset + float(ceili((t - offset - EPSILON) / g)) * g


## Seconds until the next beat, in [0, seconds_per_beat); 0 on a beat.
func time_to_next_beat(t: float) -> float:
	var spb: float = seconds_per_beat()
	var next: float = offset + float(ceili((t - offset - EPSILON) / spb)) * spb
	return maxf(next - t, 0.0)


## Distance from t to the nearest grid point <= tolerance.
func is_on_grid(t: float, tolerance: float) -> bool:
	var g: float = grid_seconds()
	var r: float = t - offset
	return absf(r - roundf(r / g) * g) <= tolerance


## A grid point lies in (t - delta, t]: true on the physics step that reaches it.
func crossed_grid(t: float, delta: float) -> bool:
	return grid_index_at(t) != grid_index_at(t - delta)
