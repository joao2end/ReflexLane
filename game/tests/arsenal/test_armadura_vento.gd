extends "res://tests/_support/arsenal.gd"
## D-116 etapa C: Armadura do Vento.
##   Q: deslize de 4 m com 2 cargas.
##   W: +60% de velocidade por 2,5 s, atravessando inimigos.
##   E: esquiva: 0,4 s imune a tudo, com um passo curto.
##   R: Ventania: recargas pela metade por 6 s + rastro que deixa lento.
##   Passiva: cada quase-acerto (projetil a ate 1 m que nao acerta) tira 1 s das recargas.
## Mantem o D Flash. Numeros em arsenal.tres (armors[armadura_vento].params), com tolerancia.
## A lentidao do rastro usa a API de lentidao dos inimigos da etapa B (Unit.apply_slow/is_slowed).
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Armadura do Vento".

const ID: String = "armadura_vento"
const SLOTS_HALF: PackedStringArray = ["q", "w", "e", "d", "f"]


func _p(key: String) -> float:
	return aparam(ID, key)


func test_dados_da_armadura_do_vento() -> void:
	assert_almost_eq(_p("q_distance"), 4.0, EPS, "Q: 4 m")
	assert_eq(int(_p("q_charges")), 2, "Q: 2 cargas")
	assert_between(_p("q_charge_seconds"), 2.0, 8.0, "Q: tempo de cada carga")
	assert_between(_p("q_seconds"), 0.15, 0.5, "Q: duracao do deslize")
	assert_almost_eq(_p("w_speed_mult"), 1.6, EPS, "W: +60%")
	assert_almost_eq(_p("w_seconds"), 2.5, EPS, "W: 2,5 s")
	assert_between(_p("w_cooldown"), 6.0, 16.0)
	assert_almost_eq(_p("e_immune_seconds"), 0.4, EPS, "E: 0,4 s imune")
	assert_between(_p("e_step_distance"), 1.0, 2.5, "E: passo curto")
	assert_between(_p("e_cooldown"), 4.0, 12.0)
	assert_almost_eq(_p("r_seconds"), 6.0, EPS, "R: 6 s")
	assert_almost_eq(_p("r_cooldown_mult"), 0.5, EPS, "R: recargas pela metade")
	assert_between(_p("r_trail_slow_factor"), 0.5, 0.85, "R: rastro deixa lento")
	assert_between(_p("r_trail_seconds"), 1.0, 4.0)
	assert_between(_p("r_trail_width"), 0.6, 2.0)
	assert_between(_p("r_cooldown"), 30.0, 60.0)
	assert_almost_eq(_p("passive_cdr_seconds"), 1.0, EPS, "passiva: -1 s por quase-acerto")


func test_hud_com_os_nomes_do_vento() -> void:
	await check_hud_names(ID)


func test_mantem_flash_e_q_que_desloca() -> void:
	await check_flash_and_q_move(ID)


func test_sem_ressaca() -> void:
	await check_no_ressaca(ID)


func test_detalhe_na_cor_do_vento() -> void:
	await check_detail(ID)


# --- Q ---------------------------------------------------------------------------------------

func test_q_desliza_4_m_com_2_cargas() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null or not need_method(p, "get_q_charges"):
		return
	assert_eq(int(p.call(&"get_q_charges")), 2, "comeca com 2 cargas")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "q")), 0.0, EPS, "com carga o Q esta pronto")
	var a: Vector3 = p.global_position
	p.call(&"cast_q", a + Vector3(10.0, 0.0, 0.0))
	await step(40)
	assert_almost_eq(gdist(p.global_position, a), _p("q_distance"), 0.1, "1o deslize: 4 m")
	assert_eq(int(p.call(&"get_q_charges")), 1)
	var b: Vector3 = p.global_position
	p.call(&"cast_q", b + Vector3(0.0, 0.0, 10.0))
	await step(40)
	assert_almost_eq(gdist(p.global_position, b), _p("q_distance"), 0.1, "2o deslize logo depois: 4 m")
	assert_eq(int(p.call(&"get_q_charges")), 0)
	assert_gt(float(p.call(&"cooldown_remaining", "q")), 0.0, "sem carga: em recarga")
	var c: Vector3 = p.global_position
	p.call(&"cast_q", c + Vector3(-10.0, 0.0, 0.0))
	await step(20)
	assert_lt(gdist(p.global_position, c), 0.05, "sem carga nao desliza")
	await step(int(ceil(_p("q_charge_seconds") * 60.0)))
	assert_gte(int(p.call(&"get_q_charges")), 1, "uma carga volta em q_charge_seconds")


# --- W ---------------------------------------------------------------------------------------

func test_w_mais_60_por_cento_por_2_5_s() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var base: float = float(p.call(&"current_move_speed"))
	p.call(&"cast_w")
	await step(1)
	assert_almost_eq(float(p.call(&"current_move_speed")), base * 1.6, 0.01, "W: +60%")
	assert_almost_eq(float(p.call(&"cooldown_duration", "w")), _p("w_cooldown"), EPS, "recarga do W da armadura")
	await step(int(2.5 * 60.0) + 3)
	assert_almost_eq(float(p.call(&"current_move_speed")), base, 0.01, "acaba em 2,5 s")


