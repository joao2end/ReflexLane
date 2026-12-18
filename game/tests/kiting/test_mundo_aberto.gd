extends "res://tests/_support/contract_test.gd"
## D-115 (Kiting em mundo aberto), parte 1: dados e gerador do mundo.
## - O mundo (~250 x 250 m) e gerado por semente pelo gerador semantico, agora com a geometria de
##   jogo: regioes (laje, grama, trilha, rio = agua, rocha, clareira, floresta), rios que so se
##   cruzam por vaus e pontes, afloramentos/ruinas/bosques que bloqueiam, bordas naturais sem muro
##   quadrado, clareira de inicio livre; mesma semente, mesmo mundo; sementes diferentes, mundos
##   diferentes (sem layout fixo).
## - Navegacao (6 sementes): um componente andavel, nenhum corredor mais estreito que o minimo dos
##   dados, sem bolsoes pequenos atras de passagens estreitas, todo ponto perto de um ponto aberto
##   (rota de fuga), caminho atravessando o mundo em tempo limitado, consultas do TerrainMap sem
##   alocacao.
## - Tempo de geracao em dados.
## Contrato: tests/CONTRATO_mundo_aberto.md.

const Grid = preload("res://tests/_support/mundo_aberto.gd")

const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const TYPE_SCRIPT: String = "res://src/core/terrain_type.gd"
const MAP_SCRIPT: String = "res://src/core/terrain_map.gd"
const WORLD_PARAMS_DATA: String = "res://data/kiting_mundo.tres"
const WORLD_PARAMS_SCRIPT: String = "res://src/core/kiting_world_params.gd"
const PICKUPS_DATA: String = "res://data/coletaveis_kiting.tres"

const SEEDS: Array[int] = [7001, 7002, 7003, 7004, 7005, 7006]
const TIME_SEEDS: Array[int] = [7101, 7102, 7103]
const REGION_IDS: PackedStringArray = ["laje", "grama", "trilha", "agua", "rocha", "clareira", "floresta"]
const BORDER_IDS: PackedStringArray = ["rocha", "agua", "floresta"]
const OBSTACLE_KINDS: PackedStringArray = ["rocha", "ruina", "bosque"]
const CROSSING_KINDS: PackedStringArray = ["vau", "ponte"]
const WORLD_KEYS: PackedStringArray = ["seed", "start", "map", "field", "items", "blockers", "obstacles", "crossings"]
const ITEM_KEYS: PackedStringArray = ["m", "x", "z", "y", "rot", "scale"]

# --- dados ---------------------------------------------------------------------------------
const WORLD_SIDE: Vector2 = Vector2(230.0, 270.0)
const CHUNK: Vector2 = Vector2(16.0, 64.0)
const ACTIVE_R: Vector2 = Vector2(57.0, 96.0)
const BORDER_W: Vector2 = Vector2(4.0, 24.0)
const CORRIDOR: Vector2 = Vector2(2.5, 6.0)
const POCKET_NECK_MAX: float = 16.0
const POCKET_AREA: Vector2 = Vector2(100.0, 1500.0)
const ESCAPE_R: Vector2 = Vector2(2.5, 8.0)
const ESCAPE_REACH: Vector2 = Vector2(3.0, 16.0)
const START_R: Vector2 = Vector2(21.3, 32.0)
const MAX_GEN_MS_CAP: float = 4000.0
const MAX_PATH_MS_CAP: float = 16.0
const FOREST_HUE: Vector2 = Vector2(0.25, 0.55)
const FOREST_GRAY_SAT: float = 0.15
const FOREST_MAX_V: float = 0.4
const MIN_TYPE_COLOR_DIST: float = 0.03
const MIN_MARKER_LUMA_GAP: float = 0.2
const MIN_RED_HUE_GAP: float = 0.1
const SAT_COLORED: float = 0.15

# --- mundo ---------------------------------------------------------------------------------
const REGION_GRID: float = 2.0
const MIN_REGION_SHARE: float = 0.005
const MIN_WATER_SHARE: float = 0.01
const MIN_CROSSINGS: int = 2
const CROSS_SLACK: float = 1.0
const MIN_OBSTACLES: int = 15
const START_RING_OUT: float = 40.0
const MIN_START_OBSTACLES: int = 3
const MIN_BORDER_KIND_SHARE: float = 0.1
const BORDER_SCAN_STEP: float = 2.0
const BORDER_SCAN_DEPTH: float = 60.0
const MIN_BORDER_STD: float = 1.5
const MIN_BORDER_RANGE: float = 6.0
## D-117: folga da medida do declive na clareira de inicio (graus).
const START_SLOPE_TOL: float = 1.0
const MIN_WALK_DIFF: float = 0.1

# --- navegacao -----------------------------------------------------------------------------
const NAV_STEP: float = 1.0
const TOL: float = 1.0
const NOISE_COMPONENT: int = 3
const NOISE_SHARE: float = 0.0005
const PATH_PAIRS: int = 12
const PATH_MIN_DIST: float = 80.0
const PATH_ARRIVE: float = 0.5
const PATH_LEN_FACTOR: float = 2.5
const PATH_LEN_EXTRA: float = 10.0
const PATH_WORST_FACTOR: float = 3.0
const QUERY_CALLS: int = 4000
const QUERY_MAX_MS: float = 150.0
const CLEAR_SEG: float = 6.0
const QUERY_FUNCS: PackedStringArray = ["is_walkable", "get_ground_height", "is_clear", "is_cell_blocked"]
const FORBIDDEN: String = "\\.new\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.duplicate\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}"

