extends "res://tests/_support/progress_test.gd"
## D-077: o jogo fica so com os modos Kiting e Reflexo. Controle de Wave, Farm (lane,
## torres, minions, balanceamento de CS por elo) e Combos saem do menu, do codigo, dos
## dados, do historico e dos resultados. D-114: o Reflexo sai do mesmo jeito; so o Kiting
## fica (com os submodos Misto, Range, Melee e Survivor). O W ativo (D-069) e a passiva inata dos 3
## acertos continuam no kit (tests/kit/). Contrato: tests/CONTRATO_menu_resultado.md
## (secao "D-077") e tests/CONTRATO_progressao_historico.md (save antigo).
##
## Nada aqui cita uma classe dos modos removidos pelo nome (FarmMode, WaveObjectives...):
## o teste precisa compilar antes e depois da remocao.

const FLOW: String = "res://src/ui/flow.gd"
const ELO_PARAMS: String = "res://src/core/elo_params.gd"
const ELOS_DATA: String = "res://data/elos.tres"
const ELO_SCORE: String = "res://src/core/elo_score.gd"
const RUNNER: String = "res://src/sim/balance_runner.gd"
const SONS_DATA: String = "res://data/sons.tres"

## D-114: so o Kiting.
const KEPT_MODES: Array[String] = ["kiting"]
const KEPT_NAMES: Dictionary = {"kiting": "Kiting"}
const REMOVED_MODES: Array[String] = ["farm", "wave", "combos", "reflexo"]
## Texto (minusculo) que nenhum botao/rotulo visivel do menu, historico ou resultado mostra.
const REMOVED_WORDS: Array[String] = ["farm", "controle de wave", "combos", "reflexo"]
## Pastas que deixam de existir (o codigo antigo fica no historico do git).
const REMOVED_DIRS: Array[String] = [
	"res://src/modes/farm", "res://src/modes/wave", "res://src/modes/combos", "res://src/modes/reflexo",
	"res://tests/reflexo",
]
## Arquivos usados so pelos modos removidos.
const REMOVED_FILES: Array[String] = [
	"res://data/farm_mode.tres",
	"res://data/wave_mode.tres",
	"res://data/combos.tres",
	"res://src/core/cs_counter.gd",
	"res://src/sim/farm_bot.gd",
	"res://harness/scenes/wave_preview.tscn",
	"res://harness/scenes/wave_preview.gd",
	"res://tests/perf/perf_wave_partida.tscn",
	"res://tests/perf/perf_wave_partida.gd",
	"res://tests/perf/perf_efeitos_wave.tscn",
	# D-114 (Reflexo)
	"res://data/reflexo.tres",
	"res://data/terreno_reflexo.tres",
	"res://data/padroes_reflexo.tres",
	"res://data/levas_reflexo.tres",
	"res://data/pista_reflexo.tres",
	"res://data/terreno/layouts/estacao_orbital.json",
	"res://data/terreno/layouts/hangar_neon.json",
	"res://src/core/reflexo_params.gd",
	"res://src/core/reflexo_table.gd",
	"res://src/core/terreno_reflexo_params.gd",
	"res://src/core/terreno_reflexo_table.gd",
	"res://src/core/padroes_reflexo.gd",
	"res://src/core/levas_reflexo.gd",
	"res://src/core/pista_reflexo.gd",
	"res://harness/scenes/arena_preview.tscn",
	"res://harness/scenes/terreno_preview.tscn",
	"res://harness/scenes/salto_probe.tscn",
	"res://harness/scenes/aprimoramentos_preview.tscn",
	"res://tests/perf/perf_efeitos_reflexo.tscn",
	"res://tests/perf/perf_terreno_reflexo.tscn",
	"res://tests/perf/perf_salto_reflexo.tscn",
]
## class_name dos scripts removidos: nenhum pode continuar registrado.
const REMOVED_CLASSES: Array[String] = [
	"FarmObjectives", "FarmOpponent", "FarmParams", "Minion", "ObjectiveTracker",
	"TowerShots", "WaveLaner", "WaveMinion", "WaveObjectives", "WaveParams",
	"WaveProjectile", "WaveTower", "ComboExercise", "ComboTable", "ComboTarget",
	"CsCounter", "FarmBot",
	# D-114 (Reflexo)
	"ReflexoArenas", "ReflexoAugmentHud", "ReflexoAugments", "ReflexoLaunchers", "ReflexoSkill",
	"ReflexoTerrain", "ReflexoTrack", "ReflexoRoadCamera", "ReflexoParams", "ReflexoTable",
	"TerrenoReflexoParams", "TerrenoReflexoTable", "PadroesReflexo", "LevasReflexo", "PistaReflexo",
	"AugmentIcons",
]
## Caminhos de recurso que nenhum arquivo do jogo pode citar mais.
const REMOVED_PATH_REFS: Array[String] = [
	"res://src/modes/farm/", "res://src/modes/wave/", "res://src/modes/combos/",
	"res://data/farm_mode.tres", "res://data/wave_mode.tres", "res://data/combos.tres",
	"res://src/modes/reflexo/", "res://data/reflexo.tres", "res://data/terreno_reflexo.tres",
	"res://data/padroes_reflexo.tres", "res://data/levas_reflexo.tres", "res://data/pista_reflexo.tres",
]
## Onde procurar referencias (codigo, cenas e dados do jogo; os testes nao entram).
const SCAN_ROOTS: Array[String] = ["res://src", "res://data", "res://harness"]
const SCAN_EXTS: Array[String] = ["gd", "tscn", "tres"]
## D-077: EloParams perde os campos so do Farm.
const FARM_ELO_FIELD: String = "opponent_harass_damage"
const FARM_ELO_PREFIX: String = "farm_"
## Funcoes so dos modos removidos (MatchResult / EloScore / BalanceRunner).
const REMOVED_RESULT_FUNCS: Array[String] = ["farm", "wave", "combos", "reflexo"]
const REMOVED_SCORE_FUNCS: Array[String] = ["rate", "rate_wave", "rate_combos", "rate_reflexo"]
const REMOVED_SCORE_CONSTS: Array[String] = ["CS_THRESHOLDS", "WAVE_MET_BASE", "WAVE_TIME_THRESHOLDS", "COMBO_HIT_BANDS",
	"REFLEXO_FAST_MS", "REFLEXO_SLOW_MS", "REFLEXO_SLOW_FACTOR"]
