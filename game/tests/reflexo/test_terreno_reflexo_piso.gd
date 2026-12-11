extends "res://tests/_support/terreno_reflexo.gd"
## D-079: comportamento de cada piso do terreno dinamico do Reflexo.
## - rampa: o piso sobe ate o plato; o jogador anda por cima na altura certa (e sobe junto);
## - buraco: abre depois do aviso; entrar = UM acerto (reflexo/hit type "buraco", kind
##   "terrain") e o jogador volta ao piso andavel mais proximo e para;
## - molhado: escorregadio, o jogador mantem parte da velocidade (wet_inertia) e demora a
##   parar e a virar;
## - pegajoso: velocidade x sticky_factor enquanto pisa, multiplicando W, cartas e lentidao.
## Mudancas criadas com add_terrain (terrain "manual"). Contrato: tests/CONTRATO_terreno_reflexo.md.

const EPS: float = 0.001
## Quadros andando antes de parar/virar nos testes do molhado (velocidade ja perto da cheia).
const RUN_FRAMES: int = 120


func _tau() -> float:
	return -1.0 / log(g("wet_inertia"))


func _hole_rect(m: Node, id: int) -> Rect2:
	return rect_of(patch(m, id), "rect")


## Hit do buraco no log (type "buraco"); {} se nao houve.
func _hole_hits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in events("hit"):
		if str(data_of(e).get("type", "")) == "buraco":
			out.append(e)
	return out


# =============================================================================
# Rampa
# =============================================================================

func test_rampa_altura_do_chao_e_jogador_anda_por_cima() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var h: float = g("ramp_height")
	var half: float = g("ramp_size") * 0.5 + g("ramp_length")
	var start: Vector3 = Vector3(-(half + 2.0), 0, 0)
	var m: Node = await mode({"elo": elo, "player_pos": [start.x, 0, 0]})
	if m == null:
		return
	var id: int = add(m, "rampa", Vector3.ZERO)
	assert_gte(id, 0, "add_terrain(rampa)")
	await wait_physics_frames(1)
	assert_eq(state_of(m, id), "warning", "rampa em aviso")
	assert_almost_eq(ground(m, 0, 0), 0.0, EPS, "no aviso o chao ainda e plano")
	assert_eq(floor_at(m, 0, 0), "normal", "no aviso o piso ainda e normal")
	await wait_active(m, id, elo)
	await wait_physics_frames(frames_of(g("ramp_rise_seconds")) + 3)
	assert_almost_eq(ground(m, 0, 0), h, 0.02, "plato na altura ramp_height")
	assert_almost_eq(float(patch(m, id).get("height", -1.0)), h, 0.02, "height do patch")
	assert_eq(floor_at(m, 0, 0), "rampa", "piso rampa no plato")
	assert_eq(floor_at(m, -(half - 0.2), 0), "rampa", "piso rampa na faixa")
	var mid_skirt: float = g("ramp_size") * 0.5 + g("ramp_length") * 0.5
	assert_almost_eq(ground(m, -mid_skirt, 0), h * 0.5, 0.05, "meio da faixa = metade da altura")
	assert_almost_eq(ground(m, half + 1.0, 0), 0.0, EPS, "fora da rampa = chao")
	assert_true(walkable(m, 0, 0) and walkable(m, -mid_skirt, 0), "rampa e andavel")
	## Anda de um lado ao outro por cima da rampa.
	var p: Player = player(m)
	var goal: Vector3 = Vector3(half + 2.0, 0, 0)
	p.command_move(goal)
	var limit: int = frames_of((goal.x - start.x) / speed(elo) + 2.0)
	var prev_y: float = p.global_position.y
	var top: float = -INF
	var bad_y: int = 0
	var bad_dy: int = 0
	for i: int in limit:
		await wait_physics_frames(1)
		var pos: Vector3 = p.global_position
		if absf(pos.y - ground(m, pos.x, pos.z)) > Y_TOL:
			bad_y += 1
		if absf(pos.y - prev_y) > MAX_DY:
			bad_dy += 1
		prev_y = pos.y
		top = maxf(top, pos.y)
		if flat(pos).distance_to(flat(goal)) < 0.05:
			break
	assert_eq(bad_y, 0, "em todo quadro o jogador fica na altura do chao (+-%.2f)" % Y_TOL)
	assert_eq(bad_dy, 0, "nunca muda mais de %.2f m de altura por quadro" % MAX_DY)
	assert_gte(top, h - Y_TOL, "subiu ate o plato (%.2f de %.2f)" % [top, h])
	assert_lt(flat(p.global_position).distance_to(flat(goal)), 0.1, "atravessou a rampa (sem bloqueio)")
	assert_almost_eq(p.global_position.y, 0.0, Y_TOL, "desceu ao chao do outro lado")


