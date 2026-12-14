extends "res://tests/_support/levas_d109.gd"
## D-109 (4): so no Reflexo com a estrada, os obstaculos reagem fisicamente: molhado faz escorregar
## (embalo mensuravel, D-079 continua), pegajoso prende e solta aos poucos, andar contra uma barreira
## da um tropeco curto com recuo limitado (nunca para dentro de outra ameaca), cair num buraco tem
## queda visivel antes do acerto e da volta de hoje. Contrato: tests/CONTRATO_levas_reflexo.md.


func road(cfg: Dictionary = {}) -> Array:
	var full: Dictionary = {"elo": "ouro", "road_speed": 0.0}
	full.merge(cfg, true)
	var m: Node = await mode(full)
	if m == null:
		return []
	return [m, player(m)]


func fwd(m: Node) -> Vector3:
	var v: Vector2 = -dir2(m)
	return Vector3(v.x, 0.0, v.y)


func s_of(m: Node, p: Node3D) -> float:
	return along_of(m, flat(p.global_position))


# =============================================================================
# Dados
# =============================================================================

func test_dados_dos_obstaculos() -> void:
	if not floors_ok():
		return
	assert_between(g("sticky_hold_factor"), 0.05, 0.4, "D-109: pegajoso prende")
	assert_lt(g("sticky_hold_factor"), g("sticky_factor"), "prende mais do que o regime")
	assert_between(g("sticky_release_seconds"), 0.3, 1.2, "solta aos poucos")
	assert_between(g("barrier_knockback"), 0.3, 1.0, "recuo curto")
	assert_between(g("barrier_stagger_seconds"), 0.15, 0.4, "tropeco curto")
	assert_between(g("hole_fall_seconds"), 0.25, 0.6, "queda visivel")
	assert_between(g("hole_fall_depth"), 0.6, 2.0, "afunda")


# =============================================================================
# Molhado: embalo mensuravel com a aceleracao da D-109
# =============================================================================

func _stop_glide(wet: bool) -> float:
	var s: Array = await road()
	if s.is_empty():
		return NAN
	var m: Node = s[0]
	var p: Player = s[1]
	if wet:
		add(m, "molhado", Vector3.ZERO, 12.0)
	p.command_move(p.global_position + Vector3(cross2(m).x, 0, cross2(m).y) * -3.5)
	await tick_frames(frames_of(0.2))
	p.command_move(p.global_position + fwd(m) * 30.0)
	await tick_frames(frames_of(1.0))
	var x0: Vector3 = p.global_position
	p.stop()
	await tick_frames(frames_of(3.0))
	var out: float = flat(p.global_position).distance_to(flat(x0))
	drop(m)
	return out


func test_molhado_desliza_bem_mais_que_o_piso_normal() -> void:
	var normal: float = await _stop_glide(false)
	var wet: float = await _stop_glide(true)
	if is_nan(normal) or is_nan(wet):
		return
	assert_gte(wet, 3.0 * normal, "D-109: no molhado o embalo persiste (%.2f m vs %.2f m)" % [wet, normal])
	assert_gt(wet, 0.5, "desliza de verdade")


# =============================================================================
# Pegajoso: prende e solta aos poucos
# =============================================================================

