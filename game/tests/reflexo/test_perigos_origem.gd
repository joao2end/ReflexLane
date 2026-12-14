extends "res://tests/_support/estrada_d088.gd"
## D-095: perigos do Reflexo com origem visivel (lancadores fora da tela). Pedido do usuario:
## "os disparos para desviar estao vindo do nada; um laser deve vir da frente, do horizonte;
## projeteis deveriam cair do ceu; crie pontos de lancamento fora do campo de visao e a animacao
## saindo desse ponto e chegando na pista".
##
## So com a estrada ligada ("auto"/"manual"). Com o terreno "off" nada muda (guarda).
## - Quem viaja (skillshot, leque, bumerangue, orbe, bolha, dash): no quadro do aviso um
##   projetil visivel (o "portador") sai de um lancador no horizonte (alem da linha de
##   nascimento da estrada, no alto da tela ou fora dela) e vem pela estrada ate `from`, onde
##   chega ate o fim do aviso; dali o perigo segue como hoje.
## - Quem atinge area (circle, anel, cone = os rasteiros de GROUNDED): o portador comeca acima e
##   fora da vista e desce em arco ate a marca no chao, pousando no quadro da batida (fim do aviso).
## - A marca no chao aparece no mesmo quadro em que o portador e lancado.
## - Tempos de aviso, velocidades e o quadro do impacto nao mudam (D-055/D-064): os testes de
##   escape continuam valendo como estao.
## - Lancadores e portadores em pool no no `Lancadores`, pre-aquecidos, sem alocacao por quadro.
## - Log `reflexo/warn` ganha `origin: [x, y, z]`.
## Contrato: tests/CONTRATO_perigos_reflexo.md, secao "D-095". Passo de fisica exato
## (`await get_tree().physics_frame`).

const LAUNCH_ROOT: String = "Lancadores"
const API: PackedStringArray = ["fire_skill", "get_active_skills", "get_hazard_origin", "get_hazard_carrier"]
## Quem viaja pela estrada (sai do horizonte) e quem cai do ceu (rasteiros, GROUNDED).
const TRAVELERS: PackedStringArray = ["skillshot", "dash", "bolha", "leque", "orbe", "bumerangue"]
const SKY: PackedStringArray = ["circle", "anel", "cone"]
## Quem viaja: o lancador fica alem da linha de nascimento (s <= -spawn_distance), no maximo
## isto alem dela (m), e a no maximo isto (m) da borda da estrada atravessado.
const ORIGIN_MAX_BEYOND: float = 90.0
const ORIGIN_SIDE_SLACK: float = 6.0
## Quem viaja: na tela o lancador fica na borda de cima (y <= isto x altura) ou acima/fora dela.
const TOP_EDGE_FRAC: float = 0.08
## Direcao: o caminho (from -> to) e a chegada (origem -> from) vem do horizonte pela estrada:
## angulo com o sentido da estrada <= isto (graus).
const ALONG_MAX_DEG: float = 40.0
## Portador no quadro do aviso: a esta distancia (m) da origem.
const AT_ORIGIN_TOL: float = 0.3
## Quem viaja: no primeiro quadro sem aviso o portador esta a <= isto (m, no chao) de `from`.
const ARRIVE_TOL: float = 1.0
## Sem teleporte: passo por quadro <= isto x (distancia inicial / quadros do aviso) + folga.
const STEP_FACTOR: float = 3.0
const STEP_SLACK: float = 0.5
## Monotonia (m): nunca se afasta mais que isto de um quadro para o outro.
const MONO_TOL: float = 0.01
## Do ceu: origem a >= isto (m) de altura e >= isto (m, no chao) da marca; pousa com o centro a
## <= LAND_Y de altura e <= LAND_XZ da marca; no meio do voo >= ARC_MIN acima da corda.
const SKY_MIN_Y: float = 6.0
const SKY_MIN_XZ: float = 3.0
const LAND_Y: float = 0.35
const LAND_XZ: float = 0.35
const ARC_MIN: float = 0.3
## Quadros de tolerancia do pouso em relacao a batida.
const LAND_FRAME_TOL: int = 1
## Antes da batida o portador e visto pela camera (quadros antes).
const SEEN_BEFORE_STRIKE: int = 3
## Marca no chao: malha visivel com o centro abaixo disto (m).
const MARK_MAX_Y: float = 0.2
## Pool: nos no `Lancadores`.
const MAX_LAUNCH_NODES: int = 96
## Escape inalterado: impacto no mesmo quadro com e sem a estrada (+-).
const SAME_FRAME_TOL: int = 1
## Distancia minima de quem viaja ao ponto mirado na mira automatica (SPAWN_DISTANCE - folga).
const SPAWN_SLACK: float = 0.05
const WARN_TOL: float = 0.001
const AUTO_SECONDS: float = 14.0


