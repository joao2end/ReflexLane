extends "res://tests/_support/animacoes.gd"
## D-072 (6) pequenos efeitos em pool: poeira nos passos da heroina e brilho ao lancar
## habilidade. Nos Node3D nos grupos "footstep_dust" e "ability_glow", dentro da arvore do
## modo, criados antes do primeiro frame (pool pre-aquecido), escondidos quando parados,
## com contagem limitada que nao cresce com o uso.
## Contrato: tests/CONTRATO_animacoes.md.

const WALK_TO: Vector3 = Vector3(-14, 0, 0)
const WALK_FRAMES: int = 72


## [aparicoes (escondido -> visivel), problemas] de `group` durante `frames` frames.
## Cada aparicao precisa nascer perto da heroina (chao e altura) e sumir em max_seconds.
func _watch(m: Node, p: Node3D, group: StringName, frames: int, near: float, max_height: float,
		max_seconds: float) -> Array:
	var was: Dictionary = {}
	var shown_for: Dictionary = {}
	var appearances: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for n: Node3D in group_in(m, group):
		was[n] = n.is_visible_in_tree()
	for f: int in frames:
		await tick_frames(1)
		for n: Node3D in group_in(m, group):
			var vis: bool = n.is_visible_in_tree()
			if vis and not bool(was.get(n, false)):
				appearances += 1
				shown_for[n] = 0
				var d: float = ground_dist(n.global_position, p.global_position)
				if d > near:
					problems.append("%s nasceu a %.2f m da heroina" % [group, d])
				if n.global_position.y > max_height:
					problems.append("%s nasceu a %.2f m de altura" % [group, n.global_position.y])
			if vis:
				shown_for[n] = int(shown_for.get(n, 0)) + 1
				if float(shown_for[n]) * DT > max_seconds + DT:
					problems.append("%s visivel por mais de %.2f s" % [group, max_seconds])
					shown_for[n] = -100000
			was[n] = vis
	return [appearances, problems]


func test_d072_pools_existem_antes_de_usar_e_comecam_escondidos() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	for g: Array in [[GROUP_DUST, DUST_POOL_MAX], [GROUP_GLOW, GLOW_POOL_MAX]]:
		var nodes: Array[Node3D] = group_in(m, g[0])
		assert_gt(nodes.size(), 0, "contrato D-072: pool \"%s\" pre-aquecido antes do primeiro uso" % g[0])
		assert_lte(nodes.size(), int(g[1]), "pool \"%s\" grande demais" % g[0])
		assert_eq(visible_of(nodes).size(), 0, "\"%s\" visivel com a heroina parada e sem habilidade" % g[0])


func test_d072_poeira_nos_passos_so_enquanto_anda() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	p.call(&"command_move", WALK_TO)
	var r: Array = await _watch(m, p, GROUP_DUST, WALK_FRAMES, DUST_NEAR, DUST_MAX_HEIGHT, DUST_MAX_SECONDS)
	assert_gte(int(r[0]), DUST_MIN_PUFFS, "poeira nos passos em %.1f s andando" % (WALK_FRAMES * DT))
	assert_eq((r[1] as PackedStringArray).size(), 0, "\n".join(r[1] as PackedStringArray))
	p.call(&"stop")
	await tick_frames(int(DUST_MAX_SECONDS / DT) + 2)
	var idle: Array = await _watch(m, p, GROUP_DUST, 60, DUST_NEAR, DUST_MAX_HEIGHT, DUST_MAX_SECONDS)
	assert_eq(int(idle[0]), 0, "parada nao levanta poeira")
	assert_eq(visible_of(group_in(m, GROUP_DUST)).size(), 0, "a poeira some")


func test_d072_pool_da_poeira_nao_cresce() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	var counts: Array[int] = []
	for rnd: int in 2:
		p.call(&"command_move", WALK_TO if rnd == 0 else Vector3(12, 0, 0))
		await tick_frames(60)
		p.call(&"stop")
		await tick_frames(int(DUST_MAX_SECONDS / DT) + 2)
		counts.append(group_in(m, GROUP_DUST).size())
	assert_gt(counts[0], 0, "contrato D-072: sem pool de poeira")
	assert_eq(counts[1], counts[0], "o pool cresceu entre rodadas iguais")
	assert_lte(counts[1], DUST_POOL_MAX)


