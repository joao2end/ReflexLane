extends "res://tests/_support/contract_test.gd"
## D-119 (obstaculos do mundo aberto com os modelos baixados), parte 2: estilo A (D-125). Era
## test_estilo_b_obstaculos.gd (recolor ao luar do estilo B, D-104); o complemento de 2026-12-18 da
## D-119 (pedido do usuario numa captura do mundo aberto de dia) troca para o estilo A "Clareira
## low-poly", que o jogo usa o tempo todo (o ciclo de dia e noite so muda a luz):
## - Os modelos do Kenney Nature Kit (CC0, ja em art/vendor) entram por um pipeline proprio
##   (art/blender/natureza_kenney.py -> res://assets/natureza_kenney/<nome>.glb + manifest.json) com
##   "look": "clareira": verdes naturais, pedra cinza clara, madeira/terra marrom, fosco, sem emissao.
## - Os modelos da Quaternius que o mundo usa seguem a mesma paleta (o recolor "luar" saiu; ver
##   test_estilo_b_kiting::test_natureza_nas_cores_do_estilo_a).
## - Na cena (Arena3D + Decoracao3D): nada brilha, nenhum material procedural do terreno (runa ciano,
##   cristal violeta, pedra azul-ardosia: TerrainPiece "terreno_*") e nenhuma cor ciano/violeta saturada
##   (os blocos com cristais roxos, pontinhos ciano e quadrado ciano da captura).
## Contrato: tests/CONTRATO_obstaculos_modelos.md.