func test_pegajoso_prende_e_solta_aos_poucos() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var full: float = p.current_move_speed()
	add(m, "pegajoso", at(m, -4.0, 0.0), 4.0)
	p.command_move(p.global_position + fwd(m) * 16.0)
	var enter: int = -1
	var leave: int = -1
	var speeds: Array[float] = []
	var flo: Array[String] = []
	for i: int in frames_of(4.5):
		var a: Vector3 = p.global_position
		await tick_frames(1)
		speeds.append(flat(p.global_position).distance_to(flat(a)) * tps())
		var f: String = floor_at(m, p.global_position.x, p.global_position.z)
		flo.append(f)
		if enter < 0 and f == "pegajoso":
			enter = i
		if enter >= 0 and leave < 0 and f != "pegajoso":
			leave = i
	assert_true(enter > 0 and leave > enter, "pre-condicao: passou pelo pegajoso (%d, %d)" % [enter, leave])
	if not (enter > 0 and leave > enter):
		return
	var hold: float = g2("sticky_hold_factor")
	for i: int in range(enter + 1, mini(enter + frames_of(0.1), leave)):
		assert_lte(speeds[i], hold * full * 1.15 + 0.05, "D-109: pisou no pegajoso e prendeu (quadro %d: %.2f m/s)" % [i - enter, speeds[i]])
	for i: int in range(enter + 1, speeds.size()):
		assert_lte(absf(speeds[i] - speeds[i - 1]), 0.25 * full + 0.01, "sem degrau de velocidade (quadro %d)" % i)
	var reg: int = enter + frames_of(g2("sticky_release_seconds") + 0.1)
	if reg < leave:
		assert_almost_eq(speeds[reg], g("sticky_factor") * full, 0.05 * full, "em regime: sticky_factor x cheia")
	var after: int = leave + frames_of(0.1)
	if after < speeds.size():
		assert_lt(speeds[after], 0.95 * full, "D-109: saindo, solta aos poucos (0,1 s depois %.2f)" % speeds[after])
	var back: int = leave + frames_of(g2("sticky_release_seconds") + g2("move_accel_seconds") + 0.1)
	if back < speeds.size():
		assert_gte(speeds[back], 0.95 * full, "e volta a velocidade cheia")


# =============================================================================
# Barreira: tropeco curto com recuo
# =============================================================================

func _contact_run(m: Node, p: Player, bar: int, frames: int) -> Dictionary:
	p.command_move(p.global_position + fwd(m) * 12.0)
	var r: Rect2 = rect_of(patch(m, bar))
	var contact: int = -1
	var s_contact: float = NAN
	var s_max: float = -INF
	var overlap: int = 0
	var track: Array[float] = []
	for i: int in frames:
		await tick_frames(1)
		var q: Vector2 = flat(p.global_position)
		track.append(along_of(m, q))
		if rect_dist(q, r) < body() - 0.01:
			overlap += 1
		if contact < 0 and rect_dist(q, r) < body() + 0.01:
			contact = i
			s_contact = along_of(m, q)
		if contact >= 0:
			s_max = maxf(s_max, along_of(m, q))
	return {"contact": contact, "s_contact": s_contact, "s_max": s_max, "overlap": overlap, "track": track}


func test_barreira_da_tropeco_com_recuo() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var bar: int = add(m, "barreira", at(m, -2.0, 0.0), 3.0)
	var stg: int = frames_of(g2("barrier_stagger_seconds"))
	var out: Dictionary = await _contact_run(m, p, bar, frames_of(1.5) + stg + 30)
	var contact: int = int(out["contact"])
	assert_gt(contact, 0, "pre-condicao: encostou na barreira")
	if contact < 0:
		return
	var push: float = float(out["s_max"]) - float(out["s_contact"])
	var kb: float = g2("barrier_knockback")
	assert_between(push, 0.7 * kb, 1.05 * kb, "D-109: recuo de ~barrier_knockback (%.2f m)" % push)
	var track: Array = out["track"]
	var peak: int = contact
	for i: int in range(contact, track.size()):
		if float(track[i]) >= float(out["s_max"]) - 0.001:
			peak = i
			break
	assert_between(peak - contact, stg - 2, stg + 2, "tropeco dura ~barrier_stagger_seconds (%d quadros)" % (peak - contact))
	for i: int in range(peak, track.size()):
		assert_gte(float(track[i]), float(out["s_max"]) - 0.002, "a ordem de andar foi cancelada: nao volta para a barreira")
	assert_eq(int(out["overlap"]), 0, "nunca entra na barreira")
	assert_eq(hits(m), 0, "tropeco nao e acerto")
	var st: Array[Dictionary] = events("stagger")
	assert_eq(st.size(), 1, "log reflexo/stagger, um por batida")
	if st.size() == 1:
		assert_eq(int(data_of(st[0]).get("id", -1)), bar, "stagger traz o id da barreira")
		assert_true(data_of(st[0]).has("push"), "stagger traz o recuo")


