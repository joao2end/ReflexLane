extends "res://tests/_support/imagens_d162.gd"
## D-162: na Loja cada peca (armas, armaduras, espacos de arma, Seletor e, com a fase 3 da D-158, os
## itens vendidos) mostra a sua imagem quadrada dentro do cartao; travada fica apagada (nao some);
## moldura na paleta da D-137; nada criado por quadro; cabe em 1280x720 e 1920x1080 (a Loja pode usar
## ate 96% da largura, D-162).
## Contrato: tests/CONTRATO_imagens_loja_d162.md, secao "Loja".


func _shop() -> Node:
	var s: Node = spawn_nav(SHOP_SCENE)
	if s == null:
		return null
	for meth: String in SHOP_METHODS:
		if not need_method(s, meth):
			return null
	if not need_method(s, "get_item_image"):
		return null
	await settle()
	return s


## Confere a imagem da peca `id`: TextureRect visivel dentro do cartao, com a miniatura do id.
func _check_image(s: Node, id: String) -> TextureRect:
	var img: TextureRect = image_node(s, id)
	if img == null:
		return null
	var card: Button = card_of(s, id)
	assert_true(img.is_visible_in_tree(), "D-162: a imagem de %s aparece" % id)
	assert_not_null(img.texture, "D-162: a imagem de %s tem textura" % id)
	if img.texture != null:
		assert_eq(img.texture.resource_path, mini_path(id), "D-162: %s mostra a propria miniatura" % id)
	if card != null:
		assert_true(card.is_ancestor_of(img), "D-162: a imagem de %s fica dentro do cartao da peca" % id)
	var r: Rect2 = img.get_global_rect()
	assert_true(absf(r.size.x - r.size.y) <= SQUARE_EPS, "D-162: imagem de %s quadrada (%s)" % [id, r.size])
	assert_gte(minf(r.size.x, r.size.y), MIN_IMAGE_LOGICAL - 0.01,
		"D-162: imagem de %s com >= %d px logicos" % [id, int(MIN_IMAGE_LOGICAL)])
	return img


func test_toda_peca_da_loja_mostra_a_imagem() -> void:
	var s: Node = await _shop()
	if s == null:
		return
	var textures: Dictionary = {}
	for id: String in shop_piece_ids(false):
		var img: TextureRect = _check_image(s, id)
		if img != null and img.texture != null:
			assert_false(textures.has(img.texture), "D-162: %s e %s com a mesma imagem" % [id, textures.get(img.texture, "")])
			textures[img.texture] = id


func test_travada_apagada_liberada_e_comprada_vivas() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	# arco_longo comprado; besta_rapida liberada (fase_3) e nao comprada; o resto travado.
	if not earn_and_buy(st, {"kills": 50}, "arco_longo"):
		fail_test("apoio: nao comprou o arco_longo")
		return
	st.call(&"add_mission_stats", {"phase_won_any": 3})
	assert_eq(state_of(st, "besta_rapida"), AVAILABLE, "apoio: besta liberada")
	var s: Node = await _shop()
	if s == null:
		return
	for id: String in shop_piece_ids(false):
		var img: TextureRect = image_node(s, id)
		if img == null:
			continue
		var t: Color = tint_of(img)
		var state: String = str(s.call(&"item_state", id))
		assert_true(img.is_visible_in_tree(), "D-162: %s (%s) continua com a imagem visivel" % [id, state])
		if state == LOCKED:
			assert_true(is_dim(t), "D-162: %s travada em tom apagado, ainda visivel (tinta %s)" % [id, t])
		else:
			assert_true(is_live(t), "D-162: %s %s com a imagem viva (tinta %s)" % [id, state, t])


func test_comprar_acende_a_imagem_sem_criar_nos() -> void:
	var st: Object = shop_store(tmp_save)
	var cost: int = price("arco_longo")
	if st == null or cost <= 0:
		return
	st.call(&"add_mission_stats", {"kills": 50})
	st.call(&"add_pearls", cost)
	var s: Node = await _shop()
	if s == null:
		return
	var before: TextureRect = image_node(s, "arco_longo")
	if before == null:
		return
	var tex: Texture2D = before.texture
	var nodes: int = ui_node_count(s)
	assert_true(bool(s.call(&"buy", "arco_longo")), "apoio: compra")
	await settle()
	var after: TextureRect = image_node(s, "arco_longo")
	assert_same(after, before, "D-162: a compra reaproveita a mesma imagem (sem recriar o cartao)")
	if after != null:
		assert_same(after.texture, tex, "D-162: mesma textura depois da compra")
		assert_true(is_live(tint_of(after)), "D-162: comprada com a imagem viva")
	assert_eq(ui_node_count(s), nodes, "D-162: comprar nao cria nem apaga nos")


