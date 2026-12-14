extends "res://tests/_support/terreno_reflexo.gd"
## D-106 (2): com a estrada ligada, argolas flutuam no ar sobre a estrada (altura nos dados), vem
## junto com ela como os elementos (nascem no horizonte e somem depois da heroina), aparecem com
## uma frequencia minima (dados) e nunca em cima de outra ameaca; sao visiveis (emissivas ciano,
## estilo B, D-104) e vem de um pool (D-002). Com a estrada desligada nao ha argolas; no
## "manual" so existem as de add_ring. Contrato: tests/CONTRATO_d106_reflexo.md.

const RING_FIELDS: PackedStringArray = ["ring_height_min", "ring_height_max", "ring_interval_max", "ring_radius"]
const RING_API: PackedStringArray = ["add_ring", "get_rings"]
const RINGS_NODE: String = "Argolas"


# --- apoio ---------------------------------------------------------------------------------

func rings_ok(m: Node = null) -> bool:
	var t: Resource = table()
	if t == null:
		return false
	for f: String in RING_FIELDS:
		if not need_prop(t, f):
			return false
	if m != null:
		for meth: String in RING_API:
			if not need_method(m, meth):
				return false
	return true


func rings(m: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v: Variant in m.call(&"get_rings") as Array:
		out.append(v as Dictionary)
	return out


func ring(m: Node, id: int) -> Dictionary:
	for d: Dictionary in rings(m):
		if int(d.get("id", -1)) == id:
			return d
	return {}


func ring_pos(d: Dictionary) -> Vector3:
	var v: Variant = d.get("position", null)
	if v is Vector3:
		return v as Vector3
	fail_test("contrato: get_rings()[i] sem position: Vector3 (%s)" % d)
	return Vector3(INF, INF, INF)


func rings_root(m: Node) -> Node:
	var terr: Node = m.find_child(NODE_NAME, true, false)
	if terr == null:
		fail_test("sem o no %s" % NODE_NAME)
		return null
	var r: Node = terr.find_child(RINGS_NODE, true, false)
	if r == null:
		fail_test("contrato: falta o no %s dentro de %s" % [RINGS_NODE, NODE_NAME])
	return r


## Meia largura da estrada (D-090).
func half_across(m: Node) -> float:
	return float(m.call(&"get_lane_count")) * float(m.call(&"get_lane_width")) * 0.5


func road_mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "ouro"}
	full.merge(cfg, true)
	var m: Node = await mode(full)
	if m == null or not rings_ok(m):
		return null
	return m


# --- dados ---------------------------------------------------------------------------------

func test_dados_das_argolas() -> void:
	if not rings_ok():
		return
	assert_between(g("ring_height_min"), 2.5, 3.5, "D-106: argola acima da cabeca dela (~1,8 m), alcancavel")
	assert_between(g("ring_height_max"), g("ring_height_min"), 5.0, "faixa de altura")
	assert_between(g("ring_interval_max"), 3.0, 12.0, "D-106: frequencia minima (intervalo maximo entre argolas, s)")
	assert_between(g("ring_radius"), 0.3, 1.2, "tamanho visivel")


# --- add_ring e a estrada ------------------------------------------------------------------

func test_add_ring_cria_argola_na_altura_dada_e_ela_vem_com_a_estrada() -> void:
	var road: float = 3.0
	var m: Node = await road_mode({"road_speed": road})
	if m == null:
		return
	var h: float = g("ring_height_min") + 0.2
	var at_p: Vector3 = at(m, -10.0, 1.0) + Vector3.UP * h
	var id: int = int(m.call(&"add_ring", at_p))
	assert_gt(id, -1, "add_ring devolve o id")
	var d0: Dictionary = ring(m, id)
	assert_false(d0.is_empty(), "get_rings() lista a argola nova")
	if d0.is_empty():
		return
	var p0: Vector3 = ring_pos(d0)
	assert_lt(Vector2(p0.x - at_p.x, p0.z - at_p.z).length(), 0.05, "no lugar pedido")
	assert_almost_eq(p0.y, h, 0.01, "na altura pedida")
	var n: int = 30
	await tick_frames(n)
	var p1: Vector3 = ring_pos(ring(m, id))
	assert_almost_eq(along_of(m, flat(p1)) - along_of(m, flat(p0)), road * float(n) * dt(), 0.02,
		"D-106: a argola anda junto com a estrada (como os elementos)")
	assert_almost_eq(cross_of(m, flat(p1)), cross_of(m, flat(p0)), 0.001, "nao muda de faixa")
	assert_almost_eq(p1.y, h, 0.001, "mesma altura")


func test_argola_some_depois_de_passar_e_volta_ao_pool() -> void:
	var road: float = 10.0
	var m: Node = await road_mode({"road_speed": road})
	if m == null:
		return
	var root: Node = rings_root(m)
	if root == null:
		return
	var before: int = count_nodes(root)
	var id: int = int(m.call(&"add_ring", at(m, g("despawn_distance") - 3.0, 0.0) + Vector3.UP * 3.0))
	assert_gt(id, -1, "pre-condicao: argola criada")
	assert_eq(count_nodes(root), before, "D-002: a argola vem do pool (nenhum no novo)")
	await tick_frames(frames_of(6.0 / road))
	assert_true(ring(m, id).is_empty(), "passou do fim da estrada: sai de get_rings()")
	assert_eq(count_nodes(root), before, "e o no volta ao pool")


