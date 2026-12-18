extends "res://tests/_support/contract_test.gd"
## D-141 e o balanceamento por robos (D-055/D-136): a ocultacao pela luz e so apresentacao. Os
## robos e a IA dos inimigos nunca leem a visibilidade (nem o `visible` da nevoa), a lista de alvos
## da heroina nao muda, e uma partida passo a passo (BalanceRunner: modo desligado, _physics_process
## chamado a mao) nao gasta nada com ela. Leve: nao roda a suite de balanceamento.
## Contrato: tests/CONTRATO_ocultacao_luz_d141.md.

const OL = preload("res://tests/_support/ocultacao_luz.gd")
const DN = preload("res://tests/_support/dia_noite.gd")

const SIM_DIR: String = "res://src/sim/"
## Logica de jogo que decide ataques, movimento e alvos (nao pode ler a ocultacao).
const AI_FILES: PackedStringArray = [
	"res://src/modes/kiting/kiting_enemy.gd", "res://src/modes/kiting/kiting_shooter.gd",
	"res://src/modes/kiting/kiting_goo_thrower.gd", "res://src/modes/kiting/kiting_stunner.gd",
	"res://src/modes/kiting/kiting_run.gd", "res://src/core/player.gd",
]
## O que a IA/robos nao podem ler (API da ocultacao).
const CONCEALMENT_TOKENS: PackedStringArray = [
	"get_light_concealment", "get_light_registry", "OcultacaoLuz", "get_target_visibility",
	"get_visibility(", "get_light_level_at", "get_zone(", "luz_visibilidade", "LightConcealment", "LightRegistry",
]
## Os robos tambem nao leem a apresentacao da nevoa nem a transparencia.
const SIM_EXTRA_TOKENS: PackedStringArray = [".visible", "is_visible_in_tree", "transparency"]
const MAP_SEED: int = 1001
const STEPS: int = 30
const FRAME: float = 1.0 / 60.0


func _sources(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return out
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + f)
	return out


func _hits(path: String, tokens: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	var text: String = FileAccess.get_file_as_string(path)
	for line: String in text.split("\n"):
		var code: String = line.strip_edges()
		if code.begins_with("#"):
			continue
		var hash_at: int = code.find("#")
		if hash_at >= 0:
			code = code.substr(0, hash_at)
		for t: String in tokens:
			if code.contains(t):
				out.append("%s: %s" % [path.get_file(), line.strip_edges()])
	return out


func test_robos_nao_leem_visibilidade() -> void:
	var files: PackedStringArray = _sources(SIM_DIR)
	assert_gt(files.size(), 0, "(ha robos em %s)" % SIM_DIR)
	var tokens: PackedStringArray = CONCEALMENT_TOKENS.duplicate()
	tokens.append_array(SIM_EXTRA_TOKENS)
	var bad: PackedStringArray = []
	for f: String in files:
		bad.append_array(_hits(f, tokens))
	assert_true(bad.is_empty(), "os robos de balanceamento nao leem visibilidade/luz/nevoa:\n%s" % "\n".join(bad))


func test_ia_nao_le_a_ocultacao() -> void:
	var bad: PackedStringArray = []
	for f: String in AI_FILES:
		if not FileAccess.file_exists(f):
			continue
		bad.append_array(_hits(f, CONCEALMENT_TOKENS))
	assert_true(bad.is_empty(), "IA dos inimigos e da heroina nao le a ocultacao (so apresentacao):\n%s" % "\n".join(bad))


func _mode() -> Node:
	var m: Node = spawn_mode(OL.SCENE, {"elo": "bronze", "player_pos": [0, 0, 0],
		"enemies": [[-9, 0, -9]], "enemies_passive": true, "map_seed": MAP_SEED, "pickups": false})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await wait_physics_frames(3)
	return m


func test_inimigo_no_escuro_continua_alvo() -> void:
	var m: Node = await _mode()
	if m == null or not need_method(m, "get_light_concealment"):
		return
	var s: Node = m.call(&"get_light_concealment") as Node
	if s == null or not need_method(s, "refresh"):
		fail_test("contrato: no %s" % OL.NODE_NAME)
		return
	var dn: Node = m.call(&"get_day_night") as Node
	dn.call(&"set_match_time", DN.mid_of(DN.params(), DN.PHASE_NIGHT))
	await wait_physics_frames(1)
	s.call(&"refresh")
	var e: Node = (m.call(&"get_enemies") as Array)[0]
	var p: Node = m.call(&"get_player") as Node
	assert_true((p.get("targets") as Array).has(e), "inimigo no escuro continua na lista de alvos (A + clique, D-053)")
	assert_true(bool(e.get("active")), "e continua ativo")


func test_simulacao_passo_a_passo_nao_gasta_com_a_ocultacao() -> void:
	var m: Node = await _mode()
	if m == null or not need_method(m, "get_light_concealment"):
		return
	var s: Node = m.call(&"get_light_concealment") as Node
	if s == null:
		fail_test("contrato: no %s" % OL.NODE_NAME)
		return
	for meth: String in ["refresh", "get_visibility", "get_target_visibility"]:
		if not need_method(s, meth):
			return
	var dn: Node = m.call(&"get_day_night") as Node
	dn.call(&"set_match_time", DN.mid_of(DN.params(), DN.PHASE_DAY))
	await wait_physics_frames(1)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0]
	var h: Vector3 = (m.call(&"get_player") as Node3D).global_position
	e.global_position = h + Vector3(1.5, 0.0, 0.0)
	s.call(&"refresh")
	var v0: float = float(s.call(&"get_visibility", e))
	# Como o BalanceRunner: modo desligado e _physics_process chamado a mao.
	m.process_mode = Node.PROCESS_MODE_DISABLED
	dn.call(&"set_match_time", DN.mid_of(DN.params(), DN.PHASE_NIGHT))
	e.global_position = h + Vector3(40.0, 0.0, 0.0)
	for k: int in STEPS:
		if s.has_method(&"_physics_process"):
			s.call(&"_physics_process", FRAME)
	assert_almost_eq(float(s.call(&"get_visibility", e)), v0, 0.0001,
		"passo a passo (can_process() falso) a ocultacao nao trabalha (como a nevoa, D-075)")
	m.process_mode = Node.PROCESS_MODE_INHERIT
