extends "res://tests/_support/arsenal.gd"
## D-116 etapa C: Armadura de Pedra.
##   Q: investida curta que empurra quem esta na frente.
##   W: -40% de dano recebido por 3 s.
##   E: escudo de 3 s que reflete os projeteis.
##   R: Muralha: imune a atordoamento e lentidao por 8 s, +20% de vida.
##   Passiva: ignora um acerto a cada 20 s.
## Mantem o D Flash. Numeros em arsenal.tres (armors[armadura_pedra].params), com tolerancia.
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Armadura de Pedra".

const ID: String = "armadura_pedra"


func _p(key: String) -> float:
	return aparam(ID, key)


func test_dados_da_armadura_de_pedra() -> void:
	assert_between(_p("q_charge_distance"), 1.5, 3.0, "Q: investida curta")
	assert_between(_p("q_push_distance"), 2.0, 4.0, "Q: empurrao")
	assert_between(_p("q_push_width"), 0.8, 2.0, "Q: largura de quem esta na frente")
	assert_between(_p("q_cooldown"), 3.0, 10.0)
	assert_almost_eq(_p("w_damage_taken_mult"), 0.6, EPS, "W: -40% de dano")
	assert_almost_eq(_p("w_seconds"), 3.0, EPS, "W: 3 s")
	assert_between(_p("w_cooldown"), 8.0, 18.0)
	assert_almost_eq(_p("e_reflect_seconds"), 3.0, EPS, "E: 3 s")
	assert_between(_p("e_reflect_damage_mult"), 0.25, 2.0, "E: dano do reflexo (x attack_damage)")
	assert_between(_p("e_cooldown"), 6.0, 14.0)
	assert_almost_eq(_p("r_seconds"), 8.0, EPS, "R: 8 s")
	assert_almost_eq(_p("r_hp_mult"), 1.2, EPS, "R: +20% de vida")
	assert_between(_p("r_cooldown"), 30.0, 70.0)
	assert_almost_eq(_p("passive_hit_cooldown"), 20.0, EPS, "passiva: um acerto a cada 20 s")


func test_hud_com_os_nomes_da_pedra() -> void:
	await check_hud_names(ID)


func test_mantem_flash_e_q_que_desloca() -> void:
	await check_flash_and_q_move(ID)


func test_sem_ressaca() -> void:
	await check_no_ressaca(ID)


func test_detalhe_na_cor_da_pedra() -> void:
	await check_detail(ID)


# --- Q ---------------------------------------------------------------------------------------

