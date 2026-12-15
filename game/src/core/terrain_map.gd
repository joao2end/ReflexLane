class_name TerrainMap
extends RefCounted
## Walkable map of a terrain layout (D-074, tests/CONTRATO_mapa_kiting.md): which ground
## points a unit center may stand on, the ground height there (flat floors, raised
## platforms, ramps), straight-line clearance and grid A* paths around obstacles.
## Built once per layout from the same data the TerrainBuilder draws (cached per layout
## id, so a phase restart or a new match never rebuilds it, D-002). Queries allocate
## nothing; only find_path allocates (once per order / periodic repath, never per frame).
##
## Model: the layout grid (cell = library.cell_size). Inside `bounds` a cell is blocked
## (non-walkable module or no module), flat (top at the cell "y") or a ramp (tag rampa:
## from "y" at its low edge to "y" + rise at its high edge, local +X turned by rot).
## A unit center keeps MARGIN away from blocked cells and from every height break
## (cliff edges between cells whose shared edge heights differ), so a walkable point
## is always on continuous ground: climbing is only possible over a ramp.
## D-115: a map can also come from a cell grid (for_grid, the open world of
## SemanticMapGenerator.generate_world): flat ground (y = 0), free or blocked cells, and a
## separate sight grid (water stops a unit, not the sight).
## D-117: a grid map can carry a relief: ground heights at the cell corners (bilinear inside
## each cell, so the ground is continuous and its slope exact) and the water surface per cell.
## The sight then runs in 3D over that ground (is_visible_from).

const LAYOUT_BOUNDS: String = "bounds"
const TAG_RAMP: String = "rampa"
## Clearance (m) between a unit center and a wall or a cliff edge (Player.BODY_RADIUS).
const MARGIN: float = 0.4
## Pathfinding grid step (m).
const NODE_STEP: float = 0.5
## Height difference (m) above which two cells do not join (cliff).
const HEIGHT_EPS: float = 0.05
## Collision boxes reach this much past the cell (m): a body pushed by the E stops
## at its radius from the box, still outside the walls' MARGIN band (D-031).
const COLLISION_PAD: float = 0.15
## Lowest collision height of a wall (m): the E ray runs at 0.5 m.
const MIN_WALL_HEIGHT: float = 1.0
## Ground search radius (path nodes) when the goal is not walkable.
const GOAL_SEARCH: int = 12
## Step (m) when walking back a blink or marching a click ray.
const MARCH_STEP: float = 0.1
## D-117: sight samples (m) along a line of sight; slope finite difference (m) without relief;
## click ray march over the relief (m per step, most steps, bisection rounds).
const SIGHT_STEP: float = 0.25
const SLOPE_FD: float = 0.25
const PICK_STEP: float = 0.25
const PICK_MAX_STEPS: int = 600
const PICK_REFINE: int = 8
## Within this of the split line of a cell, the slope is the mean of its two triangles.
const DIAGONAL_EPS: float = 0.0001
## Floats per bridge deck (see _deck_p).
const DECK_FIELDS: int = 6
const KIND_BLOCKED: int = 0
const KIND_FLAT: int = 1
const KIND_RAMP: int = 2

static var _cache: Dictionary = {}

## Playable rectangle (x, z).
var bounds: Rect2 = Rect2()
var _cs: float = 2.0
## Cell grid covering bounds plus one cell around (border walls).
var _i0: int = 0
var _j0: int = 0
var _ni: int = 0
var _nj: int = 0
var _kind: PackedByteArray = PackedByteArray()
var _y: PackedFloat32Array = PackedFloat32Array()
var _rise: PackedFloat32Array = PackedFloat32Array()
var _dir: PackedVector2Array = PackedVector2Array()
## Blocked regions (rects already grown by MARGIN) and, per cell, the ones touching it.
var _rects: Array[Rect2] = []
var _bucket: Array[PackedInt32Array] = []
var _top: float = 0.0
var _astar: AStarGrid2D
var _nodes: Vector2i = Vector2i.ZERO
## Pathfinding grid step (m): NODE_STEP for layouts, the cell size for grid maps.
var _node_step: float = NODE_STEP
## D-115 grid maps: per cell, 1 = blocks the sight (empty: every blocked cell blocks it).
var _sight: PackedByteArray = PackedByteArray()
## Every floor cell is flat at y = 0 (no cliff edges to look for).
var _flat: bool = false
## D-117 relief of a grid map (two triangles per cell, split along (0, 0)-(1, 1)): corner heights ((nx + 1) x (nz + 1), row-major over `bounds`),
## the water surface per cell (nx x nz, -INF where dry) and the height span.
var _hc: PackedFloat32Array = PackedFloat32Array()
var _wl: PackedFloat32Array = PackedFloat32Array()
var _gnx: int = 0
var _gnz: int = 0
## D-117 bridge decks: per cell the deck (index + 1, 0 none) and per deck [a.x, a.z, (b - a).x / L2,
## (b - a).z / L2, height at a, height at b] (straight from bank to bank).
var _deck_id: PackedInt32Array = PackedInt32Array()
var _deck_p: PackedFloat32Array = PackedFloat32Array()
var _hmin: float = 0.0
var _hmax: float = 0.0
## Wall collision boxes [center, size] (layer 2), merged per row run.
var _boxes: Array[AABB] = []


