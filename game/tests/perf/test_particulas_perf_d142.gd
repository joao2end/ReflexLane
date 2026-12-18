extends "res://tests/_support/particulas_d142.gd"
## D-142 + D-002: pre-aquecimento, pool sem instanciar na partida e sem alocacao por frame.
## Contrato: tests/CONTRATO_particulas_d142.md. Mesmo padrao de test_projeteis_preaquecimento.gd
## e test_animacoes_sem_alocacao.gd.

const ALLOC: GDScript = preload("res://tests/perf/test_projeteis_sem_alocacao.gd")
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "follow", "_follow",
	"advance", "_advance", "_play",
]
const WARM_FRAMES: int = 60
const MEASURE_FRAMES: int = 180
## Copias de pre-aquecimento (Prewarm.FRAMES = 3) so somem no frame 3: a linha de base vem depois.
const PREWARM_FRAMES: int = 3
## Contagem de Objects oscila alguns (recursos/refs temporarios) sem no nem GPUParticles3D novo.
const OBJECT_TOLERANCE: int = 8


static func _per_frame(fname: String) -> bool:
	for p: String in PER_FRAME_PREFIXES:
		if fname.begins_with(p):
			return true
	return false


static func _draw_mats(n: GPUParticles3D) -> Array:
	var out: Array = []
	if n.material_override != null:
		out.append(n.material_override)
	var mesh: Mesh = n.draw_pass_1
	if mesh != null:
		if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material != null:
			out.append((mesh as PrimitiveMesh).material)
		for s: int in mesh.get_surface_count():
			if mesh.surface_get_material(s) != null:
				out.append(mesh.surface_get_material(s))
	return out


## Antes do primeiro frame: todo material de desenho esta na lista de pre-aquecimento (ou do
## Player) ou ja visivel; todo process_material esta num GPUParticles3D visivel no add_child
## (so listar nao compila o shader de particulas).
func test_d142_preaquece_materiais_e_shaders_de_particulas() -> void:
	var packed: PackedScene = need_scene(KITING)
	if packed == null:
		return
	var m: Node = packed.instantiate()
	m.set("auto_navigate", false)
	m.call(&"scenario_setup", {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[ENEMY_POS.x, 0, ENEMY_POS.z]], "enemies_passive": true})
	add_child_autofree(m)
	var all: Dictionary = emitters(m)
	assert_eq(all.size(), TIPO_OF.size(), "contrato D-142: os %d emissores existem no add_child" % TIPO_OF.size())
	var visible_process: Dictionary = {}
	var visible_mats: Dictionary = {}
	for n: Node in m.find_children("*", "GPUParticles3D", true, false):
		var g: GPUParticles3D = n as GPUParticles3D
		if not g.is_visible_in_tree():
			continue
		if g.process_material != null:
			visible_process[g.process_material] = true
		for mat: Variant in _draw_mats(g):
			visible_mats[mat] = true
	var listed: Dictionary = {}
	for item: Variant in m.call(&"get_prewarm_list") as Array:
		if item is Material:
			listed[item] = true
	var p: Node = m.call(&"get_player") as Node
	for item: Variant in p.call(&"get_prewarmed_materials") as Array:
		if item is Material:
			listed[item] = true
	var missing: PackedStringArray = PackedStringArray()
	for id: String in all:
		var g: GPUParticles3D = all[id]
		for mat: Variant in _draw_mats(g):
			if not listed.has(mat) and not visible_mats.has(mat):
				missing.append("%s: material %s fora de get_prewarm_list()/get_prewarmed_materials() e nao visivel" % [id, (mat as Material).get_class()])
		if g.process_material != null and not visible_process.has(g.process_material):
			missing.append("%s: process_material sem GPUParticles3D visivel no add_child (copia de pre-aquecimento)" % id)
	assert_eq(missing.size(), 0, "particulas sem pre-aquecimento:\n  %s" % "\n  ".join(missing))