func test_moldura_e_fundo_na_paleta() -> void:
	var s: Node = await _shop()
	if s == null:
		return
	for id: String in shop_piece_ids(false):
		var img: TextureRect = image_node(s, id)
		var card: Button = card_of(s, id)
		if img == null or card == null:
			continue
		var n: Node = img
		while n != null:
			var boxes: Array = []
			if n is PanelContainer or n is Panel:
				boxes.append((n as Control).get_theme_stylebox(&"panel"))
			if n is Button:
				for k: StringName in [&"normal", &"disabled"]:
					boxes.append((n as Control).get_theme_stylebox(k))
			for sb: Variant in boxes:
				if sb is StyleBoxFlat:
					var f: StyleBoxFlat = sb
					if f.bg_color.a > 0.05:
						assert_lte(palette_dist(f.bg_color), PALETTE_TOL,
							"D-162: fundo atras da imagem de %s na paleta da D-137 (%s)" % [id, f.bg_color])
					if f.border_color.a > 0.05 and (f.border_width_left + f.border_width_top) > 0:
						assert_lte(palette_dist(f.border_color), PALETTE_TOL,
							"D-162: moldura da imagem de %s na paleta da D-137 (%s)" % [id, f.border_color])
			if n == card:
				break
			n = n.get_parent()


func test_nada_criado_por_quadro() -> void:
	var s: Node = await _shop()
	if s == null:
		return
	assert_true(ui_subviewports(s).is_empty(), "D-162: a Loja nao renderiza miniaturas na tela (sao PNGs prontos)")
	var ids: PackedStringArray = shop_piece_ids(false)
	var tex: Dictionary = {}
	for id: String in ids:
		var img: TextureRect = image_node(s, id)
		if img != null:
			tex[id] = [img, img.texture]
	var nodes: int = ui_node_count(s)
	await settle(30)
	assert_eq(ui_node_count(s), nodes, "D-162: 30 quadros sem criar nos na Loja")
	for id: String in tex:
		var img: TextureRect = image_node(s, id)
		assert_same(img, tex[id][0], "D-162: %s mantem o mesmo no de imagem" % id)
		if img != null:
			assert_same(img.texture, tex[id][1], "D-162: %s mantem a mesma textura" % id)
	var s2: Node = await _shop()
	if s2 == null:
		return
	for id: String in tex:
		var img2: TextureRect = image_node(s2, id)
		if img2 != null:
			assert_same(img2.texture, tex[id][1], "D-162: reabrir a Loja reaproveita a textura de %s (cache)" % id)


func test_layout_cabe_em_1280x720_e_1920x1080() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = view_of(win)
		var made: Array = await screen_in(SHOP_SCENE, view)
		if made.is_empty():
			return
		var vp: SubViewport = made[0]
		var s: Node = made[1]
		if not need_method(s, "get_item_image"):
			return
		var images: Array[TextureRect] = []
		for id: String in shop_piece_ids():
			var img: TextureRect = image_node(s, id)
			if img != null:
				images.append(img)
		assert_eq(images.size(), shop_piece_ids().size(), "D-162: toda peca com imagem @%dx%d" % [int(win.x), int(win.y)])
		var bad: Array[String] = layout_problems(s, view, SHOP_MAX_RIGHT, images)
		assert_true(bad.is_empty(), "D-162: Loja @%dx%d legivel, sem sobreposicao e dentro da tela: %s" % [int(win.x),
			int(win.y), "; ".join(bad.slice(0, 12))])
		vp.queue_free()
		await settle()


func test_itens_da_fase_3_na_loja_com_imagem() -> void:
	if not has_phase3():
		pending("D-162: a fase 3 da D-158 (itens passivos) ainda nao existe; os 10 itens da Loja ganham imagem quando ela entrar")
		return
	var s: Node = await _shop()
	if s == null:
		return
	for id: String in phase3_shop_ids():
		var img: TextureRect = _check_image(s, id)
		if img != null:
			assert_true(is_dim(tint_of(img)), "D-162: item %s travado no save novo, imagem apagada" % id)
