extends "res://tests/_support/contract_test.gd"
## D-158 fase 2: barra de experiencia no HUD (linguagem da D-137) e painel das 3 cartas ao subir de nivel,
## com teclado (1, 2, 3) e mouse (clique esquerdo na carta), trava curta ao abrir (nao escolhe por
## acidente), clique direito e ESC nunca escolhem, e as teclas 1/2 nao trocam a arma com o painel aberto.
## Contrato: tests/CONTRATO_progressao_d158_f2.md (§8, §9).

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PARAMS: String = "res://data/nivel_partida.tres"
const H := preload("res://tests/_support/hud_d137.gd")
const MAP_SEED: int = 1001
const EPS: float = 0.0005
const RATIO_TOL: float = 0.02
const KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _lock_seconds() -> float:
	if not ResourceLoader.exists(PARAMS):
		fail_test("contrato D-158: falta %s" % PARAMS)
		return 0.5
	var p: Resource = load(PARAMS)
	if p == null or not need_prop(p, "choice_lock_seconds"):
		return 0.5
	return float(p.get("choice_lock_seconds"))


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "leveling": true, "pickup_drop_chance": 0.0}
	full.merge(cfg, true)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	if not need_method(m, "get_leveling"):
		return null
	await _step(3)
	return m


func _lv(m: Node) -> Node:
	if m == null:
		return null
	var l: Node = m.call(&"get_leveling") as Node
	if l == null:
		fail_test("contrato D-158: get_leveling() com 'leveling' = true")
		return null
	for meth: String in ["get_level", "get_xp", "get_xp_to_next", "add_xp", "is_choosing", "get_cards",
			"choose_card", "get_picks", "get_lock_left", "apply_card"]:
		if not need_method(l, meth):
			return null
	return l


func _level_up(l: Node) -> void:
	l.call(&"add_xp", float(l.call(&"get_xp_to_next")) - float(l.call(&"get_xp")) + 0.01)
	await _step(2)


func _wait_lock() -> void:
	await get_tree().create_timer(_lock_seconds() + 0.15, true, false, true).timeout
	await _step(1)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


func _click_at(at: Vector2, button: MouseButton) -> void:
	var mv: InputEventMouseMotion = InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	Input.parse_input_event(mv)
	await wait_process_frames(1)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
		await wait_process_frames(1)


static func _center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


static func _screen_rect(c: Control) -> Rect2:
	var xf: Transform2D = c.get_global_transform_with_canvas()
	return Rect2(xf * Vector2.ZERO, c.size * xf.get_scale())


static func _key_of(c: Dictionary) -> String:
	var kind: String = str(c.get("kind", ""))
	if kind == "melhoria_arma":
		return "melhoria_arma:%s:%s" % [c.get("id", ""), c.get("stat", "")]
	if kind == "cura":
		return "cura"
	return "%s:%s" % [kind, c.get("id", "")]


func _xp_bar(m: Node) -> Control:
	var n: Node = m.find_child("XpBar", true, false)
	if n == null or not (n is Control):
		fail_test("contrato D-158: falta o Control 'XpBar' no HUD do modo")
		return null
	return n as Control


func _panel(m: Node) -> Control:
	var n: Node = m.find_child("LevelUpPanel", true, false)
	if n == null or not (n is Control):
		fail_test("contrato D-158: falta o Control 'LevelUpPanel'")
		return null
	return n as Control


## Cartas do painel: {card_index: Control}.
func _cards(panel: Control) -> Dictionary:
	var out: Dictionary = {}
	for n: Node in panel.find_children("*", "Control", true, false):
		if n.has_meta(&"card_index"):
			out[int(n.get_meta(&"card_index"))] = n
	return out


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
		assert_false(H.is_neon(fc), "%s: texto '%s' sem neon (%s)" % [ctx, l.text.left(20), H.hex(fc)])
		assert_true(H.same_rgb(fc, H.CREME) or H.same_rgb(fc, H.CREME_SUAVE),
			"%s: texto '%s' creme da D-137 (%s)" % [ctx, l.text.left(20), H.hex(fc)])
	assert_gt(n, 0, "%s: tem texto" % ctx)


# === barra =====================================================================================

