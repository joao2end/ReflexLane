extends "res://tests/_support/contract_test.gd"
## D-161: eventos ligados na partida, sorteio pela semente do mapa e posicionamento. Sem a chave
## `events` nada muda; o Flow liga no jogo real; cada partida tem 4-6 eventos de mapa, os do
## sorteio puro da semente, em chao andavel, longe do comeco e entre si, alcancaveis a pe; mesma
## semente, mesmos lugares; nos com o modelo dos dados (sem neon) e o marcador no mundo.
## Contrato: tests/CONTRATO_eventos_d161.md (§3, §4, §5).

const E := preload("res://tests/_support/eventos_d161.gd")
const H := preload("res://tests/_support/hud_d137.gd")
const FLOW: String = "res://src/ui/flow.gd"
const MAP_SEED: int = 1001
const OTHER_SEEDS: Array[int] = [2002, 3003]
const EPS: float = 0.01
const GROUND_TOL: float = 1.5
const PATH_TOL: float = 1.5
const EMISSION_MAX: float = 0.3
const EVENTS_API: PackedStringArray = ["get_events", "get_event_node", "activate", "interact", "get_circle_progress",
	"is_full_moon_drawn", "is_full_moon_active", "get_xp_mult", "get_enemy_bonus", "is_seal_armed",
	"get_challenge_left", "get_offers", "buy_offer", "get_alert"]


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "events": true, "leveling": true, "loot": true,
		"pickup_drop_chance": 0.0, "item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0,
		"chest_count": 0}
	full.merge(cfg, true)
	var m: Node = spawn_mode(E.SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_map_events", "get_player", "get_enemies", "get_ground_height", "is_walkable",
			"get_map_bounds", "get_terrain_map", "get_pressure"]:
		if not need_method(m, meth):
			return null
	await _step(3)
	return m


func _ev(m: Node) -> Node:
	if m == null:
		return null
	var ev: Node = m.call(&"get_map_events") as Node
	if ev == null:
		fail_test("contrato D-161: com 'events' = true, get_map_events() devolve o no MapEvents")
		return null
	assert_eq(str(ev.name), E.NODE_NAME, "no '%s'" % E.NODE_NAME)
	assert_eq(ev.get_parent(), m, "MapEvents e filho do modo")
	for meth: String in EVENTS_API:
		if not need_method(ev, meth):
			return null
	return ev


func _params() -> Resource:
	var p: Resource = E.params()
	if p == null:
		fail_test("contrato D-161: falta %s" % E.PARAMS)
	return p


func _list(ev: Node) -> Array:
	return ev.call(&"get_events") as Array


# === ligado so quando pedido ===================================================================

func test_sem_eventos_nada_muda() -> void:
	var m: Node = await _mode({"events": false, "leveling": false, "loot": false})
	if m == null:
		return
	assert_null(m.call(&"get_map_events"), "sem 'events': get_map_events() = null")
	assert_null(m.find_child(E.NODE_NAME, true, false), "sem 'events': nenhum no MapEvents")
	assert_null(m.find_child("EventAlert", true, false), "sem 'events': nenhum alerta no HUD")
	assert_eq(m.call(&"get_pressure") as Vector2, Vector2.ONE, "sem eventos (e sem itens): sem pressao")
	for e: Variant in m.call(&"get_enemies") as Array:
		assert_false((e as Object).has_meta(E.ENEMY_META), "nenhum inimigo de evento")
	await _step(30)
	assert_eq(Log.find(E.LOG_CAT).size(), 0, "nenhum log de evento")


func test_padrao_do_cenario_e_desligado() -> void:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED}
	var m: Node = spawn_mode(E.SCENE, full)
	if m == null or not need_method(m, "get_map_events"):
		return
	await _step(3)
	assert_null(m.call(&"get_map_events"), "sem a chave 'events' as suites antigas nao mudam")


