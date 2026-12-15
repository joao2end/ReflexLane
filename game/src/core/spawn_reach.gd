class_name SpawnReach
extends RefCounted
## D-123: walking reach around the heroine for the spawn search (D-115). One bounded
## Dijkstra over the path nodes of the TerrainMap (8 neighbors, octile cost, same graph as its
## A*: a diagonal only when both orthogonal steps are open), from her node out to the
## longest path a spawn may have; then each candidate costs O(1) instead of one A* over the
## whole world (hundreds of ms near rivers and the edges, where many candidates cannot reach
## her).
##
## path_length(p, hero) is an upper bound of the length of TerrainMap.find_path(p, hero)
## (string pulling only shortens the A* node path, which is the shortest one of the graph),
## so a point accepted here is never refused by the path rule; INF when p does not reach her
## within the bound. The field is kept for her position and rebuilt when she moved.
##
## D-117 (ground with height): every step between two nodes goes through can_step(a, b).
## Buffers are sized once for the map and reused by every search.

## Cost of an orthogonal and of a diagonal step (integers for the bucket queue; 99 / 70 is a
## hair above sqrt(2), so the cost never undershoots the length).
const ORTHO: int = 70
const DIAG: int = 99
## Buckets of the circular queue (> the largest step cost).
const BUCKETS: int = 100
## Same search ring as TerrainMap._nearest_open_node (GOAL_SEARCH).
const NODE_SEARCH: int = TerrainMap.GOAL_SEARCH
## Room (m) kept by the pruning past the furthest useful node.
const PRUNE_SLACK: float = 1.0
## Farthest (m) past the outer ring a path may swing out (further nodes are reached, not grown).
const DETOUR: float = 3.0
## Key stride of a search in _key (a key is search base + 2 x cost + settled bit).
const KEY_SPAN: int = 1 << 14
## Pruning off (tiny maps where the table rows would overlap).
const NO_PRUNE: int = 1 << 30

var _map: TerrainMap
var _step: float = TerrainMap.NODE_STEP
var _origin: Vector2 = Vector2.ZERO
var _nx: int = 0
var _nz: int = 0
## Row stride of the padded node arrays (one blocked node all around: no bounds checks).
var _sx: int = 0
var _open: PackedByteArray = PackedByteArray()
## Allowed steps of each node (bits: E, W, S, N, SE, SW, NE, NW), from can_step.
var _steps: PackedByteArray = PackedByteArray()
## Per node: below the current search base = not reached; else base + 2 x cost (+1 settled).
var _key: PackedInt32Array = PackedInt32Array()
var _base: int = 0
## Pruning: highest cost a node may be grown at, by its offset from her node (index
## offset + _pt_mid), before her own offset is added.
var _ptab: PackedInt32Array = PackedInt32Array()
var _pt_mid: int = 0
var _head: PackedInt32Array = PackedInt32Array()
var _e_node: PackedInt32Array = PackedInt32Array()
var _e_next: PackedInt32Array = PackedInt32Array()
## Longest useful path (m), outer radius of the spawn ring (m).
var _max_len: float = 0.0
var _ring_far: float = 0.0
var _hero: Vector3 = Vector3.INF
var _built: bool = false
var _valid: bool = false
## Distance (m) from her to the node the field grows from.
var _seed_off: float = 0.0


## Field over `map` for paths up to `max_len` m to spawn points at most `ring_far` m from her.
func _init(map: TerrainMap, max_len: float, ring_far: float) -> void:
	_map = map
	_max_len = max_len
	_ring_far = ring_far
	# Path nodes of the map: its cell on a grid map, NODE_STEP on a layout map.
	var step: Variant = map.get("_node_step")
	if step is float and float(step) > 0.0:
		_step = float(step)
	_origin = map.bounds.position
	_nx = ceili(map.bounds.size.x / _step)
	_nz = ceili(map.bounds.size.y / _step)
	_sx = _nx + 2
	var total: int = _sx * (_nz + 2)
	_open.resize(total)
	_open.fill(0)
	for j: int in _nz:
		var z: float = _origin.y + (float(j) + 0.5) * _step
		var row: int = (j + 1) * _sx + 1
		for i: int in _nx:
			if map.is_walkable(_origin.x + (float(i) + 0.5) * _step, z):
				_open[row + i] = 1
	_build_steps()
	_key.resize(total)
	_key.fill(0)
	_head.resize(BUCKETS)
	# Every node is queued at most once per neighbor (8) and only nodes within the longest path
	# (Chebyshev, in nodes) of her node are queued.
	var reach: int = ceili(max_len / _step) + 2
	_e_node.resize(mini(total, (2 * reach + 1) * (2 * reach + 1)) * 8 + 1)
	_e_next.resize(_e_node.size())
	_build_prune(reach)


