extends "res://tests/_support/contract_test.gd"
## D-138 + D-002: a logica das formacoes (movimento, carga, investida, canalizacao, telegrafias)
## roda todo quadro SEM alocar, no mesmo padrao dos testes do chefe e dos projeteis:
## 1) Estrutural: nos scripts de formacao (arquivos de game/src/ com "formation" ou "formac" no
##    nome) e na cadeia de scripts dos inimigos em formacao, as funcoes chamadas por quadro (nome
##    comecando com _process, _physics_process, tick, _tick, update, _update, follow, _follow,
##    advance, _advance) nao contem .new( .duplicate( .instantiate( load( construtor de
##    Array/Packed*Array .append( .push_*( .insert( .resize( nem literais [] / {}.
## 2) Dinamico: com o cerco fechando e a ponta da cunha carregando/investindo (telegrafia
##    visivel), nenhum no novo no modo em 60 quadros (telegrafias montadas antes, em pool).
## Contrato: tests/CONTRATO_formacoes_d138.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SRC_ROOT: String = "res://src"
const NAME_MARKERS: PackedStringArray = ["formation", "formac"]
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "follow", "_follow",
	"advance", "_advance",
]
const FORBIDDEN: String = "\\.new\\(|\\.duplicate\\(|\\.instantiate\\(|(?<!pre)load\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.push_front\\(|\\.insert\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}"
const DYN_FRAMES: int = 60


func _mode(cfg: Dictionary) -> Node:
	var full: Dictionary = {"level": "medio", "elo": "ouro", "player_pos": [0, 0, 0], "map_seed": 1001,
		"pickups": false, "enemies_passive": false}
	full.merge(cfg, true)
	var m: Node = spawn_mode(SCENE, full)
	if m != null and "auto_navigate" in m:
		m.set("auto_navigate", false)
	return m


## Arquivos .gd de game/src com "formation"/"formac" no nome.
func _formation_scripts(dir: String, out: PackedStringArray) -> void:
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return
	for f: String in d.get_files():
		if not f.ends_with(".gd"):
			continue
		for mk: String in NAME_MARKERS:
			if f.to_lower().contains(mk):
				out.append(dir.path_join(f))
				break
	for sub: String in d.get_directories():
		_formation_scripts(dir.path_join(sub), out)


static func _functions(source: String) -> Dictionary:
	var out: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("^(\\s*)(static\\s+)?func\\s+(\\w+)")
	var lines: PackedStringArray = source.split("\n")
	var i: int = 0
	while i < lines.size():
		var mt: RegExMatch = re.search(lines[i])
		if mt == null:
			i += 1
			continue
		var indent: int = mt.get_string(1).length()
		var fname: String = mt.get_string(3)
		var body: PackedStringArray = PackedStringArray()
		var j: int = i + 1
		while j < lines.size():
			var l: String = lines[j]
			var stripped: String = l.strip_edges()
			if stripped != "" and not stripped.begins_with("#"):
				var ind: int = l.length() - l.lstrip("\t ").length()
				if ind <= indent:
					break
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


func _scan(scripts: Dictionary) -> PackedStringArray:
	var bad: RegEx = RegEx.create_from_string(FORBIDDEN)
	var problems: PackedStringArray = PackedStringArray()
	for s: GDScript in scripts:
		var funcs: Dictionary = _functions(s.source_code)
		for fname: String in funcs:
			if not _per_frame(fname):
				continue
			for hit: RegExMatch in bad.search_all(str(funcs[fname])):
				problems.append("%s: %s() aloca por quadro: '%s'" % [scripts[s], fname, hit.get_string()])
	return problems


func test_scripts_de_formacao_nao_alocam_por_quadro() -> void:
	var paths: PackedStringArray = PackedStringArray()
	_formation_scripts(SRC_ROOT, paths)
	assert_gt(paths.size(), 0, "contrato: a logica das formacoes vive em game/src/**/*formation*.gd (ou *formac*)")
	var scripts: Dictionary = {}
	for p: String in paths:
		var s: GDScript = load(p) as GDScript
		if s != null:
			scripts[s] = p
	# Cadeia dos inimigos que andam em formacao (KitingEnemy, KitingShooter, Unit...).
	var m: Node = _mode({"formation": "barreira", "submode": "misto", "phase": 5})
	if m != null:
		await get_tree().physics_frame
		for e: Variant in (m.call(&"get_enemies") as Array):
			var s: GDScript = (e as Object).get_script() as GDScript
			while s != null:
				if not s.resource_path.begins_with("res://addons/"):
					scripts[s] = s.resource_path
				s = s.get_base_script()
	var problems: PackedStringArray = _scan(scripts)
	assert_eq(problems.size(), 0, "alocacao por quadro nas formacoes:\n  %s" % "\n  ".join(problems))


func test_formacoes_em_movimento_nao_criam_nos() -> void:
	for c: Dictionary in [
			{"formation": "cerco", "submode": "melee", "phase": 5},
			{"formation": "cunha", "submode": "melee", "phase": 1, "enemies": [{"pos": [0, 0, 4], "type": "melee"}]},
	]:
		var m: Node = _mode(c)
		if m == null:
			return
		if not need_method(m, "get_formation_id"):
			return
		(m.call(&"get_player") as Node).call(&"grant_invulnerability", 1.0e6)
		for i: int in 3:
			await get_tree().physics_frame
		var count0: int = m.find_children("*", "", true, false).size()
		for i: int in DYN_FRAMES:
			await get_tree().physics_frame
		assert_eq(m.find_children("*", "", true, false).size(), count0,
			"%s: nenhum no criado por quadro com a formacao andando (telegrafias em pool)" % c["formation"])
		m.queue_free()
		await get_tree().physics_frame
