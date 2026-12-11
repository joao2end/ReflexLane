extends "res://tests/_support/terreno_reflexo.gd"
## D-098 (refina a D-078): no Reflexo com a estrada ligada, a nevoa nao esconde nada dentro da
## estrada ate a linha de surgimento (s = -spawn_distance); a penumbra so cresce alem dela, aos
## poucos. Sem estrada ("off") a nevoa segue como na D-078 (tests/kiting/test_nevoa_guerra.gd).
## Feedback do usuario: "os objetos aparecem do nada; a penumbra esconde os objetos; quero a
## penumbra la no horizonte". Contrato: tests/CONTRATO_nevoa_guerra.md, secao "D-098".

const CLEAR_MAX: float = 0.15
## Amostras: atravessada a cada AMOSTRA_C, ao longo a cada AMOSTRA_S; de ATRAS m atras da heroina.
const AMOSTRA_C: float = 1.0
const AMOSTRA_S: float = 2.0
const ATRAS: float = 4.0
## Alem da linha de surgimento: a penumbra sobe gradual (nunca degrau) e fica forte no fim.
const BEYOND: float = 24.0
const MAX_STEP_PER_M: float = 0.4
const MONO_TOL: float = 0.02
const BEYOND_MIN: float = 0.5
const FAR_CORNER: float = 17.0


func _fog_of(m: Node) -> Node:
	if m == null or not need_method(m, "get_fog"):
		return null
	var f: Node = m.call(&"get_fog") as Node
	if f == null:
		fail_test("get_fog() do Reflexo devolveu nulo")
		return null
	f.call(&"refresh")
	return f


func _density(fog: Node, p: Vector3) -> float:
	return float(fog.call(&"get_density", p.x, p.z))


func _half_road(m: Node) -> float:
	var tr: Node = m.get_node_or_null(NODE_NAME)
	if tr != null and tr.has_method(&"half_road"):
		return float(tr.call(&"half_road"))
	return 6.0


func _check_clear_road(setting: String) -> void:
	var m: Node = await mode({"terrain": setting, "elo": "ouro"})
	var fog: Node = _fog_of(m)
	if fog == null:
		return
	var spawn: float = g("spawn_distance")
	var half: float = _half_road(m)
	var hs: float = along_of(m, flat(player(m).global_position))
	var worst: float = 0.0
	var worst_at: Vector2 = Vector2.ZERO
	var s: float = hs + ATRAS
	while s >= -spawn - 0.001:
		var c: float = -half
		while c <= half + 0.001:
			var d: float = _density(fog, at(m, s, c))
			if d > worst:
				worst = d
				worst_at = Vector2(s, c)
			c += AMOSTRA_C
		s -= AMOSTRA_S
	for c: float in [-half, 0.0, half]:
		var d: float = _density(fog, at(m, -spawn, c))
		if d > worst:
			worst = d
			worst_at = Vector2(-spawn, c)
	assert_true(worst <= CLEAR_MAX, "D-098 (%s): nevoa <= %.2f em toda a estrada ate a linha de surgimento; pior %.2f em (s, c) = %s (spawn_distance %.1f)"
		% [setting, CLEAR_MAX, worst, worst_at, spawn])


func test_estrada_auto_sem_nevoa_ate_a_linha_de_surgimento() -> void:
	await _check_clear_road("auto")


func test_estrada_manual_sem_nevoa_ate_a_linha_de_surgimento() -> void:
	await _check_clear_road("manual")


func test_nevoa_so_aparece_alem_da_linha_de_surgimento_e_aos_poucos() -> void:
	var m: Node = await mode({"terrain": "manual", "elo": "ouro"})
	var fog: Node = _fog_of(m)
	if fog == null:
		return
	var spawn: float = g("spawn_distance")
	var prev: float = _density(fog, at(m, -spawn, 0.0))
	var first_over: float = -1.0
	var max_step: float = 0.0
	var d: float = prev
	var x: float = 0.5
	while x <= BEYOND:
		d = _density(fog, at(m, -spawn - x, 0.0))
		assert_true(d >= prev - MONO_TOL, "D-098: alem da linha a densidade nao diminui (%.2f -> %.2f a %.1f m)" % [prev, d, x])
		max_step = maxf(max_step, (d - prev) / 0.5)
		if first_over < 0.0 and d > CLEAR_MAX:
			first_over = x
		prev = d
		x += 0.5
	assert_true(first_over >= 0.0, "D-098: a penumbra aparece alem da linha de surgimento (max %.2f a %.0f m dela)" % [d, BEYOND])
	assert_true(d >= BEYOND_MIN, "D-098: a %.0f m alem da linha a densidade ja e >= %.2f (foi %.2f)" % [BEYOND, BEYOND_MIN, d])
	assert_true(max_step <= MAX_STEP_PER_M, "D-098: degrade gradual, sobe no maximo %.1f por metro (foi %.2f)" % [MAX_STEP_PER_M, max_step])