## Pruning table: a node r m from her is grown only while its cost leaves room for a spawn point
## past it (max_len - |ring_far - r|, plus slack); farther nodes keep their (exact) cost.
func _build_prune(reach: int) -> void:
	_pt_mid = reach * _sx + reach
	_ptab.resize(2 * _pt_mid + 1)
	_ptab.fill(NO_PRUNE)
	if 2 * reach + 1 > _sx:
		return
	var to_cost: float = float(ORTHO) / _step
	for dj: int in range(-reach, reach + 1):
		for di: int in range(-reach, reach + 1):
			var r: float = sqrt(float(di * di + dj * dj)) * _step
			var cap: int = floori((_max_len + PRUNE_SLACK - absf(_ring_far - r)) * to_cost)
			if r > _ring_far + DETOUR:
				cap = -1
			_ptab[_pt_mid + dj * _sx + di] = cap
## Allowed steps of every node (bits of _steps), all decided by can_step; a diagonal also
## needs both orthogonal steps (the A* rule of the TerrainMap).
func _build_steps() -> void:
	_steps.resize(_open.size())
	_steps.fill(0)
	var sx: int = _sx
	for j: int in _nz:
		var row: int = (j + 1) * sx + 1
		for i: int in _nx:
			var n: int = row + i
			if _open[n] != 1:
				continue
			var e: bool = can_step(n, n + 1)
			var w: bool = can_step(n, n - 1)
			var s: bool = can_step(n, n + sx)
			var no: bool = can_step(n, n - sx)
			var m: int = (1 if e else 0) | (2 if w else 0) | (4 if s else 0) | (8 if no else 0)
			if e and s and can_step(n, n + sx + 1):
				m |= 16
			if w and s and can_step(n, n + sx - 1):
				m |= 32
			if e and no and can_step(n, n - sx + 1):
				m |= 64
			if w and no and can_step(n, n - sx - 1):
				m |= 128
			_steps[n] = m


func get_map() -> TerrainMap:
	return _map


## D-117 hook: a unit may walk from node `a` to the neighbor node `b` (padded indices). Flat
## ground: both open.
func can_step(a: int, b: int) -> bool:
	return _open[a] == 1 and _open[b] == 1


## Upper bound (m) of the TerrainMap path length from `p` to `hero`; INF when it does not
## reach her within the bound; -1 when the field cannot bound it (she stands on blocked ground:
## the caller asks the TerrainMap).
func path_length(p: Vector3, hero: Vector3) -> float:
	if hero != _hero:
		_hero = hero
		_built = false
		_valid = _map.is_walkable(hero.x, hero.z)
	if not _valid:
		return -1.0
	var straight: float = Vector2(p.x - hero.x, p.z - hero.z).length()
	if straight > _max_len:
		return INF
	# The field is built only once a point is not in straight sight of her; after that its
	# bound answers alone (never below the straight line; a point in straight sight is reached
	# by the field too, so INF here costs no point worth having).
	if not _built:
		if _map.is_clear(p, hero):
			return straight
		_build()
		if not _valid:
			return -1.0
	return _field_bound(p)


## Field bound (m) of the path from `p` to her: from p to its start node (as the TerrainMap
## picks it), the node path, and from her node to her. INF when not reached.
func _field_bound(p: Vector3) -> float:
	# Fast refusal: the node under p is open but not reached (it is almost always the start
	# node; when it is not, refusing is still on the safe side).
	var i: int = floori((p.x - _origin.x) / _step)
	var j: int = floori((p.z - _origin.y) / _step)
	if i >= 0 and j >= 0 and i < _nx and j < _nz:
		var under: int = (j + 1) * _sx + i + 1
		if _open[under] == 1 and _key[under] < _base:
			return INF
	var s: int = _nearest_open(Vector2(p.x, p.z), true)
	if s < 0:
		return INF
	var key: int = _key[s]
	if key < _base:
		return INF
	var sp: Vector2 = _node_pos(s)
	var cost: int = (key - _base) >> 1
	return Vector2(p.x - sp.x, p.z - sp.y).length() + float(cost) * _step / float(ORTHO) + _seed_off


# --- field --------------------------------------------------------------------

