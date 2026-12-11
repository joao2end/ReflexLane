extends "res://tests/_support/progress_test.gd"
## M6 "remapear teclas": tela de controles + KeyBindings (D-004, D-033, D-039, D-044, D-047).
## Contrato: tests/CONTRATO_controles_remap.md. Nunca toca no arquivo real de controles:
## cada teste usa user://test_controles_<aleatorio>.cfg (apagado no after_each) e o
## Input Map e restaurado no after_each para nao afetar os outros testes.

const BINDINGS: String = "res://src/core/key_bindings.gd"
const CONTROLS: String = "res://src/ui/controles.tscn"
const BINDINGS_METHODS: Array[String] = [
	"get_path", "reload", "save", "get_key", "get_bindings", "rebind", "reset", "apply",
]
const SCREEN_METHODS: Array[String] = [
	"get_actions", "get_binding_text", "get_action_button", "start_rebind", "is_waiting",
	"get_waiting_action", "cancel_rebind", "reset_defaults", "go_to_menu",
]
const RESTORE_TEXTS: Array = ["restaurar padrão", "restaurar padrao"]

var _saved_map: Dictionary = {}
var _cfg_paths: Array[String] = []
var _overrode_bindings_default: bool = false


func before_each() -> void:
	_saved_map.clear()
	for action: String in _all_actions():
		if InputMap.has_action(action):
			_saved_map[action] = InputMap.action_get_events(action).duplicate()


func after_each() -> void:
	# Input Map de volta exatamente como estava (os outros testes dependem de D-004).
	for action: String in _saved_map:
		InputMap.action_erase_events(action)
		for ev: InputEvent in _saved_map[action]:
			InputMap.action_add_event(action, ev)
	_saved_map.clear()
	if _overrode_bindings_default and ResourceLoader.exists(BINDINGS):
		var s: GDScript = load(BINDINGS) as GDScript
		if s != null and _has_static(s, "set_default_path"):
			s.call(&"set_default_path", "")
	_overrode_bindings_default = false
	for p: String in _cfg_paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_cfg_paths.clear()
	super.after_each()


# --- helpers -----------------------------------------------------------------

func _all_actions() -> Array[String]:
	var out: Array[String] = []
	for a: String in Rules.KEY_ACTIONS:
		out.append(a)
	for a: String in Rules.MOUSE_ACTIONS:
		out.append(a)
	return out


func cfg_path() -> String:
	var p: String = unique_user_path("test_controles", "cfg")
	_cfg_paths.append(p)
	return p


func bindings_script() -> GDScript:
	return need_script(BINDINGS)


func new_bindings(path: String) -> Object:
	var s: GDScript = bindings_script()
	if s == null:
		return null
	var o: Object = s.new(path)
	for m: String in BINDINGS_METHODS:
		if not need_method(o, m):
			return null
	return o


## Caminho padrao do KeyBindings -> arquivo temporario (menu, tela e jogo usam ele).
func use_tmp_bindings_default() -> String:
	var s: GDScript = bindings_script()
	if s == null or not need_static(s, "set_default_path") or not need_static(s, "get_default_path"):
		return ""
	var p: String = cfg_path()
	s.call(&"set_default_path", p)
	_overrode_bindings_default = true
	assert_eq(str(s.call(&"get_default_path")), p, "set_default_path troca o caminho padrao")
	return p


## Se o ProgressStore (D-054) ja existe, aponta o save de progresso para um arquivo
## temporario (o menu le esse save). Sem ProgressStore nao ha o que isolar.
func isolate_progress() -> void:
	if ResourceLoader.exists(STORE):
		use_tmp_default()


func key_label(keycode: int) -> String:
	var s: GDScript = bindings_script()
	if s == null or not need_static(s, "key_label"):
		return ""
	return str(s.call(&"key_label", keycode))


func map_keys(action: String) -> Array[int]:
	var keys: Array[int] = []
	if not InputMap.has_action(action):
		return keys
	for ev: InputEvent in InputMap.action_get_events(action):
		var k: InputEventKey = ev as InputEventKey
		if k != null:
			keys.append(k.physical_keycode)
	return keys


