extends "res://tests/_support/particulas_d142.gd"
## D-142: particulas GPUParticles3D no estilo A (respingos, gotas, nevoa nas habilidades de agua
## Q W E R e no impacto do projetil de agua; poeira nos passos e nos impactos).
## Contrato: tests/CONTRATO_particulas_d142.md (so Kiting). Perf/pre-aquecimento:
## tests/perf/test_particulas_perf_d142.gd.


# --- dados ------------------------------------------------------------------------

func test_d142_dados_cobrem_os_12_efeitos_dentro_dos_limites() -> void:
	var d: Resource = data()
	if d == null:
		return
	var efeitos: Dictionary = d.get("efeitos") as Dictionary
	assert_eq(efeitos.size(), TIPO_OF.size(), "contrato D-142: exatamente %d efeitos nos dados" % TIPO_OF.size())
	var total: int = 0
	for id: String in TIPO_OF:
		var e: Dictionary = entry(d, id)
		if e.is_empty():
			continue
		for k: String in ["tipo", "amount", "lifetime", "color"]:
			assert_true(e.has(k), "contrato D-142: %s sem a chave \"%s\"" % [id, k])
		assert_eq(str(e.get("tipo", "")), str(TIPO_OF[id]), "tipo de %s" % id)
		var amount: int = int(e.get("amount", 0))
		assert_gt(amount, 0, "%s: amount > 0" % id)
		assert_lte(amount, MAX_AMOUNT_EACH, "%s: amount <= %d" % [id, MAX_AMOUNT_EACH])
		total += amount
		var life: float = float(e.get("lifetime", 0.0))
		var life_max: float = MAX_LIFETIME_NEVOA if str(TIPO_OF[id]) == "nevoa" else MAX_LIFETIME_BURST
		assert_gte(life, MIN_LIFETIME, "%s: lifetime >= %.1f s" % [id, MIN_LIFETIME])
		assert_lte(life, life_max, "%s: lifetime <= %.1f s" % [id, life_max])
	assert_lte(total, MAX_TOTAL_AMOUNT, "soma dos amount <= %d (D-002), e %d" % [MAX_TOTAL_AMOUNT, total])
	assert_gt(int(d.get("orcamento_total")), 0, "orcamento_total > 0")
	assert_lte(total, int(d.get("orcamento_total")), "soma dos amount dentro de orcamento_total")
	assert_lte(int(d.get("orcamento_total")), MAX_TOTAL_AMOUNT, "orcamento_total <= %d" % MAX_TOTAL_AMOUNT)
	var f: float = float(d.get("simples_fator"))
	assert_gt(f, 0.0, "simples_fator > 0 (variante simples, nao desligada)")
	assert_lte(f, MAX_SIMPLE_FACTOR, "simples_fator <= %.1f" % MAX_SIMPLE_FACTOR)
	assert_true(bool(d.get("simples_sem_nevoa")), "simples_sem_nevoa = true (a nevoa e a mais cara em overdraw)")


func test_d142_cores_agua_azulada_poeira_no_tom_do_chao() -> void:
	var d: Resource = data()
	if d == null:
		return
	for id: String in TIPO_OF:
		var e: Dictionary = entry(d, id)
		if e.is_empty() or not (e.get("color") is Color):
			continue
		var c: Color = e["color"] as Color
		if str(TIPO_OF[id]) == "poeira":
			assert_lte(luminance(c), MAX_DUST_LUMINANCE, "%s: poeira escura (tom do chao)" % id)
			assert_lte(c.s, MAX_DUST_SATURATION, "%s: poeira dessaturada" % id)
			assert_ne(c.to_html(false), Palette.NEUTRO_CLARO.to_html(false), "%s: sem a cor de nuvem" % id)
		else:
			assert_gte(c.h, WATER_HUE_MIN, "%s: matiz de agua (>= %.2f), e %.2f" % [id, WATER_HUE_MIN, c.h])
			assert_lte(c.h, WATER_HUE_MAX, "%s: matiz de agua (<= %.2f), e %.2f" % [id, WATER_HUE_MAX, c.h])
			if str(TIPO_OF[id]) == "nevoa":
				assert_lte(c.a, MAX_NEVOA_ALPHA, "%s: nevoa translucida (alpha <= %.1f)" % [id, MAX_NEVOA_ALPHA])


# --- nos pre-existentes, dirigidos pelos dados --------------------------------------

