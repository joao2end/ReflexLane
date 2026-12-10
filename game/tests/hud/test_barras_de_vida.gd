extends "res://tests/_support/contract_test.gd"
## Barras de vida legiveis na camera isometrica (D-003). Hoje a barra e uma caixa deitada que
## aparece como um traco verde inclinado; ela precisa ficar de frente para a camera.
## Contrato (ver tests/CONTRATO_barras_indicador.md):
##   - todo alvo com vida (jogador, inimigos do Kiting, minions do Farm) tem um filho direto
##     "HealthBar" (Node3D) acima da cabeca;
##   - a barra encara a camera ativa: o eixo z global da barra fica a menos de 5 graus do eixo z
##     global da camera e o eixo x a menos de 5 graus do eixo x da camera (barra na horizontal
##     da tela). Billboard do motor (BILLBOARD_ENABLED em todas as geometrias da barra) tambem vale;
##   - HealthBar.get_fill_ratio() -> float == hp / max_hp (1.0 cheia, 0.0 vazia).

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const FARM: String = "res://src/modes/farm/farm_mode.tscn"
const MAX_FACING_ERROR_DEG: float = 5.0
## A barra fica acima da cabeca: pelo menos isto acima da origem (pes) da unidade...
const MIN_BAR_HEIGHT: float = 1.0
## ...e centrada sobre ela no chao (distancia horizontal maxima).
const MAX_BAR_GROUND_OFFSET: float = 0.5
const RATIO_EPS: float = 0.01


func after_each() -> void:
	# Nunca deixar o espaco "preso" entre testes.
	_space(false)
	super()


func _kiting(player_pos: Array, enemies: Array) -> Node:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": player_pos, "enemies": enemies, "enemies_passive": true})
	if m == null or not need_method(m, "get_player") or not need_method(m, "get_enemies"):
		return null
	return m


func _farm() -> Node:
	var m: Node = spawn_mode(FARM, {"elo": "ouro", "first_wave_delay": 0.0, "wave_damage_enabled": false})
	if m == null or not need_method(m, "get_player") or not need_method(m, "get_minions"):
		return null
	return m


func _cam(m: Node) -> Camera3D:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
	return cam


## Barra para checar orientacao/posicao (nao exige get_fill_ratio, para que a falha de
## orientacao apareca separada da falha de preenchimento).
func _bar_node(unit: Node) -> Node3D:
	if unit == null:
		fail_test("unidade nula")
		return null
	var b: Node3D = unit.get_node_or_null(^"HealthBar") as Node3D
	if b == null:
		fail_test("contrato: %s nao tem o filho HealthBar (Node3D)" % unit.name)
	return b


func _bar(unit: Node) -> Node3D:
	if unit == null:
		fail_test("unidade nula")
		return null
	var b: Node3D = unit.get_node_or_null(^"HealthBar") as Node3D
	if b == null:
		fail_test("contrato: %s nao tem o filho HealthBar (Node3D)" % unit.name)
		return null
	if not need_method(b, "get_fill_ratio"):
		return null
	return b


