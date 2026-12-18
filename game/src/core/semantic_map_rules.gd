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


@export_group("Mundo")
## D-115: the open world (SemanticMapGenerator.generate_world): size (m, x and z, centered on
## the origin), chunk side (m, divides the size) and the camera distance (m) that keeps a
## chunk active (built in the tree).
@export var world_size: Vector2 = Vector2(256.0, 256.0)
@export var chunk_size: float = 16.0
@export var chunk_active_radius: float = 60.0
## Band (m) along the world edge with no walkable point (cliff, deep water, thick forest).
@export var border_width: float = 6.0
## Navigation guarantees (m, in the space of unit centers): narrowest corridor, neck width
## that may close a small pocket, smallest pocket area (m2), radius of an "open point"
## (room to dodge every way) and how far (walking) every point is from one.
@export var min_corridor_width: float = 3.0
@export var pocket_neck_width: float = 4.0
@export var min_pocket_area: float = 150.0
@export var escape_radius: float = 2.5
@export var escape_reach: float = 10.0
## Free disc (m) around the start (the origin): contains the old |x|, |z| <= 15 square.
@export var start_clear_radius: float = 24.0
## Budgets (ms, headless): generate_world and one find_path across the world.
@export var max_world_generation_ms: float = 3000.0
@export var max_path_ms: float = 12.0
## Shape of the world (m unless noted). Natural border: extra depth past border_width
## (irregular, noise along the edge) and the number of border arcs (rock, water, forest).
@export var border_jitter: float = 12.0
@export var border_arcs: Vector2i = Vector2i(4, 6)
## Rivers: how many, distance of the course from the origin, half width, meander amplitude
## and wavelength, crossings (fords and bridges) per river and their width.
@export var river_count: Vector2i = Vector2i(1, 2)
@export var world_river_offset: Vector2 = Vector2(62.0, 92.0)
@export var river_half_width_world: Vector2 = Vector2(2.6, 4.0)
@export var river_meander: float = 9.0
@export var river_wavelength: float = 70.0
@export var crossings_per_river: Vector2i = Vector2i(2, 4)
@export var crossing_width: float = 6.0
## Obstacles (outcrops, ruins, groves): how many, radius per kind, the free gap kept between
## them. The ring around the start clearing: planted beds along arcs (low, they stop units but
## not the sight), how many arcs, the passage between two arcs, the ring (m from the origin,
## inner and outer edge of the beds) and the real obstacles just past it (count, radius).
@export var obstacle_count: Vector2i = Vector2i(55, 70)
@export var rock_radius: Vector2 = Vector2(2.0, 4.5)
@export var world_ruin_radius: Vector2 = Vector2(2.5, 4.0)
@export var grove_radius: Vector2 = Vector2(3.0, 6.0)
@export var obstacle_gap: float = 7.0
@export var start_ring_slots: Vector2i = Vector2i(7, 9)
@export var start_ring_gap: float = 5.8
@export var start_ring: Vector2 = Vector2(28.4, 31.0)
@export var start_ring_obstacles: Vector2i = Vector2i(3, 4)
@export var start_ring_obstacle_radius: Vector2 = Vector2(1.8, 2.2)
## Walkable patches: clearings and slab (ruin floor) patches, trails toward the crossings.
@export var world_clearings: Vector2i = Vector2i(5, 8)
@export var world_clearing_radius: Vector2 = Vector2(6.0, 11.0)
@export var slab_cut: float = 0.35
@export var world_trail_half_width: float = 1.3
## Decoration of the world (items on non-walkable ground, rules below) and its ceiling.
@export var world_rules: Array[PlacementRule] = []
@export var world_max_instances: int = 9000
## Blockers (Arena3D): models per region kind (rocha, ruina, bosque, borda_rocha,
## borda_floresta, canteiro) as "id" lists of downloaded models (D-119: Quaternius / Kenney),
## and the depth (m) of border covered from the walkable edge.
@export var blocker_models: Dictionary = {}
@export var blocker_border_depth: float = 4.0
## D-119: bridge and ford models (tag ponte: they lie on the walkable crossing). Bridges: the
## ids with "_side_" are the end pieces, "_center_" the middle ones (one family per bridge).
@export var bridge_models: PackedStringArray = PackedStringArray()
@export var ford_models: PackedStringArray = PackedStringArray()
## D-119: scale range of the ford stepping stones.
@export var ford_scale: Vector2 = Vector2(0.8, 1.25)

@export_group("Relevo")
## D-117: relief of the world. Height span (m) of the walkable ground: [min, max] (the
## generator aims at the middle), the steepest walkable slope (degrees; steeper ground is a
## steep bank or a cliff) and the most a cliff makes one walk around (m past the straight line).
@export var relief_range: Vector2 = Vector2(8.0, 12.0)
@export var max_walk_slope_deg: float = 28.0
@export var max_cliff_detour: float = 70.0
## Rivers: water over the ford bottom (m), steepest walkable bank slope (degrees, within 3 m of
## the water), how far (m) the ground is wet (ground color) and the least drop (m) of a course.
@export var ford_max_depth: float = 0.3
@export var bank_max_slope_deg: float = 15.0
@export var wet_distance: float = 8.0
@export var river_min_drop: float = 1.0
## Height noise: base frequency (1/m) and octaves (scales of the shapes).
@export var relief_frequency: float = 0.012
@export var relief_octaves: int = 4
## Steepest slope (degrees) of the start clearing.
@export var start_max_slope_deg: float = 5.0
## D-123: borders between ground types: sharpening exponent of the blend weights (shader
## uniform edge_sharpness) and the narrowest transition (m, fraction 0.8 to 0.2).
@export var edge_sharpness: float = 1.5
@export var edge_min_width: float = 0.8
## D-117: relief shading baked in the ground color (readable at any hour of the day/night
## cycle): direction toward its light (normalized), slope facing / away luma contrast, tops /
## valleys luma contrast and the darkest walkable ground luma.
@export var relief_shade_dir: Vector3 = Vector3(-0.45, 0.6, -0.66)
@export var relief_shade_contrast: float = 1.3
@export var relief_height_contrast: float = 1.12
@export var min_ground_luma: float = 0.05


## The Kiting data (cached shared object).
static func kiting() -> SemanticMapRules:
	return load(KITING_PATH) as SemanticMapRules