## Map of `layout` (cached per layout id).
static func for_layout(layout: Dictionary, library: TerrainLibrary) -> TerrainMap:
	var key: String = str(layout.get("id", ""))
	if key != "" and _cache.has(key):
		return _cache[key]
	var m: TerrainMap = TerrainMap.new()
	m._build(layout, library)
	if key != "":
		_cache[key] = m
	return m


## D-115: map of a cell grid over `rect` (cells of `cell` m, row-major k = j * nx + i, rect
## aligned to the cell size): `free` 1 = flat walkable floor at y = 0, `sight` 1 = the cell
## blocks the sight (blocked cells only). Not cached (the generator caches its worlds).
## D-117: `heights` (optional) are the ground heights at the (nx + 1) x (nz + 1) cell corners and
## `water` (optional) the water surface of each cell (-INF where there is none).
static func for_grid(rect: Rect2, cell: float, free: PackedByteArray, sight: PackedByteArray,
		heights: PackedFloat32Array = PackedFloat32Array(), water: PackedFloat32Array = PackedFloat32Array(),
		deck_id: PackedInt32Array = PackedInt32Array(), deck_p: PackedFloat32Array = PackedFloat32Array()) -> TerrainMap:
	var m: TerrainMap = TerrainMap.new()
	m._set_relief(rect, cell, heights, water)
	if deck_id.size() == water.size() and not deck_p.is_empty():
		m._deck_id = deck_id
		m._deck_p = deck_p
	m._build_grid(rect, cell, free, sight)
	return m


# --- queries -------------------------------------------------------------------

## A unit center may stand at (x, z).
func is_walkable(x: float, z: float) -> bool:
	if x <= bounds.position.x or z <= bounds.position.y or x >= bounds.end.x or z >= bounds.end.y:
		return false
	var c: int = _cell_at(x, z)
	if c < 0 or _kind[c] == KIND_BLOCKED:
		return false
	var p: Vector2 = Vector2(x, z)
	for r: int in _bucket[c]:
		if _rects[r].has_point(p):
			return false
	return true


## Layout cell size (m).
func get_cell_size() -> float:
	return _cs


## Layout cell (i, j) (world rect [i, i + 1) x [j, j + 1) times the cell size) blocks
## the sight (D-075): a wall or obstacle, no floor, or off the grid. No MARGIN.
func is_cell_blocked(i: int, j: int) -> bool:
	var k: int = _index(i, j)
	if k < 0:
		return true
	if _sight.is_empty():
		return _kind[k] == KIND_BLOCKED
	return _sight[k] == 1


## Top of the walkable ground at (x, z) (0 off the grid or on a blocked cell). D-117: on a map
## with relief, the ground everywhere (rock, river bed, bridge deck), on the cell's triangles.
func get_ground_height(x: float, z: float) -> float:
	if _gnx > 0:
		var gx: float = clampf((x - bounds.position.x) / _cs, 0.0, float(_gnx) - 0.0001)
		var gz: float = clampf((z - bounds.position.y) / _cs, 0.0, float(_gnz) - 0.0001)
		var i: int = int(gx)
		var j: int = int(gz)
		if not _deck_id.is_empty() and _deck_id[j * _gnx + i] > 0:
			var d: int = (_deck_id[j * _gnx + i] - 1) * DECK_FIELDS
			var t: float = clampf((x - _deck_p[d]) * _deck_p[d + 2] + (z - _deck_p[d + 1]) * _deck_p[d + 3], 0.0, 1.0)
			return _deck_p[d + 4] + (_deck_p[d + 5] - _deck_p[d + 4]) * t
		var fx: float = gx - float(i)
		var fz: float = gz - float(j)
		var row: int = _gnx + 1
		var k: int = j * row + i
		# Two triangles split along (0, 0)-(1, 1), as the ground mesh is drawn.
		if fx >= fz:
			return _hc[k] + (_hc[k + 1] - _hc[k]) * fx + (_hc[k + row + 1] - _hc[k + 1]) * fz
		return _hc[k] + (_hc[k + row] - _hc[k]) * fz + (_hc[k + row + 1] - _hc[k + row]) * fx
	var c: int = _cell_at(x, z)
	if c < 0:
		return 0.0
	return _cell_height(c, x, z)


