extends "res://tests/_support/contract_test.gd"
## D-125: ciclo de dia e noite no Kiting, SO na iluminacao (sol/lua: cor, energia e angulo; ceu e
## luz ambiente; cor e densidade da nevoa; luz quente da heroina acende a noite). Mesmos assets e
## materiais a qualquer hora: nada de recolorir natureza, runas/flores brilhando ou vaga-lumes
## mudando com o horario. Leitura (times, alcance, dano, raio de visao) igual ao meio-dia e a
## meia-noite. Contrato: tests/CONTRATO_dia_noite.md. Headless: objetos, nunca pixels.

const DN = preload("res://tests/_support/dia_noite.gd")
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const MAP_SEED: int = 1001
const COLOR_EPS: float = 0.01
const VAL_EPS: float = 0.01
const ELEV_EPS: float = 1.0
## Chamadas de set_match_time no teste de alocacao.
const ALLOC_CALLS: int = 600


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": MAP_SEED, "pickups": false}
	full.merge(cfg, true)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await wait_physics_frames(3)
	return m


## O controlador do modo (null + falha de contrato se faltar).
func _dn(m: Node) -> Node:
	if m == null or not need_method(m, "get_day_night"):
		return null
	var dn: Node = m.call(&"get_day_night") as Node
	if dn == null:
		fail_test("contrato: KitingMode.get_day_night() devolve o no DayNight")
		return null
	for meth: String in ["get_time_of_day", "get_phase", "get_night_factor", "get_match_time", "set_match_time", "get_lighting", "get_params"]:
		if not need_method(dn, meth):
			return null
	return dn


func _api() -> Array:
	var s: GDScript = need_script(DN.SCRIPT_PATH)
	var p: Resource = DN.params()
	if s == null or p == null:
		if p == null:
			fail_test("contrato: falta %s" % DN.DATA_PATH)
		return []
	return [s, p]


## Leva o relogio a t e deixa a cena aplicar.
func _at(dn: Node, t: float) -> void:
	dn.call(&"set_match_time", t)
	await wait_physics_frames(1)


# === relogio no modo ============================================================================

func test_modo_tem_o_relogio_e_comeca_de_manha() -> void:
	var m: Node = await _mode()
	var dn: Node = _dn(m)
	if dn == null:
		return
	assert_eq(str(dn.name), DN.NODE_NAME, "no DayNight chamado %s" % DN.NODE_NAME)
	assert_eq(dn.get_parent(), m, "DayNight e filho do modo Kiting")
	assert_eq(StringName(str(dn.call(&"get_phase"))), DN.PHASE_DAY, "a partida comeca de dia (manha)")
	assert_lt(float(dn.call(&"get_time_of_day")), 0.05, "comeco da manha")
	assert_almost_eq(float(dn.call(&"get_night_factor")), 0.0, 0.0001, "manha: night_factor 0")


func test_relogio_anda_com_a_partida_e_para_na_pausa() -> void:
	var m: Node = await _mode()
	var dn: Node = _dn(m)
	if dn == null:
		return
	var t0: float = float(dn.call(&"get_match_time"))
	await wait_physics_frames(30)
	var t1: float = float(dn.call(&"get_match_time"))
	assert_almost_eq(t1 - t0, 0.5, 0.06, "o relogio anda com o tempo de partida (30 quadros = 0,5 s)")
	if not need_method(m, "pause") or not need_method(m, "resume"):
		return
	m.call(&"pause")
	assert_true(bool(m.call(&"is_paused")), "pausou (D-102)")
	var tod: float = float(dn.call(&"get_time_of_day"))
	var tp: float = float(dn.call(&"get_match_time"))
	await wait_physics_frames(30)
	assert_almost_eq(float(dn.call(&"get_match_time")), tp, 0.0001, "pausa congela o relogio de dia e noite (D-102)")
	assert_almost_eq(float(dn.call(&"get_time_of_day")), tod, 0.0001, "pausa congela a hora")
	m.call(&"resume")
	await wait_physics_frames(6)
	assert_gt(float(dn.call(&"get_match_time")), tp, "volta a andar depois de continuar")


func test_chave_de_cenario_forca_o_horario() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var t: float = DN.mid_of(a[1], DN.PHASE_NIGHT)
	var m: Node = await _mode({DN.SCENARIO_KEY: t})
	var dn: Node = _dn(m)
	if dn == null:
		return
	assert_eq(StringName(str(dn.call(&"get_phase"))), DN.PHASE_NIGHT, "\"%s\": %.0f comeca a partida de noite" % [DN.SCENARIO_KEY, t])
	assert_almost_eq(float(dn.call(&"get_night_factor")), 1.0, 0.0001, "noite: night_factor 1")


