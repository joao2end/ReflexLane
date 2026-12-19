extends "res://tests/_support/progress_test.gd"
## Historico entre sessoes (backlog #13, D-054: save local user://progresso.json; D-136: guarda o
## nivel jogado, sem nota de elo, e le saves antigos). Contrato: tests/CONTRATO_progressao_historico.md.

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
	var r: Dictionary = kiting_result("facil", "won", 5, 1, 170.0)
	if r.is_empty():
		return
	var rec: Dictionary = st.call(&"append", r) as Dictionary
	assert_true(has_re(str(rec.get("date", "")), ISO_DATE), "data ISO 8601: %s" % rec.get("date"))
	assert_eq(str(rec.get("mode")), "kiting")
	assert_eq(str(rec.get("level_played")), "facil", "D-136: o registro guarda o nivel")
	assert_false(rec.has("rating"), "D-136: sem nota de elo no registro")
	assert_false(rec.has("elo_played"), "D-136: sem elo no registro")
	assert_eq(str(st.call(&"level_of", rec)), "facil")
	var stats: Dictionary = rec.get("stats", {}) as Dictionary
	assert_eq(str(stats.get("state")), "won")
	assert_eq(int(stats.get("phases_cleared", -1)), 5)
	assert_eq(int(stats.get("restarts", -1)), 1)
	assert_almost_eq(float(stats.get("seconds", -1.0)), 170.0, 0.001)
	var h: Array = st.call(&"history", "kiting") as Array
	assert_eq(h.size(), 1)


## D-114: registro de um modo removido (o Reflexo) continua sendo gravado e lido como antes.
func test_append_de_modo_removido_guarda_as_estatisticas() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	var r: Dictionary = legacy_reflexo_result("ouro", 30, 10, 320.0, 300.0)
	if r.is_empty():
		return
	var rec: Dictionary = st.call(&"append", r) as Dictionary
	var stats: Dictionary = rec.get("stats", {}) as Dictionary
	assert_eq(str(rec.get("mode")), "reflexo")
	assert_eq(int(stats.get("dodged", -1)), 30)
	assert_eq(int(stats.get("hit", -1)), 10)
	assert_almost_eq(float(stats.get("dodge_rate", -1.0)), 0.75, 0.001)
	assert_almost_eq(float(stats.get("avg_reaction_ms", -1.0)), 320.0, 0.001)
	assert_almost_eq(float(stats.get("seconds", -1.0)), 300.0, 0.001)


func test_append_ignora_resultado_invalido() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	assert_eq((st.call(&"append", {}) as Dictionary).size(), 0, "vazio nao grava")
	assert_eq((st.call(&"append", {"mode": "kiting"}) as Dictionary).size(), 0, "sem nivel e sem Survivor nao grava")
	assert_eq((st.call(&"append", {"level_played": "medio"}) as Dictionary).size(), 0, "sem modo nao grava")
	assert_eq((st.call(&"history") as Array).size(), 0)


func test_arquivo_salvo_e_json_no_formato() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"append", kiting_result("facil", "won", 5, 0, 200.0))
	st.call(&"set_kiting_level", "dificil")
	var data: Variant = JSON.parse_string(read_raw(p))
	assert_true(data is Dictionary, "o save e um objeto JSON")
	if not (data is Dictionary):
		return
	# D-158: todo save novo e gravado no formato 3 (Perolas e compras); antes, formato 1.
	assert_eq(int((data as Dictionary).get("version", 0)), 3)
	assert_eq(str((data as Dictionary).get("kiting_level")), "dificil", "D-136: o nivel escolhido fica no save")
	assert_false((data as Dictionary).has("highest_elo"), "D-136: sem maior elo no save novo")
	assert_eq(((data as Dictionary).get("history", []) as Array).size(), 1, "append ja grava (sem chamar save)")


# --- persistencia ------------------------------------------------------------

func test_historico_sobrevive_ao_recarregar() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"append", kiting_result("ferro", "time_up", 1, 0, 300.0))
	st.call(&"append", legacy_reflexo_result("prata", 30, 5, 300.0))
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
	assert_eq((again.call(&"history", "reflexo") as Array).size(), 1)


