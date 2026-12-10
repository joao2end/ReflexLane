extends "res://tests/_support/progress_test.gd"
## Historico de evolucao do elo entre sessoes (backlog #13, D-054: save local
## user://progresso.json com o historico). Contrato: tests/CONTRATO_progressao_historico.md.

const ISO_DATE: String = "^\\d{4}-\\d{2}-\\d{2}t\\d{2}:\\d{2}:\\d{2}"


# --- caminho e formato --------------------------------------------------------

func test_caminho_padrao_e_configuravel() -> void:
	var s: GDScript = store_script()
	if s == null or not need_static(s, "get_default_path") or not need_static(s, "set_default_path"):
		return
	assert_eq(str(s.get_script_constant_map().get("DEFAULT_PATH", "")), "user://progresso.json", "D-054: user://progresso.json")
	assert_eq(str(s.call(&"get_default_path")), "user://progresso.json")
	var p: String = use_tmp_default()
	var st: Object = new_store("")
	if st != null:
		assert_eq(str(st.call(&"get_path")), p, "new(\"\") usa o caminho padrao")
	s.call(&"set_default_path", "")
	assert_eq(str(s.call(&"get_default_path")), "user://progresso.json", "\"\" restaura o padrao")
	var q: String = tmp_path()
	var st2: Object = new_store(q)
	if st2 != null:
		assert_eq(str(st2.call(&"get_path")), q)


func test_append_monta_o_registro() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	var r: Dictionary = kiting_result("prata", "won", 5, 1, 170.0)
	if r.is_empty():
		return
	var rec: Dictionary = st.call(&"append", r) as Dictionary
	assert_true(has_re(str(rec.get("date", "")), ISO_DATE), "data ISO 8601: %s" % rec.get("date"))
	assert_eq(str(rec.get("mode")), "kiting")
	assert_eq(str(rec.get("elo_played")), "prata")
	assert_eq(str(rec.get("rating")), str(r.get("rating")))
	var stats: Dictionary = rec.get("stats", {}) as Dictionary
	assert_eq(str(stats.get("state")), "won")
	assert_eq(int(stats.get("phases_cleared", -1)), 5)
	assert_eq(int(stats.get("restarts", -1)), 1)
	assert_almost_eq(float(stats.get("seconds", -1.0)), 170.0, 0.001)
	var h: Array = st.call(&"history", "kiting") as Array
	assert_eq(h.size(), 1)


func test_append_farm_guarda_as_estatisticas() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	var r: Dictionary = farm_result("ouro", 37, 300.0, 0.62)
	if r.is_empty():
		return
	var rec: Dictionary = st.call(&"append", r) as Dictionary
	var stats: Dictionary = rec.get("stats", {}) as Dictionary
	assert_eq(str(rec.get("mode")), "farm")
	assert_eq(int(stats.get("cs", -1)), 37)
	assert_almost_eq(float(stats.get("cs_per_min", -1.0)), 7.4, 0.001)
	assert_almost_eq(float(stats.get("hp_ratio", -1.0)), 0.62, 0.001)
	assert_almost_eq(float(stats.get("seconds", -1.0)), 300.0, 0.001)


func test_append_ignora_resultado_invalido() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	assert_eq((st.call(&"append", {}) as Dictionary).size(), 0, "vazio nao grava")
	assert_eq((st.call(&"append", {"mode": "kiting"}) as Dictionary).size(), 0, "sem rating nao grava")
	assert_eq((st.call(&"append", {"rating": "ouro"}) as Dictionary).size(), 0, "sem modo nao grava")
	assert_eq((st.call(&"history") as Array).size(), 0)


