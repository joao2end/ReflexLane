extends "res://tests/_support/contract_test.gd"
## D-117 (relevo e realismo do mundo do Kiting), parte 1: dados, gerador e TerrainMap.
## - Relevo continuo e liso (desnivel na faixa dos dados, sem degraus, sem patamares em grade),
##   com colinas e vales.
## - Declive decide onde se anda (limite em dados, ~28 graus); encostas andaveis de verdade e
##   penhascos com rampa por perto; caminhos de ponta a ponta sobre o relevo.
## - Rios encaixados (agua abaixo das margens, curso que so desce, margens suaves); vaus rasos e
##   pontes onde o vale e mais fundo.
## - Itens por regras de altura/declive/distancia da agua, assentados no chao, sem grade, com
##   aglomerados, escala/giro/inclinacao variando.
## - Cor do chao por altura, declive e umidade; determinismo; consultas novas sem alocacao.
## Construido em cima da D-115 (generate_world, TerrainMap): com a D-115 pronta e plana estes
## testes falham pelo motivo da D-117 (desnivel 0, sem declive, sem rio encaixado...).
## Contrato: tests/CONTRATO_relevo.md.

const Grid = preload("res://tests/_support/mundo_aberto.gd")

const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const MAP_SCRIPT: String = "res://src/core/terrain_map.gd"
const RULE_SCRIPT: String = "res://src/core/placement_rule.gd"

const SEEDS: Array[int] = [7001, 7002, 7003, 7004, 7005, 7006]
const WORLD_KEYS: PackedStringArray = ["seed", "start", "map", "field", "items", "blockers", "obstacles", "crossings", "rivers", "relief"]
const MAP_METHODS: PackedStringArray = ["is_walkable", "get_ground_height", "is_clear", "find_path", "is_cell_blocked",
	"get_cell_size", "get_slope_deg", "get_water_level", "is_visible_from"]

# --- dados (faixas) -------------------------------------------------------------------------
const RELIEF_LO: Vector2 = Vector2(7.0, 9.0)
const RELIEF_HI: Vector2 = Vector2(11.0, 13.0)
const WALK_SLOPE: Vector2 = Vector2(25.0, 30.0)
const CLIFF_DETOUR: Vector2 = Vector2(20.0, 80.0)
const FORD_DEPTH: Vector2 = Vector2(0.1, 0.5)
const BANK_SLOPE: Vector2 = Vector2(5.0, 20.0)
const WET_DIST: Vector2 = Vector2(3.0, 12.0)
const RIVER_DROP: Vector2 = Vector2(0.5, 6.0)
const RELIEF_FREQ: Vector2 = Vector2(0.004, 0.03)
const OCTAVES: Vector2i = Vector2i(3, 6)
const TILT_CAP: float = 10.0
const START_SLOPE: Vector2 = Vector2(2.0, 8.0)
const EYE_H: Vector2 = Vector2(1.2, 2.0)
const TARGET_H: Vector2 = Vector2(0.2, 1.0)
## Regras por etiqueta de asset (D-117 item 4).
const REED_MAX_WATER: float = 4.0
const STONE_MIN_SLOPE: float = 15.0
const STONE_MIN_HEIGHT: float = 0.6
const TREE_MAX_SLOPE: float = 22.0
const TREE_MAX_HEIGHT: float = 0.85
const FLOWER_MAX_SLOPE: float = 10.0
## Nos itens gerados: pedras com declive medio >= o dos itens + isto (ou altura media alta).
const STONE_SLOPE_GAP: float = 3.0

# --- medidas ------------------------------------------------------------------------------
const STEP: float = 1.0
const FD: float = 0.25
const SLOPE_TOL: float = 2.0
const SLOPE_API_TOL: float = 2.5
const SLOPE_API_SHARE: float = 0.98
const RANGE_TOL: float = 0.5
const TOTAL_FACTOR: float = 1.6
const SMOOTH_D: float = 0.25
const SMOOTH_EXTRA: float = 0.01
const CURV_MAX: float = 0.05
const CURV_MIN_SLOPE: float = 5.0
const TERRACE_BIN: float = 0.1
const TERRACE_MAX_SHARE: float = 0.04
const FEATURE_GRID: int = 4
const FEATURE_RING: float = 16.0
const FEATURE_PROMINENCE: float = 1.0
const MIN_HILLS: int = 4
const MIN_VALLEYS: int = 3
const SLOPE_REAL: float = 10.0
const MIN_SLOPE_SHARE: float = 0.03
const CLIFF_EXTRA: float = 10.0
const MIN_CLIFF_SHARE: float = 0.001
## Linha de visao 3D (D-117): pares a LOS_DIST m; margem acima/abaixo da linha para nao ficar no
## limite; queda minima do "vale visto de cima".
const FOG_DATA: String = "res://data/nevoa.tres"
const SCENARIOS_DIR: String = "res://tests/scenarios/kiting"
const LOS_STEP: float = 0.25
const LOS_DIST: Vector2 = Vector2(5.0, 12.0)
const LOS_MARGIN: float = 0.3
const LOS_VALLEY_DROP: float = 2.0
const LOS_TRIES: int = 6000
const LOS_MIN_CREST: int = 5
const LOS_MIN_OPEN: int = 20
const LOS_MIN_VALLEY: int = 3
const HILL_OPEN_SHARE: float = 0.99
const CLIFF_STEP_MIN: float = 1.5
const CLIFF_PAIRS_PER_SEED: int = 3
const CLIFF_SPREAD: float = 15.0
const PATH_PAIRS: int = 8
const PATH_MIN_DIST: float = 60.0
const PATH_MIN_DH_FACTOR: float = 0.5
const PATH_Y_TOL: float = 0.1
const PATH_SEG_STEP: float = 0.5
const PATH_LEN_FACTOR: float = 2.5
const PATH_LEN_EXTRA: float = 10.0
const RIVER_POINT_GAP: float = 4.0
const RIVER_ON_WATER: float = 1.5
const RIVER_MONO_TOL: float = 0.02
const RIVER_BED_MIN: float = 0.2
const BANK_NEAR: float = 6.0
const BANK_ABOVE: float = 0.1
const BANK_EDGE: float = 3.0
const VALLEY_PERCENTILE: float = 0.35
const CROSS_SLACK: float = 1.0
const BRIDGE_ABOVE: float = 0.5
const BRIDGE_LINE_TOL: float = 0.3
const CROSS_END_TOL: float = 0.1
const ITEM_SINK: float = 0.3
const ITEM_FLOAT: float = 0.05
const RULE_SLOPE_TOL: float = 3.0
const RULE_HEIGHT_TOL: float = 0.03
const RULE_WATER_TOL: float = 1.5
const MIN_TILTED: int = 5
const GRID_ALIGN: Array[float] = [0.5, 1.0, 2.0]
const ALIGN_EPS: float = 0.05
const ALIGN_MAX_SHARE: float = 0.15
const DISTINCT_SHARE: float = 0.9
const QUADRAT: float = 8.0
const QUADRAT_COVER: float = 0.8
const MIN_VMR: float = 1.3
const MIN_SCALE_CV: float = 0.05
const MIN_ROTS: int = 5
const COLOR_NEAR_WATER: float = 3.0
const COLOR_FAR_WATER: float = 15.0
const COLOR_STEEP: float = 18.0
const COLOR_FLAT: float = 4.0
const COLOR_MIN_GAP: float = 0.01
const COLOR_GREEN_GAP: float = 0.005
const COLOR_HEIGHT_GAP: float = 0.015
const COLOR_ROCK_CLIFF: float = 0.08
const COLOR_NOISE_STD: float = 0.005
const COLOR_LUMA_SLACK: float = 0.08
const DET_POINTS: int = 400
## Bordas sem degraus (D-117/D-123): tipos cujas bordas sao medidas, linhas de varredura paralelas
## (0,25 m), janela de +-3 m, passo de busca 0,05 m, segunda diferenca maxima do ponto de troca.
const EDGE_TYPES: PackedStringArray = ["agua", "trilha", "rocha", "grama"]
const EDGE_ROWS: int = 24
const EDGE_ROW_STEP: float = 0.25
const EDGE_HALF: float = 3.0
const EDGE_SCAN: float = 0.05
const EDGE_MAX_D2: float = 0.2
const EDGE_MIN_BORDERS: int = 10
const EDGE_MAX_BORDERS: int = 40
const EDGE_SPREAD: float = 8.0
const EDGE_PASS_SHARE: float = 0.9
const EDGE_SHARP: Vector2 = Vector2(1.0, 2.0)
const EDGE_WIDTH: Vector2 = Vector2(0.5, 3.0)
## Relevo legivel no proprio chao (albedo de ground_color), em qualquer hora do ciclo dia/noite.
const SHADE_CONTRAST: Vector2 = Vector2(1.25, 2.0)
const HEIGHT_CONTRAST: Vector2 = Vector2(1.08, 1.5)
const MIN_LUMA: Vector2 = Vector2(0.04, 0.1)
const SHADE_DIR_Y: Vector2 = Vector2(0.3, 0.9)
const SHADE_MIN_SLOPE: float = 12.0
const SHADE_ASPECT: float = 0.7
const SHADE_FLAT: float = 8.0
const SHADE_TAIL: float = 0.15
const MIN_LUMA_SHARE: float = 0.99
const DET_DIFF_SHARE: float = 0.5
const QUERY_CALLS: int = 4000
const CLEAR_SEG: float = 6.0
const QUERY_MAX_MS: float = 150.0
const QUERY_FUNCS: PackedStringArray = ["get_slope_deg", "get_water_level", "is_visible_from"]
const FORBIDDEN: String = "\\.new\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.duplicate\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}"

static var _worlds: Dictionary = {}
static var _samples: Dictionary = {}


# === helpers =====================================================================================

func _rules() -> Resource:
	if not ResourceLoader.exists(RULES_DATA):
		fail_test("contrato: falta %s" % RULES_DATA)
		return null
	return load(RULES_DATA)


func _num(name: String, fallback: float) -> float:
	var r: Resource = _rules()
	if r == null or not (name in r):
		fail_test("contrato D-117: %s sem a propriedade %s" % [RULES_DATA, name])
		return fallback
	return float(r.get(name))


func _vec(name: String, fallback: Vector2) -> Vector2:
	var r: Resource = _rules()
	if r == null or not (name in r) or not (r.get(name) is Vector2):
		fail_test("contrato D-117: %s sem a propriedade Vector2 %s" % [RULES_DATA, name])
		return fallback
	return r.get(name)


func _world(seed: int, fresh: bool = false) -> Dictionary:
	if not fresh and _worlds.has(seed):
		return _worlds[seed]
	var gen: GDScript = need_script(GENERATOR)
	var rules: Resource = _rules()
	if gen == null or rules == null or not ResourceLoader.exists(LIBRARY):
		return {}
	if not need_method(gen, "generate_world"):
		return {}
	var w: Variant = gen.call(&"generate_world", rules, load(LIBRARY), seed)
	if not (w is Dictionary):
		fail_test("contrato: generate_world deveria devolver Dictionary")
		return {}
	var d: Dictionary = w
	for k: String in WORLD_KEYS:
		if not d.has(k):
			fail_test("contrato D-117: generate_world sem a chave '%s'" % k)
			return {}
	for meth: String in MAP_METHODS:
		if not need_method(d["map"] as Object, meth):
			return {}
	if not fresh:
		_worlds[seed] = d
	return d


func _bounds(w: Dictionary) -> Rect2:
	return (w["map"] as Object).get("bounds")


static func _h(map: Object, x: float, z: float) -> float:
	return float(map.call(&"get_ground_height", x, z))


