class_name SemanticMapGenerator
extends RefCounted
## D-107: builds a map from semantic modules with a seed. Same seed, same map; a new seed,
## a new composition inside the same rules. Two steps, data only (no nodes):
## 1. The terrain-type field (TerrainField): organic shapes from noise and curves, never the
##    layout cells. Inside the map: ruin slabs (laje) with grass patches, worn trails along
##    the lanes and moss halos (clareira) around the islands. Outside the walls: grass with a
##    winding river (agua) and its stony banks (rocha), a trail ringing the walls, clearings
##    and ruin patches. Water and rock never reach a walkable point.
## 2. The items: each PlacementRule drops its assets on its terrain type with Poisson-like
##    spacing, inside the density, scale and yaw ranges, near its affinity and away from what
##    it avoids. Prohibitions: nothing on a walkable point (the footprint stays off the floor
##    cells of the map, so nothing blocks a route or the sight), tall trees away from the
##    routes, nothing tall on the camera side (+X/+Z) of the walkable ground, nothing on the
##    walls. Every inner island gets plants (the rules that grow near the routes).
## The layout analysis is cached per layout; a call costs the field plus the placement
## (budget rules.max_generation_ms in the headless run). Contract: tests/CONTRATO_mapa_semantico.md.

const CLASS_OPEN: int = 0
const CLASS_GROUND: int = 1
const CLASS_ISLAND: int = 2
const CLASS_BLOCK: int = 3
## Keep this far (m) inside the non-floor cells: a walkable point keeps TerrainMap.MARGIN.
const FOOT_SLACK: float = 0.35
## Tall trees (top above TALL_TREE_TOP m) keep their footprint TALL_TREE_GAP m from the routes.
const TALL_TREE_TOP: float = 2.5
const TALL_TREE_GAP: float = 2.0
const TAG_TREE: String = "arvore"
## Camera of the Kiting (pitch, yaw in degrees), the sight line starts this high above the
## ground and reaches this far (m): nothing in the decoration may cut it.
const CAMERA_PITCH: float = -55.0
const CAMERA_YAW: float = 45.0
const SIGHT_HEIGHT: float = 1.0
const SIGHT_LENGTH: float = 8.0
## Weight floor spread over the allowed types (no sample is a pure one-hot vector).
const WEIGHT_FLOOR: float = 0.02
## Logit of the absent types and scale of the shape scores.
const LOGIT_BASE: float = 0.6
const LOGIT_GAIN: float = 2.0
const LOGIT_ABSENT: float = -3.0
## Tries per wanted item and per island.
const TRIES_PER_ITEM: int = 3
const TRIES_PER_ISLAND: int = 8
## Rules tried to fill on each island (a low tree, plants...).
const ISLAND_RULES: int = 2
## Angular resolution of the 1D noise tables of the ring curves.
const ANGLE_BINS: int = 720
## Items of other rules: centers at least this fraction of the summed core radii apart.
const CORE_FRACTION: float = 0.35
const CORE_HASH: float = 2.0
## Candidates of a rule drawn to the river start this far (m) inside its affinity distance.
const WATER_SLACK: float = 0.75
## Grid (m) of the distance to a terrain type (affinities and avoids).
const TYPE_GRID: float = 1.0
## Cells searched around a sample for the nearest floor cell of the map.
const OPEN_REACH: int = 2
## Positions and angles are rounded (stable data).
const SNAP: float = 0.001

const T_LAJE: String = "laje"
const T_GRAMA: String = "grama"
const T_TRILHA: String = "trilha"
const T_AGUA: String = "agua"
const T_ROCHA: String = "rocha"
const T_CLAREIRA: String = "clareira"

## Seed-independent analysis of a layout (cached per layout and rules).
class Ctx:
	extends RefCounted
	## Held so load() keeps returning the same cached library and rules (no reparse, D-002).
	var library: TerrainLibrary
	var rules: SemanticMapRules
	var map: TerrainMap
	var cs: float = 2.0
	var bounds: Rect2 = Rect2()
	var rect: Rect2 = Rect2()
	## Layout cell grid over the field: origin cell, size, class, floor height, island top.
	var ci0: int = 0
	var cj0: int = 0
	var cni: int = 0
	var cnj: int = 0
	var cls: PackedByteArray = PackedByteArray()
	var low: PackedFloat32Array = PackedFloat32Array()
	var sit: PackedFloat32Array = PackedFloat32Array()
	var islands: Array = []
	## Field samples: grid size, spacing, cell class, ring distance, angle, square distance past
	## the map edge, distance to the islands and to the floor cells.
	var nx: int = 0
	var nz: int = 0
	var step: float = 1.0
	var node_cls: PackedByteArray = PackedByteArray()
	var ring: PackedFloat32Array = PackedFloat32Array()
	var angle: PackedFloat32Array = PackedFloat32Array()
	var out_d: PackedFloat32Array = PackedFloat32Array()
	var isl_d: PackedFloat32Array = PackedFloat32Array()
	var open_d: PackedFloat32Array = PackedFloat32Array()


static var _contexts: Dictionary = {}
static var _assets: Dictionary = {}
static var _offsets: Dictionary = {}
static var _tops: Dictionary = {}
## [direction on the ground, rise per meter, horizontal reach] of the camera sight line.
static var _sight: Array = []


## {"seed", "field": TerrainField, "items": [{m, x, z, y, rot, scale, t, rule}], "shadows"}.
static func generate(layout: Dictionary, library: TerrainLibrary, rules: SemanticMapRules, seed: int) -> Dictionary:
	var ctx: Ctx = _context(layout, library, rules)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var field: TerrainField = _build_field(ctx, rules, rng)
	var items: Array[Dictionary] = _place_all(ctx, field, rules, library, rng)
	var shadows: Array = []
	for a: AssetModule in rules.assets:
		if a != null and a.cast_shadow:
			shadows.append(a.id)
	return {"seed": seed, "field": field, "items": items, "shadows": shadows}


