extends "res://tests/_support/levas_d109.gd"
## D-109 + D-002: as levas, o movimento com aceleracao/inclinacao, o pendulo do gancho, o embalo
## da investida e as reacoes dos obstaculos nao alocam por quadro. Estrutural (mesma regex de
## test_projeteis_sem_alocacao.gd) nas funcoes por quadro dos scripts envolvidos + dinamico com as
## levas ligadas. Contrato: tests/CONTRATO_levas_reflexo.md.

const ALLOC: GDScript = preload("res://tests/perf/test_projeteis_sem_alocacao.gd")
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_physics_process", "_process", "tick", "_tick", "update", "_update", "advance", "_advance",
	"_player_physics", "_slide", "_step", "_place_on_hook", "_swing", "_carry", "_stagger", "_fall",
	"_wave", "_lean",
]
const SOURCES: PackedStringArray = [
	"res://src/core/player.gd", "res://src/modes/reflexo/reflexo_terrain.gd",
	"res://src/modes/reflexo/reflexo_mode.gd", "res://src/core/unit_model.gd", "res://src/core/levas_reflexo.gd",
]
## Log.event(...) com dicionario literal e permitido (o log ja e assim).
const LOG_CALL: String = "Log\\.event\\([^\\n]*"


static func _per_frame(fname: String) -> bool:
	for p: String in PER_FRAME_PREFIXES:
		if fname.begins_with(p):
			return true
	return false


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


func test_d109_funcoes_por_quadro_sem_alocacao() -> void:
	assert_true(ResourceLoader.exists("res://src/core/levas_reflexo.gd"), "contrato D-109: script das levas res://src/core/levas_reflexo.gd")
	var bad: RegEx = RegEx.create_from_string(ALLOC.FORBIDDEN)
	var log_re: RegEx = RegEx.create_from_string(LOG_CALL)
	var problems: PackedStringArray = PackedStringArray()
	for path: String in SOURCES:
		if not ResourceLoader.exists(path):
			continue
		var s: GDScript = load(path) as GDScript
		var funcs: Dictionary = _functions(s.source_code)
		for fname: String in funcs:
			if not _per_frame(fname):
				continue
			var body_src: String = log_re.sub(str(funcs[fname]), "", true)
			var mm: RegExMatch = bad.search(body_src)
			if mm != null:
				problems.append("%s: %s() (%s)" % [path.get_file(), fname, mm.get_string()])
	assert_true(problems.is_empty(), "D-002/D-109: aloca por quadro: %s" % ", ".join(problems))


func test_d109_levas_e_movimento_nao_crescem_objects() -> void:
	var m: Node = await wave_mode({"elo": "diamante", "spawn": "manual", "wave_start": 3, "seed": 8})
	if m == null:
		return
	var p: Player = player(m)
	await wait_physics_frames(frames_of(g("first_spawn_seconds") + 2.0))
	m.call(&"add_ring", at(m, -6.0, 0.0) + Vector3.UP * (g("ring_height_min") + 0.3))
	## Aquecimento de tudo uma vez (pulo, gancho, investida).
	p.command_move(p.global_position + at(m, -3.0, 2.0))
	await tick_frames(20)
	p.call(&"cast_space_jump")
	await tick_frames(60)
	p.call(&"cast_r")
	await tick_frames(frames_of(kv("r_hook_pull_seconds") + kv("r_hook_hang_seconds")) + 40)
	p.call(&"cast_e_dash", p.global_position + at(m, -5.0, 0.0))
	await tick_frames(30)
	var obj0: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes0: int = count_nodes(m)
	var hi: int = obj0
	for i: int in 300:
		if i % 60 == 0:
			p.command_move(p.global_position + at(m, -2.0, 2.5 if (i / 60) % 2 == 0 else -2.5))
		if i == 90:
			p.call(&"cast_space_jump")
		if i == 200:
			p.call(&"cast_e_dash", p.global_position + at(m, -5.0, 0.0))
		await tick_frames(1)
		hi = maxi(hi, int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	assert_lte(hi, obj0, "Objects nao crescem com levas e movimento (base %d, pico %d)" % [obj0, hi])
	assert_eq(count_nodes(m), nodes0, "nos do modo nao crescem")
