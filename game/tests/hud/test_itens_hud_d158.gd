extends "res://tests/_support/contract_test.gd"
## D-158 fase 3: HUD dos itens na linguagem da D-137 — contador do ouro da partida, lista dos itens
## com a cor da raridade e as pilhas, e o preco em cima de cada bau (com a tecla quando ela esta perto).
## Contrato: tests/CONTRATO_progressao_d158_f3.md (§8).

const I := preload("res://tests/_support/itens_d158.gd")
const H := preload("res://tests/_support/hud_d137.gd")
const MAP_SEED: int = 1001
const COLOR_TOL: float = 0.06


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "loot": true, "pickup_drop_chance": 0.0,
		"item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0, "chest_count": 0,
		"unlocked_items": Array(I.ids())}
	full.merge(cfg, true)
	var m: Node = spawn_mode(I.SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	if not need_method(m, "get_loot"):
		return null
	await _step(3)
	return m


func _loot(m: Node) -> Node:
	var l: Node = m.call(&"get_loot") as Node if m != null else null
	if l == null:
		fail_test("contrato D-158 f3: get_loot() com 'loot' = true")
		return null
	for meth: String in ["add_gold", "get_gold", "add_item", "spawn_chest", "get_chest_label", "get_chests", "open_chest"]:
		if not need_method(l, meth):
			return null
	return l


func _ctl(m: Node, name: String) -> Control:
	var n: Node = m.find_child(name, true, false)
	if n == null or not (n is Control):
		fail_test("contrato D-158 f3: falta o Control '%s' no HUD" % name)
		return null
	return n as Control


static func _screen_rect(c: Control) -> Rect2:
	var xf: Transform2D = c.get_global_transform_with_canvas()
	return Rect2(xf * Vector2.ZERO, c.size * xf.get_scale())


func _texts(c: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var nodes: Array[Node] = [c]
	nodes.append_array(c.find_children("*", "Label", true, false))
	for n: Node in nodes:
		var l: Label = n as Label
		if l != null and l.is_visible_in_tree():
			parts.append(l.text)
	return " ".join(parts)


func _labels_creme(root: Node, ctx: String) -> void:
	var n: int = 0
	for c: Node in root.find_children("*", "Label", true, false):
		var l: Label = c as Label
		if l == null or not l.is_visible_in_tree() or l.text.strip_edges() == "":
			continue
		n += 1
		var fc: Color = l.get_theme_color(&"font_color")
		assert_false(H.is_neon(fc), "%s: texto sem neon (%s)" % [ctx, H.hex(fc)])
		assert_true(H.same_rgb(fc, H.CREME) or H.same_rgb(fc, H.CREME_SUAVE),
			"%s: texto '%s' creme da D-137 (%s)" % [ctx, l.text.left(20), H.hex(fc)])
	assert_gt(n, 0, "%s: tem texto" % ctx)


func _no_overlap(m: Node, r: Rect2, ctx: String) -> void:
	var vp: Rect2 = Rect2(Vector2.ZERO, m.get_viewport().get_visible_rect().size)
	assert_true(vp.grow(1.0).encloses(r), "%s inteiro na tela (%s em %s)" % [ctx, r, vp])
	for nm: String in ["HudDock", "XpBar"]:
		var o: Node = m.find_child(nm, true, false)
		if o is Control and (o as Control).is_visible_in_tree():
			assert_false(_screen_rect(o as Control).grow(-1.0).intersects(r), "%s nao cobre %s" % [ctx, nm])
	if m.has_method(&"get_boss_bar"):
		var boss: Control = m.call(&"get_boss_bar") as Control
		if boss != null and boss.is_visible_in_tree():
			assert_false(_screen_rect(boss).grow(-1.0).intersects(r), "%s nao cobre a barra do chefe" % ctx)


# === ouro ======================================================================================

func test_contador_de_ouro() -> void:
	var m: Node = await _mode({"leveling": true})
	var l: Node = _loot(m)
	if l == null:
		return
	var gc: Control = _ctl(m, "GoldCounter")
	if gc == null:
		return
	assert_true(gc.is_visible_in_tree(), "GoldCounter visivel na partida")
	assert_true(_texts(gc).contains("0"), "comeca mostrando 0 ('%s')" % _texts(gc))
	l.call(&"add_gold", 37.0)
	await _step(3)
	assert_true(_texts(gc).contains(str(int(l.call(&"get_gold")))), "mostra o ouro atual ('%s')" % _texts(gc))
	assert_false(_texts(gc).contains("Pérola"), "o contador e do ouro da partida, nao das Perolas")
	_labels_creme(gc, "GoldCounter")
	_no_overlap(m, _screen_rect(gc), "GoldCounter")


# === lista dos itens ===========================================================================

func test_lista_dos_itens_com_raridade_e_pilhas() -> void:
	var m: Node = await _mode()
	var l: Node = _loot(m)
	if l == null:
		return
	var list: Control = _ctl(m, "LootItems")
	if list == null:
		return
	var p: Resource = load(I.PARAMS)
	l.call(&"add_item", "pedra_de_amolar")
	l.call(&"add_item", "pedra_de_amolar")
	l.call(&"add_item", "olho_de_coral")
	l.call(&"add_item", "lagrima_da_lua")
	await _step(3)
	var by_id: Dictionary = {}
	for n: Node in list.find_children("*", "Control", true, false):
		if n.has_meta(&"item_id"):
			by_id[str(n.get_meta(&"item_id"))] = n
	assert_eq(by_id.size(), 3, "um Control (meta item_id) por item: %s" % str(by_id.keys()))
	for id: String in ["pedra_de_amolar", "olho_de_coral", "lagrima_da_lua"]:
		var c: Control = by_id.get(id) as Control
		if c == null:
			fail_test("LootItems sem o item %s" % id)
			continue
		var it: Resource = p.call(&"get_item", id) as Resource
		var rar: String = str(it.get("rarity"))
		assert_true(c.is_visible_in_tree(), "%s visivel" % id)
		assert_eq(str(c.get_meta(&"rarity", "")), rar, "%s: meta rarity" % id)
		var want: Color = p.call(&"rarity_color", rar) as Color
		var has: bool = false
		for col: Color in I.drawn_colors(c):
			if col.a > 0.3 and H.same_rgb(col, want, COLOR_TOL):
				has = true
		assert_true(has, "%s: desenha a cor da raridade %s (%s)" % [id, rar, H.hex(want)])
		var shown: String = _texts(c) + " " + c.tooltip_text
		for ch: Node in c.find_children("*", "Control", true, false):
			shown += " " + (ch as Control).tooltip_text
		assert_true(shown.contains(str(it.get("name"))), "%s: nome no texto ou na dica" % id)
		assert_true(shown.contains(str(p.call(&"rarity_name", rar))), "%s: nome da raridade no texto ou na dica" % id)
		assert_true(_screen_rect(c).size.x > 4.0, "%s: tem tamanho" % id)
	var pedra: Control = by_id.get("pedra_de_amolar") as Control
	if pedra != null:
		assert_true(_texts(pedra).contains("2"), "2 pilhas aparecem ('%s')" % _texts(pedra))
	for col: Color in I.drawn_colors(list):
		assert_false(H.is_neon(col), "LootItems sem neon (%s)" % H.hex(col))
	_no_overlap(m, _screen_rect(list), "LootItems")


func test_lista_vazia_sem_itens_e_nada_criado_por_quadro() -> void:
	var m: Node = await _mode()
	var l: Node = _loot(m)
	if l == null:
		return
	var list: Control = _ctl(m, "LootItems")
	if list == null:
		return
	var shown: int = 0
	for n: Node in list.find_children("*", "Control", true, false):
		if n.has_meta(&"item_id") and (n as Control).is_visible_in_tree():
			shown += 1
	assert_eq(shown, 0, "sem itens, nenhuma entrada")
	l.call(&"add_item", "concha_vital")
	await _step(2)
	var count: int = list.find_children("*", "", true, false).size()
	await _step(30)
	assert_eq(list.find_children("*", "", true, false).size(), count, "o HUD nao cria nos por quadro")


# === preco no bau ==============================================================================

func test_bau_mostra_preco_gratis_e_tecla() -> void:
	var m: Node = await _mode()
	var l: Node = _loot(m)
	if l == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var at: Vector3 = p.global_position
	var paid: int = int(l.call(&"spawn_chest", at.x + 1.0, at.z, false, "comum"))
	var free: int = int(l.call(&"spawn_chest", at.x - 1.0, at.z, true, "incomum"))
	await _step(3)
	var lp: Label3D = l.call(&"get_chest_label", paid) as Label3D
	var lf: Label3D = l.call(&"get_chest_label", free) as Label3D
	if lp == null or lf == null:
		fail_test("contrato D-158 f3: get_chest_label devolve o Label3D do bau")
		return
	var price: int = int(((l.call(&"get_chests") as Array)[paid] as Dictionary)["price"])
	assert_true(lp.is_visible_in_tree(), "preco visivel")
	assert_true(lp.text.contains(str(price)), "bau pago mostra o preco ('%s')" % lp.text)
	assert_true(lf.text.contains("Grátis"), "bau gratis mostra 'Grátis' ('%s')" % lf.text)
	assert_true(lp.text.contains("[G]"), "perto: mostra a tecla [G] ('%s')" % lp.text)
	assert_false(H.is_neon(lp.modulate), "texto do preco sem neon")
	var poor: Color = lp.modulate
	l.call(&"add_gold", float(price))
	await _step(3)
	assert_ne(lp.modulate, poor, "a cor do preco muda quando o ouro paga")
	assert_true(H.same_rgb(lp.modulate, H.CREME) or H.same_rgb(lp.modulate, H.CREME_SUAVE) or H.same_rgb(lp.modulate, H.FOLHA),
		"com ouro: creme/folha (%s)" % H.hex(lp.modulate))
	l.call(&"open_chest", paid)
	await _step(3)
	assert_false(lp.is_visible_in_tree(), "bau aberto esconde o preco")
	var price2: int = int(l.call(&"get_chest_price"))
	var far_i: int = int(l.call(&"spawn_chest", at.x + 30.0, at.z + 30.0, false, "comum"))
	await _step(3)
	var lfar: Label3D = l.call(&"get_chest_label", far_i) as Label3D
	if lfar != null:
		assert_true(lfar.text.contains(str(price2)), "o preco novo aparece nos outros baus ('%s')" % lfar.text)
		assert_false(lfar.text.contains("[G]"), "longe: sem a dica da tecla ('%s')" % lfar.text)
