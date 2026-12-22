extends "res://tests/_support/kits_d169.gd"
## D-169: kit da Armadura de Pedra (resistencia e bloqueio), substitui o da D-116.
##   Q Muralha: parede de pedra de 4 m por 3 s no cursor (perpendicular a direcao dela ate o cursor)
##     que bloqueia o movimento dos inimigos e os projeteis deles.
##   W Pele de Pedra: -50% de dano recebido por 3 s, -20% de velocidade.
##   E Tremor: atordoa por 1 s quem estiver a ate 3 m.
##   R Avalanche: area grande no cursor; depois de 1 s de aviso, dano alto e lentidao.
##   Passiva Firmeza: nao e empurrada e leva menos dano parada.
## Numeros em armors[armadura_pedra].params. Contrato: tests/CONTRATO_kits_d169.md, "Pedra".

const ID: String = "armadura_pedra"


func _p(key: String) -> float:
	return aparam(ID, key)


func test_dados_do_kit_da_pedra() -> void:
	check_params(ID)


func test_recargas_da_pedra_vem_dos_dados() -> void:
	await check_cooldowns(ID)


func test_lancamentos_e_log_da_pedra() -> void:
	await check_casts_log(ID)


func test_hud_da_pedra() -> void:
	await check_hud_names(ID)


# --- Q Muralha ------------------------------------------------------------------------------------