## Mundos ja gerados (uma vez por semente) e grades da navegacao.
static var _worlds: Dictionary = {}
static var _grids: Dictionary = {}


# === helpers =====================================================================================

func _rules() -> Resource:
	if not ResourceLoader.exists(RULES_DATA):
		fail_test("contrato: falta %s" % RULES_DATA)
		return null
	return load(RULES_DATA)


func _library() -> Resource:
	if not ResourceLoader.exists(LIBRARY):
		fail_test("contrato: falta %s" % LIBRARY)
		return null
	return load(LIBRARY)


## Propriedade numerica (ou Vector2) dos dados; null (e falha) se faltar.
func _data(r: Resource, prop: String) -> Variant:
	if r == null:
		return null
	if not (prop in r):
		fail_test("contrato D-115: %s nao tem a propriedade %s" % [r.resource_path, prop])
		return null
	return r.get(prop)


func _world(seed: int, fresh: bool = false) -> Dictionary:
	if not fresh and _worlds.has(seed):
		return _worlds[seed]
	var gen: GDScript = need_script(GENERATOR)
	var rules: Resource = _rules()
	var lib: Resource = _library()
	if gen == null or rules == null or lib == null:
		return {}
	if not need_method(gen, "generate_world"):
		return {}
	var w: Variant = gen.call(&"generate_world", rules, lib, seed)
	if not (w is Dictionary):
		fail_test("contrato: generate_world deveria devolver Dictionary")
		return {}
	var d: Dictionary = w
	for k: String in WORLD_KEYS:
		if not d.has(k):
			fail_test("contrato: generate_world sem a chave '%s'" % k)
			return {}
	var map: Object = d["map"]
	for meth: String in ["is_walkable", "get_ground_height", "is_clear", "find_path", "is_cell_blocked", "get_cell_size"]:
		if not need_method(map, meth):
			return {}
	if not (d["field"] as Object).has_method(&"type_at"):
		fail_test("contrato: field sem type_at")
		return {}
	if not fresh:
		_worlds[seed] = d
	return d


func _bounds(w: Dictionary) -> Rect2:
	return (w["map"] as Object).get("bounds")


func _walk(w: Dictionary, x: float, z: float) -> bool:
	return bool((w["map"] as Object).call(&"is_walkable", x, z))


func _type(w: Dictionary, x: float, z: float) -> String:
	return str((w["field"] as Object).call(&"type_at", x, z))


## Grade de navegacao (1 m) da semente, com folga C.
func _grid(seed: int) -> Dictionary:
	if _grids.has(seed):
		return _grids[seed]
	var w: Dictionary = _world(seed)
	if w.is_empty():
		return {}
	var g: Dictionary = Grid.sample(w["map"], _bounds(w), NAV_STEP)
	g["c"] = Grid.clearance(g)
	_grids[seed] = g
	return g


static func _to_v2(p: Variant) -> Vector2:
	if p is Vector3:
		return Vector2((p as Vector3).x, (p as Vector3).z)
	if p is Vector2:
		return p
	return Vector2(INF, INF)


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)


static func _hue_gap(a: float, b: float) -> float:
	var g: float = absf(a - b)
	return minf(g, 1.0 - g)


# === dados =======================================================================================

func test_dados_do_mundo_nas_regras() -> void:
	var r: Resource = _rules()
	if r == null:
		return
	var ws: Variant = _data(r, "world_size")
	var cs: Variant = _data(r, "chunk_size")
	if ws is Vector2 and cs != null:
		var v: Vector2 = ws
		assert_between(v.x, WORLD_SIDE.x, WORLD_SIDE.y, "D-115: largura do mundo ~250 m")
		assert_between(v.y, WORLD_SIDE.x, WORLD_SIDE.y, "D-115: profundidade do mundo ~250 m")
		var c: float = float(cs)
		assert_between(c, CHUNK.x, CHUNK.y, "chunk_size (m)")
		if c > 0.0:
			assert_almost_eq(fmod(v.x / c, 1.0) * c, 0.0, 0.01, "world_size.x / chunk_size inteiro")
			assert_almost_eq(fmod(v.y / c, 1.0) * c, 0.0, 0.01, "world_size.y / chunk_size inteiro")
	elif ws != null:
		fail_test("contrato: world_size e Vector2")
	var checks: Dictionary = {
		"chunk_active_radius": ACTIVE_R, "border_width": BORDER_W, "min_corridor_width": CORRIDOR,
		"min_pocket_area": POCKET_AREA, "escape_radius": ESCAPE_R, "escape_reach": ESCAPE_REACH,
		"start_clear_radius": START_R,
	}
	for k: String in checks:
		var v: Variant = _data(r, k)
		if v != null:
			assert_between(float(v), (checks[k] as Vector2).x, (checks[k] as Vector2).y, "%s nos dados" % k)
	var neck: Variant = _data(r, "pocket_neck_width")
	var corr: Variant = _data(r, "min_corridor_width")
	if neck != null and corr != null:
		assert_between(float(neck), float(corr) + 1.0, POCKET_NECK_MAX, "pocket_neck_width em [min_corridor_width + 1; 16]")
	var gen_ms: Variant = _data(r, "max_world_generation_ms")
	if gen_ms != null:
		assert_true(float(gen_ms) > 0.0 and float(gen_ms) <= MAX_GEN_MS_CAP, "max_world_generation_ms em (0; %.0f]" % MAX_GEN_MS_CAP)
	var path_ms: Variant = _data(r, "max_path_ms")
	if path_ms != null:
		assert_true(float(path_ms) > 0.0 and float(path_ms) <= MAX_PATH_MS_CAP, "max_path_ms em (0; %.0f]" % MAX_PATH_MS_CAP)


