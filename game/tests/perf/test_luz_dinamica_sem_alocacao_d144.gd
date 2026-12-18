extends "res://tests/_support/luz_dinamica_d144.gd"
## D-144 + D-002: o pool de luzes e a consulta LightField (chamada por inimigo por quadro pela
## D-141) nao alocam por quadro. Estrutural (corpo das funcoes por quadro) + dinamico (contagem
## de Objects e de nos do motor nao muda). Contrato: tests/CONTRATO_luz_dinamica_d144.md.

const FORBIDDEN: String = "\\.new\\(|\\.duplicate\\(|\\.instantiate\\(|(?<!pre)load\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.push_front\\(|\\.insert\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}"
## Funcoes chamadas por quadro, por script (as marcadas "obrigatoria" tem de existir).
const POOL_FRAME_FUNCS: PackedStringArray = ["tick", "light_at", "_physics_process"]
const POOL_FRAME_PREFIXES: PackedStringArray = ["_tick", "_advance", "_apply", "_fade", "_envelope", "_contribution", "_follow_step"]
const FIELD_FRAME_FUNCS: PackedStringArray = ["light_at", "sample", "hero_light_at", "effects_light_at", "sun_light"]
const FIELD_FRAME_PREFIXES: PackedStringArray = ["_contribution", "_falloff", "_effects"]
const LOOPS: int = 240
const QUERIES_PER_LOOP: int = 40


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
				if l.length() - l.lstrip("\t ").length() <= indent:
					break
			var hash_at: int = l.find("#")
			body.append(l.substr(0, hash_at) if hash_at >= 0 else l)
			j += 1
		out[fname] = "\n".join(body)
		i = j
	return out


func _scan(path: String, names: PackedStringArray, prefixes: PackedStringArray, required: PackedStringArray) -> void:
	var s: GDScript = need_script(path)
	if s == null:
		return
	var src: String = s.source_code
	assert_ne(src, "", "%s: sem source_code" % path)
	var funcs: Dictionary = _functions(src)
	for r: String in required:
		assert_true(funcs.has(r), "contrato D-144: %s precisa de %s()" % [path, r])
	var bad: RegEx = RegEx.create_from_string(FORBIDDEN)
	for fname: String in funcs:
		var hot: bool = names.has(fname)
		for pf: String in prefixes:
			if fname.begins_with(pf):
				hot = true
		if not hot:
			continue
		for hit: RegExMatch in bad.search_all(str(funcs[fname])):
			fail_test("%s: %s() aloca por quadro: '%s'" % [path, fname, hit.get_string()])


func test_funcoes_por_quadro_nao_alocam_estrutural() -> void:
	_scan(POOL_SCRIPT, POOL_FRAME_FUNCS, POOL_FRAME_PREFIXES, PackedStringArray(["tick", "light_at"]))
	_scan(FIELD_SCRIPT, FIELD_FRAME_FUNCS, FIELD_FRAME_PREFIXES, PackedStringArray(["light_at", "sample"]))


func test_pool_e_consulta_nao_alocam_dinamico() -> void:
	var p: Resource = params()
	var pool: Node3D = make_pool()
	if p == null or pool == null:
		return
	var f: RefCounted = make_field(pool)
	if f == null:
		return
	f.call(&"bind_hero", make_omni(Vector3(0.0, 2.4, 0.0), 2.0, 10.0))
	var target: Node3D = Node3D.new()
	add_child_autofree(target)
	var ids: PackedStringArray = all_kind_ids()
	# Aquecimento: todos os caminhos uma vez (cria o que for preguicoso, se houver).
	for id: String in ids:
		pool.call(&"flash", StringName(id), Vector3.ZERO)
	var held: OmniLight3D = pool.call(&"follow", &"projectile_hero", target) as OmniLight3D
	pool.call(&"tick", FRAME)
	pool.call(&"release", held)
	step(pool, 2.0)
	f.call(&"sample", Vector3.ONE)
	var objs: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	var nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var children: int = pool.get_child_count()
	var sink: float = 0.0
	for i: int in LOOPS:
		var id: String = ids[i % ids.size()]
		pool.call(&"flash", StringName(id), Vector3(float(i % 7), 0.0, float(i % 5)))
		if i % 11 == 0:
			var l: OmniLight3D = pool.call(&"follow", &"projectile_enemy", target) as OmniLight3D
			pool.call(&"release", l)
		pool.call(&"tick", FRAME)
		for q: int in QUERIES_PER_LOOP:
			sink += float(f.call(&"sample", Vector3(float(q), 0.0, float(i % 9))))
			sink += field_light_at(Vector3(float(q), 0.0, 1.0))
	assert_gt(sink, 0.0, "as consultas devolveram luz")
	assert_eq(Performance.get_monitor(Performance.OBJECT_COUNT), objs, "nenhum Object criado por quadro")
	assert_eq(Performance.get_monitor(Performance.OBJECT_NODE_COUNT), nodes, "nenhum no criado")
	assert_eq(pool.get_child_count(), children)
	assert_lte(int(pool.call(&"get_active_count")), int(pool.call(&"get_capacity")))