func test_q_muralha_bloqueia_projeteis_por_3_s() -> void:
	var m: Node = await survivor(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var o: Vector3 = p.global_position
	p.call(&"cast_q", o + Vector3(3.0, 0.0, 0.0))
	await step(2)
	var fx: Array[Node3D] = kit_vfx_visible(m, "muralha")
	assert_false(fx.is_empty(), "a Muralha aparece")
	if not fx.is_empty():
		assert_almost_eq(gdist(fx[0].global_position, o + Vector3(3.0, 0.0, 0.0)), 0.0, 0.3, "centrada no cursor")
	assert_lt(gdist(p.global_position, o), 0.05, "D-169: o Q da Pedra nao desloca a heroina (a parede e o desvio)")
	await shoot(m, o + Vector3(7.0, 0.0, 0.0), o)
	assert_eq(int(p.call(&"get_hits_taken")), 0, "o tiro de fogo para na Muralha")
	assert_gte(Log.find("combat", "wall_block").size(), 1, "log combat/wall_block")
	await shoot(m, o + Vector3(7.0, 0.0, 1.5), o + Vector3(0.0, 0.0, 0.3))
	assert_eq(int(p.call(&"get_hits_taken")), 0, "perto da ponta (|z| 1,5 < 2 m) tambem para")
	await step(frames_for(_p("q_seconds")))
	assert_true(kit_vfx_visible(m, "muralha").is_empty(), "a Muralha some em q_seconds (3 s)")
	await shoot(m, o + Vector3(7.0, 0.0, 0.0), o)
	assert_eq(int(p.call(&"get_hits_taken")), 1, "sem a Muralha o tiro acerta")


func test_q_muralha_bloqueia_o_movimento_dos_inimigos() -> void:
	var m: Node = await armored(ID, {"enemies": [[7, 0, 0]], "enemies_passive": false})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var o: Vector3 = p.global_position
	var wall_x: float = o.x + 3.0
	p.call(&"cast_q", o + Vector3(3.0, 0.0, 0.0))
	var e: Node3D = enemy(m, 0)
	var e0: Vector3 = e.global_position
	var half_len: float = _p("q_length") * 0.5
	var half_th: float = _p("q_thickness") * 0.5
	var inside: int = 0
	var crossed: int = 0
	var prev: Vector3 = e.global_position
	for i: int in frames_for(_p("q_seconds") - 0.2):
		await get_tree().physics_frame
		var q: Vector3 = e.global_position
		if absf(q.z - o.z) < half_len - 0.1 and absf(q.x - wall_x) < half_th:
			inside += 1
		if (prev.x - wall_x) * (q.x - wall_x) < 0.0 and absf((prev.z + q.z) * 0.5 - o.z) < half_len - 0.1:
			crossed += 1
		prev = q
	assert_gt(gdist(e.global_position, e0), 1.0, "o inimigo tentou andar ate ela (senao o teste nao prova nada)")
	assert_eq(inside, 0, "nenhum quadro com o inimigo dentro da Muralha")
	assert_eq(crossed, 0, "o inimigo nao atravessa a Muralha (pode contornar pelas pontas)")


# --- W Pele de Pedra ------------------------------------------------------------------------------

func test_w_pele_de_pedra_metade_do_dano_e_menos_velocidade_por_3_s() -> void:
	var m: Node = await survivor(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var base: float = float(p.call(&"current_move_speed"))
	# Andando (sem a Firmeza da passiva, que so vale parada).
	p.call(&"command_move", Vector3(6.0, 0.0, 0.0))
	await step(5)
	var hp0: float = num(p, "hp")
	p.call(&"take_hit", 100.0, "teste", "auto")
	assert_almost_eq(hp0 - num(p, "hp"), 100.0, 0.01, "sem W, andando: dano inteiro")
	p.call(&"cast_w")
	await step(1)
	assert_almost_eq(float(p.call(&"current_move_speed")), base * _p("w_speed_mult"), 0.02, "W: -20% de velocidade")
	var hp1: float = num(p, "hp")
	p.call(&"take_hit", 100.0, "teste", "auto")
	assert_almost_eq(hp1 - num(p, "hp"), 100.0 * _p("w_damage_taken_mult"), 0.01, "W: leva 50 de 100")
	p.call(&"command_move", Vector3(-6.0, 0.0, 0.0))
	await step(frames_for(_p("w_seconds")) + 3)
	var hp2: float = num(p, "hp")
	p.call(&"take_hit", 50.0, "teste", "auto")
	assert_almost_eq(hp2 - num(p, "hp"), 50.0, 0.01, "depois de 3 s, dano inteiro")
	assert_almost_eq(float(p.call(&"current_move_speed")), base, 0.02, "depois de 3 s, velocidade normal")


# --- E Tremor --------------------------------------------------------------------------------------

func test_e_tremor_atordoa_quem_esta_a_ate_3_m_por_1_s() -> void:
	var m: Node = await armored(ID, {"enemies": [[2, 0, 0], [0, 0, 2.7], [4, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var a: Node3D = enemy(m, 0)
	var b: Node3D = enemy(m, 1)
	var far: Node3D = enemy(m, 2)
	p.call(&"cast_e")
	await step(2)
	assert_true(bool(a.call(&"is_stunned")), "a 2 m: atordoado")
	assert_true(bool(b.call(&"is_stunned")), "a 2,7 m: atordoado")
	assert_false(bool(far.call(&"is_stunned")), "a 4 m: fora do Tremor")
	assert_false(kit_vfx(m, "tremor").is_empty(), "efeito do Tremor existe")
	await step(frames_for(_p("e_stun_seconds")) - 2 - 6)
	assert_true(bool(a.call(&"is_stunned")), "ainda atordoado perto de 1 s")
	await step(14)
	assert_false(bool(a.call(&"is_stunned")), "o atordoamento dura e_stun_seconds (1 s)")


# --- R Avalanche ---------------------------------------------------------------------------------

func test_r_avalanche_avisa_1_s_e_depois_causa_dano_alto_e_lentidao() -> void:
	var m: Node = await armored(ID, {"enemies": [[6, 0, 0], [6, 0, 2.5], [6, 0, 6]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var c: Vector3 = Vector3(6.0, 0.0, 0.0)
	var mid: Node3D = enemy(m, 0)
	var edge: Node3D = enemy(m, 1)
	var out: Node3D = enemy(m, 2)
	if not need_method(mid, "is_slowed"):
		return
	var clock: Array[int] = []
	var gm: Array[float] = frames_of_damage(mid, clock)
	var ge: Array[float] = frames_of_damage(edge, clock)
	var go: Array[float] = frames_of_damage(out, clock)
	p.call(&"cast_r", c)
	await step(frames_for(_p("r_delay") * 0.7))
	assert_eq(gm.size() + ge.size(), 0, "durante o aviso (r_delay) ainda sem dano")
	assert_false(kit_vfx_visible(m, "avalanche").is_empty(), "o aviso da Avalanche fica visivel no chao")
	await step(frames_for(_p("r_delay") * 0.3) + 20)
	assert_eq(gm.size(), 1, "depois do aviso, o centro leva o golpe uma vez")
	assert_eq(ge.size(), 1, "a borda (2,5 m < r_radius) tambem")
	if gm.size() >= 1:
		assert_almost_eq(gm[0], atk(p) * _p("r_damage_mult"), 0.05, "dano alto: attack_damage x r_damage_mult")
	assert_true(bool(mid.call(&"is_slowed")), "Avalanche deixa lento")
	assert_almost_eq(float(mid.call(&"get_slow_factor")), _p("r_slow_factor"), EPS, "fator da lentidao = r_slow_factor")
	assert_eq(go.size(), 0, "fora do raio: sem dano")
	assert_false(bool(out.call(&"is_slowed")), "fora do raio: sem lentidao")
	await step(frames_for(_p("r_slow_seconds")) + 10)
	assert_false(bool(mid.call(&"is_slowed")), "a lentidao dura r_slow_seconds")
	assert_eq(gm.size(), 1, "um golpe so por Avalanche")


# --- passiva Firmeza -------------------------------------------------------------------------------

func test_passiva_firmeza_menos_dano_parada() -> void:
	var m: Node = await survivor(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"stop")
	await step(frames_for(_p("passive_still_seconds")) + 10)
	var hp0: float = num(p, "hp")
	p.call(&"take_hit", 100.0, "teste", "auto")
	assert_almost_eq(hp0 - num(p, "hp"), 100.0 * _p("passive_still_damage_mult"), 0.01, "parada: leva menos dano")
	p.call(&"command_move", Vector3(6.0, 0.0, 0.0))
	await step(5)
	var hp1: float = num(p, "hp")
	p.call(&"take_hit", 100.0, "teste", "auto")
	assert_almost_eq(hp1 - num(p, "hp"), 100.0, 0.01, "andando: dano inteiro")


func test_passiva_firmeza_soma_com_a_pele_de_pedra() -> void:
	var m: Node = await survivor(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"cast_w")
	await step(frames_for(_p("passive_still_seconds")) + 10)
	var hp0: float = num(p, "hp")
	p.call(&"take_hit", 100.0, "teste", "auto")
	assert_almost_eq(hp0 - num(p, "hp"), 100.0 * _p("w_damage_taken_mult") * _p("passive_still_damage_mult"), 0.01,
		"W e passiva se multiplicam (parada com W)")


func test_passiva_firmeza_nao_e_empurrada() -> void:
	# Controle: com o Traje, um corpo em cima dela (0,3 m, nasce sobreposto) a empurra (D-059, ela e a
	# mais leve). As duas comecam na origem (player_pos).
	var mt: Node = await armored(TRAJE, {"enemies": [[0.3, 0, 0]]})
	var pt: Node3D = hero(mt)
	if pt == null:
		return
	await step(2)
	assert_gt(gdist(pt.global_position, Vector3.ZERO), 0.02, "controle: o Traje e empurrada pela separacao (senao o teste nao prova nada)")
	mt.queue_free()
	await step(2)
	var m: Node = await armored(ID, {"enemies": [[0.3, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var e: Node3D = enemy(m, 0)
	await step(2)
	assert_lt(gdist(p.global_position, Vector3.ZERO), 0.02, "Firmeza: nao e empurrada (continua na origem)")
	assert_gt(gdist(e.global_position, Vector3(0.3, 0.0, 0.0)), 0.05, "quem sai e o inimigo")
