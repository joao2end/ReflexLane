extends "res://tests/_support/terreno_reflexo.gd"
## D-091 (refina a D-085): estrada do Reflexo em perspectiva, rolagem lisa e salto em arco.
## Feedback do usuario: "ao subir na rampa eu deveria conseguir pular da rampa; hoje ta
## teleportando e o jogo meio que trava; a movimentacao do terreno nao ta natural, ta travada;
## nao acompanha a perspectiva do jogador" e "o personagem esta se movendo sem que eu mova ele".
##
## Medido antes destes testes (main de19a5f, headless, --fixed-fps 60):
## - camera com a estrada: ORTOGONAL (size 28, pitch -40): o ponto de nascimento
##   (s = -spawn_distance) projeta ACIMA da tela (fora de vista) e tudo tem o mesmo tamanho
##   perto e longe;
## - rolagem: o uniform road_offset e os elementos andam so no passo de fisica; com 4 quadros
##   desenhados por passo, 1 anda 0,2 m e 3 repetem (0, 0, 0,2, 0, ...): aos trancos;
## - rampa: entrar pelo lado (ou pela borda alta de tras) poe a heroina na altura da rampa no
##   mesmo quadro (salto de 0,75 m numa rampa de 1,5 m): o "teleporte"; na decolagem ela fica
##   1 quadro parada no ar (dy = 0 entre 0,025 e 0,064 m/quadro);
## - travada no salto: nenhum objeto/recurso/no novo na decolagem (headless) e, renderizado
##   (perf_salto_reflexo, RTX 3060), primeiro salto 5,5 ms x mediana 4,7 ms: nao e compilacao;
## - parada sem comando (sem perigos, elementos longe): 0 mm de deriva. Com perigos: o empurrao
##   do Orbe (D-064, Player.push, ~1,4 m em 7 quadros), a barreira empurrando, a volta do
##   buraco e a rampa levantando/lancando (salto sem comando) movem a heroina sem o jogador.
## Contrato: tests/CONTRATO_terreno_reflexo.md, secao "D-091".

## Reproducao de 240 FPS / 60 Hz (como tests/kiting/test_camera_kiting_suave.gd): com
## --fixed-fps 60 e physics_ticks_per_second = 15, cada passo de fisica cobre 4 quadros desenhados.
const RENDER_PER_TICK: int = 4
const RENDER_FPS: int = 60
const WARM_DRAWN: int = 12
const SAMPLE_DRAWN: int = 24
const STEP_MIN_FRAC: float = 0.4
const STEP_MAX_FRAC: float = 1.6
## Velocidade fixa da estrada nos testes (m/s; a curva da D-088 fica de fora).
const FIXED_ROAD: float = 3.0
## Camera: faixa aceita do campo de visao vertical (graus) do dado road_camera_fov.
const FOV_MIN: float = 30.0
const FOV_MAX: float = 75.0
## Altura minima da camera sobre o chao (m) e quanto o olhar desce (forward.y <= -isto).
const CAM_MIN_HEIGHT: float = 3.0
const CAM_MIN_DOWN: float = 0.1
## O horizonte (nascimento) aparece no terco de cima da tela; a heroina na metade de baixo.
const HORIZON_MAX_Y_FRAC: float = 0.4
const HERO_MIN_Y_FRAC: float = 0.5
## Margem dentro da tela (fracao) para "visivel".
const SCREEN_MARGIN: float = 0.02
## Perspectiva: a mesma largura (2 m) no chao em s = 0 aparece pelo menos isto x maior que
## no nascimento.
const GROW_MIN: float = 2.0
## Fator e folga do passo horizontal maximo por quadro de fisica (sem teleporte).
const XZ_STEP_FACTOR: float = 1.1
const XZ_STEP_SLACK: float = 0.01
## Fator sobre a maior velocidade vertical "natural" (arco e subida da rampa).
const DY_FACTOR: float = 1.5
## Na decolagem ela continua subindo: dy do primeiro quadro no ar >= isto x o dy do ultimo
## quadro na rampa (sem quadro parado no ar).
const TAKEOFF_KEEP: float = 0.5
## No ar, com o comando ativo, ela anda pelo menos isto x (velocidade x air_control) por quadro.
const AIR_STEP_MIN_FRAC: float = 0.5
## Travada: quadros vigiados em volta da decolagem e limites do tempo de quadro (headless).
const HITCH_PRE: int = 30
const HITCH_POST: int = 12
const HITCH_ABS_MS: float = 8.0
const HITCH_P90_FACTOR: float = 3.0
## Deriva: parada sem comando, a posicao no chao nao muda mais que isto (m).
const DRIFT_MAX: float = 0.001
const IDLE_SECONDS: float = 6.0

