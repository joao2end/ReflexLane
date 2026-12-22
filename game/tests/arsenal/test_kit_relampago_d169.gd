extends "res://tests/_support/kits_d169.gd"
## D-169: kit da Armadura do Relampago (dano rapido em varios alvos), substitui o da D-116.
##   Q Salto Relampago: teleporte curto ate o cursor deixando um rastro que causa dano.
##   W Corrente: raio no inimigo mais perto do cursor que salta entre ate 4 inimigos.
##   E Sobrecarga: os proximos 3 ataques atordoam por 0,5 s.
##   R Tempestade: 6 s de raios caindo em inimigos visiveis a cada 0,5 s.
##   Passiva Carga: a cada 3 acertos (em qualquer alvo), uma descarga em area em volta do alvo.
## Numeros em armors[armadura_relampago].params. Contrato: tests/CONTRATO_kits_d169.md, "Relampago".

const ID: String = "armadura_relampago"


func _p(key: String) -> float:
	return aparam(ID, key)


func test_dados_do_kit_do_relampago() -> void:
	check_params(ID)


func test_recargas_do_relampago_vem_dos_dados() -> void:
	await check_cooldowns(ID)


func test_lancamentos_e_log_do_relampago() -> void:
	await check_casts_log(ID)


func test_hud_do_relampago() -> void:
	await check_hud_names(ID)


# --- Q Salto Relampago -----------------------------------------------------------------------------

