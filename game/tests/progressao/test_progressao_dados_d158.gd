extends "res://tests/_support/progressao_d158.gd"
## D-158 fase 1: dados da meta-progressao. Moeda (Perolas) e formula em res://data/progressao.tres,
## a loja (pecas, precos, espacos de arma), as 30 missoes em res://data/arsenal.tres com categorias
## e Perolas de recompensa, os contadores novos e o balanceamento da moeda.
## Contrato: tests/CONTRATO_progressao_d158_f1.md, secoes "Dados" e "Balanceamento".


func test_moeda_e_formula_em_dados() -> void:
	var p: Resource = progression()
	if p == null:
		return
	assert_eq(str(p.get("currency_name")), CURRENCY, "D-158: a moeda permanente se chama Perolas")
	assert_almost_eq(num(p, "pearls_per_match"), 5.0, EPS, "base por partida terminada")
	assert_almost_eq(num(p, "pearls_per_phase"), 6.0, EPS, "por fase vencida")
	assert_almost_eq(num(p, "pearls_per_kill"), 0.5, EPS, "por abate")
	assert_almost_eq(num(p, "pearls_per_boss"), 8.0, EPS, "por chefe")
	assert_almost_eq(num(p, "pearls_per_survivor_minute"), 8.0, EPS, "por minuto no Survivor")
	assert_almost_eq(num(p, "pearls_win_bonus"), 15.0, EPS, "bonus de vitoria")
	assert_almost_eq(num(p, "survivor_mult"), 1.0, EPS, "Survivor independe do nivel (D-096/D-136)")
	var lm: Dictionary = p.get("level_mult") as Dictionary
	for lv: String in LEVEL_MULT:
		assert_almost_eq(float(lm.get(lv, -1.0)), float(LEVEL_MULT[lv]), EPS, "multiplicador do %s" % lv)
	var prev: float = 0.0
	for lv: String in LEVELS:
		assert_gt(float(lm.get(lv, 0.0)), prev, "D-158: nivel mais dificil rende mais (%s)" % lv)
		prev = float(lm.get(lv, 0.0))


func test_espacos_de_arma_por_missoes() -> void:
	var p: Resource = progression()
	var a: Resource = arsenal()
	if p == null or a == null:
		return
	assert_eq(ints(p.get("slot_missions")), ints(SLOT_MISSIONS), "D-158: 2o espaco com 5 missoes, 3o com 15")
	assert_eq(int(a.get("max_weapons")), 3, "D-158: no maximo 3 espacos de arma")
	for i: int in SLOT_IDS.size():
		var it: Resource = shop_item(SLOT_IDS[i])
		if it == null:
			continue
		assert_eq(str(it.get("kind")), "slot", "%s e um espaco de arma" % SLOT_IDS[i])
		assert_eq(int(it.get("missions_required")), SLOT_MISSIONS[i], "%s: missoes exigidas" % SLOT_IDS[i])
		assert_ne(str(it.get("name")).strip_edges(), "", "%s: nome na loja" % SLOT_IDS[i])


func test_loja_lista_as_pecas_nao_padrao_e_os_espacos() -> void:
	var p: Resource = progression()
	var a: Resource = arsenal()
	if p == null or a == null:
		return
	var got: Array = []
	for v: Variant in (p.get("shop") as Array):
		var it: Resource = v as Resource
		if it == null:
			fail_test("peca nula na loja")
			continue
		got.append(str(it.get("id")))
		var kind: String = str(it.get("kind"))
		var id: String = str(it.get("id"))
		# D-164: armadura nao esta a venda (a missao conquista); so armas e espacos.
		assert_true(["arma", "slot"].has(kind), "%s: tipo arma/slot (veio '%s')" % [id, kind])
		if kind == "arma":
			assert_true(WEAPON_IDS.has(id), "%s e arma do arsenal" % id)
		if kind != "slot":
			assert_eq(int(it.get("missions_required")), 0, "%s: peca liberada pela sua missao, nao por contagem" % id)
	assert_eq(got, Array(SHOP_IDS), "D-158/D-164: as 6 armas que nao sao padrao e os 2 espacos, nesta ordem (sem armaduras)")
	assert_false(got.has(DEFAULT_WEAPON), "o Jato d'Agua ja vem com a heroina")
	assert_false(got.has(DEFAULT_ARMOR), "o Traje da Mare ja vem com a heroina")
	assert_null(p.call(&"get_item", "nao_existe"), "get_item de id desconhecido = null")
	for armor_id: String in ARMOR_MISSIONS:
		assert_null(p.call(&"get_item", armor_id), "D-164: %s nao esta na loja (a missao conquista)" % armor_id)


