extends "res://tests/_support/contract_test.gd"
## Tela de resultado (D-008; D-136: mostra a dificuldade jogada, sem elo/nota/promocao).
## Contrato: tests/CONTRATO_menu_resultado.md.


## Isolamento do save (D-054): estes testes nunca leem nem gravam o user://progresso.json real.
## D-134: a fase so termina quando o chefe cai (apoio que mata os comuns e o chefe).
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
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

const RESULT: String = "res://src/ui/resultado.tscn"
const MATCH_RESULT: String = "res://src/core/match_result.gd"
const MENU: String = "res://src/ui/menu.tscn"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"


# --- helpers -----------------------------------------------------------------

func _spawn_nav(path: String, cfg: Variant = null, setup: Variant = null) -> Node:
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
	if setup is Dictionary:
		if not need_method(root, "setup"):
			root.free()
			return null
		root.call(&"setup", setup)
	add_child_autofree(root)
	return root


func _capture(n: Node) -> Array[Node]:
	var got: Array[Node] = []
	n.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	return got


func _adopt(nodes: Array[Node], in_tree: bool = false) -> void:
	for n: Node in nodes:
		if n == null or not is_instance_valid(n) or n.is_inside_tree():
			continue
		if in_tree:
			add_child_autofree(n)
		else:
			autofree(n)


func _collect_text(n: Node, out: Array[String]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is Label:
		out.append((n as Label).text)
	elif n is RichTextLabel:
		out.append((n as RichTextLabel).get_parsed_text())
	elif n is Button:
		out.append((n as Button).text)
	for c: Node in n.get_children():
		_collect_text(c, out)


func _text(n: Node) -> String:
	var parts: Array[String] = []
	_collect_text(n, parts)
	return "\n".join(parts)


func _collect_buttons(n: Node, out: Array[Button]) -> void:
	if n is Button:
		out.append(n as Button)
	for c: Node in n.get_children():
		_collect_buttons(c, out)


func _press(root: Node, text: String) -> bool:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.text.strip_edges().to_lower() == text.to_lower():
			b.pressed.emit()
			return true
	fail_test("contrato: falta o botao \"%s\" em %s" % [text, root])
	return false


func _has(text: String, pattern: String) -> bool:
	var re: RegEx = RegEx.new()
	re.compile(pattern)
	return re.search(text.to_lower()) != null


func _mr() -> GDScript:
	return need_script(MATCH_RESULT)


func _kiting_result(elo: String, state: String, phases: int, restarts: int, seconds: float) -> Dictionary:
	var mr: GDScript = _mr()
	if mr == null:
		return {}
	return mr.call(&"kiting", elo, state, phases, restarts, seconds) as Dictionary


# --- MatchResult (funcao pura) ---------------------------------------------

func test_match_result_kiting() -> void:
	var r: Dictionary = _kiting_result("facil", "won", 5, 1, 170.0)
	if r.is_empty():
		return
	assert_eq(str(r.get("mode")), "kiting")
	assert_eq(str(r.get("level_played")), "facil", "D-136: nivel jogado")
	assert_eq(str(r.get("state")), "won")
	assert_eq(int(r.get("phases_cleared", -1)), 5)
	assert_eq(int(r.get("restarts", -1)), 1)
	assert_almost_eq(float(r.get("seconds", -1.0)), 170.0, 0.001)
	for gone: String in ["rating", "elo_played"]:
		assert_false(r.has(gone), "D-136: o resultado nao tem mais '%s'" % gone)


# --- tela de resultado isolada ---------------------------------------------

func test_tela_kiting_mostra_dificuldade_fases_reinicios_e_tempo() -> void:
	var r: Dictionary = _kiting_result("dificil", "time_up", 3, 4, 125.0)
	if r.is_empty():
		return
	var s: Node = _spawn_nav(RESULT, null, r)
	if s == null:
		return
	await wait_physics_frames(2)
	var txt: String = _text(s)
	assert_true(_has(txt, "difícil"), "mostra a dificuldade jogada (Difícil). Texto: %s" % txt)
	assert_false(_has(txt, "seu elo|pr[oó]ximo elo|\\belo\\b|diamante|ouro|bronze|prata|platina|mestre|desafiante|ferro|esmeralda"),
		"D-136: sem elo/nota/promocao na tela. Texto: %s" % txt)
	assert_true(_has(txt, "\\b3\\s*/\\s*5\\b"), "mostra fases vencidas 3/5. Texto: %s" % txt)
	assert_true(_has(txt, "rein[ií]cios?[^0-9\\n]{0,6}4\\b") or _has(txt, "\\b4\\s*rein[ií]cio"),
		"mostra 4 reinicios. Texto: %s" % txt)
	assert_true(_has(txt, "\\b2:05\\b"), "mostra o tempo 2:05. Texto: %s" % txt)


func test_tela_nao_tem_botao_proximo_nivel_nem_metodos_de_elo() -> void:
	var r: Dictionary = _kiting_result("facil", "won", 5, 0, 100.0)
	if r.is_empty():
		return
	var s: Node = _spawn_nav(RESULT, null, r)
	if s == null:
		return
	await wait_physics_frames(2)
	var all: Array[Button] = []
	_collect_buttons(s, all)
	var names: Array[String] = []
	for b: Button in all:
		names.append(b.text.strip_edges().to_lower())
	assert_eq(names.size(), 2, "so Jogar de novo e Menu: %s" % str(names))
	assert_false(names.has("próximo elo"), "D-136: sem progressao por elo")
	for gone: String in ["get_rating", "get_next_elo", "next_elo"]:
		assert_false(s.has_method(gone), "D-136: a tela nao tem mais %s()" % gone)
	assert_true(s.has_method(&"get_level"), "contrato: get_level() = nivel jogado")
	assert_eq(str(s.call(&"get_level")), "facil")


func test_botao_jogar_de_novo_mesmo_modo_e_nivel() -> void:
	var cases: Array[Dictionary] = [
		_kiting_result("dificil", "won", 5, 0, 200.0),
		_kiting_result("expert", "time_up", 3, 2, 300.0),
	]
	for r: Dictionary in cases:
		if r.is_empty():
			return
		var s: Node = _spawn_nav(RESULT, null, r)
		if s == null:
			return
		var got: Array[Node] = _capture(s)
		if not _press(s, "Jogar de novo"):
			return
		assert_eq(got.size(), 1, "Jogar de novo emite scene_requested")
		if got.size() >= 1:
			assert_eq(got[0].scene_file_path, KITING, "mesmo modo")
			if need_method(got[0], "get_level"):
				assert_eq(str(got[0].call(&"get_level")), str(r.get("level_played")), "mesmo nivel")
		_adopt(got)


func test_botao_menu() -> void:
	var r: Dictionary = _kiting_result("facil", "time_up", 2, 1, 300.0)
	if r.is_empty():
		return
	var s: Node = _spawn_nav(RESULT, null, r)
	if s == null:
		return
	var got: Array[Node] = _capture(s)
	if not _press(s, "Menu"):
		return
	assert_eq(got.size(), 1, "Menu emite scene_requested")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, MENU)
	_adopt(got)


