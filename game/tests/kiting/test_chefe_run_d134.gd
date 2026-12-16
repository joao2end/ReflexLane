extends "res://tests/_support/contract_test.gd"
## D-134 (regras puras, KitingRun): a fase so termina quando o chefe cai.
##  on_regulars_cleared(): limpos os comuns, entra a etapa do chefe (sinal boss_called(fase));
##  on_boss_defeated(): o chefe caiu, a fase termina (mesmo caminho de on_phase_cleared);
##  acerto na etapa do chefe reinicia a fase e sai da etapa (D-023/D-037);
##  Survivor nao tem etapa de chefe por fase (o chefe dele e por tempo, no modo).
## on_phase_cleared() continua existindo (termina a fase direto; testes travados de KitingRun).
## Contrato: tests/CONTRATO_chefe_d134.md.

const METHODS: PackedStringArray = ["on_regulars_cleared", "on_boss_defeated", "is_boss_stage", "boss_type_for_phase"]


func _run(sub: String = "misto", phase: int = 1) -> KitingRun:
	var r: KitingRun = KitingRun.new("ouro", phase, 300.0, sub)
	for m: String in METHODS:
		if not need_method(r, m):
			return null
	if not r.has_signal(&"boss_called"):
		fail_test("contrato: KitingRun precisa do sinal boss_called(phase)")
		return null
	return r


func test_limpar_os_comuns_entra_na_etapa_do_chefe() -> void:
	var r: KitingRun = _run()
	if r == null:
		return
	var called: Array[int] = []
	r.connect(&"boss_called", func(p: int) -> void: called.append(p))
	assert_false(bool(r.call(&"is_boss_stage")), "comeca sem chefe")
	r.call(&"on_regulars_cleared")
	assert_true(bool(r.call(&"is_boss_stage")), "etapa do chefe")
	assert_eq(r.phase, 1, "a fase nao termina so com os comuns")
	assert_eq(r.state, KitingRun.STATE_RUNNING)
	assert_eq(called.size(), 1, "boss_called uma vez")
	if called.size() == 1:
		assert_eq(called[0], 1, "boss_called(1)")
	r.call(&"on_regulars_cleared")
	assert_eq(called.size(), 1, "ja na etapa do chefe: nada de novo")


func test_chefe_derrotado_termina_a_fase() -> void:
	var r: KitingRun = _run()
	if r == null:
		return
	r.call(&"on_regulars_cleared")
	r.call(&"on_boss_defeated")
	assert_false(bool(r.call(&"is_boss_stage")))
	assert_eq(r.phase, 2, "o chefe caiu: proxima fase")


func test_chefe_derrotado_fora_da_etapa_nao_faz_nada() -> void:
	var r: KitingRun = _run()
	if r == null:
		return
	r.call(&"on_boss_defeated")
	assert_eq(r.phase, 1, "sem etapa do chefe, on_boss_defeated nao termina a fase")


func test_ultima_fase_vence_so_com_o_chefe() -> void:
	var r: KitingRun = _run("range", 5)
	if r == null:
		return
	var ended: Array[String] = []
	r.ended.connect(func(s: String) -> void: ended.append(s))
	r.call(&"on_regulars_cleared")
	assert_eq(r.state, KitingRun.STATE_RUNNING, "fase 5 com o chefe vivo: continua")
	r.call(&"on_boss_defeated")
	assert_eq(r.state, KitingRun.STATE_WON)
	assert_eq(ended.size(), 1, "ended uma vez")


func test_acerto_na_etapa_do_chefe_reinicia_a_fase_e_sai_da_etapa() -> void:
	var r: KitingRun = _run("melee", 3)
	if r == null:
		return
	var restarted: Array[int] = []
	r.phase_restarted.connect(func(p: int) -> void: restarted.append(p))
	r.call(&"on_regulars_cleared")
	r.on_player_hit(KitingRun.HIT_AUTO)
	assert_eq(restarted.size(), 1, "D-023: o acerto do chefe reinicia a fase")
	assert_false(bool(r.call(&"is_boss_stage")), "a fase inteira recomeca: sem chefe")
	assert_eq(r.phase, 3)
	assert_eq(r.phase_restarts, 1)
	r.call(&"on_boss_defeated")
	assert_eq(r.phase, 3, "depois do reinicio, precisa limpar os comuns de novo")


func test_survivor_nao_tem_etapa_de_chefe_por_fase() -> void:
	var r: KitingRun = _run("survivor")
	if r == null:
		return
	var called: Array[int] = []
	r.connect(&"boss_called", func(p: int) -> void: called.append(p))
	r.call(&"on_regulars_cleared")
	assert_false(bool(r.call(&"is_boss_stage")))
	assert_eq(called.size(), 0)


func test_partida_encerrada_nao_chama_chefe() -> void:
	var r: KitingRun = _run()
	if r == null:
		return
	r.tick(1.0e6)
	assert_eq(r.state, KitingRun.STATE_TIME_UP)
	r.call(&"on_regulars_cleared")
	assert_false(bool(r.call(&"is_boss_stage")), "tempo esgotado: sem chefe")


func test_on_phase_cleared_continua_terminando_a_fase_direto() -> void:
	# Guarda dos testes travados de KitingRun (tests/kiting/test_kiting_run.gd).
	var r: KitingRun = _run()
	if r == null:
		return
	r.on_phase_cleared()
	assert_eq(r.phase, 2)
