extends "res://tests/_support/progressao_d158.gd"
## D-158 fase 1: no fim da partida o modo calcula as Perolas pela formula dos dados, credita no
## save e poe no resultado (pearls, pearls_total, missions_done); a tela de resultado mostra as
## Perolas ganhas e as missoes concluidas. Contadores novos: chefes e vitorias por nivel, armadura e
## arma. Sair pela pausa/menu nao rende Perolas (D-102). Inimigos sempre do scenario_setup (D-115).
## Contrato: tests/CONTRATO_progressao_d158_f1.md, secoes "Na partida" e "Resultado".


func _stat(m: Node, key: String) -> float:
	return float((m.call(&"get_match_mission_stats") as Dictionary).get(key, 0.0))


func _mission_pearls(list: Array) -> int:
	var n: int = 0
	for id: Variant in list:
		var mi: Resource = mission(str(id))
		if mi != null:
			n += int(mi.get("reward_pearls"))
	return n


func _check_result_keys(res: Dictionary) -> bool:
	for k: String in ["pearls", "pearls_total", "missions_done"]:
		if not res.has(k):
			fail_test("contrato D-158: o resultado nao tem '%s' (veio %s)" % [k, res.keys()])
			return false
	assert_true(res.get("missions_done") is Array, "missions_done e Array")
	return true


func test_tempo_esgotado_rende_perolas_pela_formula() -> void:
	var m: Node = await arsenal_mode({"level": "medio", "enemies": [[5, 0, 0], [-6, 0, 0], [0, 0, 7]]})
	if not mode_arsenal_api(m) or not need_method(m, "get_result"):
		return
	var es: Array = (m.call(&"get_enemies") as Array).duplicate()
	(es[0] as Node).call(&"take_damage", 1.0e9, true)
	(es[1] as Node).call(&"take_damage", 1.0e9, true)
	await step(2)
	var kills: int = int(_stat(m, "kills"))
	(m.call(&"get_run") as Object).call(&"tick", Rules.MAX_MATCH_SECONDS + 1.0)
	await step(4)
	var res: Dictionary = m.call(&"get_result") as Dictionary
	if not _check_result_keys(res):
		return
	var want: int = pearls_for({"submode": "misto", "level": "medio", "phases_won": 0, "kills": kills,
		"bosses": 0, "seconds": float(res.get("seconds", 0.0)), "won": false})
	assert_eq(kills, 2, "dois abates da heroina")
	assert_eq(int(res.get("pearls", -1)), want, "D-158: Perolas da partida pela formula (5 + 0,5 x 2 = 6)")
	assert_eq(want, 6)
	assert_eq((res.get("missions_done") as Array).size(), 0, "nenhuma missao nesta partida")
	var st: Object = shop_store(tmp_save)
	if st != null:
		assert_eq(int(st.call(&"pearls")), want, "creditadas no save")
		assert_eq(int(res.get("pearls_total", -1)), want, "pearls_total = saldo depois da partida")


func test_saldo_acumula_entre_partidas() -> void:
	var st0: Object = shop_store(tmp_save)
	if st0 == null:
		return
	st0.call(&"add_pearls", 100)
	var m: Node = await arsenal_mode({"level": "medio"})
	if not mode_arsenal_api(m):
		return
	(m.call(&"get_run") as Object).call(&"tick", Rules.MAX_MATCH_SECONDS + 1.0)
	await step(4)
	var res: Dictionary = m.call(&"get_result") as Dictionary
	if not _check_result_keys(res):
		return
	assert_eq(int(res.get("pearls", -1)), 5, "partida vazia: a base")
	assert_eq(int(res.get("pearls_total", -1)), 105, "saldo anterior + o ganho")


func test_vitoria_conta_chefes_e_vitorias_e_rende_o_bonus() -> void:
	var m: Node = await arsenal_mode({"level": "dificil", "phase": 5,
		"enemies": [[6, 0, 0], [-6, 0, 0]], "armor": DEFAULT_ARMOR, "weapons": [DEFAULT_WEAPON]})
	if not mode_arsenal_api(m) or not need_method(m, "get_result"):
		return
	await CHEFE.clear_phase(get_tree(), m)
	var run: Object = m.call(&"get_run") as Object
	await until(func() -> bool: return str(run.get("state")) == "won", 180)
	await step(4)
	assert_eq(str(run.get("state")), "won", "venceu a fase 5")
	assert_gte(_stat(m, "bosses"), 1.0, "D-158: chefe derrubado pela heroina conta")
	assert_almost_eq(_stat(m, "won_dificil"), 1.0, EPS, "D-158: vitoria no Dificil")
	assert_almost_eq(_stat(m, "won_medio"), 0.0, EPS, "so o nivel jogado")
	assert_almost_eq(_stat(m, "won_armor_traje_mare"), 1.0, EPS, "vitoria com o Traje")
	assert_almost_eq(_stat(m, "won_weapon_jato_agua"), 1.0, EPS, "vitoria com o Jato")
	assert_almost_eq(_stat(m, "won_weapon_arco_longo"), 0.0, EPS, "so as armas da montagem")
	var res: Dictionary = m.call(&"get_result") as Dictionary
	if not _check_result_keys(res):
		return
	var want: int = pearls_for({"submode": "misto", "level": "dificil", "phases_won": 5,
		"kills": int(_stat(m, "kills")), "bosses": int(_stat(m, "bosses")), "seconds": 0.0, "won": true})
	assert_eq(int(res.get("pearls", -1)), want, "D-158: Perolas da vitoria pela formula (com bonus e x1,3)")
	var done: Array = res.get("missions_done") as Array
	for id: String in ["vencer_dificil", "vencer_traje_mare", "vencer_jato_agua"]:
		assert_true(done.has(id), "missao %s concluida nesta partida" % id)
	var st: Object = shop_store(tmp_save)
	if st != null:
		assert_eq(int(st.call(&"pearls")), want + _mission_pearls(done),
			"saldo = Perolas da partida + Perolas das missoes concluidas")
		assert_eq(int(res.get("pearls_total", -1)), int(st.call(&"pearls")))
		assert_almost_eq(float(st.call(&"mission_stat", "won_dificil")), 1.0, EPS, "contador salvo")


