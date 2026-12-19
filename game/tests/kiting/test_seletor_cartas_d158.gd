extends "res://tests/_support/seletor_d158.gd"
## D-158 fase 4: as cartas de subida de nivel (fase 2) nunca oferecem o que o seletor desligou; o save do
## jogador vale na partida real (so com o seletor comprado); faltando opcao valida, entra a cura.
## Contrato: tests/CONTRATO_progressao_d158_f4.md, secao "Na partida".

const WEAPONS_OPEN: Array = ["jato_agua", "arco_longo", "besta_rapida"]
const OPENS: int = 45
const WEAPON_STATS_SEL: PackedStringArray = ["dano", "cadencia", "alcance"]


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "leveling": true, "pickup_drop_chance": 0.0,
		"unlocked_weapons": WEAPONS_OPEN, "weapon_slots": 3}
	full.merge(cfg, true)
	var m: Node = spawn_mode(MODE_SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_leveling", "get_player"]:
		if not need_method(m, meth):
			return null
	await step(3)
	return m


func _lv(m: Node) -> Node:
	if m == null:
		return null
	var l: Node = m.call(&"get_leveling") as Node
	if l == null:
		fail_test("contrato D-158: com 'leveling' = true, get_leveling() devolve o no Leveling")
		return null
	for meth: String in ["add_xp", "is_choosing", "get_cards", "choose_card", "is_card_valid", "apply_card",
			"is_card_allowed", "get_selector_off"]:
		if not need_method(l, meth):
			return null
	return l


func _key(c: Dictionary) -> String:
	match str(c.get("kind", "")):
		"melhoria_arma":
			return "melhoria_arma:%s:%s" % [c.get("id", ""), c.get("stat", "")]
		"cura":
			return "cura"
	return "%s:%s" % [c.get("kind", ""), c.get("id", "")]


## Sobe `n` niveis escolhendo sempre a carta 0 e devolve, por abertura, as chaves das cartas mostradas.
func _open_many(l: Node, n: int) -> Array:
	var seen: Array = []
	var guard: int = 0
	l.call(&"add_xp", 100000.0)
	await step(2)
	while bool(l.call(&"is_choosing")) and seen.size() < n and guard < n * 3:
		var keys: Array = []
		for c: Variant in l.call(&"get_cards") as Array:
			keys.append(_key(c as Dictionary))
		seen.append(keys)
		l.call(&"choose_card", 0)
		guard += 1
		await step(1)
	return seen


func _flat(seen: Array) -> Array:
	var out: Array = []
	for keys: Variant in seen:
		out.append_array(keys as Array)
	return out


# --- cenario / cartas -------------------------------------------------------------------

func test_sem_a_chave_do_cenario_e_sem_seletor_comprado_tudo_ligado() -> void:
	# O save do teste e novo (sem seletor); mesmo com 'selector_off' gravado a mao nada e filtrado.
	write_raw(tmp_save, JSON.stringify({"version": 3, "history": [], "owned": [],
		"selector_off": ["tomo:dano", "tomo:vida", "arma:arco_longo"]}))
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	assert_eq((l.call(&"get_selector_off") as Array).size(), 0, "sem o seletor comprado nada esta desligado")
	var all: Array = _flat(await _open_many(l, OPENS))
	assert_true(all.has("tomo:dano") or all.has("tomo:vida"), "tomos 'desligados' no arquivo ainda aparecem")
	assert_true(bool(l.call(&"is_card_allowed", {"kind": "tomo", "id": "dano"})))


func test_save_do_jogador_vale_na_partida_real() -> void:
	var st: Object = selector_store(tmp_save)
	if st == null or not buy_selector(st):
		return
	st.call(&"set_selector_enabled", "tomo", "dano", false)
	st.call(&"set_selector_enabled", "tomo", "vida", false)
	st.call(&"set_selector_enabled", "tomo", "coleta", false)
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	assert_eq(sorted_keys(l.call(&"get_selector_off")), ["tomo:coleta", "tomo:dano", "tomo:vida"],
		"sem a chave do cenario, o modo le o save (como a D-127 le as armas)")
	var all: Array = _flat(await _open_many(l, OPENS))
	assert_gt(all.size(), 0, "houve cartas")
	for k: String in ["tomo:dano", "tomo:vida", "tomo:coleta"]:
		assert_false(all.has(k), "D-158 f4: %s desligado nunca e oferecido" % k)
	assert_true(all.has("tomo:ataque") or all.has("tomo:velocidade") or all.has("tomo:recarga"),
		"os tomos ligados continuam aparecendo")


func test_chave_do_cenario_substitui_o_save() -> void:
	var m: Node = await _mode({"selector_off": ["tomo:experiencia", "tomo:ataque"]})
	var l: Node = _lv(m)
	if l == null:
		return
	assert_eq(sorted_keys(l.call(&"get_selector_off")), ["tomo:ataque", "tomo:experiencia"])
	var all: Array = _flat(await _open_many(l, OPENS))
	assert_false(all.has("tomo:experiencia"), "desligado pelo cenario")
	assert_false(all.has("tomo:ataque"), "desligado pelo cenario")
	assert_true(all.has("tomo:dano") or all.has("tomo:vida") or all.has("tomo:velocidade"), "o resto aparece")


func test_arma_desligada_nunca_aparece_e_a_ligada_sim() -> void:
	var m: Node = await _mode({"selector_off": ["arma:arco_longo"]})
	var l: Node = _lv(m)
	if l == null:
		return
	var all: Array = _flat(await _open_many(l, OPENS))
	assert_false(all.has("arma:arco_longo"), "arma desligada nunca vira carta")
	assert_true(all.has("arma:besta_rapida"), "a outra arma liberada aparece em algum sorteio")


func test_carta_desligada_e_invalida_e_nao_aplica() -> void:
	var m: Node = await _mode({"selector_off": ["tomo:dano", "arma:arco_longo"]})
	var l: Node = _lv(m)
	var pl: Node = m.call(&"get_player") as Node if m != null else null
	if l == null or pl == null:
		return
	var tome: Dictionary = {"kind": "tomo", "id": "dano", "name": "x", "level": 1}
	assert_false(bool(l.call(&"is_card_allowed", tome)), "o seletor barra o tomo")
	assert_false(bool(l.call(&"is_card_valid", tome)), "carta desligada nao e valida")
	assert_false(bool(l.call(&"apply_card", tome)), "e nao se aplica")
	var arma: Dictionary = {"kind": "arma", "id": "arco_longo", "name": "x"}
	assert_false(bool(l.call(&"is_card_valid", arma)))
	assert_false((pl.call(&"get_weapon_ids") as Array).has("arco_longo"), "a arma nao entrou no kit")
	var ok: Dictionary = {"kind": "tomo", "id": "vida", "name": "x", "level": 1}
	assert_true(bool(l.call(&"is_card_valid", ok)), "tomo ligado segue valido")
	assert_true(bool(l.call(&"is_card_allowed", {"kind": "cura", "id": "cura"})), "a cura nunca se desliga")
	assert_true(bool(l.call(&"is_card_allowed", {"kind": "melhoria_arma", "id": "jato_agua", "stat": "dano"})),
		"melhoria de arma do kit segue a arma, fora do seletor")


func test_so_tres_tomos_ligados_ainda_da_tres_cartas_distintas() -> void:
	var off: Array = []
	for id: String in ["dano", "vida", "coleta", "experiencia"]:
		off.append("tomo:" + id)
	off.append("arma:arco_longo")
	off.append("arma:besta_rapida")
	var m: Node = await _mode({"selector_off": off})
	var l: Node = _lv(m)
	if l == null:
		return
	l.call(&"add_xp", 100000.0)
	await step(2)
	var guard: int = 0
	var opens: int = 0
	while bool(l.call(&"is_choosing")) and guard < 12:
		var cards: Array = l.call(&"get_cards") as Array
		var keys: Array = []
		for c: Variant in cards:
			keys.append(_key(c as Dictionary))
		assert_eq(cards.size(), 3, "sempre 3 cartas (abertura %d)" % opens)
		var dedup: Dictionary = {}
		for k: String in keys:
			dedup[k] = true
		assert_eq(dedup.size(), keys.size(), "cartas distintas")
		for k: String in keys:
			assert_false(off.has(k), "%s esta desligada" % k)
		l.call(&"choose_card", 0)
		opens += 1
		guard += 1
		await step(1)
	assert_gt(opens, 0)


func test_sem_nada_valido_entra_a_cura() -> void:
	var off: Array = []
	for id: String in TOMES:
		off.append("tomo:" + id)
	off.append("arma:arco_longo")
	off.append("arma:besta_rapida")
	var m: Node = await _mode({"selector_off": off})
	var l: Node = _lv(m)
	if l == null:
		return
	# Esgota as melhorias da arma do kit: sobra so a cura.
	for id: Variant in (m.call(&"get_player") as Node).call(&"get_weapon_ids") as Array:
		for stat: String in WEAPON_STATS_SEL:
			var guard: int = 0
			while bool(l.call(&"apply_card", {"kind": "melhoria_arma", "id": str(id), "stat": stat})) and guard < 12:
				guard += 1
	l.call(&"add_xp", 100000.0)
	await step(2)
	assert_true(bool(l.call(&"is_choosing")), "o painel abre")
	var cards: Array = l.call(&"get_cards") as Array
	var keys: Array = []
	for c: Variant in cards:
		keys.append(_key(c as Dictionary))
	assert_true(keys.has("cura"), "D-158 f4: faltando opcao valida entra a carta de cura (veio %s)" % str(keys))
	for k: String in keys:
		assert_true(k == "cura", "so a cura sobra, nunca algo desligado (%s)" % k)
	var hp0: float = float((m.call(&"get_player") as Node).get("hp"))
	assert_true(bool(l.call(&"choose_card", keys.find("cura"))), "escolhe a cura")
	assert_gte(float((m.call(&"get_player") as Node).get("hp")), hp0, "a cura nao tira vida")


func test_mesma_semente_e_mesmo_seletor_mesmas_cartas() -> void:
	var cfg: Dictionary = {"selector_off": ["tomo:dano", "arma:arco_longo"]}
	var m1: Node = await _mode(cfg)
	var l1: Node = _lv(m1)
	if l1 == null:
		return
	var a: Array = await _open_many(l1, 12)
	m1.queue_free()
	await step(3)
	var m2: Node = await _mode(cfg)
	var l2: Node = _lv(m2)
	if l2 == null:
		return
	var b: Array = await _open_many(l2, 12)
	assert_gt(a.size(), 0)
	assert_eq(a, b, "determinismo da fase 2 mantido com o seletor")