func map_buttons(action: String) -> Array[int]:
	var out: Array[int] = []
	if not InputMap.has_action(action):
		return out
	for ev: InputEvent in InputMap.action_get_events(action):
		var m: InputEventMouseButton = ev as InputEventMouseButton
		if m != null:
			out.append(m.button_index)
	return out


func press_key(keycode: int) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = keycode as Key
		ev.keycode = keycode as Key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(2)


func screen() -> Node:
	var c: Node = spawn_nav(CONTROLS)
	if c == null:
		return null
	for m: String in SCREEN_METHODS:
		if not need_method(c, m):
			return null
	return c


# --- KeyBindings: padroes -----------------------------------------------------

func test_padroes_sao_d004_e_d033() -> void:
	var s: GDScript = bindings_script()
	if s == null or not need_static(s, "defaults"):
		return
	var d: Dictionary = s.call(&"defaults") as Dictionary
	assert_eq(d.size(), Rules.KEY_ACTIONS.size(), "uma tecla padrao por acao de teclado")
	for a: String in Rules.KEY_ACTIONS:
		assert_eq(int(d.get(a, -1)), int(Rules.KEY_ACTIONS[a]), "padrao de %s (D-004/D-033)" % a)
	d["ability_q"] = KEY_Z
	var d2: Dictionary = s.call(&"defaults") as Dictionary
	assert_eq(int(d2["ability_q"]), KEY_Q, "defaults() devolve uma copia")


func test_sem_arquivo_comeca_no_padrao() -> void:
	var b: Object = new_bindings(cfg_path())
	if b == null:
		return
	for a: String in Rules.KEY_ACTIONS:
		assert_eq(int(b.call(&"get_key", a)), int(Rules.KEY_ACTIONS[a]), "sem save: %s no padrao" % a)
	var all: Dictionary = b.call(&"get_bindings") as Dictionary
	assert_eq(all.size(), Rules.KEY_ACTIONS.size())
	assert_eq(int(b.call(&"get_key", "acao_inexistente")), KEY_NONE, "acao desconhecida = KEY_NONE")
	assert_eq(int(b.call(&"get_key", "move_command")), KEY_NONE, "acao de mouse nao tem tecla")


func test_caminho_padrao() -> void:
	var s: GDScript = bindings_script()
	if s == null:
		return
	assert_eq(str(s.get_script_constant_map().get("DEFAULT_PATH", "")), "user://controles.cfg")
	if not need_static(s, "get_default_path"):
		return
	var p: String = use_tmp_bindings_default()
	if p == "":
		return
	var b: Object = s.new()
	if need_method(b, "get_path"):
		assert_eq(str(b.call(&"get_path")), p, "new() sem argumento usa o caminho padrao")
	s.call(&"set_default_path", "")
	assert_eq(str(s.call(&"get_default_path")), "user://controles.cfg", "set_default_path(\"\") volta ao padrao")


# --- KeyBindings: rebind ------------------------------------------------------

func test_rebind_troca_a_tecla() -> void:
	var b: Object = new_bindings(cfg_path())
	if b == null:
		return
	assert_true(bool(b.call(&"rebind", "ability_q", KEY_Z)), "rebind valido devolve true")
	assert_eq(int(b.call(&"get_key", "ability_q")), KEY_Z)
	for a: String in Rules.KEY_ACTIONS:
		if a != "ability_q":
			assert_eq(int(b.call(&"get_key", a)), int(Rules.KEY_ACTIONS[a]), "%s nao muda" % a)


func test_conflito_troca_as_teclas() -> void:
	var b: Object = new_bindings(cfg_path())
	if b == null:
		return
	# Q -> W: W ja e do ability_w, entao ability_w fica com Q (troca, nunca duas acoes na mesma tecla).
	assert_true(bool(b.call(&"rebind", "ability_q", KEY_W)))
	assert_eq(int(b.call(&"get_key", "ability_q")), KEY_W)
	assert_eq(int(b.call(&"get_key", "ability_w")), KEY_Q, "conflito resolvido trocando")
	var seen: Dictionary = {}
	var all: Dictionary = b.call(&"get_bindings") as Dictionary
	for a: Variant in all:
		var k: int = int(all[a])
		assert_false(seen.has(k), "tecla %d repetida em %s e %s" % [k, seen.get(k, ""), a])
		seen[k] = a