func test_flow_liga_os_eventos_no_jogo_real() -> void:
	var fs: GDScript = need_script(FLOW)
	if fs == null:
		return
	for sub: String in ["misto", "range", "melee", "survivor"]:
		var x: Dictionary = fs.call(&"play_extra", "kiting", 300.0, sub) as Dictionary
		assert_true(bool(x.get("events", false)), "Flow.play_extra(kiting, %s) liga 'events'" % sub)
		assert_true(bool(x.get("leveling", false)), "%s: com a progressao (fase 2)" % sub)
	assert_false(bool((fs.call(&"play_extra", "outro", 0.0, "") as Dictionary).get("events", false)),
		"fora do Kiting nao liga")


# === sorteio ===================================================================================

func test_eventos_sao_os_do_sorteio_da_semente() -> void:
	var p: Resource = _params()
	if p == null or not need_method(p, "draw_match"):
		return
	for seed: int in [MAP_SEED] + OTHER_SEEDS:
		var m: Node = await _mode({"map_seed": seed})
		var ev: Node = _ev(m)
		if ev == null:
			return
		var want: Dictionary = p.call(&"draw_match", seed) as Dictionary
		var got: Array = _list(ev)
		var kinds: Array = []
		var gold: Array = []
		for i: int in got.size():
			var d: Dictionary = got[i] as Dictionary
			for k: String in ["index", "kind", "pos", "golden", "state"]:
				assert_true(d.has(k), "get_events()[%d] tem '%s'" % [i, k])
			assert_eq(int(d.get("index", -1)), i, "index = posicao na lista")
			kinds.append(str(d.get("kind", "")))
			gold.append(bool(d.get("golden", false)))
		assert_eq(kinds, want["kinds"] as Array, "semente %d: tipos = draw_match" % seed)
		assert_eq(gold, want["golden"] as Array, "semente %d: dourados = draw_match" % seed)
		assert_between(kinds.size(), 4, 6, "semente %d: 4-6 eventos de mapa" % seed)
		assert_eq(bool(ev.call(&"is_full_moon_drawn")), bool(want["full_moon"]), "semente %d: lua cheia = draw_match" % seed)
		m.queue_free()
		await _step(2)


func test_posicoes_em_chao_andavel_longe_do_comeco_e_entre_si() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var far: float = float(p.get("min_from_start"))
	var sp: float = float(p.get("min_spacing"))
	var margin: float = float(p.get("map_margin"))
	var cd: Resource = p.call(&"get_event", "circulo_mare") as Resource if p.has_method(&"get_event") else null
	var ring: float = float((cd.get("params") as Dictionary).get("radius", 4.0)) if cd != null else 4.0
	for seed: int in [MAP_SEED] + OTHER_SEEDS:
		for start: Array in [[0, 0, 0], [6, 0, -4]]:
			var m: Node = await _mode({"map_seed": seed, "player_pos": start})
			var ev: Node = _ev(m)
			if ev == null:
				return
			var s0: Vector3 = Vector3(float(start[0]), 0.0, float(start[2]))
			var bounds: Rect2 = m.call(&"get_map_bounds") as Rect2
			var tm: Object = m.call(&"get_terrain_map") as Object
			var evs: Array = _list(ev)
			for i: int in evs.size():
				var d: Dictionary = evs[i] as Dictionary
				var pos: Vector3 = d["pos"] as Vector3
				var ctx: String = "semente %d, comeco %s, evento %d (%s)" % [seed, s0, i, d["kind"]]
				assert_true(bool(m.call(&"is_walkable", pos.x, pos.z)), "%s: chao andavel" % ctx)
				assert_almost_eq(pos.y, float(m.call(&"get_ground_height", pos.x, pos.z)), GROUND_TOL, "%s: no chao" % ctx)
				assert_gte(E.flat(pos, s0), far - EPS, "%s: a >= %.0f m do comeco" % [ctx, far])
				assert_true(bounds.grow(-margin).has_point(Vector2(pos.x, pos.z)), "%s: dentro do mapa com margem" % ctx)
				for j: int in range(i + 1, evs.size()):
					assert_gte(E.flat(pos, (evs[j] as Dictionary)["pos"] as Vector3), sp - EPS, "%s: longe do evento %d" % [ctx, j])
				if str(d["kind"]) == "circulo_mare":
					for k: int in 8:
						var a: float = TAU * float(k) / 8.0
						assert_true(bool(m.call(&"is_walkable", pos.x + cos(a) * ring, pos.z + sin(a) * ring)),
							"%s: o anel inteiro em chao andavel (ponto %d)" % [ctx, k])
				if tm != null and tm.has_method(&"find_path"):
					var pts: PackedVector3Array = PackedVector3Array()
					var end: Vector3 = tm.call(&"find_path", Vector3(s0.x, float(m.call(&"get_ground_height", s0.x, s0.z)), s0.z), pos, pts) as Vector3
					assert_lte(E.flat(end, pos), PATH_TOL, "%s: alcancavel a pe do comeco" % ctx)
			m.queue_free()
			await _step(2)


