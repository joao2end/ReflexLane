extends "res://tests/_support/terreno_reflexo.gd"
## D-106 (1): so no Reflexo com a estrada ligada, a Investida (E) sempre avanca para frente na
## estrada (em direcao ao horizonte = -direcao da estrada); o cursor so inclina a direcao para os
## lados, ate 45 graus, e nunca para tras (cursor atras dela: dash para frente). Distancia,
## ease-out, atravessar obstaculos e trilhos seguem a D-092/D-099. Estrada desligada e Kiting
## nao mudam (guardas). Inclui a regressao do relato "o dash volta para uma posicao anterior"
## (a barreira que chega pela estrada durante o dash nao pode joga-la para tras no fim) e a guarda
## da projecao do cursor no chao com a camera em perspectiva.
## Contrato: tests/CONTRATO_d106_reflexo.md. Andam quadro a quadro de fisica (tick_frames).

const KIT_PATH: String = "res://data/kit_jogavel.tres"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const PLAYER_API: PackedStringArray = ["cast_e_dash", "is_e_dashing", "cooldown_remaining"]
## Tolerancia de angulo (graus) e de posicao (m).
const ANG_TOL: float = 0.5
const POS_TOL: float = 0.05
## D-106: maior inclinacao lateral do dash (graus).
const MAX_TILT: float = 45.0


# --- apoio ---------------------------------------------------------------------------------