## Declive (graus) por diferencas centrais de FD m.
static func _fd_slope(map: Object, x: float, z: float) -> float:
	var gx: float = (_h(map, x + FD, z) - _h(map, x - FD, z)) / (2.0 * FD)
	var gz: float = (_h(map, x, z + FD) - _h(map, x, z - FD)) / (2.0 * FD)
	return rad_to_deg(atan(sqrt(gx * gx + gz * gz)))


## Amostras de 1 m: {nx, nz, rect, step, walk, h, wet, t, s (declive FD nos andaveis, -1 fora),
## gs (declive pela grade, 2 m, em todos), water_dist}.
func _sample(seed: int) -> Dictionary:
	if _samples.has(seed):
		return _samples[seed]
	var w: Dictionary = _world(seed)
	if w.is_empty():
		return {}
	var map: Object = w["map"]
	var field: Object = w["field"]
	var b: Rect2 = _bounds(w)
	var nx: int = int(floor(b.size.x / STEP))
	var nz: int = int(floor(b.size.y / STEP))
	var walk: PackedByteArray = PackedByteArray()
	walk.resize(nx * nz)
	var wet: PackedByteArray = PackedByteArray()
	wet.resize(nx * nz)
	var h: PackedFloat32Array = PackedFloat32Array()
	h.resize(nx * nz)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(nx * nz)
	s.fill(-1.0)
	var t: PackedStringArray = PackedStringArray()
	t.resize(nx * nz)
	for j: int in nz:
		var z: float = b.position.y + (float(j) + 0.5) * STEP
		for i: int in nx:
			var x: float = b.position.x + (float(i) + 0.5) * STEP
			var k: int = j * nx + i
			var wk: bool = bool(map.call(&"is_walkable", x, z))
			walk[k] = 1 if wk else 0
			h[k] = _h(map, x, z)
			var ty: String = str(field.call(&"type_at", x, z))
			t[k] = ty
			wet[k] = 1 if ty == "agua" else 0
			if wk:
				s[k] = _fd_slope(map, x, z)
	var gs: PackedFloat32Array = PackedFloat32Array()
	gs.resize(nx * nz)
	for j: int in nz:
		for i: int in nx:
			var i0: int = maxi(i - 1, 0)
			var i1: int = mini(i + 1, nx - 1)
			var j0: int = maxi(j - 1, 0)
			var j1: int = mini(j + 1, nz - 1)
			var gx: float = (h[j * nx + i1] - h[j * nx + i0]) / (float(i1 - i0) * STEP) if i1 > i0 else 0.0
			var gz: float = (h[j1 * nx + i] - h[j0 * nx + i]) / (float(j1 - j0) * STEP) if j1 > j0 else 0.0
			gs[j * nx + i] = rad_to_deg(atan(sqrt(gx * gx + gz * gz)))
	var g: Dictionary = {"nx": nx, "nz": nz, "rect": b, "step": STEP, "walk": walk, "h": h, "wet": wet, "t": t, "s": s, "gs": gs}
	g["water_dist"] = Grid.distance(g, wet, false)["dist"]
	_samples[seed] = g
	return g


## [min, max] das alturas andaveis da amostra.
static func _walk_range(g: Dictionary) -> Vector2:
	var walk: PackedByteArray = g["walk"]
	var h: PackedFloat32Array = g["h"]
	var lo: float = INF
	var hi: float = -INF
	for k: int in walk.size():
		if walk[k] == 1:
			lo = minf(lo, h[k])
			hi = maxf(hi, h[k])
	return Vector2(lo, hi) if lo <= hi else Vector2.ZERO


## Falha com o motivo da D-117 se o mundo andavel nao tem o desnivel minimo.
func _needs_relief(seed: int, g: Dictionary) -> bool:
	var lo: float = _vec("relief_range", Vector2(8.0, 12.0)).x
	var r: Vector2 = _walk_range(g)
	if r.y - r.x < lo - RANGE_TOL:
		fail_test("D-117: semente %d com desnivel andavel de %.2f m < %.1f m (mundo plano)" % [seed, r.y - r.x, lo])
		return false
	return true


static func _to_v2(p: Variant) -> Vector2:
	if p is Vector3:
		return Vector2((p as Vector3).x, (p as Vector3).z)
	if p is Vector2:
		return p
	return Vector2(INF, INF)


## Ponto perto (<= largura/2 + extra) de uma travessia (vau/ponte).
static func _near_crossing(w: Dictionary, p: Vector2, extra: float) -> bool:
	for v: Variant in w["crossings"]:
		var c: Dictionary = v as Dictionary
		var a: Vector2 = _to_v2(c.get("a"))
		var b: Vector2 = _to_v2(c.get("b"))
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= float(c.get("width", 0.0)) * 0.5 + extra:
			return true
	return false


static func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


static func _rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _type_color(id: String) -> Variant:
	var r: Resource = _rules()
	if r == null:
		return null
	for t: Variant in r.get("terrain_types"):
		var tr: Resource = t as Resource
		if tr != null and str(tr.get("id")) == id:
			return tr.get("color")
	return null


## Asset id -> etiquetas.
func _asset_tags() -> Dictionary:
	var out: Dictionary = {}
	var r: Resource = _rules()
	if r == null:
		return out
	for a: Variant in r.get("assets"):
		var ar: Resource = a as Resource
		if ar != null:
			out[str(ar.get("id"))] = ar.get("tags")
	return out


## Regras (PlacementRule) por id.
func _rule_map() -> Dictionary:
	var out: Dictionary = {}
	var r: Resource = _rules()
	if r == null:
		return out
	for v: Variant in r.get("rules"):
		var pr: Resource = v as Resource
		if pr != null:
			out[str(pr.get("id"))] = pr
	return out


## A regra coloca algum asset com a etiqueta `tag`.
func _rule_has_tag(rule: Resource, tag: String, tags: Dictionary) -> bool:
	for a: String in rule.get("assets"):
		if (tags.get(a, PackedStringArray()) as PackedStringArray).has(tag):
			return true
	return false


func _rule_prop(rule: Resource, prop: String) -> Variant:
	if not (prop in rule):
		fail_test("contrato D-117: PlacementRule sem a propriedade %s" % prop)
		return null
	return rule.get(prop)


# === dados =======================================================================================

func test_dados_do_relevo_nas_regras() -> void:
	var r: Resource = _rules()
	if r == null:
		return
	var rr: Vector2 = _vec("relief_range", Vector2.ZERO)
	assert_between(rr.x, RELIEF_LO.x, RELIEF_LO.y, "relief_range.x: desnivel minimo do mundo andavel (~8 m, D-117)")
	assert_between(rr.y, RELIEF_HI.x, RELIEF_HI.y, "relief_range.y: desnivel maximo do mundo andavel (~12 m, D-117)")
	assert_between(_num("max_walk_slope_deg", 0.0), WALK_SLOPE.x, WALK_SLOPE.y, "max_walk_slope_deg (~28 graus, D-117)")
	assert_between(_num("max_cliff_detour", 0.0), CLIFF_DETOUR.x, CLIFF_DETOUR.y, "max_cliff_detour (m): rampa perto de todo penhasco")
	assert_between(_num("ford_max_depth", 0.0), FORD_DEPTH.x, FORD_DEPTH.y, "ford_max_depth (m): vau raso")
	assert_between(_num("bank_max_slope_deg", 0.0), BANK_SLOPE.x, BANK_SLOPE.y, "bank_max_slope_deg: margens suaves")
	assert_lt(_num("bank_max_slope_deg", 0.0), _num("max_walk_slope_deg", 0.0), "margem mais suave que o limite de declive")
	assert_between(_num("wet_distance", 0.0), WET_DIST.x, WET_DIST.y, "wet_distance (m): umidade perto da agua")
	assert_between(_num("river_min_drop", 0.0), RIVER_DROP.x, RIVER_DROP.y, "river_min_drop (m): o rio desce ao longo do curso")
	assert_between(_num("relief_frequency", 0.0), RELIEF_FREQ.x, RELIEF_FREQ.y, "relief_frequency (1/m): formas de dezenas de metros")
	var sms: float = _num("start_max_slope_deg", 0.0)
	assert_between(sms, START_SLOPE.x, START_SLOPE.y, "start_max_slope_deg: clareira de inicio suave (D-117)")
	assert_lt(sms, _num("max_walk_slope_deg", 0.0), "inicio mais suave que o limite andavel")
	var sh: Vector2 = _sight_heights()
	assert_between(sh.x, EYE_H.x, EYE_H.y, "nevoa.tres eye_height (m): altura do olho na linha de visao (D-117)")
	assert_between(sh.y, TARGET_H.x, TARGET_H.y, "nevoa.tres target_height (m): altura do alvo acima do chao (D-117)")
	if "relief_octaves" in r:
		assert_between(int(r.get("relief_octaves")), OCTAVES.x, OCTAVES.y, "relief_octaves: ruido em varias escalas")
	else:
		fail_test("contrato D-117: %s sem relief_octaves" % RULES_DATA)


func test_regras_de_colocacao_por_altura_declive_e_agua_nos_dados() -> void:
	var rules: Dictionary = _rule_map()
	var tags: Dictionary = _asset_tags()
	if rules.is_empty():
		fail_test("sem regras de colocacao")
		return
	var seen: Dictionary = {}
	var tilted: int = 0
	var clustered: int = 0
	for id: String in rules:
		var rule: Resource = rules[id]
		var sr: Variant = _rule_prop(rule, "slope_range")
		var hr: Variant = _rule_prop(rule, "height_range")
		var wd: Variant = _rule_prop(rule, "water_distance")
		var tilt: Variant = _rule_prop(rule, "tilt_max_deg")
		var cl: Variant = _rule_prop(rule, "cluster")
		if sr == null or hr == null or wd == null or tilt == null or cl == null:
			return
		var s: Vector2 = sr
		var hh: Vector2 = hr
		var wv: Vector2 = wd
		assert_true(s.x >= 0.0 and s.x <= s.y and s.y <= 90.0, "%s: slope_range em graus, x <= y (veio %s)" % [id, s])
		assert_true(hh.x >= 0.0 and hh.x <= hh.y and hh.y <= 1.0, "%s: height_range normalizada [0; 1] (veio %s)" % [id, hh])
		assert_true(wv.x >= 0.0 and wv.x <= wv.y, "%s: water_distance em m, x <= y (veio %s)" % [id, wv])
		assert_between(float(tilt), 0.0, TILT_CAP, "%s: tilt_max_deg (leve inclinacao)" % id)
		assert_between(float(cl), 0.0, 1.0, "%s: cluster" % id)
		if float(tilt) > 0.0:
			tilted += 1
		if float(cl) > 0.0:
			clustered += 1
		if _rule_has_tag(rule, "junco", tags):
			seen["junco"] = true
			assert_lte(wv.y, REED_MAX_WATER, "%s: juncos ficam a <= %.0f m da agua" % [id, REED_MAX_WATER])
		if _rule_has_tag(rule, "pedra", tags) and (s.x >= STONE_MIN_SLOPE or hh.x >= STONE_MIN_HEIGHT):
			seen["pedra"] = true
		if _rule_has_tag(rule, "arvore", tags):
			seen["arvore"] = true
			assert_lte(s.y, TREE_MAX_SLOPE, "%s: arvores em encostas suaves (slope_range.y <= %.0f)" % [id, TREE_MAX_SLOPE])
			assert_lte(hh.y, TREE_MAX_HEIGHT, "%s: arvores longe dos topos (height_range.y <= %.2f)" % [id, TREE_MAX_HEIGHT])
		if _rule_has_tag(rule, "flor", tags):
			seen["flor"] = true
			assert_lte(s.y, FLOWER_MAX_SLOPE, "%s: flores em areas planas (slope_range.y <= %.0f)" % [id, FLOWER_MAX_SLOPE])
	for k: String in ["junco", "pedra", "arvore", "flor"]:
		assert_true(seen.has(k), "D-117: ha regra para %s%s" % [k, " em encosta ingreme/topo" if k == "pedra" else ""])
	assert_gt(tilted, 0, "D-117: alguma regra inclina levemente os itens (tilt_max_deg > 0)")
	assert_gt(clustered, 0, "D-117: alguma regra aglomera por ruido de densidade (cluster > 0)")


