extends "res://tests/_support/contract_test.gd"
## Tela de resultado com elo (D-009, D-036, D-008; backlog M2).
## Contrato: tests/CONTRATO_menu_resultado.md.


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

const RESULT: String = "res://src/ui/resultado.tscn"
const MATCH_RESULT: String = "res://src/core/match_result.gd"
const MENU: String = "res://src/ui/menu.tscn"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const FARM: String = "res://src/modes/farm/farm_mode.tscn"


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


func _farm_result(elo: String, cs: int, seconds: float, hp: float) -> Dictionary:
	var mr: GDScript = _mr()
	if mr == null:
		return {}
	return mr.call(&"farm", elo, cs, seconds, hp) as Dictionary


func _kiting_result(elo: String, state: String, phases: int, restarts: int, seconds: float) -> Dictionary:
	var mr: GDScript = _mr()
	if mr == null:
		return {}
	return mr.call(&"kiting", elo, state, phases, restarts, seconds) as Dictionary


# --- MatchResult (funcao pura) ---------------------------------------------

func test_match_result_farm() -> void:
	var r: Dictionary = _farm_result("ouro", 40, 300.0, 0.95)
	if r.is_empty():
		return
	assert_eq(str(r.get("mode")), "farm")
	assert_eq(str(r.get("elo_played")), "ouro")
	assert_eq(int(r.get("cs", -1)), 40)
	assert_almost_eq(float(r.get("seconds", -1.0)), 300.0, 0.001)
	assert_almost_eq(float(r.get("cs_per_min", -1.0)), 8.0, 0.001)
	assert_almost_eq(float(r.get("hp_ratio", -1.0)), 0.95, 0.001)
	assert_eq(str(r.get("rating")), EloScore.rate(8.0, 0.95, 300.0), "D-036: rating vem de EloScore.rate")
	assert_eq(str(r.get("rating")), "mestre", "D-036: 8,0 CS/min = diamante, vida > 90% sobe 1")


func test_match_result_farm_cs_por_minuto_e_tempo_zero() -> void:
	var r: Dictionary = _farm_result("bronze", 15, 150.0, 0.4)
	if r.is_empty():
		return
	assert_almost_eq(float(r.get("cs_per_min", -1.0)), 6.0, 0.001)
	assert_eq(str(r.get("rating")), EloScore.rate(6.0, 0.4, 150.0))
	var z: Dictionary = _farm_result("bronze", 0, 0.0, 1.0)
	assert_almost_eq(float(z.get("cs_per_min", -1.0)), 0.0, 0.001, "tempo 0 = 0 CS/min, sem divisao por zero")


func test_match_result_kiting() -> void:
	var r: Dictionary = _kiting_result("prata", "won", 5, 1, 170.0)
	if r.is_empty():
		return
	assert_eq(str(r.get("mode")), "kiting")
	assert_eq(str(r.get("elo_played")), "prata")
	assert_eq(str(r.get("state")), "won")
	assert_eq(int(r.get("phases_cleared", -1)), 5)
	assert_eq(int(r.get("restarts", -1)), 1)
	assert_almost_eq(float(r.get("seconds", -1.0)), 170.0, 0.001)
	assert_eq(str(r.get("rating")), EloScore.rate_kiting(5, 1, 170.0))
	assert_eq(str(r.get("rating")), "desafiante", "D-036: 5 fases = 10, venceu em < 3 min = +1")
	var t: Dictionary = _kiting_result("prata", "time_up", 2, 3, 300.0)
	assert_eq(str(t.get("rating")), EloScore.rate_kiting(2, 3, 300.0))
	assert_eq(str(t.get("rating")), "ouro", "D-036: 2 fases = 4, 3 reinicios = -1")


# --- tela de resultado isolada ---------------------------------------------

func test_tela_farm_mostra_elo_cs_por_minuto_e_vida() -> void:
	var r: Dictionary = _farm_result("ouro", 37, 300.0, 0.62)
	if r.is_empty():
		return
	var s: Node = _spawn_nav(RESULT, null, r)
	if s == null:
		return
	await wait_physics_frames(2)
	if need_method(s, "get_rating"):
		assert_eq(str(s.call(&"get_rating")), str(r.get("rating")))
	if need_method(s, "get_result"):
		assert_eq(s.call(&"get_result"), r)
	var txt: String = _text(s)
	# 7,4 CS/min com 62% de vida = esmeralda - 0 = esmeralda (D-036).
	assert_eq(str(r.get("rating")), "esmeralda")
	assert_true(_has(txt, "esmeralda"), "mostra o elo (Esmeralda). Texto: %s" % txt)
	assert_true(_has(txt, "cs/min"), "mostra o rotulo CS/min. Texto: %s" % txt)
	assert_true(_has(txt, "7[.,]4"), "mostra o CS/min com uma casa (7,4). Texto: %s" % txt)
	assert_true(_has(txt, "62\\s*%"), "mostra a vida restante (62%%). Texto: %s" % txt)


func test_tela_mostra_nome_de_exibicao_grao_mestre() -> void:
	var r: Dictionary = _farm_result("ouro", 50, 300.0, 0.7)  # 10 CS/min = grao_mestre
	if r.is_empty():
		return
	assert_eq(str(r.get("rating")), "grao_mestre")
	var s: Node = _spawn_nav(RESULT, null, r)
	if s == null:
		return
	await wait_physics_frames(2)
	var txt: String = _text(s)
	assert_true(_has(txt, "grão-mestre"), "nome de exibicao Grão-Mestre. Texto: %s" % txt)