## Partida inteira de efeitos: nenhum GPUParticles3D, no ou Object novo (pool fixo, nada instanciado).
func test_d142_nada_instanciado_durante_a_partida() -> void:
	var m: Node = hero_mode()
	if m == null:
		return
	await tick_frames(PREWARM_FRAMES + 2)
	var ps: Object = fx_of(m)
	if ps == null:
		return
	var p: Node3D = player_of_mode(m)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	var parts_before: int = m.find_children("*", "GPUParticles3D", true, false).size()
	# aquecimento: um de cada gatilho (Q W E R, impacto, passos)
	p.call(&"cast_q", Vector3(0.0, 0.0, 1.5))
	p.call(&"cast_w")
	p.call(&"cast_e")
	p.call(&"cast_r")
	p.call(&"command_attack", e)
	await tick_frames(WARM_FRAMES)
	p.call(&"command_move", WALK_TO)
	await tick_frames(WARM_FRAMES)
	var nodes_before: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var objs_before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	# medida: continua correndo (passos) e dispara Q/W/E/R/ataques sempre que a recarga deixa
	for f: int in MEASURE_FRAMES:
		if f % 30 == 0:
			p.call(&"cast_q", Vector3(0.0, 0.0, 1.5))
			p.call(&"cast_w")
			p.call(&"cast_e")
			p.call(&"cast_r")
			p.call(&"command_attack", e)
			p.call(&"command_move", WALK_TO)
		await tick_frames(1)
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), nodes_before, "nos criados durante a partida")
	var objs_after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_lte(absi(objs_after - objs_before), OBJECT_TOLERANCE, "Objects criados durante a partida (antes %d, depois %d)" % [objs_before, objs_after])
	assert_eq(m.find_children("*", "GPUParticles3D", true, false).size(), parts_before, "GPUParticles3D no modo")
	assert_eq(emitters(m).size(), TIPO_OF.size(), "continuam os %d emissores, nenhum extra" % TIPO_OF.size())
	assert_gt(bursts(ps, "passo_poeira"), 0, "a medida realmente correu (passos)")


## Estrutural: as funcoes por frame do ParticleFx nao alocam (mesma regra do CONTRATO_projeteis_vfx.md).
func test_d142_particle_fx_nao_aloca_por_frame_estrutural() -> void:
	var s: GDScript = need_script(FX_SCRIPT)
	if s == null:
		return
	var src: String = s.source_code
	assert_ne(src, "", "sem source_code para inspecionar")
	var bad: RegEx = RegEx.create_from_string(ALLOC.FORBIDDEN)
	var funcs: Dictionary = ALLOC._functions(src)
	var per_frame: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for fname: String in funcs:
		if not _per_frame(fname):
			continue
		per_frame += 1
		for hit: RegExMatch in bad.search_all(str(funcs[fname])):
			problems.append("%s() aloca por frame: '%s'" % [fname, hit.get_string()])
	assert_gt(per_frame, 0, "contrato D-142: particle_fx.gd tem uma funcao por frame (tick/_process...) para ser inspecionada")
	assert_eq(problems.size(), 0, "alocacao por frame em particle_fx.gd:\n  %s" % "\n  ".join(problems))
	# o gatilho (burst/trigger) tambem roda em jogo: nada de .new/instantiate/duplicate/load nele.
	var trig: RegEx = RegEx.create_from_string("\\.new\\(|\\.instantiate\\(|\\.duplicate\\(|(?<!pre)load\\(")
	for fname: String in funcs:
		if fname.begins_with("burst") or fname.begins_with("trigger") or fname.begins_with("play") or fname.begins_with("show") or fname.begins_with("start"):
			for hit: RegExMatch in trig.search_all(str(funcs[fname])):
				problems.append("%s() cria objeto no disparo: '%s'" % [fname, hit.get_string()])
	assert_eq(problems.size(), 0, "criacao de objetos no disparo:\n  %s" % "\n  ".join(problems))


## O HeroFx nao instancia GPUParticles3D fora do _init/build (a lista fica no ParticleFx).
func test_d142_hero_fx_usa_particle_fx() -> void:
	var src: String = (load("res://src/core/hero_fx.gd") as GDScript).source_code
	assert_true(src.contains("get_particles"), "contrato D-142: HeroFx expoe get_particles()")
	assert_true(src.contains("ParticleFx"), "contrato D-142: HeroFx usa ParticleFx")


## Orcamento de particulas vivas: soma dos amount cheios e da variante simples dentro do limite.
func test_d142_orcamento_de_particulas_na_cena() -> void:
	var d: Resource = data()
	if d == null:
		return
	var m: Node = hero_mode()
	if m == null:
		return
	await tick_frames(2)
	var total: int = 0
	for n: Node in emitters(m).values():
		total += (n as GPUParticles3D).amount
	assert_lte(total, int(d.get("orcamento_total")), "soma dos amount na cena dentro do orcamento (D-002)")
	assert_lte(total, MAX_TOTAL_AMOUNT, "soma dos amount <= %d" % MAX_TOTAL_AMOUNT)
	graphics_to_minimum()
	var m2: Node = hero_mode()
	if m2 == null:
		return
	await tick_frames(2)
	var total_simple: int = 0
	for n: Node in emitters(m2).values():
		total_simple += (n as GPUParticles3D).amount
	assert_lte(float(total_simple), float(total) * MAX_SIMPLE_FACTOR + float(TIPO_OF.size()), "variante simples <= metade da cheia (mais 1 por emissor de arredondamento)")