func test_cena_segue_a_iluminacao_do_relogio() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var m: Node = await _mode()
	var dn: Node = _dn(m)
	if dn == null:
		return
	var sun: DirectionalLight3D = DN.sun(m)
	var env: Environment = DN.environment(m)
	var hl: OmniLight3D = DN.hero_light(m)
	if sun == null or env == null or hl == null:
		fail_test("contrato: Sol, WorldEnvironment e LuzHeroina no modo")
		return
	var p: Resource = a[1]
	for ph: StringName in DN.PHASES:
		var t: float = DN.mid_of(p, ph)
		await _at(dn, t)
		var li: Dictionary = dn.call(&"get_lighting")
		var shape: PackedStringArray = DN.lighting_shape_problems(li)
		if not shape.is_empty():
			fail_test("\n".join(shape))
			return
		var pure: Dictionary = DN.lighting(a[0], p, float(dn.call(&"get_match_time")))
		assert_lt(DN.rgb_dist(li["sun_color"], pure["sun_color"]), COLOR_EPS, "%s: get_lighting() = lighting_at(get_match_time())" % ph)
		assert_lt(DN.rgb_dist(sun.light_color, li["sun_color"]), COLOR_EPS, "%s: cor do Sol aplicada" % ph)
		assert_almost_eq(sun.light_energy, float(li["sun_energy"]), VAL_EPS, "%s: energia do Sol aplicada" % ph)
		assert_almost_eq(DN.elevation(sun), float(li["sun_elevation_deg"]), ELEV_EPS, "%s: angulo do Sol aplicado" % ph)
		var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
		if sky_mat == null:
			fail_test("contrato: ceu procedural (ProceduralSkyMaterial) com o ceu ligado")
		else:
			assert_lt(DN.rgb_dist(sky_mat.sky_top_color, li["sky_top_color"]), COLOR_EPS, "%s: topo do ceu aplicado" % ph)
			assert_lt(DN.rgb_dist(sky_mat.sky_horizon_color, li["sky_horizon_color"]), COLOR_EPS, "%s: horizonte aplicado" % ph)
		assert_lt(DN.rgb_dist(env.ambient_light_color, li["ambient_color"]), COLOR_EPS, "%s: cor ambiente aplicada" % ph)
		assert_almost_eq(env.ambient_light_energy, float(li["ambient_energy"]), VAL_EPS, "%s: energia ambiente aplicada" % ph)
		assert_lt(DN.rgb_dist(env.volumetric_fog_albedo, li["fog_color"]), COLOR_EPS, "%s: cor da nevoa aplicada" % ph)
		assert_almost_eq(env.volumetric_fog_density, float(li["fog_density"]), 0.0005, "%s: densidade da nevoa aplicada" % ph)
		assert_almost_eq(hl.light_energy, float(li["hero_light_energy"]), VAL_EPS, "%s: energia da luz quente aplicada" % ph)


# === extremos ===================================================================================

func test_dia_sol_quente_ceu_claro_nevoa_clara() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var start: Dictionary = DN.lighting(s, p, 0.0)
	var noon: Dictionary = DN.lighting(s, p, DN.mid_of(p, DN.PHASE_DAY))
	var shape: PackedStringArray = DN.lighting_shape_problems(noon)
	if not shape.is_empty():
		fail_test("\n".join(shape))
		return
	for pair: Array in [["manha", start], ["meio-dia", noon]]:
		var li: Dictionary = pair[1]
		var c: Color = li["sun_color"]
		assert_true(DN.is_warm(c), "%s: sol quente (r >= b + %.2f), veio %s" % [pair[0], DN.WARM_MARGIN, c.to_html(false)])
		assert_gte(float(li["sun_energy"]), DN.DAY_SUN_ENERGY_MIN, "%s: sol forte" % pair[0])
		for k: String in ["sky_top_color", "sky_horizon_color"]:
			assert_gte((li[k] as Color).get_luminance(), DN.DAY_SKY_LUMA_MIN, "%s: ceu claro (%s)" % [pair[0], k])
		assert_gte((li["fog_color"] as Color).get_luminance(), DN.DAY_FOG_LUMA_MIN, "%s: nevoa clara" % pair[0])
		assert_true(float(li["fog_density"]) > 0.0 and float(li["fog_density"]) <= DN.FOG_DENSITY_MAX, "%s: nevoa leve" % pair[0])
	var e0: float = float(start["sun_elevation_deg"])
	assert_true(e0 >= DN.START_ELEV_MIN and e0 <= DN.START_ELEV_MAX, "manha: sol baixo do D-076 em [%.0f, %.0f] (veio %.1f)" % [DN.START_ELEV_MIN, DN.START_ELEV_MAX, e0])
	var en: float = float(noon["sun_elevation_deg"])
	assert_true(en >= DN.NOON_ELEV_MIN and en <= DN.NOON_ELEV_MAX, "meio-dia: sol alto em [%.0f, %.0f] (veio %.1f)" % [DN.NOON_ELEV_MIN, DN.NOON_ELEV_MAX, en])
	var hn: float = float(noon["hero_light_energy"])
	var night: Dictionary = DN.lighting(s, p, DN.mid_of(p, DN.PHASE_NIGHT))
	assert_lte(hn, float(night.get("hero_light_energy", 0.0)) * DN.HERO_DAY_FRACTION_MAX + 0.0001, "de dia a luz quente fica apagada (<= %d%% da noite)" % int(DN.HERO_DAY_FRACTION_MAX * 100.0))


