extends "res://tests/_support/contract_test.gd"
## D-101 + D-084: a natureza do cenario (Ultimate Nature da Quaternius, CC0, FBX em
## art/vendor/quaternius/nature/fbx) entra no jogo por um pipeline versionado ("assets sao
## codigo"): um script do repositorio converte os FBX escolhidos em .glb otimizados em
## res://assets/natureza/ e escreve um manifesto com a origem, o tipo, os triangulos e o
## orcamento de cada modelo. Orcamentos por tipo: docs/arte.md (linha "Natureza") e
## tests/CONTRATO_cenario_detalhes.md.

const Deco = preload("res://tests/_support/decoracao.gd")

const VENDOR_DIR: String = "art/vendor/quaternius/nature/"
## Orcamento de triangulos por tipo de modelo (D-101, docs/arte.md).
const KIND_BUDGET: Dictionary = {
	"arvore": 2000, "arbusto": 800, "pedra": 200, "grama": 300, "flor": 500, "planta": 800,
}
## Tipos que o cenario precisa (D-101: arvores, arbustos, pedras, grama e flores).
const REQUIRED_KINDS: PackedStringArray = ["arvore", "arbusto", "pedra", "grama", "flor"]
const MIN_MODELS: int = 12
const MIN_TREES: int = 3
const MIN_ROCKS: int = 2
const MAX_MATERIALS: int = 4
## Altura do modelo no .glb (m): nada achatado nem gigante.
const MIN_HEIGHT: float = 0.05
const MAX_HEIGHT: float = 7.0
## Triangulos do .glb x manifesto.
const TRIS_TOL: float = 0.02


func _manifest() -> Dictionary:
	var m: Dictionary = Deco.manifest()
	if m.is_empty():
		fail_test("contrato: falta o manifesto %s (pipeline da natureza, D-101)" % Deco.NATURE_MANIFEST)
	return m


func _models() -> Array:
	var v: Variant = _manifest().get("models", [])
	if not (v is Array) or (v as Array).is_empty():
		fail_test("contrato: manifesto da natureza sem a lista \"models\"")
		return []
	return v


func test_manifesto_aponta_script_versionado_e_licenca() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var script: String = str(m.get("script", ""))
	assert_ne(script, "", "manifesto: campo \"script\" (caminho do script do pipeline, relativo a raiz)")
	if script != "":
		var full: String = Deco.repo_path(script)
		assert_true(FileAccess.file_exists(full), "assets sao codigo: o script %s precisa existir no repositorio" % script)
		if FileAccess.file_exists(full):
			var txt: String = FileAccess.get_file_as_string(full)
			assert_true(txt.contains("quaternius/nature"), "%s le art/vendor/quaternius/nature" % script)
			assert_true(txt.contains("manifest"), "%s escreve o manifesto" % script)
	assert_true((str(m.get("source_dir", "")).replace("\\", "/") + "/").contains(VENDOR_DIR), "source_dir em %s" % VENDOR_DIR)
	assert_true(str(m.get("license", "")).to_upper().contains("CC0"), "licenca CC0 no manifesto")
	# Um script PowerShell do harness roda o pipeline (como assets.ps1 roda o Blender).
	var found: bool = false
	var dir: DirAccess = DirAccess.open(Deco.repo_path("scripts"))
	if dir != null and script != "":
		for f: String in dir.get_files():
			if f.ends_with(".ps1") and FileAccess.get_file_as_string(Deco.repo_path("scripts".path_join(f))).contains(script.get_file()):
				found = true
	assert_true(found, "algum scripts/*.ps1 roda o pipeline (%s)" % script.get_file())