func test_tipo_floresta_nos_dados() -> void:
	var r: Resource = _rules()
	if r == null or not ("terrain_types" in r):
		fail_test("contrato: terrain_types")
		return
	var types: Dictionary = {}
	for t: Resource in r.get("terrain_types"):
		if t != null:
			types[str(t.get("id"))] = t
	for id: String in REGION_IDS:
		assert_true(types.has(id), "D-115: tipo de terreno '%s' nos dados (rio = agua)" % id)
	if not types.has("floresta"):
		return
	var f: Resource = types["floresta"]
	var c: Color = f.get("color")
	assert_true((c.h >= FOREST_HUE.x and c.h <= FOREST_HUE.y) or c.s < FOREST_GRAY_SAT,
		"floresta: matiz verde/azul-petroleo ao luar (veio %s, h %.2f)" % [c.to_html(false), c.h])
	assert_lte(c.v, FOREST_MAX_V, "floresta escura (V <= %.1f)" % FOREST_MAX_V)
	for id: String in types:
		if id == "floresta":
			continue
		var o: Color = (types[id] as Resource).get("color")
		var dist: float = Vector3(c.r - o.r, c.g - o.g, c.b - o.b).length()
		assert_gte(dist, MIN_TYPE_COLOR_DIST, "floresta distinta de %s" % id)
	if bool(f.get("walkable")):
		for ref: Color in [Palette.TIME_ALIADO, Palette.TIME_INIMIGO, Palette.ALCANCE]:
			assert_gte(ref.get_luminance() - c.get_luminance(), MIN_MARKER_LUMA_GAP, "floresta andavel escura contra marcadores")
		if c.s >= SAT_COLORED:
			assert_gte(_hue_gap(c.h, Palette.TIME_INIMIGO.h), MIN_RED_HUE_GAP, "floresta longe do vermelho")


func test_dados_de_surgimento_dos_inimigos() -> void:
	need_script(WORLD_PARAMS_SCRIPT)
	if not ResourceLoader.exists(WORLD_PARAMS_DATA):
		fail_test("contrato D-115: falta %s (KitingWorldParams)" % WORLD_PARAMS_DATA)
		return
	var p: Resource = load(WORLD_PARAMS_DATA)
	var ring: Variant = _data(p, "spawn_ring")
	if ring is Vector2:
		var v: Vector2 = ring
		assert_between(v.x, 1.0, 6.0, "spawn_ring.x (m alem da visao)")
		assert_between(v.y, v.x + 2.0, 20.0, "spawn_ring.y")
	var f: Variant = _data(p, "spawn_path_factor")
	if f != null:
		assert_between(float(f), 1.2, 3.0, "spawn_path_factor")
	var s: Variant = _data(p, "spawn_min_spread_deg")
	if s != null:
		assert_between(float(s), 60.0, 180.0, "spawn_min_spread_deg")


func test_dados_dos_coletaveis_sem_espalhamento() -> void:
	# D-133 (substitui D-115): sem espalhamento, reaparecimento nem recall nos dados; os itens caem dos inimigos.
	if not ResourceLoader.exists(PICKUPS_DATA):
		fail_test("contrato: falta %s" % PICKUPS_DATA)
		return
	var d: Resource = load(PICKUPS_DATA)
	for f: String in ["scatter_distance", "scatter_spacing", "recall_distance", "respawn_seconds"]:
		assert_false(f in d, "D-133: o campo '%s' saiu dos dados" % f)
	assert_eq((d.get("spawns") as Array).size(), 0, "D-133: sem pontos fixos nem espalhados")


# === gerador =====================================================================================

func test_mundo_tem_o_tamanho_e_comeca_na_origem() -> void:
	var r: Resource = _rules()
	var w: Dictionary = _world(SEEDS[0])
	if w.is_empty() or r == null:
		return
	var ws: Vector2 = r.get("world_size") if "world_size" in r else Vector2.ZERO
	assert_eq(_bounds(w), Rect2(-ws * 0.5, ws), "map.bounds = world_size centrado na origem")
	assert_eq(int(w["seed"]), SEEDS[0], "seed")
	assert_true(w["start"] is Vector3 and (w["start"] as Vector3).is_equal_approx(Vector3.ZERO), "inicio na origem")
	var fr: Rect2 = (w["field"] as Object).call(&"get_rect")
	assert_true(fr.grow(0.01).encloses(_bounds(w)), "o campo de tipos cobre o mundo")