func _build() -> void:
	_built = true
	var hp: Vector2 = Vector2(_hero.x, _hero.z)
	var e: int = _nearest_open(hp, true)
	if e < 0:
		_valid = false
		return
	var ep: Vector2 = _node_pos(e)
	_seed_off = hp.distance_to(ep)
	var limit: int = ceili((_max_len - _seed_off) / _step * float(ORTHO))
	# New search: keys of older searches fall below the base (wrap: clear).
	_base += KEY_SPAN
	if _base > (1 << 30):
		_key.fill(0)
		_base = KEY_SPAN
	var base: int = _base
	var sx: int = _sx
	var seed_c: int = ceili(_seed_off / _step * float(ORTHO))
	var pt: int = _pt_mid - e
	_head.fill(-1)
	_key[e] = base
	_e_node[0] = e
	_e_next[0] = -1
	_head[0] = 0
	var used: int = 1
	var pending: int = 1
	var c: int = 0
	while c <= limit and pending > 0:
		var b: int = c % BUCKETS
		var k: int = _head[b]
		_head[b] = -1
		var here: int = base + 2 * c
		while k >= 0:
			var n: int = _e_node[k]
			k = _e_next[k]
			pending -= 1
			if _key[n] != here:
				continue
			_key[n] = here + 1
			var m: int = _steps[n]
			if m == 0 or c > _ptab[pt + n] + seed_c:
				continue
			# Neighbors unrolled (hot loop): E, W, S, N at the orthogonal cost, then the diagonals.
			# A key above nk is a costlier tentative one; settled keys are always below it.
			var nc: int = c + ORTHO
			if nc > limit:
				continue
			var nk: int = base + 2 * nc
			var to: int = 0
			var tm: int = 0
			var nb: int = nc % BUCKETS
			if (m & 1) != 0:
				to = n + 1
				tm = _key[to]
				if tm < base or tm > nk:
					_key[to] = nk
					_e_node[used] = to
					_e_next[used] = _head[nb]
					_head[nb] = used
					used += 1
					pending += 1
			if (m & 2) != 0:
				to = n - 1
				tm = _key[to]
				if tm < base or tm > nk:
					_key[to] = nk
					_e_node[used] = to
					_e_next[used] = _head[nb]
					_head[nb] = used
					used += 1
					pending += 1
			if (m & 4) != 0:
				to = n + sx
				tm = _key[to]
				if tm < base or tm > nk:
					_key[to] = nk
					_e_node[used] = to
					_e_next[used] = _head[nb]
					_head[nb] = used
					used += 1
					pending += 1
			if (m & 8) != 0:
				to = n - sx
				tm = _key[to]
				if tm < base or tm > nk:
					_key[to] = nk
					_e_node[used] = to
					_e_next[used] = _head[nb]
					_head[nb] = used
					used += 1
					pending += 1
			nc = c + DIAG
			if m < 16 or nc > limit:
				continue
			nk = base + 2 * nc
			nb = nc % BUCKETS
			if (m & 16) != 0:
				to = n + sx + 1
				tm = _key[to]
				if tm < base or tm > nk:
					_key[to] = nk
					_e_node[used] = to
					_e_next[used] = _head[nb]
					_head[nb] = used
					used += 1
					pending += 1
			if (m & 32) != 0:
				to = n + sx - 1
				tm = _key[to]
				if tm < base or tm > nk:
					_key[to] = nk
					_e_node[used] = to
					_e_next[used] = _head[nb]
					_head[nb] = used
					used += 1
					pending += 1
			if (m & 64) != 0:
				to = n - sx + 1
				tm = _key[to]
				if tm < base or tm > nk:
					_key[to] = nk
					_e_node[used] = to
					_e_next[used] = _head[nb]
					_head[nb] = used
					used += 1
					pending += 1
			if (m & 128) != 0:
				to = n - sx - 1
				tm = _key[to]
				if tm < base or tm > nk:
					_key[to] = nk
					_e_node[used] = to
					_e_next[used] = _head[nb]
					_head[nb] = used
					used += 1
					pending += 1
		c += 1


## Padded index of the open node nearest to `p` (with a clear segment from `p` when `sight`;
## else any), like TerrainMap._nearest_open_node; -1 when none.
func _nearest_open(p: Vector2, sight: bool) -> int:
	var ci: int = floori((p.x - _origin.x) / _step)
	var cj: int = floori((p.y - _origin.y) / _step)
	var p3: Vector3 = Vector3(p.x, 0.0, p.y)
	var best: int = -1
	var best_d: float = INF
	for r: int in NODE_SEARCH + 1:
		for a: int in range(ci - r, ci + r + 1):
			for b: int in range(cj - r, cj + r + 1):
				if maxi(absi(a - ci), absi(b - cj)) != r:
					continue
				if a < 0 or b < 0 or a >= _nx or b >= _nz:
					continue
				var n: int = (b + 1) * _sx + a + 1
				if _open[n] != 1:
					continue
				var q: Vector2 = _node_pos(n)
				var d: float = q.distance_squared_to(p)
				if d >= best_d:
					continue
				if sight and not _map.is_clear(p3, Vector3(q.x, 0.0, q.y)):
					continue
				best_d = d
				best = n
		if best >= 0:
			return best
	if sight:
		return _nearest_open(p, false)
	return -1


func _node_pos(n: int) -> Vector2:
	var i: int = n % _sx - 1
	var j: int = n / _sx - 1
	return _origin + (Vector2(float(i), float(j)) + Vector2(0.5, 0.5)) * _step
