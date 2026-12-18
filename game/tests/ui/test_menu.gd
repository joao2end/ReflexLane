extends "res://tests/_support/contract_test.gd"
## Menu principal (D-005, D-010, D-136: selecao de dificuldade no menu, sem elos).
## Contrato: tests/CONTRATO_menu_resultado.md. Navegacao sempre com
## auto_navigate = false: o teste recebe a proxima tela pelo sinal scene_requested.


## Isolamento do save (D-054): estes testes nunca leem nem gravam o user://progresso.json real.
const _PROGRESS_STORE: String = "res://src/core/progress_store.gd"
const _KEY_BINDINGS: String = "res://src/core/key_bindings.gd"
var _tmp_progress: String = ""
var _tmp_keys: String = ""


func before_each() -> void:
	_tmp_progress = unique_user_path("test_progresso_ui", "json")
	if ResourceLoader.exists(_PROGRESS_STORE):
		var s: GDScript = load(_PROGRESS_STORE) as GDScript
		if s != null:
			s.call(&"set_default_path", _tmp_progress)
	_tmp_keys = unique_user_path("test_controles_ui", "cfg")
	if ResourceLoader.exists(_KEY_BINDINGS):
		var k: GDScript = load(_KEY_BINDINGS) as GDScript
		if k != null:
			k.call(&"set_default_path", _tmp_keys)


func after_each() -> void:
	if ResourceLoader.exists(_PROGRESS_STORE):
		var s: GDScript = load(_PROGRESS_STORE) as GDScript
		if s != null:
			s.call(&"set_default_path", "")
	if ResourceLoader.exists(_KEY_BINDINGS):
		var k: GDScript = load(_KEY_BINDINGS) as GDScript
		if k != null:
			k.call(&"set_default_path", "")
	if _tmp_keys != "" and FileAccess.file_exists(_tmp_keys):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_tmp_keys))
	if _tmp_progress != "" and FileAccess.file_exists(_tmp_progress):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_tmp_progress))

const MENU: String = "res://src/ui/menu.tscn"
const FLOW: String = "res://src/ui/flow.gd"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
## D-116: tela de montagem entre o Jogar e a partida (tests/CONTRATO_arsenal_d116.md).
const LOADOUT: String = "res://src/ui/montagem.tscn"
## D-136: os 4 niveis de dificuldade (ids estaveis) e os nomes na tela.
const LEVELS: PackedStringArray = ["facil", "medio", "dificil", "expert"]
const LEVEL_NAMES: Dictionary = {"facil": "Fácil", "medio": "Médio", "dificil": "Difícil", "expert": "Expert"}


# --- helpers -----------------------------------------------------------------

## Instancia uma cena navegavel com auto_navigate = false (antes de entrar na arvore).
func _spawn_nav(path: String, cfg: Variant = null) -> Node:
	var packed: PackedScene = need_scene(path)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not root.has_signal(&"scene_requested"):
		fail_test("contrato: %s nao tem o sinal scene_requested" % path)
		root.free()
		return null
	if not need_prop(root, "auto_navigate"):
		root.free()
		return null
	root.set("auto_navigate", false)
	if cfg is Dictionary:
		if not need_method(root, "scenario_setup"):
			root.free()
			return null
		root.call(&"scenario_setup", cfg)
	add_child_autofree(root)
	return root


func _menu() -> Node:
	var m: Node = _spawn_nav(MENU)
	if m == null:
		return null
	for meth: String in ["select_mode", "get_mode", "select_level", "get_level", "start"]:
		if not need_method(m, meth):
			return null
	return m


## Guarda tudo que o no pedir por scene_requested.
func _capture(n: Node) -> Array[Node]:
	var got: Array[Node] = []
	n.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	return got


## Libera (ou poe na arvore) as telas capturadas, para nao vazar nos orfaos.
func _adopt(nodes: Array[Node], in_tree: bool = false) -> void:
	for n: Node in nodes:
		if n == null or not is_instance_valid(n) or n.is_inside_tree():
			continue
		if in_tree:
			add_child_autofree(n)
		else:
			autofree(n)


func _collect_buttons(n: Node, out: Array[Button]) -> void:
	if n is Button:
		out.append(n as Button)
	for c: Node in n.get_children():
		_collect_buttons(c, out)


func _button(root: Node, text: String) -> Button:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.text.strip_edges().to_lower() == text.to_lower():
			return b
	fail_test("contrato: falta o botao \"%s\" em %s" % [text, root])
	return null


func _press(root: Node, text: String) -> bool:
	var b: Button = _button(root, text)
	if b == null:
		return false
	b.pressed.emit()
	return true


