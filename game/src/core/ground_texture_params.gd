class_name GroundTextureParams
extends Resource
## D-149: the photographic texture of the open world ground (Coast Sand Rocks 02, Poly Haven, CC0,
## Rob Tuytel) and how the ground material (chao_misturado.gdshader) and its CPU mirror
## (BlendedGround.ground_color, D-117) use it. The instance lives in res://data/chao_textura.tres.
## Contract: tests/CONTRATO_chao_d149.md.
##
## Projection: planar in the world (x, z), tile_m m per repetition. The repetition is broken by
## "texture bombing": the world is split in cells of cell_m m; each cell samples the photo with its
## own rotation and offset (an integer hash of the cell), and the 4 cells around a point blend with
## sharpened bilinear weights (blend_sharpness) and a variance-preserving sum (the detail keeps its
## contrast in the blend bands).
##
## Albedo (sRGB): photo = texture x photo_gain; tinted = type color x type_gain x texture /
## albedo_mean (the photo detail on the terrain type color); mix(photo, tinted, type_tint), then
## the saturation scaled by `saturation`. The exposed rock of the walkable slopes takes the photo
## detail as luma (rock_gain). Past the walkable slope (cliff_calm of the ground) the texture and
## the grading fade out: cliffs keep the exposed rock color (D-117).

const PATH: String = "res://data/chao_textura.tres"

static var _cached: GroundTextureParams

@export_group("Maps")
@export var albedo_texture: Texture2D
@export var normal_texture: Texture2D
@export var roughness_texture: Texture2D
## Optional ambient occlusion map (not used when null).
@export var ao_texture: Texture2D

@export_group("Projection")
## Meters per repetition of the photo (it covers 15 m x 15 m).
@export var tile_m: float = 15.0
## Size (m) of the bombing cells (each one with its own rotation and offset).
@export var cell_m: float = 9.0
## Exponent of the bilinear weights of the 4 cells around a point (larger = narrower blends).
@export var blend_sharpness: float = 4.0
## Seed of the cell hash.
@export var hash_seed: int = 149

@export_group("Albedo")
## Average sRGB color of the albedo map (the variance-preserving blend and the tint pivot on it).
@export var albedo_mean: Color = Color.GRAY
## Contrast of the photo around albedo_mean (1 = the photo; less keeps the night readable).
@export var detail_contrast: float = 1.0
@export var photo_gain: float = 1.0
@export var type_gain: float = 0.5
## 0 = only the photo colors, 1 = the photo detail on the terrain type colors.
@export var type_tint: float = 0.5
## Saturation scale of the textured ground (1 = unchanged).
@export var saturation: float = 0.75
## Gain of the exposed rock of the walkable slopes (with the photo detail as luma).
@export var rock_gain: float = 0.6

@export_group("Surface")
@export var normal_strength: float = 1.0
## Roughness = mix(type roughness, roughness map, roughness_mix), never below roughness_floor.
@export var roughness_mix: float = 0.8
@export var roughness_floor: float = 0.7


## The shared instance (res://data/chao_textura.tres; defaults if missing).
static func get_default() -> GroundTextureParams:
	if _cached == null:
		_cached = load(PATH) as GroundTextureParams if ResourceLoader.exists(PATH) else null
		if _cached == null:
			_cached = GroundTextureParams.new()
	return _cached
