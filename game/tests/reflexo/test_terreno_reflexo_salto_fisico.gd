extends "res://tests/_support/estrada_d088.gd"
## Salto da rampa com fisica coerente e sem "teleporte" no jogo DESENHADO (refina a D-091).
## Relato do usuario depois da D-091 (testes verdes): "O salto permanece com aspecto estranho,
## parece que esta acontecendo um teleporte. A fisica nao esta fazendo sentido." e "Quando estou
## subindo na rampa estou ficando travado pois tem um obstaculo logo apos."
##
## Medido no jogo renderizado (main c8271ea, RTX 3060, harness res://harness/scenes/salto_probe.tscn,
## ouro, estrada fixa 3 m/s, interpolacao de fisica ligada, por quadro desenhado a 60 e 120 FPS):
## - RAMPA COM BARREIRA ATRAS (o padrao da D-088: folga 0..ramp_follow_max = 0,2 m, menor que o
##   corpo 0,4 m): ela NUNCA salta. Perto do topo a barreira encosta no corpo e o empurrao da
##   barreira a devolve para a rampa (s = frente da barreira + corpo): fica presa a 1,35 m de
##   altura, carregada 13,5 m para tras a 3 m/s (parada ou andando contra a estrada, animacao
##   "walk"), ate ser prensada na borda: acerto e teletransporte de 1,35 m para baixo e para o
##   lado num quadro. Com a rampa sozinha (o que os testes da D-091 usam) tudo passava.
## - DECOLAGEM PARADA: na rampa ela sobe a 1,50 m/s (inclinacao 0,5 x estrada 3 m/s); no 1o
##   quadro no ar sobe a 3,67 m/s (2,45 x): o arco (pico jump_apex = 2,6 m em jump_seconds = 1,5 s) nao
##   nasce da velocidade da rampa, e um "chute" para cima. Andando (rampa a 4,0 m/s) sai a 3,74
##   (continuo). Gravidade do arco: constante, 6,3 m/s^2.
## - SOMBRA DO SALTO: no 1o quadro visivel ela e desenhada na posicao velha (centro da arena,
##   4 m longe dela) e desliza ate os pes em um passo de fisica (falta reset da interpolacao).
## - MODELO: o clipe jump_loop do manifesto vira "jump" na importacao (o Godot tira o sufixo
##   _loop): no ar, depois de 0,3 s, nenhum clipe toca (current_animation vazio, pose parada por
##   1,2 s). No pouso a cabeca desce 0,33 m em relacao aos pes num unico quadro a 60 FPS (jump_land
##   a 4,3x + achatamento de 18%); na decolagem sobe 0,14 m num quadro (esticada de 8% instantanea).
## - Sem deslocamento de raiz nos clipes (osso root parado; pelvis so ~0,1 m no plano). Camera,
##   piso (malha + uniform) e elementos: lisos em todo quadro desenhado (0,025 m/quadro a 120 FPS).
## Decisao D-097 (Aceita): gravidade FIXA (dado jump_gravity; tempo no ar e pico saem da
## velocidade de entrada) e corrida no lugar com a estrada correndo (testes no fim do arquivo).
## Quadros salvos em out/salto/ (ignorado pelo git). Contrato: tests/CONTRATO_terreno_reflexo.md,
## secao "Salto fisico".

const FIXED_ROAD: float = 3.0
## Continuidade na decolagem: velocidade vertical do 1o quadro no ar / do ultimo na rampa.
const VY_RATIO_MIN: float = 0.75
const VY_RATIO_MAX: float = 1.25
## Gravidade constante no arco: segunda diferenca de y por quadro a +-isto da mediana.
const G_TOL_FRAC: float = 0.05
const G_TOL_ABS: float = 0.00005
## Parada na rampa, sem comando: passo no chao por quadro antes de decolar (sem empurrao).
const NO_PUSH: float = 0.001
## O pe passa acima da barreira com esta folga (m).
const CLEAR_MARGIN: float = 0.2
## Ela chega ao topo: altura no ultimo quadro na rampa >= ramp_height - isto.
const TOP_TOL: float = 0.15
## Sombra desenhada a no maximo isto (m, no chao) do ponto desenhado da heroina.
const SHADOW_GAP_MAX: float = 0.25
## Reproducao de render > fisica (como a D-091): 4 quadros desenhados por passo.
const RENDER_PER_TICK: int = 4
const RENDER_FPS: int = 60
## Pose do modelo: altura da cabeca em relacao aos pes muda no maximo isto por quadro de 60 Hz
## (4,8 m/s; a queda no pouso e ~5,6 m/s e o jump_land a 1x desce o quadril a ~2,9 m/s).
const POSE_STEP_MAX: float = 0.08
## Deslocamento de raiz: quadril do modelo a no maximo isto (m, no chao) do no da heroina.
const ROOT_XZ_MAX: float = 0.25
const HEROINA_MANIFEST: String = "res://assets/models/heroina.manifest.json"

var _saved_tps: int = 60


func before_each() -> void:
	super()
	_saved_tps = Engine.physics_ticks_per_second


func after_each() -> void:
	Engine.physics_ticks_per_second = _saved_tps
	super()


func after_all() -> void:
	await wait_physics_frames(10)


# --- apoio -------------------------------------------------------------------------------

static func _rect_dist(p: Vector2, r: Rect2) -> float:
	var q: Vector2 = p.clamp(r.position, r.end)
	return p.distance_to(q)


