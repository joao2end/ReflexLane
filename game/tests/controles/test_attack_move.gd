extends "res://tests/_support/contract_test.gd"
## D-004 + D-039 + D-053: attack-move do LoL com a tecla A.
##   A arma o attack-move; o clique esquerdo seguinte ataca o inimigo mais proximo do ponto
##   clicado, a qualquer distancia (D-053). Sem nenhum inimigo vivo, anda ate o ponto.
##   Clique direito depois do A cancela (vira movimento normal). Clique esquerdo sem A nao ataca.
## Input real: tecla A fisica e cliques do mouse convertidos pela camera ativa.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"


func _mode(enemies: Array) -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": enemies, "enemies_passive": true})
	if m == null or not need_method(m, "get_player") or not need_method(m, "get_enemies"):
		return null
	return m


func _enemy(m: Node, i: int) -> Node3D:
	var es: Array = m.call(&"get_enemies") as Array
	if es.size() <= i:
		fail_test("esperava pelo menos %d inimigos" % (i + 1))
		return null
	var e: Node3D = es[i] as Node3D
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	return e


func _record(e: Node) -> Array[float]:
	var out: Array[float] = []
	e.connect(&"damaged", func(amount: float, by_player: bool) -> void:
		if by_player:
			out.append(amount))
	return out


func _key_a() -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_A
		ev.keycode = KEY_A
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


func test_a_mais_clique_perto_do_inimigo_ataca_ele() -> void:
	var m: Node = _mode([[4, 0, 0]])
	if m == null:
		return
	var e: Node3D = _enemy(m, 0)
	if e == null:
		return
	var hits: Array[float] = _record(e)
	await wait_physics_frames(3)
	await _key_a()
	await _click(m, Vector3(4.4, 0, 0.3), MOUSE_BUTTON_LEFT)
	await wait_until(func() -> bool: return hits.size() >= 1, 5.0)
	assert_gte(hits.size(), 1, "A + clique perto do inimigo deveria atacar")


func test_a_escolhe_o_inimigo_mais_perto_do_clique() -> void:
	var m: Node = _mode([[2, 0, 0], [0, 0, 5]])
	if m == null:
		return
	var near_player: Node3D = _enemy(m, 0)
	var near_click: Node3D = _enemy(m, 1)
	if near_player == null or near_click == null:
		return
	var h1: Array[float] = _record(near_player)
	var h2: Array[float] = _record(near_click)
	await wait_physics_frames(3)
	await _key_a()
	await _click(m, Vector3(0.3, 0, 4.7), MOUSE_BUTTON_LEFT)
	await wait_until(func() -> bool: return h2.size() >= 1, 6.0)
	assert_gte(h2.size(), 1, "deveria atacar o inimigo mais perto do clique")
	assert_eq(h1.size(), 0, "nao deveria atacar o inimigo mais perto do jogador")


func test_a_no_chao_anda_e_ataca_quem_entra_no_alcance() -> void:
	var m: Node = _mode([[5, 0, 1]])
	if m == null:
		return
	var e: Node3D = _enemy(m, 0)
	if e == null:
		return
	var hits: Array[float] = _record(e)
	await wait_physics_frames(3)
	await _key_a()
	await _click(m, Vector3(10, 0, 1.5), MOUSE_BUTTON_LEFT)
	await wait_until(func() -> bool: return hits.size() >= 1, 6.0)
	assert_gte(hits.size(), 1, "no caminho, o inimigo entrou no alcance e deveria ser atacado")


func test_d053_clique_longe_de_todos_ataca_o_mais_proximo_do_clique() -> void:
	var m: Node = _mode([[2, 0, 0], [0, 0, 8]])
	if m == null:
		return
	var a: Node3D = _enemy(m, 0)
	var b: Node3D = _enemy(m, 1)
	if a == null or b == null:
		return
	var ha: Array[float] = _record(a)
	var hb: Array[float] = _record(b)
	await wait_physics_frames(3)
	await _key_a()
	# (0,0,4.5): 3.5 m de B e ~4.9 m de A, longe dos dois
	await _click(m, Vector3(0, 0, 4.5), MOUSE_BUTTON_LEFT)
	await wait_until(func() -> bool: return hb.size() >= 1, 8.0)
	assert_gte(hb.size(), 1, "D-053: ataca o inimigo mais proximo do clique, mesmo longe")
	assert_eq(ha.size(), 0)


func test_a_sem_nenhum_inimigo_so_anda() -> void:
	# D-077: Reflexo sem skills (antes era o Farm sem waves): nenhum alvo na arena.
	var m: Node = spawn_mode("res://src/modes/reflexo/reflexo_mode.tscn", {"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 999, "augments": "off"})
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	if p == null:
		return
	await wait_physics_frames(3)
	var start: Vector3 = p.global_position
	var target: Vector3 = start + Vector3(3, 0, 0)
	await _key_a()
	await _click(m, target, MOUSE_BUTTON_LEFT)
	await wait_seconds(3.0)
	assert_almost_eq(p.global_position.distance_to(target), 0.0, 0.5, "sem inimigos, A + clique anda ate o ponto")


func test_clique_esquerdo_sem_a_nao_ataca() -> void:
	var m: Node = _mode([[3, 0, 0]])
	if m == null:
		return
	var e: Node3D = _enemy(m, 0)
	if e == null:
		return
	var hits: Array[float] = _record(e)
	await wait_physics_frames(3)
	await _click(m, Vector3(3, 0, 0), MOUSE_BUTTON_LEFT)
	await wait_seconds(2.0)
	assert_eq(hits.size(), 0, "clique esquerdo sozinho e selecao, nao ataque")


func test_clique_direito_depois_do_a_cancela() -> void:
	var m: Node = _mode([[3, 0, 0]])
	if m == null:
		return
	var e: Node3D = _enemy(m, 0)
	if e == null:
		return
	var hits: Array[float] = _record(e)
	await wait_physics_frames(3)
	await _key_a()
	await _click(m, Vector3(-2, 0, 0), MOUSE_BUTTON_RIGHT)
	await _click(m, Vector3(3, 0, 0), MOUSE_BUTTON_LEFT)
	await wait_seconds(2.0)
	assert_eq(hits.size(), 0, "o A foi cancelado pelo clique direito")


func test_kite_a_clique_e_depois_recuar() -> void:
	var m: Node = _mode([[3, 0, 0]])
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var e: Node3D = _enemy(m, 0)
	if p == null or e == null:
		return
	var hits: Array[float] = _record(e)
	await wait_physics_frames(3)
	await _key_a()
	await _click(m, Vector3(3, 0, 0), MOUSE_BUTTON_LEFT)
	await wait_until(func() -> bool: return hits.size() >= 1, 5.0)
	assert_gte(hits.size(), 1)
	var d0: float = p.global_position.distance_to(e.global_position)
	await _click(m, Vector3(-6, 0, 0), MOUSE_BUTTON_RIGHT)
	await wait_seconds(0.8)
	assert_gt(p.global_position.distance_to(e.global_position), d0 + 1.0, "depois do ataque, o clique direito recua (stutter-step)")
	await _key_a()
	await _click(m, e.global_position, MOUSE_BUTTON_LEFT)
	await wait_until(func() -> bool: return hits.size() >= 2, 5.0)
	assert_gte(hits.size(), 2, "A + clique de novo volta a atacar")