func test_rebind_para_a_mesma_tecla_nao_muda_nada() -> void:
	var b: Object = new_bindings(cfg_path())
	if b == null:
		return
	b.call(&"rebind", "stop", KEY_S)
	assert_eq(int(b.call(&"get_key", "stop")), KEY_S)
	assert_eq((b.call(&"get_bindings") as Dictionary), Rules.KEY_ACTIONS)


func test_rebind_rejeita_o_que_nao_pode() -> void:
	var b: Object = new_bindings(cfg_path())
	if b == null:
		return
	assert_false(bool(b.call(&"rebind", "move_command", KEY_Z)), "acoes de mouse nao sao remapeaveis")
	assert_false(bool(b.call(&"rebind", "select", KEY_Z)), "acoes de mouse nao sao remapeaveis")
	assert_false(bool(b.call(&"rebind", "acao_inexistente", KEY_Z)), "acao desconhecida")
	assert_false(bool(b.call(&"rebind", "ability_q", KEY_ESCAPE)), "Esc e reservado (volta ao menu, D-047)")
	assert_false(bool(b.call(&"rebind", "ability_q", KEY_NONE)), "KEY_NONE nao e tecla")
	assert_eq((b.call(&"get_bindings") as Dictionary), Rules.KEY_ACTIONS, "nada mudou")


func test_reset_volta_ao_padrao() -> void:
	var b: Object = new_bindings(cfg_path())
	if b == null:
		return
	b.call(&"rebind", "ability_q", KEY_Z)
	b.call(&"rebind", "center_camera", KEY_C)
	b.call(&"reset")
	assert_eq((b.call(&"get_bindings") as Dictionary), Rules.KEY_ACTIONS, "reset = D-004/D-033")


# --- KeyBindings: Input Map ---------------------------------------------------

func test_apply_escreve_no_input_map() -> void:
	var b: Object = new_bindings(cfg_path())
	if b == null:
		return
	b.call(&"rebind", "ability_q", KEY_Z)
	b.call(&"rebind", "attack_move", KEY_W)  # troca com ability_w
	b.call(&"apply")
	assert_eq(map_keys("ability_q"), [KEY_Z] as Array[int], "ability_q so com Z (a tecla antiga sai)")
	assert_eq(map_keys("attack_move"), [KEY_W] as Array[int])
	assert_eq(map_keys("ability_w"), [KEY_A] as Array[int], "troca chega ao Input Map")
	assert_eq(map_keys("stop"), [KEY_S] as Array[int], "o resto continua")
	for a: String in Rules.MOUSE_ACTIONS:
		assert_has(map_buttons(a), Rules.MOUSE_ACTIONS[a], "apply nao mexe no mouse (%s)" % a)
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_Z
	ev.pressed = true
	assert_true(ev.is_action_pressed("ability_q"), "Z dispara ability_q")
	var evq: InputEventKey = InputEventKey.new()
	evq.physical_keycode = KEY_Q
	evq.pressed = true
	assert_false(evq.is_action_pressed("ability_q"), "Q nao dispara mais ability_q")


func test_reset_e_apply_restauram_o_input_map() -> void:
	var b: Object = new_bindings(cfg_path())
	if b == null:
		return
	b.call(&"rebind", "ability_q", KEY_Z)
	b.call(&"apply")
	b.call(&"reset")
	b.call(&"apply")
	for a: String in Rules.KEY_ACTIONS:
		assert_eq(map_keys(a), [int(Rules.KEY_ACTIONS[a])] as Array[int], "%s de volta ao padrao" % a)


# --- KeyBindings: arquivo -----------------------------------------------------

