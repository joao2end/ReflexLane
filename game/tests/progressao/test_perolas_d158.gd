extends "res://tests/_support/progressao_d158.gd"
## D-158 fase 1: calculo das Perolas no fim da partida (Progression.pearls_for) e o saldo salvo no
## ProgressStore (formato 3), com saves antigos (formatos 1 e 2) continuando a abrir.
## Contrato: tests/CONTRATO_progressao_d158_f1.md, secoes "Formula" e "ProgressStore".


func _s(sub: String, level: String, phases: int, kills: int, bosses: int, seconds: float, won: bool) -> Dictionary:
	return {"submode": sub, "level": level, "phases_won": phases, "kills": kills, "bosses": bosses,
		"seconds": seconds, "won": won}


# --- formula -------------------------------------------------------------------------

func test_formula_partida_media_do_medio() -> void:
	# 5 + 6x3 + 0,5x30 + 8x3 = 62, x1,0
	assert_eq(pearls_for(_s("misto", "medio", 3, 30, 3, 300.0, false)), 62, "partida media = 62")


func test_formula_multiplicador_por_nivel() -> void:
	assert_eq(pearls_for(_s("misto", "facil", 3, 30, 3, 300.0, false)), 50, "Facil x0,8 (49,6 arredonda para 50)")
	assert_eq(pearls_for(_s("misto", "dificil", 3, 30, 3, 300.0, false)), 81, "Dificil x1,3 (80,6 -> 81)")
	assert_eq(pearls_for(_s("range", "expert", 3, 30, 3, 300.0, false)), 99, "Expert x1,6 (99,2 -> 99)")


func test_formula_vitoria_soma_o_bonus() -> void:
	# 5 + 6x5 + 0,5x50 + 8x5 + 15 = 115, x1,6 = 184
	assert_eq(pearls_for(_s("melee", "expert", 5, 50, 5, 240.0, true)), 184, "vitoria no Expert")
	# Sem o bonus: 100 x1,6 = 160.
	assert_eq(pearls_for(_s("melee", "expert", 5, 50, 5, 240.0, false)), 160, "bonus so com vitoria")


func test_formula_survivor_por_tempo_sem_nivel() -> void:
	# 5 + 0,5x40 + 8x2 + 8x(240/60) = 73, x1,0 (fases e nivel ignorados)
	assert_eq(pearls_for(_s("survivor", "expert", 0, 40, 2, 240.0, false)), 73, "Survivor: tempo, abates, chefes")
	assert_eq(pearls_for(_s("survivor", "", 4, 40, 2, 240.0, false)), 73, "Survivor sem nivel e com fases = igual")
	# 90 s: 5 + 0 + 0 + 8x1,5 = 17
	assert_eq(pearls_for(_s("survivor", "", 0, 0, 0, 90.0, false)), 17, "minuto fracionado conta")


func test_formula_partida_vazia_da_o_minimo_e_nunca_negativo() -> void:
	assert_eq(pearls_for(_s("misto", "medio", 0, 0, 0, 60.0, false)), 5, "partida sem nada: so a base")
	assert_eq(pearls_for(_s("misto", "medio", -3, -10, -1, -5.0, false)), 5, "numeros negativos contam como 0")
	assert_eq(pearls_for({}), 5, "resumo vazio: base x1,0")
	assert_eq(pearls_for(_s("misto", "nivel_x", 3, 30, 3, 300.0, false)), 62, "nivel desconhecido = x1,0")


func test_formula_cresce_com_cada_parte() -> void:
	var base: int = pearls_for(_s("misto", "medio", 2, 20, 2, 300.0, false))
	assert_gt(pearls_for(_s("misto", "medio", 3, 20, 2, 300.0, false)), base, "mais fases, mais Perolas")
	assert_gt(pearls_for(_s("misto", "medio", 2, 40, 2, 300.0, false)), base, "mais abates, mais Perolas")
	assert_gt(pearls_for(_s("misto", "medio", 2, 20, 3, 300.0, false)), base, "mais chefes, mais Perolas")


# --- saldo no save --------------------------------------------------------------------

func test_save_novo_sem_perolas() -> void:
	var st: Object = shop_store(tmp_path())
	if st == null:
		return
	assert_eq(int(st.call(&"pearls")), 0, "D-158: comeca com 0 Perolas")


func test_add_pearls_soma_salva_e_ignora_nao_positivo() -> void:
	var p: String = tmp_path()
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_eq(int(st.call(&"add_pearls", 62)), 62, "devolve o saldo")
	assert_eq(int(st.call(&"add_pearls", 0)), 62, "0 nao muda")
	assert_eq(int(st.call(&"add_pearls", -40)), 62, "negativo nao tira")
	st.call(&"add_pearls", 38)
	var again: Object = shop_store(p)
	if again == null:
		return
	assert_eq(int(again.call(&"pearls")), 100, "saldo salvo entre sessoes")


