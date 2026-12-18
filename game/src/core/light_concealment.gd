class_name LightConcealment
extends RefCounted
## D-141: pure rules of the enemy concealment by light (static, no state, no allocation).
## light level -> visibility -> zone (lit / penumbra / dark), the ambient light of the day and
## night clock (D-125), the smooth fall of a point light, the alpha of the details (health bar,
## emblem, ring) and the smoothing in time. Contract: tests/CONTRATO_ocultacao_luz_d141.md.

const ZONE_LIT: StringName = &"iluminado"
const ZONE_PENUMBRA: StringName = &"penumbra"
const ZONE_DARK: StringName = &"escuro"


## Ambient light: day_ambient at night_factor 0, night_ambient at 1 (never rises with the night).
static func ambient_level(p: LightConcealmentParams, night_factor: float) -> float:
	return lerpf(p.day_ambient, p.night_ambient, clampf(night_factor, 0.0, 1.0))


## A point light at ground distance `dist`: `intensity` up to falloff_start x radius, then a
## smooth fall (smoothstep) to 0 at the radius. radius <= 0 lights nothing.
static func point_light(p: LightConcealmentParams, dist: float, radius: float, intensity: float) -> float:
	if radius <= 0.0 or dist >= radius:
		return 0.0
	var full: float = p.falloff_start * radius
	if dist <= full:
		return intensity
	return intensity * (1.0 - smoothstep(full, radius, dist))


## 1 from lit_level up; min_visibility up to dark_level; smooth and monotonic between.
static func visibility_for_light(p: LightConcealmentParams, level: float) -> float:
	if level >= p.lit_level:
		return 1.0
	if level <= p.dark_level:
		return p.min_visibility
	return lerpf(p.min_visibility, 1.0, smoothstep(p.dark_level, p.lit_level, level))


static func zone_for_light(p: LightConcealmentParams, level: float) -> StringName:
	if level >= p.lit_level:
		return ZONE_LIT
	if level <= p.dark_level:
		return ZONE_DARK
	return ZONE_PENUMBRA


## Alpha of the health bar and the details: 1 at visibility 1, 0 at min_visibility or less,
## fading faster than the body (never above the visibility).
static func detail_alpha_for(p: LightConcealmentParams, visibility: float) -> float:
	var span: float = 1.0 - p.min_visibility
	if span <= 0.0:
		return 1.0 if visibility >= 1.0 else 0.0
	var t: float = clampf((visibility - p.min_visibility) / span, 0.0, 1.0)
	return t * t


## Moves `current` toward `target` by at most delta / fade_seconds (never past it).
static func step_visibility(p: LightConcealmentParams, current: float, target: float, delta: float) -> float:
	if p.fade_seconds <= 0.0:
		return target
	return move_toward(current, target, delta / p.fade_seconds)
