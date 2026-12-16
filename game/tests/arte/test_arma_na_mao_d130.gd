extends "res://tests/_support/arma_d126.gd"
## D-130: a arma fica visivelmente NA MAO da heroina em todas as poses (parada, andando, correndo,
## atacando), nunca presa as costas; e no ataque basico com o cajado (e as armas de mao/arremesso)
## ela estica o braco e aponta a arma para o alvo: no quadro da soltura a ponta ("Boca") e o ponto
## mais a frente e o projetil nasce nela (D-126). Tempo de ataque igual (D-031/D-072).
## Contrato: tests/CONTRATO_arma_na_mao_d130.md (medidas exatas na secao 1).
## As armas da D-116 (Disco, Orbe, Lanca) ficam vermelhas ate a D-116 ("D-116 ainda nao entrou").

const Pose := preload("res://tests/_support/pose_arma_d130.gd")

## Armas de haste (pontudas para cima ou para a frente).
const POLE_IDS: PackedStringArray = ["jato_agua", "lanca_geada"]
const BOW_IDS: PackedStringArray = ["arco_longo", "besta_rapida"]
## Ataque de esticar o braco (D-130: cajado e armas de mao/arremesso).
const STRETCH_IDS: PackedStringArray = ["jato_agua", "disco_bumerangue", "orbe_ricochete", "lanca_geada"]

# --- limites (metros; direcoes sao cossenos) -------------------------------------------------
const GRIP_MARGIN: float = 0.03
const GRIP_MIN_FROM_MUZZLE: float = 0.10
const GRIP_TO_HAND_MAX: float = 0.12
const HAND_TO_SURFACE_MAX: float = 0.12
const BEHIND_MAX_STILL: float = 0.10
const BEHIND_MAX_MOVING: float = 0.15
const POLE_UP_OR_FWD_MIN: float = 0.6
const POLE_BACK_MAX: float = 0.35
const BOW_AXIS_UP_MIN: float = 0.6
const BOW_MUZZLE_BACK_MAX: float = 0.05
const STRETCH_HAND_MIN: float = 0.30
const STRETCH_MUZZLE_MIN: float = 0.45
const AIM_HAND_MIN: float = 0.10
const AIM_MUZZLE_MIN: float = 0.25
const MUZZLE_FARTHEST_TOL: float = 0.05
const MUZZLE_BEYOND_HAND: float = 0.05
const MUZZLE_HEIGHT_MIN: float = 0.7
const MUZZLE_HEIGHT_MAX: float = 2.0
const HOLD_FRAMES: int = 6
const RECOVER_FRAMES: int = 42
const RECOVERED_HAND_MAX: float = 0.25
const IDLE_SETTLE_FRAMES: int = 60
const IDLE_SAMPLES: int = 4
const IDLE_SAMPLE_GAP: int = 18
const MOVE_SETTLE_FRAMES: int = 20
const MOVE_SAMPLES: int = 15
const MOVE_SAMPLE_GAP: int = 4
const WALK_TO: Vector3 = Vector3(-14.0, 0.0, 0.0)
const MAX_RELEASE_FRAMES_D130: int = 3


# === dados ===================================================================================

func test_d130_dados_empunhadura_por_arma() -> void:
	var ids: PackedStringArray = _all_ids()
	ids.append("padrao")
	for id: String in ids:
		var e: Dictionary = entry(id)
		if e.is_empty():
			continue
		if not e.has(Pose.GRIP_KEY):
			fail_test("D-130: modelos_itens.tres, arma '%s' sem o campo '%s' (Vector3, ponto da empunhadura no espaco do .glb)" % [id, Pose.GRIP_KEY])
			continue
		var g: Variant = e[Pose.GRIP_KEY]
		assert_true(g is Vector3 and (g as Vector3).is_finite(), "%s: grip e Vector3 finito" % id)
		if not (g is Vector3):
			continue
		var ps: PackedScene = load(str(e.get("scene", ""))) as PackedScene
		if ps == null:
			fail_test("%s: cena do modelo nao carregou" % id)
			continue
		var inst: Node3D = ps.instantiate() as Node3D
		var box: AABB = Pose.local_aabb(inst).grow(GRIP_MARGIN)
		inst.free()
		assert_true(box.has_point(g as Vector3), "%s: grip %s dentro da caixa do modelo %s (+%.2f)" % [id, g, box, GRIP_MARGIN])
		if e.get("muzzle") is Vector3:
			assert_gte((g as Vector3).distance_to(e["muzzle"] as Vector3), GRIP_MIN_FROM_MUZZLE,
				"%s: a empunhadura nao e a boca (a mao segura a arma, a ponta fica livre)" % id)
	var a: Dictionary = entry("padrao")
	var b: Dictionary = entry("jato_agua")
	if a.has(Pose.GRIP_KEY) and b.has(Pose.GRIP_KEY):
		assert_eq(a[Pose.GRIP_KEY], b[Pose.GRIP_KEY], "padrao e jato_agua: mesma empunhadura")


