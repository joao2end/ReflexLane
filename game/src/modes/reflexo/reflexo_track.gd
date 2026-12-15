class_name ReflexoTrack
extends RefCounted
## D-113: the whole Reflexo track, built once at the start of the match from the patterns of the
## library (D-088), with the match seed, in sections that are the waves (D-109): section n runs
## [lead_in + (n - 1) x (L + B), + L] in progress (m walked along the track; L = wave_seconds x
## pace, B = breather_seconds x pace), nothing in the lead-in nor in the breathers. Section n uses
## step min(n - 1, last) of the wave curve: lanes blocked per row, types mixed, skill stretches;
## the minimums of barriers and holes per section come from res://data/pista_reflexo.tres. Every
## row leaves min_free_lanes lanes free outside the skill walls; a new type debuts alone (its
## introduction pattern) from section 2 on. Rings float over free ground (at least one per
## section; two past every hook wall). Coordinates here are progress `p` (forward = larger) and
## across `c` (ReflexoTerrain); the terrain turns them into the world (s = origin - p).
## Contract: tests/CONTRATO_pista_d113.md.

const TYPE_HOLE: String = "buraco"
const TYPE_BARRIER: String = "barreira"
const TYPE_RAMP: String = "rampa"
const NEED_JUMP: String = "pulo"
const NEED_HOOK: String = "gancho"
const NEED_DASH: String = "investida"
const NEEDS: PackedStringArray = [NEED_JUMP, NEED_HOOK, NEED_DASH]
## Least free road (m) between the far edge of a blocker row and the near edge of the next one.
const BLOCK_CLEAR: float = 1.5
## Least road (m) between two elements on the same lane.
const LANE_CLEAR: float = 0.3
## Free road (m) before a skill wall and after it (where the jump lands, the hook ring hangs).
const WALL_BEFORE: float = 2.0
const WALL_AFTER: float = 3.0
## After a hook wall she swings and falls further: a longer landing zone.
const WALL_AFTER_HOOK: float = 4.5
## The skill walls come after this fraction of their section.
const NEEDS_AT: float = 0.35
const NEEDS_STEP: float = 0.3
## The hook wall brings rings this far (m) past its far side, over these lanes (reach from any lane).
const NEED_RING_GAP: float = 2.0
const NEED_RING_LANES: PackedInt32Array = [1, 3]
## Rings: ground under them clear of every element by body + RING_CLEAR, RING_SPACING apart; one
## every ring_interval_max x pace (x a random fraction) m.
const RING_CLEAR: float = 0.3
const RING_SPACING: float = 3.0
const RING_FIRST_MIN: float = 0.3
const RING_FIRST_MAX: float = 0.55
const RING_GAP_MIN: float = 0.45
const RING_GAP_MAX: float = 0.7
const RING_SHIFTS: PackedFloat32Array = [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0, 3.0, -3.0]
const RING_SCAN_STEP: float = 0.5
## Skill reaction (s) for the spacing of two walls of the same skill; walking pace (m/s) of a fast
## player for that spacing.
const NEED_REACTION: float = 0.45
const NEED_SPEED: float = 5.5
## Pattern draws tried per row before the section is called full.
const DRAW_TRIES: int = 8
const EPS: float = 0.0001

## Geometry (m): free road before section 1, section and breather lengths, section count, length.
var lead_in: float = 8.0
var section_len: float = 38.4
var breather_len: float = 8.0
var count: int = 1
var length: float = 0.0
## Elements, sorted by p0 (their index is their id): type, progress span [p0, p1], across span
## [c0, c1], section, skill ("" none), pattern sequence, row, lanes (mask), pattern id.
var e_type: PackedStringArray = PackedStringArray()
var e_p0: PackedFloat64Array = PackedFloat64Array()
var e_p1: PackedFloat64Array = PackedFloat64Array()
var e_c0: PackedFloat64Array = PackedFloat64Array()
var e_c1: PackedFloat64Array = PackedFloat64Array()
var e_section: PackedInt32Array = PackedInt32Array()
var e_needs: PackedStringArray = PackedStringArray()
var e_seq: PackedInt32Array = PackedInt32Array()
var e_row: PackedInt32Array = PackedInt32Array()
var e_lanes: PackedInt32Array = PackedInt32Array()
var e_pattern: PackedStringArray = PackedStringArray()
## Deepest element (m along): the activation window looks this far back for spans reaching in.
var max_depth: float = 0.0
## Rings sorted by progress: progress, across, height of the center.
var r_p: PackedFloat64Array = PackedFloat64Array()
var r_c: PackedFloat64Array = PackedFloat64Array()
var r_y: PackedFloat64Array = PackedFloat64Array()
## Type debuting in each section (index = section; "" = none).
var debuts: PackedStringArray = PackedStringArray()
## Skill walls (progress span), sorted.
var w_p0: PackedFloat64Array = PackedFloat64Array()
var w_p1: PackedFloat64Array = PackedFloat64Array()

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _lanes: int = 5
var _lane_w: float = 4.5
var _half: float = 11.25
var _dims: Dictionary = {}
var _ramp_gap: float = 0.1
var _ramp_len: float = 2.0
var _body: float = 0.4
var _ring_h: Vector2 = Vector2(2.8, 3.4)
## Building state: elements as Dictionaries (sorted into the arrays at the end), placement fronts.
var _items: Array[Dictionary] = []
var _rings: Array[Vector3] = []
var _lane_far: PackedFloat64Array = PackedFloat64Array()
var _block_far: float = -INF
var _last_row_p: float = -INF
var _seq: int = -1
var _seen: Dictionary = {}
var _need_last: Dictionary = {}
var _need_gap: Dictionary = {}


