class_name SemanticMapRules
extends Resource
## D-107: the semantic map of a mode (res://data/terreno/semantico/kiting.tres): terrain
## types, asset modules, placement rules, the seed option and the budgets, plus the shape
## parameters of the organic terrain field (river, trail, clearings, ruins, noise) that
## SemanticMapGenerator reads. Read through load() (the cached object): a test may change
## map_seed on it before a match. Contract: tests/CONTRATO_mapa_semantico.md.

const KITING_PATH: String = "res://data/terreno/semantico/kiting.tres"

@export var terrain_types: Array[TerrainType] = []
@export var assets: Array[AssetModule] = []
@export var rules: Array[PlacementRule] = []
## -1: a new seed every match; >= 0: this fixed seed.
@export var map_seed: int = -1
## Budget (ms, headless) of SemanticMapGenerator.generate (data only, no nodes).
@export var max_generation_ms: float = 50.0
## Ceiling of items per map.
@export var max_instances: int = 900
## Meters around get_map_bounds() where the scenery is generated.
@export var outer_margin: float = 18.0

@export_group("Campo")
## Spacing (m) of the field samples (weights are blended between them).
@export var field_step: float = 1.0
## Softmax temperature of the type scores (larger = softer edges).
@export var blend_softness: float = 0.3
## Superellipse exponent of the "ring" metric around the map (rounded square rings).
@export var ring_exponent: float = 8.0
## Ring distance (m) past the map edge where the outside composition fully takes over.
@export var outside_blend: Vector2 = Vector2(0.5, 3.5)
## Frequency (1/m) of the patch noise (grass between the slabs), of the detail noise
## (clearings, rocks) and of the warp noise (wobble of every curve).
@export var patch_frequency: float = 0.07
@export var detail_frequency: float = 0.12
@export var warp_frequency: float = 0.035

@export_group("Rio")
## Ring distance (m past the map edge) of the river axis: base and wobble amplitude.
@export var river_offset: float = 10.0
@export var river_wobble: float = 2.0
## Half width (m) of the river: [min, max] along its course.
@export var river_half_width: Vector2 = Vector2(1.6, 2.6)
## Arc of the ring (degrees) the river runs along: [min, max] picked by the seed.
@export var river_arc: Vector2 = Vector2(150.0, 210.0)
## Width (m) of the stony bank band next to the water.
@export var bank_width: float = 1.6

@export_group("Trilha")
## Ring distance (m past the map edge) of the trail axis, wobble and half width.
@export var trail_offset: float = 4.6
@export var trail_wobble: float = 0.8
@export var trail_half_width: float = 0.9
## Worn lanes inside the map: axes x = 0 and z = 0, wobble (m) and half width (m).
@export var lane_wobble: float = 1.6
@export var lane_half_width: float = 0.9
## Inside lanes only show where the patch noise is above this (broken worn paths).
@export var lane_cut: float = -0.15

@export_group("Manchas")
## Clearings and ruin patches outside the map: count, radius [min, max] (m), ring distance
## [min, max] (m past the map edge) of their centers.
@export var clearing_count: int = 7
@export var clearing_radius: Vector2 = Vector2(3.0, 5.5)
@export var ruin_count: int = 6
@export var ruin_radius: Vector2 = Vector2(2.6, 4.5)
@export var patch_ring: Vector2 = Vector2(3.5, 15.0)
## Clearing halo (m) around the inner islands (moss beds the island plants grow on).
@export var island_halo: float = 1.1
## Grass patches between the slabs inside the map: the patch noise above this.
@export var grass_cut: float = 0.28
## Rock patches outside: the detail noise above this.
@export var rock_cut: float = 0.5


## The Kiting data (cached shared object).
static func kiting() -> SemanticMapRules:
	return load(KITING_PATH) as SemanticMapRules
