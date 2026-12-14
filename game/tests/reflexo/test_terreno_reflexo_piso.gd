extends "res://tests/_support/terreno_reflexo.gd"
## D-085: comportamento na estrada do Reflexo.
## - a heroina NAO e arrastada pela estrada (so o jogador muda a posicao dela; excecao: barreira);
## - buraco: entrar = UM acerto (reflexo/hit type "buraco", kind "terrain"), volta ao piso mais
##   proximo fora do caminho do buraco e para; o robo com a reacao do elo escapa vendo chegar;
## - molhado (inercia) e pegajoso (fator de velocidade), como na D-079, agora andando na estrada;
## - barreira: solida; empurra a heroina no sentido da estrada; prensada na borda = um acerto;
## - rampa: a heroina sobe a rampa que passa por baixo e salta no topo: fica no ar o tempo da fisica
##   (D-097: gravidade fixa jump_gravity, decolagem com a velocidade da subida; antes jump_seconds),
##   arco ate jump_apex, controle reduzido; no ar ignora buraco, pisos, barreira e perigos
##   rasteiros (o rasteiro vira desvio), mas os voadores acertam; cair num buraco conta.
## Elementos criados com add_terrain (terrain "manual"); "road_speed": 0 para a estrada nos
## testes de piso. Contrato: tests/CONTRATO_terreno_reflexo.md.

const EPS: float = 0.001
## D-088 (decisao do gerente): estrada = lane_count x lane_width (a menor: 3 x 3,5 = 10,5 m) e
## fora dela nao e andavel (guardas). Posicoes/alvos atravessados ficam em |c| <= NARROW_C;
## corridas longas vao ao longo da estrada (36 m), nao atravessadas.
const NARROW_C: float = 4.0
## Quadros andando antes de parar/virar nos testes do molhado (velocidade ja perto da cheia).
const RUN_FRAMES: int = 120


## D-109: dado novo ou 0 sem ele (os testes valem antes e depois da implementacao).
func _opt0(field: String) -> float:
	var v: float = g_opt(field)
	return 0.0 if is_nan(v) else v


## D-109: quadros da queda visivel no buraco antes do acerto (0 sem o dado).
func _fall_frames() -> int:
	return frames_of(_opt0("hole_fall_seconds")) if _opt0("hole_fall_seconds") > 0.0 else 0


func _tau() -> float:
	return -1.0 / log(g("wet_inertia"))


