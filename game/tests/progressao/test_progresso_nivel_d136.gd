extends "res://tests/_support/progress_test.gd"
## D-136: dificuldade por nivel no resultado, no save, no menu, no modo e no HUD (sem elos).
## Contrato: tests/CONTRATO_dificuldade_d136.md.

const FLOW: String = "res://src/ui/flow.gd"
const PAUSE_MENU: String = "res://src/ui/pause_menu.gd"
const ELO_TO_LEVEL: Dictionary = {
	"ferro": "facil", "bronze": "facil", "prata": "facil",
	"ouro": "medio", "platina": "medio",
	"esmeralda": "dificil", "diamante": "dificil", "mestre": "dificil",
	"grao_mestre": "expert", "desafiante": "expert",
}


# --- MatchResult ----------------------------------------------------------------

func test_match_result_guarda_o_nivel_e_nao_tem_nota() -> void:
	for level: String in LEVELS:
		var r: Dictionary = kiting_result(level, "won", 5, 1, 170.0)
		if r.is_empty():
			return
		assert_eq(str(r.get("level_played")), level, "level_played")
		assert_eq(str(r.get("mode")), "kiting")
		assert_eq(str(r.get("state")), "won")
		assert_eq(int(r.get("phases_cleared", -1)), 5)
		assert_eq(int(r.get("restarts", -1)), 1)
		assert_false(r.has("rating"), "D-136: sem nota")
		assert_false(r.has("elo_played"), "D-136: sem elo")
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return
	var d: Dictionary = mr.call(&"kiting", "medio", "time_up", 2, 0, 300.0) as Dictionary
	assert_almost_eq(float(d.get("duration_s", -1.0)), Rules.MAX_MATCH_SECONDS, 0.001, "duracao padrao = 5 min")
	assert_eq(str(d.get("submode")), "misto")


func test_elo_score_saiu_do_jogo() -> void:
	assert_false(ResourceLoader.exists("res://src/core/elo_score.gd"), "D-136: EloScore removido")
	assert_false(ResourceLoader.exists("res://src/ui/historico_chart.gd"), "D-136: grafico de evolucao da nota removido")


# --- ProgressStore: nivel escolhido ----------------------------------------------

func test_nivel_padrao_e_facil() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	assert_eq(str(st.call(&"kiting_level")), "facil")


func test_set_kiting_level_persiste_e_recusa_invalido() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	for level: String in LEVELS:
		assert_true(bool(st.call(&"set_kiting_level", level)), "set_kiting_level(%s)" % level)
		var again: Object = new_store(p)
		if again == null:
			return
		assert_eq(str(again.call(&"kiting_level")), level, "volta no proximo carregamento")
	st.call(&"set_kiting_level", "medio")
	for bad: String in ["", "lendario", "ouro", "desafiante", "Médio"]:
		assert_false(bool(st.call(&"set_kiting_level", bad)), "'%s' e recusado" % bad)
		assert_eq(str(st.call(&"kiting_level")), "medio", "recusado = nada muda")


func test_nivel_invalido_no_arquivo_vira_padrao() -> void:
	for raw: Variant in ["lendario", "ouro", 3, null, ["facil"]]:
		var p: String = tmp_path()
		write_raw(p, JSON.stringify({"version": 1, "kiting_level": raw, "history": []}))
		var st: Object = new_store(p)
		if st == null:
			return
		assert_eq(str(st.call(&"kiting_level")), "facil", "kiting_level invalido: %s" % str(raw))


func test_nivel_convive_com_duracao_e_submodo() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"set_kiting_level", "expert")
	st.call(&"set_kiting_minutes", 2)
	st.call(&"set_kiting_submode", "melee")
	st.call(&"append", kiting_result("expert", "time_up", 1, 0, 120.0))
	var again: Object = new_store(p)
	assert_eq(str(again.call(&"kiting_level")), "expert")
	assert_eq(int(again.call(&"kiting_minutes")), 2)
	assert_eq(str(again.call(&"kiting_submode")), "melee")
	assert_eq((again.call(&"history") as Array).size(), 1)


