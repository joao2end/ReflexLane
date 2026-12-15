extends "res://tests/_support/contract_test.gd"
## D-119 (obstaculos do mundo aberto com os modelos baixados), parte 2: estilo B. Os modelos do Kenney
## Nature Kit (CC0) entram no jogo por um pipeline proprio (art/blender/natureza_kenney.py ->
## res://assets/natureza_kenney/<nome>.glb + manifest.json) e saem recoloridos ao luar como os da
## Quaternius (D-104: test_estilo_b_kiting.test_natureza_recolorida_ao_luar, que continua valendo para
## res://assets/natureza). Ciano emissivo so como detalhe pequeno nas ruinas. Contrato:
## tests/CONTRATO_obstaculos_modelos.md.

const Obs = preload("res://tests/_support/obstaculos.gd")
const Deco = preload("res://tests/_support/decoracao.gd")
const Estilo = preload("res://tests/_support/estilo_d104.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SCRIPT_PATH: String = "art/blender/natureza_kenney.py"
const SOURCE_DIR: String = "art/vendor/kenney3d/nature-kit"
const MODE_SEED: int = 1001

const MIN_MODELS: int = 18
const MAX_TRIS: int = 2000
const MAX_MATERIALS: int = 3
const GLB_COLOR_TOL: float = 0.03
## Folhagem (material leafs*/grass*/plant*/bush*): valor x 0,45-0,70 e matiz azul-petroleo.
const MOON_V_LO: float = 0.45
const MOON_V_HI: float = 0.70
const TEAL_HUE_LO: float = 0.40
const TEAL_HUE_HI: float = 0.58
## Pedra (stone*, dirt, rock*): cinza-azulado escuro perto da pedra_bloco (#3a4656).
const STONE_HUE_LO: float = 0.5
const STONE_HUE_HI: float = 0.72
const STONE_V_LO: float = 0.18
const STONE_V_HI: float = 0.5
const STONE_MAX_SAT: float = 0.35
## Madeira e o resto: escuro e pouco saturado, longe do vermelho do time inimigo.
const OTHER_MAX_V: float = 0.5
const OTHER_MAX_SAT: float = 0.45
const RED_HUE_GAP: float = 0.08
const MAX_METALLIC: float = 0.15
const MIN_ROUGHNESS: float = 0.6
## Emissao so nas estatuas (ruinas), pequena, na familia da runa (agua_base).
const MAX_EMISSIVE_AREA_FRAC: float = 0.10
const SCENE_MAX_EMISSIVE_FRAC: float = 0.035


func _manifest() -> Dictionary:
	var m: Dictionary = Obs.kenney_manifest()
	if m.is_empty():
		fail_test("contrato D-119: falta (ou e invalido) %s (pipeline do Kenney Nature Kit)" % Obs.KENNEY_MANIFEST)
	return m


## Ids do Kenney que os dados do mundo usam (blocker_models, bridge_models, ford_models, regra ruinas).
func _used_kenney_ids() -> Dictionary:
	var out: Dictionary = {}
	var r: Resource = Obs.rules()
	if r == null:
		return out
	var lists: Array = []
	if "blocker_models" in r:
		for k: Variant in (r.get("blocker_models") as Dictionary):
			lists.append(PackedStringArray((r.get("blocker_models") as Dictionary)[k]))
	for prop: String in ["bridge_models", "ford_models"]:
		if prop in r:
			lists.append(PackedStringArray(r.get(prop)))
	for ru: Resource in r.get("world_rules"):
		if ru != null and str(ru.get("id")) == "ruinas":
			lists.append(PackedStringArray(ru.get("assets")))
	for l: Variant in lists:
		for id: String in (l as PackedStringArray):
			if Obs.source_of(id) == "kenney":
				out[id] = true
	return out


func test_pipeline_do_kenney_com_manifesto_e_licenca() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	assert_true(FileAccess.file_exists(Deco.repo_path(SCRIPT_PATH)), "o pipeline e codigo: falta %s (assets sao codigo)" % SCRIPT_PATH)
	assert_eq(str(m.get("look", "")), "luar", "manifesto: \"look\": \"luar\" (recolor da D-104)")
	assert_string_contains(str(m.get("license", "")), "CC0", "manifesto: licenca CC0")
	assert_string_contains(str(m.get("license", "")).to_lower(), "kenney", "manifesto: licenca cita o Kenney")
	assert_eq(str(m.get("source_dir", "")), SOURCE_DIR, "manifesto: origem %s" % SOURCE_DIR)
	var models: Array = m.get("models", [])
	assert_gte(models.size(), MIN_MODELS, "manifesto: >= %d modelos importados (>= 3 por tipo da D-119)" % MIN_MODELS)
	var problems: PackedStringArray = []
	for v: Variant in models:
		var e: Dictionary = v
		var name: String = str(e.get("name", ""))
		if str(e.get("file", "")) != name + ".glb" or not ResourceLoader.exists(Obs.KENNEY_DIR.path_join(name + ".glb")):
			problems.append("%s: falta o .glb (%s)" % [name, e.get("file", "")])
		if not FileAccess.file_exists(Deco.repo_path(SOURCE_DIR.path_join(name + ".glb"))):
			problems.append("%s: origem %s/%s.glb nao existe" % [name, SOURCE_DIR, name])
		for key: String in ["kind", "tris", "height", "colors"]:
			if not e.has(key):
				problems.append("%s: manifesto sem \"%s\"" % [name, key])
		if int(e.get("tris", 0)) > MAX_TRIS:
			problems.append("%s: %d triangulos (> %d)" % [name, int(e.get("tris", 0)), MAX_TRIS])
		if (e.get("colors", []) as Array).size() > MAX_MATERIALS:
			problems.append("%s: %d materiais (> %d; menos superficies = menos draws)" % [name, (e.get("colors", []) as Array).size(), MAX_MATERIALS])
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 10)))