# === relevo ======================================================================================

func test_mapa_expoe_declive_agua_e_faixa_de_altura() -> void:
	var w: Dictionary = _world(SEEDS[0])
	var g: Dictionary = _sample(SEEDS[0])
	if w.is_empty() or g.is_empty():
		return
	assert_true(w["relief"] is Vector2, "relief = Vector2(min, max) da altura do chao no mundo")
	var rel: Vector2 = w["relief"] if w["relief"] is Vector2 else Vector2.ZERO
	var h: PackedFloat32Array = g["h"]
	var lo: float = INF
	var hi: float = -INF
	for v: float in h:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	assert_almost_eq(rel.x, lo, RANGE_TOL, "relief.x = menor altura do chao (amostras de 1 m)")
	assert_almost_eq(rel.y, hi, RANGE_TOL, "relief.y = maior altura do chao")
	# get_slope_deg bate com o declive medido.
	if not _needs_relief(SEEDS[0], g):
		return
	var map: Object = w["map"]
	var walk: PackedByteArray = g["walk"]
	var s: PackedFloat32Array = g["s"]
	var n: int = 0
	var ok: int = 0
	var ex: String = ""
	for k: int in range(0, walk.size(), 7):
		if walk[k] == 0:
			continue
		var p: Vector2 = Grid.pos(g, k)
		n += 1
		var api: float = float(map.call(&"get_slope_deg", p.x, p.y))
		if absf(api - s[k]) <= SLOPE_API_TOL:
			ok += 1
		elif ex == "":
			ex = "%s: get_slope_deg %.1f, medido %.1f" % [p, api, s[k]]
	assert_gte(float(ok) / float(maxi(n, 1)), SLOPE_API_SHARE, "get_slope_deg = declive do chao (+-%.1f graus) em %.0f%% dos pontos (%s)" % [SLOPE_API_TOL, SLOPE_API_SHARE * 100.0, ex])


func test_desnivel_do_mundo_na_faixa_dos_dados() -> void:
	var rr: Vector2 = _vec("relief_range", Vector2(8.0, 12.0))
	for seed: int in SEEDS:
		var g: Dictionary = _sample(seed)
		if g.is_empty():
			return
		var r: Vector2 = _walk_range(g)
		var dw: float = r.y - r.x
		assert_between(dw, rr.x - RANGE_TOL, rr.y + RANGE_TOL, "D-117: semente %d: desnivel do mundo andavel %.2f m (faixa %s)" % [seed, dw, rr])
		var h: PackedFloat32Array = g["h"]
		var lo: float = INF
		var hi: float = -INF
		for v: float in h:
			lo = minf(lo, v)
			hi = maxf(hi, v)
		assert_between(hi - lo, rr.x - RANGE_TOL, rr.y * TOTAL_FACTOR, "D-117: semente %d: desnivel total (com leito e penhascos) %.2f m" % [seed, hi - lo])
		assert_gte(hi - lo, dw - 0.01, "semente %d: total >= andavel" % seed)


func test_chao_liso_sem_degraus() -> void:
	var lim: float = tan(deg_to_rad(_num("max_walk_slope_deg", 28.0) + SLOPE_TOL)) * SMOOTH_D + SMOOTH_EXTRA
	for seed: int in SEEDS.slice(0, 3):
		var g: Dictionary = _sample(seed)
		if g.is_empty() or not _needs_relief(seed, g):
			return
		var map: Object = (_world(seed)["map"]) as Object
		var walk: PackedByteArray = g["walk"]
		var steps: int = 0
		var bends: int = 0
		var ex_s: String = ""
		var ex_b: String = ""
		for k: int in walk.size():
			if walk[k] == 0:
				continue
			var p: Vector2 = Grid.pos(g, k)
			for dir: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:
				var q1: Vector2 = p + dir * SMOOTH_D
				var q2: Vector2 = p + dir * SMOOTH_D * 2.0
				if not (bool(map.call(&"is_walkable", q1.x, q1.y)) and bool(map.call(&"is_walkable", q2.x, q2.y))):
					continue
				var h0: float = _h(map, p.x, p.y)
				var h1: float = _h(map, q1.x, q1.y)
				var h2: float = _h(map, q2.x, q2.y)
				if absf(h1 - h0) > lim or absf(h2 - h1) > lim:
					steps += 1
					if ex_s == "":
						ex_s = "%s (%.2f, %.2f, %.2f)" % [p, h0, h1, h2]
				if absf(h2 - 2.0 * h1 + h0) > CURV_MAX:
					bends += 1
					if ex_b == "":
						ex_b = "%s (%.3f, %.3f, %.3f)" % [p, h0, h1, h2]
		assert_eq(steps, 0, "D-117: semente %d: %d degraus entre amostras andaveis a %.2f m (> %.3f m; ex.: %s)" % [seed, steps, SMOOTH_D, lim, ex_s])
		assert_eq(bends, 0, "D-117: semente %d: %d quebras bruscas de inclinacao no chao andavel (chao liso; ex.: %s)" % [seed, bends, ex_b])


func test_relevo_nao_e_grade_nem_patamares() -> void:
	var start_r: float = _num("start_clear_radius", 21.3)
	for seed: int in SEEDS:
		var g: Dictionary = _sample(seed)
		if g.is_empty():
			return
		var walk: PackedByteArray = g["walk"]
		var h: PackedFloat32Array = g["h"]
		var s: PackedFloat32Array = g["s"]
		var bins: Dictionary = {}
		var n: int = 0
		var flat_cells: int = 0
		var sloped: int = 0
		var gs: PackedFloat32Array = g["gs"]
		for k: int in walk.size():
			if walk[k] == 0:
				continue
			var p: Vector2 = Grid.pos(g, k)
			if p.length() <= start_r + 2.0:
				continue  # a clareira de inicio e suave de proposito (pode ser quase plana)
			n += 1
			var key: int = floori(h[k] / TERRACE_BIN)
			bins[key] = int(bins.get(key, 0)) + 1
			# Celula constante em encosta: declive pela grade alto mas declive local ~0 = patamar.
			if gs[k] >= CURV_MIN_SLOPE:
				sloped += 1
				if s[k] < 0.5:
					flat_cells += 1
		var top: int = 0
		for key: Variant in bins:
			top = maxi(top, int(bins[key]))
		assert_gt(n, 0, "semente %d: tem chao andavel fora do inicio" % seed)
		assert_lte(float(top) / float(maxi(n, 1)), TERRACE_MAX_SHARE,
			"D-117: semente %d: %.1f%% do chao andavel numa mesma faixa de %.1f m (patamar/plano; maximo %.0f%%)" % [seed, 100.0 * top / maxi(n, 1), TERRACE_BIN, TERRACE_MAX_SHARE * 100.0])
		assert_gt(sloped, 0, "D-117: semente %d: sem encosta nenhuma" % seed)
		assert_lte(float(flat_cells) / float(maxi(sloped, 1)), 0.02,
			"D-117: semente %d: %d de %d pontos em encosta sao degraus planos (alturas constantes em blocos)" % [seed, flat_cells, sloped])


func test_colinas_cristas_e_vales() -> void:
	var bw: float = _num("border_width", 12.0)
	for seed: int in SEEDS:
		var g: Dictionary = _sample(seed)
		if g.is_empty():
			return
		var nx: int = g["nx"]
		var nz: int = g["nz"]
		var h: PackedFloat32Array = g["h"]
		var ring: int = int(FEATURE_RING / STEP)
		var margin: int = int(ceil(bw / STEP)) + ring
		var hills: Array[Vector2] = []
		var valleys: Array[Vector2] = []
		var j: int = margin
		while j < nz - margin:
			var i: int = margin
			while i < nx - margin:
				var c: float = h[j * nx + i]
				var is_max: bool = true
				var is_min: bool = true
				var ring_sum: float = 0.0
				for d: Vector2i in Grid.N8:
					var v: float = h[(j + d.y * FEATURE_GRID) * nx + i + d.x * FEATURE_GRID]
					is_max = is_max and c >= v
					is_min = is_min and c <= v
					ring_sum += h[(j + d.y * ring) * nx + i + d.x * ring]
				var mean: float = ring_sum / 8.0
				var p: Vector2 = Grid.pos(g, j * nx + i)
				if is_max and c - mean >= FEATURE_PROMINENCE and _far_from(hills, p):
					hills.append(p)
				if is_min and mean - c >= FEATURE_PROMINENCE and _far_from(valleys, p):
					valleys.append(p)
				i += FEATURE_GRID
			j += FEATURE_GRID
		assert_gte(hills.size(), MIN_HILLS, "D-117: semente %d: %d colinas/cristas (>= %d, destaque >= %.1f m)" % [seed, hills.size(), MIN_HILLS, FEATURE_PROMINENCE])
		assert_gte(valleys.size(), MIN_VALLEYS, "D-117: semente %d: %d vales/depressoes (>= %d)" % [seed, valleys.size(), MIN_VALLEYS])


static func _far_from(list: Array[Vector2], p: Vector2) -> bool:
	for q: Vector2 in list:
		if q.distance_to(p) < FEATURE_RING:
			return false
	return true


# === declive =====================================================================================

func test_declive_decide_onde_se_anda() -> void:
	var max_s: float = _num("max_walk_slope_deg", 28.0)
	var bw: float = _num("border_width", 12.0)
	for seed: int in SEEDS:
		var g: Dictionary = _sample(seed)
		var w: Dictionary = _world(seed)
		if g.is_empty() or w.is_empty():
			return
		var walk: PackedByteArray = g["walk"]
		var s: PackedFloat32Array = g["s"]
		var gs: PackedFloat32Array = g["gs"]
		var wet: PackedByteArray = g["wet"]
		var inner: Rect2 = (g["rect"] as Rect2).grow(-(bw + 2.0))
		var steep: int = 0
		var ex: String = ""
		var n_walk: int = 0
		var real: int = 0
		var n_inner: int = 0
		var cliffs: int = 0
		for k: int in walk.size():
			var p: Vector2 = Grid.pos(g, k)
			if walk[k] == 1:
				n_walk += 1
				if s[k] > max_s + SLOPE_TOL and not _near_crossing(w, p, CROSS_SLACK):
					steep += 1
					if ex == "":
						ex = "%s (%.1f graus)" % [p, s[k]]
				if s[k] >= SLOPE_REAL:
					real += 1
			if inner.has_point(p):
				n_inner += 1
				if walk[k] == 0 and wet[k] == 0 and gs[k] >= max_s + CLIFF_EXTRA:
					cliffs += 1
		assert_eq(steep, 0, "D-117: semente %d: %d pontos andaveis com declive > %.0f graus (ex.: %s)" % [seed, steep, max_s, ex])
		assert_gte(float(real) / float(maxi(n_walk, 1)), MIN_SLOPE_SHARE,
			"D-117: semente %d: so %.1f%% do chao andavel em encosta >= %.0f graus (encostas e rampas de verdade)" % [seed, 100.0 * real / maxi(n_walk, 1), SLOPE_REAL])
		assert_gte(float(cliffs) / float(maxi(n_inner, 1)), MIN_CLIFF_SHARE,
			"D-117: semente %d: %d m2 de penhasco (declive >= %.0f graus) dentro do mundo" % [seed, cliffs, max_s + CLIFF_EXTRA])


