extends "res://tests/_support/descricoes_d168.gd"
## D-168: a Loja mostra o que cada peca faz. Descricao curta, em portugues e com numeros, vinda dos
## DADOS (campo `description` de cada peca, conferido contra os numeros do proprio recurso); painel
## fixo "Detalhes" (nome, raridade, efeito, como conseguir) que segue o mouse/foco; dica em cada cartao;
## cartoes do mesmo tamanho e layout que cabe em 1280x720 e 1920x1080.
## Contrato: tests/CONTRATO_descricoes_d168.md.


# --- descricoes nos dados ----------------------------------------------------------------

func test_toda_peca_tem_descricao_curta_em_portugues() -> void:
	for id: String in described_ids():
		var d: String = data_description(id)
		assert_ne(d.strip_edges(), "", "D-168: %s com descricao nos dados" % id)
		if d.strip_edges() == "":
			continue
		assert_lte(d.length(), MAX_LEN, "D-168: descricao de %s curta (<= %d letras): \"%s\"" % [id, MAX_LEN, d])
		assert_true(looks_portuguese(d), "D-168: descricao de %s em portugues: \"%s\"" % [id, d])
		assert_false(d.contains("\n\n"), "D-168: descricao de %s sem paragrafos" % id)


func test_peca_com_efeito_numerico_tem_numero() -> void:
	for id: String in described_ids():
		if id == "jato_agua" or id == "seletor":
			continue  # sem numeros: o Jato e a arma base; o Seletor so liga e desliga cartas
		var d: String = data_description(id)
		assert_gt(numbers_in(d).size(), 0, "D-168: descricao de %s traz ao menos um numero: \"%s\"" % [id, d])


func test_armas_dizem_os_numeros_dos_dados() -> void:
	var a: Resource = arsenal()
	if a == null:
		return
	for id: String in WEAPON_IDS:
		var w: Resource = a.call(&"get_weapon", id) as Resource
		if w == null:
			fail_test("apoio: sem arma %s" % id)
			continue
		var d: String = data_description(id)
		var allowed: Array[float] = []
		for key: String in ["range_mult", "attack_speed_mult", "damage_mult", "projectile_speed_mult"]:
			var m: float = float(w.get(key))
			allowed.append(roundf(m * 100.0))
			allowed.append(roundf(absf(m - 1.0) * 100.0))
			if absf(m - 1.0) < 0.001:
				continue
			var pct: float = roundf(absf(m - 1.0) * 100.0)
			assert_true(has_number(d, pct), "D-168: %s: %s=%s pede %d%% na descricao: \"%s\"" % [id, key, m, int(pct), d])
			# O sinal tem que bater: mais (+) ou menos (-) que o normal.
			if m > 1.0:
				assert_false(has_signed_percent(d, pct, "-−–") and not has_signed_percent(d, pct, "+"),
					"D-168: %s: %s subiu (%s) mas a descricao fala em reducao: \"%s\"" % [id, key, m, d])
			else:
				assert_false(has_signed_percent(d, pct, "+") and not has_signed_percent(d, pct, "-−–"),
					"D-168: %s: %s caiu (%s) mas a descricao fala em aumento: \"%s\"" % [id, key, m, d])
		if float(w.get("aoe_radius")) > 0.0:
			assert_true(has_number(d, float(w.get("aoe_radius"))), "D-168: %s: raio %s m na descricao: \"%s\"" % [id,
				w.get("aoe_radius"), d])
		if int(w.get("bounces")) > 0:
			assert_true(has_number(d, float(w.get("bounces"))), "D-168: %s: %d ricochetes na descricao: \"%s\"" % [id,
				int(w.get("bounces")), d])
			var bm: float = float(w.get("bounce_damage_mult"))
			if absf(bm - 1.0) > 0.001:
				assert_true(has_any_number(d, [roundf((1.0 - bm) * 100.0), roundf(bm * 100.0)]),
					"D-168: %s: o dano dos ricochetes (%s) na descricao: \"%s\"" % [id, bm, d])
				allowed.append(roundf(bm * 100.0))
				allowed.append(roundf((1.0 - bm) * 100.0))
		if float(w.get("slow_seconds")) > 0.0:
			var sf: float = float(w.get("slow_factor"))
			assert_true(has_any_number(d, [roundf((1.0 - sf) * 100.0), roundf(sf * 100.0)]),
				"D-168: %s: a lentidao (%s) na descricao: \"%s\"" % [id, sf, d])
			assert_true(has_number(d, float(w.get("slow_seconds"))), "D-168: %s: %s s de lentidao na descricao: \"%s\"" % [id,
				w.get("slow_seconds"), d])
			allowed.append(roundf(sf * 100.0))
			allowed.append(roundf((1.0 - sf) * 100.0))
		# Nenhuma porcentagem que nao venha dos dados desta arma.
		for p: float in percents_in(d):
			var ok: bool = false
			for v: float in allowed:
				if near(p, v):
					ok = true
			assert_true(ok, "D-168: %s: %s%% da descricao nao vem dos dados da arma: \"%s\"" % [id, p, d])
		if id == "jato_agua":
			assert_ne(d.strip_edges(), "", "D-168: o Jato d'Agua (arma base) tambem se descreve")
		if bool(w.get("pierce")):
			assert_true(d.to_lower().contains("atravess") or d.to_lower().contains("perfur"),
				"D-168: %s atravessa inimigos, a descricao diz: \"%s\"" % [id, d])
		if bool(w.get("returns")):
			assert_true(d.to_lower().contains("volta") or d.to_lower().contains("retorn"),
				"D-168: %s volta para a heroina, a descricao diz: \"%s\"" % [id, d])


