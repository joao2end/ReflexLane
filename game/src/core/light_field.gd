class_name LightField
extends RefCounted
## D-144: the light query the D-141 concealment reads: how lit is a ground point = the heroine's
## warm light + the pooled effect lights + the day sun (0 at night; the moon does not count).
## Distances are on the ground plane (XZ). No allocation per call. The mode installs one field
## (set_current); without one the query is 0.
## Contract: tests/CONTRATO_luz_dinamica_d144.md.

static var _current: LightField

var _hero: OmniLight3D
var _pool: DynamicLights
var _clock: DayNightClock


static func set_current(f: LightField) -> void:
	_current = f


static func current() -> LightField:
	return _current


## Light at `pos` of the current field (0.0 without one).
static func light_at(pos: Vector3) -> float:
	if _current == null:
		return 0.0
	return _current.sample(pos)


func bind_hero(light: OmniLight3D) -> void:
	_hero = light


func bind_pool(pool: DynamicLights) -> void:
	_pool = pool


func bind_day_night(clock: DayNightClock) -> void:
	_clock = clock


func sample(pos: Vector3) -> float:
	return hero_light_at(pos) + effects_light_at(pos) + sun_light()


func hero_light_at(pos: Vector3) -> float:
	if _hero == null or not is_instance_valid(_hero) or not _hero.visible or _hero.light_energy <= 0.0:
		return 0.0
	var p: Vector3 = _hero.global_position
	var dx: float = pos.x - p.x
	var dz: float = pos.z - p.z
	var r: float = _hero.omni_range
	var d2: float = dx * dx + dz * dz
	if r <= 0.0 or d2 >= r * r:
		return 0.0
	return _hero.light_energy * _falloff(sqrt(d2) / r)


func effects_light_at(pos: Vector3) -> float:
	if _pool == null or not is_instance_valid(_pool):
		return 0.0
	return _pool.light_at(pos)


func sun_light() -> float:
	if _clock == null or not is_instance_valid(_clock):
		return 0.0
	return DynamicLightParams.get_default().sun_weight * (1.0 - _clock.get_night_factor())


## 1 at the center, 0 at the edge, strictly decreasing (same curve as the effect lights).
func _falloff(t: float) -> float:
	var k: float = 1.0 - t
	return k * k
