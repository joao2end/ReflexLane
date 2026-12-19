extends "res://tests/_support/contract_test.gd"
## D-161: dados dos eventos da partida (res://data/eventos.tres) e o sorteio puro por semente.
## Os 7 eventos de mapa e a Noite de Lua Cheia, numeros em dados com faixas, modelos com assets
## do projeto (sem neon), 4-6 eventos por partida, tetos por tipo, lua cheia e circulo dourado
## pela semente (deterministico).
## Contrato: tests/CONTRATO_eventos_d161.md (§2).

const E := preload("res://tests/_support/eventos_d161.gd")
const SEEDS: int = 400
const FREQ_TOL: float = 0.08


func _p() -> Resource:
	var s: GDScript = need_script(E.PARAMS_SCRIPT)
	if s == null:
		return null
	if not ResourceLoader.exists(E.PARAMS):
		fail_test("contrato D-161: falta %s" % E.PARAMS)
		return null
	var p: Resource = load(E.PARAMS)
	if p == null or p.get_script() != s:
		fail_test("contrato D-161: %s usa o script %s" % [E.PARAMS, E.PARAMS_SCRIPT])
		return null
	return p


func _num(p: Object, prop: String) -> float:
	return num(p, prop)


func _def(p: Resource, id: String) -> Resource:
	if not need_method(p, "get_event"):
		return null
	var d: Resource = p.call(&"get_event", id) as Resource
	if d == null:
		fail_test("contrato D-161: get_event('%s') existe" % id)
	return d


func _draw(p: Resource, seed: int) -> Dictionary:
	if not need_method(p, "draw_match"):
		return {}
	var r: Variant = p.call(&"draw_match", seed)
	if not (r is Dictionary):
		fail_test("contrato D-161: draw_match(seed) devolve Dictionary")
		return {}
	var d: Dictionary = r as Dictionary
	for k: String in ["kinds", "golden", "full_moon"]:
		if not d.has(k):
			fail_test("contrato D-161: draw_match traz '%s' (tem %s)" % [k, d.keys()])
			return {}
	return d


# === estrutura =================================================================================

func test_recurso_e_get_default() -> void:
	var p: Resource = _p()
	if p == null:
		return
	var s: GDScript = p.get_script() as GDScript
	assert_true(s.get_global_name() == &"MapEventsParams", "class_name MapEventsParams")
	assert_true(s.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "get_default"),
		"static func get_default()")
	var d: Object = s.call(&"get_default") as Object
	assert_not_null(d, "get_default() devolve os dados")
	assert_true(need_script(E.DEF_SCRIPT) != null and (load(E.DEF_SCRIPT) as GDScript).get_global_name() == &"MapEventDef",
		"class_name MapEventDef em %s" % E.DEF_SCRIPT)


func test_os_sete_eventos_de_mapa_na_ordem() -> void:
	var p: Resource = _p()
	if p == null or not need_prop(p, "events") or not need_method(p, "map_kinds"):
		return
	var evs: Array = p.get("events") as Array
	assert_eq(evs.size(), E.MAP_KINDS.size(), "7 eventos de mapa")
	var ids: PackedStringArray = PackedStringArray()
	for d: Variant in evs:
		ids.append(str((d as Resource).get("id")))
	assert_eq(ids, E.MAP_KINDS, "ids na ordem dos dados")
	assert_eq(p.call(&"map_kinds") as PackedStringArray, E.MAP_KINDS, "map_kinds()")
	assert_null(p.call(&"get_event", "nao_existe"), "get_event de id desconhecido = null")


