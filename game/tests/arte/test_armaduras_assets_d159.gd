extends "res://tests/_support/armadura_vestida_d159.gd"
## D-159: dados e assets das roupas das 4 armaduras (sem abrir a partida): pecas por armadura nos
## ossos permitidos, cenas geradas por script (assets sao codigo) com manifesto e creditos CC0,
## orcamento de triangulos/superficies/materiais e materiais realistas (textura com normal,
## foscos, sem emissao, sem neon, sem alfa misturado).
## Contrato: tests/CONTRATO_armadura_vestida_d159.md.


func test_dados_tem_uma_roupa_por_armadura_com_as_pecas_minimas() -> void:
	var r: Resource = outfits()
	if r == null:
		return
	for id: String in ARMOR_IDS:
		var defs: Array = piece_defs(id)
		assert_gt(defs.size(), MIN_PIECES - 1, "%s: pelo menos %d pecas" % [id, MIN_PIECES])
		var slots: PackedStringArray = []
		var ids_seen: PackedStringArray = []
		for v: Variant in defs:
			var d: Resource = v as Resource
			var slot: String = str(d.get("slot"))
			var bone: String = str(d.get("bone"))
			assert_false(slots.has(slot), "%s: peca '%s' uma vez so" % [id, slot])
			slots.append(slot)
			assert_false(str(d.get("id")).is_empty(), "%s/%s: id" % [id, slot])
			assert_false(ids_seen.has(str(d.get("id"))), "%s: ids de peca unicos" % id)
			ids_seen.append(str(d.get("id")))
			assert_true(SLOT_BONES.has(slot), "%s: peca '%s' conhecida (%s)" % [id, slot, SLOT_BONES.keys()])
			if SLOT_BONES.has(slot):
				assert_true((SLOT_BONES[slot] as Array).has(bone), "%s/%s: osso '%s' permitido %s" % [id, slot, bone, SLOT_BONES[slot]])
			assert_true(d.get("scene") is PackedScene, "%s/%s: scene e uma PackedScene" % [id, slot])
			var sc: Vector3 = d.get("piece_scale") as Vector3
			assert_true(sc.x > 0.0 and sc.y > 0.0 and sc.z > 0.0, "%s/%s: escala positiva" % [id, slot])
		for need: String in ["peito", "cintura", "perna_l", "perna_r"]:
			assert_true(slots.has(need), "%s: tem '%s'" % [id, need])
		assert_true(slots.has("braco_l") or slots.has("ombro_l") or slots.has("ombro_r"),
			"%s: tem bracadeiras ou ombreira" % id)
		assert_true(slots.has("cabeca") or slots.has("capa"), "%s: tem capuz/elmo ou capa" % id)
		for pair: Variant in PAIRS:
			var pr: Array = pair as Array
			assert_eq(slots.has(str(pr[0])), slots.has(str(pr[1])), "%s: %s e %s entram juntos" % [id, pr[0], pr[1]])
		var top: bool = false
		for s: String in slots:
			if TOP_SLOTS.has(s):
				top = true
		assert_true(top, "%s: alguma peca aparece de cima (cabeca, ombro ou capa)" % id)


func test_cenas_das_pecas_sao_assets_gerados_e_cabem_no_orcamento() -> void:
	for id: String in ARMOR_IDS:
		var t: int = 0
		var surf: int = 0
		var mats: Array[Material] = []
		for v: Variant in piece_defs(id):
			var d: Resource = v as Resource
			var ps: PackedScene = d.get("scene") as PackedScene
			if ps == null:
				fail_test("%s/%s: sem cena" % [id, d.get("slot")])
				continue
			assert_true(ps.resource_path.begins_with(ASSETS_DIR), "%s/%s: cena em %s (%s)" % [id, d.get("slot"), ASSETS_DIR, ps.resource_path])
			var n: Node = ps.instantiate()
			var ms: Array[MeshInstance3D] = meshes(n)
			assert_gt(ms.size(), 0, "%s/%s: a cena tem malha" % [id, d.get("slot")])
			for mi: MeshInstance3D in ms:
				assert_false(mi.mesh is PrimitiveMesh, "%s/%s: malha modelada (nao primitiva do Godot)" % [id, d.get("slot")])
			t += tris(n)
			surf += surfaces(n)
			for m: Material in materials(n):
				if not mats.has(m):
					mats.append(m)
			n.free()
		assert_lt(t, MAX_SET_TRIS + 1, "%s: roupa <= %d triangulos (tem %d)" % [id, MAX_SET_TRIS, t])
		assert_lt(surf, MAX_SET_SURFACES + 1, "%s: roupa <= %d superficies (tem %d)" % [id, MAX_SET_SURFACES, surf])
		assert_lt(mats.size(), MAX_SET_MATERIALS + 1, "%s: roupa <= %d materiais (tem %d)" % [id, MAX_SET_MATERIALS, mats.size()])


