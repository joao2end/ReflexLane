extends "res://tests/_support/contract_test.gd"
## Bug do usuario (D-086): "A camera no modo kiting em alguns momentos esta tremendo, creio que
## seja no movimento de kiting".
## Medida: quadro a quadro de FISICA o foco da camera e liso (ease exponencial, sem inversao de
## sentido fora das inversoes da heroina). O tremor vem da FASE: a heroina e a camera andam so
## em _physics_process (60 Hz) e o projeto nao tem interpolacao de fisica, enquanto o jogo
## desenha a >= 240 FPS sem vsync (docs/performance.md). Em cada 4 quadros desenhados, 1 move o
## mundo inteiro de uma vez e 3 repetem a mesma imagem: a tela inteira anda aos trancos. Antes
## da D-086 a camera era fixa e so a heroina dava o tranco; agora o mapa todo da.
## Reproducao headless: com --fixed-fps 60 e physics_ticks_per_second = 15 cada passo de fisica
## cobre 4 quadros desenhados (a mesma razao de 240 FPS / 60 Hz). Medimos o que e DESENHADO:
## get_global_transform_interpolated() da Camera3D ativa e da heroina.
## Contrato: tests/CONTRATO_mapa_kiting.md, secao "Camera lisa no kiting".

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
## Quadros desenhados por passo de fisica na reproducao (240 FPS / 60 Hz).
const RENDER_PER_TICK: int = 4
const RENDER_FPS: int = 60
## Quadros para a camera chegar a velocidade constante atras da heroina, e quadros medidos.
const WARM_FRAMES: int = 45
const SAMPLE_FRAMES: int = 24
## Cada passo desenhado fica entre estas fracoes do passo medio (sem quadro parado nem salto).
const STEP_MIN_FRAC: float = 0.4
const STEP_MAX_FRAC: float = 1.6
## Passo medio minimo (m por quadro) para a medida valer (heroina andando de verdade).
const MIN_MEAN_STEP: float = 0.01
## A heroina nao treme na tela: a distancia heroina-camera (no chao) varia no maximo isto por
## quadro desenhado (fracao do passo medio da camera).
const REL_MAX_FRAC: float = 0.5
## Kiting por fisica: aceleracao maxima do foco por frame de fisica (m/frame^2).
const MAX_FOCUS_ACCEL: float = 0.03
const KITE_FRAMES: int = 360
const KITE_SEGMENT: int = 20

var _saved_tps: int = 60


func before_each() -> void:
	super()
	_saved_tps = Engine.physics_ticks_per_second


func after_each() -> void:
	Engine.physics_ticks_per_second = _saved_tps
	super()


## Deixa os modos liberados terminarem de sair (o proximo script conta objetos, D-072).
func after_all() -> void:
	await wait_physics_frames(10)


func _mode(enemies: Array, passive: bool) -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0],
		"enemies": enemies, "enemies_passive": passive})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_player", "get_camera_controller"]:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(3)
	(m.call(&"get_player") as Node).call(&"grant_invulnerability", 999.0)
	return m


