extends "res://tests/_support/progressao_d158.gd"
## D-158 fase 1: no ProgressStore, concluir a missao LIBERA a peca na loja e comprar com Perolas
## DESBLOQUEIA de vez; espacos de arma por numero de missoes concluidas (comprados na loja); a
## montagem respeita os espacos; saves da D-116 mantem o que ja estava liberado (migracao).
## Contrato: tests/CONTRATO_progressao_d158_f1.md, secao "ProgressStore".


func _fresh() -> Object:
	return shop_store(tmp_path())


# --- estados -------------------------------------------------------------------------

func test_save_novo_tudo_travado_e_1_espaco() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	for id: String in SHOP_IDS:
		assert_eq(str(st.call(&"shop_state", id)), LOCKED, "D-158: %s comeca travada" % id)
	assert_eq(str(st.call(&"shop_state", DEFAULT_WEAPON)), OWNED, "o Jato d'Agua ja e da heroina")
	assert_eq(str(st.call(&"shop_state", DEFAULT_ARMOR)), CONQUERED, "D-164: o Traje da Mare e armadura, estado conquistada (nao comprada)")
	assert_eq(str(st.call(&"shop_state", "nao_existe")), "", "id desconhecido = \"\"")
	assert_eq((st.call(&"owned_items") as Array).size(), 0, "nada comprado")
	assert_eq(int(st.call(&"weapon_slots")), 1, "D-158: a montagem comeca com 1 espaco de arma")


func test_missao_libera_e_nao_desbloqueia() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	var done: Array = st.call(&"add_mission_stats", {"kills": 50}) as Array
	assert_eq(done, ["abates_50"], "a missao conclui como na D-116")
	assert_eq(str(st.call(&"shop_state", "arco_longo")), AVAILABLE, "D-158: concluir a missao libera na loja")
	assert_false(bool(st.call(&"is_unlocked", "arco_longo")), "D-158: liberar nao e desbloquear (falta comprar)")
	assert_eq(ids(st.call(&"unlocked_weapons")), [DEFAULT_WEAPON], "so o Jato desbloqueado")
	assert_eq(str(st.call(&"shop_state", "besta_rapida")), LOCKED, "a outra continua travada")


func test_comprar_gasta_perolas_e_desbloqueia_de_vez() -> void:
	var p: String = tmp_path()
	var st: Object = shop_store(p)
	if st == null:
		return
	var cost: int = price("arco_longo")
	if cost <= 0:
		return
	st.call(&"add_mission_stats", {"kills": 50})
	st.call(&"add_pearls", cost + 7)
	assert_true(bool(st.call(&"buy", "arco_longo")), "liberada e com saldo: compra")
	assert_eq(int(st.call(&"pearls")), 7, "D-158: a compra gasta o preco")
	assert_eq(str(st.call(&"shop_state", "arco_longo")), OWNED, "comprada")
	assert_true(bool(st.call(&"is_unlocked", "arco_longo")), "comprar desbloqueia")
	assert_eq(ids(st.call(&"unlocked_weapons")), ids([DEFAULT_WEAPON, "arco_longo"]))
	assert_eq(st.call(&"owned_items") as Array, ["arco_longo"])
	assert_false(bool(st.call(&"buy", "arco_longo")), "comprada nao compra de novo")
	assert_eq(int(st.call(&"pearls")), 7, "e nao gasta de novo")
	var again: Object = shop_store(p)
	if again == null:
		return
	assert_eq(str(again.call(&"shop_state", "arco_longo")), OWNED, "compra salva entre sessoes")
	assert_eq(int(again.call(&"pearls")), 7)
	var json: JSON = JSON.new()
	if json.parse(read_raw(p)) == OK:
		assert_eq((json.data as Dictionary).get("owned", []) as Array, ["arco_longo"], "chave owned no save")


func test_nao_compra_sem_saldo_nem_travada() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	var cost: int = price("arco_longo")
	if cost <= 0:
		return
	st.call(&"add_pearls", 100000)
	assert_false(bool(st.call(&"buy", "arco_longo")), "travada: nao compra mesmo com saldo")
	assert_eq(int(st.call(&"pearls")), 100000, "nada gasto")
	var poor: Object = _fresh()
	if poor == null:
		return
	poor.call(&"add_mission_stats", {"kills": 50})
	poor.call(&"add_pearls", cost - 1)
	assert_false(bool(poor.call(&"buy", "arco_longo")), "D-158: sem saldo nao compra")
	assert_eq(int(poor.call(&"pearls")), cost - 1, "saldo intacto")
	assert_eq(str(poor.call(&"shop_state", "arco_longo")), AVAILABLE, "continua liberada")
	assert_false(bool(poor.call(&"buy", "nao_existe")), "desconhecida: nao compra")
	assert_false(bool(poor.call(&"buy", DEFAULT_WEAPON)), "a padrao nao esta a venda")
	poor.call(&"add_pearls", 1)
	assert_true(bool(poor.call(&"buy", "arco_longo")), "com o saldo exato compra")
	assert_eq(int(poor.call(&"pearls")), 0)


