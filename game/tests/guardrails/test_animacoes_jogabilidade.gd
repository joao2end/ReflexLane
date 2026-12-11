extends "res://tests/_support/animacoes.gd"
## D-072 (8) guarda: as animacoes novas sao so visuais. Tempo do ataque da heroina, frame do
## golpe do inimigo e velocidade de movimento continuam os mesmos (ja verdes antes do D-072;
## tem que continuar verdes depois). Os testes antigos de kiting, kit, farm, wave, reflexo e
## tests/guardrails/test_projeteis_tempo.gd continuam valendo sem mudanca.
## Contrato: tests/CONTRATO_animacoes.md.


## Intervalo entre tiros da heroina = attack_cooldown (+-1 frame), 3 tiros seguidos.
func test_d072_cadencia_do_ataque_da_heroina_igual() -> void:
	var m: Node = kiting_hero(Vector3(4, 0, 0))
	if m == null:
		return
	await tick_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	e.set("max_hp", 1.0e9)
	e.set("hp", 1.0e9)
	var cooldown: float = float(p.get("attack_cooldown"))
	p.call(&"command_attack", e)
	var shots: Array[int] = []
	var last_cd: float = float(p.call(&"attack_cooldown_remaining"))
	for f: int in int(cooldown * 4.0 / DT) + 30:
		await tick_frames(1)
		var cd: float = float(p.call(&"attack_cooldown_remaining"))
		if cd > last_cd + 0.001:
			shots.append(f)
		last_cd = cd
		if shots.size() >= 3:
			break
	assert_gte(shots.size(), 3, "a heroina atacou 3 vezes")
	if shots.size() >= 3:
		var want: int = int(round(cooldown / DT))
		assert_almost_eq(shots[1] - shots[0], want, 1, "intervalo entre tiros")
		assert_almost_eq(shots[2] - shots[1], want, 1, "intervalo entre tiros")


## Golpe do inimigo do Kiting: ATTACK_WINDUP depois do inicio da preparacao (+-1 frame).
func test_d072_golpe_do_inimigo_no_mesmo_frame() -> void:
	var m: Node = kiting_hero(Vector3(1.4, 0, 0), false)
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	var hit_frame: Array[int] = [-1]
	var frame: Array[int] = [0]
	p.connect(&"hit_taken", func(_a: float, _k: String) -> void:
		if hit_frame[0] < 0:
			hit_frame[0] = frame[0])
	var start: int = -1
	for f: int in 90:
		frame[0] = f
		await tick_frames(1)
		if start < 0 and bool(e.call(&"is_winding_up")):
			start = f
		if hit_frame[0] >= 0:
			break
	assert_gte(start, 0, "o inimigo preparou o golpe")
	assert_gte(hit_frame[0], 0, "o golpe acertou a heroina parada")
	if start >= 0 and hit_frame[0] >= 0:
		assert_almost_eq(hit_frame[0] - start, int(round(KitingEnemy.ATTACK_WINDUP / DT)), 1, "frame do golpe")


## Heroina andando (com poeira) anda current_move_speed() m/s, com e sem o W.
func test_d072_velocidade_da_heroina_igual() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	for with_w: bool in [false, true]:
		p.call(&"reset_kit")
		p.call(&"command_move", Vector3(-15, 0, 0) if not with_w else Vector3(15, 0, 0))
		if with_w:
			p.call(&"cast_w")
		await tick_frames(5)
		var speed: float = float(p.call(&"current_move_speed"))
		var a: Vector3 = p.global_position
		await tick_frames(20)
		var walked: float = ground_dist(a, p.global_position)
		assert_almost_eq(walked, speed * 20.0 * DT, speed * 20.0 * DT * 0.02, "W=%s: distancia em 20 frames" % with_w)