func test_encosta_nao_vira_celula_que_tapa() -> void:
	# D-117: o relevo tapa a visao pela linha de visao 3D (is_visible_from), nao por celulas:
	# encosta andavel nao vira celula bloqueada (senao o vale visto de cima sumiria).
	var max_s: float = _num("max_walk_slope_deg", 28.0)
	var bw: float = _num("border_width", 12.0)
	for seed: int in SEEDS.slice(0, 3):
		var g: Dictionary = _sample(seed)
		var w: Dictionary = _world(seed)
		if g.is_empty() or w.is_empty() or not _needs_relief(seed, g):
			return
		var map: Object = w["map"]
		var cs: float = float(map.call(&"get_cell_size"))
		var walk: PackedByteArray = g["walk"]
		var s: PackedFloat32Array = g["s"]
		var inner: Rect2 = (g["rect"] as Rect2).grow(-(bw + 2.0))
		var hill_n: int = 0
		var hill_open: int = 0
		var ex: String = ""
		for k: int in walk.size():
			var p: Vector2 = Grid.pos(g, k)
			if not inner.has_point(p) or walk[k] == 0 or s[k] < SLOPE_REAL or s[k] > max_s - SLOPE_TOL:
				continue
			var cx: float = (floorf(p.x / cs) + 0.5) * cs
			var cz: float = (floorf(p.y / cs) + 0.5) * cs
			var whole: bool = true
			for o: Vector2 in [Vector2.ZERO, Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
				if not bool(map.call(&"is_walkable", cx + o.x * cs, cz + o.y * cs)):
					whole = false
					break
			if not whole:
				continue
			hill_n += 1
			if not bool(map.call(&"is_cell_blocked", floori(p.x / cs), floori(p.y / cs))):
				hill_open += 1
			elif ex == "":
				ex = str(p)
		assert_gt(hill_n, 0, "D-117: semente %d: tem encosta andavel" % seed)
		assert_gte(float(hill_open) / float(maxi(hill_n, 1)), HILL_OPEN_SHARE,
			"D-117: semente %d: %d de %d celulas de encosta andavel marcadas como bloqueio (ex.: %s)" % [seed, hill_n - hill_open, hill_n, ex])


## Dados da visao (FogParams, res://data/nevoa.tres): [eye_height, target_height].
func _sight_heights() -> Vector2:
	if not ResourceLoader.exists(FOG_DATA):
		fail_test("falta %s" % FOG_DATA)
		return Vector2(1.5, 0.5)
	var f: Resource = load(FOG_DATA)
	for k: String in ["eye_height", "target_height"]:
		if not (k in f):
			fail_test("contrato D-117: %s sem %s" % [FOG_DATA, k])
			return Vector2(1.5, 0.5)
	return Vector2(float(f.get("eye_height")), float(f.get("target_height")))


## Quanto o chao sobe acima da linha olho -> alvo (max de chao - linha nos pontos internos, a cada
## 0,25 m). Positivo = relevo no meio do caminho; negativo = linha livre por cima do chao.
static func _rise(map: Object, eye: Vector3, tgt: Vector3) -> float:
	var flat: float = Vector2(tgt.x - eye.x, tgt.z - eye.z).length()
	var n: int = maxi(int(ceil(flat / LOS_STEP)), 2)
	var rise: float = -INF
	for i: int in range(1, n):
		var u: float = float(i) / float(n)
		var q: Vector3 = eye.lerp(tgt, u)
		rise = maxf(rise, _h(map, q.x, q.z) - q.y)
	return rise


## Nenhuma celula que tapa (obstaculo) no caminho a -> b.
static func _cells_open(map: Object, a: Vector3, b: Vector3) -> bool:
	var cs: float = float(map.call(&"get_cell_size"))
	var flat: float = Vector2(b.x - a.x, b.z - a.z).length()
	var n: int = maxi(int(ceil(flat / LOS_STEP)), 1)
	for i: int in n + 1:
		var q: Vector3 = a.lerp(b, float(i) / float(n))
		if bool(map.call(&"is_cell_blocked", floori(q.x / cs), floori(q.z / cs))):
			return false
	return true


func test_relevo_tapa_a_linha_de_visao() -> void:
	# D-117: topos, cristas e penhascos entre o olho e o ponto escondem o que esta atras; encosta
	# aberta e vale visto de cima continuam visiveis. TerrainMap.is_visible_from(olho, alvo).
	var sh: Vector2 = _sight_heights()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1171
	for seed: int in SEEDS.slice(0, 3):
		var g: Dictionary = _sample(seed)
		var w: Dictionary = _world(seed)
		if g.is_empty() or w.is_empty():
			return
		var map: Object = w["map"]
		var walk: PackedByteArray = g["walk"]
		var cells: PackedInt32Array = PackedInt32Array()
		for k: int in walk.size():
			if walk[k] == 1:
				cells.append(k)
		var crest: int = 0
		var open: int = 0
		var valley: int = 0
		var bad: PackedStringArray = []
		var tries: int = 0
		while tries < LOS_TRIES and cells.size() > 0:
			tries += 1
			var a2: Vector2 = Grid.pos(g, cells[rng.randi() % cells.size()])
			var ang: float = rng.randf() * TAU
			var dist: float = rng.randf_range(LOS_DIST.x, LOS_DIST.y)
			var b2: Vector2 = a2 + Vector2(cos(ang), sin(ang)) * dist
			if not bool(map.call(&"is_walkable", b2.x, b2.y)):
				continue
			var eye: Vector3 = Vector3(a2.x, _h(map, a2.x, a2.y) + sh.x, a2.y)
			var tgt: Vector3 = Vector3(b2.x, _h(map, b2.x, b2.y) + sh.y, b2.y)
			var rise: float = _rise(map, eye, tgt)
			var vis: bool = bool(map.call(&"is_visible_from", eye, tgt))
			if rise >= LOS_MARGIN:
				crest += 1
				if vis and bad.size() < 4:
					bad.append("crista: de %s ve %s (chao %.2f m acima da linha)" % [eye, tgt, rise])
			elif rise <= -LOS_MARGIN and _cells_open(map, eye, tgt):
				open += 1
				if not vis and bad.size() < 4:
					bad.append("encosta aberta: de %s nao ve %s (linha %.2f m acima do chao)" % [eye, tgt, -rise])
				if eye.y - sh.x - (tgt.y - sh.y) >= LOS_VALLEY_DROP:
					valley += 1
		assert_eq(bad.size(), 0, "D-117: semente %d: linha de visao 3D sobre o relevo:\n%s" % [seed, "\n".join(bad)])
		assert_gte(crest, LOS_MIN_CREST, "D-117: semente %d: casos com relevo acima da linha de visao (%d)" % [seed, crest])
		assert_gte(open, LOS_MIN_OPEN, "semente %d: casos de linha livre (%d)" % [seed, open])
		assert_gte(valley, LOS_MIN_VALLEY, "D-117: semente %d: casos de vale visto de cima (%d)" % [seed, valley])


# === navegacao sobre o relevo ====================================================================

func test_caminhos_de_ponta_a_ponta_cruzando_desniveis() -> void:
	var rr: Vector2 = _vec("relief_range", Vector2(8.0, 12.0))
	var max_s: float = _num("max_walk_slope_deg", 28.0)
	var seg_dh: float = tan(deg_to_rad(max_s + SLOPE_TOL)) * PATH_SEG_STEP + 0.02
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 117
	var tested: int = 0
	for seed: int in SEEDS.slice(0, 2):
		var g: Dictionary = _sample(seed)
		var w: Dictionary = _world(seed)
		if g.is_empty() or w.is_empty():
			return
		var map: Object = w["map"]
		var walk: PackedByteArray = g["walk"]
		var h: PackedFloat32Array = g["h"]
		var cells: PackedInt32Array = PackedInt32Array()
		for k: int in walk.size():
			if walk[k] == 1:
				cells.append(k)
		var pairs: int = 0
		var tries: int = 0
		while pairs < PATH_PAIRS / 2 and tries < 2000 and cells.size() > 0:
			tries += 1
			var ka: int = cells[rng.randi() % cells.size()]
			var kb: int = cells[rng.randi() % cells.size()]
			var a: Vector2 = Grid.pos(g, ka)
			var b: Vector2 = Grid.pos(g, kb)
			if a.distance_to(b) < PATH_MIN_DIST or absf(h[ka] - h[kb]) < rr.x * PATH_MIN_DH_FACTOR:
				continue
			pairs += 1
			tested += 1
			var out: PackedVector3Array = PackedVector3Array()
			var from: Vector3 = Vector3(a.x, h[ka], a.y)
			var to: Vector3 = Vector3(b.x, h[kb], b.y)
			var goal: Variant = map.call(&"find_path", from, to, out)
			var gv: Vector3 = goal if goal is Vector3 else Vector3(INF, 0, INF)
			assert_lte(Vector2(gv.x - b.x, gv.z - b.y).length(), 0.5, "semente %d: find_path chega de %s a %s (desnivel %.1f m)" % [seed, a, b, absf(h[ka] - h[kb])])
			var pts: Array[Vector3] = [from]
			for p: Vector3 in out:
				pts.append(p)
			pts.append(gv)
			var off_ground: String = ""
			for p: Vector3 in out:
				if absf(p.y - _h(map, p.x, p.z)) > PATH_Y_TOL and off_ground == "":
					off_ground = "%s (chao %.2f)" % [p, _h(map, p.x, p.z)]
			assert_eq(off_ground, "", "D-117: semente %d: pontos do caminho no chao (y = altura do chao)" % seed)
			var length: float = 0.0
			var bad: String = ""
			for i: int in pts.size() - 1:
				var p0: Vector3 = pts[i]
				var p1: Vector3 = pts[i + 1]
				var flat: float = Vector2(p1.x - p0.x, p1.z - p0.z).length()
				length += flat
				var n: int = maxi(int(ceil(flat / PATH_SEG_STEP)), 1)
				var prev_h: float = _h(map, p0.x, p0.z)
				for sidx: int in range(1, n + 1):
					var q: Vector3 = p0.lerp(p1, float(sidx) / float(n))
					var qh: float = _h(map, q.x, q.z)
					if bad == "" and not bool(map.call(&"is_walkable", q.x, q.z)):
						bad = "ponto nao andavel %s" % q
					if bad == "" and absf(qh - prev_h) > seg_dh * (flat / float(n)) / PATH_SEG_STEP + 0.01:
						bad = "sobe/desce %.2f m em %.2f m perto de %s (penhasco)" % [absf(qh - prev_h), flat / float(n), q]
					prev_h = qh
			assert_eq(bad, "", "D-117: semente %d: caminho %s -> %s anda so no chao andavel, sem penhasco: %s" % [seed, a, b, bad])
			assert_lte(length, a.distance_to(b) * PATH_LEN_FACTOR + PATH_LEN_EXTRA, "semente %d: caminho %s -> %s com %.0f m (reta %.0f)" % [seed, a, b, length, a.distance_to(b)])
	assert_gte(tested, PATH_PAIRS, "D-117: pares de pontos andaveis a >= %.0f m com desnivel >= %.1f m (relevo atravessavel)" % [PATH_MIN_DIST, rr.x * PATH_MIN_DH_FACTOR])


func test_penhasco_tem_rampa_por_perto() -> void:
	var detour: float = _num("max_cliff_detour", 40.0)
	var max_s: float = _num("max_walk_slope_deg", 28.0)
	var bw: float = _num("border_width", 12.0)
	var total: int = 0
	for seed: int in SEEDS.slice(0, 3):
		var g: Dictionary = _sample(seed)
		var w: Dictionary = _world(seed)
		if g.is_empty() or w.is_empty():
			return
		var map: Object = w["map"]
		var nx: int = g["nx"]
		var walk: PackedByteArray = g["walk"]
		var wet: PackedByteArray = g["wet"]
		var gs: PackedFloat32Array = g["gs"]
		var h: PackedFloat32Array = g["h"]
		var inner: Rect2 = (g["rect"] as Rect2).grow(-(bw + 8.0))
		var done: Array[Vector2] = []
		for k: int in walk.size():
			if done.size() >= CLIFF_PAIRS_PER_SEED:
				break
			if walk[k] == 1 or wet[k] == 1 or gs[k] < max_s + CLIFF_EXTRA:
				continue
			var p: Vector2 = Grid.pos(g, k)
			if not inner.has_point(p) or not _far_from(done, p):
				continue
			var i: int = k % nx
			var gx: float = h[k + 1] - h[k - 1] if i > 0 and i < nx - 1 else 0.0
			var gz: float = h[k + nx] - h[k - nx]
			var up: Vector2 = Vector2(gx, gz).normalized()
			if up == Vector2.ZERO:
				continue
			var top: Variant = null
			var bottom: Variant = null
			for d: float in [2.0, 3.0, 4.0, 5.0, 6.0]:
				var t: Vector2 = p + up * d
				var b: Vector2 = p - up * d
				if top == null and bool(map.call(&"is_walkable", t.x, t.y)):
					top = t
				if bottom == null and bool(map.call(&"is_walkable", b.x, b.y)):
					bottom = b
			if top == null or bottom == null:
				continue
			var tv: Vector2 = top
			var bv: Vector2 = bottom
			if _h(map, tv.x, tv.y) - _h(map, bv.x, bv.y) < CLIFF_STEP_MIN:
				continue
			done.append(p)
			total += 1
			var out: PackedVector3Array = PackedVector3Array()
			var from: Vector3 = Vector3(bv.x, _h(map, bv.x, bv.y), bv.y)
			var to: Vector3 = Vector3(tv.x, _h(map, tv.x, tv.y), tv.y)
			var goal: Variant = map.call(&"find_path", from, to, out)
			var gv: Vector3 = goal if goal is Vector3 else Vector3(INF, 0, INF)
			var length: float = 0.0
			var prev: Vector3 = from
			for q: Vector3 in out:
				length += Vector2(q.x - prev.x, q.z - prev.z).length()
				prev = q
			length += Vector2(gv.x - prev.x, gv.z - prev.z).length()
			assert_lte(Vector2(gv.x - tv.x, gv.z - tv.y).length(), 0.5, "semente %d: do pe ao topo do penhasco em %s ha caminho" % [seed, p])
			assert_lte(length, bv.distance_to(tv) + detour, "D-117: semente %d: penhasco em %s: rampa a %.0f m de caminho (max_cliff_detour %.0f)" % [seed, p, length, detour])
	assert_gte(total, CLIFF_PAIRS_PER_SEED, "D-117: penhascos entre dois niveis andaveis medidos (%d)" % total)


# === rios ========================================================================================

func test_rios_encaixados_no_vale_e_descendo() -> void:
	var drop_min: float = _num("river_min_drop", 0.5)
	for seed: int in SEEDS:
		var g: Dictionary = _sample(seed)
		var w: Dictionary = _world(seed)
		if g.is_empty() or w.is_empty():
			return
		var map: Object = w["map"]
		var field: Object = w["field"]
		var rivers: Array = w["rivers"]
		assert_gt(rivers.size(), 0, "D-117: semente %d: rivers lista o curso de cada rio" % seed)
		var levels: Array[float] = []
		var walk: PackedByteArray = g["walk"]
		var h: PackedFloat32Array = g["h"]
		var nx: int = g["nx"]
		var nz: int = g["nz"]
		var bad_bank: int = 0
		var ex_bank: String = ""
		var bad_bed: String = ""
		for rv: Variant in rivers:
			if not (rv is PackedVector3Array) or (rv as PackedVector3Array).size() < 2:
				fail_test("semente %d: rio deve ser PackedVector3Array com 2+ pontos" % seed)
				continue
			var line: PackedVector3Array = rv
			var up: int = 0
			var ex_up: String = ""
			for i: int in line.size():
				var p: Vector3 = line[i]
				levels.append(p.y)
				assert_almost_eq(float(map.call(&"get_water_level", p.x, p.z)), p.y, 0.05, "semente %d: get_water_level no eixo do rio = y do eixo" % seed)
				if i > 0:
					assert_lte(Vector2(p.x - line[i - 1].x, p.z - line[i - 1].z).length(), RIVER_POINT_GAP + 0.01, "semente %d: pontos do eixo a <= %.0f m" % [seed, RIVER_POINT_GAP])
					if p.y > line[i - 1].y + RIVER_MONO_TOL:
						up += 1
						if ex_up == "":
							ex_up = "%.2f -> %.2f em %s" % [line[i - 1].y, p.y, p]
				var on_water: bool = false
				for o: Vector2 in [Vector2.ZERO, Vector2(RIVER_ON_WATER, 0), Vector2(-RIVER_ON_WATER, 0), Vector2(0, RIVER_ON_WATER), Vector2(0, -RIVER_ON_WATER)]:
					if str(field.call(&"type_at", p.x + o.x, p.z + o.y)) == "agua":
						on_water = true
				assert_true(on_water, "semente %d: eixo do rio %s sobre agua" % [seed, p])
				if not _near_crossing(w, Vector2(p.x, p.z), CROSS_SLACK) and _h(map, p.x, p.z) > p.y - RIVER_BED_MIN and bad_bed == "":
					bad_bed = "%s (leito %.2f, agua %.2f)" % [p, _h(map, p.x, p.z), p.y]
				# Margens andaveis perto deste ponto ficam acima da agua.
				var ci: int = floori((p.x - (g["rect"] as Rect2).position.x) / STEP)
				var cj: int = floori((p.z - (g["rect"] as Rect2).position.y) / STEP)
				var r: int = int(BANK_NEAR / STEP)
				for jj: int in range(maxi(cj - r, 0), mini(cj + r + 1, nz)):
					for ii: int in range(maxi(ci - r, 0), mini(ci + r + 1, nx)):
						var k: int = jj * nx + ii
						if walk[k] == 0:
							continue
						var q: Vector2 = Grid.pos(g, k)
						if q.distance_to(Vector2(p.x, p.z)) > BANK_NEAR or _near_crossing(w, q, CROSS_SLACK):
							continue
						if h[k] < p.y + BANK_ABOVE:
							bad_bank += 1
							if ex_bank == "":
								ex_bank = "%s chao %.2f, agua %.2f" % [q, h[k], p.y]
			assert_eq(up, 0, "D-117: semente %d: o rio sobe em %d trechos (sempre desce; ex.: %s)" % [seed, up, ex_up])
			assert_gte(line[0].y - line[line.size() - 1].y, drop_min, "D-117: semente %d: o rio desce >= %.1f m da nascente a foz (desceu %.2f)" % [seed, drop_min, line[0].y - line[line.size() - 1].y])
		assert_eq(bad_bed, "", "D-117: semente %d: leito abaixo da agua (>= %.1f m): %s" % [seed, RIVER_BED_MIN, bad_bed])
		assert_eq(bad_bank, 0, "D-117: semente %d: %d amostras de margem andavel nao ficam acima da agua (ex.: %s)" % [seed, bad_bank, ex_bank])
		# O rio corre pelo fundo dos vales.
		if levels.is_empty():
			continue
		levels.sort()
		var med_level: float = levels[levels.size() / 2]
		var hw: Array[float] = []
		for k: int in walk.size():
			if walk[k] == 1:
				hw.append(h[k])
		hw.sort()
		if hw.is_empty():
			continue
		var pct: float = hw[int(float(hw.size() - 1) * VALLEY_PERCENTILE)]
		assert_lt(med_level, pct, "D-117: semente %d: rio no fundo dos vales: nivel mediano %.2f m abaixo do percentil %.0f do chao andavel (%.2f m)" % [seed, med_level, VALLEY_PERCENTILE * 100.0, pct])


func test_margens_descem_suaves_ate_a_agua() -> void:
	var lim: float = _num("bank_max_slope_deg", 15.0)
	for seed: int in SEEDS:
		var g: Dictionary = _sample(seed)
		var w: Dictionary = _world(seed)
		if g.is_empty() or w.is_empty() or not _needs_relief(seed, g):
			return
		var walk: PackedByteArray = g["walk"]
		var s: PackedFloat32Array = g["s"]
		var wd: PackedFloat32Array = g["water_dist"]
		var n: int = 0
		var bad: int = 0
		var ex: String = ""
		for k: int in walk.size():
			if walk[k] == 0 or wd[k] > BANK_EDGE:
				continue
			var p: Vector2 = Grid.pos(g, k)
			if _near_crossing(w, p, CROSS_SLACK):
				continue
			n += 1
			if s[k] > lim + SLOPE_TOL:
				bad += 1
				if ex == "":
					ex = "%s (%.1f graus)" % [p, s[k]]
		assert_gt(n, 0, "semente %d: tem margem andavel" % seed)
		assert_eq(bad, 0, "D-117: semente %d: %d pontos de margem (<= %.0f m da agua) com declive > %.0f graus (ex.: %s)" % [seed, bad, BANK_EDGE, lim, ex])


func test_vaus_rasos_e_pontes_no_vale_fundo() -> void:
	var ford: float = _num("ford_max_depth", 0.3)
	var depth: Dictionary = {"vau": [], "ponte": []}
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var map: Object = w["map"]
		for v: Variant in w["crossings"]:
			var c: Dictionary = v as Dictionary
			var kind: String = str(c.get("kind", ""))
			var a: Vector3 = c.get("a") if c.get("a") is Vector3 else Vector3.ZERO
			var b: Vector3 = c.get("b") if c.get("b") is Vector3 else Vector3.ZERO
			var mid: Vector3 = (a + b) * 0.5
			assert_almost_eq(a.y, _h(map, a.x, a.z), CROSS_END_TOL, "semente %d: %s: ponta a no chao" % [seed, kind])
			assert_almost_eq(b.y, _h(map, b.x, b.z), CROSS_END_TOL, "semente %d: %s: ponta b no chao" % [seed, kind])
			var water: float = float(map.call(&"get_water_level", mid.x, mid.z))
			var ground: float = _h(map, mid.x, mid.z)
			if not is_finite(water):
				fail_test("D-117: semente %d: %s em %s sem nivel de agua no meio" % [seed, kind, mid])
				continue
			if kind == "vau":
				assert_between(water - ground, 0.0, ford + 0.01, "D-117: semente %d: vau raso em %s (agua %.2f m acima do fundo; max %.2f)" % [seed, mid, water - ground, ford])
			elif kind == "ponte":
				assert_gte(ground - water, BRIDGE_ABOVE, "D-117: semente %d: ponte em %s acima da agua (%.2f m)" % [seed, mid, ground - water])
				for t: float in [0.25, 0.5, 0.75]:
					var q: Vector3 = a.lerp(b, t)
					assert_almost_eq(_h(map, q.x, q.z), lerpf(a.y, b.y, t), BRIDGE_LINE_TOL, "semente %d: tabuleiro da ponte reto de margem a margem" % seed)
			if depth.has(kind):
				(depth[kind] as Array).append((a.y + b.y) * 0.5 - water)
	var means: Dictionary = {}
	for k: String in ["vau", "ponte"]:
		var arr: Array = depth[k]
		if arr.is_empty():
			fail_test("nas %d sementes falta %s" % [SEEDS.size(), k])
			return
		var sum: float = 0.0
		for d: Variant in arr:
			sum += float(d)
		means[k] = sum / float(arr.size())
	assert_gt(float(means["ponte"]), float(means["vau"]) + BRIDGE_ABOVE,
		"D-117: pontes onde o vale e mais fundo (margem - agua: pontes %.2f m, vaus %.2f m)" % [means["ponte"], means["vau"]])


# === itens =======================================================================================

func test_itens_assentados_no_chao_com_leve_inclinacao() -> void:
	var rules: Dictionary = _rule_map()
	for seed: int in SEEDS.slice(0, 3):
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var map: Object = w["map"]
		var bad: PackedStringArray = []
		var tilted: int = 0
		var high: int = 0
		for key: String in ["items", "blockers"]:
			for v: Variant in w[key]:
				var it: Dictionary = v as Dictionary
				if key == "blockers" and str(it.get("rule", "")) == "":
					continue
				var x: float = float(it.get("x", 0.0))
				var z: float = float(it.get("z", 0.0))
				var y: float = float(it.get("y", 0.0))
				var gh: float = _h(map, x, z)
				if str(it.get("t", "")) != "ponte" and (y < gh - ITEM_SINK or y > gh + ITEM_FLOAT) and bad.size() < 5:
					bad.append("%s '%s' em (%.1f, %.1f): y %.2f, chao %.2f" % [key, it.get("m"), x, z, y, gh])
				if absf(gh - _h(map, 0.0, 0.0)) >= 1.0:
					high += 1
				if key == "items":
					if not it.has("tilt"):
						bad.append("item sem 'tilt' (graus): %s" % it)
						continue
					var tl: float = float(it["tilt"])
					var rule: Resource = rules.get(str(it.get("rule", "")), null)
					var cap: float = float(rule.get("tilt_max_deg")) if rule != null and "tilt_max_deg" in rule else 0.0
					if tl > cap + 0.01 and bad.size() < 5:
						bad.append("item '%s' inclinado %.1f graus > tilt_max_deg %.1f da regra %s" % [it.get("m"), tl, cap, it.get("rule")])
					if tl > 0.5:
						tilted += 1
		assert_eq(bad.size(), 0, "D-117: semente %d: itens assentados no chao (y - chao em [-%.2f; %.2f]):\n%s" % [seed, ITEM_SINK, ITEM_FLOAT, "\n".join(bad)])
		assert_gt(high, 0, "D-117: semente %d: ha itens em chao >= 1 m acima/abaixo do inicio (relevo)" % seed)
		assert_gte(tilted, MIN_TILTED, "D-117: semente %d: itens com leve inclinacao (%d)" % [seed, tilted])


func test_itens_seguem_regras_de_altura_declive_e_agua() -> void:
	var rules: Dictionary = _rule_map()
	var tags: Dictionary = _asset_tags()
	for seed: int in SEEDS.slice(0, 3):
		var w: Dictionary = _world(seed)
		var g: Dictionary = _sample(seed)
		if w.is_empty() or g.is_empty() or not _needs_relief(seed, g):
			return
		var map: Object = w["map"]
		var rel: Vector2 = w["relief"]
		var span: float = maxf(rel.y - rel.x, 0.001)
		var wd: PackedFloat32Array = g["water_dist"]
		var bad: PackedStringArray = []
		var per_tag: Dictionary = {}
		var all_slope: Array[float] = []
		for v: Variant in w["items"]:
			var it: Dictionary = v as Dictionary
			var rule: Resource = rules.get(str(it.get("rule", "")), null)
			if rule == null:
				continue
			var x: float = float(it["x"])
			var z: float = float(it["z"])
			var slope: float = _fd_slope(map, x, z)
			var hn: float = (_h(map, x, z) - rel.x) / span
			var k: int = Grid.index_of(g, Vector2(x, z))
			var water: float = wd[k] if k >= 0 else INF
			all_slope.append(slope)
			var sr: Variant = rule.get("slope_range") if "slope_range" in rule else null
			var hr: Variant = rule.get("height_range") if "height_range" in rule else null
			var wr: Variant = rule.get("water_distance") if "water_distance" in rule else null
			if sr == null or hr == null or wr == null:
				fail_test("contrato D-117: regra %s sem slope_range/height_range/water_distance" % rule.get("id"))
				return
			var s2: Vector2 = sr
			var h2: Vector2 = hr
			var w2: Vector2 = wr
			if (slope < s2.x - RULE_SLOPE_TOL or slope > s2.y + RULE_SLOPE_TOL) and bad.size() < 6:
				bad.append("'%s' (%s) com declive %.1f fora de %s" % [it["m"], rule.get("id"), slope, s2])
			if (hn < h2.x - RULE_HEIGHT_TOL or hn > h2.y + RULE_HEIGHT_TOL) and bad.size() < 6:
				bad.append("'%s' (%s) com altura normalizada %.2f fora de %s" % [it["m"], rule.get("id"), hn, h2])
			if (water < w2.x - RULE_WATER_TOL or water > w2.y + RULE_WATER_TOL) and bad.size() < 6:
				bad.append("'%s' (%s) a %.1f m da agua, fora de %s" % [it["m"], rule.get("id"), water, w2])
			for tag: String in ["junco", "pedra", "arvore", "flor"]:
				if (tags.get(str(it["m"]), PackedStringArray()) as PackedStringArray).has(tag):
					if not per_tag.has(tag):
						per_tag[tag] = {"slope": [], "h": [], "water": []}
					(per_tag[tag]["slope"] as Array).append(slope)
					(per_tag[tag]["h"] as Array).append(hn)
					(per_tag[tag]["water"] as Array).append(water)
		assert_eq(bad.size(), 0, "D-117: semente %d: itens fora das regras de terreno da regra que os colocou:\n%s" % [seed, "\n".join(bad)])
		var mean_all: float = _mean(all_slope)
		for tag: String in ["junco", "pedra", "arvore", "flor"]:
			assert_true(per_tag.has(tag), "semente %d: o mundo tem itens '%s'" % [seed, tag])
		if per_tag.size() < 4:
			continue
		assert_lte(_mean(per_tag["junco"]["water"]), 3.0, "D-117: semente %d: juncos perto da agua (media %.1f m)" % [seed, _mean(per_tag["junco"]["water"])])
		var stone_s: float = _mean(per_tag["pedra"]["slope"])
		var stone_h: float = _mean(per_tag["pedra"]["h"])
		assert_true(stone_s >= mean_all + STONE_SLOPE_GAP or stone_h >= STONE_MIN_HEIGHT,
			"D-117: semente %d: pedras/pedregulhos mais em encostas ingremes e topos (declive medio %.1f vs itens %.1f; altura media %.2f)" % [seed, stone_s, mean_all, stone_h])
		assert_lte(_mean(per_tag["flor"]["slope"]), 8.0, "D-117: semente %d: flores em areas planas (declive medio %.1f)" % [seed, _mean(per_tag["flor"]["slope"])])
		assert_lt(_mean(per_tag["arvore"]["h"]), 0.75, "D-117: semente %d: arvores nos vales e encostas, longe dos topos (altura media %.2f)" % [seed, _mean(per_tag["arvore"]["h"])])


static func _mean(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var s: float = 0.0
	for v: Variant in arr:
		s += float(v)
	return s / float(arr.size())


func test_itens_sem_grade_com_aglomerados_e_variacao() -> void:
	var rules: Dictionary = _rule_map()
	for seed: int in SEEDS.slice(0, 3):
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var field: Object = w["field"]
		var items: Array = w["items"]
		assert_gt(items.size(), 50, "semente %d: tem itens" % seed)
		# Sem grade: posicoes nao alinhadas e coordenadas distintas.
		var xs: Dictionary = {}
		for gs: float in GRID_ALIGN:
			var aligned: int = 0
			for v: Variant in items:
				var it: Dictionary = v as Dictionary
				var fx: float = float(it["x"]) / gs
				var fz: float = float(it["z"]) / gs
				if absf(fx - roundf(fx)) < ALIGN_EPS and absf(fz - roundf(fz)) < ALIGN_EPS:
					aligned += 1
			assert_lte(float(aligned) / float(maxi(items.size(), 1)), ALIGN_MAX_SHARE,
				"D-117: semente %d: %d itens alinhados numa grade de %.1f m (sem grade)" % [seed, aligned, gs])
		for v: Variant in items:
			var it: Dictionary = v as Dictionary
			xs[snappedf(float(it["x"]), 0.01)] = true
		assert_gte(float(xs.size()) / float(maxi(items.size(), 1)), DISTINCT_SHARE, "D-117: semente %d: itens em colunas repetidas (x distintos %d de %d)" % [seed, xs.size(), items.size()])
		# Por regra: espacamento, variacao, aglomerados.
		var by_rule: Dictionary = {}
		for v: Variant in items:
			var it: Dictionary = v as Dictionary
			var rid: String = str(it.get("rule", ""))
			if not by_rule.has(rid):
				by_rule[rid] = []
			(by_rule[rid] as Array).append(it)
		var vmr_best: float = 0.0
		var vmr_rule: String = ""
		for rid: String in by_rule:
			var rule: Resource = rules.get(rid, null)
			if rule == null:
				continue
			var list: Array = by_rule[rid]
			var sp: float = float(rule.get("min_spacing"))
			var close: int = 0
			for a: int in list.size():
				var pa: Vector2 = Vector2(float(list[a]["x"]), float(list[a]["z"]))
				for b: int in range(a + 1, list.size()):
					if pa.distance_to(Vector2(float(list[b]["x"]), float(list[b]["z"]))) < sp - 0.01:
						close += 1
			assert_eq(close, 0, "semente %d: regra %s com %d pares mais perto que min_spacing %.1f" % [seed, rid, close, sp])
			if list.size() < 10:
				continue
			var sc: Array[float] = []
			var rots: Dictionary = {}
			for it: Dictionary in list:
				sc.append(float(it["scale"]) if not (it["scale"] is Vector3) else (it["scale"] as Vector3).x)
				rots[int(fposmod(rad_to_deg(float(it["rot"])), 360.0) / 10.0)] = true
			var m: float = _mean(sc)
			var var_s: float = 0.0
			for s: float in sc:
				var_s += (s - m) * (s - m)
			var cv: float = sqrt(var_s / float(sc.size())) / maxf(m, 0.0001)
			var srange: Vector2 = rule.get("scale_range")
			if srange.y > srange.x:
				assert_gte(cv, MIN_SCALE_CV, "semente %d: regra %s varia a escala (cv %.3f)" % [seed, rid, cv])
			assert_gte(rots.size(), MIN_ROTS, "semente %d: regra %s varia o giro" % [seed, rid])
			if not ("cluster" in rule) or float(rule.get("cluster")) <= 0.0:
				continue
			var vmr: float = _vmr(list, str(rule.get("terrain")), field, w)
			if vmr > vmr_best:
				vmr_best = vmr
				vmr_rule = rid
		assert_gte(vmr_best, MIN_VMR, "D-117: semente %d: aglomerados por ruido de densidade: indice de dispersao %.2f (regra %s; >= %.1f, 1 = aleatorio uniforme)" % [seed, vmr_best, vmr_rule, MIN_VMR])


## Indice de dispersao (variancia / media) das contagens em quadrados de QUADRAT m dentro do tipo
## de terreno da regra (so quadrados com >= QUADRAT_COVER do tipo).
func _vmr(list: Array, terrain: String, field: Object, w: Dictionary) -> float:
	var b: Rect2 = _bounds(w)
	var counts: Dictionary = {}
	for it: Variant in list:
		var d: Dictionary = it as Dictionary
		var key: Vector2i = Vector2i(floori((float(d["x"]) - b.position.x) / QUADRAT), floori((float(d["z"]) - b.position.y) / QUADRAT))
		counts[key] = int(counts.get(key, 0)) + 1
	var vals: Array[float] = []
	var nqx: int = int(b.size.x / QUADRAT)
	var nqz: int = int(b.size.y / QUADRAT)
	for qi: int in nqx:
		for qj: int in nqz:
			var inside: int = 0
			for a: int in 4:
				for c: int in 4:
					var x: float = b.position.x + (float(qi) + (float(a) + 0.5) / 4.0) * QUADRAT
					var z: float = b.position.y + (float(qj) + (float(c) + 0.5) / 4.0) * QUADRAT
					if str(field.call(&"type_at", x, z)) == terrain:
						inside += 1
			if float(inside) / 16.0 >= QUADRAT_COVER:
				vals.append(float(counts.get(Vector2i(qi, qj), 0)))
	if vals.size() < 10:
		return 0.0
	var m: float = _mean(vals)
	if m <= 0.0:
		return 0.0
	var v: float = 0.0
	for x: float in vals:
		v += (x - m) * (x - m)
	return v / float(vals.size()) / m


# === cor do chao =================================================================================

func test_cor_do_chao_varia_com_altura_declive_e_umidade() -> void:
	var gen: GDScript = need_script(GENERATOR)
	var w: Dictionary = _world(SEEDS[0])
	var g: Dictionary = _sample(SEEDS[0])
	if gen == null or w.is_empty() or g.is_empty() or not need_method(gen, "ground_color"):
		return
	if not _needs_relief(SEEDS[0], g):
		return
	var rock: Variant = _type_color("rocha")
	if rock == null:
		fail_test("sem a cor do tipo rocha")
		return
	var max_s: float = _num("max_walk_slope_deg", 28.0)
	var walk: PackedByteArray = g["walk"]
	var wet: PackedByteArray = g["wet"]
	var h: PackedFloat32Array = g["h"]
	var s: PackedFloat32Array = g["s"]
	var gs: PackedFloat32Array = g["gs"]
	var wd: PackedFloat32Array = g["water_dist"]
	var t: PackedStringArray = g["t"]
	var near_l: Array[float] = []
	var far_l: Array[float] = []
	var near_g: Array[float] = []
	var far_g: Array[float] = []
	var steep_r: Array[float] = []
	var flat_r: Array[float] = []
	var cliff_r: Array[float] = []
	var flat_pts: Array = []  # [h, Color] em chao plano e seco
	var grass_l: Array[float] = []
	var max_luma: float = 0.0
	var r: Resource = _rules()
	for tt: Variant in r.get("terrain_types"):
		var tr: Resource = tt as Resource
		if tr != null and bool(tr.get("walkable")):
			max_luma = maxf(max_luma, _luma(tr.get("color")))
	var too_bright: String = ""
	for k: int in range(0, walk.size(), 2):
		var p: Vector2 = Grid.pos(g, k)
		var c: Color = gen.call(&"ground_color", w, p.x, p.y)
		if walk[k] == 1:
			if _luma(c) > max_luma + COLOR_LUMA_SLACK and too_bright == "":
				too_bright = "%s luma %.3f" % [p, _luma(c)]
			var green: float = c.g / maxf(c.r + c.g + c.b, 0.0001)
			if wd[k] <= COLOR_NEAR_WATER:
				near_l.append(_luma(c))
				near_g.append(green)
			elif wd[k] >= COLOR_FAR_WATER:
				far_l.append(_luma(c))
				far_g.append(green)
				if s[k] <= COLOR_FLAT:
					flat_pts.append([h[k], c])
					if t[k] == "grama":
						grass_l.append(_luma(c))
			if s[k] >= COLOR_STEEP:
				steep_r.append(_rgb_dist(c, rock))
			elif s[k] <= COLOR_FLAT:
				flat_r.append(_rgb_dist(c, rock))
		elif wet[k] == 0 and gs[k] >= max_s + CLIFF_EXTRA:
			cliff_r.append(_rgb_dist(c, rock))
	assert_eq(too_bright, "", "D-107/D-117: chao andavel continua escuro para a leitura (luma <= tipos andaveis + %.2f): %s" % [COLOR_LUMA_SLACK, too_bright])
	for pair: Array in [[near_l, "perto da agua"], [far_l, "longe da agua"], [steep_r, "encosta"], [flat_r, "plano"], [cliff_r, "penhasco"], [flat_pts, "plano seco"]]:
		assert_gt((pair[0] as Array).size(), 10, "amostras de chao %s" % pair[1])
	if near_l.is_empty() or far_l.is_empty() or steep_r.is_empty() or flat_r.is_empty() or cliff_r.is_empty() or flat_pts.size() < 10:
		return
	assert_lt(_mean(near_l), _mean(far_l) - COLOR_MIN_GAP, "D-117: umidade: chao mais escuro perto da agua (luma %.3f perto, %.3f longe)" % [_mean(near_l), _mean(far_l)])
	assert_gt(_mean(near_g), _mean(far_g) + COLOR_GREEN_GAP, "D-117: umidade: chao mais esverdeado perto da agua (%.3f perto, %.3f longe)" % [_mean(near_g), _mean(far_g)])
	assert_lt(_mean(steep_r), _mean(flat_r) - COLOR_MIN_GAP, "D-117: declive: encosta puxa para a rocha exposta (dist. a rocha %.3f encosta, %.3f plano)" % [_mean(steep_r), _mean(flat_r)])
	assert_lte(_mean(cliff_r), COLOR_ROCK_CLIFF, "D-117: penhasco com cor de rocha exposta (dist. %.3f)" % _mean(cliff_r))
	flat_pts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var n5: int = maxi(flat_pts.size() / 5, 1)
	var lo_c: Vector3 = Vector3.ZERO
	var hi_c: Vector3 = Vector3.ZERO
	for i: int in n5:
		var cl: Color = flat_pts[i][1]
		var ch: Color = flat_pts[flat_pts.size() - 1 - i][1]
		lo_c += Vector3(cl.r, cl.g, cl.b)
		hi_c += Vector3(ch.r, ch.g, ch.b)
	assert_gte((hi_c - lo_c).length() / float(n5), COLOR_HEIGHT_GAP, "D-117: altura: cor do chao plano e seco muda entre baixadas e altos")
	var m: float = _mean(grass_l)
	var v: float = 0.0
	for x: float in grass_l:
		v += (x - m) * (x - m)
	assert_gte(sqrt(v / float(maxi(grass_l.size(), 1))), COLOR_NOISE_STD, "D-117: ruido: a grama plana e seca nao tem cor unica (desvio de luma)")


# === determinismo e consultas ====================================================================

func test_relevo_deterministico_por_semente() -> void:
	var a: Dictionary = _world(SEEDS[0])
	var a2: Dictionary = _world(SEEDS[0], true)
	var b: Dictionary = _world(SEEDS[1])
	if a.is_empty() or a2.is_empty() or b.is_empty():
		return
	var rect: Rect2 = _bounds(a)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1170
	var same: int = 0
	var diff: int = 0
	for i: int in DET_POINTS:
		var x: float = rng.randf_range(rect.position.x, rect.end.x)
		var z: float = rng.randf_range(rect.position.y, rect.end.y)
		var ha: float = _h(a["map"], x, z)
		if absf(ha - _h(a2["map"], x, z)) > 0.0001:
			same += 1
		if absf(ha - _h(b["map"], x, z)) > 0.1:
			diff += 1
	assert_eq(same, 0, "mesma semente, mesmo relevo (%d diferencas)" % same)
	assert_eq(var_to_str(a["rivers"]), var_to_str(a2["rivers"]), "mesma semente, mesmos rios")
	assert_gte(float(diff) / float(DET_POINTS), DET_DIFF_SHARE, "D-117: sementes diferentes, relevos diferentes (%d de %d pontos)" % [diff, DET_POINTS])


func test_consultas_novas_sem_alocacao() -> void:
	var w: Dictionary = _world(SEEDS[0])
	if w.is_empty():
		return
	var map: Object = w["map"]
	var b: Rect2 = _bounds(w)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 17
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 256:
		pts.append(Vector2(rng.randf_range(b.position.x, b.end.x), rng.randf_range(b.position.y, b.end.y)))
	map.call(&"get_slope_deg", 0.0, 0.0)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var t0: int = Time.get_ticks_usec()
	for i: int in QUERY_CALLS / 3:
		var p: Vector2 = pts[i & 255]
		map.call(&"get_slope_deg", p.x, p.y)
		map.call(&"get_water_level", p.x, p.y)
		map.call(&"is_visible_from", Vector3(p.x, 2.0, p.y), Vector3(p.x + CLEAR_SEG, 0.5, p.y))
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_eq(after, before, "consultas novas do TerrainMap criaram %d objetos" % (after - before))
	assert_lte(ms, QUERY_MAX_MS, "%d consultas levaram %.1f ms (> %.0f)" % [QUERY_CALLS, ms, QUERY_MAX_MS])
	if not ResourceLoader.exists(MAP_SCRIPT):
		return
	var src: String = (load(MAP_SCRIPT) as GDScript).source_code
	var bad: RegEx = RegEx.create_from_string(FORBIDDEN)
	var re: RegEx = RegEx.create_from_string("(?m)^func\\s+(\\w+)")
	var starts: Array[RegExMatch] = re.search_all(src)
	var found: int = 0
	for i: int in starts.size():
		var fname: String = starts[i].get_string(1)
		if not QUERY_FUNCS.has(fname):
			continue
		found += 1
		var end: int = starts[i + 1].get_start() if i + 1 < starts.size() else src.length()
		var body: String = src.substr(starts[i].get_start(), end - starts[i].get_start())
		for hit: RegExMatch in bad.search_all(body):
			fail_test("TerrainMap.%s() aloca: '%s'" % [fname, hit.get_string()])
	assert_eq(found, QUERY_FUNCS.size(), "TerrainMap define %s" % QUERY_FUNCS)


func test_cenarios_do_kiting_nao_assumem_chao_em_y_zero() -> void:
	# Guarda (D-117): cenario do Kiting clica no chao com "ground" [x, z] e compara posicao com
	# "approx_xz"; nunca "world" com y fixo nem "approx" de Vector3 (o chao tem relevo).
	var dir: DirAccess = DirAccess.open(SCENARIOS_DIR)
	if dir == null:
		fail_test("sem %s" % SCENARIOS_DIR)
		return
	var bad: PackedStringArray = []
	for f: String in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCENARIOS_DIR.path_join(f)))
		if not (data is Dictionary):
			bad.append("%s: JSON invalido" % f)
			continue
		for st: Variant in (data as Dictionary).get("steps", []):
			var step: Dictionary = st as Dictionary
			if step.has("world"):
				bad.append("%s: click com world (use ground [x, z])" % f)
			var e: Dictionary = step.get("expect", {}) as Dictionary
			var v: Variant = e.get("value")
			if str(e.get("op", "")) == "approx" and v is Array and (v as Array).size() == 3:
				bad.append("%s: approx em posicao 3D (use approx_xz)" % f)
	assert_eq(bad.size(), 0, "D-117: cenarios do Kiting com chao em y = 0:\n%s" % "\n".join(bad))