func test_q_salto_teleporta_e_deixa_rastro_que_causa_dano() -> void:
	var m: Node = await armored(ID, {"enemies": [[2.5, 0, 0.4], [2.5, 0, 4]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var on: Node3D = enemy(m, 0)
	var off: Node3D = enemy(m, 1)
	var clock: Array[int] = []
	var gon: Array[float] = frames_of_damage(on, clock)
	var goff: Array[float] = frames_of_damage(off, clock)
	var a: Vector3 = p.global_position
	p.call(&"cast_q", a + Vector3(10.0, 0.0, 0.0))
	await step(2)
	assert_almost_eq(gdist(p.global_position, a), _p("q_distance"), 0.15, "teleporte de q_distance na direcao do cursor (na hora)")
	assert_gt(p.global_position.x, a.x, "para o lado do cursor")
	assert_false(kit_vfx_visible(m, "salto_relampago").is_empty(), "o rastro do Salto aparece")
	await step(frames_for(_p("q_trail_seconds")))
	assert_gte(gon.size(), 1, "quem esta no rastro leva dano")
	if gon.size() >= 1:
		assert_almost_eq(gon[0], atk(p) * _p("q_trail_damage_mult"), 0.05, "dano do rastro = attack_damage x q_trail_damage_mult")
	assert_lte(gon.size(), int(ceil(_p("q_trail_seconds") / _p("q_trail_tick"))) + 1, "um dano por q_trail_tick")
	assert_eq(goff.size(), 0, "fora do rastro: sem dano")
	var n: int = gon.size()
	await step(60)
	assert_eq(gon.size(), n, "o rastro acaba em q_trail_seconds")
	assert_true(kit_vfx_visible(m, "salto_relampago").is_empty(), "o rastro some")


func test_q_salto_curto_para_no_cursor() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var a: Vector3 = p.global_position
	p.call(&"cast_q", a + Vector3(0.0, 0.0, 2.0))
	await step(2)
	assert_almost_eq(gdist(p.global_position, a), 2.0, 0.15, "cursor mais perto que q_distance: para no cursor")


# --- W Corrente ------------------------------------------------------------------------------------

func test_w_corrente_salta_entre_ate_4_inimigos() -> void:
	var m: Node = await armored(ID, {"enemies": [[3, 0, 0], [6, 0, 0], [9, 0, 0], [12, 0, 0], [3, 0, -3]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var clock: Array[int] = []
	var got: Array = []
	for i: int in 5:
		got.append(frames_of_damage(enemy(m, i), clock))
	p.call(&"cast_w", Vector3(3.0, 0.0, 0.0))
	await step(30)
	var hit: int = 0
	for i: int in 5:
		var g: Array[float] = got[i]
		assert_lte(g.size(), 1, "inimigo %d: no maximo um raio da Corrente" % i)
		if g.size() == 1:
			hit += 1
			assert_almost_eq(g[0], atk(p) * _p("w_damage_mult"), 0.05, "dano do raio = attack_damage x w_damage_mult")
	assert_eq(hit, int(_p("w_chain_count")), "a Corrente acerta exatamente w_chain_count (4) inimigos")
	assert_eq((got[0] as Array).size(), 1, "comeca no inimigo mais perto do cursor")
	assert_false(kit_vfx(m, "corrente").is_empty(), "efeito do raio da Corrente existe")


func test_w_corrente_respeita_o_raio_do_salto() -> void:
	var m: Node = await armored(ID, {"enemies": [[3, 0, 0], [3, 0, 8]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var clock: Array[int] = []
	var g0: Array[float] = frames_of_damage(enemy(m, 0), clock)
	var g1: Array[float] = frames_of_damage(enemy(m, 1), clock)
	p.call(&"cast_w", Vector3(3.0, 0.0, 0.0))
	await step(30)
	assert_eq(g0.size(), 1, "o primeiro alvo leva o raio")
	assert_eq(g1.size(), 0, "8 m > w_chain_radius: o raio nao salta")


# --- E Sobrecarga ----------------------------------------------------------------------------------

func test_e_sobrecarga_3_ataques_atordoam_0_5_s() -> void:
	var m: Node = await armored(ID, {"enemies": [[3, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null or not need_method(p, "get_e_charges"):
		return
	p.call(&"grant_invulnerability", 60.0)
	var e: Node3D = enemy(m, 0)
	var got: Array[float] = record(e)
	assert_eq(int(p.call(&"get_e_charges")), 0, "sem E: sem cargas")
	p.call(&"cast_e")
	await step(1)
	assert_eq(int(p.call(&"get_e_charges")), int(_p("e_charges")), "E: 3 ataques carregados")
	assert_false(kit_vfx(m, "sobrecarga").is_empty(), "efeito da Sobrecarga existe")
	p.call(&"command_attack", e)
	var ok: bool = await until(func() -> bool: return got.size() >= 1, 300)
	assert_true(ok, "1o acerto")
	await step(1)
	assert_true(bool(e.call(&"is_stunned")), "o 1o ataque carregado atordoa")
	assert_eq(int(p.call(&"get_e_charges")), int(_p("e_charges")) - 1, "gastou uma carga")
	ok = await until(func() -> bool: return got.size() >= 5, 900)
	assert_true(ok, "5 acertos")
	assert_eq(Log.find("combat", "overload_stun").size(), int(_p("e_charges")),
		"so os 3 ataques carregados atordoam (log combat/overload_stun)")
	for ev: Dictionary in Log.find("combat", "overload_stun"):
		var d: Dictionary = ev.get("data", {}) as Dictionary
		assert_almost_eq(float(d.get("seconds", -1.0)), _p("e_stun_seconds"), EPS, "atordoa por e_stun_seconds (0,5 s)")
	assert_eq(int(p.call(&"get_e_charges")), 0, "cargas gastas")


func test_e_sobrecarga_expira_sem_atacar() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null or not need_method(p, "get_e_charges"):
		return
	p.call(&"cast_e")
	await step(frames_for(_p("e_expire_seconds")) + 10)
	assert_eq(int(p.call(&"get_e_charges")), 0, "as cargas somem em e_expire_seconds sem atacar")


# --- R Tempestade ----------------------------------------------------------------------------------

func test_r_tempestade_raios_em_inimigos_visiveis_a_cada_0_5_s_por_6_s() -> void:
	var m: Node = await armored(ID, {"enemies": [[4, 0, 0], [-3, 0, 4], [40, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var clock: Array[int] = []
	var g0: Array[float] = frames_of_damage(enemy(m, 0), clock)
	var g1: Array[float] = frames_of_damage(enemy(m, 1), clock)
	var gfar: Array[float] = frames_of_damage(enemy(m, 2), clock)
	p.call(&"cast_r")
	await step(frames_for(_p("r_seconds")) + 15)
	var bolts: int = Log.find("combat", "storm_bolt").size()
	var expect: int = int(round(_p("r_seconds") / _p("r_interval")))
	assert_between(bolts, expect - 1, expect + 1, "um raio a cada r_interval por r_seconds (%d raios, log combat/storm_bolt)" % bolts)
	assert_gte(g0.size(), 1, "inimigo visivel perto: atingido")
	assert_gte(g1.size(), 1, "outro inimigo visivel: tambem atingido")
	assert_eq(g0.size() + g1.size(), bolts, "cada raio acerta um inimigo visivel")
	if g0.size() >= 1:
		assert_almost_eq(g0[0], atk(p) * _p("r_bolt_damage_mult"), 0.05, "dano do raio = attack_damage x r_bolt_damage_mult")
	assert_eq(gfar.size(), 0, "inimigo a 40 m (na nevoa, fora da visao) nao e atingido")
	var n: int = g0.size() + g1.size()
	await step(60)
	assert_eq(g0.size() + g1.size(), n, "a Tempestade acaba em r_seconds")
	if clock.size() >= 2:
		var gap: int = clock[1] - clock[0]
		assert_almost_eq(float(gap) / 60.0, _p("r_interval"), 0.05, "intervalo entre raios = r_interval")


func test_r_tempestade_sem_inimigo_visivel_nao_gasta_raio_em_ninguem() -> void:
	var m: Node = await armored(ID, {"enemies": [[40, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var clock: Array[int] = []
	var g: Array[float] = frames_of_damage(enemy(m, 0), clock)
	p.call(&"cast_r")
	await step(90)
	assert_eq(g.size(), 0, "so inimigos visiveis")
	assert_false(kit_vfx(m, "tempestade").is_empty(), "efeito da Tempestade existe")


# --- passiva Carga ----------------------------------------------------------------------------------

func test_passiva_carga_a_cada_3_acertos_em_qualquer_alvo() -> void:
	var m: Node = await armored(ID, {"enemies": [[3, 0, 0], [3, 0, 1.5], [3, 0, 6]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var a: Node3D = enemy(m, 0)
	var b: Node3D = enemy(m, 1)
	var far: Node3D = enemy(m, 2)
	var ga: Array[float] = record(a)
	var gb: Array[float] = record(b)
	var gf: Array[float] = record(far)
	p.call(&"command_attack", a)
	var ok: bool = await until(func() -> bool: return ga.size() >= 2, 600)
	assert_true(ok, "2 acertos em A")
	assert_eq(gb.size(), 0, "2 acertos: ainda sem descarga")
	p.call(&"command_attack", b)
	ok = await until(func() -> bool: return gb.size() >= 1, 600)
	assert_true(ok, "3o acerto (em B)")
	await step(2)
	assert_eq(ga.size(), 3, "D-169: a contagem vale para qualquer alvo; o 3o acerto (em B) descarrega e pega A a 1,5 m")
	if ga.size() >= 3:
		assert_almost_eq(ga[2], atk(p) * _p("passive_damage_mult"), 0.05, "descarga = attack_damage x passive_damage_mult")
	assert_eq(gf.size(), 0, "a 6 m: fora da descarga")
	assert_eq(Log.find("combat", "charge_discharge").size(), 1, "log combat/charge_discharge")
