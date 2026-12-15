extends "res://tests/_support/arma_d126.gd"
## D-126: o ataque basico da heroina sai da ponta da arma (ponto "boca" por arma, em dados,
## seguindo o osso da mao), nao do centro do corpo; alvo, velocidade e tempo de ataque iguais.
## Contrato: tests/CONTRATO_projetil_arma_d126.md, secao 1.
## As armas Disco, Orbe e Lanca so podem ser equipadas depois da D-116: os testes de
## comportamento delas ficam vermelhos ate la (os de dados valem ja).

const ALL_IDS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const MUZZLE_BOX_MARGIN: float = 0.15
const MAX_RELEASE_FRAMES: int = 3
const FRAME_TOL: int = 1


# === dados ===============================================================================

func test_dados_boca_por_arma() -> void:
	var ids: PackedStringArray = ALL_IDS.duplicate()
	ids.append("padrao")
	for id: String in ids:
		var e: Dictionary = entry(id)
		if e.is_empty():
			continue
		if not e.has("muzzle"):
			fail_test("D-126: modelos_itens.tres, arma '%s' sem o campo muzzle (Vector3 no espaco local do modelo)" % id)
			continue
		var mz: Variant = e["muzzle"]
		assert_true(mz is Vector3, "%s: muzzle e Vector3" % id)
		if not (mz is Vector3):
			continue
		var v: Vector3 = mz as Vector3
		assert_true(v.is_finite(), "%s: muzzle finito" % id)
		# O ponto fica dentro da caixa do modelo (com folga): e a ponta da arma, nao um ponto qualquer.
		var ps: PackedScene = load(str(e.get("scene", ""))) as PackedScene
		if ps == null:
			fail_test("%s: cena do modelo nao carregou" % id)
			continue
		var inst: Node3D = ps.instantiate() as Node3D
		var box: AABB = local_aabb(inst).grow(MUZZLE_BOX_MARGIN)
		inst.free()
		assert_true(box.has_point(v), "%s: muzzle %s dentro da caixa do modelo %s (+%.2f)" % [id, v, box, MUZZLE_BOX_MARGIN])
	var a: Dictionary = entry("padrao")
	var b: Dictionary = entry("jato_agua")
	if a.has("muzzle") and b.has("muzzle"):
		assert_eq(a["muzzle"], b["muzzle"], "padrao e jato_agua usam o mesmo modelo, entao a mesma boca")


# === a boca no modelo da mao ==================================================================

func test_cada_modelo_do_pool_tem_o_no_boca_preso_a_mao() -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var slot: Node3D = p.find_child(SLOT_NODE, true, false) as Node3D
	if slot == null:
		fail_test("contrato D-120: sem %s" % SLOT_NODE)
		return
	var att: Node = slot.get_parent()
	assert_true(att is BoneAttachment3D and (att as BoneAttachment3D).bone_name == HAND_BONE,
		"o ArmaNaMao fica num BoneAttachment3D do osso %s (a boca segue a mao e a animacao)" % HAND_BONE)
	assert_gte(slot.get_child_count(), 3, "pool de modelos ja montado")
	for c: Node in slot.get_children():
		var n: Node3D = c as Node3D
		var mz: Node3D = n.get_node_or_null(MUZZLE_NODE) as Node3D
		if mz == null:
			fail_test("D-126: o modelo '%s' do pool nao tem o no filho '%s' (Node3D)" % [n.name, MUZZLE_NODE])
			continue
		var id: String = str(n.get_meta("arma", ""))
		var want: Variant = entry(id).get("muzzle", null)
		if want is Vector3:
			assert_lt(mz.position.distance_to(want as Vector3), 0.001, "%s: Boca.position = muzzle dos dados" % id)