## Rampa com a frente em s = `front` (c = 0) e, se `gap` >= 0, uma barreira da mesma largura
## logo atras (traseira da rampa - gap = frente da barreira): o par da D-088 item 4.
func _ramp_pair(m: Node, front: float, gap: float) -> Array[int]:
	var length: float = g("ramp_length")
	var width: float = g("ramp_width")
	var ramp: int = add(m, "rampa", at(m, front - length * 0.5, 0.0))
	var bar: int = -1
	if gap >= 0.0:
		var depth: float = g("barrier_depth")
		bar = add(m, "barreira", at(m, front - length - gap - depth * 0.5, 0.0), width)
	return [ramp, bar]


## Segue quadro a quadro de fisica: pos, air, hits e o retangulo da barreira no quadro.
func _rec(m: Node, p: Player, frames: int, bar: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"pos": p.global_position, "air": airborne(p), "hits": hits(m), "bar": _bar_rect(m, bar)})
	for i: int in frames:
		await tick_frames(1)
		out.append({"pos": p.global_position, "air": airborne(p), "hits": hits(m), "bar": _bar_rect(m, bar)})
	return out


func _bar_rect(m: Node, bar: int) -> Variant:
	if bar < 0:
		return null
	var d: Dictionary = patch(m, bar)
	return rect_of(d) if not d.is_empty() else null


func _first_air(rec: Array[Dictionary]) -> int:
	for i: int in rec.size():
		if rec[i]["air"]:
			return i
	return -1


func _first_land(rec: Array[Dictionary], take: int) -> int:
	if take < 0:
		return -1
	for i: int in range(take, rec.size()):
		if not rec[i]["air"]:
			return i
	return -1


func _y(rec: Array[Dictionary], i: int) -> float:
	return (rec[i]["pos"] as Vector3).y


## Cabeca (osso) e quadril do modelo da heroina, no mundo.
func _bones(p: Player) -> Dictionary:
	var um: UnitModel = p.get_model()
	if um == null or um.model == null:
		return {}
	var sk: Array[Node] = um.model.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty():
		return {}
	var s: Skeleton3D = sk[0] as Skeleton3D
	var head: int = s.find_bone("Head")
	if head < 0:
		head = s.find_bone("head")
	return {"skel": s, "head": head, "pelvis": s.find_bone("pelvis"), "um": um}


# =============================================================================
# Rampa com a barreira logo atras (o padrao real da D-088): decola, passa e pousa
# =============================================================================

## Parada, a rampa e a barreira vem pela estrada: a barreira nao pode empurra-la nem prende-la na
## rampa antes da decolagem; ela decola no topo, passa por cima da barreira com folga e pousa
## alem dela, sem acerto. Folga do padrao: 0 e ramp_follow_max.
func test_parada_rampa_com_barreira_atras_decola_passa_e_pousa() -> void:
	for gap: float in [g("ramp_follow_max"), 0.0]:
		Log.clear_buffer()
		var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD}, false)
		if m == null:
			return
		var p: Player = player(m)
		var ids: Array[int] = _ramp_pair(m, -1.0, gap)
		var limit: float = (1.0 + g("ramp_length") + gap + g("barrier_depth") + 2.0 * body()) / FIXED_ROAD + air_s(FIXED_ROAD) + 1.5
		var rec: Array[Dictionary] = await _rec(m, p, frames_of(limit), ids[1])
		_check_pair(m, rec, "parada, folga %.2f" % gap, true)
		drop(m)


## Subindo a rampa andando contra a estrada, com a barreira logo atras dela: nunca e empurrada de
## volta (o s dela so diminui ate decolar), decola, passa por cima e pousa alem da barreira.
func test_andando_rampa_com_barreira_atras_decola_passa_e_pousa() -> void:
	for gap: float in [g("ramp_follow_max"), 0.0]:
		Log.clear_buffer()
		var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD}, false)
		if m == null:
			return
		var p: Player = player(m)
		var ids: Array[int] = _ramp_pair(m, -3.0, gap)
		p.command_move(at(m, -16.0, 0.0))
		var limit: float = 6.0 / (p.current_move_speed() + FIXED_ROAD) + air_s(FIXED_ROAD, p.current_move_speed()) + 1.5
		var rec: Array[Dictionary] = await _rec(m, p, frames_of(limit), ids[1])
		_check_pair(m, rec, "andando, folga %.2f" % gap, false)
		drop(m)


