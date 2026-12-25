extends "res://tests/_support/seletor_d158.gd"
## D-158 fase 4: o seletor do sorteio e um recurso da Loja (fase 1): liberado por 20 missoes concluidas e
## comprado com Perolas; o estado de cada opcao (ligada/desligada) fica no ProgressStore; sem o seletor
## comprado tudo fica ligado; nunca se desliga abaixo do minimo da categoria.
## Contrato: tests/CONTRATO_progressao_d158_f4.md, secoes "Loja", "Dados" e "ProgressStore".


# --- dados -------------------------------------------------------------------------

func test_seletor_esta_na_loja_como_recurso_depois_das_pecas() -> void:
	var p: Resource = progression()
	if p == null or not need_prop(p, "extras"):
		return
	var got: Array[String] = []
	for it: Variant in p.get("extras") as Array:
		got.append(str((it as Resource).get("id")))
	assert_eq(got, [SELECTOR_ID], "D-158 f4: Progression.extras = [seletor]")
	var shop_ids: Array[String] = []
	for it: Variant in p.get("shop") as Array:
		shop_ids.append(str((it as Resource).get("id")))
	assert_eq(shop_ids, Array(SHOP_IDS), "a lista 'shop' continua com as 11 pecas da fase 1")
	var sel: Resource = shop_item(SELECTOR_ID)
	if sel == null:
		return
	assert_eq(str(sel.get("kind")), "recurso", "kind do seletor")
	assert_eq(int(sel.get("missions_required")), SELECTOR_MISSIONS, "liberado com 20 missoes")
	assert_ne(str(sel.get("name")).strip_edges(), "", "nome nao vazio (proprio, D-013)")


func test_preco_do_seletor() -> void:
	var avg: float = average_pearls()
	var cost: int = price(SELECTOR_ID)
	if is_nan(avg) or cost <= 0:
		return
	assert_between(float(cost) / avg, 2.0, 14.0, "D-158: entre 2 e 14 partidas medias (como as pecas)")
	assert_gte(cost, price("arco_longo"), "nao e mais barato que a primeira peca")
	assert_lte(cost, price("canhao_mare"), "recurso de conforto: nao passa de uma peca media")


func test_dados_do_seletor() -> void:
	var p: Resource = selector_params()
	if p == null:
		return
	assert_eq(Array(p.call(&"category_ids") as PackedStringArray), Array(CATEGORIES_SEL),
		"categorias: arma, tomo e item (gancho da fase 3)")
	assert_eq(int(p.call(&"min_enabled", "tomo")), TOME_MIN, "minimo de 3 tomos ligados (sempre 3 cartas validas)")
	assert_eq(int(p.call(&"min_enabled", "arma")), 0, "armas podem ser todas desligadas")
	assert_gte(int(p.call(&"min_enabled", "item")), 0)
	for cat: String in CATEGORIES_SEL:
		assert_ne(str(p.call(&"category_name", cat)).strip_edges(), "", "nome de %s" % cat)
	assert_eq(str(p.call(&"key", "tomo", "dano")), "tomo:dano", "chave categoria:id")
	assert_eq(str(p.call(&"card_category", "arma")), "arma", "carta de arma -> categoria arma")
	assert_eq(str(p.call(&"card_category", "tomo")), "tomo")
	assert_eq(str(p.call(&"card_category", "item")), "item", "gancho: carta de item da fase 3")
	assert_eq(str(p.call(&"card_category", "cura")), "", "a cura nunca se desliga")
	assert_eq(str(p.call(&"card_category", "melhoria_arma")), "", "melhoria de arma segue a arma do kit")


func test_opcoes_por_categoria() -> void:
	var p: Resource = selector_params()
	var st: Object = selector_store(tmp_save)
	if p == null or st == null:
		return
	var tomes: Array = Array(p.call(&"option_ids", "tomo", st) as PackedStringArray)
	tomes.sort()
	var want: Array = Array(TOMES)
	want.sort()
	assert_eq(tomes, want, "os 12 tomos (D-171: 7 da fase 2 + 5 novos)")
	assert_eq((p.call(&"option_ids", "arma", st) as PackedStringArray).size(), 0, "so o Jato: nada para desligar")
	assert_eq((p.call(&"option_ids", "item", st) as PackedStringArray).size(), 0, "sem itens ate a fase 3")
	buy_weapon(st, "arco_longo")
	assert_eq(Array(p.call(&"option_ids", "arma", st) as PackedStringArray), ["arco_longo"],
		"arma comprada entra na lista (o Jato d'Agua, padrao, nunca)")


# --- desbloqueio e compra -----------------------------------------------------------