## D-117: slope (degrees) of the ground at (x, z) (exact gradient of its triangle).
func get_slope_deg(x: float, z: float) -> float:
	if _gnx <= 0:
		var gx0: float = (get_ground_height(x + SLOPE_FD, z) - get_ground_height(x - SLOPE_FD, z)) / (2.0 * SLOPE_FD)
		var gz0: float = (get_ground_height(x, z + SLOPE_FD) - get_ground_height(x, z - SLOPE_FD)) / (2.0 * SLOPE_FD)
		return rad_to_deg(atan(sqrt(gx0 * gx0 + gz0 * gz0)))
	var gx: float = clampf((x - bounds.position.x) / _cs, 0.0, float(_gnx) - 0.0001)
	var gz: float = clampf((z - bounds.position.y) / _cs, 0.0, float(_gnz) - 0.0001)
	var i: int = int(gx)
	var j: int = int(gz)
	if not _deck_id.is_empty() and _deck_id[j * _gnx + i] > 0:
		var d: int = (_deck_id[j * _gnx + i] - 1) * DECK_FIELDS
		var t: float = (x - _deck_p[d]) * _deck_p[d + 2] + (z - _deck_p[d + 1]) * _deck_p[d + 3]
		if t <= 0.0 or t >= 1.0:
			return 0.0
		var rise: float = _deck_p[d + 5] - _deck_p[d + 4]
		return rad_to_deg(atan(absf(rise) * sqrt(_deck_p[d + 2] * _deck_p[d + 2] + _deck_p[d + 3] * _deck_p[d + 3])))
	var fx: float = gx - float(i)
	var fz: float = gz - float(j)
	var row: int = _gnx + 1
	var k: int = j * row + i
	var h00: float = _hc[k]
	var h10: float = _hc[k + 1]
	var h01: float = _hc[k + row]
	var h11: float = _hc[k + row + 1]
	var dx: float = (h10 - h00) / _cs
	var dz: float = (h11 - h10) / _cs
	if fz > fx + DIAGONAL_EPS:
		dx = (h11 - h01) / _cs
		dz = (h01 - h00) / _cs
	elif fz > fx - DIAGONAL_EPS:
		# On the split line: the mean of both triangles (what a centered difference sees).
		dx = (h10 - h00 + h11 - h01) * 0.5 / _cs
		dz = (h11 - h10 + h01 - h00) * 0.5 / _cs
	return rad_to_deg(atan(sqrt(dx * dx + dz * dz)))


## D-117: water surface at (x, z) (river, ford, under a bridge, deep water); -INF where dry.
func get_water_level(x: float, z: float) -> float:
	if _wl.is_empty():
		return -INF
	var i: int = floori((x - bounds.position.x) / _cs)
	var j: int = floori((z - bounds.position.y) / _cs)
	if i < 0 or j < 0 or i >= _gnx or j >= _gnz:
		return -INF
	return _wl[j * _gnx + i]


## D-117: 3D line of sight from `eye` to `target` over the relief: false when the ground rises
## above the segment or the segment crosses a cell that blocks the sight (samples every
## SIGHT_STEP m on the ground).
func is_visible_from(eye: Vector3, target: Vector3) -> bool:
	var dx: float = target.x - eye.x
	var dz: float = target.z - eye.z
	var n: int = maxi(ceili(sqrt(dx * dx + dz * dz) / SIGHT_STEP), 1)
	for s: int in n + 1:
		var u: float = float(s) / float(n)
		var x: float = eye.x + dx * u
		var z: float = eye.z + dz * u
		if is_cell_blocked(floori(x / _cs), floori(z / _cs)):
			return false
		if s > 0 and s < n and get_ground_height(x, z) > eye.y + (target.y - eye.y) * u:
			return false
	return true