func test_save_persiste_entre_sessoes() -> void:
	var p: String = cfg_path()
	var b: Object = new_bindings(p)
	if b == null:
		return
	b.call(&"rebind", "ability_q", KEY_Z)
	b.call(&"rebind", "stop", KEY_E)  # troca com ability_e
	assert_true(bool(b.call(&"save")), "save() grava")
	assert_true(FileAccess.file_exists(p), "arquivo criado em %s" % p)
	var b2: Object = new_bindings(p)
	if b2 == null:
		return
	assert_eq(int(b2.call(&"get_key", "ability_q")), KEY_Z, "outra sessao le o Z")
	assert_eq(int(b2.call(&"get_key", "stop")), KEY_E)
	assert_eq(int(b2.call(&"get_key", "ability_e")), KEY_S)
	var cf: ConfigFile = ConfigFile.new()
	assert_eq(cf.load(p), OK, "o arquivo e um ConfigFile")
	assert_eq(int(cf.get_value("keys", "ability_q", -1)), KEY_Z, "formato: [keys] acao = physical_keycode")


func test_reload_le_o_arquivo_de_novo() -> void:
	var p: String = cfg_path()
	var b: Object = new_bindings(p)
	if b == null:
		return
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("keys", "ability_r", KEY_T)
	cf.save(p)
	b.call(&"reload")
	assert_eq(int(b.call(&"get_key", "ability_r")), KEY_T, "reload() le o arquivo")
	assert_eq(int(b.call(&"get_key", "ability_q")), KEY_Q, "acao fora do arquivo fica no padrao")


func test_arquivo_corrompido_ou_invalido_volta_ao_padrao() -> void:
	var p: String = cfg_path()
	write_raw(p, "isto [nao e] = um cfg {{{")
	var b: Object = new_bindings(p)
	if b == null:
		return
	assert_eq((b.call(&"get_bindings") as Dictionary), Rules.KEY_ACTIONS, "corrompido: padrao")
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("keys", "ability_q", "nao_e_numero")
	cf.set_value("keys", "ability_w", KEY_ESCAPE)
	cf.set_value("keys", "acao_inexistente", KEY_Z)
	cf.set_value("keys", "move_command", KEY_X)
	cf.save(p)
	b.call(&"reload")
	assert_eq((b.call(&"get_bindings") as Dictionary), Rules.KEY_ACTIONS,
		"valor invalido, Esc, acao desconhecida e acao de mouse sao ignorados")
	var cf2: ConfigFile = ConfigFile.new()
	cf2.set_value("keys", "ability_q", KEY_Z)
	cf2.set_value("keys", "ability_w", KEY_Z)
	cf2.save(p)
	b.call(&"reload")
	assert_eq((b.call(&"get_bindings") as Dictionary), Rules.KEY_ACTIONS,
		"duas acoes na mesma tecla: arquivo inteiro descartado (padrao)")


func test_menu_aplica_os_controles_salvos_ao_abrir() -> void:
	var p: String = use_tmp_bindings_default()
	isolate_progress()  # menu le o ProgressStore; nunca o save real
	if p == "":
		return
	var b: Object = new_bindings(p)
	if b == null:
		return
	b.call(&"rebind", "ability_q", KEY_Z)
	b.call(&"save")
	var m: Node = spawn_nav(MENU)
	if m == null:
		return
	await wait_physics_frames(1)
	assert_eq(map_keys("ability_q"), [KEY_Z] as Array[int],
		"ao abrir (cena principal), o jogo aplica os controles salvos no Input Map")


# --- tela de controles ---------------------------------------------------------

func test_menu_tem_botao_controles() -> void:
	use_tmp_bindings_default()
	isolate_progress()
	var m: Node = spawn_nav(MENU)
	if m == null:
		return
	var got: Array[Node] = capture(m)
	var btn: Button = need_button(m, ["controles"])
	if btn == null:
		return
	btn.pressed.emit()
	assert_eq(got.size(), 1, "Controles emite scene_requested")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, CONTROLS)
	adopt(got)
	if need_method(m, "open_controls"):
		var got2: Array[Node] = capture(m)
		var ret: Node = m.call(&"open_controls") as Node
		assert_eq(got2.size(), 1)
		if got2.size() >= 1:
			assert_eq(ret, got2[0], "open_controls() devolve o mesmo no do sinal")
		adopt(got2)