## D-115: the open world of a seed (WorldGenerator): {seed, start, map: TerrainMap, field:
## TerrainField, items, blockers, obstacles, crossings, shadows}. Cached per rules and seed.
static func generate_world(rules: SemanticMapRules, library: TerrainLibrary, seed: int) -> Dictionary:
	return WorldGenerator.generate(rules, library, seed)


## D-117: final ground color (albedo before the light, sRGB) at (x, z) of a generate_world world:
## the type color worked by height, slope (exposed rock), wetness and noise, as the ground
## shader paints it.
static func ground_color(world: Dictionary, x: float, z: float) -> Color:
	return BlendedGround.ground_color(world, x, z)


## D-123: blend weights {type id: weight} (sum 1) of the ground shader at (x, z), sharpening
## (edge_sharpness) included.
static func blend_weights(world: Dictionary, x: float, z: float) -> Dictionary:
	return BlendedGround.blend_weights(world, x, z)


# === layout analysis (cached) ===================================================================

## Seed-independent data of a layout: cell classes, island tops, islands, field samples.
static func _context(layout: Dictionary, library: TerrainLibrary, rules: SemanticMapRules) -> Ctx:
	var key: String = "%s|%d|%.3f|%.3f" % [str(layout.get("id", "")), rules.get_instance_id(), rules.outer_margin, rules.field_step]
	if _contexts.has(key):
		return _contexts[key]
	var map: TerrainMap = TerrainMap.for_layout(layout, library)
	var cs: float = library.cell_size
	var bounds: Rect2 = map.bounds
	var rect: Rect2 = bounds.grow(rules.outer_margin)
	var ci0: int = floori(rect.position.x / cs) - 1
	var cj0: int = floori(rect.position.y / cs) - 1
	var cni: int = ceili(rect.end.x / cs) + 1 - ci0
	var cnj: int = ceili(rect.end.y / cs) + 1 - cj0
	var cls: PackedByteArray = PackedByteArray()
	cls.resize(cni * cnj)
	cls.fill(CLASS_GROUND)
	var low: PackedFloat32Array = PackedFloat32Array()
	low.resize(cni * cnj)
	low.fill(0.0)
	var sit: PackedFloat32Array = PackedFloat32Array()
	sit.resize(cni * cnj)
	sit.fill(0.0)
	var cells: Variant = layout.get(TerrainBuilder.FIELD_CELLS, [])
	if cells is Array:
		for v: Variant in cells:
			if not (v is Dictionary):
				continue
			var c: Dictionary = v
			var m: TerrainModule = library.get_module(str(c.get(TerrainBuilder.FIELD_MODULE, "")))
			if m == null:
				continue
			var y: float = float(c.get(TerrainBuilder.FIELD_Y, 0.0))
			var top: float = _stone_top(m)
			for di: int in m.footprint.x:
				for dj: int in m.footprint.y:
					var i: int = int(c.get(TerrainBuilder.FIELD_X, 0)) + di
					var j: int = int(c.get(TerrainBuilder.FIELD_Z, 0)) + dj
					var gi: int = i - ci0
					var gj: int = j - cj0
					if gi < 0 or gj < 0 or gi >= cni or gj >= cnj:
						continue
					var k: int = gj * cni + gi
					var center: Vector2 = Vector2((float(i) + 0.5) * cs, (float(j) + 0.5) * cs)
					var inside: bool = bounds.has_point(center)
					if m.walkable:
						cls[k] = CLASS_OPEN if inside else CLASS_GROUND
						low[k] = y
					else:
						cls[k] = CLASS_ISLAND if inside else CLASS_BLOCK
						sit[k] = y + top
	var ctx: Ctx = Ctx.new()
	ctx.library = library
	ctx.rules = rules
	ctx.map = map
	ctx.cs = cs
	ctx.bounds = bounds
	ctx.rect = rect
	ctx.ci0 = ci0
	ctx.cj0 = cj0
	ctx.cni = cni
	ctx.cnj = cnj
	ctx.cls = cls
	ctx.low = low
	ctx.sit = sit
	ctx.islands = _islands(ctx)
	_sample_grid(ctx, rules)
	_contexts[key] = ctx
	return ctx


