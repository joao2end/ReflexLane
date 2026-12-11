extends "res://tests/_support/progress_test.gd"
## D-094: duracao do treino do Kiting escolhida no menu, salva, repassada ao modo,
## gravada no resultado/historico. Contrato: tests/CONTRATO_duracao_kiting.md.

const RUN: String = "res://src/modes/kiting/kiting_run.gd"
const MINUTES: Array = [1, 2, 3, 5, 10]


func _menu() -> Node:
	var m: Node = spawn_nav(MENU)
	if m == null:
		return null
	for meth: String in ["select_mode", "select_duration", "get_duration", "start"]:
		if not need_method(m, meth):
			return null
	return m


func _dur_button(root: Node, minutes: int) -> Button:
	return need_button(root, ["%d min" % minutes])


func _store_minutes(path: String) -> int:
	var st: Object = new_store(path)
	if st == null or not need_method(st, "kiting_minutes"):
		return -1
	return int(st.call(&"kiting_minutes"))


# --- ProgressStore ------------------------------------------------------------

func test_store_padrao_5_minutos() -> void:
	var st: Object = new_store(tmp_path())
	if st == null or not need_method(st, "kiting_minutes"):
		return
	assert_eq(int(st.call(&"kiting_minutes")), 5, "sem save: 5 min")


func test_store_grava_e_recarrega_a_duracao() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null or not need_method(st, "set_kiting_minutes"):
		return
	assert_true(bool(st.call(&"set_kiting_minutes", 2)))
	assert_eq(_store_minutes(p), 2, "nova instancia, mesmo arquivo")
	var data: Variant = JSON.parse_string(read_raw(p))
	assert_true(data is Dictionary and int((data as Dictionary).get("kiting_minutes", 0)) == 2, "chave kiting_minutes no JSON")


func test_store_ignora_duracao_fora_da_lista() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null or not need_method(st, "set_kiting_minutes"):
		return
	st.call(&"set_kiting_minutes", 3)
	for bad: int in [0, 4, 7, 60, -5]:
		assert_false(bool(st.call(&"set_kiting_minutes", bad)), "%d nao e opcao" % bad)
	assert_eq(_store_minutes(p), 3)


func test_store_le_formato_escrito_a_mao_e_ignora_invalido() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "kiting_minutes": 10, "history": []}))
	assert_eq(_store_minutes(p), 10)
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "kiting_minutes": 7, "history": []}))
	assert_eq(_store_minutes(p), 5, "valor invalido = 5")
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "kiting_minutes": "dois", "history": []}))
	assert_eq(_store_minutes(p), 5, "tipo errado = 5")
	write_raw(p, "{lixo")
	assert_eq(_store_minutes(p), 5, "save corrompido = 5")


func test_duracao_convive_com_historico_e_maior_elo() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null or not need_method(st, "set_kiting_minutes"):
		return
	st.call(&"set_kiting_minutes", 2)
	st.call(&"append", kiting_result("bronze", "time_up", 1, 0, 120.0))
	st.call(&"unlock_elo", "prata")
	var again: Object = new_store(p)
	assert_eq(int(again.call(&"kiting_minutes")), 2, "append/unlock nao apagam a duracao")
	assert_eq((again.call(&"history", "") as Array).size(), 1)
	assert_eq(str(again.call(&"highest_elo")), "prata")
	again.call(&"set_kiting_minutes", 10)
	var third: Object = new_store(p)
	assert_eq((third.call(&"history", "") as Array).size(), 1, "mudar a duracao nao apaga o historico")
	assert_eq(str(third.call(&"highest_elo")), "prata")


# --- Menu ---------------------------------------------------------------------

func test_menu_padrao_5_min_e_so_as_5_opcoes() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	assert_eq(int(m.call(&"get_duration")), 5, "padrao 5 min")
	for mins: int in MINUTES:
		assert_true(is_active(_dur_button(m, mins)), "botao %d min no Kiting" % mins)
	m.call(&"select_duration", 4)
	assert_eq(int(m.call(&"get_duration")), 5, "4 min nao existe: ignorado")
	m.call(&"select_duration", 20)
	assert_eq(int(m.call(&"get_duration")), 5)


func test_menu_select_duration_e_botoes() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	for mins: int in MINUTES:
		m.call(&"select_duration", mins)
		assert_eq(int(m.call(&"get_duration")), mins)
	var b: Button = _dur_button(m, 2)
	if b == null:
		return
	b.pressed.emit()
	assert_eq(int(m.call(&"get_duration")), 2, "botao faz o mesmo que select_duration")
	assert_true(_dur_button(m, 2).button_pressed, "botao escolhido fica marcado")
	assert_false(_dur_button(m, 5).button_pressed)


