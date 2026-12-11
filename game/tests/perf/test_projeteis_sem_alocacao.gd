extends "res://tests/_support/projeteis_vfx.gd"
## D-073 + D-002 (docs/performance.md: "nao instanciar/liberar por frame"): o rastro e o
## impacto dos projeteis sao atualizados todo frame SEM alocar.
##
## 1) Estrutural: nos scripts dos nos dos grupos "projectile_vfx" e "projectile_impact",
##    as funcoes chamadas por frame (nome comecando com _process, _physics_process, tick,
##    _tick, update, _update, follow, _follow, advance, _advance) nao podem conter:
##    .new( .duplicate( .instantiate( load( (preload ok), construtor de Array/Packed*Array,
##    .append( .push_back( .push_front( .insert( .resize( nem literais [] / {}.
##    Use buffer circular de tamanho fixo criado no launch/_init (ex.: PackedVector3Array
##    redimensionado uma vez) e indices.
## 2) Dinamico: com projeteis em voo, a contagem de Objects do motor nao muda frame a frame.
## Revisao (rl-verificador): conferir no diff que o rastro nao aloca por frame fora destas
## funcoes (ex.: ArrayMesh.new() por frame num helper com outro nome).
## Contrato: tests/CONTRATO_projeteis_vfx.md.

const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "follow", "_follow",
	"advance", "_advance",
]
const FORBIDDEN: String = "\\.new\\(|\\.duplicate\\(|\\.instantiate\\(|(?<!pre)load\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.push_front\\(|\\.insert\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}"
## Frames observados com projeteis em voo na checagem dinamica.
const FLIGHT_FRAMES: int = 30


## Scripts (GDScript) dos visuais e impactos vistos ao disparar cada tipo ate acertar.
func _collect_scripts() -> Dictionary:
	var scripts: Dictionary = {}
	for kind: String in ["hero_attack", "kiting_shot", "tower_enemy", "reflexo_skillshot", "reflexo_leque"]:
		var ctx: Dictionary = {}
		var m: Node = await start_kind(kind, ctx)
		if m == null:
			continue
		hook_hits(kind, m, ctx)
		for i: int in WAIT_FRAMES:
			for group: StringName in [GROUP_VFX, GROUP_IMPACT]:
				for n: Node3D in group_in(m, group):
					var s: GDScript = n.get_script() as GDScript
					if s != null and not scripts.has(s):
						scripts[s] = "%s (%s)" % [s.resource_path, kind]
			if int(ctx["hits"]) >= 1 and i > 10:
				break
			await wait_physics_frames(1)
		m.queue_free()
		await wait_physics_frames(1)
	return scripts


## Funcoes de `source`: nome -> corpo (linhas ate a proxima linha com indentacao <= a do func).
static func _functions(source: String) -> Dictionary:
	var out: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("^(\\s*)(static\\s+)?func\\s+(\\w+)")
	var lines: PackedStringArray = source.split("\n")
	var i: int = 0
	while i < lines.size():
		var m: RegExMatch = re.search(lines[i])
		if m == null:
			i += 1
			continue
		var indent: int = m.get_string(1).length()
		var fname: String = m.get_string(3)
		var body: PackedStringArray = PackedStringArray()
		var j: int = i + 1
		while j < lines.size():
			var l: String = lines[j]
			var stripped: String = l.strip_edges()
			if stripped != "" and not stripped.begins_with("#"):
				var ind: int = l.length() - l.lstrip("\t ").length()
				if ind <= indent:
					break
			# Comentarios no fim da linha nao contam.
			var hash_at: int = l.find("#")
			body.append(l.substr(0, hash_at) if hash_at >= 0 else l)
			j += 1
		out[fname] = "\n".join(body)
		i = j
	return out


static func _per_frame(fname: String) -> bool:
	for p: String in PER_FRAME_PREFIXES:
		if fname.begins_with(p):
			return true
	return false


func test_rastro_e_impacto_nao_alocam_por_frame_estrutural() -> void:
	var scripts: Dictionary = await _collect_scripts()
	assert_gt(scripts.size(), 0,
		"contrato D-073: nenhum script encontrado nos grupos \"%s\"/\"%s\" (visuais ainda nao existem)"
		% [GROUP_VFX, GROUP_IMPACT])
	var bad: RegEx = RegEx.create_from_string(FORBIDDEN)
	var problems: PackedStringArray = PackedStringArray()
	var vfx_with_tick: int = 0
	for s: GDScript in scripts:
		var src: String = s.source_code
		if src == "":
			problems.append("%s: sem source_code para inspecionar" % scripts[s])
			continue
		var funcs: Dictionary = _functions(src)
		var has_tick: bool = false
		for fname: String in funcs:
			if not _per_frame(fname):
				continue
			has_tick = true
			for hit: RegExMatch in bad.search_all(str(funcs[fname])):
				problems.append("%s: %s() aloca por frame: '%s'" % [scripts[s], fname, hit.get_string()])
		if has_tick:
			vfx_with_tick += 1
	assert_gt(vfx_with_tick, 0,
		"contrato D-073: o rastro precisa ser atualizado por uma funcao tick*/update*/follow*/advance*/_process do visual")
	assert_eq(problems.size(), 0, "alocacao por frame no rastro/impacto:\n  %s" % "\n  ".join(problems))


## Dinamico: orbe (lento) e leque em voo por FLIGHT_FRAMES frames sem criar Objects.
func test_voo_dos_projeteis_nao_cria_objetos() -> void:
	var m: Node = reflexo_mode()
	if m == null:
		return
	await wait_physics_frames(2)
	# Longe da heroina (em 0,0,0): voam sem acertar durante a janela.
	m.call(&"fire_skill", "orbe", Vector3(10, 0, 6), Vector3(-10, 0, 6))
	m.call(&"fire_skill", "leque", Vector3(10, 0, -6), Vector3(-10, 0, -6))
	var v: Node3D = await wait_vfx(m, TEAM_ENEMY, "reflexo_orbe")
	if v == null:
		return
	await wait_physics_frames(3)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	await wait_physics_frames(FLIGHT_FRAMES)
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_true(is_instance_valid(v) and v.is_visible_in_tree(), "o orbe ainda voa no fim da janela")
	assert_eq(after, before, "Objects criados durante %d frames de voo (rastro alocando?)" % FLIGHT_FRAMES)