func test_regioes_rios_e_obstaculos_em_cada_semente() -> void:
	var r: Resource = _rules()
	if r == null:
		return
	var start_r: float = float(r.get("start_clear_radius")) if "start_clear_radius" in r else 21.3
	var kinds_seen: Dictionary = {}
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var b: Rect2 = _bounds(w)
		var counts: Dictionary = {}
		var n: int = 0
		var x: float = b.position.x + REGION_GRID * 0.5
		while x < b.end.x:
			var z: float = b.position.y + REGION_GRID * 0.5
			while z < b.end.y:
				var t: String = _type(w, x, z)
				counts[t] = int(counts.get(t, 0)) + 1
				n += 1
				z += REGION_GRID
			x += REGION_GRID
		for id: String in REGION_IDS:
			assert_gte(float(counts.get(id, 0)) / float(maxi(n, 1)), MIN_REGION_SHARE,
				"semente %d: regiao '%s' em >= %.1f%% do mundo" % [seed, id, MIN_REGION_SHARE * 100.0])
		assert_gte(float(counts.get("agua", 0)) / float(maxi(n, 1)), MIN_WATER_SHARE, "semente %d: tem rio" % seed)
		# Travessias.
		var crossings: Array = w["crossings"]
		assert_gte(crossings.size(), MIN_CROSSINGS, "semente %d: >= %d vaus/pontes" % [seed, MIN_CROSSINGS])
		var segs: Array = []
		for v: Variant in crossings:
			var c: Dictionary = v as Dictionary
			var kind: String = str(c.get("kind", ""))
			assert_true(CROSSING_KINDS.has(kind), "travessia vau/ponte (veio '%s')" % kind)
			kinds_seen["c_" + kind] = true
			var a: Vector2 = _to_v2(c.get("a"))
			var bb: Vector2 = _to_v2(c.get("b"))
			var mid: Vector2 = (a + bb) * 0.5
			segs.append([a, bb, float(c.get("width", 0.0))])
			assert_true(_walk(w, a.x, a.y) and _walk(w, bb.x, bb.y) and _walk(w, mid.x, mid.y),
				"semente %d: travessia %s andavel nas margens e no meio (%s -> %s)" % [seed, kind, a, bb])
			assert_true(bool((w["map"] as Object).call(&"is_clear", Vector3(a.x, 0, a.y), Vector3(bb.x, 0, bb.y))),
				"semente %d: travessia %s livre de margem a margem" % [seed, kind])
			assert_eq(_type(w, mid.x, mid.y), "agua", "semente %d: o meio da travessia %s fica sobre o rio" % [seed, kind])
		# Agua so andavel nas travessias.
		var wet: int = 0
		var ex: String = ""
		x = b.position.x + 0.5
		while x < b.end.x:
			var z2: float = b.position.y + 0.5
			while z2 < b.end.y:
				if _walk(w, x, z2) and _type(w, x, z2) == "agua":
					var ok: bool = false
					for s: Array in segs:
						if _seg_dist(Vector2(x, z2), s[0], s[1]) <= float(s[2]) * 0.5 + CROSS_SLACK:
							ok = true
							break
					if not ok:
						wet += 1
						if ex == "":
							ex = "(%.1f, %.1f)" % [x, z2]
				z2 += 1.0
			x += 1.0
		assert_eq(wet, 0, "semente %d: %d pontos de rio andaveis fora de vau/ponte (ex.: %s)" % [seed, wet, ex])
		# Obstaculos.
		var obs: Array = w["obstacles"]
		assert_gte(obs.size(), MIN_OBSTACLES, "semente %d: >= %d obstaculos" % [seed, MIN_OBSTACLES])
		var per: Dictionary = {}
		var near_start: int = 0
		var map: Object = w["map"]
		var cs: float = float(map.call(&"get_cell_size"))
		for v: Variant in obs:
			var o: Dictionary = v as Dictionary
			var kind: String = str(o.get("kind", ""))
			assert_true(OBSTACLE_KINDS.has(kind), "obstaculo rocha/ruina/bosque (veio '%s')" % kind)
			per[kind] = true
			var p: Vector2 = _to_v2(o.get("pos"))
			assert_false(_walk(w, p.x, p.y), "semente %d: centro do obstaculo %s em %s nao e andavel" % [seed, kind, p])
			assert_true(bool(map.call(&"is_cell_blocked", floori(p.x / cs), floori(p.y / cs))),
				"semente %d: obstaculo %s em %s tapa a visao" % [seed, kind, p])
			var d0: float = p.length()
			if d0 >= start_r and d0 <= START_RING_OUT:
				near_start += 1
		for k: String in OBSTACLE_KINDS:
			assert_true(per.has(k), "semente %d: tem obstaculo do tipo %s" % [seed, k])
		assert_gte(near_start, MIN_START_OBSTACLES, "semente %d: >= %d obstaculos entre %.0f e %.0f m do inicio" % [seed, MIN_START_OBSTACLES, start_r, START_RING_OUT])
	for k: String in CROSSING_KINDS:
		assert_true(kinds_seen.has("c_" + k), "nas %d sementes aparece %s" % [SEEDS.size(), k])