func test_le_save_antigo_com_elos_e_mostra_o_nivel_equivalente() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "ouro", "history": [
		{"date": "2026-12-01T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "prata", "stats": {"state": "time_up"}},
		{"date": "2026-12-02T10:00:00", "mode": "kiting", "elo_played": "diamante", "rating": "desafiante", "stats": {"state": "won"}},
		{"date": "2026-12-03T10:00:00", "mode": "reflexo", "elo_played": "ouro", "rating": "esmeralda", "stats": {"dodged": 30, "hit": 5}},
		{"date": "2026-12-04T10:00:00", "mode": "kiting", "elo_played": "grao_mestre", "rating": "mestre", "stats": {"state": "won"}},
	]}))
	var st: Object = new_store(p)
	if st == null:
		return
	var k: Array = st.call(&"history", "kiting") as Array
	assert_eq(k.size(), 3, "D-136: save antigo continua abrindo, com todos os registros")
	assert_eq((st.call(&"history", "reflexo") as Array).size(), 1)
	var levels: Array = []
	for rec: Variant in k:
		levels.append(str(st.call(&"level_of", rec)))
	assert_eq(levels, ["facil", "dificil", "expert"], "elo jogado -> nivel: prata=Facil, diamante=Dificil, grao_mestre=Expert")
	assert_eq(str(st.call(&"kiting_level")), "facil", "sem kiting_level no save antigo: padrao Facil (o maior elo nao vira nivel)")
	assert_false(st.has_method(&"highest_elo"), "D-136: sem progressao por elo")


func test_recent_mais_novo_primeiro() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	for i: int in 6:
		st.call(&"append", kiting_result("facil", "time_up", i % 5, 0, 300.0))
	st.call(&"append", legacy_reflexo_result("bronze", 10, 10, 500.0))
	var r: Array = st.call(&"recent", "kiting", 3) as Array
	assert_eq(r.size(), 3)
	if r.size() == 3:
		assert_eq(int((r[0] as Dictionary).get("stats", {}).get("phases_cleared", -1)), 0, "o mais novo (i=5 -> 0 fases)")
		assert_eq(int((r[1] as Dictionary).get("stats", {}).get("phases_cleared", -1)), 4)
		assert_eq(int((r[2] as Dictionary).get("stats", {}).get("phases_cleared", -1)), 3)
	assert_eq((st.call(&"recent", "kiting", 50) as Array).size(), 6, "pede mais do que tem: devolve o que tem")
	assert_eq((st.call(&"recent", "reflexo", 5) as Array).size(), 1)


# --- arquivo ausente / corrompido ---------------------------------------------

func test_arquivo_ausente_comeca_vazio() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq((st.call(&"history") as Array).size(), 0)
	assert_eq(str(st.call(&"kiting_level")), "facil", "padrao = Facil")
	assert_false(FileAccess.file_exists(p), "so ler nao cria arquivo")


func test_arquivos_corrompidos_ou_com_formato_errado_nao_quebram() -> void:
	var bad: Array[String] = [
		"",
		"{ isto nao e json ]]",
		"[1, 2, 3]",
		"42",
		JSON.stringify({"version": 1, "history": "nao e lista"}),
		JSON.stringify({"version": 1, "history": [1, "x", null, {"mode": "kiting"}, {"rating": "ouro"}, {"level_played": "medio"}]}),
	]
	for txt: String in bad:
		var p: String = tmp_path()
		write_raw(p, txt)
		var st: Object = new_store(p)
		if st == null:
			return
		assert_eq((st.call(&"history") as Array).size(), 0, "conteudo invalido = historico vazio: %s" % txt)
		assert_eq(str(st.call(&"kiting_level")), "facil", "conteudo invalido = nivel padrao: %s" % txt)
		var rec: Dictionary = st.call(&"append", legacy_reflexo_result("ouro", 30, 5, 300.0)) as Dictionary
		assert_false(rec.is_empty(), "da para gravar por cima de um save corrompido")
		var again: Object = new_store(p)
		if again != null:
			assert_eq((again.call(&"history") as Array).size(), 1, "o arquivo regravado volta a ser valido")


func test_registros_validos_sobrevivem_ao_lado_de_invalidos() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 1, "history": [
		"lixo",
		{"date": "2026-12-02T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "ouro", "stats": {}},
		{"mode": "reflexo"},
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
		hist.append({"date": "2026-12-01T10:00:00", "mode": "reflexo", "elo_played": "ouro", "rating": "ouro", "stats": {"dodged": i}})
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "history": hist}))
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"append", legacy_reflexo_result("ouro", 9999, 0, 300.0))
	var again: Object = new_store(p)
	if again == null:
		return
	var h: Array = again.call(&"history") as Array
	assert_lte(h.size(), max_records, "nunca passa de MAX_RECORDS")
	if h.size() > 0:
		assert_eq(int((h[h.size() - 1] as Dictionary).get("stats", {}).get("dodged", -1)), 9999, "o mais novo fica")
		assert_ne(int((h[0] as Dictionary).get("stats", {}).get("dodged", -1)), 0, "o mais antigo sai")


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
	var r: Dictionary = kiting_result("medio", "won", 5, 1, 200.0)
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
	var m: Node = kiting_mode("facil", 5)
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
		assert_eq(str(rec.get("level_played")), "facil")
		assert_false(rec.has("rating"))
		assert_eq(str(rec.get("level_played")), str(r.get("level_played")))
		assert_eq(str(rec.get("stats", {}).get("state")), "won")
		assert_true(has_re(str(rec.get("date", "")), ISO_DATE))