static func _all_ids() -> PackedStringArray:
	return PackedStringArray(["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
		"disco_bumerangue", "orbe_ricochete", "lanca_geada"])


# === empunhadura em todas as poses ==========================================================

## Uma amostra da pose atual: devolve as falhas (texto) da arma `id`; vazio = ok.
func _pose_problems(p: Node3D, id: String, pose: String, behind_max: float) -> PackedStringArray:
	var out: PackedStringArray = []
	var sk: Skeleton3D = Pose.skeleton(p)
	var model: Node3D = Pose.held_model(p)
	if sk == null or model == null:
		out.append("%s/%s: sem esqueleto ou sem modelo visivel na mao" % [id, pose])
		return out
	var f: Vector3 = Pose.facing(p)
	var hand: Vector3 = Pose.bone_pos(sk, Pose.HAND_BONE)
	var d: Dictionary = Pose.describe(p)
	var tag: String = "%s/%s [%s]" % [id, pose, Pose.fmt(d)]
	# (1) empunhadura na mao.
	var e: Dictionary = entry(id)
	if e.get(Pose.GRIP_KEY) is Vector3:
		var g: Vector3 = Pose.grip_global(model, e[Pose.GRIP_KEY] as Vector3)
		if g.distance_to(hand) > GRIP_TO_HAND_MAX:
			out.append("%s: empunhadura a %.2f m do osso hand_r (max %.2f)" % [tag, g.distance_to(hand), GRIP_TO_HAND_MAX])
	var sd: float = float(d["hand_to_surface"])
	if sd > HAND_TO_SURFACE_MAX:
		out.append("%s: a mao fica a %.2f m da superficie da arma (max %.2f): a arma nao esta na mao" % [tag, sd, HAND_TO_SURFACE_MAX])
	# (2) o grosso da arma nao fica atras do corpo.
	var c: float = float(d["center_fwd"])
	if c < -behind_max:
		out.append("%s: centro da arma %.2f m atras do peito (max %.2f): parece presa as costas" % [tag, -c, behind_max])
	# (3) haste para cima ou para a frente; arco de pe com a boca para a frente.
	var boca: Vector3 = Pose.muzzle_global(model)
	if POLE_IDS.has(id) and e.get(Pose.GRIP_KEY) is Vector3:
		var g2: Vector3 = Pose.grip_global(model, e[Pose.GRIP_KEY] as Vector3)
		var u: Vector3 = (boca - g2).normalized()
		if maxf(u.y, u.dot(f)) < POLE_UP_OR_FWD_MIN or u.dot(f) < -POLE_BACK_MAX:
			out.append("%s: haste (empunhadura->boca) %s nao aponta para cima nem para a frente (up=%.2f frente=%.2f)" % [tag, u, u.y, u.dot(f)])
	if BOW_IDS.has(id):
		var ax: Vector3 = Pose.long_axis(model)
		if absf(ax.y) < BOW_AXIS_UP_MIN:
			out.append("%s: arco deitado (eixo longo %s, |y|=%.2f < %.2f)" % [tag, ax, absf(ax.y), BOW_AXIS_UP_MIN])
		if (boca - hand).dot(f) < -BOW_MUZZLE_BACK_MAX:
			out.append("%s: a boca do arco aponta para tras (%.2f m)" % [tag, (boca - hand).dot(f)])
	return out


func _report(problems: PackedStringArray, what: String) -> void:
	if problems.is_empty():
		assert_true(true, what)
		return
	# Um exemplo de cada tipo de problema (pose + regra), para a mensagem caber.
	var seen: Dictionary = {}
	var shown: PackedStringArray = []
	for t: String in problems:
		var key: String = t.get_slice(" ", 0) + t.get_slice("]: ", 1).left(28)
		if not seen.has(key):
			seen[key] = true
			shown.append(t)
	fail_test("D-130 %s: %d problema(s); um de cada tipo:\n  %s" % [what, problems.size(), "\n  ".join(shown)])


