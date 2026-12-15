class_name DayNight
extends RefCounted
## D-125: pure functions of the day and night cycle (deterministic, no global state). `t` =
## seconds of match. The cycle starts at the morning (start_time_of_day of DayNightParams) and
## runs day, dusk, night, dawn. lighting_at blends the lighting keys of the data with a
## smoothstep between consecutive keys (no jumps, continuous across the cycle wrap).
## Contract: tests/CONTRATO_dia_noite.md.

const PHASE_DAY: StringName = &"dia"
const PHASE_DUSK: StringName = &"entardecer"
const PHASE_NIGHT: StringName = &"noite"
const PHASE_DAWN: StringName = &"amanhecer"
## Keys along the cycle: morning, noon, afternoon (= morning), golden, twilight, night (from 1/4
## of the night), night (to 3/4), predawn, dawn, morning again.
const KEY_COUNT: int = 10
const MIN_SPAN: float = 0.001


## Hour of the day in [0, 1), 0 = start of the morning.
static func time_of_day_at(p: DayNightParams, t: float) -> float:
	var h: float = fposmod(p.start_time_of_day + t / maxf(p.cycle_seconds, MIN_SPAN), 1.0)
	return h if h < 1.0 else 0.0


## Seconds into the cycle (0 = start of the morning).
static func cycle_time_at(p: DayNightParams, t: float) -> float:
	return time_of_day_at(p, t) * p.cycle_seconds


static func phase_at(p: DayNightParams, t: float) -> StringName:
	var s: float = cycle_time_at(p, t)
	if s < p.day_seconds:
		return PHASE_DAY
	if s < p.day_seconds + p.dusk_seconds:
		return PHASE_DUSK
	if s < p.day_seconds + p.dusk_seconds + p.night_seconds:
		return PHASE_NIGHT
	return PHASE_DAWN


## 0 by day, 1 by night; rises smoothly over the dusk and falls over the dawn.
static func night_factor_at(p: DayNightParams, t: float) -> float:
	var s: float = cycle_time_at(p, t)
	var dusk0: float = p.day_seconds
	var night0: float = dusk0 + p.dusk_seconds
	var dawn0: float = night0 + p.night_seconds
	if s < dusk0:
		return 0.0
	if s < night0:
		return smoothstep(0.0, 1.0, (s - dusk0) / maxf(p.dusk_seconds, MIN_SPAN))
	if s < dawn0:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (s - dawn0) / maxf(p.dawn_seconds, MIN_SPAN))


## Lighting at t: {sun_color, sky_top_color, sky_horizon_color, ambient_color, fog_color (Color),
## sun_energy, sun_elevation_deg, ambient_energy, fog_density, hero_light_energy (float)}.
static func lighting_at(p: DayNightParams, t: float) -> Dictionary:
	var out: DayNightLight = DayNightLight.new()
	sample_into(p, t, out)
	return out.to_dictionary()


## Same as lighting_at, written into `out` (no allocation: the scene path).
static func sample_into(p: DayNightParams, t: float, out: DayNightLight) -> void:
	var s: float = cycle_time_at(p, t)
	var i: int = 0
	while i < KEY_COUNT - 2 and s >= key_time(p, i + 1):
		i += 1
	var t0: float = key_time(p, i)
	var t1: float = key_time(p, i + 1)
	var w: float = smoothstep(0.0, 1.0, (s - t0) / maxf(t1 - t0, MIN_SPAN))
	out.blend(key(p, i), key(p, i + 1), w)


## Time (s into the cycle) of key i.
static func key_time(p: DayNightParams, i: int) -> float:
	var night0: float = p.day_seconds + p.dusk_seconds
	match i:
		0:
			return 0.0
		1:
			return p.day_seconds * 0.5
		2:
			return p.day_seconds
		3:
			return p.day_seconds + p.dusk_seconds * 0.5
		4:
			return night0
		5:
			return night0 + p.night_seconds * 0.25
		6:
			return night0 + p.night_seconds * 0.75
		7:
			return night0 + p.night_seconds
		8:
			return night0 + p.night_seconds + p.dawn_seconds * 0.5
	return p.cycle_seconds


static func key(p: DayNightParams, i: int) -> DayNightLight:
	match i:
		1:
			return p.noon
		3:
			return p.golden
		4:
			return p.twilight
		5, 6:
			return p.night
		7:
			return p.predawn
		8:
			return p.dawn
	return p.morning