func test_arquivo_salvo_e_json_no_formato() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"append", kiting_result("bronze", "won", 5, 0, 200.0))
	st.call(&"unlock_elo", "prata")
	var data: Variant = JSON.parse_string(read_raw(p))
	assert_true(data is Dictionary, "o save e um objeto JSON")
	if not (data is Dictionary):
		return
	assert_eq(int((data as Dictionary).get("version", 0)), 1)
	assert_eq(str((data as Dictionary).get("highest_elo")), "prata")
	assert_eq(((data as Dictionary).get("history", []) as Array).size(), 1, "append ja grava (sem chamar save)")


# --- persistencia ------------------------------------------------------------

func test_historico_sobrevive_ao_recarregar() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"append", kiting_result("ferro", "time_up", 1, 0, 300.0))
	st.call(&"append", farm_result("prata", 30, 300.0, 0.8))
	st.call(&"append", kiting_result("ferro", "won", 5, 2, 260.0))
	var again: Object = new_store(p)
	if again == null:
		return
	var all: Array = again.call(&"history", "") as Array
	assert_eq(all.size(), 3, "nova instancia le o mesmo arquivo")
	var k: Array = again.call(&"history", "kiting") as Array
	assert_eq(k.size(), 2, "filtro por modo")
	if k.size() == 2:
		assert_eq(str((k[0] as Dictionary).get("stats", {}).get("state")), "time_up", "mais antigo primeiro")
		assert_eq(str((k[1] as Dictionary).get("stats", {}).get("state")), "won")
	assert_eq((again.call(&"history", "farm") as Array).size(), 1)


func test_le_arquivo_escrito_no_formato_do_contrato() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "ouro", "history": [
		{"date": "2026-12-01T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "prata", "stats": {"state": "time_up"}},
		{"date": "2026-12-02T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "desafiante", "stats": {"state": "won"}},
		{"date": "2026-12-03T10:00:00", "mode": "farm", "elo_played": "ouro", "rating": "esmeralda", "stats": {"cs": 37}},
	]}))
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"highest_elo")), "ouro")
	assert_eq((st.call(&"history", "kiting") as Array).size(), 2)
	assert_eq(ints(st.call(&"rating_indices", "kiting")), [Rules.ELOS.find("prata"), Rules.ELOS.find("desafiante")],
		"serie de evolucao = indice da nota em Rules.ELOS, mais antigo primeiro")
	assert_eq(ints(st.call(&"rating_indices", "farm")), [Rules.ELOS.find("esmeralda")])


func test_recent_mais_novo_primeiro() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	for i: int in 6:
		st.call(&"append", kiting_result("bronze", "time_up", i % 5, 0, 300.0))
	st.call(&"append", farm_result("bronze", 10, 300.0, 1.0))
	var r: Array = st.call(&"recent", "kiting", 3) as Array
	assert_eq(r.size(), 3)
	if r.size() == 3:
		assert_eq(int((r[0] as Dictionary).get("stats", {}).get("phases_cleared", -1)), 0, "o mais novo (i=5 -> 0 fases)")
		assert_eq(int((r[1] as Dictionary).get("stats", {}).get("phases_cleared", -1)), 4)
		assert_eq(int((r[2] as Dictionary).get("stats", {}).get("phases_cleared", -1)), 3)
	assert_eq((st.call(&"recent", "kiting", 50) as Array).size(), 6, "pede mais do que tem: devolve o que tem")
	assert_eq((st.call(&"recent", "farm", 5) as Array).size(), 1)


# --- arquivo ausente / corrompido ---------------------------------------------

func test_arquivo_ausente_comeca_vazio() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq((st.call(&"history") as Array).size(), 0)
	assert_eq(str(st.call(&"highest_elo")), "")
	assert_eq((st.call(&"rating_indices", "kiting") as Array).size(), 0)
	assert_false(FileAccess.file_exists(p), "so ler nao cria arquivo")


