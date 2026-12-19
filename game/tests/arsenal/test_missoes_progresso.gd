extends "res://tests/_support/progressao_d158.gd"
## D-116 etapa A: progresso das missoes e liberacoes salvos entre partidas (ProgressStore),
## montagem salva, e migracao de saves antigos (formato 1, sem missoes).
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "ProgressStore".
## D-158 (emenda): concluir a missao LIBERA a peca na loja (shop_state "liberada"); so a compra com
## Perolas desbloqueia (is_unlocked). Saves da D-116 (formatos 1 e 2) mantem o que ja estava
## liberado. O formato gravado passa a 3. Ver tests/CONTRATO_progressao_d158_f1.md.


func _fresh() -> Object:
	return arsenal_store(tmp_path())


func test_save_novo_so_libera_o_traje_e_o_jato() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	assert_eq(ids(st.call(&"unlocked_weapons")), [DEFAULT_WEAPON], "D-116: so o Jato d'Agua no comeco")
	assert_eq(ids(st.call(&"unlocked_armors")), [DEFAULT_ARMOR], "D-116: so o Traje da Mare no comeco")
	var lo: Dictionary = st.call(&"loadout") as Dictionary
	assert_eq(str(lo.get("armor", "")), DEFAULT_ARMOR, "montagem padrao: Traje")
	assert_eq(ids(lo.get("weapons", [])), [DEFAULT_WEAPON], "montagem padrao: Jato")
	assert_eq((st.call(&"completed_missions") as Array).size(), 0, "nenhuma missao feita")
	for mm: Array in MISSIONS:
		assert_false(bool(st.call(&"is_mission_done", str(mm[0]))), "%s nao feita" % mm[0])
		assert_almost_eq(float(st.call(&"mission_progress", str(mm[0]))), 0.0, EPS, "%s sem progresso" % mm[0])
	for k: String in SUM_STATS + MAX_STATS:
		assert_almost_eq(float(st.call(&"mission_stat", k)), 0.0, EPS, "%s comeca em 0" % k)
	assert_eq(int(st.call(&"weapon_level", "orbe_ricochete")), 0, "sem melhoria do orbe")
	assert_true(bool(st.call(&"is_unlocked", DEFAULT_WEAPON)))
	assert_true(bool(st.call(&"is_unlocked", DEFAULT_ARMOR)))
	assert_false(bool(st.call(&"is_unlocked", "arco_longo")))
	assert_false(bool(st.call(&"is_unlocked", "armadura_vento")))
	assert_false(bool(st.call(&"is_unlocked", "nao_existe")))


func test_contadores_de_soma_acumulam_entre_partidas() -> void:
	var p: String = tmp_path()
	var st: Object = arsenal_store(p)
	if st == null:
		return
	st.call(&"add_mission_stats", {"kills": 20, "near_misses": 5, "e_blocks": 3})
	st.call(&"add_mission_stats", {"kills": 15, "near_misses": 1})
	var again: Object = arsenal_store(p)
	if again == null:
		return
	assert_almost_eq(float(again.call(&"mission_stat", "kills")), 35.0, EPS, "abates somam e ficam salvos")
	assert_almost_eq(float(again.call(&"mission_stat", "near_misses")), 6.0, EPS, "quase-acertos somam")
	assert_almost_eq(float(again.call(&"mission_stat", "e_blocks")), 3.0, EPS, "bloqueios somam")
	assert_almost_eq(float(again.call(&"mission_progress", "abates_50")), 35.0, EPS, "progresso = contador")
	assert_false(bool(again.call(&"is_mission_done", "abates_50")), "35 < 50")


func test_contadores_de_maximo_guardam_o_melhor() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	st.call(&"add_mission_stats", {"survivor_seconds": 120.0, "phase_won_any": 2, "phase_won_melee": 2})
	st.call(&"add_mission_stats", {"survivor_seconds": 90.0, "phase_won_any": 1})
	assert_almost_eq(float(st.call(&"mission_stat", "survivor_seconds")), 120.0, EPS, "o melhor tempo fica")
	assert_almost_eq(float(st.call(&"mission_stat", "phase_won_any")), 2.0, EPS, "a maior fase fica")
	assert_almost_eq(float(st.call(&"mission_progress", "survivor_3min")), 120.0, EPS)


