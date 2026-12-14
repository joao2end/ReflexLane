extends "res://tests/_support/terreno_reflexo.gd"
## D-085 (substitui as rampas/plato e a mudanca por turno da D-079): o piso do Reflexo corre
## como uma estrada num sentido fixo (velocidade por elo). Os elementos (buraco, molhado,
## pegajoso, barreira, rampa) nascem no horizonte, vem com a estrada ate a heroina e somem na
## borda de perto; o aviso e ve-los chegando (D-055). Nunca fecham todos os caminhos.
## Este arquivo: dados, chave "terrain", estrada (deslocamento, sentido, visual), agenda dos
## elementos, movimento/fim, log, determinismo, corredor livre, pool, alocacao, visual e a
## marcacao rasteiro/voador dos perigos. O comportamento na estrada (pisos, barreira, rampa e
## salto) esta em test_terreno_reflexo_piso.gd. Contrato: tests/CONTRATO_terreno_reflexo.md.

## Escrita estrutural proibida nas funcoes por frame (mesma regra de test_projeteis_sem_alocacao.gd).
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "advance", "_advance",
]
const FORBIDDEN: String = "\\.new\\(|\\.duplicate\\(|\\.instantiate\\(|(?<!pre)load\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.push_front\\(|\\.insert\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}"
const MAX_TERRAIN_NODES: int = 64
const EPS: float = 0.001
## D-088 (decisao do gerente): estrada = lane_count x lane_width (a menor: 3 x 3,5 = 10,5 m) e
## fora dela nao e andavel. Posicoes da heroina nos testes ficam em |c| <= NARROW_C.
const NARROW_C: float = 4.0
## Perigos rasteiros (o salto escapa) e voadores (acertam no ar). Decisao do testador, D-085.
const GROUNDED_TYPES: PackedStringArray = ["circle", "anel", "cone"]
const FLYING_TYPES: PackedStringArray = ["skillshot", "dash", "bolha", "leque", "orbe", "bumerangue"]


## Modo "auto" com turnos de `rs` s, jogador parado em `pos`, rodando `seconds`.
## `extra` sobrescreve a configuracao (D-088: ex. "road_speed" fixa a velocidade).
func _auto_run(elo: String, seed_value: int, pos: Vector2, seconds: float, rs: float = 30.0,
		autofree: bool = true, extra: Dictionary = {}) -> Node:
	if not data_ok(elo):
		return null
	## D-109: "waves": false = agenda continua da D-088 (a maquinaria de linhas testada aqui); as levas
	## estao em test_d109_levas.gd.
	var cfg: Dictionary = {"elo": elo, "terrain": "auto", "round_seconds": rs, "seed": seed_value, "waves": false,
		"player_pos": [pos.x, 0, pos.y]}
	cfg.merge(extra, true)
	var m: Node = await mode(cfg, autofree)
	if m == null:
		return null
	await wait_physics_frames(frames_of(seconds))
	return m


func _spawns() -> Array[Dictionary]:
	return events("terrain_spawn")


func _interval(elo: String, r: int) -> float:
	return maxf(e_num(elo, "spawn_interval") * pow(g("turn_interval_factor"), float(r - 1)), g("min_spawn_interval"))


# =============================================================================
# Dados por elo (D-010: elo alto nunca mais facil; D-055: ver chegar >= reacao)
# =============================================================================

func test_dados_existem_para_todo_elo() -> void:
	if table() == null:
		return
	for elo: String in Rules.ELOS:
		var e: Resource = entry(elo)
		if e == null:
			continue
		for f: String in ELO_FIELDS:
			assert_true(f in e, "%s: campo %s" % [elo, f])
		if not ("types" in e and "road_speed" in e and "spawn_interval" in e):
			continue
		assert_between(float(e.get("road_speed")), 2.0, 12.0, "%s: road_speed 2..12 m/s" % elo)
		assert_between(float(e.get("spawn_interval")), 0.4, 6.0, "%s: spawn_interval 0,4..6 s" % elo)
		var types: PackedStringArray = PackedStringArray(e.get("types"))
		assert_true(types.has("rampa"), "%s: toda estrada tem rampas (forma de desviar, D-085)" % elo)
		var seen: Dictionary = {}
		for t: String in types:
			assert_true(TYPES.has(t), "%s: tipo desconhecido %s" % [elo, t])
			assert_false(seen.has(t), "%s: tipo repetido %s" % [elo, t])
			seen[t] = true


func test_dados_elo_alto_nunca_mais_facil() -> void:
	if table() == null:
		return
	var prev: String = ""
	for elo: String in Rules.ELOS:
		if not data_ok(elo):
			return
		if prev != "":
			assert_gte(road_speed_of(elo), road_speed_of(prev) - EPS, "%s: estrada nao mais lenta que %s" % [elo, prev])
			assert_lte(e_num(elo, "spawn_interval"), e_num(prev, "spawn_interval") + EPS,
				"%s: elementos nao mais espacados que %s" % [elo, prev])
			for t: String in e_types(prev):
				assert_true(e_types(elo).has(t), "%s mantem o tipo %s de %s" % [elo, t, prev])
		prev = elo
	assert_gt(road_speed_of("desafiante"), road_speed_of("ferro"), "desafiante corre mais que ferro")
	assert_lt(e_num("desafiante", "spawn_interval"), e_num("ferro", "spawn_interval"), "desafiante tem mais elementos")
	for t: String in TYPES:
		assert_true(e_types("desafiante").has(t), "desafiante sorteia %s" % t)