func test_tela_lista_todas_as_acoes_com_a_tecla_atual() -> void:
	use_tmp_bindings_default()
	var c: Node = screen()
	if c == null:
		return
	var actions: Array = c.call(&"get_actions") as Array
	for a: String in _all_actions():
		assert_has(actions, a, "a tela lista %s" % a)
	for a: String in Rules.KEY_ACTIONS:
		var want: String = key_label(int(Rules.KEY_ACTIONS[a]))
		assert_eq(str(c.call(&"get_binding_text", a)), want, "tecla de %s" % a)
		var btn: Button = c.call(&"get_action_button", a) as Button
		assert_not_null(btn, "botao de %s" % a)
		if btn != null:
			assert_true(btn.is_visible_in_tree(), "botao de %s visivel" % a)
			assert_false(btn.disabled, "botao de %s habilitado" % a)
			assert_eq(btn.text.strip_edges(), want, "o botao mostra a tecla de %s" % a)
	assert_string_contains(str(c.call(&"get_binding_text", "move_command")).to_lower(), "direito")
	assert_string_contains(str(c.call(&"get_binding_text", "select")).to_lower(), "esquerdo")
	for a: String in Rules.MOUSE_ACTIONS:
		var mb: Button = c.call(&"get_action_button", a) as Button
		assert_true(mb == null or mb.disabled or not mb.is_visible_in_tree(),
			"%s e so leitura (mouse nao remapeia)" % a)


func test_tela_mostra_a_tecla_salva() -> void:
	var p: String = use_tmp_bindings_default()
	if p == "":
		return
	var b: Object = new_bindings(p)
	if b == null:
		return
	b.call(&"rebind", "spell_d", KEY_G)
	b.call(&"save")
	var c: Node = screen()
	if c == null:
		return
	assert_eq(str(c.call(&"get_binding_text", "spell_d")), key_label(KEY_G), "a tela le o arquivo padrao")


func test_selecionar_e_apertar_tecla_remapeia() -> void:
	var p: String = use_tmp_bindings_default()
	if p == "":
		return
	var c: Node = screen()
	if c == null:
		return
	await wait_physics_frames(2)
	var btn: Button = c.call(&"get_action_button", "ability_q") as Button
	if btn == null:
		fail_test("contrato: falta o botao de ability_q")
		return
	btn.pressed.emit()
	assert_true(bool(c.call(&"is_waiting")), "clicar na acao espera uma tecla")
	assert_eq(str(c.call(&"get_waiting_action")), "ability_q")
	await press_key(KEY_Z)
	assert_false(bool(c.call(&"is_waiting")), "a tecla encerra a espera")
	assert_eq(map_keys("ability_q"), [KEY_Z] as Array[int], "Input Map atualizado na hora")
	assert_eq(str(c.call(&"get_binding_text", "ability_q")), key_label(KEY_Z))
	assert_eq(btn.text.strip_edges(), key_label(KEY_Z), "o botao mostra a tecla nova")
	var b: Object = new_bindings(p)
	if b != null:
		assert_eq(int(b.call(&"get_key", "ability_q")), KEY_Z, "remapear ja grava no arquivo")


func test_espaco_e_enter_podem_ser_escolhidos() -> void:
	# A tela captura a tecla em _input, antes da GUI: Espaco/Enter nao podem "clicar" o botao focado.
	use_tmp_bindings_default()
	var c: Node = screen()
	if c == null:
		return
	await wait_physics_frames(2)
	assert_true(bool(c.call(&"start_rebind", "ability_r")))
	await press_key(KEY_ENTER)
	assert_eq(map_keys("ability_r"), [KEY_ENTER] as Array[int], "Enter vira tecla de R")
	assert_false(bool(c.call(&"is_waiting")), "Enter nao reabre a espera")
	assert_true(bool(c.call(&"start_rebind", "ability_q")))
	await press_key(KEY_SPACE)
	assert_eq(map_keys("ability_q"), [KEY_SPACE] as Array[int], "Espaco vira tecla de Q")
	assert_eq(map_keys("center_camera"), [KEY_Q] as Array[int], "e a camera fica com Q (troca)")
	assert_false(bool(c.call(&"is_waiting")))


