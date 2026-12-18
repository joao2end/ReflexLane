class_name DynamicLightParams
extends Resource
## D-144: numbers of the pooled effect lights. The instance lives in res://data/luz_dinamica.tres.
## Contract: tests/CONTRATO_luz_dinamica_d144.md.

const PATH: String = "res://data/luz_dinamica.tres"

static var _cached: DynamicLightParams

## Fixed pool size (D-002): every OmniLight3D is built up front.
@export_range(4, 8) var max_lights: int = 6
## Lights actually drawn with the graphics at the minimum (0 = none); the logic is unchanged.
@export var min_graphics_max_lights: int = 2
@export var min_graphics_energy_scale: float = 0.6
## Weight of the day sun in the light query (LightField).
@export var sun_weight: float = 1.0
## Height of the lights above the ground point (m).
@export var light_height: float = 1.4
## Energy that counts as intensity 1 when mirrored into an optional registry (D-141 bridge).
@export var registry_full_energy: float = 2.0
@export var kinds: Array[DynamicLightKind] = []


static func get_default() -> DynamicLightParams:
	if _cached == null:
		_cached = load(PATH) as DynamicLightParams
	return _cached


func find_kind(id: StringName) -> DynamicLightKind:
	for k: DynamicLightKind in kinds:
		if k != null and k.id == id:
			return k
	return null