func test_save_nao_tem_mais_maior_elo_nem_promocao() -> void:
	var s: GDScript = store_script()
	if s == null:
		return
	var inst: Object = new_store(tmp_path())
	if inst == null:
		return
	for gone: String in ["highest_elo", "unlock_elo", "rating_indices"]:
		assert_false(inst.has_method(gone), "D-136: ProgressStore.%s() saiu" % gone)
	assert_false(_has_static(s, "next_elo"), "D-136: ProgressStore.next_elo() saiu")
	var p: String = use_tmp_default()
	if p == "":
		return
	# Vencer a fase 5 nao desbloqueia nada nem muda o nivel escolhido.
	s.call(&"record_match", kiting_result("facil", "won", 5, 0, 100.0))
	var st: Object = new_store(p)
	assert_eq((st.call(&"history", "kiting") as Array).size(), 1, "a partida entra no historico")
	assert_eq(str(st.call(&"kiting_level")), "facil", "vencer nao sobe o nivel (D-136)")
	var data: Variant = JSON.parse_string(read_raw(p))
	assert_true(data is Dictionary and not (data as Dictionary).has("highest_elo"), "o save novo nao grava highest_elo")


# --- ProgressStore: level_of (registros novos e antigos) ----------------------------

func test_level_of_registro_novo_e_antigo() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	for level: String in LEVELS:
		assert_eq(str(st.call(&"level_of", {"mode": "kiting", "level_played": level})), level)
	for elo: String in ELO_TO_LEVEL:
		var rec: Dictionary = {"mode": "kiting", "elo_played": elo, "rating": "ouro", "stats": {}}
		assert_eq(str(st.call(&"level_of", rec)), str(ELO_TO_LEVEL[elo]), "registro antigo jogado em %s" % elo)
	assert_eq(str(st.call(&"level_of", {"mode": "kiting", "elo_played": "", "stats": {"submode": "survivor"}})), "", "Survivor: sem nivel")
	assert_eq(str(st.call(&"level_of", {"mode": "kiting"})), "")
	assert_eq(str(st.call(&"level_of", {"mode": "kiting", "elo_played": "lendario"})), "", "elo desconhecido: sem nivel")
	assert_eq(str(st.call(&"level_of", {"mode": "kiting", "level_played": "ouro"})), "", "nome de elo em level_played nao vale")


func test_save_antigo_regravado_mantem_registros_e_descarta_so_o_maior_elo() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "diamante", "kiting_minutes": 3, "kiting_submode": "range", "history": [
		{"date": "2026-12-01T10:00:00", "mode": "kiting", "elo_played": "ouro", "rating": "prata", "stats": {"state": "won", "phases_cleared": 5}},
	]}))
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq(int(st.call(&"kiting_minutes")), 3)
	assert_eq(str(st.call(&"kiting_submode")), "range")
	assert_eq(str(st.call(&"kiting_level")), "facil", "o maior elo antigo nao decide o nivel do menu")
	assert_true(bool(st.call(&"save")))
	var again: Object = new_store(p)
	var h: Array = again.call(&"history", "kiting") as Array
	assert_eq(h.size(), 1, "o registro antigo sobrevive ao regravar")
	if h.size() == 1:
		assert_eq(str(again.call(&"level_of", h[0])), "medio", "ouro -> Medio")
		assert_eq(str((h[0] as Dictionary).get("elo_played")), "ouro", "o registro antigo nao e reescrito")


# --- Flow ---------------------------------------------------------------------------------

func test_flow_nomes_de_nivel() -> void:
	var f: GDScript = need_script(FLOW)
	if f == null:
		return
	var has_ln: bool = false
	for m: Dictionary in f.get_script_method_list():
		if str(m.get("name", "")) == "level_name":
			has_ln = true
	assert_true(has_ln, "contrato: Flow.level_name(level) (static)")
	for level: String in LEVELS:
		if has_ln:
			assert_eq(str(f.call(&"level_name", level)), str(LEVEL_NAMES[level]), "Flow.level_name(%s)" % level)
	var consts: Dictionary = f.get_script_constant_map()
	assert_false(consts.has("ELO_NAMES"), "D-136: Flow.ELO_NAMES saiu")
	for m: Dictionary in f.get_script_method_list():
		assert_ne(str(m.get("name", "")), "elo_name", "D-136: Flow.elo_name() saiu")