var _saved_tps: int = 60


func before_each() -> void:
	super()
	_saved_tps = Engine.physics_ticks_per_second


func after_each() -> void:
	Engine.physics_ticks_per_second = _saved_tps
	super()


func after_all() -> void:
	await wait_physics_frames(10)


func _s(m: Node, p: Node3D) -> float:
	return along_of(m, flat(p.global_position))


func _c(m: Node, p: Node3D) -> float:
	return cross_of(m, flat(p.global_position))


func _cam(m: Node) -> Camera3D:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem Camera3D ativa no Reflexo com a estrada")
	return cam


func _vp(m: Node) -> Vector2:
	return m.get_viewport().get_visible_rect().size


func _on_screen(m: Node, cam: Camera3D, w: Vector3) -> bool:
	if cam.is_position_behind(w):
		return false
	var p: Vector2 = cam.unproject_position(w)
	var vp: Vector2 = _vp(m)
	var mx: float = vp.x * SCREEN_MARGIN
	var my: float = vp.y * SCREEN_MARGIN
	return p.x >= mx and p.x <= vp.x - mx and p.y >= my and p.y <= vp.y - my


## Meia largura andavel atravessada (estrada da D-088 se existir; senao a mais estreita).
func _half_road(m: Node) -> float:
	if m.has_method(&"get_lane_count") and m.has_method(&"get_lane_width"):
		return float(m.call(&"get_lane_count")) * float(m.call(&"get_lane_width")) * 0.5
	return 5.25


# =============================================================================
# (1) Camera em perspectiva atras e acima da heroina
# =============================================================================

func test_dado_road_camera_fov() -> void:
	var fov: float = g("road_camera_fov")
	if is_nan(fov):
		return
	assert_between(fov, FOV_MIN, FOV_MAX, "road_camera_fov (graus) entre %.0f e %.0f" % [FOV_MIN, FOV_MAX])


func test_camera_da_estrada_e_perspectiva_atras_e_acima_da_heroina() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	await tick_frames(30)
	var cam: Camera3D = _cam(m)
	if cam == null:
		return
	assert_eq(cam.projection, Camera3D.PROJECTION_PERSPECTIVE,
		"D-091: com a estrada ligada a camera do Reflexo e em perspectiva (hoje %d, 0 = perspectiva, 1 = ortogonal)" % cam.projection)
	var fov: float = g("road_camera_fov")
	if not is_nan(fov):
		assert_almost_eq(cam.fov, fov, 0.5, "fov da camera = road_camera_fov dos dados")
	var p: Player = player(m)
	var cp: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var d: Vector2 = dir2(m)
	assert_gt(along_of(m, flat(cp)), _s(m, p), "a camera fica ATRAS da heroina (lado de perto da estrada, s maior)")
	assert_gte(cp.y, CAM_MIN_HEIGHT, "a camera fica ACIMA (>= %.1f m)" % CAM_MIN_HEIGHT)
	assert_lte(fwd.y, -CAM_MIN_DOWN, "a camera olha para baixo, para o piso")
	assert_gt(Vector2(fwd.x, fwd.z).normalized().dot(-d), 0.7,
		"a camera olha para a frente da estrada (para o horizonte, contra o sentido da estrada)")