## Section `n` threats span [start, end] in progress.
func section_range(n: int) -> Vector2:
	var a: float = lead_in + float(n - 1) * (section_len + breather_len)
	return Vector2(a, a + section_len)


## Wave at progress `p` (x) and whether it is the breather before it (y = 1): the lead-in is the
## breather before section 1; past the last section, its breather.
func wave_at(p: float) -> Vector2i:
	if p < lead_in:
		return Vector2i(1, 1)
	var cycle: float = section_len + breather_len
	var k: int = floori((p - lead_in) / cycle) + 1
	if k > count:
		return Vector2i(count + 1, 1)
	if p - section_range(k).x < section_len:
		return Vector2i(k, 0)
	return Vector2i(k + 1, 1)


## Builds the track. `patterns`: the elo's usable patterns as ReflexoTerrain._load_patterns makes
## them; `elo_types`: the elo's types in debut order; `dims`: type -> Vector2(width, depth);
## `kit`: cooldowns of the skills (null = defaults).
func build(pista: PistaReflexo, levas: LevasReflexo, params: TerrenoReflexoParams, table: TerrenoReflexoTable,
		patterns: Array[Dictionary], dims: Dictionary, lanes: int, lane_w: float, duration: float,
		seed_value: int, kit: KitParams) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_lanes = lanes
	_lane_w = lane_w
	_half = float(lanes) * lane_w * 0.5
	_dims = dims
	_ramp_gap = table.ramp_follow_max
	_ramp_len = table.ramp_length
	_body = Player.BODY_RADIUS
	_ring_h = Vector2(table.ring_height_min, table.ring_height_max)
	lead_in = pista.lead_in
	section_len = levas.wave_seconds * pista.pace
	breather_len = levas.breather_seconds * pista.pace
	count = maxi(ceili((duration * pista.pace - lead_in) / (section_len + breather_len) - EPS), 1)
	length = maxf(duration * pista.pace, section_range(count).y)
	_need_gap = {
		NEED_JUMP: (kit.space_jump_cooldown if kit != null else 1.0) + NEED_REACTION,
		NEED_HOOK: (kit.r_hook_cooldown if kit != null else 6.0) + NEED_REACTION,
		NEED_DASH: (kit.e_dash_cooldown if kit != null else 4.0) + NEED_REACTION,
	}
	for k: String in NEEDS:
		_need_last[k] = -INF
	_lane_far.resize(lanes)
	_lane_far.fill(-INF)
	var n_types: int = 0
	var order: PackedStringArray = PackedStringArray()
	for t: String in params.types:
		if t != TYPE_RAMP:
			n_types += 1
			if t != TYPE_BARRIER and t != TYPE_HOLE:
				order.append(t)
	n_types = maxi(n_types, 1)
	debuts.resize(count + 1)
	debuts.fill("")
	var debut_i: int = 0
	var last_level: int = levas.last_level()
	for n: int in range(1, count + 1):
		var lv: int = mini(n - 1, last_level)
		var cap: int = mini(mini(int(levas.step_value(lv, LevasReflexo.KEY_MAX_BLOCKED)), params.max_blocked_lanes),
			lanes - maxi(pista.min_free_lanes, 1))
		var mix: int = maxi(mini(int(levas.step_value(lv, LevasReflexo.KEY_MIX)), n_types), 2)
		var skills: int = int(levas.step_value(lv, LevasReflexo.KEY_SKILLS))
		var theme: Dictionary = {TYPE_BARRIER: true, TYPE_HOLE: true}
		var debut: String = ""
		if n == 1:
			_seen[TYPE_BARRIER] = true
			_seen[TYPE_HOLE] = true
		elif theme.size() < mix and debuts[n - 1] == "":
			while debut_i < order.size() and debut == "":
				var t: String = order[debut_i]
				debut_i += 1
				if not _seen.has(t) and not _intro_of(patterns, t).is_empty():
					debut = t
		if debut != "":
			theme[debut] = true
		debuts[n] = debut
		var cands: Array[String] = []
		for t: String in params.types:
			if t != TYPE_RAMP and _seen.has(t) and not theme.has(t):
				cands.append(t)
		while theme.size() < mix and not cands.is_empty():
			var i: int = _rng.randi_range(0, cands.size() - 1)
			theme[cands[i]] = true
			cands.remove_at(i)
		_build_section(n, cap, skills, theme, debut, patterns, pista, PistaReflexo.at_f(pista.row_gap, n))
	_place_rings(table, pista)
	_commit()