const REMOVED_RESULT_CONSTS: Array[String] = ["MODE_FARM", "MODE_WAVE", "MODE_COMBOS", "MODE_REFLEXO"]
## Eventos de som que so existiam no Farm (last hit), no Wave (tiro de torre) e no Reflexo
## (investida, gancho, pulo, aviso de habilidade, bolha; D-114).
const REMOVED_SFX_EVENTS: Array[String] = ["last_hit", "tower_shot", "e_dash", "r_hook", "space_jump",
	"skill_warn", "bubble_pop"]


# --- helpers -------------------------------------------------------------------

func _script_funcs(s: GDScript) -> Array[String]:
	var out: Array[String] = []
	for m: Dictionary in s.get_script_method_list():
		out.append(str(m.get("name", "")))
	return out


func _files_under(dir_path: String, out: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	for f: String in d.get_files():
		out.append(dir_path.path_join(f))
	for sub: String in d.get_directories():
		if sub.begins_with("."):
			continue
		_files_under(dir_path.path_join(sub), out)


func _all_buttons(root: Node) -> Array[Button]:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	return all


## Os botoes de modo = os do mesmo ButtonGroup do botao "Kiting".
func _mode_buttons(root: Node) -> Array[Button]:
	var out: Array[Button] = []
	var kiting: Button = find_button(root, ["kiting"])
	if kiting == null:
		fail_test("contrato: falta o botao Kiting em %s" % root)
		return out
	if kiting.button_group == null:
		fail_test("contrato: os botoes de modo de %s compartilham um ButtonGroup" % root)
		return out
	for b: Button in _all_buttons(root):
		if b.button_group == kiting.button_group:
			out.append(b)
	return out


func _texts(buttons: Array[Button]) -> Array[String]:
	var out: Array[String] = []
	for b: Button in buttons:
		out.append(b.text.strip_edges())
	return out


func _assert_no_removed_words(txt: String, where: String) -> void:
	var low: String = txt.to_lower()
	for w: String in REMOVED_WORDS:
		assert_false(low.contains(w), "D-077: %s ainda mostra '%s'. Texto: %s" % [where, w, txt])


## Save antigo (antes da D-077) com partidas de todos os modos.
func _old_save(path: String) -> void:
	write_raw(path, JSON.stringify({"version": 1, "highest_elo": "ouro", "history": [
		{"date": "2026-12-01T10:00:00", "mode": "farm", "elo_played": "ouro", "rating": "esmeralda",
			"stats": {"cs": 37, "cs_per_min": 7.4, "hp_ratio": 0.62, "seconds": 300.0}},
		{"date": "2026-12-01T10:10:00", "mode": "kiting", "elo_played": "prata", "rating": "ouro",
			"stats": {"state": "won", "phases_cleared": 5, "restarts": 3, "seconds": 250.0}},
		{"date": "2026-12-01T10:20:00", "mode": "wave", "elo_played": "ouro", "rating": "mestre",
			"stats": {"objective": "freeze", "met": true, "seconds": 80.0}},
		{"date": "2026-12-01T10:30:00", "mode": "combos", "elo_played": "ouro", "rating": "diamante",
			"stats": {"exercise": "q_w", "successes": 9, "attempts": 10, "avg_seconds": 1.2}},
		{"date": "2026-12-01T10:40:00", "mode": "reflexo", "elo_played": "ouro", "rating": "platina",
			"stats": {"state": "time_up", "dodged": 30, "hit": 5, "avg_reaction_ms": 300.0}},
	]}))


# --- modos: Flow e menu ------------------------------------------------------------

func test_flow_so_tem_kiting() -> void:
	var s: GDScript = need_script(FLOW)
	if s == null:
		return
	var cm: Dictionary = s.get_script_constant_map()
	var scenes: Dictionary = cm.get("MODE_SCENES", {}) as Dictionary
	var names: Dictionary = cm.get("MODE_NAMES", {}) as Dictionary
	assert_eq(scenes.keys(), KEPT_MODES, "D-114: Flow.MODE_SCENES = so kiting")
	assert_eq(names, KEPT_NAMES, "D-114: Flow.MODE_NAMES so com Kiting")
	for mode: String in REMOVED_MODES:
		var n: Variant = s.call(&"build_mode", mode, "ouro")
		assert_null(n, "D-077: Flow.build_mode(%s) devolve null (modo removido)" % mode)
		if n is Node:
			(n as Node).free()


func test_menu_oferece_so_o_kiting() -> void:
	if use_tmp_default() == "":
		return
	var m: Node = spawn_nav(MENU)
	if m == null or not need_method(m, "select_mode") or not need_method(m, "get_mode"):
		return
	await wait_physics_frames(2)
	var modes: Array[String] = _texts(_mode_buttons(m))
	assert_eq(modes, ["Kiting"], "D-114: o unico botao de modo do menu e o Kiting")
	for b: Button in _all_buttons(m):
		var t: String = b.text.strip_edges().to_lower()
		for w: String in REMOVED_WORDS:
			assert_ne(t, w, "D-077: o menu ainda tem o botao '%s'" % b.text)
	for need: Array in [["jogar"], ["histórico", "historico"], ["controles"], ["opções", "opcoes"]]:
		need_button(m, need)
	assert_eq(str(m.call(&"get_mode")), "kiting", "modo padrao continua kiting")
	for mode: String in REMOVED_MODES:
		m.call(&"select_mode", mode)
		assert_eq(str(m.call(&"get_mode")), "kiting", "D-077: select_mode(%s) e ignorado" % mode)
	await wait_physics_frames(1)
	var txt: String = visible_text(m).to_lower()
	_assert_no_removed_words(txt, "o menu")
	assert_false(txt.contains("objetivo"), "D-077: sem a linha de Objetivo do Controle de Wave. Texto: %s" % txt)
	assert_false(txt.contains("exercício") or txt.contains("exercicio"),
		"D-077: sem a linha de Exercicio do Combos. Texto: %s" % txt)


func test_jogar_so_abre_o_kiting() -> void:
	if use_tmp_default() == "":
		return
	var m: Node = spawn_nav(MENU)
	if m == null or not need_method(m, "start"):
		return
	var got: Array[Node] = capture(m)
	var expected: Array[String] = []
	var scenes: Dictionary = Flow.MODE_SCENES
	for mode: String in KEPT_MODES:
		if not scenes.has(mode):
			fail_test("contrato: Flow.MODE_SCENES sem %s" % mode)
			adopt(got)
			return
		m.call(&"select_mode", mode)
		m.call(&"start")
		expected.append(str(scenes[mode]))
	assert_eq(got.size(), KEPT_MODES.size())
	for i: int in mini(got.size(), expected.size()):
		assert_eq(got[i].scene_file_path, expected[i])
	adopt(got)


# --- codigo, cenas e dados removidos ---------------------------------------------------

func test_pastas_dos_modos_removidos_nao_existem() -> void:
	for dir_path: String in REMOVED_DIRS:
		var files: Array[String] = []
		_files_under(dir_path, files)
		assert_eq(files, [] as Array[String], "D-077: %s precisa sumir (sobrou %s)" % [dir_path, files])
		assert_false(DirAccess.dir_exists_absolute(dir_path), "D-077: a pasta %s precisa sumir" % dir_path)


func test_arquivos_so_dos_modos_removidos_nao_existem() -> void:
	for path: String in REMOVED_FILES:
		assert_false(FileAccess.file_exists(path) or ResourceLoader.exists(path),
			"D-077: %s era so dos modos removidos e precisa sumir" % path)


func test_nenhuma_classe_dos_modos_removidos_registrada() -> void:
	var registered: Dictionary = {}
	for c: Dictionary in ProjectSettings.get_global_class_list():
		registered[str(c.get("class", ""))] = str(c.get("path", ""))
	for name: String in REMOVED_CLASSES:
		assert_false(registered.has(name), "D-077: class_name %s ainda existe (%s)" % [name, registered.get(name, "")])


func test_jogo_nao_cita_os_modos_removidos() -> void:
	var files: Array[String] = []
	for root: String in SCAN_ROOTS:
		_files_under(root, files)
	var bad: Array[String] = []
	for path: String in files:
		if not SCAN_EXTS.has(path.get_extension()):
			continue
		var src: String = FileAccess.get_file_as_string(path)
		for ref: String in REMOVED_PATH_REFS:
			if src.contains(ref):
				bad.append("%s -> %s" % [path, ref])
		for name: String in REMOVED_CLASSES:
			var re: RegEx = RegEx.create_from_string("\\b%s\\b" % name)
			if path.get_extension() == "gd" and re.search(src) != null:
				bad.append("%s -> %s" % [path, name])
	assert_eq(bad, [] as Array[String], "D-077: codigo/dados ainda citam os modos removidos: %s" % [bad])


func test_elo_params_sem_campos_do_farm() -> void:
	var s: GDScript = need_script(ELO_PARAMS)
	if s == null:
		return
	var p: Object = s.new()
	var props: Array[String] = []
	for d: Dictionary in p.get_property_list():
		props.append(str(d.get("name", "")))
	assert_false(props.has(FARM_ELO_FIELD), "D-077: EloParams.%s era so do Farm" % FARM_ELO_FIELD)
	for name: String in props:
		assert_false(name.begins_with(FARM_ELO_PREFIX), "D-077: EloParams.%s era so do Farm" % name)
	var txt: String = FileAccess.get_file_as_string(ELOS_DATA)
	assert_false(txt.contains(FARM_ELO_FIELD), "D-077: elos.tres ainda tem %s" % FARM_ELO_FIELD)
	assert_false(txt.contains("\n" + FARM_ELO_PREFIX), "D-077: elos.tres ainda tem campos farm_*")
	# Os campos do Kiting continuam (o resto do contrato esta em tests/core/test_difficulty.gd).
	for keep: String in ["player_max_hp", "enemy_max_hp", "ranged_attack_range", "show_range_markers"]:
		assert_true(props.has(keep), "EloParams.%s continua (Kiting)" % keep)


func test_resultado_e_nota_sem_funcoes_dos_modos_removidos() -> void:
	var mr: GDScript = need_script(MATCH_RESULT)
	var es: GDScript = need_script(ELO_SCORE)
	if mr == null or es == null:
		return
	var mr_funcs: Array[String] = _script_funcs(mr)
	for f: String in REMOVED_RESULT_FUNCS:
		assert_false(mr_funcs.has(f), "D-077: MatchResult.%s() era de um modo removido" % f)
	assert_true(mr_funcs.has("kiting"), "MatchResult.kiting() continua")
	var mr_consts: Dictionary = mr.get_script_constant_map()
	for c: String in REMOVED_RESULT_CONSTS:
		assert_false(mr_consts.has(c), "D-077: MatchResult.%s era de um modo removido" % c)
	var es_funcs: Array[String] = _script_funcs(es)
	for f: String in REMOVED_SCORE_FUNCS:
		assert_false(es_funcs.has(f), "D-077: EloScore.%s() era de um modo removido (CS/Wave/Combos)" % f)
	assert_true(es_funcs.has("rate_kiting"), "EloScore.rate_kiting() continua")
	var es_consts: Dictionary = es.get_script_constant_map()
	for c: String in REMOVED_SCORE_CONSTS:
		assert_false(es_consts.has(c), "D-077: EloScore.%s era de um modo removido" % c)


func test_balanceamento_so_simula_o_kiting() -> void:
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return
	var funcs: Array[String] = _script_funcs(s)
	assert_true(funcs.has("run_kiting"), "BalanceRunner.run_kiting continua")
	assert_false(funcs.has("run_farm"), "D-077: BalanceRunner.run_farm era do Farm")


func test_sons_so_do_farm_e_do_wave_sairam_do_mapa() -> void:
	if not ResourceLoader.exists(SONS_DATA):
		fail_test("contrato: falta %s" % SONS_DATA)
		return
	var txt: String = FileAccess.get_file_as_string(SONS_DATA)
	for ev: String in REMOVED_SFX_EVENTS:
		assert_false(txt.contains("\"%s\"" % ev), "D-077: o evento de som '%s' era so de um modo removido" % ev)


# --- historico e resultado ---------------------------------------------------------------

## Decisao do testador (D-077): o save antigo continua valido. Registros dos modos removidos
## ficam no arquivo (nao se apaga dado do usuario), mas nenhuma tela os mostra.
func test_save_antigo_com_modos_removidos_carrega_sem_quebrar() -> void:
	var p: String = tmp_path()
	_old_save(p)
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"highest_elo")), "ouro", "o maior elo do save antigo continua")
	assert_eq((st.call(&"history", "kiting") as Array).size(), 1)
	assert_eq((st.call(&"history", "reflexo") as Array).size(), 1, "D-114: o registro antigo do Reflexo fica no arquivo")
	assert_eq(ints(st.call(&"rating_indices", "kiting")), [Rules.ELOS.find("ouro")])
	var rec: Dictionary = st.call(&"append", kiting_result("prata", "time_up", 2, 0, 300.0)) as Dictionary
	assert_false(rec.is_empty(), "da para gravar por cima de um save antigo")
	var again: Object = new_store(p)
	if again == null:
		return
	assert_eq((again.call(&"history", "") as Array).size(), 6,
		"D-077: os registros antigos dos modos removidos ficam no arquivo (escondidos)")
	assert_eq((again.call(&"history", "kiting") as Array).size(), 2)


