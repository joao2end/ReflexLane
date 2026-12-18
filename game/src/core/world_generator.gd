class_name WorldGenerator
extends RefCounted
## D-115: the Kiting open world (SemanticMapGenerator.generate_world). One seed, one world of
## rules.world_size m (centered on the origin, where she starts), built on a 1 m cell grid:
## - natural border: a band past border_width (irregular depth) of cliff rock, deep water or
##   thick forest, in arcs around the world;
## - rivers (terrain type agua) far from the start, crossed only by fords and bridges;
## - outcrops (rocha), ruins (ruina) and groves (bosque) that stop units and the sight, a
##   ring of them around the free start clearing;
## - walkable regions: grass, slab patches, trails toward the crossings, clearings;
## - navigation repair: an opening of the walkable cells (only what a disc of the corridor
##   radius reaches from the start's open core stays walkable: no narrow corridor, neck or
##   pocket) and the cells too far (walking) from an open point are closed.
## Then the decoration (world_rules on the non-walkable ground) and the blockers (Arena3D:
## rocks and bushes covering the blocked cells, never above a walkable point). Worlds are
## cached per rules and seed (a phase restart or the balance runner never rebuilds one).
## Contract: tests/CONTRATO_mundo_aberto.md.
## D-117 (tests/CONTRATO_relevo.md): a smooth relief over the whole world, ground heights at the
## cell corners (bilinear in each cell): multi-octave noise (hills, ridges, valleys) scaled to
## the relief_range of the data, valleys carved along the rivers, a gentle start clearing and
## a few escarpments (cliffs with natural ramps at their ends). The rivers run at the bottom of
## their valleys: water level going down the course, bed below it, banks rising gently from a
## lip just above the water; fords are shallow stretches with low banks, bridges decks raised
## on pads where the banks are high. Ground too steep to walk (or a steep bank) is a cliff cell
## (stops units, not the sight: the relief hides what is behind it in 3D). The decoration rules
## also read height, slope and distance to the water, gather in clumps (density noise), sit
## on the ground and lean a little.

const FREE: int = 0
## Stops units and the sight (rock, ruin, grove, cliff, forest, closed by the repair).
const SOLID: int = 1
## Stops units only (river, deep water).
const WATER: int = 2
## Stops units only: the low planted beds around the start (moss, flowers, shrubs).
const BED: int = 3
## D-117: stops units only: ground too steep to walk (cliff, steep bank); the relief hides.
const CLIFF: int = 4
## Region of a blocked cell (blocker models, decoration).
const REG_NONE: int = 0
const REG_ROCK: int = 1
const REG_RUIN: int = 2
const REG_GROVE: int = 3
const REG_BORDER_ROCK: int = 4
const REG_BORDER_FOREST: int = 5
const REG_BORDER_WATER: int = 6
const REG_RIVER: int = 7
const REG_FILL: int = 8
const REG_BED: int = 9
const REG_CLIFF: int = 10
const REG_KEYS: PackedStringArray = ["", "rocha", "ruina", "bosque", "borda_rocha", "borda_floresta", "", "", "rocha", "canteiro", ""]
const KIND_ROCK: String = "rocha"
const KIND_RUIN: String = "ruina"
const KIND_GROVE: String = "bosque"
## A planted bed (not an obstacle of the contract: it does not block the sight).
const KIND_BED: String = "canteiro"
const CROSS_FORD: String = "vau"
const CROSS_BRIDGE: String = "ponte"
const TAG_BRIDGE: String = "ponte"
## Cell size (m) of the world grid.
const CELL: float = 1.0
## Radius (m) of the open core kept by the repair (a disc this big fits in every corridor).
const OPEN_RADIUS: float = 2.0
## Repair passes (opening + escape) at most.
const REPAIR_PASSES: int = 4
const SQRT2: float = 1.41421356
const BIG: float = 1.0e9
## Extra depth (m) of the border past border_width before the jitter, and the noise of it.
const BORDER_BASE: float = 1.5
const BORDER_FREQUENCY: float = 0.045
## Obstacle shape: radius wobble (fraction) and the extra room (m) kept to the river/border.
const OBSTACLE_WOBBLE: float = 0.22
const OBSTACLE_WATER_GAP: float = 5.0
const OBSTACLE_BORDER_GAP: float = 6.0
const OBSTACLE_CROSSING_GAP: float = 7.0
const OBSTACLE_START_GAP: float = 3.0
const OBSTACLE_TRIES: int = 4000
## Kind weights of the obstacles away from the start (rock, grove, ruin).
const KIND_WEIGHTS: PackedFloat32Array = [0.42, 0.36, 0.22]
## River course length (m, each way from its middle) and margin kept inside the border.
const RIVER_HALF_LENGTH: float = 210.0
const CROSSING_BANK: float = 3.0
const CROSSING_TRIES: int = 9
const CROSSING_SHIFT: float = 6.0
## Trails: wobble (m) and wavelength (m); the ring trail around the start.
const TRAIL_WOBBLE: float = 3.0
const TRAIL_WAVE: float = 26.0
const RING_TRAIL_RADIUS: float = 48.0
## Laje patch noise frequency (1/m) and clearing edge noise.
const SLAB_FREQUENCY: float = 0.03
## Decoration: tries per wanted item and the footprint/camera rules of D-107.
const TRIES_PER_ITEM: int = 3
## Blockers: Euclid-safe factor of the chamfer distance, gap (m) kept to a walkable center,
## biggest radius (m), scale range and the coverage reach of one blocker.
const CHAMFER_SAFE: float = 1.09
const FREE_GAP: float = 0.12
const BLOCKER_MAX_RADIUS: float = 2.6
const BLOCKER_SCALE: Vector2 = Vector2(0.55, 3.2)
## Highest top (m) of a blocker: low enough not to hide the units from the camera.
const BLOCKER_MAX_TOP: float = 1.6
const BLOCKER_MIN_TOP: float = 0.6
const BLOCKER_EDGE_SCALE: float = 1.35
## D-119: a cell counts as covered when the blocker footprint reaches this close (m) to its
## sides; the footprint minus EDGE_SHRINK m never touches a walkable cell; a blocker that does not
## fit shrinks by BLOCKER_SHRINK (BLOCKER_TURNS turns tried) and ends at a random fraction
## BLOCKER_JITTER..1 of the scale that fits.
const COVER_INSET: float = 0.08
const EDGE_SHRINK: float = 0.34
const BLOCKER_SHRINK: float = 0.88
const BLOCKER_TURNS: int = 2
const BLOCKER_JITTER: float = 0.9
const BLOCKER_PICKS: int = 2
## D-154: the scanned rocks (rule rocha) are heavy in triangles, so fewer and bigger ones cover
## the blocked ground. For an uncovered cell the first rock that fits is tried at the cell and
## ROCK_SHIFTS m around it (ROCK_DIRS directions; on the fill only toward the inside, +- ROCK_FAN rad)
## with its box still holding the cell, unless the rock at the cell already covers ROCK_GOOD_GAIN
## uncovered cells; the one covering the most uncovered cells wins, and ROCK_PICKS models are tried at
## that center. A rock covering fewer than ROCK_MIN_GAIN uncovered cells (ROCK_FILL_MIN_GAIN on the
## rocky fill between the obstacles) is left out (the edge of the outcrop shows its rocky ground), but
## only inside a sizable outcrop (some cell within ROCK_DEEP_REACH cells is ROCK_DEEP_OPEN m from the
## walkable ground): a small one is covered whole. The shifted centers try sizes ROCK_QUICK_SHRINK
## apart. Past ROCK_DEEP_FROM m from the walkable ground the top may rise ROCK_DEEP_GAIN m per m, up
## to ROCK_MAX_TOP (the camera sees over them there).
const ROCK_SHIFTS: PackedFloat32Array = [0.9]
const ROCK_DIRS: int = 8
const ROCK_FAN: float = 0.7
const ROCK_GOOD_GAIN: int = 4
const ROCK_PICKS: int = 2
const ROCK_MIN_GAIN: int = 4
const ROCK_FILL_MIN_GAIN: int = 9
const ROCK_DEEP_REACH: int = 3
const ROCK_DEEP_OPEN: float = 2.2
const ROCK_QUICK_SHRINK: float = 0.75
const ROCK_DEEP_FROM: float = 2.5
const ROCK_DEEP_GAIN: float = 0.35
const ROCK_MAX_TOP: float = 2.3
## D-154: the scanned cliffs of the border are wide walls: each one covers a little past its reach
## (fewer pieces of the heavier models along the border).
const ROCK_BORDER_COVER: float = 1.3
## D-154: rocks and cliffs sit on the lowest ground under the middle of their footprint (this
## fraction of it, 3 x 3 samples), never more than ROCK_SEAT_MAX m under the ground at their origin.
const ROCK_SEAT_FRAC: float = 0.5
const ROCK_SEAT_MAX: float = 0.28
## Border strips (not an obstacle the heroine reads up close): covered within this fraction of
## the blocker radius (fewer pieces, D-002).
const BORDER_COVER: float = 1.0
## Bridge deck: walk height over the deck plane, length of one piece (m, the Kenney pieces are
## baked 2 m long), the width they are baked at and the height of their deck over the base;
## ford stepping stones: height and spacing.
const DECK_Y: float = 0.12
const DECK_TILE: float = 2.0
const BRIDGE_WIDTH: float = 6.0
const BRIDGE_DECK_TOP: float = 0.4
const FORD_Y: float = 0.03
const FORD_STEP: float = 1.3
const SNAP: float = 0.001
const CACHE_MAX: int = 12
# --- D-117 relief (m unless noted) ---
## Base noise sampled every NOISE_STEP m (bilinear to the corners), FBM gain, ridged noise
## (crests) weight and frequency factor.
const NOISE_STEP: float = 2.0
const NOISE_GAIN: float = 0.4
const RIDGE_WEIGHT: float = 0.5
const RIDGE_FREQ: float = 0.7
## Crests: amplitude (m), frequency (1/m) and octaves of the sharp ridged layer.
const CREST_AMP: float = 3.0
const CREST_FREQUENCY: float = 0.05
const CREST_OCTAVES: int = 2
## Crests grow from nothing at CREST_START.x m from the start to full at .y (gentle surroundings).
const CREST_START: Vector2 = Vector2(30.0, 75.0)
## Noise span before the walkable range is measured, and the robust percentiles used to scale.
const SPAN_FIRST: float = 0.8
const SPAN_LOW: float = 0.02
const SPAN_HIGH: float = 0.98
## Partial histogram equalization of the noise (0 none, 1 uniform heights) and its bins.
const EQUALIZE: float = 0.9
const EQ_BINS: int = 64
## Valleys carved along the rivers: depth and width (gaussian sigma).
const VALLEY_DEPTH: float = 2.0
const VALLEY_SIGMA: float = 26.0
## Start clearing: its level (percentile of the terrain), the bias radius bringing it there,
## the relief kept inside it (fraction) and the distance past start_clear_radius to full relief.
const START_LEVEL: float = 0.62
const START_BIAS_SIGMA: float = 55.0
const START_KEEP: float = 0.08
const START_DATUM: float = 1.5
const START_BLEND: float = 20.0
## Escarpments (cliffs): count, length (taper included), step height, the taper at each end
## (the natural ramp), the peak slope (tan) of the cliff and the plateau falloff behind it;
## room kept to the start, rivers, crossings, border and between two of them.
const CLIFF_COUNT: Vector2i = Vector2i(5, 7)
const CLIFF_LENGTH: Vector2 = Vector2(30.0, 42.0)
const CLIFF_STEP: Vector2 = Vector2(2.8, 3.6)
const CLIFF_TAPER: float = 11.0
const CLIFF_PEAK: float = 1.2
const CLIFF_PLATEAU: Vector2 = Vector2(6.0, 26.0)
const CLIFF_GAP_START: float = 34.0
const CLIFF_GAP_WATER: float = 14.0
const CLIFF_GAP_CROSSING: float = 26.0
const CLIFF_GAP_BORDER: float = 14.0
const CLIFF_SPACING: float = 30.0
const CLIFF_TRIES: int = 800
## Rivers: lip above the water at the edge, bed depth, bank grade (rise per m), the flat bank
## before the blend into the terrain and its width; water level: gap below the valley floor,
## smoothing (axis points each way) and the least drop per m along the course.
const LIP: float = 0.3
const BED_DEPTH: float = 0.6
const BED_GRADE: float = 0.6
## Banks within BANK_NEAR m of the water stay above every axis point that near (LEVEL_SCAN
## points each way along the course).
const BANK_NEAR: float = 8.0
const LEVEL_SCAN: int = 24
## A river course listed in "rivers" keeps its bed at least this under the water (else it ends).
const BED_CLEAR: float = 0.25
const BANK_GRADE: float = 0.14
const BANK_FLAT: float = 1.0
const BANK_BLEND: float = 18.0
const RIVER_LEVEL_GAP: float = 0.5
const RIVER_SMOOTH: int = 12
const RIVER_DROP_RATE: float = 0.008
const RIVER_MAX_RATE: float = 0.02
const RIVER_PROBE: float = 4.0
## Fords: stretch (m from the ford) with low banks, their grade and flat part, ford bottom
## below the water and its grade from the lip. Bridges: deck at least this above the water,
## pads around the ends (full up to PAD.x m from the deck axis, none past PAD.y).
const FORD_STRETCH: float = 14.0
const FORD_BANK_GRADE: float = 0.1
const FORD_BANK_FLAT: float = 4.5
const FORD_DEPTH: float = 0.18
const FORD_GRADE: float = 0.27
const BRIDGE_RISE: float = 1.4
const PAD: Vector2 = Vector2(1.0, 6.0)
## Deep water of the border: bed below the terrain, water surface above the bed.
const BORDER_BED: float = 0.8
const BORDER_SURFACE: float = 0.5
## Steep banks: within this distance (m) of the water a cell steeper than bank_max_slope_deg
## + BANK_SLACK is a cliff.
const BANK_REACH: float = 3.01
const BANK_SLACK: float = 0.5
## Decoration on the relief: density noise frequency (1/m), extra tries per clumped rule,
## margins kept inside the slope (degrees) and height ranges, sinking of the base.
const CLUSTER_FREQUENCY: float = 0.07
const CLUSTER_TRIES: float = 3.0
## Density noise band: below .x no clump, above .y a full one.
const CLUMP_EDGE: Vector2 = Vector2(0.2, 0.45)
const RULE_SLOPE_MARGIN: float = 1.0
const FIT_FD: float = 0.25
const RULE_HEIGHT_MARGIN: float = 0.01
const SINK_BASE: float = 0.04
const SINK_SLOPE: float = 0.12
const SINK_MAX: float = 0.18
## Lean direction: downhill, give or take this (degrees).
const LEAN_JITTER: float = 40.0
## Relief passes (rescaling the noise span) and the tolerance (m) on the walkable range.
## Expected growth of the walkable span per m of noise span, and the smallest noise span.
const SPAN_SLOPE: float = 0.75
const SPAN_MIN: float = 2.0
const RELIEF_TOL: float = 0.6
## Where the walkable span aims inside relief_range (0 = min, 1 = max).
const RELIEF_AIM: float = 0.65
## What touches a cell corner (its height rule).
const CK_LAND: int = 0
const CK_LIP: int = 1
const CK_BED: int = 2
const CK_FORD: int = 3
const CK_BORDER: int = 5
## Class of a cell for the corner rules.
## Majority filter of the ground types: passes and the votes (of 9) a new type needs.
const TYPE_SMOOTH_PASSES: int = 2
const TYPE_SMOOTH_MIN: int = 5
## Rock patches need a core this deep (m) to stay rock in the drawn ground types.
const ROCK_OPEN: float = 1.5
const CC_DRY: int = 0
const CC_RIVER: int = 1
const CC_BORDER: int = 2
const CC_FORD: int = 3

