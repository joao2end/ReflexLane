extends "res://tests/_support/contract_test.gd"
## D-006/D-024: inimigos sobem a cada fase (fase n = n inimigos, 1..5); vencer a fase 5 vence.
## D-023: acerto tomado REINICIA a fase (nao encerra a partida).
## D-025: qualquer dano inimigo conta (ataque basico, projetil, habilidade).
## D-008: no maximo 5 minutos.
## Logica pura do modo (sem cena): KitingRun.new(elo: String)
## state: "running" | "won" | "time_up"
## on_player_hit(kind: String = "auto"), kind em "auto" | "projectile" | "ability"

const RUN: String = "res://src/modes/kiting/kiting_run.gd"


func _script() -> GDScript:
	return need_script(RUN)


func _run(elo: String = "bronze") -> Object:
	var s: GDScript = _script()
	if s == null:
		return null
	var r: Object = s.new(elo)
	for m: String in ["on_player_hit", "on_phase_cleared", "enemy_count", "tick"]:
		if not need_method(r, m):
			return null
	return r


func _state(r: Object) -> String:
	return str(r.get("state")) if need_prop(r, "state") else ""


func test_inimigos_por_fase_comecam_em_1_e_param_em_5() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	assert_eq(int(s.call(&"enemies_for_phase", 1)), Rules.KITING_MIN_ENEMIES)
	var prev: int = 0
	for phase: int in range(1, 9):
		var n: int = int(s.call(&"enemies_for_phase", phase))
		assert_lte(n, Rules.KITING_MAX_ENEMIES, "fase %d passou de 5 inimigos" % phase)
		if prev < Rules.KITING_MAX_ENEMIES:
			assert_gt(n, prev, "fase %d nao aumentou os inimigos" % phase)
		prev = n
	assert_eq(prev, Rules.KITING_MAX_ENEMIES, "deveria chegar a 5 inimigos")


func test_partida_nova_comeca_na_fase_1() -> void:
	var r: Object = _run()
	if r == null:
		return
	assert_eq(int(num(r, "phase")), 1)
	assert_eq(int(num(r, "hits_taken")), 0)
	assert_eq(_state(r), "running")
	assert_eq(int(r.call(&"enemy_count")), 1)


func test_d023_tomar_acerto_reinicia_a_fase() -> void:
	var r: Object = _run()
	if r == null:
		return
	r.call(&"on_phase_cleared")
	r.call(&"on_player_hit")
	assert_eq(_state(r), "running", "D-023: acerto nao encerra a partida")
	assert_eq(int(num(r, "phase")), 2, "D-023: a fase atual recomeca, nao volta para a 1")
	assert_eq(int(num(r, "hits_taken")), 1)
	assert_eq(int(num(r, "phase_restarts")), 1)
	assert_eq(int(r.call(&"enemy_count")), 2)


func test_d023_sinal_phase_restarted() -> void:
	var r: Object = _run()
	if r == null:
		return
	if not r.has_signal(&"phase_restarted"):
		fail_test("contrato: KitingRun precisa do sinal phase_restarted(phase)")
		return
	watch_signals(r)
	r.call(&"on_player_hit")
	assert_signal_emitted_with_parameters(r, "phase_restarted", [1])


func test_d025_projetil_e_habilidade_tambem_contam() -> void:
	for kind: String in ["auto", "projectile", "ability"]:
		var r: Object = _run()
		if r == null:
			return
		r.call(&"on_player_hit", kind)
		assert_eq(int(num(r, "hits_taken")), 1, "acerto do tipo %s deveria contar" % kind)
		assert_eq(int(num(r, "phase_restarts")), 1, "acerto do tipo %s deveria reiniciar a fase" % kind)


func test_limpar_fase_sem_acerto_avanca() -> void:
	var r: Object = _run()
	if r == null:
		return
	r.call(&"on_phase_cleared")
	assert_eq(int(num(r, "phase")), 2)
	assert_eq(_state(r), "running")
	assert_eq(int(r.call(&"enemy_count")), 2)


func test_limpar_a_fase_de_5_inimigos_vence() -> void:
	var r: Object = _run()
	if r == null:
		return
	var guard: int = 0
	while _state(r) == "running" and guard < 20:
		r.call(&"on_phase_cleared")
		guard += 1
	assert_eq(_state(r), "won")
	assert_eq(guard, Rules.KITING_MAX_ENEMIES, "deveria vencer depois da fase com 5 inimigos")


func test_d023_da_para_vencer_depois_de_tomar_acertos() -> void:
	var r: Object = _run()
	if r == null:
		return
	for i: int in Rules.KITING_MAX_ENEMIES:
		r.call(&"on_player_hit")
		r.call(&"on_phase_cleared")
	assert_eq(_state(r), "won")
	assert_eq(int(num(r, "hits_taken")), Rules.KITING_MAX_ENEMIES)


func test_acaba_por_tempo_em_5_minutos() -> void:
	var r: Object = _run()
	if r == null:
		return
	r.call(&"tick", Rules.MAX_MATCH_SECONDS - 1.0)
	assert_eq(_state(r), "running")
	r.call(&"tick", 2.0)
	assert_eq(_state(r), "time_up")


func test_vitoria_nao_vira_time_up() -> void:
	var r: Object = _run()
	if r == null:
		return
	for i: int in Rules.KITING_MAX_ENEMIES:
		r.call(&"on_phase_cleared")
	r.call(&"tick", Rules.MAX_MATCH_SECONDS + 1.0)
	assert_eq(_state(r), "won")


func test_sinal_ended_dispara_uma_vez() -> void:
	var r: Object = _run()
	if r == null:
		return
	if not r.has_signal(&"ended"):
		fail_test("contrato: KitingRun precisa do sinal ended(state)")
		return
	watch_signals(r)
	r.call(&"on_player_hit")
	r.call(&"on_player_hit")
	assert_signal_emit_count(r, "ended", 0, "D-023: acerto nao encerra a partida")
	r.call(&"tick", Rules.MAX_MATCH_SECONDS + 1.0)
	r.call(&"tick", 1.0)
	assert_signal_emit_count(r, "ended", 1)
	assert_signal_emitted_with_parameters(r, "ended", ["time_up"])