func _check_pair(m: Node, rec: Array[Dictionary], label: String, still: bool) -> void:
	var take: int = _first_air(rec)
	var land: int = _first_land(rec, take)
	var end_i: int = take if take > 0 else rec.size()
	## Antes de decolar: sem empurrao da barreira.
	var pushed: Array[String] = []
	var back: Array[String] = []
	for i: int in range(1, end_i):
		var a: Vector3 = rec[i - 1]["pos"]
		var b: Vector3 = rec[i]["pos"]
		var ds: float = flat(b).distance_to(flat(a))
		## s cresce no sentido da estrada; andando, o comando a leva para s menor
		var along: float = along_of(m, flat(b) - flat(a))
		if still and ds > NO_PUSH:
			pushed.append("q%d %.3f m" % [i, ds])
		if not still and along > NO_PUSH:
			back.append("q%d +%.3f m" % [i, along])
	if not still:
		assert_true(back.is_empty(), "%s: subindo, a barreira nunca a empurra de volta antes de decolar: %s" % [label, ", ".join(back.slice(0, 6))])
	else:
		assert_true(pushed.is_empty(),
			"%s: parada, nada a move antes de decolar (a barreira atras da rampa nao a empurra): %d quadros, %s" % [label, pushed.size(), ", ".join(pushed.slice(0, 6))])
	assert_gt(take, 0, "%s: decolou no topo da rampa (hoje fica presa na rampa, carregada pela barreira, a %.2f m)" % [label, _y(rec, rec.size() - 1)])
	if take <= 0:
		return
	assert_gte(_y(rec, take - 1), g("ramp_height") - TOP_TOL, "%s: decolou do topo (altura %.2f no ultimo quadro na rampa)" % [label, _y(rec, take - 1)])
	## Passa por cima: todo quadro com o corpo sobre a barreira e no ar com o pe acima dela.
	var low: Array[String] = []
	var over: int = 0
	for i: int in rec.size():
		if rec[i]["bar"] == null:
			continue
		var pos: Vector3 = rec[i]["pos"]
		if _rect_dist(Vector2(pos.x, pos.z), rec[i]["bar"] as Rect2) >= body():
			continue
		over += 1
		## Ainda na rampa e ja acima da barreira (ultimos quadros, corpo sobre a pegada dela): ela
		## esta acima, nao e passar por baixo. So conta o que esta abaixo da altura da barreira.
		if not rec[i]["air"] and pos.y >= g("barrier_height"):
			continue
		if not rec[i]["air"] or pos.y < g("barrier_height") + CLEAR_MARGIN:
			low.append("q%d y=%.2f%s" % [i, pos.y, "" if rec[i]["air"] else " (no chao)"])
	assert_gt(over, 0, "%s: a barreira passou por baixo dela" % label)
	assert_true(low.is_empty(), "%s: sobre a barreira, no ar com o pe >= %.2f m: %s" % [label, g("barrier_height") + CLEAR_MARGIN, ", ".join(low.slice(0, 6))])
	assert_gt(land, take, "%s: pousou" % label)
	if land > 0 and rec[land]["bar"] != null:
		var lp: Vector3 = rec[land]["pos"]
		assert_gte(_rect_dist(Vector2(lp.x, lp.z), rec[land]["bar"] as Rect2), body(), "%s: pousou alem da barreira (fora dela)" % label)
	assert_eq(int(rec[rec.size() - 1]["hits"]), 0, "%s: nenhum acerto (nem prensada)" % label)


## Espaco do padrao para pousar: depois do salto de uma rampa do "auto", a proxima linha com
## bloqueio nas faixas da rampa so chega a linha da heroina depois do pouso mais a reacao do elo
## (no pior caso: estrada na velocidade inicial, menor intervalo do elo).
func test_padroes_dao_espaco_para_pousar_depois_da_rampa() -> void:
	var bad: Array[String] = []
	for elo: String in Rules.ELOS:
		if not d088_ok(elo):
			return
		var v: float = e_num(elo, "road_speed")
		## D-097: tempo no ar da fisica; o pior caso e andando contra a estrada (salto mais longo)
		var t_land: float = g("ramp_length") / v + maxf(air_s(v), air_s(v, speed(elo)))
		for pt: Variant in pattern_list():
			if not usable(pt, elo):
				continue
			for ch: Variant in chunks_of(pt):
				if str(pget(ch, "type", "")) != "rampa":
					continue
				var k: int = int(pget(ch, "row", 0))
				var lanes: int = int(pget(ch, "lanes", 0))
				for other: Variant in chunks_of(pt):
					var j: int = int(pget(other, "row", 0))
					var t: String = str(pget(other, "type", ""))
					if j <= k or not BLOCKERS.has(t) or (int(pget(other, "lanes", 0)) & lanes) == 0:
						continue
					var slack: float = float(j - k) * gap_min(elo) - t_land
					if slack < reaction(elo):
						bad.append("%s %s: linha %d chega %.2f s depois do pouso (reacao %.2f)" % [elo, str(pget(pt, "id", "")), j, slack, reaction(elo)])
	assert_true(bad.is_empty(), "padroes sem espaco para pousar depois da rampa: %s" % "; ".join(bad.slice(0, 8)))


# =============================================================================
# Fisica do arco: continua com a rampa, gravidade constante
# =============================================================================

## Velocidade vertical (m/s) por quadro na decolagem: ultimo quadro na rampa e primeiro no ar.
func _takeoff_vy(rec: Array[Dictionary], take: int) -> Vector2:
	var vr: float = (_y(rec, take - 1) - _y(rec, take - 2)) / dt()
	var va: float = (_y(rec, take) - _y(rec, take - 1)) / dt()
	return Vector2(vr, va)


## Parada, a rampa passa por baixo: ela sobe a inclinacao x estrada (1,5 m/s no ouro a 3 m/s).
## Ao sair do topo, a velocidade vertical continua essa (nada de chute para cima: hoje 3,67 m/s).
func test_decolagem_parada_continua_a_velocidade_vertical_da_rampa() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	_ramp_pair(m, -1.0, -1.0)
	var rec: Array[Dictionary] = await _rec(m, p, frames_of((1.0 + g("ramp_length") + body()) / FIXED_ROAD + 0.5), -1)
	var take: int = _first_air(rec)
	assert_gt(take, 2, "decolou")
	if take <= 2:
		return
	var vy: Vector2 = _takeoff_vy(rec, take)
	var climb: float = g("ramp_height") / g("ramp_length") * FIXED_ROAD
	assert_almost_eq(vy.x, climb, climb * 0.1, "na rampa sobe inclinacao x estrada (%.2f m/s)" % climb)
	assert_between(vy.y / maxf(vy.x, 0.001), VY_RATIO_MIN, VY_RATIO_MAX,
		"decolagem continua: 1o quadro no ar sobe %.2f m/s, ultimo na rampa %.2f m/s (razao %.2f, aceito %.2f..%.2f)" %
		[vy.y, vy.x, vy.y / maxf(vy.x, 0.001), VY_RATIO_MIN, VY_RATIO_MAX])