func _api(m: Node) -> bool:
	for meth: String in API:
		if not need_method(m, meth):
			return false
	return true


func _origin(m: Node, id: int) -> Vector3:
	var v: Variant = m.call(&"get_hazard_origin", id)
	return v as Vector3 if v is Vector3 else Vector3(INF, INF, INF)


func _carrier(m: Node, id: int) -> Node3D:
	var v: Variant = m.call(&"get_hazard_carrier", id)
	return v as Node3D if v is Node3D else null


func _cam(m: Node) -> Camera3D:
	return m.get_viewport().get_camera_3d()


func _vp(m: Node) -> Vector2:
	return m.get_viewport().get_visible_rect().size


## Dentro da imagem da camera (na frente dela e dentro do retangulo da tela).
func _on_screen(m: Node, cam: Camera3D, w: Vector3) -> bool:
	if cam.is_position_behind(w):
		return false
	var p: Vector2 = cam.unproject_position(w)
	var vp: Vector2 = _vp(m)
	return p.x >= 0.0 and p.x <= vp.x and p.y >= 0.0 and p.y <= vp.y


## Na borda de cima da tela ou acima/fora dela (nunca no meio da imagem).
func _top_or_off(m: Node, cam: Camera3D, w: Vector3) -> bool:
	if cam.is_position_behind(w):
		return true
	var p: Vector2 = cam.unproject_position(w)
	return p.y <= _vp(m).y * TOP_EDGE_FRAC or not _on_screen(m, cam, w)


## Tem algo desenhado: o no e visivel e ele (ou um filho) e uma GeometryInstance3D visivel.
func _drawn(n: Node3D) -> bool:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree() or not n.is_visible_in_tree():
		return false
	if n is GeometryInstance3D:
		return true
	for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
		if (c as GeometryInstance3D).is_visible_in_tree():
			return true
	return false


## Marca no chao do perigo: alguma malha visivel do no do perigo rente ao chao.
func _ground_mark(sk: Node3D) -> bool:
	if sk == null or not sk.is_visible_in_tree():
		return false
	for c: Node in sk.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh != null and mi.global_position.y <= MARK_MAX_Y:
			return true
	return false


func _skill(m: Node, id: int) -> Node3D:
	for v: Variant in m.call(&"get_active_skills") as Array:
		var s: Node3D = v as Node3D
		if s != null and int(s.get("id")) == id:
			return s
	return null


func _warning(m: Node, sk: Node3D) -> bool:
	if sk == null or not (m.call(&"get_active_skills") as Array).has(sk):
		return false
	return bool(sk.call(&"is_warning"))


func _warn_s(elo: String, type: String) -> float:
	return Perigos.field(elo, str((Perigos.RULES[type] as Dictionary)["warn"]))


func _resolved(m: Node) -> int:
	var st: Dictionary = stats(m)
	return int(st.get("hit", 0)) + int(st.get("dodged", 0)) + int(st.get("blocked", 0))