func _space(pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.keycode = KEY_SPACE
	ev.pressed = pressed
	Input.parse_input_event(ev)


## Geometrias da barra (ela mesma e descendentes).
func _geometries(n: Node, out: Array[GeometryInstance3D]) -> void:
	if n is GeometryInstance3D:
		out.append(n as GeometryInstance3D)
	for c: Node in n.get_children():
		_geometries(c, out)


func _is_engine_billboard(g: GeometryInstance3D) -> bool:
	if g is SpriteBase3D:
		return (g as SpriteBase3D).billboard == BaseMaterial3D.BILLBOARD_ENABLED
	if g is Label3D:
		return (g as Label3D).billboard == BaseMaterial3D.BILLBOARD_ENABLED
	var mat: BaseMaterial3D = g.material_override as BaseMaterial3D
	return mat != null and mat.billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED


## true quando o proprio motor vira toda a barra para a camera (billboard).
func _all_engine_billboard(bar: Node3D) -> bool:
	var gs: Array[GeometryInstance3D] = []
	_geometries(bar, gs)
	if gs.is_empty():
		return false
	for g: GeometryInstance3D in gs:
		if not _is_engine_billboard(g):
			return false
	return true


## Erro (graus) entre a orientacao global da barra e a da camera: max(eixo z, eixo x).
func _facing_error_deg(bar: Node3D, cam: Camera3D) -> float:
	if _all_engine_billboard(bar):
		return 0.0
	var b: Basis = bar.global_basis
	var cb: Basis = cam.global_basis
	if b.z.length() < 1.0e-6 or b.x.length() < 1.0e-6:
		return 180.0
	var ez: float = rad_to_deg(b.z.normalized().angle_to(cb.z.normalized()))
	var ex: float = rad_to_deg(b.x.normalized().angle_to(cb.x.normalized()))
	return maxf(ez, ex)


func _check_bar(unit: Node3D, cam: Camera3D, label: String) -> void:
	var bar: Node3D = _bar_node(unit)
	if bar == null or cam == null:
		return
	var err: float = _facing_error_deg(bar, cam)
	assert_lt(err, MAX_FACING_ERROR_DEG, "%s: a barra deve encarar a camera (erro %.1f graus)" % [label, err])
	var up: float = bar.global_position.y - unit.global_position.y
	assert_gte(up, MIN_BAR_HEIGHT, "%s: barra acima da cabeca" % label)
	var flat: Vector2 = Vector2(bar.global_position.x - unit.global_position.x, bar.global_position.z - unit.global_position.z)
	assert_lte(flat.length(), MAX_BAR_GROUND_OFFSET, "%s: barra centrada sobre a unidade" % label)
	assert_true(bar.is_visible_in_tree(), "%s: barra visivel com vida > 0" % label)


func _ratio(bar: Node3D) -> float:
	return float(bar.call(&"get_fill_ratio"))


# --- orientacao ---------------------------------------------------------------

func test_kiting_jogador_e_inimigos_tem_barra_de_frente_para_a_camera() -> void:
	var m: Node = _kiting([0, 0, 0], [[4, 0, 0], [-3, 0, 3]])
	if m == null:
		return
	await wait_physics_frames(3)
	var cam: Camera3D = _cam(m)
	_check_bar(m.call(&"get_player") as Node3D, cam, "jogador")
	for e: Node in m.call(&"get_enemies") as Array:
		_check_bar(e as Node3D, cam, "inimigo %s" % e.name)


func test_farm_jogador_e_minions_tem_barra_de_frente_para_a_camera() -> void:
	var m: Node = _farm()
	if m == null:
		return
	await wait_physics_frames(3)
	var minions: Array = m.call(&"get_minions") as Array
	assert_gt(minions.size(), 0, "com first_wave_delay 0 a primeira wave ja nasceu")
	# Minions andando pela lane: a barra continua de frente para a camera.
	await wait_seconds(0.5)
	var cam: Camera3D = _cam(m)
	_check_bar(m.call(&"get_player") as Node3D, cam, "jogador")
	for mi: Node in m.call(&"get_minions") as Array:
		_check_bar(mi as Node3D, cam, "minion %s" % mi.name)


func test_barra_continua_de_frente_com_a_camera_centralizada() -> void:
	var m: Node = _kiting([6, 0, 4], [[9, 0, 4]])
	if m == null:
		return
	await wait_physics_frames(3)
	var cam: Camera3D = _cam(m)
	if cam == null:
		return
	var cam0: Vector3 = cam.global_position
	_space(true)
	await wait_physics_frames(3)
	assert_gt(cam.global_position.distance_to(cam0), 1.0, "sanidade: espaco centraliza a camera no jogador (D-033)")
	_check_bar(m.call(&"get_player") as Node3D, cam, "jogador (camera centralizada)")
	var es: Array = m.call(&"get_enemies") as Array
	if es.size() > 0:
		_check_bar(es[0] as Node3D, cam, "inimigo (camera centralizada)")
	_space(false)
	await wait_physics_frames(3)
	_check_bar(m.call(&"get_player") as Node3D, cam, "jogador (camera de volta)")


func test_barra_continua_de_frente_depois_que_o_jogador_anda() -> void:
	var m: Node = _kiting([0, 0, 0], [[-10, 0, -10]])
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	await wait_physics_frames(3)
	p.call(&"command_move", Vector3(4, 0, 3))
	await wait_seconds(1.0)
	_check_bar(p, _cam(m), "jogador depois de andar")


# --- preenchimento ------------------------------------------------------------

func test_inimigo_cheio_e_depois_do_dano() -> void:
	var m: Node = _kiting([0, 0, 0], [[4, 0, 0]])
	if m == null:
		return
	await wait_physics_frames(3)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	var bar: Node3D = _bar(e)
	if bar == null:
		return
	assert_almost_eq(_ratio(bar), 1.0, RATIO_EPS, "comeca cheia")
	var max_hp: float = num(e, "max_hp")
	e.call(&"take_damage", max_hp * 0.4, true)
	await wait_physics_frames(2)
	assert_almost_eq(_ratio(bar), num(e, "hp") / max_hp, RATIO_EPS, "fill = hp / max_hp depois do dano")
	assert_almost_eq(_ratio(bar), 0.6, RATIO_EPS)
	_check_bar(e, _cam(m), "inimigo ferido")


func test_minion_perde_vida_e_a_barra_acompanha() -> void:
	var m: Node = _farm()
	if m == null:
		return
	await wait_physics_frames(3)
	var minions: Array = m.call(&"get_minions") as Array
	if minions.is_empty():
		fail_test("sem minions")
		return
	var mi: Node3D = minions[0] as Node3D
	var bar: Node3D = _bar(mi)
	if bar == null:
		return
	var max_hp: float = num(mi, "max_hp")
	for frac: float in [0.25, 0.25, 0.3]:
		mi.call(&"take_damage", max_hp * frac, true)
		await wait_physics_frames(1)
		assert_almost_eq(_ratio(bar), num(mi, "hp") / max_hp, RATIO_EPS, "fill acompanha a vida")
	assert_almost_eq(_ratio(bar), 0.2, RATIO_EPS)


func test_jogador_ferido_mostra_a_vida_na_barra() -> void:
	var m: Node = _farm()
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	await wait_physics_frames(3)
	var bar: Node3D = _bar(p)
	if bar == null:
		return
	assert_almost_eq(_ratio(bar), 1.0, RATIO_EPS, "jogador comeca cheio")
	var max_hp: float = num(p, "max_hp")
	p.call(&"take_hit", max_hp * 0.5, "teste")
	await wait_physics_frames(2)
	assert_almost_eq(_ratio(bar), num(p, "hp") / max_hp, RATIO_EPS, "fill = hp / max_hp do jogador")
	assert_almost_eq(_ratio(bar), 0.5, RATIO_EPS)
	_check_bar(p, _cam(m), "jogador ferido")