func test_armaduras_dizem_numeros_dos_dados() -> void:
	var a: Resource = arsenal()
	if a == null:
		return
	for id: String in ARMOR_IDS:
		var ar: Resource = a.call(&"get_armor", id) as Resource
		var d: String = data_description(id)
		if ar == null or d == "":
			continue
		var params: Dictionary = ar.get("params")
		if params.is_empty():
			continue  # Traje da Mare: numeros do kit (kit_jogavel.tres), so exige numero (outro teste)
		var allowed: Array[float] = []
		for k: Variant in params:
			var v: float = float(params[k])
			allowed.append(v)
			allowed.append(roundf(v * 100.0))
			allowed.append(roundf(absf(1.0 - v) * 100.0))
		var hits: int = 0
		for n: float in numbers_in(d):
			var ok: bool = false
			for v: float in allowed:
				if near(n, v):
					ok = true
			assert_true(ok, "D-168: %s: o numero %s da descricao nao vem dos parametros da armadura: \"%s\"" % [id, n, d])
			if ok:
				hits += 1
		assert_gt(hits, 0, "D-168: %s: descricao com ao menos um numero dos parametros: \"%s\"" % [id, d])


func test_espacos_dizem_quantas_armas() -> void:
	for pair: Array in [["slot_2", 2.0], ["slot_3", 3.0]]:
		var d: String = data_description(str(pair[0]))
		assert_true(has_number(d, float(pair[1])), "D-168: %s fala em %d armas ao mesmo tempo: \"%s\"" % [pair[0],
			int(pair[1]), d])


func test_itens_dizem_os_numeros_dos_efeitos() -> void:
	var l: Resource = loot()
	if l == null:
		return
	for it: Variant in l.get("items"):
		var item: Resource = it as Resource
		var id: String = str(item.get("id"))
		var d: String = str(item.get("description"))
		assert_ne(d.strip_edges(), "", "D-168: item %s com descricao" % id)
		assert_lte(d.length(), MAX_LEN, "D-168: descricao do item %s curta: \"%s\"" % [id, d])
		assert_true(looks_portuguese(d), "D-168: descricao do item %s em portugues: \"%s\"" % [id, d])
		var eff: Dictionary = item.get("effects")
		var allowed: Array[float] = []
		for k: Variant in eff:
			allowed.append(float(eff[k]))
			allowed.append(roundf(float(eff[k]) * 100.0))
		var fractional: bool = false
		for k: Variant in eff:
			if absf(float(eff[k])) < 0.999:
				fractional = true
		if fractional:
			assert_gt(numbers_in(d).size(), 0, "D-168: item %s com efeito numerico traz numero: \"%s\"" % [id, d])
		for p: float in percents_in(d):
			var ok: bool = false
			for v: float in allowed:
				if near(p, v):
					ok = true
			assert_true(ok, "D-168: item %s: %s%% da descricao nao vem dos efeitos %s: \"%s\"" % [id, p, eff, d])


