extends "res://tests/_support/arma_d126.gd"
## D-126: cada arma tem projetil, rastro e impacto proprios (7 estilos distintos), em pool por
## estilo, mantendo a cor do time da heroina. Contrato: tests/CONTRATO_projetil_arma_d126.md,
## secao 2. Disco, Orbe e Lanca so podem ser equipados depois da D-116: os testes de
## comportamento deles ficam vermelhos ate la (os de dados valem ja).

const ALL_IDS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const GROW_FRAMES: int = 4
const VIOLET_MIN: float = 255.0
const VIOLET_MAX: float = 310.0
const COLD_MIN: float = 170.0
const COLD_MAX: float = 250.0


# === dados ===============================================================================

func test_dados_estilo_de_projetil_por_arma() -> void:
	var seen: Dictionary = {}
	for id: String in ALL_IDS:
		var e: Dictionary = entry(id)
		if e.is_empty():
			continue
		if not e.has("projectile"):
			fail_test("D-126: modelos_itens.tres, arma '%s' sem o campo projectile (id do estilo do projetil)" % id)
			continue
		assert_eq(str(e["projectile"]), str(STYLE_OF[id]), "%s: estilo do projetil" % id)
		assert_false(seen.has(e["projectile"]), "%s: estilo repetido de %s" % [id, str(seen.get(e["projectile"], ""))])
		seen[e["projectile"]] = id
	assert_eq(seen.size(), 7, "7 estilos distintos")
	var p: Dictionary = entry("padrao")
	if p.has("projectile"):
		assert_eq(str(p["projectile"]), "jato", "padrao = jato_agua")


# === o visual em voo e o impacto de cada arma ==========================================================

## Dispara com a arma `id`, observa o visual em voo e o impacto, e devolve o que viu
## (vazio se algo faltou). Faz as conferencias comuns.
func _fly(id: String, check: bool = true) -> Dictionary:
	var want: String = str(STYLE_OF[id])
	var m: Node = await weapon_mode()
	if m == null:
		return {}
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	if not equip(p, id):
		return {}
	await step(2)
	var landed: Array[bool] = []
	p.connect(&"attack_landed", func(_t: Node3D) -> void: landed.append(true))
	p.call(&"command_attack", e)
	var v: Node3D = await wait_hero_vfx(m)
	if v == null:
		return {}
	await step(GROW_FRAMES)
	if not is_instance_valid(v) or not v.is_visible_in_tree():
		fail_test("%s: o visual sumiu antes de %d quadros de voo" % [id, GROW_FRAMES])
		return {}
	var rec: Dictionary = {"mode": m}
	for k: String in ["estilo", "forma", "rastro", "giro", "acento"]:
		rec[k] = desc(v, k)
	var core: GeometryInstance3D = v.call(&"get_core") as GeometryInstance3D if v.has_method(&"get_core") else null
	var trail: GeometryInstance3D = v.call(&"get_trail") as GeometryInstance3D if v.has_method(&"get_trail") else null
	rec["core_mat"] = material_of(core)
	rec["trail_mat"] = material_of(trail)
	rec["sig"] = str([rec["forma"], rec["rastro"], mat_params(rec["core_mat"] as Material),
		mat_params(rec["trail_mat"] as Material), snappedf(v.scale.x, 0.01),
		core.get_class() if core != null else "", trail.get_class() if trail != null else ""])
	if check:
		_check_vfx(id, v, want, core, trail)
	# acerto: impacto proprio
	var tpos: Vector3 = e.global_position
	for i: int in WAIT_FRAMES:
		if not landed.is_empty():
			break
		await get_tree().physics_frame
	if landed.is_empty():
		fail_test("%s: o ataque nao chegou ao alvo" % id)
		return rec
	var imp: Array[Node3D] = []
	for i: int in IMPACT_APPEAR_FRAMES + 1:
		imp = visible_in(m, GROUP_IMPACT)
		if not imp.is_empty():
			break
		await get_tree().physics_frame
	rec["impacts"] = imp
	if check:
		_check_impact(id, m, imp, want, tpos)
	rec["impacto"] = desc(imp[0], "impacto") if not imp.is_empty() else null
	return rec