## Andando contra a estrada a rampa a sobe mais rapido; a decolagem continua essa velocidade.
func test_decolagem_andando_continua_a_velocidade_vertical_da_rampa() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	_ramp_pair(m, -3.0, -1.0)
	p.command_move(at(m, -16.0, 0.0))
	var rec: Array[Dictionary] = await _rec(m, p, frames_of(6.0 / (p.current_move_speed() + FIXED_ROAD) + 0.5), -1)
	var take: int = _first_air(rec)
	assert_gt(take, 2, "decolou")
	if take <= 2:
		return
	var vy: Vector2 = _takeoff_vy(rec, take)
	assert_between(vy.y / maxf(vy.x, 0.001), VY_RATIO_MIN, VY_RATIO_MAX,
		"decolagem continua: 1o quadro no ar sobe %.2f m/s, ultimo na rampa %.2f m/s" % [vy.y, vy.x])


## No ar a aceleracao vertical e constante (gravidade), do 2o quadro no ar ao penultimo, e o
## pouso chega no chao com a velocidade do arco (sem estalo no ultimo quadro).
func test_arco_com_gravidade_constante_e_pouso_sem_estalo() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	_ramp_pair(m, -1.0, -1.0)
	var rec: Array[Dictionary] = await _rec(m, p, frames_of((1.0 + g("ramp_length") + body()) / FIXED_ROAD + air_s(FIXED_ROAD) + 1.0), -1)
	var take: int = _first_air(rec)
	var land: int = _first_land(rec, take)
	assert_gt(take, 2, "decolou")
	assert_gt(land, take + 6, "pousou")
	if take <= 2 or land <= take + 6:
		return
	var acc: Array[float] = []
	for i: int in range(take + 1, land - 1):
		acc.append(_y(rec, i + 1) - 2.0 * _y(rec, i) + _y(rec, i - 1))
	var sorted: Array[float] = acc.duplicate()
	sorted.sort()
	var med: float = sorted[sorted.size() / 2]
	assert_lt(med, 0.0, "no ar a aceleracao vertical e para baixo")
	var off: Array[String] = []
	for i: int in acc.size():
		if absf(acc[i] - med) > absf(med) * G_TOL_FRAC + G_TOL_ABS:
			off.append("q%d %.2f m/s2" % [take + 1 + i, acc[i] / (dt() * dt())])
	assert_true(off.is_empty(), "gravidade constante (%.2f m/s2): %s" % [med / (dt() * dt()), ", ".join(off.slice(0, 6))])
	var last_air: float = _y(rec, land - 1) - _y(rec, land - 2)
	var touch: float = _y(rec, land) - _y(rec, land - 1)
	var expect: float = last_air + med
	assert_almost_eq(touch, expect, absf(expect) * 0.5 + 0.005,
		"o ultimo passo ate o chao segue o arco (%.3f m; arco daria %.3f m)" % [touch, expect])


# =============================================================================
# O que e desenhado: sombra, pose do modelo, clipes
# =============================================================================

## Por quadro DESENHADO com interpolacao (4 quadros por passo de fisica): a sombra do salto fica
## sob a heroina desenhada desde o primeiro quadro em que aparece (hoje: nasce no centro da
## arena, 4 m longe, e desliza ate os pes).
func test_sombra_do_salto_sob_a_heroina_em_todo_quadro_desenhado() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	var shadow: Node3D = m.find_child("SombraSalto", true, false) as Node3D
	assert_not_null(shadow, "no SombraSalto (sombra do salto) dentro de TerrenoDinamico")
	if shadow == null:
		return
	## Longe do centro (onde a sombra comeca escondida).
	p.global_position = at(m, 4.0, 1.5)
	p.reset_physics_interpolation()
	await tick_frames(2)
	_ramp_pair(m, 3.0, -1.0)
	Engine.physics_ticks_per_second = RENDER_FPS / RENDER_PER_TICK
	var seen: int = 0
	var bad: Array[String] = []
	var budget_frames: int = int(((1.0 + g("ramp_length") + body()) / FIXED_ROAD + 0.8) * RENDER_FPS)
	for i: int in budget_frames:
		await get_tree().process_frame
		if not shadow.is_visible_in_tree():
			continue
		seen += 1
		var sp: Vector3 = shadow.get_global_transform_interpolated().origin
		var hp: Vector3 = p.get_global_transform_interpolated().origin
		var gap: float = flat(sp).distance_to(flat(hp))
		if gap > SHADOW_GAP_MAX:
			bad.append("quadro %d (%d visivel): %.2f m" % [i, seen, gap])
	Engine.physics_ticks_per_second = _saved_tps
	assert_gt(seen, 0, "a sombra apareceu no salto")
	assert_true(bad.is_empty(), "a sombra desenhada fica sob a heroina desenhada (<= %.2f m): %s" % [SHADOW_GAP_MAX, ", ".join(bad.slice(0, 6))])


