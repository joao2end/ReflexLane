extends "res://tests/_support/balanceamento_submodo.gd"
## D-096: balanceamento por bots do Kiting Range (so atiradores), com as mesmas regras do
## Misto (D-029/D-055). 8 sementes (D-136). Contrato: tests/CONTRATO_submodos_kiting.md.

const SUBMODE: String = "range"


func test_runner_aceita_o_submodo() -> void:
	check_runner_accepts_submode()


func test_misto_explicito_e_igual_ao_padrao() -> void:
	# guarda: passar "misto" nao muda nada no Kiting de hoje (mesma semente, mesmo resultado)
	var a: Dictionary = run_match(null, "medio", TYPICAL_REACTION_MS["medio"], TYPICAL_ACCURACY, FIRST_SEED)
	var b: Dictionary = run_match("misto", "medio", TYPICAL_REACTION_MS["medio"], TYPICAL_ACCURACY, FIRST_SEED)
	if a.is_empty() or b.is_empty():
		return
	for k: String in ["won", "phase", "restarts", "hits", "seconds", "steps"]:
		assert_eq(a[k], b[k], "misto explicito == padrao em '%s'" % k)
	assert_eq(str(a["submode"]), "misto", "sem argumento o runner joga o Misto")


func test_mesma_semente_mesmo_resultado() -> void:
	var a: Dictionary = run_match(SUBMODE, "medio", TYPICAL_REACTION_MS["medio"], TYPICAL_ACCURACY, FIRST_SEED)
	var b: Dictionary = run_match(SUBMODE, "medio", TYPICAL_REACTION_MS["medio"], TYPICAL_ACCURACY, FIRST_SEED, false)
	if a.is_empty() or b.is_empty():
		return
	for k: String in ["won", "phase", "restarts", "hits", "seconds", "steps"]:
		assert_eq(a[k], b[k], "range: mesma semente, mesmo '%s'" % k)


func test_1_bot_perfeito_vence_o_expert() -> void:
	check_perfect_wins_top(SUBMODE)


func test_2a_bot_tipico_vence_o_proprio_nivel_na_faixa() -> void:
	check_band(SUBMODE)


func test_2b_bot_tipico_vence_menos_o_nivel_acima() -> void:
	check_harder(SUBMODE)


func test_3_dificuldade_monotona_na_escada() -> void:
	check_monotonic(SUBMODE)


func test_zz_dentro_do_orcamento() -> void:
	check_budget(SUBMODE)
