extends "res://tests/_support/animacoes.gd"
## D-072 + D-002: animacoes mais ricas sem pesar. Guarda de alocacao por frame (o
## orcamento renderizado fica no cenario tests/perf/perf_animacoes.tscn, pelo perf.ps1).
##
## 1) Estrutural: em unit_model.gd, hero_fx.gd, anim_fx.gd (se existir) e nos scripts dos
##    nos dos grupos "footstep_dust"/"ability_glow", as funcoes chamadas por frame (nome
##    comecando com _process, _physics_process, tick, _tick, update, _update, follow,
##    _follow, advance, _advance, _play) nao contem .new( .duplicate( .instantiate( load(
##    (preload ok), construtor de Array/Packed*Array, .append( .push_back( .push_front(
##    .insert( .resize( nem literais [] / {} (mesma regra do CONTRATO_projeteis_vfx.md).
## 2) Dinamico: 12 modelos andando, atacando e levando dano, e a heroina andando com poeira,
##    nao criam Objects frame a frame depois do aquecimento.
## Contrato: tests/CONTRATO_animacoes.md.

const ALLOC: GDScript = preload("res://tests/perf/test_projeteis_sem_alocacao.gd")
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "follow", "_follow",
	"advance", "_advance", "_play",
]
const SOURCES: PackedStringArray = [
	"res://src/core/unit_model.gd", "res://src/core/hero_fx.gd", "res://src/core/anim_fx.gd",
]
const RIGS: int = 12
const WARM_FRAMES: int = 60
const MEASURE_FRAMES: int = 30


static func _per_frame(fname: String) -> bool:
	for p: String in PER_FRAME_PREFIXES:
		if fname.begins_with(p):
			return true
	return false


func test_d072_animacoes_e_efeitos_nao_alocam_por_frame_estrutural() -> void:
	var scripts: Dictionary = {}
	for path: String in SOURCES:
		if ResourceLoader.exists(path):
			scripts[load(path)] = path
	# Scripts dos nos de poeira/brilho vistos em uso.
	var m: Node = kiting_hero()
	if m != null:
		await tick_frames(2)
		var p: Node3D = m.call(&"get_player") as Node3D
		p.call(&"command_move", Vector3(-14, 0, 0))
		p.call(&"cast_w")
		var groups_seen: int = 0
		for f: int in 30:
			await tick_frames(1)
			for g: StringName in [GROUP_DUST, GROUP_GLOW]:
				for n: Node3D in group_in(m, g):
					groups_seen += 1
					var s: GDScript = n.get_script() as GDScript
					if s != null and not scripts.has(s):
						scripts[s] = "%s (%s)" % [s.resource_path, g]
		assert_gt(groups_seen, 0, "contrato D-072: nenhum no nos grupos \"%s\"/\"%s\"" % [GROUP_DUST, GROUP_GLOW])
	var bad: RegEx = RegEx.create_from_string(ALLOC.FORBIDDEN)
	var problems: PackedStringArray = PackedStringArray()
	for s: GDScript in scripts:
		var src: String = s.source_code
		if src == "":
			problems.append("%s: sem source_code para inspecionar" % scripts[s])
			continue
		var funcs: Dictionary = ALLOC._functions(src)
		for fname: String in funcs:
			if not _per_frame(fname):
				continue
			for hit: RegExMatch in bad.search_all(str(funcs[fname])):
				problems.append("%s: %s() aloca por frame: '%s'" % [scripts[s], fname, hit.get_string()])
	assert_eq(problems.size(), 0, "alocacao por frame nas animacoes/efeitos:\n  %s" % "\n  ".join(problems))


## 12 rigs (Imp/Puglin) andando, parando, atacando e levando dano: Objects estaveis.
func test_d072_modelos_animados_nao_criam_objetos() -> void:
	var rigs: Array = []
	for i: int in RIGS:
		var r: Array = rig("imp" if i % 2 == 0 else "puglin")
		(r[0] as Node3D).position = Vector3(float(i) * 2.0, 0, 0)
		rigs.append(r)
	if not model_api(rigs[0][1]):
		return
	var frame: int = 0
	var before: int = 0
	for f: int in WARM_FRAMES + MEASURE_FRAMES:
		if f == WARM_FRAMES:
			before = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		for i: int in rigs.size():
			var owner: Node3D = rigs[i][0]
			var um: UnitModel = rigs[i][1]
			var k: int = (frame + i * 7) % 40
			if k == 0:
				um.play_attack(0.5)
			elif k == 15:
				um.play_hit()
			owner.position += Vector3(0.04, 0, 0) if k >= 20 else Vector3.ZERO
			um.tick(DT)
		frame += 1
		await tick_frames(1)
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_eq(after, before, "Objects criados em %d frames de animacao" % MEASURE_FRAMES)


## Heroina andando (poeira) por WARM_FRAMES + MEASURE_FRAMES: Objects estaveis na medida.
func test_d072_heroina_andando_com_poeira_nao_cria_objetos() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	p.call(&"command_move", Vector3(-20, 0, 0))
	await tick_frames(WARM_FRAMES)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	await tick_frames(MEASURE_FRAMES)
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_eq(str(model_of(p).current()) if model_of(p) != null else "walk", "walk", "ela ainda anda na medida")
	assert_eq(after, before, "Objects criados com a heroina andando (poeira alocando?)")
