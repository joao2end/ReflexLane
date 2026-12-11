extends "res://tests/_support/projeteis_vfx.gd"
## D-073 so muda o VISUAL dos projeteis: velocidade, ponto de saida e momento do acerto
## continuam os mesmos (D-002/D-029: os dados de elos.tres, kit_jogavel.tres, wave_mode.tres
## e reflexo.tres continuam valendo). Guarda: estes testes ja passam antes do D-073 e
## precisam continuar passando depois. O frame do acerto e comparado com a conta feita a
## partir dos dados (tolerancia de 1 frame pela ordem de processamento dos nos).
## Contrato: tests/CONTRATO_projeteis_vfx.md.

const FRAME_TOL: int = 1


func _step(speed: float) -> float:
	return speed / float(Engine.physics_ticks_per_second)


func _frames_to_cover(distance: float, speed: float) -> int:
	return maxi(int(ceil(distance / _step(speed) - 0.0001)), 1)


## Ataque basico: chega no alvo (corpo, 1 m acima do chao) na velocidade dos dados.
func test_ataque_basico_chega_no_mesmo_frame() -> void:
	var m: Node = kiting_hero_mode()
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Node3D = player_of(m)
	var e: Node3D = enemy_at(m, HERO_ENEMY_POS)
	if not need_method(p, "get_fx") or not need_prop(p, "kit"):
		return
	var fx: Object = p.call(&"get_fx") as Object
	var speed: float = float((p.get("kit") as Object).get("attack_projectile_speed"))
	var landed: Array[int] = []
	p.connect(&"attack_landed", func(_t: Node3D) -> void: landed.append(Engine.get_physics_frames()))
	p.call(&"command_attack", e)
	var f0: int = -1
	var at: Vector3 = Vector3.ZERO
	var root: Node3D = fx.get("projectiles_root") as Node3D
	for i: int in 120:
		if int(fx.call(&"active_shots")) > 0:
			f0 = Engine.get_physics_frames()
			for c: Node in root.get_children():
				if (c as Node3D).visible:
					at = (c as Node3D).global_position
			break
		await wait_physics_frames(1)
	assert_gt(f0, -1, "a heroina deveria ter disparado")
	var goal: Vector3 = e.global_position + Vector3(0.0, 1.0, 0.0)
	await wait_until(func() -> bool: return not landed.is_empty(), 3.0)
	assert_false(landed.is_empty(), "o ataque basico deveria ter chegado")
	if landed.is_empty() or f0 < 0:
		return
	# Conta a partir da posicao observada do tiro no 1o frame (o alvo e passivo e parado).
	var d: float = at.distance_to(goal)
	var want: int = _frames_to_cover(d, speed)
	assert_almost_eq(landed[0] - f0, want, FRAME_TOL,
		"frames do disparo ao acerto do ataque basico (%.2f m a %.1f m/s)" % [d, speed])


## Atirador do Kiting: acerto quando a distancia no chao <= raio do tiro + corpo da heroina.
func test_tiro_do_atirador_acerta_no_mesmo_frame() -> void:
	var m: Node = kiting_shooter_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var shooter: Node3D = null
	for e: Variant in m.call(&"get_enemies") as Array:
		if (e as Object).has_signal(&"fired"):
			shooter = e as Node3D
	if shooter == null:
		fail_test("contrato: falta o atirador")
		return
	var fired: Array = []
	shooter.connect(&"fired", func(from: Vector3, _aim: Vector3) -> void:
		fired.append([Engine.get_physics_frames(), from]))
	var hits: Array[int] = []
	p.connect(&"hit_taken", func(_a: float, _k: String) -> void: hits.append(Engine.get_physics_frames()))
	await wait_until(func() -> bool: return not hits.is_empty(), 10.0)
	assert_false(fired.is_empty() or hits.is_empty(), "o atirador deveria ter disparado e acertado")
	if fired.is_empty() or hits.is_empty():
		return
	var params: Object = load(DIFFICULTY).call(&"params", "bronze") as Object
	var speed: float = float(params.get("ranged_projectile_speed"))
	var reach: float = float(params.get("ranged_projectile_radius")) + Player.BODY_RADIUS
	var d: float = ground_dist(fired[0][1] as Vector3, p.global_position) - reach
	var want: int = _frames_to_cover(d, speed)
	assert_almost_eq(hits[0] - int(fired[0][0]), want, FRAME_TOL,
		"frames do disparo ao acerto do atirador (%.2f m a %.1f m/s)" % [d, speed])