func test_bordas_naturais_sem_muro_quadrado() -> void:
	var r: Resource = _rules()
	if r == null or not ("border_width" in r):
		fail_test("contrato: border_width")
		return
	var bw: float = float(r.get("border_width"))
	var all_kinds: Dictionary = {}
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var b: Rect2 = _bounds(w)
		var inner: Rect2 = b.grow(-bw)
		var band: int = 0
		var walk_in_band: int = 0
		var kinds: Dictionary = {}
		var bad_type: String = ""
		var x: float = b.position.x + 0.5
		while x < b.end.x:
			var z: float = b.position.y + 0.5
			while z < b.end.y:
				if not inner.has_point(Vector2(x, z)):
					band += 1
					if _walk(w, x, z):
						walk_in_band += 1
					var t: String = _type(w, x, z)
					kinds[t] = int(kinds.get(t, 0)) + 1
					if not BORDER_IDS.has(t) and bad_type == "":
						bad_type = "%s em (%.1f, %.1f)" % [t, x, z]
				z += 1.0
			x += 1.0
		assert_eq(walk_in_band, 0, "semente %d: %d pontos andaveis a menos de %.1f m da borda" % [seed, walk_in_band, bw])
		assert_eq(bad_type, "", "semente %d: a faixa da borda e penhasco/agua funda/mata fechada (rocha/agua/floresta); achou %s" % [seed, bad_type])
		var big: int = 0
		for k: String in BORDER_IDS:
			if float(kinds.get(k, 0)) / float(maxi(band, 1)) >= MIN_BORDER_KIND_SHARE:
				big += 1
				all_kinds[k] = true
		assert_gte(big, 2, "semente %d: borda com >= 2 tipos naturais (>= 10%% cada): %s" % [seed, kinds])
		# Sem muro quadrado: a borda do andavel e irregular em cada lado.
		for side: int in 4:
			var ds: PackedFloat32Array = PackedFloat32Array()
			var along: float = BORDER_SCAN_STEP
			var span: float = b.size.x if side < 2 else b.size.y
			while along < span - BORDER_SCAN_STEP:
				var depth: float = 0.5
				var found: float = -1.0
				while depth <= BORDER_SCAN_DEPTH:
					var p: Vector2
					match side:
						0: p = Vector2(b.position.x + along, b.position.y + depth)
						1: p = Vector2(b.position.x + along, b.end.y - depth)
						2: p = Vector2(b.position.x + depth, b.position.y + along)
						_: p = Vector2(b.end.x - depth, b.position.y + along)
					if _walk(w, p.x, p.y):
						found = depth
						break
					depth += 0.5
				if found >= 0.0:
					ds.append(found)
				along += BORDER_SCAN_STEP
			if ds.size() < 10:
				fail_test("semente %d lado %d: quase nada andavel a ate %.0f m da borda" % [seed, side, BORDER_SCAN_DEPTH])
				continue
			var mean: float = 0.0
			var lo: float = INF
			var hi: float = -INF
			for d: float in ds:
				mean += d
				lo = minf(lo, d)
				hi = maxf(hi, d)
			mean /= float(ds.size())
			var var_sum: float = 0.0
			for d: float in ds:
				var_sum += (d - mean) * (d - mean)
			var sd: float = sqrt(var_sum / float(ds.size()))
			assert_gte(sd, MIN_BORDER_STD, "semente %d lado %d: borda irregular (desvio %.2f m), nao muro reto" % [seed, side, sd])
			assert_gte(hi - lo, MIN_BORDER_RANGE, "semente %d lado %d: borda irregular (amplitude %.1f m)" % [seed, side, hi - lo])
	for k: String in BORDER_IDS:
		assert_true(all_kinds.has(k), "nas %d sementes a borda usa %s" % [SEEDS.size(), k])


## D-117: a clareira de inicio e livre, andavel e suave (declive <= start_max_slope_deg dos dados),
## mas pode ter declive leve; nenhuma altura fixa (antes: chao 0).
func test_inicio_livre_e_suave() -> void:
	var r: Resource = _rules()
	if r == null or not ("start_clear_radius" in r) or not ("start_max_slope_deg" in r):
		fail_test("contrato: start_clear_radius / start_max_slope_deg (D-117)")
		return
	var rad: float = float(r.get("start_clear_radius"))
	var max_s: float = float(r.get("start_max_slope_deg"))
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var map: Object = w["map"]
		var bad: String = ""
		var x: float = -rad
		while x <= rad:
			var z: float = -rad
			while z <= rad:
				if Vector2(x, z).length() <= rad - 0.01:
					if not _walk(w, x, z) or _slope_deg(map, x, z) > max_s + START_SLOPE_TOL:
						bad = "(%.1f, %.1f)" % [x, z]
				z += 1.0
			x += 1.0
		assert_eq(bad, "", "semente %d: inicio livre ate %.1f m (andavel, declive <= %.1f graus); falhou em %s" % [seed, rad, max_s, bad])
		for key: String in ["obstacles"]:
			for v: Variant in w[key]:
				var p: Vector2 = _to_v2((v as Dictionary).get("pos"))
				assert_gt(p.length(), rad, "semente %d: obstaculo dentro da clareira de inicio (%s)" % [seed, p])
		for key: String in ["items", "blockers"]:
			for v: Variant in w[key]:
				var it: Dictionary = v as Dictionary
				var p: Vector2 = Vector2(float(it.get("x", 0.0)), float(it.get("z", 0.0)))
				if p.length() < rad - 1.0 and str(it.get("t", "")) != "ponte":
					fail_test("semente %d: %s '%s' dentro da clareira de inicio (%s)" % [seed, key, it.get("m"), p])
					break
		# D-117: relevo no resto do mundo em tests/kiting/test_relevo.gd.