func test_campos_de_cada_evento() -> void:
	var p: Resource = _p()
	if p == null:
		return
	for id: String in E.MAP_KINDS:
		var d: Resource = _def(p, id)
		if d == null:
			return
		for f: String in ["id", "name", "description", "icon", "weight", "max_per_match", "needs_interact",
				"model_path", "params"]:
			if not need_prop(d, f):
				return
		assert_eq(str(d.get("name")), str(E.NAMES[id]), "%s: nome na tela" % id)
		assert_gt(str(d.get("description")).strip_edges().length(), 0, "%s: descricao" % id)
		assert_gt(str(d.get("icon")).strip_edges().length(), 0, "%s: icone" % id)
		assert_gt(float(d.get("weight")), 0.0, "%s: peso > 0" % id)
		assert_eq(int(d.get("max_per_match")), int(E.MAX_PER_MATCH[id]), "%s: maximo por partida" % id)
		assert_eq(bool(d.get("needs_interact")), bool(E.NEEDS_INTERACT[id]), "%s: precisa de G?" % id)
		var prm: Dictionary = d.get("params") as Dictionary
		var ranges: Dictionary = E.PARAM_RANGES[id] as Dictionary
		for k: String in ranges:
			assert_true(prm.has(k), "%s: params.%s" % [id, k])
			if prm.has(k):
				var r: Array = ranges[k] as Array
				assert_between(float(prm[k]), float(r[0]), float(r[1]), "%s: params.%s na faixa %s" % [id, k, r])


func test_modelos_com_assets_do_projeto() -> void:
	var p: Resource = _p()
	if p == null:
		return
	for id: String in E.MAP_KINDS:
		var d: Resource = _def(p, id)
		if d == null:
			return
		var path: String = str(d.get("model_path"))
		assert_true(path.begins_with("res://assets/"), "%s: modelo em res://assets/ (baixado ou gerado por script): %s" % [id, path])
		assert_true(path.get_extension() in ["glb", "tscn", "scn"], "%s: modelo .glb/.tscn (%s)" % [id, path])
		assert_true(ResourceLoader.exists(path), "%s: o modelo existe (%s)" % [id, path])


func test_numeros_gerais() -> void:
	var p: Resource = _p()
	if p == null:
		return
	assert_eq(int(_num(p, "min_events")), 4, "min_events = 4")
	assert_eq(int(_num(p, "max_events")), 6, "max_events = 6")
	assert_between(_num(p, "min_from_start"), 30.0, 80.0, "min_from_start (m)")
	assert_between(_num(p, "min_spacing"), 25.0, 60.0, "min_spacing (m)")
	assert_between(_num(p, "map_margin"), 5.0, 20.0, "map_margin (m)")
	assert_between(_num(p, "activate_radius"), 1.5, 3.5, "activate_radius (m)")
	assert_between(_num(p, "alert_radius"), 12.0, 30.0, "alert_radius (m)")
	assert_gt(_num(p, "alert_radius"), _num(p, "activate_radius") * 3.0, "alerta bem antes de chegar")
	assert_between(_num(p, "alert_seconds"), 2.0, 5.0, "alert_seconds")
	assert_between(_num(p, "full_moon_chance"), 0.2, 0.6, "full_moon_chance")
	assert_almost_eq(_num(p, "full_moon_xp_mult"), 2.0, 1.0e-6, "lua cheia: experiencia em dobro")
	assert_between(_num(p, "full_moon_hide_mult"), 0.3, 0.8, "lua cheia: inimigos mais escondidos (multiplicador < 1)")
	assert_between(_num(p, "auto_first_s"), 20.0, 90.0, "robo: primeiro evento (s)")
	assert_between(_num(p, "auto_gap_s"), 20.0, 90.0, "robo: intervalo entre eventos (s)")
	if need_prop(p, "golden_reward_rarity") and need_prop(p, "challenge_reward_rarity"):
		assert_eq(str(p.get("golden_reward_rarity")), "raro", "circulo dourado: item raro (ou melhor)")
		assert_eq(str(p.get("challenge_reward_rarity")), "raro", "desafio vencido: item raro (ou melhor)")
	if need_prop(p, "full_moon"):
		var fm: Resource = p.get("full_moon") as Resource
		assert_not_null(fm, "full_moon: MapEventDef da Noite de Lua Cheia")
		if fm != null:
			assert_eq(str(fm.get("id")), E.FULL_MOON, "id lua_cheia")
			assert_eq(str(fm.get("name")), str(E.NAMES[E.FULL_MOON]), "nome da lua cheia")