func test_ver_chegar_cabe_na_reacao_do_elo() -> void:
	## D-055/D-085: com a heroina na borda de longe da arena, um bloqueio que nasce no horizonte
	## leva `lead` s ate encostar nela; reagindo no tempo do elo, ela sai de lado a tempo.
	if table() == null:
		return
	for elo: String in Rules.ELOS:
		if not data_ok(elo):
			return
		var lead: float = (g("spawn_distance") - max_half_depth() - ARENA_HALF) / road_speed_of(elo)
		var budget: float = speed(elo) * (lead - reaction(elo)) * Perigos.SAFETY
		var need: float = max_half_blocker() + body()
		assert_gte(budget, need, "%s: anda %.2f m depois de reagir, precisa %.2f m (chega em %.2f s, reacao %.2f s)" % [
			elo, budget, need, lead, reaction(elo)])


func test_salto_passa_por_cima_de_um_bloqueio() -> void:
	## Rampa serve para desviar: no ar, a estrada passa um buraco ou uma barreira inteira por baixo.
	if table() == null:
		return
	for elo: String in Rules.ELOS:
		if not data_ok(elo):
			return
		## D-097: tempo no ar da fisica, parada, estrada na velocidade inicial (pior caso)
		var under: float = road_speed_of(elo) * air_s(road_speed_of(elo))
		var need: float = maxf(g("hole_size"), g("barrier_depth")) + 2.0 * body() + 0.5
		assert_gte(under, need, "%s: no ar passam %.2f m de estrada, precisa %.2f m" % [elo, under, need])


func test_dados_globais_estrada_e_elementos() -> void:
	if not data_ok("bronze"):
		return
	var half_depth: float = max_half_depth()
	assert_gte(g("spawn_distance"), ARENA_HALF + half_depth, "nasce inteiro fora da arena (horizonte)")
	assert_lte(g("spawn_distance"), 40.0, "horizonte a no maximo 40 m do centro")
	assert_gte(g("despawn_distance"), ARENA_HALF + half_depth + body(), "some so depois de passar a arena inteira")
	assert_lte(g("despawn_distance"), 40.0, "some a no maximo 40 m do centro")
	assert_between(g("first_spawn_seconds"), 0.0, 5.0, "primeiro elemento em ate 5 s")
	assert_between(g("turn_interval_factor"), 0.8, 1.0, "a cada turno o intervalo fica igual ou menor (0,8..1)")
	assert_between(g("min_spawn_interval"), 0.3, e_num("desafiante", "spawn_interval") + EPS, "intervalo minimo")
	assert_between(g("escape_gap_min"), 3.0 * body(), 6.0, "corredor livre minimo")
	assert_lte(2.0 * max_half_blocker() + 2.0 * body() + g("escape_gap_min"), 2.0 * ARENA_HALF - 2.0 * body(),
		"um bloqueio sempre deixa um corredor na largura da estrada")
	assert_between(g("hole_size"), 2.0, 6.0, "hole_size")
	assert_between(g("wet_size"), 2.0, 8.0, "wet_size")
	assert_between(g("sticky_size"), 2.0, 8.0, "sticky_size")
	assert_between(g("barrier_width"), 2.0, 8.0, "barrier_width (atravessada)")
	assert_between(g("barrier_depth"), 0.4, 2.0, "barrier_depth (ao longo)")
	assert_gte(g("barrier_height"), 0.8, "barreira visivelmente solida (>= 0,8 m)")
	assert_lt(g("barrier_height"), g("jump_apex"), "o salto passa por cima da barreira")
	assert_between(g("road_tile_length"), 1.0, 10.0, "road_tile_length")
	var wi: float = g("wet_inertia")
	assert_between(wi, 0.0001, 0.9999, "0 < wet_inertia < 1")
	var tau: float = -1.0 / log(wi)
	assert_between(tau, 0.25, 1.0, "molhado: tau = -1/ln(wet_inertia) entre 0,25 e 1 s (tau %.3f)" % tau)
	assert_between(g("sticky_factor"), 0.3, 0.85, "pegajoso: fator entre 0,3 e 0,85")


func test_dados_rampa_grande_e_ingreme_e_salto() -> void:
	## Pedido do usuario (D-085): rampa visivelmente maior e mais inclinada que a da D-079.
	if not data_ok("bronze"):
		return
	var h: float = g("ramp_height")
	var run: float = g("ramp_length")
	assert_between(h, 1.2, 3.0, "rampa: topo entre 1,2 e 3 m (%.2f)" % h)
	assert_between(run, 2.0, 4.0, "rampa: comprimento 2..4 m (%.2f)" % run)
	assert_gte(h / run, 0.47 - EPS, "rampa: inclinacao >= 25 graus (altura/comprimento %.2f)" % (h / run))
	assert_gte(rad_to_deg(atan(h / run)), 25.0 - 0.1, "rampa: angulo >= 25 graus")
	assert_between(g("ramp_width"), 3.0, 8.0, "rampa: largura 3..8 m (%.2f)" % g("ramp_width"))
	## D-097: gravidade fixa (substitui jump_seconds); tempo no ar sai da fisica.
	assert_between(g("jump_gravity"), 2.0, 20.0, "salto: gravidade fixa 2..20 m/s^2")
	assert_gte(g("jump_apex"), h, "salto: o pico fica no minimo na altura da rampa")
	assert_lte(g("jump_apex"), 4.0, "salto: pico <= 4 m")
	assert_between(g("air_control"), 0.2, 0.8, "salto: controle no ar 0,2..0,8")