func _esc() -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_ESCAPE
		ev.keycode = KEY_ESCAPE
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(2)


# --- cena principal ---------------------------------------------------------

func test_main_scene_e_o_menu() -> void:
	var main: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if main.begins_with("uid://"):
		var id: int = ResourceUID.text_to_id(main)
		if ResourceUID.has_id(id):
			main = ResourceUID.get_id_path(id)
	assert_eq(main, MENU, "application/run/main_scene deveria apontar para o menu")


# --- Flow --------------------------------------------------------------------

func test_flow_monta_o_modo_com_o_nivel() -> void:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	var k: Node = flow.call(&"build_mode", "kiting", "medio") as Node
	assert_not_null(k, "build_mode(kiting) devolveu null")
	if k != null:
		autofree(k)
		assert_eq(k.scene_file_path, KITING)
		if need_method(k, "get_level"):
			assert_eq(str(k.call(&"get_level")), "medio")
	var gone_reflexo: Variant = flow.call(&"build_mode", "reflexo", "expert")
	assert_null(gone_reflexo, "D-114: reflexo foi removido")
	if gone_reflexo is Node:
		(gone_reflexo as Node).free()
	assert_null(flow.call(&"build_mode", "modo_inexistente", "medio"), "modo desconhecido devolve null")
	var gone: Variant = flow.call(&"build_mode", "farm", "medio")
	assert_null(gone, "D-077: farm foi removido")
	if gone is Node:
		(gone as Node).free()
	var menu: Node = flow.call(&"build_menu") as Node
	assert_not_null(menu, "build_menu() devolveu null")
	if menu != null:
		autofree(menu)
		assert_eq(menu.scene_file_path, MENU)


# --- selecao -----------------------------------------------------------------

func test_padroes_kiting_e_facil() -> void:
	var m: Node = _menu()
	if m == null:
		return
	assert_eq(str(m.call(&"get_level")), "facil", "D-136: dificuldade padrao = Fácil (sem save)")
	assert_eq(str(m.call(&"get_mode")), "kiting", "modo padrao = kiting")


func test_select_mode_pelos_metodos() -> void:
	var m: Node = _menu()
	if m == null:
		return
	m.call(&"select_mode", "kiting")
	assert_eq(str(m.call(&"get_mode")), "kiting")
	m.call(&"select_mode", "reflexo")
	assert_eq(str(m.call(&"get_mode")), "kiting", "D-114: reflexo foi removido e e ignorado")
	m.call(&"select_mode", "modo_inexistente")
	assert_eq(str(m.call(&"get_mode")), "kiting", "modo desconhecido e ignorado (D-005)")


func test_select_level_aceita_os_4_niveis() -> void:
	var m: Node = _menu()
	if m == null:
		return
	for level: String in LEVELS:
		m.call(&"select_level", level)
		assert_eq(str(m.call(&"get_level")), level)
	m.call(&"select_level", "medio")
	m.call(&"select_level", "lendario")
	assert_eq(str(m.call(&"get_level")), "medio", "nivel desconhecido e ignorado")
	for elo: String in Rules.ELOS:
		m.call(&"select_level", elo)
		assert_eq(str(m.call(&"get_level")), "medio", "D-136: nome de elo (%s) nao e um nivel" % elo)


func test_botoes_de_modo() -> void:
	var m: Node = _menu()
	if m == null:
		return
	var all: Array[Button] = []
	_collect_buttons(m, all)
	var kiting: Button = null
	for b: Button in all:
		assert_ne(b.text.strip_edges().to_lower(), "reflexo", "D-114: sem botao do Reflexo")
		if b.text.strip_edges().to_lower() == "kiting":
			kiting = b
	# D-145: com um modo so (D-114) o menu pode nao ter seletor de modo; se tiver, ele escolhe o Kiting.
	if kiting != null:
		kiting.pressed.emit()
		assert_eq(str(m.call(&"get_mode")), "kiting", "botao Kiting")


func test_um_botao_por_nivel() -> void:
	var m: Node = _menu()
	if m == null:
		return
	assert_eq(LEVEL_NAMES.size(), LEVELS.size())
	for level: String in LEVELS:
		if _press(m, str(LEVEL_NAMES[level])):
			assert_eq(str(m.call(&"get_level")), level, "botao %s" % LEVEL_NAMES[level])


# --- iniciar -----------------------------------------------------------------