func test_d142_doze_emissores_gpu_existem_no_add_child_com_os_dados() -> void:
	var d: Resource = data()
	if d == null:
		return
	var packed: PackedScene = need_scene(KITING)
	if packed == null:
		return
	var m: Node = packed.instantiate()
	m.set("auto_navigate", false)
	m.call(&"scenario_setup", {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[ENEMY_POS.x, 0, ENEMY_POS.z]], "enemies_passive": true})
	add_child_autofree(m)
	var all: Dictionary = emitters(m)
	assert_eq(all.size(), TIPO_OF.size(), "contrato D-142: %d GPUParticles3D no grupo \"%s\" ja no add_child" % [TIPO_OF.size(), GROUP_PART])
	for id: String in TIPO_OF:
		assert_true(all.has(id), "contrato D-142: falta o emissor \"%s\"" % id)
		if not all.has(id):
			continue
		var n: GPUParticles3D = all[id]
		var e: Dictionary = entry(d, id)
		assert_eq(str(n.name), NODE_PREFIX + id, "nome do no")
		assert_eq(str(n.get_meta("tipo", "")), str(TIPO_OF[id]), "meta tipo de %s" % id)
		assert_false(n.emitting, "%s: nao emite antes de ser disparado" % id)
		if not e.is_empty():
			assert_eq(n.amount, int(e.get("amount", -1)), "%s: amount vem dos dados" % id)
			assert_almost_eq(n.lifetime, float(e.get("lifetime", -1.0)), 0.001, "%s: lifetime vem dos dados" % id)
		assert_eq(n.one_shot, not CONTINUOUS.has(id), "%s: one_shot so nos de W e R continuos" % id)
		assert_eq(n.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: sem sombra" % id)
		assert_eq(n.draw_passes, 1, "%s: um draw pass" % id)
		assert_true(n.process_material is ParticleProcessMaterial, "%s: ParticleProcessMaterial" % id)
		var mesh: Mesh = n.draw_pass_1
		assert_not_null(mesh, "%s: malha de particula" % id)
		if mesh != null:
			assert_eq(mesh.get_surface_count(), 1, "%s: 1 superficie" % id)
			assert_false(mesh is SphereMesh or mesh is CapsuleMesh or mesh is CylinderMesh, "%s: sem forma de nuvem arredondada" % id)
			if mesh.get_surface_count() > 0:
				var verts: int = (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				assert_lte(verts, MAX_VERTICES, "%s: particula leve (<= %d vertices)" % [id, MAX_VERTICES])
		var mat: Material = _draw_material(n)
		assert_true(mat is StandardMaterial3D, "%s: StandardMaterial3D" % id)
		if mat is StandardMaterial3D:
			var sm: StandardMaterial3D = mat as StandardMaterial3D
			assert_ne(sm.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "%s: transparencia ligada" % id)
			assert_true(sm.vertex_color_use_as_albedo, "%s: fade pela cor do vertice" % id)
		var pm: ParticleProcessMaterial = n.process_material as ParticleProcessMaterial
		if pm != null:
			var tex: GradientTexture1D = pm.color_ramp as GradientTexture1D
			assert_not_null(tex, "%s: color_ramp (fade de opacidade)" % id)
			if tex != null and tex.gradient != null:
				var g: Gradient = tex.gradient
				assert_almost_eq(g.get_color(g.get_point_count() - 1).a, 0.0, 0.001, "%s: alpha 0 no fim da vida" % id)


static func _draw_material(n: GPUParticles3D) -> Material:
	if n.material_override != null:
		return n.material_override
	var mesh: Mesh = n.draw_pass_1
	if mesh == null:
		return null
	if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material != null:
		return (mesh as PrimitiveMesh).material
	if mesh.get_surface_count() > 0:
		return mesh.surface_get_material(0)
	return null


# --- habilidades de agua -----------------------------------------------------------

func _cast(p: Node3D, slot: String) -> void:
	match slot:
		"q":
			p.call(&"cast_q", Vector3(0.0, 0.0, 1.5))
		"w":
			p.call(&"cast_w")
		"e":
			p.call(&"cast_e")
		"r":
			p.call(&"cast_r")


func test_d142_cada_habilidade_dispara_os_seus_emissores_e_so_eles() -> void:
	for slot: String in ["q", "w", "e", "r"]:
		var m: Node = hero_mode()
		if m == null:
			return
		await tick_frames(2)
		var ps: Object = fx_of(m)
		if ps == null:
			return
		var p: Node3D = player_of_mode(m)
		for id: String in TIPO_OF:
			assert_eq(bursts(ps, id), 0, "%s: sem disparo antes de conjurar (%s)" % [id, slot])
		_cast(p, slot)
		await tick_frames(REACT_FRAMES)
		for id: String in TIPO_OF:
			var mine: bool = (ABILITY_IDS[slot] as Array).has(id)
			if mine:
				assert_eq(bursts(ps, id), 1, "contrato D-142: %s dispara 1x com %s" % [id, slot.to_upper()])
				var n: GPUParticles3D = emitter_of(ps, id)
				if n != null:
					assert_true(n.emitting, "%s emitindo logo apos o %s" % [id, slot.to_upper()])
					assert_lte(ground_dist(n.global_position, Vector3.ZERO), NEAR_CAST, "%s nasce junto da heroina" % id)
			else:
				assert_eq(bursts(ps, id), 0, "%s nao dispara com %s" % [id, slot.to_upper()])
		m.queue_free()
		await tick_frames(2)


## W e R duram: os emissores continuos ficam ligados enquanto a habilidade dura e param depois.
func test_d142_w_e_r_emitem_enquanto_duram_e_param_depois() -> void:
	for slot: String in ["w", "r"]:
		var m: Node = hero_mode()
		if m == null:
			return
		await tick_frames(2)
		var ps: Object = fx_of(m)
		if ps == null:
			return
		var p: Node3D = player_of_mode(m)
		_cast(p, slot)
		await tick_frames(30)
		for id: String in ABILITY_IDS[slot]:
			var n: GPUParticles3D = emitter_of(ps, id)
			if n != null:
				assert_true(n.emitting, "%s ainda emite com a habilidade ativa (%s)" % [id, slot.to_upper()])
		var seconds: float = float(p.get("kit").get("w_duration" if slot == "w" else "r_duration"))
		await tick_frames(int(ceil(seconds * 60.0)) + 20)
		for id: String in ABILITY_IDS[slot]:
			var n: GPUParticles3D = emitter_of(ps, id)
			if n != null:
				assert_false(n.emitting, "%s para de emitir depois do fim do %s" % [id, slot.to_upper()])
		m.queue_free()
		await tick_frames(2)


# --- impacto do projetil de agua e poeira ---------------------------------------------

func test_d142_impacto_do_projetil_tem_agua_e_poeira_no_ponto_do_acerto() -> void:
	var m: Node = hero_mode()
	if m == null:
		return
	await tick_frames(2)
	var ps: Object = fx_of(m)
	if ps == null:
		return
	var p: Node3D = player_of_mode(m)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	for id: String in IMPACT_IDS:
		assert_eq(bursts(ps, id), 0, "%s: sem disparo antes do ataque" % id)
	p.call(&"command_attack", e)
	var ok: bool = await esperar_ate(func() -> bool: return bursts(ps, "impacto_respingo") >= 1, WAIT_IMPACT_FRAMES)
	assert_true(ok, "contrato D-142: o impacto do projetil dispara impacto_respingo")
	await tick_frames(1)
	for id: String in IMPACT_IDS:
		assert_gte(bursts(ps, id), 1, "contrato D-142: %s dispara no acerto" % id)
		var n: GPUParticles3D = emitter_of(ps, id)
		if n != null:
			assert_true(n.emitting, "%s emitindo no acerto" % id)
			assert_lte(ground_dist(n.global_position, e.global_position), NEAR_IMPACT, "%s nasce no ponto do acerto" % id)
	assert_eq(bursts(ps, "q_respingo"), 0, "o acerto nao e o Q")


## Um disparo por acerto, nao por frame: em 1,5 s de ataques seguidos a contagem acompanha os acertos.
func test_d142_um_disparo_por_acerto() -> void:
	var m: Node = hero_mode()
	if m == null:
		return
	await tick_frames(2)
	var ps: Object = fx_of(m)
	if ps == null:
		return
	var p: Node3D = player_of_mode(m)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	p.call(&"command_attack", e)
	await esperar_ate(func() -> bool: return bursts(ps, "impacto_respingo") >= 1, WAIT_IMPACT_FRAMES)
	var first: int = bursts(ps, "impacto_respingo")
	await tick_frames(5)
	assert_eq(bursts(ps, "impacto_respingo"), first, "sem novo disparo enquanto nao ha novo acerto")
	assert_eq(bursts(ps, "impacto_poeira"), bursts(ps, "impacto_respingo"), "poeira e agua do mesmo acerto")


# --- poeira nos passos ----------------------------------------------------------------

func test_d142_poeira_a_cada_passo_so_andando() -> void:
	var m: Node = hero_mode()
	if m == null:
		return
	await tick_frames(2)
	var ps: Object = fx_of(m)
	if ps == null:
		return
	var p: Node3D = player_of_mode(m)
	await tick_frames(60)
	assert_eq(bursts(ps, "passo_poeira"), 0, "parada: sem poeira de passo")
	p.call(&"command_move", WALK_TO)
	await tick_frames(180)
	var walked: int = bursts(ps, "passo_poeira")
	assert_gte(walked, 3, "contrato D-142: poeira em cada passada (>= 3 em 3 s correndo), e %d" % walked)
	var n: GPUParticles3D = emitter_of(ps, "passo_poeira")
	if n != null:
		assert_lte(ground_dist(n.global_position, p.global_position), 4.0, "a poeira fica nos pes dela")
	p.call(&"stop")
	await tick_frames(20)
	var stopped: int = bursts(ps, "passo_poeira")
	await tick_frames(60)
	assert_eq(bursts(ps, "passo_poeira"), stopped, "parou: sem novos passos")


# --- opcoes graficas no minimo -----------------------------------------------------------

func test_d142_graphics_settings_is_minimum() -> void:
	var gs: GraphicsSettings = GraphicsSettings.shared()
	if not need_method(gs, "is_minimum"):
		return
	graphics_to_full()
	assert_false(bool(gs.call(&"is_minimum")), "tudo ligado: nao e minimo")
	graphics_to_minimum()
	assert_true(bool(gs.call(&"is_minimum")), "tudo desligado (menos vsync): minimo")
	gs.set_enabled(GraphicsSettings.GLOW, true)
	assert_false(bool(gs.call(&"is_minimum")), "um efeito ligado: nao e minimo")


func test_d142_no_minimo_vira_variante_simples_sem_nevoa() -> void:
	var d: Resource = data()
	if d == null:
		return
	graphics_to_minimum()
	var m: Node = hero_mode()
	if m == null:
		return
	await tick_frames(2)
	var ps: Object = fx_of(m)
	if ps == null:
		return
	assert_eq(StringName(ps.call(&"quality")), QUALITY_SIMPLE, "contrato D-142: qualidade simples com os graficos no minimo")
	var factor: float = float(d.get("simples_fator"))
	for id: String in TIPO_OF:
		var n: GPUParticles3D = emitter_of(ps, id)
		var e: Dictionary = entry(d, id)
		if n == null or e.is_empty():
			continue
		var full: int = int(e.get("amount", 1))
		assert_lte(n.amount, maxi(1, ceili(float(full) * factor)), "%s: amount reduzido a %.0f%% ou menos" % [id, factor * 100.0])
		assert_gte(n.amount, 1, "%s: continua existindo (variante simples, nao desligada)" % id)
	var p: Node3D = player_of_mode(m)
	p.call(&"cast_e")
	await tick_frames(REACT_FRAMES)
	var respingo: GPUParticles3D = emitter_of(ps, "e_respingo")
	var nevoa: GPUParticles3D = emitter_of(ps, "e_nevoa")
	if respingo != null:
		assert_true(respingo.emitting, "respingo continua na variante simples")
	if nevoa != null:
		assert_false(nevoa.emitting, "nevoa nunca emite na variante simples")
		assert_false(nevoa.visible, "nevoa escondida na variante simples")


func test_d142_graficos_cheios_usam_amount_dos_dados_e_mudanca_vale_em_jogo() -> void:
	var d: Resource = data()
	if d == null:
		return
	graphics_to_full()
	var m: Node = hero_mode()
	if m == null:
		return
	await tick_frames(2)
	var ps: Object = fx_of(m)
	if ps == null:
		return
	assert_eq(StringName(ps.call(&"quality")), QUALITY_FULL, "qualidade cheia com os graficos ligados")
	graphics_to_minimum()
	await tick_frames(REACT_FRAMES)
	assert_eq(StringName(ps.call(&"quality")), QUALITY_SIMPLE, "mudar a opcao em jogo vale em ate %d frames" % REACT_FRAMES)
	graphics_to_full()
	await tick_frames(REACT_FRAMES)
	assert_eq(StringName(ps.call(&"quality")), QUALITY_FULL, "ligar de novo volta a qualidade cheia")
	for id: String in TIPO_OF:
		var n: GPUParticles3D = emitter_of(ps, id)
		var e: Dictionary = entry(d, id)
		if n != null and not e.is_empty():
			assert_eq(n.amount, int(e.get("amount", -1)), "%s: amount cheio de volta" % id)