func test_arquivos_corrompidos_ou_com_formato_errado_nao_quebram() -> void:
	var bad: Array[String] = [
		"",
		"{ isto nao e json ]]",
		"[1, 2, 3]",
		"42",
		JSON.stringify({"version": 1, "history": "nao e lista"}),
		JSON.stringify({"version": 1, "history": [1, "x", null, {"mode": "kiting"}, {"rating": "ouro"}]}),
	]
	for txt: String in bad:
		var p: String = tmp_path()
		write_raw(p, txt)
		var st: Object = new_store(p)
		if st == null:
			return
		assert_eq((st.call(&"history") as Array).size(), 0, "conteudo invalido = historico vazio: %s" % txt)
		assert_eq(str(st.call(&"highest_elo")), "", "conteudo invalido = sem maior elo: %s" % txt)
		var rec: Dictionary = st.call(&"append", farm_result("ouro", 30, 300.0, 1.0)) as Dictionary
		assert_false(rec.is_empty(), "da para gravar por cima de um save corrompido")
		var again: Object = new_store(p)
		if again != null:
			assert_eq((again.call(&"history") as Array).size(), 1, "o arquivo regravado volta a ser valido")


func test_registros_validos_sobrevivem_ao_lado_de_invalidos() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 1, "history": [
		"lixo",
		{"date": "2026-12-02T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "ouro", "stats": {}},
		{"mode": "farm"},
	]}))
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq((st.call(&"history") as Array).size(), 1, "so o registro valido fica")


# --- tamanho e desempenho -----------------------------------------------------

func test_historico_tem_limite_e_descarta_os_mais_antigos() -> void:
	var s: GDScript = store_script()
	if s == null:
		return
	var max_records: int = int(s.get_script_constant_map().get("MAX_RECORDS", 0))
	assert_gt(max_records, 50, "contrato: const MAX_RECORDS (sugestao 500)")
	assert_lte(max_records, 2000, "D-002: o save precisa continuar pequeno")
	if max_records <= 0 or max_records > 2000:
		return
	var p: String = tmp_path()
	var hist: Array = []
	for i: int in max_records + 5:
		hist.append({"date": "2026-12-01T10:00:00", "mode": "farm", "elo_played": "ouro", "rating": "ouro", "stats": {"cs": i}})
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "history": hist}))
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"append", farm_result("ouro", 9999, 300.0, 1.0))
	var again: Object = new_store(p)
	if again == null:
		return
	var h: Array = again.call(&"history") as Array
	assert_lte(h.size(), max_records, "nunca passa de MAX_RECORDS")
	if h.size() > 0:
		assert_eq(int((h[h.size() - 1] as Dictionary).get("stats", {}).get("cs", -1)), 9999, "o mais novo fica")
		assert_ne(int((h[0] as Dictionary).get("stats", {}).get("cs", -1)), 0, "o mais antigo sai")


func test_append_nao_trava_o_frame() -> void:
	var s: GDScript = store_script()
	if s == null:
		return
	var max_records: int = int(s.get_script_constant_map().get("MAX_RECORDS", 500))
	var p: String = tmp_path()
	var hist: Array = []
	for i: int in max_records:
		hist.append({"date": "2026-12-01T10:00:00", "mode": "kiting", "elo_played": "ouro", "rating": "ouro",
			"stats": {"state": "won", "phases_cleared": 5, "restarts": 1, "seconds": 200.0}})
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "ouro", "history": hist}))
	var st: Object = new_store(p)
	if st == null:
		return
	var r: Dictionary = kiting_result("ouro", "won", 5, 1, 200.0)
	if r.is_empty():
		return
	var times: Array[int] = []
	for i: int in 10:
		var t0: int = Time.get_ticks_usec()
		st.call(&"append", r)
		times.append(Time.get_ticks_usec() - t0)
	times.sort()
	var median_ms: float = float(times[5]) / 1000.0
	assert_lt(median_ms, 8.0, "D-002: append com historico cheio leva %.2f ms (limite 8 ms)" % median_ms)
	assert_lt(read_raw(p).length(), 512 * 1024, "save pequeno (< 512 KB)")