const Obs = preload("res://tests/_support/obstaculos.gd")
const Deco = preload("res://tests/_support/decoracao.gd")
const Estilo = preload("res://tests/_support/estilo_d104.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SCRIPT_PATH: String = "art/blender/natureza_kenney.py"
const SOURCE_DIR: String = "art/vendor/kenney3d/nature-kit"
const MODE_SEEDS: Array[int] = [1001, 7001]

const MIN_MODELS: int = 18
const MAX_TRIS: int = 2000
const MAX_MATERIALS: int = 3
const MIN_STONE_MATERIALS: int = 6
const MIN_FOLIAGE_MATERIALS: int = 3
## No do pre-aquecimento de materiais (fora do mundo; nao conta como geometria do cenario).
const PREWARM_NODE: String = "ModePrewarm"


func _manifest() -> Dictionary:
	var m: Dictionary = Obs.kenney_manifest()
	if m.is_empty():
		fail_test("contrato D-119: falta (ou e invalido) %s (pipeline do Kenney Nature Kit)" % Obs.KENNEY_MANIFEST)
	return m


## Ids que os dados do mundo usam (blocker_models, bridge_models, ford_models, world_rules), por pacote:
## {"kenney": {}, "quaternius": {}, "polyhaven": {}, "vegetacao": {}, "estruturas": {}}: ids por pacote.
## D-154 (rochas escaneadas, "polyhaven") e D-152 (vegetacao realista, "vegetacao") tem cor vinda da textura
## fotografica, auditada em tests/arte/test_rochas_realistas_d154.gd e tests/arte/test_vegetacao_d152.gd;
## D-153: pontes, vaus e ruinas realistas no pacote estruturas.
func _used_ids() -> Dictionary:
	var out: Dictionary = {"kenney": {}, "quaternius": {}, "polyhaven": {}, "vegetacao": {}, "estruturas": {}}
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
	if "world_rules" in r:
		for ru: Resource in r.get("world_rules"):
			if ru != null:
				lists.append(PackedStringArray(ru.get("assets")))
	for l: Variant in lists:
		for id: String in (l as PackedStringArray):
			var src: String = Obs.source_of(id)
			if src != "":
				(out[src] as Dictionary)[id] = true
	return out


func test_pipeline_do_kenney_com_manifesto_e_licenca() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	assert_true(FileAccess.file_exists(Deco.repo_path(SCRIPT_PATH)), "o pipeline e codigo: falta %s (assets sao codigo)" % SCRIPT_PATH)
	assert_eq(str(m.get("look", "")), Obs.LOOK_A, "manifesto: \"look\": \"%s\" (estilo A da D-125; o \"luar\" do estilo B saiu)" % Obs.LOOK_A)
	assert_string_contains(str(m.get("license", "")), "CC0", "manifesto: licenca CC0")
	assert_string_contains(str(m.get("license", "")).to_lower(), "kenney", "manifesto: licenca cita o Kenney")
	assert_eq(str(m.get("source_dir", "")), SOURCE_DIR, "manifesto: origem %s (pacote ja baixado, nada de download novo)" % SOURCE_DIR)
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
	var used: Dictionary = _used_ids()
	var r: Resource = Obs.rules()
	if r == null or not ("bridge_models" in r):
		fail_test("contrato D-119: dados com bridge_models/ford_models (ver test_obstaculos_modelos)")
		return
	var kenney: Dictionary = used["kenney"]
	# D-153: pontes, vaus e ruinas saem do Kenney para o pacote estruturas (Poly Haven); a variedade
	# exigida conta os dois pacotes de estruturas e obstaculos (Kenney + estruturas).
	var estruturas: Dictionary = used["estruturas"]
	assert_gte(kenney.size() + estruturas.size(), MIN_MODELS - 4, "os dados usam >= %d modelos do Kenney + estruturas (usa %d + %d): rochas, penhascos, pontes, vaus e ruinas" % [MIN_MODELS - 4, kenney.size(), estruturas.size()])
	for id: String in kenney:
		assert_true(Obs.source_of(id) == "kenney", "'%s' importado em assets/natureza_kenney (arquivo e manifesto)" % id)


func test_manifesto_kenney_nas_cores_do_estilo_a() -> void:
	# Cada material do Kenney: cor final do estilo A pela familia (folhagem verde natural, pedra cinza
	# clara, madeira/terra marrom longe do vermelho), legivel, sem ciano/violeta saturado; o .glb tem
	# essas cores, fosco (o kit vem com metallic 1) e sem emissao.
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var problems: PackedStringArray = Obs.manifest_problems_a(m, Obs.KENNEY_DIR)
	var stones: int = 0
	var foliage: int = 0
	for v: Variant in m.get("models", []):
		for cv: Variant in (v as Dictionary).get("colors", []):
			match Obs.family(str((cv as Dictionary).get("material", ""))):
				"pedra":
					stones += 1
				"folhagem":
					foliage += 1
	assert_gte(stones, MIN_STONE_MATERIALS, "manifesto: >= %d materiais de pedra auditados (rochas, penhascos, estatuas, pontes)" % MIN_STONE_MATERIALS)
	assert_gte(foliage, MIN_FOLIAGE_MATERIALS, "manifesto: >= %d materiais de folhagem auditados" % MIN_FOLIAGE_MATERIALS)
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 14)))


func test_modelos_da_quaternius_usados_no_mundo_no_estilo_a() -> void:
	# A mesma paleta vale para os modelos da Quaternius que o mundo aberto usa (arvores, arbustos,
	# rochas): nada de folhagem verde-petroleo ao luar nem frutinhas roxas (o Bush com Berry #623883).
	var used: Dictionary = _used_ids()
	var q: Dictionary = used["quaternius"]
	var m: Dictionary = Obs.quaternius_manifest()
	assert_false(m.is_empty(), "contrato: manifesto da Quaternius (%s)" % Obs.QUATERNIUS_MANIFEST)
	if m.is_empty() or q.is_empty():
		return
	var problems: PackedStringArray = Obs.manifest_problems_a(m, Obs.QUATERNIUS_DIR, q)
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 14)))


