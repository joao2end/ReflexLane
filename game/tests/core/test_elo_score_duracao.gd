extends "res://tests/_support/contract_test.gd"
## D-094: elo do Kiting normalizado pela duracao do treino.
## EloScore.rate_kiting(phases_cleared, restarts, seconds, duration_s = 300.0).
## k_reinicios = 300 / duration_s; k_fases = max(1, 300 / duration_s) (treino longo nao e penalizado);
## fases' = min(fases * k_fases, 5); reinicios' = reinicios * k_reinicios;
## faixa = floor(2 * fases' + eps) - floor(reinicios' + eps) / 2 (divisao inteira) + bonus;
## bonus +1 so com as 5 fases vencidas (valor bruto) em seconds < min(0.6 * duration_s, 180). Limitado a escada.
## Duracao 300 (ou omitida) = formula antiga da D-036, sem mudanca (tabela de test_elo_score_tabela.gd).

const SCORE: String = "res://src/core/elo_score.gd"
const MATCH_RESULT: String = "res://src/core/match_result.gd"

## [fases, reinicios, segundos, duracao, esperado]
const CASES: Array = [
	# 5 min explicito = formula antiga.
	[0, 0, 300.0, 300.0, "ferro"],
	[1, 0, 300.0, 300.0, "prata"],
	[2, 2, 300.0, 300.0, "ouro"],
	[5, 4, 179.0, 300.0, "desafiante"],
	[5, 4, 180.0, 300.0, "grao_mestre"],
	# 2 min (k = 2.5)
	[1, 2, 120.0, 120.0, "ouro"],        # fases 2.5 -> faixa 5; reinicios 5 -> 2; faixa 3
	[2, 4, 120.0, 120.0, "esmeralda"],   # fases 5 -> faixa 10; reinicios 10 -> 5; faixa 5
	[0, 0, 120.0, 120.0, "ferro"],
	# 10 min (k = 0.5)
	[5, 10, 600.0, 600.0, "grao_mestre"], # fases 5 -> faixa 10; reinicios 5 -> 2; faixa 8
	[3, 6, 600.0, 600.0, "esmeralda"],    # fases 3 -> faixa 6; reinicios 3 -> 1; faixa 5
	# 1 min (k = 5): 1 fase em 1 min = 5 fases em 5 min
	[1, 0, 60.0, 60.0, "desafiante"],
	[0, 3, 60.0, 60.0, "ferro"],
	# bonus proporcional: 0,6 x duracao
	[5, 4, 71.0, 120.0, "diamante"],     # faixa 5 + 1
	[5, 4, 72.0, 120.0, "esmeralda"],    # faixa 5, sem bonus
	[5, 10, 179.0, 600.0, "desafiante"], # limite min(360, 180) = 180: faixa 8 + 1
	[5, 10, 180.0, 600.0, "grao_mestre"], # faixa 8, sem bonus
]


func _script() -> GDScript:
	var s: GDScript = need_script(SCORE)
	if s == null:
		return null
	if not s.has_method(&"rate_kiting"):
		fail_test("contrato: EloScore.rate_kiting ausente")
		return null
	return s


func _idx(elo: String) -> int:
	return Rules.ELOS.find(elo)


## Chama rate_kiting com 4 argumentos; se a funcao ainda so aceita 3, o teste falha com mensagem clara.
func _rate4(s: GDScript, phases: int, restarts: int, seconds: float, duration: float) -> String:
	for m: Dictionary in s.get_script_method_list():
		if str(m.get("name", "")) == "rate_kiting":
			if (m.get("args", []) as Array).size() < 4:
				fail_test("contrato D-094: EloScore.rate_kiting precisa do 4o parametro duration_s (padrao 300.0)")
				return ""
	return str(s.call(&"rate_kiting", phases, restarts, seconds, duration))


func test_d094_tabela_com_duracao() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	for c: Array in CASES:
		var got: String = _rate4(s, int(c[0]), int(c[1]), float(c[2]), float(c[3]))
		assert_eq(got, str(c[4]), "fases=%s reinicios=%s t=%s duracao=%s" % [c[0], c[1], c[2], c[3]])


func test_d094_5_min_igual_ao_antigo_com_ou_sem_duracao() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	for phases: int in range(0, 6):
		for restarts: int in range(0, 12):
			for secs: float in [60.0, 179.0, 180.0, 250.0, 300.0]:
				var old: String = str(s.call(&"rate_kiting", phases, restarts, secs))
				var five: String = _rate4(s, phases, restarts, secs, 300.0)
				assert_eq(five, old, "D-094: 5 min nao muda o elo (fases=%d reinicios=%d t=%s)" % [phases, restarts, secs])