func test_materiais_realistas_foscos_sem_emissao_nem_neon() -> void:
	for id: String in ARMOR_IDS:
		var textured: int = 0
		for v: Variant in piece_defs(id):
			var d: Resource = v as Resource
			var ps: PackedScene = d.get("scene") as PackedScene
			if ps == null:
				continue
			var n: Node = ps.instantiate()
			for m: Material in materials(n):
				var bm: BaseMaterial3D = m as BaseMaterial3D
				assert_not_null(bm, "%s/%s: material StandardMaterial3D/ORMMaterial3D (%s)" % [id, d.get("slot"), m])
				if bm == null:
					continue
				var tag: String = "%s/%s/%s" % [id, d.get("slot"), bm.resource_name]
				assert_ne(bm.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "%s: recebe luz" % tag)
				assert_true(not bm.emission_enabled or bm.emission_energy_multiplier <= 0.0
					or (bm.emission.r + bm.emission.g + bm.emission.b) <= 0.0, "%s: sem emissao (nada brilha)" % tag)
				assert_true(bm.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
					BaseMaterial3D.TRANSPARENCY_ALPHA_HASH], "%s: sem alfa misturado" % tag)
				assert_true(bm.roughness >= MIN_ROUGHNESS or bm.roughness_texture != null, "%s: fosco (rugosidade >= %.1f ou mapa)" % [tag, MIN_ROUGHNESS])
				var c: Color = material_mean(bm)
				assert_lt(c.s, MAX_SATURATION + 0.1, "%s: cor sem neon (saturacao %.2f)" % [tag, c.s])
				if bm.albedo_texture != null and bm.normal_enabled and bm.normal_texture != null:
					textured += 1
			n.free()
		assert_gt(textured, 0, "%s: pelo menos um material com textura de albedo e mapa normal (realista)" % id)


func test_manifesto_creditos_e_script_do_blender() -> void:
	var script_abs: String = ProjectSettings.globalize_path("res://").path_join(BLENDER_SCRIPT_REL).simplify_path()
	assert_true(FileAccess.file_exists(script_abs), "assets sao codigo: falta %s" % BLENDER_SCRIPT_REL)
	if not FileAccess.file_exists(MANIFEST):
		fail_test("contrato D-159: falta %s" % MANIFEST)
		return
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	assert_true(j is Dictionary, "manifesto e um objeto JSON")
	if not (j is Dictionary):
		return
	var man: Dictionary = j as Dictionary
	assert_true(str(man.get("script", "")).ends_with("armaduras.py"), "manifesto diz o script que gerou")
	var by_file: Dictionary = {}
	for v: Variant in (man.get("pecas", []) as Array):
		var e: Dictionary = v as Dictionary
		if e != null:
			by_file[str(e.get("arquivo", ""))] = e
	assert_gt(by_file.size(), 0, "manifesto tem a lista 'pecas'")
	for id: String in ARMOR_IDS:
		for v: Variant in piece_defs(id):
			var d: Resource = v as Resource
			var ps: PackedScene = d.get("scene") as PackedScene
			if ps == null:
				continue
			var f: String = ps.resource_path.get_file()
			assert_true(by_file.has(f), "%s/%s: %s no manifesto" % [id, d.get("slot"), f])
			if not by_file.has(f):
				continue
			var e: Dictionary = by_file[f]
			assert_true(str(e.get("licenca", "")).contains("CC0"), "%s: licenca CC0" % f)
			assert_false(str(e.get("origem", "")).is_empty(), "%s: origem registrada" % f)
			assert_false(str(e.get("autor", "")).is_empty(), "%s: autor registrado" % f)
			var n: Node = ps.instantiate()
			assert_eq(int(e.get("triangulos", -1)), tris(n), "%s: triangulos do manifesto = da cena" % f)
			n.free()
	assert_true(FileAccess.file_exists(CREDITS) and FileAccess.get_file_as_string(CREDITS).contains("D-159"),
		"CREDITOS.md tem a secao da D-159")


func test_cores_das_roupas_distintas_nos_dados() -> void:
	var means: Dictionary = {}
	for id: String in ARMOR_IDS:
		var all: Array[Node3D] = []
		for v: Variant in piece_defs(id):
			var ps: PackedScene = (v as Resource).get("scene") as PackedScene
			if ps != null:
				var n: Node3D = ps.instantiate() as Node3D
				if n != null:
					all.append(n)
		means[id] = outfit_mean(all)
		for n: Node3D in all:
			n.free()
	for i: int in ARMOR_IDS.size():
		for j: int in range(i + 1, ARMOR_IDS.size()):
			var a: String = ARMOR_IDS[i]
			var b: String = ARMOR_IDS[j]
			assert_gt(rgb_dist(means[a], means[b]), COLOR_MIN_DIST, "%s x %s: cores distintas (%s x %s)" % [a, b, means[a], means[b]])