func test_entardecer_dourado() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var li: Dictionary = DN.lighting(a[0], a[1], DN.mid_of(a[1], DN.PHASE_DUSK))
	if li.is_empty() or not (li.get("sun_color") is Color):
		fail_test("contrato: lighting_at() com sun_color")
		return
	var c: Color = li["sun_color"]
	assert_true(c.h >= DN.GOLD_HUE_MIN and c.h <= DN.GOLD_HUE_MAX and c.s >= DN.GOLD_SAT_MIN,
		"entardecer dourado: sol com matiz em [%.2f, %.2f] e saturacao >= %.2f (veio %s h=%.2f s=%.2f)" % [DN.GOLD_HUE_MIN, DN.GOLD_HUE_MAX, DN.GOLD_SAT_MIN, c.to_html(false), c.h, c.s])
	var noon: Dictionary = DN.lighting(a[0], a[1], DN.mid_of(a[1], DN.PHASE_DAY))
	assert_lt(float(li["sun_elevation_deg"]), float(noon["sun_elevation_deg"]), "entardecer: sol mais baixo que ao meio-dia")


func test_noite_luar_ceu_escuro_nevoa_azulada_luz_quente() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var li: Dictionary = DN.lighting(s, p, DN.mid_of(p, DN.PHASE_NIGHT))
	var shape: PackedStringArray = DN.lighting_shape_problems(li)
	if not shape.is_empty():
		fail_test("\n".join(shape))
		return
	var noon: Dictionary = DN.lighting(s, p, DN.mid_of(p, DN.PHASE_DAY))
	var c: Color = li["sun_color"]
	assert_lte(DN.rgb_dist(c, DN.MOON), DN.MOON_TOL, "noite: luar frio #a9c2ff (veio %s)" % c.to_html(false))
	var e: float = float(li["sun_energy"])
	assert_true(e >= DN.MOON_ENERGY_MIN and e <= DN.MOON_ENERGY_MAX, "noite: luar fraco em [%.2f, %.2f] (veio %.2f)" % [DN.MOON_ENERGY_MIN, DN.MOON_ENERGY_MAX, e])
	assert_gt(float(li["sun_elevation_deg"]), 10.0, "o luar ilumina de cima (elevacao > 10 graus)")
	for k: String in ["sky_top_color", "sky_horizon_color"]:
		assert_lte((li[k] as Color).get_luminance(), DN.NIGHT_SKY_LUMA_MAX, "noite: ceu escuro (%s)" % k)
	var f: Color = li["fog_color"]
	assert_true(f.b >= f.r + DN.NIGHT_FOG_BLUE_MARGIN, "noite: nevoa azulada (veio %s)" % f.to_html(false))
	assert_true(float(li["fog_density"]) > 0.0 and float(li["fog_density"]) <= DN.FOG_DENSITY_MAX, "noite: nevoa leve")
	assert_lt(float(li["ambient_energy"]) * (li["ambient_color"] as Color).get_luminance(),
		float(noon["ambient_energy"]) * (noon["ambient_color"] as Color).get_luminance(), "noite: ambiente mais fraco que de dia")
	var h: float = float(li["hero_light_energy"])
	assert_true(h > 0.0 and h <= DN.HERO_NIGHT_ENERGY_MAX, "noite: luz quente da heroina acesa em (0, %.1f] (veio %.2f)" % [DN.HERO_NIGHT_ENERGY_MAX, h])