## Top (m) of the stone of a blocking module (its emissive crystals and flowers left out).
static func _stone_top(m: TerrainModule) -> float:
	if m.walkable or m.scene == null:
		return 0.0
	if _tops.has(m.id):
		return _tops[m.id]
	var mesh: ArrayMesh = TerrainBuilder.bake(m.scene)["mesh"] as ArrayMesh
	var top: float = 0.0
	for s: int in mesh.get_surface_count():
		var mat: BaseMaterial3D = mesh.surface_get_material(s) as BaseMaterial3D
		if mat != null and mat.emission_enabled:
			continue
		var arr: Array = mesh.surface_get_arrays(s)
		for p: Vector3 in arr[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			top = maxf(top, p.y)
	_tops[m.id] = top
	return top


## Inner islands: 4-connected blocking cells inside the map, as arrays of cell rects.
static func _islands(ctx: Ctx) -> Array:
	var cls: PackedByteArray = ctx.cls
	var cni: int = ctx.cni
	var cnj: int = ctx.cnj
	var cs: float = ctx.cs
	var seen: Dictionary = {}
	var out: Array = []
	for k: int in cls.size():
		if cls[k] != CLASS_ISLAND or seen.has(k):
			continue
		var comp: Array[Rect2] = []
		var stack: Array[int] = [k]
		seen[k] = true
		while not stack.is_empty():
			var q: int = stack.pop_back()
			var gi: int = q % cni
			var gj: int = q / cni
			comp.append(Rect2(float(gi + ctx.ci0) * cs, float(gj + ctx.cj0) * cs, cs, cs))
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ni: int = gi + d.x
				var nj: int = gj + d.y
				if ni < 0 or nj < 0 or ni >= cni or nj >= cnj:
					continue
				var n: int = nj * cni + ni
				if cls[n] == CLASS_ISLAND and not seen.has(n):
					seen[n] = true
					stack.append(n)
		out.append(comp)
	return out


## Per field sample: cell class, ring distance past the map edge (superellipse), angle,
## square distance past the edge (inside/outside blend) and distance to the islands.
static func _sample_grid(ctx: Ctx, rules: SemanticMapRules) -> void:
	var rect: Rect2 = ctx.rect
	var bounds: Rect2 = ctx.bounds
	var step: float = rules.field_step
	var nx: int = maxi(1, ceili(rect.size.x / step))
	var nz: int = maxi(1, ceili(rect.size.y / step))
	var n: int = nx * nz
	var node_cls: PackedByteArray = PackedByteArray()
	node_cls.resize(n)
	var ring: PackedFloat32Array = PackedFloat32Array()
	ring.resize(n)
	var angle: PackedFloat32Array = PackedFloat32Array()
	angle.resize(n)
	var out_d: PackedFloat32Array = PackedFloat32Array()
	out_d.resize(n)
	var isl_d: PackedFloat32Array = PackedFloat32Array()
	isl_d.resize(n)
	var open_d: PackedFloat32Array = PackedFloat32Array()
	open_d.resize(n)
	var c: Vector2 = bounds.get_center()
	var half: float = maxf(bounds.size.x, bounds.size.y) * 0.5
	var hx: float = bounds.size.x * 0.5
	var hz: float = bounds.size.y * 0.5
	var p: float = rules.ring_exponent
	var island_rects: Array[Rect2] = []
	for comp: Array in ctx.islands:
		for r: Rect2 in comp:
			island_rects.append(r)
	for j: int in nz:
		for i: int in nx:
			var k: int = j * nx + i
			var x: float = rect.position.x + (float(i) + 0.5) * step
			var z: float = rect.position.y + (float(j) + 0.5) * step
			node_cls[k] = _cell_class(ctx, x, z)
			var dx: float = absf(x - c.x)
			var dz: float = absf(z - c.y)
			ring[k] = pow(pow(dx, p) + pow(dz, p), 1.0 / p) - half
			angle[k] = atan2(z - c.y, x - c.x)
			out_d[k] = maxf(dx - hx, dz - hz)
			var di: float = INF
			if out_d[k] < 4.0:
				var q: Vector2 = Vector2(x, z)
				for r: Rect2 in island_rects:
					di = minf(di, _rect_dist(r, q))
			isl_d[k] = di
			open_d[k] = _open_dist(ctx, x, z)
	ctx.nx = nx
	ctx.nz = nz
	ctx.step = step
	ctx.node_cls = node_cls
	ctx.ring = ring
	ctx.angle = angle
	ctx.out_d = out_d
	ctx.isl_d = isl_d
	ctx.open_d = open_d


static func _rect_dist(r: Rect2, p: Vector2) -> float:
	var dx: float = maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dz: float = maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)


## Distance (m, up to OPEN_REACH cells) from (x, z) to the nearest floor cell of the map.
static func _open_dist(ctx: Ctx, x: float, z: float) -> float:
	var cs: float = ctx.cs
	var ci: int = floori(x / cs)
	var cj: int = floori(z / cs)
	var best: float = INF
	var p: Vector2 = Vector2(x, z)
	for di: int in range(-OPEN_REACH, OPEN_REACH + 1):
		for dj: int in range(-OPEN_REACH, OPEN_REACH + 1):
			if _cls_at(ctx, ci + di, cj + dj) == CLASS_OPEN:
				best = minf(best, _rect_dist(Rect2(float(ci + di) * cs, float(cj + dj) * cs, cs, cs), p))
	return best


static func _cls_at(ctx: Ctx, ci: int, cj: int) -> int:
	var gi: int = ci - ctx.ci0
	var gj: int = cj - ctx.cj0
	if gi < 0 or gj < 0 or gi >= ctx.cni or gj >= ctx.cnj:
		return CLASS_GROUND
	return ctx.cls[gj * ctx.cni + gi]


static func _cell_class(ctx: Ctx, x: float, z: float) -> int:
	var cs: float = ctx.cs
	return _cls_at(ctx, floori(x / cs), floori(z / cs))


## Height where an item sits at (x, z): the island top on an island, else 0.
static func _sit_height(ctx: Ctx, x: float, z: float) -> float:
	var cs: float = ctx.cs
	var gi: int = floori(x / cs) - ctx.ci0
	var gj: int = floori(z / cs) - ctx.cj0
	if gi < 0 or gj < 0 or gi >= ctx.cni or gj >= ctx.cnj:
		return 0.0
	var k: int = gj * ctx.cni + gi
	return ctx.sit[k] if ctx.cls[k] == CLASS_ISLAND else 0.0


# === terrain-type field =========================================================================

static func _noise(rng: RandomNumberGenerator, freq: float) -> FastNoiseLite:
	var nz: FastNoiseLite = FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.seed = rng.randi()
	nz.frequency = freq
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = 3
	return nz


## Noise image of the field samples, values in [-1, 1].
static func _noise_grid(nz: FastNoiseLite, nx: int, nzs: int, step: float) -> PackedFloat32Array:
	nz.frequency *= step
	var img: Image = nz.get_image(nx, nzs, false, false, false)
	var data: PackedByteArray = img.get_data()
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(nx * nzs)
	var stride: int = data.size() / maxi(nx * nzs, 1)
	for k: int in out.size():
		out[k] = float(data[k * stride]) / 127.5 - 1.0
	return out


