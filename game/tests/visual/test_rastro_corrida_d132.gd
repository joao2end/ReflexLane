extends "res://tests/_support/animacoes.gd"
## D-132: o rastro de "nuvens" da corrida sai; entra UM sistema de particulas finas por heroina.
## Contrato: tests/CONTRATO_rastro_corrida_d132.md (so Kiting).
##
## Dados em res://data/rastro_corrida.tres (Resource com as propriedades amount, lifetime,
## speed_threshold e color).
## No: "RastroCorrida" (GPUParticles3D ou CPUParticles3D), no grupo "rastro_corrida", dentro da
## arvore do modo, criado antes do primeiro frame (pre-aquecido) e visivel no add_child.

const DATA_PATH: String = "res://data/rastro_corrida.tres"
const NODE_NAME: String = "RastroCorrida"
const MAX_AMOUNT: int = 24
const MAX_LIFETIME: float = 0.6
const MIN_LIFETIME: float = 0.1
## Tom do chao: escuro/terroso, nunca a nuvem branca-azulada (NEUTRO_CLARO tem luminancia ~0,81).
const MAX_LUMINANCE: float = 0.6
const MAX_SATURATION: float = 0.6
## Escala no fim da vida <= esta fracao da escala no inicio.
const SHRINK_END_RATIO: float = 0.25
const WALK_TO: Vector3 = Vector3(-14, 0, 0)
const SETTLE_FRAMES: int = 45
const MAX_VERTICES: int = 24


func _data() -> Resource:
	if not ResourceLoader.exists(DATA_PATH):
		fail_test("contrato D-132: falta o recurso de dados %s" % DATA_PATH)
		return null
	var r: Resource = load(DATA_PATH) as Resource
	if r == null:
		fail_test("contrato D-132: %s nao carregou como Resource" % DATA_PATH)
		return null
	for prop: String in ["amount", "lifetime", "speed_threshold", "color"]:
		if not need_prop(r, prop):
			return null
	return r


## O unico no do rastro da heroina do modo `m` (falha se nao houver exatamente 1).
func _trail(m: Node) -> GeometryInstance3D:
	var nodes: Array[Node3D] = group_in(m, GROUP_TRAIL)
	var named: Array[Node] = m.find_children(NODE_NAME, "", true, false)
	assert_eq(nodes.size(), 1, "contrato D-132: exatamente 1 no no grupo \"%s\" (achei %d)" % [GROUP_TRAIL, nodes.size()])
	assert_eq(named.size(), 1, "contrato D-132: exatamente 1 no chamado %s (achei %d)" % [NODE_NAME, named.size()])
	if nodes.size() != 1:
		return null
	var n: Node3D = nodes[0]
	if not (n is GPUParticles3D or n is CPUParticles3D):
		fail_test("contrato D-132: %s deve ser GPUParticles3D ou CPUParticles3D (e %s)" % [n.name, n.get_class()])
		return null
	assert_eq(str(n.name), NODE_NAME, "nome do no do rastro")
	return n as GeometryInstance3D


static func _is_emitting(n: Node) -> bool:
	return bool(n.get("emitting"))


static func _lifetime(n: Node) -> float:
	return float(n.get("lifetime"))


static func _amount(n: Node) -> int:
	return int(n.get("amount"))


## Malha desenhada pelas particulas.
static func _mesh(n: Node) -> Mesh:
	if n is GPUParticles3D:
		return (n as GPUParticles3D).draw_pass_1
	return (n as CPUParticles3D).mesh


## Material de desenho (override do no, ou da malha).
static func _material(n: Node) -> Material:
	var g: GeometryInstance3D = n as GeometryInstance3D
	if g.material_override != null:
		return g.material_override
	var mesh: Mesh = _mesh(n)
	if mesh == null:
		return null
	if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material != null:
		return (mesh as PrimitiveMesh).material
	if mesh.get_surface_count() > 0:
		return mesh.surface_get_material(0)
	return null