func _intro_of(patterns: Array[Dictionary], t: String) -> Dictionary:
	for p: Dictionary in patterns:
		if str(p["intro"]) == t and int(p["need_index"]) < 0:
			return p
	return {}


## Section `n`: the debut first (alone), the skill walls after NEEDS_AT of it, normal patterns of
## the theme around them until it is full (the rows with the missing barriers/holes first).
func _build_section(n: int, cap: int, skills: int, theme: Dictionary, debut: String, patterns: Array[Dictionary],
		pista: PistaReflexo, gap: float) -> void:
	var r: Vector2 = section_range(n)
	var min_b: int = PistaReflexo.at_i(pista.min_barriers, n)
	var min_h: int = PistaReflexo.at_i(pista.min_holes, n)
	var nb: Array[int] = [0, 0]
	var walls_left: int = skills
	var walls_done: Array[String] = []
	gap = maxf(gap, 2.0 * BLOCK_CLEAR)
	if debut != "":
		var intro: Dictionary = _intro_of(patterns, debut)
		if _place_pattern(intro, n, r, gap, "", nb):
			_seen[debut] = true
	var normals: Array[Dictionary] = []
	for p: Dictionary in patterns:
		if int(p["need_index"]) >= 0 or int(p["blocked"]) > cap:
			continue
		if str(p["intro"]) != "" and not _seen.has(str(p["intro"])):
			continue
		var ok: bool = true
		for t: String in p["types"] as PackedStringArray:
			if t == TYPE_RAMP:
				continue
			if not theme.has(t) or not _seen.has(t):
				ok = false
		if ok:
			normals.append(p)
	var full: bool = false
	while not full:
		var front: float = maxf(_last_row_p + gap, r.x)
		## The next skill wall: due at NEEDS_AT of the section (the next ones NEEDS_STEP later);
		## the patterns before it end WALL_BEFORE short of it.
		var wall_at: float = r.x + (NEEDS_AT + NEEDS_STEP * float(walls_done.size())) * section_len
		if walls_left > 0 and front >= wall_at - WALL_BEFORE:
			_place_next_wall(patterns, walls_done, n, r, gap, nb)
			walls_left -= 1
			continue
		var end: float = wall_at - WALL_BEFORE if walls_left > 0 else r.y
		## Missing barriers/holes first: the patterns that bring most of what is missing.
		var pick: Array[Dictionary] = []
		var need_b: int = maxi(min_b - nb[0], 0)
		var need_h: int = maxi(min_h - nb[1], 0)
		var best: int = 0
		if need_b + need_h > 0:
			for p: Dictionary in normals:
				var cnt: Vector2i = _blocker_count(p)
				best = maxi(best, mini(cnt.x, need_b) + mini(cnt.y, need_h))
			for p: Dictionary in normals:
				var cnt2: Vector2i = _blocker_count(p)
				if best > 0 and mini(cnt2.x, need_b) + mini(cnt2.y, need_h) == best:
					pick.append(p)
		if pick.is_empty():
			pick = normals
		if pick.is_empty():
			break
		var lim: Vector2 = Vector2(r.x, end)
		var placed: bool = false
		for t: int in DRAW_TRIES:
			if _place_pattern(pick[_rng.randi_range(0, pick.size() - 1)], n, lim, gap, "", nb):
				placed = true
				break
		if not placed:
			## The drawn ones do not fit what is left: any that does (the wanted ones first).
			for list: Array in [pick, normals]:
				for p: Dictionary in list:
					if not placed and _place_pattern(p, n, lim, gap, "", nb):
						placed = true
		if not placed and walls_left > 0:
			_place_next_wall(patterns, walls_done, n, r, gap, nb)
			walls_left -= 1
			continue
		full = not placed
	if skills > 0 and walls_done.is_empty():
		push_warning("reflexo track: section %d without its skill wall" % n)
	if nb[0] < min_b or nb[1] < min_h:
		push_warning("reflexo track: section %d short of blockers (%d/%d barriers, %d/%d holes)" % [n, nb[0], min_b, nb[1], min_h])