static var _cache: Dictionary = {}
static var _cache_order: Array[String] = []
static var _model_info: Dictionary = {}
## The library the cached worlds were made with (their model ids resolve against it): held so it
## stays in the resource cache while the worlds do (a load() of it is then a cache hit).
static var _library_held: TerrainLibrary = null


## {seed, start, map, field, items, blockers, obstacles, crossings} (+ "grid" for the mode).
static func generate(rules: SemanticMapRules, library: TerrainLibrary, seed: int) -> Dictionary:
	var key: String = "%d|%d" % [rules.get_instance_id(), seed]
	if library != null:
		_library_held = library
	if _cache.has(key):
		return _cache[key]
	var g: WorldGenerator = WorldGenerator.new()
	var out: Dictionary = g._run(rules, library, seed)
	_cache[key] = out
	_cache_order.append(key)
	while _cache_order.size() > CACHE_MAX:
		_cache.erase(_cache_order.pop_front())
	return out


# --- state of one generation ----------------------------------------------------------------

var _rules: SemanticMapRules
var _library: TerrainLibrary
var _rng: RandomNumberGenerator
var _rect: Rect2
var _nx: int = 0
var _nz: int = 0
var _n: int = 0
var _ids: PackedStringArray = PackedStringArray()
var _t_laje: int = 0
var _t_grama: int = 0
var _t_trilha: int = 0
var _t_agua: int = 0
var _t_rocha: int = 0
var _t_clareira: int = 0
var _t_floresta: int = 0
var _typ: PackedByteArray = PackedByteArray()
var _blk: PackedByteArray = PackedByteArray()
var _reg: PackedByteArray = PackedByteArray()
var _cross: PackedByteArray = PackedByteArray()
var _free: PackedByteArray = PackedByteArray()
var _border_d: PackedFloat32Array = PackedFloat32Array()
var _rivers: Array = []
var _crossings: Array[Dictionary] = []
var _obstacles: Array[Dictionary] = []
## Planted beds of the start ring: [center x, center z, reach].
var _beds: Array[Vector3] = []
var _start_k: int = 0
var _covered: PackedByteArray = PackedByteArray()
## D-117 relief: crossing index + 1 per cell (0 none), corner heights, terrain before the river
## shaping, raw noise (0..1), water level per cell, axis points of the rivers (position, half
## width, water level, course), cell distances to the rivers (and nearest axis point), to any
## water and to the dry ground, and the relief span.
var _xid: PackedInt32Array = PackedInt32Array()
var _cnx: int = 0
var _hc: PackedFloat32Array = PackedFloat32Array()
var _raw: PackedFloat32Array = PackedFloat32Array()
var _wl: PackedFloat32Array = PackedFloat32Array()
var _ax_p: PackedVector2Array = PackedVector2Array()
var _ax_w: PackedFloat32Array = PackedFloat32Array()
var _ax_level: PackedFloat32Array = PackedFloat32Array()
var _ax_river: PackedInt32Array = PackedInt32Array()
var _d_riv: PackedFloat32Array = PackedFloat32Array()
var _riv_label: PackedInt32Array = PackedInt32Array()
var _d_wet: PackedFloat32Array = PackedFloat32Array()
var _cliffs: Array[Dictionary] = []
var _relief: Vector2 = Vector2.ZERO
var _deck: Array[Vector2] = []


func _run(rules: SemanticMapRules, library: TerrainLibrary, seed: int) -> Dictionary:
	_rules = rules
	_library = library
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed
	_rect = Rect2(-rules.world_size * 0.5, rules.world_size)
	_nx = roundi(rules.world_size.x / CELL)
	_nz = roundi(rules.world_size.y / CELL)
	_n = _nx * _nz
	for t: TerrainType in rules.terrain_types:
		_ids.append(t.id if t != null else "")
	_t_laje = maxi(_ids.find(SemanticMapGenerator.T_LAJE), 0)
	_t_grama = maxi(_ids.find(SemanticMapGenerator.T_GRAMA), 0)
	_t_trilha = maxi(_ids.find(SemanticMapGenerator.T_TRILHA), 0)
	_t_agua = maxi(_ids.find(SemanticMapGenerator.T_AGUA), 0)
	_t_rocha = maxi(_ids.find(SemanticMapGenerator.T_ROCHA), 0)
	_t_clareira = maxi(_ids.find(SemanticMapGenerator.T_CLAREIRA), 0)
	_t_floresta = maxi(_ids.find("floresta"), 0)
	_typ.resize(_n)
	_blk.resize(_n)
	_blk.fill(FREE)
	_reg.resize(_n)
	_reg.fill(REG_NONE)
	_cross.resize(_n)
	_cross.fill(0)
	_xid.resize(_n)
	_xid.fill(0)
	_start_k = _index(0.5, 0.5)
	_ground_types()
	_border()
	_river_courses()
	_crossing_points()
	_start_clearing()
	_trails()
	_place_obstacles()
	_build_relief()
	_steep_cells()
	_repair()
	var sight: PackedByteArray = PackedByteArray()
	sight.resize(_n)
	for k: int in _n:
		sight[k] = 1 if _blk[k] == SOLID else 0
	var deck_id: PackedInt32Array = PackedInt32Array()
	var deck_p: PackedFloat32Array = PackedFloat32Array()
	_deck_planes(deck_id, deck_p)
	var map: TerrainMap = TerrainMap.for_grid(_rect, CELL, _free, sight, _hc, _wl, deck_id, deck_p)
	_relief = _relief_span()
	_seat_crossings(map)
	_smooth_types()
	var field: TerrainField = _field()
	var ctx: SemanticMapGenerator.Ctx = _ctx(map)
	var open_d: PackedFloat32Array = _distance(_free, false)
	var items: Array[Dictionary] = _decorate(ctx, field, open_d, map)
	items.append_array(_crossing_items(map))
	var blockers: Array[Dictionary] = _blockers(open_d, map)
	var shadows: Array = []
	for a: AssetModule in rules.assets:
		if a != null and a.cast_shadow:
			shadows.append(a.id)
	var colors: PackedColorArray = PackedColorArray()
	var rock: Color = Color.BLACK
	for t: TerrainType in rules.terrain_types:
		colors.append(t.color if t != null else Color.BLACK)
		if t != null and t.id == SemanticMapGenerator.T_ROCHA:
			rock = t.color
	return {"seed": seed, "start": Vector3.ZERO, "map": map, "field": field, "items": items,
		"blockers": blockers, "obstacles": _obstacles, "crossings": _crossings, "shadows": shadows,
		"rivers": _river_lines(), "relief": _relief, "wet": _d_wet, "wet_distance": rules.wet_distance,
		"colors": colors, "rock_color": rock, "ground_look": _ground_look()}


## D-117/D-123: what the ground color needs from the data (BlendedGround.ground_color, shader):
## blend sharpening, relief shading light, the darkest and brightest walkable luma.
func _ground_look() -> Dictionary:
	var top: float = 0.0
	for t: TerrainType in _rules.terrain_types:
		if t != null and t.walkable:
			top = maxf(top, BlendedGround.luma(t.color))
	return {"edge_sharpness": _rules.edge_sharpness, "shade_dir": _rules.relief_shade_dir.normalized(),
		"min_luma": _rules.min_ground_luma, "max_luma": top + BlendedGround.LUMA_HEADROOM}


# --- grid helpers -------------------------------------------------------------------------

func _index(x: float, z: float) -> int:
	var i: int = floori((x - _rect.position.x) / CELL)
	var j: int = floori((z - _rect.position.y) / CELL)
	if i < 0 or j < 0 or i >= _nx or j >= _nz:
		return -1
	return j * _nx + i


func _cx(k: int) -> float:
	return _rect.position.x + (float(k % _nx) + 0.5) * CELL


func _cz(k: int) -> float:
	return _rect.position.y + (float(k / _nx) + 0.5) * CELL


func _pos(k: int) -> Vector2:
	return Vector2(_cx(k), _cz(k))


## Calls `f(k, d)` for every cell whose center is within `r` m of `c` (d = distance).
func _disc(c: Vector2, r: float, f: Callable) -> void:
	var i0: int = maxi(floori((c.x - r - _rect.position.x) / CELL), 0)
	var i1: int = mini(floori((c.x + r - _rect.position.x) / CELL), _nx - 1)
	var j0: int = maxi(floori((c.y - r - _rect.position.y) / CELL), 0)
	var j1: int = mini(floori((c.y + r - _rect.position.y) / CELL), _nz - 1)
	var r2: float = r * r
	for j: int in range(j0, j1 + 1):
		var z: float = _rect.position.y + (float(j) + 0.5) * CELL
		for i: int in range(i0, i1 + 1):
			var x: float = _rect.position.x + (float(i) + 0.5) * CELL
			var d2: float = (x - c.x) * (x - c.x) + (z - c.y) * (z - c.y)
			if d2 <= r2:
				f.call(j * _nx + i, sqrt(d2))


static func _snap(v: float) -> float:
	return snappedf(v, SNAP)


static func _v3(p: Vector2) -> Vector3:
	return Vector3(_snap(p.x), 0.0, _snap(p.y))


# --- 1. ground types and the natural border --------------------------------------------------

func _ground_types() -> void:
	var slab: PackedFloat32Array = SemanticMapGenerator._noise_grid(
		SemanticMapGenerator._noise(_rng, SLAB_FREQUENCY), _nx, _nz, CELL)
	for k: int in _n:
		_typ[k] = _t_laje if slab[k] > _rules.slab_cut else _t_grama


func _border() -> void:
	var nz: FastNoiseLite = SemanticMapGenerator._noise(_rng, BORDER_FREQUENCY)
	var perimeter: float = 2.0 * (_rect.size.x + _rect.size.y)
	var tab: PackedFloat32Array = SemanticMapGenerator._angle_table(nz, perimeter)
	# Arcs of rock, water and forest: every kind at least once.
	var arcs: int = _rng.randi_range(_rules.border_arcs.x, _rules.border_arcs.y)
	var kinds: Array[int] = [REG_BORDER_ROCK, REG_BORDER_WATER, REG_BORDER_FOREST]
	for i: int in range(kinds.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: int = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	while kinds.size() < arcs:
		var pick: int = kinds[_rng.randi_range(0, 2)]
		if pick != kinds[kinds.size() - 1] and (kinds.size() < arcs - 1 or pick != kinds[0]):
			kinds.append(pick)
	var weights: PackedFloat32Array = PackedFloat32Array()
	var sum: float = 0.0
	for i: int in arcs:
		var w: float = _rng.randf_range(0.75, 1.25)
		weights.append(w)
		sum += w
	var a0: float = _rng.randf() * TAU
	var ends: PackedFloat32Array = PackedFloat32Array()
	var acc: float = 0.0
	for i: int in arcs:
		acc += weights[i] / sum * TAU
		ends.append(acc)
	var bw: float = _rules.border_width
	var jitter: float = _rules.border_jitter
	_border_d.resize(_n)
	for k: int in _n:
		var x: float = _cx(k)
		var z: float = _cz(k)
		var de: float = minf(minf(x - _rect.position.x, _rect.end.x - x), minf(z - _rect.position.y, _rect.end.y - z))
		var a: float = atan2(z, x)
		var depth: float = bw + BORDER_BASE + jitter * clampf(0.5 + 0.5 * SemanticMapGenerator._table_at(tab, a), 0.0, 1.0)
		_border_d[k] = de - depth
		if de >= depth:
			continue
		var u: float = fposmod(a - a0, TAU)
		var arc: int = 0
		while arc < arcs - 1 and u > ends[arc]:
			arc += 1
		var kind: int = kinds[arc]
		_reg[k] = kind
		match kind:
			REG_BORDER_WATER:
				_blk[k] = WATER
				_typ[k] = _t_agua
			REG_BORDER_FOREST:
				_blk[k] = SOLID
				_typ[k] = _t_floresta
			_:
				_blk[k] = SOLID
				_typ[k] = _t_rocha


# --- 2. rivers and crossings -----------------------------------------------------------------

func _river_courses() -> void:
	var count: int = _rng.randi_range(_rules.river_count.x, _rules.river_count.y)
	var theta: float = _rng.randf() * TAU
	for r: int in count:
		var th: float = theta if r == 0 else theta + PI + _rng.randf_range(-0.35, 0.35)
		var nrm: Vector2 = Vector2(cos(th), sin(th))
		var tan: Vector2 = Vector2(-nrm.y, nrm.x)
		var off: float = _rng.randf_range(_rules.world_river_offset.x, _rules.world_river_offset.y)
		var ph1: float = _rng.randf() * TAU
		var ph2: float = _rng.randf() * TAU
		var ph3: float = _rng.randf() * TAU
		var wave: float = _rules.river_wavelength
		var amp: float = _rules.river_meander
		var hw: Vector2 = _rules.river_half_width_world
		var pts: PackedVector2Array = PackedVector2Array()
		var widths: PackedFloat32Array = PackedFloat32Array()
		var s: float = -RIVER_HALF_LENGTH
		while s <= RIVER_HALF_LENGTH:
			var lateral: float = off + amp * (0.7 * sin(TAU * s / wave + ph1) + 0.3 * sin(TAU * s / (wave * 0.41) + ph2))
			var p: Vector2 = nrm * lateral + tan * s
			var w: float = lerpf(hw.x, hw.y, 0.5 + 0.5 * sin(TAU * s / (wave * 1.7) + ph3))
			if _rect.grow(w + 2.0).has_point(p):
				pts.append(p)
				widths.append(w)
			s += CELL
		for i: int in pts.size():
			_disc(pts[i], widths[i], _stamp_water)
		_rivers.append({"pts": pts, "w": widths})


func _stamp_water(k: int, _d: float) -> void:
	if _reg[k] == REG_BORDER_ROCK or _reg[k] == REG_BORDER_FOREST:
		return
	_blk[k] = WATER
	_typ[k] = _t_agua
	if _reg[k] == REG_NONE:
		_reg[k] = REG_RIVER


func _crossing_points() -> void:
	var made: int = 0
	var half_w: float = _rules.crossing_width * 0.5
	for rv: Dictionary in _rivers:
		var pts: PackedVector2Array = rv["pts"]
		var widths: PackedFloat32Array = rv["w"]
		# Inner stretch of the course: both banks well inside the border.
		var first: int = -1
		var last: int = -1
		for i: int in pts.size():
			var k: int = _index(pts[i].x, pts[i].y)
			if k >= 0 and _border_d[k] > widths[i] + CROSSING_BANK + 8.0:
				if first < 0:
					first = i
				last = i
		if first < 0 or last - first < 20:
			continue
		var count: int = _rng.randi_range(_rules.crossings_per_river.x, _rules.crossings_per_river.y)
		for c: int in count:
			var base: float = lerpf(float(first), float(last), (float(c) + 0.5) / float(count))
			base += _rng.randf_range(-0.18, 0.18) * float(last - first) / float(count)
			for t: int in CROSSING_TRIES:
				var shift: float = CROSSING_SHIFT * float((t + 1) / 2) * (1.0 if t % 2 == 1 else -1.0)
				var i: int = clampi(roundi(base + shift), first + 2, last - 2)
				var along: Vector2 = (pts[i + 2] - pts[i - 2]).normalized()
				var across: Vector2 = Vector2(-along.y, along.x)
				var span: float = widths[i] + CROSSING_BANK
				# The banks: first dry cell past the water on each side, plus room.
				var a: Vector2 = _bank(pts[i], -across, span)
				var b: Vector2 = _bank(pts[i], across, span)
				if a.x == INF or b.x == INF:
					continue
				var kind: String = CROSS_FORD if made == 0 else (CROSS_BRIDGE if made == 1 else (CROSS_FORD if _rng.randf() < 0.5 else CROSS_BRIDGE))
				_crossings.append({"kind": kind, "a": _v3(a), "b": _v3(b), "width": _rules.crossing_width})
				made += 1
				_mark_crossing(a, b, half_w)
				break


## Bank point along `dir` from the river point `p`: past every water cell, `span` m at least.
func _bank(p: Vector2, dir: Vector2, span: float) -> Vector2:
	var d: float = 0.0
	var wet_end: float = 0.0
	while d < span + 12.0:
		var q: Vector2 = p + dir * d
		var k: int = _index(q.x, q.y)
		if k < 0 or _border_d[k] < 4.0:
			return Vector2.INF
		if _blk[k] == WATER:
			wet_end = d
		elif d > wet_end + CROSSING_BANK and d >= span:
			return p + dir * (wet_end + CROSSING_BANK)
		d += 0.5
	return Vector2.INF


func _mark_crossing(a: Vector2, b: Vector2, half_w: float) -> void:
	var r: float = half_w + 1.0
	var box: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(r)
	var i0: int = maxi(floori((box.position.x - _rect.position.x) / CELL), 0)
	var i1: int = mini(floori((box.end.x - _rect.position.x) / CELL), _nx - 1)
	var j0: int = maxi(floori((box.position.y - _rect.position.y) / CELL), 0)
	var j1: int = mini(floori((box.end.y - _rect.position.y) / CELL), _nz - 1)
	for j: int in range(j0, j1 + 1):
		for i: int in range(i0, i1 + 1):
			var k: int = j * _nx + i
			var q: Vector2 = _pos(k)
			var d: float = Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q)
			if d <= half_w and _border_d[k] > 0.0:
				_cross[k] = 1
				_xid[k] = _crossings.size()
				_blk[k] = FREE