func test_conflito_na_tela_troca_e_atualiza_as_duas_linhas() -> void:
	use_tmp_bindings_default()
	var c: Node = screen()
	if c == null:
		return
	await wait_physics_frames(2)
	assert_true(bool(c.call(&"start_rebind", "ability_q")))
	await press_key(KEY_W)
	assert_eq(str(c.call(&"get_binding_text", "ability_q")), key_label(KEY_W))
	assert_eq(str(c.call(&"get_binding_text", "ability_w")), key_label(KEY_Q), "a outra acao mostra a tecla trocada")
	assert_eq(map_keys("ability_w"), [KEY_Q] as Array[int])


func test_esc_cancela_a_espera() -> void:
	use_tmp_bindings_default()
	var c: Node = screen()
	if c == null:
		return
	await wait_physics_frames(2)
	assert_true(bool(c.call(&"start_rebind", "stop")))
	var got: Array[Node] = capture(c)
	await press_key(KEY_ESCAPE)
	assert_false(bool(c.call(&"is_waiting")), "Esc cancela")
	assert_eq(map_keys("stop"), [KEY_S] as Array[int], "Esc nao vira tecla")
	assert_eq(got.size(), 0, "Esc durante a espera so cancela, nao sai da tela")
	adopt(got)
	assert_true(bool(c.call(&"start_rebind", "stop")))
	c.call(&"cancel_rebind")
	assert_false(bool(c.call(&"is_waiting")))


func test_mouse_e_so_leitura() -> void:
	use_tmp_bindings_default()
	var c: Node = screen()
	if c == null:
		return
	assert_false(bool(c.call(&"start_rebind", "move_command")), "mouse nao remapeia")
	assert_false(bool(c.call(&"start_rebind", "acao_inexistente")))
	assert_false(bool(c.call(&"is_waiting")))


## D-086: as acoes da camera do Kiting entram nos controles. Y (toggle_camera_lock) e de
## teclado e remapeavel; arrastar com a roda do meio (camera_drag) e de mouse, so leitura.
func test_d086_camera_na_tela_de_controles() -> void:
	use_tmp_bindings_default()
	var s: GDScript = bindings_script()
	if s == null or not need_static(s, "defaults"):
		return
	var d: Dictionary = s.call(&"defaults") as Dictionary
	assert_eq(int(d.get("toggle_camera_lock", -1)), KEY_Y, "padrao de toggle_camera_lock = Y (D-086)")
	var c: Node = screen()
	if c == null:
		return
	var actions: Array = c.call(&"get_actions") as Array
	assert_has(actions, "toggle_camera_lock", "a tela lista a trava da camera (Y)")
	assert_has(actions, "camera_drag", "a tela lista o arrasto da camera (roda do meio)")
	assert_eq(str(c.call(&"get_binding_text", "toggle_camera_lock")), key_label(KEY_Y), "tecla da trava da camera")
	var btn: Button = c.call(&"get_action_button", "toggle_camera_lock") as Button
	assert_not_null(btn, "botao para remapear a trava da camera")
	if btn != null:
		assert_true(btn.is_visible_in_tree() and not btn.disabled, "botao da trava da camera visivel e habilitado")
	assert_string_contains(str(c.call(&"get_binding_text", "camera_drag")).to_lower(), "meio")
	var mb: Button = c.call(&"get_action_button", "camera_drag") as Button
	assert_true(mb == null or mb.disabled or not mb.is_visible_in_tree(), "camera_drag e so leitura (mouse)")
	assert_true(bool(c.call(&"start_rebind", "toggle_camera_lock")), "a trava da camera pode ser remapeada")
	c.call(&"cancel_rebind")
	assert_false(bool(c.call(&"start_rebind", "camera_drag")), "o arrasto (mouse) nao remapeia")