## The straight ground segment a -> b stays on walkable points.
func is_clear(a: Vector3, b: Vector3) -> bool:
	return _clear(Vector2(a.x, a.z), Vector2(b.x, b.z))


## Fills `out` with the waypoints (y = ground height, the goal excluded) from `from` to `to` around
## obstacles and over ramps, and returns the goal actually used (`to`, or the nearest
## walkable point when `to` is not walkable). `out` stays empty when the way is straight.
func find_path(from: Vector3, to: Vector3, out: PackedVector3Array) -> Vector3:
	out.clear()
	var goal: Vector2 = Vector2(to.x, to.z)
	if not is_walkable(goal.x, goal.y):
		# Off the map: aim at its edge, then at the nearest walkable point there.
		var inner: Rect2 = bounds.grow(-MARGIN - _node_step)
		goal = Vector2(clampf(goal.x, inner.position.x, inner.end.x), clampf(goal.y, inner.position.y, inner.end.y))
	if not is_walkable(goal.x, goal.y):
		var g: Vector2i = _nearest_open_node(goal, Vector2.INF)
		if g.x < 0:
			return Vector3(from.x, get_ground_height(from.x, from.z), from.z)
		goal = _node_pos(g)
	var start: Vector2 = Vector2(from.x, from.z)
	var end: Vector3 = Vector3(goal.x, get_ground_height(goal.x, goal.y), goal.y)
	if _clear(start, goal):
		return end
	var s: Vector2i = _nearest_open_node(start, start)
	var e: Vector2i = _nearest_open_node(goal, goal)
	if s.x < 0 or e.x < 0:
		return end
	var pts: PackedVector2Array = _astar.get_point_path(s, e, true)
	# String pulling: from each anchor, the farthest path point still in straight sight.
	var anchor: Vector2 = start
	var k: int = 0
	var n: int = pts.size()
	while k < n:
		if _clear(anchor, goal):
			break
		var far: int = k
		while far + 1 < n and _clear(anchor, pts[far + 1]):
			far += 1
		anchor = pts[far]
		out.append(Vector3(anchor.x, get_ground_height(anchor.x, anchor.y), anchor.y))
		k = far + 1
	return end


## Where a unit that moved from `before` to `after` this frame ends up: walls and
## cliffs stop it (sliding along them), and it stands on the ground height.
func settle(before: Vector3, after: Vector3) -> Vector3:
	var x: float = after.x
	var z: float = after.z
	if not is_walkable(x, z) and is_walkable(before.x, before.z):
		if is_walkable(x, before.z):
			z = before.z
		elif is_walkable(before.x, z):
			x = before.x
		else:
			x = before.x
			z = before.z
	return Vector3(x, get_ground_height(x, z), z)


## Blink landing (Flash): `to` if walkable, else the walkable point nearest to it on the
## way back toward `from` (`from` itself when there is none).
func blink_landing(from: Vector3, to: Vector3) -> Vector3:
	var d: Vector3 = to - from
	d.y = 0.0
	var steps: int = int(ceil(d.length() / MARCH_STEP))
	for s: int in range(steps, -1, -1):
		var q: Vector3 = from + d * (float(s) / float(maxi(steps, 1)))
		if is_walkable(q.x, q.z):
			return Vector3(q.x, get_ground_height(q.x, q.z), q.z)
	return from


## Ground point under a camera ray (platform tops and ramps included), or null.
func pick(origin: Vector3, dir: Vector3) -> Variant:
	if dir.y >= -0.0001:
		return null
	if _gnx > 0:
		return _pick_relief(origin, dir)
	var t0: float = maxf((origin.y - (_top + 0.05)) / -dir.y, 0.0)
	var t1: float = origin.y / -dir.y
	var horiz: float = Vector2(dir.x, dir.z).length() * (t1 - t0)
	var steps: int = maxi(int(ceil(horiz / MARCH_STEP)), 1)
	for s: int in steps + 1:
		var p: Vector3 = origin + dir * lerpf(t0, t1, float(s) / float(steps))
		var c: int = _cell_at(p.x, p.z)
		if c >= 0 and _kind[c] != KIND_BLOCKED:
			var h: float = _cell_height(c, p.x, p.z)
			if p.y <= h:
				return Vector3(p.x, h, p.z)
	var ground: Vector3 = origin + dir * t1
	return Vector3(ground.x, 0.0, ground.z)