## A pose do modelo nao salta: a altura da cabeca em relacao aos pes muda no maximo
## POSE_STEP_MAX por quadro na decolagem, no ar e no pouso (hoje: -0,33 m num quadro no pouso,
## +0,14 m na decolagem).
func test_pose_do_modelo_sem_estalo_na_decolagem_e_no_pouso() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	var b: Dictionary = _bones(p)
	if b.is_empty() or int(b["head"]) < 0:
		fail_test("modelo da heroina sem Skeleton3D/osso Head")
		return
	var sk: Skeleton3D = b["skel"]
	var head: int = b["head"]
	_ramp_pair(m, -1.0, -1.0)
	var frames: int = frames_of((1.0 + g("ramp_length") + body()) / FIXED_ROAD + air_s(FIXED_ROAD) + 1.2)
	var off: Array[float] = []
	var air: Array[bool] = []
	for i: int in frames:
		await get_tree().process_frame
		var hw: Vector3 = sk.global_transform * sk.get_bone_global_pose(head).origin
		off.append(hw.y - p.global_position.y)
		air.append(airborne(p))
	var take: int = air.find(true)
	assert_gt(take, 0, "decolou")
	if take <= 0:
		return
	var land: int = air.find(false, take)
	assert_gt(land, take, "pousou")
	var bad: Array[String] = []
	for i: int in range(maxi(take - 10, 1), off.size()):
		var d: float = off[i] - off[i - 1]
		if absf(d) > POSE_STEP_MAX:
			var phase: String = "decolagem" if i < take + 10 else ("pouso" if land > 0 and i >= land - 1 else "ar")
			bad.append("q%d (%s) %+.3f m" % [i, phase, d])
	assert_true(bad.is_empty(), "cabeca x pes muda <= %.2f m por quadro: %s" % [POSE_STEP_MAX, ", ".join(bad.slice(0, 8))])


## No ar o modelo toca um clipe o tempo todo (o do ar depois da decolagem): hoje o clipe
## "jump_loop" nao existe no modelo importado e a pose fica parada 1,2 s.
func test_no_ar_o_modelo_toca_um_clipe_o_tempo_todo() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	var um: UnitModel = p.get_model()
	if um == null or um.player == null:
		fail_test("heroina sem UnitModel/AnimationPlayer")
		return
	_ramp_pair(m, -1.0, -1.0)
	var frames: int = frames_of((1.0 + g("ramp_length") + body()) / FIXED_ROAD + air_s(FIXED_ROAD) + 0.3)
	var since: float = -1.0
	var still: int = 0
	var air_frames: int = 0
	for i: int in frames:
		await get_tree().process_frame
		if not airborne(p):
			if since >= 0.0:
				break
			continue
		since = maxf(since, 0.0) + dt()
		if since <= UnitModel.JUMP_START_SECONDS + 0.15:
			continue
		air_frames += 1
		if not um.player.is_playing() or str(um.player.current_animation) == "":
			still += 1
	assert_gt(air_frames, 10, "ficou no ar")
	assert_eq(still, 0, "no ar, %d de %d quadros sem clipe tocando (pose parada)" % [still, air_frames])


## Todo clipe do manifesto da heroina existe com o mesmo nome no modelo importado (o Godot tira
## sufixos como "_loop" na importacao: "jump_loop" vira "jump").
func test_clipes_do_manifesto_existem_no_modelo_importado() -> void:
	if not FileAccess.file_exists(HEROINA_MANIFEST):
		fail_test("falta %s" % HEROINA_MANIFEST)
		return
	var man: Variant = JSON.parse_string(FileAccess.get_file_as_string(HEROINA_MANIFEST))
	var anims: Array = (man as Dictionary).get("animations", []) as Array if man is Dictionary else []
	var m: Node = await mode({"elo": "ouro", "road_speed": 0.0})
	if m == null:
		return
	var um: UnitModel = player(m).get_model()
	if um == null or um.player == null:
		fail_test("heroina sem AnimationPlayer")
		return
	var missing: Array[String] = []
	for a: Variant in anims:
		if not um.player.has_animation(StringName(str(a))):
			missing.append(str(a))
	assert_true(missing.is_empty(), "clipes do manifesto que nao existem no modelo importado: %s (importados: %s)" %
		[", ".join(missing), ", ".join(PackedStringArray(um.player.get_animation_list()))])


## Guarda: os clipes nao tiram o corpo de cima do no da heroina (sem deslocamento de raiz):
## o quadril fica a <= ROOT_XZ_MAX dela no chao durante todo o salto.
func test_salto_sem_deslocamento_de_raiz_do_modelo() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	var b: Dictionary = _bones(p)
	if b.is_empty() or int(b["pelvis"]) < 0:
		fail_test("modelo da heroina sem osso pelvis")
		return
	var sk: Skeleton3D = b["skel"]
	var pel: int = b["pelvis"]
	_ramp_pair(m, -1.0, -1.0)
	var worst: float = 0.0
	for i: int in frames_of((1.0 + g("ramp_length") + body()) / FIXED_ROAD + air_s(FIXED_ROAD) + 1.0):
		await get_tree().process_frame
		var w: Vector3 = sk.global_transform * sk.get_bone_global_pose(pel).origin
		worst = maxf(worst, flat(w).distance_to(flat(p.global_position)))
	assert_lte(worst, ROOT_XZ_MAX, "quadril do modelo a <= %.2f m do no no chao (medido %.3f m)" % [ROOT_XZ_MAX, worst])


# =============================================================================
# D-097: gravidade FIXA (dado jump_gravity); tempo no ar e pico saem da velocidade de entrada
# =============================================================================