func _ground(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## O que vai para a tela neste quadro (com interpolacao de fisica, se houver).
func _drawn(n: Node3D) -> Vector3:
	return n.get_global_transform_interpolated().origin


func test_camera_e_heroina_andam_lisas_em_cada_quadro_desenhado() -> void:
	var m: Node = await _mode([[-30, 0, 30]], true)
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	assert_not_null(cam, "camera ativa")
	if cam == null:
		return
	Engine.physics_ticks_per_second = RENDER_FPS / RENDER_PER_TICK
	p.call(&"command_move", Vector3(8.0, 0.0, 8.0))
	for i: int in WARM_FRAMES:
		await get_tree().process_frame
	var cams: Array[Vector2] = []
	var heroes: Array[Vector2] = []
	for i: int in SAMPLE_FRAMES + 1:
		await get_tree().process_frame
		cams.append(_ground(_drawn(cam)))
		heroes.append(_ground(_drawn(p)))
	Engine.physics_ticks_per_second = _saved_tps
	var cam_steps: Array[float] = []
	var hero_steps: Array[float] = []
	var rel_steps: Array[float] = []
	for i: int in SAMPLE_FRAMES:
		cam_steps.append(cams[i + 1].distance_to(cams[i]))
		hero_steps.append(heroes[i + 1].distance_to(heroes[i]))
		var r0: Vector2 = heroes[i] - cams[i]
		var r1: Vector2 = heroes[i + 1] - cams[i + 1]
		rel_steps.append(r1.distance_to(r0))
	var cam_mean: float = _mean(cam_steps)
	var hero_mean: float = _mean(hero_steps)
	assert_gt(cam_mean, MIN_MEAN_STEP, "a camera segue a heroina andando (passo medio %.4f m/quadro)" % cam_mean)
	assert_gt(hero_mean, MIN_MEAN_STEP, "a heroina anda (passo medio %.4f m/quadro)" % hero_mean)
	if cam_mean <= MIN_MEAN_STEP or hero_mean <= MIN_MEAN_STEP:
		return
	var bad_cam: Array[String] = _outside(cam_steps, cam_mean)
	var bad_hero: Array[String] = _outside(hero_steps, hero_mean)
	assert_true(bad_cam.is_empty(),
		"camera aos trancos: com %d quadros desenhados por passo de fisica, o passo desenhado da camera sai de [%.1f, %.1f] x a media (%.4f m) nos quadros %s (passos: %s). A camera so anda no passo de fisica e nada interpola o que e desenhado entre eles." %
		[RENDER_PER_TICK, STEP_MIN_FRAC, STEP_MAX_FRAC, cam_mean, ", ".join(bad_cam), _fmt(cam_steps)])
	assert_true(bad_hero.is_empty(),
		"heroina aos trancos: passo desenhado fora de [%.1f, %.1f] x a media (%.4f m) nos quadros %s (passos: %s)" %
		[STEP_MIN_FRAC, STEP_MAX_FRAC, hero_mean, ", ".join(bad_hero), _fmt(hero_steps)])
	var rel_max: float = 0.0
	for s: float in rel_steps:
		rel_max = maxf(rel_max, s)
	assert_lte(rel_max, cam_mean * REL_MAX_FRAC,
		"a heroina nao treme na tela: a distancia heroina-camera desenhada muda no maximo %.4f m por quadro (mudou %.4f)" %
		[cam_mean * REL_MAX_FRAC, rel_max])


## Quadro a quadro de fisica, num kiting de verdade (atacar, recuar, atacar andando, voltar,
## com inimigos corpo a corpo perseguindo e a separacao empurrando), o foco nao inverte de
## sentido sem a heroina inverter e nao da tranco (aceleracao limitada). Hoje passa: e a guarda
## para a correcao da fase nao estragar o seguimento.
func test_kiting_quadro_a_quadro_de_fisica_sem_vai_e_volta() -> void:
	var m: Node = await _mode([[6, 0, 0], [7, 0, 2], [-6, 0, 1]], false)
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
		return
	var enemies: Array = m.get("_enemies") as Array if "_enemies" in m else []
	var last_c: Vector2 = _ground(cam.global_position)
	var last_p: Vector2 = _ground(p.global_position)
	var last_vc: Vector2 = Vector2.ZERO
	var last_vp_nonzero: Vector2 = Vector2.ZERO
	var cam_flips: int = 0
	var hero_reversals: int = 0
	var max_acc: float = 0.0
	var worst: String = ""
	for f: int in KITE_FRAMES:
		if f % KITE_SEGMENT == 0:
			var phase: int = (f / KITE_SEGMENT) % 4
			if phase == 0 and not enemies.is_empty() and is_instance_valid(enemies[0]):
				p.call(&"command_attack", enemies[0])
			elif phase == 1:
				p.call(&"command_move", p.global_position + Vector3(-4.0, 0.0, 1.0))
			elif phase == 2:
				p.call(&"command_attack_move", p.global_position + Vector3(3.0, 0.0, 0.0))
			else:
				p.call(&"command_move", p.global_position + Vector3(4.0, 0.0, -1.0))
		await get_tree().physics_frame
		var c: Vector2 = _ground(cam.global_position)
		var hp: Vector2 = _ground(p.global_position)
		var vc: Vector2 = c - last_c
		var vp: Vector2 = hp - last_p
		var acc: float = (vc - last_vc).length()
		if acc > max_acc:
			max_acc = acc
			worst = "frame %d" % f
		if vc.length() > 0.001 and last_vc.length() > 0.001 and vc.dot(last_vc) < 0.0:
			cam_flips += 1
		if vp.length() > 0.001:
			if last_vp_nonzero != Vector2.ZERO and vp.dot(last_vp_nonzero) < 0.0:
				hero_reversals += 1
			last_vp_nonzero = vp
		last_c = c
		last_p = hp
		last_vc = vc
	assert_lte(cam_flips, hero_reversals,
		"o foco so inverte de sentido quando a heroina inverte (foco inverteu %d vezes, heroina %d)" % [cam_flips, hero_reversals])
	assert_lte(max_acc, MAX_FOCUS_ACCEL,
		"sem tranco no foco: aceleracao maxima %.4f m/frame^2 (em %s), limite %.4f" % [max_acc, worst, MAX_FOCUS_ACCEL])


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