func test_materiais_legiveis_e_distintos() -> void:
	if not data_ok("bronze"):
		return
	var road: ShaderMaterial = g_res("road_material") as ShaderMaterial
	assert_not_null(road, "road_material e um ShaderMaterial (o piso corre pelo shader)")
	if road != null:
		assert_not_null(road.shader, "road_material tem shader")
		if road.shader != null:
			var names: Array[String] = []
			for u: Dictionary in road.shader.get_shader_uniform_list():
				names.append(str(u.get("name", "")))
			assert_true(names.has(ROAD_UNIFORM), "shader da estrada tem o uniform %s (%s)" % [ROAD_UNIFORM, names])
	var mats: Dictionary = {}
	for f: String in ["wet_material", "sticky_material", "hole_material", "hole_rim_material", "barrier_material", "ramp_material"]:
		var r: Resource = g_res(f)
		assert_true(r is BaseMaterial3D, "%s e um BaseMaterial3D (%s)" % [f, r])
		if r is BaseMaterial3D:
			mats[f] = r
	if mats.size() < 6:
		return
	var wet: BaseMaterial3D = mats["wet_material"]
	var wh: float = wet.albedo_color.h * 360.0
	assert_between(wh, 180.0, 250.0, "molhado azul (matiz %.0f)" % wh)
	assert_gte(wet.albedo_color.s, 0.3, "molhado saturado")
	assert_lte(wet.roughness, 0.2, "molhado brilhante (roughness %.2f)" % wet.roughness)
	var sticky: BaseMaterial3D = mats["sticky_material"]
	var sh: float = sticky.albedo_color.h * 360.0
	assert_true((sh >= 75.0 and sh <= 165.0) or (sh >= 260.0 and sh <= 320.0), "pegajoso verde ou roxo (matiz %.0f)" % sh)
	assert_gte(sticky.albedo_color.s, 0.3, "pegajoso saturado")
	assert_gte(sticky.roughness, 0.5, "pegajoso fosco (roughness %.2f)" % sticky.roughness)
	var hole: BaseMaterial3D = mats["hole_material"]
	assert_lte(luminance(hole.albedo_color), 0.08, "buraco escuro (luminancia %.3f)" % luminance(hole.albedo_color))
	var rim: BaseMaterial3D = mats["hole_rim_material"]
	assert_true(rim.emission_enabled, "borda do buraco emissiva")
	assert_gte(rim.emission_energy_multiplier, 1.0, "borda do buraco brilha")
	assert_gte(hue_from_red_deg(rim.emission), 90.0, "brilho da borda longe do vermelho inimigo")
	var bar: BaseMaterial3D = mats["barrier_material"]
	assert_true(bar.emission_enabled, "barreira com detalhe emissivo (legivel de longe)")
	assert_gte(bar.emission_energy_multiplier, 1.0, "barreira brilha")
	assert_gte(hue_from_red_deg(bar.emission), 30.0, "brilho da barreira nao e o vermelho inimigo (matiz %.0f)" % (bar.emission.h * 360.0))
	assert_eq(bar.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "barreira opaca (solida)")
	var keys: Array[String] = ["wet_material", "sticky_material", "hole_material", "barrier_material", "ramp_material"]
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			var a: Color = (mats[keys[i]] as BaseMaterial3D).albedo_color
			var b: Color = (mats[keys[j]] as BaseMaterial3D).albedo_color
			assert_gte(rgb_dist(a, b), 0.2, "%s e %s distintos" % [keys[i], keys[j]])


# =============================================================================
# Perigos rasteiros x voadores (D-085: no ar a heroina escapa dos rasteiros)
# =============================================================================

func test_cada_perigo_declara_se_e_rasteiro() -> void:
	var s: GDScript = need_script(SKILL_SCRIPT)
	if s == null:
		return
	var consts: Dictionary = s.get_script_constant_map()
	assert_true(consts.has("GROUNDED"), "contrato: ReflexoSkill.GROUNDED (Dictionary tipo -> bool)")
	if not consts.has("GROUNDED"):
		return
	var grounded: Dictionary = consts["GROUNDED"] as Dictionary
	var types: PackedStringArray = Perigos.registered_types()
	for t: String in types:
		assert_true(grounded.has(t), "GROUNDED declara o tipo %s (todo tipo novo precisa declarar)" % t)
	for t: Variant in grounded.keys():
		assert_true(types.has(str(t)), "GROUNDED so tem tipos registrados (%s)" % t)
	for t: String in GROUNDED_TYPES:
		assert_eq(grounded.get(t, null), true, "%s e rasteiro (area no chao)" % t)
	for t: String in FLYING_TYPES:
		assert_eq(grounded.get(t, null), false, "%s voa (acerta no ar)" % t)


# =============================================================================
# Chave "terrain": padrao "off" (testes antigos); menu e "Jogar de novo" ligam "auto"
# =============================================================================