## 1D noise table over [0, TAU) (ANGLE_BINS + 1 entries, wraps), values in about [-1, 1].
static func _angle_table(nz: FastNoiseLite, length: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(ANGLE_BINS + 1)
	# Sampled on a circle so the table wraps without a seam.
	var r: float = length / TAU
	for b: int in ANGLE_BINS:
		var a: float = TAU * float(b) / float(ANGLE_BINS)
		out[b] = nz.get_noise_2d(cos(a) * r, sin(a) * r)
	out[ANGLE_BINS] = out[0]
	return out


static func _table_at(t: PackedFloat32Array, a: float) -> float:
	var u: float = fposmod(a, TAU) / TAU * float(ANGLE_BINS)
	var b: int = mini(int(u), ANGLE_BINS - 1)
	return lerpf(t[b], t[b + 1], u - float(b))


## 1D noise table along one axis of the field (one entry per sample).
static func _axis_table(nz: FastNoiseLite, from: float, count: int, step: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for k: int in count:
		out[k] = nz.get_noise_1d(from + (float(k) + 0.5) * step)
	return out


static func _smooth(e0: float, e1: float, x: float) -> float:
	var t: float = clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Blobs (clearings, ruin patches) outside the map: [center, radius] list.
static func _blobs(ctx: Ctx, rules: SemanticMapRules, rng: RandomNumberGenerator, count: int,
		radius: Vector2) -> Array[Vector3]:
	var bounds: Rect2 = ctx.bounds
	var c: Vector2 = bounds.get_center()
	var half: float = maxf(bounds.size.x, bounds.size.y) * 0.5
	var p: float = rules.ring_exponent
	var out: Array[Vector3] = []
	for b: int in count:
		var a: float = rng.randf() * TAU
		var r: float = half + rng.randf_range(rules.patch_ring.x, rules.patch_ring.y)
		var ca: float = cos(a)
		var sa: float = sin(a)
		var norm: float = pow(pow(absf(ca), p) + pow(absf(sa), p), 1.0 / p)
		out.append(Vector3(c.x + ca * r / norm, c.y + sa * r / norm, rng.randf_range(radius.x, radius.y)))
	return out


## `acc` with the soft disc score of `blobs` (edge wobbled by `noise`) added (max).
static func _paint_blobs(ctx: Ctx, blobs: Array[Vector3], noise: PackedFloat32Array,
		acc: PackedFloat32Array) -> PackedFloat32Array:
	var rect: Rect2 = ctx.rect
	var step: float = ctx.step
	var nx: int = ctx.nx
	var nz: int = ctx.nz
	for bl: Vector3 in blobs:
		var reach: float = bl.z + 3.0
		var i0: int = clampi(floori((bl.x - reach - rect.position.x) / step), 0, nx - 1)
		var i1: int = clampi(ceili((bl.x + reach - rect.position.x) / step), 0, nx - 1)
		var j0: int = clampi(floori((bl.y - reach - rect.position.y) / step), 0, nz - 1)
		var j1: int = clampi(ceili((bl.y + reach - rect.position.y) / step), 0, nz - 1)
		for j: int in range(j0, j1 + 1):
			for i: int in range(i0, i1 + 1):
				var k: int = j * nx + i
				var x: float = rect.position.x + (float(i) + 0.5) * step
				var z: float = rect.position.y + (float(j) + 0.5) * step
				var d: float = Vector2(x - bl.x, z - bl.y).length() - bl.z + noise[k] * 1.4
				acc[k] = maxf(acc[k], 1.0 - _smooth(-1.2, 1.2, d))
	return acc


static func _build_field(ctx: Ctx, rules: SemanticMapRules, rng: RandomNumberGenerator) -> TerrainField:
	var ids: PackedStringArray = PackedStringArray()
	var walk_ok: PackedByteArray = PackedByteArray()
	for t: TerrainType in rules.terrain_types:
		ids.append(t.id if t != null else "")
		walk_ok.append(1 if t != null and t.walkable else 0)
	var field: TerrainField = TerrainField.new(ctx.rect, ctx.step, ids)
	var nx: int = ctx.nx
	var nz: int = ctx.nz
	var step: float = ctx.step
	var rect: Rect2 = ctx.rect
	var n: int = nx * nz
	var nt: int = ids.size()
	var patch: PackedFloat32Array = _noise_grid(_noise(rng, rules.patch_frequency), nx, nz, step)
	var detail: PackedFloat32Array = _noise_grid(_noise(rng, rules.detail_frequency), nx, nz, step)
	var warp: FastNoiseLite = _noise(rng, rules.warp_frequency)
	var ring_len: float = 8.0 * (maxf(ctx.bounds.size.x, ctx.bounds.size.y) * 0.5 + rules.river_offset)
	var river_tab: PackedFloat32Array = _angle_table(warp, ring_len)
	warp.seed = rng.randi()
	var width_tab: PackedFloat32Array = _angle_table(warp, ring_len)
	warp.seed = rng.randi()
	var trail_tab: PackedFloat32Array = _angle_table(warp, ring_len)
	warp.seed = rng.randi()
	var lane_x: PackedFloat32Array = _axis_table(warp, rect.position.y, nz, step)  # x of the lane along z
	warp.seed = rng.randi()
	var lane_z: PackedFloat32Array = _axis_table(warp, rect.position.x, nx, step)  # z of the lane along x
	var river_a0: float = rng.randf() * TAU
	var river_span: float = deg_to_rad(rng.randf_range(rules.river_arc.x, rules.river_arc.y))
	var ring_r: float = maxf(ctx.bounds.size.x, ctx.bounds.size.y) * 0.5 + rules.river_offset
	var clear: PackedFloat32Array = PackedFloat32Array()
	clear.resize(n)
	clear.fill(0.0)
	var ruin: PackedFloat32Array = PackedFloat32Array()
	ruin.resize(n)
	ruin.fill(0.0)
	clear = _paint_blobs(ctx, _blobs(ctx, rules, rng, rules.clearing_count, rules.clearing_radius), detail, clear)
	ruin = _paint_blobs(ctx, _blobs(ctx, rules, rng, rules.ruin_count, rules.ruin_radius), patch, ruin)
	var center: Vector2 = ctx.bounds.get_center()
	var cls: PackedByteArray = ctx.node_cls
	var ring: PackedFloat32Array = ctx.ring
	var angle: PackedFloat32Array = ctx.angle
	var out_d: PackedFloat32Array = ctx.out_d
	var isl_d: PackedFloat32Array = ctx.isl_d
	var open_d: PackedFloat32Array = ctx.open_d
	var water_d: PackedFloat32Array = PackedFloat32Array()
	water_d.resize(n)
	water_d.fill(INF)
	# Logit slots by semantic id (-1: the type is not in the data).
	var slot: PackedInt32Array = PackedInt32Array([ids.find(T_LAJE), ids.find(T_GRAMA), ids.find(T_TRILHA),
		ids.find(T_CLAREIRA), ids.find(T_ROCHA), ids.find(T_AGUA)])
	var tau_inv: float = 1.0 / maxf(rules.blend_softness, 0.01)
	var w: PackedFloat32Array = field.weights
	var best: PackedByteArray = field.best
	var lg: PackedFloat32Array = PackedFloat32Array()
	lg.resize(6)
	var ex: PackedFloat32Array = PackedFloat32Array()
	ex.resize(nt)
	var ob0: float = rules.outside_blend.x
	var ob_span: float = maxf(rules.outside_blend.y - rules.outside_blend.x, 0.01)
	var lane_lo: float = rules.lane_half_width - 0.7
	var halo_lo: float = rules.island_halo - 0.9
	var trail_lo: float = rules.trail_half_width - 0.6
	var bank_w: float = rules.bank_width
	var hw0: float = rules.river_half_width.x
	var hw_span: float = rules.river_half_width.y - rules.river_half_width.x
	# The river ends bend out of the field over this much (m of arc) at each end.
	var end_len: float = 14.0
	for k: int in n:
		var i: int = k % nx
		var j: int = k / nx
		var od: float = out_d[k]
		var o: float = clampf((od - ob0) / ob_span, 0.0, 1.0)
		o = o * o * (3.0 - 2.0 * o)
		var np: float = patch[k]
		var nd: float = detail[k]
		var l_laje: float = LOGIT_BASE
		var l_grama: float = LOGIT_BASE
		var l_trilha: float = LOGIT_ABSENT
		var l_clar: float = LOGIT_ABSENT
		var l_rocha: float = LOGIT_ABSENT
		var l_agua: float = LOGIT_ABSENT
		if o < 1.0:
			# Inside the map: slabs, grass patches, worn lanes, moss halos around the islands.
			var x: float = rect.position.x + (float(i) + 0.5) * step
			var z: float = rect.position.y + (float(j) + 0.5) * step
			var dl: float = minf(absf(x - center.x - lane_x[j] * rules.lane_wobble), absf(z - center.y - lane_z[i] * rules.lane_wobble))
			var lane: float = 1.0 - clampf((dl - lane_lo) / 1.4, 0.0, 1.0)
			var cut: float = clampf((np - rules.lane_cut + 0.25) / 0.5, 0.0, 1.0)
			lane *= cut
			var hd: float = isl_d[k] + nd * 0.7
			var halo: float = 1.0 - clampf((hd - halo_lo) / 1.8, 0.0, 1.0)
			var g_in: float = LOGIT_BASE + LOGIT_GAIN * (np - rules.grass_cut)
			var t_in: float = LOGIT_BASE + LOGIT_GAIN * (lane - 0.5)
			var c_in: float = LOGIT_BASE + LOGIT_GAIN * (halo - 0.5)
			l_grama = g_in
			l_trilha = t_in
			l_clar = c_in
		if o > 0.0:
			# Outside: river and its stony banks, the trail ringing the walls, clearings, ruins.
			var a: float = angle[k]
			var q: float = ring[k]
			var river: float = 0.0
			var bank: float = 0.0
			var u: float = fposmod(a - river_a0, TAU)
			if u < river_span:
				var e: float = minf(u, river_span - u) * ring_r
				var bend: float = maxf(end_len - e, 0.0)
				var axis: float = rules.river_offset + _table_at(river_tab, a) * rules.river_wobble + bend * bend * 0.12
				var hw: float = hw0 + hw_span * (_table_at(width_tab, a) * 0.5 + 0.5)
				var dr: float = absf(q - axis) / (1.0 + bend * 0.24)
				river = 1.0 - clampf((dr - hw + 0.7) / 1.4, 0.0, 1.0)
				bank = (1.0 - clampf((dr - hw - bank_w + 0.6) / 1.2, 0.0, 1.0)) * clampf((nd + 0.35) / 0.5, 0.0, 1.0)
				water_d[k] = maxf(dr - hw, 0.0)
			var t_axis: float = rules.trail_offset + _table_at(trail_tab, a) * rules.trail_wobble
			var trail: float = 1.0 - clampf((absf(q - t_axis) - trail_lo) / 1.2, 0.0, 1.0)
			var rocks: float = maxf(bank, clampf((nd - rules.rock_cut + 0.15) / 0.3, 0.0, 1.0))
			l_laje = lerpf(l_laje, LOGIT_BASE + LOGIT_GAIN * (ruin[k] - 0.5), o)
			l_grama = lerpf(l_grama, LOGIT_BASE + 0.3 * np, o)
			l_trilha = lerpf(l_trilha, LOGIT_BASE + 2.2 * (trail - 0.5), o)
			l_clar = lerpf(l_clar, LOGIT_BASE + LOGIT_GAIN * (clear[k] - 0.5), o)
			l_rocha = lerpf(LOGIT_ABSENT, LOGIT_BASE + LOGIT_GAIN * (rocks - 0.5), o)
			l_agua = lerpf(LOGIT_ABSENT, LOGIT_BASE + 3.0 * (river - 0.5), o)
		lg[0] = l_laje
		lg[1] = l_grama
		lg[2] = l_trilha
		lg[3] = l_clar
		lg[4] = l_rocha
		lg[5] = l_agua
		# Softmax over the allowed types (no water/rock by the map floor), plus a small floor.
		var walk_ground: bool = cls[k] == CLASS_OPEN or open_d[k] < step * 0.75
		var top: float = -INF
		for t: int in nt:
			ex[t] = -INF
		for sl: int in slot.size():
			var t: int = slot[sl]
			if t < 0 or (walk_ground and walk_ok[t] == 0):
				continue
			ex[t] = lg[sl]
			top = maxf(top, lg[sl])
		var sum: float = 0.0
		var allowed: int = 0
		for t: int in nt:
			if ex[t] == -INF:
				ex[t] = -1.0
				continue
			ex[t] = exp((ex[t] - top) * tau_inv)
			sum += ex[t]
			allowed += 1
		var base: int = k * nt
		var bt: int = 0
		var bw: float = -1.0
		var fl: float = WEIGHT_FLOOR / float(maxi(allowed, 1))
		for t: int in nt:
			var v: float = 0.0
			if ex[t] >= 0.0:
				v = (1.0 - WEIGHT_FLOOR) * ex[t] / sum + fl
			w[base + t] = v
			if v > bw:
				bw = v
				bt = t
		best[k] = bt
	field.weights = w
	field.best = best
	field.set_meta(&"water_d", water_d)
	return field


# === placement ==================================================================================

## {aabb: AABB, tags: PackedStringArray} of asset `id` (cached).
static func _asset(id: String, library: TerrainLibrary) -> Dictionary:
	if _assets.has(id):
		return _assets[id]
	var mesh: ArrayMesh = DecorationBuilder.model_mesh(id, library)
	var out: Dictionary = {"aabb": mesh.get_aabb() if mesh != null else AABB(), "ok": mesh != null}
	_assets[id] = out
	return out


## Offsets of a (2n + 1)^2 grid of `step` within `d`, nearest first (search order).
static func _offsets_for(d: float, step: float) -> PackedVector2Array:
	var key: Vector2 = Vector2(d, step)
	if _offsets.has(key):
		return _offsets[key]
	var n: int = ceili(d / step)
	var list: Array[Vector2] = []
	for a: int in range(-n, n + 1):
		for b: int in range(-n, n + 1):
			var o: Vector2 = Vector2(float(a) * step, float(b) * step)
			if o.length() <= d:
				list.append(o)
	list.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.length_squared() < q.length_squared())
	var out: PackedVector2Array = PackedVector2Array(list)
	_offsets[key] = out
	return out


## A walkable point (TerrainMap, 0.5 m grid around (x, z)) within `d` m.
static func _near_walk(map: TerrainMap, x: float, z: float, d: float) -> bool:
	for o: Vector2 in _offsets_for(d, 0.5):
		if map.is_walkable(x + o.x, z + o.y):
			return true
	return false


## A point of type `t` (type_at on the 1 m grid over the field rect, the contract's distance to
## a type) within `d` m of (x, z). Nearest points first.
static func _near_type(field: TerrainField, t: int, x: float, z: float, d: float) -> bool:
	var r: Rect2 = field.rect
	var gx: int = floori(x - r.position.x)
	var gz: int = floori(z - r.position.y)
	var p: Vector2 = Vector2(x, z)
	for o: Vector2 in _offsets_for(d + TYPE_GRID, TYPE_GRID):
		var i: int = gx + int(o.x)
		var j: int = gz + int(o.y)
		if Vector2(r.position.x + float(i) + 0.5, r.position.y + float(j) + 0.5).distance_to(p) > d:
			continue
		if field.grid_type(i, j) == t:
			return true
	return false


static func _near_ref(ctx: Ctx, field: TerrainField, ref: String, x: float, z: float, d: float) -> bool:
	if ref == PlacementRule.WALKABLE:
		return _near_walk(ctx.map, x, z, d)
	var t: int = field.type_index(ref)
	return t >= 0 and _near_type(field, t, x, z, d)


## XZ rect of the transformed AABB (like the tests' footprint) and the world top.
static func _footprint(aabb: AABB, x: float, y: float, z: float, rot: float, s: float) -> Rect2:
	var b: Basis = Basis(Vector3.UP, deg_to_rad(rot)).scaled(Vector3(s, s, s))
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for cx: float in [aabb.position.x, aabb.end.x]:
		for cz: float in [aabb.position.z, aabb.end.z]:
			var p: Vector3 = b * Vector3(cx, 0.0, cz)
			lo = lo.min(Vector2(p.x + x, p.z + z))
			hi = hi.max(Vector2(p.x + x, p.z + z))
	return Rect2(lo, hi - lo)


## The footprint `r` (shrunk by FOOT_SLACK, grown by `gap`) touches no floor cell of the map
## and, with `gap` = 0, no wall cell either.
static func _footprint_clear(ctx: Ctx, r: Rect2, gap: float) -> bool:
	var cs: float = ctx.cs
	var g: Rect2 = r.grow(gap - FOOT_SLACK)
	if g.size.x <= 0.0 or g.size.y <= 0.0:
		g = Rect2(r.get_center(), Vector2.ZERO)
	for ci: int in range(floori(g.position.x / cs), floori(g.end.x / cs) + 1):
		for cj: int in range(floori(g.position.y / cs), floori(g.end.y / cs) + 1):
			var c: int = _cls_at(ctx, ci, cj)
			if c == CLASS_OPEN or (gap <= 0.0 and c == CLASS_BLOCK):
				return false
	return true


## Something of footprint `r` up to `top` (m) cuts the camera sight line of a walkable point:
## a walkable rect (floor cell minus TerrainMap.MARGIN toward the cells that are not floor)
## swept along the sight direction meets `r` while the line is still below `top`.
static func _blocks_camera(ctx: Ctx, r: Rect2, top: float) -> bool:
	if top <= SIGHT_HEIGHT:
		return false
	if _sight.is_empty():
		var dir: Vector3 = Basis.from_euler(Vector3(deg_to_rad(CAMERA_PITCH), deg_to_rad(CAMERA_YAW), 0.0)).z.normalized()
		var flat: Vector2 = Vector2(dir.x, dir.z)
		_sight = [flat.normalized(), dir.y / flat.length(), flat.length() * SIGHT_LENGTH]
	var u: Vector2 = _sight[0]
	var rise: float = _sight[1]
	var tmax: float = minf((top - SIGHT_HEIGHT) / rise, float(_sight[2]))
	var behind: Rect2 = r.merge(Rect2(r.position - u * tmax, r.size))
	if not behind.intersects(ctx.bounds):
		return false
	var cs: float = ctx.cs
	var m: float = TerrainMap.MARGIN
	var low: PackedFloat32Array = ctx.low
	for ci: int in range(floori(behind.position.x / cs), floori(behind.end.x / cs) + 1):
		for cj: int in range(floori(behind.position.y / cs), floori(behind.end.y / cs) + 1):
			if _cls_at(ctx, ci, cj) != CLASS_OPEN:
				continue
			var x0: float = float(ci) * cs + (m if _cls_at(ctx, ci - 1, cj) != CLASS_OPEN else 0.0)
			var x1: float = float(ci + 1) * cs - (m if _cls_at(ctx, ci + 1, cj) != CLASS_OPEN else 0.0)
			var z0: float = float(cj) * cs + (m if _cls_at(ctx, ci, cj - 1) != CLASS_OPEN else 0.0)
			var z1: float = float(cj + 1) * cs - (m if _cls_at(ctx, ci, cj + 1) != CLASS_OPEN else 0.0)
			var h: float = low[(cj - ctx.cj0) * ctx.cni + ci - ctx.ci0]
			var t_hi: float = minf((top - SIGHT_HEIGHT - h) / rise, tmax)
			if t_hi < 0.0:
				continue
			var tx: Vector2 = _sweep(x0, x1, r.position.x, r.end.x, u.x)
			var tz: Vector2 = _sweep(z0, z1, r.position.y, r.end.y, u.y)
			if maxf(maxf(tx.x, tz.x), 0.0) <= minf(minf(tx.y, tz.y), t_hi):
				return true
	return false


## Times t where [b0, b1] + v t overlaps [a0, a1] (empty: x > y).
static func _sweep(b0: float, b1: float, a0: float, a1: float, v: float) -> Vector2:
	if absf(v) < 0.000001:
		return Vector2(-INF, INF) if b0 <= a1 and b1 >= a0 else Vector2(INF, -INF)
	var ta: float = (a0 - b1) / v
	var tb: float = (a1 - b0) / v
	return Vector2(minf(ta, tb), maxf(ta, tb))


## Footprint core radius (m): other items keep their centers apart by the summed cores.
static func _core(r: Rect2) -> float:
	return minf(r.size.x, r.size.y) * 0.5 * CORE_FRACTION


static func _hash_key(p: Vector2, cell: float) -> Vector2i:
	return Vector2i(floori(p.x / cell), floori(p.y / cell))


static func _spacing_ok(hash: Dictionary, cell: float, p: Vector2, d: float) -> bool:
	var k: Vector2i = _hash_key(p, cell)
	for a: int in range(-1, 2):
		for b: int in range(-1, 2):
			for q: Vector2 in hash.get(k + Vector2i(a, b), []):
				if q.distance_to(p) < d:
					return false
	return true


static func _cores_ok(cores: Dictionary, p: Vector2, r: float) -> bool:
	var k: Vector2i = _hash_key(p, CORE_HASH)
	for a: int in range(-1, 2):
		for b: int in range(-1, 2):
			for c: Vector3 in cores.get(k + Vector2i(a, b), []):
				if Vector2(c.x, c.y).distance_to(p) < c.z + r:
					return false
	return true


static func _hash_add(hash: Dictionary, k: Vector2i, v: Variant) -> void:
	if not hash.has(k):
		hash[k] = []
	(hash[k] as Array).append(v)


static func _place_all(ctx: Ctx, field: TerrainField, rules: SemanticMapRules, library: TerrainLibrary,
		rng: RandomNumberGenerator) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var tags: Dictionary = {}
	for a: AssetModule in rules.assets:
		if a != null:
			tags[a.id] = a.tags
	var nt: int = field.ids.size()
	# Field samples of each type where an item may stand (island or outside ground).
	var pools: Array = []
	var area: PackedFloat32Array = PackedFloat32Array()
	area.resize(nt)
	for t: int in nt:
		pools.append([])
	var node_cls: PackedByteArray = ctx.node_cls
	for k: int in field.best.size():
		var t: int = field.best[k]
		area[t] += field.step * field.step
		if node_cls[k] == CLASS_GROUND or node_cls[k] == CLASS_ISLAND:
			(pools[t] as Array).append(k)
	var state: Dictionary = {"items": items, "tags": tags, "cores": {}, "spacing": {}, "count": {}}
	# Every inner island first gets plants: points on the island, the rules that grow by the
	# routes first, then any rule of the type found there.
	for comp: Array in ctx.islands:
		var done: Dictionary = {}
		for k: int in TRIES_PER_ISLAND * comp.size():
			if items.size() >= rules.max_instances or done.size() >= ISLAND_RULES:
				break
			var cell: Rect2 = (comp[rng.randi() % comp.size()] as Rect2).grow(-FOOT_SLACK)
			var x: float = snappedf(rng.randf_range(cell.position.x, cell.end.x), SNAP)
			var z: float = snappedf(rng.randf_range(cell.position.y, cell.end.y), SNAP)
			var t: int = field.type_index_at(x, z)
			for pass_near: bool in [true, false]:
				var placed: bool = false
				for rule: PlacementRule in rules.rules:
					if rule == null or rule.assets.is_empty() or done.has(rule.id):
						continue
					if field.type_index(rule.terrain) != t or (rule.affinity == PlacementRule.WALKABLE) != pass_near:
						continue
					if _try_at(ctx, field, rules, library, rng, state, rule, t, x, z):
						done[rule.id] = true
						placed = true
						break
				if placed or not done.is_empty():
					break
	for rule: PlacementRule in rules.rules:
		if rule == null or rule.assets.is_empty():
			continue
		var t: int = field.type_index(rule.terrain)
		if t < 0:
			continue
		var pool: PackedInt32Array = PackedInt32Array(pools[t] as Array)
		if rule.affinity == PlacementRule.WALKABLE:
			pool = _near_open(ctx, pool, rule.affinity_distance)
		elif rule.affinity == T_AGUA and field.has_meta(&"water_d"):
			pool = _near_water(field, pool, rule.affinity_distance)
		if pool.is_empty():
			continue
		var want: int = floori(rule.density * area[t] / 100.0)
		var tries: int = mini(want * TRIES_PER_ITEM, pool.size() * 8)
		for n: int in tries:
			if int((state["count"] as Dictionary).get(rule.id, 0)) >= want or items.size() >= rules.max_instances:
				break
			_try(ctx, field, rules, library, rng, state, rule, t, pool[rng.randi() % pool.size()])
	return items


## The samples of `pool` within `d` m (plus a cell) of a floor cell of the map.
static func _near_open(ctx: Ctx, pool: PackedInt32Array, d: float) -> PackedInt32Array:
	var open_d: PackedFloat32Array = ctx.open_d
	var out: PackedInt32Array = PackedInt32Array()
	for k: int in pool:
		if open_d[k] <= d + 1.0:
			out.append(k)
	return out


## The samples of `pool` within `d` m (plus slack) of the river (analytic distance).
static func _near_water(field: TerrainField, pool: PackedInt32Array, d: float) -> PackedInt32Array:
	var water_d: PackedFloat32Array = field.get_meta(&"water_d")
	var out: PackedInt32Array = PackedInt32Array()
	for k: int in pool:
		if water_d[k] <= d - WATER_SLACK:
			out.append(k)
	return out


## The four field samples around (x, z) all have `t` as their dominant type (then so does
## every blend of them: the type at (x, z) is `t` without interpolating).
static func _surely_type(field: TerrainField, t: int, x: float, z: float) -> bool:
	var i0: int = floori((x - field.rect.position.x) / field.step - 0.5)
	var j0: int = floori((z - field.rect.position.y) / field.step - 0.5)
	if i0 < 0 or j0 < 0 or i0 + 1 >= field.nx or j0 + 1 >= field.nz:
		return false
	var k: int = j0 * field.nx + i0
	var b: PackedByteArray = field.best
	return b[k] == t and b[k + 1] == t and b[k + field.nx] == t and b[k + field.nx + 1] == t


## Tries one item of `rule` around field sample `node`; true when placed.
static func _try(ctx: Ctx, field: TerrainField, rules: SemanticMapRules, library: TerrainLibrary,
		rng: RandomNumberGenerator, state: Dictionary, rule: PlacementRule, t: int, node: int) -> bool:
	var half: float = field.step * 0.5
	var c: Vector2 = field.node_pos(node % field.nx, node / field.nx)
	var x: float = snappedf(c.x + rng.randf_range(-half, half), SNAP)
	var z: float = snappedf(c.y + rng.randf_range(-half, half), SNAP)
	return _try_at(ctx, field, rules, library, rng, state, rule, t, x, z)


## Tries one item of `rule` at (x, z); true when placed.
static func _try_at(ctx: Ctx, field: TerrainField, rules: SemanticMapRules, library: TerrainLibrary,
		rng: RandomNumberGenerator, state: Dictionary, rule: PlacementRule, t: int, x: float, z: float) -> bool:
	var id: String = rule.assets[rng.randi() % rule.assets.size()]
	var s: float = snappedf(rng.randf_range(rule.scale_range.x, rule.scale_range.y), SNAP)
	var yaw: float = rng.randf_range(rule.yaw_range.x, rule.yaw_range.y)
	var rot: float = snappedf(fposmod(yaw, 360.0) if rule.yaw_range.y - rule.yaw_range.x >= 359.99 else yaw, SNAP)
	var p: Vector2 = Vector2(x, z)
	if not field.rect.has_point(p):
		return false
	var spacing: Dictionary = state["spacing"]
	if not spacing.has(rule.id):
		spacing[rule.id] = {}
	var hash: Dictionary = spacing[rule.id]
	if not _spacing_ok(hash, rule.min_spacing, p, rule.min_spacing):
		return false
	var cls: int = _cell_class(ctx, x, z)
	if cls != CLASS_GROUND and cls != CLASS_ISLAND:
		return false
	if not _surely_type(field, t, x, z) and field.type_index_at(x, z) != t:
		return false
	var info: Dictionary = _asset(id, library)
	if not bool(info["ok"]):
		return false
	var aabb: AABB = info["aabb"]
	var y: float = _sit_height(ctx, x, z)
	if rule.max_top > 0.0:
		var room: float = (rule.max_top - y) / maxf(aabb.end.y, 0.01)
		if room < rule.scale_range.x:
			return false
		s = snappedf(minf(s, room), SNAP)
	var top: float = y + aabb.end.y * s
	var r: Rect2 = _footprint(aabb, x, y, z, rot, s)
	if not _footprint_clear(ctx, r, 0.0):
		return false
	var tall: bool = top > TALL_TREE_TOP and ((state["tags"] as Dictionary).get(id, PackedStringArray()) as PackedStringArray).has(TAG_TREE)
	if tall and not _footprint_clear(ctx, r, TALL_TREE_GAP):
		return false
	var core: float = _core(r)
	if not _cores_ok(state["cores"], p, core):
		return false
	if rule.affinity != "" and not _near_ref(ctx, field, rule.affinity, x, z, rule.affinity_distance):
		return false
	if rule.avoid != "" and rule.avoid_distance > 0.0 and _near_ref(ctx, field, rule.avoid, x, z, rule.avoid_distance):
		return false
	if ctx.bounds.grow(SIGHT_LENGTH).intersects(r) and _blocks_camera(ctx, r, top):
		return false
	var items: Array[Dictionary] = state["items"]
	items.append({"m": id, "x": x, "z": z, "y": snappedf(y, SNAP), "rot": rot, "scale": s,
		"t": field.ids[t], "rule": rule.id})
	_hash_add(hash, _hash_key(p, rule.min_spacing), p)
	_hash_add(state["cores"], _hash_key(p, CORE_HASH), Vector3(p.x, p.y, core))
	var count: Dictionary = state["count"]
	count[rule.id] = int(count.get(rule.id, 0)) + 1
	return true