func test_rampa_sobe_com_o_jogador_em_cima_e_desce_no_fim_do_turno() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var h: float = g("ramp_height")
	var rise: float = g("ramp_rise_seconds")
	var rs: float = warn_s(elo) + rise + 1.0
	var m: Node = await mode({"elo": elo, "round_seconds": rs})
	if m == null:
		return
	var id: int = add(m, "rampa", Vector3.ZERO)
	var p: Player = player(m)
	var prev_y: float = p.global_position.y
	var top: float = -INF
	var bad_y: int = 0
	var bad_dy: int = 0
	var total: int = frames_of(rs + rise) + 20
	var saw_ending: bool = false
	for i: int in total:
		await wait_physics_frames(1)
		var pos: Vector3 = p.global_position
		if absf(pos.y - ground(m, pos.x, pos.z)) > Y_TOL:
			bad_y += 1
		if absf(pos.y - prev_y) > MAX_DY:
			bad_dy += 1
		prev_y = pos.y
		top = maxf(top, pos.y)
		if state_of(m, id) == "ending":
			saw_ending = true
	assert_eq(bad_y, 0, "jogador acompanha o chao enquanto a rampa sobe e desce")
	assert_eq(bad_dy, 0, "nunca muda mais de %.2f m por quadro" % MAX_DY)
	assert_gte(top, h - Y_TOL, "subiu junto com o plato")
	assert_true(saw_ending, "na virada do turno a rampa desce (state ending)")
	assert_false(event_for("terrain_end", id).is_empty(), "log reflexo/terrain_end da rampa")
	assert_true(patch(m, id).is_empty(), "depois de descer a rampa sai da lista")
	assert_almost_eq(ground(m, 0, 0), 0.0, EPS, "chao plano de novo")
	assert_almost_eq(p.global_position.y, 0.0, Y_TOL, "jogador de volta ao chao")


# =============================================================================
# Buraco
# =============================================================================

func test_buraco_avisa_antes_e_parado_em_cima_toma_um_acerto() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var p: Player = player(m)
	var kinds: Array[String] = []
	p.hit_taken.connect(func(_amount: float, kind: String) -> void: kinds.append(kind))
	var id: int = add(m, "buraco", Vector3.ZERO)
	assert_gte(id, 0, "add_terrain(buraco)")
	var warn_frame: int = int(event_for("terrain_warn", id).get("frame", -1))
	assert_gt(warn_frame, 0, "log reflexo/terrain_warn do buraco")
	var wf: int = frames_of(warn_s(elo))
	for i: int in wf - 3:
		await wait_physics_frames(1)
		if hits(m) != 0 or floor_at(m, 0, 0) != "normal":
			break
	assert_eq(hits(m), 0, "D-079/D-055: nada acontece antes do aviso acabar")
	assert_eq(floor_at(m, 0, 0), "normal", "no aviso o piso ainda e normal")
	await wait_until(func() -> bool: return hits(m) >= 1, 1.0)
	assert_eq(hits(m), 1, "parado em cima quando abre = um acerto")
	var hh: Array[Dictionary] = _hole_hits()
	assert_eq(hh.size(), 1, "um log reflexo/hit do buraco")
	if hh.size() == 1:
		var d: Dictionary = data_of(hh[0])
		assert_eq(str(d.get("kind", "")), "terrain", "kind terrain")
		assert_eq(int(d.get("id", -1)), id, "id da mudanca")
		assert_almost_eq(int(hh[0].get("frame", -1)) - warn_frame, wf, 2, "abre %d quadros depois do aviso" % wf)
		assert_lt(arr_v2(d.get("respawn")).distance_to(flat(p.global_position)), 0.05, "respawn = onde o jogador ficou")
	assert_true(kinds.has("terrain"), "take_hit com kind terrain (sinal hit_taken)")
	var pos: Vector2 = flat(p.global_position)
	var r: Rect2 = _hole_rect(m, id)
	assert_true(walkable(m, pos.x, pos.y), "voltou para piso andavel")
	assert_gte(rect_dist(pos, r), body() - 0.01, "fora do buraco (corpo inteiro)")
	assert_lte(pos.length(), g("hole_size") * 0.5 + body() + 0.3, "no piso mais proximo de onde caiu")
	await wait_physics_frames(60)
	assert_eq(hits(m), 1, "um acerto so: nao cai de novo parado fora")