func test_kiting_tempo_esgotado_tambem_grava() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = kiting_mode("medio")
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


# --- tela de historico --------------------------------------------------------

func _history_screen() -> Node:
	var s: Node = spawn_nav(HISTORY)
	if s == null:
		return null
	for m: String in ["select_mode", "get_mode", "get_entries", "go_to_menu"]:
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
	assert_false(s.has_method(&"get_series"), "D-136: sem serie de evolucao de nota")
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
	# shown + 2 partidas de kiting: 0..4 fases ciclando; a ultima no Expert.
	for i: int in shown + 1:
		st.call(&"append", kiting_result("medio", "time_up", i % 5, 0, 300.0))
	st.call(&"append", kiting_result("expert", "won", 5, 2, 250.0))
	st.call(&"append", legacy_reflexo_result("ouro", 30, 5, 300.0))
	var s: Node = _history_screen()
	if s == null:
		return
	await wait_physics_frames(2)
	var entries: Array = s.call(&"get_entries") as Array
	assert_eq(entries.size(), shown, "mostra as ultimas %d" % shown)
	if entries.size() > 0:
		assert_eq(str((entries[0] as Dictionary).get("level_played")), "expert", "mais novo primeiro")
	var txt: String = visible_text(s)
	assert_true(has_re(txt, "expert"), "mostra o nivel jogado. Texto: %s" % txt)
	assert_true(has_re(txt, "médio"), "mostra o nivel jogado (Medio). Texto: %s" % txt)
	assert_sem_elo(txt, "o historico")
	assert_false(has_re(txt, "evolu[cç][aã]o da nota"), "D-136: sem grafico de nota")
	assert_eq(entries.filter(func(e: Variant) -> bool: return str((e as Dictionary).get("mode")) != "kiting").size(), 0,
		"lista so o Kiting (registros antigos do Reflexo fora, D-114)")


## D-114: so o Kiting tem aba; registros antigos do Reflexo ficam no arquivo e nunca aparecem.
func test_historico_so_tem_o_kiting() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"append", kiting_result("facil", "won", 5, 0, 150.0))
	st.call(&"append", legacy_reflexo_result("ouro", 30, 5, 300.0))
	var s: Node = _history_screen()
	if s == null:
		return
	await wait_physics_frames(2)
	assert_eq(str(s.call(&"get_mode")), "kiting")
	assert_null(find_button(s, ["reflexo"]), "D-114: sem botao do Reflexo")
	s.call(&"select_mode", "reflexo")
	assert_eq(str(s.call(&"get_mode")), "kiting", "D-114: reflexo foi removido e e ignorado")
	s.call(&"select_mode", "farm")
	assert_eq(str(s.call(&"get_mode")), "kiting", "D-077: farm foi removido e e ignorado")
	assert_eq((s.call(&"get_entries") as Array).size(), 1, "so o registro do Kiting aparece")
	assert_eq((st.call(&"history", "") as Array).size(), 2, "o registro antigo continua no arquivo")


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
	var m: Node = kiting_mode("dificil", 5)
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
		assert_eq(str((entries[0] as Dictionary).get("level_played")), str(r.get("level_played")))
		assert_eq(str((entries[0] as Dictionary).get("level_played")), "dificil")


## D-136: um save de antes da troca (so com elos) aparece na tela com o nivel equivalente, sem nome de elo.
func test_historico_mostra_save_antigo_como_nivel() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "platina", "history": [
		{"date": "2026-12-01T10:00:00", "mode": "kiting", "elo_played": "ferro", "rating": "prata",
			"stats": {"state": "time_up", "phases_cleared": 1, "restarts": 0, "seconds": 300.0}},
		{"date": "2026-12-02T10:00:00", "mode": "kiting", "elo_played": "platina", "rating": "ouro",
			"stats": {"state": "time_up", "phases_cleared": 2, "restarts": 0, "seconds": 300.0}},
		{"date": "2026-12-03T10:00:00", "mode": "kiting", "elo_played": "desafiante", "rating": "mestre",
			"stats": {"state": "time_up", "phases_cleared": 3, "restarts": 0, "seconds": 300.0}},
	]}))
	var s: Node = _history_screen()
	if s == null:
		return
	await wait_physics_frames(2)
	var txt: String = visible_text(s)
	for lv: String in ["fácil", "médio", "expert"]:
		assert_true(has_re(txt, lv), "linha do nivel equivalente '%s'. Texto: %s" % [lv, txt])
	assert_sem_elo(txt, "o historico de um save antigo")