func test_padrao_off_nao_muda_nada() -> void:
	for cfg: Dictionary in [{}, {"terrain": "off"}]:
		Log.clear_buffer()
		var full: Dictionary = {"spawn": "manual", "augments": "off", "round_seconds": 1.0, "max_hits": 100000}
		full.merge(cfg, true)
		var m: Node = await mode(full, false, true)
		if m == null:
			return
		assert_eq(str(m.call(&"get_terrain_setting")), "off", "padrao do scenario_setup = off (%s)" % [cfg])
		assert_eq(add(m, "buraco", Vector3(5, 0, 5)), -1, "off: add_terrain devolve -1")
		await wait_round(m, 4, 6.0)
		assert_eq(_spawns().size(), 0, "off: nenhum elemento")
		assert_eq(patches(m).size(), 0, "off: nenhum elemento vivo")
		assert_almost_eq(road_offset(m), 0.0, EPS, "off: a estrada nao corre")
		assert_almost_eq(road_speed(m), 0.0, EPS, "off: velocidade da estrada 0")
		assert_null(m.find_child(ROAD_NODE, true, false), "off: sem o no %s" % ROAD_NODE)
		for x: float in [-10.0, 0.0, 5.0, 10.0]:
			assert_eq(floor_at(m, x, x), "normal", "off: piso normal")
			assert_almost_eq(ground(m, x, x), 0.0, EPS, "off: chao em 0")
			assert_true(walkable(m, x, x), "off: andavel")
		drop(m)


func test_add_terrain_recusa_tipo_desconhecido() -> void:
	var m: Node = await mode({"road_speed": 0.0})
	if m == null:
		return
	assert_eq(str(m.call(&"get_terrain_setting")), "manual")
	assert_eq(add(m, "lava", Vector3(5, 0, 5)), -1, "tipo desconhecido = -1")
	for t: String in TYPES:
		assert_gte(add(m, t, at(m, -10.0 + 5.0 * TYPES.find(t), 10.0)), 0, "add_terrain(%s) aceito" % t)
	assert_eq(patches(m).size(), TYPES.size(), "um elemento vivo por chamada")
	assert_eq(_spawns().size(), TYPES.size(), "manual: log terrain_spawn de cada add_terrain")
	await wait_physics_frames(frames_of(3.0))
	assert_eq(patches(m).size(), TYPES.size(), "manual: nenhum elemento automatico")


func test_menu_e_jogar_de_novo_ligam_auto() -> void:
	var menu: Node = Flow.build_menu()
	if menu == null:
		fail_test("Flow.build_menu() nulo")
		return
	menu.set("auto_navigate", false)
	add_child(menu)
	await wait_physics_frames(2)
	menu.call(&"select_mode", "reflexo")
	var n: Node = menu.call(&"start") as Node
	remove_child(menu)
	menu.free()
	if n == null:
		fail_test("menu.start() nao construiu o Reflexo")
		return
	n.set("auto_navigate", false)
	add_child_autofree(n)
	await wait_physics_frames(2)
	if not need_method(n, "get_terrain_setting"):
		return
	assert_eq(str(n.call(&"get_terrain_setting")), "auto", "D-085: o jogo pelo menu tem a estrada")
	var packed: PackedScene = Flow.result_scene()
	var res: Node = packed.instantiate()
	res.call(&"setup", {"mode": "reflexo", "elo_played": "ouro", "state": "time_up"})
	res.set("auto_navigate", false)
	var got: Array[Node] = []
	res.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	add_child_autofree(res)
	await wait_physics_frames(1)
	res.call(&"play_again")
	assert_eq(got.size(), 1, "play_again pediu uma cena")
	if got.size() == 1 and got[0] != null:
		add_child_autofree(got[0])
		await wait_physics_frames(2)
		assert_eq(str(got[0].call(&"get_terrain_setting")), "auto", "D-085: Jogar de novo mantem a estrada")
	var plain: Node = Flow.build_mode("reflexo", "ouro")
	plain.set("auto_navigate", false)
	add_child_autofree(plain)
	await wait_physics_frames(2)
	assert_eq(str(plain.call(&"get_terrain_setting")), "off", "Flow.build_mode sem extra = off")


# =============================================================================
# Estrada: deslocamento, velocidade por elo, sentido fixo e visual do piso correndo
# =============================================================================

func test_estrada_corre_na_velocidade_do_elo() -> void:
	for elo: String in ["ferro", "desafiante"]:
		var m: Node = await mode({"elo": elo}, false)
		if m == null:
			return
		var v: float = road_speed_of(elo)
		assert_almost_eq(road_speed(m), v, EPS, "%s: get_road_speed() = road_speed do elo" % elo)
		var bad: int = 0
		var prev: float = road_offset(m)
		for i: int in 30:
			await tick_frames(1)
			var now: float = road_offset(m)
			if absf(now - prev - v * dt()) > 0.0005:
				bad += 1
			prev = now
		assert_eq(bad, 0, "%s: get_road_offset() sobe road_speed x dt a cada quadro" % elo)
		drop(m)
	var stopped: Node = await mode({"elo": "ouro", "road_speed": 0.0})
	if stopped == null:
		return
	var o0: float = road_offset(stopped)
	await tick_frames(20)
	assert_almost_eq(road_offset(stopped), o0, EPS, "chave road_speed 0 para a estrada (testes de piso)")


