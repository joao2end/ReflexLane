extends "res://tests/_support/contract_test.gd"
## D-086: camera do Kiting no estilo LoL (substitui o enquadramento fixo da clareira da D-074).
##   - Nenhum salto automatico para o centro do mapa: nem na clareira central, nem em lugar
##     nenhum. Bug do usuario: com a heroina na beira da clareira, clicar para entrar nela
##     levava a camera para o centro e a deixava fixa, e a heroina sumia da tela.
##   - Y alterna camera travada (padrao; segue a heroina suavemente) e camera livre.
##   - Camera livre: mouse na borda da tela desloca a camera (edge pan, velocidade em dados,
##     res://data/camera_kiting.tres) e a roda do meio arrastada tambem move.
##   - Espaco segurado centraliza na heroina enquanto estiver pressionado (D-033); na camera
##     travada isso nao muda nada alem de centralizar.
##   - O foco da camera fica dentro dos limites do mapa (get_map_bounds, D-074).
##   - As teclas entram no remapeamento de controles (Y = toggle_camera_lock; roda do meio =
##     camera_drag, acao de mouse so leitura).
## Contrato: tests/CONTRATO_mapa_kiting.md, secao "Camera (D-086)".
## O foco da camera e medido pela propria Camera3D (raio central no plano da altura da
## heroina), nunca por um getter do jogo.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const DATA: String = "res://data/camera_kiting.tres"
const BINDINGS: String = "res://src/core/key_bindings.gd"
const ACTION_TOGGLE: String = "toggle_camera_lock"
const ACTION_DRAG: String = "camera_drag"
const ACTION_CENTER: String = "center_camera"
const CONTROLLER_API: PackedStringArray = ["is_locked", "set_locked", "set_pointer_for_test",
	"clear_pointer_for_test"]
const TPS: float = 60.0

## Foco "na heroina" depois de assentar.
const FOLLOW_TOL: float = 1.5
## Atraso maximo do foco enquanto ela anda (camera travada, suave).
const FOLLOW_LAG_MAX: float = 2.5
## Sem salto: o foco nunca anda mais que isto num frame de fisica enquanto segue.
const MAX_FOCUS_STEP: float = 0.5
const SETTLE_SECONDS: float = 1.5
## Camera livre parada: o foco anda menos que isto com a heroina andando.
const FREE_STILL_TOL: float = 0.3
## Edge pan: velocidade (m/s) aceitavel nos dados e tolerancia relativa da medida.
const PAN_SPEED_MIN: float = 8.0
const PAN_SPEED_MAX: float = 40.0
const PAN_MARGIN_MIN: float = 1.0
const PAN_MARGIN_MAX: float = 40.0
const PAN_FRAMES: int = 24
const PAN_REL_TOL: float = 0.25
const PAN_DIR_COS: float = 0.95
const PAN_SPEED_OVERRIDE: float = 10.0
## Arrastar com o botao do meio: 10 passos de 20 px.
const DRAG_STEPS: int = 10
const DRAG_STEP_PX: float = 20.0
const DRAG_MIN_MOVE: float = 1.5
const DRAG_MAX_PERP_FRAC: float = 0.35
## Heroina "na tela": dentro do retangulo da viewport encolhido por esta fracao de cada lado.
const ON_SCREEN_INSET: float = 0.1
## Regressao: ponto de partida fora da clareira (|x| ou |z| > OLD_HALF + 2) e destino dentro.
const OLD_HALF: float = 15.0
const ENTRY_OUT_MIN: float = 17.0
const ENTRY_DISTANCES: Array[float] = [24.0, 23.0, 22.0, 21.0, 20.0, 19.0, 18.0]
const ENTRY_INSIDE: float = 8.0

var _saved_map: Dictionary = {}
var _data_restore: Dictionary = {}


func before_each() -> void:
	super()
	_saved_map.clear()
	for a: String in _all_actions():
		if InputMap.has_action(a):
			_saved_map[a] = InputMap.action_get_events(a).duplicate()


func after_each() -> void:
	# Nunca deixar espaco/meio do mouse presos entre testes.
	_key_event(KEY_SPACE, false)
	_middle(false, Vector2.ZERO)
	for a: String in _saved_map:
		InputMap.action_erase_events(a)
		for ev: InputEvent in _saved_map[a]:
			InputMap.action_add_event(a, ev)
	_saved_map.clear()
	if not _data_restore.is_empty():
		var r: Resource = load(DATA)
		if r != null:
			for k: String in _data_restore:
				r.set(k, _data_restore[k])
	_data_restore.clear()
	super()