func test_trocar_de_arma_nao_cria_nos_com_a_boca() -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var before: int = p.find_children("*", "", true, false).size()
	for id: String in NOW_IDS:
		if not equip(p, id):
			return
		await step(1)
	assert_eq(p.find_children("*", "", true, false).size(), before, "trocar de arma nao cria nem apaga nos (a boca ja esta no pool)")


# === o projetil nasce na boca ====================================================================

func _spawn_check(id: String) -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	if not equip(p, id):
		return
	await step(2)
	var model: Node3D = held_model(p)
	if model == null:
		return
	var shot: Dictionary = await first_shot(p, e)
	if shot.is_empty():
		return
	var mz: Node3D = muzzle_of(model)
	if mz == null:
		fail_test("D-126: sem o no '%s' no modelo da arma '%s'" % [MUZZLE_NODE, id])
		return
	var d: float = (shot["at"] as Vector3).distance_to(mz.global_position)
	assert_lte(d, MUZZLE_TOL, "%s: o projetil nasce a %.3f m da boca da arma (maximo %.2f m)" % [id, d, MUZZLE_TOL])
	# Nao e mais o centro do corpo (1 m acima dos pes, 0,35 m a frente): a boca fica na arma.
	var body: Vector3 = p.global_position + Vector3(0.0, 1.0, 0.0)
	assert_gt(mz.global_position.distance_to(body), 0.0, "%s: a boca nao e o centro do corpo" % id)
	# A boca esta perto da mao (a arma e segurada nela).
	var skel: Skeleton3D = p.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel != null and skel.find_bone(HAND_BONE) >= 0:
		var hand: Vector3 = skel.global_transform * skel.get_bone_global_pose(skel.find_bone(HAND_BONE)).origin
		assert_lte(mz.global_position.distance_to(hand), 2.4, "%s: a boca fica a no maximo 2,4 m da mao" % id)


func test_projetil_sai_da_boca_jato_agua() -> void:
	await _spawn_check("jato_agua")


func test_projetil_sai_da_boca_arco_longo() -> void:
	await _spawn_check("arco_longo")


func test_projetil_sai_da_boca_besta_rapida() -> void:
	await _spawn_check("besta_rapida")


func test_projetil_sai_da_boca_canhao_mare() -> void:
	await _spawn_check("canhao_mare")


func test_projetil_sai_da_boca_disco_bumerangue() -> void:
	await _spawn_check("disco_bumerangue")


func test_projetil_sai_da_boca_orbe_ricochete() -> void:
	await _spawn_check("orbe_ricochete")


func test_projetil_sai_da_boca_lanca_geada() -> void:
	await _spawn_check("lanca_geada")


func test_a_boca_acompanha_a_mao_ao_andar() -> void:
	# A heroina anda (a mao balanca na animacao): em dois instantes a boca muda de lugar no
	# mundo e o tiro continua saindo dela.
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	var model: Node3D = held_model(p)
	if model == null or muzzle_of(model) == null:
		fail_test("D-126: sem a boca no modelo da arma padrao")
		return
	var a: Vector3 = muzzle_of(model).global_position
	p.call(&"command_move", Vector3(-3.0, 0.0, 3.0))
	await step(30)
	var b: Vector3 = muzzle_of(model).global_position
	assert_gt(a.distance_to(b), 1.0, "a boca anda junto com a heroina")
	p.call(&"stop")
	var shot: Dictionary = await first_shot(p, e)
	if shot.is_empty():
		return
	assert_lte((shot["at"] as Vector3).distance_to(muzzle_of(model).global_position), MUZZLE_TOL, "depois de andar o tiro ainda sai da boca")


# === alvo e tempo iguais =========================================================================

