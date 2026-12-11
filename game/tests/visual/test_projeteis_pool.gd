extends "res://tests/_support/projeteis_vfx.gd"
## D-073 + D-002: os visuais dos projeteis (nucleo, rastro, particulas) vivem no pool do
## projetil. Reusar um projetil do pool reusa o MESMO visual, e o rastro recomeca no novo
## ponto de saida: nada do voo anterior sobra na tela. Disparos repetidos nao criam nos.
## Contrato: tests/CONTRATO_projeteis_vfx.md.


func before_each() -> void:
	super()
	Log.clear_buffer()


## Ids dos visuais visiveis de `team` agora.
func _ids(m: Node, team: String) -> Dictionary:
	var out: Dictionary = {}
	for v: Node3D in vfx_in(m, team):
		out[v.get_instance_id()] = true
	return out


## Dispara o tipo, espera o 1o acerto, dispara de novo (por `refire`) e confere o 1o frame
## visivel do visual reusado: todo ponto do rastro perto do nucleo (nada do voo anterior).
func _check_reset(kind: String, refire: Callable) -> void:
	var ctx: Dictionary = {}
	var m: Node = await start_kind(kind, ctx)
	if m == null:
		return
	var team: String = str(ctx["team"])
	hook_hits(kind, m, ctx)
	var first: Dictionary = {}
	var last_at: Vector3 = Vector3.INF
	for i: int in WAIT_FRAMES:
		for v: Node3D in vfx_in(m, team):
			first[v.get_instance_id()] = true
			if v.has_method(&"get_core") and v.call(&"get_core") != null:
				last_at = (v.call(&"get_core") as Node3D).global_position
		if int(ctx["hits"]) >= 1:
			break
		await wait_physics_frames(1)
	if first.is_empty():
		fail_test("contrato D-073 (%s): nenhum visual visivel no grupo \"%s\" no 1o voo" % [kind, GROUP_VFX])
		return
	assert_gte(int(ctx["hits"]), 1, "%s: o 1o projetil deveria ter acertado" % kind)
	await wait_physics_frames(1)
	refire.call(m)
	var reused: Node3D = null
	var before: Dictionary = _ids(m, team)
	for i: int in WAIT_FRAMES:
		await wait_physics_frames(1)
		for v: Node3D in vfx_in(m, team):
			var id: int = v.get_instance_id()
			if first.has(id) and not before.has(id):
				reused = v
		if reused != null:
			break
		before = _ids(m, team)
	if reused == null:
		fail_test("%s: o novo disparo deveria reusar um visual do 1o voo (pool)" % kind)
		return
	if not need_vfx_api(reused, kind):
		return
	var core: Node3D = reused.call(&"get_core") as Node3D
	var pts: PackedVector3Array = reused.call(&"get_trail_points") as PackedVector3Array
	assert_lte(pts.size(), TRAIL_MAX_POINTS, "%s: rastro limitado" % kind)
	for p: Vector3 in pts:
		assert_lte(p.distance_to(core.global_position), RESET_NEAR,
			"%s: no 1o frame do reuso o rastro comeca no novo ponto de saida (ponto %s, nucleo %s)"
			% [kind, str(p), str(core.global_position)])
		if last_at != Vector3.INF and last_at.distance_to(core.global_position) > 2.0 * RESET_NEAR:
			assert_gt(p.distance_to(last_at), RESET_NEAR,
				"%s: nada do rastro do voo anterior (terminou em %s) sobra no reuso" % [kind, str(last_at)])
	var trail: Node = reused.call(&"get_trail") as Node
	if trail is GPUParticles3D:
		assert_true((trail as GPUParticles3D).emitting, "%s: particulas do rastro voltam a emitir no reuso" % kind)


## Heroina: 1o tiro no inimigo a +x; o 2o (mesmo no do pool) no inimigo a -x.
func test_rastro_do_ataque_basico_recomeca_no_reuso() -> void:
	await _check_reset("hero_attack", func(m: Node) -> void:
		var p: Node3D = player_of(m)
		p.call(&"command_attack", enemy_at(m, HERO_ENEMY2_POS)))


## Atirador: o acerto reinicia a fase; o proximo tiro reusa o projetil do pool.
func test_rastro_do_tiro_do_atirador_recomeca_no_reuso() -> void:
	await _check_reset("kiting_shot", func(_m: Node) -> void: pass)


## Torre: a torre continua atirando; o proximo tiro reusa o projetil do pool.
func test_rastro_do_tiro_da_torre_recomeca_no_reuso() -> void:
	await _check_reset("tower_enemy", func(_m: Node) -> void: pass)


## Reflexo: 1o skillshot de +x, o 2o (mesmo no do pool) de +z.
func test_rastro_do_reflexo_recomeca_no_reuso() -> void:
	await _check_reset("reflexo_skillshot", func(m: Node) -> void:
		m.call(&"fire_skill", "skillshot", REFLEXO_FROM2, Vector3.ZERO))


## Disparos repetidos nao fazem a contagem de nos crescer depois da 1a rodada (pool).
## (Guarda: ja vale hoje; continua valendo com os visuais novos.)
func test_disparos_repetidos_nao_criam_nos() -> void:
	var m: Node = reflexo_mode()
	if m == null:
		return
	await wait_physics_frames(2)
	var counts: Array[int] = []
	for round_i: int in 3:
		for type: String in ["skillshot", "leque", "orbe", "bolha"]:
			m.call(&"fire_skill", type, Vector3(8, 0, 0), Vector3(-8, 0, 2))
		for i: int in WAIT_FRAMES:
			if (m.call(&"get_active_skills") as Array).is_empty():
				break
			await wait_physics_frames(1)
		await wait_physics_frames(int(ceil(IMPACT_MAX_SECONDS * 60.0)) + 2)
		counts.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	assert_eq(counts[2], counts[1], "nos totais estaveis entre rodadas iguais de disparos: %s" % str(counts))
	assert_eq(counts[1], counts[0], "nos totais estaveis entre rodadas iguais de disparos: %s" % str(counts))