# === helpers ====================================================================================

func _all_actions() -> Array[String]:
	var out: Array[String] = []
	for a: String in Rules.KEY_ACTIONS:
		out.append(a)
	for a: String in Rules.MOUSE_ACTIONS:
		out.append(a)
	for a: String in [ACTION_TOGGLE, ACTION_DRAG]:
		if not out.has(a):
			out.append(a)
	return out


## D-117: altura do chao da heroina quando o modo nasceu (o chao tem relevo; antes os focos da
## camera livre eram medidos no plano y = 0).
var _floor_y: float = 0.0


func _mode(player_pos: Array) -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": player_pos,
		"enemies": [[-12, 0, 12]], "enemies_passive": true})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_player", "get_map_bounds", "is_walkable", "get_ground_height"]:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(3)
	(m.call(&"get_player") as Node).call(&"grant_invulnerability", 999.0)
	_floor_y = (m.call(&"get_player") as Node3D).global_position.y
	return m


func _controller(m: Node) -> Object:
	if not need_method(m, "get_camera_controller"):
		return null
	var c: Object = m.call(&"get_camera_controller") as Object
	if c == null:
		fail_test("contrato: get_camera_controller() devolveu null (D-086)")
		return null
	for meth: String in CONTROLLER_API:
		if not need_method(c, meth):
			return null
	return c


func _cam(m: Node) -> Camera3D:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
	return cam


