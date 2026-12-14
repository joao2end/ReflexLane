extends "res://tests/_support/terreno_reflexo.gd"
## D-104 (estilo visual B: ruinas bioluminescentes), parte 2: REFLEXO. Vem depois do Kiting
## (tests/visual/test_estilo_b_kiting.gd). A mecanica da estrada nao muda (D-085/D-088/D-090/D-091).
## - A estrada vira uma ponte/calcada de pedra antiga: cor base do shader ~ pedra_chao/pedra_bloco,
##   nenhuma cor violeta (as bordas neon roxas saem).
## - Os trilhos (no "Guardas" do TerrenoDinamico) viram faixas de runa ciano: a parte emissiva e
##   agua_base (nunca violeta); o corpo e pedra (~ pedra_bloco).
## - Buracos, piso molhado, pegajoso, barreiras e rampas mantem as cores de perigo (trava abaixo).
## - Mesma luz do Kiting: luar #a9c2ff fraco com sombra suave + luz quente #ffd9a0 seguindo a
##   heroina com o raio da visao, sem sombra.
## - perf_terreno_reflexo = passo manual do gerente (PERF OK).
## Contrato: tests/CONTRATO_estilo_b.md.

const Deco = preload("res://tests/_support/decoracao.gd")
const Estilo = preload("res://tests/_support/estilo_d104.gd")

const RAIL_NODE: String = "Guardas"
const BASE_UNIFORM: StringName = &"base_color"
## Cor base da estrada: RGB a ate isto de pedra_chao ou de pedra_bloco.
const ROAD_STONE_TOL: float = 0.08
## Corpo dos trilhos: albedo medio a ate isto de pedra_bloco.
const RAIL_STONE_TOL: float = 0.1
## Faixa de runa: no maximo esta fracao da area do trilho brilha.
const RAIL_MAX_EMISSIVE_FRAC: float = 0.35
const MAX_SCENE_LIGHTS: int = 10
const FIXED_ROAD: float = 3.0
const EPS: float = 0.005

## Cores de perigo da estrada (data/terreno_reflexo.tres) que a D-104 NAO muda:
## campo -> [albedo, emissao (ou null), energia da emissao].
const HAZARDS: Dictionary = {
	"wet_material": [Color(0.12, 0.46, 0.95), Color(0.1, 0.45, 1.0), 0.45],
	"sticky_material": [Color(0.34, 0.7, 0.12), Color(0.35, 0.9, 0.1), 0.3],
	"hole_material": [Color(0.01, 0.012, 0.03), null, 0.0],
	"hole_rim_material": [Color(0.2, 0.95, 1.0), Color(0.25, 0.95, 1.0), 2.4],
	"barrier_material": [Color(0.95, 0.72, 0.12), Color(0.5, 0.38, 0.04), 1.0],
	"ramp_material": [Color(0.8, 0.82, 0.86), Color(0.34, 0.33, 0.32), 1.0],
}


func _road_problems(what: String, mat: ShaderMaterial) -> PackedStringArray:
	var out: PackedStringArray = []
	if mat == null or mat.shader == null:
		out.append("contrato: %s nao e ShaderMaterial com shader" % what)
		return out
	var base: Variant = Estilo.as_color(Estilo.shader_param(mat, BASE_UNIFORM))
	if base == null:
		out.append("contrato: o shader da estrada (%s) tem o uniform de cor %s" % [what, BASE_UNIFORM])
	else:
		var c: Color = base
		var d: float = minf(Estilo.rgb_dist(c, Estilo.pedra_chao()), Estilo.rgb_dist(c, Estilo.pedra_bloco()))
		if d > ROAD_STONE_TOL:
			out.append("%s: estrada de pedra antiga, %s ~ pedra_chao #1d2a33 / pedra_bloco #3a4656 (veio %s, distancia %.2f > %.2f)"
				% [what, BASE_UNIFORM, c.to_html(false), d, ROAD_STONE_TOL])
	var cols: Dictionary = Estilo.color_uniforms(mat)
	for k: StringName in cols:
		var c2: Color = cols[k]
		if Estilo.is_violet(c2):
			out.append("%s: uniform %s = %s e violeta (D-104: sem bordas neon roxas)" % [what, k, c2.to_html(false)])
	return out


