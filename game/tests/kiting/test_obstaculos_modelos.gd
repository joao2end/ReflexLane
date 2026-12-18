extends "res://tests/_support/contract_test.gd"
## D-119 (obstaculos e estruturas do mundo aberto com os modelos baixados), parte 1: dados, gerador e
## montagem. Contrato: tests/CONTRATO_obstaculos_modelos.md.
## - Todo bloco que bloqueia (afloramentos, ruinas, bosques, borda, canteiros) e toda travessia (ponte,
##   vau) usa um modelo baixado (Quaternius Ultimate Nature ou Kenney Nature Kit, CC0); nada de
##   StonePiece (ilha_pedra, muro_pedra_baixo, ruina_coluna, ...). O mapeamento tipo -> modelos fica
##   nos dados (kiting.tres).
## - Variedade: >= 3 modelos por tipo, com escala e giro variados, em algumas sementes.
## - Cobertura e leitura: o visual cobre a area bloqueada, nenhuma pegada cai em ponto andavel (pontes e
##   vaus ficam de fora), altas longe do lado da camera, no chao do terreno (tambem irregular).
## - Montagem: um MultiMesh por modelo, dentro dos orcamentos de desenho/triangulos.
## Complemento (2026-12-18, pedido do usuario na captura de dia): estilo A (D-125) e nada procedural
## no mundo aberto, nem como detalhe: os cristais violeta, os juncos ao luar e os postes de runa saem
## junto com as ilhas/muros de pedra com quadrado ciano. Toda a decoracao do mundo (regras
## `world_rules` e itens do gerador) e modelo baixado de um pacote ja presente em art/vendor (Kenney
## Nature Kit ou Quaternius Ultimate Nature). Orcamento do Arena3D = o do mundo aberto depois do
## ajuste da D-117 (64 draws na tela, test_mundo_aberto_jogo).

