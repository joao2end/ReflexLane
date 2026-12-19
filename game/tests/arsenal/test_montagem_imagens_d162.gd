extends "res://tests/_support/imagens_d162.gd"
## D-162: na Montagem cada armadura e cada arma mostra a sua imagem quadrada (a mesma miniatura da
## Loja) dentro do cartao; travada ou liberada e nao comprada fica apagada (nao some); a escolha nao
## cria nos; a tela continua nos 45% da largura da D-145 (heroina vestida a direita) em 1280x720 e
## 1920x1080.
## Contrato: tests/CONTRATO_imagens_loja_d162.md, secao "Montagem".

const SETUP: Dictionary = {"level": "medio", "submode": "misto", "duration_s": 300.0}


func _loadout() -> Node:
	var s: Node = spawn_nav(LOADOUT_SCENE, null, SETUP)
	if s == null:
		return null
	if not need_method(s, "get_item_image"):
		return null
	await settle()
	return s


func test_toda_peca_da_montagem_mostra_a_imagem() -> void:
	var s: Node = await _loadout()
	if s == null:
		return
	var mini: GDScript = miniaturas()
	var textures: Dictionary = {}
	for id: String in loadout_ids():
		var img: TextureRect = image_node(s, id)
		if img == null:
			continue
		var card: Button = card_of(s, id)
		assert_true(img.is_visible_in_tree(), "D-162: a imagem de %s aparece na montagem" % id)
		if card != null:
			assert_true(card.is_ancestor_of(img), "D-162: a imagem de %s fica dentro do cartao" % id)
		assert_not_null(img.texture, "D-162: %s com textura" % id)
		if img.texture == null:
			continue
		assert_eq(img.texture.resource_path, mini_path(id), "D-162: %s mostra a propria miniatura" % id)
		if mini != null and mini.has_method(&"texture_for"):
			assert_same(img.texture, mini.call(&"texture_for", id), "D-162: %s usa a mesma textura da Loja (cache)" % id)
		assert_false(textures.has(img.texture), "D-162: %s e %s com a mesma imagem" % [id, textures.get(img.texture, "")])
		textures[img.texture] = id
		var r: Rect2 = img.get_global_rect()
		assert_true(absf(r.size.x - r.size.y) <= SQUARE_EPS, "D-162: imagem de %s quadrada (%s)" % [id, r.size])
		assert_gte(minf(r.size.x, r.size.y), MIN_IMAGE_LOGICAL - 0.01, "D-162: imagem de %s >= %d px" % [id,
			int(MIN_IMAGE_LOGICAL)])


func test_travada_e_na_loja_apagadas_comprada_viva() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	# arco_longo comprado; besta_rapida liberada na Loja e nao comprada; o resto travado.
	if not earn_and_buy(st, {"kills": 50}, "arco_longo"):
		fail_test("apoio: nao comprou o arco_longo")
		return
	st.call(&"add_mission_stats", {"phase_won_any": 3})
	var s: Node = await _loadout()
	if s == null:
		return
	var owned: PackedStringArray = [DEFAULT_ARMOR, DEFAULT_WEAPON, "arco_longo"]
	for id: String in loadout_ids():
		var img: TextureRect = image_node(s, id)
		if img == null:
			continue
		var t: Color = tint_of(img)
		assert_true(img.is_visible_in_tree(), "D-162: %s continua com a imagem visivel" % id)
		if owned.has(id):
			assert_true(is_live(t), "D-162: %s comprada/padrao com a imagem viva (tinta %s)" % [id, t])
		else:
			assert_true(is_dim(t), "D-162: %s %s apagada, ainda visivel (tinta %s)" % [id, state_of(st, id), t])


func test_escolher_pecas_nao_cria_nos() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	earn_and_buy(st, {"kills": 50}, "arco_longo")
	var s: Node = await _loadout()
	if s == null:
		return
	assert_true(ui_subviewports(s).is_empty(), "D-162: a Montagem nao renderiza miniaturas na tela (sao PNGs prontos)")
	var imgs: Dictionary = {}
	for id: String in loadout_ids():
		var img: TextureRect = image_node(s, id)
		if img != null:
			imgs[id] = [img, img.texture]
	var nodes: int = ui_node_count(s)
	s.call(&"toggle_weapon", DEFAULT_WEAPON)
	s.call(&"toggle_weapon", "arco_longo")
	s.call(&"select_armor", DEFAULT_ARMOR)
	await settle(30)
	assert_eq(ui_node_count(s), nodes, "D-162: trocar a arma e 30 quadros sem criar nos na Montagem")
	for id: String in imgs:
		var img: TextureRect = image_node(s, id)
		assert_same(img, imgs[id][0], "D-162: %s mantem o mesmo no de imagem" % id)
		if img != null:
			assert_same(img.texture, imgs[id][1], "D-162: %s mantem a mesma textura" % id)


func test_layout_nos_45_por_cento_em_1280x720_e_1920x1080() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = view_of(win)
		var made: Array = await screen_in(LOADOUT_SCENE, view, SETUP)
		if made.is_empty():
			return
		var vp: SubViewport = made[0]
		var s: Node = made[1]
		if not need_method(s, "get_item_image"):
			return
		var images: Array[TextureRect] = []
		for id: String in loadout_ids():
			var img: TextureRect = image_node(s, id)
			if img != null:
				images.append(img)
		assert_eq(images.size(), loadout_ids().size(), "D-162: toda peca com imagem @%dx%d" % [int(win.x), int(win.y)])
		var bad: Array[String] = layout_problems(s, view, LOADOUT_MAX_RIGHT, images)
		assert_true(bad.is_empty(), "D-162/D-145: Montagem @%dx%d legivel, dentro da tela e nos 45%% da largura: %s" % [
			int(win.x), int(win.y), "; ".join(bad.slice(0, 12))])
		vp.queue_free()
		await settle()
