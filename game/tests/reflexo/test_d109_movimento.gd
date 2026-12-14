extends "res://tests/_support/levas_d109.gd"
## D-109 (2): so no Reflexo com a estrada, o movimento fica mais realista sem atraso de entrada:
## aceleracao e freada curtas (dados), inclinacao do corpo na direcao do movimento (limitada), passada
## no ritmo da velocidade dela em relacao ao chao que corre, controle lateral reduzido e embalo no ar,
## pouso com compressao e poeira do pool. Kiting e estrada desligada: instantaneo e sem inclinacao
## (guardas). Contrato: tests/CONTRATO_levas_reflexo.md.

const PIVOT_ROAD: float = 1.5


func road(cfg: Dictionary = {}) -> Array:
	var full: Dictionary = {"elo": "ouro", "road_speed": 0.0}
	full.merge(cfg, true)
	var m: Node = await mode(full)
	if m == null:
		return []
	return [m, player(m)]


## Anda para o lado (c, sem cruzar a estrada estreita) ou ao longo (s).
func dir3(m: Node, along: bool, sgn: float = 1.0) -> Vector3:
	var v: Vector2 = dir2(m) if along else cross2(m)
	return Vector3(v.x, 0.0, v.y) * sgn


func model_of(p: Player) -> UnitModel:
	return p.call(&"get_model") as UnitModel


func pitch_deg(p: Player) -> float:
	var um: UnitModel = model_of(p)
	return rad_to_deg(um.model.rotation.x) if um != null and um.model != null else NAN


# =============================================================================
# Dados
# =============================================================================

func test_dados_do_movimento() -> void:
	if not move_ok():
		return
	assert_between(g("move_accel_seconds"), 0.08, 0.18, "D-109: aceleracao curta (~0,1-0,15 s)")
	assert_between(g("move_decel_seconds"), 0.05, 0.12, "D-109: freada curta (~0,1 s)")
	assert_between(g("lean_max_deg"), 4.0, 15.0, "inclinacao limitada")
	assert_between(g("air_steer"), 0.15, 0.5, "controle no ar reduzido")


# =============================================================================
# Aceleracao e freada, sem atraso
# =============================================================================

func test_comando_responde_no_mesmo_quadro_e_acelera() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var full: float = full_step(p)
	p.command_move(p.global_position + dir3(m, true, -1.0) * 20.0)
	var tr: Array[Vector3] = await record(p, frames_of(g2("move_accel_seconds")) + 10)
	var st: Array[float] = steps_of(tr)
	assert_gt(st[0], 0.0, "D-109: anda ja no quadro seguinte ao comando (sem atraso)")
	assert_lte(st[0], 0.6 * full, "D-109: sem velocidade cheia instantanea (1o passo %.4f, cheio %.4f)" % [st[0], full])
	var reach: int = -1
	for i: int in st.size():
		assert_lte(st[i], full * 1.01 + 0.0001, "nunca passa da velocidade cheia (passo %d)" % i)
		if reach < 0 and st[i] >= 0.95 * full:
			reach = i + 1
	var n: int = frames_of(g2("move_accel_seconds"))
	assert_between(reach, n / 2, n + 1, "chega a 95%% da cheia em ~move_accel_seconds (%d quadros, alvo %d)" % [reach, n])
	assert_lt(along_of(m, flat(tr[1])), along_of(m, flat(tr[0])), "na direcao do comando")


func test_parar_freia_curto() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var full: float = full_step(p)
	var v: float = p.current_move_speed()
	p.command_move(p.global_position + dir3(m, true, -1.0) * 20.0)
	await tick_frames(frames_of(g2("move_accel_seconds")) + 10)
	var x0: Vector3 = p.global_position
	p.stop()
	var tr: Array[Vector3] = await record(p, frames_of(g2("move_decel_seconds")) + 10)
	var st: Array[float] = steps_of(tr)
	assert_gt(st[0], 0.0, "D-109: nao para seco (ainda anda no quadro seguinte)")
	assert_lt(st[0], full, "ja freando no quadro do stop")
	var stop_at: int = -1
	for i: int in st.size():
		if stop_at < 0 and st[i] < 0.001:
			stop_at = i
	assert_between(stop_at, 1, frames_of(g2("move_decel_seconds")) + 1, "para em ~move_decel_seconds (%d)" % stop_at)
	var glide: float = flat(tr[tr.size() - 1]).distance_to(flat(x0))
	assert_lte(glide, v * g2("move_decel_seconds") * 0.75 + 0.02, "deslize curto (%.3f m)" % glide)