# --- fim da partida grava o historico -----------------------------------------

func test_kiting_encerrado_grava_um_registro() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = kiting_mode("prata", 5)
	if m == null:
		return
	await win_kiting(m)
	await wait_physics_frames(5)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	var st: Object = new_store(p)
	if st == null:
		return
	var h: Array = st.call(&"history", "kiting") as Array
	assert_eq(h.size(), 1, "uma partida = um registro (nao grava a cada frame)")
	if h.size() == 1:
		var rec: Dictionary = h[0] as Dictionary
		assert_eq(str(rec.get("elo_played")), "prata")
		assert_eq(str(rec.get("rating")), str(r.get("rating")))
		assert_eq(str(rec.get("stats", {}).get("state")), "won")
		assert_true(has_re(str(rec.get("date", "")), ISO_DATE))


func test_kiting_tempo_esgotado_tambem_grava() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = kiting_mode("ouro")
	if m == null:
		return
	await time_up_kiting(m)
	var st: Object = new_store(p)
	if st == null:
		return
	var h: Array = st.call(&"history", "kiting") as Array
	assert_eq(h.size(), 1)
	if h.size() == 1:
		assert_eq(str((h[0] as Dictionary).get("stats", {}).get("state")), "time_up")


func test_farm_encerrado_grava_um_registro() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = spawn_nav(FARM, {"elo": "diamante", "first_wave_delay": 0.1, "wave_damage_enabled": false})
	if m == null or not need_method(m, "get_clock") or not need_method(m, "get_result"):
		return
	await wait_physics_frames(3)
	var clock: Object = m.call(&"get_clock") as Object
	clock.call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(5)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	var st: Object = new_store(p)
	if st == null:
		return
	var h: Array = st.call(&"history", "farm") as Array
	assert_eq(h.size(), 1, "Farm encerrado grava um registro")
	if h.size() == 1:
		assert_eq(str((h[0] as Dictionary).get("elo_played")), "diamante")
		assert_eq(str((h[0] as Dictionary).get("rating")), str(r.get("rating")))
	assert_eq(str(st.call(&"highest_elo")), "", "Farm nao promove (contrato atual)")


# --- tela de historico --------------------------------------------------------

func _history_screen() -> Node:
	var s: Node = spawn_nav(HISTORY)
	if s == null:
		return null
	for m: String in ["select_mode", "get_mode", "get_entries", "get_series", "go_to_menu"]:
		if not need_method(s, m):
			return null
	return s


func test_menu_tem_botao_historico() -> void:
	if use_tmp_default() == "":
		return
	var m: Node = spawn_nav(MENU)
	if m == null or not need_method(m, "open_history"):
		return
	var got: Array[Node] = capture(m)
	if not press(m, ["histórico", "historico"]):
		adopt(got)
		return
	assert_eq(got.size(), 1, "Historico emite scene_requested")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, HISTORY)
	var ret: Node = m.call(&"open_history") as Node
	assert_eq(got.size(), 2)
	if got.size() == 2:
		assert_eq(ret, got[1], "open_history() devolve o no do sinal")
	adopt(got)


func test_historico_vazio_mostra_mensagem() -> void:
	if use_tmp_default() == "":
		return
	var s: Node = _history_screen()
	if s == null:
		return
	await wait_physics_frames(2)
	assert_eq(str(s.call(&"get_mode")), "kiting", "modo padrao kiting")
	assert_eq((s.call(&"get_entries") as Array).size(), 0)
	assert_eq((s.call(&"get_series") as Array).size(), 0)
	assert_true(has_re(visible_text(s), "nenhuma"), "mensagem de historico vazio. Texto: %s" % visible_text(s))