func test_missao_concluida_aparece_no_resultado() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	st.call(&"add_mission_stats", {"kills": 49})
	var m: Node = await arsenal_mode({"level": "medio", "enemies": [[5, 0, 0], [-6, 0, 0]]})
	if not mode_arsenal_api(m):
		return
	(enemy(m, 0, false) as Node).call(&"take_damage", 1.0e9, true)
	await step(3)
	(m.call(&"get_run") as Object).call(&"tick", Rules.MAX_MATCH_SECONDS + 1.0)
	await step(4)
	var res: Dictionary = m.call(&"get_result") as Dictionary
	if not _check_result_keys(res):
		return
	assert_eq(res.get("missions_done") as Array, ["abates_50"], "D-158: missoes concluidas na partida")
	var screen: Node = m.call(&"get_result_screen") as Node
	var mi: Resource = mission("abates_50")
	if screen == null or mi == null:
		fail_test("tela de resultado")
		return
	var txt: String = visible_text(screen)
	assert_true(txt.contains(CURRENCY), "o resultado mostra a moeda (veio '%s')" % txt)
	assert_true(txt.contains(str(mi.get("name"))), "o resultado mostra a missao concluida")


func test_sair_pelo_menu_nao_rende_perolas() -> void:
	var m: Node = await arsenal_mode({"level": "medio", "enemies": [[5, 0, 0], [-6, 0, 0]]})
	if not mode_arsenal_api(m) or not need_method(m, "back_to_menu"):
		return
	(enemy(m, 0, false) as Node).call(&"take_damage", 1.0e9, true)
	await step(2)
	var got: Array[Node] = capture(m)
	m.call(&"back_to_menu")
	await step(1)
	adopt(got)
	var st: Object = shop_store(tmp_save)
	if st != null:
		assert_eq(int(st.call(&"pearls")), 0, "D-102/D-158: sair sem terminar nao rende Perolas")
		assert_almost_eq(float(st.call(&"mission_stat", "kills")), 1.0, EPS, "os contadores continuam gravados (D-116)")


func test_survivor_rende_por_tempo() -> void:
	var m: Node = await arsenal_mode({"submode": "survivor", "enemies": []})
	if not mode_arsenal_api(m):
		return
	var p: Node3D = hero(m)
	if p == null:
		return
	var run: Object = m.call(&"get_run") as Object
	run.call(&"tick", 120.0)
	await step(2)
	await until(func() -> bool: return not bool(p.call(&"is_invulnerable")), 300)
	p.call(&"take_hit", 1.0e6, "teste", "auto")
	await until(func() -> bool: return str(run.get("state")) == "dead", 180)
	await step(3)
	var res: Dictionary = m.call(&"get_result") as Dictionary
	if not _check_result_keys(res):
		return
	var want: int = pearls_for({"submode": "survivor", "level": "", "phases_won": 0, "kills": int(_stat(m, "kills")),
		"bosses": int(_stat(m, "bosses")), "seconds": float(res.get("seconds", 0.0)), "won": false})
	assert_gte(want, 5 + 16, "2 min no Survivor rendem pelo menos 16 pelo tempo")
	assert_eq(int(res.get("pearls", -1)), want, "D-158: Survivor pela formula (tempo, abates, chefes)")


func test_tela_de_resultado_mostra_perolas_e_missoes() -> void:
	var setup: Dictionary = MatchResult.kiting("medio", "time_up", 3, 0, 300.0, 300.0, "misto")
	setup["pearls"] = 62
	setup["pearls_total"] = 412
	setup["missions_done"] = ["abates_50", "chefes_10"]
	var scr: Node = spawn_nav(RESULT, null, setup)
	var m1: Resource = mission("abates_50")
	var m2: Resource = mission("chefes_10")
	if scr == null or m1 == null or m2 == null:
		return
	await step(1)
	var txt: String = visible_text(scr)
	assert_true(txt.contains(CURRENCY), "D-158: mostra a moeda")
	assert_true(txt.contains("62"), "mostra as Perolas ganhas (veio '%s')" % txt)
	assert_true(txt.contains(str(m1.get("name"))) and txt.contains(str(m2.get("name"))),
		"mostra os nomes das missoes concluidas")


func test_tela_de_resultado_sem_missoes() -> void:
	var setup: Dictionary = MatchResult.kiting("medio", "time_up", 0, 0, 300.0, 300.0, "misto")
	setup["pearls"] = 5
	setup["pearls_total"] = 5
	setup["missions_done"] = []
	var scr: Node = spawn_nav(RESULT, null, setup)
	if scr == null:
		return
	await step(1)
	var txt: String = visible_text(scr)
	assert_true(txt.contains(CURRENCY) and txt.contains("5"), "mostra as Perolas mesmo sem missao")