# --- 3. start clearing and trails ------------------------------------------------------------

func _start_clearing() -> void:
	var r0: float = _rules.start_clear_radius
	var nz: FastNoiseLite = SemanticMapGenerator._noise(_rng, 0.08)
	var tab: PackedFloat32Array = SemanticMapGenerator._angle_table(nz, TAU * r0)
	for k: int in _n:
		var p: Vector2 = _pos(k)
		var d: float = p.length()
		if d > r0 + 6.0:
			continue
		if d <= r0 + 2.0:
			_blk[k] = FREE
			_reg[k] = REG_NONE
		if d <= r0 + 3.0 + 2.0 * SemanticMapGenerator._table_at(tab, atan2(p.y, p.x)) and _blk[k] == FREE:
			_typ[k] = _t_clareira
	# Other clearings around the world.
	var n: int = _rng.randi_range(_rules.world_clearings.x, _rules.world_clearings.y)
	for c: int in n:
		var p: Vector2 = Vector2(_rng.randf_range(_rect.position.x, _rect.end.x), _rng.randf_range(_rect.position.y, _rect.end.y)) * 0.8
		var r: float = _rng.randf_range(_rules.world_clearing_radius.x, _rules.world_clearing_radius.y)
		_disc(p, r, _paint_clearing)


func _paint_clearing(k: int, _d: float) -> void:
	if _blk[k] == FREE and _typ[k] != _t_agua:
		_typ[k] = _t_clareira


func _trails() -> void:
	var hw: float = _rules.world_trail_half_width
	for c: Dictionary in _crossings:
		var a: Vector3 = c["a"]
		var b: Vector3 = c["b"]
		var near: Vector2 = Vector2(a.x, a.z) if Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length() else Vector2(b.x, b.z)
		var far: Vector2 = Vector2(b.x, b.z) if near == Vector2(a.x, a.z) else Vector2(a.x, a.z)
		_trail(near.normalized() * _rules.start_clear_radius, near, hw)
		_trail(far, far + (far - near).normalized() * 30.0, hw)
	# A ring trail around the start.
	var ph: float = _rng.randf() * TAU
	var steps: int = ceili(TAU * RING_TRAIL_RADIUS / CELL)
	for s: int in steps:
		var a: float = TAU * float(s) / float(steps)
		var r: float = RING_TRAIL_RADIUS + TRAIL_WOBBLE * sin(a * 5.0 + ph)
		_disc(Vector2(cos(a), sin(a)) * r, hw, _paint_trail)


func _trail(from: Vector2, to: Vector2, hw: float) -> void:
	var length: float = from.distance_to(to)
	if length < 1.0:
		return
	var dir: Vector2 = (to - from) / length
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var ph: float = _rng.randf() * TAU
	var s: float = 0.0
	while s <= length:
		var wob: float = TRAIL_WOBBLE * sin(TAU * s / TRAIL_WAVE + ph) * clampf(minf(s, length - s) / 8.0, 0.0, 1.0)
		_disc(from + dir * s + side * wob, hw, _paint_trail)
		s += CELL


func _paint_trail(k: int, _d: float) -> void:
	if _blk[k] == FREE and _cross[k] == 0 and _typ[k] != _t_agua:
		_typ[k] = _t_trilha


# --- 4. obstacles ----------------------------------------------------------------------------

func _place_obstacles() -> void:
	var water_d: PackedFloat32Array = _distance(_mask_of(WATER), false)
	var r0: float = _rules.start_clear_radius
	var kinds: Array[String] = [KIND_GROVE, KIND_ROCK, KIND_RUIN]
	# The ring around the start: long planted beds (arcs) all around the clearing with
	# passages between them, and just past them a few real obstacles (every kind), so she
	# starts with scenery in sight and something to kite around.
	var slots: int = _rng.randi_range(_rules.start_ring_slots.x, _rules.start_ring_slots.y)
	var r_in: float = _rules.start_ring.x
	var depth: float = _rules.start_ring.y - _rules.start_ring.x
	var gap_a: float = _rules.start_ring_gap / r_in
	var a0: float = _rng.randf() * TAU
	for i: int in slots:
		var s0: float = a0 + TAU * float(i) / float(slots) + gap_a * 0.5
		var s1: float = a0 + TAU * float(i + 1) / float(slots) - gap_a * 0.5
		_add_arc_bed(s0, s1, r_in, depth * _rng.randf_range(0.8, 1.0))
	var hard: int = _rng.randi_range(_rules.start_ring_obstacles.x, _rules.start_ring_obstacles.y)
	var h0: float = _rng.randf() * TAU
	for h: int in hard:
		var r: float = _rng.randf_range(_rules.start_ring_obstacle_radius.x, _rules.start_ring_obstacle_radius.y)
		var d: float = _rules.start_ring.y + _rules.start_ring_gap + r * (1.0 + OBSTACLE_WOBBLE)
		var a: float = h0 + TAU * (float(h) + _rng.randf_range(-0.15, 0.15)) / float(hard)
		_add_obstacle(kinds[h % kinds.size()], Vector2(cos(a), sin(a)) * d, r)
	var want: int = _rng.randi_range(_rules.obstacle_count.x, _rules.obstacle_count.y)
	var tries: int = 0
	while _obstacles.size() < want and tries < OBSTACLE_TRIES:
		tries += 1
		var u: float = _rng.randf()
		var kind: String = KIND_ROCK if u < KIND_WEIGHTS[0] else (KIND_GROVE if u < KIND_WEIGHTS[0] + KIND_WEIGHTS[1] else KIND_RUIN)
		var range_r: Vector2 = _rules.rock_radius if kind == KIND_ROCK else (_rules.grove_radius if kind == KIND_GROVE else _rules.world_ruin_radius)
		var r: float = _rng.randf_range(range_r.x, range_r.y)
		var reach: float = r * (1.0 + OBSTACLE_WOBBLE)
		var p: Vector2 = Vector2(_rng.randf_range(_rect.position.x, _rect.end.x), _rng.randf_range(_rect.position.y, _rect.end.y))
		var k: int = _index(p.x, p.y)
		if k < 0 or _blk[k] != FREE or _cross[k] == 1:
			continue
		if p.length() < r0 + reach + OBSTACLE_START_GAP:
			continue
		if _border_d[k] < reach + OBSTACLE_BORDER_GAP or water_d[k] < reach + OBSTACLE_WATER_GAP:
			continue
		if not _room_for(p, reach):
			continue
		_add_obstacle(kind, p, r)


## A planted bed along the arc [a0, a1] (rad) of the ring from `r_in` (cell centers) to
## `r_in` + `depth`, with rounded ends: stops units, not the sight.
func _add_arc_bed(a0: float, a1: float, r_in: float, depth: float) -> void:
	var r_out: float = r_in + depth
	var mid: float = r_in + depth * 0.5
	var half: float = depth * 0.5
	var reach: float = r_out + 1.0
	var c0: Vector2 = Vector2(cos(a0), sin(a0))
	var c1: Vector2 = Vector2(cos(a1), sin(a1))
	var box: Rect2 = Rect2(c0 * r_in, Vector2.ZERO).expand(c0 * r_out).expand(c1 * r_in).expand(c1 * r_out)
	var steps: int = 16
	for i: int in steps + 1:
		var a: float = lerpf(a0, a1, float(i) / float(steps))
		box = box.expand(Vector2(cos(a), sin(a)) * r_out)
	box = box.grow(1.0)
	var i0: int = maxi(floori((box.position.x - _rect.position.x) / CELL), 0)
	var i1: int = mini(floori((box.end.x - _rect.position.x) / CELL), _nx - 1)
	var j0: int = maxi(floori((box.position.y - _rect.position.y) / CELL), 0)
	var j1: int = mini(floori((box.end.y - _rect.position.y) / CELL), _nz - 1)
	var span: float = a1 - a0
	for j: int in range(j0, j1 + 1):
		for i: int in range(i0, i1 + 1):
			var k: int = j * _nx + i
			var q: Vector2 = _pos(k)
			var rad: float = q.length()
			if rad < r_in or rad > reach:
				continue
			var u: float = fposmod(atan2(q.y, q.x) - a0, TAU)
			if u > span:
				continue
			# Distance (m) to the nearer end along the arc: rounded caps there.
			var to_end: float = minf(u, span - u) * mid
			var ok: bool = rad <= r_out
			if to_end < half:
				ok = Vector2(rad - mid, half - to_end).length() <= half
			if not ok or _cross[k] == 1:
				continue
			_blk[k] = BED
			_reg[k] = REG_BED
			_typ[k] = _t_clareira
	var n: int = maxi(ceili(span * mid / 2.0), 1)
	for i: int in n + 1:
		var a: float = lerpf(a0, a1, float(i) / float(n))
		_beds.append(Vector3(cos(a) * mid, sin(a) * mid, half + 0.5))


## No other obstacle nor crossing too close to an obstacle of reach `reach` at `p`.
func _room_for(p: Vector2, reach: float) -> bool:
	for o: Dictionary in _obstacles:
		var q: Vector3 = o["pos"]
		var other: float = float(o["radius"]) * (1.0 + OBSTACLE_WOBBLE)
		if Vector2(q.x, q.z).distance_to(p) < reach + other + _rules.obstacle_gap:
			return false
	for b: Vector3 in _beds:
		if Vector2(b.x, b.y).distance_to(p) < reach + b.z + _rules.obstacle_gap:
			return false
	for c: Dictionary in _crossings:
		var a: Vector3 = c["a"]
		var b: Vector3 = c["b"]
		var d: float = Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(p)
		if d < reach + OBSTACLE_CROSSING_GAP:
			return false
	return true


func _add_obstacle(kind: String, p: Vector2, r: float) -> void:
	var ph1: float = _rng.randf() * TAU
	var ph2: float = _rng.randf() * TAU
	var reg: int = REG_ROCK if kind == KIND_ROCK else (REG_GROVE if kind == KIND_GROVE else (REG_BED if kind == KIND_BED else REG_RUIN))
	var t: int = _t_rocha if kind == KIND_ROCK else (_t_floresta if kind == KIND_GROVE else (_t_clareira if kind == KIND_BED else _t_laje))
	var blk: int = BED if kind == KIND_BED else SOLID
	var reach: float = r * (1.0 + OBSTACLE_WOBBLE)
	var cells: PackedInt32Array = PackedInt32Array()
	var i0: int = maxi(floori((p.x - reach - _rect.position.x) / CELL), 0)
	var i1: int = mini(floori((p.x + reach - _rect.position.x) / CELL), _nx - 1)
	var j0: int = maxi(floori((p.y - reach - _rect.position.y) / CELL), 0)
	var j1: int = mini(floori((p.y + reach - _rect.position.y) / CELL), _nz - 1)
	for j: int in range(j0, j1 + 1):
		for i: int in range(i0, i1 + 1):
			var k: int = j * _nx + i
			var q: Vector2 = _pos(k) - p
			var a: float = atan2(q.y, q.x)
			var rr: float = r * (1.0 + OBSTACLE_WOBBLE * (0.65 * sin(3.0 * a + ph1) + 0.35 * sin(5.0 * a + ph2)))
			if kind == KIND_RUIN:
				# Ruins read square-ish (walls), groves and outcrops round.
				rr *= 1.0 / maxf(maxf(absf(cos(a)), absf(sin(a))), 0.75)
			if q.length() <= rr:
				cells.append(k)
	var center: int = _index(p.x, p.y)
	if not cells.has(center):
		cells.append(center)
	for k: int in cells:
		if _cross[k] == 1:
			continue
		_blk[k] = blk
		_reg[k] = reg
		_typ[k] = t
	if kind == KIND_BED:
		_beds.append(Vector3(p.x, p.y, reach))
		return
	_obstacles.append({"kind": kind, "pos": _v3(p), "radius": _snap(r)})


# --- 4b. relief (D-117) --------------------------------------------------------------------------

func _ci(i: int, j: int) -> int:
	return j * _cnx + i


## Ground heights at the cell corners (_hc) and the water surface per cell (_wl): see the header.
## The noise span is measured once and rescaled so the walkable ground spans the middle of
## relief_range.
func _build_relief() -> void:
	_cnx = _nx + 1
	_distances()
	_axis_points()
	_raw_noise()
	_corner_info()
	_pick_cliffs()
	_terrain_parts()
	var target: float = lerpf(_rules.relief_range.x, _rules.relief_range.y, RELIEF_AIM)
	# The walkable span grows about linearly with the noise span: secant steps.
	var span0: float = target * SPAN_FIRST
	_shape(span0)
	var got0: float = _walk_span()
	if absf(got0 - target) > RELIEF_TOL:
		var span1: float = maxf(span0 + (target - got0) / SPAN_SLOPE, SPAN_MIN)
		_shape(span1)
		var got1: float = _walk_span()
		if absf(got1 - target) > RELIEF_TOL and absf(got1 - got0) > 0.05:
			_shape(maxf(span1 + (target - got1) * (span1 - span0) / (got1 - got0), SPAN_MIN))
	# Datum: the start clearing at START_DATUM m (nothing assumes the ground at 0, D-117).
	var lo: float = _at(_hc, Vector2.ZERO) - START_DATUM
	for c: int in _hc.size():
		_hc[c] -= lo
	for k: int in _n:
		if _wl[k] > -INF:
			_wl[k] -= lo
	for a: int in _ax_level.size():
		_ax_level[a] -= lo
	for x: int in _deck.size():
		_deck[x] -= Vector2(lo, lo)


## Distances (m, chamfer, cell centers): to the rivers (the nearest axis point comes later) and
## to any water (type agua).
func _distances() -> void:
	var riv: PackedByteArray = PackedByteArray()
	riv.resize(_n)
	var wet: PackedByteArray = PackedByteArray()
	wet.resize(_n)
	for k: int in _n:
		var w: bool = _typ[k] == _t_agua
		wet[k] = 1 if w else 0
		riv[k] = 1 if w and _reg[k] != REG_BORDER_WATER else 0
	_d_riv = _distance(riv, false)
	_d_wet = _distance(wet, false)


