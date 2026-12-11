extends "res://tests/_support/contract_test.gd"
## D-044: a interface mostra a barra de habilidades (Q, W, E, R, D, F) com a tecla de cada uma
## e o tempo de recarga, e uma dica com as teclas das acoes (mover, attack-move, parar, camera).
## Contrato: modo.get_hud() -> Node; hud.get_slot(slot: String) -> Node para "q","w","e","r","d","f";
## slot.get_key_label() -> String (lido do Input Map), slot.is_ready() -> bool,
## slot.get_cooldown_text() -> String ("" pronta; segundos restantes arredondados para cima),
## slot.get_cooldown_ratio() -> float (0 pronta .. 1 recem usada); hud.get_controls_hint() -> String.

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const REFLEXO: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const SLOTS: Dictionary = {"q": "Q", "w": "W", "e": "E", "r": "R", "d": "D", "f": "F"}


func _hud(m: Node) -> Node:
	if not need_method(m, "get_hud"):
		return null
	var h: Node = m.call(&"get_hud") as Node
	if h == null:
		fail_test("get_hud() devolveu null")
		return null
	if not need_method(h, "get_slot") or not need_method(h, "get_controls_hint"):
		return null
	return h


func _slot(h: Node, s: String) -> Node:
	var n: Node = h.call(&"get_slot", s) as Node
	if n == null:
		fail_test("falta o slot %s" % s)
		return null
	for meth: String in ["get_key_label", "is_ready", "get_cooldown_text", "get_cooldown_ratio"]:
		if not need_method(n, meth):
			return null
	return n


func _kiting() -> Node:
	return spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})


func test_barra_mostra_as_seis_teclas() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var h: Node = _hud(m)
	if h == null:
		return
	for s: String in SLOTS:
		var n: Node = _slot(h, s)
		if n == null:
			return
		assert_eq(str(n.call(&"get_key_label")), str(SLOTS[s]), "tecla do slot %s" % s)
		assert_true(bool(n.call(&"is_ready")), "slot %s comeca pronto" % s)
		assert_eq(str(n.call(&"get_cooldown_text")), "", "pronto nao mostra numero")
		assert_true((n as CanvasItem).is_visible_in_tree() if n is CanvasItem else true, "slot %s visivel" % s)


func test_recarga_aparece_e_diminui() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var h: Node = _hud(m)
	var p: Node = m.call(&"get_player") as Node
	if h == null or p == null:
		return
	var n: Node = _slot(h, "r")
	if n == null:
		return
	p.call(&"cast_r")
	await wait_physics_frames(2)
	var cd: float = float(p.call(&"cooldown_remaining", "r"))
	assert_false(bool(n.call(&"is_ready")), "R em recarga")
	assert_eq(str(n.call(&"get_cooldown_text")), str(int(ceil(cd))), "numero = segundos restantes arredondados para cima")
	var r0: float = float(n.call(&"get_cooldown_ratio"))
	assert_between(r0, 0.9, 1.0, "acabou de usar: quase cheia")
	await wait_seconds(1.0)
	assert_lt(float(n.call(&"get_cooldown_ratio")), r0, "a recarga diminui com o tempo")


func test_recarga_some_quando_fica_pronta() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var h: Node = _hud(m)
	var p: Node = m.call(&"get_player") as Node
	if h == null or p == null:
		return
	var n: Node = _slot(h, "q")
	if n == null:
		return
	p.call(&"cast_q", Vector3(3, 0, 0))
	await wait_physics_frames(2)
	assert_false(bool(n.call(&"is_ready")))
	var cd: float = float(p.call(&"cooldown_remaining", "q"))
	await wait_seconds(cd + 0.2)
	assert_true(bool(n.call(&"is_ready")), "Q pronta de novo")
	assert_eq(str(n.call(&"get_cooldown_text")), "")
	assert_almost_eq(float(n.call(&"get_cooldown_ratio")), 0.0, 0.001)


func test_tecla_vem_do_input_map() -> void:
	var original: Array[InputEvent] = InputMap.action_get_events("ability_q")
	InputMap.action_erase_events("ability_q")
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_Z
	InputMap.action_add_event("ability_q", ev)
	var m: Node = _kiting()
	if m != null:
		await wait_physics_frames(2)
		var h: Node = _hud(m)
		if h != null:
			var n: Node = _slot(h, "q")
			if n != null:
				assert_eq(str(n.call(&"get_key_label")), "Z", "o rotulo segue o Input Map (remapear teclas, M6)")
	InputMap.action_erase_events("ability_q")
	for e: InputEvent in original:
		InputMap.action_add_event("ability_q", e)


func test_dica_de_controles() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var h: Node = _hud(m)
	if h == null:
		return
	var hint: String = str(h.call(&"get_controls_hint"))
	for part: String in ["Clique direito", "A", "S", "Espaço"]:
		assert_string_contains(hint, part, true)


## D-077: o outro modo do jogo (antes era o Farm).
func test_reflexo_tambem_tem_a_barra() -> void:
	var m: Node = spawn_mode(REFLEXO, {"elo": "bronze", "spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 999, "augments": "off"})
	if m == null:
		return
	await wait_physics_frames(2)
	var h: Node = _hud(m)
	if h == null:
		return
	assert_not_null(_slot(h, "q"))
	assert_not_null(_slot(h, "f"))


## D-069: o W virou ativo (Correnteza) e a barra mostra a recarga dele como a das outras.
func test_w_mostra_a_recarga_como_as_outras() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var h: Node = _hud(m)
	var p: Node = m.call(&"get_player") as Node
	if h == null or p == null or not need_method(p, "cast_w"):
		return
	var n: Node = _slot(h, "w")
	if n == null:
		return
	assert_true(bool(n.call(&"is_ready")), "W comeca pronto")
	p.call(&"cast_w")
	await wait_physics_frames(2)
	var cd: float = float(p.call(&"cooldown_remaining", "w"))
	assert_gt(cd, 0.0, "W entrou em recarga")
	assert_false(bool(n.call(&"is_ready")), "W em recarga na barra")
	assert_eq(str(n.call(&"get_cooldown_text")), str(int(ceil(cd))), "numero = segundos restantes do W arredondados para cima")
	var r0: float = float(n.call(&"get_cooldown_ratio"))
	assert_between(r0, 0.9, 1.0, "acabou de usar o W: escurecimento quase cheio")
	if n.has_method(&"get_duration_text"):
		var kit: Resource = load("res://data/kit_jogavel.tres")
		if need_prop(kit, "w_cooldown"):
			assert_eq(str(n.call(&"get_duration_text")), AbilitySlot.duration_text(float(kit.get("w_cooldown"))),
				"o canto do slot W mostra a recarga cheia (antes vazio: W era passivo)")
	await wait_seconds(1.0)
	assert_lt(float(n.call(&"get_cooldown_ratio")), r0, "a recarga do W diminui com o tempo")


## D-069: o slot W se chama Correnteza (antes Ressaca, que virou a passiva inata sem tecla).
func test_slot_w_se_chama_correnteza() -> void:
	var m: Node = _kiting()
	if m == null:
		return
	await wait_physics_frames(2)
	var h: Node = _hud(m)
	if h == null:
		return
	var n: Node = _slot(h, "w")
	if n == null:
		return
	var texts: Array[String] = []
	for l: Node in n.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	assert_has(texts, "Correnteza", "nome do W na barra (veio %s)" % [texts])
	assert_does_not_have(texts, "Ressaca", "Ressaca e a passiva inata, nao o W")
