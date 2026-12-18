class_name ImpactParams
extends Resource
## D-143: numbers of the hit feedback (white flash on the hit enemy, short camera shake,
## 2-3 frame presentation-only hit-stop). The instance lives in res://data/impacto.tres.
## Zeroing a group turns that effect off. Contract: tests/CONTRATO_impacto_d143.md.

const PATH: String = "res://data/impacto.tres"

static var _cached: ImpactParams

@export_group("Flash")
## Seconds the white flash takes to fade out (wall time).
@export var flash_seconds: float = 0.15
@export var flash_color: Color = Color.WHITE
## Peak opacity of the flash overlay, (0, 1].
@export var flash_strength: float = 0.85

@export_group("Shake")
## D-148: the shake happens only when the heroine takes damage.
@export var shake_seconds: float = 0.12
## Camera shift in meters (orthographic camera) of the lightest hit: small, aim barely moves.
@export var shake_amplitude: float = 0.08
@export var shake_frequency_hz: float = 35.0
## D-148: shake of the strongest hit (cap); hits in a row never add past it.
@export var shake_amplitude_max: float = 0.22
## D-148: damage (fraction of the heroine's max hp) that takes shake and vignette to the cap.
@export var damage_full_fraction: float = 0.1

@export_group("Damage vignette")
## D-148: red vignette at the screen edges when the heroine takes damage (wall time).
@export var vignette_seconds: float = 0.35
## The real value lives in impacto.tres (deep red).
@export var vignette_color: Color = Color.RED
## Peak opacity of the lightest hit and of the strongest one (cap).
@export var vignette_alpha_min: float = 0.35
@export var vignette_alpha_max: float = 0.7

@export_group("Hit-stop")
## Render frames the hit enemy's animation freezes.
@export var hit_stop_frames: int = 3
## Most frozen frames in a row.
@export var hit_stop_max_frames: int = 3
## Frames after a hit-stop starts before another one may start (>= 2x hit_stop_frames).
@export var hit_stop_cooldown_frames: int = 6


## The data instance (loaded once); defaults when the file is missing.
static func get_params() -> ImpactParams:
	if _cached == null:
		_cached = load(PATH) as ImpactParams if ResourceLoader.exists(PATH) else null
		if _cached == null:
			_cached = ImpactParams.new()
	return _cached