## Gradiente de cor ao longo da vida (CPU: color_ramp; GPU: color_ramp do ParticleProcessMaterial).
static func _ramp(n: Node) -> Gradient:
	if n is CPUParticles3D:
		return (n as CPUParticles3D).color_ramp
	var pm: ParticleProcessMaterial = (n as GPUParticles3D).process_material as ParticleProcessMaterial
	if pm == null or pm.color_ramp == null:
		return null
	var tex: GradientTexture1D = pm.color_ramp as GradientTexture1D
	return tex.gradient if tex != null else null


## Curva de escala ao longo da vida.
static func _scale_curve(n: Node) -> Curve:
	if n is CPUParticles3D:
		return (n as CPUParticles3D).scale_amount_curve
	var pm: ParticleProcessMaterial = (n as GPUParticles3D).process_material as ParticleProcessMaterial
	if pm == null or pm.scale_curve == null:
		return null
	var tex: CurveTexture = pm.scale_curve as CurveTexture
	return tex.curve if tex != null else null


## Cor base das particulas (CPU: color; GPU: ParticleProcessMaterial.color).
static func _base_color(n: Node) -> Color:
	if n is CPUParticles3D:
		return (n as CPUParticles3D).color
	var pm: ParticleProcessMaterial = (n as GPUParticles3D).process_material as ParticleProcessMaterial
	return pm.color if pm != null else Color(1, 1, 1, 1)


static func _luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func _walk(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	p.call(&"command_move", WALK_TO)
	return p


# --- 1) as nuvens sairam ---------------------------------------------------------

func test_d132_sem_nuvens_arredondadas_no_rastro() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	_walk(m)
	await tick_frames(SETTLE_FRAMES)
	assert_eq(group_in(m, GROUP_DUST).size(), 0, "contrato D-132: grupo \"footstep_dust\" (nuvens) nao existe mais")
	var bad: PackedStringArray = PackedStringArray()
	var rx: RegEx = RegEx.create_from_string("(?i)(dust|poeira|puff|nuvem|cloud)")
	for n: Node in m.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh is SphereMesh or mi.mesh is CapsuleMesh:
			var parent_name: String = str(mi.get_parent().name) if mi.get_parent() != null else ""
			if rx.search(str(mi.name)) != null or rx.search(parent_name) != null:
				bad.append("%s (%s) em %s" % [mi.name, mi.mesh.get_class(), parent_name])
	assert_eq(bad.size(), 0, "malhas arredondadas de nuvem no rastro:\n  %s" % "\n  ".join(bad))
	# A malha das particulas tambem nao e esfera/capsula/cilindro (forma de nuvem).
	var t: GeometryInstance3D = _trail(m)
	if t != null:
		var mesh: Mesh = _mesh(t)
		assert_not_null(mesh, "o rastro precisa de uma malha de particula")
		if mesh != null:
			assert_false(mesh is SphereMesh or mesh is CapsuleMesh or mesh is CylinderMesh or mesh is TorusMesh,
				"particula com forma arredondada de nuvem: %s" % mesh.get_class())
			if mesh.get_surface_count() > 0:
				var verts: int = (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				assert_lte(verts, MAX_VERTICES, "particula leve e angular (<= %d vertices, tem %d)" % [MAX_VERTICES, verts])


# --- 2) um sistema de particulas por heroina, pre-aquecido -----------------------

func test_d132_um_sistema_de_particulas_pre_aquecido() -> void:
	var packed: PackedScene = need_scene(KITING)
	if packed == null:
		return
	var m: Node = packed.instantiate()
	m.set("auto_navigate", false)
	m.call(&"scenario_setup", {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]], "enemies_passive": true})
	add_child_autofree(m)
	# Existe e fica visivel ja no add_child (o material compila no pre-aquecimento).
	var early: Array[Node3D] = group_in(m, GROUP_TRAIL)
	assert_eq(early.size(), 1, "contrato D-132: o no do rastro ja existe no add_child do modo")
	if early.size() == 1:
		assert_true(early[0].is_visible_in_tree(), "o no do rastro fica visivel na arvore (so o `emitting` liga/desliga)")
	await tick_frames(2)
	var t: GeometryInstance3D = _trail(m)
	if t == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	assert_lte(ground_dist(t.global_position, p.global_position), 1.0, "o sistema de particulas fica junto da heroina")
	var mat: Material = _material(t)
	assert_not_null(mat, "o rastro precisa de um material")
	if mat != null:
		var listed: bool = early.size() == 1 and early[0].is_visible_in_tree()
		for item: Variant in m.call(&"get_prewarm_list") as Array:
			if item == mat:
				listed = true
		for item: Variant in p.call(&"get_prewarmed_materials") as Array:
			if item == mat:
				listed = true
		assert_true(listed, "material do rastro em get_prewarm_list()/get_prewarmed_materials() ou visivel no add_child")