func test_w_atravessa_inimigos() -> void:
	var m: Node = await armored(ID, {"enemies": [[2, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null or not need_method(p, "passes_through_units"):
		return
	p.call(&"grant_invulnerability", 60.0)
	assert_false(bool(p.call(&"passes_through_units")), "sem W nao atravessa")
	p.call(&"cast_w")
	await step(1)
	assert_true(bool(p.call(&"passes_through_units")), "com W atravessa")
	var e: Node3D = enemy(m, 0)
	var e0: Vector3 = e.global_position
	p.call(&"command_move", Vector3(5.0, 0.0, 0.0))
	var max_off: float = 0.0
	for i: int in 90:
		await get_tree().physics_frame
		max_off = maxf(max_off, absf(p.global_position.z))
	assert_almost_eq(p.global_position.x, 5.0, 0.1, "chegou do outro lado")
	assert_lt(max_off, 0.05, "passou reto pelo inimigo (sem ser empurrada para o lado)")
	assert_lt(gdist(e.global_position, e0), 0.05, "o inimigo nao foi empurrado")


# --- E ---------------------------------------------------------------------------------------

func test_e_esquiva_imune_a_tudo_por_0_4_s_com_passo_curto() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null or not need_method(p, "is_immune"):
		return
	var a: Vector3 = p.global_position
	p.call(&"cast_e", a + Vector3(6.0, 0.0, 0.0))
	await step(1)
	assert_true(bool(p.call(&"is_immune")), "E: imune")
	p.call(&"take_hit", 10.0, "teste", "auto")
	p.call(&"apply_stun", 1.0)
	p.call(&"apply_slow", 0.5, 1.0)
	assert_eq(int(p.call(&"get_hits_taken")), 0, "imune: acerto nao conta")
	assert_false(bool(p.call(&"is_stunned")), "imune: sem atordoamento")
	assert_false(bool(p.call(&"is_slowed")), "imune: sem lentidao")
	await step(20)
	assert_almost_eq(gdist(p.global_position, a), _p("e_step_distance"), 0.15, "passo curto na direcao do ponto")
	assert_gt(p.global_position.x, a.x, "passo para o lado do cursor")
	await step(int(0.4 * 60.0))
	assert_false(bool(p.call(&"is_immune")), "acaba em 0,4 s")
	p.call(&"take_hit", 10.0, "teste", "auto")
	assert_eq(int(p.call(&"get_hits_taken")), 1, "depois da esquiva, acerto conta")


func test_e_imune_a_projetil() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Vector3 = p.global_position
	p.call(&"cast_e", o + Vector3(0.0, 0.0, 0.01))
	m.call(&"fire_stun", o + Vector3(1.2, 0.0, 0.0), o + Vector3(-3.0, 0.0, 0.0), "teste")
	await step(12)
	assert_false(bool(p.call(&"is_stunned")), "o projetil atordoante passa sem efeito durante a esquiva")
	assert_eq(int(p.call(&"get_hits_taken")), 0)


# --- R ---------------------------------------------------------------------------------------

func test_r_ventania_recargas_pela_metade_por_6_s() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var base: Dictionary = {}
	for s: String in SLOTS_HALF:
		base[s] = float(p.call(&"cooldown_duration", s))
	p.call(&"cast_r")
	await step(1)
	assert_almost_eq(float(p.call(&"cooldown_duration", "r")), _p("r_cooldown"), EPS, "recarga do R da armadura")
	for s: String in SLOTS_HALF:
		assert_almost_eq(float(p.call(&"cooldown_duration", s)), float(base[s]) * 0.5, EPS, "Ventania: %s pela metade" % s)
	p.call(&"cast_flash", p.global_position + Vector3(3.0, 0.0, 0.0))
	assert_almost_eq(float(p.call(&"cooldown_remaining", "d")), float(base["d"]) * 0.5, 0.05, "Flash usado na Ventania")
	await step(6 * 60 + 3)
	for s: String in SLOTS_HALF:
		assert_almost_eq(float(p.call(&"cooldown_duration", s)), float(base[s]), EPS, "depois de 6 s: %s normal" % s)


func test_r_rastro_deixa_lento() -> void:
	var m: Node = await armored(ID, {"enemies": [[2, 0, 0.3], [2, 0, 3.5]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var on: Node3D = enemy(m, 0)
	var off: Node3D = enemy(m, 1)
	if not need_method(on, "is_slowed"):
		return
	p.call(&"grant_invulnerability", 60.0)
	p.call(&"cast_r")
	p.call(&"command_move", Vector3(4.5, 0.0, 0.0))
	var ok: bool = await until(func() -> bool: return bool(on.call(&"is_slowed")), 90)
	assert_true(ok, "inimigo no rastro fica lento")
	if ok:
		assert_almost_eq(float(on.call(&"get_slow_factor")), _p("r_trail_slow_factor"), EPS)
	assert_false(bool(off.call(&"is_slowed")), "longe do rastro: normal")


# --- passiva ----------------------------------------------------------------------------------

func test_quase_acerto_tira_1_s_das_recargas() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Vector3 = p.global_position
	p.call(&"cast_w")
	p.call(&"cast_flash", o + Vector3(0.0, 0.0, -1.0))
	await step(1)
	o = p.global_position
	var w0: float = float(p.call(&"cooldown_remaining", "w"))
	var d0: float = float(p.call(&"cooldown_remaining", "d"))
	m.call(&"fire_shot", o + Vector3(7.0, 0.0, 0.85), o + Vector3(-7.0, 0.0, 0.85), "teste")
	var frames: int = 0
	while not (m.call(&"get_projectiles") as Array).is_empty() and frames < 240:
		await get_tree().physics_frame
		frames += 1
	var t: float = float(frames) * FRAME
	assert_eq(Log.find("combat", "near_miss").size(), 1, "um quase-acerto")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "w")), w0 - t - 1.0, 0.05, "W: -1 s")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "d")), d0 - t - 1.0, 0.05, "Flash: -1 s")