## Axis points of the rivers inside the world and, per cell, the nearest one (_riv_label).
func _axis_points() -> void:
	var seeds: PackedInt32Array = PackedInt32Array()
	seeds.resize(_n)
	seeds.fill(-1)
	for r: int in _rivers.size():
		var pts: PackedVector2Array = _rivers[r]["pts"]
		var widths: PackedFloat32Array = _rivers[r]["w"]
		var first: int = _ax_p.size()
		for i: int in pts.size():
			var k: int = _index(pts[i].x, pts[i].y)
			if k < 0:
				continue
			if seeds[k] < 0:
				seeds[k] = _ax_p.size()
			_ax_p.append(pts[i])
			_ax_w.append(widths[i])
			_ax_river.append(r)
		_rivers[r]["first"] = first
		_rivers[r]["count"] = _ax_p.size() - first
	_ax_level.resize(_ax_p.size())
	_ax_level.fill(0.0)
	_riv_label = _labels(seeds)


## Nearest seed label of every cell (chamfer propagation of `seeds`, -1 = no seed).
func _labels(seeds: PackedInt32Array) -> PackedInt32Array:
	var d: PackedFloat32Array = PackedFloat32Array()
	d.resize(_n)
	var lab: PackedInt32Array = seeds.duplicate()
	for k: int in _n:
		d[k] = 0.0 if seeds[k] >= 0 else BIG
	var diag: float = CELL * SQRT2
	for j: int in _nz:
		for i: int in _nx:
			var k: int = j * _nx + i
			if i > 0 and d[k - 1] + CELL < d[k]:
				d[k] = d[k - 1] + CELL
				lab[k] = lab[k - 1]
			if j > 0:
				var u: int = k - _nx
				if d[u] + CELL < d[k]:
					d[k] = d[u] + CELL
					lab[k] = lab[u]
				if i > 0 and d[u - 1] + diag < d[k]:
					d[k] = d[u - 1] + diag
					lab[k] = lab[u - 1]
				if i < _nx - 1 and d[u + 1] + diag < d[k]:
					d[k] = d[u + 1] + diag
					lab[k] = lab[u + 1]
	for j: int in range(_nz - 1, -1, -1):
		for i: int in range(_nx - 1, -1, -1):
			var k: int = j * _nx + i
			if i < _nx - 1 and d[k + 1] + CELL < d[k]:
				d[k] = d[k + 1] + CELL
				lab[k] = lab[k + 1]
			if j < _nz - 1:
				var dn: int = k + _nx
				if d[dn] + CELL < d[k]:
					d[k] = d[dn] + CELL
					lab[k] = lab[dn]
				if i < _nx - 1 and d[dn + 1] + diag < d[k]:
					d[k] = d[dn + 1] + diag
					lab[k] = lab[dn + 1]
				if i > 0 and d[dn - 1] + diag < d[k]:
					d[k] = d[dn - 1] + diag
					lab[k] = lab[dn - 1]
	return lab


## Multi-octave noise (FBM plus ridged crests) at the corners, scaled to about [0, 1] by its
## robust range (sampled every NOISE_STEP m, bilinear in between).
func _raw_noise() -> void:
	var fbm: FastNoiseLite = SemanticMapGenerator._noise(_rng, _rules.relief_frequency)
	fbm.fractal_octaves = _rules.relief_octaves
	fbm.fractal_gain = NOISE_GAIN
	var ridge: FastNoiseLite = SemanticMapGenerator._noise(_rng, _rules.relief_frequency * RIDGE_FREQ)
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var gn: int = ceili(_rect.size.x / NOISE_STEP) + 1
	var gm: int = ceili(_rect.size.y / NOISE_STEP) + 1
	var coarse: PackedFloat32Array = PackedFloat32Array()
	coarse.resize(gn * gm)
	for b: int in gm:
		var z: float = _rect.position.y + float(b) * NOISE_STEP
		for a: int in gn:
			var x: float = _rect.position.x + float(a) * NOISE_STEP
			coarse[b * gn + a] = fbm.get_noise_2d(x, z) + RIDGE_WEIGHT * ridge.get_noise_2d(x, z)
	var nc: int = _cnx * (_nz + 1)
	_raw.resize(nc)
	for j: int in _nz + 1:
		var fz: float = float(j) * CELL / NOISE_STEP
		var b0: int = mini(int(fz), gm - 2)
		var tz: float = fz - float(b0)
		for i: int in _cnx:
			var fx: float = float(i) * CELL / NOISE_STEP
			var a0: int = mini(int(fx), gn - 2)
			var tx: float = fx - float(a0)
			var k: int = b0 * gn + a0
			_raw[_ci(i, j)] = _tri_lerp(coarse, k, gn, tx, tz)
	var sample: PackedFloat32Array = PackedFloat32Array()
	for c: int in range(0, nc, 7):
		sample.append(_raw[c])
	sample.sort()
	var lo: float = sample[int(float(sample.size() - 1) * SPAN_LOW)]
	var hi: float = sample[int(float(sample.size() - 1) * SPAN_HIGH)]
	var inv: float = 1.0 / maxf(hi - lo, 0.0001)
	# Partial histogram equalization: the heights spread over the span (no crowded middle
	# band), the slopes steepen between the levels and the lowlands and tops ease.
	var cdf: PackedFloat32Array = PackedFloat32Array()
	cdf.resize(EQ_BINS + 1)
	cdf.fill(0.0)
	for v: float in sample:
		cdf[clampi(int((v - lo) * inv * float(EQ_BINS)), 0, EQ_BINS)] += 1.0
	var acc: float = 0.0
	for b: int in EQ_BINS + 1:
		acc += cdf[b]
		cdf[b] = acc / float(sample.size())
	for c: int in nc:
		var u: float = (_raw[c] - lo) * inv
		var f: float = clampf(u, 0.0, 1.0) * float(EQ_BINS)
		var b0: int = mini(int(f), EQ_BINS - 1)
		var eq: float = lerpf(cdf[b0], cdf[b0 + 1], f - float(b0))
		_raw[c] = lerpf(u, eq + (u - clampf(u, 0.0, 1.0)), EQUALIZE)


## Odd corners of `t` on the 2 m triangles of the even ones (split along (0, 0)-(2, 2)).
func _even_triangles(t: PackedFloat32Array) -> void:
	for j: int in _nz + 1:
		for i: int in _cnx:
			if i % 2 == 0 and j % 2 == 0:
				continue
			var i0: int = mini(i - i % 2, _nx - 2)
			var j0: int = mini(j - j % 2, _nz - 2)
			var tx: float = float(i - i0) * 0.5
			var tz: float = float(j - j0) * 0.5
			var k: int = _ci(i0, j0)
			var h00: float = t[k]
			var h20: float = t[k + 2]
			var h02: float = t[k + 2 * _cnx]
			var h22: float = t[k + 2 * _cnx + 2]
			if tx >= tz:
				t[_ci(i, j)] = h00 + (h20 - h00) * tx + (h22 - h20) * tz
			else:
				t[_ci(i, j)] = h00 + (h02 - h00) * tz + (h22 - h02) * tx


## Coarse grid value at (tx, tz) of the quad at k: two triangles split along (0, 0)-(1, 1), the
## split of the ground mesh (BlendedGround), so the drawn ground follows the logical one.
static func _tri_lerp(g: PackedFloat32Array, k: int, gn: int, tx: float, tz: float) -> float:
	if tx >= tz:
		return g[k] + (g[k + 1] - g[k]) * tx + (g[k + gn + 1] - g[k + 1]) * tz
	return g[k] + (g[k + gn] - g[k]) * tz + (g[k + gn + 1] - g[k + gn]) * tx


## Per corner: distance to the rivers (m, from the edge of the water), nearest axis point,
## and what touches it (river water, deep border water, a ford's water, a bridge deck, dry cells).
var _c_driv: PackedFloat32Array = PackedFloat32Array()
var _c_label: PackedInt32Array = PackedInt32Array()
var _c_kind: PackedByteArray = PackedByteArray()
var _c_dry: PackedFloat32Array = PackedFloat32Array()
var _c_xid: PackedInt32Array = PackedInt32Array()
var _c_start: PackedFloat32Array = PackedFloat32Array()


func _corner_info() -> void:
	var nc: int = _cnx * (_nz + 1)
	_c_driv.resize(nc)
	_c_label.resize(nc)
	_c_kind.resize(nc)
	_c_dry.resize(nc)
	_c_dry.fill(0.0)
	_c_xid.resize(nc)
	_c_xid.fill(0)
	_c_start.resize(nc)
	# Class of every cell: dry, river water, deep border water, a ford's water, a bridge deck.
	var bridge: PackedByteArray = PackedByteArray()
	bridge.resize(_crossings.size() + 1)
	bridge.fill(0)
	for x: int in _crossings.size():
		bridge[x + 1] = 1 if str(_crossings[x]["kind"]) == CROSS_BRIDGE else 0
	var cls: PackedByteArray = PackedByteArray()
	cls.resize(_n)
	for k: int in _n:
		var x: int = _xid[k]
		if _typ[k] != _t_agua:
			cls[k] = CC_DRY
		elif x > 0 and bridge[x] == 0:
			cls[k] = CC_FORD
		elif _reg[k] == REG_BORDER_WATER:
			cls[k] = CC_BORDER
		else:
			cls[k] = CC_RIVER
	for j: int in _nz + 1:
		var j0: int = maxi(j - 1, 0)
		var j1: int = mini(j, _nz - 1)
		var z: float = _rect.position.y + float(j) * CELL
		for i: int in _cnx:
			var c: int = j * _cnx + i
			var i0: int = maxi(i - 1, 0)
			var i1: int = mini(i, _nx - 1)
			var best: float = BIG
			var lab: int = -1
			var seen: int = 0
			var xid: int = 0
			for cj: int in range(j0, j1 + 1):
				for ck: int in range(cj * _nx + i0, cj * _nx + i1 + 1):
					if _d_riv[ck] < best:
						best = _d_riv[ck]
						lab = _riv_label[ck]
					var cc: int = cls[ck]
					seen |= 1 << cc
					if cc == CC_FORD:
						xid = _xid[ck]
			_c_driv[c] = maxf(best - 0.5, 0.0)
			_c_label[c] = lab
			var kind: int = CK_LAND
			if seen & (1 << CC_FORD) != 0:
				kind = CK_FORD
				_c_xid[c] = xid
				_c_dry[c] = _dry_steps(cls, i, j, seen)
			elif seen & (1 << CC_RIVER) != 0:
				kind = CK_LIP if seen & (1 << CC_DRY) != 0 else CK_BED
				if kind == CK_BED:
					_c_dry[c] = _dry_steps(cls, i, j, seen)
			elif seen & (1 << CC_BORDER) != 0:
				kind = CK_BORDER
			_c_kind[c] = kind
			var x: float = _rect.position.x + float(i) * CELL
			_c_start[c] = sqrt(x * x + z * z)


## Cells (0, 1 or 2) from corner (i, j) of a ford to the dry ground: 0 when a touching cell is
## dry, 1 when one cell farther is, else 2.
func _dry_steps(cls: PackedByteArray, i: int, j: int, seen: int) -> float:
	if seen & (1 << CC_DRY) != 0:
		return 0.0
	for cj: int in range(maxi(j - 2, 0), mini(j + 1, _nz - 1) + 1):
		for ci: int in range(maxi(i - 2, 0), mini(i + 1, _nx - 1) + 1):
			if cls[cj * _nx + ci] == CC_DRY:
				return 1.0
	return 2.0


## Escarpments: [center, along (unit), step height, length] placed away from the start, the
## rivers, the crossings, the border and each other.
func _pick_cliffs() -> void:
	var want: int = _rng.randi_range(CLIFF_COUNT.x, CLIFF_COUNT.y)
	var tries: int = 0
	while _cliffs.size() < want and tries < CLIFF_TRIES:
		tries += 1
		var c: Vector2 = Vector2(_rng.randf_range(_rect.position.x, _rect.end.x), _rng.randf_range(_rect.position.y, _rect.end.y))
		var a: float = _rng.randf() * TAU
		var u: Vector2 = Vector2(cos(a), sin(a))
		var nrm: Vector2 = Vector2(-u.y, u.x)
		var length: float = _rng.randf_range(CLIFF_LENGTH.x, CLIFF_LENGTH.y)
		var step: float = _rng.randf_range(CLIFF_STEP.x, CLIFF_STEP.y)
		var ok: bool = true
		for other: Dictionary in _cliffs:
			if (other["c"] as Vector2).distance_to(c) < CLIFF_SPACING + (length + float(other["len"])) * 0.5:
				ok = false
				break
		var s: float = -length * 0.5
		while ok and s <= length * 0.5:
			for d: float in [-6.0, 0.0, 10.0]:
				var p: Vector2 = c + u * s + nrm * d
				var k: int = _index(p.x, p.y)
				if k < 0 or _border_d[k] < CLIFF_GAP_BORDER or _d_riv[k] < CLIFF_GAP_WATER \
						or p.length() < _rules.start_clear_radius + CLIFF_GAP_START:
					ok = false
					break
				for cr: Dictionary in _crossings:
					var ca: Vector3 = cr["a"]
					var cb: Vector3 = cr["b"]
					if Geometry2D.get_closest_point_to_segment(p, Vector2(ca.x, ca.z), Vector2(cb.x, cb.z)).distance_to(p) < CLIFF_GAP_CROSSING:
						ok = false
						break
				if not ok:
					break
			s += 4.0
		if ok:
			_cliffs.append({"c": c, "u": u, "a": step, "len": length})


## Span-independent parts of the terrain per corner: valley carving, escarpments, start bias
## weight and the relief kept around the start; distance to the nearest ford.
var _c_valley: PackedFloat32Array = PackedFloat32Array()
var _c_cliff: PackedFloat32Array = PackedFloat32Array()
var _c_bias: PackedFloat32Array = PackedFloat32Array()
var _c_keep: PackedFloat32Array = PackedFloat32Array()
var _c_ford: PackedFloat32Array = PackedFloat32Array()
var _c_crest: PackedFloat32Array = PackedFloat32Array()


func _terrain_parts() -> void:
	var nc: int = _cnx * (_nz + 1)
	_c_valley.resize(nc)
	_c_cliff.resize(nc)
	_c_cliff.fill(0.0)
	_c_bias.resize(nc)
	_c_keep.resize(nc)
	_c_ford.resize(nc)
	_c_ford.fill(BIG)
	var r0: float = _rules.start_clear_radius
	var fords: Array[Vector4] = []
	for cr: Dictionary in _crossings:
		if str(cr["kind"]) == CROSS_FORD:
			var fa: Vector3 = cr["a"]
			var fb: Vector3 = cr["b"]
			fords.append(Vector4(fa.x, fa.z, fb.x, fb.z))
	for c: int in nc:
		var v: float = _c_driv[c]
		_c_valley[c] = VALLEY_DEPTH * exp(-(v * v) / (VALLEY_SIGMA * VALLEY_SIGMA))
		var r: float = _c_start[c]
		_c_bias[c] = exp(-(r * r) / (START_BIAS_SIGMA * START_BIAS_SIGMA))
		_c_keep[c] = lerpf(START_KEEP, 1.0, smoothstep(r0, r0 + START_BLEND, r))
		if fords.is_empty() or _c_label[c] < 0 or v > FORD_STRETCH + FORD_BANK_FLAT + BANK_BLEND:
			continue
		var p: Vector2 = _rect.position + Vector2(float(c % _cnx), float(c / _cnx)) * CELL
		for f: Vector4 in fords:
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, Vector2(f.x, f.y), Vector2(f.z, f.w))
			_c_ford[c] = minf(_c_ford[c], q.distance_to(p))
	for cl: Dictionary in _cliffs:
		_add_cliff(_c_cliff, cl)
	_crests()