# === transicoes =================================================================================

func test_transicoes_suaves_no_ciclo_inteiro() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var cyc: float = float(p.get(&"cycle_seconds"))
	# Amplitude de cada valor no ciclo (para o limite de variacao por segundo).
	var samples: Array[Dictionary] = []
	var t: float = 0.0
	while t <= cyc + DN.STEP * 1.5:
		samples.append(DN.lighting(s, p, t))
		t += DN.STEP
	var shape: PackedStringArray = DN.lighting_shape_problems(samples[0])
	if not shape.is_empty():
		fail_test("\n".join(shape))
		return
	var span: Dictionary = {}
	for k: String in DN.FLOAT_KEYS:
		var lo: float = INF
		var hi: float = -INF
		for li: Dictionary in samples:
			lo = minf(lo, float(li[k]))
			hi = maxf(hi, float(li[k]))
		span[k] = hi - lo
	for k: String in DN.COLOR_KEYS:
		var far: float = 0.0
		for li: Dictionary in samples:
			far = maxf(far, DN.rgb_dist(li[k], samples[0][k]))
		span[k] = maxf(far, 0.05)
	var problems: PackedStringArray = []
	for i: int in range(1, samples.size()):
		var x: Dictionary = samples[i - 1]
		var y: Dictionary = samples[i]
		for k: String in DN.FLOAT_KEYS:
			var lim: float = float(span[k]) * DN.STEP / DN.MIN_SWING_S + DN.EPS
			if k == "sun_elevation_deg":
				lim = DN.MAX_ELEV_DEG_PER_S * DN.STEP + DN.EPS
			var d: float = absf(float(y[k]) - float(x[k]))
			if d > lim:
				problems.append("%s salta %.4f em um quadro em t = %.2f s (limite %.4f)" % [k, d, float(i) * DN.STEP, lim])
		for k: String in DN.COLOR_KEYS:
			var lim2: float = float(span[k]) * DN.STEP / DN.MIN_SWING_S + DN.EPS
			var d2: float = DN.rgb_dist(y[k], x[k])
			if d2 > lim2:
				problems.append("%s salta %.4f em um quadro em t = %.2f s (limite %.4f)" % [k, d2, float(i) * DN.STEP, lim2])
		if problems.size() >= 8:
			break
	assert_eq(problems.size(), 0, "transicoes graduais, sem estalos (inclui a volta do ciclo):\n" + "\n".join(problems))
	# A volta do ciclo (amanhecer -> manha) tambem e continua.
	var end: Dictionary = DN.lighting(s, p, cyc - 0.001)
	var beg: Dictionary = DN.lighting(s, p, cyc)
	assert_lt(DN.rgb_dist(end["sun_color"], beg["sun_color"]), 0.01, "volta do ciclo sem estalo na cor do sol")
	assert_almost_eq(float(end["sun_energy"]), float(beg["sun_energy"]), 0.01, "volta do ciclo sem estalo na energia")


func test_cena_sem_estalo_quadro_a_quadro_no_entardecer() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var p: Resource = a[1]
	var t0: float = DN.start_of(p, DN.PHASE_DUSK) - 0.5
	var m: Node = await _mode({DN.SCENARIO_KEY: t0})
	var dn: Node = _dn(m)
	var sun: DirectionalLight3D = DN.sun(m) if m != null else null
	if dn == null or sun == null:
		return
	var last_c: Color = sun.light_color
	var last_e: float = sun.light_energy
	var worst_c: float = 0.0
	var worst_e: float = 0.0
	for i: int in 90:
		await wait_physics_frames(1)
		worst_c = maxf(worst_c, DN.rgb_dist(sun.light_color, last_c))
		worst_e = maxf(worst_e, absf(sun.light_energy - last_e))
		last_c = sun.light_color
		last_e = sun.light_energy
	assert_lt(worst_c, 0.02, "cor do sol sem estalo de um quadro para o outro na entrada do entardecer")
	assert_lt(worst_e, 0.02, "energia do sol sem estalo de um quadro para o outro")
	assert_eq(StringName(str(dn.call(&"get_phase"))), DN.PHASE_DUSK, "passou para o entardecer andando o relogio")


# === so a iluminacao muda =======================================================================

