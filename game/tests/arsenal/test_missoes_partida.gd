extends "res://tests/_support/progressao_d158.gd"
## D-116 etapa A: a partida conta as missoes em qualquer submodo (abates, quase-acertos, bloqueios
## do E, fases vencidas, fase sem acerto, tempo no Survivor); completar uma mostra um toast e a
## recompensa fica liberada para a proxima montagem (gravada na hora).
## Inimigos sempre colocados pelo scenario_setup (nada depende do mapa, D-115).
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Missoes na partida".
## D-158 (emenda): a missao concluida LIBERA a peca na loja (shop_state "liberada"); desbloquear e
## comprar com Perolas (tests/CONTRATO_progressao_d158_f1.md). Antes: is_unlocked na hora.


func _seed(stats: Dictionary) -> void:
	var st: Object = arsenal_store(tmp_save)
	if st != null:
		st.call(&"add_mission_stats", stats)


func _store() -> Object:
	return arsenal_store(tmp_save)


func _stat(m: Node, key: String) -> float:
	return float((m.call(&"get_match_mission_stats") as Dictionary).get(key, 0.0))


func _completed_logs() -> Array:
	var out: Array = []
	for ev: Dictionary in Log.find("mission", "completed"):
		out.append(str((ev["data"] as Dictionary).get("id", "")))
	return out


# --- abates ----------------------------------------------------------------------------

func test_abate_da_heroina_conta_e_o_do_mundo_nao() -> void:
	var m: Node = await arsenal_mode({"enemies": [[5, 0, 0], [-5, 0, 0], [0, 0, 6]]})
	if not mode_arsenal_api(m):
		return
	var es: Array = (m.call(&"get_enemies") as Array).duplicate()
	(es[0] as Node).call(&"take_damage", 1.0e9, true)
	(es[1] as Node).call(&"take_damage", 1.0e9, false)
	await step(2)
	assert_almost_eq(_stat(m, "kills"), 1.0, EPS, "so o abate da heroina conta")


func test_cinquenta_abates_completa_na_hora_com_toast_e_salva() -> void:
	_seed({"kills": 49})
	var m: Node = await arsenal_mode({"enemies": [[5, 0, 0], [-6, 0, 0]]})
	if not mode_arsenal_api(m):
		return
	var arco: Resource = weapon("arco_longo")
	var mi: Resource = mission("abates_50")
	if arco == null or mi == null:
		return
	assert_eq(toast_text(m), "", "sem toast antes")
	(enemy(m, 0, false) as Node).call(&"take_damage", 1.0e9, true)
	var ok: bool = await until(func() -> bool: return _completed_logs().has("abates_50"), 10)
	assert_true(ok, "log mission/completed {id: abates_50} logo no abate")
	await step(2)
	var txt: String = toast_text(m)
	assert_true(txt.contains(str(mi.get("name"))), "toast mostra o nome da missao (veio '%s')" % txt)
	assert_true(txt.contains(str(arco.get("name"))), "toast mostra a recompensa (veio '%s')" % txt)
	var st: Object = _store()
	if st != null:
		assert_eq(state_of(st, "arco_longo"), "liberada", "D-158: liberado e gravado na hora (antes do fim) (na loja)")
	var ev: Array[Dictionary] = Log.find("mission", "completed")
	if ev.size() >= 1:
		assert_eq(str((ev[0]["data"] as Dictionary).get("reward", "")), "arco_longo", "completed.reward")


func test_toast_some_depois_do_tempo() -> void:
	_seed({"kills": 49})
	var a: Resource = arsenal()
	var m: Node = await arsenal_mode({"enemies": [[5, 0, 0], [-6, 0, 0]]})
	if not mode_arsenal_api(m) or a == null:
		return
	(enemy(m, 0, false) as Node).call(&"take_damage", 1.0e9, true)
	await step(3)
	assert_ne(toast_text(m), "", "toast visivel")
	await step(int(ceil((float(a.get("toast_seconds")) + 0.5) * 60.0)))
	assert_eq(toast_text(m), "", "toast some depois de toast_seconds")


