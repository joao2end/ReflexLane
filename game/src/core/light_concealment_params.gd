class_name LightConcealmentParams
extends Resource
## D-141: numbers of the enemy concealment by light. The instance lives in
## res://data/ocultacao_luz.tres. Contract: tests/CONTRATO_ocultacao_luz_d141.md.

const PATH: String = "res://data/ocultacao_luz.tres"

static var _cached: LightConcealmentParams

## Light level from which an enemy shows normally.
@export var lit_level: float = 0.6
## Light level up to which an enemy is hidden (only min_visibility left).
@export var dark_level: float = 0.2
## What is left in the dark (0 = gone; > 0 = a minimal outline).
@export var min_visibility: float = 0.08
## Ambient light by day (the sun: everything in sight is lit) and by night (no light = dark).
@export var day_ambient: float = 1.0
@export var night_ambient: float = 0.05
## Normalized intensity of the heroine's light (follows her, radius = her sight).
@export var hero_light_intensity: float = 1.0
## Fraction of a light's radius at full intensity; then a smooth fall to 0 at the radius.
@export var falloff_start: float = 0.35
## Time (s) the shown visibility takes to go all the way (no pop).
@export var fade_seconds: float = 0.3
## Floor of the visibility while an enemy winds up an attack (telegraph always readable).
@export var telegraph_min_visibility: float = 0.75


static func get_default() -> LightConcealmentParams:
	if _cached == null:
		_cached = load(PATH) as LightConcealmentParams
	return _cached