# --- dados (limites) ------------------------------------------------------------

func test_d132_dados_limitam_quantidade_e_vida() -> void:
	var d: Resource = _data()
	if d == null:
		return
	assert_gt(int(d.get("amount")), 0)
	assert_lte(int(d.get("amount")), MAX_AMOUNT, "amount <= %d" % MAX_AMOUNT)
	assert_gte(float(d.get("lifetime")), MIN_LIFETIME, "lifetime >= %.1f s (visivel)" % MIN_LIFETIME)
	assert_lte(float(d.get("lifetime")), MAX_LIFETIME, "lifetime <= %.1f s (esvanece rapido)" % MAX_LIFETIME)
	assert_gt(float(d.get("speed_threshold")), 0.0, "limiar de velocidade > 0 (parada nao emite)")
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var t: GeometryInstance3D = _trail(m)
	if t == null:
		return
	assert_eq(_amount(t), int(d.get("amount")), "amount do no vem dos dados")
	assert_almost_eq(_lifetime(t), float(d.get("lifetime")), 0.001, "lifetime do no vem dos dados")
	var p: Node3D = m.call(&"get_player") as Node3D
	assert_lt(float(d.get("speed_threshold")), float(p.call(&"current_move_speed")), "andar normal passa do limiar")


# --- cor no tom do chao ----------------------------------------------------------

func test_d132_cor_no_tom_do_chao_sem_branco() -> void:
	var d: Resource = _data()
	if d == null:
		return
	var c: Color = d.get("color") as Color
	assert_lte(_luminance(c), MAX_LUMINANCE, "cor dos dados escura (tom do chao), luminancia %.2f" % _luminance(c))
	assert_lte(c.s, MAX_SATURATION, "cor dos dados dessaturada (terra/pedra)")
	assert_ne(c.to_html(false), Palette.NEUTRO_CLARO.to_html(false), "sem a cor da nuvem (NEUTRO_CLARO)")
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var t: GeometryInstance3D = _trail(m)
	if t == null:
		return
	var base: Color = _base_color(t)
	assert_almost_eq(base.r, c.r, 0.02, "cor base do no = dados (r)")
	assert_almost_eq(base.g, c.g, 0.02, "cor base do no = dados (g)")
	assert_almost_eq(base.b, c.b, 0.02, "cor base do no = dados (b)")
	var g: Gradient = _ramp(t)
	if g != null:
		for i: int in g.get_point_count():
			var gc: Color = g.get_color(i)
			if gc.a > 0.0:
				assert_lte(_luminance(gc), MAX_LUMINANCE, "ponto %d do gradiente fora do tom do chao" % i)


# --- fade de opacidade e de tamanho -------------------------------------------------

func test_d132_particulas_esvanecem_opacidade_e_tamanho() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var t: GeometryInstance3D = _trail(m)
	if t == null:
		return
	assert_lte(_lifetime(t), MAX_LIFETIME, "vida <= %.1f s" % MAX_LIFETIME)
	assert_lte(_amount(t), MAX_AMOUNT)
	var g: Gradient = _ramp(t)
	assert_not_null(g, "contrato D-132: gradiente de cor (color_ramp) para o fade de opacidade")
	if g != null:
		var n: int = g.get_point_count()
		assert_gt(g.get_color(0).a, 0.0, "nasce visivel (alpha > 0 no inicio)")
		assert_almost_eq(g.get_color(n - 1).a, 0.0, 0.001, "alpha chega a 0 no fim da vida")
	var cv: Curve = _scale_curve(t)
	assert_not_null(cv, "contrato D-132: curva de escala para o fade de tamanho")
	if cv != null:
		var start: float = cv.sample(0.0)
		var end: float = cv.sample(1.0)
		assert_gt(start, 0.0, "nasce com tamanho")
		assert_lte(end, start * SHRINK_END_RATIO, "escala encolhe ate <= %.0f%% no fim (%.2f -> %.2f)" % [SHRINK_END_RATIO * 100.0, start, end])
	var mat: Material = _material(t)
	assert_true(mat is StandardMaterial3D, "material do rastro e StandardMaterial3D")
	if mat is StandardMaterial3D:
		var sm: StandardMaterial3D = mat as StandardMaterial3D
		assert_ne(sm.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "transparencia ligada (para o alpha do fade valer)")
		assert_true(sm.vertex_color_use_as_albedo, "cor/alpha da particula vem da cor do vertice (fade)")