## Declive do chao (graus) por diferencas centrais de 0,25 m.
static func _slope_deg(map: Object, x: float, z: float) -> float:
	var gx: float = (float(map.call(&"get_ground_height", x + 0.25, z)) - float(map.call(&"get_ground_height", x - 0.25, z))) / 0.5
	var gz: float = (float(map.call(&"get_ground_height", x, z + 0.25)) - float(map.call(&"get_ground_height", x, z - 0.25))) / 0.5
	return rad_to_deg(atan(sqrt(gx * gx + gz * gz)))


func test_itens_e_bloqueios_no_formato_da_d107() -> void:
	var w: Dictionary = _world(SEEDS[0])
	if w.is_empty():
		return
	for key: String in ["items", "blockers"]:
		var list: Array = w[key]
		assert_gt(list.size(), 0, "%s nao vazio" % key)
		for v: Variant in list:
			var it: Dictionary = v as Dictionary
			var missing: Array = []
			for k: String in ITEM_KEYS:
				if not it.has(k):
					missing.append(k)
			if not missing.is_empty():
				fail_test("%s sem %s: %s" % [key, missing, it])
				break


func test_mesma_semente_mesmo_mundo_sementes_diferentes_mundos_diferentes() -> void:
	var a: Dictionary = _world(SEEDS[0])
	var a2: Dictionary = _world(SEEDS[0], true)
	var b: Dictionary = _world(SEEDS[1])
	if a.is_empty() or a2.is_empty() or b.is_empty():
		return
	var rect: Rect2 = _bounds(a)
	var same: int = 0
	var diff_ab: int = 0
	var n: int = 0
	var x: float = rect.position.x + 1.0
	while x < rect.end.x:
		var z: float = rect.position.y + 1.0
		while z < rect.end.y:
			n += 1
			if _walk(a, x, z) != _walk(a2, x, z):
				same += 1
			if _walk(a, x, z) != _walk(b, x, z):
				diff_ab += 1
			z += 2.0
		x += 2.0
	assert_eq(same, 0, "mesma semente, mesmo andavel (%d diferencas)" % same)
	for k: String in ["items", "blockers", "obstacles", "crossings"]:
		assert_eq(var_to_str(a[k]), var_to_str(a2[k]), "mesma semente, mesmos %s" % k)
	assert_gte(float(diff_ab) / float(maxi(n, 1)), MIN_WALK_DIFF,
		"D-115: sem layout fixo: sementes %d e %d mudam o andavel em %.1f%% das amostras (>= %.0f%%)" % [SEEDS[0], SEEDS[1], 100.0 * diff_ab / maxi(n, 1), MIN_WALK_DIFF * 100.0])
	assert_ne(var_to_str(a["obstacles"]), var_to_str(b["obstacles"]), "sementes diferentes, obstaculos diferentes")


func test_tempo_de_geracao_do_mundo_nos_dados() -> void:
	var r: Resource = _rules()
	if r == null or not ("max_world_generation_ms" in r):
		fail_test("contrato: max_world_generation_ms")
		return
	if _world(TIME_SEEDS[0] + 50, true).is_empty():  # aquecimento
		return
	var times: Array[float] = []
	for s: int in TIME_SEEDS:
		var t0: int = Time.get_ticks_usec()
		if _world(s, true).is_empty():
			return
		times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	times.sort()
	var med: float = times[times.size() / 2]
	var budget: float = float(r.get("max_world_generation_ms"))
	gut.p("generate_world: %s ms; mediana %.0f; orcamento %.0f" % [times, med, budget])
	assert_lte(med, budget, "generate_world leva %.0f ms (mediana) > max_world_generation_ms %.0f (D-002)" % [med, budget])


# === navegacao (6 sementes) ======================================================================

func test_area_andavel_e_um_componente_so() -> void:
	for seed: int in SEEDS:
		var g: Dictionary = _grid(seed)
		if g.is_empty():
			return
		var walk: PackedByteArray = g["walk"]
		var comp: Dictionary = Grid.components(g, walk, false)
		var sizes: PackedInt32Array = comp["sizes"]
		var main: int = Grid.largest(sizes)
		var total: int = 0
		var others: int = 0
		var biggest_other: int = 0
		for i: int in sizes.size():
			total += sizes[i]
			if i != main:
				others += sizes[i]
				biggest_other = maxi(biggest_other, sizes[i])
		assert_gt(total, 0, "semente %d: tem chao andavel" % seed)
		assert_lt(biggest_other, NOISE_COMPONENT, "semente %d: pedaco andavel separado com %d m2 (tudo conectado)" % [seed, biggest_other])
		assert_lte(float(others) / float(maxi(total, 1)), NOISE_SHARE, "semente %d: %d amostras fora do componente principal" % [seed, others])
		var k0: int = Grid.index_of(g, Vector2(0.5, 0.5))
		assert_true(k0 >= 0 and (comp["labels"] as PackedInt32Array)[k0] == main, "semente %d: o inicio esta no componente principal" % seed)


