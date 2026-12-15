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

const FREE: int = 0
## Stops units and the sight (rock, ruin, grove, cliff, forest, closed by the repair).
const SOLID: int = 1
## Stops units only (river, deep water).
const WATER: int = 2
## Stops units only: the low planted beds around the start (moss, flowers, shrubs).
const BED: int = 3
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
const REG_KEYS: PackedStringArray = ["", "rocha", "ruina", "bosque", "borda_rocha", "borda_floresta", "", "", "rocha", "canteiro"]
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
const COVER_FRACTION: float = 0.7
const COVER_REACH: float = 0.7
## Bridge deck (piso tiles, 2 m) height and ford slab spacing/scale.
const DECK_Y: float = 0.12
const DECK_TILE: float = 2.0
const FORD_Y: float = 0.03
const FORD_STEP: float = 1.3
const FORD_SCALE: float = 0.45
const SNAP: float = 0.001
const CACHE_MAX: int = 12

static var _cache: Dictionary = {}
static var _cache_order: Array[String] = []
static var _model_info: Dictionary = {}


## {seed, start, map, field, items, blockers, obstacles, crossings} (+ "grid" for the mode).
static func generate(rules: SemanticMapRules, library: TerrainLibrary, seed: int) -> Dictionary:
	var key: String = "%d|%d" % [rules.get_instance_id(), seed]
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
	_start_k = _index(0.5, 0.5)
	_ground_types()
	_border()
	_river_courses()
	_crossing_points()
	_start_clearing()
	_trails()
	_place_obstacles()
	_repair()
	var sight: PackedByteArray = PackedByteArray()
	sight.resize(_n)
	for k: int in _n:
		sight[k] = 1 if _blk[k] == SOLID else 0
	var map: TerrainMap = TerrainMap.for_grid(_rect, CELL, _free, sight)
	var field: TerrainField = _field()
	var ctx: SemanticMapGenerator.Ctx = _ctx(map)
	var open_d: PackedFloat32Array = _distance(_free, false)
	var items: Array[Dictionary] = _decorate(ctx, field, open_d)
	items.append_array(_crossing_items())
	var blockers: Array[Dictionary] = _blockers(open_d)
	var shadows: Array = []
	for a: AssetModule in rules.assets:
		if a != null and a.cast_shadow:
			shadows.append(a.id)
	return {"seed": seed, "start": Vector3.ZERO, "map": map, "field": field, "items": items,
		"blockers": blockers, "obstacles": _obstacles, "crossings": _crossings, "shadows": shadows}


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


func _decorate(ctx: SemanticMapGenerator.Ctx, field: TerrainField, open_d: PackedFloat32Array) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var state: Dictionary = {"cores": {}, "spacing": {}}
	# Non-walkable cells of each type, near the walkable ground first.
	var by_type: Array[PackedInt32Array] = []
	for t: int in _ids.size():
		by_type.append(PackedInt32Array())
	for k: int in _n:
		if _free[k] == 0:
			by_type[_typ[k]].append(k)
	for rule: PlacementRule in _rules.world_rules:
		if rule == null or rule.assets.is_empty():
			continue
		var t: int = _ids.find(rule.terrain)
		if t < 0:
			continue
		var pool: PackedInt32Array = PackedInt32Array()
		for k: int in by_type[t]:
			if rule.affinity == PlacementRule.WALKABLE and open_d[k] > rule.affinity_distance + 0.5:
				continue
			pool.append(k)
		if pool.is_empty():
			continue
		var want: int = floori(rule.density * float(pool.size()) * CELL * CELL / 100.0)
		var tries: int = mini(want * TRIES_PER_ITEM, pool.size() * 8)
		var placed: int = 0
		for n: int in tries:
			if placed >= want or items.size() >= _rules.world_max_instances:
				break
			var k: int = pool[_rng.randi() % pool.size()]
			var x: float = _snap(_cx(k) + _rng.randf_range(-0.5, 0.5) * CELL)
			var z: float = _snap(_cz(k) + _rng.randf_range(-0.5, 0.5) * CELL)
			if _try_item(ctx, field, open_d, state, rule, t, x, z, items):
				placed += 1
	return items


