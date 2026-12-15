extends "res://tests/_support/arsenal.gd"
## D-116 etapa C: Armadura do Relampago.
##   Q: teleporte de 3 m; recarrega na hora se o ataque fortalecido acertar.
##   W: por 4 s os ataques encadeiam em mais 2 inimigos.
##   E: escudo de 2 s; cada bloqueio dispara um raio em quem atirou.
##   R: Tempestade: por 6 s os ataques atordoam 0,3 s.
##   Passiva: o 3o acerto seguido no mesmo alvo causa dano em area.
## Mantem o D Flash. Numeros em arsenal.tres (armors[armadura_relampago].params), com tolerancia.
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Armadura do Relampago".

const ID: String = "armadura_relampago"


func _p(key: String) -> float:
	return aparam(ID, key)


func test_dados_da_armadura_do_relampago() -> void:
	assert_almost_eq(_p("q_blink_distance"), 3.0, EPS, "Q: teleporte de 3 m")
	assert_between(_p("q_cooldown"), 3.0, 10.0)
	assert_almost_eq(_p("w_seconds"), 4.0, EPS, "W: 4 s")
	assert_eq(int(_p("w_chain_count")), 2, "W: mais 2 inimigos")
	assert_between(_p("w_chain_radius"), 3.0, 6.0)
	assert_between(_p("w_chain_damage_mult"), 0.3, 1.0)
	assert_between(_p("w_cooldown"), 8.0, 18.0)
	assert_almost_eq(_p("e_shield_seconds"), 2.0, EPS, "E: 2 s")
	assert_between(_p("e_bolt_damage_mult"), 0.3, 2.0, "E: dano do raio (x attack_damage)")
	assert_between(_p("e_cooldown"), 6.0, 14.0)
	assert_almost_eq(_p("r_seconds"), 6.0, EPS, "R: 6 s")
	assert_almost_eq(_p("r_stun_seconds"), 0.3, EPS, "R: atordoa 0,3 s")
	assert_between(_p("r_cooldown"), 30.0, 70.0)
	assert_eq(int(_p("passive_hits")), 3, "passiva: 3o acerto seguido")
	assert_between(_p("passive_aoe_radius"), 1.5, 4.0)
	assert_between(_p("passive_aoe_damage_mult"), 0.3, 1.5)


func test_hud_com_os_nomes_do_relampago() -> void:
	await check_hud_names(ID)


func test_mantem_flash_e_q_que_desloca() -> void:
	await check_flash_and_q_move(ID)


func test_detalhe_na_cor_do_relampago() -> void:
	await check_detail(ID)


# --- Q ---------------------------------------------------------------------------------------

func test_q_teleporta_3_m_e_fortalece() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var a: Vector3 = p.global_position
	p.call(&"cast_q", a + Vector3(10.0, 0.0, 0.0))
	await step(1)
	assert_almost_eq(gdist(p.global_position, a), 3.0, 0.1, "teleporte instantaneo de 3 m")
	assert_true(bool(p.call(&"has_empowered_attack")), "proximo ataque fortalecido")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "q")), _p("q_cooldown"), 0.05, "Q em recarga")


