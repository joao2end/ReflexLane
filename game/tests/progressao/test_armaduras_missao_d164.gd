extends "res://tests/_support/progressao_d158.gd"
## D-164 (emenda a D-158 fase 1): as armaduras sao CONQUISTADAS ao concluir a missao (sem loja, sem
## Perolas); armas, espacos e Seletor seguem "missao libera, Perolas compram". No ProgressStore:
## conquista na hora, estados so travada/conquistada, buy de armadura nunca compra, montagem aceita a
## armadura conquistada, e migracao de saves (Perolas ja gastas nao voltam).
## Contrato: tests/CONTRATO_armaduras_missao_d164.md.


func _fresh() -> Object:
	return shop_store(tmp_path())


func _mission_stats(armor_id: String) -> Dictionary:
	return (ARMOR_MISSIONS[armor_id] as Array)[1] as Dictionary


func test_traje_ja_vem_conquistado_e_as_outras_comecam_travadas() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	assert_eq(str(st.call(&"shop_state", DEFAULT_ARMOR)), CONQUERED, "D-164: o Traje da Mare e da heroina (conquistado)")
	for id: String in ARMOR_MISSIONS:
		assert_eq(str(st.call(&"shop_state", id)), LOCKED, "D-164: %s comeca travada" % id)
		assert_false(bool(st.call(&"is_unlocked", id)), "%s nao desbloqueada no save novo" % id)


func test_concluir_a_missao_conquista_a_armadura_na_hora() -> void:
	for id: String in ARMOR_MISSIONS:
		var st: Object = _fresh()
		if st == null:
			return
		var mid: String = str((ARMOR_MISSIONS[id] as Array)[0])
		var done: Array = st.call(&"add_mission_stats", _mission_stats(id)) as Array
		assert_true(done.has(mid), "%s conclui a missao %s" % [id, mid])
		assert_eq(str(st.call(&"shop_state", id)), CONQUERED, "D-164: %s conquistada ao concluir '%s' (sem 'liberada')" % [id, mid])
		assert_true(bool(st.call(&"is_unlocked", id)), "D-164: %s desbloqueada na hora, sem comprar" % id)
		assert_true((st.call(&"unlocked_armors") as Array).has(id), "unlocked_armors tem %s" % id)
		assert_eq(int(st.call(&"pearls")), 0, "nenhuma Perola foi preciso (nem dada pela armadura)")
		assert_eq((st.call(&"owned_items") as Array).has(id), false, "D-164: armadura nao e compra (fora de owned_items)")


func test_unlocked_armors_na_ordem_do_arsenal() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	st.call(&"add_mission_stats", {"kills": 300, "near_misses": 40, "survivor_seconds": 180.0})
	assert_eq((st.call(&"unlocked_armors") as Array).map(func(v: Variant) -> String: return str(v)),
		[DEFAULT_ARMOR, "armadura_vento", "armadura_pedra", "armadura_relampago"], "ordem do arsenal")


func test_buy_de_armadura_nunca_compra() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	st.call(&"add_pearls", 100000)
	for id: String in ARMOR_MISSIONS:
		assert_false(bool(st.call(&"buy", id)), "D-164: %s travada nao compra" % id)
	for id: String in ARMOR_MISSIONS:
		st.call(&"add_mission_stats", _mission_stats(id))
	for id: String in ARMOR_MISSIONS:
		assert_false(bool(st.call(&"buy", id)), "D-164: %s conquistada tambem nao compra" % id)
		assert_eq(str(st.call(&"shop_state", id)), CONQUERED, "%s segue conquistada" % id)
	assert_false(bool(st.call(&"buy", DEFAULT_ARMOR)), "o Traje nao esta a venda")
	assert_eq(int(st.call(&"pearls")), 100000, "nenhuma Perola gasta")
	assert_eq((st.call(&"owned_items") as Array).size(), 0, "nada comprado")


func test_armadura_conquistada_vai_para_a_montagem_sem_comprar() -> void:
	var p: String = tmp_path()
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_false(bool(st.call(&"set_loadout", "armadura_vento", [DEFAULT_WEAPON])), "travada: recusa")
	st.call(&"add_mission_stats", {"near_misses": 40})
	assert_true(bool(st.call(&"set_loadout", "armadura_vento", [DEFAULT_WEAPON])), "D-164: conquistada: aceita, sem compra")
	assert_false(bool(st.call(&"set_loadout", "armadura_pedra", [DEFAULT_WEAPON])), "a outra continua travada")
	var again: Object = shop_store(p)
	if again == null:
		return
	assert_eq(str((again.call(&"loadout") as Dictionary).get("armor", "")), "armadura_vento", "montagem salva")
	assert_eq(str(again.call(&"shop_state", "armadura_vento")), CONQUERED, "conquista salva entre sessoes")