func test_travado_ate_20_missoes_e_liberado_com_20() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null:
		return
	assert_eq(state_of(st, SELECTOR_ID), LOCKED, "save novo: travado")
	complete_missions(st, SELECTOR_MISSIONS - 1)
	assert_eq(state_of(st, SELECTOR_ID), LOCKED, "19 missoes: ainda travado")
	complete_missions(st, SELECTOR_MISSIONS)
	assert_eq(state_of(st, SELECTOR_ID), AVAILABLE, "20 missoes: liberado")
	assert_false(bool(st.call(&"selector_unlocked")), "liberar nao e comprar")


func test_compra_gasta_perolas_e_persiste() -> void:
	var st: Object = selector_store(tmp_save)
	var cost: int = price(SELECTOR_ID)
	if st == null or cost <= 0:
		return
	assert_false(bool(st.call(&"buy", SELECTOR_ID)), "travado nao compra")
	complete_missions(st, SELECTOR_MISSIONS)
	# D-158 fase 4 (+ fase 1): as missoes pagam Perolas, entao o saldo nao e zero. Fixa-se o saldo no save
	# (cost - 1) e recarrega, para testar "sem saldo" de verdade.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(tmp_save)) as Dictionary
	raw["pearls"] = cost - 1
	write_raw(tmp_save, JSON.stringify(raw))
	st = selector_store(tmp_save)
	if st == null:
		return
	assert_eq(int(st.call(&"pearls")), cost - 1, "apoio: saldo fixado em preco - 1")
	assert_false(bool(st.call(&"buy", SELECTOR_ID)), "sem saldo nao compra")
	assert_false(bool(st.call(&"selector_unlocked")))
	assert_eq(int(st.call(&"pearls")), cost - 1, "nada foi cobrado")
	st.call(&"add_pearls", 5)
	var before: int = int(st.call(&"pearls"))
	assert_true(bool(st.call(&"buy", SELECTOR_ID)), "com saldo compra")
	assert_eq(int(st.call(&"pearls")), before - cost, "gasta o preco")
	assert_eq(state_of(st, SELECTOR_ID), OWNED)
	assert_true(bool(st.call(&"selector_unlocked")))
	assert_false(bool(st.call(&"buy", SELECTOR_ID)), "comprado nao compra de novo")
	assert_eq(int(st.call(&"pearls")), before - cost, "e nao cobra de novo")
	var again: Object = selector_store(tmp_save)
	if again != null:
		assert_true(bool(again.call(&"selector_unlocked")), "compra gravada no save")
		assert_true((again.call(&"owned_items") as Array).has(SELECTOR_ID), "owned_items guarda o seletor")
		assert_eq(int(again.call(&"weapon_slots")), 1, "o seletor nao conta como espaco de arma")


func test_save_antigo_com_missoes_libera_mas_nao_ganha_de_graca() -> void:
	var p: String = tmp_path()
	# D-158 fase 4: 20 missoes exigidas = 16 dos contadores antigos + 4 contadores won_* novos.
	var stats: Dictionary = {"kills": 1000, "phase_won_any": 5, "phase_won_misto": 5, "phase_won_melee": 5,
		"phase_won_range": 5, "survivor_seconds": 600.0, "near_misses": 40, "e_blocks": 30, "flawless_phases": 10,
		"bosses": 40, "won_medio": 1, "won_dificil": 1, "won_expert": 1, "won_armor_traje_mare": 1}
	legacy_unlock(p, stats)
	var st: Object = selector_store(p)
	if st == null:
		return
	assert_gte((st.call(&"completed_missions") as Array).size(), SELECTOR_MISSIONS, "pre-condicao: 20+ missoes")
	assert_eq(state_of(st, SELECTOR_ID), AVAILABLE, "liberado pelas missoes")
	assert_false(bool(st.call(&"selector_unlocked")), "migracao nao entrega o seletor: falta comprar")


# --- estado das opcoes ----------------------------------------------------------------

func test_sem_seletor_tudo_ligado_e_nao_desliga() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null:
		return
	for id: String in TOMES:
		assert_true(bool(st.call(&"selector_enabled", "tomo", id)), "sem seletor, %s ligado" % id)
	assert_false(bool(st.call(&"set_selector_enabled", "tomo", "dano", false)), "sem seletor nao desliga")
	assert_true(bool(st.call(&"selector_enabled", "tomo", "dano")))
	assert_eq((st.call(&"selector_off") as Array).size(), 0, "nada desligado")


func test_save_com_desligados_mas_sem_seletor_ignora() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 3, "history": [], "owned": [], "selector_off": ["tomo:dano", "tomo:vida"]}))
	var st: Object = selector_store(p)
	if st == null:
		return
	assert_eq((st.call(&"selector_off") as Array).size(), 0, "sem o seletor comprado a lista salva nao vale")
	assert_true(bool(st.call(&"selector_enabled", "tomo", "dano")), "tudo ligado")