func test_historico_so_lista_o_kiting() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	_old_save(p)
	var s: Node = spawn_nav(HISTORY)
	if s == null:
		return
	for meth: String in ["select_mode", "get_mode", "get_entries", "get_series"]:
		if not need_method(s, meth):
			return
	await wait_physics_frames(2)
	assert_eq(_texts(_mode_buttons(s)), ["Kiting"], "D-114: o historico so tem a aba Kiting")
	for mode: String in REMOVED_MODES:
		s.call(&"select_mode", mode)
		assert_eq(str(s.call(&"get_mode")), "kiting", "D-077: historico ignora select_mode(%s)" % mode)
	for mode: String in KEPT_MODES:
		s.call(&"select_mode", mode)
		await wait_physics_frames(1)
		var entries: Array = s.call(&"get_entries") as Array
		assert_eq(entries.size(), 1, "historico de %s com o save antigo" % mode)
		for e: Variant in entries:
			assert_eq(str((e as Dictionary).get("mode")), mode)
		_assert_no_removed_words(visible_text(s), "o historico (%s)" % mode)


func test_resultado_nao_cita_os_modos_removidos() -> void:
	var results: Array[Dictionary] = [kiting_result("prata", "won", 5, 1, 170.0),
		kiting_result("ouro", "time_up", 2, 3, 300.0)]
	for r: Dictionary in results:
		if r.is_empty():
			return
		var s: Node = spawn_nav(RESULT, null, r)
		if s == null:
			return
		await wait_physics_frames(2)
		_assert_no_removed_words(visible_text(s), "o resultado de %s" % r.get("mode"))