func test_todo_modelo_dos_dados_foi_importado() -> void:
	var used: Dictionary = _used_kenney_ids()
	var r: Resource = Obs.rules()
	if r == null or not ("bridge_models" in r):
		fail_test("contrato D-119: dados com bridge_models/ford_models (ver test_obstaculos_modelos)")
		return
	assert_gte(used.size(), MIN_MODELS - 4, "os dados usam >= %d modelos do Kenney (usa %d): rochas, estatuas, penhascos, pontes e vaus vem dele" % [MIN_MODELS - 4, used.size()])
	for id: String in used:
		assert_true(Obs.source_of(id) == "kenney", "'%s' importado em assets/natureza_kenney (arquivo e manifesto)" % id)


func test_manifesto_kenney_recolorido_ao_luar() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var problems: PackedStringArray = []
	var foliage: int = 0
	var stones: int = 0
	for v: Variant in m.get("models", []):
		var e: Dictionary = v
		var name: String = str(e.get("name", ""))
		var cols: Variant = e.get("colors", null)
		if not (cols is Array) or (cols as Array).is_empty():
			problems.append("%s: manifesto sem \"colors\" [{material, original, final}]" % name)
			continue
		var by_mat: Dictionary = {}
		for cv: Variant in cols:
			var ce: Dictionary = cv
			var mat_name: String = str(ce.get("material", ""))
			var orig: Color = Color(str(ce.get("original", "#000000")))
			var fin: Color = Color(str(ce.get("final", "#000000")))
			by_mat[mat_name] = fin
			var low: String = mat_name.to_lower()
			if low.begins_with("leaf") or low.begins_with("grass") or low.begins_with("plant") or low.begins_with("bush"):
				foliage += 1
				var ratio: float = fin.v / maxf(orig.v, 0.0001)
				if ratio < MOON_V_LO or ratio > MOON_V_HI:
					problems.append("%s/%s: folhagem ao luar = valor x %.2f-%.2f (V %.2f -> %.2f, x%.2f)" % [name, mat_name, MOON_V_LO, MOON_V_HI, orig.v, fin.v, ratio])
				if fin.h < TEAL_HUE_LO or fin.h > TEAL_HUE_HI:
					problems.append("%s/%s: folhagem puxada para azul-petroleo (matiz %.3f, esperado %.2f-%.2f)" % [name, mat_name, fin.h, TEAL_HUE_LO, TEAL_HUE_HI])
			elif low.contains("stone") or low.contains("dirt") or low.contains("rock"):
				stones += 1
				if fin.h < STONE_HUE_LO or fin.h > STONE_HUE_HI or fin.v < STONE_V_LO or fin.v > STONE_V_HI or fin.s > STONE_MAX_SAT:
					problems.append("%s/%s: pedra ao luar = cinza-azulado escuro (matiz %.2f-%.2f, V %.2f-%.2f, sat <= %.2f); veio %s" % [name, mat_name, STONE_HUE_LO, STONE_HUE_HI, STONE_V_LO, STONE_V_HI, STONE_MAX_SAT, fin.to_html(false)])
			elif mat_name.begins_with("_"):
				pass  # material padrao do FBX/glTF sem cor propria
			else:
				if fin.v > OTHER_MAX_V or fin.s > OTHER_MAX_SAT:
					problems.append("%s/%s: material escuro e calmo (V <= %.2f, sat <= %.2f); veio %s" % [name, mat_name, OTHER_MAX_V, OTHER_MAX_SAT, fin.to_html(false)])
				if fin.s > 0.3 and Estilo.hue_gap(fin, Palette.TIME_INIMIGO) < RED_HUE_GAP:
					problems.append("%s/%s: cor perto do vermelho do time inimigo (%s)" % [name, mat_name, fin.to_html(false)])
		# O .glb tem as cores finais do manifesto.
		var path: String = Obs.KENNEY_DIR.path_join(str(e.get("file", "")))
		if not ResourceLoader.exists(path):
			continue
		var inst: Node = (load(path) as PackedScene).instantiate()
		for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh == null:
				continue
			for si: int in mi.mesh.get_surface_count():
				var mat: BaseMaterial3D = mi.get_active_material(si) as BaseMaterial3D
				if mat == null:
					continue
				if not by_mat.has(mat.resource_name):
					problems.append("%s: material %s do .glb sem entrada em \"colors\"" % [name, mat.resource_name])
				elif Estilo.rgb_dist(mat.albedo_color, by_mat[mat.resource_name]) > GLB_COLOR_TOL:
					problems.append("%s/%s: albedo do .glb %s != final do manifesto %s" % [name, mat.resource_name, mat.albedo_color.to_html(false), (by_mat[mat.resource_name] as Color).to_html(false)])
		inst.free()
	assert_gte(foliage, 3, "manifesto: >= 3 materiais de folhagem auditados")
	assert_gte(stones, 10, "manifesto: >= 10 materiais de pedra auditados")
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 12)))