## Problemas da cena do mundo da semente (Arena3D + Decoracao3D e o resto do modo fora das unidades).
func _scene_problems(seed: int) -> PackedStringArray:
	var problems: PackedStringArray = []
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": seed})
	if m == null:
		problems.append("semente %d: o modo nao abriu" % seed)
		return problems
	await wait_physics_frames(3)
	var arena: Node3D = m.get_node_or_null("Arena3D") as Node3D
	var deco: Node3D = m.get_node_or_null("Decoracao3D") as Node3D
	if arena == null or deco == null:
		problems.append("contrato: Arena3D e Decoracao3D")
		return problems
	var tris: Array[Dictionary] = Deco.triangles(arena)
	tris.append_array(Deco.triangles(deco))
	if tris.is_empty():
		problems.append("semente %d: Arena3D/Decoracao3D sem geometria visivel" % seed)
	var total: float = 0.0
	var emissive: float = 0.0
	var seen: Dictionary = {}
	for t: Dictionary in tris:
		var a: float = Estilo.tri_area(t)
		total += a
		var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
		if mat == null:
			continue
		var key: int = mat.get_instance_id()
		if Estilo.emission_level(mat) > Estilo.EMIT_EPS:
			emissive += a
			if not seen.has("e%d" % key):
				seen["e%d" % key] = true
				problems.append("semente %d: material '%s' emissivo (emissao %s) no cenario; estilo A: nada brilha (runas/cristais/flores sairam)" % [seed, mat.resource_name, mat.emission.to_html(false)])
		if seen.has(key):
			continue
		seen[key] = true
		if mat.resource_name.begins_with(Obs.PROCEDURAL_MATERIAL_PREFIX):
			problems.append("semente %d: material procedural do terreno '%s' (TerrainPiece; bloco abstrato/runa/cristal do estilo B)" % [seed, mat.resource_name])
		var c: Color = Deco.effective_color(t)
		if Obs.vivid_cyan_or_violet(c):
			problems.append("semente %d: cor %s ciano/violeta saturada no mundo (material '%s'); o usuario marcou os cristais roxos e o ciano dos blocos" % [seed, c.to_html(false), mat.resource_name])
	if emissive > 0.0:
		problems.append("semente %d: area emissiva %.2f%% do cenario (estilo A: 0)" % [seed, 100.0 * emissive / maxf(total, 0.0001)])
	# Nada de bloco/runa procedural em outro lugar do mundo (peças de relevo, rampas, bordas, pontes,
	# vaus): nenhuma geometria visivel do modo usa os materiais do terreno procedural.
	for g: Node in m.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = g as GeometryInstance3D
		if not gi.is_visible_in_tree() or arena.is_ancestor_of(gi) or deco.is_ancestor_of(gi):
			continue  # Arena3D/Decoracao3D ja foram medidos acima
		if _under_named(gi, m, PREWARM_NODE):
			continue  # pre-aquecimento de shaders (D-123), fora do mundo
		var mats: Array[Material] = []
		if gi.material_override != null:
			mats.append(gi.material_override)
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			mesh = (gi as MeshInstance3D).mesh
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
			mesh = (gi as MultiMeshInstance3D).multimesh.mesh
		if mesh != null:
			for si: int in mesh.get_surface_count():
				if mesh.surface_get_material(si) != null:
					mats.append(mesh.surface_get_material(si))
			if gi is MeshInstance3D:
				for si: int in mesh.get_surface_count():
					var ov: Material = (gi as MeshInstance3D).get_surface_override_material(si)
					if ov != null:
						mats.append(ov)
		for mat: Material in mats:
			if mat.resource_name.begins_with(Obs.PROCEDURAL_MATERIAL_PREFIX) and not seen.has("p" + str(gi.get_path())):
				seen["p" + str(gi.get_path())] = true
				problems.append("semente %d: %s usa o material procedural '%s' (bloco/runa do estilo B fora do Arena3D)" % [seed, m.get_path_to(gi), mat.resource_name])
	m.queue_free()
	await wait_physics_frames(1)
	return problems


static func _under_named(n: Node, root: Node, name: String) -> bool:
	var p: Node = n.get_parent()
	while p != null and p != root:
		if str(p.name) == name:
			return true
		p = p.get_parent()
	return false


func test_mundo_sem_brilho_runas_cristais_nem_roxo_ciano() -> void:
	var problems: PackedStringArray = []
	for s: int in MODE_SEEDS:
		problems.append_array(await _scene_problems(s))
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 14)))
