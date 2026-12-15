class_name DayNightClock
extends Node
## D-125: the "DiaNoite" node of the Kiting. Runs the match clock of the day and night cycle
## (stops while the mode is paused, D-102) and drives only the lighting from
## DayNight.sample_into: the Sol (color, energy, elevation; the moon at night, same light),
## sky colors, ambient, volumetric fog and the LuzHeroina energy. Never touches materials.
## No allocation per frame (D-002); the sky (radiance) is redrawn in steps (sky_update_seconds
## and sky_update_threshold of the data), everything else every physics frame.
## Contract: tests/CONTRATO_dia_noite.md.

const NODE_NAME: String = "DiaNoite"
## Below this energy the warm light is hidden (no light cost by day).
const HERO_LIGHT_OFF: float = 0.001

var _params: DayNightParams
var _time: float = 0.0
## Whether the match clock runs now (the mode: not paused and the run going).
var _running: Callable
var _cur: DayNightLight = DayNightLight.new()
var _sun: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _hero_light: OmniLight3D
var _sky_wait: float = 0.0
var _sky_top: Color
var _sky_horizon: Color


## Adds the node under `mode`, starting `start` s into the cycle. `running` says whether the
## match clock runs (pause, end of run).
static func attach(mode: Node, env: SceneEnvironment, hero_light: OmniLight3D, start: float,
		running: Callable) -> DayNightClock:
	var c: DayNightClock = DayNightClock.new()
	c.name = NODE_NAME
	c._params = DayNightParams.get_default()
	c._time = start
	c._running = running
	if env != null:
		c._sun = env.get_sun()
		c._env = env.get_environment()
		c._sky_mat = env.get_sky_material()
	c._hero_light = hero_light
	mode.add_child(c)
	c._apply(true)
	return c


func _physics_process(delta: float) -> void:
	if _running.is_valid() and not bool(_running.call()):
		return
	_time += delta
	_sky_wait -= delta
	# A hand-stepped simulation (BalanceRunner: mode disabled, can_process() false) only keeps
	# the clock: the lighting is purely visual.
	if not can_process():
		return
	_apply(false)


func get_params() -> DayNightParams:
	return _params


func get_match_time() -> float:
	return _time


## Test / scenario hook: jumps the clock to t (s of match) and applies the light now.
func set_match_time(t: float) -> void:
	_time = t
	_apply(true)


func get_time_of_day() -> float:
	return DayNight.time_of_day_at(_params, _time)


func get_phase() -> StringName:
	return DayNight.phase_at(_params, _time)


func get_night_factor() -> float:
	return DayNight.night_factor_at(_params, _time)


func get_lighting() -> Dictionary:
	return DayNight.lighting_at(_params, _time)


func _apply(force_sky: bool) -> void:
	var p: DayNightParams = _params
	DayNight.sample_into(p, _time, _cur)
	if _sun != null:
		_sun.light_color = _cur.sun_color
		_sun.light_energy = _cur.sun_energy
		_sun.rotation_degrees = Vector3(-_cur.sun_elevation_deg, p.sun_yaw_deg, 0.0)
	if _env != null:
		_env.ambient_light_color = _cur.ambient_color
		_env.ambient_light_energy = _cur.ambient_energy
		_env.volumetric_fog_albedo = _cur.fog_color
		_env.volumetric_fog_density = _cur.fog_density
	if _hero_light != null:
		_hero_light.light_energy = _cur.hero_light_energy
		_hero_light.visible = _cur.hero_light_energy > HERO_LIGHT_OFF
	if _sky_mat != null and (force_sky or _sky_wait <= 0.0):
		var moved: float = maxf(_dist(_cur.sky_top_color, _sky_top), _dist(_cur.sky_horizon_color, _sky_horizon))
		if force_sky or moved > p.sky_update_threshold:
			_sky_top = _cur.sky_top_color
			_sky_horizon = _cur.sky_horizon_color
			_sky_mat.sky_top_color = _sky_top
			_sky_mat.sky_horizon_color = _sky_horizon
			_sky_wait = p.sky_update_seconds


static func _dist(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
