extends "res://tests/_support/progressao_d158.gd"
## D-158 fase 3: itens desbloqueaveis. Parte dos itens passivos ja comeca liberada; o resto entra na
## loja da fase 1: a missao do item o LIBERA na loja e comprar com Perolas o DESBLOQUEIA (entra no
## sorteio das partidas). Tela da Loja com um botao por item, raridade, missao e preco.
## Contrato: tests/CONTRATO_progressao_d158_f3.md (§7).

const I := preload("res://tests/_support/itens_d158.gd")


func _fresh() -> Object:
	var st: Object = shop_store(tmp_path())
	if st == null or not need_method(st, "unlocked_items"):
		return null
	return st


func _item(id: String) -> Resource:
	if not ResourceLoader.exists(I.PARAMS):
		fail_test("contrato D-158 f3: falta %s" % I.PARAMS)
		return null
	var p: Resource = load(I.PARAMS)
	if p == null or not need_method(p, "get_item"):
		return null
	return p.call(&"get_item", id) as Resource


func _price_of(id: String) -> int:
	var it: Resource = _item(id)
	return int(it.get("price")) if it != null else -1


## Contadores que concluem a missao `mid` (das 20 novas da fase 1).
func _stats_for(mid: String) -> Dictionary:
	for mm: Array in NEW_MISSIONS:
		if str(mm[0]) == mid:
			return {str(mm[1]): float(mm[2])}
	fail_test("missao %s nao esta na lista da fase 1" % mid)
	return {}


func test_save_novo_comeca_com_os_itens_liberados() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	# D-158 fase 3: compara como conjuntos (ids() ordena; starting_ids() vem na ordem dos dados).
	var esperados: Array = Array(I.starting_ids())
	esperados.sort()
	assert_eq(ids(st.call(&"unlocked_items")), esperados, "save novo: os 10 itens que comecam liberados")
	for id: String in I.starting_ids():
		assert_eq(state_of(st, id), OWNED, "%s comeca liberado (ja e da heroina)" % id)
	for id: String in I.locked_ids():
		assert_eq(state_of(st, id), LOCKED, "%s comeca travado" % id)
		assert_false(ids(st.call(&"unlocked_items")).has(id), "%s fora do sorteio" % id)
	assert_eq((st.call(&"owned_items") as Array).size(), 0, "nada comprado")


func test_missao_libera_e_comprar_desbloqueia() -> void:
	var p: String = tmp_path()
	var st: Object = shop_store(p)
	if st == null or not need_method(st, "unlocked_items"):
		return
	var id: String = "escama_reativa"
	var mid: String = str(I.row(id)[6])
	st.call(&"add_mission_stats", _stats_for(mid))
	assert_true(bool(st.call(&"is_mission_done", mid)), "missao %s concluida" % mid)
	assert_eq(state_of(st, id), AVAILABLE, "a missao libera o item na loja")
	assert_false(ids(st.call(&"unlocked_items")).has(id), "liberar nao e desbloquear")
	var cost: int = _price_of(id)
	st.call(&"add_pearls", cost - 1 - int(st.call(&"pearls")))
	assert_false(bool(st.call(&"buy", id)), "sem saldo nao compra")
	assert_eq(state_of(st, id), AVAILABLE, "continua liberado")
	st.call(&"add_pearls", 1)
	assert_true(bool(st.call(&"buy", id)), "com saldo compra")
	assert_eq(int(st.call(&"pearls")), 0, "gasta o preco do item")
	assert_eq(state_of(st, id), OWNED, "comprado")
	assert_true(ids(st.call(&"unlocked_items")).has(id), "comprado entra no sorteio")
	assert_true(ids(st.call(&"owned_items")).has(id), "owned_items tem o item")
	assert_false(bool(st.call(&"buy", id)), "nao compra duas vezes")
	var again: Object = shop_store(p)
	assert_true(ids(again.call(&"unlocked_items")).has(id), "a compra fica no save")
	assert_eq(ids(again.call(&"unlocked_items")).size(), I.starting_ids().size() + 1, "10 + o comprado")


func test_cada_item_travado_tem_sua_missao() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	for id: String in I.locked_ids():
		var mid: String = str(I.row(id)[6])
		st.call(&"add_mission_stats", _stats_for(mid))
		assert_eq(state_of(st, id), AVAILABLE, "%s liberado pela missao %s" % [id, mid])
	assert_false(bool(st.call(&"buy", "concha_vital")), "item que ja comeca liberado nao se compra")


