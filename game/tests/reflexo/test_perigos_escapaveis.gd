extends "res://tests/_support/contract_test.gd"
## D-064 (bug "circulo grande demais"): todo perigo do Reflexo e escapavel SO ANDANDO por
## quem reage com o tempo de reacao tipico do elo (D-055: ferro 450 ms ... desafiante 140 ms).
## Regra (com 15% de folga), para todo elo e todo tipo registrado em ReflexoSkill.TYPES:
##     velocidade * (tempo_disponivel - reacao) * 0.85 >= raio_de_contato + corpo
## Pior caso: o jogador no centro do perigo (a mira automatica permite centro/linha em cima
## dele). Detalhes e tabela por tipo: tests/CONTRATO_perigos_reflexo.md e
## tests/_support/perigos_reflexo.gd. Os testes leem os dados, nunca fixam balanceamento.

const Perigos = preload("res://tests/_support/perigos_reflexo.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const MODE_METHODS: PackedStringArray = ["get_player", "fire_skill", "get_stats", "get_active_skills"]
const RESOLVE_MARGIN: float = 2.0
## Para onde o robo anda: bem longe, perpendicular ao perigo.
const FAR: float = 30.0


func before_each() -> void:
	super()
	Log.clear_buffer()


func _body() -> float:
	return Player.BODY_RADIUS


func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _data_ok() -> bool:
	if not ResourceLoader.exists(Perigos.DATA):
		fail_test("contrato: falta %s" % Perigos.DATA)
		return false
	if is_nan(Perigos.spawn_distance()):
		fail_test("contrato: reflexo_mode.gd precisa da constante SPAWN_DISTANCE (distancia da origem na mira automatica)")
		return false
	return true


## Confere a regra de escape de `type` em todos os elos; junta as falhas numa mensagem.
func _check_type(type: String) -> void:
	if not _data_ok():
		return
	var rule: Dictionary = Perigos.RULES.get(type, {}) as Dictionary
	assert_false(rule.is_empty(), "contrato: o tipo %s precisa de regra de escape" % type)
	if rule.is_empty():
		return
	for elo: String in Rules.ELOS:
		var need: float = Perigos.need(type, elo, _body())
		var budget: float = Perigos.escape_budget(type, elo, _body())
		if is_nan(need) or is_nan(budget):
			fail_test("contrato: reflexo.tres/%s sem os campos de %s (%s)" % [elo, type, str(rule)])
			continue
		assert_true(budget >= need, "D-064 escapavel andando: " + Perigos.describe(type, elo, _body()))


# --- regra nos dados ------------------------------------------------------------------

func test_todo_tipo_registrado_tem_regra_de_escape() -> void:
	var types: PackedStringArray = Perigos.registered_types()
	assert_false(types.is_empty(), "contrato: ReflexoSkill.TYPES lista os tipos de perigo")
	for t: String in types:
		assert_true(Perigos.RULES.has(t),
			"tipo %s registrado sem regra de escape em tests/_support/perigos_reflexo.gd (testador adiciona)" % t)


func test_tabela_de_reacao_cobre_todos_os_elos() -> void:
	for elo: String in Rules.ELOS:
		assert_true(Perigos.REACTION_S.has(elo), "D-055: reacao tipica de %s" % elo)


func test_circulo_escapavel_andando_com_reacao_do_elo() -> void:
	_check_type("circle")


func test_skillshot_escapavel_andando_com_reacao_do_elo() -> void:
	_check_type("skillshot")


func test_avanco_escapavel_andando_com_reacao_do_elo() -> void:
	_check_type("dash")


func test_leque_escapavel_andando_com_reacao_do_elo() -> void:
	## D-064, perigo 2: pior caso = em cima de um disparo; sai do corredor dele para a brecha.
	assert_true(Perigos.registered_types().has("leque"), "ReflexoSkill.TYPES inclui \"leque\"")
	_check_type("leque")


func test_orbe_escapavel_andando_com_reacao_do_elo() -> void:
	## D-064, perigo 3: orbe largo e lento; anda de lado orbe_radius + corpo antes do contato.
	assert_true(Perigos.registered_types().has("orbe"), "ReflexoSkill.TYPES inclui \"orbe\"")
	_check_type("orbe")


func test_anel_escapavel_andando_com_reacao_do_elo() -> void:
	## D-064, perigo 4: anel em expansao; do centro, sai do raio final andando reto para fora
	## antes de a borda chegar a anel_max_radius (aviso + expansao).
	assert_true(Perigos.registered_types().has("anel"), "ReflexoSkill.TYPES inclui \"anel\"")
	_check_type("anel")


func test_cone_escapavel_andando_com_reacao_do_elo() -> void:
	## D-064, perigo 5: varredura em cone; do eixo a CONE_ORIGIN_DISTANCE do vertice, sai de
	## lado (d * tan(meia) + corpo / cos(meia)) ou para tras do alcance, o que for mais curto.
	assert_true(Perigos.registered_types().has("cone"), "ReflexoSkill.TYPES inclui \"cone\"")
	if is_nan(Perigos.cone_origin_distance()):
		fail_test("contrato: reflexo_mode.gd precisa da constante CONE_ORIGIN_DISTANCE")
		return
	_check_type("cone")


func test_bumerangue_escapavel_andando_com_reacao_do_elo() -> void:
	## D-064, perigo 6: bumerangue; na ida, sai de lado largura/2 + corpo antes de a frente chegar.
	assert_true(Perigos.registered_types().has("bumerangue"), "ReflexoSkill.TYPES inclui \"bumerangue\"")
	_check_type("bumerangue")


func test_volta_do_bumerangue_escapavel_andando_com_reacao_do_elo() -> void:
	## D-064, perigo 6: quem entra na linha (a SPAWN_DISTANCE da origem) logo depois da ida ainda
	## sai de lado antes da volta: velocidade * (folga_da_volta - reacao) * 0.85 >= largura/2 + corpo.
	if not _data_ok():
		return
	for elo: String in Rules.ELOS:
		var need: float = Perigos.need("bumerangue", elo, _body())
		var budget: float = Perigos.bumerangue_return_budget(elo, _body())
		if is_nan(need) or is_nan(budget):
			fail_test("contrato: reflexo.tres/%s sem os campos do bumerangue" % elo)
			continue
		assert_true(budget >= need, "D-064 volta do bumerangue escapavel: %s precisa andar %.2f m, da para andar %.2f m (folga da volta %.3f s, reacao %.3f s)" % [
			elo, need, budget, Perigos.bumerangue_return_gap(elo, _body(), Perigos.spawn_distance()),
			float(Perigos.REACTION_S[elo])])


func test_todo_tipo_registrado_escapavel_andando() -> void:
	for t: String in Perigos.registered_types():
		if Perigos.RULES.has(t):
			_check_type(t)


func test_mira_automatica_do_circulo_cabe_na_regra() -> void:
	## O pior caso do circulo e o jogador no centro (deslocamento 0 e permitido): a regra usa
	## raio + corpo. O deslocamento maximo da mira continua menor que o raio (o circulo cobre o jogador).
	var frac: Variant = Perigos.script_const(Perigos.MODE_SCRIPT, "CIRCLE_OFFSET_FRACTION")
	if frac == null:
		fail_test("contrato: reflexo_mode.gd precisa da constante CIRCLE_OFFSET_FRACTION")
		return
	assert_between(float(frac), 0.0, 1.0, "o circulo automatico sempre cobre o jogador no aviso")


# --- robo de ponta a ponta ---------------------------------------------------------------

func _mode(elo: String) -> Node:
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not need_method(root, "scenario_setup") or not need_prop(root, "auto_navigate"):
		root.free()
		return null
	root.set("auto_navigate", false)
	root.call(&"scenario_setup", {"elo": elo, "spawn": "manual", "player_pos": [0, 0, 0], "augments": "off"})
	add_child_autofree(root)
	for meth: String in MODE_METHODS:
		if not need_method(root, meth):
			return null
	await wait_physics_frames(2)
	return root


func _resolved(m: Node) -> int:
	var s: Dictionary = m.call(&"get_stats") as Dictionary
	return int(s.get("dodged", 0)) + int(s.get("hit", 0))


## Robo: espera a reacao tipica do elo (em frames de fisica) e anda reto para `goal`.
## Devolve as estatisticas depois da resolucao.
func _bot(m: Node, elo: String, type: String, from: Vector3, to: Vector3, goal: Vector3, wait_s: float) -> Dictionary:
	var p: Node3D = m.call(&"get_player") as Node3D
	if p == null or not need_method(p, "command_move"):
		return {}
	var id: int = int(m.call(&"fire_skill", type, from, to))
	assert_true(id >= 0, "%s disparado" % type)
	var react: int = int(ceil(float(Perigos.REACTION_S[elo]) * _tps()))
	await wait_physics_frames(react)
	p.call(&"command_move", goal)
	await wait_until(func() -> bool: return _resolved(m) >= 1, wait_s + RESOLVE_MARGIN)
	await wait_physics_frames(2)
	return m.call(&"get_stats") as Dictionary


func _bot_circle(elo: String) -> void:
	if not _data_ok():
		return
	var m: Node = await _mode(elo)
	if m == null:
		return
	## Pior caso: centro em cima do jogador.
	var s: Dictionary = await _bot(m, elo, "circle", Vector3(10, 0, 0), Vector3.ZERO, Vector3(FAR, 0, 0),
		Perigos.field(elo, "circle_warn"))
	assert_eq(int(s.get("dodged", -1)), 1, "%s: robo com reacao de %d ms sai do circulo andando (%s)" % [
		elo, roundi(float(Perigos.REACTION_S[elo]) * 1000.0), Perigos.describe("circle", elo, _body())])
	assert_eq(int(s.get("hit", -1)), 0)


func _bot_line(elo: String, type: String) -> void:
	if not _data_ok():
		return
	var m: Node = await _mode(elo)
	if m == null:
		return
	## Pior caso da mira automatica: linha centrada no jogador, saindo a SPAWN_DISTANCE dele.
	var d: float = Perigos.spawn_distance()
	var from: Vector3 = Vector3(0, 0, d)
	var to: Vector3 = Vector3(0, 0, -6.0)
	var wait_s: float = Perigos.field(elo, type + "_warn") + from.distance_to(to) / Perigos.field(elo, type + "_speed")
	var s: Dictionary = await _bot(m, elo, type, from, to, Vector3(FAR, 0, 0), wait_s)
	assert_eq(int(s.get("dodged", -1)), 1, "%s: robo com reacao de %d ms sai da linha do %s andando (%s)" % [
		elo, roundi(float(Perigos.REACTION_S[elo]) * 1000.0), type, Perigos.describe(type, elo, _body())])
	assert_eq(int(s.get("hit", -1)), 0)


func test_robo_escapa_do_circulo_no_ferro() -> void:
	await _bot_circle("ferro")


func test_robo_escapa_do_circulo_no_ouro() -> void:
	await _bot_circle("ouro")


func test_robo_escapa_do_circulo_no_desafiante() -> void:
	await _bot_circle("desafiante")


func test_robo_escapa_do_skillshot_no_ferro() -> void:
	await _bot_line("ferro", "skillshot")


func test_robo_escapa_do_skillshot_no_ouro() -> void:
	await _bot_line("ouro", "skillshot")


func test_robo_escapa_do_skillshot_no_desafiante() -> void:
	await _bot_line("desafiante", "skillshot")


func test_robo_escapa_do_avanco_no_ferro() -> void:
	await _bot_line("ferro", "dash")


func test_robo_escapa_do_avanco_no_ouro() -> void:
	await _bot_line("ouro", "dash")


func test_robo_escapa_do_avanco_no_desafiante() -> void:
	await _bot_line("desafiante", "dash")