func test_buraco_robo_com_reacao_do_elo_escapa() -> void:
	for elo: String in ["ferro", "ouro", "desafiante"]:
		if not data_ok(elo):
			return
		Log.clear_buffer()
		var m: Node = await mode({"elo": elo}, false)
		if m == null:
			return
		add(m, "buraco", Vector3.ZERO)
		await wait_physics_frames(ceili(reaction(elo) * tps()))
		player(m).command_move(Vector3(20, 0, 0))
		await wait_physics_frames(frames_of(warn_s(elo) + 1.0))
		assert_eq(hits(m), 0, "%s: reagindo em %.2f s e andando reto sai do buraco" % [elo, reaction(elo)])
		drop(m)


func test_buraco_entrar_andando_conta_um_por_entrada() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var m: Node = await mode({"elo": elo, "player_pos": [-6, 0, 0]})
	if m == null:
		return
	var id: int = add(m, "buraco", Vector3.ZERO)
	if not await wait_active(m, id, elo):
		fail_test("buraco nao abriu")
		return
	assert_eq(floor_at(m, 0, 0), "buraco", "buraco aberto")
	assert_false(walkable(m, 0, 0), "buraco aberto nao e andavel")
	var p: Player = player(m)
	p.command_move(Vector3(6, 0, 0))
	await wait_until(func() -> bool: return hits(m) >= 1, 12.0 / speed(elo) + 2.0)
	assert_eq(hits(m), 1, "entrou andando = um acerto")
	var pos: Vector2 = flat(p.global_position)
	assert_lte(pos.x, -g("hole_size") * 0.5 - body() + 0.01, "voltou para o lado de onde veio")
	assert_true(walkable(m, pos.x, pos.y), "piso andavel")
	await wait_physics_frames(30)
	assert_lt(flat(p.global_position).distance_to(pos), 0.01, "parou (o comando pendente foi cancelado)")
	assert_eq(hits(m), 1, "um acerto por entrada")
	p.command_move(Vector3(6, 0, 0))
	await wait_until(func() -> bool: return hits(m) >= 2, 12.0 / speed(elo) + 2.0)
	assert_eq(hits(m), 2, "entrar de novo = outro acerto")


func test_buraco_flash_para_dentro_conta() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var id: int = add(m, "buraco", Vector3(3.5, 0, 0), 3.0)
	if not await wait_active(m, id, elo):
		fail_test("buraco nao abriu")
		return
	var p: Player = player(m)
	p.cast_flash(Vector3(3.5, 0, 0))
	await wait_physics_frames(5)
	assert_eq(hits(m), 1, "Flash para dentro do buraco aberto = um acerto")
	var pos: Vector2 = flat(p.global_position)
	assert_true(walkable(m, pos.x, pos.y), "voltou para piso andavel")
	assert_gte(rect_dist(pos, _hole_rect(m, id)), body() - 0.01, "fora do buraco")