func test_duas_missoes_juntas_mostram_dois_toasts() -> void:
	_seed({"kills": 48})
	var m: Node = await arsenal_mode({"phase": 3, "enemies": [[5, 0, 0], [-6, 0, 0], [0, 0, 7]]})
	if not mode_arsenal_api(m):
		return
	var a: Resource = arsenal()
	var m1: Resource = mission("abates_50")
	var m3: Resource = mission("fase_3")
	if a == null or m1 == null or m3 == null:
		return
	# D-134: a fase 3 so e vencida com o chefe derrubado (os 3 comuns e depois o chefe).
	await CHEFE.clear_phase(get_tree(), m)
	var seen: Dictionary = {}
	var frames: int = int(ceil((2.0 * float(a.get("toast_seconds")) + 2.0) * 60.0))
	for i: int in frames:
		await get_tree().physics_frame
		var t: String = toast_text(m)
		for nm: String in [str(m1.get("name")), str(m3.get("name"))]:
			if t.contains(nm):
				seen[nm] = true
	assert_eq(ids(_completed_logs()), ids(["abates_50", "fase_3"]), "as duas completam")
	assert_eq(seen.size(), 2, "um toast para cada (em fila): viu %s" % [seen.keys()])


# --- fases ----------------------------------------------------------------------------

func test_vencer_a_fase_3_em_qualquer_submodo() -> void:
	for sub: String in ["misto", "range"]:
		Log.clear_buffer()
		var m: Node = await arsenal_mode({"phase": 3, "submode": sub,
			"enemies": [{"pos": [5, 0, 0], "type": "ranged"}]})
		if not mode_arsenal_api(m):
			return
		# D-134: vencer a fase = derrubar o chefe tambem.
		await CHEFE.clear_phase(get_tree(), m)
		await step(3)
		assert_almost_eq(_stat(m, "phase_won_any"), 3.0, EPS, "%s: fase 3 vencida" % sub)
		assert_almost_eq(_stat(m, "phase_won_" + sub), 3.0, EPS, "%s: contador do submodo" % sub)
		assert_true(_completed_logs().has("fase_3"), "%s: missao fase_3" % sub)
		m.queue_free()
		await step(1)
	var st: Object = _store()
	if st != null:
		assert_eq(state_of(st, "besta_rapida"), "liberada", "D-158: missao 2 libera a Besta Rapida (na loja)")


func test_fase_sem_acerto_conta_e_com_acerto_nao() -> void:
	var m: Node = await arsenal_mode({"enemies": [[5, 0, 0]]})
	if not mode_arsenal_api(m):
		return
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"take_hit", 1.0, "teste", "auto")
	await step(3)
	# D-134: vencer a fase = derrubar o chefe tambem.
	await CHEFE.clear_phase(get_tree(), m)
	await step(3)
	assert_almost_eq(_stat(m, "phase_won_any"), 1.0, EPS, "fase 1 vencida")
	assert_almost_eq(_stat(m, "flawless_phases"), 0.0, EPS, "levou acerto nesta fase: nao conta")
	# Fase 2 (comeca depois da pausa entre fases) sem acerto.
	var run: Object = m.call(&"get_run") as Object
	var ok: bool = await until(func() -> bool: return int(run.get("phase")) == 2 and (m.call(&"get_enemies") as Array).size() > 0, 240)
	assert_true(ok, "fase 2 comecou")
	await CHEFE.clear_phase(get_tree(), m)
	await step(3)
	assert_almost_eq(_stat(m, "flawless_phases"), 1.0, EPS, "fase 2 vencida sem acerto conta")
	assert_true(_completed_logs().has("fase_sem_acerto"), "missao 6")
	var st: Object = _store()
	if st != null:
		assert_eq(state_of(st, "disco_bumerangue"), "liberada", "D-158: missao 6 libera o Disco Bumerangue (na loja)")


