extends "res://tests/_support/seletor_d158.gd"
## D-158 fase 4: tela do Seletor (res://src/ui/seletor.tscn), aberta pela montagem (botao "Seletor"), na
## linguagem da D-137/D-145 (HudTheme): lista armas e tomos (e itens, ganho da fase 3, por categoria) com
## liga/desliga, salva no ProgressStore, respeita o minimo por categoria. A Loja vende o seletor.
## Contrato: tests/CONTRATO_progressao_d158_f4.md, secoes "Tela do Seletor", "Loja" e "Montagem".

const TOL: float = 0.06


# --- Loja ---------------------------------------------------------------------------

func _shop() -> Node:
	var s: Node = spawn_nav(SHOP_SCENE)
	if s == null:
		return null
	for meth: String in SHOP_METHODS:
		if not need_method(s, meth):
			return null
	await step(1)
	return s


func _shop_button(root: Node) -> Button:
	var it: Resource = shop_item(SELECTOR_ID)
	if it == null:
		return null
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.text.contains(str(it.get("name"))):
			return b
	fail_test("loja: falta o botao do recurso '%s'" % it.get("name"))
	return null


func test_loja_mostra_o_seletor_travado_com_as_missoes() -> void:
	var s: Node = await _shop()
	if s == null:
		return
	var b: Button = _shop_button(s)
	if b == null:
		return
	assert_true(b.is_visible_in_tree())
	assert_true(b.disabled, "travado nao compra")
	assert_eq(str(s.call(&"item_state", SELECTOR_ID)), LOCKED)
	var shown: String = b.text + "\n" + b.tooltip_text
	assert_true(shown.contains(str(SELECTOR_MISSIONS)) and shown.to_lower().contains("miss"),
		"mostra quantas missoes liberam (20) no botao ou na dica")


func test_loja_compra_o_seletor() -> void:
	var st: Object = selector_store(tmp_save)
	var cost: int = price(SELECTOR_ID)
	if st == null or cost <= 0:
		return
	complete_missions(st, SELECTOR_MISSIONS)
	# D-158 fase 4 (+ fase 1): as missoes ja pagam Perolas; o saldo e medido, nao suposto zero.
	var base: int = int(st.call(&"pearls"))
	st.call(&"add_pearls", maxi(cost - base, 0) + 7)
	var expected: int = maxi(base, cost) + 7 - cost
	var s: Node = await _shop()
	if s == null:
		return
	var b: Button = _shop_button(s)
	if b == null:
		return
	assert_eq(str(s.call(&"item_state", SELECTOR_ID)), AVAILABLE)
	assert_true((b.text + "\n" + b.tooltip_text).contains(str(cost)), "liberado mostra o preco")
	assert_false(b.disabled, "liberado e com saldo: ativo")
	b.pressed.emit()
	await step(1)
	assert_eq(int(s.call(&"get_pearls")), expected, "gasta o preco")
	assert_eq(str(s.call(&"item_state", SELECTOR_ID)), OWNED)
	var after: Button = _shop_button(s)
	if after != null:
		assert_true(after.disabled)
		assert_true((after.text + "\n" + after.tooltip_text).to_lower().contains("comprad"))
	var again: Object = selector_store(tmp_save)
	if again != null:
		assert_true(bool(again.call(&"selector_unlocked")), "compra gravada")


# --- Montagem ------------------------------------------------------------------------

func _montagem() -> Node:
	var m: Node = spawn_nav(LOADOUT_SCENE)
	if m == null:
		return null
	await step(2)
	return m


func test_montagem_tem_o_botao_seletor_bloqueado_sem_compra() -> void:
	var m: Node = await _montagem()
	if m == null or not need_method(m, "open_selector"):
		return
	var b: Button = need_button(m, ["Seletor"])
	if b == null:
		return
	assert_true(b.is_visible_in_tree(), "o botao aparece mesmo bloqueado (descoberta)")
	assert_true(b.disabled, "sem o seletor comprado: inativo")
	assert_true(b.tooltip_text.contains("Loja"), "a dica manda para a Loja")
	var got: Array[Node] = capture(m)
	m.call(&"open_selector")
	assert_eq(got.size(), 0, "open_selector sem o seletor comprado nao abre nada")
	adopt(got)


func test_montagem_abre_o_seletor_comprado() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	var m: Node = await _montagem()
	if m == null or not need_method(m, "open_selector"):
		return
	var b: Button = need_button(m, ["Seletor"])
	if b == null:
		return
	assert_true(is_active(b), "comprado: ativo")
	var got: Array[Node] = capture(m)
	b.pressed.emit()
	assert_eq(got.size(), 1, "um scene_requested")
	if got.size() == 1:
		assert_eq(got[0].scene_file_path, SELECTOR_SCENE, "abre a tela do seletor")
	adopt(got)


# --- tela ----------------------------------------------------------------------------