const Obs = preload("res://tests/_support/obstaculos.gd")
const Deco = preload("res://tests/_support/decoracao.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const ARENA_NODE: String = "Arena3D"
const DECO_NODE: String = "Decoracao3D"
const MODE_API: PackedStringArray = ["get_map_bounds", "is_walkable", "get_ground_height", "get_player",
	"get_enemies", "get_fog", "get_terrain_map"]

## Sementes do gerador (as de test_mundo_aberto.gd) e as do modo (uma semente de partida + 2 extras).
const SEEDS: Array[int] = [7001, 7002, 7003, 7004, 7005, 7006]
const GEO_SEEDS: Array[int] = [7001, 7002, 7003, 7004]
const MODE_SEED: int = 1001
const MODE_SEEDS: Array[int] = [1001, 7001, 7002]

# --- dados -------------------------------------------------------------------------------------
const MIN_MODELS_PER_KEY: int = 3
## Uso nas sementes: tipos que o contrato pede >= 3 modelos diferentes desenhados.
const USED_MIN: Dictionary = {"rocha": 3, "ruina": 3, "bosque": 3, "borda_rocha": 3, "ponte": 3, "vau": 3,
	"borda_floresta": 2, "canteiro": 2}
## Variedade de escala/giro (so tipos com >= MIN_SAMPLE itens nas sementes).
const VARIETY_KEYS: PackedStringArray = ["rocha", "ruina", "bosque", "borda_rocha", "vau"]
const MIN_SAMPLE: int = 12
const MIN_SCALE_SPREAD: float = 1.3
const MIN_YAW_BINS: int = 6
const YAW_BIN: float = 30.0
const MAX_DOMINANT_SHARE: float = 0.7
const NO_MONOCULTURE_KEYS: PackedStringArray = ["rocha", "ruina", "bosque", "borda_rocha"]

# --- geometria ---------------------------------------------------------------------------------
## Folga (m) nas bordas da pegada: nenhum ponto andavel dentro da pegada encolhida disto.
const EDGE_TOL: float = 0.3
const SAMPLE: float = 0.5
## Cobertura: pontos bloqueados (grade de 1 m, ate COVER_REACH x raio do obstaculo) sob alguma pegada.
const COVER_GRID: float = 1.0
const COVER_REACH: float = 0.85
const MIN_COVER_EACH: float = 0.7
const MIN_COVER_MEAN: float = 0.85
const MIN_OBSTACLES_CHECKED: int = 10
## Chao: altura do item - altura do terreno (get_ground_height) no ponto.
const GROUND_TOL: float = 0.6
const CROSSING_TOL: float = 0.8
## Travessias: item a ate (largura / 2 + isto) do eixo a-b.
const CROSS_REACH: float = 1.5
const BRIDGE_MAX_GAP: float = 3.0
const FORD_MAX_GAP: float = 2.2

# --- camera (D-103) ----------------------------------------------------------------------------
const CAM_PITCH_DEG: float = -55.0
const CAM_YAW_DEG: float = 45.0
const VIS_H: float = 1.0
const VIS_RAY: float = 8.0
const VIS_EVERY: int = 2
const GRID: float = 1.0
const BIN: float = 4.0
const WORLD_WINDOW: float = 40.0
const MAX_OCCLUDED: float = 0.02

# --- orcamento (D-002) -------------------------------------------------------------------------
## D-117, ajuste de 2026-12-18: o limite do Arena3D na tela subiu de 48 para 64 (o mesmo de
## test_mundo_aberto_jogo); os outros limites nao mudam.
const ARENA_MAX_DRAWS: int = 64
const ARENA_MAX_TRIS: int = 120000
const DECO_MAX_DRAWS: int = 48
const DECO_MAX_TRIS: int = 150000
const MIN_ARENA_MODELS_AT_START: int = 6

static var _mode_cache: Dictionary = {}


func _world(seed: int) -> Dictionary:
	var err: Array = []
	var w: Dictionary = Obs.world(seed, err)
	if w.is_empty():
		fail_test("\n".join(PackedStringArray(err)) if not err.is_empty() else "contrato: mundo da semente %d vazio" % seed)
	return w


func _rules() -> Resource:
	var r: Resource = Obs.rules()
	if r == null:
		fail_test("contrato: falta %s" % Obs.RULES_DATA)
	return r


func _mode(seed: int) -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": seed})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in MODE_API:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(3)
	return m


# === dados: o mapeamento tipo -> modelos mora nos dados =======================================

func test_dados_mapeiam_cada_tipo_para_modelos_baixados() -> void:
	var r: Resource = _rules()
	if r == null:
		return
	if not need_prop(r, "blocker_models") or not need_prop(r, "bridge_models") or not need_prop(r, "ford_models"):
		return
	var problems: PackedStringArray = []
	var bm: Dictionary = r.get("blocker_models")
	var lists: Dictionary = {}
	for key: String in Obs.BLOCKER_KEYS:
		lists[key] = PackedStringArray(bm.get(key, PackedStringArray()))
	lists[Obs.KEY_BRIDGE] = PackedStringArray(r.get("bridge_models"))
	lists[Obs.KEY_FORD] = PackedStringArray(r.get("ford_models"))
	for key: String in lists:
		var ids: PackedStringArray = lists[key]
		var seen: Dictionary = {}
		for id: String in ids:
			seen[id] = true
		if seen.size() < MIN_MODELS_PER_KEY:
			problems.append("%s: so %d modelos diferentes nos dados (>= %d; D-119): %s" % [key, seen.size(), MIN_MODELS_PER_KEY, ids])
		for id: String in seen:
			if Obs.is_library_module(id):
				problems.append("%s: '%s' e modulo procedural da biblioteca (StonePiece etc.), nao um modelo baixado" % [key, id])
			elif Obs.source_of(id) == "":
				problems.append("%s: '%s' nao e um .glb baixado (arquivo + manifesto em assets/natureza ou assets/natureza_kenney)" % [key, id])
			elif not Obs.matches(key, id):
				problems.append("%s: '%s' fora da lista da D-119 para este tipo" % [key, id])
			if not Obs.vendor_exists(id, Deco.repo_path("")):
				problems.append("%s: '%s' sem origem nos pacotes ja baixados (%s/%s.glb ou %s/%s.fbx); nada de download novo" % [key, id, Obs.KENNEY_VENDOR, id, Obs.QUATERNIUS_VENDOR, id])
	# O jogo precisa resolver os ids (DecorationBuilder.model_mesh acha o .glb do Kenney tambem).
	var db: GDScript = need_script("res://src/core/decoration_builder.gd")
	var lib: Resource = Obs.library()
	if db != null and lib != null:
		for key: String in lists:
			for id: String in lists[key]:
				var mesh: Variant = db.call(&"model_mesh", id, lib)
				if not (mesh is ArrayMesh) or (mesh as ArrayMesh).get_surface_count() == 0:
					problems.append("%s: DecorationBuilder.model_mesh('%s') nao acha o modelo (assets/natureza_kenney tambem)" % [key, id])
	# O bloco de dados antigo (um modelo so) sai: as listas novas mandam.
	for old: String in ["bridge_model", "ford_model"]:
		if old in r and str(r.get(old)) != "":
			problems.append("%s = '%s': saiu (usa %ss, lista de modelos baixados)" % [old, r.get(old), old])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_ruinas_decorativas_so_com_estatuas_baixadas() -> void:
	# A regra de decoracao "ruinas" (laje) trocava ruina_coluna/ruina_arco (StonePiece): agora estatuas.
	var r: Resource = _rules()
	if r == null or not need_prop(r, "world_rules"):
		return
	var found: bool = false
	for ru: Resource in r.get("world_rules"):
		if ru == null or str(ru.get("id")) != "ruinas":
			continue
		found = true
		var ids: PackedStringArray = ru.get("assets")
		var seen: Dictionary = {}
		for id: String in ids:
			seen[id] = true
			assert_true(Obs.source_of(id) != "" and Obs.matches(Obs.KEY_RUIN, id),
				"regra 'ruinas': '%s' deveria ser ruina_lavrada_* (D-153) ou stone_* baixado" % id)
		assert_gte(seen.size(), MIN_MODELS_PER_KEY, "regra 'ruinas': >= %d modelos diferentes" % MIN_MODELS_PER_KEY)
	assert_true(found, "regra de decoracao 'ruinas' continua existindo (ruinas visiveis)")


func test_regras_do_mundo_so_com_modelos_baixados() -> void:
	# Complemento (2026-12-18): toda regra de decoracao do mundo aberto (`world_rules`) so tem modelos
	# baixados (Quaternius/Kenney, de art/vendor). Saem cristal_violeta, junco (ao luar), poste_runa,
	# ruina_coluna/arco e qualquer outro modulo procedural da biblioteca, mesmo como detalhe pequeno.
	var r: Resource = _rules()
	if r == null or not need_prop(r, "world_rules"):
		return
	var problems: PackedStringArray = []
	var rules_n: int = 0
	for ru: Resource in r.get("world_rules"):
		if ru == null:
			continue
		rules_n += 1
		var rid: String = str(ru.get("id"))
		for id: String in PackedStringArray(ru.get("assets")):
			if Obs.FORBIDDEN_PROCEDURAL.has(id) or Obs.is_library_module(id):
				problems.append("regra '%s': '%s' e procedural (biblioteca/StonePiece); so modelos baixados no mundo aberto" % [rid, id])
			elif Obs.source_of(id) == "":
				problems.append("regra '%s': '%s' nao e .glb baixado importado (assets/natureza ou assets/natureza_kenney)" % [rid, id])
			elif not Obs.vendor_exists(id, Deco.repo_path("")):
				problems.append("regra '%s': '%s' sem origem em %s nem %s" % [rid, id, Obs.KENNEY_VENDOR, Obs.QUATERNIUS_VENDOR])
	assert_gt(rules_n, 0, "contrato: world_rules com regras")
	var uniq: Dictionary = {}
	for p: String in problems:
		uniq[p] = true
	assert_eq(uniq.size(), 0, "\n".join(PackedStringArray(uniq.keys())))


func test_travessias_sao_modulos_com_etiqueta_ponte() -> void:
	# Os testes travados de decoracao isentam da regra "nada em ponto andavel" os ids de AssetModule com a
	# etiqueta ponte (test_decoracao_kiting._bridge_ids): os modelos novos de pontes e vaus entram la.
	var r: Resource = _rules()
	if r == null or not need_prop(r, "assets") or not need_prop(r, "bridge_models") or not need_prop(r, "ford_models"):
		return
	var tagged: Dictionary = {}
	for a: Resource in r.get("assets"):
		if a != null and (a.get("tags") as PackedStringArray).has("ponte"):
			tagged[str(a.get("id"))] = true
	var need: PackedStringArray = PackedStringArray(r.get("bridge_models")) + PackedStringArray(r.get("ford_models"))
	for id: String in need:
		assert_true(tagged.has(id), "'%s' (ponte/vau) precisa de AssetModule com a etiqueta ponte nos dados" % id)


# === gerador: nada procedural, so modelos baixados ============================================

func test_nenhum_bloco_procedural_no_mundo_aberto() -> void:
	var problems: PackedStringArray = []
	for s: int in GEO_SEEDS:
		var w: Dictionary = _world(s)
		if w.is_empty():
			return
		var cats: Dictionary = Obs.by_category(w)
		for key: String in cats:
			for it: Dictionary in cats[key]:
				var id: String = str(it["m"])
				if problems.size() > 12:
					break
				if Obs.is_library_module(id) or Obs.FORBIDDEN_PROCEDURAL.has(id):
					problems.append("semente %d, %s: '%s' e procedural (StonePiece/biblioteca)" % [s, key, id])
				elif Obs.source_of(id) == "":
					problems.append("semente %d, %s: '%s' nao e um modelo baixado" % [s, key, id])
				elif Obs.ALLOWED.has(key) and not Obs.matches(key, id):
					problems.append("semente %d, %s: '%s' fora da lista da D-119" % [s, key, id])
		# Toda a decoracao: baixada. Complemento (2026-12-18): nem cristais violeta, nem juncos ao luar,
		# nem postes de runa (o usuario marcou os cristais roxos e os pontinhos ciano na captura).
		for v: Variant in w["items"]:
			var it2: Dictionary = v
			var id2: String = str(it2["m"])
			if Obs.FORBIDDEN_PROCEDURAL.has(id2) or Obs.is_library_module(id2):
				problems.append("semente %d: decoracao procedural '%s' (estilo B/biblioteca; so modelos baixados no mundo aberto)" % [s, id2])
			elif Obs.source_of(id2) == "":
				problems.append("semente %d: decoracao com modelo desconhecido '%s'" % [s, id2])
	var uniq: Dictionary = {}
	for p: String in problems:
		uniq[p] = true
	assert_eq(uniq.size(), 0, "\n".join(PackedStringArray(uniq.keys().slice(0, 12))))


func test_variedade_de_modelos_escala_e_giro_por_tipo() -> void:
	var used: Dictionary = {}
	var scales: Dictionary = {}
	var yaws: Dictionary = {}
	var counts: Dictionary = {}
	var per_model: Dictionary = {}
	for s: int in SEEDS:
		var w: Dictionary = _world(s)
		if w.is_empty():
			return
		var cats: Dictionary = Obs.by_category(w)
		for key: String in cats:
			for it: Dictionary in cats[key]:
				var id: String = str(it["m"])
				if not used.has(key):
					used[key] = {}
					scales[key] = Vector2(INF, 0.0)
					yaws[key] = {}
					counts[key] = 0
					per_model[key] = {}
				(used[key] as Dictionary)[id] = true
				counts[key] = int(counts[key]) + 1
				(per_model[key] as Dictionary)[id] = int((per_model[key] as Dictionary).get(id, 0)) + 1
				var sc: float = float(it.get("scale", 1.0))
				var cur: Vector2 = scales[key]
				scales[key] = Vector2(minf(cur.x, sc), maxf(cur.y, sc))
				(yaws[key] as Dictionary)[floori(fposmod(float(it.get("rot", 0.0)), 360.0) / YAW_BIN)] = true
	var problems: PackedStringArray = []
	for key: String in USED_MIN:
		var n: int = (used.get(key, {}) as Dictionary).size()
		if n < int(USED_MIN[key]):
			problems.append("%s: so %d modelos diferentes desenhados em %d sementes (>= %d): %s" % [key, n, SEEDS.size(), USED_MIN[key], (used.get(key, {}) as Dictionary).keys()])
	for key: String in VARIETY_KEYS:
		if int(counts.get(key, 0)) < MIN_SAMPLE:
			problems.append("%s: so %d itens nas sementes (>= %d para medir variedade)" % [key, int(counts.get(key, 0)), MIN_SAMPLE])
			continue
		var sp: Vector2 = scales[key]
		if sp.y / maxf(sp.x, 0.0001) < MIN_SCALE_SPREAD:
			problems.append("%s: escala %.2f..%.2f varia pouco (max/min >= %.1f)" % [key, sp.x, sp.y, MIN_SCALE_SPREAD])
		if (yaws[key] as Dictionary).size() < MIN_YAW_BINS:
			problems.append("%s: giros em so %d faixas de %.0f graus (>= %d)" % [key, (yaws[key] as Dictionary).size(), YAW_BIN, MIN_YAW_BINS])
	for key: String in NO_MONOCULTURE_KEYS:
		var total: int = int(counts.get(key, 0))
		for id: Variant in per_model.get(key, {}):
			var share: float = float((per_model[key] as Dictionary)[id]) / float(maxi(total, 1))
			if total >= MIN_SAMPLE and share > MAX_DOMINANT_SHARE:
				problems.append("%s: '%s' e %.0f%% dos itens (monocultura; <= %.0f%%)" % [key, id, share * 100.0, MAX_DOMINANT_SHARE * 100.0])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_pegada_dos_modelos_nunca_em_ponto_andavel() -> void:
	# Blocos (e a decoracao de ruinas) nao ficam sobre ponto andavel. Pontes e vaus ficam de fora (estao
	# sobre as celulas andaveis da travessia, por projeto). Folga EDGE_TOL nas bordas da pegada.
	var bad: PackedStringArray = []
	var checked: int = 0
	for s: int in GEO_SEEDS:
		var w: Dictionary = _world(s)
		if w.is_empty():
			return
		var map: Object = w["map"]
		var list: Array = []
		for v: Variant in w["blockers"]:
			list.append(v)
		for v: Variant in w["items"]:
			if str((v as Dictionary).get("rule", "")) == "ruinas":
				list.append(v)
		for v: Variant in list:
			var it: Dictionary = v
			var id: String = str(it["m"])
			var b: Dictionary = Obs.box(id)
			if not bool(b["ok"]):
				if bad.size() < 8:
					bad.append("semente %d: modelo '%s' nao carrega (nao ha caixa)" % [s, id])
				continue
			checked += 1
			var aabb: AABB = b["aabb"]
			var r: Rect2 = Obs.bounds_xz(it, aabb)
			var x: float = r.position.x + SAMPLE * 0.5
			var hit: bool = false
			while x < r.end.x and not hit:
				var z: float = r.position.y + SAMPLE * 0.5
				while z < r.end.y and not hit:
					if Obs.in_footprint(it, aabb, Vector2(x, z), EDGE_TOL) and bool(map.call(&"is_walkable", x, z)):
						hit = true
						if bad.size() < 8:
							bad.append("semente %d: '%s' (%s, escala %.2f) cobre o ponto andavel (%.1f, %.1f)" % [s, id, str(it.get("rule", "")), float(it["scale"]), x, z])
					z += SAMPLE
				x += SAMPLE
	assert_gt(checked, 0, "algum bloco verificado")
	assert_eq(bad.size(), 0, "pegadas em ponto andavel:\n" + "\n".join(bad))


func test_visual_cobre_a_area_bloqueada_de_cada_obstaculo() -> void:
	var per_seed_mean: Array[float] = []
	var problems: PackedStringArray = []
	for s: int in GEO_SEEDS:
		var w: Dictionary = _world(s)
		if w.is_empty():
			return
		var map: Object = w["map"]
		# Pegadas das estruturas (blocos + itens baixados altos) em um indice por celula de 8 m.
		var idx: Dictionary = {}
		var all: Array = []
		for v: Variant in w["blockers"]:
			all.append(v)
		for v: Variant in w["items"]:
			var it0: Dictionary = v
			var rule: String = str(it0.get("rule", ""))
			if rule == Obs.KEY_BRIDGE or rule == Obs.KEY_FORD:
				continue
			var b0: Dictionary = Obs.box(str(it0["m"]))
			if bool(b0["ok"]) and Obs.height_of(it0, b0["aabb"]) >= Obs.MIN_COVER_HEIGHT and Obs.source_of(str(it0["m"])) != "":
				all.append(v)
		for v: Variant in all:
			var it: Dictionary = v
			var b: Dictionary = Obs.box(str(it["m"]))
			if not bool(b["ok"]):
				continue
			var r: Rect2 = Obs.bounds_xz(it, b["aabb"])
			for cx: int in range(floori(r.position.x / 8.0), floori(r.end.x / 8.0) + 1):
				for cz: int in range(floori(r.position.y / 8.0), floori(r.end.y / 8.0) + 1):
					var k: Vector2i = Vector2i(cx, cz)
					if not idx.has(k):
						idx[k] = []
					(idx[k] as Array).append(it)
		var sum: float = 0.0
		var n: int = 0
		for ov: Variant in w["obstacles"]:
			var ob: Dictionary = ov
			var pos: Vector3 = ob["pos"]
			var rad: float = float(ob["radius"]) * COVER_REACH
			var blocked: int = 0
			var covered: int = 0
			var x: float = pos.x - rad
			while x <= pos.x + rad:
				var z: float = pos.z - rad
				while z <= pos.z + rad:
					if Vector2(x - pos.x, z - pos.z).length() <= rad and not bool(map.call(&"is_walkable", x, z)):
						blocked += 1
						var ok: bool = false
						for iv: Variant in idx.get(Vector2i(floori(x / 8.0), floori(z / 8.0)), []):
							var it2: Dictionary = iv
							var b2: Dictionary = Obs.box(str(it2["m"]))
							if Obs.in_footprint(it2, b2["aabb"], Vector2(x, z), 0.0):
								ok = true
								break
						if ok:
							covered += 1
					z += COVER_GRID
				x += COVER_GRID
			if blocked < 4:
				continue
			n += 1
			var frac: float = float(covered) / float(blocked)
			sum += frac
			if frac < MIN_COVER_EACH:
				problems.append("semente %d: %s em (%.0f, %.0f) r=%.1f: so %.0f%% das %d celulas bloqueadas sob algum modelo (>= %.0f%%)" % [s, ob["kind"], pos.x, pos.z, float(ob["radius"]), frac * 100.0, blocked, MIN_COVER_EACH * 100.0])
		assert_gte(n, MIN_OBSTACLES_CHECKED, "semente %d: >= %d obstaculos com area bloqueada medida" % [s, MIN_OBSTACLES_CHECKED])
		per_seed_mean.append(sum / float(maxi(n, 1)))
		assert_gte(sum / float(maxi(n, 1)), MIN_COVER_MEAN, "semente %d: cobertura media %.0f%% (>= %.0f%%)" % [s, 100.0 * sum / float(maxi(n, 1)), MIN_COVER_MEAN * 100.0])
	assert_eq(problems.size(), 0, "obstaculos mal cobertos:\n" + "\n".join(PackedStringArray(problems.slice(0, 10))))


func test_modelos_no_chao_do_terreno() -> void:
	# D-117 (relevo): o modelo assenta na altura do terreno do ponto (get_ground_height), nao em y fixo.
	var bad: PackedStringArray = []
	for s: int in GEO_SEEDS:
		var w: Dictionary = _world(s)
		if w.is_empty():
			return
		var map: Object = w["map"]
		var cats: Dictionary = Obs.by_category(w)
		for key: String in cats:
			var tol: float = CROSSING_TOL if (key == Obs.KEY_BRIDGE or key == Obs.KEY_FORD) else GROUND_TOL
			for it: Dictionary in cats[key]:
				var h: float = float(map.call(&"get_ground_height", float(it["x"]), float(it["z"])))
				if absf(float(it["y"]) - h) > tol and bad.size() < 8:
					bad.append("semente %d, %s '%s' em (%.1f, %.1f): y = %.2f, terreno %.2f (+-%.1f)" % [s, key, it["m"], it["x"], it["z"], float(it["y"]), h, tol])
	assert_eq(bad.size(), 0, "\n".join(bad))


func test_pontes_e_vaus_cobrem_a_travessia_com_modelos() -> void:
	var bad: PackedStringArray = []
	var seen_kinds: Dictionary = {}
	for s: int in GEO_SEEDS:
		var w: Dictionary = _world(s)
		if w.is_empty():
			return
		var cats: Dictionary = Obs.by_category(w)
		for cv: Variant in w["crossings"]:
			var c: Dictionary = cv
			var kind: String = str(c["kind"])
			seen_kinds[kind] = true
			var a: Vector3 = c["a"]
			var b: Vector3 = c["b"]
			var a2: Vector2 = Vector2(a.x, a.z)
			var b2: Vector2 = Vector2(b.x, b.z)
			var length: float = a2.distance_to(b2)
			var reach: float = float(c["width"]) * 0.5 + CROSS_REACH
			var ts: Array[float] = []
			for v: Variant in cats.get(kind, []):
				var it: Dictionary = v
				var p: Vector2 = Vector2(float(it["x"]), float(it["z"]))
				if Geometry2D.get_closest_point_to_segment(p, a2, b2).distance_to(p) <= reach:
					ts.append((p - a2).dot((b2 - a2).normalized()))
			ts.sort()
			if ts.is_empty():
				bad.append("semente %d: %s de (%.0f, %.0f) a (%.0f, %.0f) sem nenhum modelo de %s" % [s, kind, a.x, a.z, b.x, b.z, kind])
				continue
			var gap: float = maxf(ts[0], length - ts[ts.size() - 1])
			for i: int in range(1, ts.size()):
				gap = maxf(gap, ts[i] - ts[i - 1])
			var limit: float = BRIDGE_MAX_GAP if kind == "ponte" else FORD_MAX_GAP
			if gap > limit:
				bad.append("semente %d: %s de (%.0f, %.0f) a (%.0f, %.0f) (%.1f m) com vao de %.1f m sem modelo (<= %.1f)" % [s, kind, a.x, a.z, b.x, b.z, length, gap, limit])
	assert_true(seen_kinds.has("ponte") and seen_kinds.has("vau"), "pre-condicao: pontes e vaus nas sementes")
	assert_eq(bad.size(), 0, "\n".join(bad.slice(0, 8)))


# === modo: o que e desenhado ==================================================================

## D-129: "modelo@bloco" de cada par (bloco, modelo) desenhado por mais de uma MultiMeshInstance3D.
static func _same_model_same_chunk(root: Node, b: Rect2, cs: float) -> Array:
	var seen: Dictionary = {}
	var dups: Dictionary = {}
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh == null:
			continue
		var mine: Dictionary = {}
		for i: int in mmi.multimesh.instance_count:
			var o: Vector3 = (mmi.global_transform * Deco.mm_xform(mmi.multimesh, i)).origin
			mine["%s@%d,%d" % [Deco.model_of(mmi), floori((o.x - b.position.x) / cs), floori((o.z - b.position.y) / cs)]] = true
		for k: Variant in mine:
			if seen.has(k):
				dups[k] = true
			seen[k] = true
	return dups.keys()


## Monta o modo da semente e guarda os dados pedidos (nos liberados com o teste; so dados ficam).
func _mode_data(seed: int) -> Dictionary:
	if _mode_cache.has(seed):
		return _mode_cache[seed]
	var m: Node = await _mode(seed)
	if m == null:
		return {}
	var arena: Node3D = m.get_node_or_null(ARENA_NODE) as Node3D
	var deco: Node3D = m.get_node_or_null(DECO_NODE) as Node3D
	if arena == null or deco == null:
		fail_test("contrato: o modo precisa de %s e %s" % [ARENA_NODE, DECO_NODE])
		return {}
	# D-129: todos os blocos ficam montados (os inativos escondidos), uma MultiMesh por modelo em cada
	# bloco; draws contam so o que toca o frustum da camera, nos ate pares (bloco, modelo) + blocos + raiz.
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	var b: Rect2 = m.call(&"get_map_bounds")
	var cs: float = float(m.call(&"get_chunk_size"))
	var chunks: int = Deco.chunk_count(b, cs)
	var d: Dictionary = {"arena_mmi": [], "arena_mesh": 0, "deco_mmi": [], "arena_nodes": 0, "deco_nodes": 0,
		"arena_draws": Deco.draws_in_view(arena, cam), "arena_tris": Deco.triangle_count(arena),
		"deco_draws": Deco.draws_in_view(deco, cam), "deco_tris": Deco.triangle_count(deco),
		"arena_max_nodes": Deco.chunk_model_pairs(arena, b, cs) + chunks + 1,
		"deco_max_nodes": Deco.chunk_model_pairs(deco, b, cs) + chunks + 1,
		"deco_max_mmi": Deco.chunk_model_pairs(deco, b, cs),
		"arena_dups": _same_model_same_chunk(arena, b, cs), "deco_dups": _same_model_same_chunk(deco, b, cs)}
	for n: Node in arena.find_children("*", "MultiMeshInstance3D", true, false):
		if (n as Node3D).is_visible_in_tree():
			(d["arena_mmi"] as Array).append(Deco.model_of(n))
	for n: Node in deco.find_children("*", "MultiMeshInstance3D", true, false):
		if (n as Node3D).is_visible_in_tree():
			(d["deco_mmi"] as Array).append(Deco.model_of(n))
	d["arena_mesh"] = arena.find_children("*", "MeshInstance3D", true, false).size()
	d["arena_nodes"] = arena.find_children("*", "Node", true, false).size()
	d["deco_nodes"] = deco.find_children("*", "Node", true, false).size()
	_mode_cache[seed] = d
	return d


func test_arena_e_decoracao_montadas_so_com_modelos_baixados() -> void:
	var problems: PackedStringArray = []
	for s: int in MODE_SEEDS:
		var d: Dictionary = await _mode_data(s)
		if d.is_empty():
			return
		# D-129: uma MultiMesh por modelo EM CADA BLOCO (antes: uma por modelo no mundo, refeita a cada troca).
		for k: Variant in d["arena_dups"]:
			problems.append("semente %d: dois MultiMesh do mesmo modelo no mesmo bloco em Arena3D (%s; D-002/D-129)" % [s, k])
		for k: Variant in d["deco_dups"]:
			problems.append("semente %d: dois MultiMesh do mesmo modelo no mesmo bloco em Decoracao3D (%s)" % [s, k])
		var arena_ids: Dictionary = {}
		for id: String in d["arena_mmi"]:
			arena_ids[id] = true
			if Obs.is_library_module(id) or Obs.source_of(id) == "":
				problems.append("semente %d: Arena3D desenha '%s', que nao e um modelo baixado" % [s, id])
		assert_eq(int(d["arena_mesh"]), 0, "semente %d: Arena3D sem MeshInstance3D (blocos procedurais saem; so MultiMesh de modelos)" % s)
		assert_gte(arena_ids.size(), MIN_ARENA_MODELS_AT_START, "semente %d: Arena3D mostra >= %d modelos diferentes no inicio (variedade visivel); tem %s" % [s, MIN_ARENA_MODELS_AT_START, arena_ids.keys()])
		var deco_ids: Dictionary = {}
		for id: String in d["deco_mmi"]:
			deco_ids[id] = true
			if Obs.FORBIDDEN_PROCEDURAL.has(id) or Obs.is_library_module(id):
				problems.append("semente %d: Decoracao3D desenha '%s' (procedural do estilo B; complemento da D-119)" % [s, id])
			elif Obs.source_of(id) == "":
				problems.append("semente %d: Decoracao3D desenha '%s', que nao e um modelo baixado" % [s, id])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_orcamento_com_os_modelos_baixados_em_varias_sementes() -> void:
	# Mesmos limites de test_mundo_aberto_jogo (D-002, D-129: nos por par bloco-modelo, draws na tela).
	var problems: PackedStringArray = []
	for s: int in MODE_SEEDS:
		var d: Dictionary = await _mode_data(s)
		if d.is_empty():
			return
		if int(d["arena_nodes"]) > int(d["arena_max_nodes"]):
			problems.append("semente %d: Arena3D %d nos (> %d)" % [s, d["arena_nodes"], d["arena_max_nodes"]])
		if int(d["arena_draws"]) > ARENA_MAX_DRAWS:
			problems.append("semente %d: Arena3D %d draws na tela (> %d; menos sombras ou menos superficies por modelo)" % [s, d["arena_draws"], ARENA_MAX_DRAWS])
		if int(d["arena_tris"]) > ARENA_MAX_TRIS:
			problems.append("semente %d: Arena3D %d triangulos (> %d)" % [s, d["arena_tris"], ARENA_MAX_TRIS])
		if int(d["deco_nodes"]) > int(d["deco_max_nodes"]):
			problems.append("semente %d: Decoracao3D %d nos (> %d)" % [s, d["deco_nodes"], d["deco_max_nodes"]])
		if (d["deco_mmi"] as Array).size() > int(d["deco_max_mmi"]):
			problems.append("semente %d: Decoracao3D %d MultiMesh (> %d pares bloco-modelo)" % [s, (d["deco_mmi"] as Array).size(), d["deco_max_mmi"]])
		if int(d["deco_draws"]) > DECO_MAX_DRAWS:
			problems.append("semente %d: Decoracao3D %d draws na tela (> %d)" % [s, d["deco_draws"], DECO_MAX_DRAWS])
		if int(d["deco_tris"]) > DECO_MAX_TRIS:
			problems.append("semente %d: Decoracao3D %d triangulos (> %d)" % [s, d["deco_tris"], DECO_MAX_TRIS])
	assert_eq(problems.size(), 0, "\n".join(problems))
	assert_true(ResourceLoader.exists("res://tests/perf/perf_kiting_mapa.tscn"), "cenario de perf do mapa do Kiting (passo manual: perf.ps1 -Name kiting_mapa)")


func test_estruturas_altas_nao_tapam_a_visao_da_camera() -> void:
	# D-101/D-103: coisas altas so longe do lado da camera (+X/+Z) de cada ponto andavel. Mede Arena3D +
	# Decoracao3D juntas (os modelos novos de rocha, estatua, arvore e penhasco sao mais altos que as ilhas).
	var m: Node = await _mode(MODE_SEED)
	if m == null:
		return
	var arena: Node3D = m.get_node_or_null(ARENA_NODE) as Node3D
	var deco: Node3D = m.get_node_or_null(DECO_NODE) as Node3D
	if arena == null or deco == null:
		fail_test("contrato: %s e %s" % [ARENA_NODE, DECO_NODE])
		return
	var tris: Array[Dictionary] = Deco.triangles(arena)
	tris.append_array(Deco.triangles(deco))
	var bins: Dictionary = Deco.bins(tris, BIN)
	var dir: Vector3 = Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH_DEG), deg_to_rad(CAM_YAW_DEG), 0.0)).z.normalized()
	var total: int = 0
	var blocked: int = 0
	var example: String = ""
	var k: int = 0
	for i: int in int(WORLD_WINDOW * 2.0 / GRID):
		for j: int in int(WORLD_WINDOW * 2.0 / GRID):
			var x: float = -WORLD_WINDOW + (float(i) + 0.5) * GRID
			var z: float = -WORLD_WINDOW + (float(j) + 0.5) * GRID
			if not bool(m.call(&"is_walkable", x, z)):
				continue
			k += 1
			if k % VIS_EVERY != 0:
				continue
			total += 1
			var from: Vector3 = Vector3(x, VIS_H + float(m.call(&"get_ground_height", x, z)), z)
			if Deco.segment_blocked(tris, bins, BIN, from, from + dir * VIS_RAY):
				blocked += 1
				if example == "":
					example = str(from)
	assert_gt(total, 0)
	assert_lte(float(blocked) / float(maxi(total, 1)), MAX_OCCLUDED,
		"D-119: estruturas escondem %d de %d pontos andaveis da camera (ex.: %s; <= %.0f%%); altas so longe de +X/+Z" % [blocked, total, example, MAX_OCCLUDED * 100.0])
