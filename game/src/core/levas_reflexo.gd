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
## D-110: keys of one step of hazard_steps (the hazards' own curve, separate from `steps`).
const KEY_MAX_IN_AIR: String = "max_hazards_in_air"
const KEY_MIN_INTERVAL: String = "min_launch_interval"
const KEY_HAZARD_MIX: String = "hazard_mix"

## Seconds of threats in one wave and of the breather between two waves.
@export var wave_seconds: float = 12.0
@export var breather_seconds: float = 2.5
## First wave (by number) with the automatic hazards (launchers, aerial hazards).
@export var hazard_first_wave: int = 3
## Text of the banner shown in the breather before wave N (%d = N).
@export var banner_format: String = "Leva %d"
@export var steps: Array = []
## D-110: order the hazard types debut in (alone on the debut wave), one debut every
## hazard_debut_every waves from the first wave with hazards, and the hazards' own curve
## (one Dictionary per step H: max_hazards_in_air, min_launch_interval s, hazard_mix).
## Contract: tests/CONTRATO_projeteis_d110.md.
@export var hazard_order: PackedStringArray = PackedStringArray()
@export var hazard_debut_every: int = 2
@export var hazard_steps: Array = []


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


func hazard_last_level() -> int:
	return maxi(hazard_steps.size() - 1, 0)


## Largest max_hazards_in_air of the curve (the mode pools that many hazards up front).
func hazard_max_in_air() -> int:
	var n: int = 0
	for i: int in hazard_steps.size():
		n = maxi(n, int(hazard_value(i, KEY_MAX_IN_AIR)))
	return n


## Number field `key` of hazard step `level` (clamped to the curve); 0 without steps.
func hazard_value(level: int, key: String) -> float:
	if hazard_steps.is_empty():
		return 0.0
	var d: Dictionary = hazard_steps[clampi(level, 0, hazard_steps.size() - 1)] as Dictionary
	return float(d.get(key, 0.0)) if d != null else 0.0


## Hazard step H of the wave after one on `level` (D-110, same rule as next_level on its own
## curve): any hit drops one, a debut keeps it, otherwise it climbs one.
func next_hazard_level(level: int, hits_prev: int, debut: bool) -> int:
	if hits_prev > 0:
		return maxi(level - 1, 0)
	if debut:
		return level
	return mini(level + 1, hazard_last_level())