func _check_vfx(id: String, v: Node3D, want: String, core: GeometryInstance3D, trail: GeometryInstance3D) -> void:
	assert_eq(str(desc(v, "estilo")), want, "%s: estilo do visual do projetil (get_style_id() ou meta 'estilo')" % id)
	assert_eq(str(desc(v, "forma")), str(SHAPE_OF[want]), "%s: forma do nucleo" % id)
	assert_eq(str(desc(v, "rastro")), str(TRAIL_OF[want]), "%s: tipo de rastro" % id)
	assert_eq(str(v.call(&"get_team")), "hero", "%s: o projetil segue do time da heroina" % id)
	# nucleo emissivo na cor do time
	if core == null:
		fail_test("%s: get_core() devolveu null" % id)
	else:
		var em: Array = emission_of(material_of(core))
		assert_true(bool(em[0]), "%s: nucleo emissivo" % id)
		assert_gte(float(em[1]), CORE_MIN_ENERGY, "%s: energia da emissao" % id)
		var col: Color = em[2] as Color
		assert_gte(col.s, CORE_MIN_SATURATION, "%s: cor saturada" % id)
		var hue: float = col.h * 360.0
		assert_between(hue, HERO_HUE_MIN, HERO_HUE_MAX, "%s: matiz do nucleo %.0f graus fica na familia do time da heroina" % [id, hue])
		for ec: Color in enemy_colors():
			assert_gte(hue_gap_deg(col, ec), ENEMY_MIN_HUE_GAP, "%s: nucleo distinto dos projeteis inimigos (matiz %.0f x %.0f)" % [id, hue, ec.h * 360.0])
	# rastro
	if trail == null:
		fail_test("%s: get_trail() devolveu null" % id)
	else:
		assert_true(trail.is_visible_in_tree(), "%s: rastro visivel" % id)
		if trail is GPUParticles3D:
			assert_false((trail as GPUParticles3D).local_coords, "%s: particulas do rastro em coordenadas de mundo" % id)
			assert_lte((trail as GPUParticles3D).amount, 64, "%s: particulas do rastro" % id)
	var pts: PackedVector3Array = v.call(&"get_trail_points") as PackedVector3Array
	assert_between(pts.size(), 2, TRAIL_MAX_POINTS, "%s: pontos do rastro" % id)
	if pts.size() >= 2 and core != null:
		assert_lte(pts[pts.size() - 1].distance_to(core.global_position), TRAIL_HEAD_EPS, "%s: rastro acompanha o nucleo" % id)
		var length: float = 0.0
		for i: int in range(1, pts.size()):
			length += pts[i].distance_to(pts[i - 1])
		assert_lte(length, TRAIL_MAX_LENGTH, "%s: comprimento do rastro" % id)
	# detalhes por estilo
	var acc: Variant = desc(v, "acento")
	match want:
		"disco":
			var spin: Variant = desc(v, "giro")
			assert_true(spin != null and float(spin) > 0.5, "Disco: gira em voo (get_spin_rate() > 0.5 rad/s), veio %s" % str(spin))
		"orbe":
			assert_true(acc is Color, "Orbe: get_accent_color() (violeta)")
			if acc is Color:
				assert_between((acc as Color).h * 360.0, VIOLET_MIN, VIOLET_MAX, "Orbe: acento violeta")
		"gelo":
			assert_true(acc is Color, "Lanca: get_accent_color() (rastro frio)")
			if acc is Color:
				assert_between((acc as Color).h * 360.0, COLD_MIN, COLD_MAX, "Lanca: acento frio")
				assert_gte((acc as Color).v, 0.7, "Lanca: acento claro de gelo")


func _check_impact(id: String, m: Node, imp: Array[Node3D], want: String, tpos: Vector3) -> void:
	assert_false(imp.is_empty(), "%s: um impacto aparece em ate %d quadros do acerto" % [id, IMPACT_APPEAR_FRAMES])
	if imp.is_empty():
		return
	assert_eq(str(desc(imp[0], "estilo")), want, "%s: estilo do impacto" % id)
	assert_eq(str(desc(imp[0], "impacto")), str(IMPACT_OF[want]), "%s: tipo de impacto" % id)
	assert_lte(ground_dist(imp[0].global_position, tpos), IMPACT_NEAR, "%s: impacto no ponto do acerto" % id)
	assert_lte(group_in(m, GROUP_IMPACT).size(), IMPACT_POOL_MAX, "%s: pool de impactos" % id)
	var splash: Node3D = m.find_child("SplashFx", true, false) as Node3D
	if want == "bola":
		assert_true(splash != null and splash.visible, "Canhao: respingo em area visivel no acerto")
	elif splash != null:
		assert_false(splash.visible, "%s: sem respingo em area (so o Canhao tem)" % id)


