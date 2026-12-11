extends "res://tests/_support/animacoes.gd"
## D-072 (3) reacao ao levar dano: curta, por cima do estado atual (nao troca andar/atacar
## e nao segura movimento nem ataque); (4) morte antes de sumir, sem atrasar a saida da
## unidade do jogo (listas de alvo, colisao/separacao).
## Contrato: tests/CONTRATO_animacoes.md.

const STEP: Vector3 = Vector3(0.05, 0.0, 0.0)
## Movimento com e sem reacao: a razao entre os deslocamentos fica acima disto.
const SPEED_RATIO_MIN: float = 0.95
const MEASURE_FRAMES: int = 10
## Folga alem da duracao do clipe death para o corpo sumir (liberado ou escondido).
const CORPSE_GRACE: float = 0.3


func _visible_reaction(um: UnitModel, rest: Vector3) -> bool:
	return tilt_deg(um) >= HIT_TILT_MIN_DEG or squash(um, rest) >= HIT_SQUASH_MIN or has_overlay(um)


func test_d072_reacao_ao_dano_por_cima_do_andar() -> void:
	for name: String in UNIT_MODELS:
		var r: Array = rig(name)
		var owner: Node3D = r[0]
		var um: UnitModel = r[1]
		var rest: Vector3 = r[2]
		if not model_api(um):
			return
		run_ticks(owner, um, 20, STEP)
		assert_eq(str(um.current()), "walk", name)
		um.play_hit()
		run_ticks(owner, um, 1, STEP)
		assert_gt(fnum(um, &"hit_reaction_weight"), 0.0, "%s: reacao comeca no frame do dano" % name)
		assert_true(_visible_reaction(um, rest),
			"%s: reacao visivel (inclina >= %.0f graus, achata >= %.0f%% ou material_overlay); inclina %.2f, achata %.3f"
			% [name, HIT_TILT_MIN_DEG, HIT_SQUASH_MIN * 100.0, tilt_deg(um), squash(um, rest)])
		var ticks: int = int(ceil(HIT_REACTION_MAX / DT))
		for i: int in ticks:
			assert_eq(str(um.current()), "walk", "%s: a reacao nao troca o andar" % name)
			run_ticks(owner, um, 1, STEP)
		assert_eq(fnum(um, &"hit_reaction_weight"), 0.0, "%s: reacao dura no maximo %.2f s" % [name, HIT_REACTION_MAX])
		assert_lt(tilt_deg(um), REST_TILT_MAX_DEG, "%s: volta ao prumo" % name)
		assert_false(has_overlay(um), "%s: overlay da reacao some" % name)
		assert_lte(squash(um, rest), BREATH_MAX, "%s: escala volta ao repouso" % name)


func test_d072_reacao_ao_dano_nao_interrompe_o_ataque() -> void:
	var r: Array = rig("imp")
	var um: UnitModel = r[1]
	if not model_api(um):
		return
	um.play_attack(0.5)
	run_ticks(r[0], um, 3)
	var strike: float = fnum(um, &"attack_strike_seconds")
	um.play_hit()
	run_ticks(r[0], um, 1)
	assert_eq(str(um.current()), "attack", "o dano nao troca o clipe do ataque")
	assert_eq(phase(um), PHASE_WINDUP, "a preparacao continua")
	assert_eq(fnum(um, &"attack_strike_seconds"), strike, "o golpe nao muda de hora")
	assert_gt(fnum(um, &"hit_reaction_weight"), 0.0, "mas a reacao aparece")


## Kiting: inimigo perseguindo leva dano e continua no mesmo passo.
func test_d072_inimigo_levando_dano_continua_perseguindo() -> void:
	var m: Node = kiting_hero(Vector3(9, 0, 0), false)
	if m == null:
		return
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	var um: UnitModel = model_of(e)
	if um == null or not model_api(um):
		return
	await tick_frames(5)
	var a: Vector3 = e.global_position
	await tick_frames(MEASURE_FRAMES)
	var before: float = ground_dist(a, e.global_position)
	e.call(&"take_damage", 1.0, true)
	await tick_frames(1)
	assert_gt(fnum(um, &"hit_reaction_weight"), 0.0, "reacao no inimigo")
	assert_eq(str(um.current()), "walk", "continua andando")
	var b: Vector3 = e.global_position
	await tick_frames(MEASURE_FRAMES)
	var after: float = ground_dist(b, e.global_position)
	assert_gt(before, 0.1, "o inimigo estava perseguindo")
	assert_gte(after, before * SPEED_RATIO_MIN, "jogo igual: o dano nao freia o inimigo (%.3f vs %.3f)" % [after, before])