func test_start_carrega_kiting_com_o_nivel() -> void:
	var m: Node = _menu()
	if m == null:
		return
	var got: Array[Node] = _capture(m)
	m.call(&"select_mode", "kiting")
	m.call(&"select_level", "dificil")
	var ret: Node = m.call(&"start") as Node
	assert_eq(got.size(), 1, "start() emite scene_requested uma vez")
	if got.size() == 1:
		assert_eq(ret, got[0], "start() devolve o mesmo no do sinal")
		var next: Node = got[0]
		assert_eq(next.scene_file_path, KITING)
		if need_method(next, "get_level"):
			assert_eq(str(next.call(&"get_level")), "dificil")
	_adopt(got)
	if ret != null and is_instance_valid(ret) and not got.has(ret) and not ret.is_inside_tree():
		autofree(ret)


func test_botao_jogar_carrega_kiting_com_o_nivel() -> void:
	var m: Node = _menu()
	if m == null:
		return
	var got: Array[Node] = _capture(m)
	# D-145: o botao Kiting e opcional (um modo so); o modo padrao ja e o Kiting.
	var all: Array[Button] = []
	_collect_buttons(m, all)
	for b: Button in all:
		if b.text.strip_edges().to_lower() == "kiting":
			b.pressed.emit()
	assert_eq(str(m.call(&"get_mode")), "kiting", "modo Kiting")
	if not _press(m, "Expert"):
		return
	if not _press(m, "Jogar"):
		return
	assert_eq(got.size(), 1, "Jogar emite scene_requested uma vez")
	if got.size() != 1:
		_adopt(got)
		return
	# D-116: Jogar abre antes a tela de montagem (armadura + armas); "Começar" abre o Kiting.
	var loadout: Node = got[0]
	assert_eq(loadout.scene_file_path, LOADOUT, "D-116: Jogar abre a montagem")
	_adopt(got, true)
	if not loadout.has_signal(&"scene_requested"):
		fail_test("contrato D-116: a montagem tem o sinal scene_requested")
		return
	loadout.set("auto_navigate", false)
	got = _capture(loadout)
	if not _press(loadout, "Começar"):
		return
	assert_eq(got.size(), 1, "Começar emite scene_requested uma vez")
	if got.size() != 1:
		_adopt(got)
		return
	var next: Node = got[0]
	assert_eq(next.scene_file_path, KITING)
	_adopt(got, true)
	await wait_physics_frames(2)
	if need_method(next, "get_level"):
		assert_eq(str(next.call(&"get_level")), "expert")


func test_cada_nivel_chega_ao_modo() -> void:
	var m: Node = _menu()
	if m == null:
		return
	var got: Array[Node] = _capture(m)
	for level: String in LEVELS:
		m.call(&"select_level", level)
		m.call(&"start")
	assert_eq(got.size(), LEVELS.size())
	for i: int in mini(got.size(), LEVELS.size()):
		if need_method(got[i], "get_level"):
			assert_eq(str(got[i].call(&"get_level")), LEVELS[i])
	_adopt(got)


# --- Esc pausa; voltar ao menu pela pausa (D-102) -----------------------------

## D-102: ESC pausa a partida; a volta ao menu e pela confirmacao do menu de pausa
## (contrato: tests/CONTRATO_pausa_esc.md; o resto da pausa em tests/pausa/).
func _esc_volta_ao_menu(path: String) -> void:
	var mode: Node = _spawn_nav(path, {"elo": "prata"})
	if mode == null:
		return
	await wait_physics_frames(3)
	var got: Array[Node] = _capture(mode)
	await _esc()
	assert_eq(got.size(), 0, "Esc em %s pausa, nao pede o menu (D-102)" % path)
	if not need_method(mode, "get_pause_menu"):
		_adopt(got)
		return
	var pause_menu: Node = mode.call(&"get_pause_menu") as Node
	if pause_menu == null or not need_method(pause_menu, "press_quit") or not need_method(pause_menu, "confirm_quit"):
		_adopt(got)
		return
	pause_menu.call(&"press_quit")
	assert_eq(got.size(), 0, "pedir para sair so abre a confirmacao em %s" % path)
	pause_menu.call(&"confirm_quit")
	assert_eq(got.size(), 1, "sair confirmado em %s deveria pedir o menu" % path)
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, MENU)
	_adopt(got)


func test_esc_no_kiting_volta_ao_menu() -> void:
	await _esc_volta_ao_menu(KITING)


func test_back_to_menu_no_kiting() -> void:
	for path: String in [KITING]:
		var mode: Node = _spawn_nav(path, {"elo": "ouro"})
		if mode == null or not need_method(mode, "back_to_menu"):
			return
		var got: Array[Node] = _capture(mode)
		mode.call(&"back_to_menu")
		assert_eq(got.size(), 1, "back_to_menu() em %s" % path)
		if got.size() >= 1:
			assert_eq(got[0].scene_file_path, MENU)
		_adopt(got)