func test_q_recarrega_se_o_ataque_fortalecido_acertar() -> void:
	var m: Node = await armored(ID, {"enemies": [[6, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var e: Node3D = enemy(m, 0)
	var got: Array[float] = record(e)
	p.call(&"cast_q", p.global_position + Vector3(10.0, 0.0, 0.0))
	await step(1)
	assert_gt(float(p.call(&"cooldown_remaining", "q")), 0.5)
	p.call(&"command_attack", e)
	var ok: bool = await until(func() -> bool: return got.size() > 0, 120)
	assert_true(ok, "o ataque fortalecido acertou")
	await step(1)
	assert_almost_eq(float(p.call(&"cooldown_remaining", "q")), 0.0, EPS, "acertou: Q pronto de novo")


func test_q_sem_acerto_continua_em_recarga() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"cast_q", p.global_position + Vector3(10.0, 0.0, 0.0))
	await step(30)
	assert_gt(float(p.call(&"cooldown_remaining", "q")), 0.5, "sem acerto, a recarga segue")


# --- W ---------------------------------------------------------------------------------------

func test_w_encadeia_em_mais_2_inimigos_por_4_s() -> void:
	for with_w: bool in [false, true]:
		var m: Node = await armored(ID, {"enemies": [[3, 0, 0], [3, 0, 1.5], [4.5, 0, 0], [3, 0, 9]]})
		var p: Node3D = hero(m)
		if p == null:
			return
		var recs: Array = []
		for i: int in 4:
			recs.append(record(enemy(m, i)))
		if with_w:
			p.call(&"cast_w")
			await step(1)
		var d: float = float(p.call(&"attack_damage"))
		p.call(&"command_attack", enemy(m, 0))
		await until(func() -> bool: return (recs[0] as Array).size() > 0, 120)
		p.call(&"stop")
		await step(20)
		assert_eq((recs[0] as Array).size(), 1, "alvo leva o ataque")
		var chained: int = int((recs[1] as Array).size() > 0) + int((recs[2] as Array).size() > 0)
		if with_w:
			assert_eq(chained, 2, "W: encadeia em mais 2")
			for i: int in [1, 2]:
				var r: Array[float] = recs[i]
				if r.size() > 0:
					assert_almost_eq(r[0], d * _p("w_chain_damage_mult"), 0.05, "dano encadeado")
		else:
			assert_eq(chained, 0, "sem W: so o alvo")
		assert_eq((recs[3] as Array).size(), 0, "longe demais: nada")
		m.queue_free()
		await step(1)


# --- E ---------------------------------------------------------------------------------------

func test_e_bloqueia_e_dispara_raio_em_quem_atirou() -> void:
	var m: Node = await armored(ID, {"enemies": [[6, 0, 0], [-6, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var shooter: Node3D = enemy(m, 0)
	var other: Node3D = enemy(m, 1)
	var got: Array[float] = record(shooter)
	var got_other: Array[float] = record(other)
	p.call(&"cast_e")
	await step(1)
	assert_true(bool(p.call(&"is_e_shield_up")))
	m.call(&"fire_shot", shooter.global_position, p.global_position, "teste")
	var ok: bool = await until(func() -> bool: return got.size() > 0, 180)
	assert_true(ok, "o raio acerta quem atirou")
	if ok:
		assert_almost_eq(got[0], float(p.call(&"attack_damage")) * _p("e_bolt_damage_mult"), 0.05, "dano do raio")
	assert_eq(got_other.size(), 0, "so quem atirou")
	assert_eq(int(p.call(&"get_hits_taken")), 0, "bloqueou")
	assert_gte(Log.find("combat", "e_bolt").size(), 1, "log combat/e_bolt")
	assert_almost_eq(float((m.call(&"get_match_mission_stats") as Dictionary).get("e_blocks", 0.0)), 1.0, EPS,
		"conta como bloqueio do E (missao 4)")


func test_e_dura_2_s() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"cast_e")
	await step(int(1.8 * 60.0))
	assert_true(bool(p.call(&"is_e_shield_up")))
	await step(int(0.4 * 60.0))
	assert_false(bool(p.call(&"is_e_shield_up")), "acaba em 2 s")
	assert_almost_eq(float(p.call(&"cooldown_duration", "e")), _p("e_cooldown"), EPS)


# --- R ---------------------------------------------------------------------------------------

func test_r_tempestade_ataques_atordoam_0_3_s() -> void:
	var m: Node = await armored(ID, {"enemies": [[3, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var e: Node3D = enemy(m, 0)
	var got: Array[float] = record(e)
	p.call(&"command_attack", e)
	await until(func() -> bool: return got.size() >= 1, 120)
	await step(1)
	assert_false(bool(e.call(&"is_stunned")), "sem R o ataque nao atordoa")
	p.call(&"cast_r")
	await until(func() -> bool: return got.size() >= 2, 120)
	await step(1)
	assert_true(bool(e.call(&"is_stunned")), "R: o ataque atordoa")
	p.call(&"stop")
	await step(int(0.3 * 60.0) + 2)
	assert_false(bool(e.call(&"is_stunned")), "atordoamento de 0,3 s")
	assert_almost_eq(float(p.call(&"cooldown_duration", "r")), _p("r_cooldown"), EPS)


func test_r_acaba_em_6_s() -> void:
	var m: Node = await armored(ID, {"enemies": [[3, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var e: Node3D = enemy(m, 0)
	p.call(&"cast_r")
	await step(6 * 60 + 3)
	var got: Array[float] = record(e)
	p.call(&"command_attack", e)
	await until(func() -> bool: return got.size() >= 1, 120)
	await step(1)
	assert_false(bool(e.call(&"is_stunned")), "depois de 6 s o ataque nao atordoa")


# --- passiva ----------------------------------------------------------------------------------

func test_passiva_3o_acerto_seguido_causa_dano_em_area() -> void:
	var m: Node = await armored(ID, {"enemies": [[3, 0, 0], [3, 0, 1.4], [3, 0, 7]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var target: Node3D = enemy(m, 0)
	var near: Array[float] = record(enemy(m, 1))
	var far: Array[float] = record(enemy(m, 2))
	var hits: Array[float] = record(target)
	var d: float = float(p.call(&"attack_damage"))
	p.call(&"command_attack", target)
	await until(func() -> bool: return hits.size() >= 2, 240)
	await step(2)
	assert_eq(near.size(), 0, "1o e 2o acertos: sem area")
	await until(func() -> bool: return near.size() > 0, 120)
	assert_eq(near.size(), 1, "3o acerto seguido: dano em area no vizinho")
	if near.size() == 1:
		assert_almost_eq(near[0], d * _p("passive_aoe_damage_mult"), 0.05, "dano da area")
	assert_eq(far.size(), 0, "fora do raio: nada")
	assert_eq(Log.find("combat", "e_bolt").size(), 0)