func _place_next_wall(patterns: Array[Dictionary], done: Array[String], n: int, r: Vector2, gap: float,
		nb: Array[int]) -> void:
	var kind: String = _pick_need(maxf(_last_row_p + gap, r.x), done)
	var wall: Dictionary = _wall_pattern(patterns, kind)
	if not wall.is_empty() and _place_wall(wall, kind, n, r, gap, nb):
		done.append(kind)


## Barriers (x) and holes (y) a pattern brings.
static func _blocker_count(p: Dictionary) -> Vector2i:
	var out: Vector2i = Vector2i.ZERO
	for row: Dictionary in p["rows"] as Array:
		for t: Variant in row["types"] as Array:
			if str(t) == TYPE_BARRIER:
				out.x += 1
			elif str(t) == TYPE_HOLE:
				out.y += 1
	return out


## Skill of the next wall: one not used in this section, ready again (recharge + reaction at a
## fast walk since its last wall), the longest unused first.
func _pick_need(at: float, done: Array[String]) -> String:
	var best: String = ""
	var best_last: float = INF
	var start: int = _rng.randi_range(0, NEEDS.size() - 1)
	for i: int in NEEDS.size():
		var k: String = NEEDS[(start + i) % NEEDS.size()]
		if done.has(k):
			continue
		var last: float = float(_need_last[k])
		if last == -INF or at - last >= float(_need_gap[k]) * NEED_SPEED:
			return k
		if last < best_last:
			best_last = last
			best = k
	return best if best != "" else NEEDS[start]


func _wall_pattern(patterns: Array[Dictionary], kind: String) -> Dictionary:
	var i: int = NEEDS.find(kind)
	for p: Dictionary in patterns:
		if int(p["need_index"]) == i:
			return p
	return {}


func _place_wall(wall: Dictionary, kind: String, n: int, r: Vector2, gap: float, nb: Array[int]) -> bool:
	var save_block: float = _block_far
	var save_lanes: PackedFloat64Array = _lane_far.duplicate()
	_block_far += WALL_BEFORE - BLOCK_CLEAR
	if not _place_pattern(wall, n, r, gap, kind, nb):
		_block_far = save_block
		_lane_far = save_lanes
		return false
	var far: float = _block_far
	_need_last[kind] = far
	if kind == NEED_HOOK:
		for lane: int in NEED_RING_LANES:
			if lane < _lanes:
				_rings.append(Vector3(far + NEED_RING_GAP, _lane_center(lane), _rng.randf_range(_ring_h.x, _ring_h.y)))
	var after: float = WALL_AFTER_HOOK if kind == NEED_HOOK else WALL_AFTER
	_block_far = far + after - BLOCK_CLEAR
	for i: int in _lanes:
		_lane_far[i] = maxf(_lane_far[i], far + after - LANE_CLEAR)
	_last_row_p = maxf(_last_row_p, far + after - gap)
	return true