func test_estrada_sentido_fixo_vindo_do_horizonte() -> void:
	var m: Node = await mode({"elo": "ouro"})
	if m == null:
		return
	var d: Vector3 = m.call(&"get_road_direction") as Vector3
	assert_almost_eq(d.y, 0.0, EPS, "sentido no chao")
	assert_almost_eq(Vector2(d.x, d.z).length(), 1.0, EPS, "sentido unitario")
	assert_true(absf(d.x) < EPS or absf(d.z) < EPS, "sentido alinhado a um eixo da arena (%s)" % d)
	var cam: Camera3D = m.find_child("Camera", true, false) as Camera3D
	assert_not_null(cam, "camera do modo")
	if cam != null:
		var fwd: Vector3 = -cam.global_transform.basis.z
		var f2: Vector2 = Vector2(fwd.x, fwd.z).normalized()
		assert_lt(Vector2(d.x, d.z).dot(f2), -0.1, "a estrada vem do fundo da tela em direcao a camera")
	await tick_frames(90)
	var d2: Vector3 = m.call(&"get_road_direction") as Vector3
	assert_lt(d2.distance_to(d), EPS, "sempre o mesmo sentido")


func test_estrada_visual_corre_pelo_shader() -> void:
	var m: Node = await mode({"elo": "ouro"})
	if m == null:
		return
	var road: MeshInstance3D = m.find_child(ROAD_NODE, true, false) as MeshInstance3D
	assert_not_null(road, "contrato: MeshInstance3D %s" % ROAD_NODE)
	if road == null:
		return
	var root: Node = m.find_child(NODE_NAME, true, false)
	assert_true(root != null and root.is_ancestor_of(road), "%s dentro de %s" % [ROAD_NODE, NODE_NAME])
	assert_true(road.is_visible_in_tree(), "estrada visivel")
	var b: AABB = world_aabb(road)
	assert_gte(b.size.x, 2.0 * ARENA_HALF - EPS, "estrada cobre a largura da arena")
	assert_gte(b.size.z, 2.0 * ARENA_HALF - EPS, "estrada cobre o comprimento da arena")
	assert_lt(Vector2(b.get_center().x, b.get_center().z).length(), 0.5, "estrada centrada na arena")
	var mat: ShaderMaterial = road.material_override as ShaderMaterial
	if mat == null and road.mesh != null and road.mesh.get_surface_count() > 0:
		mat = road.get_surface_override_material(0) as ShaderMaterial
		if mat == null:
			mat = road.mesh.surface_get_material(0) as ShaderMaterial
	assert_not_null(mat, "estrada usa um ShaderMaterial")
	if mat == null:
		return
	var data: ShaderMaterial = g_res("road_material") as ShaderMaterial
	if data != null:
		assert_eq(mat.shader, data.shader, "shader da estrada = o de road_material")
	var tile: float = g("road_tile_length")
	var vals: Array[float] = []
	for i: int in 3:
		await tick_frames(5)
		var want: float = fposmod(road_offset(m), tile)
		var got: float = float(mat.get_shader_parameter(ROAD_UNIFORM))
		assert_almost_eq(got, want, 0.01, "%s = fposmod(get_road_offset(), road_tile_length)" % ROAD_UNIFORM)
		vals.append(got)
	assert_ne(vals[0], vals[2], "o piso se move na tela")


# =============================================================================
# Elementos: nascem no horizonte, vem com a estrada, somem na borda de perto
# =============================================================================

func test_elemento_anda_com_a_estrada_e_some_na_borda() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var v: float = road_speed_of(elo)
	var id: int = add(m, "molhado", at(m, -10.0, 8.0))
	await tick_frames(1)
	var prev: Vector2 = rect_of(patch(m, id)).get_center()
	var bad: int = 0
	for i: int in 30:
		await tick_frames(1)
		var c: Vector2 = rect_of(patch(m, id)).get_center()
		var step: Vector2 = c - prev
		if absf(step.dot(dir2(m)) - v * dt()) > 0.001 or absf(step.dot(cross2(m))) > 0.001:
			bad += 1
		prev = c
	assert_eq(bad, 0, "anda road_speed x dt por quadro, so no sentido da estrada")
	var dist: float = g("despawn_distance") - span(rect_of(patch(m, id)), dir2(m)).x
	await wait_until(func() -> bool: return patch(m, id).is_empty(), dist / v + 1.0)
	assert_true(patch(m, id).is_empty(), "sumiu depois de passar a borda de perto")
	assert_false(event_for("terrain_end", id).is_empty(), "log reflexo/terrain_end")