func test_horizonte_visivel_no_alto_e_heroina_embaixo() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	await tick_frames(30)
	var cam: Camera3D = _cam(m)
	if cam == null:
		return
	var vp: Vector2 = _vp(m)
	var spawn: Vector3 = at(m, -g("spawn_distance"), 0.0)
	var sp: Vector2 = cam.unproject_position(spawn)
	assert_true(_on_screen(m, cam, spawn),
		"o nascimento dos elementos (s = -spawn_distance) aparece na tela (hoje em %s numa tela de %s)" % [sp, vp])
	assert_lte(sp.y, vp.y * HORIZON_MAX_Y_FRAC, "o nascimento fica perto do alto da tela (y <= %.0f%%)" % (HORIZON_MAX_Y_FRAC * 100.0))
	var p: Player = player(m)
	var hp: Vector2 = cam.unproject_position(p.global_position)
	assert_true(_on_screen(m, cam, p.global_position), "a heroina aparece na tela")
	assert_gte(hp.y, vp.y * HERO_MIN_Y_FRAC, "a heroina fica na metade de baixo da tela (atras dela, olhando a estrada)")
	assert_gt(hp.y, sp.y, "a heroina fica abaixo do horizonte na tela")


func test_elementos_crescem_ao_se_aproximar() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	await tick_frames(30)
	var cam: Camera3D = _cam(m)
	if cam == null:
		return
	var sizes: Array[float] = []
	var labels: PackedStringArray = []
	for s: float in [-g("spawn_distance"), -18.0, -9.0, 0.0]:
		var a: Vector2 = cam.unproject_position(at(m, s, -1.0))
		var b: Vector2 = cam.unproject_position(at(m, s, 1.0))
		sizes.append(a.distance_to(b))
		labels.append("s=%.0f: %.2f px" % [s, a.distance_to(b)])
	for i: int in sizes.size() - 1:
		assert_gt(sizes[i + 1], sizes[i] * 1.05, "2 m no chao aparecem maiores mais perto (%s)" % ", ".join(labels))
	assert_gte(sizes[sizes.size() - 1], sizes[0] * GROW_MIN,
		"perspectiva: na linha da heroina >= %.1f x o tamanho no horizonte (%s)" % [GROW_MIN, ", ".join(labels)])


func test_heroina_sempre_na_tela_em_qualquer_ponto_da_estrada() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": 0.0})
	if m == null:
		return
	var p: Player = player(m)
	var half: float = _half_road(m) - body() - 0.3
	for spot: Vector2 in [Vector2(14.0, half), Vector2(14.0, -half), Vector2(-14.0, 0.0), Vector2(0.0, half)]:
		p.command_move(at(m, spot.x, spot.y))
		await wait_until(func() -> bool: return flat(p.global_position).distance_to(flat(at(m, spot.x, spot.y))) < 0.05, 8.0)
		await tick_frames(90)
		var cam: Camera3D = _cam(m)
		if cam == null:
			return
		assert_true(_on_screen(m, cam, p.global_position),
			"heroina em s=%.0f c=%.1f aparece na tela (atras/acima dela)" % [spot.x, spot.y])
		assert_true(_on_screen(m, cam, p.global_position + Vector3.UP * g("jump_apex")),
			"o pico do salto em s=%.0f c=%.1f aparece na tela" % [spot.x, spot.y])


# =============================================================================
# (2) Rolagem lisa em todo quadro desenhado
# =============================================================================

## Deslocamento desenhado da estrada: o uniform road_offset do material da Estrada mais o
## quanto a propria malha anda (desenhada) no sentido da estrada.
func _road_drawn(m: Node, road: MeshInstance3D, mat: ShaderMaterial) -> float:
	return float(mat.get_shader_parameter(&"road_offset")) + flat(road.get_global_transform_interpolated().origin).dot(dir2(m))


