extends "res://tests/_support/contract_test.gd"
## D-036 (aceita): formula de elo baseada em CS/min por elo.
## Farm:   EloScore.rate(cs_per_min, hp_ratio, seconds) -> String
##   faixa base pelo CS/min: <5,0 ferro | 5,0 bronze | 5,5 prata | 6,3 ouro | 7,0 platina |
##   7,4 esmeralda | 8,0 diamante | 9,0 mestre | 10,0 grao_mestre | 11,0 desafiante
##   vida: < 0,25 desce 2 | < 0,5 desce 1 | > 0,9 sobe 1 | limitado a escada.
## Kiting: EloScore.rate_kiting(phases_cleared: int, restarts: int, seconds: float) -> String
##   faixa = 2 * fases vencidas - floor(reinicios / 2) + 1 se venceu as 5 fases em < 180 s; limitado.

const SCORE: String = "res://src/core/elo_score.gd"

## [cs_per_min, hp_ratio, esperado]
const FARM_CASES: Array = [
	[0.0, 0.0, "ferro"],
	[0.0, 1.0, "bronze"],
	[4.9, 0.7, "ferro"],
	[5.0, 0.7, "bronze"],
	[5.5, 0.7, "prata"],
	[6.3, 0.7, "ouro"],
	[7.0, 0.7, "platina"],
	[7.4, 0.7, "esmeralda"],
	[8.0, 0.7, "diamante"],
	[9.0, 0.7, "mestre"],
	[10.0, 0.7, "grao_mestre"],
	[11.0, 0.7, "desafiante"],
	[11.0, 1.0, "desafiante"],
	[10.0, 1.0, "desafiante"],
	[12.0, 1.0, "desafiante"],
	[8.0, 0.95, "mestre"],
	[8.0, 0.9, "diamante"],
	[8.0, 0.5, "diamante"],
	[8.0, 0.49, "esmeralda"],
	[8.0, 0.25, "esmeralda"],
	[8.0, 0.2, "platina"],
	[6.3, 0.49, "prata"],
	[5.2, 0.1, "ferro"],
]

## [fases_vencidas, reinicios, segundos, esperado]
const KITING_CASES: Array = [
	[0, 0, 300.0, "ferro"],
	[0, 10, 300.0, "ferro"],
	[1, 0, 300.0, "prata"],
	[1, 1, 300.0, "prata"],
	[2, 1, 300.0, "platina"],
	[2, 2, 300.0, "ouro"],
	[3, 5, 300.0, "platina"],
	[4, 0, 100.0, "grao_mestre"],
	[5, 0, 300.0, "desafiante"],
	[5, 4, 300.0, "grao_mestre"],
	[5, 4, 179.0, "desafiante"],
	[5, 4, 180.0, "grao_mestre"],
	[5, 6, 170.0, "grao_mestre"],
]


func _script() -> GDScript:
	return need_script(SCORE)


func test_d036_tabela_farm() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	for c: Array in FARM_CASES:
		var got: String = str(s.call(&"rate", float(c[0]), float(c[1]), Rules.MAX_MATCH_SECONDS))
		assert_eq(got, str(c[2]), "farm cs/min=%s hp=%s" % [c[0], c[1]])


func test_d036_tabela_kiting() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	if not s.has_method(&"rate_kiting"):
		fail_test("contrato: EloScore precisa de static rate_kiting(phases_cleared, restarts, seconds)")
		return
	for c: Array in KITING_CASES:
		var got: String = str(s.call(&"rate_kiting", int(c[0]), int(c[1]), float(c[2])))
		assert_eq(got, str(c[3]), "kiting fases=%s reinicios=%s t=%s" % [c[0], c[1], c[2]])


func test_d036_kiting_mais_reinicios_nunca_melhora() -> void:
	var s: GDScript = _script()
	if s == null or not s.has_method(&"rate_kiting"):
		fail_test("contrato: falta rate_kiting")
		return
	for phases: int in range(0, 6):
		var prev: int = 99
		for restarts: int in range(0, 12):
			var i: int = Rules.ELOS.find(str(s.call(&"rate_kiting", phases, restarts, 250.0)))
			assert_true(i >= 0, "rate_kiting devolveu algo fora da escada")
			assert_lte(i, prev, "mais reinicios melhorou o elo (fases=%d, reinicios=%d)" % [phases, restarts])
			prev = i