func test_barra_de_experiencia_mostra_progresso_e_nivel() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	var bar: Control = _xp_bar(m)
	if bar == null:
		return
	assert_true(bar.is_visible_in_tree(), "XpBar visivel na partida")
	var ranges: Array[Node] = bar.find_children("*", "Range", true, false)
	if bar is Range:
		ranges.insert(0, bar)
	assert_gt(ranges.size(), 0, "XpBar tem um Range (preenchimento)")
	if ranges.is_empty():
		return
	var r: Range = ranges[0] as Range
	var need: float = float(l.call(&"get_xp_to_next"))
	l.call(&"add_xp", need * 0.5)
	await _step(3)
	var ratio: float = (r.value - r.min_value) / maxf(r.max_value - r.min_value, 1.0e-6)
	assert_almost_eq(ratio, float(l.call(&"get_xp")) / need, RATIO_TOL, "barra = xp / xp_to_next")
	assert_true(_texts(bar).contains("1"), "mostra o nivel 1 ('%s')" % _texts(bar))
	await _level_up(l)
	l.call(&"choose_card", 0)
	await _step(3)
	assert_true(_texts(bar).contains("2"), "depois de subir mostra o nivel 2 ('%s')" % _texts(bar))
	var ratio2: float = (r.value - r.min_value) / maxf(r.max_value - r.min_value, 1.0e-6)
	assert_almost_eq(ratio2, float(l.call(&"get_xp")) / float(l.call(&"get_xp_to_next")), RATIO_TOL,
		"a barra recomeca no nivel novo")


func test_barra_na_paleta_d137_e_no_lugar_certo() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	l.call(&"add_xp", 1.0)
	await _step(3)
	var bar: Control = _xp_bar(m)
	if bar == null:
		return
	_labels_creme(bar, "XpBar")
	var ranges: Array[Node] = bar.find_children("*", "Range", true, false)
	if bar is Range:
		ranges.insert(0, bar)
	var ok_fill: Array[Color] = [H.FOLHA, H.TERRA, H.CREME, H.CREME_SUAVE]
	ok_fill.append_array(H.RAMPA)
	for n: Node in ranges:
		var fill: Color = Color.TRANSPARENT
		if n is ProgressBar:
			var sb: StyleBoxFlat = (n as ProgressBar).get_theme_stylebox(&"fill") as StyleBoxFlat
			if sb != null:
				fill = sb.bg_color
		elif n is TextureProgressBar:
			fill = (n as TextureProgressBar).tint_progress
		if fill.a <= 0.0:
			continue
		assert_false(H.is_neon(fill), "preenchimento sem neon (%s)" % H.hex(fill))
		var near: bool = false
		for c: Color in ok_fill:
			if H.same_rgb(fill, c, 0.12):
				near = true
		assert_true(near, "preenchimento na paleta da D-137 (folha/terra/creme/rampa verde), veio %s" % H.hex(fill))
	var vp: Rect2 = Rect2(Vector2.ZERO, m.get_viewport().get_visible_rect().size)
	var br: Rect2 = _screen_rect(bar)
	assert_true(vp.grow(1.0).encloses(br), "XpBar inteira na tela (%s em %s)" % [br, vp])
	var dock: Node = m.find_child("HudDock", true, false)
	if dock is Control and (dock as Control).is_visible_in_tree():
		assert_false(_screen_rect(dock as Control).grow(-1.0).intersects(br), "XpBar nao cobre o HudDock (D-137)")
	if m.has_method(&"get_boss_bar"):
		var boss: Control = m.call(&"get_boss_bar") as Control
		if boss != null:
			assert_false(_screen_rect(boss).grow(-1.0).intersects(br), "XpBar nao cobre a barra do chefe")


# === painel ====================================================================================

func test_painel_aparece_so_escolhendo_com_3_cartas() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	var panel: Control = _panel(m)
	if panel == null:
		return
	assert_false(panel.is_visible_in_tree(), "sem subida o painel fica escondido")
	await _level_up(l)
	await _step(1)
	assert_true(panel.is_visible_in_tree(), "subiu: painel visivel")
	var cards: Dictionary = _cards(panel)
	for i: int in 3:
		assert_true(cards.has(i), "carta com meta card_index = %d" % i)
	if cards.size() < 3:
		return
	var data: Array = l.call(&"get_cards") as Array
	var vp: Rect2 = Rect2(Vector2.ZERO, m.get_viewport().get_visible_rect().size)
	for i: int in 3:
		var c: Control = cards[i] as Control
		assert_true(c.is_visible_in_tree(), "carta %d visivel" % i)
		var txt: String = _texts(c)
		var nm: String = str((data[i] as Dictionary).get("name", ""))
		assert_true(nm != "" and txt.contains(nm), "carta %d mostra o nome '%s' ('%s')" % [i, nm, txt])
		assert_true(txt.contains(str(i + 1)), "carta %d mostra a tecla %d ('%s')" % [i, i + 1, txt])
		assert_true(vp.grow(1.0).encloses(_screen_rect(c)), "carta %d inteira na tela" % i)
	_labels_creme(panel, "LevelUpPanel")
	l.call(&"choose_card", 0)
	await _step(2)
	assert_false(panel.is_visible_in_tree(), "escolheu: painel some")


# === trava, teclado e mouse ====================================================================