func test_precos_do_mercador_em_ouro() -> void:
	var p: Resource = _p()
	if p == null or not need_prop(p, "merchant_prices"):
		return
	var pr: Dictionary = p.get("merchant_prices") as Dictionary
	var last: int = 0
	for r: String in E.RARITIES:
		assert_true(pr.has(r), "preco do mercador para %s" % r)
		var v: int = int(pr.get(r, 0))
		assert_eq(float(v), float(pr.get(r, 0.0)), "%s: preco inteiro" % r)
		assert_gt(v, last, "preco cresce com a raridade (%s = %d)" % [r, v])
		last = v
	assert_between(int(pr.get("comum", 0)), 10, 30, "comum entre 10 e 30 de ouro")
	assert_between(int(pr.get("lendario", 0)), 50, 150, "lendario entre 50 e 150 de ouro")


# === sorteio puro ==============================================================================

func test_sorteio_deterministico() -> void:
	var p: Resource = _p()
	if p == null:
		return
	for seed: int in [1, 1001, 77777]:
		var a: Dictionary = _draw(p, seed)
		var b: Dictionary = _draw(p, seed)
		if a.is_empty():
			return
		assert_eq(a, b, "draw_match(%d) igual duas vezes" % seed)
	var diff: bool = false
	var first: Dictionary = _draw(p, 1)
	for seed: int in range(2, 12):
		if _draw(p, seed) != first:
			diff = true
	assert_true(diff, "sementes diferentes dao sorteios diferentes")


func test_sorteio_4_a_6_eventos_com_tetos_por_tipo() -> void:
	var p: Resource = _p()
	if p == null:
		return
	var counts: Dictionary = {}
	var seen: Dictionary = {}
	for seed: int in SEEDS:
		var d: Dictionary = _draw(p, seed + 1)
		if d.is_empty():
			return
		var kinds: Array = d["kinds"] as Array
		var gold: Array = d["golden"] as Array
		assert_between(kinds.size(), 4, 6, "semente %d: 4 a 6 eventos de mapa" % seed)
		assert_eq(gold.size(), kinds.size(), "semente %d: um 'golden' por evento" % seed)
		counts[kinds.size()] = int(counts.get(kinds.size(), 0)) + 1
		var per: Dictionary = {}
		for i: int in kinds.size():
			var k: String = str(kinds[i])
			assert_true(k in E.MAP_KINDS, "semente %d: tipo conhecido (%s)" % [seed, k])
			per[k] = int(per.get(k, 0)) + 1
			seen[k] = true
			if bool(gold[i]):
				assert_eq(k, "circulo_mare", "so o circulo tem versao dourada")
		for k: String in per:
			assert_lte(int(per[k]), int(E.MAX_PER_MATCH.get(k, 1)), "semente %d: %s no maximo %d" % [seed, k, int(E.MAX_PER_MATCH.get(k, 1))])
	for n: int in [4, 5, 6]:
		assert_gt(int(counts.get(n, 0)), 0, "%d eventos aparece em alguma semente" % n)
	for k: String in E.MAP_KINDS:
		assert_true(seen.has(k), "%s aparece em alguma das %d sementes" % [k, SEEDS])


func test_lua_cheia_e_circulo_dourado_com_a_chance_dos_dados() -> void:
	var p: Resource = _p()
	if p == null:
		return
	var moons: int = 0
	var circles: int = 0
	var golden: int = 0
	for seed: int in SEEDS:
		var d: Dictionary = _draw(p, seed + 1)
		if d.is_empty():
			return
		if bool(d["full_moon"]):
			moons += 1
		var kinds: Array = d["kinds"] as Array
		for i: int in kinds.size():
			if str(kinds[i]) == "circulo_mare":
				circles += 1
				if bool((d["golden"] as Array)[i]):
					golden += 1
	assert_almost_eq(float(moons) / float(SEEDS), _num(p, "full_moon_chance"), FREQ_TOL, "frequencia da lua cheia")
	var cd: Resource = _def(p, "circulo_mare")
	if cd == null:
		return
	var gc: float = float((cd.get("params") as Dictionary).get("golden_chance", 0.0))
	assert_gt(circles, 50, "circulos suficientes para medir")
	assert_almost_eq(float(golden) / float(maxi(circles, 1)), gc, FREQ_TOL, "frequencia do circulo dourado")
