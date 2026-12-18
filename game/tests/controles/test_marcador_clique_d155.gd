extends "res://tests/_support/contract_test.gd"
## D-155: marcador do clique no chao e cursor durante a partida (estilo MOBA, arte propria).
## Contrato: tests/CONTRATO_cursor_d155.md. Input real, como tests/controles/test_attack_move.gd:
## cliques e movimento do mouse convertidos pela camera ativa, no mundo com relevo (D-117): todo
## ponto clicado leva a altura do chao (get_ground_height), nunca y = 0.

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const DATA: String = "res://data/cursor_clique.tres"
const CURSOR: String = "res://src/core/game_cursor.gd"
const SETTINGS: String = "res://src/core/cursor_settings.gd"
const SEED: int = 1001
const KIND_MOVE: String = "mover"
const KIND_ATTACK: String = "ataque"
const STATE_DEFAULT: String = "padrao"
const STATE_TARGET: String = "alvo"
const FEEDBACK_METHODS: Array[String] = [
	"get_pool", "show_move", "show_attack", "is_marker_visible", "get_marker_kind",
	"get_marker_position", "get_marker_target", "get_marker_time_left", "get_marker_scale",
	"get_marker_color", "get_active_count", "get_cursor_state",
]
const POS_TOL: float = 0.3
## Distancia minima (m) entre o ponto de um clique de movimento e qualquer inimigo.
const ENEMY_CLEAR: float = 2.5
const FOLLOW_TOL: float = 0.35
const MAX_LIFT: float = 0.15
const COLOR_TOL: float = 0.08
const FRAME_FORBIDDEN: PackedStringArray = [
	".new(", "duplicate(", "create_tween(", "instantiate(", "load(", "preload(", "Tween"]

var _settings_path: String = ""
var _saved_attack_move: Array = []


func before_each() -> void:
	super.before_each()
	_settings_path = unique_user_path("test_marcador_d155", "cfg")
	var s: GDScript = _script_or_null(SETTINGS)
	if s != null and s.has_method("set_default_path"):
		s.call(&"set_default_path", _settings_path)
	_saved_attack_move = InputMap.action_get_events(&"attack_move").duplicate() if InputMap.has_action(&"attack_move") else []


func after_each() -> void:
	if InputMap.has_action(&"attack_move"):
		InputMap.action_erase_events(&"attack_move")
		for ev: InputEvent in _saved_attack_move:
			InputMap.action_add_event(&"attack_move", ev)
	var s: GDScript = _script_or_null(SETTINGS)
	if s != null and s.has_method("set_default_path"):
		s.call(&"set_default_path", "")
	if _settings_path != "" and FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))
	var c: GDScript = _script_or_null(CURSOR)
	if c != null and c.has_method("reset_to_default"):
		c.call(&"reset_to_default")
	super.after_each()


# --- helpers -----------------------------------------------------------------

func _script_or_null(path: String) -> GDScript:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as GDScript


func _params() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("contrato: falta o recurso %s" % DATA)
		return null
	return load(DATA)


func _mode(enemies: Array) -> Node:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": enemies,
		"enemies_passive": true, "map_seed": SEED, "pickups": false})
	if m == null or not need_method(m, "get_player") or not need_method(m, "get_enemies") \
			or not need_method(m, "get_ground_height") or not need_method(m, "get_click_feedback"):
		return null
	return m


func _feedback(m: Node) -> Node:
	var f: Node = m.call(&"get_click_feedback") as Node
	if f == null:
		fail_test("contrato: get_click_feedback() devolveu nulo")
		return null
	if not (f is Node3D):
		fail_test("contrato: ClickFeedback precisa ser Node3D (e %s)" % f.get_class())
		return null
	for meth: String in FEEDBACK_METHODS:
		if not need_method(f, meth):
			return null
	return f


func _enemy(m: Node, i: int) -> Node3D:
	var es: Array = m.call(&"get_enemies") as Array
	if es.size() <= i:
		fail_test("esperava pelo menos %d inimigos" % (i + 1))
		return null
	var e: Node3D = es[i] as Node3D
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	return e


## Ponto no chao do relevo em (x, z).
func _ground(m: Node, x: float, z: float) -> Vector3:
	return Vector3(x, float(m.call(&"get_ground_height", x, z)), z)