## Places pattern `p` as early as the rules allow in section `n` (range `r`): rows `row` x gap
## apart (or more), each chunk past what is already on its lanes, blocker rows BLOCK_CLEAR past the
## last blocker, a ramp right in front of its blocker; false (nothing placed) when it does not fit.
func _place_pattern(p: Dictionary, n: int, r: Vector2, gap: float, needs: String, nb: Array[int]) -> bool:
	var rows: Array = p["rows"] as Array
	if rows.is_empty():
		return false
	var lane_far: PackedFloat64Array = _lane_far.duplicate()
	var block_far: float = _block_far
	var placed: Array[Dictionary] = []
	var prev_p: float = -INF
	var prev_row: int = 0
	var last_p: float = -INF
	for ri: int in rows.size():
		var row: Dictionary = rows[ri]
		var types: Array = row["types"]
		var masks: PackedInt32Array = row["lanes"]
		var rn: int = int(row["row"])
		var at: float = maxf(_last_row_p + gap, r.x) if ri == 0 else prev_p + float(rn - prev_row) * gap
		var depth: float = 0.0
		var blocks: bool = false
		for k: int in types.size():
			var t: String = str(types[k])
			if t == TYPE_RAMP:
				at = maxf(at, r.x + _ramp_gap + _ramp_len)
				continue
			depth = maxf(depth, (_dims[t] as Vector2).y)
			if t == TYPE_HOLE or t == TYPE_BARRIER:
				blocks = true
		if blocks:
			at = maxf(at, block_far + BLOCK_CLEAR)
		for k: int in types.size():
			var t2: String = str(types[k])
			var back: float = _ramp_gap + _ramp_len if t2 == TYPE_RAMP else 0.0
			for i: int in _lanes:
				if masks[k] & (1 << i):
					at = maxf(at, lane_far[i] + LANE_CLEAR + back)
		for k: int in types.size():
			var t3: String = str(types[k])
			var p0: float = at
			var p1: float = at + depth
			if t3 == TYPE_RAMP:
				p0 = at - _ramp_gap - _ramp_len
				p1 = at - _ramp_gap
			else:
				p1 = at + (_dims[t3] as Vector2).y
			if p0 < r.x - EPS or p1 > r.y + EPS:
				return false
			var span: Vector2 = _lanes_span(masks[k])
			placed.append({"type": t3, "p0": p0, "p1": p1, "c0": span.x, "c1": span.y, "section": n, "needs": needs,
				"row": rn, "lanes": masks[k], "pattern": str(p["id"])})
			for i: int in _lanes:
				if masks[k] & (1 << i):
					lane_far[i] = maxf(lane_far[i], p1)
			if t3 == TYPE_HOLE or t3 == TYPE_BARRIER:
				block_far = maxf(block_far, p1)
		prev_p = at
		prev_row = rn
		last_p = at
	_seq += 1
	for d: Dictionary in placed:
		d["seq"] = _seq
		_items.append(d)
		if str(d["type"]) == TYPE_BARRIER:
			nb[0] += 1
		elif str(d["type"]) == TYPE_HOLE:
			nb[1] += 1
		max_depth = maxf(max_depth, float(d["p1"]) - float(d["p0"]))
	_lane_far = lane_far
	_block_far = block_far
	_last_row_p = last_p
	return true


func _lane_center(i: int) -> float:
	return -_half + (float(i) + 0.5) * _lane_w


## Across span [c0, c1] of a contiguous lane mask.
func _lanes_span(mask: int) -> Vector2:
	var lo: int = 0
	while lo < _lanes and not (mask & (1 << lo)):
		lo += 1
	var hi: int = _lanes - 1
	while hi > lo and not (mask & (1 << hi)):
		hi -= 1
	return Vector2(-_half + float(lo) * _lane_w, -_half + float(hi + 1) * _lane_w)


## Rings over free ground: every ring_interval_max x pace (x RING_GAP_MIN..MAX) m inside the
## sections, at least one per section.
func _place_rings(table: TerrenoReflexoTable, pista: PistaReflexo) -> void:
	var step: float = table.ring_interval_max * pista.pace
	for n: int in range(1, count + 1):
		var r: Vector2 = section_range(n)
		var got: int = 0
		var p: float = r.x + _rng.randf_range(RING_FIRST_MIN, RING_FIRST_MAX) * step
		while p < r.y:
			if _try_ring(p, r):
				got += 1
			p += _rng.randf_range(RING_GAP_MIN, RING_GAP_MAX) * step
		if got == 0:
			var q: float = r.x + _body + RING_CLEAR
			while q < r.y and got == 0:
				if _try_ring(q, r):
					got += 1
				q += RING_SCAN_STEP
		for v: Vector3 in _rings:
			if v.x >= r.x and v.x <= r.y:
				got += 1
		if got == 0:
			push_warning("reflexo track: section %d without a ring" % n)


func _try_ring(p: float, r: Vector2) -> bool:
	var start: int = _rng.randi_range(0, _lanes - 1)
	for dp: float in RING_SHIFTS:
		var q: float = p + dp
		if q < r.x or q > r.y:
			continue
		for k: int in _lanes:
			var c: float = _lane_center((start + k) % _lanes)
			if _ring_free(q, c):
				_rings.append(Vector3(q, c, _rng.randf_range(_ring_h.x, _ring_h.y)))
				return true
	return false