func test_trava_ao_abrir_ignora_tecla_e_clique() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	await _level_up(l)
	var lock: float = _lock_seconds()
	assert_gt(float(l.call(&"get_lock_left")), lock - 0.2, "ao abrir, a trava esta valendo (get_lock_left)")
	await _key(KEY_1)
	var panel: Control = _panel(m)
	if panel != null:
		var cards: Dictionary = _cards(panel)
		if cards.has(0):
			await _click_at(_center(cards[0] as Control), MOUSE_BUTTON_LEFT)
	assert_true(bool(l.call(&"is_choosing")), "durante a trava, tecla e clique nao escolhem")
	assert_eq((l.call(&"get_picks") as Array).size(), 0, "nada escolhido na trava")
	await _wait_lock()
	assert_almost_eq(float(l.call(&"get_lock_left")), 0.0, EPS, "a trava acaba (tempo real, com o jogo parado)")
	var want: String = _key_of((l.call(&"get_cards") as Array)[1] as Dictionary)
	await _key(KEY_2)
	await _step(1)
	assert_eq(l.call(&"get_picks") as Array, [want], "depois da trava, a tecla 2 escolhe a 2a carta")
	assert_false(bool(l.call(&"is_choosing")), "escolheu: o jogo retoma")


func test_tecla_escolhe_sem_trocar_a_arma() -> void:
	var m: Node = await _mode({"unlocked_weapons": ["jato_agua", "arco_longo"], "weapons": ["jato_agua", "arco_longo"]})
	var l: Node = _lv(m)
	if l == null:
		return
	var p: Node = m.call(&"get_player") as Node
	var slot0: int = int(p.call(&"get_weapon_slot"))
	await _level_up(l)
	await _wait_lock()
	var want: String = _key_of((l.call(&"get_cards") as Array)[1] as Dictionary)
	await _key(KEY_2)
	await _step(2)
	assert_eq(l.call(&"get_picks") as Array, [want], "tecla 2 escolheu a 2a carta")
	assert_eq(int(p.call(&"get_weapon_slot")), slot0, "com o painel aberto a tecla 2 nao troca a arma (D-116)")


func test_teclado_numerico_escolhe() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	await _level_up(l)
	await _wait_lock()
	var want: String = _key_of((l.call(&"get_cards") as Array)[2] as Dictionary)
	await _key(KEY_KP_3)
	await _step(1)
	assert_eq(l.call(&"get_picks") as Array, [want], "teclado numerico 3 escolhe a 3a carta")


func test_clique_esquerdo_escolhe_e_direito_nao() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	await _level_up(l)
	await _wait_lock()
	var panel: Control = _panel(m)
	if panel == null:
		return
	var cards: Dictionary = _cards(panel)
	if not cards.has(2):
		fail_test("contrato: carta card_index = 2")
		return
	var at: Vector2 = _center(cards[2] as Control)
	await _click_at(at, MOUSE_BUTTON_RIGHT)
	await _step(1)
	assert_true(bool(l.call(&"is_choosing")), "clique direito nunca escolhe")
	var want: String = _key_of((l.call(&"get_cards") as Array)[2] as Dictionary)
	await _click_at(at, MOUSE_BUTTON_LEFT)
	await _step(1)
	assert_eq(l.call(&"get_picks") as Array, [want], "clique esquerdo na 3a carta a escolhe")


func test_esc_nao_escolhe_nem_fecha() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	await _level_up(l)
	await _wait_lock()
	await _key(KEY_ESCAPE)
	await _step(2)
	assert_true(bool(l.call(&"is_choosing")), "ESC nao fecha a escolha")
	assert_eq((l.call(&"get_picks") as Array).size(), 0, "ESC nao escolhe")


func test_segunda_escolha_tem_trava_nova() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	l.call(&"add_xp", float(l.call(&"get_xp_to_next")) * 3.0)
	await _step(2)
	await _wait_lock()
	await _key(KEY_1)
	await _step(1)
	assert_eq((l.call(&"get_picks") as Array).size(), 1, "primeira escolha pela tecla")
	assert_true(bool(l.call(&"is_choosing")), "a proxima pendente abre")
	assert_gt(float(l.call(&"get_lock_left")), 0.2, "a proxima escolha abre com trava nova")
	await _key(KEY_1)
	assert_eq((l.call(&"get_picks") as Array).size(), 1, "tecla logo depois de abrir nao escolhe (nao pula a carta)")


# === tomos novos no grupo de pilhas (D-157) ====================================================

func test_tomos_novos_aparecem_nas_pilhas() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	var root: Node = m.find_child("UpgradeStacks", true, false)
	if root == null:
		fail_test("D-157: UpgradeStacks no HUD")
		return
	l.call(&"apply_card", {"kind": "tomo", "id": "dano"})
	await _step(3)
	var entry: Control = null
	for n: Node in root.find_children("*", "Control", true, false):
		if n.has_meta(&"upgrade_id") and str(n.get_meta(&"upgrade_id")) == "dano":
			entry = n as Control
	assert_not_null(entry, "UpgradeStacks tem a entrada do tomo 'dano' (meta upgrade_id)")
	if entry != null:
		assert_true(entry.is_visible_in_tree(), "com 1 pilha a entrada do tomo aparece")