## Crests and knolls: sharp ridged noise (CREST_AMP m) of a few tens of meters, eased in the
## river valleys (they keep their floor).
func _crests() -> void:
	var nc: int = _cnx * (_nz + 1)
	_c_crest.resize(nc)
	var rn: FastNoiseLite = SemanticMapGenerator._noise(_rng, CREST_FREQUENCY)
	rn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rn.fractal_octaves = CREST_OCTAVES
	var gn: int = ceili(_rect.size.x / NOISE_STEP) + 1
	var gm: int = ceili(_rect.size.y / NOISE_STEP) + 1
	var coarse: PackedFloat32Array = PackedFloat32Array()
	coarse.resize(gn * gm)
	for b: int in gm:
		var z: float = _rect.position.y + float(b) * NOISE_STEP
		for a: int in gn:
			coarse[b * gn + a] = rn.get_noise_2d(_rect.position.x + float(a) * NOISE_STEP, z)
	for j: int in _nz + 1:
		var fz: float = float(j) * CELL / NOISE_STEP
		var b0: int = mini(int(fz), gm - 2)
		var tz: float = fz - float(b0)
		for i: int in _cnx:
			var fx: float = float(i) * CELL / NOISE_STEP
			var a0: int = mini(int(fx), gn - 2)
			var k: int = b0 * gn + a0
			var tx: float = fx - float(a0)
			var v: float = _tri_lerp(coarse, k, gn, tx, tz)
			var c: int = _ci(i, j)
			_c_crest[c] = CREST_AMP * (0.5 + 0.5 * v) * (1.0 - _c_valley[c] / VALLEY_DEPTH) 					* smoothstep(CREST_START.x, CREST_START.y, _c_start[c])


## Heights for a noise span (m): terrain (noise, valleys, start, escarpments), then the rivers,
## fords and bridges on top.
func _shape(span: float) -> void:
	var nc: int = _cnx * (_nz + 1)
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(nc)
	for c: int in nc:
		t[c] = _raw[c] * span - _c_valley[c]
	# Start clearing: brought to a middle level, then almost flat inside its radius.
	var sample: PackedFloat32Array = PackedFloat32Array()
	for c: int in range(0, nc, 11):
		sample.append(t[c])
	sample.sort()
	var level: float = sample[int(float(sample.size() - 1) * START_LEVEL)]
	var oc: int = _ci(roundi(-_rect.position.x / CELL), roundi(-_rect.position.y / CELL))
	var bias: float = level - t[oc]
	var mid: float = t[oc] + bias
	for c: int in nc:
		t[c] = mid + (t[c] + bias * _c_bias[c] + _c_crest[c] - mid) * _c_keep[c]
	# The broad terrain lies on the 2 m triangles of the drawn ground (odd corners from the even
	# ones); the 1 m detail (cliffs, river banks) comes on top.
	_even_triangles(t)
	for c: int in nc:
		t[c] += _c_cliff[c]
	_river_levels(t)
	_hc.resize(nc)
	for c: int in nc:
		var kind: int = _c_kind[c]
		var lab: int = _c_label[c]
		var w: float = _ax_level[lab] if lab >= 0 else t[c]
		match kind:
			CK_FORD:
				_hc[c] = maxf(w - FORD_DEPTH, w + LIP - FORD_GRADE * _c_dry[c])
			CK_BED:
				# The bed slopes down from the lip (no 1 m cliff under the water edge).
				_hc[c] = maxf(w - BED_DEPTH, w + LIP - BED_GRADE * _c_dry[c])
			CK_LIP:
				_hc[c] = _level_near(c, lab) + LIP
			CK_BORDER:
				_hc[c] = t[c] - BORDER_BED
			_:
				_hc[c] = _bank_height(c, t[c], _level_near(c, lab) if _c_driv[c] < BANK_NEAR else w)
	for x: int in _crossings.size():
		if str(_crossings[x]["kind"]) == CROSS_BRIDGE:
			_bridge(x)
	_water_levels()


## Adds escarpment `cl` to the terrain `t`: a smooth step (tanh) along a line, full in its core,
## tapering to nothing at both ends (the ramps): the high side half a step up, the low side half
## a step down, both easing back away from it.
func _add_cliff(t: PackedFloat32Array, cl: Dictionary) -> void:
	var c: Vector2 = cl["c"]
	var u: Vector2 = cl["u"]
	var nrm: Vector2 = Vector2(-u.y, u.x)
	var step: float = cl["a"]
	var half: float = float(cl["len"]) * 0.5
	var w: float = step / (2.0 * CLIFF_PEAK)
	var reach: float = half + CLIFF_PLATEAU.y + 2.0
	var i0: int = maxi(floori((c.x - reach - _rect.position.x) / CELL), 0)
	var i1: int = mini(ceili((c.x + reach - _rect.position.x) / CELL), _nx)
	var j0: int = maxi(floori((c.y - reach - _rect.position.y) / CELL), 0)
	var j1: int = mini(ceili((c.y + reach - _rect.position.y) / CELL), _nz)
	for j: int in range(j0, j1 + 1):
		for i: int in range(i0, i1 + 1):
			var q: Vector2 = _rect.position + Vector2(float(i), float(j)) * CELL - c
			var s: float = absf(q.dot(u))
			if s >= half:
				continue
			var d: float = q.dot(nrm)
			var along: float = 1.0 - smoothstep(half - CLIFF_TAPER, half, s)
			var back: float = 1.0 - smoothstep(CLIFF_PLATEAU.x, CLIFF_PLATEAU.y, absf(d))
			t[_ci(i, j)] += step * along * back * 0.5 * tanh(d / w)


## Water level of every axis point: the floor of its valley (lowest terrain at the axis and
## RIVER_PROBE past both banks, smoothed) less a gap, going only down from the source (the end
## with the higher valley) by at least RIVER_DROP_RATE per m.
func _river_levels(t: PackedFloat32Array) -> void:
	for r: int in _rivers.size():
		var first: int = int(_rivers[r].get("first", 0))
		var count: int = int(_rivers[r].get("count", 0))
		if count < 2:
			_rivers[r]["rev"] = false
			continue
		var floor_l: PackedFloat32Array = PackedFloat32Array()
		floor_l.resize(count)
		for i: int in count:
			var a: int = first + i
			var p: Vector2 = _ax_p[a]
			var b0: Vector2 = _ax_p[first + maxi(i - 1, 0)]
			var b1: Vector2 = _ax_p[first + mini(i + 1, count - 1)]
			var along: Vector2 = (b1 - b0).normalized()
			var side: Vector2 = Vector2(-along.y, along.x) * (_ax_w[a] + RIVER_PROBE)
			floor_l[i] = minf(_at(t, p), minf(_at(t, p + side), _at(t, p - side)))
		var smooth: PackedFloat32Array = PackedFloat32Array()
		smooth.resize(count)
		for i: int in count:
			var sum: float = 0.0
			var n: int = 0
			for o: int in range(maxi(i - RIVER_SMOOTH, 0), mini(i + RIVER_SMOOTH, count - 1) + 1):
				sum += floor_l[o]
				n += 1
			smooth[i] = sum / float(n)
		var head: float = 0.0
		var tail: float = 0.0
		for i: int in count:
			if i < count / 2:
				head += smooth[i]
			else:
				tail += smooth[i]
		var rev: bool = tail / float(count - count / 2) > head / float(maxi(count / 2, 1))
		_rivers[r]["rev"] = rev
		var level: float = INF
		var prev: Vector2 = Vector2.INF
		for n: int in count:
			var i: int = count - 1 - n if rev else n
			var p: Vector2 = _ax_p[first + i]
			var gap: float = 0.0 if prev.x == INF else prev.distance_to(p)
			level = minf(level - RIVER_DROP_RATE * gap, smooth[i] - RIVER_LEVEL_GAP)
			_ax_level[first + i] = level
			prev = p
		# The drop per m stays gentle: from the mouth up, a level is at most RIVER_MAX_RATE per m
		# above the next one down the course.
		for n: int in range(count - 2, -1, -1):
			var i: int = count - 1 - n if rev else n
			var nxt: int = i - 1 if rev else i + 1
			var cap: float = _ax_level[first + nxt] + RIVER_MAX_RATE * _ax_p[first + i].distance_to(_ax_p[first + nxt])
			_ax_level[first + i] = minf(_ax_level[first + i], cap)


## Value of corner array `t` at (x, z) on the cell triangles (clamped to the world).
func _at(t: PackedFloat32Array, p: Vector2) -> float:
	var gx: float = clampf((p.x - _rect.position.x) / CELL, 0.0, float(_nx) - 0.0001)
	var gz: float = clampf((p.y - _rect.position.y) / CELL, 0.0, float(_nz) - 0.0001)
	var i: int = int(gx)
	var j: int = int(gz)
	var fx: float = gx - float(i)
	var fz: float = gz - float(j)
	return _tri_lerp(t, _ci(i, j), _cnx, fx, fz)


## Dry corner `c` (terrain `tc`) near a river of level `w`: the bank rises from the lip with a
## gentle grade, then blends into the terrain; lower and flatter near a ford.
func _bank_height(c: int, tc: float, w: float) -> float:
	var dw: float = _c_driv[c]
	if _c_label[c] < 0 or dw >= FORD_BANK_FLAT + BANK_BLEND:
		return tc
	var normal: float = w + LIP + BANK_GRADE * dw
	normal += (tc - normal) * _smoother(clampf((dw - BANK_FLAT) / BANK_BLEND, 0.0, 1.0))
	var near: float = _c_ford[c]
	if near >= FORD_STRETCH:
		return normal
	var low: float = w + LIP + FORD_BANK_GRADE * dw
	low += (tc - low) * _smoother(clampf((dw - FORD_BANK_FLAT) / BANK_BLEND, 0.0, 1.0))
	return lerpf(low, normal, smoothstep(FORD_STRETCH * 0.5, FORD_STRETCH, near))


## Highest water level of the axis points of the same river (around `lab` along the course)
## within BANK_NEAR m of corner `c`: the bank stays above all of them.
func _level_near(c: int, lab: int) -> float:
	if lab < 0:
		return 0.0
	var p: Vector2 = _rect.position + Vector2(float(c % _cnx), float(c / _cnx)) * CELL
	var r: int = _ax_river[lab]
	var best: float = _ax_level[lab]
	for a: int in range(maxi(lab - LEVEL_SCAN, 0), mini(lab + LEVEL_SCAN, _ax_p.size() - 1) + 1):
		if _ax_river[a] == r and _ax_level[a] > best and _ax_p[a].distance_squared_to(p) <= BANK_NEAR * BANK_NEAR + _ax_w[a] * _ax_w[a] * 4.0:
			best = _ax_level[a]
	return best


static func _smoother(x: float) -> float:
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


## Bridge `x`: a straight deck from bank to bank at least BRIDGE_RISE above the water, raised
## pads around it blending into the banks.
func _bridge(x: int) -> void:
	var cr: Dictionary = _crossings[x]
	var a3: Vector3 = cr["a"]
	var b3: Vector3 = cr["b"]
	var a: Vector2 = Vector2(a3.x, a3.z)
	var b: Vector2 = Vector2(b3.x, b3.z)
	var mid: int = _index((a.x + b.x) * 0.5, (a.y + b.y) * 0.5)
	var lab: int = _riv_label[mid] if mid >= 0 else -1
	var w: float = _ax_level[lab] if lab >= 0 else _at(_hc, a)
	var ha: float = maxf(_at(_hc, a), w + BRIDGE_RISE)
	var hb: float = maxf(_at(_hc, b), w + BRIDGE_RISE)
	while _deck.size() <= x:
		_deck.append(Vector2.ZERO)
	_deck[x] = Vector2(ha, hb)
	var hw: float = float(cr["width"]) * 0.5
	var reach: float = hw + PAD.y + 1.0
	var box: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(reach)
	var i0: int = maxi(floori((box.position.x - _rect.position.x) / CELL), 0)
	var i1: int = mini(ceili((box.end.x - _rect.position.x) / CELL), _nx)
	var j0: int = maxi(floori((box.position.y - _rect.position.y) / CELL), 0)
	var j1: int = mini(ceili((box.end.y - _rect.position.y) / CELL), _nz)
	var ab: Vector2 = b - a
	var len2: float = maxf(ab.length_squared(), 0.0001)
	for j: int in range(j0, j1 + 1):
		for i: int in range(i0, i1 + 1):
			var c: int = _ci(i, j)
			var p: Vector2 = _rect.position + Vector2(float(i), float(j)) * CELL
			var tt: float = clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			var deck: float = lerpf(ha, hb, tt)
			if _c_kind[c] != CK_LAND:
				continue
			var d: float = (a + ab * tt).distance_to(p)
			var f: float = 1.0 - smoothstep(hw + PAD.x, hw + PAD.y, d)
			if f > 0.0:
				_hc[c] = lerpf(_hc[c], deck, f)


## Bridge decks for the map: per cell the deck (index + 1) and per deck its straight line.
func _deck_planes(deck_id: PackedInt32Array, deck_p: PackedFloat32Array) -> void:
	var order: PackedInt32Array = PackedInt32Array()
	order.resize(_crossings.size() + 1)
	order.fill(0)
	var n: int = 0
	for x: int in _crossings.size():
		if str(_crossings[x]["kind"]) != CROSS_BRIDGE or x >= _deck.size():
			continue
		n += 1
		order[x + 1] = n
		var a: Vector3 = _crossings[x]["a"]
		var b: Vector3 = _crossings[x]["b"]
		var ab: Vector2 = Vector2(b.x - a.x, b.z - a.z)
		var l2: float = maxf(ab.length_squared(), 0.0001)
		deck_p.append_array(PackedFloat32Array([a.x, a.z, ab.x / l2, ab.y / l2, _deck[x].x, _deck[x].y]))
	deck_id.resize(_n)
	deck_id.fill(0)
	if n == 0:
		return
	for k: int in _n:
		if _xid[k] > 0:
			deck_id[k] = order[_xid[k]]


## Water surface per cell: the level of the nearest axis point in the rivers (fords and under the
## bridges too), above the bed in the deep border water, -INF where dry.
func _water_levels() -> void:
	_wl.resize(_n)
	for k: int in _n:
		if _typ[k] != _t_agua:
			_wl[k] = -INF
			continue
		var i: int = k % _nx
		var j: int = k / _nx
		var c: int = _ci(i, j)
		if _reg[k] == REG_BORDER_WATER and _xid[k] == 0:
			_wl[k] = (_hc[c] + _hc[c + 1] + _hc[c + _cnx] + _hc[c + _cnx + 1]) * 0.25 + BORDER_SURFACE
			continue
		var lab: int = _riv_label[k]
		_wl[k] = _ax_level[lab] if lab >= 0 else -INF


## Largest slope (tan) inside cell k (bilinear: the gradient peaks at a corner).
func _cell_grade(k: int) -> float:
	var c: int = _ci(k % _nx, k / _nx)
	var h00: float = _hc[c]
	var h10: float = _hc[c + 1]
	var h01: float = _hc[c + _cnx]
	var h11: float = _hc[c + _cnx + 1]
	var ax: float = (h10 - h00) / CELL
	var bx: float = (h11 - h01) / CELL
	var az: float = (h01 - h00) / CELL
	var bz: float = (h11 - h10) / CELL
	return sqrt(maxf(maxf(ax * ax + az * az, ax * ax + bz * bz), maxf(bx * bx + az * az, bx * bx + bz * bz)))


