extends "res://tests/_support/progress_test.gd"
## D-096: submodos do Kiting (Misto, Range, Melee, Survivor) no menu, salvos, repassados
## ao modo; Range so com atiradores, Melee so corpo a corpo, Misto identico ao de hoje;
## o resultado/historico registram o submodo. O Survivor tem o proprio arquivo
## (test_survivor.gd). Contrato: tests/CONTRATO_submodos_kiting.md.

const RUN: String = "res://src/modes/kiting/kiting_run.gd"
const SUBMODES: Array = ["misto", "range", "melee", "survivor"]
const SUBMODE_BUTTONS: Dictionary = {"misto": "Misto", "range": "Range", "melee": "Melee", "survivor": "Survivor"}
## Kiting de hoje nas fases 1 e 2 (D-024/D-030). D-105: as fases 3-5 do Misto ganham o Gosmento e o
## Atordoador (composicao em dados, tests/submodos/test_composicao_d105.gd).
const MISTO_TYPES_1_2: Array = [
	["melee"],
	["melee", "melee"],
]
## D-105: tipos de distancia do Range (atirador, Gosmento, Atordoador).
const RANGED_TYPES: Array = ["ranged", "goo", "stunner"]


func _menu() -> Node:
	var m: Node = spawn_nav(MENU)
	if m == null:
		return null
	for meth: String in ["select_mode", "select_submode", "get_submode", "start"]:
		if not need_method(m, meth):
			return null
	return m


func _store_submode(path: String) -> String:
	var st: Object = new_store(path)
	if st == null or not need_method(st, "kiting_submode"):
		return "?"
	return str(st.call(&"kiting_submode"))


func _start(m: Node) -> Node:
	var got: Array[Node] = capture(m)
	var node: Node = m.call(&"start") as Node
	adopt(got, true)
	if node == null:
		fail_test("start() devolveu null")
	return node


func _enemy_types(mode: Node) -> Array:
	var out: Array = []
	for e: Variant in (mode.call(&"get_enemies") as Array):
		out.append(str((e as Object).get("enemy_type")))
	out.sort()
	return out


func _sorted(a: Array) -> Array:
	var b: Array = a.duplicate()
	b.sort()
	return b


func _kiting_mode_sub(elo: String, phase: int, submode: Variant) -> Node:
	var cfg: Dictionary = {"elo": elo, "phase": phase}
	if submode != null:
		cfg["submode"] = submode
	var m: Node = spawn_nav(KITING, cfg)
	if m == null:
		return null
	for meth: String in ["get_enemies", "get_run", "get_result", "get_submode"]:
		if not need_method(m, meth):
			return null
	return m


func _kiting_result_sub(state: String, phases: int, restarts: int, seconds: float, duration_s: float,
		submode: String) -> Dictionary:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return {}
	return mr.call(&"kiting", "bronze", state, phases, restarts, seconds, duration_s, submode) as Dictionary


# --- ProgressStore ------------------------------------------------------------

func test_store_submodo_padrao_misto() -> void:
	var st: Object = new_store(tmp_path())
	if st == null or not need_method(st, "kiting_submode"):
		return
	assert_eq(str(st.call(&"kiting_submode")), "misto", "sem save: Misto")


func test_store_grava_e_recarrega_o_submodo() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null or not need_method(st, "set_kiting_submode"):
		return
	for id: String in SUBMODES:
		assert_true(bool(st.call(&"set_kiting_submode", id)), "%s e um submodo" % id)
		assert_eq(_store_submode(p), id, "nova instancia, mesmo arquivo (%s)" % id)
	st.call(&"set_kiting_submode", "range")
	var data: Variant = JSON.parse_string(read_raw(p))
	assert_true(data is Dictionary and str((data as Dictionary).get("kiting_submode", "")) == "range",
		"chave kiting_submode no JSON: %s" % read_raw(p))


func test_store_ignora_submodo_invalido() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null or not need_method(st, "set_kiting_submode"):
		return
	st.call(&"set_kiting_submode", "melee")
	for bad: String in ["", "Range", "farm", "reflexo", "survival"]:
		assert_false(bool(st.call(&"set_kiting_submode", bad)), "'%s' nao e submodo" % bad)
	assert_eq(_store_submode(p), "melee")
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "kiting_submode": "farm", "history": []}))
	assert_eq(_store_submode(p), "misto", "valor invalido no arquivo = misto")
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "kiting_submode": 3, "history": []}))
	assert_eq(_store_submode(p), "misto", "tipo errado = misto")
	write_raw(p, "{lixo")
	assert_eq(_store_submode(p), "misto", "save corrompido = misto")