func test_melee_fase_5_libera_o_orbe_e_range_fase_5_a_melhoria() -> void:
	for sub: String in ["melee", "range"]:
		var kind: String = "melee" if sub == "melee" else "ranged"
		var m: Node = await arsenal_mode({"phase": 5, "submode": sub,
			"enemies": [{"pos": [6, 0, 0], "type": kind}, {"pos": [-6, 0, 0], "type": kind}]})
		if not mode_arsenal_api(m):
			return
		# D-134: vencer a fase 5 = derrubar o chefe tambem.
		await CHEFE.clear_phase(get_tree(), m)
		await step(4)
		m.queue_free()
		await step(1)
	var st: Object = _store()
	if st == null:
		return
	assert_true(bool(st.call(&"is_mission_done", "melee_fase_5")))
	assert_true(bool(st.call(&"is_mission_done", "range_fase_5")))
	assert_eq(state_of(st, "orbe_ricochete"), "liberada", "D-158: missao 8: Orbe Ricochete (na loja)")
	assert_eq(int(st.call(&"weapon_level", "orbe_ricochete")), 1, "missao 9: +1 ricochete")


# --- projeteis -------------------------------------------------------------------------

func test_quase_acerto_conta_so_dentro_de_1_m() -> void:
	var m: Node = await arsenal_mode()
	if not mode_arsenal_api(m):
		return
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Vector3 = p.global_position
	# Passa a 0,85 m do centro dela (nao encosta: raio do tiro + corpo < 0,85) -> quase-acerto.
	m.call(&"fire_shot", o + Vector3(7.0, 0.0, 0.85), o + Vector3(-7.0, 0.0, 0.85), "teste")
	await until(func() -> bool: return (m.call(&"get_projectiles") as Array).is_empty(), 240)
	assert_eq(int(p.call(&"get_hits_taken")), 0, "nao acertou")
	assert_almost_eq(_stat(m, "near_misses"), 1.0, EPS, "passou a 0,85 m: quase-acerto")
	assert_eq(Log.find("combat", "near_miss").size(), 1, "log combat/near_miss")
	# Passa a 1,6 m: longe demais.
	m.call(&"fire_shot", o + Vector3(7.0, 0.0, -1.6), o + Vector3(-7.0, 0.0, -1.6), "teste")
	await until(func() -> bool: return (m.call(&"get_projectiles") as Array).is_empty(), 240)
	assert_almost_eq(_stat(m, "near_misses"), 1.0, EPS, "a 1,6 m nao conta")
	# Projetil atordoante tambem conta.
	m.call(&"fire_stun", o + Vector3(0.9, 0.0, 7.0), o + Vector3(0.9, 0.0, -7.0), "teste")
	await until(func() -> bool: return (m.call(&"get_projectiles") as Array).is_empty(), 240)
	assert_false(bool(p.call(&"is_stunned")))
	assert_almost_eq(_stat(m, "near_misses"), 2.0, EPS, "projetil atordoante a 0,9 m: quase-acerto")


func test_projetil_que_acerta_nao_e_quase_acerto() -> void:
	var m: Node = await arsenal_mode()
	if not mode_arsenal_api(m):
		return
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Vector3 = p.global_position
	m.call(&"fire_shot", o + Vector3(6.0, 0.0, 0.0), o, "teste")
	await until(func() -> bool: return int(p.call(&"get_hits_taken")) > 0, 240)
	await step(2)
	assert_eq(int(p.call(&"get_hits_taken")), 1, "acertou")
	assert_almost_eq(_stat(m, "near_misses"), 0.0, EPS, "acerto nao e quase-acerto")


func test_quarenta_quase_acertos_liberam_a_armadura_do_vento() -> void:
	_seed({"near_misses": 39})
	var m: Node = await arsenal_mode()
	if not mode_arsenal_api(m):
		return
	var o: Vector3 = hero(m).global_position
	m.call(&"fire_shot", o + Vector3(7.0, 0.0, 0.85), o + Vector3(-7.0, 0.0, 0.85), "teste")
	await until(func() -> bool: return _completed_logs().has("quase_40"), 240)
	assert_true(_completed_logs().has("quase_40"), "missao 3")
	var st: Object = _store()
	if st != null:
		assert_eq(state_of(st, "armadura_vento"), CONQUERED, "D-164: conquistada na hora (sem loja)")