func test_modelos_vem_do_ultimate_nature_e_cobrem_os_tipos() -> void:
	var models: Array = _models()
	if models.is_empty():
		return
	assert_gte(models.size(), MIN_MODELS, "pelo menos %d modelos de natureza" % MIN_MODELS)
	var kinds: Dictionary = {}
	var names: Dictionary = {}
	for v: Variant in models:
		var e: Dictionary = v
		var name: String = str(e.get("name", ""))
		assert_false(names.has(name), "nome repetido no manifesto: %s" % name)
		names[name] = true
		var kind: String = str(e.get("kind", ""))
		assert_true(KIND_BUDGET.has(kind), "%s: tipo '%s' fora de %s" % [name, kind, KIND_BUDGET.keys()])
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		var src: String = str(e.get("source", "")).replace("\\", "/")
		assert_true(src.begins_with(VENDOR_DIR) and src.to_lower().ends_with(".fbx"),
			"%s: source '%s' deveria ser um FBX de %s (D-084)" % [name, src, VENDOR_DIR])
		assert_true(FileAccess.file_exists(Deco.repo_path(src)), "%s: o FBX de origem %s nao existe" % [name, src])
	for k: String in REQUIRED_KINDS:
		assert_true(kinds.has(k), "D-101 pede %s (tipos no manifesto: %s)" % [k, kinds])
	assert_gte(int(kinds.get("arvore", 0)), MIN_TREES, "variedade: >= %d arvores" % MIN_TREES)
	assert_gte(int(kinds.get("pedra", 0)), MIN_ROCKS, "variedade: >= %d pedras" % MIN_ROCKS)


func test_cada_glb_existe_e_cabe_no_orcamento() -> void:
	var models: Array = _models()
	for v: Variant in models:
		var e: Dictionary = v
		var name: String = str(e.get("name", ""))
		var kind: String = str(e.get("kind", ""))
		var file: String = str(e.get("file", ""))
		var path: String = Deco.NATURE_DIR.path_join(file)
		assert_eq(file.get_extension().to_lower(), "glb", "%s: arquivo .glb" % name)
		var budget: int = int(KIND_BUDGET.get(kind, 0))
		assert_lte(int(e.get("budget", {}).get("tris", 1 << 30)), budget, "%s: orcamento declarado acima do de %s" % [name, kind])
		assert_lte(int(e.get("tris", 1 << 30)), budget, "%s: manifesto diz %s triangulos (> %d de %s)" % [name, e.get("tris"), budget, kind])
		if not ResourceLoader.exists(path):
			fail_test("%s: falta %s (importado pelo Godot)" % [name, path])
			continue
		var ps: PackedScene = load(path) as PackedScene
		if ps == null:
			fail_test("%s: %s nao carregou como PackedScene" % [name, path])
			continue
		var inst: Node = ps.instantiate()
		var tris: int = Deco.scene_tris(inst)
		assert_gt(tris, 0, "%s: sem malha" % name)
		assert_lte(tris, budget, "%s: %d triangulos no .glb (> %d de %s)" % [name, tris, budget, kind])
		assert_almost_eq(float(tris), float(e.get("tris", -1)), maxf(2.0, float(tris) * TRIS_TOL),
			"%s: triangulos do .glb = manifesto" % name)
		var mats: Dictionary = {}
		var box: AABB = AABB()
		var first: bool = true
		for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh == null:
				continue
			for si: int in mi.mesh.get_surface_count():
				var mat: Material = mi.get_active_material(si)
				if mat != null:
					mats[mat] = true
			var b: AABB = _global_xf(inst, mi) * mi.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		assert_lte(mats.size(), MAX_MATERIALS, "%s: %d materiais (> %d)" % [name, mats.size(), MAX_MATERIALS])
		assert_between(box.size.y, MIN_HEIGHT, MAX_HEIGHT, "%s: altura %.2f m fora de [%.2f, %.1f]" % [name, box.size.y, MIN_HEIGHT, MAX_HEIGHT])
		inst.free()


func test_docs_arte_tem_o_orcamento_da_natureza() -> void:
	var txt: String = FileAccess.get_file_as_string(Deco.repo_path("docs/arte.md"))
	assert_true(txt.contains("D-101"), "docs/arte.md cita a D-101")
	assert_true(txt.contains("Natureza (Ultimate Nature"), "docs/arte.md: linha de orcamento 'Natureza (Ultimate Nature, D-101)'")


static func _global_xf(root: Node, n: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var p: Node = n
	while p != null and p != root.get_parent() and p is Node3D:
		xf = (p as Node3D).transform * xf
		if p == root:
			break
		p = p.get_parent()
	return xf