func test_estrada_e_elementos_andam_lisos_em_cada_quadro_desenhado() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var id: int = add(m, "barreira", at(m, -12.0, 3.0))
	var d: Dictionary = patch(m, id)
	var node: Node3D = d.get("node", null) as Node3D
	var road: MeshInstance3D = m.find_child(ROAD_NODE, true, false) as MeshInstance3D
	assert_not_null(node, "no do elemento")
	assert_not_null(road, "no %s" % ROAD_NODE)
	if node == null or road == null:
		return
	var mat: ShaderMaterial = road.material_override as ShaderMaterial
	if mat == null:
		fail_test("Estrada sem ShaderMaterial")
		return
	var tile: float = g("road_tile_length")
	Engine.physics_ticks_per_second = RENDER_FPS / RENDER_PER_TICK
	for i: int in WARM_DRAWN:
		await get_tree().process_frame
	var el: Array[float] = []
	var rd: Array[float] = []
	for i: int in SAMPLE_DRAWN + 1:
		await get_tree().process_frame
		el.append(flat(node.get_global_transform_interpolated().origin).dot(dir2(m)))
		rd.append(_road_drawn(m, road, mat))
	Engine.physics_ticks_per_second = _saved_tps
	var el_steps: Array[float] = []
	var rd_steps: Array[float] = []
	for i: int in SAMPLE_DRAWN:
		el_steps.append(el[i + 1] - el[i])
		rd_steps.append(fposmod(rd[i + 1] - rd[i] + tile * 0.5, tile) - tile * 0.5)
	var expect: float = FIXED_ROAD / float(RENDER_FPS)
	var el_mean: float = _mean(el_steps)
	var rd_mean: float = _mean(rd_steps)
	assert_almost_eq(el_mean, expect, expect * 0.25, "o elemento anda road_speed / FPS por quadro desenhado em media")
	assert_almost_eq(rd_mean, expect, expect * 0.25, "o piso anda road_speed / FPS por quadro desenhado em media")
	var bad_el: Array[String] = _outside(el_steps, expect)
	var bad_rd: Array[String] = _outside(rd_steps, expect)
	assert_true(bad_el.is_empty(),
		"elemento aos trancos: com %d quadros desenhados por passo de fisica, o passo desenhado sai de [%.1f, %.1f] x %.4f m nos quadros %s (passos: %s)" %
		[RENDER_PER_TICK, STEP_MIN_FRAC, STEP_MAX_FRAC, expect, ", ".join(bad_el), _fmt(el_steps)])
	assert_true(bad_rd.is_empty(),
		"piso aos trancos: road_offset desenhado sai de [%.1f, %.1f] x %.4f m nos quadros %s (passos: %s)" %
		[STEP_MIN_FRAC, STEP_MAX_FRAC, expect, ", ".join(bad_rd), _fmt(rd_steps)])


# =============================================================================
# (3) Rampa -> salto continuo
# =============================================================================

## Maior velocidade vertical "natural" (m/s): o arco (D-097: gravidade fixa, chega ao chao a
## sqrt(v0^2 + 2 g ramp_height)) e a subida da rampa (inclinacao x (heroina + estrada)).
## Mudou com a D-097: antes o arco era 4 (jump_apex + ramp_height) / jump_seconds.
func _vy_max(p: Player, road: float) -> float:
	var climb: float = g("ramp_height") / g("ramp_length") * (p.current_move_speed() + road)
	var arc: float = sqrt(climb * climb + 2.0 * g("jump_gravity") * g("ramp_height"))
	return maxf(arc, climb)


## Segue a heroina quadro a quadro de fisica: devolve a lista de amostras
## {pos, air, ground, speed}.
func _record(m: Node, p: Player, frames: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"pos": p.global_position, "air": airborne(p), "speed": p.current_move_speed()})
	for i: int in frames:
		await tick_frames(1)
		var pos: Vector3 = p.global_position
		out.append({"pos": pos, "air": airborne(p), "ground": ground(m, pos.x, pos.z), "speed": p.current_move_speed()})
	return out


## Quadros com teleporte (passo no chao maior que a velocidade dela) ou degrau de altura.
func _jumps_in(rec: Array[Dictionary], dy_max: float) -> Array[String]:
	var bad: Array[String] = []
	for i: int in range(1, rec.size()):
		var a: Vector3 = rec[i - 1]["pos"]
		var b: Vector3 = rec[i]["pos"]
		var lim_xz: float = maxf(float(rec[i - 1]["speed"]), float(rec[i]["speed"])) * dt() * XZ_STEP_FACTOR + XZ_STEP_SLACK
		var dxz: float = flat(a).distance_to(flat(b))
		var dy: float = absf(b.y - a.y)
		if dxz > lim_xz:
			bad.append("q%d: andou %.3f m no chao (max %.3f)" % [i, dxz, lim_xz])
		if dy > dy_max:
			bad.append("q%d: altura mudou %.3f m (max %.3f) de %.2f para %.2f" % [i, dy, dy_max, a.y, b.y])
	return bad


