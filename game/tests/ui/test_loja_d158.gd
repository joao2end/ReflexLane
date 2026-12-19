extends "res://tests/_support/progressao_d158.gd"
## D-158 fase 1: tela da Loja (res://src/ui/loja.tscn), aberta pelo menu, na linguagem visual da
## D-137/D-145 (HudTheme): cada peca com estado travada / liberada (preco) / comprada e a missao que
## a libera; a compra gasta Perolas, persiste e nao acontece sem saldo.
## Contrato: tests/CONTRATO_progressao_d158_f1.md, secao "Loja".

## Distancia RGB maxima ate uma cor do HudTheme (ou mistura de duas), como na D-145.
const TOL: float = 0.06


func _shop() -> Node:
	var s: Node = spawn_nav(SHOP_SCENE)
	if s == null:
		return null
	for meth: String in SHOP_METHODS:
		if not need_method(s, meth):
			return null
	await step(1)
	return s


func _item_name(id: String) -> String:
	var a: Resource = arsenal()
	if a == null:
		return ""
	if WEAPON_IDS.has(id) or ARMOR_IDS.has(id):
		return str(a.call(&"item_name", id))
	var it: Resource = shop_item(id)
	return str(it.get("name")) if it != null else ""


func _button(root: Node, id: String) -> Button:
	var nm: String = _item_name(id)
	if nm == "":
		return null
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.text.contains(nm):
			return b
	fail_test("loja: falta o botao da peca '%s' (%s)" % [nm, id])
	return null


## Texto do botao, da dica e da tela (o estado/missao pode estar em qualquer um deles).
func _shown(root: Node, b: Button) -> String:
	return b.text + "\n" + b.tooltip_text + "\n" + visible_text(root)


func test_lista_todas_as_pecas_travadas_no_save_novo() -> void:
	var s: Node = await _shop()
	if s == null:
		return
	for id: String in SHOP_IDS:
		var b: Button = _button(s, id)
		if b == null:
			continue
		assert_true(b.is_visible_in_tree(), "%s aparece mesmo travada" % id)
		assert_true(b.disabled, "D-158: %s travada nao compra" % id)
		assert_eq(str(s.call(&"item_state", id)), LOCKED, "%s travada" % id)
	assert_eq(int(s.call(&"get_pearls")), 0)


func test_saldo_de_perolas_na_tela() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	st.call(&"add_pearls", 437)
	var s: Node = await _shop()
	if s == null:
		return
	assert_eq(int(s.call(&"get_pearls")), 437, "abre com o saldo salvo")
	var txt: String = visible_text(s)
	assert_true(txt.contains(CURRENCY), "o nome da moeda aparece ('%s')" % CURRENCY)
	assert_true(txt.contains("437"), "o saldo aparece na tela")


func test_peca_travada_mostra_a_missao_que_libera() -> void:
	var s: Node = await _shop()
	if s == null:
		return
	for pair: Array in [["arco_longo", "abates_50"], ["armadura_vento", "quase_40"], ["lanca_geada", "survivor_6min"]]:
		var mi: Resource = mission(str(pair[1]))
		var b: Button = _button(s, str(pair[0]))
		if mi == null or b == null:
			continue
		assert_true(_shown(s, b).contains(str(mi.get("name"))),
			"%s travada mostra a missao '%s'" % [pair[0], mi.get("name")])
	for i: int in SLOT_IDS.size():
		var b: Button = _button(s, SLOT_IDS[i])
		if b == null:
			continue
		var shown: String = b.text + "\n" + b.tooltip_text
		assert_true(shown.contains(str(SLOT_MISSIONS[i])) and shown.to_lower().contains("miss"),
			"%s mostra quantas missoes liberam (%d) no botao ou na dica" % [SLOT_IDS[i], SLOT_MISSIONS[i]])


func test_liberada_mostra_o_preco_e_habilita_com_saldo() -> void:
	var st: Object = shop_store(tmp_save)
	var cost: int = price("arco_longo")
	if st == null or cost <= 0:
		return
	st.call(&"add_mission_stats", {"kills": 50, "phase_won_any": 3})
	st.call(&"add_pearls", cost)
	var s: Node = await _shop()
	if s == null:
		return
	var arco: Button = _button(s, "arco_longo")
	if arco == null:
		return
	assert_eq(str(s.call(&"item_state", "arco_longo")), AVAILABLE)
	assert_true((arco.text + "\n" + arco.tooltip_text).contains(str(cost)), "D-158: liberada mostra o preco")
	assert_false(arco.disabled, "liberada e com saldo: botao ativo")
	var besta: Button = _button(s, "besta_rapida")
	if besta != null and price("besta_rapida") > cost:
		assert_true(besta.disabled, "liberada sem saldo: botao inativo")