func test_estrada_vira_calcada_de_pedra_sem_neon_violeta() -> void:
	var data: ShaderMaterial = g_res("road_material") as ShaderMaterial
	var problems: PackedStringArray = _road_problems("data/terreno_reflexo.tres road_material", data)
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var t: Node = m.get_node_or_null(NODE_NAME)
	var road: MeshInstance3D = t.get_node_or_null(ROAD_NODE) as MeshInstance3D if t != null else null
	if road == null:
		problems.append("contrato: %s/%s (MeshInstance3D da estrada)" % [NODE_NAME, ROAD_NODE])
	else:
		var mat: ShaderMaterial = road.material_override as ShaderMaterial
		if mat == null and road.mesh != null and road.mesh.get_surface_count() > 0:
			mat = road.get_active_material(0) as ShaderMaterial
		problems.append_array(_road_problems("Estrada em jogo", mat))
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_trilhos_viram_faixas_de_runa_ciano() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var t: Node = m.get_node_or_null(NODE_NAME)
	var rails: Node = t.get_node_or_null(RAIL_NODE) if t != null else null
	if rails == null:
		fail_test("contrato: %s/%s (trilhos da estrada, D-090)" % [NODE_NAME, RAIL_NODE])
		return
	var tris: Array[Dictionary] = Estilo.triangles_with_self(rails)
	assert_gt(tris.size(), 0, "trilhos sem geometria")
	var problems: Dictionary = {}
	var total: float = 0.0
	var emissive: float = 0.0
	var stone_area: float = 0.0
	var stone: Vector3 = Vector3.ZERO
	for tri: Dictionary in tris:
		var a: float = Estilo.tri_area(tri)
		total += a
		var mat: BaseMaterial3D = tri["mat"] as BaseMaterial3D
		if mat == null:
			problems["mat"] = "trilho com material que nao e BaseMaterial3D (a regra le albedo/emissao)"
			continue
		if Estilo.emission_level(mat) > Estilo.EMIT_EPS:
			emissive += a
			var e: Color = mat.emission
			if Estilo.is_violet(e) or not Estilo.same_family(e, Palette.AGUA_BASE):
				problems["e" + e.to_html(false)] = "faixa do trilho %s: runa ciano agua_base #2fd6c8 (nao violeta, D-104)" % e.to_html(false)
		else:
			var c: Color = Deco.effective_color(tri)
			stone += Vector3(c.r, c.g, c.b) * a
			stone_area += a
	if emissive <= 0.0:
		problems["sem"] = "trilhos sem faixa de runa ciano emissiva (D-104)"
	elif emissive / maxf(total, 0.0001) > RAIL_MAX_EMISSIVE_FRAC:
		problems["frac"] = "trilho emissivo demais (%.0f%% > %.0f%%): so a faixa de runa brilha" % [emissive / total * 100.0, RAIL_MAX_EMISSIVE_FRAC * 100.0]
	if stone_area > 0.0:
		var v: Vector3 = stone / stone_area
		var mean: Color = Color(v.x, v.y, v.z)
		if Estilo.rgb_dist(mean, Estilo.pedra_bloco()) > RAIL_STONE_TOL:
			problems["pedra"] = "corpo do trilho em pedra ~ pedra_bloco #3a4656 (veio %s)" % mean.to_html(false)
	else:
		problems["corpo"] = "trilho sem corpo de pedra (nao emissivo)"
	assert_eq(problems.size(), 0, "\n".join(PackedStringArray(problems.values())))


func test_cores_de_perigo_do_terreno_nao_mudam() -> void:
	# Trava: D-104 muda a estrada e os trilhos, nao os perigos (buraco, molhado, pegajoso,
	# barreira, rampa). Se uma cor de perigo precisar mudar, e outra decisao.
	for field: String in HAZARDS:
		var mat: BaseMaterial3D = g_res(field) as BaseMaterial3D
		assert_not_null(mat, "%s e BaseMaterial3D" % field)
		if mat == null:
			continue
		var spec: Array = HAZARDS[field]
		assert_lt(Estilo.rgb_dist(mat.albedo_color, spec[0] as Color), EPS, "%s: albedo de perigo igual (veio %s)" % [field, mat.albedo_color])
		if spec[1] == null:
			assert_true(not mat.emission_enabled or Estilo.emission_level(mat) <= Estilo.EMIT_EPS, "%s: sem emissao" % field)
		else:
			assert_true(mat.emission_enabled, "%s: emissao ligada" % field)
			assert_lt(Estilo.rgb_dist(mat.emission, spec[1] as Color), EPS, "%s: emissao de perigo igual (veio %s)" % [field, mat.emission])
			assert_almost_eq(mat.emission_energy_multiplier, float(spec[2]), EPS, "%s: energia da emissao igual" % field)


func test_luar_e_luz_quente_seguindo_a_heroina_no_reflexo() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var problems: PackedStringArray = Estilo.moon_problems("reflexo", m)
	var radius: float = 0.0
	if m.has_method("get_fog") and m.call(&"get_fog") != null:
		radius = float((m.call(&"get_fog") as Object).get(&"vision_radius"))
	assert_gt(radius, 0.0, "contrato: get_fog().vision_radius do Reflexo")
	problems.append_array(Estilo.hero_light_problems("reflexo", m, radius))
	problems.append_array(Estilo.light_budget_problems("reflexo", m, MAX_SCENE_LIGHTS))
	assert_eq(problems.size(), 0, "\n".join(problems))
	if Estilo.hero_light(m) == null:
		return
	var p: Player = player(m)
	for target: Vector3 in [at(m, 0.0, 2.5), at(m, -3.0, -3.0)]:
		p.call(&"reset_to", target)
		await wait_physics_frames(6)
		var pr: String = Estilo.follow_problem("reflexo", m, p)
		assert_eq(pr, "", pr)


func test_cenario_de_perf_do_terreno_continua() -> void:
	# Passo manual do gerente (D-002), depois de implementar:
	#   .\scripts\perf.ps1 -Name terreno_reflexo -Scene res://tests/perf/perf_terreno_reflexo.tscn -Seconds 15  => PERF OK
	assert_true(ResourceLoader.exists("res://tests/perf/perf_terreno_reflexo.tscn"), "cenario de perf da estrada do Reflexo")
