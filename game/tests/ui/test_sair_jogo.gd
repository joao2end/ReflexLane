extends "res://tests/_support/contract_test.gd"
## D-122: botao "Sair" no menu e "Sair do jogo" na pausa (D-102), ambos com confirmacao
## "Sair do jogo?" (Sim/Nao). O gancho Flow.quit_hook impede que o teste feche o jogo.
## Contrato: tests/CONTRATO_menu_d122.md.

const FLOW: String = "res://src/ui/flow.gd"
const MENU: String = "res://src/ui/menu.tscn"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const QUESTION: String = "Sair do jogo?"

var _quits: int = 0


func before_each() -> void:
	super.before_each()
	_quits = 0
	var flow: GDScript = load(FLOW) as GDScript
	if flow != null:
		flow.set(&"quit_hook", func() -> void: _quits += 1)


func after_each() -> void:
	var flow: GDScript = load(FLOW) as GDScript
	if flow != null:
		flow.set(&"quit_hook", Callable())
	super.after_each()


# --- apoio --------------------------------------------------------------------

func _esc() -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_ESCAPE
		ev.keycode = KEY_ESCAPE
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(2)


func _buttons(n: Node, out: Array[Button]) -> void:
	if n is Button:
		out.append(n as Button)
	for c: Node in n.get_children():
		_buttons(c, out)


## Botao visivel na arvore com esse texto (ignora os de telas ocultas).
func _btn(root: Node, text: String, must: bool = true) -> Button:
	var all: Array[Button] = []
	_buttons(root, all)
	for b: Button in all:
		if b.text.strip_edges().to_lower() == text.to_lower() and b.is_visible_in_tree():
			return b
	if must:
		fail_test("contrato: falta o botao visivel \"%s\" em %s" % [text, root])
	return null


func _label_visible(root: Node, text: String) -> bool:
	for n: Node in root.find_children("*", "Label", true, false):
		var l: Label = n as Label
		if l.text.strip_edges() == text and l.is_visible_in_tree():
			return true
	return false


func _press(root: Node, text: String) -> bool:
	var b: Button = _btn(root, text)
	if b == null:
		return false
	b.pressed.emit()
	return true


func _menu() -> Node:
	var packed: PackedScene = need_scene(MENU)
	if packed == null:
		return null
	var m: Node = packed.instantiate()
	if not need_prop(m, "auto_navigate"):
		m.free()
		return null
	m.set("auto_navigate", false)
	add_child_autofree(m)
	for meth: String in ["press_quit", "confirm_quit", "cancel_quit", "is_confirming_quit", "get_quit_dialog"]:
		if not need_method(m, meth):
			return null
	return m


# --- Flow ---------------------------------------------------------------------

func test_flow_request_quit_usa_o_gancho() -> void:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	if not flow.has_method(&"request_quit"):
		fail_test("contrato: Flow.request_quit() nao existe")
		return
	var hook: Variant = flow.get(&"quit_hook")
	assert_true(hook is Callable, "contrato: Flow.quit_hook e um Callable estatico")
	var n: Node = Node.new()
	add_child_autofree(n)
	flow.call(&"request_quit", n)
	assert_eq(_quits, 1, "request_quit chama o gancho uma vez (e nao fecha o jogo)")
	flow.set(&"quit_hook", Callable())
	var fresh: Variant = flow.get(&"quit_hook")
	assert_true(fresh is Callable and not (fresh as Callable).is_valid(), "sem injecao o gancho e invalido (vale get_tree().quit())")


# --- menu ---------------------------------------------------------------------

func test_menu_tem_sair_na_linha_dos_extras() -> void:
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(3)
	var sair: Button = _btn(m, "Sair")
	var hist: Button = _btn(m, "Histórico")
	if sair == null or hist == null:
		return
	assert_lt(absf(sair.global_position.y - hist.global_position.y), 4.0, "Sair fica na mesma linha de Historico (a altura do menu nao muda)")
	assert_eq(_quits, 0, "nada sai so por existir o botao")
	var dlg: Control = m.call(&"get_quit_dialog") as Control
	assert_not_null(dlg, "get_quit_dialog()")
	if dlg != null:
		assert_false(dlg.is_visible_in_tree(), "o dialogo comeca oculto")
	assert_false(bool(m.call(&"is_confirming_quit")))


func test_menu_sair_abre_confirmacao_e_sim_sai() -> void:
	var m: Node = _menu()
	if m == null:
		return
	var got: Array[Node] = []
	m.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	await wait_physics_frames(2)
	if not _press(m, "Sair"):
		return
	await wait_physics_frames(2)
	assert_true(bool(m.call(&"is_confirming_quit")), "pedindo Sair abre a confirmacao")
	assert_true(_label_visible(m, QUESTION), "mostra \"%s\"" % QUESTION)
	assert_eq(_quits, 0, "abrir a confirmacao nao sai")
	var dlg: Control = m.call(&"get_quit_dialog") as Control
	if dlg != null:
		var view: Rect2 = get_viewport().get_visible_rect().grow(1.0)
		var all: Array[Button] = []
		_buttons(dlg, all)
		assert_gte(all.size(), 2, "Sim e Nao no dialogo")
		for b: Button in all:
			assert_true(view.encloses(b.get_global_rect()), "o botao \"%s\" cabe na tela" % b.text)
	_btn(m, "Não")
	if not _press(m, "Sim"):
		return
	assert_eq(_quits, 1, "Sim chama o gancho de saida uma vez")
	assert_eq(got.size(), 0, "sair nao troca de cena")
	for n: Node in got:
		if is_instance_valid(n) and not n.is_inside_tree():
			n.free()