## Torre: sai do muzzle e chega quando falta <= max(passo, 0,25 m) ate o alvo (+0,6 m).
func test_tiro_da_torre_chega_no_mesmo_frame() -> void:
	var m: Node = wave_towers_mode()
	if m == null or not need_method(m, "get_params"):
		return
	var speed: float = float((m.call(&"get_params") as Object).get("tower_projectile_speed"))
	var seen: Dictionary = {}
	var launch: Array = []
	for i: int in WAIT_FRAMES:
		for pr: Variant in m.call(&"get_projectiles") as Array:
			var n: Node3D = pr as Node3D
			if not seen.has(n.get_instance_id()):
				seen[n.get_instance_id()] = true
				if launch.is_empty():
					launch = [Engine.get_physics_frames(), n.get("target"), n.global_position]
		if not launch.is_empty():
			break
		await wait_physics_frames(1)
	assert_false(launch.is_empty(), "alguma torre deveria ter atirado")
	if launch.is_empty():
		return
	var target: Node3D = launch[1] as Node3D
	var arrived: Array[int] = []
	target.connect(&"damaged", func(_a: float, by_player: bool) -> void:
		if not by_player:
			arrived.append(Engine.get_physics_frames()))
	await wait_until(func() -> bool: return not arrived.is_empty(), 3.0)
	assert_false(arrived.is_empty(), "o tiro da torre deveria ter chegado")
	if arrived.is_empty():
		return
	# Posicao observada no 1o frame (ja pode ter andado um passo): conta a partir dali.
	var aim: Vector3 = target.global_position + Vector3(0.0, 0.6, 0.0)
	var d: float = (launch[2] as Vector3).distance_to(aim)
	var step: float = _step(speed)
	var want: int = maxi(int(ceil((d - maxf(step, 0.25)) / step - 0.0001)) + 1, 1)
	assert_almost_eq(arrived[0] - int(launch[0]), want, FRAME_TOL + 1,
		"frames do tiro da torre (%.2f m a %.1f m/s)" % [d, speed])


## Reflexo skillshot: acerto = aviso + tempo ate o fronte encostar (contato + corpo).
func test_reflexo_skillshot_acerta_no_mesmo_frame() -> void:
	var m: Node = reflexo_mode()
	if m == null or not need_method(m, "get_params"):
		return
	await wait_physics_frames(2)
	var p: Node3D = player_of(m)
	var params: Object = m.call(&"get_params") as Object
	var hits: Array[int] = []
	p.connect(&"hit_taken", func(_a: float, _k: String) -> void: hits.append(Engine.get_physics_frames()))
	var f0: int = Engine.get_physics_frames()
	m.call(&"fire_skill", "skillshot", REFLEXO_FROM, Vector3.ZERO)
	var skills: Array = m.call(&"get_active_skills") as Array
	var contact: float = float((skills[0] as Object).call(&"contact_radius"))
	var body: float = float(p.call(&"get_stat", "body_radius"))
	await wait_until(func() -> bool: return not hits.is_empty(), 5.0)
	assert_false(hits.is_empty(), "o skillshot deveria ter acertado")
	if hits.is_empty():
		return
	var warn: float = float(params.get("skillshot_warn"))
	var speed: float = float(params.get("skillshot_speed"))
	var travel: float = REFLEXO_FROM.length() - contact - body
	var want: int = int(ceil((warn + travel / speed) * float(Engine.physics_ticks_per_second) - 0.0001))
	assert_almost_eq(hits[0] - f0, want, FRAME_TOL,
		"frames do disparo ao acerto do skillshot (aviso %.2f s + %.2f m a %.1f m/s)" % [warn, travel, speed])