func test_bloqueio_do_e_conta_e_libera_o_canhao() -> void:
	_seed({"e_blocks": 29})
	var m: Node = await arsenal_mode()
	if not mode_arsenal_api(m):
		return
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"cast_e")
	var o: Vector3 = p.global_position
	m.call(&"fire_shot", o + Vector3(4.0, 0.0, 0.0), o, "teste")
	await until(func() -> bool: return Log.find("combat", "projectile_blocked").size() > 0, 120)
	await step(2)
	assert_almost_eq(_stat(m, "e_blocks"), 1.0, EPS, "bloqueio do E conta")
	assert_almost_eq(_stat(m, "near_misses"), 0.0, EPS, "bloqueado nao e quase-acerto")
	assert_true(_completed_logs().has("bloqueios_30"), "missao 4")
	var st: Object = _store()
	if st != null:
		assert_eq(state_of(st, "canhao_mare"), "liberada", "D-158: missao 4 libera o Canhao da Mare (na loja)")


# --- Survivor ----------------------------------------------------------------------------

func test_survivor_3_e_6_minutos() -> void:
	var m: Node = await arsenal_mode({"submode": "survivor", "enemies": []})
	if not mode_arsenal_api(m):
		return
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 3600.0)
	var run: Object = m.call(&"get_run") as Object
	run.call(&"tick", 181.0)
	await until(func() -> bool: return _completed_logs().has("survivor_3min"), 30)
	assert_true(_completed_logs().has("survivor_3min"), "3 min no Survivor: missao 5 na hora")
	assert_false(_completed_logs().has("survivor_6min"))
	run.call(&"tick", 180.0)
	await until(func() -> bool: return _completed_logs().has("survivor_6min"), 30)
	assert_true(_completed_logs().has("survivor_6min"), "6 min: missao 10")
	var st: Object = _store()
	if st != null:
		assert_eq(state_of(st, "armadura_pedra"), CONQUERED, "D-164: conquistada na hora (sem loja)")
		assert_eq(state_of(st, "lanca_geada"), "liberada", "D-158: liberada (na loja)")


# --- gravacao ----------------------------------------------------------------------------

func test_contadores_da_partida_gravados_no_fim() -> void:
	var m: Node = await arsenal_mode({"enemies": [[5, 0, 0], [-6, 0, 0], [0, 0, 7]]})
	if not mode_arsenal_api(m):
		return
	var es: Array = (m.call(&"get_enemies") as Array).duplicate()
	(es[0] as Node).call(&"take_damage", 1.0e9, true)
	(es[1] as Node).call(&"take_damage", 1.0e9, true)
	await step(2)
	var run: Object = m.call(&"get_run") as Object
	run.call(&"tick", Rules.MAX_MATCH_SECONDS + 1.0)
	await step(4)
	assert_ne(str(run.get("state")), "running", "a partida acabou")
	var st: Object = _store()
	if st != null:
		assert_almost_eq(float(st.call(&"mission_stat", "kills")), 2.0, EPS, "abates gravados no fim da partida")


func test_contadores_gravados_ao_sair_pelo_menu() -> void:
	var m: Node = await arsenal_mode({"enemies": [[5, 0, 0], [-6, 0, 0]]})
	if not mode_arsenal_api(m) or not need_method(m, "back_to_menu"):
		return
	(enemy(m, 0, false) as Node).call(&"take_damage", 1.0e9, true)
	await step(2)
	var got: Array[Node] = capture(m)
	m.call(&"back_to_menu")
	await step(1)
	adopt(got)
	var st: Object = _store()
	if st != null:
		assert_almost_eq(float(st.call(&"mission_stat", "kills")), 1.0, EPS, "abate gravado ao voltar ao menu")


func test_resultado_leva_a_montagem() -> void:
	var m: Node = await arsenal_mode({"armor": DEFAULT_ARMOR, "weapons": ["besta_rapida", "arco_longo"]})
	if not mode_arsenal_api(m) or not need_method(m, "get_result"):
		return
	var run: Object = m.call(&"get_run") as Object
	run.call(&"tick", Rules.MAX_MATCH_SECONDS + 1.0)
	await step(4)
	var res: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(res.get("armor", "")), DEFAULT_ARMOR, "resultado leva a armadura")
	assert_eq(res.get("weapons", []) as Array, ["besta_rapida", "arco_longo"], "resultado leva as armas")