## Um salto da rampa com a estrada fixa: parada ou subindo andando contra a estrada.
## Devolve {g (m/s^2 medida), air (quadros no ar), peak (m), hero (m/s andando)}.
func _jump_profile(walk: bool) -> Dictionary:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD}, false)
	if m == null:
		return {}
	var p: Player = player(m)
	var hero: float = 0.0
	if walk:
		hero = p.current_move_speed()
		_ramp_pair(m, -3.0, -1.0)
		p.command_move(at(m, -16.0, 0.0))
	else:
		_ramp_pair(m, -1.0, -1.0)
	var rec: Array[Dictionary] = await _rec(m, p, frames_of(4.0 / (FIXED_ROAD + hero) + air_s(FIXED_ROAD, hero) + 1.0), -1)
	drop(m)
	var take: int = _first_air(rec)
	var land: int = _first_land(rec, take)
	if take <= 2 or land <= take + 6:
		return {"take": take, "land": land, "hero": hero}
	var acc: Array[float] = []
	for i: int in range(take + 1, land - 1):
		acc.append(_y(rec, i + 1) - 2.0 * _y(rec, i) + _y(rec, i - 1))
	acc.sort()
	var peak: float = 0.0
	for i: int in range(take, land):
		peak = maxf(peak, _y(rec, i))
	return {"take": take, "land": land, "g": -acc[acc.size() / 2] / (dt() * dt()), "air": land - take, "peak": peak, "hero": hero}


## A mesma gravidade (o dado jump_gravity) parada e andando; o tempo no ar e o pico sao os da
## fisica para a velocidade de entrada (parada mais curto e baixo, andando mais longo e alto).
## Hoje: falta o dado e o arco e montado em jump_seconds (a gravidade muda com a altura de saida).
func test_gravidade_fixa_igual_parada_e_andando() -> void:
	var gg: float = g("jump_gravity")
	if is_nan(gg):
		return
	var still: Dictionary = await _jump_profile(false)
	var walk: Dictionary = await _jump_profile(true)
	for d: Dictionary in [still, walk]:
		var hero: float = float(d.get("hero", 0.0))
		var label: String = "andando" if hero > 0.0 else "parada"
		if not d.has("g"):
			fail_test("%s: nao decolou/pousou (decolagem %d, pouso %d)" % [label, int(d.get("take", -1)), int(d.get("land", -1))])
			continue
		assert_almost_eq(float(d["g"]), gg, gg * G_TOL_FRAC, "%s: gravidade = jump_gravity (%.2f m/s^2)" % [label, gg])
		assert_almost_eq(float(d["air"]), float(frames_of(air_s(FIXED_ROAD, hero))), 2.0,
			"%s: tempo no ar da fisica (%.2f s) para a decolagem a %.2f m/s" % [label, air_s(FIXED_ROAD, hero), takeoff_vy(FIXED_ROAD, hero)])
		assert_almost_eq(float(d["peak"]), air_peak(FIXED_ROAD, hero), Y_TOL,
			"%s: pico da fisica (ramp_height + v0^2 / 2g = %.2f m)" % [label, air_peak(FIXED_ROAD, hero)])
	if still.has("g") and walk.has("g"):
		assert_almost_eq(float(walk["g"]), float(still["g"]), float(still["g"]) * G_TOL_FRAC,
			"a mesma gravidade nos dois saltos (parada %.2f, andando %.2f m/s^2)" % [float(still["g"]), float(walk["g"])])
		assert_gt(int(walk["air"]), int(still["air"]), "entrando mais rapido, fica mais tempo no ar")


## Dados coerentes (D-097): o pico do salto PARADO na velocidade inicial de cada elo alcanca
## jump_apex (jump_apex vira o pico minimo garantido) e passa a barreira com folga. O
## implementador ajusta jump_apex / rampa / jump_gravity.
func test_dados_pico_parado_alcanca_jump_apex_em_todo_elo() -> void:
	if is_nan(g("jump_gravity")):
		return
	for elo: String in Rules.ELOS:
		if not data_ok(elo):
			return
		var v: float = road_speed_of(elo)
		assert_gte(air_peak(v), g("jump_apex") - 0.01,
			"%s: parada, estrada a %.2f m/s, o pico e %.2f m; jump_apex %.2f precisa ser <= isso" % [elo, v, air_peak(v), g("jump_apex")])
		assert_gte(air_peak(v), g("barrier_height") + CLEAR_MARGIN, "%s: o pico parado passa a barreira com folga" % elo)


# =============================================================================
# D-100: teto de altura no salto da rampa
# =============================================================================

## Teto absoluto do pico do salto (m) pedido pela D-100 (dados: jump_apex_max <= isto).
const APEX_MAX_LIMIT: float = 3.5


## Dados do teto: `jump_vy_max` (m/s) e `jump_apex_max` (m, <= 3,5). O teto de velocidade e
## coerente com o de altura (ramp_height + jump_vy_max^2 / 2g <= jump_apex_max), e jump_apex
## (pico minimo parado) cabe dentro do teto.
func test_d100_dados_do_teto_do_salto() -> void:
	var vmax: float = g_opt("jump_vy_max")
	var amax: float = g_opt("jump_apex_max")
	var gg: float = g("jump_gravity")
	if is_nan(vmax) or is_nan(amax):
		fail_test("dados sem jump_vy_max / jump_apex_max (D-100)")
		return
	if is_nan(gg):
		return
	assert_gt(vmax, 0.0, "jump_vy_max > 0")
	assert_lte(amax, APEX_MAX_LIMIT, "jump_apex_max <= %.1f m" % APEX_MAX_LIMIT)
	assert_gte(amax, g("jump_apex"), "jump_apex_max >= jump_apex")
	assert_lte(g("ramp_height") + vmax * vmax / (2.0 * gg), amax + 0.01,
		"ramp_height + jump_vy_max^2 / 2g (%.2f m) cabe em jump_apex_max (%.2f m)" % [g("ramp_height") + vmax * vmax / (2.0 * gg), amax])