func test_submodo_convive_com_historico_elo_e_duracao() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null or not need_method(st, "set_kiting_submode") or not need_method(st, "set_kiting_minutes"):
		return
	st.call(&"set_kiting_submode", "range")
	st.call(&"set_kiting_minutes", 2)
	st.call(&"append", kiting_result("bronze", "time_up", 1, 0, 120.0))
	st.call(&"unlock_elo", "prata")
	var again: Object = new_store(p)
	assert_eq(str(again.call(&"kiting_submode")), "range", "append/unlock nao apagam o submodo")
	assert_eq(int(again.call(&"kiting_minutes")), 2, "submodo nao apaga a duracao")
	assert_eq((again.call(&"history", "") as Array).size(), 1)
	assert_eq(str(again.call(&"highest_elo")), "prata")
	again.call(&"set_kiting_submode", "melee")
	var third: Object = new_store(p)
	assert_eq((third.call(&"history", "") as Array).size(), 1, "mudar o submodo nao apaga o historico")
	assert_eq(int(third.call(&"kiting_minutes")), 2)


# --- Menu ---------------------------------------------------------------------

func test_menu_padrao_misto_e_botoes_dos_4_submodos() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	assert_eq(str(m.call(&"get_submode")), "misto", "padrao Misto")
	for id: String in SUBMODES:
		assert_true(is_active(need_button(m, [SUBMODE_BUTTONS[id]])), "botao %s com o Kiting" % SUBMODE_BUTTONS[id])
	assert_true(need_button(m, ["Misto"]) != null and need_button(m, ["Misto"]).button_pressed, "Misto marcado")
	for bad: String in ["", "farm", "Range", "reflexo"]:
		m.call(&"select_submode", bad)
		assert_eq(str(m.call(&"get_submode")), "misto", "'%s' ignorado" % bad)


func test_menu_select_submode_e_botoes() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	for id: String in SUBMODES:
		m.call(&"select_submode", id)
		assert_eq(str(m.call(&"get_submode")), id)
	var b: Button = need_button(m, ["Melee"])
	if b == null:
		return
	b.pressed.emit()
	assert_eq(str(m.call(&"get_submode")), "melee", "botao faz o mesmo que select_submode")
	assert_true(need_button(m, ["Melee"]).button_pressed, "botao escolhido fica marcado")
	assert_false(need_button(m, ["Misto"]).button_pressed)
	assert_true(need_button(m, ["Melee"]).button_group != null, "submodos num ButtonGroup")
	if need_button(m, ["Melee"]).button_group != null and find_button(m, ["Bronze"]) != null:
		assert_ne(need_button(m, ["Melee"]).button_group, find_button(m, ["Bronze"]).button_group,
			"ButtonGroup proprio (nao o dos elos)")


func test_menu_so_mostra_submodos_com_kiting() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	m.call(&"select_mode", "reflexo")
	for id: String in SUBMODES:
		assert_false(is_active(find_button(m, [SUBMODE_BUTTONS[id]])), "Reflexo: sem botao %s" % SUBMODE_BUTTONS[id])
	m.call(&"select_mode", "kiting")
	for id: String in SUBMODES:
		assert_true(is_active(find_button(m, [SUBMODE_BUTTONS[id]])), "Kiting: botao %s" % SUBMODE_BUTTONS[id])


func test_menu_survivor_esconde_duracao_e_elo() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	m.call(&"select_mode", "kiting")
	m.call(&"select_submode", "survivor")
	for mins: int in [1, 2, 3, 5, 10]:
		assert_false(is_active(find_button(m, ["%d min" % mins])), "Survivor nao tem duracao (%d min escondido)" % mins)
	for elo: String in Rules.ELOS:
		assert_false(is_active(find_button(m, [ELO_NAMES[elo]])), "Survivor nao tem elo (%s escondido)" % ELO_NAMES[elo])
	assert_true(is_active(find_button(m, ["Jogar"])), "Jogar continua")
	for id: String in ["misto", "range", "melee"]:
		m.call(&"select_submode", id)
		assert_true(is_active(find_button(m, ["2 min"])), "%s: duracao de volta" % id)
		assert_true(is_active(find_button(m, ["Bronze"])), "%s: elos de volta" % id)