func _on_screen(m: Node, p: Vector3) -> bool:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(p):
		return false
	var s: Vector2 = cam.unproject_position(p)
	var vr: Rect2 = m.get_viewport().get_visible_rect()
	var r: Rect2 = vr.grow(-0.08 * minf(vr.size.x, vr.size.y))
	return r.has_point(s)


## D-117: ponto andavel e na tela a 3-6 m da heroina com o maior desnivel em relacao a ela
## (prova que o marcador assenta no relevo, nao em y = 0 nem na altura dela). Longe dos inimigos
## (a mais de ENEMY_CLEAR m), para o clique direito ser movimento e nao ataque (PICK_RADIUS 1,2 m).
func _relief_point(m: Node) -> Vector3:
	var hero: Node3D = m.call(&"get_player") as Node3D
	var base: Vector3 = hero.global_position
	var enemies: Array = m.call(&"get_enemies") as Array
	var best: Vector3 = _ground(m, base.x - 3.0, base.z + 2.0)
	var best_dh: float = -1.0
	for ring: float in [3.0, 4.5, 6.0]:
		for k: int in 16:
			var a: float = TAU * k / 16.0
			var p: Vector3 = _ground(m, base.x + cos(a) * ring, base.z + sin(a) * ring)
			if m.has_method("is_walkable") and not bool(m.call(&"is_walkable", p.x, p.z)):
				continue
			var clear: bool = true
			for e: Variant in enemies:
				if e is Node3D and _ground_dist((e as Node3D).global_position, p) < ENEMY_CLEAR:
					clear = false
			if not clear:
				continue
			if not _on_screen(m, p):
				continue
			var dh: float = absf(p.y - base.y) + absf(p.y)
			if dh > best_dh:
				best_dh = dh
				best = p
	return best


func _screen(m: Node, world: Vector3) -> Variant:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
		return null
	return cam.unproject_position(world)


func _click(m: Node, world: Vector3, button: MouseButton) -> void:
	var at: Variant = _screen(m, world)
	if at == null:
		return
	var screen: Vector2 = at
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = screen
		ev.global_position = screen
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


func _hover(m: Node, world: Vector3) -> void:
	var at: Variant = _screen(m, world)
	if at == null:
		return
	var ev: InputEventMouseMotion = InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)
	await wait_process_frames(2)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


func _ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Marcador no ponto (x, z) e assentado no chao do relevo, com uma folga pequena.
func _assert_on_ground(m: Node, f: Node, point: Vector3, what: String) -> void:
	var at: Vector3 = f.call(&"get_marker_position")
	assert_lte(_ground_dist(at, point), POS_TOL, "%s: marcador no ponto do clique (veio %s, clique %s)" % [what, at, point])
	var h: float = float(m.call(&"get_ground_height", at.x, at.z))
	assert_between(at.y - h, -0.02, MAX_LIFT, "%s: marcador assentado no relevo (y %.2f, chao %.2f)" % [what, at.y, h])


func _count_nodes(n: Node) -> int:
	var c: int = 1
	for ch: Node in n.get_children(true):
		if ch is Unit or ch.name == &"Dying":
			continue
		c += _count_nodes(ch)
	return c


func _body(src: String, fn: String) -> String:
	var at: int = src.find("func %s(" % fn)
	if at < 0:
		return ""
	var nxt: int = src.find("\nfunc ", at + 1)
	return src.substr(at, nxt - at) if nxt >= 0 else src.substr(at)


static func _near(a: Color, b: Color, tol: float) -> bool:
	return absf(a.r - b.r) <= tol and absf(a.g - b.g) <= tol and absf(a.b - b.b) <= tol


func _setup(enemies: Array) -> Dictionary:
	var m: Node = _mode(enemies)
	if m == null:
		return {}
	var f: Node = _feedback(m)
	if f == null:
		return {}
	await wait_physics_frames(3)
	return {"m": m, "f": f, "hero": m.call(&"get_player")}


# === marcador de mover ========================================================