func _placement_check(id: String) -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	if not equip(p, id):
		return
	var problems: PackedStringArray = []
	if not (entry(id).get(Pose.GRIP_KEY) is Vector3):
		problems.append("%s/dados []: sem 'grip' (Vector3) em modelos_itens.tres" % id)
	# Parada.
	p.call(&"stop")
	await step(IDLE_SETTLE_FRAMES)
	for i: int in IDLE_SAMPLES:
		problems.append_array(_pose_problems(p, id, "parada", BEHIND_MAX_STILL))
		await step(IDLE_SAMPLE_GAP)
	# Andando: amostras ao longo de um ciclo inteiro do walk (~1 s).
	p.call(&"command_move", WALK_TO)
	await step(MOVE_SETTLE_FRAMES)
	for i: int in MOVE_SAMPLES:
		problems.append_array(_pose_problems(p, id, "andando", BEHIND_MAX_MOVING))
		await step(MOVE_SAMPLE_GAP)
	# Correndo (W ativo, D-069/D-072: clipe run).
	p.call(&"stop")
	p.global_position = Vector3.ZERO
	await step(10)
	if p.has_method(&"cast_w"):
		p.call(&"cast_w")
	p.call(&"command_move", WALK_TO)
	await step(MOVE_SETTLE_FRAMES)
	for i: int in MOVE_SAMPLES:
		problems.append_array(_pose_problems(p, id, "correndo", BEHIND_MAX_MOVING))
		await step(MOVE_SAMPLE_GAP)
	_report(problems, "%s na mao parada/andando/correndo" % id)


func test_d130_arma_na_mao_em_todas_as_poses_jato_agua() -> void:
	await _placement_check("jato_agua")


func test_d130_arma_na_mao_em_todas_as_poses_arco_longo() -> void:
	await _placement_check("arco_longo")


func test_d130_arma_na_mao_em_todas_as_poses_besta_rapida() -> void:
	await _placement_check("besta_rapida")


func test_d130_arma_na_mao_em_todas_as_poses_canhao_mare() -> void:
	await _placement_check("canhao_mare")


func test_d130_arma_na_mao_em_todas_as_poses_disco_bumerangue() -> void:
	await _placement_check("disco_bumerangue")


func test_d130_arma_na_mao_em_todas_as_poses_orbe_ricochete() -> void:
	await _placement_check("orbe_ricochete")


func test_d130_arma_na_mao_em_todas_as_poses_lanca_geada() -> void:
	await _placement_check("lanca_geada")


# === soltura do ataque: esticar o braco e apontar a arma ======================================