func test_menu_submodo_persiste_e_volta_na_proxima_vez() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = _menu()
	if m == null:
		return
	m.call(&"select_submode", "range")
	assert_eq(_store_submode(p), "range", "escolher grava no save")
	var m2: Node = _menu()
	if m2 == null:
		return
	assert_eq(str(m2.call(&"get_submode")), "range", "menu novo restaura a escolha")
	m2.call(&"select_submode", "survivor")
	var m3: Node = _menu()
	if m3 == null:
		return
	assert_eq(str(m3.call(&"get_submode")), "survivor")
	assert_false(is_active(find_button(m3, ["Bronze"])), "menu aberto direto no Survivor ja esconde os elos")


func test_menu_escolher_submodo_nao_muda_elo_nem_duracao() -> void:
	var p: String = use_tmp_default()
	if p == "" or not seed_highest(p, "ouro"):
		return
	var m: Node = _menu()
	if m == null or not need_method(m, "select_duration") or not need_method(m, "get_duration"):
		return
	m.call(&"select_duration", 2)
	m.call(&"select_submode", "melee")
	m.call(&"select_submode", "survivor")
	m.call(&"select_submode", "range")
	assert_eq(str(m.call(&"get_elo")), "ouro")
	assert_eq(int(m.call(&"get_duration")), 2)
	assert_eq(str(new_store(p).call(&"highest_elo")), "ouro", "maior elo preservado")


func test_menu_start_passa_o_submodo_ao_kiting() -> void:
	use_tmp_default()
	for id: String in ["misto", "range", "melee"]:
		var m: Node = _menu()
		if m == null or not need_method(m, "select_duration"):
			return
		m.call(&"select_mode", "kiting")
		m.call(&"select_submode", id)
		m.call(&"select_duration", 2)
		var node: Node = _start(m)
		if node == null or not need_method(node, "get_submode") or not need_method(node, "get_run"):
			return
		assert_eq(str(node.call(&"get_submode")), id, "o modo recebe o submodo %s" % id)
		assert_almost_eq(float((node.call(&"get_run") as Object).get("clock").get("duration")), 120.0, 0.001,
			"%s: a duracao continua sendo repassada" % id)


func test_menu_start_survivor_sem_duracao() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null or not need_method(m, "select_duration"):
		return
	m.call(&"select_duration", 1)
	m.call(&"select_submode", "survivor")
	var node: Node = _start(m)
	if node == null or not need_method(node, "get_submode"):
		return
	assert_eq(str(node.call(&"get_submode")), "survivor")
	if node.has_method(&"get_duration_s"):
		assert_ne(float(node.call(&"get_duration_s")), 60.0, "Survivor nao usa a duracao escolhida")


func test_menu_start_reflexo_ignora_submodo() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	m.call(&"select_submode", "range")
	m.call(&"select_mode", "reflexo")
	var node: Node = _start(m)
	if node == null:
		return
	assert_false(node.has_method(&"get_submode") and str(node.call(&"get_submode")) == "range",
		"o Reflexo nao tem submodo")


# --- KitingRun ----------------------------------------------------------------

func test_misto_fases_1_e_2_identicas_e_padrao_e_misto() -> void:
	var s: GDScript = need_script(RUN)
	if s == null:
		return
	for p: int in range(1, 3):
		assert_eq(Array(s.call(&"enemy_types_for_phase", p)), MISTO_TYPES_1_2[p - 1], "padrao, fase %d (guarda)" % p)
		assert_eq(Array(s.call(&"enemy_types_for_phase", p, "misto")), MISTO_TYPES_1_2[p - 1], "misto, fase %d" % p)
	for p: int in range(1, 6):
		assert_eq(Array(s.call(&"enemy_types_for_phase", p)), Array(s.call(&"enemy_types_for_phase", p, "misto")),
			"sem submodo = Misto, fase %d" % p)


func test_range_so_distancia_e_melee_so_corpo_a_corpo() -> void:
	var s: GDScript = need_script(RUN)
	if s == null:
		return
	for p: int in range(1, 6):
		var r: Array = Array(s.call(&"enemy_types_for_phase", p, "range"))
		var me: Array = Array(s.call(&"enemy_types_for_phase", p, "melee"))
		assert_eq(r.size(), p, "Range fase %d: %d inimigos (D-024)" % [p, p])
		assert_eq(me.size(), p, "Melee fase %d: %d inimigos (D-024)" % [p, p])
		for t: Variant in r:
			assert_has(RANGED_TYPES, str(t), "Range fase %d: so inimigos de distancia %s (D-105)" % [p, r])
		assert_true(r.has("ranged"), "Range fase %d: pelo menos um atirador %s" % [p, r])
		for t: Variant in me:
			assert_eq(str(t), "melee", "Melee fase %d: so corpo a corpo %s" % [p, me])