func test_clique_direito_no_chao_mostra_marcador_de_mover_no_relevo() -> void:
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var r: Resource = _params()
	assert_false(bool(f.call(&"is_marker_visible")), "nada antes do primeiro clique")
	var p: Vector3 = _relief_point(m)
	await _click(m, p, MOUSE_BUTTON_RIGHT)
	assert_true(bool(f.call(&"is_marker_visible")), "clique direito no chao mostra o marcador")
	assert_eq(str(f.call(&"get_marker_kind")), KIND_MOVE)
	assert_null(f.call(&"get_marker_target"), "mover nao tem alvo")
	_assert_on_ground(m, f, p, "mover")
	if r != null:
		var col: Color = f.call(&"get_marker_color")
		assert_true(_near(col, r.get("cor_mover") as Color, COLOR_TOL), "cor de mover (verde-folha), veio %s" % col.to_html())
		assert_lte(col.a, float(r.get("marker_alpha")) + 0.01, "translucido")


func test_marcador_encolhe_e_some_no_tempo_dos_dados() -> void:
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var r: Resource = _params()
	if r == null:
		return
	var dur: float = float(r.get("marker_duration_s"))
	await _click(m, _relief_point(m), MOUSE_BUTTON_RIGHT)
	var t0: float = float(f.call(&"get_marker_time_left"))
	var s0: float = float(f.call(&"get_marker_scale"))
	assert_between(t0, dur * 0.6, dur + 0.001, "comeca com o tempo cheio (%.2f de %.2f)" % [t0, dur])
	assert_gte(s0, 0.85, "comeca no tamanho cheio")
	await wait_seconds(dur * 0.6)
	if bool(f.call(&"is_marker_visible")):
		assert_lt(float(f.call(&"get_marker_scale")), s0 - 0.05, "encolhe ao longo do tempo")
		assert_lt(float(f.call(&"get_marker_time_left")), t0, "o tempo corre")
	await wait_seconds(dur * 0.4 + 0.25)
	assert_false(bool(f.call(&"is_marker_visible")), "some sozinho depois de marker_duration_s")
	assert_eq(str(f.call(&"get_marker_kind")), "", "sem marcador ativo")
	assert_eq(int(f.call(&"get_active_count")), 0)


func test_clique_novo_substitui_o_marcador() -> void:
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var hero: Node3D = w["hero"]
	var a: Vector3 = _ground(m, hero.global_position.x + 3.0, hero.global_position.z)
	var b: Vector3 = _ground(m, hero.global_position.x - 3.0, hero.global_position.z + 1.0)
	await _click(m, a, MOUSE_BUTTON_RIGHT)
	await wait_seconds(0.15)
	var t_mid: float = float(f.call(&"get_marker_time_left"))
	await _click(m, b, MOUSE_BUTTON_RIGHT)
	assert_eq(int(f.call(&"get_active_count")), 1, "um marcador por vez")
	_assert_on_ground(m, f, b, "segundo clique")
	assert_gt(float(f.call(&"get_marker_time_left")), t_mid, "o tempo reinicia no clique novo")


func test_clique_direito_que_cancela_o_a_vira_marcador_de_mover() -> void:
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var hero: Node3D = w["hero"]
	await _key(KEY_A)
	var p: Vector3 = _ground(m, hero.global_position.x + 2.5, hero.global_position.z + 2.0)
	await _click(m, p, MOUSE_BUTTON_RIGHT)
	assert_eq(str(f.call(&"get_marker_kind")), KIND_MOVE, "D-039: clique direito depois do A e movimento")
	_assert_on_ground(m, f, p, "cancelar o A")


# === marcador de ataque =======================================================

