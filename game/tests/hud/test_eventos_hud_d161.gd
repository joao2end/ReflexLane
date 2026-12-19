extends "res://tests/_support/contract_test.gd"
## D-161: alerta dos eventos no HUD na linguagem da D-137 (texto creme, sem neon, inteiro na tela,
## sem cobrir a barra de habilidades, a de experiencia, o ouro nem a barra do chefe): aparece quando
## a heroina chega perto de um evento disponivel (com a tecla de interagir quando da para ativar),
## quando o Mercador aparece a noite e quando comeca a Noite de Lua Cheia; o marcador do evento
## no mundo some depois de usado.
## Contrato: tests/CONTRATO_eventos_d161.md (§8).

const E := preload("res://tests/_support/eventos_d161.gd")
const H := preload("res://tests/_support/hud_d137.gd")
const DN := preload("res://tests/_support/dia_noite.gd")
const MAP_SEED: int = 1001


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "events": true, "leveling": true, "loot": true,
		"pickups": false, "item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0,
		"chest_count": 0, "full_moon": false}
	full.merge(cfg, true)
	var m: Node = spawn_mode(E.SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	if not need_method(m, "get_map_events"):
		return null
	await _step(3)
	return m


func _ev(m: Node) -> Node:
	var ev: Node = m.call(&"get_map_events") as Node if m != null else null
	if ev == null:
		fail_test("contrato D-161: get_map_events() com 'events' = true")
		return null
	for meth: String in ["get_events", "get_event_node", "interact", "get_alert"]:
		if not need_method(ev, meth):
			return null
	return ev


func _alert(m: Node, ev: Node) -> Control:
	var a: Control = ev.call(&"get_alert") as Control
	var by_name: Node = m.find_child("EventAlert", true, false)
	if a == null or by_name == null:
		fail_test("contrato D-161: Control 'EventAlert' no HUD (get_alert())")
		return null
	assert_eq(a, by_name, "get_alert() e o EventAlert")
	return a


func _pos(ev: Node, i: int) -> Vector3:
	return ((ev.call(&"get_events") as Array)[i] as Dictionary)["pos"] as Vector3


func _place(m: Node, x: float, z: float) -> void:
	var p: Node3D = m.call(&"get_player") as Node3D
	p.call(&"stop")
	p.global_position = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
	p.reset_physics_interpolation()


## Ponto andavel a ~dist m do evento i.
func _near(m: Node, ev: Node, i: int, dist: float) -> bool:
	var at: Vector3 = _pos(ev, i)
	for k: int in 48:
		var a: float = TAU * float(k) / 48.0
		var x: float = at.x + cos(a) * dist
		var z: float = at.z + sin(a) * dist
		if bool(m.call(&"is_walkable", x, z)):
			_place(m, x, z)
			return true
	fail_test("pre-condicao: ponto andavel a %.1f m do evento %d" % [dist, i])
	return false


func _texts(c: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var nodes: Array[Node] = [c]
	nodes.append_array(c.find_children("*", "Label", true, false))
	nodes.append_array(c.find_children("*", "RichTextLabel", true, false))
	for n: Node in nodes:
		if n is Label and (n as Label).is_visible_in_tree():
			parts.append((n as Label).text)
		elif n is RichTextLabel and (n as RichTextLabel).is_visible_in_tree():
			parts.append((n as RichTextLabel).get_parsed_text())
	return " ".join(parts)


static func _screen_rect(c: Control) -> Rect2:
	var xf: Transform2D = c.get_global_transform_with_canvas()
	return Rect2(xf * Vector2.ZERO, c.size * xf.get_scale())


func _interact_key() -> String:
	var evs: Array[InputEvent] = InputMap.action_get_events(&"interact") if InputMap.has_action(&"interact") else []
	for e: InputEvent in evs:
		if e is InputEventKey:
			var k: InputEventKey = e as InputEventKey
			var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return OS.get_keycode_string(code)
	return "G"


# === proximidade ===============================================================================

func test_alerta_perto_do_evento_com_a_tecla() -> void:
	var p: Resource = E.params()
	var m: Node = await _mode({"event_kinds": ["altar_cobica"]})
	var ev: Node = _ev(m)
	if ev == null or p == null:
		return
	var a: Control = _alert(m, ev)
	if a == null:
		return
	await _step(int(ceil(float(p.get("alert_seconds")) * 60.0)) + 10)
	assert_false(a.is_visible_in_tree(), "longe de todo evento (passado o aviso do comeco): alerta escondido")
	if not _near(m, ev, 0, float(p.get("alert_radius")) * 0.6):
		return
	await _step(2)
	assert_true(a.is_visible_in_tree(), "perto do evento: alerta visivel")
	assert_true(_texts(a).contains(str(E.NAMES["altar_cobica"])), "alerta com o nome do evento ('%s')" % _texts(a))
	if not _near(m, ev, 0, float(p.get("activate_radius")) * 0.5):
		return
	await _step(2)
	assert_true(_texts(a).contains("[%s]" % _interact_key()), "no raio de ativacao mostra a tecla de interagir ('%s')" % _texts(a))
	ev.call(&"interact")
	await _step(3)
	assert_false(a.is_visible_in_tree(), "evento usado: o alerta de proximidade some")
	var mk: Node3D = (ev.call(&"get_event_node", 0) as Node).get_node_or_null("Marcador") as Node3D
	if mk != null:
		assert_false(mk.is_visible_in_tree(), "evento usado: o marcador no mundo some")
	_place(m, 0.0, 0.0)
	await _step(2)
	assert_false(a.is_visible_in_tree(), "longe: escondido")


func test_alerta_quando_o_mercador_aparece_mesmo_longe() -> void:
	var p: Resource = E.params()
	var m: Node = await _mode({"event_kinds": ["mercador_nevoa"]})
	var ev: Node = _ev(m)
	if ev == null or p == null:
		return
	var a: Control = _alert(m, ev)
	if a == null:
		return
	await _step(int(ceil(float(p.get("alert_seconds")) * 60.0)) + 10)
	assert_false(a.is_visible_in_tree(), "de dia, longe: sem alerta")
	(m.call(&"get_day_night") as Object).call(&"set_match_time", DN.mid_of(DN.params(), &"noite"))
	await _step(2)
	assert_true(a.is_visible_in_tree(), "o mercador apareceu: alerta (mesmo longe)")
	assert_true(_texts(a).contains(str(E.NAMES["mercador_nevoa"])), "com o nome do mercador")
	await _step(int(ceil((float(p.get("alert_seconds")) + 0.5) * 60.0)))
	assert_false(a.is_visible_in_tree(), "o aviso de aparecer some sozinho depois de alert_seconds")


func test_alerta_da_lua_cheia() -> void:
	var m: Node = await _mode({"event_kinds": [], "full_moon": true})
	var ev: Node = _ev(m)
	if ev == null:
		return
	var a: Control = _alert(m, ev)
	if a == null:
		return
	(m.call(&"get_day_night") as Object).call(&"set_match_time", DN.mid_of(DN.params(), &"noite"))
	await _step(2)
	assert_true(a.is_visible_in_tree(), "comecou a noite de lua cheia: alerta")
	assert_true(_texts(a).contains("Lua Cheia"), "alerta 'Lua Cheia' ('%s')" % _texts(a))


func test_alerta_no_comeco_avisa_os_eventos_do_mapa() -> void:
	var m: Node = await _mode({"event_kinds": ["altar_cobica", "poco_calmo", "estatua_antiga", "selo_chefe"]})
	var ev: Node = _ev(m)
	if ev == null:
		return
	var a: Control = _alert(m, ev)
	if a == null:
		return
	assert_true(a.is_visible_in_tree(), "no comeco da partida o alerta avisa que ha eventos no mapa")
	assert_true(_texts(a).contains("4"), "com quantos eventos ('%s')" % _texts(a))


# === estilo D-137 ==============================================================================

func test_alerta_na_linguagem_da_d137_sem_cobrir_o_hud() -> void:
	var p: Resource = E.params()
	var m: Node = await _mode({"event_kinds": ["altar_cobica"]})
	var ev: Node = _ev(m)
	if ev == null or p == null:
		return
	var a: Control = _alert(m, ev)
	if a == null:
		return
	if not _near(m, ev, 0, float(p.get("activate_radius")) * 0.5):
		return
	await _step(3)
	if not a.is_visible_in_tree():
		fail_test("pre-condicao: alerta visivel perto do evento")
		return
	var n: int = 0
	for c: Node in a.find_children("*", "Label", true, false):
		var l: Label = c as Label
		if l == null or not l.is_visible_in_tree() or l.text.strip_edges() == "":
			continue
		n += 1
		var fc: Color = l.get_theme_color(&"font_color")
		assert_false(H.is_neon(fc), "texto sem neon (%s)" % H.hex(fc))
		assert_true(H.same_rgb(fc, H.CREME) or H.same_rgb(fc, H.CREME_SUAVE), "texto creme da D-137 (%s)" % H.hex(fc))
	assert_gt(n, 0, "alerta tem texto")
	var r: Rect2 = _screen_rect(a)
	var vp: Rect2 = Rect2(Vector2.ZERO, m.get_viewport().get_visible_rect().size)
	assert_true(vp.grow(1.0).encloses(r), "alerta inteiro na tela (%s em %s)" % [r, vp])
	for nm: String in ["HudDock", "XpBar", "GoldCounter", "LootItems"]:
		var o: Node = m.find_child(nm, true, false)
		if o is Control and (o as Control).is_visible_in_tree():
			assert_false(_screen_rect(o as Control).grow(-1.0).intersects(r), "alerta nao cobre %s" % nm)
	if m.has_method(&"get_boss_bar"):
		var boss: Control = m.call(&"get_boss_bar") as Control
		if boss != null:
			var was: bool = boss.visible
			boss.visible = true
			assert_false(_screen_rect(boss).grow(-1.0).intersects(r), "alerta nao cobre a barra do chefe")
			boss.visible = was
	for c: Node in a.find_children("*", "Panel", true, false) + a.find_children("*", "PanelContainer", true, false):
		var sb: StyleBox = (c as Control).get_theme_stylebox(&"panel")
		if sb is StyleBoxFlat:
			var bg: Color = (sb as StyleBoxFlat).bg_color
			assert_false(H.is_neon(bg), "fundo sem neon (%s)" % H.hex(bg))
			assert_true(H.same_rgb(bg, H.MUSGO) or H.same_rgb(bg, H.MUSGO_SLOT), "fundo musgo da D-137 (%s)" % H.hex(bg))
