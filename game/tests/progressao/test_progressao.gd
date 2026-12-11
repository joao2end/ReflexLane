extends "res://tests/_support/progress_test.gd"
## D-054: vencer todas as fases do Kiting promove para o proximo elo; o maior elo
## alcancado fica salvo e o menu abre nele; o menu continua livre (D-010, D-047).
## Contrato: tests/CONTRATO_progressao_historico.md.

const NEXT_TEXTS: Array = ["próximo elo", "proximo elo"]


# --- ProgressStore.next_elo (funcao pura) -------------------------------------

func test_next_elo_segue_a_escada() -> void:
	var s: GDScript = store_script()
	if not need_static(s, "next_elo"):
		return
	for i: int in Rules.ELOS.size() - 1:
		assert_eq(str(s.call(&"next_elo", Rules.ELOS[i])), Rules.ELOS[i + 1],
			"D-054: depois de %s vem %s" % [Rules.ELOS[i], Rules.ELOS[i + 1]])
	assert_eq(str(s.call(&"next_elo", "desafiante")), "", "Desafiante e o topo: sem proximo")
	assert_eq(str(s.call(&"next_elo", "lendario")), "", "elo desconhecido: sem proximo")
	assert_eq(str(s.call(&"next_elo", "")), "")


# --- maior elo alcancado ------------------------------------------------------

func test_sem_save_nao_ha_maior_elo() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	assert_eq(str(st.call(&"highest_elo")), "", "sem save, nenhum elo alcancado")


func test_unlock_so_sobe_e_ignora_desconhecido() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	assert_true(bool(st.call(&"unlock_elo", "prata")), "primeira promocao")
	assert_eq(str(st.call(&"highest_elo")), "prata")
	assert_true(bool(st.call(&"unlock_elo", "platina")), "subir")
	assert_eq(str(st.call(&"highest_elo")), "platina")
	assert_false(bool(st.call(&"unlock_elo", "bronze")), "nunca desce")
	assert_false(bool(st.call(&"unlock_elo", "platina")), "igual nao muda")
	assert_false(bool(st.call(&"unlock_elo", "lendario")), "desconhecido e ignorado")
	assert_eq(str(st.call(&"highest_elo")), "platina")


func test_maior_elo_sobrevive_ao_recarregar() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null:
		return
	st.call(&"unlock_elo", "diamante")
	var again: Object = new_store(p)
	if again == null:
		return
	assert_eq(str(again.call(&"highest_elo")), "diamante", "D-054: fica salvo entre sessoes (nova instancia, mesmo arquivo)")


func test_maior_elo_invalido_no_arquivo_e_ignorado() -> void:
	var p: String = tmp_path()
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "lendario", "history": []}))
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"highest_elo")), "")
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "mestre", "history": []}))
	st.call(&"reload")
	assert_eq(str(st.call(&"highest_elo")), "mestre", "le o formato do contrato")


# --- tela de resultado: "Proximo elo" ----------------------------------------

func _result_screen(r: Dictionary) -> Node:
	if r.is_empty():
		return null
	var s: Node = spawn_nav(RESULT, null, r)
	if s == null:
		return null
	for m: String in ["get_next_elo", "next_elo"]:
		if not need_method(s, m):
			return null
	return s


func test_kiting_vencido_oferece_proximo_elo_como_botao_principal() -> void:
	use_tmp_default()
	var s: Node = _result_screen(kiting_result("prata", "won", 5, 0, 200.0))
	if s == null:
		return
	await wait_physics_frames(3)
	assert_eq(str(s.call(&"get_next_elo")), "ouro", "D-054: prata vencido -> ouro")
	var b: Button = need_button(s, NEXT_TEXTS)
	if b == null:
		return
	assert_true(is_active(b), "botao Proximo elo visivel e habilitado")
	assert_true(b.has_focus(), "D-054: Proximo elo e o botao principal (com foco)")
	assert_true(is_active(find_button(s, ["jogar de novo"])), "Jogar de novo continua disponivel")
	assert_true(is_active(find_button(s, ["menu"])), "Menu continua disponivel")


