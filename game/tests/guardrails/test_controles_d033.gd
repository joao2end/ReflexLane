extends GutTest
## D-033: S para o personagem; espaco (segurado) centraliza a camera.
## Acoes esperadas no Input Map: "stop" -> KEY_S, "center_camera" -> KEY_SPACE.


func _keys(action: String) -> Array[int]:
	var keys: Array[int] = []
	if not InputMap.has_action(action):
		return keys
	for ev: InputEvent in InputMap.action_get_events(action):
		var k: InputEventKey = ev as InputEventKey
		if k != null:
			keys.append(k.physical_keycode)
	return keys


func test_d033_s_para() -> void:
	assert_true(InputMap.has_action("stop"), "falta a acao stop no Input Map")
	assert_has(_keys("stop"), KEY_S)


func test_d033_espaco_centraliza_camera() -> void:
	assert_true(InputMap.has_action("center_camera"), "falta a acao center_camera no Input Map")
	assert_has(_keys("center_camera"), KEY_SPACE)


func test_d033_acoes_estao_nas_regras() -> void:
	assert_eq(Rules.KEY_ACTIONS.get("stop", -1), KEY_S, "Rules.KEY_ACTIONS deveria ter stop = KEY_S")
	assert_eq(Rules.KEY_ACTIONS.get("center_camera", -1), KEY_SPACE, "Rules.KEY_ACTIONS deveria ter center_camera = KEY_SPACE")
