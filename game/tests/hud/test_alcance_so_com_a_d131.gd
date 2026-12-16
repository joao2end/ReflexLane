extends "res://tests/_support/contract_test.gd"
## D-131 (2): o circulo de alcance maximo da heroina (Player/RangeMarker) fica escondido por padrao
## e durante o jogo normal (andar, atacar, habilidades); so aparece com o A armado e some ao
## confirmar o clique (ou cancelar). O anel do attack-move (AttackMoveIndicator) segue como esta
## (tests/hud/test_indicador_attack_move.gd). Sem alocacao por quadro ao alternar (D-002).
## Contrato: tests/CONTRATO_d131_trajeto_alcance.md.
## Leitura: "segurar A" = A armado (D-039: o A arma e fica armado ate o clique, S ou botao direito).

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const MARKER: String = "RangeMarker"
const RING: String = "AttackMoveIndicator"
const TOGGLES: int = 300


func _kiting(elo: String = "ouro", extra: Dictionary = {}) -> Node:
	var cfg: Dictionary = {"elo": elo, "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "pickups": false}
	cfg.merge(extra, true)
	var m: Node = spawn_mode(KITING, cfg)
	if m == null or not need_method(m, "get_player"):
		return null
	return m


func _player(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	if not need_method(p, "is_attack_move_armed"):
		return null
	return p


func _marker(p: Node) -> Node3D:
	var n: Node3D = p.get_node_or_null(MARKER) as Node3D
	if n == null:
		fail_test("contrato: falta Player/%s" % MARKER)
	return n


func _ring(m: Node) -> Node3D:
	var n: Node3D = m.find_child(RING, true, false) as Node3D
	if n == null:
		fail_test("contrato: falta %s" % RING)
	return n


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


func _click(m: Node, world: Vector3, button: MouseButton) -> void:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
		return
	var screen: Vector2 = cam.unproject_position(world)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = screen
		ev.global_position = screen
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


## Monta o modo e devolve [modo, jogador, marcador] (ou [] se faltar algo do contrato).
func _setup(elo: String = "ouro", extra: Dictionary = {}) -> Array:
	var m: Node = _kiting(elo, extra)
	if m == null:
		return []
	await wait_physics_frames(3)
	var p: Node3D = _player(m)
	if p == null:
		return []
	var mk: Node3D = _marker(p)
	if mk == null:
		return []
	return [m, p, mk]


## Confere por `frames` quadros que o marcador fica escondido.
func _hidden_for(mk: Node3D, frames: int, what: String) -> void:
	for i: int in frames:
		await wait_physics_frames(1)
		if mk.is_visible_in_tree():
			fail_test("D-131: o alcance apareceu sem o A (%s, quadro %d)" % [what, i])
			return


func test_escondido_no_inicio_em_todo_elo() -> void:
	for elo: String in ["bronze", "ouro", "desafiante"]:
		var s: Array = await _setup(elo)
		if s.is_empty():
			return
		assert_false(bool(s[1].call(&"is_attack_move_armed")), "%s: sanidade, nada armado" % elo)
		assert_false((s[2] as Node3D).is_visible_in_tree(), "%s: alcance escondido por padrao" % elo)


func test_escondido_andando_atacando_e_usando_habilidades() -> void:
	var s: Array = await _setup("ouro", {"enemies": [[3, 0, 0]], "enemies_passive": true})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Node3D = s[1]
	var mk: Node3D = s[2]
	p.call(&"grant_invulnerability", 1.0e6)
	# Andar (botao direito no chao).
	await _click(m, Vector3(-4, 0, 3), MOUSE_BUTTON_RIGHT)
	await _hidden_for(mk, 40, "andando")
	# Atacar (botao direito no inimigo).
	var enemies: Array = m.call(&"get_enemies") as Array
	var target: Node3D = enemies[0] as Node3D
	await _click(m, target.global_position, MOUSE_BUTTON_RIGHT)
	await _hidden_for(mk, 60, "atacando")
	# Habilidades.
	for key: Key in [KEY_Q, KEY_W, KEY_E, KEY_R]:
		await _key(key)
		await _hidden_for(mk, 10, "habilidade %s" % OS.get_keycode_string(key))
	p.call(&"cast_w")
	p.call(&"cast_e")
	await _hidden_for(mk, 20, "cast_w/cast_e")
	assert_false(bool(p.call(&"is_attack_move_armed")), "sanidade: nada disso arma o attack-move")


func test_a_mostra_o_alcance_e_o_anel_do_attack_move() -> void:
	var s: Array = await _setup()
	if s.is_empty():
		return
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true(bool(s[1].call(&"is_attack_move_armed")), "sanidade: A arma o attack-move (D-039)")
	assert_true((s[2] as Node3D).is_visible_in_tree(), "A armado: o circulo de alcance aparece")
	var ring: Node3D = _ring(s[0])
	if ring != null:
		assert_true(ring.is_visible_in_tree(), "o anel do attack-move continua aparecendo com o A (D-039)")


func test_alcance_mostrado_e_o_alcance_de_ataque() -> void:
	var s: Array = await _setup()
	if s.is_empty():
		return
	await _key(KEY_A)
	await wait_physics_frames(1)
	var mk: MeshInstance3D = s[2] as MeshInstance3D
	assert_not_null(mk, "RangeMarker e uma MeshInstance3D")
	if mk == null or mk.mesh == null:
		return
	var reach: float = float(s[1].call(&"get_attack_range"))
	var box: AABB = mk.mesh.get_aabb()
	assert_almost_eq(box.size.x * 0.5, reach, 0.35, "o circulo mostrado tem o raio do alcance de ataque")


func test_clique_esquerdo_confirma_e_esconde() -> void:
	var s: Array = await _setup()
	if s.is_empty():
		return
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true((s[2] as Node3D).is_visible_in_tree(), "visivel depois do A")
	await _click(s[0], Vector3(3, 0, 0), MOUSE_BUTTON_LEFT)
	await wait_physics_frames(1)
	assert_false(bool(s[1].call(&"is_attack_move_armed")), "sanidade: o clique usou o A")
	assert_false((s[2] as Node3D).is_visible_in_tree(), "o clique de confirmar esconde o alcance")
	await _hidden_for(s[2], 30, "depois de confirmar o attack-move")


func test_clique_direito_e_s_cancelam_e_escondem() -> void:
	var s: Array = await _setup()
	if s.is_empty():
		return
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true((s[2] as Node3D).is_visible_in_tree(), "visivel depois do A")
	await _click(s[0], Vector3(-2, 0, 0), MOUSE_BUTTON_RIGHT)
	await wait_physics_frames(1)
	assert_false((s[2] as Node3D).is_visible_in_tree(), "clique direito cancela o A: alcance some")
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true((s[2] as Node3D).is_visible_in_tree(), "de novo visivel com o A")
	await _key(KEY_S)
	await wait_physics_frames(1)
	assert_false(bool(s[1].call(&"is_attack_move_armed")), "sanidade: S desarma (D-033)")
	assert_false((s[2] as Node3D).is_visible_in_tree(), "S para tudo: alcance some")


func test_o_alcance_acompanha_o_armado_em_varios_ciclos() -> void:
	var s: Array = await _setup()
	if s.is_empty():
		return
	for i: int in 3:
		await _key(KEY_A)
		await wait_physics_frames(1)
		assert_true((s[2] as Node3D).is_visible_in_tree(), "ciclo %d: A mostra" % i)
		await _click(s[0], Vector3(2 + i, 0, 1), MOUSE_BUTTON_LEFT)
		await wait_physics_frames(1)
		assert_false((s[2] as Node3D).is_visible_in_tree(), "ciclo %d: clique esconde" % i)


func test_sem_indicadores_do_modo_o_alcance_nao_aparece_nem_com_o_a() -> void:
	var s: Array = await _setup()
	if s.is_empty():
		return
	s[1].set(&"show_range_indicators", false)
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_false((s[2] as Node3D).is_visible_in_tree(), "show_range_indicators = false (D-083) vence o A")


func test_alternar_o_a_nao_aloca_por_quadro() -> void:
	var s: Array = await _setup()
	if s.is_empty():
		return
	var p: Node3D = s[1]
	var mk: MeshInstance3D = s[2] as MeshInstance3D
	# Deixa o preparo do mundo (thread) terminar: so entao a contagem de objetos fica estavel.
	await wait_physics_frames(120)
	var mesh_id: int = mk.mesh.get_instance_id() if mk.mesh != null else 0
	var mat_id: int = mk.material_override.get_instance_id() if mk.material_override != null else 0
	# Armar e desarmar pelo proprio estado do jogador (o setter e o que mostra/esconde).
	p.set(&"_attack_move_armed", true)
	p.set(&"_attack_move_armed", false)
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	var mismatches: int = 0
	for i: int in TOGGLES:
		p.set(&"_attack_move_armed", i % 2 == 0)
		if mk.is_visible_in_tree() != (i % 2 == 0):
			mismatches += 1
	p.set(&"_attack_move_armed", false)
	var after: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	assert_eq(mismatches, 0, "o marcador segue o estado armado em toda alternancia")
	assert_eq(int(after - before), 0, "alternar o alcance nao cria objetos (D-002)")
	var mesh_now: int = mk.mesh.get_instance_id() if mk.mesh != null else 0
	var mat_now: int = mk.material_override.get_instance_id() if mk.material_override != null else 0
	assert_eq(mesh_now, mesh_id, "a malha do marcador nao e recriada ao alternar")
	assert_eq(mat_now, mat_id, "o material do marcador nao e recriado ao alternar")
	assert_not_null(mk.material_override, "o marcador mantem o material (leitura de cor, D-104/dia e noite)")