# === bordas sem degraus (D-117 / D-123) ==========================================================

func test_dados_das_bordas_e_da_leitura_do_relevo() -> void:
	assert_between(_num("edge_sharpness", 0.0), EDGE_SHARP.x, EDGE_SHARP.y, "edge_sharpness: expoente da afiacao das mascaras no shader (era 4 fixo)")
	assert_between(_num("edge_min_width", 0.0), EDGE_WIDTH.x, EDGE_WIDTH.y, "edge_min_width (m): transicao minima entre tipos de chao")
	assert_between(_num("relief_shade_contrast", 0.0), SHADE_CONTRAST.x, SHADE_CONTRAST.y, "relief_shade_contrast: encosta de frente / de costas para a luz do sombreado")
	assert_between(_num("relief_height_contrast", 0.0), HEIGHT_CONTRAST.x, HEIGHT_CONTRAST.y, "relief_height_contrast: topos / vales")
	assert_between(_num("min_ground_luma", 0.0), MIN_LUMA.x, MIN_LUMA.y, "min_ground_luma: chao andavel nunca mais escuro que isto")
	var r: Resource = _rules()
	if r == null or not ("relief_shade_dir" in r) or not (r.get("relief_shade_dir") is Vector3):
		fail_test("contrato D-117: %s sem relief_shade_dir (Vector3)" % RULES_DATA)
		return
	var d: Vector3 = r.get("relief_shade_dir")
	assert_almost_eq(d.length(), 1.0, 0.01, "relief_shade_dir normalizada")
	assert_between(d.y, SHADE_DIR_Y.x, SHADE_DIR_Y.y, "relief_shade_dir: luz de cima e de lado")


