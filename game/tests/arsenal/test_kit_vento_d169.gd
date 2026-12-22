extends "res://tests/_support/kits_d169.gd"
## D-169: kit da Armadura do Vento (mobilidade e controle de distancia), substitui o da D-116.
##   Q Rajada: avanco curto ate o cursor; ao chegar, empurra para longe quem estiver perto.
##   W Redemoinho: area no cursor que puxa os inimigos para o centro e deixa 40% mais lento por 2 s.
##   E Passo do Vento: 2 s atravessando unidades, +30% de velocidade.
##   R Tornado: tornado que avanca na direcao do cursor por 4 s e arremessa os inimigos no caminho.
##   Passiva Corrente de Ar: andar sem atacar acumula pilhas de velocidade.
## Numeros em armors[armadura_vento].params. Contrato: tests/CONTRATO_kits_d169.md, "Vento".

const ID: String = "armadura_vento"


func _p(key: String) -> float:
	return aparam(ID, key)


func test_dados_do_kit_do_vento() -> void:
	check_params(ID)
	assert_lte(_p("passive_speed_per_stack") * _p("passive_max_stacks"), 0.3 + EPS,
		"Corrente de Ar: no maximo +30% de velocidade somando as pilhas")


func test_recargas_do_vento_vem_dos_dados() -> void:
	await check_cooldowns(ID)


func test_lancamentos_e_log_do_vento() -> void:
	await check_casts_log(ID)


func test_hud_do_vento() -> void:
	await check_hud_names(ID)


# --- Q Rajada ---------------------------------------------------------------------------------

func test_q_rajada_avanca_e_empurra_quem_esta_perto() -> void:
	var m: Node = await armored(ID, {"enemies": [[4.5, 0, 0.5], [0, 0, 8]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var near: Node3D = enemy(m, 0)
	var far: Node3D = enemy(m, 1)
	var n0: Vector3 = near.global_position
	var f0: Vector3 = far.global_position
	var a: Vector3 = p.global_position
	p.call(&"cast_q", a + Vector3(10.0, 0.0, 0.0))
	await step(frames_for(_p("q_seconds") + _p("q_push_seconds")) + 20)
	assert_almost_eq(gdist(p.global_position, a), _p("q_distance"), 0.15, "Rajada: avanco de q_distance na direcao do cursor")
	assert_gt(p.global_position.x, a.x, "avancou para o lado do cursor")
	var d_before: float = gdist(n0, p.global_position)
	var d_after: float = gdist(near.global_position, p.global_position)
	assert_gte(d_after - d_before, _p("q_push_distance") * 0.6,
		"quem estava a menos de q_push_radius dela ao chegar foi empurrado para longe (%.2f -> %.2f m)" % [d_before, d_after])
	assert_lt(gdist(far.global_position, f0), 0.05, "quem estava longe nao se mexe")


func test_q_rajada_tem_uma_carga_so() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var a: Vector3 = p.global_position
	p.call(&"cast_q", a + Vector3(10.0, 0.0, 0.0))
	await step(40)
	var b: Vector3 = p.global_position
	p.call(&"cast_q", b + Vector3(0.0, 0.0, 10.0))
	await step(30)
	assert_lt(gdist(p.global_position, b), 0.05, "D-169: sem as 2 cargas da D-116, o 2o Q logo depois nao sai")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "q")), _p("q_cooldown") - 70.0 / 60.0, 0.1,
		"uma recarga so, de q_cooldown")


# --- W Redemoinho -------------------------------------------------------------------------------