func test_botao_proximo_elo_abre_kiting_no_elo_seguinte() -> void:
	use_tmp_default()
	var cases: Dictionary = {"ferro": "bronze", "ouro": "platina", "grao_mestre": "desafiante"}
	for elo: String in cases:
		var s: Node = _result_screen(kiting_result(elo, "won", 5, 1, 250.0))
		if s == null:
			return
		var got: Array[Node] = capture(s)
		if not press(s, NEXT_TEXTS):
			return
		assert_eq(got.size(), 1, "Proximo elo emite scene_requested")
		if got.size() >= 1:
			assert_eq(got[0].scene_file_path, KITING, "abre o Kiting")
			if need_method(got[0], "get_elo"):
				assert_eq(str(got[0].call(&"get_elo")), str(cases[elo]),
					"D-054/D-010: joga no elo seguinte (%s -> %s)" % [elo, cases[elo]])
		adopt(got)


func test_metodo_next_elo_devolve_o_mesmo_no_do_sinal() -> void:
	use_tmp_default()
	var s: Node = _result_screen(kiting_result("esmeralda", "won", 5, 0, 150.0))
	if s == null:
		return
	var got: Array[Node] = capture(s)
	var ret: Node = s.call(&"next_elo") as Node
	assert_eq(got.size(), 1)
	if got.size() == 1:
		assert_eq(ret, got[0])
		if need_method(ret, "get_elo"):
			assert_eq(str(ret.call(&"get_elo")), "diamante")
	adopt(got)


func _assert_no_promotion(r: Dictionary, why: String) -> void:
	var s: Node = _result_screen(r)
	if s == null:
		return
	await wait_physics_frames(2)
	assert_eq(str(s.call(&"get_next_elo")), "", why)
	assert_false(is_active(find_button(s, NEXT_TEXTS)), "%s: sem botao Proximo elo ativo" % why)
	var got: Array[Node] = capture(s)
	var ret: Variant = s.call(&"next_elo")
	assert_eq(got.size(), 0, "%s: next_elo() nao navega" % why)
	assert_null(ret, "%s: next_elo() devolve null" % why)
	adopt(got)
	assert_true(is_active(find_button(s, ["jogar de novo"])), "%s: Jogar de novo continua" % why)


func test_desafiante_vencido_nao_tem_proximo() -> void:
	use_tmp_default()
	await _assert_no_promotion(kiting_result("desafiante", "won", 5, 0, 150.0), "Desafiante e o topo")


func test_tempo_esgotado_nao_promove() -> void:
	use_tmp_default()
	await _assert_no_promotion(kiting_result("prata", "time_up", 4, 0, 300.0), "tempo esgotado (D-054: so vencer tudo promove)")


func test_resultado_do_reflexo_nao_oferece_proximo_elo() -> void:
	use_tmp_default()
	await _assert_no_promotion(reflexo_result("ouro", 60, 0, 150.0), "Reflexo (sem fases)")


func test_nota_continua_visivel_com_promocao() -> void:
	use_tmp_default()
	var r: Dictionary = kiting_result("bronze", "won", 5, 4, 290.0)
	var s: Node = _result_screen(r)
	if s == null:
		return
	await wait_physics_frames(2)
	# 5 fases = 10, 4 reinicios = -2 -> indice 8 = grao_mestre (D-036)
	assert_eq(str(r.get("rating")), "grao_mestre")
	assert_true(has_re(visible_text(s), "gr.o-mestre"), "D-054: a nota (D-036) continua na tela. Texto: %s" % visible_text(s))


# --- fim da partida grava a promocao ------------------------------------------

func test_kiting_vencido_salva_o_proximo_elo() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = kiting_mode("ouro", 5)
	if m == null:
		return
	await win_kiting(m)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("state")), "won")
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"highest_elo")), "platina", "D-054: venceu em Ouro -> Platina salvo")
	var screen: Node = m.call(&"get_result_screen") as Node
	assert_not_null(screen)
	if screen != null and need_method(screen, "get_next_elo"):
		assert_eq(str(screen.call(&"get_next_elo")), "platina")
		assert_true(is_active(find_button(screen, NEXT_TEXTS)), "a tela aberta pelo modo oferece Proximo elo")