func test_auto_nasce_no_horizonte_na_agenda_do_elo() -> void:
	## D-088 (mudou): a largura atravessada agora e de faixas inteiras e a agenda vem dos padroes
	## no ritmo (test_terreno_reflexo_fluxo.gd). Aqui ficam: primeiro elemento perto de
	## first_spawn_seconds, tipos do elo, profundidade dos dados, dentro da estrada, nascendo no
	## horizonte (rampa: presa ao bloqueio dela, inteira fora da arena).
	var elo: String = "desafiante"
	if not data_ok(elo):
		return
	var rs: float = 4.0
	var m: Node = await _auto_run(elo, 3, Vector2.ZERO, rs * 3.0 + 1.0, rs)
	if m == null:
		return
	var sp: Array[Dictionary] = _spawns()
	assert_gt(sp.size(), 3, "nasceram elementos")
	var started: Array[Dictionary] = events("started")
	if started.size() > 0 and sp.size() > 0:
		var first: int = int(sp[0].get("frame", -1)) - int(started[0].get("frame", -1))
		assert_gte(first, frames_of(g("first_spawn_seconds")) - 1, "primeiro nao antes de first_spawn_seconds")
		assert_lte(first, frames_of(g("first_spawn_seconds") + _interval(elo, 1) + 0.5) + 1,
			"primeiro ate first_spawn_seconds + um intervalo (+ espera da batida)")
	var d: Vector2 = dir2(m)
	var c: Vector2 = cross2(m)
	var top: float = e_num(elo, "road_speed_max") if "road_speed_max" in entry(elo) else road_speed_of(elo)
	var tol_s: float = top * dt() + 0.05
	for k: int in sp.size():
		var e: Dictionary = data_of(sp[k])
		for key: String in ["id", "type", "rect", "round"]:
			assert_true(e.has(key), "terrain_spawn tem %s" % key)
		var t: String = str(e.get("type", ""))
		assert_true(e_types(elo).has(t), "tipo %s permitido no elo" % t)
		if not TYPES.has(t):
			continue
		var r: Rect2 = arr_rect(e.get("rect"))
		var sa: Vector2 = span(r, d)
		var sc: Vector2 = span(r, c)
		assert_almost_eq(sa.y - sa.x, dims(t).y, 0.01, "%s: profundidade dos dados" % t)
		assert_true(sc.x >= -ARENA_HALF - EPS and sc.y <= ARENA_HALF + EPS, "%s: dentro da largura da estrada" % t)
		assert_lte(sa.y, -ARENA_HALF + 0.01, "%s: nasce inteiro fora da arena" % t)
		if t != "rampa":
			assert_almost_eq((sa.x + sa.y) * 0.5, -g("spawn_distance"), tol_s, "%s: nasce no horizonte" % t)


func test_auto_some_depois_de_atravessar_a_estrada() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var v: float = road_speed_of(elo)
	var travel: float = (g("spawn_distance") + g("despawn_distance") + max_half_depth()) / v
	## D-088: velocidade fixa (sem curva nem desaceleracao por acerto) para o tempo de viagem ser
	## exato; heroina dentro da estrada mais estreita possivel (|c| <= 4, ver NARROW_C).
	var m: Node = await _auto_run(elo, 7, Vector2(-NARROW_C, -15), travel + 3.0, 30.0, true, {"road_speed": v})
	if m == null:
		return
	var ended: int = 0
	for e: Dictionary in _spawns():
		var d: Dictionary = data_of(e)
		var fim: Dictionary = event_for("terrain_end", int(d.get("id", -1)))
		if fim.is_empty():
			continue
		ended += 1
		var depth: float = dims(str(d.get("type", "molhado"))).y
		var want: int = frames_of((g("spawn_distance") + g("despawn_distance") + depth * 0.5) / v)
		assert_almost_eq(int(fim.get("frame", -1)) - int(e.get("frame", -1)), want, 2,
			"%s: some quando a borda de tras passa despawn_distance" % d.get("type"))
	assert_gt(ended, 0, "elementos chegaram ao fim da estrada")


## D-088: o saco embaralhado (test_auto_saco_tem_cada_tipo_uma_vez_por_bloco) saiu; os elementos
## vem dos padroes da biblioteca (test_terreno_reflexo_fluxo.gd: test_auto_segue_os_padroes_da_biblioteca
## e test_auto_introduz_um_tipo_novo_por_vez).


func test_auto_deterministico_com_seed() -> void:
	var elo: String = "desafiante"
	var runs: Array = []
	for i: int in 2:
		Log.clear_buffer()
		var m: Node = await _auto_run(elo, 11, Vector2(2, 2), 6.0, 3.0, false)
		if m == null:
			return
		var seq: Array[String] = []
		var f0: int = int(events("started")[0].get("frame", 0)) if events("started").size() > 0 else 0
		for e: Dictionary in _spawns():
			var d: Dictionary = data_of(e)
			seq.append("%s %s %d" % [d.get("type"), arr_rect(d.get("rect")), int(e.get("frame", 0)) - f0])
		runs.append(seq)
		drop(m)
	assert_gt((runs[0] as Array).size(), 0, "houve elementos")
	assert_eq(runs[0], runs[1], "mesma seed, jogador parado: mesmos tipos, retangulos e quadros")


