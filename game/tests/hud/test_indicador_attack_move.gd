extends "res://tests/_support/contract_test.gd"
## D-039: enquanto o attack-move esta armado (A apertado, esperando o clique), o jogo mostra um
## indicador visual. Contrato (ver tests/CONTRATO_barras_indicador.md): existe um no chamado
## "AttackMoveIndicator" (CanvasItem no HUD ou Node3D, ex.: anel no cursor/no jogador) em algum
## lugar dentro da cena do modo; ele esta visivel (is_visible_in_tree) exatamente enquanto
## player.is_attack_move_armed() for true: aparece no A e some no clique esquerdo, no clique
## direito (cancela) e no S (parar). Input real, como em tests/controles/test_attack_move.gd.

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const REFLEXO: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const INDICATOR: String = "AttackMoveIndicator"


func _kiting() -> Node:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
	if m == null or not need_method(m, "get_player"):
		return null
	return m


func _player(m: Node) -> Node:
	var p: Node = m.call(&"get_player") as Node
	if not need_method(p, "is_attack_move_armed"):
		return null
	return p


func _indicator(m: Node) -> Node:
	var n: Node = m.find_child(INDICATOR, true, false)
	if n == null:
		fail_test("contrato: falta o no %s dentro da cena do modo" % INDICATOR)
		return null
	if not (n is CanvasItem or n is Node3D):
		fail_test("contrato: %s precisa ser CanvasItem ou Node3D (e %s)" % [INDICATOR, n.get_class()])
		return null
	return n


func _shown(n: Node) -> bool:
	if n is CanvasItem:
		return (n as CanvasItem).is_visible_in_tree()
	return (n as Node3D).is_visible_in_tree()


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


## Monta o modo e devolve [modo, jogador, indicador] ou [] se faltar algo do contrato.
func _setup(m: Node) -> Array:
	if m == null:
		return []
	await wait_physics_frames(3)
	var p: Node = _player(m)
	var ind: Node = _indicator(m)
	if p == null or ind == null:
		return []
	return [m, p, ind]


func test_escondido_no_inicio() -> void:
	var s: Array = await _setup(_kiting())
	if s.is_empty():
		return
	assert_false(bool(s[1].call(&"is_attack_move_armed")))
	assert_false(_shown(s[2]), "sem A, sem indicador")


func test_a_mostra_o_indicador() -> void:
	var s: Array = await _setup(_kiting())
	if s.is_empty():
		return
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true(bool(s[1].call(&"is_attack_move_armed")), "sanidade: A arma o attack-move (D-039)")
	assert_true(_shown(s[2]), "A armado: indicador visivel")


func test_clique_esquerdo_esconde() -> void:
	var s: Array = await _setup(_kiting())
	if s.is_empty():
		return
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true(_shown(s[2]), "visivel depois do A")
	await _click(s[0], Vector3(3, 0, 0), MOUSE_BUTTON_LEFT)
	await wait_physics_frames(1)
	assert_false(bool(s[1].call(&"is_attack_move_armed")))
	assert_false(_shown(s[2]), "o clique esquerdo usa o A: indicador some")


func test_clique_direito_cancela_e_esconde() -> void:
	var s: Array = await _setup(_kiting())
	if s.is_empty():
		return
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true(_shown(s[2]), "visivel depois do A")
	await _click(s[0], Vector3(-2, 0, 0), MOUSE_BUTTON_RIGHT)
	await wait_physics_frames(1)
	assert_false(bool(s[1].call(&"is_attack_move_armed")))
	assert_false(_shown(s[2]), "clique direito cancela o A: indicador some")


func test_s_cancela_e_esconde() -> void:
	var s: Array = await _setup(_kiting())
	if s.is_empty():
		return
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true(_shown(s[2]), "visivel depois do A")
	await _key(KEY_S)
	await wait_physics_frames(1)
	assert_false(bool(s[1].call(&"is_attack_move_armed")), "sanidade: S desarma (D-033)")
	assert_false(_shown(s[2]), "S para tudo: indicador some")


func test_acompanha_varios_ciclos() -> void:
	var s: Array = await _setup(_kiting())
	if s.is_empty():
		return
	for i: int in 3:
		await _key(KEY_A)
		await wait_physics_frames(1)
		assert_eq(_shown(s[2]), true, "ciclo %d: visivel com A" % i)
		await _click(s[0], Vector3(1.0 + float(i), 0, 0), MOUSE_BUTTON_LEFT)
		await wait_physics_frames(1)
		assert_eq(_shown(s[2]), false, "ciclo %d: escondido depois do clique" % i)


## D-077: o outro modo do jogo (antes era o Farm). D-083 substitui o "tambem mostra": no Reflexo o A
## continua armando o attack-move, mas o anel NAO aparece (Reflexo sem indicadores de alcance).
## Cobertura completa em tests/hud/test_reflexo_sem_alcance.gd.
func test_reflexo_a_arma_sem_mostrar_indicador() -> void:
	var s: Array = await _setup(spawn_mode(REFLEXO, {"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 999, "augments": "off"}))
	if s.is_empty():
		return
	assert_false(_shown(s[2]))
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true(bool(s[1].call(&"is_attack_move_armed")), "Reflexo: A continua armando (D-039)")
	assert_false(_shown(s[2]), "D-083: Reflexo nao mostra o anel do A")
	await _click(s[0], Vector3(-2, 0, 0), MOUSE_BUTTON_RIGHT)
	await wait_physics_frames(1)
	assert_false(bool(s[1].call(&"is_attack_move_armed")), "clique direito cancela o A")
	assert_false(_shown(s[2]), "Reflexo: continua escondido")