## Height of the center of cell k.
func _cell_h(k: int) -> float:
	var c: int = _ci(k % _nx, k / _nx)
	return (_hc[c] + _hc[c + _cnx + 1]) * 0.5


## Height span of the cells that would stay walkable (every other cell each way).
func _walk_span() -> float:
	var lim: float = tan(deg_to_rad(_rules.max_walk_slope_deg))
	var lo: float = INF
	var hi: float = -INF
	for j: int in range(0, _nz, 2):
		for i: int in range(0, _nx, 2):
			var k: int = j * _nx + i
			if _blk[k] != FREE or _typ[k] == _t_agua or _cell_grade(k) > lim:
				continue
			var h: float = _cell_h(k)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo if lo <= hi else 0.0


## Free cells too steep to walk, or steep banks next to the water, become cliffs (rock).
func _steep_cells() -> void:
	var lim: float = tan(deg_to_rad(_rules.max_walk_slope_deg))
	var bank: float = tan(deg_to_rad(_rules.bank_max_slope_deg + BANK_SLACK))
	for k: int in _n:
		if _blk[k] != FREE or _cross[k] == 1:
			continue
		var g: float = _cell_grade(k)
		if g > lim or (g > bank and _d_wet[k] <= BANK_REACH):
			_blk[k] = CLIFF
			_reg[k] = REG_CLIFF
			if _typ[k] != _t_agua:
				_typ[k] = _t_rocha


## [min, max] of the ground at the cell centers (the "relief" of the world).
func _relief_span() -> Vector2:
	var lo: float = INF
	var hi: float = -INF
	for k: int in _n:
		var h: float = _cell_h(k)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return Vector2(lo, hi)


## Crossing ends on the ground.
func _seat_crossings(map: TerrainMap) -> void:
	for cr: Dictionary in _crossings:
		var a: Vector3 = cr["a"]
		var b: Vector3 = cr["b"]
		cr["a"] = Vector3(a.x, _snap(map.get_ground_height(a.x, a.z)), a.z)
		cr["b"] = Vector3(b.x, _snap(map.get_ground_height(b.x, b.z)), b.z)
	for o: Dictionary in _obstacles:
		var p: Vector3 = o["pos"]
		o["pos"] = Vector3(p.x, _snap(map.get_ground_height(p.x, p.z)), p.z)


## Cell k or one of its 8 neighbors belongs to a crossing.
func _near_crossing_cell(k: int) -> bool:
	var i: int = k % _nx
	var j: int = k / _nx
	for b: int in range(maxi(j - 1, 0), mini(j + 1, _nz - 1) + 1):
		for a: int in range(maxi(i - 1, 0), mini(i + 1, _nx - 1) + 1):
			if _xid[b * _nx + a] > 0:
				return true
	return false


## Course of every river from source to mouth (stretches in the river water of the world, long
## enough to drop river_min_drop): points 1 m apart, y = water level.
func _river_lines() -> Array:
	var out: Array = []
	for r: int in _rivers.size():
		var first: int = int(_rivers[r].get("first", 0))
		var count: int = int(_rivers[r].get("count", 0))
		var rev: bool = bool(_rivers[r].get("rev", false))
		var run: PackedVector3Array = PackedVector3Array()
		for n: int in count + 1:
			var ok: bool = false
			var a: int = -1
			if n < count:
				a = first + (count - 1 - n if rev else n)
				var k: int = _index(_ax_p[a].x, _ax_p[a].y)
				ok = k >= 0 and _typ[k] == _t_agua and (_reg[k] != REG_BORDER_WATER or _xid[k] > 0) 						and (_near_crossing_cell(k) or _at(_hc, _ax_p[a]) <= _ax_level[a] - BED_CLEAR)
			if ok:
				run.append(Vector3(_snap(_ax_p[a].x), _ax_level[a], _snap(_ax_p[a].y)))
				continue
			if run.size() >= 2 and run[0].y - run[run.size() - 1].y >= _rules.river_min_drop:
				out.append(run)
			run = PackedVector3Array()
	return out


# --- 5. navigation repair ---------------------------------------------------------------------

func _repair() -> void:
	_free = _mask_of(FREE)
	var esc_r: float = _rules.escape_radius
	var reach: float = _rules.escape_reach
	for pass_i: int in REPAIR_PASSES:
		var c: PackedFloat32Array = _clearance(_free)
		var core: PackedByteArray = PackedByteArray()
		core.resize(_n)
		for k: int in _n:
			core[k] = 1 if _free[k] == 1 and c[k] >= OPEN_RADIUS - 0.0001 else 0
		var main: PackedByteArray = _flood8(core, _start_k)
		var dm: PackedFloat32Array = _distance(main, false)
		var opened: PackedByteArray = PackedByteArray()
		opened.resize(_n)
		for k: int in _n:
			opened[k] = 1 if _free[k] == 1 and dm[k] <= OPEN_RADIUS + 0.5 + 0.0001 else 0
		var c2: PackedFloat32Array = _clearance(opened)
		var open_pts: PackedByteArray = PackedByteArray()
		open_pts.resize(_n)
		for k: int in _n:
			open_pts[k] = 1 if opened[k] == 1 and c2[k] >= esc_r - 0.0001 else 0
		var geo: PackedFloat32Array = _geodesic(opened, open_pts, reach)
		var changed: bool = false
		for k: int in _n:
			if opened[k] == 1 and geo[k] > reach:
				opened[k] = 0
		for k: int in _n:
			if opened[k] != _free[k]:
				changed = true
				break
		_free = opened
		if not changed:
			break
	# Cells closed by the repair turn to rock (blocked, seen, covered by blockers).
	for k: int in _n:
		if _free[k] == 0 and _blk[k] == FREE:
			_blk[k] = SOLID
			_reg[k] = REG_FILL
			if _cross[k] == 0:
				_typ[k] = _t_rocha
		elif _free[k] == 1 and _typ[k] == _t_agua and _cross[k] == 0:
			# Never: water stays off the walkable ground (outside the crossings).
			_free[k] = 0
			_blk[k] = WATER


