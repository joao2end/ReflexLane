extends "res://tests/_support/contract_test.gd"
## D-136: os elos saem da interface e da progressao. Esta guarda confere o que tem de sumir
## (EloScore, grafico de nota, promocao, nomes de elo na UI) e o que tem de ficar (as 10 linhas
## de calibracao em elos.tres, que sustentam os numeros dos 4 niveis).
## Contrato: tests/CONTRATO_dificuldade_d136.md.

const UI_FILES: PackedStringArray = [
	"res://src/ui/menu.gd", "res://src/ui/resultado.gd", "res://src/ui/historico.gd",
	"res://src/ui/flow.gd", "res://src/ui/pause_menu.gd", "res://src/ui/carregamento.gd",
]
const GONE_FILES: PackedStringArray = [
	"res://src/core/elo_score.gd", "res://src/ui/historico_chart.gd",
]
## Trechos (em codigo, sem comentarios) que nao podem mais existir na UI.
const UI_FORBIDDEN: PackedStringArray = [
	"Rules.ELOS", "elo_name", "ELO_NAMES", "EloScore", "select_elo", "get_elo", "next_elo",
	"highest_elo", "unlock_elo", "rating_indices", "\"Seu elo\"", "\"Elo\"", "Próximo elo",
]


func _code(path: String) -> String:
	var s: GDScript = need_script(path)
	if s == null:
		return ""
	var out: PackedStringArray = []
	for line: String in s.source_code.split("\n"):
		var t: String = line.strip_edges()
		if t.begins_with("#") or t.begins_with("##"):
			continue
		out.append(line)
	return "\n".join(out)


func test_arquivos_de_elo_sairam() -> void:
	for path: String in GONE_FILES:
		assert_false(ResourceLoader.exists(path), "D-136: %s deveria ter sido removido" % path)


func test_ui_nao_usa_mais_elos() -> void:
	for path: String in UI_FILES:
		if not ResourceLoader.exists(path):
			continue
		var code: String = _code(path)
		for bad: String in UI_FORBIDDEN:
			assert_false(code.contains(bad), "D-136: %s ainda usa '%s'" % [path, bad])


func test_tabela_de_calibracao_continua_com_as_10_linhas() -> void:
	# Os 4 niveis leem os numeros destas linhas (bronze, ouro, diamante, desafiante).
	var t: Resource = load("res://data/elos.tres") as Resource
	assert_not_null(t, "game/data/elos.tres continua (tabela de calibracao)")
	if t == null:
		return
	assert_eq((t.get("entries") as Array).size(), 10, "as 10 linhas continuam (os multiplicadores dos submodos sao indexados por elas)")
	assert_eq(Rules.ELOS.size(), 10, "Rules.ELOS continua como ids das linhas de calibracao")


func test_kiting_mode_e_run_falam_em_nivel() -> void:
	var run: GDScript = need_script("res://src/modes/kiting/kiting_run.gd")
	if run == null:
		return
	var r: Object = run.new("medio", 1, 300.0, "misto")
	assert_true("level" in r, "D-136: KitingRun.level")
	assert_false("elo" in r, "D-136: KitingRun.elo saiu")
	assert_eq(str(r.get("level")), "medio")
	var k: PackedScene = need_scene("res://src/modes/kiting/kiting_mode.tscn")
	if k == null:
		return
	var m: Node = k.instantiate()
	assert_true(m.has_method(&"get_level"))
	assert_false(m.has_method(&"get_elo"))
	m.free()