## D-117: first point of the ray under the relief (marched from the highest ground down to the
## lowest, then refined by bisection).
func _pick_relief(origin: Vector3, dir: Vector3) -> Vector3:
	var t0: float = maxf((origin.y - (_hmax + 0.05)) / -dir.y, 0.0)
	var t1: float = (origin.y - (_hmin - 0.05)) / -dir.y
	var horiz: float = Vector2(dir.x, dir.z).length() * (t1 - t0)
	var steps: int = clampi(ceili(horiz / PICK_STEP), 1, PICK_MAX_STEPS)
	var prev: float = t0
	for s: int in steps + 1:
		var t: float = lerpf(t0, t1, float(s) / float(steps))
		var p: Vector3 = origin + dir * t
		if p.y <= get_ground_height(p.x, p.z):
			var lo: float = prev
			var hi: float = t
			for b: int in PICK_REFINE:
				var mid: float = (lo + hi) * 0.5
				var q: Vector3 = origin + dir * mid
				if q.y <= get_ground_height(q.x, q.z):
					hi = mid
				else:
					lo = mid
			var hit: Vector3 = origin + dir * hi
			return Vector3(hit.x, get_ground_height(hit.x, hit.z), hit.z)
		prev = t
	var end: Vector3 = origin + dir * t1
	return Vector3(end.x, get_ground_height(end.x, end.z), end.z)


## StaticBody3D (layer `layer`) with one box per merged run of walls and platform sides.
func build_collision(parent: Node, layer: int) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "MapCollision"
	body.collision_layer = layer
	body.collision_mask = 0
	for b: AABB in _boxes:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = b.size
		cs.shape = shape
		cs.position = b.get_center()
		body.add_child(cs)
	parent.add_child(body)
	return body


# --- build -----------------------------------------------------------------------

func _build(layout: Dictionary, library: TerrainLibrary) -> void:
	_cs = library.cell_size if library != null else 2.0
	var b: Variant = layout.get(LAYOUT_BOUNDS, null)
	if b is Array and (b as Array).size() >= 4:
		var a: Array = b
		bounds = Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	_i0 = floori(bounds.position.x / _cs) - 1
	_j0 = floori(bounds.position.y / _cs) - 1
	_ni = ceili(bounds.end.x / _cs) + 1 - _i0
	_nj = ceili(bounds.end.y / _cs) + 1 - _j0
	var n: int = _ni * _nj
	_kind.resize(n)
	_kind.fill(KIND_BLOCKED)
	_y.resize(n)
	_y.fill(0.0)
	_rise.resize(n)
	_rise.fill(0.0)
	_dir.resize(n)
	_dir.fill(Vector2.RIGHT)
	var wall_top: PackedFloat32Array = PackedFloat32Array()
	wall_top.resize(n)
	wall_top.fill(0.0)
	var has_floor: PackedByteArray = PackedByteArray()
	has_floor.resize(n)
	has_floor.fill(0)
	var cells: Variant = layout.get(TerrainBuilder.FIELD_CELLS, [])
	if library != null and cells is Array:
		for v: Variant in cells:
			if v is Dictionary:
				_add_cell(v as Dictionary, library, has_floor, wall_top)
	for k: int in n:
		if has_floor[k] == 0 or wall_top[k] > 0.0:
			_kind[k] = KIND_BLOCKED
	_build_blockers()
	_build_bucket()
	_build_astar()
	_build_boxes(wall_top)


func _add_cell(c: Dictionary, library: TerrainLibrary, has_floor: PackedByteArray, wall_top: PackedFloat32Array) -> void:
	var m: TerrainModule = library.get_module(str(c.get(TerrainBuilder.FIELD_MODULE, "")))
	if m == null:
		return
	var i: int = int(c.get(TerrainBuilder.FIELD_X, 0))
	var j: int = int(c.get(TerrainBuilder.FIELD_Z, 0))
	var y: float = float(c.get(TerrainBuilder.FIELD_Y, 0.0))
	var rot: float = deg_to_rad(float(c.get(TerrainBuilder.FIELD_ROT, 0)))
	var high: Vector3 = Basis(Vector3.UP, rot) * Vector3.RIGHT
	var ramp: bool = m.tags.has(TAG_RAMP)
	var h: float = 0.0
	if not m.walkable and m.scene != null:
		h = (TerrainBuilder.bake(m.scene)["mesh"] as ArrayMesh).get_aabb().end.y
	for di: int in m.footprint.x:
		for dj: int in m.footprint.y:
			var k: int = _index(i + di, j + dj)
			if k < 0:
				continue
			if m.walkable:
				has_floor[k] = 1
				_kind[k] = KIND_RAMP if ramp else KIND_FLAT
				_y[k] = y
				_rise[k] = m.rise if ramp else 0.0
				_dir[k] = Vector2(roundf(high.x), roundf(high.z))
				_top = maxf(_top, y + _rise[k])
			else:
				# Anything that is not floor blocks its cells (walls, obstacles).
				wall_top[k] = maxf(wall_top[k], y + maxf(h, MIN_WALL_HEIGHT))