## Ponto (no eixo `axis`, 0 = x, 1 = z) onde o peso de `a` passa o de `b` perto de `c`, ou NAN.
func _edge_cross(gen: GDScript, w: Dictionary, a: String, b: String, c: Vector2, axis: int) -> float:
	var best: float = NAN
	var prev: float = NAN
	var t: float = -EDGE_HALF
	while t <= EDGE_HALF:
		var q: Vector2 = c + (Vector2(t, 0.0) if axis == 0 else Vector2(0.0, t))
		var ws: Dictionary = gen.call(&"blend_weights", w, q.x, q.y)
		var f: float = float(ws.get(a, 0.0)) - float(ws.get(b, 0.0))
		if not is_nan(prev) and signf(f) != signf(prev) and f != prev:
			var at: float = t - EDGE_SCAN * f / (f - prev)
			if is_nan(best) or absf(at) < absf(best):
				best = at
		prev = f
		t += EDGE_SCAN
	return best


## Largura (m) em que a fracao de `a` vai de 0,8 a 0,2 na linha por `c` (eixo `axis`).
func _edge_width(gen: GDScript, w: Dictionary, a: String, b: String, c: Vector2, axis: int) -> float:
	var hi: float = NAN
	var lo: float = NAN
	var t: float = -EDGE_HALF
	var side: float = 0.0
	var ws0: Dictionary = gen.call(&"blend_weights", w, c.x - (EDGE_HALF if axis == 0 else 0.0), c.y - (0.0 if axis == 0 else EDGE_HALF))
	var start_a: bool = float(ws0.get(a, 0.0)) >= float(ws0.get(b, 0.0))
	while t <= EDGE_HALF:
		var q: Vector2 = c + (Vector2(t, 0.0) if axis == 0 else Vector2(0.0, t))
		var ws: Dictionary = gen.call(&"blend_weights", w, q.x, q.y)
		var wa: float = float(ws.get(a, 0.0))
		var sum: float = wa + float(ws.get(b, 0.0))
		side = wa / sum if sum > 0.0001 else side
		var frac: float = side if start_a else 1.0 - side
		if is_nan(hi) and frac <= 0.8:
			hi = t
		if is_nan(lo) and frac <= 0.2:
			lo = t
		t += EDGE_SCAN
	return lo - hi if not is_nan(hi) and not is_nan(lo) else NAN