func test_auto_nunca_fecha_todos_os_caminhos() -> void:
	## D-088 (mudou): os padroes trocam a faixa livre de uma linha para outra, entao a uniao de
	## TODOS os bloqueios vivos nao precisa deixar corredor. Agora, em todo quadro, para cada
	## bloqueio vivo, a "parede" dele (bloqueios vivos cuja faixa ao longo encosta na dele,
	## crescida de um corpo) deixa um corredor livre >= escape_gap_min na largura da estrada, OU
	## uma rampa viva na frente de um bloqueio dessa parede (folga 0..ramp_follow_max, faixas
	## dentro das dele) leva por cima. Elementos vivos nunca se sobrepoem.
	var elo: String = "desafiante"
	if not data_ok(elo):
		return
	var gap_min: float = g("escape_gap_min")
	var follow: float = g("ramp_follow_max") if "ramp_follow_max" in table() else 0.0
	for seed_value: int in [1, 2, 3]:
		var m: Node = await mode({"elo": elo, "terrain": "auto", "round_seconds": 3.0, "seed": seed_value, "waves": false}, false)
		if m == null:
			return
		var d: Vector2 = dir2(m)
		var c: Vector2 = cross2(m)
		## D-088: o corredor e medido dentro da estrada (lane_count x lane_width); sem a API das
		## faixas (codigo da D-085), a estrada e a arena inteira.
		var half: float = ARENA_HALF
		if m.has_method("get_lane_count") and m.has_method("get_lane_width"):
			half = float(m.call(&"get_lane_count")) * float(m.call(&"get_lane_width")) * 0.5
		var worst: float = INF
		var closed: int = 0
		var overlaps: int = 0
		var seen: int = 0
		for i: int in frames_of(14.0):
			await tick_frames(1)
			var rects: Array[Rect2] = []
			var blockers: Array[Rect2] = []
			var ramps: Array[Rect2] = []
			for v: Variant in patches(m):
				var pd: Dictionary = v as Dictionary
				var r: Rect2 = rect_of(pd)
				for o: Rect2 in rects:
					if r.intersects(o, false):
						overlaps += 1
				rects.append(r)
				var t: String = str(pd.get("type", ""))
				if t in BLOCKERS:
					blockers.append(r)
				elif t == "rampa":
					ramps.append(r)
			seen = maxi(seen, rects.size())
			for b: Rect2 in blockers:
				var ba: Vector2 = span(b, d)
				var wall: Array[Rect2] = []
				var spans: Array[Vector2] = []
				for o: Rect2 in blockers:
					var oa: Vector2 = span(o, d)
					if oa.x < ba.y + 2.0 * body() and oa.y > ba.x - 2.0 * body():
						wall.append(o)
						spans.append(span(o, c))
				var gap: float = widest_gap(spans, body(), -half + body(), half - body())
				if gap >= gap_min - 0.01:
					continue
				var jump: bool = false
				for w: Rect2 in wall:
					for rp: Rect2 in ramps:
						var fol: float = span(rp, d).x - span(w, d).y
						var rc: Vector2 = span(rp, c)
						var wc: Vector2 = span(w, c)
						if fol >= -0.01 and fol <= follow + 0.01 and rc.x >= wc.x - 0.01 and rc.y <= wc.y + 0.01:
							jump = true
				if not jump:
					closed += 1
					worst = minf(worst, gap)
		assert_gt(seen, 3, "seed %d: varios elementos vivos ao mesmo tempo" % seed_value)
		assert_eq(closed, 0, "seed %d: toda parede de bloqueios deixa corredor >= %.2f m ou rampa (pior %.2f)" % [seed_value, gap_min, worst])
		assert_eq(overlaps, 0, "seed %d: elementos vivos nao se sobrepoem" % seed_value)
		drop(m)


# =============================================================================
# D-002: pool, sem alocacao por frame
# =============================================================================

func test_pool_nao_cresce_entre_turnos() -> void:
	var elo: String = "desafiante"
	var m: Node = await _auto_run(elo, 4, Vector2.ZERO, 0.1, 3.0)
	if m == null:
		return
	if not await wait_round(m, 3, 10.0):
		fail_test("turno 3 nao chegou")
		return
	var root: Node = m.find_child(NODE_NAME, true, false)
	assert_not_null(root, "contrato: no %s no modo" % NODE_NAME)
	if root == null:
		return
	var n3: int = count_nodes(root)
	var all3: int = count_nodes(m)
	if not await wait_round(m, 9, 25.0):
		fail_test("turno 9 nao chegou")
		return
	assert_eq(count_nodes(root), n3, "nos do %s iguais no turno 3 e no 9 (pool)" % NODE_NAME)
	assert_lte(count_nodes(root), MAX_TERRAIN_NODES, "no maximo %d nos de terreno" % MAX_TERRAIN_NODES)
	assert_eq(count_nodes(m), all3, "nos do modo nao crescem com os turnos")


func test_sem_alocacao_nas_funcoes_por_frame() -> void:
	var s: GDScript = need_script(TERRAIN_SCRIPT)
	if s == null:
		return
	var consts: Dictionary = s.get_script_constant_map()
	assert_true(consts.has("TYPES"), "contrato: %s tem TYPES" % TERRAIN_SCRIPT)
	if consts.has("TYPES"):
		assert_eq(PackedStringArray(consts["TYPES"]), TYPES, "TYPES = buraco, molhado, pegajoso, barreira, rampa")
	var re: RegEx = RegEx.create_from_string(FORBIDDEN)
	var funcs: Dictionary = _functions(s.source_code)
	for fname: String in funcs:
		if not _per_frame(fname):
			continue
		var mm: RegExMatch = re.search(str(funcs[fname]))
		assert_null(mm, "%s: %s() aloca por frame (%s)" % [TERRAIN_SCRIPT, fname, mm.get_string() if mm != null else ""])


