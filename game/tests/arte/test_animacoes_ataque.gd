extends "res://tests/_support/animacoes.gd"
## D-072 (2) ataque basico com preparacao (windup) e recuo (recoil), alinhado ao tempo de
## jogo, que NAO muda: o golpe do inimigo continua no fim de KitingEnemy.ATTACK_WINDUP e o
## tiro da heroina continua saindo no frame do ataque.
## Contrato: tests/CONTRATO_animacoes.md.

## Tolerancia de tempo: 1 frame de fisica (+ folga de arredondamento).
const TOL: float = DT + 0.001
## Tolerancia na posicao do clipe no frame do golpe (tempo de clipe, segundos).
const CLIP_POS_TOL: float = 0.15


## Rig: play_attack(S) -> windup ate S * fracao do marcador hit, recoil por >= RECOIL_MIN, depois nada.
func _check_phases(model_name: String) -> void:
	var r: Array = rig(model_name)
	var owner: Node3D = r[0]
	var um: UnitModel = r[1]
	if not model_api(um):
		return
	var total: float = KitingEnemy.ATTACK_WINDUP / KitingEnemy.ATTACK_HIT_FRACTION
	var expected: float = total * hit_fraction(model_name, um)
	um.play_attack(total)
	assert_almost_eq(fnum(um, &"attack_strike_seconds"), expected, TOL,
		"%s: golpe no marcador hit do clipe" % model_name)
	assert_eq(phase(um), PHASE_WINDUP, "%s: logo depois de play_attack" % model_name)
	var recoil_seen: float = 0.0
	var t: float = 0.0
	while t < total + 0.3:
		um.tick(DT)
		t += DT
		var ph: StringName = phase(um)
		if t < expected - TOL:
			assert_eq(ph, PHASE_WINDUP, "%s: preparacao em t=%.3f (golpe em %.3f)" % [model_name, t, expected])
		elif t > expected + TOL and t < expected + RECOIL_MIN:
			assert_eq(ph, PHASE_RECOIL, "%s: recuo em t=%.3f" % [model_name, t])
		if ph == PHASE_RECOIL:
			recoil_seen += DT
	assert_gte(recoil_seen + 0.001, RECOIL_MIN, "%s: recuo curto demais" % model_name)
	assert_lte(recoil_seen, total - expected + TOL, "%s: recuo passa do fim do ataque" % model_name)
	assert_eq(phase(um), PHASE_NONE, "%s: ataque acabou" % model_name)
	assert_eq(str(um.current()), "idle", "%s: volta ao parado" % model_name)
	assert_eq(owner.position, Vector3.ZERO)


func test_d072_fases_do_ataque_do_imp() -> void:
	await _check_phases("imp")


func test_d072_fases_do_ataque_do_puglin() -> void:
	await _check_phases("puglin")


## Andar cancela o ataque visual: sem fase pendurada.
func test_d072_andar_cancela_a_fase_do_ataque() -> void:
	var r: Array = rig("imp")
	var um: UnitModel = r[1]
	if not model_api(um):
		return
	um.play_attack(0.5)
	run_ticks(r[0], um, 3, Vector3(0.05, 0, 0))
	assert_eq(str(um.current()), "walk")
	assert_eq(phase(um), PHASE_NONE, "andando nao fica em windup/recoil")


## Kiting: o inimigo prepara durante todo o windup de jogo (15 frames) e golpeia no
## frame em que o windup termina. A heroina foge no inicio do windup (o golpe erra, sem
## reiniciar a fase, D-023), entao o frame do golpe e so o fim do windup.
func test_d072_inimigo_do_kiting_golpeia_no_fim_da_preparacao() -> void:
	var m: Node = kiting_hero(Vector3(1.4, 0, 0), false)
	if m == null:
		return
	var p: Node3D = m.call(&"get_player") as Node3D
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	var um: UnitModel = model_of(e)
	if um == null or not model_api(um):
		return
	var start: int = -1
	var finish: int = -1
	var phases: Array[StringName] = []
	var clip_pos_at_finish: float = -1.0
	for f: int in 120:
		await tick_frames(1)
		var winding: bool = bool(e.call(&"is_winding_up"))
		phases.append(phase(um))
		if start < 0 and winding:
			start = f
			p.call(&"command_move", Vector3(-12, 0, 0))
		elif start >= 0 and not winding:
			finish = f
			if um.player != null and str(um.player.current_animation) == "attack":
				clip_pos_at_finish = um.player.current_animation_position
			break
	assert_gte(start, 0, "o inimigo nao comecou a preparar")
	assert_gt(finish, start, "o windup nao terminou")
	if start < 0 or finish <= start:
		return
	var windup_frames: int = int(round(KitingEnemy.ATTACK_WINDUP / DT))
	assert_almost_eq(finish - start, windup_frames, 1, "jogo igual: windup de %d frames" % windup_frames)
	for f: int in range(start + 1, finish - 1):
		assert_eq(phases[f], PHASE_WINDUP, "frame %d do windup (inicio %d, fim %d)" % [f, start, finish])
	assert_true(phases[finish] == PHASE_RECOIL or phases[finish - 1] == PHASE_RECOIL,
		"golpe (recoil) no fim do windup, viu %s" % [phases.slice(start, finish + 1)])
	var mark: float = um.player.get_animation(&"attack").length * KitingEnemy.ATTACK_HIT_FRACTION if um.player != null else 0.0
	assert_almost_eq(clip_pos_at_finish, mark, CLIP_POS_TOL, "o clipe esta no marcador hit quando o golpe acontece")
	assert_false(int(p.call(&"get_hits_taken")) > 0, "a heroina fugiu: o golpe erra")


## Heroina: o tiro sai no frame do ataque (jogo igual), entao a soltura do clipe e nesse
## frame (attack_strike_seconds <= 1 frame) e depois vem o recuo, >= HERO_RECOIL_MIN.
func test_d072_heroina_solta_o_tiro_no_frame_do_ataque_e_recua() -> void:
	var m: Node = kiting_hero(Vector3(4, 0, 0))
	if m == null:
		return
	await tick_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	var um: UnitModel = model_of(p)
	if um == null or not model_api(um):
		return
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	e.set("max_hp", 1.0e9)
	e.set("hp", 1.0e9)
	p.call(&"command_attack", e)
	var last_cd: float = float(p.call(&"attack_cooldown_remaining"))
	var shot: int = -1
	var recoil_frames: int = 0
	var windup_after_shot: int = 0
	for f: int in 90:
		await tick_frames(1)
		var cd: float = float(p.call(&"attack_cooldown_remaining"))
		if shot < 0 and cd > last_cd + 0.001:
			shot = f
			assert_lte(fnum(um, &"attack_strike_seconds"), TOL, "a soltura e no frame do tiro")
		last_cd = cd
		if shot >= 0 and f <= shot + int(HERO_RECOIL_MIN / DT) + 2:
			var ph: StringName = phase(um)
			if ph == PHASE_RECOIL:
				recoil_frames += 1
			elif ph == PHASE_WINDUP and f > shot:
				windup_after_shot += 1
	assert_gte(shot, 0, "a heroina nao atacou")
	assert_eq(windup_after_shot, 0, "preparacao depois do tiro (o tiro ja saiu)")
	assert_gte(recoil_frames, int(HERO_RECOIL_MIN / DT) - 1, "recuo depois do tiro")