func test_historico_mostra_as_ultimas_partidas_do_modo() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var st: Object = new_store(p)
	if st == null:
		return
	var s0: Node = spawn_nav(HISTORY)  # so para ler a constante SHOWN
	if s0 == null:
		return
	var shown: int = int((s0.get_script() as GDScript).get_script_constant_map().get("SHOWN", 0))
	assert_eq(shown, 10, "contrato: SHOWN = 10")
	s0.queue_free()
	if shown <= 0:
		return
	# shown + 2 partidas de kiting: 0..4 fases ciclando; a ultima e desafiante (5 fases, 2 reinicios: 10 - 1 = 9, D-036).
	for i: int in shown + 1:
		st.call(&"append", kiting_result("prata", "time_up", i % 5, 0, 300.0))
	st.call(&"append", kiting_result("prata", "won", 5, 2, 250.0))
	st.call(&"append", farm_result("ouro", 37, 300.0, 0.62))
	var s: Node = _history_screen()
	if s == null:
		return
	await wait_physics_frames(2)
	var entries: Array = s.call(&"get_entries") as Array
	assert_eq(entries.size(), shown, "mostra as ultimas %d" % shown)
	if entries.size() > 0:
		assert_eq(str((entries[0] as Dictionary).get("rating")), "desafiante", "mais novo primeiro")
	var series: Array = s.call(&"get_series") as Array
	assert_eq(ints(series), ints(st.call(&"rating_indices", "kiting")), "serie = evolucao das notas do modo")
	assert_eq(series.size(), shown + 2)
	var txt: String = visible_text(s)
	assert_true(has_re(txt, "grão-mestre"), "mostra o nome de exibicao da nota. Texto: %s" % txt)
	assert_true(has_re(txt, "prata"), "mostra o elo jogado. Texto: %s" % txt)
	assert_false(has_re(txt, "esmeralda"), "lista so o modo escolhido (Farm fora). Texto: %s" % txt)


func test_historico_troca_de_modo_pelos_botoes() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"append", kiting_result("bronze", "won", 5, 0, 150.0))
	st.call(&"append", farm_result("ouro", 37, 300.0, 0.62))
	st.call(&"append", farm_result("ouro", 50, 300.0, 0.7))
	var s: Node = _history_screen()
	if s == null:
		return
	await wait_physics_frames(2)
	if not press(s, ["farm"]):
		return
	await wait_physics_frames(1)
	assert_eq(str(s.call(&"get_mode")), "farm")
	var entries: Array = s.call(&"get_entries") as Array
	assert_eq(entries.size(), 2)
	assert_eq(ints(s.call(&"get_series")), [Rules.ELOS.find("esmeralda"), Rules.ELOS.find("grao_mestre")])
	var txt: String = visible_text(s)
	assert_true(has_re(txt, "esmeralda") and has_re(txt, "grão-mestre"), "lista do Farm. Texto: %s" % txt)
	s.call(&"select_mode", "modo_inexistente")
	assert_eq(str(s.call(&"get_mode")), "farm", "modo desconhecido e ignorado")
	if press(s, ["kiting"]):
		assert_eq(str(s.call(&"get_mode")), "kiting")
		assert_eq((s.call(&"get_entries") as Array).size(), 1)


func test_historico_botao_menu() -> void:
	if use_tmp_default() == "":
		return
	var s: Node = _history_screen()
	if s == null:
		return
	var got: Array[Node] = capture(s)
	if not press(s, ["menu"]):
		return
	assert_eq(got.size(), 1)
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, MENU)
	adopt(got)


func test_historico_reflete_partida_jogada() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = kiting_mode("esmeralda", 5)
	if m == null:
		return
	await win_kiting(m)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	var s: Node = _history_screen()
	if s == null:
		return
	await wait_physics_frames(2)
	var entries: Array = s.call(&"get_entries") as Array
	assert_eq(entries.size(), 1, "a partida recem-jogada aparece no historico")
	if entries.size() == 1:
		assert_eq(str((entries[0] as Dictionary).get("rating")), str(r.get("rating")))