# --- Loja: descricao, dica e painel -------------------------------------------------------

func test_loja_get_description_vem_dos_dados() -> void:
	var s: Node = await shop_screen()
	if s == null:
		return
	for id: String in described_ids():
		if card_by_id(s, id) == null and id != "jato_agua":
			continue
		var d: String = str(s.call(&"get_description", id))
		assert_eq(d, data_description(id), "D-168: get_description(%s) e o texto dos dados, nao outro escrito na interface" % id)
	assert_eq(str(s.call(&"get_description", "id_que_nao_existe")), "", "D-168: peca desconhecida -> texto vazio")


func test_todo_cartao_tem_a_descricao_na_dica() -> void:
	var s: Node = await shop_screen()
	if s == null:
		return
	var cards: Dictionary = cards_of_screen(s)
	assert_gte(cards.size(), 20, "apoio: a Loja tem os cartoes das pecas (%d)" % cards.size())
	for id: String in cards:
		var b: Button = cards[id]
		var d: String = str(s.call(&"get_description", id))
		assert_ne(d, "", "D-168: %s com descricao na Loja" % id)
		assert_true(b.tooltip_text.contains(d), "D-168: a dica do cartao %s contem a descricao \"%s\" (dica: \"%s\")" % [id, d,
			b.tooltip_text])


func test_a_dica_continua_depois_de_comprar() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null or price("arco_longo") <= 0:
		return
	st.call(&"add_mission_stats", {"kills": 50})
	st.call(&"add_pearls", price("arco_longo"))
	var s: Node = await shop_screen()
	if s == null:
		return
	assert_true(bool(s.call(&"buy", "arco_longo")), "apoio: compra")
	await settle()
	var d: String = str(s.call(&"get_description", "arco_longo"))
	assert_ne(d, "", "D-168: descricao do Arco Longo")
	var b: Button = card_by_id(s, "arco_longo")
	if b != null:
		assert_true(b.tooltip_text.contains(d), "D-168: depois de comprar, a dica do cartao ainda traz a descricao")


func test_detalhes_comeca_com_um_padrao_sensato() -> void:
	var s: Node = await shop_screen()
	if s == null:
		return
	var d: Control = details_of(s)
	if d == null:
		return
	assert_true(d.is_visible_in_tree(), "D-168: o painel Detalhes aparece ao abrir a Loja")
	for child: String in ["Nome", "Efeito", "Obtencao"]:
		assert_not_null(d.find_child(child, true, false), "D-168: Detalhes tem o no \"%s\"" % child)
	assert_ne(detail_text(d, "Nome").strip_edges(), "", "D-168: Detalhes ja abre com um nome (padrao)")
	assert_ne(detail_text(d, "Efeito").strip_edges(), "", "D-168: Detalhes ja abre com um efeito (padrao)")
	assert_ne(detail_text(d, "Obtencao").strip_edges(), "", "D-168: Detalhes ja abre com a forma de conseguir (padrao)")


