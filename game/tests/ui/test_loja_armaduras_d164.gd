extends "res://tests/_support/progressao_d158.gd"
## D-164 (emenda a D-158 fase 1): na tela da Loja as armaduras aparecem numa secao propria, sem preco
## e sem compra: "Conquistada" (missao feita) ou "Missao: <nome>" (travada). Armas e espacos nao mudam.
## Contrato: tests/CONTRATO_armaduras_missao_d164.md, secao "Loja (tela)".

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


func _armor_button(root: Node, id: String) -> Button:
	var a: Resource = arsenal()
	if a == null:
		return null
	var nm: String = str(a.call(&"item_name", id))
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.text.contains(nm):
			return b
	fail_test("loja: falta o botao da armadura '%s' (%s)" % [nm, id])
	return null


func _shown(root: Node, b: Button) -> String:
	return b.text + "\n" + b.tooltip_text + "\n" + visible_text(root)


func test_quatro_armaduras_aparecem_sem_poder_comprar() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	st.call(&"add_pearls", 100000)
	var s: Node = await _shop()
	if s == null:
		return
	for id: String in ARMOR_IDS:
		var b: Button = _armor_button(s, id)
		if b == null:
			continue
		assert_true(b.is_visible_in_tree(), "%s aparece" % id)
		assert_true(b.disabled, "D-164: %s nao tem compra: botao sempre desabilitado, mesmo com saldo" % id)
		var own: String = b.text + "\n" + b.tooltip_text
		assert_false(own.contains(CURRENCY), "D-164: %s sem preco/moeda no botao" % id)
		assert_false(own.to_lower().contains("preço") or own.to_lower().contains("comprar"),
			"D-164: %s sem preco nem 'comprar' (veio '%s')" % [id, own])
		assert_false(bool(s.call(&"buy", id)), "D-164: buy da tela recusa a armadura %s" % id)
	assert_eq(int(s.call(&"get_pearls")), 100000, "nada gasto")


func test_travada_mostra_missao_e_conquistada_mostra_conquistada() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	st.call(&"add_mission_stats", {"near_misses": 40})
	var s: Node = await _shop()
	if s == null:
		return
	assert_eq(str(s.call(&"item_state", "armadura_vento")), CONQUERED, "D-164: missao feita = conquistada")
	assert_eq(str(s.call(&"item_state", "armadura_pedra")), LOCKED)
	assert_eq(str(s.call(&"item_state", DEFAULT_ARMOR)), CONQUERED, "o Traje e da heroina")
	var vento: Button = _armor_button(s, "armadura_vento")
	if vento != null:
		assert_true((vento.text + "\n" + vento.tooltip_text).contains("Conquistada"), "D-164: mostra 'Conquistada'")
	var traje: Button = _armor_button(s, DEFAULT_ARMOR)
	if traje != null:
		assert_true((traje.text + "\n" + traje.tooltip_text).contains("Conquistada"), "Traje: 'Conquistada'")
	for pair: Array in [["armadura_pedra", "survivor_3min"], ["armadura_relampago", "abates_300"]]:
		var b: Button = _armor_button(s, str(pair[0]))
		var mi: Resource = mission(str(pair[1]))
		if b == null or mi == null:
			continue
		var own: String = b.text + "\n" + b.tooltip_text
		assert_true(own.contains("Missão: " + str(mi.get("name"))),
			"D-164: %s travada mostra 'Missão: %s' no botao ou na dica (veio '%s')" % [pair[0], mi.get("name"), own])
		assert_false(own.contains("Conquistada"), "travada nao diz conquistada")


func test_estado_muda_quando_a_missao_e_feita_e_persiste() -> void:
	var s: Node = await _shop()
	if s == null:
		return
	assert_eq(str(s.call(&"item_state", "armadura_relampago")), LOCKED)
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	st.call(&"add_mission_stats", {"kills": 300})
	var s2: Node = await _shop()
	if s2 == null:
		return
	assert_eq(str(s2.call(&"item_state", "armadura_relampago")), CONQUERED, "D-164: reaberta, conquistada")


func test_armas_e_espacos_seguem_a_d158() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	st.call(&"add_mission_stats", {"kills": 50})
	st.call(&"add_pearls", 100000)
	var s: Node = await _shop()
	if s == null:
		return
	assert_eq(str(s.call(&"item_state", "arco_longo")), AVAILABLE, "arma: missao so libera")
	assert_true(bool(s.call(&"buy", "arco_longo")), "arma: Perolas compram")
	assert_eq(str(s.call(&"item_state", "arco_longo")), OWNED)


func test_textos_da_secao_de_armaduras_na_paleta() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	st.call(&"add_mission_stats", {"near_misses": 40})
	var s: Node = await _shop()
	if s == null:
		return
	var t: HudTheme = HudTheme.get_default()
	var pal: Array[Color] = [t.painel, t.slot, t.texto, t.texto_suave, t.contorno, t.destaque, t.sombra]
	for c: Color in t.icone_rampa:
		pal.append(c)
	for id: String in ARMOR_IDS:
		var b: Button = _armor_button(s, id)
		if b == null:
			continue
		for key: StringName in [&"font_color", &"font_disabled_color"]:
			var col: Color = b.get_theme_color(key)
			var ok: bool = col.a <= 0.02
			for p: Color in pal:
				if Vector3(col.r - p.r, col.g - p.g, col.b - p.b).length() <= TOL:
					ok = true
			# misturas de duas cores da paleta (como na D-158)
			for i: int in pal.size():
				for j: int in range(i + 1, pal.size()):
					var a: Vector3 = Vector3(pal[i].r, pal[i].g, pal[i].b)
					var ab: Vector3 = Vector3(pal[j].r, pal[j].g, pal[j].b) - a
					var pt: Vector3 = Vector3(col.r, col.g, col.b)
					var k: float = 0.0 if ab.length_squared() < 1e-9 else clampf((pt - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
					if pt.distance_to(a + ab * k) <= TOL:
						ok = true
			assert_true(ok, "armadura %s %s na paleta do HudTheme (veio %s)" % [id, key, col.to_html()])