func test_completar_missao_libera_a_recompensa_e_devolve_o_id() -> void:
	var p: String = tmp_path()
	var st: Object = arsenal_store(p)
	if st == null:
		return
	var done: Array = st.call(&"add_mission_stats", {"kills": 49}) as Array
	assert_eq(done.size(), 0, "49 abates: nada completo")
	done = st.call(&"add_mission_stats", {"kills": 1}) as Array
	assert_eq(done, ["abates_50"], "o 50o abate completa a missao 1 (devolve so os ids novos)")
	assert_true(bool(st.call(&"is_mission_done", "abates_50")))
	# D-158: a missao libera na loja; desbloquear e comprar.
	assert_eq(state_of(st, "arco_longo"), AVAILABLE, "missao 1 libera o Arco Longo na loja")
	assert_eq(ids(st.call(&"unlocked_weapons")), [DEFAULT_WEAPON], "D-158: ainda nao comprado")
	assert_almost_eq(float(st.call(&"mission_progress", "abates_50")), 50.0, EPS)
	done = st.call(&"add_mission_stats", {"kills": 10}) as Array
	assert_eq(done.size(), 0, "missao feita nao completa de novo")
	var again: Object = shop_store(p)
	if again != null:
		assert_eq(state_of(again, "arco_longo"), AVAILABLE, "liberacao salva entre partidas")
		assert_eq(again.call(&"completed_missions") as Array, ["abates_50"])


func test_cada_missao_libera_a_sua_recompensa() -> void:
	var targets: Dictionary = {}
	for mm: Array in MISSIONS:
		var st: Object = _fresh()
		if st == null:
			return
		var done: Array = st.call(&"add_mission_stats", {str(mm[1]): float(mm[2])}) as Array
		assert_true(done.has(str(mm[0])), "%s completa com %s = %s" % [mm[0], mm[1], mm[2]])
		if str(mm[4]) == "melhoria":
			assert_eq(int(st.call(&"weapon_level", str(mm[3]))), 1, "%s: +1 nivel em %s" % [mm[0], mm[3]])
		elif str(mm[4]) == "armadura":
			# D-164: a armadura e conquistada na hora (sem loja).
			assert_eq(state_of(st, str(mm[3])), CONQUERED, "D-164: %s conquista %s" % [mm[0], mm[3]])
		else:
			# D-158: libera na loja (antes: desbloqueava direto).
			assert_eq(state_of(st, str(mm[3])), AVAILABLE, "%s libera %s na loja" % [mm[0], mm[3]])
		targets[str(mm[0])] = true
	assert_eq(targets.size(), 10)


func test_uma_partida_pode_completar_varias_missoes_em_ordem() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	var done: Array = st.call(&"add_mission_stats", {"kills": 300, "phase_won_any": 3,
		"survivor_seconds": 400.0}) as Array
	assert_eq(done, ["abates_50", "fase_3", "survivor_3min", "abates_300", "survivor_6min"],
		"ids novos na ordem das missoes")
	# D-158: liberadas na loja (antes: unlocked_armors).
	for id: String in ["arco_longo", "besta_rapida", "lanca_geada"]:
		assert_eq(state_of(st, id), AVAILABLE, "%s liberada" % id)
	for id: String in ["armadura_pedra", "armadura_relampago"]:
		assert_eq(state_of(st, id), CONQUERED, "D-164: %s conquistada pela missao" % id)
	assert_eq(ids(st.call(&"unlocked_armors")), ids([DEFAULT_ARMOR, "armadura_pedra", "armadura_relampago"]),
		"D-164: armaduras conquistadas ja desbloqueadas")
	assert_eq(ids(st.call(&"unlocked_weapons")), [DEFAULT_WEAPON], "D-158: nenhuma arma sem comprar")


func test_melhoria_do_orbe_antes_do_orbe() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	st.call(&"add_mission_stats", {"phase_won_range": 5})
	assert_eq(int(st.call(&"weapon_level", "orbe_ricochete")), 1, "a melhoria fica guardada")
	assert_false(bool(st.call(&"is_unlocked", "orbe_ricochete")), "a melhoria nao libera a arma (missao 8 libera)")
	assert_eq(state_of(st, "orbe_ricochete"), LOCKED, "D-158: nem na loja")
	st.call(&"add_mission_stats", {"phase_won_melee": 5})
	assert_eq(state_of(st, "orbe_ricochete"), AVAILABLE, "missao 8 libera o Orbe (D-158: na loja)")
	assert_eq(int(st.call(&"weapon_level", "orbe_ricochete")), 1, "ja com +1 ricochete")