## Todo elo: parado o salto e o da fisica sem corte que alcanca jump_apex e passa a barreira; andando
## contra a estrada na velocidade MAXIMA dela o pico nunca passa de jump_apex_max (e a velocidade
## vertical de jump_vy_max). O helper `takeoff_vy` ja aplica o teto.
func test_d100_todo_elo_parado_alcanca_e_andando_nao_passa_do_teto() -> void:
	var vmax: float = g_opt("jump_vy_max")
	var amax: float = g_opt("jump_apex_max")
	if is_nan(g("jump_gravity")):
		return
	if is_nan(vmax) or is_nan(amax):
		fail_test("dados sem jump_vy_max / jump_apex_max (D-100)")
		return
	var slope: float = g("ramp_height") / g("ramp_length")
	for elo: String in Rules.ELOS:
		if not data_ok(elo):
			return
		var v0: float = road_speed_of(elo)
		var vmx: float = maxf(e_num(elo, "road_speed_max"), v0)
		## parado, na velocidade inicial: sem corte (decolagem inalterada)
		assert_lte(slope * v0, vmax + 0.001, "%s: parada a %.2f m/s a decolagem (%.2f m/s) nao e cortada pelo teto %.2f" % [elo, v0, slope * v0, vmax])
		assert_gte(air_peak(v0), g("jump_apex") - 0.01, "%s: pico parado %.2f >= jump_apex %.2f" % [elo, air_peak(v0), g("jump_apex")])
		assert_gte(air_peak(v0), g("barrier_height") + CLEAR_MARGIN, "%s: pico parado passa a barreira com folga" % elo)
		## andando, na estrada mais rapida do elo
		assert_lte(takeoff_vy(vmx, speed(elo)), vmax + 0.001, "%s: andando a decolagem sobe <= jump_vy_max" % elo)
		assert_lte(air_peak(vmx, speed(elo)), amax + 0.01,
			"%s: andando contra a estrada a %.2f m/s o pico %.2f m <= jump_apex_max %.2f" % [elo, vmx, air_peak(vmx, speed(elo)), amax])
		assert_gte(air_peak(vmx, speed(elo)), g("barrier_height") + CLEAR_MARGIN, "%s: andando tambem passa a barreira" % elo)


## No jogo: ouro, estrada na velocidade maxima do elo, heroina andando contra ela a toda
## velocidade. Subida na rampa <= jump_vy_max, decolagem continua (razao 0,75..1,25), pico
## <= jump_apex_max e igual ao da fisica com o teto.
func test_d100_andando_contra_a_estrada_a_toda_velocidade_respeita_o_teto() -> void:
	var vmax: float = g_opt("jump_vy_max")
	var amax: float = g_opt("jump_apex_max")
	if is_nan(g("jump_gravity")):
		return
	if is_nan(vmax) or is_nan(amax):
		fail_test("dados sem jump_vy_max / jump_apex_max (D-100)")
		return
	var road: float = e_num("ouro", "road_speed_max")
	if is_nan(road):
		return
	var m: Node = await mode({"elo": "ouro", "road_speed": road})
	if m == null:
		return
	var p: Player = player(m)
	_ramp_pair(m, -3.0, -1.0)
	p.command_move(at(m, -16.0, 0.0))
	var hero: float = p.current_move_speed()
	var rec: Array[Dictionary] = await _rec(m, p, frames_of(6.0 / (hero + road) + air_s(road, hero) + 1.0), -1)
	var take: int = _first_air(rec)
	var land: int = _first_land(rec, take)
	assert_gt(take, 2, "decolou")
	assert_gt(land, take, "pousou")
	if take <= 2 or land <= take:
		return
	var vy: Vector2 = _takeoff_vy(rec, take)
	assert_lte(vy.x, vmax * 1.05, "subindo a rampa a velocidade vertical (%.2f m/s) respeita o teto %.2f m/s" % [vy.x, vmax])
	assert_lte(vy.y, vmax * 1.05, "1o quadro no ar sobe %.2f m/s <= teto %.2f m/s" % [vy.y, vmax])
	assert_between(vy.y / maxf(vy.x, 0.001), VY_RATIO_MIN, VY_RATIO_MAX,
		"decolagem continua com o teto: 1o quadro no ar %.2f m/s, ultimo na rampa %.2f m/s" % [vy.y, vy.x])
	var peak: float = 0.0
	for i: int in range(take, land):
		peak = maxf(peak, _y(rec, i))
	assert_lte(peak, amax + Y_TOL, "pico %.2f m <= jump_apex_max %.2f m" % [peak, amax])
	assert_almost_eq(peak, air_peak(road, hero), Y_TOL, "pico = ramp_height + v0^2/2g com o teto (%.2f m)" % air_peak(road, hero))