func _release_check(id: String) -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	if not equip(p, id):
		return
	p.call(&"stop")
	await step(IDLE_SETTLE_FRAMES)
	var shot: Dictionary = await first_shot(p, e)
	if shot.is_empty():
		return
	# Quadro da soltura: o tiro acabou de aparecer (D-126: ele nasce na Boca nesse quadro).
	var sk: Skeleton3D = Pose.skeleton(p)
	var model: Node3D = Pose.held_model(p)
	if sk == null or model == null:
		fail_test("%s: sem esqueleto ou sem arma visivel" % id)
		return
	var aim: Vector3 = e.global_position - p.global_position
	aim.y = 0.0
	aim = aim.normalized()
	var d: Dictionary = Pose.describe(p, aim)
	var tag: String = "%s soltura [%s]" % [id, Pose.fmt(d)]
	var stretch: bool = STRETCH_IDS.has(id)
	var hand_min: float = STRETCH_HAND_MIN if stretch else AIM_HAND_MIN
	var muzzle_min: float = STRETCH_MUZZLE_MIN if stretch else AIM_MUZZLE_MIN
	var hand_a: float = float(d["hand_aim"])
	var boca_a: float = float(d["boca_fwd"])
	assert_gte(hand_a, hand_min, "%s: a mao da arma (hand_r) fica >= %.2f m a frente do peito, na direcao do alvo" % [tag, hand_min])
	assert_gte(boca_a, muzzle_min, "%s: a boca fica >= %.2f m a frente do peito, na direcao do alvo" % [tag, muzzle_min])
	assert_gte(boca_a, float(d["far_weapon_aim"]) - MUZZLE_FARTHEST_TOL,
		"%s: a boca e o ponto da arma mais a frente na direcao do alvo (tol %.2f)" % [tag, MUZZLE_FARTHEST_TOL])
	assert_gte(boca_a, hand_a + MUZZLE_BEYOND_HAND, "%s: a boca passa da mao na direcao do alvo" % tag)
	var boca: Vector3 = Pose.muzzle_global(model)
	assert_between(boca.y - p.global_position.y, MUZZLE_HEIGHT_MIN, MUZZLE_HEIGHT_MAX,
		"%s: altura da boca acima dos pes" % tag)
	assert_lte((shot["at"] as Vector3).distance_to(boca), MUZZLE_TOL,
		"%s: o projetil nasce na boca da pose da soltura (D-126)" % tag)
	if not stretch:
		return
	# Fica esticado por >= HOLD_FRAMES quadros (le-se o gesto) ...
	p.call(&"stop")
	var held: int = 0
	for i: int in HOLD_FRAMES:
		await step(1)
		if Pose.describe(p, aim).get("hand_aim", -1.0) >= hand_min:
			held += 1
	assert_eq(held, HOLD_FRAMES, "%s: o braco continua esticado por %d quadros depois da soltura" % [id, HOLD_FRAMES])
	# ... e depois recolhe (pequena recuperacao), sem ficar travado esticado.
	var recovered: bool = false
	for i: int in RECOVER_FRAMES:
		await step(1)
		if float(Pose.describe(p, aim).get("hand_aim", 9.0)) <= RECOVERED_HAND_MAX:
			recovered = true
			break
	assert_true(recovered, "%s: o braco recolhe (mao <= %.2f m a frente do peito) em ate %d quadros apos a soltura" % [id, RECOVERED_HAND_MAX, HOLD_FRAMES + RECOVER_FRAMES])


func test_d130_soltura_estica_o_cajado_para_o_alvo_jato_agua() -> void:
	await _release_check("jato_agua")


func test_d130_soltura_aponta_a_arma_para_o_alvo_arco_longo() -> void:
	await _release_check("arco_longo")


func test_d130_soltura_aponta_a_arma_para_o_alvo_besta_rapida() -> void:
	await _release_check("besta_rapida")


func test_d130_soltura_aponta_a_arma_para_o_alvo_canhao_mare() -> void:
	await _release_check("canhao_mare")


func test_d130_soltura_estica_a_arma_para_o_alvo_disco_bumerangue() -> void:
	await _release_check("disco_bumerangue")


func test_d130_soltura_estica_a_arma_para_o_alvo_orbe_ricochete() -> void:
	await _release_check("orbe_ricochete")


func test_d130_soltura_estica_a_arma_para_o_alvo_lanca_geada() -> void:
	await _release_check("lanca_geada")


## Alvo atras da heroina parada: o gesto vira para o alvo, a boca continua o ponto
## mais a frente na direcao dele e o tiro sai no mesmo prazo (<= 3 quadros, D-031/D-126).
func test_d130_soltura_vira_para_o_alvo_atras_dela() -> void:
	# Ela anda para +Z (fica de costas para o inimigo, 4,5 m atras) e so entao recebe a ordem.
	var m: Node = await arsenal_mode({"enemies": [[0.0, 0, -1.5]]})
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	p.call(&"command_move", Vector3(0.0, 0.0, 3.0))
	await step(30)
	p.call(&"stop")
	await step(IDLE_SETTLE_FRAMES)
	var shot: Dictionary = await first_shot(p, e)
	if shot.is_empty():
		return
	assert_lte(int(shot["frames"]), MAX_RELEASE_FRAMES_D130, "o 1o tiro sai ate 3 quadros apos o comando (sem preparo novo)")
	var aim: Vector3 = e.global_position - p.global_position
	aim.y = 0.0
	var d: Dictionary = Pose.describe(p, aim.normalized())
	assert_gte(float(d.get("hand_aim", -1.0)), STRETCH_HAND_MIN, "a mao estica para o alvo [%s]" % Pose.fmt(d))
	assert_gte(float(d.get("boca_fwd", -1.0)), float(d.get("far_weapon_aim", 0.0)) - MUZZLE_FARTHEST_TOL,
		"a boca e o ponto mais a frente na direcao do alvo [%s]" % Pose.fmt(d))