## Brilho ao lancar W, F (Curar) e Q: aparece em ate 2 frames perto dela, emissivo, e some
## em ate GLOW_MAX_SECONDS (o anel do W e o buff do R continuam a parte, D-069/HeroFx).
func test_d072_brilho_ao_lancar_habilidade() -> void:
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	var counts: Array[int] = []
	for rnd: int in 2:
		for slot: String in ["w", "f", "q"]:
			p.call(&"reset_kit")
			await tick_frames(1)
			match slot:
				"w":
					p.call(&"cast_w")
				"f":
					p.call(&"cast_heal")
				"q":
					p.call(&"cast_q", p.global_position + Vector3(2, 0, 0))
			var glow: Node3D = null
			for f: int in 2:
				await tick_frames(1)
				for n: Node3D in visible_of(group_in(m, GROUP_GLOW)):
					glow = n
			assert_not_null(glow, "contrato D-072: brilho ao lancar %s" % slot)
			if glow == null:
				continue
			assert_lte(ground_dist(glow.global_position, p.global_position), GLOW_NEAR, "%s: brilho longe dela" % slot)
			assert_gte(glow_energy(glow), GLOW_MIN_ENERGY, "%s: brilho emissivo (energia)" % slot)
			var gone: bool = false
			for f: int in int(GLOW_MAX_SECONDS / DT) + 1:
				await tick_frames(1)
				if visible_of(group_in(m, GROUP_GLOW)).is_empty():
					gone = true
					break
			assert_true(gone, "%s: brilho some em ate %.1f s" % [slot, GLOW_MAX_SECONDS])
		counts.append(group_in(m, GROUP_GLOW).size())
	assert_eq(counts[1], counts[0], "o pool de brilho cresceu entre rodadas iguais")
	assert_lte(counts[1], GLOW_POOL_MAX)


## Pre-aquecimento (CONTRATO_preaquecimento.md): todo material visto nos efeitos durante o
## uso esta em get_prewarm_list(), em Player.get_prewarmed_materials() ou ja estava visivel
## na arvore no add_child. process_material de GPUParticles3D precisa estar num
## GPUParticles3D visivel no add_child (so listar nao compila o shader de particulas).
func test_d072_poeira_e_brilho_pre_aquecidos() -> void:
	var packed: PackedScene = need_scene(KITING)
	if packed == null:
		return
	var m: Node = packed.instantiate()
	m.set("auto_navigate", false)
	m.call(&"scenario_setup", {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]], "enemies_passive": true})
	add_child_autofree(m)
	var initial: Dictionary = {}
	var initial_pm: Dictionary = {}
	_scan_all(m, initial, initial_pm, true)
	var listed: Dictionary = {}
	if need_method(m, "get_prewarm_list"):
		for item: Variant in m.call(&"get_prewarm_list") as Array:
			if item is Material:
				listed[item] = true
	var p: Node3D = m.call(&"get_player") as Node3D
	for mat: Variant in p.call(&"get_prewarmed_materials") as Array:
		if mat is Material:
			listed[mat] = true
	var seen: Dictionary = {}
	var seen_pm: Dictionary = {}
	await tick_frames(2)
	p.call(&"command_move", WALK_TO)
	p.call(&"cast_w")
	for f: int in 40:
		await tick_frames(1)
		for g: StringName in [GROUP_DUST, GROUP_GLOW]:
			for n: Node3D in group_in(m, g):
				_scan_all(n, seen, seen_pm, true)
	p.call(&"cast_heal")
	for f: int in 20:
		await tick_frames(1)
		for g: StringName in [GROUP_DUST, GROUP_GLOW]:
			for n: Node3D in group_in(m, g):
				_scan_all(n, seen, seen_pm, true)
	assert_gt(seen.size() + seen_pm.size(), 0, "contrato D-072: nenhum material de poeira/brilho visto")
	var missing: PackedStringArray = PackedStringArray()
	for mat: Material in seen:
		if not initial.has(mat) and not listed.has(mat):
			missing.append("material %s (%s)" % [mat.get_class(), seen[mat]])
	for pm: Material in seen_pm:
		if not initial_pm.has(pm):
			missing.append("process_material %s (%s) sem GPUParticles3D visivel no add_child" % [pm.get_class(), seen_pm[pm]])
	assert_eq(missing.size(), 0, "efeitos sem pre-aquecimento:\n  %s" % "\n  ".join(missing))


## Materiais (e process_material) de GeometryInstance3D visiveis em `root` e descendentes.
func _scan_all(root: Node, mats: Dictionary, pms: Dictionary, only_visible: bool) -> void:
	var list: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
	if root is GeometryInstance3D:
		list.append(root)
	for n: Node in list:
		var g: GeometryInstance3D = n as GeometryInstance3D
		if only_visible and not g.is_visible_in_tree():
			continue
		var where: String = str(g.name)
		for mat: Material in [g.material_override, g.material_overlay]:
			if mat != null and not mats.has(mat):
				mats[mat] = where
		var mesh: Mesh = null
		if g is MeshInstance3D:
			var mi: MeshInstance3D = g as MeshInstance3D
			mesh = mi.mesh
			if mesh != null:
				for s: int in mesh.get_surface_count():
					var o: Material = mi.get_surface_override_material(s)
					if o != null and not mats.has(o):
						mats[o] = where
		elif g is GPUParticles3D:
			var gp: GPUParticles3D = g as GPUParticles3D
			mesh = gp.draw_pass_1
			if gp.process_material != null and not pms.has(gp.process_material):
				pms[gp.process_material] = where
		if mesh != null:
			if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material != null and not mats.has((mesh as PrimitiveMesh).material):
				mats[(mesh as PrimitiveMesh).material] = where
			for s: int in mesh.get_surface_count():
				var sm: Material = mesh.surface_get_material(s)
				if sm != null and not mats.has(sm):
					mats[sm] = where