func test_materiais_kenney_foscos_sem_metal_e_emissao_so_nas_estatuas() -> void:
	# O kit vem com metallic 1 e rugosidade 1 (preto no jogo); o pipeline fixa fosco. A emissao (runa
	# ciano) fica so nas estatuas, pequena, na familia agua_base.
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var problems: PackedStringArray = []
	for v: Variant in m.get("models", []):
		var name: String = str((v as Dictionary).get("name", ""))
		var path: String = Obs.KENNEY_DIR.path_join(name + ".glb")
		if not ResourceLoader.exists(path):
			continue
		var inst: Node = (load(path) as PackedScene).instantiate()
		var area: float = 0.0
		var emissive: float = 0.0
		var emit_bad: bool = false
		var is_ruin: bool = Obs.matches(Obs.KEY_RUIN, name) and name.begins_with("statue_")
		for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh == null:
				continue
			for si: int in mi.mesh.get_surface_count():
				var mat: BaseMaterial3D = mi.get_active_material(si) as BaseMaterial3D
				if mat == null:
					problems.append("%s: superficie %d sem BaseMaterial3D" % [name, si])
					continue
				if mat.metallic > MAX_METALLIC:
					problems.append("%s/%s: metallic %.2f > %.2f (pedra e madeira nao sao metal)" % [name, mat.resource_name, mat.metallic, MAX_METALLIC])
				if mat.roughness < MIN_ROUGHNESS:
					problems.append("%s/%s: rugosidade %.2f < %.2f" % [name, mat.resource_name, mat.roughness, MIN_ROUGHNESS])
				var arrays: Array = mi.mesh.surface_get_arrays(si)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx: Variant = arrays[Mesh.ARRAY_INDEX]
				var count: int = (idx as PackedInt32Array).size() if idx != null and (idx as PackedInt32Array).size() > 0 else verts.size()
				var sa: float = 0.0
				for t: int in range(0, count - 2, 3):
					var i0: int = (idx as PackedInt32Array)[t] if idx != null and (idx as PackedInt32Array).size() > 0 else t
					var i1: int = (idx as PackedInt32Array)[t + 1] if idx != null and (idx as PackedInt32Array).size() > 0 else t + 1
					var i2: int = (idx as PackedInt32Array)[t + 2] if idx != null and (idx as PackedInt32Array).size() > 0 else t + 2
					sa += Estilo.tri_area({"a": verts[i0], "b": verts[i1], "c": verts[i2]})
				area += sa
				if Estilo.emission_level(mat) > Estilo.EMIT_EPS:
					emissive += sa
					if not Estilo.same_family(mat.emission, Palette.AGUA_BASE):
						emit_bad = true
		if emissive > 0.0:
			if not is_ruin:
				problems.append("%s: emissivo, mas so as estatuas (ruinas) levam runa ciano" % name)
			if emit_bad:
				problems.append("%s: emissao fora da familia agua_base (ciano)" % name)
			if emissive / maxf(area, 0.0001) > MAX_EMISSIVE_AREA_FRAC:
				problems.append("%s: area emissiva %.0f%% > %.0f%% (so detalhe pequeno)" % [name, 100.0 * emissive / area, MAX_EMISSIVE_AREA_FRAC * 100.0])
		inst.free()
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 12)))