## Geometria dos lancamentos manuais (heroina em s = 0, c = c0): quem viaja vem pela estrada do
## horizonte (from a 10 m na frente dela) e passa por ela; circulo/anel centrados nela; cone com
## o vertice 2,5 m na frente dela, eixo para ela.
func _shot(m: Node, type: String, c0: float = 0.0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if type == "circle" or type == "anel":
		out.append(at(m, -10.0, c0))
		out.append(at(m, 0.0, c0))
	elif type == "cone":
		out.append(at(m, -2.5, c0))
		out.append(at(m, 5.0, c0))
	else:
		out.append(at(m, -10.0, c0))
		out.append(at(m, 6.0, c0))
	return out


## Ponto do chao onde o portador de quem cai do ceu pousa (a marca): centro (circulo/anel) ou
## vertice (cone).
func _land_point(type: String, from: Vector3, to: Vector3) -> Vector3:
	return from if type == "cone" else to


func _fire(m: Node, type: String, from: Vector3, to: Vector3) -> int:
	return int(m.call(&"fire_skill", type, from, to))


func _ground_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _arr3(v: Variant) -> Vector3:
	var a: Array = v as Array
	if a == null or a.size() < 3:
		return Vector3(INF, INF, INF)
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _wait_resolved(m: Node, count: int, seconds: float) -> void:
	for i: int in frames_of(seconds):
		if _resolved(m) >= count:
			return
		await tick_frames(1)


# =============================================================================
# Tipos: quem cai do ceu = os rasteiros
# =============================================================================

func test_tipos_do_ceu_sao_os_rasteiros() -> void:
	var grounded: Variant = Perigos.script_const(SKILL_SCRIPT, "GROUNDED")
	if not (grounded is Dictionary):
		fail_test("contrato: ReflexoSkill.GROUNDED")
		return
	for t: String in Perigos.registered_types():
		var sky: bool = SKY.has(t)
		var trav: bool = TRAVELERS.has(t)
		assert_true(sky != trav, "D-095: %s e de um so grupo (viaja pela estrada OU cai do ceu); tipo novo precisa entrar aqui" % t)
		assert_eq(bool((grounded as Dictionary).get(t, not sky)), sky,
			"D-095: cai do ceu = rasteiro (GROUNDED) para %s" % t)


# =============================================================================
# Guarda: com o terreno "off" nada muda
# =============================================================================

func test_estrada_desligada_sem_origem_nem_lancadores() -> void:
	var m: Node = await mode({"elo": "ouro", "terrain": "off"})
	if m == null or not _api(m):
		return
	assert_null(m.find_child(LAUNCH_ROOT, true, false), "com o terreno off nao ha no %s" % LAUNCH_ROOT)
	for t: String in Perigos.registered_types():
		var sh: Array[Vector3] = _shot(m, t, 0.0)
		var id: int = _fire(m, t, sh[0], sh[1])
		assert_gte(id, 0, "fire_skill(%s) aceita com o terreno off" % t)
		var w: Dictionary = data_of(event_for("warn", id))
		assert_false(w.has("origin"), "off: o warn de %s fica como hoje (sem origin)" % t)
		assert_false(_origin(m, id).is_finite(), "off: get_hazard_origin(%s) = INF" % t)
		assert_null(_carrier(m, id), "off: sem portador para %s" % t)
		await _wait_resolved(m, _resolved(m) + 1, 6.0)
		await tick_frames(2)


# =============================================================================
# Log: warn com a origem
# =============================================================================

func test_warn_loga_a_origem_com_a_estrada() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": 0.0})
	if m == null or not _api(m):
		return
	for t: String in Perigos.registered_types():
		var sh: Array[Vector3] = _shot(m, t, 0.0)
		var id: int = _fire(m, t, sh[0], sh[1])
		var w: Dictionary = data_of(event_for("warn", id))
		assert_true(w.has("origin"), "D-095: warn de %s tem origin [x, y, z] (%s)" % [t, w])
		var o: Vector3 = _origin(m, id)
		assert_true(o.is_finite(), "get_hazard_origin(%s) com a estrada ligada" % t)
		if w.has("origin") and o.is_finite():
			assert_lte(_arr3(w["origin"]).distance_to(o), 0.01, "origin do log = get_hazard_origin (%s)" % t)
		await _wait_resolved(m, _resolved(m) + 1, 6.0)
		await tick_frames(2)


# =============================================================================
# Quem viaja: sai do lancador no horizonte e vem pela estrada ate `from`
# =============================================================================

func test_viajantes_saem_do_horizonte_e_chegam_a_from_no_fim_do_aviso() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo, "road_speed": 0.0})
	if m == null or not _api(m):
		return
	var p: Player = player(m)
	var spawn: float = g("spawn_distance")
	var half: float = road_half_m(m)
	for t: String in TRAVELERS:
		p.global_position = at(m, 0.0, 0.0)
		await tick_frames(20)
		var cam: Camera3D = _cam(m)
		if cam == null:
			fail_test("sem Camera3D ativa")
			return
		var sh: Array[Vector3] = _shot(m, t, 0.0)
		var from: Vector3 = sh[0]
		var r0: int = _resolved(m)
		var id: int = _fire(m, t, from, sh[1])
		var o: Vector3 = _origin(m, id)
		var car: Node3D = _carrier(m, id)
		var sk: Node3D = _skill(m, id)
		if not o.is_finite() or car == null:
			fail_test("%s: sem origem (%s) ou sem portador (%s) com a estrada ligada" % [t, o, car])
			return
		## Onde fica o lancador.
		var so: float = along_of(m, flat(o))
		assert_lte(so, -spawn + 0.01, "%s: lancador alem da linha de nascimento (s %.1f <= -%.1f)" % [t, so, spawn])
		assert_gte(so, -spawn - ORIGIN_MAX_BEYOND, "%s: lancador no horizonte, nao infinitamente longe (s %.1f)" % [t, so])
		assert_lte(absf(cross_of(m, flat(o))), half + ORIGIN_SIDE_SLACK, "%s: lancador na frente da estrada (c %.1f)" % [t, cross_of(m, flat(o))])
		assert_true(_top_or_off(m, cam, o), "%s: lancador na borda de cima da tela ou fora dela (tela %s, projecao %s)" % [
			t, _vp(m), cam.unproject_position(o)])
		var app: Vector2 = flat(from) - flat(o)
		assert_gte(app.normalized().dot(dir2(m)), cos(deg_to_rad(ALONG_MAX_DEG)), "%s: a chegada (origem -> from) vem pela estrada" % t)
		## Quadro do aviso: portador na origem, desenhado, e a marca no chao ja aparece.
		assert_lte(car.global_position.distance_to(o), AT_ORIGIN_TOL, "%s: portador na origem no quadro do aviso" % t)
		assert_true(_drawn(car), "%s: portador visivel no quadro do aviso" % t)
		assert_true(_ground_mark(sk), "%s: marca no chao no mesmo quadro do lancamento" % t)
		var root: Node = m.find_child(LAUNCH_ROOT, true, false)
		assert_true(root != null and root.is_ancestor_of(car), "%s: portador dentro do no %s (pool)" % [t, LAUNCH_ROOT])
		## Voo ate `from`.
		var d0: float = _ground_d(o, from)
		var warn_frames: int = frames_of(_warn_s(elo, t))
		var max_step: float = STEP_FACTOR * d0 / float(maxi(warn_frames, 1)) + STEP_SLACK
		var prev_d: float = d0
		var prev_p: Vector3 = car.global_position
		var end_tick: int = -1
		var worst_step: float = 0.0
		var away: int = 0
		var hidden: int = 0
		for i: int in warn_frames + 4:
			await tick_frames(1)
			var warning: bool = _warning(m, sk)
			if _drawn(car):
				var d: float = _ground_d(car.global_position, from)
				if d > prev_d + MONO_TOL:
					away += 1
				worst_step = maxf(worst_step, car.global_position.distance_to(prev_p))
				prev_d = d
				prev_p = car.global_position
			elif warning:
				hidden += 1
			if not warning:
				end_tick = i
				break
			assert_eq(_resolved(m), r0, "%s: nada resolve durante o voo do lancador" % t)
		assert_gte(end_tick, 0, "%s: o aviso acabou" % t)
		assert_eq(hidden, 0, "%s: portador visivel durante todo o aviso (%d quadros sumido)" % [t, hidden])
		assert_eq(away, 0, "%s: o portador so se aproxima de from (%d quadros se afastando)" % [t, away])
		assert_lte(worst_step, max_step, "%s: sem teleporte (passo %.2f m, maximo %.2f m)" % [t, worst_step, max_step])
		assert_lte(prev_d, ARRIVE_TOL, "%s: chegou a from ate o fim do aviso (a %.2f m)" % [t, prev_d])
		assert_true(_on_screen(m, cam, prev_p), "%s: chegando a from o portador aparece na tela" % t)
		await _wait_resolved(m, r0 + 1, 6.0)
		await tick_frames(10)