# --- emissao so andando -------------------------------------------------------------

func test_d132_emite_andando_e_nao_emite_parada() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var t: GeometryInstance3D = _trail(m)
	if t == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	assert_false(_is_emitting(t), "parada no inicio: nao emite")
	await tick_frames(30)
	assert_false(_is_emitting(t), "parada por 0,5 s: nao emite")
	_walk(m)
	var emitted: bool = false
	for f: int in 20:
		await tick_frames(1)
		emitted = emitted or _is_emitting(t)
	assert_true(emitted, "contrato D-132: emite em ate 20 frames depois de comecar a correr")
	await tick_frames(30)
	assert_true(_is_emitting(t), "emite enquanto corre")
	var d: Resource = _data()
	if d != null:
		assert_gt(float(p.call(&"current_move_speed")), float(d.get("speed_threshold")))
	p.call(&"stop")
	var stopped: bool = false
	for f: int in 20:
		await tick_frames(1)
		if not _is_emitting(t):
			stopped = true
			break
	assert_true(stopped, "para de emitir em ate 20 frames depois de parar")
	await tick_frames(40)
	assert_false(_is_emitting(t), "parada de novo: continua sem emitir")


# --- performance --------------------------------------------------------------------

## Nenhum no criado por passo: a contagem de nos e de objetos fica estavel correndo.
func test_d132_nenhum_no_criado_por_passo() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var t: GeometryInstance3D = _trail(m)
	_walk(m)
	await tick_frames(60)
	var nodes_before: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var objs_before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	await tick_frames(90)
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), nodes_before, "nos criados por passo")
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_COUNT)), objs_before, "objetos criados por passo")
	if t != null:
		assert_true(_is_emitting(t), "ela continua correndo na medida")


## Um unico desenho: 1 no de particulas, 1 superficie, 1 material, sem filhos geometricos.
func test_d132_um_unico_draw_call() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var t: GeometryInstance3D = _trail(m)
	if t == null:
		return
	var mesh: Mesh = _mesh(t)
	assert_not_null(mesh)
	if mesh != null:
		assert_eq(mesh.get_surface_count(), 1, "uma superficie so (1 draw call)")
	if t is GPUParticles3D:
		assert_eq((t as GPUParticles3D).draw_passes, 1, "um draw pass so")
	assert_null(t.material_overlay, "sem material_overlay (segundo desenho)")
	assert_eq(t.find_children("*", "GeometryInstance3D", true, false).size(), 0, "sem malhas filhas no rastro")
	var all_trails: int = 0
	for n: Node in m.find_children("*", "", true, false):
		if (n is GPUParticles3D or n is CPUParticles3D) and str(n.name) == NODE_NAME:
			all_trails += 1
	assert_eq(all_trails, 1, "um unico sistema RastroCorrida por heroina")


## O codigo das nuvens saiu do HeroFx (o teste estrutural test_animacoes_sem_alocacao.gd
## cobre a ausencia de alocacao por frame no que ficou, incluindo o script do rastro).
func test_d132_hero_fx_sem_codigo_de_nuvem() -> void:
	var src: String = (load("res://src/core/hero_fx.gd") as GDScript).source_code
	assert_false(src.contains("footstep_dust"), "hero_fx.gd nao cria mais nuvens (grupo footstep_dust)")
	assert_false(src.contains("_dust_mesh"), "sem a malha de esfera da nuvem")