func test_kiting_run_guarda_o_submodo() -> void:
	var s: GDScript = need_script(RUN)
	if s == null:
		return
	var r: Object = s.new("bronze", 1, 300.0, "range")
	if not need_prop(r, "submode"):
		return
	assert_eq(str(r.get("submode")), "range")
	assert_eq(str(s.new("bronze").get("submode")), "misto", "padrao misto")


# --- Modo ---------------------------------------------------------------------

func test_modo_sem_submodo_e_misto() -> void:
	use_tmp_default()
	var m: Node = _kiting_mode_sub("bronze", 5, null)
	if m == null:
		return
	await wait_physics_frames(2)
	assert_eq(str(m.call(&"get_submode")), "misto")
	var s: GDScript = need_script(RUN)
	assert_eq(_enemy_types(m), _sorted(Array(s.call(&"enemy_types_for_phase", 5, "misto"))), "fase 5 do Misto (D-105: dos dados)")


func test_modo_submodo_invalido_vira_misto() -> void:
	use_tmp_default()
	var m: Node = _kiting_mode_sub("bronze", 4, "farm")
	if m == null:
		return
	await wait_physics_frames(2)
	assert_eq(str(m.call(&"get_submode")), "misto")
	var s: GDScript = need_script(RUN)
	assert_eq(_enemy_types(m), _sorted(Array(s.call(&"enemy_types_for_phase", 4, "misto"))))


func test_modo_range_so_distancia_em_todas_as_fases() -> void:
	use_tmp_default()
	for p: int in [1, 3, 5]:
		var m: Node = _kiting_mode_sub("prata", p, "range")
		if m == null:
			return
		await wait_physics_frames(2)
		assert_eq(str(m.call(&"get_submode")), "range")
		var types: Array = _enemy_types(m)
		assert_eq(types.size(), p, "Range fase %d" % p)
		var s: GDScript = need_script(RUN)
		assert_eq(types, _sorted(Array(s.call(&"enemy_types_for_phase", p, "range"))), "Range fase %d: tipos dos dados" % p)
		for t: Variant in types:
			assert_has(RANGED_TYPES, str(t), "Range fase %d: %s (D-105)" % [p, types])
		for e: Variant in (m.call(&"get_enemies") as Array):
			if str((e as Object).get("enemy_type")) == "ranged":
				assert_true(e is KitingShooter, "Range: o atirador e um KitingShooter")


func test_modo_melee_so_corpo_a_corpo_em_todas_as_fases() -> void:
	use_tmp_default()
	for p: int in [1, 3, 5]:
		var m: Node = _kiting_mode_sub("prata", p, "melee")
		if m == null:
			return
		await wait_physics_frames(2)
		assert_eq(str(m.call(&"get_submode")), "melee")
		var types: Array = _enemy_types(m)
		assert_eq(types.size(), p, "Melee fase %d" % p)
		for t: Variant in types:
			assert_eq(str(t), "melee", "Melee fase %d: %s" % [p, types])
		for e: Variant in (m.call(&"get_enemies") as Array):
			assert_false(e is KitingShooter, "Melee: nenhum atirador")


func test_modo_range_reinicio_de_fase_mantem_os_atiradores() -> void:
	use_tmp_default()
	var m: Node = _kiting_mode_sub("bronze", 3, "range")
	if m == null:
		return
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	run.call(&"on_player_hit", "projectile")
	await wait_physics_frames(3)
	assert_eq(int(run.get("phase_restarts")), 1, "Range continua reiniciando a fase (D-023)")
	var s: GDScript = need_script(RUN)
	assert_eq(_enemy_types(m), _sorted(Array(s.call(&"enemy_types_for_phase", 3, "range"))),
		"reinicio volta com os mesmos inimigos de distancia")