func test_trinta_missoes_com_as_da_d116_primeiro() -> void:
	var a: Resource = arsenal()
	if a == null:
		return
	var list: Array = a.get("missions") as Array
	assert_eq(list.size(), 30, "D-158: catalogo de 30 missoes")
	var names: Dictionary = {}
	var seen: Dictionary = {}
	for i: int in list.size():
		var m: Resource = list[i] as Resource
		if m == null:
			fail_test("missao nula")
			continue
		for prop: String in ["category", "reward_pearls"]:
			if not need_prop(m, prop):
				return
		var id: String = str(m.get("id"))
		assert_false(seen.has(id), "id repetido %s" % id)
		seen[id] = true
		var nm: String = str(m.get("name")).strip_edges()
		assert_ne(nm, "", "%s: nome" % id)
		assert_false(names.has(nm), "nome repetido '%s'" % nm)
		names[nm] = true
		assert_ne(str(m.get("description")).strip_edges(), "", "%s: descricao" % id)
		assert_true(CATEGORIES.has(str(m.get("category"))), "%s: categoria valida (veio '%s')" % [id, m.get("category")])
		assert_true(Arsenal.is_stat(str(m.get("stat"))), "%s: contador conhecido (%s)" % [id, m.get("stat")])
	for i: int in mini(MISSIONS.size(), list.size()):
		var m: Resource = list[i] as Resource
		var want: Array = MISSIONS[i]
		assert_eq(str(m.get("id")), str(want[0]), "D-158: a missao %d continua a da D-116" % (i + 1))
		assert_eq(str(m.get("reward")), str(want[3]), "%s: mesma peca" % want[0])
		assert_eq(str(m.get("reward_kind")), str(want[4]), "%s: mesmo tipo" % want[0])
		assert_eq(str(m.get("category")), OLD_CATEGORIES[i], "%s: categoria" % want[0])
		assert_eq(int(m.get("reward_pearls")), 0, "%s: libera peca, nao da Perolas" % want[0])


func test_missoes_novas_dao_perolas() -> void:
	var a: Resource = arsenal()
	var avg: float = average_pearls()
	if a == null or is_nan(avg):
		return
	var list: Array = a.get("missions") as Array
	for j: int in NEW_MISSIONS.size():
		var want: Array = NEW_MISSIONS[j]
		var i: int = MISSIONS.size() + j
		if i >= list.size():
			fail_test("falta a missao %s" % want[0])
			continue
		var m: Resource = list[i] as Resource
		assert_eq(str(m.get("id")), str(want[0]), "missao %d" % (i + 1))
		assert_eq(str(m.get("stat")), str(want[1]), "%s: contador" % want[0])
		assert_almost_eq(float(m.get("target")), float(want[2]), EPS, "%s: alvo" % want[0])
		assert_eq(str(m.get("category")), str(want[3]), "%s: categoria" % want[0])
		assert_eq(str(m.get("reward_kind")), "perolas", "%s: recompensa em Perolas" % want[0])
		assert_eq(str(m.get("reward")), "", "%s: sem peca" % want[0])
		assert_between(float(m.get("reward_pearls")), 0.5 * avg, 3.0 * avg,
			"%s: entre meia e tres partidas medias de Perolas" % want[0])


