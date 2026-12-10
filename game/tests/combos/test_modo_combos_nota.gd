extends "res://tests/_support/contract_test.gd"
## D-049: a nota do modo Combos vem da taxa de acerto e do tempo de execucao.
## EloScore.rate_combos(hit_rate, avg_seconds) -> elo de Rules.ELOS.
## So se fixam propriedades (monotonia e extremos); os pesos sao proposta do
## implementador com o "sim" do usuario. Contrato: tests/CONTRATO_modo_combos.md.

const ELO_SCORE: String = "res://src/core/elo_score.gd"
const RATES: Array[float] = [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
const TIMES: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0, 10.0]


## Chama EloScore.rate_combos pelo script (sem referencia estatica: metodo ausente
## vira falha de contrato, nao erro de parse que derrubaria o arquivo).
func _rate(hit_rate: float, avg_seconds: float) -> String:
	var s: GDScript = need_script(ELO_SCORE)
	if s == null:
		return ""
	var found: bool = false
	for m: Dictionary in s.get_script_method_list():
		if str(m.get("name")) == "rate_combos":
			found = true
			break
	if not found:
		fail_test("contrato: EloScore nao tem rate_combos(hit_rate, avg_seconds)")
		return ""
	return str(s.call(&"rate_combos", hit_rate, avg_seconds))


func _idx(elo: String) -> int:
	return Array(Rules.ELOS).find(elo)


func test_extremos() -> void:
	var r0: String = _rate(0.0, 0.0)
	if r0 == "":
		return
	assert_eq(r0, "ferro", "0% de acerto = ferro")
	assert_eq(_rate(0.0, 10.0), "ferro", "0% de acerto lento = ferro")
	assert_eq(_rate(1.0, 0.0), "desafiante", "100% de acerto e rapido = desafiante")


func test_sempre_devolve_um_elo_valido() -> void:
	if _rate(0.0, 0.0) == "":
		return
	for h: float in RATES:
		for t: float in TIMES:
			var r: String = _rate(h, t)
			assert_true(_idx(r) >= 0, "rate_combos(%.2f, %.2f) = '%s' nao e um elo" % [h, t, r])


func test_mais_acerto_nunca_piora() -> void:
	if _rate(0.0, 0.0) == "":
		return
	for t: float in TIMES:
		for i: int in range(1, RATES.size()):
			var lo: int = _idx(_rate(RATES[i - 1], t))
			var hi: int = _idx(_rate(RATES[i], t))
			assert_true(hi >= lo, "taxa %.1f -> %.1f com %.2f s piorou a nota" % [RATES[i - 1], RATES[i], t])


func test_mais_rapido_nunca_piora() -> void:
	if _rate(0.0, 0.0) == "":
		return
	for h: float in RATES:
		for i: int in range(1, TIMES.size()):
			var fast: int = _idx(_rate(h, TIMES[i - 1]))
			var slow: int = _idx(_rate(h, TIMES[i]))
			assert_true(fast >= slow, "taxa %.1f: %.2f s deu nota pior que %.2f s" % [h, TIMES[i - 1], TIMES[i]])


func test_taxa_e_tempo_pesam() -> void:
	if _rate(0.0, 0.0) == "":
		return
	var half: int = _idx(_rate(0.5, 0.0))
	assert_gt(half, 0, "50% de acerto rapido fica acima de ferro")
	assert_lt(half, Rules.ELOS.size() - 1, "50% de acerto nao chega a desafiante")
	assert_lt(_idx(_rate(1.0, 10.0)), Rules.ELOS.size() - 1, "100% de acerto, mas lento (10 s), nao e desafiante")


func test_fora_do_dominio() -> void:
	if _rate(0.0, 0.0) == "":
		return
	assert_eq(_rate(1.5, 0.0), _rate(1.0, 0.0), "taxa acima de 1 vale como 1")
	assert_eq(_rate(-0.3, 0.0), "ferro", "taxa negativa vale como 0")
	assert_eq(_rate(0.8, -2.0), _rate(0.8, 0.0), "tempo negativo vale como 0")