func test_subindo_a_rampa_salta_em_arco_continuo() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	var length: float = g("ramp_length")
	add(m, "rampa", at(m, -4.0 - length * 0.5, 0.0))
	p.command_move(at(m, -17.0, 0.0))
	var dy_max: float = _vy_max(p, FIXED_ROAD) * DY_FACTOR * dt()
	var air_step: float = p.current_move_speed() * g("air_control") * dt() * AIR_STEP_MIN_FRAC
	var rec: Array[Dictionary] = await _record(m, p, frames_of(4.0 / (p.current_move_speed() + FIXED_ROAD) + air_s(FIXED_ROAD, p.current_move_speed()) + 0.5))
	var take: int = -1
	var land: int = -1
	var climbed: int = 0
	var on_ramp_bad: int = 0
	var air_slow: Array[String] = []
	for i: int in range(1, rec.size()):
		var air: bool = rec[i]["air"]
		var pos: Vector3 = rec[i]["pos"]
		if air and take < 0:
			take = i
		if not air and take >= 0 and land < 0:
			land = i
		if not air and take < 0 and float(rec[i].get("ground", 0.0)) > 0.0:
			climbed += 1
			if absf(pos.y - float(rec[i]["ground"])) > Y_TOL:
				on_ramp_bad += 1
		if air and rec[i - 1]["air"] and land < 0:
			var step: float = flat(pos).distance_to(flat(rec[i - 1]["pos"]))
			if step < air_step:
				air_slow.append("q%d %.3f" % [i, step])
	assert_gt(climbed, 5, "subiu pela superficie da rampa (quadros na rampa: %d)" % climbed)
	assert_eq(on_ramp_bad, 0, "na rampa, a altura acompanha a superficie")
	assert_gt(take, 0, "saltou ao sair do topo")
	assert_gt(land, take, "pousou")
	if take <= 1 or land < 0:
		return
	var bad: Array[String] = _jumps_in(rec, dy_max)
	assert_true(bad.is_empty(), "sem teleporte nem degrau de altura subindo, saltando e pousando: %s" % "; ".join(bad))
	var dy_before: float = (rec[take - 1]["pos"] as Vector3).y - (rec[take - 2]["pos"] as Vector3).y
	var dy_take: float = (rec[take]["pos"] as Vector3).y - (rec[take - 1]["pos"] as Vector3).y
	assert_gte(dy_take, dy_before * TAKEOFF_KEEP,
		"na decolagem continua subindo (dy %.3f no 1o quadro no ar, %.3f no ultimo na rampa): sem quadro parado no ar" % [dy_take, dy_before])
	assert_true(air_slow.is_empty(), "no ar com o comando ativo ela continua andando (controle reduzido): %s" % ", ".join(air_slow))
	assert_almost_eq((rec[land]["pos"] as Vector3).y, 0.0, 0.01, "pousa no chao")


func test_parada_a_rampa_a_levanta_e_decola_sem_travar() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	var length: float = g("ramp_length")
	add(m, "rampa", at(m, -1.0 - length * 0.5, 0.0))
	var dy_max: float = _vy_max(p, FIXED_ROAD) * DY_FACTOR * dt()
	var rec: Array[Dictionary] = await _record(m, p, frames_of((length + 1.0 + body()) / FIXED_ROAD + air_s(FIXED_ROAD) + 0.5))
	var take: int = -1
	for i: int in range(1, rec.size()):
		if rec[i]["air"]:
			take = i
			break
	assert_gt(take, 2, "a rampa passou por baixo e ela decolou")
	if take <= 2:
		return
	var bad: Array[String] = _jumps_in(rec, dy_max)
	assert_true(bad.is_empty(), "sem teleporte nem degrau de altura: %s" % "; ".join(bad))
	var dy_before: float = (rec[take - 1]["pos"] as Vector3).y - (rec[take - 2]["pos"] as Vector3).y
	var dy_take: float = (rec[take]["pos"] as Vector3).y - (rec[take - 1]["pos"] as Vector3).y
	assert_gt(dy_before, 0.0, "subia com a rampa antes de decolar")
	assert_gte(dy_take, dy_before * TAKEOFF_KEEP,
		"na decolagem continua subindo (dy %.3f no 1o quadro no ar, %.3f no ultimo na rampa): sem quadro parado" % [dy_take, dy_before])