func test_recuo_nunca_leva_para_dentro_de_um_buraco() -> void:
	var s: Array = await road({"player_pos": [0, 0, 0]})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	## Barreira com a frente em s = -1,6; buraco logo atras dela (lado da camera), de s = -0,6.
	var bar: int = add(m, "barreira", at(m, -2.0, 0.0), 3.0)
	var hole: int = add(m, "buraco", at(m, 0.4, 0.0), 2.0)
	p.global_position = at(m, -1.05, 0.0)
	p.reset_physics_interpolation()
	await tick_frames(1)
	var hr: Rect2 = rect_of(patch(m, hole))
	var out: Dictionary = await _contact_run(m, p, bar, frames_of(1.0))
	assert_gt(int(out["contact"]), -1, "pre-condicao: bateu na barreira")
	assert_eq(events("stagger").size(), 1, "pre-condicao: tropecou")
	assert_eq(hits(m), 0, "D-109: o recuo nao a joga no buraco")
	assert_eq(events("fall").size(), 0, "sem queda")
	assert_gte(rect_dist(flat(p.global_position), hr), body() - 0.02, "o corpo fica fora do buraco")


# =============================================================================
# Buraco: queda visivel antes do acerto
# =============================================================================

func test_buraco_queda_visivel_e_depois_o_acerto() -> void:
	var s: Array = await road()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var hole: int = add(m, "buraco", at(m, -3.0, 0.0), 2.0)
	var r: Rect2 = rect_of(patch(m, hole))
	p.command_move(p.global_position + fwd(m) * 10.0)
	var enter: int = -1
	var ymin: float = INF
	var inside_bad: int = 0
	var air_bad: int = 0
	var jumped: bool = false
	var f0: int = Engine.get_physics_frames()
	for i: int in frames_of(2.5):
		await tick_frames(1)
		var q: Vector3 = p.global_position
		if enter < 0 and (r.has_point(flat(q)) or hits(m) > 0):
			enter = Engine.get_physics_frames()
		if enter >= 0 and hits(m) == 0:
			ymin = minf(ymin, q.y)
			if not r.grow(body()).has_point(flat(q)):
				inside_bad += 1
			if airborne(p):
				air_bad += 1
			if not jumped and Engine.get_physics_frames() - enter == 3 and p.has_method("cast_space_jump"):
				jumped = true
				p.call(&"cast_space_jump")
	assert_gt(enter, f0, "pre-condicao: entrou no buraco")
	var falls: Array[Dictionary] = events("fall")
	assert_eq(falls.size(), 1, "D-109: log reflexo/fall")
	if falls.size() == 1:
		assert_between(frame_of(falls[0]), enter - 1, enter + 1, "fall no quadro da entrada")
		assert_eq(int(data_of(falls[0]).get("id", -1)), hole, "fall traz o id do buraco")
	assert_lte(ymin, -0.5, "D-109: queda visivel (afundou ate %.2f m)" % ymin)
	assert_gte(ymin, -g2("hole_fall_depth") - 0.05, "afunda no maximo hole_fall_depth")
	assert_eq(inside_bad, 0, "na queda fica dentro do buraco")
	assert_eq(air_bad, 0, "na queda nao esta no ar (nem pula)")
	var hh: Array[Dictionary] = events("hit")
	assert_eq(hh.size(), 1, "um acerto so")
	if hh.size() == 1 and enter >= 0:
		var lag: int = frame_of(hh[0]) - enter
		var want: int = frames_of(g2("hole_fall_seconds"))
		assert_between(lag, want - 2, want + 2, "D-109: o acerto sai depois da queda (%d quadros, alvo %d)" % [lag, want])
	assert_almost_eq(p.global_position.y, 0.0, Y_TOL, "voltou ao chao")
	assert_gte(rect_dist(flat(p.global_position), r), body() - 0.01, "voltou fora do buraco (regras de volta de hoje)")