func test_sem_alocacao_com_a_estrada_correndo() -> void:
	## Estrada "auto" (nascem e somem elementos no meio da janela) e a heroina andando.
	var elo: String = "desafiante"
	var m: Node = await _auto_run(elo, 6, Vector2(-NARROW_C, 0), g("first_spawn_seconds") + 4.0)
	if m == null:
		return
	var p: Player = player(m)
	p.command_move(Vector3(NARROW_C, 0, 0))
	await tick_frames(30)
	await tick_frames(1)
	var n0: int = _spawns().size()
	var counts: PackedInt64Array = PackedInt64Array()
	for i: int in 120:
		await tick_frames(1)
		if i == 60:
			p.command_move(Vector3(-NARROW_C, 0, 0))
		counts.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	var base: int = counts[0]
	var hi: int = counts[0]
	for c: int in counts:
		hi = maxi(hi, c)
	assert_gt(_spawns().size(), n0, "nasceram elementos durante a medicao")
	# Sem crescimento (quedas por audio de testes anteriores terminando nao contam).
	assert_lte(hi, base, "Objects do motor nao crescem com a estrada correndo (base %d, pico %d)" % [base, hi])


# =============================================================================
# Visual (dados): aparencia de cada tipo, rampa alta e barreira solida
# =============================================================================

func test_visual_cada_tipo_com_o_material_dos_dados() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo, "road_speed": 0.0, "player_pos": [-NARROW_C, 0, -15]})
	if m == null:
		return
	var ids: Dictionary = {}
	for t: String in TYPES:
		ids[t] = add(m, t, at(m, -8.0 + 4.0 * TYPES.find(t), 6.0 * float(TYPES.find(t) % 2) - 3.0))
	await tick_frames(2)
	var root: Node = m.find_child(NODE_NAME, true, false)
	assert_not_null(root, "contrato: no %s" % NODE_NAME)
	for t: String in TYPES:
		var d: Dictionary = patch(m, int(ids[t]))
		var node: Node3D = d.get("node", null) as Node3D
		assert_not_null(node, "%s: get_terrain_patches() tem o node" % t)
		if node == null:
			continue
		if root != null:
			assert_true(root.is_ancestor_of(node), "%s: node dentro de %s" % [t, NODE_NAME])
		assert_true(node.is_visible_in_tree(), "%s: visivel" % t)
		var mat: Material = g_res(str(MATERIAL_FIELD[t])) as Material
		var list: Array[MeshInstance3D] = meshes_using(node, mat)
		assert_true(any_covers(list, rect_of(d)), "%s: malha com %s cobrindo o retangulo" % [t, MATERIAL_FIELD[t]])
		if t == "buraco":
			assert_gt(meshes_using(node, g_res("hole_rim_material") as Material).size(), 0, "buraco: borda brilhante")
		if t == "rampa":
			assert_gte(top_of(list), g("ramp_height") - 0.05, "rampa: malha chega a %.2f m (topo %.2f)" % [g("ramp_height"), top_of(list)])
		if t == "barreira":
			assert_gte(top_of(list), g("barrier_height") - 0.05, "barreira: malha com %.2f m de altura" % g("barrier_height"))


func test_visual_rampa_sobe_no_sentido_de_tras() -> void:
	## A rampa sobe do lado que encontra a heroina (frente, sentido da estrada) para o lado de tras.
	var m: Node = await mode({"elo": "ouro", "road_speed": 0.0, "player_pos": [-NARROW_C, 0, -15]})
	if m == null:
		return
	var id: int = add(m, "rampa", at(m, 0.0, 0.0))
	await tick_frames(2)
	var r: Rect2 = rect_of(patch(m, id))
	var sa: Vector2 = span(r, dir2(m))
	var front: Vector3 = at(m, sa.y - 0.05, 0.0)
	var back: Vector3 = at(m, sa.x + 0.05, 0.0)
	var mid: Vector3 = at(m, (sa.x + sa.y) * 0.5, 0.0)
	assert_lt(ground(m, front.x, front.z), 0.15, "frente da rampa no chao")
	assert_almost_eq(ground(m, back.x, back.z), g("ramp_height"), 0.15, "tras da rampa no topo")
	assert_almost_eq(ground(m, mid.x, mid.z), g("ramp_height") * 0.5, 0.15, "meio da rampa na metade")
	assert_eq(floor_at(m, mid.x, mid.z), "rampa", "piso rampa")


# --- apoio: parser das funcoes (igual ao de test_projeteis_sem_alocacao.gd) ------------

static func _functions(source: String) -> Dictionary:
	var out: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("^(\\s*)(static\\s+)?func\\s+(\\w+)")
	var lines: PackedStringArray = source.split("\n")
	var i: int = 0
	while i < lines.size():
		var mm: RegExMatch = re.search(lines[i])
		if mm == null:
			i += 1
			continue
		var indent: int = mm.get_string(1).length()
		var fname: String = mm.get_string(3)
		var body_lines: PackedStringArray = PackedStringArray()
		var j: int = i + 1
		while j < lines.size():
			var l: String = lines[j]
			var stripped: String = l.strip_edges()
			if stripped != "" and not stripped.begins_with("#"):
				var ind: int = l.length() - l.lstrip("\t ").length()
				if ind <= indent:
					break
			var hash_at: int = l.find("#")
			body_lines.append(l.substr(0, hash_at) if hash_at >= 0 else l)
			j += 1
		out[fname] = "\n".join(body_lines)
		i = j
	return out


static func _per_frame(fname: String) -> bool:
	for p: String in PER_FRAME_PREFIXES:
		if fname.begins_with(p):
			return true
	return false