func _timing_check(id: String) -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	if not equip(p, id):
		return
	await step(2)
	var fx: Object = fx_of(p)
	if fx == null:
		return
	var launches: Array[int] = []
	var was: Dictionary = {}
	var f0: int = Engine.get_physics_frames()
	p.call(&"command_attack", e)
	var interval: float = float(p.call(&"get_attack_interval"))
	var want_gap: int = int(round(interval * float(Engine.physics_ticks_per_second)))
	for i: int in int((interval * 2.6 + 1.0) * float(Engine.physics_ticks_per_second)):
		await get_tree().physics_frame
		for s: Node3D in (shots_root(fx).get_children() as Array):
			var vis: bool = s.visible
			if vis and not bool(was.get(s, false)):
				launches.append(Engine.get_physics_frames())
			was[s] = vis
		if launches.size() >= 3:
			break
	assert_gte(launches.size(), 2, "%s: pelo menos 2 ataques seguidos" % id)
	if launches.is_empty():
		return
	assert_lte(launches[0] - f0, MAX_RELEASE_FRAMES, "%s: o 1o tiro sai logo apos o comando (sem tempo novo de preparo)" % id)
	if launches.size() >= 2:
		assert_almost_eq(launches[1] - launches[0], want_gap, FRAME_TOL,
			"%s: intervalo entre ataques = get_attack_interval() (%.3f s)" % [id, interval])


func test_tempo_de_ataque_igual_jato_agua() -> void:
	await _timing_check("jato_agua")


func test_tempo_de_ataque_igual_arco_longo() -> void:
	await _timing_check("arco_longo")


func test_tempo_de_ataque_igual_besta_rapida() -> void:
	await _timing_check("besta_rapida")


func test_tempo_de_ataque_igual_canhao_mare() -> void:
	await _timing_check("canhao_mare")


func test_tempo_de_ataque_igual_disco_bumerangue() -> void:
	await _timing_check("disco_bumerangue")


func test_tempo_de_ataque_igual_orbe_ricochete() -> void:
	await _timing_check("orbe_ricochete")


func test_tempo_de_ataque_igual_lanca_geada() -> void:
	await _timing_check("lanca_geada")


## Alvo e velocidade nao mudam: o tiro, saindo da boca, vai ao corpo do alvo (1 m acima do chao)
## na velocidade dos dados e acerta no quadro da conta (tolerancia de 1 quadro).
func _flight_check(id: String) -> void:
	var m: Node = await weapon_mode()
	if m == null:
		return
	var p: Node3D = player_of(m)
	var e: Node3D = target_of(m)
	if not equip(p, id):
		return
	await step(2)
	var landed: Array[int] = []
	p.connect(&"attack_landed", func(_t: Node3D) -> void: landed.append(Engine.get_physics_frames()))
	var shot: Dictionary = await first_shot(p, e)
	if shot.is_empty():
		return
	var speed: float = float(p.call(&"get_attack_projectile_speed"))
	var goal: Vector3 = e.global_position + Vector3(0.0, 1.0, 0.0)
	var d: float = (shot["at"] as Vector3).distance_to(goal)
	var want: int = maxi(int(ceil(d / (speed / float(Engine.physics_ticks_per_second)) - 0.0001)), 1)
	await wait_until(func() -> bool: return not landed.is_empty(), 4.0)
	assert_false(landed.is_empty(), "%s: o ataque chegou ao alvo" % id)
	if landed.is_empty():
		return
	assert_almost_eq(landed[0] - int(shot["frame"]), want, FRAME_TOL,
		"%s: quadros do disparo ao acerto (%.2f m a %.1f m/s)" % [id, d, speed])


func test_voo_ate_o_alvo_na_velocidade_dos_dados_jato_agua() -> void:
	await _flight_check("jato_agua")


func test_voo_ate_o_alvo_na_velocidade_dos_dados_arco_longo() -> void:
	await _flight_check("arco_longo")


func test_voo_ate_o_alvo_na_velocidade_dos_dados_besta_rapida() -> void:
	await _flight_check("besta_rapida")


func test_voo_ate_o_alvo_na_velocidade_dos_dados_canhao_mare() -> void:
	await _flight_check("canhao_mare")