func test_buraco_fecha_na_virada_do_turno() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var rs: float = warn_s(elo) + 1.0
	var m: Node = await mode({"elo": elo, "round_seconds": rs, "player_pos": [-6, 0, 0]})
	if m == null:
		return
	var id: int = add(m, "buraco", Vector3.ZERO)
	if not await wait_round(m, 2, rs + 2.0):
		fail_test("turno 2 nao chegou")
		return
	await wait_physics_frames(3)
	assert_false(event_for("terrain_end", id).is_empty(), "log reflexo/terrain_end do buraco")
	assert_true(patch(m, id).is_empty(), "buraco fechado sai da lista")
	assert_eq(floor_at(m, 0, 0), "normal", "piso normal de novo")
	assert_true(walkable(m, 0, 0), "andavel de novo")
	var p: Player = player(m)
	p.command_move(Vector3(6, 0, 0))
	await wait_physics_frames(frames_of(12.0 / speed(elo) + 0.5))
	assert_eq(hits(m), 0, "atravessar o buraco fechado nao acerta")
	assert_gt(p.global_position.x, 5.0, "atravessou")


# =============================================================================
# Piso molhado
# =============================================================================

## Anda RUN_FRAMES para +X, para (stop) e devolve [velocidade ao parar, deslize, quadros ate parar].
func _slide(m: Node) -> Array:
	var p: Player = player(m)
	p.command_move(p.global_position + Vector3(40, 0, 0))
	await wait_physics_frames(RUN_FRAMES - 1)
	var before: float = p.global_position.x
	await wait_physics_frames(1)
	var x0: float = p.global_position.x
	var v: float = (x0 - before) * tps()
	p.stop()
	var still: int = 0
	var last: float = x0
	var frames: int = 0
	var limit: int = frames_of(2.0 + 5.0 * _tau())
	while frames < limit and still < 5:
		await wait_physics_frames(1)
		frames += 1
		var x: float = p.global_position.x
		still = still + 1 if absf(x - last) < 0.0005 else 0
		last = x
	return [v, last - x0, frames if still >= 5 else -1]


func test_molhado_desliza_ao_parar() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var tau: float = _tau()
	var normal: Node = await mode({"elo": elo, "player_pos": [-7, 0, 0]}, false)
	if normal == null:
		return
	var n: Array = await _slide(normal)
	drop(normal)
	var m: Node = await mode({"elo": elo, "player_pos": [-7, 0, 0]})
	if m == null:
		return
	var id: int = add(m, "molhado", Vector3.ZERO, 16.0)
	if not await wait_active(m, id, elo):
		fail_test("molhado nao ativou")
		return
	assert_eq(floor_at(m, -7, 0), "molhado", "jogador em cima do molhado")
	var w: Array = await _slide(m)
	var v: float = float(w[0])
	var slide: float = float(w[1])
	assert_gt(v, speed(elo) * 0.8, "andava perto da velocidade cheia ao parar (%.2f)" % v)
	assert_gte(slide, 0.5, "D-079: no molhado desliza ao parar (%.2f m)" % slide)
	assert_gte(slide, 3.0 * float(n[1]) + 0.3, "desliza bem mais que no piso normal (%.2f x %.2f m)" % [slide, float(n[1])])
	assert_between(slide, 0.65 * v * tau, 1.35 * v * tau, "deslize = V x tau (%.2f x %.2f)" % [slide, v * tau])
	assert_gt(int(w[2]), 0, "para em ate 2 + 5 tau s")


## Anda RUN_FRAMES para +X e manda voltar; devolve quanto ainda foi para frente.
func _overshoot(m: Node) -> Array:
	var p: Player = player(m)
	p.command_move(p.global_position + Vector3(40, 0, 0))
	await wait_physics_frames(RUN_FRAMES - 1)
	var before: float = p.global_position.x
	await wait_physics_frames(1)
	var x0: float = p.global_position.x
	var v: float = (x0 - before) * tps()
	p.command_move(p.global_position - Vector3(40, 0, 0))
	var top: float = x0
	for i: int in 150:
		await wait_physics_frames(1)
		top = maxf(top, p.global_position.x)
	return [v, top - x0, p.global_position.x - x0]