func test_argola_e_visivel_e_emissiva_ciano() -> void:
	var m: Node = await road_mode({"road_speed": 0.0})
	if m == null:
		return
	var root: Node = rings_root(m)
	if root == null:
		return
	var pos: Vector3 = at(m, -8.0, 0.0) + Vector3.UP * 3.0
	m.call(&"add_ring", pos)
	await tick_frames(2)
	var found: bool = false
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		if world_aabb(mi).get_center().distance_to(pos) > 0.4:
			continue
		for mat: Material in materials_of(mi):
			var sm: StandardMaterial3D = mat as StandardMaterial3D
			if sm != null and sm.emission_enabled and rgb_dist(sm.emission, Palette.AGUA_BASE) < 0.25:
				found = true
	assert_true(found, "D-106/D-104: argola visivel no lugar dela, material emissivo ciano (agua_base)")


func test_estrada_desligada_sem_argolas() -> void:
	var m: Node = await road_mode({"terrain": "off"})
	if m == null:
		return
	assert_eq(int(m.call(&"add_ring", Vector3(0, 3, -5))), -1, "sem estrada add_ring devolve -1")
	assert_eq(rings(m).size(), 0, "sem argolas")


func test_manual_nao_cria_argolas_sozinho() -> void:
	var m: Node = await road_mode({"road_speed": 3.0})
	if m == null:
		return
	await tick_frames(frames_of(g("ring_interval_max") + g("first_spawn_seconds") + 1.0))
	assert_eq(rings(m).size(), 0, "no \"manual\" so existem as argolas de add_ring")


# --- "auto": frequencia, altura, horizonte, nunca em cima de ameaca ------------------------

func test_auto_argolas_com_frequencia_minima_no_horizonte_e_sem_ameaca_embaixo() -> void:
	var m: Node = await road_mode({"terrain": "auto", "seed": 7, "waves": false})
	if m == null:
		return
	var root: Node = rings_root(m)
	if root == null:
		return
	var nodes0: int = count_nodes(root)
	var gap_max: float = g("ring_interval_max")
	var first: float = g("first_spawn_seconds")
	var total: float = first + 3.0 * gap_max + 1.0
	var seen: Dictionary = {}
	var spawn_t: Array[float] = []
	var half: float = half_across(m)
	var bad_over: int = 0
	var bad_h: int = 0
	var bad_c: int = 0
	var bad_spawn: int = 0
	var frames: int = frames_of(total)
	for f: int in frames:
		await tick_frames(1)
		var live: Array = patches(m)
		for d: Dictionary in rings(m):
			var id: int = int(d.get("id", -1))
			var q: Vector3 = ring_pos(d)
			if not seen.has(id):
				seen[id] = true
				spawn_t.append(float(f + 1) * dt())
				if along_of(m, flat(q)) > -g("spawn_distance") + 3.0:
					bad_spawn += 1
			if q.y < g("ring_height_min") - 0.01 or q.y > g("ring_height_max") + 0.01:
				bad_h += 1
			if absf(cross_of(m, flat(q))) > half - body() + 0.01:
				bad_c += 1
			for v: Variant in live:
				var pd: Dictionary = v as Dictionary
				if rect_dist(flat(q), rect_of(pd)) < body():
					bad_over += 1
	assert_gte(spawn_t.size(), 3, "D-106: argolas aparecem sozinhas no \"auto\" (%d em %.0f s)" % [spawn_t.size(), total])
	if spawn_t.size() > 0:
		assert_lte(spawn_t[0], first + gap_max + 2.0 * dt(), "a primeira vem ate first_spawn_seconds + ring_interval_max")
	for i: int in range(1, spawn_t.size()):
		assert_lte(spawn_t[i] - spawn_t[i - 1], gap_max + 2.0 * dt(), "intervalo entre argolas <= ring_interval_max")
	assert_eq(bad_spawn, 0, "nascem no horizonte (perto da linha de surgimento, como os elementos)")
	assert_eq(bad_h, 0, "altura entre ring_height_min e ring_height_max")
	assert_eq(bad_c, 0, "dentro da estrada (trilhos, D-090)")
	assert_eq(bad_over, 0, "D-106: nunca em cima de outra ameaca (nenhum elemento a menos de um corpo embaixo dela)")
	assert_eq(count_nodes(root), nodes0, "D-002: argolas em pool")


## D-106 "nunca ao mesmo tempo que outra ameaca": com os perigos automaticos, nenhum perigo cai
## embaixo de uma argola na hora do impacto (a argola e rota de fuga; como a D-088 (5), a faixa de
## uma argola que chega conta como ocupada para os perigos). Conferido no disparo: o alvo do
## perigo contra onde a argola estara no fim do aviso.
func test_auto_perigo_nao_cai_embaixo_da_argola() -> void:
	var m: Node = await road_mode({"terrain": "auto", "spawn": "auto", "seed": 11, "waves": false})
	if m == null or not need_method(m, "get_active_skills"):
		return
	var total: float = g("first_spawn_seconds") + 4.0 * g("ring_interval_max")
	var checked: Dictionary = {}
	var fired: int = 0
	var bad: int = 0
	for f: int in frames_of(total):
		await tick_frames(1)
		for s: Variant in m.call(&"get_active_skills") as Array:
			var sk: Object = s as Object
			if sk == null or checked.has(sk.get("id")):
				continue
			checked[sk.get("id")] = true
			fired += 1
			var target: Vector3 = sk.get("target") as Vector3
			var ahead: float = road_speed(m) * maxf(float(sk.get("warn_seconds")) - float(sk.get("elapsed")), 0.0)
			for d: Dictionary in rings(m):
				var q: Vector3 = ring_pos(d)
				var q_hit: Vector2 = flat(q) + dir2(m) * ahead
				if q_hit.distance_to(flat(target)) < body() + 0.5:
					bad += 1
	assert_gt(fired, 0, "pre-condicao: perigos automaticos sairam")
	assert_eq(bad, 0, "nenhum perigo cai embaixo de uma argola viva (%d casos)" % bad)