func test_q_investida_empurra_quem_esta_na_frente() -> void:
	var m: Node = await armored(ID, {"enemies": [[2, 0, 0], [-2, 0, 0], [1.5, 0, 3.5]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var front: Node3D = enemy(m, 0)
	var back: Node3D = enemy(m, 1)
	var side: Node3D = enemy(m, 2)
	var f0: Vector3 = front.global_position
	var b0: Vector3 = back.global_position
	var s0: Vector3 = side.global_position
	var a: Vector3 = p.global_position
	p.call(&"cast_q", a + Vector3(6.0, 0.0, 0.0))
	await step(60)
	assert_gt(p.global_position.x - a.x, 0.5, "ela avanca")
	assert_gte(front.global_position.x - f0.x, _p("q_push_distance") * 0.7, "quem esta na frente e empurrado para longe")
	assert_lt(gdist(back.global_position, b0), 0.05, "quem esta atras nao")
	assert_lt(gdist(side.global_position, s0), 0.05, "quem esta fora da largura nao")


# --- W ---------------------------------------------------------------------------------------

func test_w_reduz_40_por_cento_do_dano_por_3_s() -> void:
	var m: Node = await armored(ID, {"submode": "survivor", "enemies": []})
	var p: Node3D = hero(m)
	if p == null:
		return
	var amounts: Array[float] = []
	p.connect(&"hit_taken", func(amount: float, _kind: String) -> void: amounts.append(amount))
	# A passiva ignora o 1o acerto: gasta antes.
	p.call(&"take_hit", 1.0, "teste", "auto")
	var hp0: float = num(p, "hp")
	p.call(&"cast_w")
	await step(1)
	p.call(&"take_hit", 100.0, "teste", "auto")
	assert_almost_eq(hp0 - num(p, "hp"), 60.0, 0.01, "W: leva 60 de 100")
	if amounts.size() >= 1:
		assert_almost_eq(amounts[amounts.size() - 1], 60.0, 0.01, "hit_taken com o dano reduzido")
	assert_almost_eq(float(p.call(&"cooldown_duration", "w")), _p("w_cooldown"), EPS)
	await step(3 * 60 + 3)
	var hp1: float = num(p, "hp")
	p.call(&"take_hit", 50.0, "teste", "auto")
	assert_almost_eq(hp1 - num(p, "hp"), 50.0, 0.01, "depois de 3 s, dano inteiro")


# --- E ---------------------------------------------------------------------------------------

func test_e_reflete_o_projetil_de_volta() -> void:
	var m: Node = await armored(ID, {"enemies": [[6, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var e: Node3D = enemy(m, 0)
	var got: Array[float] = record(e)
	var o: Vector3 = p.global_position
	p.call(&"cast_e")
	await step(1)
	assert_true(bool(p.call(&"is_e_shield_up")), "escudo de pedra levantado")
	m.call(&"fire_shot", e.global_position + Vector3(-0.8, 0.0, 0.0), o, "teste")
	var ok: bool = await until(func() -> bool: return got.size() > 0, 180)
	assert_true(ok, "o projetil refletido volta e acerta quem esta na linha de tiro")
	if ok:
		assert_almost_eq(got[0], float(p.call(&"attack_damage")) * _p("e_reflect_damage_mult"), 0.05,
			"dano do reflexo = attack_damage() x e_reflect_damage_mult")
	assert_eq(int(p.call(&"get_hits_taken")), 0, "ela nao foi atingida")
	assert_gte(Log.find("combat", "projectile_reflected").size(), 1, "log combat/projectile_reflected")
	assert_almost_eq(float((m.call(&"get_match_mission_stats") as Dictionary).get("e_blocks", 0.0)), 1.0, EPS,
		"reflexo conta como bloqueio do E (missao 4)")


func test_e_dura_3_s() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"cast_e")
	await step(int(2.8 * 60.0))
	assert_true(bool(p.call(&"is_e_shield_up")), "ainda de pe em 2,8 s")
	await step(int(0.4 * 60.0))
	assert_false(bool(p.call(&"is_e_shield_up")), "acabou depois de 3 s")
	assert_almost_eq(float(p.call(&"cooldown_duration", "e")), _p("e_cooldown"), EPS)


# --- R ---------------------------------------------------------------------------------------

func test_r_muralha_imune_a_controle_e_mais_vida_por_8_s() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var hp_max: float = num(p, "max_hp")
	var speed: float = float(p.call(&"current_move_speed"))
	p.call(&"cast_r")
	await step(1)
	assert_almost_eq(num(p, "max_hp"), hp_max * 1.2, 0.01, "R: +20% de vida maxima")
	assert_almost_eq(num(p, "hp"), hp_max * 1.2, 0.01, "R: a vida sobe junto")
	p.call(&"apply_stun", 1.0)
	p.call(&"apply_slow", 0.5, 2.0)
	p.call(&"set_goo_slow", 0.6)
	await step(1)
	assert_false(bool(p.call(&"is_stunned")), "R: imune a atordoamento")
	assert_almost_eq(float(p.call(&"current_move_speed")), speed, 0.01, "R: imune a lentidao (inclusive gosma)")
	assert_almost_eq(float(p.call(&"cooldown_duration", "r")), _p("r_cooldown"), EPS)
	p.call(&"set_goo_slow", 1.0)
	await step(8 * 60 + 3)
	assert_almost_eq(num(p, "max_hp"), hp_max, 0.01, "depois de 8 s a vida maxima volta")
	assert_lte(num(p, "hp"), hp_max + 0.01, "a vida nao passa do maximo")
	p.call(&"apply_stun", 0.5)
	assert_true(bool(p.call(&"is_stunned")), "depois de 8 s atordoa de novo")


# --- passiva ----------------------------------------------------------------------------------

func test_passiva_ignora_um_acerto_a_cada_20_s() -> void:
	var m: Node = await armored(ID, {"submode": "survivor", "enemies": []})
	var p: Node3D = hero(m)
	if p == null:
		return
	var hp0: float = num(p, "hp")
	p.call(&"take_hit", 30.0, "teste", "auto")
	assert_eq(int(p.call(&"get_hits_taken")), 0, "1o acerto ignorado")
	assert_almost_eq(num(p, "hp"), hp0, EPS, "sem perder vida")
	assert_eq(Log.find("combat", "hit_ignored").size(), 1, "log combat/hit_ignored")
	p.call(&"take_hit", 30.0, "teste", "auto")
	assert_eq(int(p.call(&"get_hits_taken")), 1, "o seguinte conta")
	await step(int(19.0 * 60.0))
	p.call(&"take_hit", 30.0, "teste", "auto")
	assert_eq(int(p.call(&"get_hits_taken")), 2, "antes de 20 s ainda conta")
	await step(int(1.2 * 60.0))
	p.call(&"take_hit", 30.0, "teste", "auto")
	assert_eq(int(p.call(&"get_hits_taken")), 2, "passados 20 s, ignora de novo")
	assert_eq(Log.find("combat", "hit_ignored").size(), 2)