func test_nenhum_corredor_mais_estreito_que_o_minimo() -> void:
	var r: Resource = _rules()
	if r == null or not ("min_corridor_width" in r):
		fail_test("contrato: min_corridor_width")
		return
	var half: float = float(r.get("min_corridor_width")) * 0.5
	for seed: int in SEEDS:
		var g: Dictionary = _grid(seed)
		if g.is_empty():
			return
		var walk: PackedByteArray = g["walk"]
		var q: PackedByteArray = Grid.threshold(walk, g["c"], half)
		var dq: PackedFloat32Array = Grid.distance(g, q, false)["dist"]
		var comp: Dictionary = Grid.components(g, q, true)
		var main: int = Grid.largest(comp["sizes"])
		var qm: PackedByteArray = PackedByteArray()
		qm.resize(q.size())
		var labels: PackedInt32Array = comp["labels"]
		for k: int in q.size():
			qm[k] = 1 if labels[k] == main and main >= 0 else 0
		var dm: PackedFloat32Array = Grid.distance(g, qm, false)["dist"]
		var narrow: int = 0
		var neck: int = 0
		var ex_n: String = ""
		var ex_k: String = ""
		for k: int in walk.size():
			if walk[k] == 0:
				continue
			if dq[k] > half + TOL:
				narrow += 1
				if ex_n == "":
					ex_n = str(Grid.pos(g, k))
			if dm[k] > half + TOL:
				neck += 1
				if ex_k == "":
					ex_k = str(Grid.pos(g, k))
		assert_eq(narrow, 0, "semente %d: %d pontos andaveis fora de qualquer passagem de %.1f m (ex.: %s)" % [seed, narrow, half * 2.0, ex_n])
		assert_eq(neck, 0, "semente %d: %d pontos so alcancaveis por gargalo < %.1f m (ex.: %s)" % [seed, neck, half * 2.0, ex_k])


func test_sem_bolsoes_pequenos_atras_de_passagem_estreita() -> void:
	var r: Resource = _rules()
	if r == null or not ("pocket_neck_width" in r) or not ("min_pocket_area" in r):
		fail_test("contrato: pocket_neck_width / min_pocket_area")
		return
	var half: float = float(r.get("pocket_neck_width")) * 0.5
	var min_area: float = float(r.get("min_pocket_area"))
	for seed: int in SEEDS:
		var g: Dictionary = _grid(seed)
		if g.is_empty():
			return
		var walk: PackedByteArray = g["walk"]
		var e: PackedByteArray = Grid.threshold(walk, g["c"], half)
		var comp: Dictionary = Grid.components(g, e, true)
		var sizes: PackedInt32Array = comp["sizes"]
		var labels: PackedInt32Array = comp["labels"]
		var main: int = Grid.largest(sizes)
		var near: Dictionary = Grid.distance(g, e, false)
		var dist: PackedFloat32Array = near["dist"]
		var src: PackedInt32Array = near["label"]
		var area: PackedFloat32Array = PackedFloat32Array()
		area.resize(sizes.size())
		var cell: float = float(g["step"]) * float(g["step"])
		for k: int in walk.size():
			if walk[k] == 0 or dist[k] > half + TOL or src[k] < 0:
				continue
			var lab: int = labels[src[k]]
			if lab >= 0:
				area[lab] += cell
		var small: PackedStringArray = []
		for i: int in sizes.size():
			if i == main:
				continue
			if area[i] < min_area:
				var where: Vector2 = Vector2.ZERO
				for k: int in labels.size():
					if labels[k] == i:
						where = Grid.pos(g, k)
						break
				small.append("%.0f m2 perto de %s" % [area[i], where])
		assert_eq(small.size(), 0, "semente %d: bolsoes menores que %.0f m2 atras de passagem < %.1f m: %s" % [seed, min_area, half * 2.0, ", ".join(small.slice(0, 5))])


func test_todo_ponto_perto_de_uma_rota_de_fuga() -> void:
	var r: Resource = _rules()
	if r == null or not ("escape_radius" in r) or not ("escape_reach" in r):
		fail_test("contrato: escape_radius / escape_reach")
		return
	var er: float = float(r.get("escape_radius"))
	var reach: float = float(r.get("escape_reach"))
	for seed: int in SEEDS:
		var g: Dictionary = _grid(seed)
		if g.is_empty():
			return
		var walk: PackedByteArray = g["walk"]
		var open: PackedByteArray = Grid.threshold(walk, g["c"], er)
		var geo: PackedFloat32Array = Grid.geodesic(g, open, reach + TOL)
		var bad: int = 0
		var ex: String = ""
		for k: int in walk.size():
			if walk[k] == 1 and geo[k] > reach + TOL:
				bad += 1
				if ex == "":
					ex = str(Grid.pos(g, k))
		assert_eq(bad, 0, "semente %d: %d pontos a mais de %.1f m (andando) de um ponto aberto com %.1f m livres (ex.: %s)" % [seed, bad, reach, er, ex])