func test_proximo_elo_da_tela_do_modo_abre_o_kiting_seguinte() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = kiting_mode("ferro", 5)
	if m == null:
		return
	await win_kiting(m)
	var screen: Node = m.call(&"get_result_screen") as Node
	if screen == null:
		fail_test("sem tela de resultado")
		return
	var got: Array[Node] = capture(screen)
	if not press(screen, NEXT_TEXTS):
		return
	assert_eq(got.size(), 1)
	if got.size() == 1 and need_method(got[0], "get_elo"):
		assert_eq(got[0].scene_file_path, KITING)
		assert_eq(str(got[0].call(&"get_elo")), "bronze", "Ferro vencido -> Bronze")
	adopt(got)


func test_kiting_tempo_esgotado_nao_salva_promocao() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var m: Node = kiting_mode("ouro")
	if m == null:
		return
	await time_up_kiting(m)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("state")), "time_up")
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"highest_elo")), "", "D-054: sem vencer tudo, sem promocao")


func test_vitoria_abaixo_do_maior_elo_nao_rebaixa() -> void:
	var p: String = use_tmp_default()
	if p == "" or not seed_highest(p, "mestre"):
		return
	var m: Node = kiting_mode("prata", 5)
	if m == null:
		return
	await win_kiting(m)
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq(str(st.call(&"highest_elo")), "mestre", "treino livre em Prata nao rebaixa o maior elo")


# --- menu abre no maior elo ---------------------------------------------------

func _menu() -> Node:
	var m: Node = spawn_nav(MENU)
	if m == null:
		return null
	for meth: String in ["select_elo", "get_elo", "get_mode", "start"]:
		if not need_method(m, meth):
			return null
	return m


func test_menu_sem_save_abre_em_bronze() -> void:
	if use_tmp_default() == "":
		return
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(1)
	assert_eq(str(m.call(&"get_elo")), "bronze", "D-047/D-054: sem save, Bronze")
	assert_eq(str(m.call(&"get_mode")), "kiting")


func test_menu_com_save_corrompido_abre_em_bronze() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	write_raw(p, "{ isto nao e json ]]")
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(1)
	assert_eq(str(m.call(&"get_elo")), "bronze", "save corrompido nao quebra o menu")


func test_menu_abre_no_maior_elo_salvo() -> void:
	var p: String = use_tmp_default()
	if p == "" or not seed_highest(p, "esmeralda"):
		return
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(1)
	assert_eq(str(m.call(&"get_elo")), "esmeralda", "D-054: o menu abre no maior elo alcancado")


func test_menu_continua_livre_para_qualquer_elo() -> void:
	var p: String = use_tmp_default()
	if p == "" or not seed_highest(p, "ouro"):
		return
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(1)
	for elo: String in ["ferro", "desafiante", "bronze", "mestre"]:
		m.call(&"select_elo", elo)
		assert_eq(str(m.call(&"get_elo")), elo, "D-054/D-010: treino livre em %s" % elo)
	var b: Button = find_button(m, ["desafiante"])
	assert_true(is_active(b), "botao Desafiante continua habilitado mesmo abaixo do maior elo")
	var got: Array[Node] = capture(m)
	m.call(&"select_elo", "desafiante")
	m.call(&"start")
	if got.size() == 1 and need_method(got[0], "get_elo"):
		assert_eq(str(got[0].call(&"get_elo")), "desafiante")
	adopt(got)
	var st: Object = new_store(p)
	if st != null:
		assert_eq(str(st.call(&"highest_elo")), "ouro", "escolher elo no menu nao grava nada")


func test_promocao_reflete_no_proximo_menu() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	var k: Node = kiting_mode("diamante", 5)
	if k == null:
		return
	await win_kiting(k)
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(1)
	assert_eq(str(m.call(&"get_elo")), "mestre", "D-054: depois de vencer Diamante, o menu abre em Mestre")