func test_passar_o_mouse_mostra_nome_efeito_e_como_conseguir() -> void:
	var s: Node = await shop_screen()
	if s == null:
		return
	var d: Control = details_of(s)
	if d == null:
		return
	var arsenal_res: Resource = arsenal()
	for id: String in ["arco_longo", "besta_rapida", "canhao_mare", "disco_bumerangue", "orbe_ricochete", "lanca_geada",
			"armadura_vento", "armadura_pedra", "armadura_relampago", "traje_mare", "slot_2", "slot_3", "seletor"]:
		await hover(s, id)
		var shown: String = detail_text(d, "Nome")
		assert_true(shown.contains(piece_name(id)), "D-168: ao passar o mouse em %s, o Nome mostra \"%s\" (mostra \"%s\")" % [id,
			piece_name(id), shown])
		assert_true(detail_text(d, "Efeito").contains(str(s.call(&"get_description", id))),
			"D-168: ao passar o mouse em %s, o Efeito traz a descricao" % id)
		var how: String = detail_text(d, "Obtencao")
		assert_ne(how.strip_edges(), "", "D-168: %s mostra como conseguir" % id)
		var state: String = str(s.call(&"item_state", id))
		if state == LOCKED:
			if SLOT_IDS.has(id) or id == "seletor":
				var need: int = int(shop_item(id).get("missions_required"))
				assert_true(how.contains(str(need)), "D-168: %s travado diz as %d missoes: \"%s\"" % [id, need, how])
			else:
				var m: Resource = arsenal_res.call(&"mission_unlocking", id) as Resource
				if m != null:
					assert_true(how.contains(str(m.get("name"))), "D-168: %s travado diz a missao \"%s\": \"%s\"" % [id,
						m.get("name"), how])
				else:
					fail_test("apoio: sem missao que libere %s" % id)


func test_foco_pelo_teclado_tambem_atualiza_o_painel() -> void:
	var s: Node = await shop_screen()
	if s == null:
		return
	var d: Control = details_of(s)
	if d == null:
		return
	await focus_card(s, "canhao_mare")
	assert_true(detail_text(d, "Nome").contains(piece_name("canhao_mare")), "D-168: foco em canhao_mare -> Nome")
	assert_true(detail_text(d, "Efeito").contains(str(s.call(&"get_description", "canhao_mare"))),
		"D-168: foco em canhao_mare -> Efeito")
	await focus_card(s, "slot_2")
	assert_true(detail_text(d, "Nome").contains(piece_name("slot_2")), "D-168: foco em slot_2 -> Nome")
	assert_false(detail_text(d, "Nome").contains(piece_name("canhao_mare")), "D-168: o painel troca de peca, nao acumula")


func test_itens_mostram_a_raridade_no_painel() -> void:
	var s: Node = await shop_screen()
	if s == null:
		return
	var d: Control = details_of(s)
	var l: Resource = loot()
	if d == null or l == null:
		return
	var checked: int = 0
	for id: String in I.locked_ids():
		var it: Resource = l.call(&"get_item", id) as Resource
		if it == null or card_by_id(s, id) == null:
			continue
		await hover(s, id)
		checked += 1
		var rarity: String = str(l.call(&"rarity_name", str(it.get("rarity"))))
		assert_true(detail_text(d, "Raridade").contains(rarity), "D-168: item %s mostra a raridade \"%s\" (mostra \"%s\")" % [
			id, rarity, detail_text(d, "Raridade")])
		assert_true(detail_text(d, "Nome").contains(str(it.get("name"))), "D-168: item %s mostra o nome" % id)
		assert_true(detail_text(d, "Efeito").contains(str(it.get("description"))), "D-168: item %s mostra o efeito" % id)
		var m: Resource = arsenal().call(&"get_mission", str(it.get("unlock_mission"))) as Resource
		if m != null:
			assert_true(detail_text(d, "Obtencao").contains(str(m.get("name"))),
				"D-168: item %s travado mostra a missao \"%s\"" % [id, m.get("name")])
	assert_gt(checked, 5, "apoio: ao menos 6 itens vendidos na Loja (%d)" % checked)


func test_liberada_mostra_o_preco() -> void:
	var st: Object = shop_store(tmp_save)
	if st == null or price("arco_longo") <= 0:
		return
	st.call(&"add_mission_stats", {"kills": 50})
	var s: Node = await shop_screen()
	if s == null:
		return
	var d: Control = details_of(s)
	if d == null:
		return
	await hover(s, "arco_longo")
	assert_true(detail_text(d, "Obtencao").contains(str(price("arco_longo"))), "D-168: liberada mostra o preco %d: \"%s\"" % [
		price("arco_longo"), detail_text(d, "Obtencao")])


# --- layout ------------------------------------------------------------------------------

