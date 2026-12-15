extends "res://tests/_support/projeteis_vfx.gd"
## D-073 (c): todo projetil que ACERTA mostra um pequeno impacto no ponto do acerto:
## um no do grupo "projectile_impact" (pool do modo, dentro da arvore do modo) que fica
## visivel ate IMPACT_APPEAR_FRAMES depois do acerto, perto do alvo, e some em ate
## IMPACT_MAX_SECONDS. Brilha (nucleo emissivo ou particulas). Pool: acertos repetidos nao
## criam nos novos. Contrato: tests/CONTRATO_projeteis_vfx.md.


func before_each() -> void:
	super()
	Log.clear_buffer()


## true se `n` (ou um descendente) brilha: material emissivo ou GPUParticles3D.
func _glows(n: Node) -> bool:
	var geos: Array[Node] = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D:
		geos.append(n)
	for g: Node in geos:
		if g is GPUParticles3D:
			return true
		var em: Array = emission_of(material_of(g as GeometryInstance3D))
		if bool(em[0]) and float(em[1]) > 0.0:
			return true
	return false


func _check_impact(kind: String) -> void:
	var ctx: Dictionary = {}
	var m: Node = await start_kind(kind, ctx)
	if m == null:
		return
	hook_hits(kind, m, ctx)
	var hit: bool = await wait_hits(ctx, 1)
	assert_true(hit, "%s: o projetil deveria ter acertado" % kind)
	if not hit:
		return
	var at: Vector3 = ctx["hit_at"] as Vector3
	var impact: Node3D = null
	for i: int in IMPACT_APPEAR_FRAMES + 1:
		for n: Node3D in visible_impacts(m):
			if ground_dist(n.global_position, at) <= IMPACT_NEAR:
				impact = n
		if impact != null:
			break
		await wait_physics_frames(1)
	if impact == null:
		fail_test("contrato D-073 (%s): nenhum no visivel do grupo \"%s\" a ate %.1f m do acerto em ate %d frames (%d no grupo no modo)"
			% [kind, GROUP_IMPACT, IMPACT_NEAR, IMPACT_APPEAR_FRAMES, group_in(m, GROUP_IMPACT).size()])
		return
	assert_true(_glows(impact), "%s: o impacto brilha (emissao ou particulas)" % kind)
	# Curto: some em ate IMPACT_MAX_SECONDS (o no fica no pool, escondido).
	var limit: int = int(ceil(IMPACT_MAX_SECONDS * float(Engine.physics_ticks_per_second))) + 1
	var gone: bool = false
	for i: int in limit:
		await wait_physics_frames(1)
		if not is_instance_valid(impact) or not impact.is_visible_in_tree():
			gone = true
			break
	assert_true(gone, "%s: o impacto some em ate %.2f s" % [kind, IMPACT_MAX_SECONDS])
	if is_instance_valid(impact):
		assert_true(impact.is_inside_tree() and m.is_ancestor_of(impact),
			"%s: o impacto volta para o pool (continua no modo, escondido), nao e liberado" % kind)


func test_impacto_do_ataque_basico() -> void:
	await _check_impact("hero_attack")


func test_impacto_do_ataque_fortalecido() -> void:
	await _check_impact("hero_q")


## D-105: a Lanca (E) saiu; o projetil atordoante mostra o impacto onde atordoa.
func test_impacto_do_projetil_atordoante() -> void:
	await _check_impact("kiting_stun")


## O acerto reinicia a fase (D-023/D-037), mas o impacto aparece no ponto do acerto.
func test_impacto_do_tiro_do_atirador() -> void:
	await _check_impact("kiting_shot")

