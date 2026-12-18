class_name GroundLayersParams
extends Resource
## D-151: the terrain types of the walkable open world ground. The base Coast Sand Rocks 02 (D-149,
## GroundTextureParams) blends with five more Poly Haven photos (CC0): Brown Mud 03 (lows, banks,
## fords), Forest Leaves 02 (near the groves), Rocky Terrain 02 (trails), Rocky Terrain 03 (near
## the rock outcrops and cliffs) and Burned Ground 01 (rare patches near the ruins and on the
## paving). The instance lives in res://data/terrenos_chao.tres; the ground shader
## (chao_misturado.gdshader) and its CPU mirror (BlendedGround.ground_layer_weights /
## ground_color) read the same numbers. Contract: tests/CONTRATO_terrenos_d151.md.
##
## Weights: every layer gets a score, base_score for the base and, for the others, gain x zone x
## (noise_floor + noise), where zone is the biome mask of the world (BlendedGround.biome_mask: near
## water or low, near groves, near rocks, near ruins, smooth ramps over the m below) or the second
## mask (near the trilha and laje cells: the type borders are too sharp for a soft blend) and the noise is the large scale edge noise at mix_noise_scale (a
## different offset per layer). The weights are the scores normalized (sum 1): soft transitions.
## Color: each layer is its photo bombed like the base (same cells, own tile_m), its detail
## (photo minus albedo_means) times contrast over its graded color layer_colors; the layers blend
## with a variance-preserving sum (the detail keeps its contrast in the blends).

const PATH: String = "res://data/terrenos_chao.tres"
const LAYERS: int = 6

static var _cached: GroundLayersParams

@export_group("Maps")
## Layer ids, in this order: coast_sand_rocks_02 (base), brown_mud_03, forest_leaves_02,
## rocky_terrain_02, rocky_terrain_03, burned_ground_01.
@export var layer_ids: PackedStringArray = PackedStringArray()
@export var albedo_textures: Array[Texture2D] = []
@export var normal_textures: Array[Texture2D] = []
@export var roughness_textures: Array[Texture2D] = []
## Mip levels dropped from the 2K maps in the GPU arrays (0 = 2K, 1 = 1K): video memory.
@export var albedo_drop_mips: int = 0
@export var normal_drop_mips: int = 1
@export var roughness_drop_mips: int = 1

@export_group("Projection")
## Meters per repetition of each layer (the base = chao_textura.tres tile_m).
@export var tile_m: PackedFloat32Array = PackedFloat32Array()

@export_group("Mix")
## 1/m of the large scale noise that mixes the layers.
@export var mix_noise_scale: float = 0.02
## Offset (noise uv) of the noise of each layer (decorrelated patches).
@export var noise_offsets: PackedVector2Array = PackedVector2Array()
## Score = gain x zone x (noise_floor + noise) (the base: base_score).
@export var base_score: float = 1.0
@export var layer_gains: PackedFloat32Array = PackedFloat32Array()
@export var noise_floor: float = 0.5
## Rocky Terrain 02 also near the rocks (fraction of the rock zone added to the trail weight).
@export var trail_rock_share: float = 0.3
## Burned ground: only where the noise passes this window (rare patches).
@export var burned_noise: Vector2 = Vector2(0.45, 0.65)

@export_group("Biome mask")
## Texel (m) of the biome mask.
@export var mask_step: float = 2.0
## Distance ramps (m: full at x, none at y): water, groves, rocks, ruins.
@export var water_ramp: Vector2 = Vector2(2.0, 9.0)
@export var forest_ramp: Vector2 = Vector2(2.0, 9.0)
@export var rock_ramp: Vector2 = Vector2(2.0, 9.0)
@export var ruin_ramp: Vector2 = Vector2(3.0, 11.0)
## Distance ramps (m) of the second mask: trail cells (Rocky Terrain 02) and paving (burned ground).
@export var trail_ramp: Vector2 = Vector2(0.5, 9.0)
@export var laje_ramp: Vector2 = Vector2(0.5, 9.0)
## Normalized height ramp of the lows (full at x, none at y).
@export var low_ramp: Vector2 = Vector2(0.1, 0.28)

@export_group("Albedo")
## Average sRGB color of each albedo map (the detail is the photo minus this).
@export var albedo_means: PackedColorArray = PackedColorArray()
## Graded sRGB color of each layer (the base uses the D-149 grading instead).
@export var layer_colors: PackedColorArray = PackedColorArray()
## Detail contrast of each layer (the base uses the D-149 detail_contrast).
@export var contrast: PackedFloat32Array = PackedFloat32Array()


## The shared instance (res://data/terrenos_chao.tres; null if missing).
static func get_default() -> GroundLayersParams:
	if _cached == null and ResourceLoader.exists(PATH):
		_cached = load(PATH) as GroundLayersParams
	return _cached