func test_restaurar_padrao() -> void:
	var p: String = use_tmp_bindings_default()
	if p == "":
		return
	var c: Node = screen()
	if c == null:
		return
	await wait_physics_frames(2)
	c.call(&"start_rebind", "ability_q")
	await press_key(KEY_Z)
	c.call(&"start_rebind", "stop")
	await press_key(KEY_X)
	var btn: Button = need_button(c, RESTORE_TEXTS)
	if btn == null:
		return
	btn.pressed.emit()
	for a: String in Rules.KEY_ACTIONS:
		assert_eq(map_keys(a), [int(Rules.KEY_ACTIONS[a])] as Array[int], "%s no padrao (D-004/D-033)" % a)
		assert_eq(str(c.call(&"get_binding_text", a)), key_label(int(Rules.KEY_ACTIONS[a])))
	var b: Object = new_bindings(p)
	if b != null:
		assert_eq((b.call(&"get_bindings") as Dictionary), Rules.KEY_ACTIONS, "o padrao tambem e gravado")


func test_botao_voltar_vai_ao_menu() -> void:
	use_tmp_bindings_default()
	isolate_progress()
	var c: Node = screen()
	if c == null:
		return
	var got: Array[Node] = capture(c)
	var btn: Button = need_button(c, ["voltar", "menu"])
	if btn == null:
		return
	btn.pressed.emit()
	assert_eq(got.size(), 1, "Voltar emite scene_requested")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, MENU)
	adopt(got)


func test_esc_fora_da_espera_volta_ao_menu() -> void:
	use_tmp_bindings_default()
	isolate_progress()
	var c: Node = screen()
	if c == null:
		return
	await wait_physics_frames(2)
	var got: Array[Node] = capture(c)
	await press_key(KEY_ESCAPE)
	assert_eq(got.size(), 1, "Esc na tela de controles volta ao menu (como nos modos, D-047)")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, MENU)
	adopt(got)


# --- no jogo: HUD (D-044) e habilidade com a tecla nova ----------------------

func _kiting_after_rebind(action: String, keycode: int) -> Node:
	var p: String = use_tmp_bindings_default()
	if p == "":
		return null
	var b: Object = new_bindings(p)
	if b == null:
		return null
	b.call(&"rebind", action, keycode)
	b.call(&"apply")
	b.call(&"save")
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0],
		"enemies": [[-10, 0, -10]], "enemies_passive": true})
	return m


func _slot_label(m: Node, slot: String) -> String:
	if not need_method(m, "get_hud"):
		return ""
	var h: Node = m.call(&"get_hud") as Node
	if h == null or not need_method(h, "get_slot"):
		return ""
	var n: Node = h.call(&"get_slot", slot) as Node
	if n == null or not need_method(n, "get_key_label"):
		return ""
	return str(n.call(&"get_key_label"))


func test_hud_mostra_a_tecla_nova_e_a_habilidade_dispara_com_ela() -> void:
	var m: Node = _kiting_after_rebind("ability_q", KEY_Z)
	if m == null:
		return
	await wait_physics_frames(3)
	assert_eq(_slot_label(m, "q"), "Z", "D-044: o slot Q mostra a tecla remapeada")
	var p: Node = m.call(&"get_player") as Node if need_method(m, "get_player") else null
	if p == null or not need_method(p, "cooldown_remaining"):
		return
	await press_key(KEY_Q)
	assert_almost_eq(float(p.call(&"cooldown_remaining", "q")), 0.0, 0.001, "Q nao dispara mais a habilidade")
	await press_key(KEY_Z)
	assert_gt(float(p.call(&"cooldown_remaining", "q")), 0.0, "Z dispara o Q (Deslize)")


func test_hud_acompanha_a_troca_por_conflito() -> void:
	var m: Node = _kiting_after_rebind("ability_r", KEY_E)
	if m == null:
		return
	await wait_physics_frames(3)
	assert_eq(_slot_label(m, "r"), "E", "R agora na tecla E")
	assert_eq(_slot_label(m, "e"), "R", "E ficou com a tecla R (troca)")
	var p: Node = m.call(&"get_player") as Node if need_method(m, "get_player") else null
	if p == null or not need_method(p, "cooldown_remaining"):
		return
	await press_key(KEY_E)
	assert_gt(float(p.call(&"cooldown_remaining", "r")), 0.0, "a tecla E dispara o R")