func test_so_armaduras_mudam_armas_e_espacos_seguem_a_d158() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	st.call(&"add_mission_stats", {"kills": 300})
	assert_eq(str(st.call(&"shop_state", "arco_longo")), AVAILABLE, "arma: missao so libera")
	assert_false(bool(st.call(&"is_unlocked", "arco_longo")), "arma: falta comprar")
	assert_eq(str(st.call(&"shop_state", "armadura_relampago")), CONQUERED, "armadura: conquistada")
	complete_missions(st, SLOT_MISSIONS[0])
	assert_eq(str(st.call(&"shop_state", "slot_2")), AVAILABLE, "espaco: liberado, nao comprado")
	assert_eq(int(st.call(&"weapon_slots")), 1)


# --- migracao ------------------------------------------------------------------------------

func test_migracao_missao_feita_vira_armadura_conquistada() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 2, "kiting_minutes": 3, "history": [],
		"missions": {"stats": {"near_misses": 40, "survivor_seconds": 200.0}, "done": ["quase_40", "survivor_3min"]},
		"loadout": {"armor": "armadura_pedra", "weapons": [DEFAULT_WEAPON]}}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"shop_state", "armadura_vento")), CONQUERED)
	assert_eq(str(st.call(&"shop_state", "armadura_pedra")), CONQUERED)
	assert_eq(str(st.call(&"shop_state", "armadura_relampago")), LOCKED, "sem a missao, travada")
	assert_eq(str((st.call(&"loadout") as Dictionary).get("armor", "")), "armadura_pedra", "montagem salva vale")
	assert_eq(int(st.call(&"pearls")), 0)
	assert_true(bool(st.call(&"save")))
	var again: Object = shop_store(p)
	if again != null:
		assert_eq(str(again.call(&"shop_state", "armadura_pedra")), CONQUERED, "continua depois de gravar")
		assert_eq(str(again.call(&"shop_state", "armadura_relampago")), LOCKED)


func test_formato_3_com_armadura_comprada_fica_conquistada_e_perolas_nao_voltam() -> void:
	var p: String = tmp_path()
	# Save gravado entre a D-158 e a D-164: o jogador pagou a Armadura do Vento (missao feita).
	write_raw(p, JSON.stringify({"version": 3, "pearls": 37, "history": [], "owned": ["armadura_vento", "arco_longo"],
		"missions": {"stats": {"near_misses": 40, "kills": 50}, "done": ["quase_40", "abates_50"]}}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"shop_state", "armadura_vento")), CONQUERED, "D-164: ja comprada = conquistada")
	assert_true(bool(st.call(&"is_unlocked", "armadura_vento")))
	assert_eq(int(st.call(&"pearls")), 37, "D-164: Perolas ja gastas nao voltam (saldo igual ao do arquivo)")
	assert_eq(str(st.call(&"shop_state", "arco_longo")), OWNED, "a arma comprada continua comprada")
	assert_true(bool(st.call(&"save")))
	var again: Object = shop_store(p)
	if again != null:
		assert_eq(str(again.call(&"shop_state", "armadura_vento")), CONQUERED, "gravar mantem a conquista")
		assert_eq(int(again.call(&"pearls")), 37)
		assert_eq(str(again.call(&"shop_state", "arco_longo")), OWNED)


func test_formato_3_com_missao_feita_e_sem_owned_ja_e_conquistada() -> void:
	var p: String = tmp_path()
	# Estava "liberada" (missao feita, nao comprada): agora a missao basta.
	write_raw(p, JSON.stringify({"version": 3, "pearls": 12, "history": [], "owned": [],
		"missions": {"stats": {"near_misses": 40, "kills": 50}, "done": ["quase_40", "abates_50"]}}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"shop_state", "armadura_vento")), CONQUERED, "D-164: liberada vira conquistada")
	assert_eq(str(st.call(&"shop_state", "arco_longo")), AVAILABLE, "a arma continua so liberada")
	assert_eq(int(st.call(&"pearls")), 12, "saldo intacto")
	assert_eq(int(st.call(&"weapon_slots")), 1, "formato 3 nao ganha espaco de graca")


func test_formato_3_com_armadura_em_owned_sem_a_missao_feita_fica_conquistada() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 3, "pearls": 5, "history": [], "owned": ["armadura_pedra"]}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"shop_state", "armadura_pedra")), CONQUERED, "D-164: o que constava comprado fica conquistado")
	assert_eq(int(st.call(&"pearls")), 5)
