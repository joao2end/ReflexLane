extends "res://tests/_support/contract_test.gd"
## D-051 / D-009: pontuacao do modo Reflexo como elo. Funcao pura
## EloScore.rate_reflexo(dodged, hit, avg_reaction_ms) e MatchResult.reflexo(...).
## Regras: mais taxa de desvio nunca piora; reacao mais rapida nunca piora;
## sem amostra de reacao (< 0) = a mais lenta; extremos Ferro / Desafiante.
## Contrato: tests/CONTRATO_modo_reflexo.md.

const ELO_SCORE: String = "res://src/core/elo_score.gd"
const MATCH_RESULT: String = "res://src/core/match_result.gd"
const TOTAL: int = 40
const REACTIONS: Array[float] = [0.0, 100.0, 150.0, 200.0, 250.0, 300.0, 400.0, 600.0, 1000.0, 2000.0, 5000.0]


func _has_static(path: String, method: String) -> GDScript:
	var s: GDScript = need_script(path)
	if s == null:
		return null
	for m: Dictionary in s.get_script_method_list():
		if str(m.get("name")) == method:
			return s
	fail_test("contrato: %s nao tem a funcao estatica %s()" % [path, method])
	return null


func _rate(dodged: int, hit: int, avg: float) -> String:
	var s: GDScript = _has_static(ELO_SCORE, "rate_reflexo")
	if s == null:
		return ""
	return str(s.call(&"rate_reflexo", dodged, hit, avg))


func _band(dodged: int, hit: int, avg: float) -> int:
	return Rules.ELOS.find(_rate(dodged, hit, avg))


func test_resultado_sempre_e_um_elo_da_escada() -> void:
	if _has_static(ELO_SCORE, "rate_reflexo") == null:
		return
	for dodged: int in [0, 1, 10, 20, 39, 40]:
		for avg: float in REACTIONS + [-1.0]:
			var r: String = _rate(dodged, TOTAL - dodged, avg)
			assert_true(Rules.ELOS.has(r), "rate_reflexo(%d, %d, %.0f) = '%s' fora de Rules.ELOS" % [dodged, TOTAL - dodged, avg, r])


func test_extremo_ferro_sem_desvio() -> void:
	if _has_static(ELO_SCORE, "rate_reflexo") == null:
		return
	for avg: float in [-1.0, 0.0, 150.0, 1000.0]:
		assert_eq(_rate(0, TOTAL, avg), "ferro", "nenhum desvio = ferro (reacao %.0f)" % avg)
	assert_eq(_rate(0, 0, -1.0), "ferro", "nenhuma habilidade = ferro")


func test_extremo_desafiante_desvia_tudo_rapido() -> void:
	if _has_static(ELO_SCORE, "rate_reflexo") == null:
		return
	assert_eq(_rate(TOTAL, 0, 150.0), "desafiante", "100% de desvio com reacao media de 150 ms")
	assert_eq(_rate(TOTAL, 0, 100.0), "desafiante", "mais rapido continua desafiante")


func test_taxa_e_reacao_importam() -> void:
	if _has_static(ELO_SCORE, "rate_reflexo") == null:
		return
	assert_ne(_rate(TOTAL, 0, 1500.0), "desafiante", "100% de desvio mas reacao lenta nao e desafiante")
	assert_ne(_rate(20, 20, 150.0), "desafiante", "reacao rapida mas 50% de desvio nao e desafiante")


func test_mais_desvio_nunca_piora() -> void:
	if _has_static(ELO_SCORE, "rate_reflexo") == null:
		return
	for avg: float in REACTIONS + [-1.0]:
		var prev: int = -1
		for dodged: int in range(0, TOTAL + 1):
			var b: int = _band(dodged, TOTAL - dodged, avg)
			assert_true(b >= prev, "reacao %.0f ms: %d/%d desvios deu faixa %d < %d" % [avg, dodged, TOTAL, b, prev])
			prev = b


func test_reacao_mais_rapida_nunca_piora() -> void:
	if _has_static(ELO_SCORE, "rate_reflexo") == null:
		return
	for dodged: int in [1, 10, 20, 30, 35, 40]:
		var prev: int = Rules.ELOS.size()
		for avg: float in REACTIONS:  ## do mais rapido para o mais lento
			var b: int = _band(dodged, TOTAL - dodged, avg)
			assert_true(b <= prev, "%d/%d desvios: reacao %.0f ms deu faixa %d > %d" % [dodged, TOTAL, avg, b, prev])
			prev = b


func test_sem_amostra_de_reacao_vale_como_a_mais_lenta() -> void:
	if _has_static(ELO_SCORE, "rate_reflexo") == null:
		return
	for dodged: int in [1, 20, 40]:
		var none: int = _band(dodged, TOTAL - dodged, -1.0)
		assert_true(none <= _band(dodged, TOTAL - dodged, 5000.0),
			"%d desvios: sem reacao nao pode valer mais que reacao de 5 s" % dodged)


func test_proporcao_nao_o_total() -> void:
	## A nota usa a taxa de desvio: mesma taxa e mesma reacao, mesmo elo.
	if _has_static(ELO_SCORE, "rate_reflexo") == null:
		return
	for avg: float in [150.0, 300.0, 800.0]:
		assert_eq(_rate(15, 5, avg), _rate(30, 10, avg), "75%% em 20 ou em 40 habilidades (%.0f ms)" % avg)


# --- MatchResult.reflexo ---------------------------------------------------

func test_match_result_reflexo() -> void:
	var mr: GDScript = _has_static(MATCH_RESULT, "reflexo")
	if mr == null:
		return
	var r: Dictionary = mr.call(&"reflexo", "platina", "max_hits", 18, 6, 275.5, 142.0) as Dictionary
	assert_eq(str(r.get("mode")), "reflexo")
	assert_eq(str(r.get("elo_played")), "platina")
	assert_eq(str(r.get("state")), "max_hits")
	assert_eq(int(r.get("dodged", -1)), 18)
	assert_eq(int(r.get("hit", -1)), 6)
	assert_almost_eq(float(r.get("dodge_rate", -1.0)), 0.75, 0.0001)
	assert_almost_eq(float(r.get("avg_reaction_ms", -1.0)), 275.5, 0.0001)
	assert_almost_eq(float(r.get("seconds", -1.0)), 142.0, 0.0001)
	assert_eq(str(r.get("rating")), _rate(18, 6, 275.5), "rating = EloScore.rate_reflexo")


func test_match_result_reflexo_sem_habilidades() -> void:
	var mr: GDScript = _has_static(MATCH_RESULT, "reflexo")
	if mr == null:
		return
	var r: Dictionary = mr.call(&"reflexo", "ferro", "time_up", 0, 0, -1.0, 300.0) as Dictionary
	assert_almost_eq(float(r.get("dodge_rate", -1.0)), 0.0, 0.0001, "sem habilidades: taxa 0 (sem dividir por zero)")
	assert_eq(str(r.get("rating")), "ferro")