## D-117: corner heights and water levels of a grid map (see for_grid).
func _set_relief(rect: Rect2, cell: float, heights: PackedFloat32Array, water: PackedFloat32Array) -> void:
	var nx: int = roundi(rect.size.x / cell)
	var nz: int = roundi(rect.size.y / cell)
	if heights.size() != (nx + 1) * (nz + 1):
		return
	_hc = heights
	_gnx = nx
	_gnz = nz
	_hmin = INF
	_hmax = -INF
	for h: float in heights:
		_hmin = minf(_hmin, h)
		_hmax = maxf(_hmax, h)
	if water.size() == nx * nz:
		_wl = water


## D-115: map of a cell grid (see for_grid).
func _build_grid(rect: Rect2, cell: float, free: PackedByteArray, sight: PackedByteArray) -> void:
	_cs = cell
	bounds = rect
	_flat = true
	_node_step = cell
	_i0 = floori(bounds.position.x / _cs) - 1
	_j0 = floori(bounds.position.y / _cs) - 1
	_ni = ceili(bounds.end.x / _cs) + 1 - _i0
	_nj = ceili(bounds.end.y / _cs) + 1 - _j0
	var n: int = _ni * _nj
	_kind.resize(n)
	_kind.fill(KIND_BLOCKED)
	_y.resize(n)
	_y.fill(0.0)
	_rise.resize(n)
	_rise.fill(0.0)
	_dir.resize(n)
	_dir.fill(Vector2.RIGHT)
	_sight.resize(n)
	_sight.fill(1)
	var nx: int = roundi(rect.size.x / cell)
	var nz: int = roundi(rect.size.y / cell)
	var oi: int = roundi(rect.position.x / cell) - _i0
	var oj: int = roundi(rect.position.y / cell) - _j0
	for j: int in nz:
		var row: int = j * nx
		for i: int in nx:
			var k: int = (i + oi) * _nj + j + oj
			if free[row + i] == 1:
				_kind[k] = KIND_FLAT
				_sight[k] = 0
			else:
				_sight[k] = sight[row + i]
	_build_blockers()
	_build_bucket()
	_build_astar()


func _build_blockers() -> void:
	_rects.clear()
	for gi: int in _ni:
		for gj: int in _nj:
			var k: int = gi * _nj + gj
			var r: Rect2 = Rect2(float(gi + _i0) * _cs, float(gj + _j0) * _cs, _cs, _cs)
			if _kind[k] == KIND_BLOCKED:
				# Only a blocked cell next to a floor cell can reach a point on the floor.
				if _touches_floor(gi, gj):
					_rects.append(r.grow(MARGIN))
				continue
			if _flat:
				continue
			# Cliff edges toward +X and +Z neighbors (each shared edge checked once).
			if gi + 1 < _ni and _kind[k + _nj] != KIND_BLOCKED:
				var e0: Vector2 = Vector2(r.end.x, r.position.y)
				var e1: Vector2 = r.end
				if not _joins(k, k + _nj, e0, e1):
					_rects.append(Rect2(e0, Vector2(0.0, _cs)).grow(MARGIN))
			if gj + 1 < _nj and _kind[k + 1] != KIND_BLOCKED:
				var f0: Vector2 = Vector2(r.position.x, r.end.y)
				var f1: Vector2 = r.end
				if not _joins(k, k + 1, f0, f1):
					_rects.append(Rect2(f0, Vector2(_cs, 0.0)).grow(MARGIN))
	if _flat:
		return
	# Corners where walkable cells meet at different heights (diagonal cliffs).
	for gi: int in range(1, _ni):
		for gj: int in range(1, _nj):
			var corner: Vector2 = Vector2(float(gi + _i0) * _cs, float(gj + _j0) * _cs)
			var lo: float = INF
			var hi: float = -INF
			for k: int in [(gi - 1) * _nj + gj - 1, (gi - 1) * _nj + gj, gi * _nj + gj - 1, gi * _nj + gj]:
				if _kind[k] == KIND_BLOCKED:
					continue
				var h: float = _cell_height(k, corner.x, corner.y)
				lo = minf(lo, h)
				hi = maxf(hi, h)
			if hi - lo > HEIGHT_EPS:
				_rects.append(Rect2(corner, Vector2.ZERO).grow(MARGIN))