func test_menu_nao_cancela() -> void:
	var m: Node = _menu()
	if m == null:
		return
	await wait_physics_frames(2)
	if not _press(m, "Sair"):
		return
	await wait_physics_frames(1)
	if not _press(m, "Não"):
		return
	await wait_physics_frames(1)
	assert_false(bool(m.call(&"is_confirming_quit")), "Nao fecha a confirmacao")
	assert_eq(_quits, 0, "Nao nao sai")
	assert_false(_label_visible(m, QUESTION), "a pergunta some")
	assert_not_null(_btn(m, "Jogar"), "o menu volta inteiro")
	# pode reabrir
	m.call(&"press_quit")
	assert_true(bool(m.call(&"is_confirming_quit")), "press_quit() reabre")
	m.call(&"cancel_quit")
	assert_false(bool(m.call(&"is_confirming_quit")), "cancel_quit() fecha")
	m.call(&"press_quit")
	m.call(&"confirm_quit")
	assert_eq(_quits, 1, "confirm_quit() sai uma vez")


func test_menu_esc_na_confirmacao_cancela() -> void:
	var m: Node = _menu()
	if m == null:
		return
	var got: Array[Node] = []
	m.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	await wait_physics_frames(2)
	m.call(&"press_quit")
	assert_true(bool(m.call(&"is_confirming_quit")))
	await _esc()
	assert_false(bool(m.call(&"is_confirming_quit")), "Esc cancela a confirmacao")
	assert_eq(_quits, 0, "Esc nao sai")
	assert_eq(got.size(), 0, "Esc na confirmacao so cancela (nao navega)")


# --- pausa (D-102) ---------------------------------------------------------------

func _paused_menu() -> Array:
	var packed: PackedScene = need_scene(KITING)
	if packed == null:
		return []
	var mode: Node = packed.instantiate()
	mode.set("auto_navigate", false)
	mode.call(&"scenario_setup", {"elo": "bronze"})
	add_child_autofree(mode)
	await wait_physics_frames(5)
	for meth: String in ["pause", "is_paused", "get_pause_menu"]:
		if not need_method(mode, meth):
			return []
	mode.call(&"pause")
	await wait_physics_frames(2)
	var menu: Node = mode.call(&"get_pause_menu") as Node
	if menu == null:
		fail_test("contrato: get_pause_menu() devolveu null")
		return []
	for meth: String in ["press_exit_game", "confirm_exit_game", "cancel_exit_game", "is_confirming_exit_game"]:
		if not need_method(menu, meth):
			return []
	return [mode, menu]


func test_pausa_tem_sair_do_jogo() -> void:
	var r: Array = await _paused_menu()
	if r.is_empty():
		return
	var menu: Node = r[1]
	for b: String in ["Continuar", "Opções", "Sair para o menu", "Sair do jogo"]:
		_btn(menu, b)
	assert_false(_label_visible(menu, QUESTION), "a pergunta so aparece depois de pedir")
	assert_false(bool(menu.call(&"is_confirming_exit_game")))


func test_pausa_sair_do_jogo_confirma_com_sim() -> void:
	var r: Array = await _paused_menu()
	if r.is_empty():
		return
	var menu: Node = r[1]
	if not _press(menu, "Sair do jogo"):
		return
	await wait_physics_frames(2)
	assert_true(bool(menu.call(&"is_confirming_exit_game")), "abre a confirmacao")
	assert_true(_label_visible(menu, QUESTION), "mostra \"%s\"" % QUESTION)
	assert_false(bool(menu.call(&"is_confirming_quit")), "nao e a confirmacao de Sair para o menu")
	assert_eq(_quits, 0)
	_btn(menu, "Não")
	if not _press(menu, "Sim"):
		return
	assert_eq(_quits, 1, "Sim chama o gancho de saida uma vez")


func test_pausa_nao_e_esc_cancelam_e_seguem_pausados() -> void:
	var r: Array = await _paused_menu()
	if r.is_empty():
		return
	var mode: Node = r[0]
	var menu: Node = r[1]
	menu.call(&"press_exit_game")
	await wait_physics_frames(1)
	if not _press(menu, "Não"):
		return
	assert_false(bool(menu.call(&"is_confirming_exit_game")), "Nao cancela")
	assert_true(bool(mode.call(&"is_paused")), "continua pausado")
	menu.call(&"press_exit_game")
	assert_true(bool(menu.call(&"is_confirming_exit_game")))
	await _esc()
	assert_false(bool(menu.call(&"is_confirming_exit_game")), "Esc cancela a confirmacao")
	assert_true(bool(mode.call(&"is_paused")), "Esc na confirmacao nao retoma a partida")
	assert_eq(_quits, 0, "nada saiu")
	menu.call(&"press_exit_game")
	menu.call(&"confirm_exit_game")
	assert_eq(_quits, 1, "confirm_exit_game() sai uma vez")