## Entrar na rampa por fora da borda baixa (lado, ou a borda alta de tras) nao pode jogar a
## heroina para a altura da rampa num quadro (o "teleporte" medido). Como resolver (lado
## solido, subir suave, escorregar) e do implementador: o teste so mede continuidade.
func test_entrar_na_rampa_pelo_lado_ou_por_tras_sem_teleporte() -> void:
	var cases: Array = [
		["lado", Vector2(0.0, 2.5), Vector2(0.0, -1.5), Vector2(0.0, 4.5)],
		["tras", Vector2(-4.0, 0.0), Vector2(-9.0, 0.0), Vector2(2.0, 0.0)],
	]
	for cs: Array in cases:
		Log.clear_buffer()
		var m: Node = await mode({"elo": "ouro", "road_speed": 0.0}, false)
		if m == null:
			return
		var p: Player = player(m)
		var rc: Vector2 = cs[1]
		var st: Vector2 = cs[2]
		var to: Vector2 = cs[3]
		p.command_move(at(m, st.x, st.y))
		await wait_until(func() -> bool: return flat(p.global_position).distance_to(flat(at(m, st.x, st.y))) < 0.05, 6.0)
		add(m, "rampa", at(m, rc.x, rc.y))
		p.command_move(at(m, to.x, to.y))
		var dy_max: float = _vy_max(p, 0.0) * DY_FACTOR * dt()
		var rec: Array[Dictionary] = await _record(m, p, frames_of(3.0))
		var bad: Array[String] = _jumps_in(rec, dy_max)
		assert_true(bad.is_empty(), "%s: entrar na rampa sem teleporte de altura nem de posicao: %s" % [cs[0], "; ".join(bad)])
		drop(m)


# =============================================================================
# (4) Sem travada na decolagem
# =============================================================================

func test_decolagem_nao_cria_nada_nem_trava() -> void:
	var m: Node = await mode({"elo": "ouro", "road_speed": FIXED_ROAD})
	if m == null:
		return
	var p: Player = player(m)
	var length: float = g("ramp_length")
	var t_jump: float = (1.0 + body() + length) / FIXED_ROAD
	add(m, "rampa", at(m, -1.0 - length * 0.5, 0.0))
	var obj: Array[int] = []
	var res: Array[int] = []
	var nodes: Array[int] = []
	var ms: Array[float] = []
	var take: int = -1
	var total: int = frames_of(t_jump) + HITCH_POST + 20
	## Malhas ja desenhadas antes da decolagem, e as que aparecem pela primeira vez no ar.
	var seen: Dictionary = {}
	var fresh: Array[MeshInstance3D] = []
	for i: int in total:
		var t0: int = Time.get_ticks_usec()
		await tick_frames(1)
		ms.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		obj.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
		res.append(int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))
		nodes.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		if take < 0 and airborne(p):
			take = i
		for n: Node in m.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if not mi.is_visible_in_tree() or seen.has(mi.get_instance_id()):
				continue
			seen[mi.get_instance_id()] = true
			if take >= 0:
				fresh.append(mi)
	assert_gt(take, HITCH_PRE / 2, "decolou depois do aquecimento")
	if take <= HITCH_PRE / 2 or take + HITCH_POST >= total:
		return
	var a: int = maxi(take - HITCH_PRE / 2, 0)
	var b: int = take + HITCH_POST
	assert_eq(obj[b] - obj[a], 0, "nenhum Object novo na decolagem (%d -> %d)" % [obj[a], obj[b]])
	assert_eq(res[b] - res[a], 0, "nenhum Resource novo na decolagem (%d -> %d)" % [res[a], res[b]])
	assert_eq(nodes[b] - nodes[a], 0, "nenhum Node novo na decolagem (%d -> %d)" % [nodes[a], nodes[b]])
	var before: Array[float] = ms.slice(0, take)
	before.sort()
	var p90: float = before[int(before.size() * 0.9)]
	var peak: float = 0.0
	for i: int in range(take, b + 1):
		peak = maxf(peak, ms[i])
	assert_lte(peak, maxf(HITCH_ABS_MS, p90 * HITCH_P90_FACTOR),
		"sem pico de tempo de quadro na decolagem (pico %.2f ms, p90 antes %.2f ms)" % [peak, p90])
	## O que aparece pela primeira vez no salto ja estava pre-aquecido (CONTRATO_preaquecimento.md).
	var warm: Array = m.call(&"get_prewarm_list") as Array if m.has_method(&"get_prewarm_list") else []
	var missing: Array[String] = []
	for mi: MeshInstance3D in fresh:
		if not is_instance_valid(mi):
			continue
		for mat: Material in materials_of(mi):
			if not warm.has(mat) and not p.get_prewarmed_materials().has(mat) and not missing.has(str(mi.name)):
				missing.append(str(mi.name))
	assert_true(missing.is_empty(), "o que aparece no salto tem os materiais pre-aquecidos (faltam em: %s)" % ", ".join(missing))