func test_mesma_semente_mesmos_lugares() -> void:
	var a: Node = await _mode()
	var ea: Node = _ev(a)
	if ea == null:
		return
	var la: Array = _list(ea).duplicate(true)
	var b: Node = await _mode()
	var eb: Node = _ev(b)
	if eb == null:
		return
	var lb: Array = _list(eb)
	assert_eq(lb.size(), la.size(), "mesma semente: mesmo numero de eventos")
	for i: int in mini(la.size(), lb.size()):
		assert_eq(str((lb[i] as Dictionary)["kind"]), str((la[i] as Dictionary)["kind"]), "mesmo tipo %d" % i)
		assert_lte(E.flat((lb[i] as Dictionary)["pos"] as Vector3, (la[i] as Dictionary)["pos"] as Vector3), 0.01,
			"mesmo lugar %d" % i)
	var c: Node = await _mode({"map_seed": OTHER_SEEDS[0]})
	var ec: Node = _ev(c)
	if ec == null:
		return
	var lc: Array = _list(ec)
	var same: bool = lc.size() == la.size()
	for i: int in mini(la.size(), lc.size()):
		if E.flat((lc[i] as Dictionary)["pos"] as Vector3, (la[i] as Dictionary)["pos"] as Vector3) > 1.0:
			same = false
	assert_false(same, "outra semente: outros lugares")


func test_cenario_forca_tipos_e_posicoes() -> void:
	var m: Node = await _mode({"event_kinds": ["altar_cobica", "poco_calmo"],
		"event_positions": [[30, 0, 30], [-30, 0, 30]], "full_moon": true})
	var ev: Node = _ev(m)
	if ev == null:
		return
	var l: Array = _list(ev)
	assert_eq(l.size(), 2, "event_kinds substitui o sorteio")
	if l.size() == 2:
		assert_eq(str((l[0] as Dictionary)["kind"]), "altar_cobica", "tipo forcado 0")
		assert_eq(str((l[1] as Dictionary)["kind"]), "poco_calmo", "tipo forcado 1")
		var p0: Vector3 = (l[0] as Dictionary)["pos"] as Vector3
		assert_true(bool(m.call(&"is_walkable", p0.x, p0.z)), "posicao forcada ajustada para chao andavel")
		assert_lte(E.flat(p0, Vector3(30, 0, 30)), 6.0, "posicao forcada perto do pedido (ajuste ao chao andavel)")
	assert_true(bool(ev.call(&"is_full_moon_drawn")), "full_moon = true forca a lua cheia")
	var m2: Node = await _mode({"event_kinds": [], "full_moon": false})
	var e2: Node = _ev(m2)
	if e2 == null:
		return
	assert_eq(_list(e2).size(), 0, "event_kinds = [] sem eventos de mapa")
	assert_false(bool(e2.call(&"is_full_moon_drawn")), "full_moon = false tira a lua cheia")


func test_estado_inicial_e_mercador_so_a_noite() -> void:
	var m: Node = await _mode({"event_kinds": ["poco_calmo", "mercador_nevoa"]})
	var ev: Node = _ev(m)
	if ev == null:
		return
	var l: Array = _list(ev)
	if l.size() != 2:
		fail_test("pre-condicao: 2 eventos forcados")
		return
	assert_eq(str((l[0] as Dictionary)["state"]), "disponivel", "evento comeca disponivel")
	assert_eq(str((l[1] as Dictionary)["state"]), "oculto", "de dia o mercador fica oculto")
	var n1: Node3D = ev.call(&"get_event_node", 1) as Node3D
	assert_not_null(n1, "get_event_node(1)")
	if n1 != null:
		assert_false(n1.visible, "mercador de dia: no escondido")