func test_menu_so_mostra_duracao_com_kiting() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	m.call(&"select_mode", "reflexo")
	assert_false(is_active(find_button(m, ["2 min"])), "Reflexo: sem escolha de duracao (D-094 so vale para o Kiting)")
	m.call(&"select_mode", "kiting")
	assert_true(is_active(find_button(m, ["2 min"])))


func test_menu_duracao_persiste_e_volta_na_proxima_vez() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = _menu()
	if m == null:
		return
	m.call(&"select_duration", 2)
	assert_eq(_store_minutes(p), 2, "escolher grava no save")
	var m2: Node = _menu()
	if m2 == null:
		return
	assert_eq(int(m2.call(&"get_duration")), 2, "menu novo restaura a escolha")


func test_menu_escolher_duracao_nao_muda_elo_nem_historico() -> void:
	var p: String = use_tmp_default()
	if p == "" or not seed_highest(p, "ouro"):
		return
	var m: Node = _menu()
	if m == null:
		return
	m.call(&"select_duration", 10)
	assert_eq(str(m.call(&"get_elo")), "ouro")
	assert_eq(str(new_store(p).call(&"highest_elo")), "ouro", "maior elo preservado")


func test_menu_start_passa_a_duracao_ao_kiting() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	var got: Array[Node] = capture(m)
	m.call(&"select_mode", "kiting")
	m.call(&"select_duration", 2)
	var node: Node = m.call(&"start") as Node
	adopt(got, true)
	if node == null:
		fail_test("start() devolveu null")
		return
	if not need_method(node, "get_run"):
		return
	assert_almost_eq(float((node.call(&"get_run") as Object).get("clock").get("duration")), 120.0, 0.001,
		"o relogio do Kiting dura 2 min")


func test_menu_start_5_min_por_padrao() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	var got: Array[Node] = capture(m)
	var node: Node = m.call(&"start") as Node
	adopt(got, true)
	if node == null or not need_method(node, "get_run"):
		return
	assert_almost_eq(float((node.call(&"get_run") as Object).get("clock").get("duration")), Rules.MAX_MATCH_SECONDS, 0.001)


func test_menu_start_reflexo_continua_5_min() -> void:
	use_tmp_default()
	var m: Node = _menu()
	if m == null:
		return
	var got: Array[Node] = capture(m)
	m.call(&"select_duration", 2)
	m.call(&"select_mode", "reflexo")
	var node: Node = m.call(&"start") as Node
	adopt(got, true)
	if node == null or not need_method(node, "get_clock"):
		return
	assert_almost_eq(float((node.call(&"get_clock") as Object).get("duration")), Rules.MAX_MATCH_SECONDS, 0.001,
		"Reflexo nao muda")


# --- Flow / modo --------------------------------------------------------------

func test_flow_repassa_duration_s_ao_kiting() -> void:
	use_tmp_default()
	var n: Node = Flow.build_mode("kiting", "bronze", {"duration_s": 600.0})
	if n == null:
		fail_test("build_mode devolveu null")
		return
	add_child_autofree(n)
	n.set("auto_navigate", false)
	assert_almost_eq(float((n.call(&"get_run") as Object).get("clock").get("duration")), 600.0, 0.001)
	assert_almost_eq(float(n.call(&"get_duration_s")), 600.0, 0.001, "o modo expoe get_duration_s()")


func test_kiting_sem_duration_s_dura_5_min() -> void:
	use_tmp_default()
	var m: Node = kiting_mode("bronze")
	if m == null:
		return
	assert_almost_eq(float((m.call(&"get_run") as Object).get("clock").get("duration")), 300.0, 0.001)


func test_kiting_run_aceita_duracao() -> void:
	var s: GDScript = need_script(RUN)
	if s == null:
		return
	var r: Object = s.new("bronze", 1, 120.0)
	assert_almost_eq(float(r.get("clock").get("duration")), 120.0, 0.001, "KitingRun.new(elo, fase, duration_s)")
	r.call(&"tick", 119.0)
	assert_eq(str(r.get("state")), "running")
	r.call(&"tick", 2.0)
	assert_eq(str(r.get("state")), "time_up", "acaba na duracao escolhida")
	var d: Object = s.new("bronze")
	assert_almost_eq(float(d.get("clock").get("duration")), 300.0, 0.001, "padrao 300")