func test_apertar_compra_atualiza_e_persiste() -> void:
	var st: Object = shop_store(tmp_save)
	var cost: int = price("arco_longo")
	if st == null or cost <= 0:
		return
	st.call(&"add_mission_stats", {"kills": 50})
	st.call(&"add_pearls", cost + 3)
	var s: Node = await _shop()
	if s == null:
		return
	var b: Button = _button(s, "arco_longo")
	if b == null:
		return
	b.pressed.emit()
	await step(1)
	assert_eq(int(s.call(&"get_pearls")), 3, "a compra gasta o preco")
	assert_true(visible_text(s).contains("3"), "saldo novo na tela")
	assert_eq(str(s.call(&"item_state", "arco_longo")), OWNED, "comprada")
	var after: Button = _button(s, "arco_longo")
	if after != null:
		assert_true(after.disabled, "comprada nao compra de novo")
		assert_true(_shown(s, after).to_lower().contains("comprad"), "mostra que esta comprada")
	var again: Object = shop_store(tmp_save)
	if again != null:
		assert_true(bool(again.call(&"is_unlocked", "arco_longo")), "compra gravada no save")
		assert_eq(int(again.call(&"pearls")), 3)


func test_buy_sem_saldo_nao_muda_nada() -> void:
	var st: Object = shop_store(tmp_save)
	var cost: int = price("arco_longo")
	if st == null or cost <= 0:
		return
	st.call(&"add_mission_stats", {"kills": 50})
	st.call(&"add_pearls", cost - 1)
	var s: Node = await _shop()
	if s == null:
		return
	assert_false(bool(s.call(&"buy", "arco_longo")), "D-158: sem saldo nao compra")
	assert_eq(int(s.call(&"get_pearls")), cost - 1)
	assert_eq(str(s.call(&"item_state", "arco_longo")), AVAILABLE)
	assert_false(bool(s.call(&"buy", "besta_rapida")), "travada nao compra")


func test_comprar_espaco_de_arma() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	complete_missions(st, SLOT_MISSIONS[0])
	st.call(&"add_pearls", 100000)
	var s: Node = await _shop()
	if s == null:
		return
	assert_eq(str(s.call(&"item_state", "slot_2")), AVAILABLE, "5 missoes: 2o espaco liberado")
	assert_true(bool(s.call(&"buy", "slot_2")))
	var again: Object = shop_store(tmp_save)
	if again != null:
		assert_eq(int(again.call(&"weapon_slots")), 2, "espaco comprado na loja vale na montagem")


func test_voltar_vai_ao_menu() -> void:
	var s: Node = await _shop()
	if s == null:
		return
	var got: Array[Node] = capture(s)
	assert_true(press(s, ["Voltar"]), "botao Voltar")
	assert_eq(got.size(), 1)
	if got.size() == 1:
		assert_eq(got[0].scene_file_path, MENU, "Voltar abre o menu")
	adopt(got)


func test_menu_tem_o_botao_loja() -> void:
	var m: Node = spawn_nav(MENU)
	if m == null or not need_method(m, "open_shop"):
		return
	await step(3)
	var loja: Button = need_button(m, ["Loja"])
	var hist: Button = need_button(m, ["Histórico"])
	if loja == null or hist == null:
		return
	assert_true(is_active(loja), "Loja visivel e ativa")
	assert_almost_eq(loja.get_global_rect().get_center().y, hist.get_global_rect().get_center().y, 4.0,
		"D-158: Loja na linha dos botoes secundarios do menu (D-145)")
	var got: Array[Node] = capture(m)
	assert_true(press(m, ["Loja"]), "D-158: botao Loja no menu")
	assert_eq(got.size(), 1, "Loja emite scene_requested uma vez")
	if got.size() == 1:
		assert_eq(got[0].scene_file_path, SHOP_SCENE, "Loja abre a tela da loja")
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
	var s: Node = await _shop()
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
	assert_true(found, "D-158: a loja usa o painel musgo translucido do HudTheme (D-137/D-145)")


func test_textos_e_botoes_na_paleta() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	st.call(&"add_mission_stats", {"kills": 50})
	st.call(&"add_pearls", 100000)
	st.call(&"buy", "arco_longo")
	st.call(&"add_mission_stats", {"phase_won_any": 3})
	var s: Node = await _shop()
	if s == null:
		return
	var all: Array[Control] = []
	_collect_controls(s, all)
	for c: Control in all:
		if c is Label:
			var col: Color = (c as Label).get_theme_color(&"font_color")
			assert_true(_near_palette(col), "texto '%s' na paleta do HudTheme (veio %s)" % [(c as Label).text, col.to_html()])
		elif c is Button:
			var b: Button = c as Button
			for key: StringName in [&"font_color", &"font_disabled_color"]:
				var col: Color = b.get_theme_color(key)
				assert_true(_near_palette(col), "botao '%s' %s na paleta (veio %s)" % [b.text, key, col.to_html()])
