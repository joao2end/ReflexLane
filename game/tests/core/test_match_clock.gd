extends "res://tests/_support/contract_test.gd"
## D-008: a partida dura no maximo 5 minutos.

const CLOCK: String = "res://src/core/match_clock.gd"


func _clock() -> Object:
	var s: GDScript = need_script(CLOCK)
	if s == null:
		return null
	return s.new()


func test_relogio_novo_comeca_zerado() -> void:
	var c: Object = _clock()
	if c == null or not need_method(c, "remaining") or not need_method(c, "is_over"):
		return
	assert_almost_eq(num(c, "elapsed"), 0.0, 0.0001)
	assert_almost_eq(float(c.call(&"remaining")), Rules.MAX_MATCH_SECONDS, 0.0001)
	assert_false(bool(c.call(&"is_over")))


func test_acaba_exatamente_em_5_minutos() -> void:
	var c: Object = _clock()
	if c == null or not need_method(c, "tick") or not need_method(c, "is_over"):
		return
	c.call(&"tick", Rules.MAX_MATCH_SECONDS - 0.1)
	assert_false(bool(c.call(&"is_over")), "acabou antes de 5 minutos")
	c.call(&"tick", 0.2)
	assert_true(bool(c.call(&"is_over")), "nao acabou depois de 5 minutos")
	assert_almost_eq(num(c, "elapsed"), Rules.MAX_MATCH_SECONDS, 0.0001, "elapsed passou do limite")
	assert_almost_eq(float(c.call(&"remaining")), 0.0, 0.0001)


func test_sinal_finished_dispara_uma_vez() -> void:
	var c: Object = _clock()
	if c == null or not need_method(c, "tick"):
		return
	if not c.has_signal(&"finished"):
		fail_test("contrato: MatchClock precisa do sinal finished")
		return
	watch_signals(c)
	c.call(&"tick", Rules.MAX_MATCH_SECONDS + 5.0)
	c.call(&"tick", 10.0)
	assert_signal_emit_count(c, "finished", 1)