## Reflexo (acerto nao reinicia nada com max_hits alto): heroina andando leva dano e segue.
func test_d072_heroina_levando_dano_continua_andando() -> void:
	var m: Node = spawn_mode(REFLEXO, {
		"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 999, "augments": "off",
	})
	if m == null or not need_method(m, "get_player"):
		return
	await tick_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	var um: UnitModel = model_of(p)
	if um == null or not model_api(um):
		return
	p.call(&"command_move", Vector3(-12, 0, 0))
	await tick_frames(5)
	var a: Vector3 = p.global_position
	await tick_frames(MEASURE_FRAMES)
	var before: float = ground_dist(a, p.global_position)
	p.call(&"take_hit", 1.0, "teste_d072")
	await tick_frames(1)
	assert_gt(fnum(um, &"hit_reaction_weight"), 0.0, "reacao na heroina")
	assert_eq(str(um.current()), "walk", "continua andando")
	var b: Vector3 = p.global_position
	await tick_frames(MEASURE_FRAMES)
	var after: float = ground_dist(b, p.global_position)
	assert_gt(before, 0.1, "ela estava andando")
	assert_gte(after, before * SPEED_RATIO_MIN, "jogo igual: o dano nao freia a heroina (%.3f vs %.3f)" % [after, before])


## Corpo morto: sai das listas no mesmo frame, barra/marca/anel somem na hora, death toca
## inteiro (sem voltar ao comeco nem a outro clipe), sem reacao/fase de ataque, e o corpo
## some (liberado ou escondido) ate a duracao do clipe death + CORPSE_GRACE.
func _check_corpse(unit: Node3D, still_listed: Callable) -> void:
	var um: UnitModel = model_of(unit)
	if um == null or not model_api(um):
		return
	var death_len: float = um.player.get_animation(&"death").length if um.player != null and um.player.has_animation(&"death") else 0.0
	assert_eq(um.player.get_animation(&"death").loop_mode, Animation.LOOP_NONE, "death nao repete")
	um.play_hit()
	unit.call(&"take_damage", 1.0e9, true)
	assert_false(bool(still_listed.call()), "morto sai da lista de alvos no mesmo frame")
	for child: String in ["HealthBar", "StunMark", "TeamRing"]:
		var n: Node3D = unit.get_node_or_null(child) as Node3D
		if n != null:
			assert_false(n.visible, "%s escondido no frame da morte" % child)
	await tick_frames(1)
	assert_eq(str(um.current()), "death")
	assert_eq(fnum(um, &"hit_reaction_weight"), 0.0, "sem reacao ao dano no corpo")
	assert_eq(phase(um), PHASE_NONE, "sem fase de ataque no corpo")
	var last_pos: float = -1.0
	var gone_at: float = -1.0
	var t: float = 0.0
	while t < death_len + CORPSE_GRACE + 0.5:
		if not is_instance_valid(unit) or not unit.is_visible_in_tree():
			gone_at = t
			break
		assert_eq(str(um.current()), "death", "o corpo so toca death (t=%.2f)" % t)
		var pos: float = um.player.current_animation_position
		assert_gte(pos + 0.001, last_pos, "death nao volta ao comeco (t=%.2f)" % t)
		last_pos = pos
		await tick_frames(1)
		t += DT
	assert_gte(gone_at, 0.0, "o corpo nao sumiu")
	assert_lte(gone_at, death_len + CORPSE_GRACE, "o corpo some logo depois do death (%.2f s)" % gone_at)


func test_d072_morte_do_inimigo_do_kiting() -> void:
	var m: Node = spawn_mode(KITING, {
		"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[6, 0, 0], [-6, 0, -6]], "enemies_passive": true,
	})
	if m == null:
		return
	await tick_frames(2)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	await _check_corpse(e, func() -> bool: return (m.call(&"get_enemies") as Array).has(e))


## Atirador do Kiting (D-030, mesmo modelo Imp, outra classe).
func test_d072_morte_do_atirador_do_kiting() -> void:
	var m: Node = spawn_mode(KITING, {
		"elo": "ouro", "player_pos": [0, 0, 0], "enemies_passive": true,
		"enemies": [{"pos": [8, 0, 0], "type": "ranged"}, [-6, 0, -6]],
	})
	if m == null:
		return
	await tick_frames(2)
	var e: Node3D = null
	for u: Variant in m.call(&"get_enemies") as Array:
		if str((u as Node).get("enemy_type")) == "ranged":
			e = u as Node3D
	if e == null:
		fail_test("sem atirador")
		return
	await _check_corpse(e, func() -> bool: return (m.call(&"get_enemies") as Array).has(e))