func test_metodos_play_again_e_go_to_menu() -> void:
	var r: Dictionary = _kiting_result("facil", "time_up", 0, 0, 300.0)
	if r.is_empty():
		return
	var s: Node = _spawn_nav(RESULT, null, r)
	if s == null or not need_method(s, "play_again") or not need_method(s, "go_to_menu"):
		return
	var got: Array[Node] = _capture(s)
	s.call(&"play_again")
	s.call(&"go_to_menu")
	assert_eq(got.size(), 2)
	if got.size() == 2:
		assert_eq(got[0].scene_file_path, KITING)
		assert_eq(got[1].scene_file_path, MENU)
	_adopt(got)


# --- fim da partida nos modos ---------------------------------------------

func _mode(path: String, cfg: Dictionary) -> Node:
	var m: Node = _spawn_nav(path, cfg)
	if m == null:
		return null
	for meth: String in ["get_result", "get_result_screen", "get_level"]:
		if not need_method(m, meth):
			return null
	return m


func _screen_ok(m: Node, r: Dictionary) -> void:
	var s: Node = m.call(&"get_result_screen") as Node
	assert_not_null(s, "ao fim da partida a tela de resultado aparece")
	if s == null:
		return
	assert_eq(s.scene_file_path, RESULT)
	assert_true(s.is_inside_tree() and m.is_ancestor_of(s), "a tela fica dentro do modo, na arvore")
	if s is CanvasItem:
		assert_true((s as CanvasItem).is_visible_in_tree(), "a tela esta visivel")
	if need_method(s, "get_level"):
		assert_eq(str(s.call(&"get_level")), str(r.get("level_played")))
	if need_prop(s, "auto_navigate"):
		assert_false(bool(s.get("auto_navigate")), "a tela herda auto_navigate do modo")


func test_kiting_vencido_abre_resultado() -> void:
	var m: Node = _mode(KITING, {"level": "facil", "phase": 5})
	if m == null:
		return
	await wait_physics_frames(3)
	assert_true((m.call(&"get_result") as Dictionary).is_empty(), "sem resultado enquanto roda")
	assert_null(m.call(&"get_result_screen"), "sem tela enquanto roda")
	var run: Object = m.call(&"get_run") as Object
	# D-134: a fase 5 so termina com o chefe derrubado.
	await CHEFE.clear_phase(get_tree(), m)
	await wait_until(func() -> bool: return str(run.get("state")) == "won", 3.0)
	await wait_physics_frames(3)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("mode")), "kiting")
	assert_eq(str(r.get("level_played")), "facil")
	assert_eq(str(r.get("state")), "won")
	assert_eq(int(r.get("phases_cleared", -1)), 5, "venceu = 5 fases")
	assert_eq(int(r.get("restarts", -1)), 0)
	assert_false(r.has("rating"), "D-136: sem nota por elo")
	_screen_ok(m, r)


func test_kiting_tempo_esgotado_abre_resultado() -> void:
	var m: Node = _mode(KITING, {"level": "medio"})
	if m == null:
		return
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	# D-134: a fase 1 so termina com o chefe derrubado.
	await CHEFE.clear_phase(get_tree(), m)
	await wait_until(func() -> bool: return int(run.get("phase")) == 2, 3.0)
	for i: int in 3:
		run.call(&"on_player_hit")
	await wait_physics_frames(2)
	run.call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(3)
	assert_eq(str(run.get("state")), "time_up")
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("state")), "time_up")
	assert_eq(int(r.get("phases_cleared", -1)), 1, "tempo esgotado na fase 2 = 1 fase vencida")
	assert_eq(int(r.get("restarts", -1)), 3)
	assert_almost_eq(float(r.get("seconds", -1.0)), Rules.MAX_MATCH_SECONDS, 1.5)
	assert_eq(str(r.get("level_played")), "medio")
	_screen_ok(m, r)