# === nos, modelos e marcadores =================================================================

func test_nos_dos_eventos_com_modelo_e_marcador_sem_neon() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var m: Node = await _mode({"event_kinds": Array(E.MAP_KINDS)})
	var ev: Node = _ev(m)
	if ev == null:
		return
	var l: Array = _list(ev)
	assert_eq(l.size(), E.MAP_KINDS.size(), "os 7 forcados")
	for i: int in l.size():
		var kind: String = str((l[i] as Dictionary)["kind"])
		var n: Node3D = ev.call(&"get_event_node", i) as Node3D
		if n == null:
			fail_test("get_event_node(%d) devolve o Node3D do evento" % i)
			continue
		assert_eq(n.get_parent(), ev, "%s: no filho do MapEvents" % kind)
		assert_eq(str(n.name), "Evento%d" % i, "%s: nome Evento%d" % [kind, i])
		assert_lte(E.flat(n.global_position, (l[i] as Dictionary)["pos"] as Vector3), 0.05, "%s: no na posicao" % kind)
		var model: Node = n.get_node_or_null("Model")
		assert_not_null(model, "%s: filho Model" % kind)
		var d: Resource = p.call(&"get_event", kind) as Resource
		if model != null and d != null:
			assert_eq(model.scene_file_path, str(d.get("model_path")), "%s: Model vem do model_path dos dados" % kind)
		var mk: Node3D = n.get_node_or_null("Marcador") as Node3D
		assert_not_null(mk, "%s: filho Marcador (marcador no mundo)" % kind)
		if mk != null and kind != "mercador_nevoa":
			assert_true(mk.is_visible_in_tree(), "%s: marcador visivel enquanto disponivel" % kind)
			var lbls: Array[Node] = mk.find_children("*", "Label3D", true, false)
			if mk is Label3D:
				lbls.append(mk)
			var named: bool = false
			for lb: Node in lbls:
				if (lb as Label3D).text.contains(str(E.NAMES[kind])):
					named = true
				assert_false(H.is_neon((lb as Label3D).modulate), "%s: rotulo sem neon" % kind)
			assert_true(named, "%s: o marcador mostra o nome do evento" % kind)
		_check_materials(n, kind)


func _check_materials(root: Node, ctx: String) -> void:
	var gis: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
	assert_gt(gis.size(), 0, "%s: tem geometria" % ctx)
	for g: Node in gis:
		var mats: Array[Material] = []
		var gi: GeometryInstance3D = g as GeometryInstance3D
		if gi.material_override != null:
			mats.append(gi.material_override)
		if gi.material_overlay != null:
			mats.append(gi.material_overlay)
		var mi: MeshInstance3D = gi as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var sm: Material = mi.get_active_material(s)
				if sm != null:
					mats.append(sm)
		for mat: Material in mats:
			var bm: BaseMaterial3D = mat as BaseMaterial3D
			if bm == null:
				continue
			assert_false(H.is_neon(bm.albedo_color), "%s: albedo sem neon (%s em %s)" % [ctx, H.hex(bm.albedo_color), g.name])
			if bm.emission_enabled:
				assert_lte(bm.emission_energy_multiplier, EMISSION_MAX, "%s: emissao discreta em %s" % [ctx, g.name])
				assert_false(H.is_neon(bm.emission), "%s: emissao sem neon em %s" % [ctx, g.name])


func test_eventos_em_todos_os_submodos() -> void:
	for sub: String in ["misto", "range", "melee", "survivor"]:
		var m: Node = await _mode({"submode": sub, "enemies": null} if sub == "survivor" else {"submode": sub})
		var ev: Node = _ev(m)
		if ev == null:
			return
		assert_between(_list(ev).size(), 4, 6, "%s: 4-6 eventos de mapa" % sub)
		m.queue_free()
		await _step(2)