func test_cada_missao_da_d116_libera_a_sua_peca() -> void:
	for mm: Array in MISSIONS:
		if str(mm[4]) == "melhoria":
			continue
		var st: Object = _fresh()
		if st == null:
			return
		st.call(&"add_mission_stats", {str(mm[1]): float(mm[2])})
		if str(mm[4]) == "armadura":
			# D-164: a missao conquista a armadura na hora (sem loja).
			assert_eq(str(st.call(&"shop_state", str(mm[3]))), CONQUERED, "D-164: %s conquista %s" % [mm[0], mm[3]])
			assert_true(bool(st.call(&"is_unlocked", str(mm[3]))), "D-164: %s ja desbloqueada" % mm[3])
			continue
		assert_eq(str(st.call(&"shop_state", str(mm[3]))), AVAILABLE, "%s libera %s na loja" % [mm[0], mm[3]])
		assert_false(bool(st.call(&"is_unlocked", str(mm[3]))), "%s: %s ainda nao desbloqueada" % [mm[0], mm[3]])


func test_melhoria_do_orbe_continua_automatica() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	st.call(&"add_mission_stats", {"phase_won_range": 5})
	assert_eq(int(st.call(&"weapon_level", "orbe_ricochete")), 1, "melhoria (D-116) nao passa pela loja")
	assert_eq(str(st.call(&"shop_state", "orbe_ricochete")), LOCKED, "a melhoria nao libera o Orbe")


# --- espacos de arma ------------------------------------------------------------------

func test_espacos_liberados_por_numero_de_missoes() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	complete_missions(st, SLOT_MISSIONS[0] - 1)
	assert_eq(str(st.call(&"shop_state", "slot_2")), LOCKED, "4 missoes: 2o espaco travado")
	complete_missions(st, SLOT_MISSIONS[0])
	assert_eq(str(st.call(&"shop_state", "slot_2")), AVAILABLE, "D-158: 5 missoes liberam o 2o espaco")
	assert_eq(int(st.call(&"weapon_slots")), 1, "liberado nao e comprado: 1 espaco")
	assert_eq(str(st.call(&"shop_state", "slot_3")), LOCKED, "3o espaco ainda travado")
	st.call(&"add_pearls", 100000)
	assert_true(bool(st.call(&"buy", "slot_2")))
	assert_eq(int(st.call(&"weapon_slots")), 2, "comprado: 2 espacos")
	complete_missions(st, SLOT_MISSIONS[1] - 1)
	assert_eq(str(st.call(&"shop_state", "slot_3")), LOCKED, "14 missoes: 3o travado")
	complete_missions(st, SLOT_MISSIONS[1])
	assert_eq(str(st.call(&"shop_state", "slot_3")), AVAILABLE, "D-158: 15 missoes liberam o 3o espaco")
	assert_true(bool(st.call(&"buy", "slot_3")))
	assert_eq(int(st.call(&"weapon_slots")), 3, "comprado: 3 espacos")


func test_montagem_respeita_os_espacos() -> void:
	var p: String = tmp_path()
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_true(earn_and_buy(st, {"kills": 50}, "arco_longo"))
	assert_true(earn_and_buy(st, {"phase_won_any": 3}, "besta_rapida"))
	assert_false(bool(st.call(&"set_loadout", DEFAULT_ARMOR, [DEFAULT_WEAPON, "arco_longo"])),
		"D-158: 1 espaco: duas armas recusadas")
	assert_true(bool(st.call(&"set_loadout", DEFAULT_ARMOR, ["arco_longo"])), "uma arma comprada: aceita")
	complete_missions(st, SLOT_MISSIONS[0])
	assert_true(bool(st.call(&"buy", "slot_2")))
	assert_true(bool(st.call(&"set_loadout", DEFAULT_ARMOR, ["besta_rapida", "arco_longo"])), "2 espacos: aceita 2")
	assert_false(bool(st.call(&"set_loadout", DEFAULT_ARMOR, ["besta_rapida", "arco_longo", DEFAULT_WEAPON])),
		"2 espacos: 3 armas recusadas")
	complete_missions(st, SLOT_MISSIONS[1])
	assert_true(bool(st.call(&"buy", "slot_3")))
	assert_true(bool(st.call(&"set_loadout", DEFAULT_ARMOR, ["besta_rapida", "arco_longo", DEFAULT_WEAPON])),
		"3 espacos: aceita 3, na ordem")
	var again: Object = shop_store(p)
	if again != null:
		assert_eq((again.call(&"loadout") as Dictionary).get("weapons", []) as Array,
			["besta_rapida", "arco_longo", DEFAULT_WEAPON], "3 armas salvas em ordem")