func _mask_of(v: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(_n)
	for k: int in _n:
		out[k] = 1 if _blk[k] == v else 0
	return out


## 8-connected component of `mask` holding `seed` (all 0 when the seed is not in the mask).
func _flood8(mask: PackedByteArray, seed: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(_n)
	out.fill(0)
	if seed < 0 or mask[seed] == 0:
		return out
	var stack: PackedInt32Array = PackedInt32Array([seed])
	out[seed] = 1
	while not stack.is_empty():
		var k: int = stack[stack.size() - 1]
		stack.remove_at(stack.size() - 1)
		var i: int = k % _nx
		var j: int = k / _nx
		for dj: int in range(-1, 2):
			var b: int = j + dj
			if b < 0 or b >= _nz:
				continue
			for di: int in range(-1, 2):
				var a: int = i + di
				if a < 0 or a >= _nx:
					continue
				var q: int = b * _nx + a
				if mask[q] == 1 and out[q] == 0:
					out[q] = 1
					stack.append(q)
	return out


## Chamfer (1 / sqrt 2) distance (m) of every cell to the nearest seed cell; outside the grid
## counts as a seed (the edge is half a cell away) when `outside_is_seed`.
func _distance(seeds: PackedByteArray, outside_is_seed: bool) -> PackedFloat32Array:
	var nx: int = _nx
	var nz: int = _nz
	var s: float = CELL
	var diag: float = s * SQRT2
	var d: PackedFloat32Array = PackedFloat32Array()
	d.resize(_n)
	for k: int in _n:
		if seeds[k] == 1:
			d[k] = 0.0
		elif outside_is_seed:
			var i: int = k % nx
			var j: int = k / nx
			d[k] = float(mini(mini(i, j), mini(nx - 1 - i, nz - 1 - j)) + 1) * s
		else:
			d[k] = BIG
	for j: int in nz:
		for i: int in nx:
			var k: int = j * nx + i
			var best: float = d[k]
			if i > 0 and d[k - 1] + s < best:
				best = d[k - 1] + s
			if j > 0:
				var u: int = k - nx
				if d[u] + s < best:
					best = d[u] + s
				if i > 0 and d[u - 1] + diag < best:
					best = d[u - 1] + diag
				if i < nx - 1 and d[u + 1] + diag < best:
					best = d[u + 1] + diag
			d[k] = best
	for j: int in range(nz - 1, -1, -1):
		for i: int in range(nx - 1, -1, -1):
			var k: int = j * nx + i
			var best: float = d[k]
			if i < nx - 1 and d[k + 1] + s < best:
				best = d[k + 1] + s
			if j < nz - 1:
				var dn: int = k + nx
				if d[dn] + s < best:
					best = d[dn] + s
				if i < nx - 1 and d[dn + 1] + diag < best:
					best = d[dn + 1] + diag
				if i > 0 and d[dn - 1] + diag < best:
					best = d[dn - 1] + diag
			d[k] = best
	return d


## Room (m) of every walkable cell to the nearest blocked cell, minus half a cell (0 off it).
func _clearance(free: PackedByteArray) -> PackedFloat32Array:
	var blocked: PackedByteArray = PackedByteArray()
	blocked.resize(_n)
	for k: int in _n:
		blocked[k] = 1 - free[k]
	var d: PackedFloat32Array = _distance(blocked, true)
	var half: float = CELL * 0.5
	for k: int in _n:
		d[k] = maxf(d[k] - half, 0.0) if free[k] == 1 else 0.0
	return d


## Walking distance (m, 8 neighbors: 1 and 1.5 per step) of every walkable cell to `sources`,
## up to `max_m` (INF past it).
func _geodesic(free: PackedByteArray, sources: PackedByteArray, max_m: float) -> PackedFloat32Array:
	var maxu: int = int(ceil(max_m / CELL * 2.0)) + 1
	var du: PackedInt32Array = PackedInt32Array()
	du.resize(_n)
	du.fill(maxu + 10)
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(maxu + 4)
	for b: int in buckets.size():
		buckets[b] = PackedInt32Array()
	for k: int in _n:
		if sources[k] == 1 and free[k] == 1:
			du[k] = 0
			buckets[0].append(k)
	for b: int in maxu + 1:
		var list: PackedInt32Array = buckets[b]
		var idx: int = 0
		while idx < list.size():
			var k: int = list[idx]
			idx += 1
			if du[k] != b:
				continue
			var i: int = k % _nx
			var j: int = k / _nx
			for dj: int in range(-1, 2):
				var c: int = j + dj
				if c < 0 or c >= _nz:
					continue
				for di: int in range(-1, 2):
					if di == 0 and dj == 0:
						continue
					var a: int = i + di
					if a < 0 or a >= _nx:
						continue
					var q: int = c * _nx + a
					if free[q] == 0:
						continue
					var nd: int = b + (3 if di != 0 and dj != 0 else 2)
					if nd <= maxu and nd < du[q]:
						du[q] = nd
						buckets[nd].append(q)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_n)
	for k: int in _n:
		out[k] = float(du[k]) * CELL * 0.5 if du[k] <= maxu else INF
	return out


## D-123: majority filter (3 x 3, TYPE_SMOOTH_PASSES) of the dry ground types: no lone cells nor
## 1 m teeth (the borders of the drawn ground follow smooth curves). Water and the border band
## keep their types.
func _smooth_types() -> void:
	var counts: PackedInt32Array = PackedInt32Array()
	counts.resize(_ids.size())
	# Exposed rock of the cliffs a cell wider each side (the rock band reads), then rock patches
	# thinner than 2 x ROCK_OPEN m go back to the ground around them (opening).
	for k: int in _n:
		if _reg[k] == REG_CLIFF:
			var ci: int = k % _nx
			var cj: int = k / _nx
			for b: int in range(maxi(cj - 1, 0), mini(cj + 1, _nz - 1) + 1):
				for a: int in range(maxi(ci - 1, 0), mini(ci + 1, _nx - 1) + 1):
					var q: int = b * _nx + a
					if _typ[q] != _t_agua and _border_d[q] >= 0.0:
						_typ[q] = _t_rocha
	var rock: PackedByteArray = PackedByteArray()
	rock.resize(_n)
	for k: int in _n:
		rock[k] = 1 if _typ[k] == _t_rocha else 0
	var not_rock: PackedByteArray = PackedByteArray()
	not_rock.resize(_n)
	for k: int in _n:
		not_rock[k] = 1 - rock[k]
	var inside: PackedFloat32Array = _distance(not_rock, false)
	var core: PackedByteArray = PackedByteArray()
	core.resize(_n)
	for k: int in _n:
		core[k] = 1 if rock[k] == 1 and inside[k] >= ROCK_OPEN else 0
	var near_core: PackedFloat32Array = _distance(core, false)
	for k: int in _n:
		if rock[k] == 0 or near_core[k] <= ROCK_OPEN + 0.5 or _border_d[k] < 0.0:
			continue
		counts.fill(0)
		var ci2: int = k % _nx
		var cj2: int = k / _nx
		for b: int in range(maxi(cj2 - 2, 0), mini(cj2 + 2, _nz - 1) + 1):
			for a: int in range(maxi(ci2 - 2, 0), mini(ci2 + 2, _nx - 1) + 1):
				var q: int = _typ[b * _nx + a]
				if q != _t_agua and q != _t_rocha:
					counts[q] += 1
		var best: int = _t_grama
		for c: int in counts.size():
			if counts[c] > counts[best]:
				best = c
		_typ[k] = best
	for pass_i: int in TYPE_SMOOTH_PASSES:
		var src: PackedByteArray = _typ.duplicate()
		for j: int in range(1, _nz - 1):
			for i: int in range(1, _nx - 1):
				var k: int = j * _nx + i
				var t: int = src[k]
				if t == _t_agua or _border_d[k] < 0.0:
					continue
				if src[k - 1] == t and src[k + 1] == t and src[k - _nx] == t and src[k + _nx] == t:
					continue
				counts.fill(0)
				for b: int in range(-1, 2):
					for a: int in range(-1, 2):
						var q: int = src[k + b * _nx + a]
						if q != _t_agua:
							counts[q] += 1
				var best: int = t
				for c: int in counts.size():
					if counts[c] > counts[best]:
						best = c
				if best != t and counts[best] >= TYPE_SMOOTH_MIN:
					_typ[k] = best


# --- 6. field ---------------------------------------------------------------------------------

## One-hot type field on the cell grid (sample = cell center): type_at at a cell center is the
## cell type; the blended ground softens the edges (bilinear masks + noise).
func _field() -> TerrainField:
	var field: TerrainField = TerrainField.new(_rect, CELL, _ids)
	var nt: int = _ids.size()
	var fl: float = SemanticMapGenerator.WEIGHT_FLOOR / float(maxi(nt, 1))
	var w: PackedFloat32Array = field.weights
	w.fill(fl)
	var top: float = 1.0 - SemanticMapGenerator.WEIGHT_FLOOR + fl
	for k: int in _n:
		w[k * nt + _typ[k]] = top
	field.weights = w
	field.best = _typ.duplicate()
	field.set_meta(&"world", true)
	return field


# --- 7. decoration and blockers ------------------------------------------------------------

## Placement context of the D-107 helpers over the world grid (floor cells are CLASS_OPEN).
func _ctx(map: TerrainMap) -> SemanticMapGenerator.Ctx:
	var ctx: SemanticMapGenerator.Ctx = SemanticMapGenerator.Ctx.new()
	ctx.library = _library
	ctx.rules = _rules
	ctx.map = map
	ctx.cs = CELL
	ctx.bounds = _rect
	ctx.rect = _rect
	ctx.ci0 = roundi(_rect.position.x / CELL)
	ctx.cj0 = roundi(_rect.position.y / CELL)
	ctx.cni = _nx
	ctx.cnj = _nz
	var cls: PackedByteArray = PackedByteArray()
	cls.resize(_n)
	for k: int in _n:
		cls[k] = SemanticMapGenerator.CLASS_OPEN if _free[k] == 1 else SemanticMapGenerator.CLASS_ISLAND
	ctx.cls = cls
	var zeros: PackedFloat32Array = PackedFloat32Array()
	zeros.resize(_n)
	zeros.fill(0.0)
	ctx.low = zeros
	ctx.sit = zeros
	return ctx


func _decorate(ctx: SemanticMapGenerator.Ctx, field: TerrainField, open_d: PackedFloat32Array, map: TerrainMap) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var state: Dictionary = {"cores": {}, "spacing": {}}
	# Non-walkable cells of each type (the crossings stay clear).
	var by_type: Array[PackedInt32Array] = []
	for t: int in _ids.size():
		by_type.append(PackedInt32Array())
	for k: int in _n:
		if _free[k] == 0 and _cross[k] == 0:
			by_type[_typ[k]].append(k)
	# D-117: the semantic rules of the data (rules) read the relief here too, then the world ones.
	var all: Array[PlacementRule] = []
	all.append_array(_rules.rules)
	all.append_array(_rules.world_rules)
	for rule: PlacementRule in all:
		if rule == null or rule.assets.is_empty():
			continue
		# D-119 (complemento): only downloaded models in the open world; the procedural modules of
		# the library (crystals, reeds, rune posts, ruin pieces) stay for the D-107 sample layout.
		var assets: PackedStringArray = PackedStringArray()
		for id: String in rule.assets:
			if _library == null or _library.get_module(id) == null:
				assets.append(id)
		if assets.is_empty():
			continue
		var t: int = _ids.find(rule.terrain)
		if t < 0:
			continue
		var pool: PackedInt32Array = PackedInt32Array()
		for k: int in by_type[t]:
			if rule.affinity == PlacementRule.WALKABLE and open_d[k] > rule.affinity_distance + 0.5:
				continue
			if not _fits(rule, map, _cx(k), _cz(k), k):
				continue
			pool.append(k)
		if pool.is_empty():
			continue
		var clump: FastNoiseLite = SemanticMapGenerator._noise(_rng, CLUSTER_FREQUENCY)
		var want: int = floori(rule.density * float(pool.size()) * CELL * CELL / 100.0)
		var tries: int = mini(int(float(want * TRIES_PER_ITEM) * (1.0 + CLUSTER_TRIES * rule.cluster)), pool.size() * 8)
		var placed: int = 0
		for n: int in tries:
			if placed >= want or items.size() >= _rules.world_max_instances:
				break
			var k: int = pool[_rng.randi() % pool.size()]
			var x: float = _snap(_cx(k) + _rng.randf_range(-0.5, 0.5) * CELL)
			var z: float = _snap(_cz(k) + _rng.randf_range(-0.5, 0.5) * CELL)
			# Clumps: where the density noise is low most tries are dropped.
			if rule.cluster > 0.0:
				var dens: float = smoothstep(CLUMP_EDGE.x, CLUMP_EDGE.y, clump.get_noise_2d(x, z))
				if _rng.randf() > 1.0 - rule.cluster * (1.0 - dens):
					continue
			if _try_item(ctx, field, open_d, state, rule, assets, t, x, z, items, map):
				placed += 1
	return items


## D-117: (x, z) (in cell k) is in the slope, height and water ranges of `rule` (with margins).
func _fits(rule: PlacementRule, map: TerrainMap, x: float, z: float, k: int) -> bool:
	# Slope by central differences (as it is measured around the item, across cell edges too).
	var gx: float = (map.get_ground_height(x + FIT_FD, z) - map.get_ground_height(x - FIT_FD, z)) / (2.0 * FIT_FD)
	var gz: float = (map.get_ground_height(x, z + FIT_FD) - map.get_ground_height(x, z - FIT_FD)) / (2.0 * FIT_FD)
	var slope: float = rad_to_deg(atan(sqrt(gx * gx + gz * gz)))
	if slope < rule.slope_range.x + (RULE_SLOPE_MARGIN if rule.slope_range.x > 0.0 else 0.0) \
			or slope > rule.slope_range.y - (RULE_SLOPE_MARGIN if rule.slope_range.y < 90.0 else 0.0):
		return false
	var span: float = maxf(_relief.y - _relief.x, 0.001)
	var hn: float = (map.get_ground_height(x, z) - _relief.x) / span
	if hn < rule.height_range.x + (RULE_HEIGHT_MARGIN if rule.height_range.x > 0.0 else 0.0) \
			or hn > rule.height_range.y - (RULE_HEIGHT_MARGIN if rule.height_range.y < 1.0 else 0.0):
		return false
	var wd: float = _d_wet[k]
	return wd >= rule.water_distance.x and wd <= rule.water_distance.y


func _try_item(ctx: SemanticMapGenerator.Ctx, field: TerrainField, open_d: PackedFloat32Array,
		state: Dictionary, rule: PlacementRule, assets: PackedStringArray, t: int, x: float, z: float,
		items: Array[Dictionary], map: TerrainMap) -> bool:
	var id: String = assets[_rng.randi() % assets.size()]
	var s: float = _snap(_rng.randf_range(rule.scale_range.x, rule.scale_range.y))
	var rot: float = _snap(fposmod(_rng.randf_range(rule.yaw_range.x, rule.yaw_range.y), 360.0))
	var tilt: float = _snap(_rng.randf() * rule.tilt_max_deg)
	var lean: float = _rng.randf_range(-LEAN_JITTER, LEAN_JITTER)
	var p: Vector2 = Vector2(x, z)
	var k: int = _index(x, z)
	if k < 0 or _free[k] == 1 or _cross[k] == 1 or _typ[k] != t:
		return false
	if p.length() < _rules.start_clear_radius + 1.0:
		return false
	if not _fits(rule, map, x, z, k):
		return false
	var spacing: Dictionary = state["spacing"]
	if not spacing.has(rule.id):
		spacing[rule.id] = {}
	var hash: Dictionary = spacing[rule.id]
	if not SemanticMapGenerator._spacing_ok(hash, rule.min_spacing, p, rule.min_spacing):
		return false
	var info: Dictionary = _model(id)
	if not bool(info["ok"]):
		return false
	var aabb: AABB = info["aabb"]
	if rule.max_top > 0.0:
		s = _snap(minf(s, rule.max_top / maxf(aabb.end.y, 0.01)))
	var top: float = aabb.end.y * s
	var r: Rect2 = SemanticMapGenerator._footprint(aabb, x, 0.0, z, rot, s)
	if not _rect.encloses(r):
		return false
	if not SemanticMapGenerator._footprint_clear(ctx, r, 0.0):
		return false
	var core: float = SemanticMapGenerator._core(r)
	if not SemanticMapGenerator._cores_ok(state["cores"], p, core):
		return false
	if rule.affinity == PlacementRule.WALKABLE and open_d[k] > rule.affinity_distance + 0.5:
		return false
	# D-117: type affinities (near water...) are the water_distance range on the relief.
	if SemanticMapGenerator._blocks_camera(ctx, r, top):
		return false
	items.append({"m": id, "x": x, "z": z, "y": _seat(map, x, z), "rot": rot, "scale": s, "t": _ids[t],
		"rule": rule.id, "tilt": tilt, "tilt_az": _snap(_downhill(map, x, z) + lean)})
	SemanticMapGenerator._hash_add(hash, SemanticMapGenerator._hash_key(p, rule.min_spacing), p)
	SemanticMapGenerator._hash_add(state["cores"], SemanticMapGenerator._hash_key(p, SemanticMapGenerator.CORE_HASH), Vector3(p.x, p.y, core))
	return true


## D-117: base height of an item at (x, z): on the ground, sunk a little more on a slope.
func _seat(map: TerrainMap, x: float, z: float) -> float:
	var g: float = map.get_ground_height(x, z)
	var sink: float = minf(SINK_BASE + SINK_SLOPE * tan(deg_to_rad(minf(map.get_slope_deg(x, z), 80.0))), SINK_MAX)
	return _snap(g - sink)


## D-117: azimuth (degrees, from +X toward +Z) the ground goes down at (x, z).
func _downhill(map: TerrainMap, x: float, z: float) -> float:
	var gx: float = map.get_ground_height(x + 0.25, z) - map.get_ground_height(x - 0.25, z)
	var gz: float = map.get_ground_height(x, z + 0.25) - map.get_ground_height(x, z - 0.25)
	if absf(gx) + absf(gz) < 0.00001:
		return _rng.randf() * 360.0
	return fposmod(rad_to_deg(atan2(-gz, -gx)), 360.0)


## D-119: bridges (downloaded deck pieces along the crossing: an end piece at each end, middle
## pieces between them, one family per bridge) and fords (downloaded stepping stones), tag ponte.
func _crossing_items(map: TerrainMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var families: Dictionary = _bridge_families()
	var fam_keys: Array = families.keys()
	fam_keys.sort()
	# D-153: the bridge families go round-robin over the bridges by distance to the world center
	# (from a random first family), so every family shows up near the start once there are enough
	# bridges (the random pick alone could leave one family out of a world).
	var bridge_rank: Dictionary = _bridge_ranks()
	var fam_offset: int = -1
	for ci: int in _crossings.size():
		var c: Dictionary = _crossings[ci]
		var a3: Vector3 = c["a"]
		var b3: Vector3 = c["b"]
		var a: Vector2 = Vector2(a3.x, a3.z)
		var b: Vector2 = Vector2(b3.x, b3.z)
		var length: float = a.distance_to(b)
		var dir: Vector2 = (b - a) / maxf(length, 0.001)
		var side: Vector2 = Vector2(-dir.y, dir.x)
		var rot: float = _snap(fposmod(rad_to_deg(atan2(-dir.y, dir.x)), 360.0))
		if str(c["kind"]) == CROSS_BRIDGE and not fam_keys.is_empty():
			var pick: int = _rng.randi() % fam_keys.size()
			if fam_offset < 0:
				fam_offset = pick
			var fam: Dictionary = families[fam_keys[(fam_offset + int(bridge_rank.get(ci, 0))) % fam_keys.size()]]
			var rows: int = maxi(ceili(length / DECK_TILE), 1)
			var s: float = _snap(clampf(float(c["width"]) / BRIDGE_WIDTH, 0.8, 1.2))
			for i: int in rows:
				var end: bool = i == 0 or i == rows - 1
				var id: String = str(fam["side"] if end and fam["side"] != "" else fam["center"])
				var along: float = (float(i) + 0.5) * length / float(rows)
				var p: Vector2 = a + dir * along
				# The end piece faces out at both ends (the far one turned around).
				var r: float = rot if i < rows - 1 or rows == 1 else _snap(fposmod(rot + 180.0, 360.0))
				out.append({"m": id, "x": _snap(p.x), "z": _snap(p.y),
					"y": _snap(map.get_ground_height(p.x, p.y) + DECK_Y - BRIDGE_DECK_TOP * s),
					"rot": r, "scale": s, "t": TAG_BRIDGE, "rule": CROSS_BRIDGE, "tilt": 0.0})
		elif str(c["kind"]) != CROSS_BRIDGE and not _rules.ford_models.is_empty():
			var steps: int = maxi(floori(length / FORD_STEP), 1)
			for i: int in steps + 1:
				var p: Vector2 = a + dir * (float(i) * length / float(steps)) + side * (0.6 if i % 2 == 0 else -0.6)
				var id: String = _rules.ford_models[_rng.randi() % _rules.ford_models.size()]
				out.append({"m": id, "x": _snap(p.x), "z": _snap(p.y), "y": _snap(map.get_ground_height(p.x, p.y) + FORD_Y),
					"rot": _snap(_rng.randf() * 360.0), "scale": _snap(_rng.randf_range(_rules.ford_scale.x, _rules.ford_scale.y)),
					"t": TAG_BRIDGE, "rule": CROSS_FORD, "tilt": 0.0})
	return out


## D-153: rank of each bridge crossing (index in _crossings) by the distance of its middle to the
## world center (0 = nearest).
func _bridge_ranks() -> Dictionary:
	var order: Array = []
	for ci: int in _crossings.size():
		var c: Dictionary = _crossings[ci]
		if str(c["kind"]) != CROSS_BRIDGE:
			continue
		var mid: Vector3 = ((c["a"] as Vector3) + (c["b"] as Vector3)) * 0.5
		order.append([Vector2(mid.x, mid.z).length(), ci])
	order.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]) or (float(x[0]) == float(y[0]) and int(x[1]) < int(y[1])))
	var out: Dictionary = {}
	for k: int in order.size():
		out[int(order[k][1])] = k
	return out


## Bridge families of the data: {family: {"side": id, "center": id}} from the ids of
## bridge_models ("bridge_side_<family>", "bridge_center_<family>", or a one-piece id).
func _bridge_families() -> Dictionary:
	var out: Dictionary = {}
	for id: String in _rules.bridge_models:
		var fam: String = id
		var part: String = "center"
		if id.contains("_side_"):
			fam = id.get_slice("_side_", 1)
			part = "side"
		elif id.contains("_center_"):
			fam = id.get_slice("_center_", 1)
		if not out.has(fam):
			out[fam] = {"side": "", "center": id}
		(out[fam] as Dictionary)[part] = id
	return out