func test_sem_compra_tudo_ligado_e_travado_com_aviso() -> void:
	var s: Node = await open_screen()
	if s == null:
		return
	assert_false(bool(s.call(&"is_unlocked")))
	for id: String in TOMES:
		assert_true(bool(s.call(&"is_enabled", "tomo", id)), "%s ligado" % id)
		var b: Button = option_button(s, "tomo", id)
		if b != null:
			assert_true(b.disabled, "sem o seletor comprado os botoes ficam inativos")
			assert_true(b.button_pressed, "e ligados")
	assert_false(bool(s.call(&"toggle", "tomo", "dano")), "toggle sem compra nao muda")
	assert_true(visible_text(s).contains("Loja"), "o aviso manda para a Loja")


func test_lista_tomos_com_nome_e_secao() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	var s: Node = await open_screen()
	if s == null:
		return
	assert_true(bool(s.call(&"is_unlocked")))
	var params: Resource = selector_params()
	if params == null:
		return
	var txt: String = visible_text(s)
	assert_true(txt.contains(str(params.call(&"category_name", "tomo"))), "titulo da secao de tomos")
	var lp: Resource = load("res://data/nivel_partida.tres")
	for id: String in TOMES:
		var b: Button = option_button(s, "tomo", id)
		if b == null:
			continue
		assert_true(b.is_visible_in_tree(), "%s aparece" % id)
		assert_true(b.toggle_mode, "%s e liga/desliga" % id)
		assert_true(b.button_pressed and not b.disabled, "%s comeca ligado e ativo" % id)
		var t: Resource = lp.call(&"get_tome", id) as Resource if lp != null else null
		if t != null:
			assert_true(b.text.contains(str(t.get("name"))), "%s mostra o nome do tomo" % id)
	assert_false(txt.contains(str(params.call(&"category_name", "item"))), "sem itens: a secao nao aparece")
	assert_false(txt.contains(str(params.call(&"category_name", "arma"))), "sem armas compradas: a secao nao aparece")


func test_secao_de_armas_so_com_armas_compradas() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st) or not buy_weapon(st, "arco_longo"):
		return
	var s: Node = await open_screen()
	if s == null:
		return
	var params: Resource = selector_params()
	if params == null:
		return
	assert_true(visible_text(s).contains(str(params.call(&"category_name", "arma"))), "secao de armas aparece")
	var b: Button = option_button(s, "arma", "arco_longo")
	if b != null:
		assert_true(b.text.contains(str(arsenal().call(&"item_name", "arco_longo"))), "nome da arma")
	assert_null(_find_option(s, "arma", "jato_agua"), "o Jato d'Agua (padrao) nao esta na lista")
	assert_null(_find_option(s, "arma", "besta_rapida"), "arma nao comprada nao esta na lista")


func _find_option(root: Node, cat: String, id: String) -> Button:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.has_meta(META_KEY) and str(b.get_meta(META_KEY)) == key(cat, id):
			return b
	return null


func test_apertar_desliga_e_salva() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	var s: Node = await open_screen()
	if s == null:
		return
	var b: Button = option_button(s, "tomo", "dano")
	if b == null:
		return
	b.pressed.emit()
	await step(1)
	assert_false(bool(s.call(&"is_enabled", "tomo", "dano")), "desligou")
	assert_false(b.button_pressed, "o botao mostra desligado")
	assert_true((b.text + "\n" + b.tooltip_text).to_lower().contains("deslig"), "texto/dica diz 'desligado'")
	var again: Object = selector_store(tmp_save)
	if again != null:
		assert_false(bool(again.call(&"selector_enabled", "tomo", "dano")), "gravado no ProgressStore")
	b.pressed.emit()
	await step(1)
	assert_true(bool(s.call(&"is_enabled", "tomo", "dano")), "apertar de novo religa")
	assert_true(b.button_pressed)
	var third: Object = selector_store(tmp_save)
	if third != null:
		assert_true(bool(third.call(&"selector_enabled", "tomo", "dano")), "religar tambem grava")


func test_abre_com_o_que_estava_salvo() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	st.call(&"set_selector_enabled", "tomo", "vida", false)
	st.call(&"set_selector_enabled", "tomo", "coleta", false)
	var s: Node = await open_screen()
	if s == null:
		return
	assert_false(bool(s.call(&"is_enabled", "tomo", "vida")))
	assert_false(bool(s.call(&"is_enabled", "tomo", "coleta")))
	assert_true(bool(s.call(&"is_enabled", "tomo", "dano")))
	var b: Button = option_button(s, "tomo", "vida")
	if b != null:
		assert_false(b.button_pressed, "botao abre desligado")