func test_d094_desempenho_proporcional_da_o_mesmo_elo() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	var a: String = _rate4(s, 5, 5, 300.0, 300.0)
	var b: String = _rate4(s, 5, 10, 600.0, 600.0)
	assert_eq(a, b, "5 min (5 fases, 5 reinicios) == 10 min (5 fases, 10 reinicios)")
	assert_eq(_rate4(s, 5, 4, 300.0, 300.0), _rate4(s, 5, 8, 600.0, 600.0), "10 min com o dobro de reinicios == 5 min")
	assert_eq(_rate4(s, 1, 2, 120.0, 120.0), "ouro", "2 min (1 fase, 2 reinicios)")
	var c: String = _rate4(s, 2, 4, 120.0, 120.0)
	var d: String = _rate4(s, 5, 10, 300.0, 300.0)
	var e: String = _rate4(s, 1, 2, 60.0, 60.0)
	assert_eq(c, d, "2 min == 5 min com a mesma taxa")
	assert_eq(c, e, "1 min == 5 min com a mesma taxa")
	assert_eq(_rate4(s, 1, 0, 60.0, 60.0), _rate4(s, 5, 0, 300.0, 300.0), "1 fase em 1 min == 5 fases em 5 min")


func test_d094_treino_mais_curto_com_mesma_contagem_nunca_piora() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	for phases: int in range(1, 5):
		var prev: int = -1
		for dur: float in [600.0, 300.0, 180.0, 120.0, 60.0]:
			var i: int = _idx(_rate4(s, phases, 0, dur, dur))
			assert_gte(i, prev, "duracao menor nao piora (fases=%d dur=%s)" % [phases, dur])
			prev = i


func test_d094_mais_reinicios_nunca_melhora_em_nenhuma_duracao() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	for dur: float in [60.0, 120.0, 180.0, 300.0, 600.0]:
		for phases: int in range(0, 6):
			var prev: int = 99
			for restarts: int in range(0, 14):
				var i: int = _idx(_rate4(s, phases, restarts, dur * 0.9, dur))
				assert_true(i >= 0, "rate_kiting fora da escada")
				assert_lte(i, prev, "mais reinicios melhorou (dur=%s fases=%d reinicios=%d)" % [dur, phases, restarts])
				prev = i


func test_d094_match_result_registra_duracao_e_nota() -> void:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return
	var r: Dictionary = mr.call(&"kiting", "bronze", "time_up", 1, 2, 120.0, 120.0) as Dictionary
	assert_almost_eq(float(r.get("duration_s", -1.0)), 120.0, 0.001, "MatchResult.kiting 6o parametro: duration_s")
	assert_eq(str(r.get("rating", "")), "ouro", "a nota usa a duracao (2 min, 1 fase, 2 reinicios)")
	assert_eq(str(r.get("mode", "")), "kiting")
	var r10: Dictionary = mr.call(&"kiting", "bronze", "time_up", 5, 10, 600.0, 600.0) as Dictionary
	assert_almost_eq(float(r10.get("duration_s", -1.0)), 600.0, 0.001)
	var r5: Dictionary = mr.call(&"kiting", "bronze", "time_up", 5, 5, 300.0, 300.0) as Dictionary
	assert_eq(str(r10.get("rating", "")), str(r5.get("rating", "")), "10 min com o dobro de reinicios == 5 min")
	assert_eq(str(r10.get("rating", "")), "grao_mestre")


func test_d094_match_result_sem_duracao_e_5_min() -> void:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return
	var r: Dictionary = mr.call(&"kiting", "bronze", "won", 5, 4, 179.0) as Dictionary
	assert_almost_eq(float(r.get("duration_s", -1.0)), 300.0, 0.001, "sem o 6o parametro: 300 s (regressao)")
	assert_eq(str(r.get("rating", "")), "desafiante", "D-036 inalterada para 5 min")


func test_d094_reflexo_nao_tem_duracao() -> void:
	var mr: GDScript = need_script(MATCH_RESULT)
	var s: GDScript = _script()
	if mr == null or s == null:
		return
	var r: Dictionary = mr.call(&"reflexo", "bronze", "time_up", 30, 5, 320.0, 300.0) as Dictionary
	assert_false(r.has("duration_s"), "D-094 so vale para o Kiting; o Reflexo nao muda")
	assert_eq(str(r.get("rating", "")), str(s.call(&"rate_reflexo", 30, 5, 320.0)))