func _ring_free(p: float, c: float) -> bool:
	var clear: float = _body + RING_CLEAR
	var g: Vector2 = Vector2(p, c)
	for d: Dictionary in _items:
		var rect: Rect2 = Rect2(float(d["p0"]), float(d["c0"]), float(d["p1"]) - float(d["p0"]), float(d["c1"]) - float(d["c0"]))
		var dx: float = maxf(maxf(rect.position.x - g.x, 0.0), g.x - rect.end.x)
		var dy: float = maxf(maxf(rect.position.y - g.y, 0.0), g.y - rect.end.y)
		if Vector2(dx, dy).length() < clear:
			return false
	for v: Vector3 in _rings:
		if Vector2(v.x - p, v.y - c).length() < RING_SPACING:
			return false
	return true


## Sorts the elements and rings by progress into the packed arrays.
func _commit() -> void:
	_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if absf(float(a["p0"]) - float(b["p0"])) > EPS:
			return float(a["p0"]) < float(b["p0"])
		return float(a["c0"]) < float(b["c0"]))
	var n: int = _items.size()
	e_type.resize(n)
	e_p0.resize(n)
	e_p1.resize(n)
	e_c0.resize(n)
	e_c1.resize(n)
	e_section.resize(n)
	e_needs.resize(n)
	e_seq.resize(n)
	e_row.resize(n)
	e_lanes.resize(n)
	e_pattern.resize(n)
	for i: int in n:
		var d: Dictionary = _items[i]
		if str(d["needs"]) != "":
			w_p0.append(float(d["p0"]))
			w_p1.append(float(d["p1"]))
		e_type[i] = str(d["type"])
		e_p0[i] = float(d["p0"])
		e_p1[i] = float(d["p1"])
		e_c0[i] = float(d["c0"])
		e_c1[i] = float(d["c1"])
		e_section[i] = int(d["section"])
		e_needs[i] = str(d["needs"])
		e_seq[i] = int(d["seq"])
		e_row[i] = int(d["row"])
		e_lanes[i] = int(d["lanes"])
		e_pattern[i] = str(d["pattern"])
	_items.clear()
	_rings.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	r_p.resize(_rings.size())
	r_c.resize(_rings.size())
	r_y.resize(_rings.size())
	for i: int in _rings.size():
		r_p[i] = _rings[i].x
		r_c[i] = _rings[i].y
		r_y[i] = _rings[i].z
	_rings.clear()


func size() -> int:
	return e_type.size()


## First element index with p0 >= `p` (binary search).
func lower(p: float) -> int:
	var lo: int = 0
	var hi: int = e_p0.size()
	while lo < hi:
		var mid: int = (lo + hi) >> 1
		if e_p0[mid] < p:
			lo = mid + 1
		else:
			hi = mid
	return lo


## A skill wall starts within `ahead` m in front of progress `p` or ended within `behind` m of it.
func near_wall(p: float, ahead: float, behind: float) -> bool:
	for i: int in w_p0.size():
		if w_p0[i] > p + ahead:
			return false
		if w_p1[i] >= p - behind:
			return true
	return false


func ring_lower(p: float) -> int:
	var lo: int = 0
	var hi: int = r_p.size()
	while lo < hi:
		var mid: int = (lo + hi) >> 1
		if r_p[mid] < p:
			lo = mid + 1
		else:
			hi = mid
	return lo


## Some hole or barrier (and with `ramps` a ramp) covers the point (progress `p`, across `c`),
## grown by `pad` (round corners).
func blocked_at(p: float, c: float, pad: float, ramps: bool = false) -> bool:
	var i: int = lower(p - max_depth - pad - EPS)
	while i < e_p0.size() and e_p0[i] <= p + pad:
		var t: String = e_type[i]
		if (t == TYPE_HOLE or t == TYPE_BARRIER or (ramps and t == TYPE_RAMP)) and p >= e_p0[i] - pad and p <= e_p1[i] + pad \
				and c >= e_c0[i] - pad and c <= e_c1[i] + pad:
			if pad <= 0.0:
				return true
			var dx: float = maxf(maxf(e_p0[i] - p, 0.0), p - e_p1[i])
			var dy: float = maxf(maxf(e_c0[i] - c, 0.0), c - e_c1[i])
			if dx * dx + dy * dy < pad * pad:
				return true
		i += 1
	return false