func test_kiting_termina_na_duracao_e_resultado_registra() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = spawn_nav(KITING, {"elo": "bronze", "duration_s": 120.0})
	if m == null:
		return
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	run.call(&"tick", 100.0)
	await wait_physics_frames(2)
	assert_eq((m.call(&"get_result") as Dictionary).size(), 0, "aos 100 s de 120 ainda roda")
	run.call(&"tick", 25.0)
	await wait_physics_frames(3)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("state", "")), "time_up")
	assert_almost_eq(float(r.get("duration_s", -1.0)), 120.0, 0.001)
	assert_almost_eq(float(r.get("seconds", -1.0)), 120.0, 1.5)
	assert_eq(str(r.get("rating", "")), str(need_script("res://src/core/elo_score.gd").call(&"rate_kiting", 0, 0, 120.0, 120.0)))
	var rec: Array = new_store(p).call(&"history", "kiting") as Array
	assert_eq(rec.size(), 1)
	if rec.size() == 1:
		assert_almost_eq(float(((rec[0] as Dictionary).get("stats", {}) as Dictionary).get("duration_s", -1.0)), 120.0, 0.001,
			"o historico guarda a duracao")


func test_resultado_5_min_registra_300() -> void:
	use_tmp_default()
	var m: Node = kiting_mode("bronze")
	if m == null:
		return
	await time_up_kiting(m)
	assert_almost_eq(float((m.call(&"get_result") as Dictionary).get("duration_s", -1.0)), 300.0, 0.001)


# --- Telas --------------------------------------------------------------------

func test_tela_de_resultado_mostra_a_duracao() -> void:
	use_tmp_default()
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return
	for mins: int in [2, 10]:
		var res: Dictionary = mr.call(&"kiting", "bronze", "time_up", 1, 0, float(mins) * 60.0, float(mins) * 60.0) as Dictionary
		var scr: Node = spawn_nav(RESULT, null, res)
		if scr == null:
			return
		var text: String = visible_text(scr)
		assert_true(has_re(text, "(^|[^0-9])%d min" % mins), "resultado mostra '%d min'\n%s" % [mins, text])
		assert_true(has_re(text, "dura[cç][aã]o"), "legenda 'Duração'")


func test_jogar_de_novo_e_proximo_elo_mantem_a_duracao() -> void:
	use_tmp_default()
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return
	var res: Dictionary = mr.call(&"kiting", "bronze", "won", 5, 0, 60.0, 120.0) as Dictionary
	var scr: Node = spawn_nav(RESULT, null, res)
	if scr == null:
		return
	var got: Array[Node] = capture(scr)
	scr.call(&"play_again")
	scr.call(&"next_elo")
	adopt(got, true)
	assert_eq(got.size(), 2)
	for n: Node in got:
		if n != null and n.has_method(&"get_run"):
			assert_almost_eq(float((n.call(&"get_run") as Object).get("clock").get("duration")), 120.0, 0.001,
				"mesma duracao no proximo treino")


func test_historico_mostra_a_duracao_e_assume_5_min_no_save_antigo() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "history": [
		{"date": "2026-12-01T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "prata",
			"stats": {"state": "time_up", "phases_cleared": 1, "restarts": 0, "seconds": 300.0}},
		{"date": "2026-12-02T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "ouro",
			"stats": {"state": "time_up", "phases_cleared": 1, "restarts": 2, "seconds": 120.0, "duration_s": 120.0}},
		{"date": "2026-12-03T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "ouro",
			"stats": {"state": "time_up", "phases_cleared": 5, "restarts": 10, "seconds": 600.0, "duration_s": 600.0}},
	]}))
	var h: Node = spawn_nav(HISTORY)
	if h == null:
		return
	var text: String = visible_text(h)
	assert_true(has_re(text, "(^|[^0-9])2 min"), "linha de 2 min\n" + text)
	assert_true(has_re(text, "(^|[^0-9])10 min"), "linha de 10 min")
	assert_true(has_re(text, "(^|[^0-9])5 min"), "registro antigo sem duracao = 5 min")


# --- Balanceamento ------------------------------------------------------------

func test_simulacao_de_balanceamento_continua_em_5_min() -> void:
	assert_eq(Rules.MAX_MATCH_SECONDS, 300.0)
	var src: String = FileAccess.get_file_as_string("res://src/sim/balance_runner.gd")
	assert_false(src.contains("duration_s"), "o BalanceRunner nao recebe duracao: usa o padrao de 5 min")
	assert_true(src.contains("MAX_MATCH_SECONDS"))
