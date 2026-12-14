class_name LevasReflexo
extends Resource
## D-109: res://data/levas_reflexo.tres. With the "auto" road of the Reflexo the obstacles and
## hazards come in waves of wave_seconds, separated by a breather of breather_seconds (free road
## and the "Leva N" banner). The difficulty climbs wave by wave along `steps` (one Dictionary per
## step of the curve, 0 = the calmest):
##   speed: fraction 0..1 of the elo's road speed range (road_speed .. road_speed_max),
##   interval: multiplies the elo's spawn_interval (never below min_spawn_interval),
##   max_blocked: lanes with a hole/barrier at once in a row (capped at lane_count - 1),
##   mix: obstacle types mixed in the wave (the ramp does not count),
##   skills: stretches that need the jump, the hook or the dash in the wave.
## Contract: tests/CONTRATO_levas_reflexo.md.

const DATA_PATH: String = "res://data/levas_reflexo.tres"
const KEY_SPEED: String = "speed"
const KEY_INTERVAL: String = "interval"
const KEY_MAX_BLOCKED: String = "max_blocked"
const KEY_MIX: String = "mix"
const KEY_SKILLS: String = "skills"

## Seconds of threats in one wave and of the breather between two waves.
@export var wave_seconds: float = 12.0
@export var breather_seconds: float = 2.5
## First wave (by number) with the automatic hazards (launchers, aerial hazards).
@export var hazard_first_wave: int = 3
## Text of the banner shown in the breather before wave N (%d = N).
@export var banner_format: String = "Leva %d"
@export var steps: Array = []


static func load_data() -> LevasReflexo:
	return load(DATA_PATH) as LevasReflexo


func last_level() -> int:
	return maxi(steps.size() - 1, 0)


## Number field `key` of step `level` (clamped to the curve); 0 without steps.
func step_value(level: int, key: String) -> float:
	if steps.is_empty():
		return 0.0
	var d: Dictionary = steps[clampi(level, 0, steps.size() - 1)] as Dictionary
	return float(d.get(key, 0.0)) if d != null else 0.0


## Step of the wave after one on `level` (D-109): a hit in it (or in the breather after it) drops
## one step; with no hit a debut keeps the step (calmer wave), otherwise it climbs one.
func next_level(level: int, hits_prev: int, debut: bool) -> int:
	if hits_prev > 0:
		return maxi(level - 1, 0)
	if debut:
		return level
	return mini(level + 1, last_level())