func test_montagem_salva_e_validada() -> void:
	var p: String = tmp_path()
	var st: Object = arsenal_store(p)
	if st == null:
		return
	assert_false(bool(st.call(&"set_loadout", "armadura_vento", [DEFAULT_WEAPON])), "armadura travada: recusa")
	assert_false(bool(st.call(&"set_loadout", DEFAULT_ARMOR, ["arco_longo"])), "arma travada: recusa")
	assert_false(bool(st.call(&"set_loadout", DEFAULT_ARMOR, [])), "sem arma: recusa")
	assert_false(bool(st.call(&"set_loadout", "nao_existe", [DEFAULT_WEAPON])), "armadura desconhecida: recusa")
	# D-158: liberar nao basta; compra Arco e Besta e o 2o espaco de arma (5 missoes).
	earn_and_buy(st, {"kills": 50}, "arco_longo")
	earn_and_buy(st, {"phase_won_any": 3}, "besta_rapida")
	complete_missions(st, SLOT_MISSIONS[0])
	if not need_method(st, "buy"):
		return
	assert_true(bool(st.call(&"buy", "slot_2")))
	assert_false(bool(st.call(&"set_loadout", DEFAULT_ARMOR, [DEFAULT_WEAPON, "arco_longo", "besta_rapida"])),
		"mais armas que espacos (2): recusa")
	assert_false(bool(st.call(&"set_loadout", DEFAULT_ARMOR, ["arco_longo", "arco_longo"])), "arma repetida: recusa")
	var lo0: Dictionary = st.call(&"loadout") as Dictionary
	assert_eq(ids(lo0.get("weapons", [])), [DEFAULT_WEAPON], "recusas nao mudam nada")
	assert_true(bool(st.call(&"set_loadout", DEFAULT_ARMOR, ["besta_rapida", "arco_longo"])), "valido: aceita")
	var again: Object = arsenal_store(p)
	if again == null:
		return
	var lo: Dictionary = again.call(&"loadout") as Dictionary
	assert_eq(str(lo.get("armor", "")), DEFAULT_ARMOR)
	assert_eq(lo.get("weapons", []) as Array, ["besta_rapida", "arco_longo"], "ordem salva = arma 1, arma 2")


func test_chaves_antigas_sobrevivem_as_novas() -> void:
	var p: String = tmp_path()
	var st: Object = arsenal_store(p)
	if st == null:
		return
	st.call(&"set_kiting_minutes", 2)
	st.call(&"set_kiting_submode", "melee")
	st.call(&"append", kiting_result("facil", "won", 5, 0, 200.0))
	earn_and_buy(st, {"kills": 50}, "arco_longo")  # D-158: liberar e comprar
	st.call(&"set_loadout", DEFAULT_ARMOR, ["arco_longo"])
	var again: Object = arsenal_store(p)
	if again == null:
		return
	assert_eq(int(again.call(&"kiting_minutes")), 2)
	assert_eq(str(again.call(&"kiting_submode")), "melee")
	assert_eq((again.call(&"history") as Array).size(), 1)
	assert_true(bool(again.call(&"is_unlocked", "arco_longo")))
	assert_eq((again.call(&"loadout") as Dictionary).get("weapons", []) as Array, ["arco_longo"])
	var json: JSON = JSON.new()
	assert_eq(json.parse(read_raw(p)), OK, "save continua JSON")
	var data: Dictionary = json.data as Dictionary
	assert_eq(int(data.get("version", 0)), 3, "D-158: formato 3 (antes, D-116: 2)")
	assert_true(data.get("missions", null) is Dictionary, "chave missions")
	assert_true(data.get("loadout", null) is Dictionary, "chave loadout")