func test_desligar_e_religar_grava() -> void:
	var p: String = tmp_path()
	var st: Object = selector_store(p)
	if st == null or not buy_selector(st):
		return
	assert_true(bool(st.call(&"selector_enabled", "tomo", "dano")), "comprado: comeca tudo ligado")
	assert_eq((st.call(&"selector_off") as Array).size(), 0)
	assert_true(bool(st.call(&"set_selector_enabled", "tomo", "dano", false)), "desliga")
	assert_true(bool(st.call(&"set_selector_enabled", "tomo", "coleta", false)))
	assert_false(bool(st.call(&"selector_enabled", "tomo", "dano")))
	assert_eq(sorted_keys(st.call(&"selector_off")), ["tomo:coleta", "tomo:dano"], "chaves desligadas")
	var again: Object = selector_store(p)
	if again != null:
		assert_eq(sorted_keys(again.call(&"selector_off")), ["tomo:coleta", "tomo:dano"], "gravado no save")
		assert_false(bool(again.call(&"selector_enabled", "tomo", "coleta")))
		assert_true(bool(again.call(&"selector_enabled", "tomo", "vida")))
	assert_true(bool(st.call(&"set_selector_enabled", "tomo", "dano", true)), "religa")
	assert_eq(sorted_keys(st.call(&"selector_off")), ["tomo:coleta"])
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	assert_true(data is Dictionary and (data as Dictionary).has("selector_off"), "chave 'selector_off' no arquivo")
	if data is Dictionary:
		assert_eq(int((data as Dictionary).get("version", 0)), 3, "o formato continua 3 (chave opcional nova)")


func test_nunca_abaixo_do_minimo_da_categoria() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	var off: int = 0
	for id: String in TOMES:
		if bool(st.call(&"set_selector_enabled", "tomo", id, false)):
			off += 1
	assert_eq(off, TOMES.size() - TOME_MIN, "D-171: so 9 dos 12 tomos podem sair; 3 ficam")
	var left: int = 0
	for id: String in TOMES:
		if bool(st.call(&"selector_enabled", "tomo", id)):
			left += 1
	assert_eq(left, TOME_MIN, "sempre pelo menos %d tomos ligados" % TOME_MIN)
	assert_eq((st.call(&"selector_off") as Array).size(), TOMES.size() - TOME_MIN)
	var some_off: String = str((st.call(&"selector_off") as Array)[0]).split(":")[1]
	assert_true(bool(st.call(&"set_selector_enabled", "tomo", some_off, true)), "religar sempre pode")


func test_opcao_desconhecida_e_recusada() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	assert_false(bool(st.call(&"set_selector_enabled", "tomo", "nao_existe", false)))
	assert_false(bool(st.call(&"set_selector_enabled", "categoria_x", "dano", false)))
	assert_false(bool(st.call(&"set_selector_enabled", "arma", "jato_agua", false)), "o Jato d'Agua nao se desliga")
	assert_false(bool(st.call(&"set_selector_enabled", "arma", "arco_longo", false)), "arma nao comprada nao esta na lista")
	assert_eq((st.call(&"selector_off") as Array).size(), 0, "nada mudou")


func test_arma_comprada_pode_ser_desligada() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	assert_true(buy_weapon(st, "arco_longo"))
	assert_true(bool(st.call(&"set_selector_enabled", "arma", "arco_longo", false)), "minimo de armas e 0")
	assert_false(bool(st.call(&"selector_enabled", "arma", "arco_longo")))
	assert_eq(st.call(&"selector_off"), ["arma:arco_longo"])


func test_save_corrompido_abaixo_do_minimo_e_corrigido_na_leitura() -> void:
	var p: String = tmp_path()
	var st: Object = selector_store(p)
	if st == null or not buy_selector(st):
		return
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p)) as Dictionary
	var all_off: Array = []
	for id: String in TOMES:
		all_off.append("tomo:" + id)
	all_off.append("tomo:nao_existe")
	all_off.append("lixo")
	raw["selector_off"] = all_off
	write_raw(p, JSON.stringify(raw))
	var again: Object = selector_store(p)
	if again == null:
		return
	var left: int = 0
	for id: String in TOMES:
		if bool(again.call(&"selector_enabled", "tomo", id)):
			left += 1
	assert_eq(left, TOME_MIN, "D-158 f4: a leitura religa so o que falta para o minimo")
	assert_false((again.call(&"selector_off") as Array).has("lixo"), "chaves invalidas saem")
	assert_false((again.call(&"selector_off") as Array).has("tomo:nao_existe"))