func test_minimo_por_categoria_na_tela() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	var s: Node = await open_screen()
	if s == null:
		return
	assert_true(visible_text(s).to_lower().contains("mínimo"), "a tela informa o minimo (ex.: 'mínimo 3')")
	assert_true(visible_text(s).contains(str(TOME_MIN)), "e o numero do minimo")
	var off: int = 0
	var refused: Array[String] = []
	for id: String in TOMES:
		var b: Button = option_button(s, "tomo", id)
		if b == null:
			return
		b.pressed.emit()
		await step(1)
		if bool(s.call(&"is_enabled", "tomo", id)):
			refused.append(id)
			assert_true(b.button_pressed, "recusado: o botao continua ligado")
		else:
			off += 1
	assert_eq(off, TOMES.size() - TOME_MIN, "D-171: so 9 dos 12 desligam")
	assert_eq(refused.size(), TOME_MIN, "3 ficam ligados")
	for id: String in refused:
		var b2: Button = option_button(s, "tomo", id)
		if b2 != null:
			assert_true((b2.text + "\n" + b2.tooltip_text).to_lower().contains("mínimo") or b2.disabled,
				"o ultimo ligado explica o minimo (ou fica inativo)")
	assert_false(bool(s.call(&"toggle", "tomo", refused[0])), "toggle abaixo do minimo = false")
	var again: Object = selector_store(tmp_save)
	if again != null:
		assert_eq((again.call(&"selector_off") as Array).size(), TOMES.size() - TOME_MIN, "o save tambem respeita")


func test_categorias_da_tela() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	var s: Node = await open_screen()
	if s == null:
		return
	assert_eq(Array(s.call(&"category_ids") as PackedStringArray), ["tomo"],
		"so as categorias com opcoes (hoje tomos; armas e itens entram quando houver)")
	assert_eq((s.call(&"option_ids", "tomo") as PackedStringArray).size(), TOMES.size())


func test_voltar_vai_a_montagem() -> void:
	var s: Node = await open_screen()
	if s == null:
		return
	var got: Array[Node] = capture(s)
	assert_true(press(s, ["Voltar"]), "botao Voltar")
	assert_eq(got.size(), 1)
	if got.size() == 1:
		assert_eq(got[0].scene_file_path, LOADOUT_SCENE, "Voltar abre a montagem")
	adopt(got)


# --- visual (D-137/D-145) ----------------------------------------------------------------

func _palette() -> Array[Color]:
	var t: HudTheme = HudTheme.get_default()
	var base: Array[Color] = [t.painel, t.slot, t.texto, t.texto_suave, t.contorno, t.destaque, t.sombra]
	for c: Color in t.icone_rampa:
		base.append(c)
	return base


func _near_palette(c: Color) -> bool:
	if c.a <= 0.02:
		return true
	var pal: Array[Color] = _palette()
	for i: int in pal.size():
		if _rgb_dist(c, pal[i]) <= TOL:
			return true
		for j: int in range(i + 1, pal.size()):
			if _dist_to_segment(c, pal[i], pal[j]) <= TOL:
				return true
	return false


func _rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _dist_to_segment(c: Color, a: Color, b: Color) -> float:
	var p: Vector3 = Vector3(c.r, c.g, c.b)
	var va: Vector3 = Vector3(a.r, a.g, a.b)
	var vb: Vector3 = Vector3(b.r, b.g, b.b)
	var ab: Vector3 = vb - va
	var t: float = 0.0 if ab.length_squared() < 1e-9 else clampf((p - va).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(va + ab * t)


func _collect_controls(n: Node, out: Array[Control]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Control:
		out.append(n as Control)
	for c: Node in n.get_children():
		_collect_controls(c, out)


func test_painel_musgo_do_hud_theme() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	var s: Node = await open_screen()
	if s == null:
		return
	var t: HudTheme = HudTheme.get_default()
	var found: bool = false
	var all: Array[Control] = []
	_collect_controls(s, all)
	for c: Control in all:
		if not (c is PanelContainer):
			continue
		var sb: StyleBox = (c as PanelContainer).get_theme_stylebox(&"panel")
		if sb is StyleBoxFlat:
			var bg: Color = (sb as StyleBoxFlat).bg_color
			if _rgb_dist(bg, t.painel) <= TOL and bg.a >= 0.6 and bg.a <= 0.8:
				found = true
	assert_true(found, "D-158 f4: o seletor usa o painel musgo translucido do HudTheme")


func test_textos_e_botoes_na_paleta_ligado_e_desligado() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	st.call(&"set_selector_enabled", "tomo", "dano", false)
	var s: Node = await open_screen()
	if s == null:
		return
	var all: Array[Control] = []
	_collect_controls(s, all)
	for c: Control in all:
		if c is Label:
			var col: Color = (c as Label).get_theme_color(&"font_color")
			assert_true(_near_palette(col), "texto '%s' na paleta (veio %s)" % [(c as Label).text, col.to_html()])
		elif c is Button:
			var b: Button = c as Button
			for k: StringName in [&"font_color", &"font_disabled_color"]:
				var col: Color = b.get_theme_color(k)
				assert_true(_near_palette(col), "botao '%s' %s na paleta (veio %s)" % [b.text, k, col.to_html()])
			if b.has_meta(META_KEY):
				assert_gte(b.get_global_rect().size.y, 36.0, "botao de opcao >= 36 px (legibilidade)")