func test_elementos_da_estrada_visiveis_do_surgimento_ate_passar() -> void:
	var m: Node = await mode({"terrain": "manual", "elo": "ouro", "road_speed": 8.0})
	var fog: Node = _fog_of(m)
	if fog == null:
		return
	var spawn: float = g("spawn_distance")
	var lanes: int = maxi(int(m.call(&"get_lane_count")), 1)
	var i: int = 0
	for type: String in TYPES:
		var c: float = float(m.call(&"get_lane_center", i % lanes))
		var id: int = add(m, type, at(m, -spawn + 1.0, c))
		assert_true(id >= 0, "add_terrain(%s) criou o elemento" % type)
		i += 1
	var checked: int = 0
	var worst: float = 0.0
	var worst_what: String = ""
	var hidden: String = ""
	var hs: float = along_of(m, flat(player(m).global_position))
	for step: int in 400:
		await wait_physics_frames(2)
		fog.call(&"refresh")
		var alive: int = 0
		for v: Variant in patches(m):
			var dd: Dictionary = v as Dictionary
			var node: Node3D = dd.get("node", null) as Node3D
			if node == null or not node.is_inside_tree():
				continue
			alive += 1
			var center: Vector2 = rect_of(dd).get_center()
			var sc: float = along_of(m, center)
			if sc > hs + ATRAS:
				continue  # ja passou da heroina: fora do alcance da D-098
			checked += 1
			if not node.is_visible_in_tree() and hidden == "":
				hidden = "%s (s = %.1f)" % [dd.get("type"), sc]
			var dn: float = float(fog.call(&"get_density", center.x, center.y))
			if dn > worst:
				worst = dn
				worst_what = "%s (s = %.1f)" % [dd.get("type"), sc]
		if alive == 0:
			break
	assert_gt(checked, TYPES.size(), "elementos amostrados enquanto cruzavam a estrada (%d)" % checked)
	assert_eq(hidden, "", "D-098: elemento da estrada nao visivel na arvore")
	assert_true(worst <= CLEAR_MAX, "D-098: nevoa <= %.2f sobre os elementos da estrada ate passarem; pior %.2f em %s" % [CLEAR_MAX, worst, worst_what])


func test_perigos_na_estrada_nao_ficam_escondidos() -> void:
	var m: Node = await mode({"terrain": "manual", "elo": "ouro"})
	var fog: Node = _fog_of(m)
	if fog == null or not need_method(m, "fire_skill") or not need_method(m, "get_active_skills"):
		return
	var spawn: float = g("spawn_distance")
	var from: Vector3 = at(m, -spawn, 0.0)
	var to: Vector3 = at(m, 0.0, 0.0)
	for type: String in ReflexoSkill.TYPES:
		var id: int = int(m.call(&"fire_skill", type, from, to))
		assert_true(id >= 0, "fire_skill(%s) lancou o perigo" % type)
	await wait_physics_frames(3)
	fog.call(&"refresh")
	var worst: float = 0.0
	var worst_at: String = ""
	for sk: Node3D in m.call(&"get_active_skills"):
		assert_true(sk.is_visible_in_tree(), "D-098: o perigo %s e visto na estrada" % sk.get("type"))
		for frac: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var d: float = _density(fog, from.lerp(to, frac))
			if d > worst:
				worst = d
				worst_at = "%s a %.0f%% da trajetoria" % [sk.get("type"), frac * 100.0]
	assert_true(worst <= CLEAR_MAX, "D-098: sem nevoa na trajetoria dos perigos; pior %.2f (%s)" % [worst, worst_at])


func test_sem_estrada_a_nevoa_segue_a_d078() -> void:
	var m: Node = await mode({"terrain": "off", "elo": "ouro", "player_pos": [-15, 0, -15]})
	var fog: Node = _fog_of(m)
	if fog == null:
		return
	assert_true(float(fog.call(&"get_density", -15.0, -15.0)) <= CLEAR_MAX, "D-078: claro onde a heroina esta")
	assert_true(float(fog.call(&"get_density", FAR_CORNER, FAR_CORNER)) >= 0.9, "D-078: penumbra completa no canto oposto (sem estrada)")
	assert_false(bool(fog.call(&"is_point_visible", FAR_CORNER, FAR_CORNER)), "D-078: fora da visao no canto oposto")