func test_cena_do_mundo_sem_brilho_fora_de_runas_e_cristais() -> void:
	# No jogo (Arena3D + Decoracao3D): area emissiva <= 3,5 % e so nas familias da D-104; o chao nao brilha
	# (o limite de 5 % do estilo B continua em test_estilo_b_kiting).
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": MODE_SEED})
	if m == null:
		return
	await wait_physics_frames(3)
	var arena: Node3D = m.get_node_or_null("Arena3D") as Node3D
	var deco: Node3D = m.get_node_or_null("Decoracao3D") as Node3D
	if arena == null or deco == null:
		fail_test("contrato: Arena3D e Decoracao3D")
		return
	var tris: Array[Dictionary] = Deco.triangles(arena)
	tris.append_array(Deco.triangles(deco))
	var total: float = 0.0
	var emissive: float = 0.0
	var bad: Dictionary = {}
	for t: Dictionary in tris:
		var a: float = Estilo.tri_area(t)
		total += a
		var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
		if mat == null or Estilo.emission_level(mat) <= Estilo.EMIT_EPS:
			continue
		emissive += a
		var e: Color = mat.emission
		if not (Estilo.same_family(e, Palette.AGUA_BASE) or Estilo.same_family(e, Palette.CRISTAL_ACENTO) or Estilo.same_family(e, Palette.PLANTA_ACENTO)):
			bad[e.to_html(false)] = true
	assert_lte(emissive / maxf(total, 0.0001), SCENE_MAX_EMISSIVE_FRAC, "area emissiva do mundo %.1f%% > %.1f%% (so detalhes pequenos)" % [100.0 * emissive / maxf(total, 0.0001), SCENE_MAX_EMISSIVE_FRAC * 100.0])
	assert_eq(bad.size(), 0, "emissao fora de runa ciano/cristal violeta/flor rosa: %s" % [bad.keys()])
	# Quadrado ciano nao: nenhum MultiMesh de Arena3D e um modulo procedural com runa.
	for n: Node in arena.find_children("*", "MultiMeshInstance3D", true, false):
		assert_false(Obs.is_library_module(Deco.model_of(n)), "Arena3D sem modulo procedural '%s'" % Deco.model_of(n))