func test_cada_categoria_e_uma_missao_por_armadura_e_por_arma() -> void:
	var a: Resource = arsenal()
	if a == null:
		return
	var per: Dictionary = {}
	var stats: Dictionary = {}
	for v: Variant in (a.get("missions") as Array):
		var m: Resource = v as Resource
		if m == null:
			continue
		var c: String = str(m.get("category"))
		per[c] = int(per.get(c, 0)) + 1
		stats[str(m.get("stat"))] = true
	for c: String in CATEGORIES:
		assert_gte(int(per.get(c, 0)), 2, "D-158: categoria %s com pelo menos 2 missoes" % c)
	for id: String in ARMOR_IDS:
		assert_true(stats.has("won_armor_" + id), "D-158: missao de vencer com %s" % id)
	for id: String in WEAPON_IDS:
		assert_true(stats.has("won_weapon_" + id), "D-158: missao de vencer com %s" % id)


func test_contadores_novos_sao_de_soma() -> void:
	if need_script(ARSENAL_SCRIPT) == null:
		return
	for k: String in NEW_SUM_STATS:
		assert_true(Arsenal.is_stat(k), "D-158: contador %s" % k)
		assert_false(Arsenal.is_max_stat(k), "D-158: %s soma entre partidas" % k)
	for k: String in SUM_STATS + MAX_STATS:
		assert_true(Arsenal.is_stat(k), "D-116: %s continua" % k)


func test_toda_peca_da_loja_tem_quem_libere() -> void:
	var a: Resource = arsenal()
	var p: Resource = progression()
	if a == null or p == null:
		return
	for id: String in SHOP_IDS:
		if SLOT_IDS.has(id):
			continue
		var m: Variant = a.call(&"mission_unlocking", id)
		assert_not_null(m, "D-158: %s e liberada por uma missao" % id)


# --- balanceamento -------------------------------------------------------------------

func test_partida_media_rende_perto_de_60() -> void:
	var avg: float = average_pearls()
	if is_nan(avg):
		return
	assert_between(avg, 50.0, 75.0, "D-158: partida media (Medio, Misto, 3 fases, 3 chefes, 30 abates) ~60 Perolas")


func test_primeira_peca_em_2_a_3_partidas_medias() -> void:
	var avg: float = average_pearls()
	if is_nan(avg) or avg <= 0.0:
		return
	var cheapest: int = 1 << 30
	for id: String in SHOP_IDS:
		if not SLOT_IDS.has(id):
			cheapest = mini(cheapest, price(id))
	assert_between(float(cheapest) / avg, 2.0, 3.0, "D-158: a peca mais barata custa 2-3 partidas medias")
	for id: String in ["arco_longo", "besta_rapida"]:
		assert_eq(price(id), cheapest, "as pecas das missoes mais faceis (%s) custam o minimo" % id)


func test_curva_de_precos() -> void:
	var avg: float = average_pearls()
	if is_nan(avg) or avg <= 0.0:
		return
	var total: int = 0
	var cheapest: int = 1 << 30
	for id: String in SHOP_IDS:
		var pr: int = price(id)
		total += pr
		assert_between(float(pr) / avg, 2.0, 14.0, "%s: entre 2 e 14 partidas medias" % id)
		if not SLOT_IDS.has(id):
			cheapest = mini(cheapest, pr)
	for id: String in ["orbe_ricochete", "lanca_geada"]:  # D-164: sem a Armadura do Relampago (nao se compra)
		assert_gte(price(id), 2 * cheapest, "D-158: %s (missao dificil) custa pelo menos o dobro da primeira" % id)
	assert_gt(price("slot_3"), price("slot_2"), "o 3o espaco custa mais que o 2o")
	assert_between(float(total) / avg, 30.0, 80.0, "D-158: a loja inteira custa 30-80 partidas medias")