func _player(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


## Ponto do chao no centro da tela, na altura y.
func _focus(cam: Camera3D, y: float) -> Vector3:
	var fwd: Vector3 = -cam.global_transform.basis.z
	var hit: Variant = Plane(Vector3.UP, y).intersects_ray(cam.global_position, fwd)
	return hit if hit != null else Vector3(INF, INF, INF)


func _gap(cam: Camera3D, p: Node3D) -> float:
	var pp: Vector3 = p.global_position
	var f: Vector3 = _focus(cam, pp.y)
	return Vector2(f.x - pp.x, f.z - pp.z).length()


func _flat2(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Eixo do chao que corresponde a "direita da tela" e "cima da tela".
func _screen_right(cam: Camera3D) -> Vector2:
	return _flat2(cam.global_transform.basis.x).normalized()


func _screen_up(cam: Camera3D) -> Vector2:
	return _flat2(-cam.global_transform.basis.z).normalized()


func _view_size(m: Node) -> Vector2:
	return m.get_viewport().get_visible_rect().size


func _on_screen(m: Node, cam: Camera3D, p: Node3D) -> bool:
	var size: Vector2 = _view_size(m)
	var r: Rect2 = Rect2(size * ON_SCREEN_INSET, size * (1.0 - 2.0 * ON_SCREEN_INSET))
	return r.has_point(cam.unproject_position(p.global_position))


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _key_event(code: Key, pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _tap(code: Key) -> void:
	_key_event(code, true)
	await _frames(2)
	_key_event(code, false)
	await _frames(2)


func _middle(pressed: bool, at: Vector2) -> void:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_MIDDLE
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	ev.button_mask = MOUSE_BUTTON_MASK_MIDDLE if pressed else 0
	Input.parse_input_event(ev)


func _drag(from: Vector2, step: Vector2) -> void:
	_middle(true, from)
	await _frames(2)
	var at: Vector2 = from
	for i: int in DRAG_STEPS:
		at += step
		var mv: InputEventMouseMotion = InputEventMouseMotion.new()
		mv.position = at
		mv.global_position = at
		mv.relative = step
		mv.screen_relative = step
		mv.button_mask = MOUSE_BUTTON_MASK_MIDDLE
		Input.parse_input_event(mv)
		await _frames(1)
	_middle(false, at)
	await _frames(2)


## Clique real (botao direito = mover, D-004) no ponto do mundo, pela camera ativa.
func _right_click(m: Node, world: Vector3) -> void:
	var cam: Camera3D = _cam(m)
	if cam == null:
		return
	var screen: Vector2 = cam.unproject_position(world)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_RIGHT
		ev.pressed = pressed
		ev.position = screen
		ev.global_position = screen
		Input.parse_input_event(ev)
		await _frames(1)


func _data() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("contrato: falta %s (velocidade do edge pan em dados, D-086)" % DATA)
		return null
	var r: Resource = load(DATA)
	if r == null:
		fail_test("contrato: %s nao carregou como Resource" % DATA)
	return r


## Volta para a camera travada, espera assentar na heroina e solta a camera.
func _free_on_hero(m: Node, c: Object) -> void:
	c.call(&"set_pointer_for_test", _view_size(m) * 0.5, _view_size(m))
	c.call(&"set_locked", true)
	await wait_seconds(SETTLE_SECONDS)
	c.call(&"set_locked", false)
	await _frames(2)


## Caminho reto andavel (D-117: em qualquer altura) de fora da clareira (|x| ou |z| >= ENTRY_OUT_MIN) ate dentro dela.
## {from: Vector3, to: Vector3} ou {} se o mapa nao tiver.
func _entry(m: Node) -> Dictionary:
	var dirs: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
		Vector2(1, 1).normalized(), Vector2(-1, 1).normalized(), Vector2(1, -1).normalized(),
		Vector2(-1, -1).normalized()]
	for d: float in ENTRY_DISTANCES:
		for dir: Vector2 in dirs:
			var a: Vector2 = dir * d
			if maxf(absf(a.x), absf(a.y)) < ENTRY_OUT_MIN:
				continue
			var ok: bool = true
			var s: float = d
			while s >= ENTRY_INSIDE - 0.01:
				var q: Vector2 = dir * s
				# D-117: o caminho so precisa ser andavel (antes tambem em y = 0, plano).
				if not bool(m.call(&"is_walkable", q.x, q.y)):
					ok = false
					break
				s -= 0.5
			if ok:
				var b: Vector2 = dir * ENTRY_INSIDE
				# D-117: pontas na altura do chao (as distancias 3D abaixo usam este y).
				return {"from": Vector3(a.x, float(m.call(&"get_ground_height", a.x, a.y)), a.y),
					"to": Vector3(b.x, float(m.call(&"get_ground_height", b.x, b.y)), b.y)}
	return {}


# === acoes e controles ==========================================================================

func test_d086_acoes_da_camera_nas_regras_e_no_input_map() -> void:
	assert_eq(int(Rules.KEY_ACTIONS.get(ACTION_TOGGLE, -1)), KEY_Y,
		"D-086: Rules.KEY_ACTIONS deveria ter %s = KEY_Y" % ACTION_TOGGLE)
	assert_eq(int(Rules.MOUSE_ACTIONS.get(ACTION_DRAG, -1)), MOUSE_BUTTON_MIDDLE,
		"D-086: Rules.MOUSE_ACTIONS deveria ter %s = MOUSE_BUTTON_MIDDLE" % ACTION_DRAG)
	assert_true(InputMap.has_action(ACTION_TOGGLE), "falta a acao %s no Input Map" % ACTION_TOGGLE)
	assert_true(InputMap.has_action(ACTION_DRAG), "falta a acao %s no Input Map" % ACTION_DRAG)
	var keys: Array[int] = []
	var buttons: Array[int] = []
	for a: String in [ACTION_TOGGLE, ACTION_DRAG]:
		if not InputMap.has_action(a):
			continue
		for ev: InputEvent in InputMap.action_get_events(a):
			if ev is InputEventKey and a == ACTION_TOGGLE:
				keys.append((ev as InputEventKey).physical_keycode)
			if ev is InputEventMouseButton and a == ACTION_DRAG:
				buttons.append((ev as InputEventMouseButton).button_index)
	assert_has(keys, KEY_Y, "%s -> Y no Input Map" % ACTION_TOGGLE)
	assert_has(buttons, MOUSE_BUTTON_MIDDLE, "%s -> botao do meio no Input Map" % ACTION_DRAG)
	# D-033 continua: espaco centraliza.
	assert_eq(int(Rules.KEY_ACTIONS.get(ACTION_CENTER, -1)), KEY_SPACE)


func test_d086_y_pode_ser_remapeado_e_continua_alternando() -> void:
	var s: GDScript = need_script(BINDINGS)
	if s == null:
		return
	var b: Object = s.new(unique_user_path("test_controles_cam", "cfg"))
	assert_true(bool(b.call(&"rebind", ACTION_TOGGLE, KEY_U)), "D-086: %s entra no remapeamento" % ACTION_TOGGLE)
	b.call(&"apply")
	var m: Node = await _mode([0, 0, 0])
	if m == null:
		return
	var c: Object = _controller(m)
	if c == null:
		return
	c.call(&"set_pointer_for_test", _view_size(m) * 0.5, _view_size(m))
	assert_true(bool(c.call(&"is_locked")), "comeca travada")
	await _tap(KEY_U)
	assert_false(bool(c.call(&"is_locked")), "a tecla nova (U) solta a camera")
	await _tap(KEY_Y)
	assert_false(bool(c.call(&"is_locked")), "a tecla antiga (Y) nao faz mais nada")
	await _tap(KEY_U)
	assert_true(bool(c.call(&"is_locked")), "U trava de novo")


# === travada (padrao) ===========================================================================

func test_comeca_travada_e_y_alterna() -> void:
	var m: Node = await _mode([0, 0, 0])
	if m == null:
		return
	var c: Object = _controller(m)
	if c == null:
		return
	c.call(&"set_pointer_for_test", _view_size(m) * 0.5, _view_size(m))
	assert_true(bool(c.call(&"is_locked")), "D-086: a camera comeca travada (padrao)")
	await _tap(KEY_Y)
	assert_false(bool(c.call(&"is_locked")), "Y solta a camera")
	await _tap(KEY_Y)
	assert_true(bool(c.call(&"is_locked")), "Y de novo trava")


func test_parada_na_beira_da_clareira_a_camera_fica_nela() -> void:
	# Antes: dentro da clareira a camera enquadrava o centro (0, 0) e a heroina ficava de lado.
	for pos: Array in [[12, 0, -12], [-13, 0, 4]]:
		var m: Node = await _mode(pos)
		if m == null:
			return
		var cam: Camera3D = _cam(m)
		if cam == null:
			return
		await wait_seconds(SETTLE_SECONDS)
		var p: Node3D = _player(m)
		assert_lt(_gap(cam, p), FOLLOW_TOL,
			"D-086: sem enquadramento fixo da clareira; heroina em %s, foco em %s" % [p.global_position, _focus(cam, p.global_position.y)])
		m.queue_free()
		await _frames(2)


func test_bug_entrar_na_clareira_nao_leva_a_camera_ao_centro() -> void:
	var m: Node = await _mode([0, 0, 0])
	if m == null:
		return
	var cam: Camera3D = _cam(m)
	if cam == null:
		return
	var e: Dictionary = _entry(m)
	assert_false(e.is_empty(), "contrato: sem caminho plano de fora da clareira (>= %.0f m) ate dentro dela" % ENTRY_OUT_MIN)
	if e.is_empty():
		return
	var p: Node3D = _player(m)
	p.call(&"reset_to", e["from"])
	await wait_seconds(SETTLE_SECONDS)
	assert_lt(_gap(cam, p), FOLLOW_TOL, "sanidade: fora da clareira a camera ja segue")
	# O usuario clica (botao direito) para entrar na clareira.
	await _right_click(m, e["to"])
	var speed: float = float(p.call(&"current_move_speed"))
	var frames: int = int(((e["from"] as Vector3).distance_to(e["to"]) / maxf(speed, 0.5) + 2.0) * TPS)
	var last: Vector3 = _focus(cam, p.global_position.y)
	var worst_gap: float = 0.0
	var worst_step: float = 0.0
	var off_screen: int = 0
	var where: Vector3 = Vector3.ZERO
	for i: int in frames:
		await get_tree().physics_frame
		var f: Vector3 = _focus(cam, p.global_position.y)
		var g: float = _gap(cam, p)
		if g > worst_gap:
			worst_gap = g
			where = p.global_position
		worst_step = maxf(worst_step, _flat2(f - last).length())
		last = f
		if not _on_screen(m, cam, p):
			off_screen += 1
	assert_lt(p.global_position.distance_to(e["to"]), 1.0, "sanidade: ela chegou dentro da clareira")
	assert_lt(worst_gap, FOLLOW_LAG_MAX,
		"D-086: a camera continua seguindo ao entrar na clareira (pior distancia %.2f m com ela em %s)" % [worst_gap, where])
	assert_lt(worst_step, MAX_FOCUS_STEP, "D-086: sem salto da camera (maior passo num frame %.2f m)" % worst_step)
	assert_eq(off_screen, 0, "D-086: a heroina nunca sai da tela (%d frames fora)" % off_screen)
	await wait_seconds(SETTLE_SECONDS)
	assert_lt(_gap(cam, p), FOLLOW_TOL, "parada dentro da clareira, a camera fica nela (nao vai para o centro)")


func test_travada_ignora_o_mouse_na_borda() -> void:
	var m: Node = await _mode([8, 0, -6])
	if m == null:
		return
	var c: Object = _controller(m)
	var cam: Camera3D = _cam(m)
	if c == null or cam == null:
		return
	var size: Vector2 = _view_size(m)
	c.call(&"set_pointer_for_test", Vector2(size.x - 1.0, size.y * 0.5), size)
	await wait_seconds(1.0)
	assert_true(bool(c.call(&"is_locked")))
	assert_lt(_gap(cam, _player(m)), FOLLOW_TOL, "camera travada: mouse na borda nao desloca a camera")


func test_travada_espaco_so_centraliza() -> void:
	var m: Node = await _mode([6, 0, 4])
	if m == null:
		return
	var c: Object = _controller(m)
	var cam: Camera3D = _cam(m)
	if c == null or cam == null:
		return
	c.call(&"set_pointer_for_test", _view_size(m) * 0.5, _view_size(m))
	await wait_seconds(SETTLE_SECONDS)
	var p: Node3D = _player(m)
	assert_lt(_gap(cam, p), FOLLOW_TOL, "travada: ja esta na heroina")
	_key_event(KEY_SPACE, true)
	await _frames(20)
	assert_lt(_gap(cam, p), FOLLOW_TOL, "espaco segurado: continua na heroina")
	assert_true(bool(c.call(&"is_locked")), "espaco nao muda o modo da camera")
	_key_event(KEY_SPACE, false)
	await _frames(20)
	assert_lt(_gap(cam, p), FOLLOW_TOL, "soltar o espaco na camera travada nao mexe em nada")
	assert_true(bool(c.call(&"is_locked")))


# === livre ======================================================================================

func test_livre_fica_parada_quando_a_heroina_anda() -> void:
	var m: Node = await _mode([0, 0, 0])
	if m == null:
		return
	var c: Object = _controller(m)
	var cam: Camera3D = _cam(m)
	if c == null or cam == null:
		return
	await _free_on_hero(m, c)
	var p: Node3D = _player(m)
	var f0: Vector3 = _focus(cam, _floor_y)
	p.call(&"command_move", Vector3(6, 0, 3))
	await wait_seconds(2.0)
	assert_gt(p.global_position.length(), 3.0, "sanidade: ela andou")
	assert_lt(_flat2(_focus(cam, _floor_y) - f0).length(), FREE_STILL_TOL,
		"D-086: camera livre nao segue a heroina")
	c.call(&"set_locked", true)
	await wait_seconds(SETTLE_SECONDS)
	assert_lt(_gap(cam, p), FOLLOW_TOL, "travar de novo volta a seguir a heroina")


func test_dados_do_edge_pan() -> void:
	var r: Resource = _data()
	if r == null:
		return
	for prop: String in ["edge_pan_speed", "edge_pan_margin_px"]:
		if not need_prop(r, prop):
			return
	assert_between(float(r.get("edge_pan_speed")), PAN_SPEED_MIN, PAN_SPEED_MAX,
		"edge_pan_speed (m/s) razoavel")
	assert_between(float(r.get("edge_pan_margin_px")), PAN_MARGIN_MIN, PAN_MARGIN_MAX,
		"edge_pan_margin_px razoavel")


func test_livre_mouse_na_borda_desloca_a_camera() -> void:
	var r: Resource = _data()
	if r == null or not need_prop(r, "edge_pan_speed"):
		return
	var speed: float = float(r.get("edge_pan_speed"))
	var m: Node = await _mode([0, 0, 0])
	if m == null:
		return
	var c: Object = _controller(m)
	var cam: Camera3D = _cam(m)
	if c == null or cam == null:
		return
	var size: Vector2 = _view_size(m)
	var basis0: Basis = cam.global_transform.basis
	var right: Vector2 = _screen_right(cam)
	var up: Vector2 = _screen_up(cam)
	var cases: Array = [
		["direita", Vector2(size.x - 1.0, size.y * 0.5), right],
		["esquerda", Vector2(0.0, size.y * 0.5), -right],
		["cima", Vector2(size.x * 0.5, 0.0), up],
		["baixo", Vector2(size.x * 0.5, size.y - 1.0), -up],
	]
	for cs: Array in cases:
		await _free_on_hero(m, c)
		var f0: Vector3 = _focus(cam, _floor_y)
		c.call(&"set_pointer_for_test", cs[1], size)
		await _frames(PAN_FRAMES)
		c.call(&"set_pointer_for_test", size * 0.5, size)
		var mv: Vector2 = _flat2(_focus(cam, _floor_y) - f0)
		var want: float = speed * float(PAN_FRAMES) / TPS
		assert_almost_eq(mv.length(), want, want * PAN_REL_TOL,
			"borda %s: anda edge_pan_speed x tempo (%.2f m, esperado %.2f)" % [cs[0], mv.length(), want])
		if mv.length() > 0.01:
			assert_gt(mv.normalized().dot(cs[2] as Vector2), PAN_DIR_COS,
				"borda %s: anda para o lado da borda na tela (mov %s)" % [cs[0], mv])
	assert_true(cam.global_transform.basis.is_equal_approx(basis0), "D-003: o angulo da camera nao muda")
	# Mouse no meio da tela: nada se move.
	var f1: Vector3 = _focus(cam, _floor_y)
	await _frames(PAN_FRAMES)
	assert_lt(_flat2(_focus(cam, _floor_y) - f1).length(), 0.05, "mouse longe da borda: camera parada")


func test_velocidade_do_edge_pan_vem_dos_dados() -> void:
	var r: Resource = _data()
	if r == null or not need_prop(r, "edge_pan_speed"):
		return
	_data_restore["edge_pan_speed"] = r.get("edge_pan_speed")
	r.set("edge_pan_speed", PAN_SPEED_OVERRIDE)
	var m: Node = await _mode([0, 0, 0])
	if m == null:
		return
	var c: Object = _controller(m)
	var cam: Camera3D = _cam(m)
	if c == null or cam == null:
		return
	var size: Vector2 = _view_size(m)
	await _free_on_hero(m, c)
	var f0: Vector3 = _focus(cam, _floor_y)
	c.call(&"set_pointer_for_test", Vector2(size.x - 1.0, size.y * 0.5), size)
	await _frames(PAN_FRAMES)
	var got: float = _flat2(_focus(cam, _floor_y) - f0).length()
	var want: float = PAN_SPEED_OVERRIDE * float(PAN_FRAMES) / TPS
	assert_almost_eq(got, want, want * PAN_REL_TOL,
		"%s com edge_pan_speed = %.0f: anda %.2f m (esperado %.2f)" % [DATA, PAN_SPEED_OVERRIDE, got, want])


func test_livre_arrastar_com_o_botao_do_meio_move_a_camera() -> void:
	var m: Node = await _mode([0, 0, 0])
	if m == null:
		return
	var c: Object = _controller(m)
	var cam: Camera3D = _cam(m)
	if c == null or cam == null:
		return
	var size: Vector2 = _view_size(m)
	var center: Vector2 = size * 0.5
	var right: Vector2 = _screen_right(cam)
	var up: Vector2 = _screen_up(cam)
	# Mouse para a direita: a camera vai para a direita da tela (como no LoL).
	# Mouse para baixo (y da tela cresce): a camera vai para baixo da tela.
	for cs: Array in [["direita", Vector2(DRAG_STEP_PX, 0.0), right],
			["baixo", Vector2(0.0, DRAG_STEP_PX), -up]]:
		await _free_on_hero(m, c)
		var f0: Vector3 = _focus(cam, _floor_y)
		await _drag(center, cs[1])
		var mv: Vector2 = _flat2(_focus(cam, _floor_y) - f0)
		var axis: Vector2 = cs[2]
		var along: float = mv.dot(axis)
		var perp: float = absf(mv.dot(Vector2(-axis.y, axis.x)))
		assert_gt(along, DRAG_MIN_MOVE,
			"D-086: arrastar com o meio para %s move a camera para la (mov %s)" % [cs[0], mv])
		assert_lt(perp, maxf(absf(along), 0.1) * DRAG_MAX_PERP_FRAC, "arrasto %s: sem desvio de lado (mov %s)" % [cs[0], mv])
		# Soltou o botao: a camera para.
		var f1: Vector3 = _focus(cam, _floor_y)
		await _frames(10)
		assert_lt(_flat2(_focus(cam, _floor_y) - f1).length(), 0.05, "soltou o meio: camera parada")


func test_livre_espaco_centraliza_enquanto_segurado() -> void:
	var m: Node = await _mode([0, 0, 0])
	if m == null:
		return
	var c: Object = _controller(m)
	var cam: Camera3D = _cam(m)
	if c == null or cam == null:
		return
	var size: Vector2 = _view_size(m)
	var p: Node3D = _player(m)
	await _free_on_hero(m, c)
	c.call(&"set_pointer_for_test", Vector2(size.x - 1.0, size.y * 0.5), size)
	await wait_seconds(0.6)
	c.call(&"set_pointer_for_test", size * 0.5, size)
	assert_gt(_gap(cam, p), 3.0, "sanidade: a camera livre saiu de cima da heroina")
	_key_event(KEY_SPACE, true)
	await wait_seconds(0.5)
	assert_lt(_gap(cam, p), FOLLOW_TOL, "D-033/D-086: espaco segurado centraliza na heroina")
	# Segurando, ela anda e a camera vai junto.
	p.call(&"command_move", p.global_position + Vector3(-5, 0, 2))
	var worst: float = 0.0
	for i: int in int(1.5 * TPS):
		await get_tree().physics_frame
		worst = maxf(worst, _gap(cam, p))
	assert_lt(worst, FOLLOW_LAG_MAX, "espaco segurado: segue a heroina andando (pior %.2f m)" % worst)
	_key_event(KEY_SPACE, false)
	await _frames(2)
	var at_release: Vector3 = p.global_position
	await wait_seconds(0.5)
	var f: Vector3 = _focus(cam, at_release.y)
	assert_lt(_flat2(f - at_release).length(), FOLLOW_TOL,
		"D-086: soltar o espaco nao faz a camera saltar de volta (foco %s, heroina %s)" % [f, at_release])
	assert_false(bool(c.call(&"is_locked")), "espaco nao trava a camera")
	# Solto o espaco, a camera continua livre: ela anda e a camera fica.
	var f0: Vector3 = _focus(cam, _floor_y)
	p.call(&"command_move", p.global_position + Vector3(5, 0, 0))
	await wait_seconds(1.0)
	assert_lt(_flat2(_focus(cam, _floor_y) - f0).length(), FREE_STILL_TOL, "livre de novo depois de soltar o espaco")


func test_livre_foco_nunca_sai_do_mapa() -> void:
	var r: Resource = _data()
	if r == null or not need_prop(r, "edge_pan_speed"):
		return
	var speed: float = maxf(float(r.get("edge_pan_speed")), 1.0)
	var m: Node = await _mode([0, 0, 0])
	if m == null:
		return
	var c: Object = _controller(m)
	var cam: Camera3D = _cam(m)
	if c == null or cam == null:
		return
	var b: Rect2 = m.call(&"get_map_bounds")
	var size: Vector2 = _view_size(m)
	var seconds: float = minf(b.size.length() / speed + 1.0, 10.0)
	for corner: Vector2 in [Vector2(size.x - 1.0, 0.0), Vector2(0.0, size.y - 1.0),
			Vector2(0.0, 0.0), Vector2(size.x - 1.0, size.y - 1.0)]:
		await _free_on_hero(m, c)
		c.call(&"set_pointer_for_test", corner, size)
		var outside: int = 0
		var example: Vector3 = Vector3.ZERO
		for i: int in int(seconds * TPS):
			await get_tree().physics_frame
			var f: Vector3 = _focus(cam, _floor_y)
			if not b.grow(0.01).has_point(_flat2(f)):
				outside += 1
				example = f
		var fe: Vector3 = _focus(cam, _floor_y)
		assert_eq(outside, 0, "mouse no canto %s: foco saiu do mapa %s %d frames (ex.: %s)" % [corner, b, outside, example])
		assert_gt(_flat2(fe).distance_to(b.get_center()), minf(b.size.x, b.size.y) * 0.25,
			"sanidade: mouse no canto %s levou a camera para longe do centro (foco %s)" % [corner, fe])
	c.call(&"set_pointer_for_test", size * 0.5, size)
