extends "res://tests/_support/contract_test.gd"
## D-010 (dificuldade fixa por elo) e D-011 (marcadores de alcance somem com o elo).
## So testa relacoes decididas, nao numeros de balanceamento (Questao aberta 2).

const DIFFICULTY: String = "res://src/core/difficulty.gd"
const DATA: String = "res://data/elos.tres"
const LOW_ELOS: PackedStringArray = ["ferro", "bronze", "prata", "ouro"]
const HIGH_ELOS: PackedStringArray = ["mestre", "grao_mestre", "desafiante"]


func _params(elo: String) -> Object:
	var s: GDScript = need_script(DIFFICULTY)
	if s == null:
		return null
	var p: Variant = s.call(&"params", elo)
	return p as Object


func _series(prop: String) -> Array[float]:
	var out: Array[float] = []
	for elo: String in Rules.ELOS:
		var p: Object = _params(elo)
		if p == null:
			fail_test("sem parametros para o elo %s" % elo)
			return out
		out.append(num(p, prop))
	return out


func test_parametros_de_elo_vivem_num_recurso_de_dados() -> void:
	assert_true(ResourceLoader.exists(DATA), "falta %s (CLAUDE.md: dados, nao numeros soltos)" % DATA)


func test_todos_os_elos_tem_parametros() -> void:
	for elo: String in Rules.ELOS:
		var p: Object = _params(elo)
		assert_not_null(p, "sem parametros para %s" % elo)
		if p == null:
			return
		for prop: String in ["player_max_hp", "player_attack_damage", "player_attack_range",
				"player_move_speed", "enemy_max_hp", "enemy_attack_damage", "enemy_move_speed",
				"enemy_attack_cooldown", "show_range_markers"]:
			need_prop(p, prop)


func test_elo_desconhecido_retorna_null() -> void:
	if need_script(DIFFICULTY) == null:
		return
	assert_null(_params("lendario"))


func test_inimigos_nunca_ficam_mais_fracos_subindo_de_elo() -> void:
	for prop: String in ["enemy_attack_damage", "enemy_move_speed", "enemy_max_hp"]:
		var v: Array[float] = _series(prop)
		for i: int in range(1, v.size()):
			assert_gte(v[i], v[i - 1], "%s caiu de %s para %s" % [prop, Rules.ELOS[i - 1], Rules.ELOS[i]])
	var cd: Array[float] = _series("enemy_attack_cooldown")
	for i: int in range(1, cd.size()):
		assert_lte(cd[i], cd[i - 1], "inimigo ataca mais devagar em %s que em %s" % [Rules.ELOS[i], Rules.ELOS[i - 1]])


func test_desafiante_tem_inimigos_mais_fortes_que_bronze() -> void:
	var b: Object = _params("bronze")
	var d: Object = _params("desafiante")
	if b == null or d == null:
		fail_test("faltam parametros de bronze/desafiante")
		return
	assert_gt(num(d, "enemy_attack_damage"), num(b, "enemy_attack_damage"))
	assert_gt(num(d, "enemy_move_speed"), num(b, "enemy_move_speed"))


func test_jogador_fica_mais_fraco_subindo_de_elo() -> void:
	var v: Array[float] = _series("player_attack_damage")
	for i: int in range(1, v.size()):
		assert_lte(v[i], v[i - 1], "jogador ficou mais forte em %s" % Rules.ELOS[i])
	var b: Object = _params("bronze")
	var d: Object = _params("desafiante")
	if b != null and d != null:
		assert_lt(num(d, "player_attack_damage"), num(b, "player_attack_damage"), "D-010: desafiante = jogador mais fraco")


func test_d011_marcadores_visiveis_em_elo_baixo() -> void:
	for elo: String in LOW_ELOS:
		var p: Object = _params(elo)
		if p == null or not need_prop(p, "show_range_markers"):
			return
		assert_true(bool(p.get("show_range_markers")), "marcador deveria aparecer em %s" % elo)


func test_d011_marcadores_escondidos_em_elo_alto() -> void:
	for elo: String in HIGH_ELOS:
		var p: Object = _params(elo)
		if p == null or not need_prop(p, "show_range_markers"):
			return
		assert_false(bool(p.get("show_range_markers")), "marcador deveria sumir em %s" % elo)