func test_itens_nao_mexem_nas_pecas_da_fase_1() -> void:
	var st: Object = _fresh()
	if st == null:
		return
	st.call(&"add_mission_stats", _stats_for("chefes_10"))
	st.call(&"add_pearls", 100000)
	assert_true(bool(st.call(&"buy", "seixo_saltitante")), "compra um item")
	assert_eq(int(st.call(&"weapon_slots")), 1, "item nao conta como espaco de arma")
	assert_eq(ids(st.call(&"unlocked_weapons")), [DEFAULT_WEAPON], "item nao e arma")
	var owned: Array = ids(st.call(&"owned_items"))
	assert_eq(owned, ["seixo_saltitante"], "owned_items so com o item")
	assert_null(progression().call(&"get_item", "seixo_saltitante"), "Progression.shop continua com as 11 pecas (o item vem do LootParams)")


func test_partida_usa_os_itens_desbloqueados_do_save() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null or not need_method(st, "unlocked_items"):
		return
	st.call(&"add_mission_stats", _stats_for("vencer_expert"))
	st.call(&"add_pearls", 100000)
	st.call(&"buy", "tridente_partido")
	var m: Node = spawn_mode(I.SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [], "enemies_passive": true,
		"map_seed": MAP_SEED, "loot": true, "chest_count": 0})
	if m == null or not need_method(m, "get_loot"):
		return
	await step(3)
	var l: Node = m.call(&"get_loot") as Node
	if l == null or not need_method(l, "is_in_pool"):
		fail_test("get_loot() com loot")
		return
	assert_true(bool(l.call(&"is_in_pool", "tridente_partido")), "comprado: entra no sorteio da partida")
	assert_false(bool(l.call(&"is_in_pool", "lagrima_da_lua")), "nao comprado: fora do sorteio")
	assert_true(bool(l.call(&"is_in_pool", "concha_vital")), "liberado no comeco: no sorteio")


# --- tela da Loja ------------------------------------------------------------------------------

func _shop() -> Node:
	var s: Node = spawn_nav(SHOP_SCENE)
	if s == null:
		return null
	for meth: String in SHOP_METHODS:
		if not need_method(s, meth):
			return null
	await step(1)
	return s


func _item_button(root: Node, id: String) -> Button:
	var it: Resource = _item(id)
	if it == null:
		return null
	var nm: String = str(it.get("name"))
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.text.contains(nm):
			return b
	fail_test("loja: falta o botao do item '%s' (%s)" % [nm, id])
	return null


func test_loja_lista_os_itens_travados_com_raridade_e_missao() -> void:
	var s: Node = await _shop()
	if s == null:
		return
	var p: Resource = load(I.PARAMS)
	var a: Resource = arsenal()
	for id: String in I.locked_ids():
		var b: Button = _item_button(s, id)
		if b == null:
			continue
		var it: Resource = _item(id)
		var shown: String = b.text + "\n" + b.tooltip_text + "\n" + visible_text(s)
		assert_true(b.disabled, "%s travado: botao inativo" % id)
		assert_eq(str(s.call(&"item_state", id)), LOCKED, "item_state(%s)" % id)
		assert_true((b.text + "\n" + b.tooltip_text).contains(str(p.call(&"rarity_name", str(it.get("rarity"))))),
			"%s: raridade no botao ou na dica" % id)
		var mname: String = str((a.call(&"get_mission", str(it.get("unlock_mission"))) as Resource).get("name")) \
			if a.has_method(&"get_mission") else str(it.get("unlock_mission"))
		assert_true(shown.contains(mname), "%s: mostra a missao que libera (%s)" % [id, mname])
	for id: String in I.starting_ids():
		var all: Array[Button] = []
		_collect_buttons(s, all)
		var itm: Resource = _item(id)
		if itm == null:
			continue
		var nm: String = str(itm.get("name"))
		assert_false(all.any(func(b: Button) -> bool: return b.text.contains(nm)), "%s ja vem liberado: fora da loja" % id)


func test_loja_compra_item_liberado() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null:
		return
	var id: String = "ampulheta_de_areia"
	st.call(&"add_mission_stats", _stats_for(str(I.row(id)[6])))
	var cost: int = _price_of(id)
	st.call(&"add_pearls", cost + 5 - int(st.call(&"pearls")))
	var s: Node = await _shop()
	if s == null:
		return
	var b: Button = _item_button(s, id)
	if b == null:
		return
	assert_eq(str(s.call(&"item_state", id)), AVAILABLE)
	assert_true((b.text + "\n" + b.tooltip_text).contains(str(cost)), "liberado mostra o preco")
	assert_false(b.disabled, "com saldo: ativo")
	b.pressed.emit()
	await step(1)
	assert_eq(int(s.call(&"get_pearls")), 5, "gasta o preco")
	assert_eq(str(s.call(&"item_state", id)), OWNED, "comprado")
	var after: Button = _item_button(s, id)
	if after != null:
		assert_true(after.disabled, "comprado nao compra de novo")
	assert_true(ids(shop_store(tmp_save).call(&"unlocked_items")).has(id), "gravado no save")