func test_tela_kiting_mostra_elo_fases_reinicios_e_tempo() -> void:
	var r: Dictionary = _kiting_result("bronze", "time_up", 3, 4, 125.0)
	if r.is_empty():
		return
	assert_eq(str(r.get("rating")), "platina", "D-036: 3 fases = 6, 4 reinicios = -2")
	var s: Node = _spawn_nav(RESULT, null, r)
	if s == null:
		return
	await wait_physics_frames(2)
	var txt: String = _text(s)
	assert_true(_has(txt, "platina"), "mostra o elo (Platina). Texto: %s" % txt)
	assert_true(_has(txt, "\\b3\\s*/\\s*5\\b"), "mostra fases vencidas 3/5. Texto: %s" % txt)
	assert_true(_has(txt, "rein[ií]cios?[^0-9\\n]{0,6}4\\b") or _has(txt, "\\b4\\s*rein[ií]cio"),
		"mostra 4 reinicios. Texto: %s" % txt)
	assert_true(_has(txt, "\\b2:05\\b"), "mostra o tempo 2:05. Texto: %s" % txt)


func test_botao_jogar_de_novo_mesmo_modo_e_elo() -> void:
	var cases: Array[Dictionary] = [
		_kiting_result("esmeralda", "won", 5, 0, 200.0),
		_farm_result("mestre", 30, 300.0, 1.0),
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
			var expected: String = KITING if str(r.get("mode")) == "kiting" else FARM
			assert_eq(got[0].scene_file_path, expected, "mesmo modo")
			if need_method(got[0], "get_elo"):
				assert_eq(str(got[0].call(&"get_elo")), str(r.get("elo_played")), "mesmo elo")
		_adopt(got)


func test_botao_menu() -> void:
	var r: Dictionary = _farm_result("prata", 20, 300.0, 0.5)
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
	var r: Dictionary = _kiting_result("ferro", "time_up", 0, 0, 300.0)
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
	for meth: String in ["get_result", "get_result_screen", "get_elo"]:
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
	if need_method(s, "get_rating"):
		assert_eq(str(s.call(&"get_rating")), str(r.get("rating")))
	if need_prop(s, "auto_navigate"):
		assert_false(bool(s.get("auto_navigate")), "a tela herda auto_navigate do modo")


func test_kiting_vencido_abre_resultado() -> void:
	var m: Node = _mode(KITING, {"elo": "prata", "phase": 5})
	if m == null:
		return
	await wait_physics_frames(3)
	assert_true((m.call(&"get_result") as Dictionary).is_empty(), "sem resultado enquanto roda")
	assert_null(m.call(&"get_result_screen"), "sem tela enquanto roda")
	var run: Object = m.call(&"get_run") as Object
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		(e as Node).call(&"take_damage", 1.0e6, true)
	await wait_until(func() -> bool: return str(run.get("state")) == "won", 3.0)
	await wait_physics_frames(3)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("mode")), "kiting")
	assert_eq(str(r.get("elo_played")), "prata")
	assert_eq(str(r.get("state")), "won")
	assert_eq(int(r.get("phases_cleared", -1)), 5, "venceu = 5 fases")
	assert_eq(int(r.get("restarts", -1)), 0)
	assert_eq(str(r.get("rating")), EloScore.rate_kiting(5, 0, float(r.get("seconds", 999.0))))
	assert_eq(str(r.get("rating")), "desafiante", "5 fases em < 3 min sem reinicio")
	_screen_ok(m, r)


func test_kiting_tempo_esgotado_abre_resultado() -> void:
	var m: Node = _mode(KITING, {"elo": "ouro"})
	if m == null:
		return
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		(e as Node).call(&"take_damage", 1.0e6, true)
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
	assert_eq(str(r.get("rating")), "bronze", "D-036: 1 fase = 2, 3 reinicios = -1")
	_screen_ok(m, r)


func test_farm_5_minutos_abre_resultado() -> void:
	var m: Node = _mode(FARM, {"elo": "diamante", "first_wave_delay": 0.1, "wave_damage_enabled": false})
	if m == null:
		return
	await wait_until(func() -> bool: return int(m.call(&"get_minion_count")) >= 6, 3.0)
	var minions: Array = (m.call(&"get_minions") as Array).duplicate()
	for i: int in mini(3, minions.size()):
		(minions[i] as Node).call(&"take_damage", 1.0e6, true)
	await wait_physics_frames(2)
	assert_eq(int(m.call(&"get_cs")), 3)
	var p: Node = m.call(&"get_player") as Node
	p.set("hp", num(p, "max_hp") * 0.4)
	assert_true((m.call(&"get_result") as Dictionary).is_empty(), "sem resultado enquanto roda")
	var clock: Object = m.call(&"get_clock") as Object
	clock.call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(3)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("mode")), "farm")
	assert_eq(str(r.get("elo_played")), "diamante")
	assert_eq(int(r.get("cs", -1)), 3)
	assert_almost_eq(float(r.get("seconds", -1.0)), Rules.MAX_MATCH_SECONDS, 1.5)
	assert_almost_eq(float(r.get("cs_per_min", -1.0)), 3.0 / (float(r.get("seconds", 300.0)) / 60.0), 0.001)
	assert_almost_eq(float(r.get("hp_ratio", -1.0)), 0.4, 0.001)
	assert_eq(str(r.get("rating")), EloScore.rate(float(r.get("cs_per_min", 0.0)), 0.4, float(r.get("seconds", 0.0))))
	_screen_ok(m, r)