func test_projetil_jato_agua() -> void:
	await _fly("jato_agua")


func test_projetil_arco_longo() -> void:
	await _fly("arco_longo")


func test_projetil_besta_rapida() -> void:
	await _fly("besta_rapida")


func test_projetil_canhao_mare() -> void:
	await _fly("canhao_mare")


func test_projetil_disco_bumerangue() -> void:
	await _fly("disco_bumerangue")


func test_projetil_orbe_ricochete() -> void:
	await _fly("orbe_ricochete")


func test_projetil_lanca_geada() -> void:
	await _fly("lanca_geada")


# === distintos de verdade (nao so o rotulo) ============================================================

func _distinct(ids: PackedStringArray) -> void:
	var sigs: Dictionary = {}
	var cores: Dictionary = {}
	var trails: Dictionary = {}
	var impacts: Dictionary = {}
	for id: String in ids:
		var r: Dictionary = await _fly(id, false)
		if r.is_empty():
			continue
		assert_false(sigs.has(r["sig"]), "%s: visual igual ao de %s (mesma forma, rastro, material e escala): %s" % [id, str(sigs.get(r["sig"], "")), r["sig"]])
		sigs[r["sig"]] = id
		var cm: Material = r["core_mat"] as Material
		var tm: Material = r["trail_mat"] as Material
		if cm != null:
			assert_false(cores.has(cm), "%s: material do nucleo compartilhado com %s (cada estilo tem o seu)" % [id, str(cores.get(cm, ""))])
			cores[cm] = id
		if tm != null:
			assert_false(trails.has(tm), "%s: material do rastro compartilhado com %s" % [id, str(trails.get(tm, ""))])
			trails[tm] = id
		if r.get("impacto", null) != null:
			assert_false(impacts.has(r["impacto"]), "%s: impacto igual ao de %s" % [id, str(impacts.get(r["impacto"], ""))])
			impacts[r["impacto"]] = id
	assert_eq(sigs.size(), ids.size(), "um visual distinto por arma")


func test_visuais_distintos_nas_armas_de_hoje() -> void:
	await _distinct(NOW_IDS)


func test_visuais_distintos_nas_7_armas() -> void:
	await _distinct(ALL_IDS)


# === pool por estilo: nenhum no novo por disparo depois do aquecimento ==========================

func _pool(ids: PackedStringArray) -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	var fx: Object = fx_of(p)
	if fx == null:
		return
	var shots_before: int = 0
	var counts: Array[int] = []
	var vfx_nodes: Array[int] = []
	var impact_nodes: Array[int] = []
	var mats: Dictionary = {}
	for round_i: int in 3:
		for id: String in ids:
			if not equip(p, id):
				return
			p.call(&"command_attack", e)
			var v: Node3D = await wait_hero_vfx(m)
			if v == null:
				return
			var mat: Material = material_of(v.call(&"get_core") as GeometryInstance3D)
			if mats.has(id):
				assert_true(mats[id] == mat, "%s: o mesmo material do nucleo em todo disparo (pool por estilo)" % id)
			mats[id] = mat
			await step(1)
			p.call(&"stop")
			await until(func() -> bool: return int(fx.call(&"active_shots")) == 0, 300)
			await step(70)
		counts.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		vfx_nodes.append(group_in(m, GROUP_VFX).size())
		impact_nodes.append(group_in(m, GROUP_IMPACT).size())
	assert_eq(counts[2], counts[1], "nenhum no novo por disparo depois do aquecimento (%s)" % str(counts))
	assert_eq(vfx_nodes[2], vfx_nodes[1], "visuais de projetil: pool fixo (%s)" % str(vfx_nodes))
	assert_eq(impact_nodes[2], impact_nodes[1], "impactos: pool fixo (%s)" % str(impact_nodes))
	assert_lte(impact_nodes[2], IMPACT_POOL_MAX, "pool de impactos pequeno")
	assert_gt(shots_before + counts.size(), 0)


func test_pool_sem_nos_novos_nas_armas_de_hoje() -> void:
	await _pool(NOW_IDS)


func test_pool_sem_nos_novos_nas_7_armas() -> void:
	await _pool(ALL_IDS)


# === materiais pre-aquecidos (sem travada no 1o uso de cada arma) =====================================