func kit() -> Resource:
	var k: Resource = ResourceLoader.load(KIT_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	if k == null:
		fail_test("falta %s" % KIT_PATH)
	return k


func dash_dist() -> float:
	return num(kit(), "e_dash_distance")


func dash_frames() -> int:
	return frames_of(num(kit(), "e_dash_seconds"))


## D-109: com a estrada a investida termina com um embalo para frente (dado do kit; 0 sem ele).
func carry() -> float:
	var k: Resource = kit()
	return float(k.get("e_dash_carry_distance")) if k != null and "e_dash_carry_distance" in k else 0.0


func carry_frames() -> int:
	var k: Resource = kit()
	if k == null or not ("e_dash_carry_seconds" in k):
		return 0
	return frames_of(float(k.get("e_dash_carry_seconds")))


## Deslocamento total com a estrada (dash + embalo, D-109) e a tolerancia do embalo (x0,8..1,1).
func road_dist() -> float:
	return dash_dist() + carry()


func road_tol() -> float:
	return POS_TOL + carry() * 0.2


func reflexo(cfg: Dictionary = {}) -> Array:
	var full: Dictionary = {"elo": "ouro", "road_speed": 0.0}
	full.merge(cfg, true)
	var m: Node = await mode(full)
	if m == null:
		return []
	var p: Player = player(m)
	if p == null:
		fail_test("sem heroina")
		return []
	for meth: String in PLAYER_API:
		if not need_method(p, meth):
			return []
	return [m, p]


## Ponto do chao a `r` m dela, `deg` graus a partir da frente (-direcao da estrada), positivo
## para o lado +c (eixo atravessado).
func aim(m: Node, from: Vector3, deg: float, r: float = 6.0) -> Vector3:
	var a: float = deg_to_rad(deg)
	return from + at(m, -r * cos(a), r * sin(a))


## Angulo (graus) do deslocamento `v` no chao, medido da frente, positivo para +c.
func angle_of(m: Node, v: Vector3) -> float:
	var f: float = -along_of(m, flat(v))
	var c: float = cross_of(m, flat(v))
	return rad_to_deg(atan2(c, f))


func ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Dash para `point`; devolve o deslocamento no chao depois de dash_frames + embalo (D-109) + 4 quadros.
func dash_to(p: Player, point: Vector3) -> Vector3:
	var start: Vector3 = p.global_position
	p.call(&"cast_e_dash", point)
	await tick_frames(dash_frames() + carry_frames() + 4)
	var d: Vector3 = p.global_position - start
	d.y = 0.0
	return d


func move_mouse_to(m: Node, world: Vector3) -> void:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
		return
	var screen: Vector2 = cam.unproject_position(world)
	var mv: InputEventMouseMotion = InputEventMouseMotion.new()
	mv.position = screen
	mv.global_position = screen
	Input.parse_input_event(mv)
	await tick_frames(1)


func press(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await tick_frames(1)


func dash_logs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Log.find("combat", "ability"):
		var d: Dictionary = data_of(e)
		if str(d.get("slot", "")) == "e" and str(d.get("kind", "")) == "dash":
			out.append(e)
	return out


## Confere um dash com o cursor a `deg` graus: sai a `want` graus, distancia cheia.
func check_tilt(deg: float, want: float, why: String) -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var d: Vector3 = await dash_to(p, aim(m, p.global_position, deg))
	assert_almost_eq(d.length(), road_dist(), road_tol(), "%s: distancia cheia + embalo (D-092/D-099/D-109)" % why)
	assert_almost_eq(angle_of(m, d), want, ANG_TOL, "%s: cursor a %.0f graus -> dash a %.0f graus (saiu %.1f)" % [why, deg, want, angle_of(m, d)])
	assert_gt(-along_of(m, flat(d)), 0.0, "%s: sempre para frente (D-106)" % why)


# --- direcao -------------------------------------------------------------------------------

func test_cursor_a_frente_dash_reto() -> void:
	await check_tilt(0.0, 0.0, "cursor a frente")


func test_cursor_inclinado_ate_45_graus_segue_o_cursor() -> void:
	await check_tilt(30.0, 30.0, "cursor 30 graus para +c")
	await check_tilt(-20.0, -20.0, "cursor 20 graus para -c")


func test_cursor_alem_de_45_graus_fica_em_45() -> void:
	await check_tilt(60.0, MAX_TILT, "cursor 60 graus")
	await check_tilt(-75.0, -MAX_TILT, "cursor -75 graus")


func test_cursor_ao_lado_vai_45_graus_para_frente() -> void:
	await check_tilt(90.0, MAX_TILT, "cursor de lado (+c)")
	await check_tilt(-90.0, -MAX_TILT, "cursor de lado (-c)")


func test_cursor_atras_dash_para_frente() -> void:
	await check_tilt(180.0, 0.0, "cursor bem atras")


func test_cursor_atras_na_diagonal_inclina_45_para_frente() -> void:
	await check_tilt(135.0, MAX_TILT, "cursor atras na diagonal +c")
	await check_tilt(-135.0, -MAX_TILT, "cursor atras na diagonal -c")


## Cursor em cima dela (sem direcao) depois de ela andar para tras: o dash vai para frente,
## nao para onde ela olha.
func test_cursor_em_cima_dela_depois_de_andar_para_tras_vai_para_frente() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	p.command_move(p.global_position + at(m, 1.5, 0.0))
	await tick_frames(40)
	var d: Vector3 = await dash_to(p, p.global_position)
	assert_almost_eq(d.length(), road_dist(), road_tol(), "distancia cheia + embalo (D-109)")
	assert_almost_eq(angle_of(m, d), 0.0, ANG_TOL, "D-106: sem direcao do cursor, reto para frente (saiu %.1f graus)" % angle_of(m, d))


func test_log_dir_e_a_direcao_de_verdade() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var d: Vector3 = await dash_to(p, aim(m, p.global_position, 150.0))
	var logs: Array[Dictionary] = dash_logs()
	assert_eq(logs.size(), 1, "um log combat/ability do dash")
	if logs.size() == 1:
		var dir: Vector2 = arr_v2(data_of(logs[0]).get("dir", null))
		assert_almost_eq(dir.dot(flat(d).normalized()), 1.0, 0.001, "D-021: dir do log = direcao real do dash (inclinada para frente)")


# --- tecla E com o cursor de verdade (camera em perspectiva) --------------------------------

## O relato do usuario: com a camera atras dela, a parte de baixo da tela e o chao ATRAS dela.
## Apontar ali e apertar E fazia o dash voltar. D-106: vai para frente.
func test_tecla_e_com_cursor_atras_na_tela_avanca() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var start: Vector3 = p.global_position
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	assert_gt(cam.unproject_position(start + at(m, 3.0, 0.0)).y, cam.unproject_position(start).y,
		"pre-condicao: o chao atras dela fica mais embaixo na tela (camera atras, D-091)")
	await move_mouse_to(m, start + at(m, 3.0, 0.0))
	await press(KEY_E)
	await tick_frames(dash_frames() + carry_frames() + 4)
	var d: Vector3 = p.global_position - start
	assert_almost_eq(d.length(), road_dist(), road_tol(), "dash cheio + embalo (D-109)")
	assert_almost_eq(angle_of(m, d), 0.0, ANG_TOL, "D-106: E com o cursor atras dela avanca reto (saiu %.1f graus)" % angle_of(m, d))


## Guarda da projecao do cursor no chao com a camera em perspectiva (D-091): o ponto sob o mouse
## e o ponto do chao de verdade, mesmo depois de ela andar de lado e a camera seguir com atraso.
func test_tecla_e_segue_o_cursor_projetado_com_a_camera_em_perspectiva() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	assert_eq(cam.projection, Camera3D.PROJECTION_PERSPECTIVE, "pre-condicao: camera em perspectiva (D-091)")
	for round_i: int in 2:
		if round_i == 1:
			## anda de lado: a camera segue com atraso (ReflexoRoadCamera)
			p.command_move(p.global_position + at(m, 0.0, -3.0))
			await tick_frames(30)
			p.stop()
			await tick_frames(2)
			await wait_until(func() -> bool: return float(p.call(&"cooldown_remaining", "e")) <= 0.0, 8.0)
		var start: Vector3 = p.global_position
		await move_mouse_to(m, aim(m, start, 30.0, 5.0))
		await press(KEY_E)
		await tick_frames(dash_frames() + 4)
		var d: Vector3 = p.global_position - start
		d.y = 0.0
		assert_almost_eq(angle_of(m, d), 30.0, 1.5,
			"cursor projetado no chao certo (rodada %d): dash a 30 graus (saiu %.1f)" % [round_i, angle_of(m, d)])


# --- regressao: "o dash volta para uma posicao anterior" -----------------------------------

## A barreira vem pela estrada durante o dash (0,18 s). Se o fim do dash for resolvido com a
## barreira onde ela estava no comando, o fim cai dentro dela quando o dash acaba e a estrada a
## joga de volta para tras da barreira (e a arrasta). D-092 (termina logo depois do solido) e
## D-106 (sempre para frente): ela termina do lado do horizonte da barreira, onde a barreira estara
## no fim do dash, e nunca anda para tras.
func check_incoming_barrier(road: float) -> void:
	var s: Array = await reflexo({"road_speed": road})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var depth: float = g("barrier_depth")
	var dist: float = dash_dist()
	var n: int = dash_frames()
	var moved: float = road * float(n) * dt()
	## No comando a barreira esta livre do fim do dash (folga = metade do quanto ela anda no dash);
	## no fim do dash ela cobre o ponto onde o dash acabaria.
	var s_b: float = -(dist + depth * 0.5 + body() + moved * 0.5)
	var bar: int = add(m, "barreira", at(m, s_b, 0.0), 3.0)
	assert_gt(bar, -1, "pre-condicao: barreira criada")
	var r0: Rect2 = rect_of(patch(m, bar))
	var start: Vector3 = p.global_position
	assert_gte(rect_dist(flat(start + at(m, -dist, 0.0)), r0), body() - 0.001, "pre-condicao: no comando o fim do dash esta livre")
	var track: Array[float] = [along_of(m, flat(start))]
	p.call(&"cast_e_dash", start + at(m, -20.0, 0.0))
	for i: int in n + 15:
		await tick_frames(1)
		track.append(along_of(m, flat(p.global_position)))
	var worst: float = 0.0
	var worst_i: int = -1
	for i: int in range(1, track.size()):
		if track[i] - track[i - 1] > worst:
			worst = track[i] - track[i - 1]
			worst_i = i
	assert_lte(worst, 0.001, "estrada %.1f m/s: nunca volta para tras (voltou %.2f m no quadro %d; dash = %d quadros; s: %s)"
		% [road, worst, worst_i, n, str(track.map(func(v: float) -> float: return snappedf(v, 0.01)))])
	var r_end: Rect2 = rect_of(patch(m, bar))
	var sp: Vector2 = span(r_end, dir2(m))
	var end2: Vector2 = flat(p.global_position)
	assert_gte(rect_dist(end2, r_end), body() - 0.02, "nao fica dentro da barreira")
	assert_lt(along_of(m, end2), sp.x, "D-092: termina do lado do horizonte da barreira (s %.2f, frente dela %.2f)" % [along_of(m, end2), sp.x])
	assert_eq(hits(m), 0, "nao e acerto")


func test_barreira_que_chega_durante_o_dash_nao_joga_para_tras() -> void:
	await check_incoming_barrier(4.5)


func test_barreira_que_chega_durante_o_dash_estrada_rapida() -> void:
	await check_incoming_barrier(7.0)


# --- guardas -------------------------------------------------------------------------------

## D-106 so vale com a estrada: sem estrada o dash segue o cursor como na D-092 (ate para tras).
func test_estrada_desligada_dash_segue_o_cursor_ate_para_tras() -> void:
	var s: Array = await reflexo({"terrain": "off"})
	if s.is_empty():
		return
	var p: Player = s[1]
	var start: Vector3 = p.global_position
	p.call(&"cast_e_dash", start + Vector3(0, 0, 10))
	await tick_frames(dash_frames() + 4)
	assert_lt(ground_dist(p.global_position, start + Vector3(0, 0, dash_dist())), POS_TOL,
		"estrada desligada: o dash vai para o cursor (D-092), inclusive para +z")


func test_kiting_sem_dash() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Player = m.call(&"get_player") as Player
	assert_false(bool(p.get("e_dash_enabled")), "no Kiting o E nao e dash")
	var start: Vector3 = p.global_position
	if p.has_method("cast_e_dash"):
		p.call(&"cast_e_dash", start + Vector3(0, 0, -5))
		await tick_frames(12)
	assert_lt(ground_dist(p.global_position, start), 0.001, "cast_e_dash nao anda no Kiting")