func test_so_a_iluminacao_muda_com_o_horario() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var m: Node = await _mode()
	var dn: Node = _dn(m)
	if dn == null:
		return
	var p: Resource = a[1]
	var env: Environment = DN.environment(m)
	await _at(dn, DN.mid_of(p, DN.PHASE_DAY))
	var day: Dictionary = DN.invariant_snapshot(m)
	var sun_day: Color = DN.sun(m).light_color if DN.sun(m) != null else Color.BLACK
	var glow_day: Array = [env.glow_enabled, env.glow_intensity, env.glow_bloom, env.glow_hdr_threshold, env.adjustment_saturation, env.adjustment_contrast] if env != null else []
	var vis_day: bool = (m.get_node_or_null(^"Vagalumes") as Node3D).visible if m.get_node_or_null(^"Vagalumes") != null else false
	await _at(dn, DN.mid_of(p, DN.PHASE_NIGHT))
	var night: Dictionary = DN.invariant_snapshot(m)
	assert_gt(day.size(), 20, "retrato com as malhas do cenario")
	var diff: PackedStringArray = DN.snapshot_diff(day, night)
	assert_eq(diff.size(), 0, "mesmos materiais, cores, emissao, particulas e parametros globais de dia e de noite (D-125: so a luz muda):\n" + "\n".join(diff))
	assert_eq(night.size(), day.size(), "mesmas geometrias (e draws) de dia e de noite")
	if env != null:
		var glow_night: Array = [env.glow_enabled, env.glow_intensity, env.glow_bloom, env.glow_hdr_threshold, env.adjustment_saturation, env.adjustment_contrast]
		assert_eq(str(glow_night), str(glow_day), "glow e correcao de cor nao mudam com o horario")
	var vf: Node = m.get_node_or_null(^"Vagalumes")
	if vf != null:
		assert_eq((vf as Node3D).visible, vis_day, "vaga-lumes nao mudam com o horario")
	# So vale se o relogio de fato mudou a luz (senao o teste passaria vazio).
	var sun: DirectionalLight3D = DN.sun(m)
	assert_gt(DN.rgb_dist(sun.light_color, sun_day), 0.1, "a luz do Sol mudou do dia para a noite")


func test_luzes_e_sombras_no_mesmo_orcamento() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var m: Node = await _mode()
	var dn: Node = _dn(m)
	if dn == null:
		return
	var p: Resource = a[1]
	var env: Environment = DN.environment(m)
	var sun: DirectionalLight3D = DN.sun(m)
	var sky_id: int = env.sky.get_instance_id() if env.sky != null else 0
	var sky_mat_id: int = env.sky.sky_material.get_instance_id() if env.sky != null and env.sky.sky_material != null else 0
	var counts: Array = []
	for ph: StringName in [DN.PHASE_DAY, DN.PHASE_DUSK, DN.PHASE_NIGHT, DN.PHASE_DAWN]:
		await _at(dn, DN.mid_of(p, ph))
		var lights: Array[Node] = m.find_children("*", "Light3D", true, false)
		counts.append(lights.size())
		var dirs: int = 0
		for l: Node in lights:
			if l is DirectionalLight3D:
				dirs += 1
			if (l as Light3D).shadow_enabled and l != sun:
				fail_test("%s: so o Sol/luar faz sombra (D-002), %s tambem" % [ph, l.name])
		assert_eq(dirs, 1, "%s: uma so DirectionalLight3D (o Sol vira luar, sem segunda luz)" % ph)
		assert_eq(DN.environment(m), env, "%s: mesmo Environment (sem recriar)" % ph)
		var sid: int = env.sky.get_instance_id() if env.sky != null else 0
		var smid: int = env.sky.sky_material.get_instance_id() if env.sky != null and env.sky.sky_material != null else 0
		assert_eq(sid, sky_id, "%s: mesmo Sky (sem recriar)" % ph)
		assert_eq(smid, sky_mat_id, "%s: mesmo ProceduralSkyMaterial (sem recriar)" % ph)
		var hl: OmniLight3D = DN.hero_light(m)
		assert_not_null(hl, "%s: LuzHeroina existe a qualquer hora (so a energia muda)" % ph)
		if hl != null:
			assert_false(hl.shadow_enabled, "%s: luz quente sem sombra" % ph)
	assert_eq(counts.count(counts[0]), counts.size(), "mesmo numero de luzes em todas as fases: %s" % [counts])
	assert_true(DN.sun(m) == sun, "o mesmo no Sol a noite toda (luar)")