func test_bordas_entre_tipos_de_chao_sem_degraus() -> void:
	# D-123: a borda (rio/trilha/rocha/grama) segue uma curva suave, sem escada de 1 m das mascaras
	# de 1 amostra/m, e a transicao tem largura minima (nada de afiar com pow 4).
	var gen: GDScript = need_script(GENERATOR)
	var w: Dictionary = _world(SEEDS[0])
	var g: Dictionary = _sample(SEEDS[0])
	if gen == null or w.is_empty() or g.is_empty() or not need_method(gen, "blend_weights"):
		return
	var min_w: float = _num("edge_min_width", 1.0)
	var nx: int = g["nx"]
	var nz: int = g["nz"]
	var t: PackedStringArray = g["t"]
	var done: Array[Vector2] = []
	var tested: int = 0
	var passed: int = 0
	var bad: PackedStringArray = []
	for k: int in t.size():
		if done.size() >= EDGE_MAX_BORDERS:
			break
		var i: int = k % nx
		var j: int = k / nx
		if i < 4 or j < 4 or i >= nx - 4 or j >= nz - 4 or not EDGE_TYPES.has(t[k]):
			continue
		for axis: int in 2:
			var k2: int = k + (1 if axis == 0 else nx)
			if not EDGE_TYPES.has(t[k2]) or t[k2] == t[k]:
				continue
			var p: Vector2 = (Grid.pos(g, k) + Grid.pos(g, k2)) * 0.5
			if not _far_from(done, p) or done.size() >= EDGE_MAX_BORDERS:
				continue
			# Linhas de varredura ao longo de `axis`, uma a cada 0,25 m no outro eixo.
			var cross: PackedFloat32Array = PackedFloat32Array()
			var ok: bool = true
			for r: int in EDGE_ROWS:
				var off: float = (float(r) - float(EDGE_ROWS) * 0.5) * EDGE_ROW_STEP
				var c: Vector2 = p + (Vector2(0.0, off) if axis == 0 else Vector2(off, 0.0))
				var x: float = _edge_cross(gen, w, t[k], t[k2], c, axis)
				if is_nan(x):
					ok = false
					break
				cross.append(x)
			if not ok:
				continue
			done.append(p)
			tested += 1
			var worst: float = 0.0
			for r: int in range(1, cross.size() - 1):
				worst = maxf(worst, absf(cross[r + 1] - 2.0 * cross[r] + cross[r - 1]))
			var width: float = _edge_width(gen, w, t[k], t[k2], p, axis)
			if worst <= EDGE_MAX_D2 and not is_nan(width) and width >= min_w - 0.05:
				passed += 1
			elif bad.size() < 6:
				bad.append("%s|%s em %s: degrau %.2f m, transicao %.2f m" % [t[k], t[k2], p, worst, width])
	assert_gte(tested, EDGE_MIN_BORDERS, "bordas medidas entre %s (%d)" % [EDGE_TYPES, tested])
	assert_gte(float(passed) / float(maxi(tested, 1)), EDGE_PASS_SHARE,
		"D-123: bordas suaves (segunda diferenca do ponto de troca <= %.2f m a cada %.2f m; transicao >= %.1f m): %d de %d; ex.:\n%s"
		% [EDGE_MAX_D2, EDGE_ROW_STEP, min_w, passed, tested, "\n".join(bad)])