func test_flow_build_mode_passa_o_nivel() -> void:
	var f: GDScript = need_script(FLOW)
	if f == null:
		return
	for level: String in LEVELS:
		var k: Node = f.call(&"build_mode", "kiting", level) as Node
		assert_not_null(k)
		if k == null:
			return
		autofree(k)
		if need_method(k, "get_level"):
			assert_eq(str(k.call(&"get_level")), level)


# --- Modo Kiting ---------------------------------------------------------------------------

func test_modo_aceita_level_e_usa_os_numeros_do_elo_de_origem() -> void:
	var src: Dictionary = {"facil": "bronze", "medio": "ouro", "dificil": "diamante", "expert": "desafiante"}
	for level: String in LEVELS:
		var m: Node = spawn_mode(KITING, {"level": level})
		if m == null:
			return
		if not need_method(m, "get_level"):
			return
		assert_eq(str(m.call(&"get_level")), level)
		var p: Object = m.call(&"get_params") as Object
		var want: Object = Difficulty.params(str(src[level]))
		for prop: String in ["player_max_hp", "player_attack_damage", "player_move_speed", "enemy_max_hp",
				"enemy_attack_damage", "enemy_move_speed", "enemy_attack_cooldown", "boss_hp_mult"]:
			assert_almost_eq(float(p.get(prop)), float(want.get(prop)), 0.0001, "%s.%s" % [level, prop])


func test_modo_nivel_desconhecido_cai_no_padrao() -> void:
	for bad: String in ["lendario", "ouro", ""]:
		var m: Node = spawn_mode(KITING, {"level": bad})
		if m == null:
			return
		if not need_method(m, "get_level"):
			return
		assert_eq(str(m.call(&"get_level")), "facil", "level '%s' desconhecido = Facil" % bad)


func test_modo_sem_level_usa_facil_e_chave_elo_antiga_so_para_harness() -> void:
	var m: Node = spawn_mode(KITING, {})
	if m == null:
		return
	if not need_method(m, "get_level"):
		return
	assert_eq(str(m.call(&"get_level")), "facil", "sem level: Facil (era bronze)")
	# Compatibilidade do harness/testes antigos: {"elo": linha_de_calibracao} ainda escolhe os numeros.
	var legacy: Node = spawn_mode(KITING, {"elo": "ouro"})
	if legacy == null:
		return
	assert_eq(str(legacy.call(&"get_level")), "medio", "{elo: ouro} = Medio")
	assert_almost_eq(float((legacy.call(&"get_params") as Object).get("enemy_move_speed")),
		Difficulty.params("ouro").enemy_move_speed, 0.0001, "e os numeros sao os de ouro")
	var both: Node = spawn_mode(KITING, {"elo": "ouro", "level": "expert"})
	if both == null:
		return
	assert_eq(str(both.call(&"get_level")), "expert", "level vence elo")
	assert_false(both.has_method(&"get_elo"), "D-136: get_elo() saiu")


# --- HUD e textos -----------------------------------------------------------------------------

## D-137: o topo virou o painel "HudTopo" so com fase, tempo e nivel (sem "Acertos"): o texto do
## topo e a juncao dos Labels visiveis dele, e precisa ter "Fase x/y".
func _top_hud_text(m: Node) -> String:
	var top: Node = m.find_child("HudTopo", true, false)
	if top == null:
		return ""
	var labels: Array[Label] = []
	_collect_labels(top, labels)
	var parts: PackedStringArray = PackedStringArray()
	for l: Label in labels:
		if l.is_visible_in_tree() and l.text.strip_edges() != "":
			parts.append(l.text)
	var txt: String = " ".join(parts)
	return txt if txt.contains("Fase ") else ""