## Materiais (e process_material) das geometrias visiveis em `roots` (e descendentes).
func _note_materials(roots: Array, out: Dictionary) -> void:
	for root: Node in roots:
		var all: Array[Node] = [root]
		all.append_array(root.find_children("*", "GeometryInstance3D", true, false))
		for n: Node in all:
			var g: GeometryInstance3D = n as GeometryInstance3D
			if g == null or not g.is_visible_in_tree():
				continue
			for mat: Material in [g.material_override, g.material_overlay, material_of(g)]:
				if mat != null:
					out[mat] = n.name
			if g is GPUParticles3D and (g as GPUParticles3D).process_material != null:
				out[(g as GPUParticles3D).process_material] = n.name


func _visible_materials(m: Node, out: Dictionary) -> void:
	_note_materials(visible_in(m, GROUP_VFX), out)
	_note_materials(visible_in(m, GROUP_IMPACT), out)


func _prewarm(id: String) -> void:
	var packed: PackedScene = need_scene(KITING)
	if packed == null:
		return
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[TARGET_POS.x, 0, TARGET_POS.z]],
		"enemies_passive": true, "map_seed": MAP_SEED, "pickups": false})
	if m == null:
		return
	var initial: Dictionary = {}
	_note_materials([m], initial)  # tudo que ja esta visivel no add_child (copias de pre-aquecimento)
	var listed: Dictionary = {}
	if m.has_method(&"get_prewarm_list"):
		for it: Variant in m.call(&"get_prewarm_list") as Array:
			if it is Material:
				listed[it] = true
	var p: Node3D = player_of(m)
	if p.has_method(&"get_prewarmed_materials"):
		for mat: Variant in p.call(&"get_prewarmed_materials") as Array:
			if mat is Material:
				listed[mat] = true
	await step(3)
	var e: Node3D = target_of(m)
	if not equip(p, id):
		return
	var seen: Dictionary = {}
	p.call(&"command_attack", e)
	for i: int in 240:
		await get_tree().physics_frame
		_visible_materials(m, seen)
		if not visible_in(m, GROUP_IMPACT).is_empty():
			break
	assert_gt(seen.size(), 0, "%s: materiais vistos no voo e no impacto" % id)
	var missing: PackedStringArray = PackedStringArray()
	for mat: Material in seen:
		if not initial.has(mat) and not listed.has(mat):
			missing.append("%s (%s em %s)" % [mat.get_class(), mat_params(mat).left(60), seen[mat]])
	assert_eq(missing.size(), 0, "%s: todo material do projetil/impacto da arma esta pre-aquecido (D-002): %s" % [id, str(missing)])


func test_pre_aquecimento_jato_agua() -> void:
	await _prewarm("jato_agua")


func test_pre_aquecimento_arco_longo() -> void:
	await _prewarm("arco_longo")


func test_pre_aquecimento_besta_rapida() -> void:
	await _prewarm("besta_rapida")


func test_pre_aquecimento_canhao_mare() -> void:
	await _prewarm("canhao_mare")


func test_pre_aquecimento_disco_bumerangue() -> void:
	await _prewarm("disco_bumerangue")


func test_pre_aquecimento_orbe_ricochete() -> void:
	await _prewarm("orbe_ricochete")


func test_pre_aquecimento_lanca_geada() -> void:
	await _prewarm("lanca_geada")


# === D-116: o Orbe salta e o visual continua do estilo dele ============================================

func test_orbe_ricochete_mantem_o_visual_nos_saltos() -> void:
	var m: Node = await weapon_mode(true)
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m, 0)
	target_of(m, 1)
	if not equip(p, "orbe_ricochete"):
		return
	await step(2)
	p.call(&"command_attack", e)
	var first: Node3D = await wait_hero_vfx(m)
	if first == null:
		return
	assert_eq(str(desc(first, "estilo")), "orbe", "1o voo do Orbe")
	# depois do 1o impacto o Orbe salta: volta a haver visual em voo, ainda do estilo do Orbe
	await until(func() -> bool: return not visible_in(m, GROUP_IMPACT).is_empty(), WAIT_FRAMES)
	await until(func() -> bool: return hero_vfx(m).is_empty(), 60)
	var hop: bool = await until(func() -> bool:
		var v: Array[Node3D] = hero_vfx(m)
		return not v.is_empty() and str(desc(v[0], "estilo")) == "orbe", 90)
	assert_true(hop, "Orbe: apos o impacto ha um novo visual em voo do estilo 'orbe' (o salto)")