func _hits_of(type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in events("hit"):
		if str(data_of(e).get("type", "")) == type:
			out.append(e)
	return out


func _s(m: Node, p: Player) -> float:
	return along_of(m, flat(p.global_position))


func _c(m: Node, p: Player) -> float:
	return cross_of(m, flat(p.global_position))


## Volta do buraco: fora do buraco (corpo inteiro), andavel, fora do caminho dele (nao na frente,
## para onde a estrada leva o buraco) e no ponto permitido mais proximo de onde caiu.
func _check_respawn(m: Node, pos: Vector2, r: Rect2, fell: Vector2, tag: String) -> void:
	var d: Vector2 = dir2(m)
	var c: Vector2 = cross2(m)
	var sa: Vector2 = span(r, d)
	var sc: Vector2 = span(r, c)
	assert_gte(rect_dist(pos, r), body() - 0.01, "%s: fora do buraco (corpo inteiro)" % tag)
	assert_true(walkable(m, pos.x, pos.y), "%s: piso andavel" % tag)
	var s: float = pos.dot(d)
	var cc: float = pos.dot(c)
	var in_path: bool = s > sa.y - EPS and cc > sc.x - body() and cc < sc.y + body()
	assert_false(in_path, "%s: nao volta na frente do buraco (ele vem para cima de novo)" % tag)
	var fs: float = fell.dot(d)
	var fc: float = fell.dot(c)
	var nearest: float = minf(maxf(fs - sa.x, 0.0), minf(maxf(fc - sc.x, 0.0), maxf(sc.y - fc, 0.0)))
	assert_lte(pos.distance_to(fell), nearest + body() + 0.3, "%s: no piso permitido mais proximo" % tag)


# =============================================================================
# A heroina nao e arrastada pela estrada
# =============================================================================

func test_heroina_parada_nao_e_arrastada() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var p: Player = player(m)
	var start: Vector3 = p.global_position
	add(m, "molhado", at(m, -g("wet_size") * 0.5 - 1.0, 0.0))
	add(m, "pegajoso", at(m, -g("wet_size") - g("sticky_size") * 0.5 - 2.5, 0.0))
	var floors: Dictionary = {}
	var drift: float = 0.0
	var total: float = g("wet_size") + g("sticky_size") + 5.0
	for i: int in frames_of(total / road_speed_of(elo)):
		await tick_frames(1)
		floors[floor_at(m, p.global_position.x, p.global_position.z)] = true
		drift = maxf(drift, flat(p.global_position).distance_to(flat(start)))
	assert_true(floors.has("molhado") and floors.has("pegajoso"), "o molhado e o pegajoso passaram por baixo dela (%s)" % [floors.keys()])
	assert_lt(drift, 0.001, "D-085: parada, a heroina nao se move com a estrada (%.3f m)" % drift)
	assert_eq(hits(m), 0, "pisos nao acertam")


# =============================================================================
# Buraco
# =============================================================================

func test_buraco_em_cima_dela_conta_um_acerto() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": 0.0})
	if m == null:
		return
	var p: Player = player(m)
	var kinds: Array[String] = []
	p.hit_taken.connect(func(_amount: float, kind: String) -> void: kinds.append(kind))
	var id: int = add(m, "buraco", Vector3.ZERO)
	assert_gte(id, 0, "add_terrain(buraco)")
	assert_false(event_for("terrain_spawn", id).is_empty(), "log reflexo/terrain_spawn")
	## D-109: o acerto sai depois da queda visivel (hole_fall_seconds).
	await tick_frames(2 + _fall_frames() + 2)
	assert_eq(hits(m), 1, "centro dentro do buraco = um acerto")
	var hh: Array[Dictionary] = _hits_of("buraco")
	assert_eq(hh.size(), 1, "um log reflexo/hit do buraco")
	if hh.size() == 1:
		var d: Dictionary = data_of(hh[0])
		assert_eq(str(d.get("kind", "")), "terrain", "kind terrain")
		assert_eq(int(d.get("id", -1)), id, "id do elemento")
		assert_true(d.has("rect"), "hit do terreno tem rect")
		assert_lt(arr_v2(d.get("respawn")).distance_to(flat(p.global_position)), 0.05, "respawn = onde ela ficou")
		_check_respawn(m, flat(p.global_position), arr_rect(d.get("rect")), Vector2.ZERO, "parada")
	assert_true(kinds.has("terrain"), "take_hit com kind terrain (sinal hit_taken)")
	await wait_physics_frames(60)
	assert_eq(hits(m), 1, "um acerto so")


func test_buraco_chegando_pela_estrada() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var p: Player = player(m)
	var id: int = add(m, "buraco", at(m, -g("hole_size") * 0.5 - 2.0, 0.0))
	await wait_until(func() -> bool: return hits(m) >= 1, (g("hole_size") + 3.0) / road_speed_of(elo) + 1.0)
	assert_eq(hits(m), 1, "o buraco chegou nela parada = um acerto")
	var hh: Array[Dictionary] = _hits_of("buraco")
	if hh.size() == 1:
		var d: Dictionary = data_of(hh[0])
		assert_eq(int(d.get("id", -1)), id, "id do buraco")
		_check_respawn(m, arr_v2(d.get("respawn")), arr_rect(d.get("rect")), Vector2.ZERO, "chegando")
	await wait_physics_frames(frames_of(2.0))
	assert_eq(hits(m), 1, "parada depois de voltar, nao cai de novo")


func test_buraco_robo_com_reacao_do_elo_escapa() -> void:
	## Pior caso: heroina na borda de longe da arena, na linha do buraco que nasce no horizonte.
	for elo: String in ["ferro", "ouro", "desafiante"]:
		if not data_ok(elo):
			return
		Log.clear_buffer()
		var m0: Node = await mode({"elo": elo}, false)
		if m0 == null:
			return
		var s0: float = -(ARENA_HALF - body())
		var start: Vector3 = at(m0, s0, 0.0)
		drop(m0)
		var m: Node = await mode({"elo": elo, "player_pos": [start.x, 0, start.z]}, false)
		if m == null:
			return
		add(m, "buraco", at(m, -g("spawn_distance"), 0.0))
		await wait_physics_frames(ceili(reaction(elo) * tps()))
		player(m).command_move(at(m, s0, NARROW_C))
		await wait_physics_frames(frames_of((g("spawn_distance") + ARENA_HALF) / road_speed_of(elo) + 1.0))
		assert_eq(hits(m), 0, "%s: reagindo em %.2f s ao ver o buraco chegar, sai de lado" % [elo, reaction(elo)])
		drop(m)


func test_buraco_entrar_andando_conta_um_por_entrada() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": 0.0})
	if m == null:
		return
	var p: Player = player(m)
	var start: Vector3 = at(m, 0.0, -NARROW_C)
	p.global_position = start
	var id: int = add(m, "buraco", Vector3.ZERO)
	await tick_frames(2)
	assert_eq(floor_at(m, 0, 0), "buraco", "buraco aberto")
	assert_false(walkable(m, 0, 0), "buraco nao e andavel")
	p.command_move(at(m, 0.0, NARROW_C))
	await wait_until(func() -> bool: return hits(m) >= 1, 4.0)
	assert_eq(hits(m), 1, "entrou andando = um acerto")
	var pos: Vector2 = flat(p.global_position)
	assert_lte(cross_of(m, pos), -g("hole_size") * 0.5 - body() + 0.01, "voltou para o lado de onde veio")
	await wait_physics_frames(30)
	assert_lt(flat(p.global_position).distance_to(pos), 0.01, "parou (o comando pendente foi cancelado)")
	assert_eq(hits(m), 1, "um acerto por entrada")
	p.command_move(at(m, 0.0, NARROW_C))
	await wait_until(func() -> bool: return hits(m) >= 2, 4.0)
	assert_eq(hits(m), 2, "entrar de novo = outro acerto")
	assert_false(patch(m, id).is_empty(), "o buraco continua la (estrada parada)")


func test_buraco_flash_para_dentro_conta() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": 0.0})
	if m == null:
		return
	var center: Vector3 = at(m, 0.0, 2.5)
	add(m, "buraco", center, 3.0)
	await tick_frames(2)
	var p: Player = player(m)
	p.cast_flash(center)
	## D-109: mais a queda visivel.
	await wait_physics_frames(5 + _fall_frames() + 2)
	assert_eq(hits(m), 1, "Flash para dentro do buraco = um acerto")
	var pos: Vector2 = flat(p.global_position)
	assert_true(walkable(m, pos.x, pos.y), "voltou para piso andavel")


# =============================================================================
# Piso molhado e pegajoso (estrada parada: so o efeito do piso)
# =============================================================================

## Anda RUN_FRAMES ao longo da estrada (D-088: a estrada e estreita; ao longo ha 36 m), para
## (stop) e devolve [velocidade, deslize, quadros].
func _slide(m: Node) -> Array:
	var p: Player = player(m)
	var c: Vector3 = Vector3(dir2(m).x, 0, dir2(m).y)
	p.command_move(p.global_position + c * 40.0)
	await wait_physics_frames(RUN_FRAMES - 1)
	var before: float = _s(m, p)
	await tick_frames(1)
	var x0: float = _s(m, p)
	var v: float = (x0 - before) * tps()
	p.stop()
	var still: int = 0
	var last: float = x0
	var frames: int = 0
	var limit: int = frames_of(2.0 + 5.0 * _tau())
	while frames < limit and still < 5:
		await tick_frames(1)
		frames += 1
		var x: float = _s(m, p)
		still = still + 1 if absf(x - last) < 0.0005 else 0
		last = x
	return [v, last - x0, frames if still >= 5 else -1]


func _wet_mode(elo: String, with_wet: bool) -> Node:
	var m: Node = await mode({"elo": elo, "road_speed": 0.0}, false)
	if m == null:
		return null
	player(m).global_position = at(m, -7.0, 0.0)
	if with_wet:
		add(m, "molhado", Vector3.ZERO, 16.0)
	await tick_frames(2)
	return m


func test_molhado_desliza_ao_parar() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var tau: float = _tau()
	var normal: Node = await _wet_mode(elo, false)
	if normal == null:
		return
	var n: Array = await _slide(normal)
	drop(normal)
	var m: Node = await _wet_mode(elo, true)
	if m == null:
		return
	var p: Player = player(m)
	assert_eq(floor_at(m, p.global_position.x, p.global_position.z), "molhado", "em cima do molhado")
	var w: Array = await _slide(m)
	drop(m)
	var v: float = float(w[0])
	var slide: float = float(w[1])
	assert_gt(v, speed(elo) * 0.8, "andava perto da velocidade cheia ao parar (%.2f)" % v)
	assert_gte(slide, 0.5, "no molhado desliza ao parar (%.2f m)" % slide)
	assert_gte(slide, 3.0 * float(n[1]) + 0.3, "desliza bem mais que no piso normal")
	assert_between(slide, 0.65 * v * tau, 1.35 * v * tau, "deslize = V x tau (%.2f x %.2f)" % [slide, v * tau])
	assert_gt(int(w[2]), 0, "para em ate 2 + 5 tau s")


func _overshoot(m: Node) -> Array:
	var p: Player = player(m)
	var c: Vector3 = Vector3(dir2(m).x, 0, dir2(m).y)
	p.command_move(p.global_position + c * 40.0)
	await wait_physics_frames(RUN_FRAMES - 1)
	var before: float = _s(m, p)
	await tick_frames(1)
	var x0: float = _s(m, p)
	var v: float = (x0 - before) * tps()
	p.command_move(p.global_position - c * 40.0)
	var top: float = x0
	for i: int in 150:
		await tick_frames(1)
		top = maxf(top, _s(m, p))
	return [v, top - x0, _s(m, p) - x0]


func test_molhado_demora_a_virar() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var tau: float = _tau()
	var normal: Node = await _wet_mode(elo, false)
	if normal == null:
		return
	var n: Array = await _overshoot(normal)
	drop(normal)
	var m: Node = await _wet_mode(elo, true)
	if m == null:
		return
	var w: Array = await _overshoot(m)
	drop(m)
	var v: float = float(w[0])
	var over: float = float(w[1])
	var want: float = 0.8 * (1.0 - log(2.0)) * v * tau
	## D-109: no piso normal a freada e curta (move_decel_seconds), nao mais instantanea.
	var turn_max: float = maxf(speed(elo) / tps() * 1.5 + 0.01, speed(elo) * _opt0("move_decel_seconds") * 0.75 + 0.05)
	assert_lte(float(n[1]), turn_max, "piso normal vira logo (freada curta)")
	assert_gte(over, maxf(want, 0.15), "no molhado ainda vai %.2f m para frente antes de virar (min %.2f)" % [over, want])
	assert_gte(over, 2.0 * float(n[1]) + 0.1, "vira bem mais devagar que no piso normal")
	assert_lt(float(w[2]), 0.0, "depois de 2,5 s ja voltou")


func test_pegajoso_multiplica_a_velocidade() -> void:
	var elo: String = "ouro"
	if not data_ok(elo):
		return
	var f: float = g("sticky_factor")
	var m: Node = await mode({"elo": elo, "road_speed": 0.0})
	if m == null:
		return
	var p: Player = player(m)
	var base: float = p.current_move_speed()
	## D-109: o pegajoso prende e solta aos poucos (sticky_release_seconds) e ela acelera
	## (move_accel_seconds): as comparacoes sao em regime.
	var settle: int = 2 + frames_of(_opt0("sticky_release_seconds") + 0.1)
	var accel: int = frames_of(_opt0("move_accel_seconds") + 0.1)
	add(m, "pegajoso", Vector3.ZERO, 12.0)
	await tick_frames(settle)
	assert_eq(floor_at(m, 0, 0), "pegajoso")
	assert_almost_eq(p.current_move_speed(), base * f, EPS, "velocidade x sticky_factor")
	p.command_move(p.global_position + at(m, 40.0, 0.0))
	await tick_frames(accel)
	var start: Vector3 = p.global_position
	await wait_physics_frames(30)
	var walked: float = flat(p.global_position).distance_to(flat(start))
	p.stop()
	assert_almost_eq(walked, base * f * 0.5, base * f * 2.0 / tps(), "anda %.2f m em 0,5 s" % (base * f * 0.5))
	p.global_position = at(m, 10.0, 0.0)
	await wait_physics_frames(settle)
	assert_almost_eq(p.current_move_speed(), base, EPS, "fora do pegajoso = velocidade normal")
	p.global_position = Vector3.ZERO
	await wait_physics_frames(settle)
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


# =============================================================================
# Barreira: solida, empurra; prensada na borda = um acerto
# =============================================================================

func test_barreira_empurra_a_heroina() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var p: Player = player(m)
	var id: int = add(m, "barreira", at(m, -g("barrier_depth") * 0.5 - 2.0, 0.0))
	var c0: float = _c(m, p)
	var pushed: int = 0
	var bad_gap: int = 0
	var overlap: int = 0
	for i: int in frames_of(2.0 / road_speed_of(elo) + 1.5):
		await tick_frames(1)
		var r: Rect2 = rect_of(patch(m, id))
		var front: float = span(r, dir2(m)).y
		var s: float = _s(m, p)
		if rect_dist(flat(p.global_position), r) < body() - 0.01:
			overlap += 1
		if s > 0.01:
			pushed += 1
			if absf(s - (front + body())) > 0.05:
				bad_gap += 1
	assert_gt(pushed, 10, "a barreira empurrou a heroina no sentido da estrada")
	assert_eq(bad_gap, 0, "empurrada, fica encostada na frente da barreira (frente + corpo)")
	assert_eq(overlap, 0, "o corpo nunca entra na barreira")
	assert_almost_eq(_c(m, p), c0, 0.01, "empurrao so no sentido da estrada")
	assert_eq(hits(m), 0, "empurrar nao e acerto")


func test_barreira_prensada_na_borda_e_um_acerto() -> void:
	var elo: String = "ouro"
	var m0: Node = await mode({"elo": elo}, false)
	if m0 == null:
		return
	var s0: float = ARENA_HALF - body() - 0.5
	var start: Vector3 = at(m0, s0, 0.0)
	drop(m0)
	var m: Node = await mode({"elo": elo, "player_pos": [start.x, 0, start.z]})
	if m == null:
		return
	var p: Player = player(m)
	var id: int = add(m, "barreira", at(m, s0 - g("barrier_depth") * 0.5 - 1.5, 0.0))
	await wait_until(func() -> bool: return hits(m) >= 1, 3.0 / road_speed_of(elo) + 1.5)
	assert_eq(hits(m), 1, "prensada contra a borda da arena = um acerto")
	var hh: Array[Dictionary] = _hits_of("barreira")
	assert_eq(hh.size(), 1, "log reflexo/hit type barreira")
	if hh.size() == 1:
		var d: Dictionary = data_of(hh[0])
		assert_eq(str(d.get("kind", "")), "terrain", "kind terrain")
		assert_eq(int(d.get("id", -1)), id, "id da barreira")
	var pos: Vector2 = flat(p.global_position)
	if not patch(m, id).is_empty():
		assert_gte(rect_dist(pos, rect_of(patch(m, id))), body() - 0.01, "solta ao lado da barreira")
	assert_true(walkable(m, pos.x, pos.y), "piso andavel")
	await wait_physics_frames(frames_of(1.5))
	assert_eq(hits(m), 1, "um acerto so")


func test_barreira_bloqueia_quem_anda_contra_ela() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": 0.0})
	if m == null:
		return
	var p: Player = player(m)
	p.global_position = at(m, 0.0, -NARROW_C)
	## Largura 3 m: cabe com folga na estrada mais estreita (D-088).
	var id: int = add(m, "barreira", Vector3.ZERO, 3.0)
	await tick_frames(2)
	assert_false(walkable(m, 0, 0), "barreira nao e andavel")
	p.command_move(at(m, 0.0, NARROW_C))
	var overlap: int = 0
	for i: int in frames_of(3.0):
		await tick_frames(1)
		if rect_dist(flat(p.global_position), rect_of(patch(m, id))) < body() - 0.01:
			overlap += 1
	assert_eq(overlap, 0, "nunca atravessa a barreira")
	assert_lt(_c(m, p), 0.0, "ficou do lado de onde veio")
	assert_eq(hits(m), 0, "esbarrar nao e acerto")


# =============================================================================
# Rampa e salto
# =============================================================================

## Poe uma rampa logo atras da heroina (lado de onde vem a estrada) e devolve [id, segundos
## ate o salto] (o salto sai quando a borda de tras da rampa passa pelo centro dela).
func _ramp_behind(m: Node, gap: float = 1.0) -> Array:
	var p: Player = player(m)
	var s0: float = _s(m, p)
	var length: float = g("ramp_length")
	var center: float = s0 - body() - gap - length * 0.5
	var id: int = add(m, "rampa", at(m, center, _c(m, p)))
	return [id, (s0 - (center - length * 0.5)) / road_speed(m)]


## Segue um salto: devolve {jump, land (quadros), top, air_bad, ramp_bad, moved}.
func _follow_jump(m: Node, ramp_id: int, seconds: float) -> Dictionary:
	var p: Player = player(m)
	var start: Vector2 = flat(p.global_position)
	var out: Dictionary = {"jump": -1, "land": -1, "top": -INF, "air_bad": 0, "ramp_bad": 0, "moved": 0.0}
	var f0: int = Engine.get_physics_frames()
	for i: int in frames_of(seconds):
		await tick_frames(1)
		var pos: Vector3 = p.global_position
		var air: bool = airborne(p)
		out["top"] = maxf(float(out["top"]), pos.y)
		out["moved"] = maxf(float(out["moved"]), flat(pos).distance_to(start))
		if air and int(out["jump"]) < 0:
			out["jump"] = Engine.get_physics_frames() - f0
		if not air and int(out["jump"]) >= 0 and int(out["land"]) < 0:
			out["land"] = Engine.get_physics_frames() - f0
		if air and pos.y <= 0.0:
			out["air_bad"] = int(out["air_bad"]) + 1
		if not air and not patch(m, ramp_id).is_empty() and rect_of(patch(m, ramp_id)).has_point(flat(pos)):
			if absf(pos.y - ground(m, pos.x, pos.z)) > Y_TOL:
				out["ramp_bad"] = int(out["ramp_bad"]) + 1
	return out


func test_rampa_salta_no_topo_e_cai_adiante() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var p: Player = player(m)
	assert_false(airborne(p), "no chao antes da rampa")
	var r: Array = _ramp_behind(m)
	var t_jump: float = float(r[1])
	var j: Dictionary = await _follow_jump(m, int(r[0]), t_jump + air_s(road_speed(m)) + 1.0)
	assert_gte(int(j["jump"]), 0, "saltou (Player.is_airborne())")
	assert_almost_eq(int(j["jump"]), frames_of(t_jump), 3, "salta quando o topo da rampa passa pelo centro dela")
	assert_eq(int(j["ramp_bad"]), 0, "subindo a rampa, fica na altura da rampa")
	assert_gte(int(j["land"]), 0, "caiu")
	assert_almost_eq(int(j["land"]) - int(j["jump"]), frames_of(air_s(road_speed(m))), 2,
		"fica no ar o tempo da fisica (D-097: %.2f s com g fixa e a velocidade da rampa)" % air_s(road_speed(m)))
	assert_eq(int(j["air_bad"]), 0, "no ar, y > 0")
	assert_gte(float(j["top"]), g("jump_apex") - Y_TOL, "pico do arco >= jump_apex (%.2f)" % float(j["top"]))
	assert_almost_eq(float(j["top"]), air_peak(road_speed(m)), Y_TOL, "D-097: pico da fisica (ramp_height + v0^2 / 2g)")
	assert_gte(float(j["top"]), g("ramp_height") - Y_TOL, "pico acima da rampa")
	assert_lt(float(j["moved"]), 0.01, "sem comando, nao sai do lugar na arena (nao e arrastada)")
	assert_almost_eq(p.global_position.y, 0.0, 0.01, "de volta ao chao")
	var jumps: Array[Dictionary] = events("jump")
	var lands: Array[Dictionary] = events("land")
	assert_eq(jumps.size(), 1, "log reflexo/jump")
	assert_eq(lands.size(), 1, "log reflexo/land")
	if jumps.size() == 1:
		var d: Dictionary = data_of(jumps[0])
		assert_eq(int(d.get("id", -1)), int(r[0]), "jump: id da rampa")
		assert_true(d.has("pos") and d.has("seconds"), "jump: pos e seconds")
	if lands.size() == 1:
		var d: Dictionary = data_of(lands[0])
		assert_true(d.has("pos") and d.has("floor"), "land: pos e floor")
		if jumps.size() == 1:
			assert_almost_eq(int(lands[0].get("frame", 0)) - int(jumps[0].get("frame", 0)), frames_of(air_s(road_speed(m))), 2,
				"log: land no tempo da fisica depois do jump")


func test_salto_controle_reduzido_no_ar() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var p: Player = player(m)
	var base: float = p.current_move_speed()
	var r: Array = _ramp_behind(m)
	await wait_until(func() -> bool: return airborne(p), float(r[1]) + 1.0)
	if not airborne(p):
		fail_test("nao saltou")
		return
	p.command_move(p.global_position + Vector3(cross2(m).x, 0, cross2(m).y) * 20.0)
	await tick_frames(2)
	var c0: float = _c(m, p)
	var n: int = maxi(frames_of(air_s(road_speed(m))) / 3, 3)
	await tick_frames(n)
	var v: float = (_c(m, p) - c0) / (float(n) * dt())
	assert_true(airborne(p), "ainda no ar")
	var steer: float = g_opt("air_steer")
	if is_nan(steer):
		assert_almost_eq(v, base * g("air_control"), base * g("air_control") * 0.05 + 0.05,
			"no ar anda current_move_speed x air_control (%.2f m/s)" % v)
		return
	## D-109: no ar o controle lateral e reduzido e com embalo: a velocidade de lado sobe aos
	## poucos (aceleracao x air_steer) e nunca passa de current_move_speed x air_control.
	assert_gt(v, 0.0, "no ar ainda vai para o lado")
	assert_lte(v, base * g("air_control") + 0.05, "nunca mais rapido que current_move_speed x air_control (%.2f m/s)" % v)
	var a_air: float = steer * base / g("move_accel_seconds")
	var t_all: float = float(n + 2) * dt()
	assert_lte(_c(m, p) - c0, 0.5 * a_air * t_all * t_all * 1.15 + 0.02, "acelera de lado so com air_steer")


func test_salto_passa_por_cima_de_buraco_e_barreira() -> void:
	for t: String in ["buraco", "barreira"]:
		Log.clear_buffer()
		var elo: String = "ouro"
		var m: Node = await mode({"elo": elo}, false)
		if m == null:
			return
		var p: Player = player(m)
		var r: Array = _ramp_behind(m)
		var ramp_back: float = span(rect_of(patch(m, int(r[0]))), dir2(m)).x
		var depth: float = dims(t).y
		## Logo atras da rampa, sem encostar no corpo dela antes do salto.
		add(m, t, at(m, ramp_back - body() - 0.2 - depth * 0.5, 0.0))
		var s0: float = _s(m, p)
		var j: Dictionary = await _follow_jump(m, int(r[0]), float(r[1]) + air_s(road_speed(m)) + 1.0)
		assert_gte(int(j["jump"]), 0, "%s: saltou" % t)
		assert_eq(hits(m), 0, "%s: no ar a estrada passou o %s por baixo sem acerto" % [t, t])
		assert_almost_eq(_s(m, p), s0, 0.01, "%s: nao foi empurrada" % t)
		assert_eq(events("land").size(), 1, "%s: caiu" % t)
		drop(m)


func test_cair_no_buraco_conta() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var r: Array = _ramp_behind(m)
	var ramp_back: float = span(rect_of(patch(m, int(r[0]))), dir2(m)).x
	## O buraco chega embaixo dela exatamente no pouso.
	var center: float = ramp_back - road_speed(m) * air_s(road_speed(m))
	var hid: int = add(m, "buraco", at(m, center, 0.0))
	await wait_until(func() -> bool: return hits(m) >= 1, float(r[1]) + air_s(road_speed(m)) + 1.0)
	assert_eq(hits(m), 1, "pousar no buraco = um acerto")
	var hh: Array[Dictionary] = _hits_of("buraco")
	var lands: Array[Dictionary] = events("land")
	if hh.size() == 1 and lands.size() == 1:
		assert_eq(int(data_of(hh[0]).get("id", -1)), hid, "acerto do buraco do pouso")
		## D-109: o acerto sai depois da queda visivel (no quadro do pouso + hole_fall_seconds).
		assert_almost_eq(int(hh[0].get("frame", 0)), int(lands[0].get("frame", 0)) + _fall_frames(), 2, "no pouso + a queda")
	else:
		fail_test("esperava um pouso e um acerto de buraco (land %d, hit %d)" % [lands.size(), hh.size()])


## Agenda um perigo `type` mirado na heroina para acertar no meio do salto. `contact_s`: tempo
## do lancamento ate o contato.
func _hazard_mid_jump(m: Node, type: String, from: Vector3, to: Vector3, contact_s: float) -> int:
	var p: Player = player(m)
	var length: float = g("ramp_length")
	var gap: float = 1.0
	var t_jump: float = (body() + gap + length) / road_speed(m)
	var t_fire: float = t_jump + air_s(road_speed(m)) * 0.5 - contact_s
	var id: int = -1
	if t_fire >= 0.0:
		_ramp_behind(m, gap)
		await wait_physics_frames(frames_of(t_fire))
		id = int(m.call(&"fire_skill", type, from, to))
	else:
		id = int(m.call(&"fire_skill", type, from, to))
		await wait_physics_frames(frames_of(-t_fire))
		_ramp_behind(m, gap)
	await wait_until(func() -> bool: return events("land").size() > 0, t_jump + air_s(road_speed(m)) + 2.0)
	await wait_physics_frames(10)
	return id


func _frame_in_air(e: Dictionary) -> bool:
	var jumps: Array[Dictionary] = events("jump")
	var lands: Array[Dictionary] = events("land")
	if e.is_empty() or jumps.is_empty() or lands.is_empty():
		return false
	var f: int = int(e.get("frame", -1))
	return f >= int(jumps[0].get("frame", 0)) and f <= int(lands[0].get("frame", 0))


func test_no_ar_perigo_rasteiro_vira_desvio() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var params: Resource = m.call(&"get_params") as Resource
	var warn: float = float(params.get("circle_warn"))
	var p: Player = player(m)
	var me: Vector3 = Vector3(p.global_position.x, 0, p.global_position.z)
	var id: int = await _hazard_mid_jump(m, "circle", me + at(m, 0.0, 8.0), me, warn)
	var dodge: Dictionary = event_for("dodge", id)
	assert_false(dodge.is_empty(), "D-085: circulo em cima dela no ar = desvio")
	assert_true(event_for("hit", id).is_empty(), "nao e acerto")
	assert_eq(hits(m), 0, "nenhum acerto")
	if not dodge.is_empty():
		assert_true(_frame_in_air(dodge), "o circulo detonou com ela no ar")
		assert_eq(data_of(dodge).get("airborne", false), true, "log reflexo/dodge com airborne: true")


func test_no_ar_perigo_voador_ainda_acerta() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var params: Resource = m.call(&"get_params") as Resource
	var w: float = float(params.get("skillshot_warn"))
	var v: float = float(params.get("skillshot_speed"))
	var width: float = float(params.get("skillshot_width"))
	var p: Player = player(m)
	var me: Vector3 = Vector3(p.global_position.x, 0, p.global_position.z)
	var dist: float = 10.0
	var contact: float = w + (dist - width * 0.5 - body()) / v
	var id: int = await _hazard_mid_jump(m, "skillshot", me + at(m, 0.0, dist), me - at(m, 0.0, dist), contact)
	var hit: Dictionary = event_for("hit", id)
	assert_false(hit.is_empty(), "D-085: skillshot acerta mesmo no ar")
	assert_eq(hits(m), 1, "um acerto")
	if not hit.is_empty():
		assert_true(_frame_in_air(hit), "acertou com ela no ar")