# === relevo legivel no proprio chao (D-117) =======================================================

func test_relevo_legivel_pelo_sombreado_do_chao() -> void:
	# O sombreado do relevo vai no proprio chao (ground_color), nao depende da luz da cena: vale em
	# qualquer hora do ciclo dia/noite. Encosta de frente para relief_shade_dir mais clara que a de
	# costas; topos mais claros que vales; nada andavel abaixo de min_ground_luma.
	var gen: GDScript = need_script(GENERATOR)
	var w: Dictionary = _world(SEEDS[0])
	var g: Dictionary = _sample(SEEDS[0])
	var r: Resource = _rules()
	if gen == null or w.is_empty() or g.is_empty() or r == null or not need_method(gen, "ground_color"):
		return
	if not ("relief_shade_dir" in r) or not (r.get("relief_shade_dir") is Vector3):
		fail_test("contrato D-117: %s sem relief_shade_dir" % RULES_DATA)
		return
	var sd: Vector3 = r.get("relief_shade_dir")
	var sun2: Vector2 = Vector2(sd.x, sd.z).normalized()
	var contrast: float = _num("relief_shade_contrast", 1.25)
	var hcontrast: float = _num("relief_height_contrast", 1.08)
	var min_l: float = _num("min_ground_luma", 0.04)
	var wet_d: float = _num("wet_distance", 6.0)
	var map: Object = w["map"]
	var walk: PackedByteArray = g["walk"]
	var s: PackedFloat32Array = g["s"]
	var h: PackedFloat32Array = g["h"]
	var wd: PackedFloat32Array = g["water_dist"]
	var facing: Array[float] = []
	var away: Array[float] = []
	var dry_flat: Array = []
	var n: int = 0
	var dark: int = 0
	var ex: String = ""
	for k: int in range(0, walk.size(), 2):
		if walk[k] == 0:
			continue
		var p: Vector2 = Grid.pos(g, k)
		var l: float = _luma(gen.call(&"ground_color", w, p.x, p.y))
		n += 1
		if l < min_l:
			dark += 1
			if ex == "":
				ex = "%s luma %.3f" % [p, l]
		if s[k] >= SHADE_MIN_SLOPE:
			var gx: float = (_h(map, p.x + FD, p.y) - _h(map, p.x - FD, p.y)) / (2.0 * FD)
			var gz: float = (_h(map, p.x, p.y + FD) - _h(map, p.x, p.y - FD)) / (2.0 * FD)
			var down: Vector2 = Vector2(-gx, -gz).normalized()  # para onde a encosta olha
			var a: float = down.dot(sun2)
			if a >= SHADE_ASPECT:
				facing.append(l)
			elif a <= -SHADE_ASPECT:
				away.append(l)
		elif s[k] <= SHADE_FLAT and wd[k] >= wet_d:
			dry_flat.append([h[k], l])
	assert_lte(float(dark) / float(maxi(n, 1)), 1.0 - MIN_LUMA_SHARE, "D-117/D-104: chao andavel com luma >= %.3f (ex.: %s)" % [min_l, ex])
	assert_gt(facing.size(), 20, "D-117: encostas de frente para a luz do sombreado")
	assert_gt(away.size(), 20, "D-117: encostas de costas para a luz do sombreado")
	if facing.size() > 0 and away.size() > 0:
		var ratio: float = _mean(facing) / maxf(_mean(away), 0.0001)
		assert_gte(ratio, contrast, "D-117: relevo legivel: encosta de frente %.3f / de costas %.3f = %.2f (>= %.2f)" % [_mean(facing), _mean(away), ratio, contrast])
	if dry_flat.size() < 20:
		fail_test("D-117: poucos pontos planos e secos (%d)" % dry_flat.size())
		return
	dry_flat.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var tail: int = maxi(int(float(dry_flat.size()) * SHADE_TAIL), 1)
	var lo_l: Array[float] = []
	var hi_l: Array[float] = []
	for i: int in tail:
		lo_l.append(float(dry_flat[i][1]))
		hi_l.append(float(dry_flat[dry_flat.size() - 1 - i][1]))
	var hr: float = _mean(hi_l) / maxf(_mean(lo_l), 0.0001)
	assert_gte(hr, hcontrast, "D-117: topos mais claros que vales (planos e secos): %.3f / %.3f = %.2f (>= %.2f)" % [_mean(hi_l), _mean(lo_l), hr, hcontrast])