# =============================================================================
# Quem atinge area: cai do ceu em arco e pousa na batida
# =============================================================================

func test_area_cai_do_ceu_em_arco_e_pousa_na_batida() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo, "road_speed": 0.0})
	if m == null or not _api(m):
		return
	var p: Player = player(m)
	for t: String in SKY:
		p.global_position = at(m, 0.0, 0.0)
		await tick_frames(20)
		var cam: Camera3D = _cam(m)
		if cam == null:
			fail_test("sem Camera3D ativa")
			return
		var sh: Array[Vector3] = _shot(m, t, 0.0)
		var land: Vector3 = _land_point(t, sh[0], sh[1])
		var r0: int = _resolved(m)
		var id: int = _fire(m, t, sh[0], sh[1])
		var o: Vector3 = _origin(m, id)
		var car: Node3D = _carrier(m, id)
		var sk: Node3D = _skill(m, id)
		if not o.is_finite() or car == null:
			fail_test("%s: sem origem (%s) ou sem portador (%s) com a estrada ligada" % [t, o, car])
			return
		assert_gte(o.y, SKY_MIN_Y, "%s: vem do ceu (origem a %.1f m de altura)" % [t, o.y])
		assert_false(_on_screen(m, cam, o), "%s: a origem fica fora da vista (projecao %s, tela %s)" % [t, cam.unproject_position(o), _vp(m)])
		var hd0: float = _ground_d(o, land)
		assert_gte(hd0, SKY_MIN_XZ, "%s: desce em arco (origem a %.1f m da marca no chao)" % [t, hd0])
		assert_lte(car.global_position.distance_to(o), AT_ORIGIN_TOL, "%s: portador na origem no quadro do aviso" % t)
		assert_true(_drawn(car), "%s: portador visivel no quadro do aviso" % t)
		assert_true(_ground_mark(sk), "%s: marca no chao no mesmo quadro do lancamento" % t)
		var root: Node = m.find_child(LAUNCH_ROOT, true, false)
		assert_true(root != null and root.is_ancestor_of(car), "%s: portador dentro do no %s (pool)" % [t, LAUNCH_ROOT])
		var ys: Array[float] = [car.global_position.y]
		var hds: Array[float] = [_ground_d(car.global_position, land)]
		var seen: Array[bool] = [_on_screen(m, cam, car.global_position)]
		var strike: int = -1
		var landed: int = -1
		var horizon: int = frames_of(_warn_s(elo, t)) + 6
		for i: int in horizon:
			await tick_frames(1)
			if strike < 0 and not _warning(m, sk):
				strike = i + 1
			if landed < 0 and _drawn(car):
				ys.append(car.global_position.y)
				hds.append(_ground_d(car.global_position, land))
				seen.append(_on_screen(m, cam, car.global_position))
				if car.global_position.y <= LAND_Y:
					landed = ys.size() - 1
			if strike >= 0 and landed >= 0:
				break
		assert_gt(strike, 0, "%s: a batida aconteceu" % t)
		assert_gt(landed, 0, "%s: o portador pousou (alturas %s)" % [t, ys])
		if strike <= 0 or landed <= 0:
			await _wait_resolved(m, r0 + 1, 4.0)
			continue
		assert_between(landed, strike - LAND_FRAME_TOL, strike + LAND_FRAME_TOL,
			"%s: pousa no quadro da batida (pouso %d, batida %d quadros depois do aviso)" % [t, landed, strike])
		assert_lte(hds[landed], LAND_XZ, "%s: pousa na marca (a %.2f m)" % [t, hds[landed]])
		var up: int = 0
		var away: int = 0
		for k: int in range(1, landed + 1):
			if ys[k] > ys[k - 1] + MONO_TOL:
				up += 1
			if hds[k] > hds[k - 1] + MONO_TOL:
				away += 1
		assert_eq(up, 0, "%s: so desce (%d quadros subindo)" % [t, up])
		assert_eq(away, 0, "%s: so se aproxima da marca (%d quadros se afastando)" % [t, away])
		var mid: int = landed / 2
		var chord: float = ys[0] * hds[mid] / maxf(hd0, 0.001)
		assert_gte(ys[mid], chord + ARC_MIN, "%s: arco (no meio do voo a %.2f m; corda %.2f m)" % [t, ys[mid], chord])
		var before: int = maxi(landed - SEEN_BEFORE_STRIKE, 0)
		assert_true(seen[before], "%s: antes de pousar o portador aparece na tela" % t)
		await _wait_resolved(m, r0 + 1, 6.0)
		await tick_frames(10)


