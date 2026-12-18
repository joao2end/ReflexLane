class_name RockTextureParams
extends Resource
## D-151: the photographic textures of the rocks (stones, cliffs and ruins of the open world and the
## rock faces of the relief): Rock Wall 17 and Marble Rock 02 on the sides, Aerial Rocks 01 and 02
## on the tops, Defense Wall 02 (dressed stone) on the ruins, Poly Haven, CC0. The instance lives in
## res://data/rochas_textura.tres; the rock shader (rocha_textura.gdshader), the cliffs of the
## ground shader and the CPU mirror (RockTexture) read the same numbers. Contract:
## tests/CONTRATO_terrenos_d151.md.
##
## Weights (RockTexture.layer_weights): top = smoothstep(top_range, normal.y); the weights are
## mix(side_weights[group], top_weights[group], top), with Rock Wall vs Marble Rock (and Aerial 01
## vs 02) swapped by the large scale world noise (mix_noise_scale, smoothstep over variation_window),
## then normalized. Projection: triplanar in world space (axis weights |n|^triplanar_sharpness),
## tile_m m per repetition. Color: each layer's graded color plus its photo detail (photo minus
## albedo_means) x contrast, blended with a variance-preserving sum, then times group_tints[group]
## and desaturated by `saturation`.

const PATH: String = "res://data/rochas_textura.tres"
const LAYERS: int = 5
## Groups: the blocker labels (D-119) plus "relevo" (rock faces of the ground); others -> rocha.
const GROUP_ROCHA: String = "rocha"
const GROUP_RUINA: String = "ruina"
const GROUP_RELEVO: String = "relevo"

static var _cached: RockTextureParams

@export_group("Maps")
## Layer ids, in this order: rock_wall_17, marble_rock_02, aerial_rocks_01, aerial_rocks_02,
## defense_wall_02.
@export var layer_ids: PackedStringArray = PackedStringArray()
@export var albedo_textures: Array[Texture2D] = []
@export var normal_textures: Array[Texture2D] = []
@export var roughness_textures: Array[Texture2D] = []
## Mip levels dropped from the 2K maps in the GPU arrays (0 = 2K, 1 = 1K): video memory.
@export var albedo_drop_mips: int = 0
@export var normal_drop_mips: int = 1
@export var roughness_drop_mips: int = 1

@export_group("Projection")
@export var tile_m: PackedFloat32Array = PackedFloat32Array()
## Exponent of the triplanar axis weights (larger = narrower blends between the projections).
@export var triplanar_sharpness: float = 4.0

@export_group("Mix")
## Group -> 5 weights (PackedFloat32Array) on the sides and on the tops.
@export var side_weights: Dictionary = {}
@export var top_weights: Dictionary = {}
## normal.y range where a face turns from side to top.
@export var top_range: Vector2 = Vector2(0.55, 0.85)
## 1/m of the large scale noise that swaps Rock Wall / Marble Rock and Aerial 01 / 02.
@export var mix_noise_scale: float = 0.02
## Noise window of the swap (below x: the first layer, above y: the second).
@export var variation_window: Vector2 = Vector2(0.4, 0.6)

@export_group("Albedo")
@export var albedo_means: PackedColorArray = PackedColorArray()
@export var layer_colors: PackedColorArray = PackedColorArray()
@export var contrast: PackedFloat32Array = PackedFloat32Array()
## Group -> sRGB multiplier of the final color (the relief cliffs keep the rock color, D-117).
@export var group_tints: Dictionary = {}
## Group -> scale of the photo detail (the relief cliffs keep a calmer rock, D-117); default 1.
@export var group_detail: Dictionary = {}
@export var saturation: float = 0.7

@export_group("Surface")
@export var normal_strength: float = 0.8
@export var roughness_floor: float = 0.75


## The shared instance (res://data/rochas_textura.tres; null if missing).
static func get_default() -> RockTextureParams:
	if _cached == null and ResourceLoader.exists(PATH):
		_cached = load(PATH) as RockTextureParams
	return _cached