func test_sem_alocacao_ao_avancar_o_relogio() -> void:
	var m: Node = await _mode()
	var dn: Node = _dn(m)
	if dn == null:
		return
	var p: Resource = dn.call(&"get_params") as Resource
	var cyc: float = float(p.get(&"cycle_seconds")) if p != null else DN.CYCLE_S
	dn.call(&"set_match_time", 0.0)
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for i: int in ALLOC_CALLS:
		dn.call(&"set_match_time", float(i) * cyc / float(ALLOC_CALLS))
	var after: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	assert_eq(int(after - before), 0, "avancar o relogio (aplicar a luz) nao cria objetos (D-002: sem alocacao por quadro)")


# === leitura nos dois extremos ==================================================================

func _readability(m: Node) -> Dictionary:
	var out: Dictionary = {}
	var player: Node = m.call(&"get_player") as Node
	for path: String in ["Model/TeamRing", "TeamRing", "RangeMarker", "AttackMoveIndicator"]:
		var n: GeometryInstance3D = player.get_node_or_null(NodePath(path)) as GeometryInstance3D
		if n != null:
			out["heroina/" + path] = n.material_override
	for n: Node in player.find_children("TeamRing", "GeometryInstance3D", true, false):
		out["heroina/ring"] = (n as GeometryInstance3D).material_override
	var enemies: Array = m.call(&"get_enemies") as Array
	if not enemies.is_empty():
		for n: Node in (enemies[0] as Node).find_children("TeamRing", "GeometryInstance3D", true, false):
			out["inimigo/ring"] = (n as GeometryInstance3D).material_override
	return out


func test_leitura_igual_ao_meio_dia_e_a_meia_noite() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var m: Node = await _mode()
	var dn: Node = _dn(m)
	if dn == null:
		return
	var fog: Object = m.call(&"get_fog") as Object
	var want: Dictionary = {"heroina/ring": Palette.TIME_ALIADO, "heroina/RangeMarker": Palette.ALCANCE,
		"heroina/AttackMoveIndicator": Palette.DANO, "inimigo/ring": Palette.TIME_INIMIGO}
	var radius: Array = []
	var ranges: Array = []
	for ph: StringName in [DN.PHASE_DAY, DN.PHASE_NIGHT]:
		await _at(dn, DN.mid_of(p, ph))
		radius.append(float(fog.get(&"vision_radius")))
		var hl: OmniLight3D = DN.hero_light(m)
		ranges.append(hl.omni_range if hl != null else -1.0)
		var mats: Dictionary = _readability(m)
		for k: String in want:
			var mat: BaseMaterial3D = mats.get(k) as BaseMaterial3D
			if mat == null:
				fail_test("%s: %s sem material (leitura)" % [ph, k])
				continue
			assert_lt(DN.rgb_dist(mat.albedo_color, want[k]), 0.02, "%s: %s na cor de sempre %s" % [ph, k, (want[k] as Color).to_html(false)])
			assert_true(mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or (mat.emission_enabled and mat.emission_energy_multiplier > 0.0),
				"%s: %s nao depende da luz (unshaded ou emissivo): leitura igual a qualquer hora" % [ph, k])
	assert_almost_eq(radius[1], radius[0], 0.0001, "raio de visao igual de dia e de noite (D-125)")
	assert_almost_eq(ranges[1], ranges[0], 0.0001, "alcance da luz quente = raio de visao, igual de dia e de noite")
	# Indice de iluminacao: noite legivel, dia sem estourar.
	var day_i: float = DN.light_index(DN.lighting(s, p, DN.mid_of(p, DN.PHASE_DAY)))
	var night_i: float = DN.light_index(DN.lighting(s, p, DN.mid_of(p, DN.PHASE_NIGHT)))
	assert_gte(night_i, DN.NIGHT_LIGHT_MIN, "meia-noite: chao ainda iluminado (indice %.3f >= %.2f)" % [night_i, DN.NIGHT_LIGHT_MIN])
	assert_gte(night_i, day_i * DN.NIGHT_LIGHT_MIN_FRACTION, "meia-noite: >= %d%% da luz do meio-dia (%.3f vs %.3f)" % [int(DN.NIGHT_LIGHT_MIN_FRACTION * 100.0), night_i, day_i])
	assert_lte(day_i, DN.DAY_LIGHT_MAX, "meio-dia: luz sem estourar aneis e marcadores (indice %.3f <= %.1f)" % [day_i, DN.DAY_LIGHT_MAX])