func test_w_redemoinho_puxa_para_o_centro_e_deixa_lento() -> void:
	var m: Node = await armored(ID, {"enemies": [[5, 0, 2], [5, 0, -2], [5, 0, 6]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var c: Vector3 = Vector3(5.0, 0.0, 0.0)
	var in_a: Node3D = enemy(m, 0)
	var in_b: Node3D = enemy(m, 1)
	var out: Node3D = enemy(m, 2)
	if not need_method(in_a, "is_slowed"):
		return
	var o0: Vector3 = out.global_position
	p.call(&"cast_w", c)
	await step(frames_for(_p("w_pull_seconds")) + 10)
	for e: Node3D in [in_a, in_b]:
		assert_lt(gdist(e.global_position, c), 2.0 - 0.6, "Redemoinho: quem esta dentro e puxado para o centro (%.2f m)" % gdist(e.global_position, c))
		assert_true(bool(e.call(&"is_slowed")), "Redemoinho: dentro fica lento")
		assert_almost_eq(float(e.call(&"get_slow_factor")), _p("w_slow_factor"), EPS, "40% mais lento (fator 0,6)")
	assert_lt(gdist(out.global_position, o0), 0.05, "fora do raio: nao e puxado")
	assert_false(bool(out.call(&"is_slowed")), "fora do raio: nao fica lento")
	assert_eq(kit_vfx_visible(m, "redemoinho").is_empty(), false, "efeito do Redemoinho visivel")
	await step(frames_for(_p("w_slow_seconds")) + 15)
	assert_false(bool(in_a.call(&"is_slowed")), "a lentidao dura w_slow_seconds (2 s)")


func test_w_redemoinho_fica_no_alcance() -> void:
	var m: Node = await armored(ID, {"enemies": [[18, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var e: Node3D = enemy(m, 0)
	p.call(&"cast_w", Vector3(18.0, 0.0, 0.0))
	await step(frames_for(_p("w_pull_seconds")) + 5)
	assert_false(bool(e.call(&"is_slowed")), "cursor alem de w_range: o redemoinho para no alcance e nao pega quem esta a 18 m")
	var fx: Array[Node3D] = kit_vfx_visible(m, "redemoinho")
	assert_false(fx.is_empty(), "efeito do Redemoinho visivel")
	if not fx.is_empty():
		assert_lte(gdist(fx[0].global_position, p.global_position), _p("w_range") + 0.1, "centro no maximo a w_range dela")


# --- E Passo do Vento -----------------------------------------------------------------------------

func test_e_passo_do_vento_atravessa_e_corre_mais_por_2_s() -> void:
	var m: Node = await armored(ID, {"enemies": [[2, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null or not need_method(p, "passes_through_units"):
		return
	p.call(&"grant_invulnerability", 60.0)
	var base: float = float(p.call(&"current_move_speed"))
	assert_false(bool(p.call(&"passes_through_units")), "sem E nao atravessa")
	p.call(&"cast_e")
	await step(1)
	assert_true(bool(p.call(&"passes_through_units")), "E: atravessa unidades")
	assert_almost_eq(float(p.call(&"current_move_speed")), base * _p("e_speed_mult"), 0.02, "E: +30% de velocidade")
	assert_false(bool(p.call(&"is_immune")), "D-169: o E nao e mais a esquiva imune da D-116")
	var e: Node3D = enemy(m, 0)
	var e0: Vector3 = e.global_position
	p.call(&"command_move", Vector3(5.0, 0.0, 0.0))
	var max_off: float = 0.0
	for i: int in 70:
		await get_tree().physics_frame
		max_off = maxf(max_off, absf(p.global_position.z))
	assert_gt(p.global_position.x, 3.0, "passou para o outro lado do inimigo")
	assert_lt(max_off, 0.05, "passou reto (sem ser empurrada)")
	assert_lt(gdist(e.global_position, e0), 0.05, "o inimigo nao foi empurrado")
	await step(frames_for(_p("e_seconds")) - 70 + 10)
	assert_false(bool(p.call(&"passes_through_units")), "acaba em e_seconds (2 s)")
	p.call(&"stop")
	await step(1)
	assert_lte(float(p.call(&"current_move_speed")), base * 1.2, "depois de 2 s, sem o bonus do E")


# --- R Tornado -----------------------------------------------------------------------------------

func test_r_tornado_avanca_e_arremessa_quem_esta_no_caminho() -> void:
	var m: Node = await armored(ID, {"enemies": [[4, 0, 0.3], [9, 0, -0.3], [6, 0, 5]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var on_a: Node3D = enemy(m, 0)
	var on_b: Node3D = enemy(m, 1)
	var off: Node3D = enemy(m, 2)
	var a0: Vector3 = on_a.global_position
	var b0: Vector3 = on_b.global_position
	var f0: Vector3 = off.global_position
	var clock: Array[int] = []
	var ga: Array[float] = frames_of_damage(on_a, clock)
	var gb: Array[float] = frames_of_damage(on_b, clock)
	var gf: Array[float] = frames_of_damage(off, clock)
	var o: Vector3 = p.global_position
	p.call(&"cast_r", o + Vector3(20.0, 0.0, 0.0))
	await step(60)
	var fx: Array[Node3D] = kit_vfx_visible(m, "tornado")
	assert_false(fx.is_empty(), "o Tornado aparece")
	if not fx.is_empty():
		assert_gt(fx[0].global_position.x - o.x, _p("r_speed") * 0.6, "o Tornado avanca na direcao do cursor (r_speed)")
		assert_lt(absf(fx[0].global_position.z - o.z), 0.5, "em linha reta")
	await step(frames_for(_p("r_seconds")) - 60 + 30)
	for pair: Array in [[on_a, a0, ga, "1o"], [on_b, b0, gb, "2o"]]:
		var e: Node3D = pair[0]
		assert_gte(gdist(e.global_position, pair[1]), _p("r_knock_distance") * 0.5, "Tornado arremessa o %s inimigo do caminho" % pair[3])
		var got: Array[float] = pair[2]
		assert_eq(got.size(), 1, "Tornado acerta o %s inimigo uma vez so" % pair[3])
		if got.size() >= 1:
			assert_almost_eq(got[0], atk(p) * _p("r_damage_mult"), 0.05, "dano = attack_damage x r_damage_mult")
	assert_lt(gdist(off.global_position, f0), 0.05, "fora do caminho: nao se mexe")
	assert_eq(gf.size(), 0, "fora do caminho: sem dano")
	assert_true(kit_vfx_visible(m, "tornado").is_empty(), "o Tornado some depois de r_seconds (4 s)")


# --- passiva Corrente de Ar ----------------------------------------------------------------------

func test_passiva_corrente_de_ar_acumula_andando_e_zera_ao_atacar() -> void:
	var m: Node = await armored(ID, {"enemies": [[-3, 0, 6]]})
	var p: Node3D = hero(m)
	if p == null or not need_method(p, "get_passive_stacks"):
		return
	p.call(&"grant_invulnerability", 120.0)
	var base: float = float(p.call(&"current_move_speed"))
	assert_eq(int(p.call(&"get_passive_stacks")), 0, "comeca sem pilhas")
	var period: float = _p("passive_stack_seconds")
	var max_stacks: int = int(_p("passive_max_stacks"))
	var walk: Array[Vector3] = [Vector3(5.0, 0.0, 0.0), Vector3(-5.0, 0.0, 0.0)]
	var frames: int = 0
	var target: int = 0
	p.call(&"command_move", walk[0])
	var two: int = frames_for(period * 2.0 + 0.2)
	while frames < two:
		await get_tree().physics_frame
		frames += 1
		if frames % 60 == 0:
			target = 1 - target
			p.call(&"command_move", walk[target])
	var s2: int = int(p.call(&"get_passive_stacks"))
	assert_between(s2, 1, 3, "andando ~2 periodos: ~2 pilhas (%d)" % s2)
	assert_almost_eq(float(p.call(&"current_move_speed")), base * (1.0 + _p("passive_speed_per_stack") * s2), 0.02,
		"cada pilha soma passive_speed_per_stack")
	var full: int = frames_for(period * float(max_stacks + 2))
	while frames < full:
		await get_tree().physics_frame
		frames += 1
		if frames % 60 == 0:
			target = 1 - target
			p.call(&"command_move", walk[target])
	assert_eq(int(p.call(&"get_passive_stacks")), max_stacks, "para em passive_max_stacks")
	var e: Node3D = enemy(m, 0)
	var got: Array[float] = record(e)
	p.call(&"command_attack", e)
	var ok: bool = await until(func() -> bool: return got.size() >= 1, 400)
	assert_true(ok, "atacou")
	assert_eq(int(p.call(&"get_passive_stacks")), 0, "atacar zera as pilhas")


func test_passiva_parada_perde_as_pilhas() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null or not need_method(p, "get_passive_stacks"):
		return
	p.call(&"command_move", Vector3(5.0, 0.0, 0.0))
	await step(frames_for(_p("passive_stack_seconds") * 1.2))
	assert_gte(int(p.call(&"get_passive_stacks")), 1, "andou: tem pilha")
	p.call(&"stop")
	await step(frames_for(_p("passive_idle_reset_seconds")) + 10)
	assert_eq(int(p.call(&"get_passive_stacks")), 0, "parada por passive_idle_reset_seconds: perde as pilhas")