func test_chega_no_ponto_sem_passar() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var target: Vector3 = p.global_position + dir3(m, true, -1.0) * 3.0
	p.command_move(target)
	var tr: Array[Vector3] = await record(p, frames_of(3.0 / p.current_move_speed() + 1.0))
	var over: float = 0.0
	for q: Vector3 in tr:
		over = maxf(over, along_of(m, flat(target)) - along_of(m, flat(q)))
	assert_lte(over, 0.05, "nao passa do ponto mais que 5 cm (passou %.3f)" % over)
	assert_lt(flat(tr[tr.size() - 1]).distance_to(flat(target)), 0.05, "para no ponto")


func test_guardas_kiting_e_estrada_desligada_continuam_instantaneos() -> void:
	var off: Node = await mode({"elo": "ouro", "terrain": "off"})
	if off != null:
		var p: Player = player(off)
		p.command_move(p.global_position + Vector3(10, 0, 0))
		var tr: Array[Vector3] = await record(p, 3)
		assert_almost_eq(steps_of(tr)[0], full_step(p), 0.001, "estrada desligada: velocidade cheia no 1o quadro (como hoje)")
		p.stop()
		var tr2: Array[Vector3] = await record(p, 2)
		assert_lt(steps_of(tr2)[0], 0.001, "estrada desligada: para no quadro do stop")
		assert_almost_eq(pitch_deg(p), 0.0, 0.5, "estrada desligada: sem inclinacao")
	var k: Node = spawn_mode(KITING_SCENE, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]], "enemies_passive": true})
	if k == null:
		return
	await wait_physics_frames(3)
	var kp: Player = k.call(&"get_player") as Player
	kp.command_move(kp.global_position + Vector3(8, 0, 0))
	var kt: Array[Vector3] = await record(kp, 10)
	assert_almost_eq(steps_of(kt)[0], kp.current_move_speed() * dt(), 0.002, "Kiting: velocidade cheia no 1o quadro")
	assert_almost_eq(pitch_deg(kp), 0.0, 0.5, "Kiting: sem inclinacao andando")


# =============================================================================
# Inclinacao e passada
# =============================================================================

func test_inclina_para_frente_correndo_e_limitado() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	p.command_move(p.global_position + dir3(m, true, -1.0) * 30.0)
	var worst: float = 0.0
	for i: int in frames_of(g2("move_accel_seconds")) + 30:
		await tick_frames(1)
		worst = maxf(worst, absf(pitch_deg(p)))
	var lean: float = pitch_deg(p)
	assert_between(lean, 1.0, g2("lean_max_deg") + 0.5, "D-109: corpo inclinado para frente correndo (%.2f graus)" % lean)
	assert_lte(worst, g2("lean_max_deg") + 0.5, "nunca passa de lean_max_deg andando (%.2f)" % worst)
	p.command_move(p.global_position + dir3(m, false) * 3.0)
	for i: int in 20:
		await tick_frames(1)
		assert_lte(absf(pitch_deg(p)), g2("lean_max_deg") + 0.5, "virando: inclinacao limitada")
	p.stop()
	await tick_frames(frames_of(0.5))
	assert_almost_eq(pitch_deg(p), 0.0, 0.5, "parada: sem inclinacao")


func test_passada_no_ritmo_da_velocidade_relativa_ao_chao() -> void:
	var s: Array = await road({"road_speed": PIVOT_ROAD})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var um: UnitModel = model_of(p)
	if um == null or um.player == null:
		fail_test("sem modelo/AnimationPlayer")
		return
	var rd: Vector3 = (m.call(&"get_road_direction") as Vector3) * road_speed(m)
	var paces: Array[float] = []
	for sgn: float in [-1.0, 1.0]:
		p.command_move(p.global_position + dir3(m, true, sgn) * 6.0)
		await tick_frames(frames_of(g2("move_accel_seconds")) + 6)
		var a: Vector3 = p.global_position
		await tick_frames(1)
		var v: Vector3 = (p.global_position - a) * tps()
		v.y = 0.0
		var rel: float = (v - rd).length()
		assert_eq(str(um.current()), "run", "D-109: andando na estrada toca a corrida (%s)" % sgn)
		assert_almost_eq(um.player.speed_scale, UnitModel.road_run_playback(rel), 0.05,
			"passada no ritmo de |v - v_estrada| = %.2f m/s (%s)" % [rel, "frente" if sgn < 0 else "tras"])
		paces.append(um.player.speed_scale)
		p.stop()
		await tick_frames(frames_of(0.3))
	assert_gt(paces[0], paces[1] + 0.1, "para frente (contra a estrada) a passada e mais rapida que para tras")