func test_caminho_atravessa_o_mundo_em_tempo_limitado() -> void:
	var r: Resource = _rules()
	if r == null or not ("max_path_ms" in r):
		fail_test("contrato: max_path_ms")
		return
	var budget: float = float(r.get("max_path_ms"))
	var times: Array[float] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 115
	for seed: int in SEEDS.slice(0, 3):
		var g: Dictionary = _grid(seed)
		var w: Dictionary = _world(seed)
		if g.is_empty() or w.is_empty():
			return
		var map: Object = w["map"]
		var walk: PackedByteArray = g["walk"]
		var cells: PackedInt32Array = PackedInt32Array()
		for k: int in walk.size():
			if walk[k] == 1:
				cells.append(k)
		var pairs: int = 0
		var tries: int = 0
		while pairs < PATH_PAIRS / 3 and tries < 400:
			tries += 1
			var a: Vector2 = Grid.pos(g, cells[rng.randi() % cells.size()])
			var b: Vector2 = Grid.pos(g, cells[rng.randi() % cells.size()])
			if a.distance_to(b) < PATH_MIN_DIST:
				continue
			pairs += 1
			var out: PackedVector3Array = PackedVector3Array()
			var from: Vector3 = Vector3(a.x, 0.0, a.y)
			var to: Vector3 = Vector3(b.x, 0.0, b.y)
			var t0: int = Time.get_ticks_usec()
			var goal: Variant = map.call(&"find_path", from, to, out)
			times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
			var gv: Vector3 = goal if goal is Vector3 else Vector3(INF, 0, INF)
			assert_lte(Vector2(gv.x - b.x, gv.z - b.y).length(), PATH_ARRIVE, "semente %d: find_path chega ao destino %s (veio %s)" % [seed, b, gv])
			var pts: Array[Vector3] = [from]
			for p: Vector3 in out:
				pts.append(p)
			pts.append(gv)
			var length: float = 0.0
			var blocked: int = 0
			for i: int in pts.size() - 1:
				length += Vector2(pts[i].x - pts[i + 1].x, pts[i].z - pts[i + 1].z).length()
				if not bool(map.call(&"is_clear", pts[i], pts[i + 1])):
					blocked += 1
			assert_eq(blocked, 0, "semente %d: trechos do caminho %s -> %s atravessam bloqueio" % [seed, a, b])
			assert_lte(length, a.distance_to(b) * PATH_LEN_FACTOR + PATH_LEN_EXTRA, "semente %d: caminho %s -> %s com %.0f m (reta %.0f)" % [seed, a, b, length, a.distance_to(b)])
	assert_gte(times.size(), PATH_PAIRS, "pares de caminho testados")
	if times.is_empty():
		return
	times.sort()
	var med: float = times[times.size() / 2]
	gut.p("find_path no mundo: mediana %.2f ms, pior %.2f ms (orcamento %.1f)" % [med, times[-1], budget])
	assert_lte(med, budget, "find_path: mediana %.2f ms > max_path_ms %.1f" % [med, budget])
	assert_lte(times[-1], budget * PATH_WORST_FACTOR, "find_path: pior %.2f ms > %.0f x max_path_ms" % [times[-1], PATH_WORST_FACTOR])


func test_consultas_do_mapa_sem_alocacao() -> void:
	var w: Dictionary = _world(SEEDS[0])
	if w.is_empty():
		return
	var map: Object = w["map"]
	var b: Rect2 = _bounds(w)
	var cs: float = float(map.call(&"get_cell_size"))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in 256:
		pts.append(Vector3(rng.randf_range(b.position.x, b.end.x), 0.0, rng.randf_range(b.position.y, b.end.y)))
	var dir: Vector3 = Vector3(CLEAR_SEG, 0.0, 0.0)
	map.call(&"is_walkable", 0.0, 0.0)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var t0: int = Time.get_ticks_usec()
	for i: int in QUERY_CALLS / 4:
		var p: Vector3 = pts[i & 255]
		map.call(&"is_walkable", p.x, p.z)
		map.call(&"get_ground_height", p.x, p.z)
		map.call(&"is_clear", p, p + dir)
		map.call(&"is_cell_blocked", floori(p.x / cs), floori(p.z / cs))
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_eq(after, before, "consultas do TerrainMap criaram %d objetos" % (after - before))
	assert_lte(ms, QUERY_MAX_MS, "%d consultas levaram %.1f ms (> %.0f)" % [QUERY_CALLS, ms, QUERY_MAX_MS])
	if not ResourceLoader.exists(MAP_SCRIPT):
		return
	var src: String = (load(MAP_SCRIPT) as GDScript).source_code
	var bad: RegEx = RegEx.create_from_string(FORBIDDEN)
	var re: RegEx = RegEx.create_from_string("(?m)^func\\s+(\\w+)")
	var starts: Array[RegExMatch] = re.search_all(src)
	for i: int in starts.size():
		var fname: String = starts[i].get_string(1)
		if not QUERY_FUNCS.has(fname):
			continue
		var end: int = starts[i + 1].get_start() if i + 1 < starts.size() else src.length()
		var body: String = src.substr(starts[i].get_start(), end - starts[i].get_start())
		for hit: RegExMatch in bad.search_all(body):
			fail_test("TerrainMap.%s() aloca: '%s'" % [fname, hit.get_string()])