func test_detalhes_cabe_sem_cobrir_cartoes_em_1280x720_e_1920x1080() -> void:
	for win: Vector2 in WINDOWS:
		var view: Dictionary = view_of(win)
		var made: Array = await screen_in(SHOP_SCENE, view)
		if made.is_empty():
			return
		var vp: SubViewport = made[0]
		var s: Node = made[1]
		if not need_method(s, "get_item_image") or not need_method(s, "get_description"):
			return
		var d: Control = details_of(s)
		if d == null:
			return
		var tag: String = "@%dx%d" % [int(win.x), int(win.y)]
		var logical: Vector2 = view["logical"]
		var area: Rect2 = Rect2(Vector2.ZERO, logical).grow(LAYOUT_EPS)
		var images: Array[TextureRect] = []
		for id: String in shop_piece_ids():
			var img: TextureRect = image_node(s, id)
			if img != null:
				images.append(img)
		var cards: Dictionary = cards_of_screen(s)
		# Antes e depois de passar o mouse pela peca de descricao mais longa.
		var longest: String = ""
		for id: String in cards:
			if str(s.call(&"get_description", id)).length() > str(s.call(&"get_description", longest)).length():
				longest = id
		for phase: String in ["padrao", "com a peca mais longa (" + longest + ")"]:
			if phase != "padrao" and longest != "":
				await hover(s, longest)
			var r: Rect2 = d.get_global_rect()
			assert_true(d.is_visible_in_tree() and r.size.x > 0.0 and r.size.y > 0.0, "D-168: Detalhes visivel %s (%s)" % [tag, phase])
			assert_true(area.encloses(r), "D-168: Detalhes inteiro dentro da tela %s (%s): %s" % [tag, phase, r])
			for id: String in cards:
				var cr: Rect2 = (cards[id] as Control).get_global_rect()
				var inter: Rect2 = r.intersection(cr)
				assert_false(inter.size.x > LAYOUT_EPS and inter.size.y > LAYOUT_EPS,
					"D-168: Detalhes cobre o cartao %s %s (%s): %s x %s" % [id, tag, phase, r, cr])
			for c: Control in screen_controls(s):
				if (c is Button and (c as Button).text == "Voltar") or c.name == "Saldo":
					var inter2: Rect2 = r.intersection(c.get_global_rect())
					assert_false(inter2.size.x > LAYOUT_EPS and inter2.size.y > LAYOUT_EPS,
						"D-168: Detalhes cobre %s %s (%s)" % [c.name, tag, phase])
			var bad: Array[String] = layout_problems(s, view, SHOP_MAX_RIGHT, images)
			assert_true(bad.is_empty(), "D-168: Loja %s (%s) legivel, sem sobreposicao e dentro da tela: %s" % [tag, phase,
				"; ".join(bad.slice(0, 12))])
		vp.queue_free()
		await settle()


func test_cartoes_mantem_o_tamanho() -> void:
	var view: Dictionary = view_of(Vector2(1920.0, 1080.0))
	var made: Array = await screen_in(SHOP_SCENE, view)
	if made.is_empty():
		return
	var s: Node = made[1]
	var cards: Dictionary = cards_of_screen(s)
	assert_gte(cards.size(), 20, "apoio: cartoes na Loja (%d)" % cards.size())
	for id: String in cards:
		var b: Button = cards[id]
		if not CARD_BASELINE.has(id):
			continue
		var want: Vector2 = CARD_BASELINE[id]
		assert_true(absf(b.size.x - want.x) <= 1.0 and absf(b.size.y - want.y) <= 1.0,
			"D-168: cartao %s continua %s (veio %s)" % [id, want, b.size])
	# Passar o mouse pelos cartoes nao muda o tamanho de nenhum.
	var before: Dictionary = {}
	for id: String in cards:
		before[id] = (cards[id] as Button).size
	for id: String in ["arco_longo", "slot_2", "armadura_vento"]:
		await hover(s, id)
	for id: String in cards:
		assert_eq((cards[id] as Button).size, before[id], "D-168: o painel nao empurra o cartao %s" % id)