# =============================================================================
# Ar e pouso
# =============================================================================

func test_no_ar_mantem_o_embalo_ao_parar() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	if not need_method(p, "cast_space_jump"):
		return
	var v: float = p.current_move_speed()
	p.command_move(p.global_position + dir3(m, true, -1.0) * 30.0)
	await tick_frames(frames_of(g2("move_accel_seconds")) + 10)
	p.call(&"cast_space_jump")
	await tick_frames(1)
	var x0: Vector3 = p.global_position
	p.stop()
	var tr: Array[Vector3] = [x0]
	while airborne(p) and tr.size() < 120:
		await tick_frames(1)
		tr.append(p.global_position)
	var glide: float = flat(tr[tr.size() - 1]).distance_to(flat(x0))
	var want: float = 0.8 * v * g2("move_decel_seconds") / (2.0 * g2("air_steer"))
	assert_gte(glide, want, "D-109: no ar ela mantem o embalo (andou %.2f m depois do stop, min %.2f)" % [glide, want])
	var st: Array[float] = steps_of(tr)
	var amax: float = g2("air_steer") * v / minf(g2("move_accel_seconds"), g2("move_decel_seconds")) * dt() * dt() * 1.1 + 0.01 * dt()
	for i: int in range(1, st.size() - 1):
		assert_lte(absf(st[i] - st[i - 1]), amax + 0.0005, "no ar a velocidade muda devagar (quadro %d)" % i)


func test_no_ar_controle_lateral_reduzido() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	if not need_method(p, "cast_space_jump"):
		return
	var v: float = p.current_move_speed()
	p.call(&"cast_space_jump")
	await tick_frames(1)
	p.command_move(p.global_position + dir3(m, false) * 6.0)
	var c0: float = cross_of(m, flat(p.global_position))
	var tr: Array[Vector3] = await record(p, 12)
	var lat: float = cross_of(m, flat(tr[tr.size() - 1])) - c0
	assert_gt(lat, 0.0, "no ar ainda da para mudar de lado")
	var t: float = 12.0 * dt()
	var a_air: float = g2("air_steer") * v / g2("move_accel_seconds")
	assert_lte(lat, 0.5 * a_air * t * t * 1.15 + 0.02, "D-109: no ar acelera de lado so com air_steer (%.3f m em %.2f s)" % [lat, t])
	assert_lt(lat, v * t * 0.6, "bem menos que no chao")


func test_pouso_comprime_e_levanta_poeira_do_pool() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	if not need_method(p, "cast_space_jump"):
		return
	var um: UnitModel = model_of(p)
	var root: Node = m.find_child(NODE_NAME, true, false)
	var dust: Node3D = root.find_child("PoeiraPouso", true, false) as Node3D if root != null else null
	assert_not_null(dust, "no PoeiraPouso no TerrenoDinamico (pool)")
	var nodes0: int = count_nodes(m)
	for k: int in 3:
		p.call(&"cast_space_jump")
		await wait_until(func() -> bool: return not airborne(p), 2.0)
		var squash: float = 0.0
		var dust_seen: bool = false
		for i: int in 12:
			await tick_frames(1)
			squash = maxf(squash, um.landing_weight())
			dust_seen = dust_seen or (dust != null and dust.is_visible_in_tree())
		assert_gt(squash, 0.3, "pouso %d: compressao" % k)
		assert_true(dust_seen, "pouso %d: poeira" % k)
		await tick_frames(frames_of(kv("space_jump_cooldown")) + 2)
	assert_eq(count_nodes(m), nodes0, "pousos nao criam nos")