func test_clique_direito_no_inimigo_marca_ataque_e_acompanha_o_alvo() -> void:
	var w: Dictionary = await _setup([[4, 0, 0]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var e: Node3D = _enemy(m, 0)
	if e == null:
		return
	var r: Resource = _params()
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	assert_true(bool(f.call(&"is_marker_visible")), "clique no inimigo mostra o marcador")
	assert_eq(str(f.call(&"get_marker_kind")), KIND_ATTACK, "clique no inimigo = marcador de ataque")
	assert_true(is_same(f.call(&"get_marker_target"), e), "o marcador destaca o inimigo clicado")
	assert_lte(_ground_dist(f.call(&"get_marker_position"), e.global_position), FOLLOW_TOL, "marcador no inimigo")
	if r != null:
		var col: Color = f.call(&"get_marker_color")
		assert_true(_near(col, r.get("cor_ataque") as Color, COLOR_TOL), "cor de ataque (quente), veio %s" % col.to_html())
	# O inimigo se mexe: o marcador vai junto enquanto dura.
	var to: Vector3 = _ground(m, e.global_position.x + 1.2, e.global_position.z + 0.8)
	e.global_position = to
	await wait_process_frames(2)
	if bool(f.call(&"is_marker_visible")):
		var at: Vector3 = f.call(&"get_marker_position")
		assert_lte(_ground_dist(at, e.global_position), FOLLOW_TOL, "o marcador acompanha o alvo (veio %s, alvo %s)" % [at, e.global_position])
		var h: float = float(m.call(&"get_ground_height", at.x, at.z))
		assert_between(at.y - h, -0.02, MAX_LIFT, "no chao sob o alvo")
	else:
		fail_test("o marcador de ataque sumiu cedo demais (antes de 2 quadros)")


func test_a_mais_clique_com_inimigo_marca_o_inimigo_escolhido() -> void:
	var w: Dictionary = await _setup([[2, 0, 0], [0, 0, 6]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var near_click: Node3D = _enemy(m, 1)
	if _enemy(m, 0) == null or near_click == null:
		return
	await _key(KEY_A)
	await _click(m, _ground(m, 0.3, 4.8), MOUSE_BUTTON_LEFT)
	assert_eq(str(f.call(&"get_marker_kind")), KIND_ATTACK, "A + clique = marcador de ataque")
	assert_true(is_same(f.call(&"get_marker_target"), near_click), "D-053: marca o inimigo mais proximo do clique")
	assert_lte(_ground_dist(f.call(&"get_marker_position"), near_click.global_position), FOLLOW_TOL)


func test_a_mais_clique_sem_inimigo_marca_ataque_no_ponto() -> void:
	var w: Dictionary = await _setup([])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var p: Vector3 = _relief_point(m)
	await _key(KEY_A)
	await _click(m, p, MOUSE_BUTTON_LEFT)
	assert_true(bool(f.call(&"is_marker_visible")))
	assert_eq(str(f.call(&"get_marker_kind")), KIND_ATTACK, "attack-move no chao = marcador de ataque")
	assert_null(f.call(&"get_marker_target"), "sem inimigo vivo nao ha alvo")
	_assert_on_ground(m, f, p, "attack-move no chao")


func test_clique_esquerdo_sem_a_nao_marca() -> void:
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	await _click(m, _relief_point(m), MOUSE_BUTTON_LEFT)
	assert_false(bool(f.call(&"is_marker_visible")), "clique esquerdo sem A nao da ordem: sem marcador")


func test_a_remapeado_continua_marcando_ataque() -> void:
	var w: Dictionary = await _setup([])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	InputMap.action_erase_events(&"attack_move")
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_G
	InputMap.action_add_event(&"attack_move", ev)
	await _key(KEY_G)
	var p: Vector3 = _relief_point(m)
	await _click(m, p, MOUSE_BUTTON_LEFT)
	assert_eq(str(f.call(&"get_marker_kind")), KIND_ATTACK, "attack_move remapeado para G: G + clique marca ataque")
	_assert_on_ground(m, f, p, "attack-move remapeado")


# === origem da ordem, opcao e interferencia ===================================

func test_player_emite_order_marked_so_na_ordem_do_mouse() -> void:
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var hero: Node = w["hero"]
	if not hero.has_signal(&"order_marked"):
		fail_test("contrato: Player precisa do sinal order_marked(kind, point, target)")
		return
	var got: Array = []
	hero.connect(&"order_marked", func(kind: String, point: Vector3, target: Node3D) -> void:
		got.append([kind, point, target]))
	# Robos, simulacao e cenarios chamam command_move direto: nada de marcador.
	hero.call(&"command_move", _ground(m, 3.0, 3.0))
	await wait_process_frames(2)
	assert_eq(got.size(), 0, "command_move direto nao emite order_marked")
	assert_false(bool(f.call(&"is_marker_visible")), "command_move direto nao mostra marcador")
	var p: Vector3 = _relief_point(m)
	await _click(m, p, MOUSE_BUTTON_RIGHT)
	assert_eq(got.size(), 1, "o clique direito aceito emite order_marked uma vez")
	if got.size() >= 1:
		assert_eq(str(got[0][0]), KIND_MOVE)
		assert_lte(_ground_dist(got[0][1] as Vector3, p), POS_TOL)


func test_opcao_desligada_nao_mostra_marcador_mas_a_ordem_vale() -> void:
	var s: GDScript = need_script(SETTINGS)
	if s == null or not s.has_method("shared"):
		fail_test("contrato: CursorSettings.shared()")
		return
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var hero: Node3D = w["hero"]
	(s.call(&"shared") as Object).call(&"set_marker_enabled", false)  # vale na hora
	var p: Vector3 = _ground(m, hero.global_position.x + 4.0, hero.global_position.z + 1.0)
	var d0: float = _ground_dist(hero.global_position, p)
	await _click(m, p, MOUSE_BUTTON_RIGHT)
	assert_false(bool(f.call(&"is_marker_visible")), "opcao desligada: sem marcador")
	await wait_seconds(0.5)
	assert_lt(_ground_dist(hero.global_position, p), d0 - 0.5, "a heroina anda do mesmo jeito")
	(s.call(&"shared") as Object).call(&"set_marker_enabled", true)
	await _click(m, p, MOUSE_BUTTON_RIGHT)
	assert_true(bool(f.call(&"is_marker_visible")), "religada: o marcador volta sem reabrir o modo")


func test_com_marcador_a_heroina_anda_igual() -> void:
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var hero: Node3D = w["hero"]
	var p: Vector3 = _ground(m, hero.global_position.x + 4.0, hero.global_position.z - 1.0)
	var d0: float = _ground_dist(hero.global_position, p)
	await _click(m, p, MOUSE_BUTTON_RIGHT)
	await wait_seconds(0.5)
	assert_lt(_ground_dist(hero.global_position, p), d0 - 0.5, "o clique direito continua movendo a heroina")


func test_pool_sem_nos_novos_e_sem_alocar_por_quadro() -> void:
	var w: Dictionary = await _setup([[4, 0, 0]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var hero: Node3D = w["hero"]
	var e: Node3D = _enemy(m, 0)
	if e == null:
		return
	var pool: Array = f.call(&"get_pool") as Array
	assert_between(pool.size(), 2, 4, "pool pequeno criado de antemao")
	var ids: Dictionary = {}
	for n: Variant in pool:
		if n is Node:
			ids[(n as Node).get_instance_id()] = true
			assert_true((n as Node).is_inside_tree(), "marcador do pool ja esta na arvore")
	var sc: Script = f.get_script() as Script
	if sc is GDScript:
		var src: String = (sc as GDScript).source_code
		for fn: String in ["_process", "_physics_process"]:
			var body: String = _body(src, fn)
			for bad: String in FRAME_FORBIDDEN:
				assert_false(body.contains(bad), "ClickFeedback.%s nao aloca (achou '%s')" % [fn, bad])
		assert_false(src.contains("set_input_as_handled"), "ClickFeedback nunca consome o input")
	# aquecimento: um de cada tipo
	await _click(m, _ground(m, hero.global_position.x + 2.0, hero.global_position.z + 2.0), MOUSE_BUTTON_RIGHT)
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	await wait_process_frames(2)
	var before: int = _count_nodes(m)
	for i: int in 20:
		var target: Vector3 = e.global_position if i % 3 == 0 else _ground(m, hero.global_position.x + 2.0 + (i % 4), hero.global_position.z - 2.0 + (i % 5))
		await _click(m, target, MOUSE_BUTTON_RIGHT)
		assert_lte(int(f.call(&"get_active_count")), 1, "um marcador por vez (clique %d)" % i)
		var visible_ids: Array = []
		for n: Node in f.find_children("*", "Node3D", true, false):
			if n is VisualInstance3D and (n as VisualInstance3D).is_visible_in_tree():
				var top: Node = n
				while top.get_parent() != f and top.get_parent() != null:
					top = top.get_parent()
				visible_ids.append(top.get_instance_id())
		for id: int in visible_ids:
			assert_true(ids.has(id), "o marcador visivel e um no do pool (clique %d)" % i)
	await wait_process_frames(2)
	assert_lte(_count_nodes(m), before, "20 cliques nao criam nos (pool)")


func test_marcador_nao_tapa_nem_pega_clique() -> void:
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty():
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	await _click(m, _relief_point(m), MOUSE_BUTTON_RIGHT)
	var geoms: int = 0
	var stack: Array[Node] = [f]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children(true))
		assert_false(n is CollisionObject3D, "sem colisor no marcador (%s)" % n.name)
		assert_false(n is Control, "sem Control no marcador (%s)" % n.name)
		if n is GeometryInstance3D:
			geoms += 1
			var g: GeometryInstance3D = n
			assert_eq(g.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s sem sombra" % n.name)
			var box: AABB = g.get_aabb()
			var s: Vector3 = g.global_transform.basis.get_scale()
			assert_lte(maxf(box.size.x * s.x, box.size.z * s.z), 2.0, "%s pequeno (cabe em 2 m)" % n.name)
	assert_gt(geoms, 0, "o marcador desenha alguma geometria")


# === cursor na partida ========================================================

func test_cursor_alvo_sobre_inimigo_e_padrao_no_chao() -> void:
	var c: GDScript = need_script(CURSOR)
	var w: Dictionary = await _setup([[4, 0, 0]])
	if w.is_empty() or c == null:
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var e: Node3D = _enemy(m, 0)
	if e == null:
		return
	await _hover(m, _ground(m, -4.0, 3.0))
	assert_eq(str(f.call(&"get_cursor_state")), STATE_DEFAULT, "mouse no chao longe dos inimigos: padrao")
	await _hover(m, e.global_position)
	assert_eq(str(f.call(&"get_cursor_state")), STATE_TARGET, "mouse sobre o inimigo: alvo")
	assert_eq(str(c.call(&"get_applied_state")), STATE_TARGET, "o cursor aplicado acompanha (alvo)")
	await _hover(m, _ground(m, -4.0, 3.0))
	assert_eq(str(f.call(&"get_cursor_state")), STATE_DEFAULT, "saiu de cima: padrao")
	assert_eq(str(c.call(&"get_applied_state")), STATE_DEFAULT)


func test_cursor_alvo_com_a_armado() -> void:
	var c: GDScript = need_script(CURSOR)
	var w: Dictionary = await _setup([[-12, 0, -12]])
	if w.is_empty() or c == null:
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var hero: Node3D = w["hero"]
	var p: Vector3 = _ground(m, hero.global_position.x + 3.0, hero.global_position.z + 3.0)
	await _hover(m, p)
	assert_eq(str(f.call(&"get_cursor_state")), STATE_DEFAULT)
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_A
	ev.keycode = KEY_A
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_process_frames(2)
	assert_eq(str(f.call(&"get_cursor_state")), STATE_TARGET, "A armado: cursor de ataque")
	assert_eq(str(c.call(&"get_applied_state")), STATE_TARGET)
	var up: InputEventKey = ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _click(m, p, MOUSE_BUTTON_LEFT)
	await wait_process_frames(2)
	assert_eq(str(f.call(&"get_cursor_state")), STATE_DEFAULT, "confirmado o attack-move no chao: volta ao padrao")


func test_cursor_padrao_na_pausa_e_ao_sair_do_modo() -> void:
	var c: GDScript = need_script(CURSOR)
	var w: Dictionary = await _setup([[4, 0, 0]])
	if w.is_empty() or c == null or not need_method(w["m"], "pause"):
		return
	var m: Node = w["m"]
	var f: Node = w["f"]
	var e: Node3D = _enemy(m, 0)
	if e == null:
		return
	await _hover(m, e.global_position)
	assert_eq(str(c.call(&"get_applied_state")), STATE_TARGET)
	m.call(&"pause")
	await wait_process_frames(2)
	assert_eq(str(c.call(&"get_applied_state")), STATE_DEFAULT, "D-102: na pausa o cursor fica no padrao")
	# Clique durante a pausa nao vira ordem nem marcador.
	await _click(m, _ground(m, -3.0, 2.0), MOUSE_BUTTON_RIGHT)
	assert_false(bool(f.call(&"is_marker_visible")), "pausado: sem marcador")
	m.call(&"resume")
	await _hover(m, e.global_position)
	assert_eq(str(c.call(&"get_applied_state")), STATE_TARGET, "de volta ao jogo, alvo de novo")
	m.get_parent().remove_child(m)
	await wait_process_frames(1)
	assert_eq(str(c.call(&"get_applied_state")), STATE_DEFAULT, "o modo saindo da arvore volta ao padrao")
