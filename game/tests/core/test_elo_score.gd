extends "res://tests/_support/contract_test.gd"
## D-009: o resultado e um elo calculado de CS/min, HP restante e tempo.
## A formula exata esta em aberto (Questao aberta 1); aqui so propriedades.
## EloScore.rate(cs_per_min: float, hp_ratio: float, seconds: float) -> String

const SCORE: String = "res://src/core/elo_score.gd"


func _rate(cs_per_min: float, hp_ratio: float, seconds: float) -> String:
	var s: GDScript = need_script(SCORE)
	if s == null:
		return ""
	return str(s.call(&"rate", cs_per_min, hp_ratio, seconds))


func _idx(elo: String) -> int:
	return Rules.ELOS.find(elo)


func test_sempre_devolve_um_elo_valido() -> void:
	for cs: float in [0.0, 3.0, 6.0, 9.0, 12.0]:
		for hp: float in [0.0, 0.5, 1.0]:
			for t: float in [30.0, 150.0, Rules.MAX_MATCH_SECONDS]:
				var e: String = _rate(cs, hp, t)
				assert_true(_idx(e) >= 0, "rate(%s,%s,%s) = '%s' nao e elo" % [cs, hp, t, e])
				if _idx(e) < 0:
					return


func test_mais_cs_por_minuto_nunca_piora_o_elo() -> void:
	var prev: int = -1
	for cs: float in [0.0, 2.0, 4.0, 6.0, 8.0, 10.0, 12.0]:
		var i: int = _idx(_rate(cs, 1.0, Rules.MAX_MATCH_SECONDS))
		assert_gte(i, prev, "elo caiu com cs/min = %s" % cs)
		prev = i


func test_mais_hp_restante_nunca_piora_o_elo() -> void:
	var prev: int = -1
	for hp: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var i: int = _idx(_rate(6.0, hp, Rules.MAX_MATCH_SECONDS))
		assert_gte(i, prev, "elo caiu com hp = %s" % hp)
		prev = i


func test_extremos_vao_de_ferro_a_desafiante() -> void:
	assert_eq(_rate(0.0, 0.0, Rules.MAX_MATCH_SECONDS), "ferro", "sem CS e sem HP deveria ser ferro")
	assert_eq(_rate(12.0, 1.0, Rules.MAX_MATCH_SECONDS), "desafiante", "12 CS/min com HP cheio deveria ser desafiante")


func test_entradas_fora_da_faixa_sao_limitadas() -> void:
	assert_eq(_rate(6.0, 1.5, 150.0), _rate(6.0, 1.0, 150.0), "hp_ratio > 1 deveria contar como 1")
	assert_eq(_rate(-3.0, 0.5, 150.0), _rate(0.0, 0.5, 150.0), "cs/min negativo deveria contar como 0")