## Parada (estrada fixa 3 m/s) a decolagem nao muda com o teto: sobe inclinacao x estrada.
func test_d100_decolagem_parada_nao_e_cortada() -> void:
	var vmax: float = g_opt("jump_vy_max")
	if is_nan(vmax):
		fail_test("dado jump_vy_max ausente (D-100)")
		return
	var climb: float = g("ramp_height") / g("ramp_length") * FIXED_ROAD
	assert_lte(climb, vmax + 0.001, "a subida parada a %.1f m/s (%.2f m/s) nao passa do teto %.2f m/s" % [FIXED_ROAD, climb, vmax])
	assert_almost_eq(takeoff_vy(FIXED_ROAD), climb, 0.001, "decolagem parada = inclinacao x estrada")


# =============================================================================
# D-097 (4): corrida no lugar com a estrada correndo
# =============================================================================

## Proporcao: a velocidade do clipe run acompanha a da estrada na faixa dos dados (2,5 e 5 m/s:
## o dobro, +-10%); fora dela pode ser limitada, mas nunca passa RUN_PLAYBACK_MAX x.
const RUN_ROADS: Array[float] = [2.5, 5.0]
const RUN_RATIO_TOL: float = 0.1
const RUN_PLAYBACK_MAX: float = 3.0
const RUN_FAST_ROAD: float = 12.0
const RUN_SETTLE_FRAMES: int = 30
const RUN_WATCH_FRAMES: int = 90


func _model(m: Node) -> UnitModel:
	var um: UnitModel = player(m).get_model()
	if um == null or um.player == null:
		fail_test("heroina sem UnitModel/AnimationPlayer")
		return null
	return um


## Com a estrada correndo e sem comando, no chao: corre no lugar (clipe run) em todo quadro,
## nunca idle. Hoje: idle (ela desliza parada sobre a estrada).
func test_estrada_correndo_parada_corre_no_lugar() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var um: UnitModel = _model(m)
	if um == null:
		return
	await tick_frames(RUN_SETTLE_FRAMES)
	var counts: Dictionary = {}
	for i: int in RUN_WATCH_FRAMES:
		await get_tree().process_frame
		var c: String = str(um.current())
		counts[c] = int(counts.get(c, 0)) + 1
	assert_eq(int(counts.get(str(UnitModel.ANIM_RUN), 0)), RUN_WATCH_FRAMES,
		"parada com a estrada a %.1f m/s: clipe run em todo quadro (visto: %s)" % [FIXED_ROAD, counts])
	assert_eq(int(counts.get(str(UnitModel.ANIM_IDLE), 0)), 0, "idle nunca toca com a estrada correndo")


## A velocidade de reproducao do run acompanha a estrada (proporcional) e e limitada.
func test_corrida_no_lugar_acompanha_a_velocidade_da_estrada() -> void:
	var speeds: Array[float] = []
	var roads: Array[float] = [RUN_ROADS[0], RUN_ROADS[1], RUN_FAST_ROAD]
	for road: float in roads:
		var m: Node = await mode({"elo": "ouro", "road_speed": road}, false)
		if m == null:
			return
		var um: UnitModel = _model(m)
		if um == null:
			drop(m)
			return
		await tick_frames(RUN_SETTLE_FRAMES)
		await get_tree().process_frame
		var running: bool = str(um.current()) == str(UnitModel.ANIM_RUN)
		speeds.append(absf(um.player.get_playing_speed()) if running else 0.0)
		drop(m)
	assert_gt(speeds[0], 0.0, "estrada a %.1f m/s: tocando run (velocidade %.2f)" % [roads[0], speeds[0]])
	if speeds[0] <= 0.0:
		return
	var want: float = roads[1] / roads[0]
	assert_almost_eq(speeds[1] / speeds[0], want, want * RUN_RATIO_TOL,
		"run a %.2f x com a estrada a %.1f e %.2f x a %.1f m/s: proporcional (razao %.2f, esperada %.2f)" %
		[speeds[0], roads[0], speeds[1], roads[1], speeds[1] / speeds[0], want])
	assert_between(speeds[2], 0.01, RUN_PLAYBACK_MAX, "estrada a %.0f m/s: run limitado a %.1f x (medido %.2f)" % [roads[2], RUN_PLAYBACK_MAX, speeds[2]])


## Guarda: sem estrada correndo (estrada parada ou terreno desligado), parada fica em idle.
func test_sem_estrada_correndo_parada_fica_em_idle() -> void:
	for cfg: Dictionary in [{"elo": "ouro", "road_speed": 0.0}, {"elo": "ouro", "terrain": "off"}]:
		var m: Node = await mode(cfg, false)
		if m == null:
			return
		var um: UnitModel = _model(m)
		if um == null:
			drop(m)
			return
		await tick_frames(RUN_SETTLE_FRAMES)
		await get_tree().process_frame
		assert_eq(str(um.current()), str(UnitModel.ANIM_IDLE), "%s: parada sem estrada correndo = idle" % str(cfg))
		drop(m)


## Na rampa (a rampa passando por baixo dela parada) continua correndo, ate decolar.
func test_na_rampa_continua_correndo() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	var um: UnitModel = _model(m)
	if um == null:
		return
	_ramp_pair(m, -1.0, -1.0)
	var on_ramp: int = 0
	var other: Array[String] = []
	for i: int in frames_of((1.0 + g("ramp_length") + body()) / FIXED_ROAD + 0.3):
		await get_tree().process_frame
		if airborne(p):
			break
		if p.global_position.y <= 0.02:
			continue
		on_ramp += 1
		if str(um.current()) != str(UnitModel.ANIM_RUN):
			other.append(str(um.current()))
	assert_gt(on_ramp, 5, "subiu na rampa")
	assert_true(other.is_empty(), "na rampa corre (run) em todo quadro; visto: %s" % ", ".join(other.slice(0, 6)))