func test_migra_save_antigo_sem_missoes() -> void:
	var p: String = tmp_path()
	var hist: Array = [
		{"date": "2026-12-10T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "ouro",
			"stats": {"submode": "misto", "phases_cleared": 3, "restarts": 1, "state": "time_up", "seconds": 300.0}},
		{"date": "2026-12-11T10:00:00", "mode": "kiting", "elo_played": "ouro", "rating": "platina",
			"stats": {"submode": "range", "phases_cleared": 5, "restarts": 0, "state": "won", "seconds": 200.0}},
		{"date": "2026-12-12T10:00:00", "mode": "kiting", "elo_played": "",
			"stats": {"submode": "survivor", "state": "dead", "seconds": 200.0, "kills": 60}},
		{"date": "2026-12-09T10:00:00", "mode": "kiting", "elo_played": "bronze", "rating": "prata",
			"stats": {"phases_cleared": 2, "restarts": 0, "state": "time_up", "seconds": 300.0}},
	]
	var v1: Dictionary = {"version": 1, "highest_elo": "platina", "kiting_minutes": 3, "kiting_submode": "range",
		"survivor_best": {"seconds": 200.0, "kills": 60}, "history": hist}
	write_raw(p, JSON.stringify(v1))
	var st: Object = arsenal_store(p)
	if st == null:
		return
	assert_eq(int(st.call(&"kiting_minutes")), 3, "mantem a duracao")
	assert_eq(str(st.call(&"kiting_submode")), "range", "mantem o submodo")
	assert_eq((st.call(&"history") as Array).size(), 4, "mantem o historico")
	assert_almost_eq(float((st.call(&"survivor_best") as Dictionary).get("seconds", 0.0)), 200.0, EPS)
	# Credito retroativo do que o historico prova.
	assert_almost_eq(float(st.call(&"mission_stat", "phase_won_any")), 5.0, EPS, "maior fase vencida no historico")
	assert_almost_eq(float(st.call(&"mission_stat", "phase_won_range")), 5.0, EPS, "Range fase 5 no historico")
	assert_almost_eq(float(st.call(&"mission_stat", "phase_won_misto")), 3.0, EPS, "registro sem submodo = Misto")
	assert_almost_eq(float(st.call(&"mission_stat", "phase_won_melee")), 0.0, EPS)
	assert_almost_eq(float(st.call(&"mission_stat", "survivor_seconds")), 200.0, EPS, "recorde do Survivor")
	assert_almost_eq(float(st.call(&"mission_stat", "kills")), 60.0, EPS, "abates dos registros do Survivor")
	for id: String in ["abates_50", "fase_3", "survivor_3min", "range_fase_5"]:
		assert_true(bool(st.call(&"is_mission_done", id)), "migracao completa %s" % id)
	for id: String in ["quase_40", "bloqueios_30", "fase_sem_acerto", "abates_300", "melee_fase_5", "survivor_6min"]:
		assert_false(bool(st.call(&"is_mission_done", id)), "migracao nao inventa %s" % id)
	# D-158: save antigo mantem desbloqueado o que as missoes da D-116 ja liberavam (migracao).
	assert_eq(ids(st.call(&"unlocked_weapons")), ids([DEFAULT_WEAPON, "arco_longo", "besta_rapida"]))
	assert_eq(ids(st.call(&"unlocked_armors")), ids([DEFAULT_ARMOR, "armadura_pedra"]))
	assert_eq(int(st.call(&"weapon_level", "orbe_ricochete")), 1)
	assert_eq(str((st.call(&"loadout") as Dictionary).get("armor", "")), DEFAULT_ARMOR, "montagem padrao")
	# Gravar converte para o formato 2 sem perder nada.
	assert_true(bool(st.call(&"save")))
	var again: Object = arsenal_store(p)
	if again == null:
		return
	assert_eq((again.call(&"history") as Array).size(), 4)
	assert_eq(ids(again.call(&"completed_missions")), ids(["abates_50", "fase_3", "survivor_3min", "range_fase_5"]))
	var json: JSON = JSON.new()
	if json.parse(read_raw(p)) == OK:
		assert_eq(int((json.data as Dictionary).get("version", 0)), 3, "gravado no formato 3 (D-158; antes 2)")


func test_missoes_corrompidas_viram_padrao_sem_perder_o_resto() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 2, "highest_elo": "ouro", "history": [],
		"missions": {"stats": {"kills": "muitos", "near_misses": -5, "e_blocks": 12}, "done": "x"},
		"loadout": {"armor": "armadura_vento", "weapons": ["arco_longo", 7]}}))
	var st: Object = arsenal_store(p)
	if st == null:
		return
	assert_almost_eq(float(st.call(&"mission_stat", "kills")), 0.0, EPS, "valor nao numerico = 0")
	assert_almost_eq(float(st.call(&"mission_stat", "near_misses")), 0.0, EPS, "valor negativo = 0")
	assert_almost_eq(float(st.call(&"mission_stat", "e_blocks")), 12.0, EPS, "valor valido fica")
	assert_eq((st.call(&"completed_missions") as Array).size(), 0, "done invalido = nenhuma")
	var lo: Dictionary = st.call(&"loadout") as Dictionary
	assert_eq(str(lo.get("armor", "")), DEFAULT_ARMOR, "armadura travada no save = padrao")
	assert_eq(ids(lo.get("weapons", [])), [DEFAULT_WEAPON], "armas travadas/invalidas = padrao")


func test_contador_no_alvo_marca_missao_ao_ler() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 2, "highest_elo": "", "history": [],
		"missions": {"stats": {"kills": 55}, "done": ["id_desconhecido"]}}))
	var st: Object = arsenal_store(p)
	if st == null:
		return
	assert_true(bool(st.call(&"is_mission_done", "abates_50")), "contador >= alvo = feita, mesmo sem estar em done")
	assert_true(bool(st.call(&"is_unlocked", "arco_longo")))
	assert_false((st.call(&"completed_missions") as Array).has("id_desconhecido"), "id desconhecido e ignorado")
