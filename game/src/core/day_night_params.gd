class_name DayNightParams
extends Resource
## D-125: rhythm and lighting keys of the day and night cycle of the Kiting (only lighting).
## The instance lives in res://data/dia_noite.tres; DayNight (pure functions) and
## DayNightClock (the "DiaNoite" node) read it. Contract: tests/CONTRATO_dia_noite.md.
## Phases in order: day, dusk, night, dawn; then it repeats.

const PATH: String = "res://data/dia_noite.tres"

@export_group("Rhythm")
@export var cycle_seconds: float = 240.0
@export var day_seconds: float = 120.0
@export var dusk_seconds: float = 30.0
@export var night_seconds: float = 60.0
@export var dawn_seconds: float = 30.0
## Where in the cycle (fraction, 0 = start of the morning) a match starts.
@export var start_time_of_day: float = 0.0

@export_group("Lighting keys")
## Start and end of the day (low sun, D-076): also the afternoon right before the dusk.
@export var morning: DayNightLight
## Middle of the day (higher sun).
@export var noon: DayNightLight
## Middle of the dusk (golden sun).
@export var golden: DayNightLight
## Start of the night (the sun turns into the moon while dim).
@export var twilight: DayNightLight
## Full night (moonlight #a9c2ff, warm light on), from 1/4 to 3/4 of the night.
@export var night: DayNightLight
## Start of the dawn (end of the night).
@export var predawn: DayNightLight
## Middle of the dawn.
@export var dawn: DayNightLight

@export_group("Night readability")
## D-117 (2026-12-17 adjustment): at the darkest hour, out of the heroine's light, the walkable
## ground keeps this linear luminance (albedo x (ambient + moon x n.l)), slopes facing the moon
## stay this much lighter than the ones facing away, and the readability colors (range, teams,
## damage) this many times the bright ground (p95). The night light key is tuned to them.
@export var night_min_ground_luma: float = 0.016
@export var night_slope_contrast: float = 1.2
@export var night_marker_contrast: float = 3.5

@export_group("Scene")
## Fixed direction (yaw, degrees) of the sun/moon over the map.
@export var sun_yaw_deg: float = 160.0
## The sky (radiance) is redrawn in steps: at most this often (s) ...
@export var sky_update_seconds: float = 0.25
## ... and only when a sky color moved more than this (RGB distance).
@export var sky_update_threshold: float = 0.004


static func get_default() -> DayNightParams:
	return load(PATH) as DayNightParams