func test_montagem_salva_com_mais_armas_que_espacos_corta_no_limite() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 3, "pearls": 0, "history": [], "owned": ["arco_longo", "besta_rapida"],
		"loadout": {"armor": DEFAULT_ARMOR, "weapons": ["besta_rapida", "arco_longo"]}}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_eq(int(st.call(&"weapon_slots")), 1, "sem espaco comprado")
	assert_eq((st.call(&"loadout") as Dictionary).get("weapons", []) as Array, ["besta_rapida"],
		"D-158: fica a arma 1 (as que cabem nos espacos)")


func test_pecas_compradas_corrompidas() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 3, "pearls": 5, "history": [], "owned": ["arco_longo", 7, "x", "arco_longo"]}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_eq(st.call(&"owned_items") as Array, ["arco_longo"], "ids invalidos e repetidos saem")
	write_raw(p, JSON.stringify({"version": 3, "pearls": 5, "history": [], "owned": "tudo"}))
	var st2: Object = shop_store(p)
	if st2 != null:
		assert_eq((st2.call(&"owned_items") as Array).size(), 0, "owned invalido = nada")
		assert_eq(int(st2.call(&"pearls")), 5)


# --- migracao ---------------------------------------------------------------------------

func test_save_da_d116_mantem_o_liberado_e_ganha_o_2o_espaco() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 2, "kiting_minutes": 3, "history": [],
		"missions": {"stats": {"kills": 60, "near_misses": 40}, "done": ["abates_50", "quase_40"]},
		"loadout": {"armor": "armadura_vento", "weapons": ["arco_longo", DEFAULT_WEAPON]}}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"shop_state", "arco_longo")), OWNED, "D-158: o que a D-116 liberou continua desbloqueado")
	assert_eq(str(st.call(&"shop_state", "armadura_vento")), CONQUERED, "D-164: armadura conquistada")
	assert_true(bool(st.call(&"is_unlocked", "arco_longo")))
	assert_eq(str(st.call(&"shop_state", "besta_rapida")), LOCKED, "nada alem do que estava liberado")
	assert_eq(int(st.call(&"weapon_slots")), 2, "D-158: quem ja jogava fica com o 2o espaco (a D-116 dava 2)")
	assert_eq(str(st.call(&"shop_state", "slot_2")), OWNED)
	var lo: Dictionary = st.call(&"loadout") as Dictionary
	assert_eq(str(lo.get("armor", "")), "armadura_vento", "a montagem salva continua valendo")
	assert_eq(lo.get("weapons", []) as Array, ["arco_longo", DEFAULT_WEAPON])
	assert_eq(int(st.call(&"pearls")), 0)
	assert_true(bool(st.call(&"save")))
	var again: Object = shop_store(p)
	if again == null:
		return
	assert_eq(str(again.call(&"shop_state", "arco_longo")), OWNED, "depois de gravar no formato 3 continua")
	assert_eq(int(again.call(&"weapon_slots")), 2)
	var json: JSON = JSON.new()
	if json.parse(read_raw(p)) == OK:
		var data: Dictionary = json.data as Dictionary
		assert_eq(int(data.get("version", 0)), 3)
		# D-164: armadura nao e compra; so armas e espacos entram em owned (a armadura vem da missao).
		var owned_ids: Array = ids(data.get("owned", []))
		assert_true(owned_ids.has("arco_longo") and owned_ids.has("slot_2"), "compras migradas no save (arma e espaco)")
		assert_eq(str(again.call(&"shop_state", "armadura_vento")), CONQUERED, "D-164: armadura continua conquistada")


func test_save_formato_1_com_historico_migra_as_liberacoes() -> void:
	var p: String = tmp_path()
	var hist: Array = [
		{"date": "2026-12-11T10:00:00", "mode": "kiting", "level_played": "medio",
			"stats": {"submode": "range", "phases_cleared": 5, "restarts": 0, "state": "won", "seconds": 200.0}},
	]
	write_raw(p, JSON.stringify({"version": 1, "history": hist, "survivor_best": {"seconds": 200.0, "kills": 10}}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_true(bool(st.call(&"is_mission_done", "fase_3")), "credito retroativo da D-116")
	assert_eq(str(st.call(&"shop_state", "besta_rapida")), OWNED, "fase_3 do historico: Besta desbloqueada")
	assert_eq(str(st.call(&"shop_state", "armadura_pedra")), CONQUERED, "D-164: survivor_3min do recorde: Pedra conquistada")
	assert_eq(int(st.call(&"weapon_level", "orbe_ricochete")), 1, "melhoria do Range fase 5")
	assert_eq(int(st.call(&"weapon_slots")), 2)


func test_save_formato_3_nao_migra_de_novo() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 3, "pearls": 0, "history": [], "owned": [],
		"missions": {"stats": {"kills": 60}, "done": ["abates_50"]}}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"shop_state", "arco_longo")), AVAILABLE, "formato 3: missao feita so libera")
	assert_eq(int(st.call(&"weapon_slots")), 1, "formato 3: sem espaco de graca")