func _try_item(ctx: SemanticMapGenerator.Ctx, field: TerrainField, open_d: PackedFloat32Array,
		state: Dictionary, rule: PlacementRule, t: int, x: float, z: float, items: Array[Dictionary]) -> bool:
	var id: String = rule.assets[_rng.randi() % rule.assets.size()]
	var s: float = _snap(_rng.randf_range(rule.scale_range.x, rule.scale_range.y))
	var rot: float = _snap(fposmod(_rng.randf_range(rule.yaw_range.x, rule.yaw_range.y), 360.0))
	var p: Vector2 = Vector2(x, z)
	var k: int = _index(x, z)
	if k < 0 or _free[k] == 1 or _typ[k] != t:
		return false
	if p.length() < _rules.start_clear_radius + 1.0:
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
	if rule.affinity != "" and rule.affinity != PlacementRule.WALKABLE:
		var at: int = field.type_index(rule.affinity)
		if at < 0 or not SemanticMapGenerator._near_type(field, at, x, z, rule.affinity_distance):
			return false
	elif rule.affinity == PlacementRule.WALKABLE and open_d[k] > rule.affinity_distance + 0.5:
		return false
	if SemanticMapGenerator._blocks_camera(ctx, r, top):
		return false
	items.append({"m": id, "x": x, "z": z, "y": 0.0, "rot": rot, "scale": s, "t": _ids[t], "rule": rule.id})
	SemanticMapGenerator._hash_add(hash, SemanticMapGenerator._hash_key(p, rule.min_spacing), p)
	SemanticMapGenerator._hash_add(state["cores"], SemanticMapGenerator._hash_key(p, SemanticMapGenerator.CORE_HASH), Vector3(p.x, p.y, core))
	return true


## Bridge decks (tiles along the crossing) and ford slabs (stepping stones), tag ponte.
func _crossing_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in _crossings:
		var a3: Vector3 = c["a"]
		var b3: Vector3 = c["b"]
		var a: Vector2 = Vector2(a3.x, a3.z)
		var b: Vector2 = Vector2(b3.x, b3.z)
		var length: float = a.distance_to(b)
		var dir: Vector2 = (b - a) / maxf(length, 0.001)
		var side: Vector2 = Vector2(-dir.y, dir.x)
		var rot: float = _snap(fposmod(rad_to_deg(atan2(-dir.y, dir.x)), 360.0))
		if str(c["kind"]) == CROSS_BRIDGE and _rules.bridge_model != "":
			var rows: int = maxi(ceili(length / DECK_TILE), 1)
			var cols: int = maxi(floori(float(c["width"]) / DECK_TILE), 1)
			for i: int in rows:
				for j: int in cols:
					var along: float = (float(i) + 0.5) * length / float(rows)
					var across: float = (float(j) - float(cols - 1) * 0.5) * DECK_TILE
					var p: Vector2 = a + dir * along + side * across
					out.append({"m": _rules.bridge_model, "x": _snap(p.x), "z": _snap(p.y), "y": DECK_Y,
						"rot": rot, "scale": 1.0, "t": TAG_BRIDGE, "rule": CROSS_BRIDGE})
		elif _rules.ford_model != "":
			var steps: int = maxi(floori(length / FORD_STEP), 1)
			for i: int in steps + 1:
				var p: Vector2 = a + dir * (float(i) * length / float(steps)) + side * (0.6 if i % 2 == 0 else -0.6)
				out.append({"m": _rules.ford_model, "x": _snap(p.x), "z": _snap(p.y), "y": FORD_Y,
					"rot": _snap(fposmod(rot + float(i) * 23.0, 360.0)), "scale": FORD_SCALE, "t": TAG_BRIDGE, "rule": CROSS_FORD})
	return out


## Blockers: rocks and bushes over the blocked cells (not water), each one smaller than its
## distance to the nearest walkable cell center (never above a walkable point), big inside
## and small at the edge, until every covered cell has one within reach.
func _blockers(open_d: PackedFloat32Array) -> Array[Dictionary]:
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
			var placed: bool = false
			var start: int = _rng.randi() % models.size()
			for m: int in models.size():
				var id: String = models[(start + m) % models.size()]
				var info: Dictionary = _model(id)
				if not bool(info["ok"]):
					continue
				var radius: float = float(info["radius"])
				var height: float = (info["aabb"] as AABB).end.y
				var s_max: float = minf(minf(room / maxf(radius, 0.01), BLOCKER_SCALE.y), BLOCKER_MAX_TOP / maxf(height, 0.01))
				if open_d[k] < 2.0:
					s_max = minf(s_max, BLOCKER_EDGE_SCALE)
				var s_min: float = maxf(BLOCKER_SCALE.x, BLOCKER_MIN_TOP / maxf(height, 0.01))
				if s_max < s_min:
					continue
				var s: float = _snap(_rng.randf_range(maxf(s_min, s_max * 0.8), s_max))
				out.append({"m": id, "x": _snap(_cx(k)), "z": _snap(_cz(k)), "y": 0.0,
					"rot": _snap(_rng.randf() * 360.0), "scale": s, "t": _ids[_typ[k]], "rule": key})
				_disc(_pos(k), radius * s * COVER_FRACTION + COVER_REACH, _cover)
				placed = true
				break
			if not placed:
				_covered[k] = 1
	return out


func _cover(k: int, _d: float) -> void:
	_covered[k] = 1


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
