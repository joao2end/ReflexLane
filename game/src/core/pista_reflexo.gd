class_name PistaReflexo
extends Resource
## D-113: res://data/pista_reflexo.tres. With the "auto" road and the waves on (the game of the
## menu) the whole Reflexo track is built once at the start from the patterns (D-088), in sections
## that are the waves (D-109): section n (1 = the first) runs wave_seconds x pace m, a breather of
## breather_seconds x pace m follows it, lead_in m of free road come before section 1. The road
## does not move: the heroine walks it and a slow tide comes from behind (one hit and a push
## forward when it reaches her). Arrays are per section (index 0 = section 1; past the end the
## last value holds). Contract: tests/CONTRATO_pista_d113.md.

const DATA_PATH: String = "res://data/pista_reflexo.tres"

## Pace (m/s) the track is sized with: the track covers the match length at this pace.
@export var pace: float = 3.2
## Free road (m) before section 1.
@export var lead_in: float = 8.0
## Tide speed (m/s) per section (never lower than the one before).
@export var tide_speed: PackedFloat32Array = PackedFloat32Array()
## The tide starts this far (m) behind her, pushes her this far (m) forward when it reaches her and
## hits her at most once per tide_hit_cooldown (s).
@export var tide_start_gap: float = 10.0
@export var tide_push: float = 3.0
@export var tide_hit_cooldown: float = 1.0
## Least barriers, holes and launched hazards per section.
@export var min_barriers: PackedInt32Array = PackedInt32Array()
@export var min_holes: PackedInt32Array = PackedInt32Array()
@export var min_hazards: PackedInt32Array = PackedInt32Array()
## Track kept active (m) ahead of / behind her (pooled elements, D-002).
@export var active_ahead: float = 34.0
@export var active_behind: float = 8.0
## Free lanes left at every point outside the skill stretches.
@export var min_free_lanes: int = 2
## Distance (m) between two rows of obstacles per section (the patterns' row spacing on the track).
@export var row_gap: PackedFloat32Array = PackedFloat32Array()


static func load_data() -> PistaReflexo:
	return load(DATA_PATH) as PistaReflexo


## Value of section `n` (1 = the first) of a per-section float array (0 when empty).
static func at_f(a: PackedFloat32Array, n: int) -> float:
	if a.is_empty():
		return 0.0
	return a[clampi(n - 1, 0, a.size() - 1)]


static func at_i(a: PackedInt32Array, n: int) -> int:
	if a.is_empty():
		return 0
	return a[clampi(n - 1, 0, a.size() - 1)]