## Grid cell (gi, gj) has a floor cell among its 8 neighbors.
func _touches_floor(gi: int, gj: int) -> bool:
	for a: int in range(maxi(gi - 1, 0), mini(gi + 1, _ni - 1) + 1):
		for b: int in range(maxi(gj - 1, 0), mini(gj + 1, _nj - 1) + 1):
			if _kind[a * _nj + b] != KIND_BLOCKED:
				return true
	return false


## Cells `a` and `b` meet at the same height at both ends of their shared edge.
func _joins(a: int, b: int, e0: Vector2, e1: Vector2) -> bool:
	return absf(_cell_height(a, e0.x, e0.y) - _cell_height(b, e0.x, e0.y)) <= HEIGHT_EPS \
		and absf(_cell_height(a, e1.x, e1.y) - _cell_height(b, e1.x, e1.y)) <= HEIGHT_EPS


func _build_bucket() -> void:
	_bucket.clear()
	_bucket.resize(_ni * _nj)
	for k: int in _bucket.size():
		_bucket[k] = PackedInt32Array()
	for r: int in _rects.size():
		var rect: Rect2 = _rects[r]
		var a: Vector2i = Vector2i(floori(rect.position.x / _cs) - _i0, floori(rect.position.y / _cs) - _j0)
		var b: Vector2i = Vector2i(floori(rect.end.x / _cs) - _i0, floori(rect.end.y / _cs) - _j0)
		for gi: int in range(maxi(a.x, 0), mini(b.x, _ni - 1) + 1):
			for gj: int in range(maxi(a.y, 0), mini(b.y, _nj - 1) + 1):
				_bucket[gi * _nj + gj].append(r)


func _build_astar() -> void:
	_nodes = Vector2i(ceili(bounds.size.x / _node_step), ceili(bounds.size.y / _node_step))
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(Vector2i.ZERO, _nodes)
	_astar.cell_size = Vector2(_node_step, _node_step)
	_astar.offset = bounds.position + Vector2(_node_step, _node_step) * 0.5
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	for a: int in _nodes.x:
		for b: int in _nodes.y:
			var p: Vector2 = _node_pos(Vector2i(a, b))
			if not is_walkable(p.x, p.y):
				_astar.set_point_solid(Vector2i(a, b), true)


## Wall boxes (blocked cells next to the playable area) and platform sides, merged
## along X runs of equal height.
func _build_boxes(wall_top: PackedFloat32Array) -> void:
	_boxes.clear()
	var area: Rect2 = bounds.grow(_cs * 0.5)
	for gj: int in _nj:
		var run_start: int = -1
		var run_lo: float = 0.0
		var run_hi: float = 0.0
		for gi: int in _ni + 1:
			var lo: float = 0.0
			var hi: float = 0.0
			if gi < _ni:
				var k: int = gi * _nj + gj
				var cell: Rect2 = Rect2(float(gi + _i0) * _cs, float(gj + _j0) * _cs, _cs, _cs)
				if cell.intersects(area):
					if _kind[k] == KIND_BLOCKED and wall_top[k] > 0.0:
						hi = wall_top[k]
					elif _kind[k] == KIND_FLAT and _y[k] > HEIGHT_EPS:
						hi = _y[k]
			if run_start >= 0 and (hi != run_hi or lo != run_lo):
				var x0: float = float(run_start + _i0) * _cs
				var x1: float = float(gi + _i0) * _cs
				var z0: float = float(gj + _j0) * _cs
				_boxes.append(AABB(Vector3(x0, run_lo, z0), Vector3(x1 - x0, run_hi - run_lo, _cs)).grow(COLLISION_PAD))
				run_start = -1
			if run_start < 0 and hi > 0.0:
				run_start = gi
				run_lo = lo
				run_hi = hi


# --- helpers ------------------------------------------------------------------

func _index(i: int, j: int) -> int:
	var gi: int = i - _i0
	var gj: int = j - _j0
	if gi < 0 or gj < 0 or gi >= _ni or gj >= _nj:
		return -1
	return gi * _nj + gj


func _cell_at(x: float, z: float) -> int:
	return _index(floori(x / _cs), floori(z / _cs))


