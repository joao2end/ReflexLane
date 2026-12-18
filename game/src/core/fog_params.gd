class_name FogParams
extends Resource
## D-078 look of the fog of war (Kiting): a wide soft edge around the vision
## radius and, outside the sight, a light penumbra that darkens and desaturates the scene
## (never black). The instance lives in res://data/nevoa.tres; FogOfWar reads it.
## Contract: tests/CONTRATO_nevoa_guerra.md.

const PATH: String = "res://data/nevoa.tres"

static var _cached: FogParams

## Full width (m) of the edge ramp, centred on the vision radius (CPU density).
@export var edge_width: float = 7.0
## Shader blur radius (texels of the fog texture).
@export var blur_texels: float = 4.0
## How much the full penumbra covers the scene with the tint (0..1, never 1).
@export var max_opacity: float = 0.55
## How much the full penumbra takes the color out of the scene (0..1).
@export var desaturation: float = 0.6
## Dark (not black) penumbra tint (the data file sets a dark blue).
@export var tint: Color = Palette.NEUTRO_ESCURO
## D-117: the line of sight runs over the relief from her eye (eye_height m above the ground
## under her) to target_height m above the ground at the point (TerrainMap.is_visible_from).
@export var eye_height: float = 1.6
@export var target_height: float = 0.5


## The shared instance (res://data/nevoa.tres; defaults if missing).
static func get_default() -> FogParams:
	if _cached == null:
		_cached = load(PATH) as FogParams
		if _cached == null:
			_cached = FogParams.new()
	return _cached
