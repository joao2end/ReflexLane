extends GutTest
## Guardrail: values pinned by accepted decisions (docs/decisoes.md).
## If one of these fails, either the code drifted from a decision (fix the code)
## or the user changed a decision (register it first, then update this test).


func test_d008_partida_dura_no_maximo_5_minutos() -> void:
	assert_eq(Rules.MAX_MATCH_SECONDS, 300.0)


func test_d006_kiting_vai_de_1_a_5_inimigos() -> void:
	assert_eq(Rules.KITING_MIN_ENEMIES, 1)
	assert_eq(Rules.KITING_MAX_ENEMIES, 5)


func test_d004_teclas_do_lol_no_input_map() -> void:
	for action: String in Rules.KEY_ACTIONS:
		assert_true(InputMap.has_action(action), "falta a acao %s" % action)
		var keys: Array[int] = []
		for ev: InputEvent in InputMap.action_get_events(action):
			var k: InputEventKey = ev as InputEventKey
			if k != null:
				keys.append(k.physical_keycode)
		assert_has(keys, Rules.KEY_ACTIONS[action], "tecla errada em %s" % action)


func test_d004_mouse_do_lol_no_input_map() -> void:
	for action: String in Rules.MOUSE_ACTIONS:
		assert_true(InputMap.has_action(action), "falta a acao %s" % action)
		var buttons: Array[int] = []
		for ev: InputEvent in InputMap.action_get_events(action):
			var m: InputEventMouseButton = ev as InputEventMouseButton
			if m != null:
				buttons.append(m.button_index)
		assert_has(buttons, Rules.MOUSE_ACTIONS[action], "botao errado em %s" % action)


func test_d009_escada_de_elos() -> void:
	assert_eq(Rules.ELOS.size(), 10)
	assert_eq(Rules.ELOS[0], "ferro")
	assert_eq(Rules.ELOS[Rules.ELOS.size() - 1], "desafiante")


func test_d002_vsync_desligado_e_flush_agil() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/vsync/vsync_mode"), 0)
	assert_true(ProjectSettings.get_setting("input_devices/buffering/agile_event_flushing"))