func test_molhado_demora_a_virar() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var tau: float = _tau()
	var normal: Node = await mode({"elo": elo, "player_pos": [-7, 0, 0]}, false)
	if normal == null:
		return
	var n: Array = await _overshoot(normal)
	drop(normal)
	var m: Node = await mode({"elo": elo, "player_pos": [-7, 0, 0]})
	if m == null:
		return
	var id: int = add(m, "molhado", Vector3.ZERO, 16.0)
	if not await wait_active(m, id, elo):
		fail_test("molhado nao ativou")
		return
	var w: Array = await _overshoot(m)
	var v: float = float(w[0])
	var over: float = float(w[1])
	var want: float = 0.8 * (1.0 - log(2.0)) * v * tau
	assert_lte(float(n[1]), speed(elo) / tps() * 1.5 + 0.01, "piso normal vira na hora")
	assert_gte(over, maxf(want, 0.15), "D-079: no molhado ainda vai %.2f m para frente antes de virar (min %.2f)" % [over, want])
	assert_gte(over, 2.0 * float(n[1]) + 0.1, "vira bem mais devagar que no piso normal")
	assert_lt(float(w[2]), 0.0, "depois de 2,5 s ja voltou")


# =============================================================================
# Piso pegajoso
# =============================================================================

func test_pegajoso_multiplica_a_velocidade() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var f: float = g("sticky_factor")
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var p: Player = player(m)
	var base: float = p.current_move_speed()
	var id: int = add(m, "pegajoso", Vector3.ZERO, 12.0)
	await wait_physics_frames(1)
	assert_almost_eq(p.current_move_speed(), base, EPS, "no aviso a velocidade nao muda")
	if not await wait_active(m, id, elo):
		fail_test("pegajoso nao ativou")
		return
	assert_eq(floor_at(m, 0, 0), "pegajoso")
	assert_almost_eq(p.current_move_speed(), base * f, EPS, "D-079: velocidade x sticky_factor")
	## Anda de fato nessa velocidade (0,5 s, sem sair do pegajoso).
	var start: Vector3 = p.global_position
	p.command_move(start + Vector3(40, 0, 0))
	await wait_physics_frames(30)
	var walked: float = flat(p.global_position).distance_to(flat(start))
	p.stop()
	assert_almost_eq(walked, base * f * 0.5, base * f * 2.0 / tps(), "anda %.2f m em 0,5 s" % (base * f * 0.5))
	## Fora do pegajoso volta ao normal.
	p.global_position = Vector3(10, 0, 0)
	await wait_physics_frames(2)
	assert_almost_eq(p.current_move_speed(), base, EPS, "fora do pegajoso = velocidade normal")
	p.global_position = Vector3.ZERO
	await wait_physics_frames(2)
	## Multiplica junto com a carta de velocidade (D-067), o W (D-069) e a lentidao da bolha.
	var aug_script: GDScript = need_script("res://src/core/augment.gd")
	if aug_script == null:
		return
	var aug: Resource = aug_script.new() as Resource
	var eff: Array[Dictionary] = [{"stat": "move_speed", "op": "mul", "value": 1.25}]
	aug.set("effects", eff)
	p.apply_augment(aug)
	assert_almost_eq(p.current_move_speed(), base * 1.25 * f, EPS, "carta x pegajoso")
	p.cast_w()
	var w: float = 1.0 + p.kit.w_speed_bonus
	assert_almost_eq(p.current_move_speed(), base * 1.25 * w * f, EPS, "carta x W x pegajoso")
	p.apply_slow(0.6, 5.0)
	assert_almost_eq(p.current_move_speed(), base * 1.25 * w * 0.6 * f, EPS, "carta x W x lentidao x pegajoso")