func test_modo_melee_proxima_fase_continua_so_corpo_a_corpo() -> void:
	use_tmp_default()
	var m: Node = _kiting_mode_sub("bronze", 2, "melee")
	if m == null:
		return
	await wait_physics_frames(3)
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		(e as Node).call(&"take_damage", 1.0e6, true)
	var run: Object = m.call(&"get_run") as Object
	await wait_until(func() -> bool: return int(run.get("phase")) == 3 and (m.call(&"get_enemies") as Array).size() == 3, 4.0)
	assert_eq(int(run.get("phase")), 3)
	assert_eq(_enemy_types(m), ["melee", "melee", "melee"], "fase 3 do Melee sem atiradores")


func test_resultado_do_modo_registra_o_submodo() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	for id: String in ["range", "melee", "misto"]:
		var m: Node = _kiting_mode_sub("bronze", 1, id)
		if m == null:
			return
		await time_up_kiting(m)
		var r: Dictionary = m.call(&"get_result") as Dictionary
		assert_eq(str(r.get("submode", "")), id, "resultado de %s leva o submodo" % id)
		assert_true(r.has("rating"), "%s tem nota por elo" % id)
	var hist: Array = new_store(p).call(&"history", "kiting") as Array
	assert_eq(hist.size(), 3)
	var subs: Array = []
	for rec: Variant in hist:
		subs.append(str(((rec as Dictionary).get("stats", {}) as Dictionary).get("submode", "")))
	assert_eq(subs, ["range", "melee", "misto"], "o historico guarda o submodo de cada partida")


# --- MatchResult / telas --------------------------------------------------------

func test_match_result_kiting_com_submodo() -> void:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return
	var plain: Dictionary = mr.call(&"kiting", "bronze", "time_up", 2, 1, 300.0) as Dictionary
	assert_eq(str(plain.get("submode", "")), "misto", "sem submodo = misto")
	for id: String in ["range", "melee"]:
		var r: Dictionary = _kiting_result_sub("time_up", 2, 1, 300.0, 300.0, id)
		assert_eq(str(r.get("submode", "")), id)
		assert_eq(str(r.get("rating", "")), str(plain.get("rating", "?")), "a nota nao depende do submodo")
		assert_eq(str(r.get("mode", "")), "kiting")


func test_tela_de_resultado_mostra_o_submodo() -> void:
	use_tmp_default()
	for id: String in ["range", "melee"]:
		var scr: Node = spawn_nav(RESULT, null, _kiting_result_sub("time_up", 2, 1, 300.0, 300.0, id))
		if scr == null:
			return
		var text: String = visible_text(scr)
		assert_true(has_re(text, SUBMODE_BUTTONS[id].to_lower()), "resultado mostra '%s'\n%s" % [SUBMODE_BUTTONS[id], text])
		assert_true(has_re(text, "seu elo"), "%s continua com nota por elo" % id)


func test_jogar_de_novo_e_proximo_elo_mantem_o_submodo() -> void:
	use_tmp_default()
	var res: Dictionary = _kiting_result_sub("won", 5, 0, 100.0, 120.0, "melee")
	var scr: Node = spawn_nav(RESULT, null, res)
	if scr == null:
		return
	var got: Array[Node] = capture(scr)
	scr.call(&"play_again")
	scr.call(&"next_elo")
	adopt(got, true)
	assert_eq(got.size(), 2)
	for n: Node in got:
		if n == null or not need_method(n, "get_submode"):
			continue
		assert_eq(str(n.call(&"get_submode")), "melee", "mesmo submodo no proximo treino")
		assert_almost_eq(float((n.call(&"get_run") as Object).get("clock").get("duration")), 120.0, 0.001,
			"e a mesma duracao (D-094)")


func test_historico_mostra_o_submodo() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "history": [
		{"date": "2026-12-01T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "prata",
			"stats": {"state": "time_up", "phases_cleared": 1, "restarts": 0, "seconds": 300.0}},
		{"date": "2026-12-02T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "ouro",
			"stats": {"state": "time_up", "phases_cleared": 2, "restarts": 0, "seconds": 300.0, "duration_s": 300.0,
				"submode": "range"}},
		{"date": "2026-12-03T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "ouro",
			"stats": {"state": "time_up", "phases_cleared": 2, "restarts": 0, "seconds": 300.0, "duration_s": 300.0,
				"submode": "melee"}},
	]}))
	var h: Node = spawn_nav(HISTORY)
	if h == null:
		return
	var text: String = visible_text(h)
	assert_true(has_re(text, "range"), "linha do Range\n" + text)
	assert_true(has_re(text, "melee"), "linha do Melee\n" + text)
	assert_eq(ints(h.call(&"get_series")).size(), 3, "Range/Melee entram na evolucao da nota")