func _cell_height(k: int, x: float, z: float) -> float:
	if _kind[k] != KIND_RAMP:
		return _y[k]
	var gi: int = k / _nj
	var gj: int = k % _nj
	var cx: float = (float(gi + _i0) + 0.5) * _cs
	var cz: float = (float(gj + _j0) + 0.5) * _cs
	var d: Vector2 = _dir[k]
	var t: float = clampf(0.5 + ((x - cx) * d.x + (z - cz) * d.y) / _cs, 0.0, 1.0)
	return _y[k] + _rise[k] * t


func _node_pos(n: Vector2i) -> Vector2:
	return bounds.position + (Vector2(n) + Vector2(0.5, 0.5)) * _node_step


## Open path node nearest to `p` (with a clear segment from `sight` unless it is INF), or (-1, -1).
func _nearest_open_node(p: Vector2, sight: Vector2) -> Vector2i:
	var c: Vector2i = Vector2i(floori((p.x - bounds.position.x) / _node_step), floori((p.y - bounds.position.y) / _node_step))
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: float = INF
	for r: int in GOAL_SEARCH + 1:
		for a: int in range(c.x - r, c.x + r + 1):
			for b: int in range(c.y - r, c.y + r + 1):
				if maxi(absi(a - c.x), absi(b - c.y)) != r:
					continue
				var n: Vector2i = Vector2i(a, b)
				if a < 0 or b < 0 or a >= _nodes.x or b >= _nodes.y or _astar.is_point_solid(n):
					continue
				var q: Vector2 = _node_pos(n)
				var d: float = q.distance_squared_to(p)
				if d >= best_d:
					continue
				if sight.x != INF and not _clear(sight, q):
					continue
				best_d = d
				best = n
		if best.x >= 0:
			return best
	if sight.x != INF:
		return _nearest_open_node(p, Vector2.INF)
	return best


## Segment a -> b (ground) misses every blocked region and stays inside the bounds.
func _clear(a: Vector2, b: Vector2) -> bool:
	if not is_walkable(b.x, b.y):
		return false
	# Grid traversal (Amanatides-Woo) over the cells the segment crosses.
	var d: Vector2 = b - a
	var ci: int = floori(a.x / _cs)
	var cj: int = floori(a.y / _cs)
	var ei: int = floori(b.x / _cs)
	var ej: int = floori(b.y / _cs)
	var si: int = 1 if d.x > 0.0 else -1
	var sj: int = 1 if d.y > 0.0 else -1
	var t_max_x: float = INF
	var t_max_z: float = INF
	var t_dx: float = INF
	var t_dz: float = INF
	if absf(d.x) > 0.000001:
		var nx: float = float(ci + (1 if si > 0 else 0)) * _cs
		t_max_x = (nx - a.x) / d.x
		t_dx = _cs / absf(d.x)
	if absf(d.y) > 0.000001:
		var nz: float = float(cj + (1 if sj > 0 else 0)) * _cs
		t_max_z = (nz - a.y) / d.y
		t_dz = _cs / absf(d.y)
	var guard: int = _ni + _nj + 4
	while guard > 0:
		guard -= 1
		var k: int = _index(ci, cj)
		if k < 0 or _kind[k] == KIND_BLOCKED:
			return false
		for r: int in _bucket[k]:
			if _segment_hits(a, d, _rects[r]):
				return false
		if ci == ei and cj == ej:
			return true
		if t_max_x < t_max_z:
			ci += si
			t_max_x += t_dx
		else:
			cj += sj
			t_max_z += t_dz
	return true


## Liang-Barsky: segment a + t*d (t in [0, 1]) enters the open rect `r`.
static func _segment_hits(a: Vector2, d: Vector2, r: Rect2) -> bool:
	var t: Vector2 = Vector2(0.0, 1.0)
	t = _clip(-d.x, a.x - r.position.x, t)
	t = _clip(d.x, r.end.x - a.x, t)
	t = _clip(-d.y, a.y - r.position.y, t)
	t = _clip(d.y, r.end.y - a.y, t)
	return t.x < t.y


## One Liang-Barsky boundary: narrows the [t0, t1] interval in `t` (empty: t0 >= t1).
static func _clip(p: float, q: float, t: Vector2) -> Vector2:
	if absf(p) < 0.0000001:
		return t if q > 0.0 else Vector2(1.0, 0.0)
	var r: float = q / p
	if p < 0.0:
		return Vector2(maxf(t.x, r), t.y)
	return Vector2(t.x, minf(t.y, r))