func test_formato_3_com_perolas_e_compras() -> void:
	var p: String = tmp_path()
	var st: Object = shop_store(p)
	if st == null:
		return
	st.call(&"append", kiting_result("medio", "time_up", 3, 0, 300.0))
	st.call(&"add_pearls", 7)
	var json: JSON = JSON.new()
	assert_eq(json.parse(read_raw(p)), OK, "save continua JSON")
	var data: Dictionary = json.data as Dictionary
	assert_eq(int(data.get("version", 0)), 3, "D-158: formato 3")
	assert_eq(int(data.get("pearls", -1)), 7, "chave pearls")
	assert_true(data.get("owned", null) is Array, "chave owned (pecas compradas)")
	assert_eq((data.get("history", []) as Array).size(), 1, "historico continua")


func test_save_sem_nada_tambem_grava_formato_3() -> void:
	var p: String = tmp_path()
	var st: Object = shop_store(p)
	if st == null:
		return
	st.call(&"set_kiting_minutes", 3)
	var json: JSON = JSON.new()
	assert_eq(json.parse(read_raw(p)), OK)
	assert_eq(int((json.data as Dictionary).get("version", 0)), 3,
		"D-158: todo save novo e formato 3 (senao seria lido como save antigo e migrado)")


func test_perolas_corrompidas_viram_zero_sem_perder_o_resto() -> void:
	var p: String = tmp_path()
	for raw: Variant in ["muitas", -50, null, [1]]:
		write_raw(p, JSON.stringify({"version": 3, "pearls": raw, "kiting_minutes": 2, "history": [], "owned": []}))
		var st: Object = shop_store(p)
		if st == null:
			return
		assert_eq(int(st.call(&"pearls")), 0, "pearls = %s -> 0" % str(raw))
		assert_eq(int(st.call(&"kiting_minutes")), 2, "o resto do save continua")
	write_raw(p, JSON.stringify({"version": 3, "pearls": 123.0, "history": [], "owned": []}))
	var ok: Object = shop_store(p)
	if ok != null:
		assert_eq(int(ok.call(&"pearls")), 123, "numero valido (JSON guarda como float)")


func test_saves_antigos_abrem_com_0_perolas() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "ouro", "kiting_minutes": 10, "history": []}))
	var v1: Object = shop_store(p)
	if v1 != null:
		assert_eq(int(v1.call(&"pearls")), 0, "formato 1: 0 Perolas")
		assert_eq(int(v1.call(&"kiting_minutes")), 10)
	write_raw(p, JSON.stringify({"version": 2, "history": [], "missions": {"stats": {"kills": 10}, "done": []}}))
	var v2: Object = shop_store(p)
	if v2 != null:
		assert_eq(int(v2.call(&"pearls")), 0, "formato 2: 0 Perolas")
		assert_almost_eq(float(v2.call(&"mission_stat", "kills")), 10.0, EPS, "contadores da D-116 continuam")


func test_missao_que_da_perolas_credita_na_hora_uma_vez() -> void:
	var p: String = tmp_path()
	var st: Object = shop_store(p)
	var mi: Resource = mission("chefes_10")
	if st == null or mi == null:
		return
	var reward: int = int(mi.get("reward_pearls"))
	assert_gt(reward, 0, "chefes_10 da Perolas")
	st.call(&"add_mission_stats", {"bosses": 9})
	assert_eq(int(st.call(&"pearls")), 0, "9 chefes: nada")
	var done: Array = st.call(&"add_mission_stats", {"bosses": 1}) as Array
	assert_true(done.has("chefes_10"), "10o chefe conclui a missao")
	assert_eq(int(st.call(&"pearls")), reward, "Perolas da missao creditadas na hora")
	st.call(&"add_mission_stats", {"bosses": 5})
	assert_eq(int(st.call(&"pearls")), reward, "missao feita nao paga de novo")
	var again: Object = shop_store(p)
	if again != null:
		assert_eq(int(again.call(&"pearls")), reward, "salvo")
		assert_eq(int(again.call(&"pearls")), reward, "reler nao paga de novo")


func test_missao_marcada_na_leitura_nao_paga() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 3, "pearls": 10, "history": [], "owned": [],
		"missions": {"stats": {"bosses": 12}, "done": []}}))
	var st: Object = shop_store(p)
	if st == null:
		return
	assert_true(bool(st.call(&"is_mission_done", "chefes_10")), "contador >= alvo marca ao ler (D-116)")
	assert_eq(int(st.call(&"pearls")), 10, "D-158: so a conclusao por add_mission_stats paga Perolas")