# =============================================================================
# Escape inalterado (D-055/D-064): o impacto sai no mesmo quadro com e sem a estrada
# =============================================================================

func _impact_frames(cfg: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var m: Node = await mode(cfg, false)
	if m == null:
		return out
	var p: Player = player(m)
	for t: String in Perigos.registered_types():
		p.global_position = at(m, 0.0, 0.0)
		await tick_frames(15)
		var sh: Array[Vector3] = _shot(m, t, 0.0)
		var f0: int = Engine.get_physics_frames()
		var id: int = _fire(m, t, sh[0], sh[1])
		await _wait_resolved(m, _resolved(m) + 1, 6.0)
		var e: Dictionary = event_for("hit", id)
		out[t] = int(e.get("frame", -1)) - f0 if not e.is_empty() else -1
		await tick_frames(20)
	drop(m)
	return out


func test_impacto_no_mesmo_quadro_com_e_sem_estrada() -> void:
	var elo: String = "desafiante"
	Log.clear_buffer()
	var off: Dictionary = await _impact_frames({"elo": elo, "terrain": "off"})
	Log.clear_buffer()
	var on: Dictionary = await _impact_frames({"elo": elo, "road_speed": 0.0})
	for t: String in Perigos.registered_types():
		var a: int = int(off.get(t, -1))
		var b: int = int(on.get(t, -1))
		assert_gt(a, 0, "%s acerta a heroina parada no caminho (sem estrada)" % t)
		assert_gt(b, 0, "%s acerta a heroina parada no caminho (com estrada)" % t)
		assert_between(b, a - SAME_FRAME_TOL, a + SAME_FRAME_TOL,
			"D-095: %s acerta no mesmo quadro com e sem a estrada (%d x %d quadros): o lancador nao muda o tempo de reacao" % [t, b, a])


# =============================================================================
# Lancamento automatico com a estrada
# =============================================================================

func test_auto_origem_coerente_e_tempos_dos_dados() -> void:
	var checked: int = 0
	var trav_seen: int = 0
	var sky_seen: int = 0
	var spawn_d: float = Perigos.spawn_distance()
	for elo: String in ["ferro", "desafiante"]:
		Log.clear_buffer()
		var m: Node = await mode({"elo": elo, "terrain": "auto", "spawn": "auto", "round_seconds": 30.0, "seed": 7, "waves": false}, false)
		if m == null:
			return
		if not _api(m):
			drop(m)
			return
		var spawn: float = g("spawn_distance")
		var half: float = road_half_m(m)
		var done: int = 0
		for i: int in frames_of(AUTO_SECONDS):
			await tick_frames(1)
			var ws: Array[Dictionary] = events("warn")
			var cam: Camera3D = _cam(m)
			while done < ws.size():
				var wd: Dictionary = data_of(ws[done])
				done += 1
				var t: String = str(wd.get("type", ""))
				var id: int = int(wd.get("id", -1))
				checked += 1
				assert_almost_eq(float(wd.get("warn_s", -1.0)), _warn_s(elo, t), WARN_TOL,
					"%s/%s: aviso = o dos dados (nada fica mais dificil)" % [elo, t])
				if not wd.has("origin"):
					fail_test("%s/%s: warn automatico sem origin (%s)" % [elo, t, wd])
					continue
				var o: Vector3 = _arr3(wd["origin"])
				var from: Vector2 = arr_v2(wd.get("from"))
				var to: Vector2 = arr_v2(wd.get("to"))
				if TRAVELERS.has(t):
					trav_seen += 1
					var aim: Vector2 = arr_v2(wd.get("aim")) if wd.has("aim") else flat(player(m).global_position)
					assert_gte(from.distance_to(aim), spawn_d - SPAWN_SLACK,
						"%s/%s: sai a SPAWN_DISTANCE do alvo como hoje (%.2f m)" % [elo, t, from.distance_to(aim)])
					assert_gte((to - from).normalized().dot(dir2(m)), cos(deg_to_rad(ALONG_MAX_DEG)),
						"%s/%s: vem do horizonte pela estrada (from -> to no sentido da estrada)" % [elo, t])
					assert_gte((from - flat(o)).normalized().dot(dir2(m)), cos(deg_to_rad(ALONG_MAX_DEG)),
						"%s/%s: a chegada (origem -> from) vem pela estrada" % [elo, t])
					assert_lte(along_of(m, flat(o)), -spawn + 0.01, "%s/%s: lancador alem da linha de nascimento" % [elo, t])
					assert_lte(absf(cross_of(m, flat(o))), half + ORIGIN_SIDE_SLACK, "%s/%s: lancador na frente da estrada" % [elo, t])
					if cam != null:
						assert_true(_top_or_off(m, cam, o), "%s/%s: lancador no alto da tela ou fora dela (%s)" % [elo, t, cam.unproject_position(o)])
				elif SKY.has(t):
					sky_seen += 1
					assert_gte(o.y, SKY_MIN_Y, "%s/%s: vem do ceu" % [elo, t])
					if cam != null:
						assert_false(_on_screen(m, cam, o), "%s/%s: origem fora da vista" % [elo, t])
				var car: Node3D = _carrier(m, id)
				assert_true(_drawn(car), "%s/%s: portador visivel no quadro do aviso" % [elo, t])
		drop(m)
	assert_gte(checked, 8, "avisos automaticos medidos (%d)" % checked)
	assert_gt(trav_seen, 0, "algum perigo que viaja foi lancado")
	assert_gt(sky_seen, 0, "algum perigo do ceu foi lancado")


# =============================================================================
# D-002: pool, pre-aquecimento, sem alocacao
# =============================================================================

func test_lancadores_em_pool_e_pre_aquecidos() -> void:
	var elo: String = "desafiante"
	var m: Node = await mode({"elo": elo, "terrain": "auto", "spawn": "auto", "round_seconds": 4.0, "seed": 3, "waves": false})
	if m == null or not _api(m):
		return
	var root: Node = m.find_child(LAUNCH_ROOT, true, false)
	assert_not_null(root, "D-095: no %s (lancadores e portadores) criado no _ready com a estrada ligada" % LAUNCH_ROOT)
	if root == null:
		return
	var n0: int = count_nodes(root)
	assert_lte(n0, MAX_LAUNCH_NODES, "no maximo %d nos de lancadores/portadores" % MAX_LAUNCH_NODES)
	assert_gt(n0, 1, "o pool ja nasce cheio (pre-aquecido): %d nos" % n0)
	var warm: Array = m.call(&"get_prewarm_list") as Array if m.has_method(&"get_prewarm_list") else []
	var grew: int = 0
	for i: int in frames_of(AUTO_SECONDS):
		await tick_frames(1)
		if count_nodes(root) != n0:
			grew += 1
	assert_gte(events("warn").size(), Perigos.registered_types().size(), "lancou pelo menos um bloco de tipos")
	assert_eq(grew, 0, "nos do %s nao mudam com os lancamentos (pool desde o inicio)" % LAUNCH_ROOT)
	var missing: Array[String] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		for mat: Material in materials_of(n as MeshInstance3D):
			if not warm.has(mat) and not missing.has(str(n.name)):
				missing.append(str(n.name))
	assert_true(missing.is_empty(), "materiais dos lancadores/portadores na lista de pre-aquecimento (faltam: %s)" % ", ".join(missing))


func test_sem_alocacao_com_portadores_voando() -> void:
	var elo: String = "ferro"
	var m: Node = await mode({"elo": elo, "road_speed": 0.0})
	if m == null or not _api(m):
		return
	var half: float = road_half_m(m)
	var p: Player = player(m)
	## Heroina numa borda, perigos na outra: ninguem acerta (sem efeitos de acerto na medicao).
	p.global_position = at(m, 0.0, -(half - body() - 0.1))
	var c_far: float = half - 1.5
	var types: PackedStringArray = Perigos.registered_types()
	## Primeira rodada: aquece os pools (pericos, flashes do cone, impactos).
	for t: String in types:
		var sh: Array[Vector3] = _shot(m, t, c_far)
		_fire(m, t, sh[0], sh[1])
	await _wait_resolved(m, types.size(), 8.0)
	await tick_frames(30)
	## Segunda rodada: medida.
	var ids: Array[int] = []
	for t: String in types:
		var sh: Array[Vector3] = _shot(m, t, c_far)
		ids.append(_fire(m, t, sh[0], sh[1]))
	await tick_frames(1)
	var with_carrier: int = 0
	for id: int in ids:
		if _carrier(m, id) != null:
			with_carrier += 1
	assert_eq(with_carrier, ids.size(), "todo perigo lancado tem portador")
	var base: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes0: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var hi: int = base
	var hi_nodes: int = nodes0
	for i: int in 60:
		await tick_frames(1)
		hi = maxi(hi, int(Performance.get_monitor(Performance.OBJECT_COUNT)))
		hi_nodes = maxi(hi_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	## Nodes: igualdade estrita (portador novo seria um Node). Objects: folga de +2, pois o som do
	## perigo (Sfx.play, ex.: estouro do anel) cria um AudioStreamPlayback (RefCounted, nao Node);
	## o mesmo +1 ocorre com o terreno "off". Alocar portadores estouraria Nodes e passaria da folga.
	assert_lte(hi, base + 2, "Objects nao crescem alem dos playbacks de audio com os portadores voando (base %d, pico %d)" % [base, hi])
	assert_lte(hi_nodes, nodes0, "Nodes nao crescem com os portadores voando (base %d, pico %d)" % [nodes0, hi_nodes])