func _collect_labels(n: Node, out: Array[Label]) -> void:
	if n is Label:
		out.append(n as Label)
	for c: Node in n.get_children():
		_collect_labels(c, out)


func test_hud_do_topo_mostra_o_nome_do_nivel() -> void:
	for level: String in LEVELS:
		var m: Node = spawn_mode(KITING, {"level": level, "submode": "misto"})
		if m == null:
			return
		await wait_physics_frames(3)
		var txt: String = _top_hud_text(m)
		assert_ne(txt, "", "contrato (D-137): o painel do topo 'HudTopo' mostra 'Fase x/y'")
		assert_true(txt.contains(str(LEVEL_NAMES[level])), "HUD mostra '%s': %s" % [LEVEL_NAMES[level], txt])
		assert_sem_elo(txt, "o HUD do topo (%s)" % level)
		m.queue_free()
		await wait_physics_frames(1)


func test_hud_dos_submodos_tambem_mostra_o_nivel() -> void:
	for sub: String in ["range", "melee"]:
		var m: Node = spawn_mode(KITING, {"level": "dificil", "submode": sub})
		if m == null:
			return
		await wait_physics_frames(3)
		var txt: String = _top_hud_text(m)
		assert_true(txt.contains("Difícil"), "%s: HUD mostra Difícil: %s" % [sub, txt])
		assert_sem_elo(txt, "o HUD do topo (%s)" % sub)
		m.queue_free()
		await wait_physics_frames(1)


func test_hud_do_survivor_nao_tem_nivel_nem_elo() -> void:
	var m: Node = spawn_mode(KITING, {"level": "expert", "submode": "survivor"})
	if m == null:
		return
	await wait_physics_frames(3)
	var labels: Array[Label] = []
	_collect_labels(m, labels)
	var found: bool = false
	for l: Label in labels:
		if l.text.begins_with("Survivor"):
			found = true
			assert_sem_elo(l.text, "o HUD do Survivor")
			assert_false(l.text.contains("Expert"), "o Survivor independe do nivel (D-096)")
	assert_true(found, "HUD do Survivor")


func test_pausa_nao_fala_em_elo() -> void:
	var s: GDScript = need_script(PAUSE_MENU)
	if s == null:
		return
	var body: String = str(s.get_script_constant_map().get("TEXT_CONFIRM_BODY", ""))
	assert_ne(body, "", "pre-condicao: TEXT_CONFIRM_BODY")
	assert_sem_elo(body, "o aviso da pausa (\"conta para o elo\")")


# --- Menu ------------------------------------------------------------------------------------

func _menu() -> Node:
	var m: Node = spawn_nav(MENU)
	if m == null:
		return null
	for meth: String in ["select_level", "get_level"]:
		if not need_method(m, meth):
			return null
	return m


func test_menu_oferece_so_os_4_niveis_e_nenhum_elo() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(2)
	for level: String in LEVELS:
		assert_not_null(need_button(m, [str(LEVEL_NAMES[level])]), "botao %s" % LEVEL_NAMES[level])
	assert_sem_elo(visible_text(m), "o menu")
	assert_true(has_re(visible_text(m), "dificuldade"), "o titulo da secao e 'Dificuldade'")


func test_menu_lembra_o_nivel_escolhido() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = _menu()
	if m == null:
		return
	m.call(&"select_level", "dificil")
	assert_eq(str(new_store(p).call(&"kiting_level")), "dificil", "escolher grava no save")
	var m2: Node = _menu()
	if m2 == null:
		return
	assert_eq(str(m2.call(&"get_level")), "dificil", "menu novo restaura a escolha")


func test_menu_com_save_antigo_nao_pula_para_o_maior_elo() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "mestre", "history": []}))
	var m: Node = _menu()
	if m == null:
		return
	assert_eq(str(m.call(&"get_level")), "facil", "D-136: sem progressao por elo, o menu abre no padrao")