## Blockers: rocks and bushes over the blocked cells (not water), each one smaller than its
## distance to the nearest walkable cell center (never above a walkable point), big inside
## and small at the edge, until every covered cell has one within reach.
func _blockers(open_d: PackedFloat32Array, map: TerrainMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_covered.resize(_n)
	_covered.fill(0)
	var depth: float = _rules.blocker_border_depth
	# Buckets by distance to the walkable cells (deep first: few big blockers inside).
	var levels: int = ceili(BLOCKER_MAX_RADIUS * CHAMFER_SAFE * 2.0) + 2
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(levels + 1)
	for b: int in buckets.size():
		buckets[b] = PackedInt32Array()
	for k: int in _n:
		if _blk[k] != SOLID and _blk[k] != BED:
			continue
		var reg: int = _reg[k]
		if (reg == REG_BORDER_ROCK or reg == REG_BORDER_FOREST) and open_d[k] > depth:
			continue
		var lv: int = mini(floori(open_d[k]), levels)
		buckets[levels - lv].append(k)
	for b: PackedInt32Array in buckets:
		for k: int in b:
			if _covered[k] == 1:
				continue
			var key: String = REG_KEYS[_reg[k]] if _reg[k] < REG_KEYS.size() else ""
			var models: PackedStringArray = PackedStringArray(_rules.blocker_models.get(key, PackedStringArray()))
			if models.is_empty():
				_covered[k] = 1
				continue
			var room: float = minf(open_d[k] / CHAMFER_SAFE - FREE_GAP, BLOCKER_MAX_RADIUS)
			var c: Vector2 = _pos(k)
			var placed: bool = false
			# D-119: of the first BLOCKER_PICKS models that fit, the one with the biggest footprint
			# (covers the blocked ground with fewer, bigger models; thin columns only as accents). The
			# border takes the first that fits (every cliff piece shows up).
			var best: Dictionary = {}
			var picks: int = 0
			var picks_max: int = ROCK_PICKS if key == KIND_ROCK else BLOCKER_PICKS
			var want: int = 1 if (_reg[k] == REG_BORDER_ROCK or _reg[k] == REG_BORDER_FOREST) else picks_max
			var start: int = _rng.randi() % models.size()
			var rock: bool = key == KIND_ROCK or _reg[k] == REG_BORDER_ROCK
			for m: int in models.size():
				var id: String = models[(start + m) % models.size()]
				var fit: Dictionary = {}
				if key == KIND_ROCK:
					# D-154: the first rock that fits picks the center; the next ones are tried there.
					var centers: PackedVector2Array = PackedVector2Array([best["c"]]) if not best.is_empty() \
						else _rock_centers(k, open_d)
					fit = _fit_rock(id, k, open_d, centers)
				else:
					fit = _fit_blocker(id, c, room, open_d[k])
				if fit.is_empty():
					continue
				if best.is_empty() or _better(fit, best):
					best = fit
				picks += 1
				if picks >= want:
					break
			# D-154: a rock that would cover only a sliver of uncovered ground is left out (the edge
			# of the outcrop shows its rocky ground; the triangles go to the bigger rocks).
			var min_gain: int = ROCK_FILL_MIN_GAIN if _reg[k] == REG_FILL else ROCK_MIN_GAIN
			if key == KIND_ROCK and not best.is_empty() and int(best["gain"]) < min_gain \
					and (_reg[k] == REG_FILL or _deep_near(open_d, k)):
				# On the fill the ground under the rock left out is done too (generation time).
				if _reg[k] == REG_FILL:
					_box_cells(best["c"], float(best["rot"]), float(best["scale"]), best["aabb"] as AABB, true)
				best = {}
			if not best.is_empty():
				var bc: Vector2 = best.get("c", c)
				var it: Dictionary = {"m": best["id"], "x": _snap(bc.x), "z": _snap(bc.y), "y": _seat(map, bc.x, bc.y),
					"rot": _snap(float(best["rot"])), "scale": best["scale"], "t": _ids[_typ[k]], "rule": key}
				if rock:
					it["y"] = _seat_rock(map, it, best["aabb"] as AABB)
				out.append(it)
				if want == 1:
					# Border: a loose cover (the reach of the blocker), fewer and bigger pieces.
					var cover: float = ROCK_BORDER_COVER if _reg[k] == REG_BORDER_ROCK else BORDER_COVER
					_disc(c, float(_model(str(best["id"]))["radius"]) * float(best["scale"]) * cover, _cover)
				else:
					_cover_box(it, best["aabb"] as AABB)
				_covered[k] = 1
				placed = true
			if not placed:
				_covered[k] = 1
	return out


## D-119: the biggest scale (a random fraction BLOCKER_JITTER..1 of it) and turn at which model `id`
## at `c` keeps its footprint off the walkable cells: {id, scale, rot, aabb, area} or {} if none.
## Inside the clear radius `room` it always does; past it the box is checked against the cells.
func _fit_blocker(id: String, c: Vector2, room: float, open: float, max_top: float = BLOCKER_MAX_TOP,
		quick: bool = false) -> Dictionary:
	var info: Dictionary = _model(id)
	if not bool(info["ok"]):
		return {}
	var aabb: AABB = info["aabb"]
	var radius: float = float(info["radius"])
	var height: float = aabb.end.y
	var s_hi: float = minf(BLOCKER_SCALE.y, max_top / maxf(height, 0.01))
	if open < 2.0:
		s_hi = minf(s_hi, BLOCKER_EDGE_SCALE)
	var s_min: float = maxf(BLOCKER_SCALE.x, BLOCKER_MIN_TOP / maxf(height, 0.01))
	if s_hi < s_min:
		return {}
	var rot: float = _rng.randf() * 360.0
	var safe: float = minf(s_hi, room / maxf(radius, 0.01))
	var s: float = -1.0
	if safe >= s_hi:
		s = s_hi
	else:
		# D-154: the rock candidates try coarser sizes (generation time, D-002).
		for turn: int in BLOCKER_TURNS:
			var t: float = s_hi
			while t > maxf(safe, s_min):
				if _box_clear(c, rot, t, aabb):
					s = t
					break
				t *= ROCK_QUICK_SHRINK if quick else BLOCKER_SHRINK
			if s > 0.0:
				break
			rot = fposmod(rot + 45.0, 360.0)
		if s < 0.0 and safe >= s_min:
			s = safe
	if s < s_min:
		return {}
	s = maxf(_snap(s * _rng.randf_range(BLOCKER_JITTER, 1.0)), s_min)
	return {"id": id, "scale": s, "rot": rot, "aabb": aabb, "area": aabb.size.x * aabb.size.z * s * s}


## D-154: the best fit of rock `id` for the uncovered cell `k` over the candidate `centers` (see
## ROCK_SHIFTS): the one covering the most still uncovered blocked cells (then the bigger).
## {id, scale, rot, aabb, area, c, gain} or {}.
func _fit_rock(id: String, k: int, open_d: PackedFloat32Array, centers: PackedVector2Array) -> Dictionary:
	var c: Vector2 = _pos(k)
	var best: Dictionary = {}
	for p: Vector2 in centers:
		# A rock at the cell that already covers plenty is kept (generation time, D-002).
		if p != c and int(best.get("gain", -1)) >= ROCK_GOOD_GAIN:
			break
		var k2: int = _index(p.x, p.y)
		if k2 < 0 or (_blk[k2] != SOLID and _blk[k2] != BED) or REG_KEYS[_reg[k2]] != KIND_ROCK:
			continue
		# A center closer to the walkable ground than the cell itself never fits a bigger rock.
		if p != c and open_d[k2] < open_d[k]:
			continue
		var open: float = open_d[k2]
		var room: float = minf(open / CHAMFER_SAFE - FREE_GAP, BLOCKER_MAX_RADIUS)
		var top: float = clampf(BLOCKER_MAX_TOP + ROCK_DEEP_GAIN * (open - ROCK_DEEP_FROM), BLOCKER_MAX_TOP, ROCK_MAX_TOP)
		var fit: Dictionary = _fit_blocker(id, p, room, open, top, true)
		if fit.is_empty():
			continue
		if p != c and not _box_holds(p, float(fit["rot"]), float(fit["scale"]), fit["aabb"] as AABB, c):
			continue
		fit["c"] = p
		fit["gain"] = _box_cells(p, float(fit["rot"]), float(fit["scale"]), fit["aabb"] as AABB, false)
		if best.is_empty() or _better(fit, best):
			best = fit
	return best


## D-119: the bigger footprint wins; D-154: for the rocks, the one covering more uncovered cells.
static func _better(a: Dictionary, b: Dictionary) -> bool:
	if a.has("gain") and b.has("gain") and int(a["gain"]) != int(b["gain"]):
		return int(a["gain"]) > int(b["gain"])
	return float(a["area"]) > float(b["area"])


## D-154: candidate rock centers for cell `k`: the cell and ROCK_SHIFTS all around it; on the rocky
## fill, only toward the inside of the blocked ground (the rise of the open distance, +- ROCK_FAN rad).
func _rock_centers(k: int, open_d: PackedFloat32Array) -> PackedVector2Array:
	var c: Vector2 = _pos(k)
	var out: PackedVector2Array = PackedVector2Array([c])
	var i: int = k % _nx
	var j: int = k / _nx
	var g: Vector2 = Vector2(open_d[j * _nx + mini(i + 1, _nx - 1)] - open_d[j * _nx + maxi(i - 1, 0)],
		open_d[mini(j + 1, _nz - 1) * _nx + i] - open_d[maxi(j - 1, 0) * _nx + i])
	var angles: PackedFloat32Array = PackedFloat32Array()
	if g.length() > 0.01 and _reg[k] == REG_FILL:
		var a0: float = g.angle()
		angles = PackedFloat32Array([a0, a0 - ROCK_FAN, a0 + ROCK_FAN])
	else:
		for a: int in ROCK_DIRS:
			angles.append(TAU * float(a) / float(ROCK_DIRS))
	for sh: float in ROCK_SHIFTS:
		for t: float in angles:
			out.append(c + Vector2(cos(t), sin(t)) * sh)
	return out


## D-154: some cell within ROCK_DEEP_REACH cells of `k` is ROCK_DEEP_OPEN m or more from the walkable
## ground (a sizable outcrop: its edge may show bare rocky ground; a small one is covered whole).
func _deep_near(open_d: PackedFloat32Array, k: int) -> bool:
	var i: int = k % _nx
	var j: int = k / _nx
	for jj: int in range(maxi(j - ROCK_DEEP_REACH, 0), mini(j + ROCK_DEEP_REACH, _nz - 1) + 1):
		for ii: int in range(maxi(i - ROCK_DEEP_REACH, 0), mini(i + ROCK_DEEP_REACH, _nx - 1) + 1):
			if open_d[jj * _nx + ii] >= ROCK_DEEP_OPEN:
				return true
	return false


## D-154: the box of a model at `c` (turned `rot`, scale `s`) holds the point `p` (inset COVER_INSET).
func _box_holds(c: Vector2, rot: float, s: float, aabb: AABB, p: Vector2) -> bool:
	var inv: Basis = Basis(Vector3.UP, deg_to_rad(rot)).scaled(Vector3(s, s, s)).inverse()
	var l: Vector3 = inv * Vector3(p.x - c.x, 0.0, p.y - c.y)
	var e: float = COVER_INSET / maxf(s, 0.0001)
	return l.x >= aabb.position.x + e and l.x <= aabb.end.x - e and l.z >= aabb.position.z + e and l.z <= aabb.end.z - e


## D-154: base height of a rock or cliff: the lowest ground under the middle of its footprint
## (nothing floats on a slope), at most ROCK_SEAT_MAX m under the ground at its origin.
func _seat_rock(map: TerrainMap, it: Dictionary, aabb: AABB) -> float:
	var xf: Transform3D = DecorationBuilder.item_transform(it)
	var lo: float = INF
	for i: int in 3:
		for j: int in 3:
			var lp: Vector3 = aabb.get_center() + Vector3((float(i) - 1.0) * aabb.size.x * ROCK_SEAT_FRAC * 0.5, 0.0,
				(float(j) - 1.0) * aabb.size.z * ROCK_SEAT_FRAC * 0.5)
			var wp: Vector3 = xf * Vector3(lp.x, 0.0, lp.z)
			lo = minf(lo, map.get_ground_height(wp.x, wp.z))
	var g: float = map.get_ground_height(float(it["x"]), float(it["z"]))
	return _snap(maxf(minf(float(it["y"]), lo - SINK_BASE), g - ROCK_SEAT_MAX))


func _cover(k: int, _d: float) -> void:
	_covered[k] = 1


## D-119: marks covered the cells that lie (almost: COVER_INSET m from their sides) under the
## footprint of `it` (the local box of its model, turned and scaled like the game draws it).
func _cover_box(it: Dictionary, aabb: AABB) -> void:
	_box_cells(Vector2(float(it["x"]), float(it["z"])), float(it["rot"]), float(it["scale"]), aabb, true)


## The cells under the box of a model at `c` (turned `rot`, scale `s`): marks them covered (`mark`)
## or counts the blocked ones still uncovered (D-154).
func _box_cells(c: Vector2, rot: float, scale: float, aabb: AABB, mark: bool) -> int:
	var s: float = maxf(scale, 0.0001)
	var inv: Basis = Basis(Vector3.UP, deg_to_rad(rot)).scaled(Vector3(s, s, s)).inverse()
	var r: float = Vector2(maxf(absf(aabb.position.x), absf(aabb.end.x)), maxf(absf(aabb.position.z), absf(aabb.end.z))).length() * s + CELL
	# Marking: the whole cell (inset) under the box; counting (D-154): the cell center under it.
	var h: float = CELL * 0.5 - COVER_INSET if mark else 0.0
	var i0: int = maxi(floori((c.x - r - _rect.position.x) / CELL), 0)
	var i1: int = mini(floori((c.x + r - _rect.position.x) / CELL), _nx - 1)
	var j0: int = maxi(floori((c.y - r - _rect.position.y) / CELL), 0)
	var j1: int = mini(floori((c.y + r - _rect.position.y) / CELL), _nz - 1)
	var n: int = 0
	for j: int in range(j0, j1 + 1):
		var z: float = _rect.position.y + (float(j) + 0.5) * CELL
		for i: int in range(i0, i1 + 1):
			var kk: int = j * _nx + i
			if not mark and (_covered[kk] == 1 or (_blk[kk] != SOLID and _blk[kk] != BED)):
				continue
			var x: float = _rect.position.x + (float(i) + 0.5) * CELL
			var inside: bool = true
			for corner: Vector2 in ([Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)] if mark else [Vector2.ZERO]):
				var l: Vector3 = inv * Vector3(x + corner.x - c.x, 0.0, z + corner.y - c.y)
				if l.x < aabb.position.x or l.x > aabb.end.x or l.z < aabb.position.z or l.z > aabb.end.z:
					inside = false
					break
			if inside:
				if mark:
					_covered[kk] = 1
				n += 1
	return n


## D-119: the footprint of a model at `c` (turned `rot` degrees, scale `s`), minus EDGE_SHRINK m on
## each side, touches no walkable cell (separating axes of the turned box and each cell square).
func _box_clear(c: Vector2, rot: float, s: float, aabb: AABB) -> bool:
	var a: float = deg_to_rad(rot)
	# Basis(UP, a) maps local X to (cos a, -sin a) and local Z to (sin a, cos a) on (x, z).
	var u: Vector2 = Vector2(cos(a), -sin(a))
	var v: Vector2 = Vector2(sin(a), cos(a))
	var lo: Vector2 = Vector2(aabb.position.x * s + EDGE_SHRINK, aabb.position.z * s + EDGE_SHRINK)
	var hi: Vector2 = Vector2(aabb.end.x * s - EDGE_SHRINK, aabb.end.z * s - EDGE_SHRINK)
	if lo.x >= hi.x or lo.y >= hi.y:
		return true
	var mid: Vector2 = c + u * (lo.x + hi.x) * 0.5 + v * (lo.y + hi.y) * 0.5
	var ex: float = (hi.x - lo.x) * 0.5
	var ez: float = (hi.y - lo.y) * 0.5
	var rx: float = absf(u.x) * ex + absf(v.x) * ez
	var rz: float = absf(u.y) * ex + absf(v.y) * ez
	var i0: int = maxi(floori((mid.x - rx - _rect.position.x) / CELL), 0)
	var i1: int = mini(floori((mid.x + rx - _rect.position.x) / CELL), _nx - 1)
	var j0: int = maxi(floori((mid.y - rz - _rect.position.y) / CELL), 0)
	var j1: int = mini(floori((mid.y + rz - _rect.position.y) / CELL), _nz - 1)
	var hc: float = CELL * 0.5
	for j: int in range(j0, j1 + 1):
		for i: int in range(i0, i1 + 1):
			if _free[j * _nx + i] != 1:
				continue
			var d: Vector2 = Vector2(_rect.position.x + (float(i) + 0.5) * CELL, _rect.position.y + (float(j) + 0.5) * CELL) - mid
			# Axes of the box (the cell's own axes are covered by the bounds above, nearly).
			if absf(d.dot(u)) > ex + hc * (absf(u.x) + absf(u.y)):
				continue
			if absf(d.dot(v)) > ez + hc * (absf(v.x) + absf(v.y)):
				continue
			if absf(d.x) > rx + hc or absf(d.y) > rz + hc:
				continue
			return false
	return true


## {ok, aabb, radius (circumscribed XZ radius of the AABB around the origin)} of a model.
func _model(id: String) -> Dictionary:
	if _model_info.has(id):
		return _model_info[id]
	var mesh: ArrayMesh = DecorationBuilder.model_mesh(id, _library)
	var info: Dictionary = {"ok": mesh != null, "aabb": AABB(), "radius": 0.0}
	if mesh != null:
		var a: AABB = mesh.get_aabb()
		var rx: float = maxf(absf(a.position.x), absf(a.end.x))
		var rz: float = maxf(absf(a.position.z), absf(a.end.z))
		info["aabb"] = a
		info["radius"] = sqrt(rx * rx + rz * rz)
	_model_info[id] = info
	return info