# =============================================================================
# Parada sem comando: nao anda sozinha
# =============================================================================

## Pedido do usuario: "o personagem esta se movendo sem que eu mova ele". Sem comando, com a
## estrada correndo e elementos passando longe dela (sem empurrao, sem piso sob ela), a posicao
## no chao nao muda. O desenho de a estrada empurrar ou nao a heroina ainda esta em aberto com
## o usuario: este teste so trava "sem nada encostando, ela nao anda".
func test_sem_comando_nao_anda_com_a_estrada_correndo() -> void:
	var m: Node = await mode({"elo": "platina"})
	if m == null:
		return
	var p: Player = player(m)
	assert_gt(road_speed(m), 0.0, "a estrada corre")
	## Elementos de todos os tipos a 3,5 m ou mais dela de lado, vindo do horizonte.
	var s0: float = -6.0
	for t: String in TYPES:
		var w: float = dims(t).x
		var c: float = 1.0 + body() + 0.5 + w * 0.5
		add(m, t, at(m, s0, c if TYPES.find(t) % 2 == 0 else -c), minf(w, 3.0))
		s0 -= dims(t).y + 1.0
	var start: Vector3 = p.global_position
	var worst: float = 0.0
	var worst_f: int = -1
	for f: int in frames_of(IDLE_SECONDS):
		await tick_frames(1)
		var d: float = flat(p.global_position).distance_to(flat(start))
		if d > worst:
			worst = d
			worst_f = f
	assert_lte(worst, DRIFT_MAX, "sem comando a heroina nao sai do lugar (andou %.4f m, quadro %d)" % [worst, worst_f])
	assert_almost_eq(p.global_position.y, start.y, DRIFT_MAX, "nem sobe/desce")
	assert_eq(hits(m), 0, "nada encostou nela")


## Depois de chegar ao ponto clicado, ela para e fica parada (sem destino velho, sem inercia
## sobrando), com a estrada correndo.
func test_depois_de_chegar_fica_parada() -> void:
	var m: Node = await mode({"elo": "platina"})
	if m == null:
		return
	var p: Player = player(m)
	p.command_move(at(m, 2.0, 1.5))
	await wait_until(func() -> bool: return flat(p.global_position).distance_to(flat(at(m, 2.0, 1.5))) < 0.02, 3.0)
	await tick_frames(5)
	var start: Vector3 = p.global_position
	var worst: float = 0.0
	for f: int in frames_of(IDLE_SECONDS * 0.5):
		await tick_frames(1)
		worst = maxf(worst, flat(p.global_position).distance_to(flat(start)))
	assert_lte(worst, DRIFT_MAX, "parada depois de chegar, nao anda sozinha (andou %.4f m)" % worst)


# =============================================================================

func _mean(a: Array[float]) -> float:
	var s: float = 0.0
	for v: float in a:
		s += v
	return s / maxf(float(a.size()), 1.0)


func _outside(steps: Array[float], mean: float) -> Array[String]:
	var out: Array[String] = []
	for i: int in steps.size():
		if steps[i] < mean * STEP_MIN_FRAC or steps[i] > mean * STEP_MAX_FRAC:
			out.append(str(i))
	return out


func _fmt(a: Array[float]) -> String:
	var parts: PackedStringArray = []
	for v: float in a:
		parts.append("%.3f" % v)
	return " ".join(parts)
