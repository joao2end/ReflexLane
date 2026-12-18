extends "res://tests/_support/contract_test.gd"
## D-154: rochas e penhascos realistas. Os modelos low-poly de pedra do mundo aberto (Kenney
## rock_*/stone_*/cliff_* e Quaternius Rock_*/Rock_Moss_*) dao lugar a rochas escaneadas do Poly Haven
## (CC0, ja baixadas em art/vendor/polyhaven/models), reduzidas ao orcamento por um pipeline do Blender
## (assets sao codigo) com o normal assado do original, base centrada, e exportadas para
## game/assets/rochas_realistas/ com manifest.json. Rocha, borda_rocha (penhascos), as pedras do
## canteiro e as pedras decorativas usam so elas; a cor vem do shader das rochas da D-151 (Rock Wall,
## Marble, Aerial) misturado com o albedo escaneado de cada modelo, para casar com o chao e com os
## penhascos do relevo. Mantem as regras da D-119 (pegada fora do andavel, cobertura, chao do relevo,
## camera) e os orcamentos (D-002). Contrato: tests/CONTRATO_rochas_d154.md.

const Obs = preload("res://tests/_support/obstaculos.gd")
const Tex = preload("res://tests/_support/texturas_d151.gd")
const Deco = preload("res://tests/_support/decoracao.gd")

# --- pipeline e manifesto ------------------------------------------------------------------------
const PIPELINE: String = "art/blender/rochas_realistas.py"
const VENDOR: String = "art/vendor/polyhaven/models"
const DIR: String = "res://assets/rochas_realistas"
const MANIFEST: String = "res://assets/rochas_realistas/manifest.json"
const ID_RE: String = "^rr_[a-z0-9_]+$"
## Modelos do Poly Haven ja baixados que servem de rocha (pedido do gerente; arvores e plantas sao da D-152).
const ROCK_SOURCES: PackedStringArray = ["rock_07", "rock_09", "rock_face_01", "rock_face_02", "boulder_01",
	"namaqualand_boulders_01", "namaqualand_rocks_01", "namaqualand_stones_01", "stone_01",
	"rock_moss_set_01", "rock_moss_set_02"]
## Paredes de rocha: obrigatorias como penhasco (borda_rocha).
const CLIFF_SOURCES: PackedStringArray = ["rock_face_01", "rock_face_02"]
const MOSS_SOURCES: PackedStringArray = ["rock_moss_set_01", "rock_moss_set_02"]
const MIN_MODELS: int = 10
const MIN_SOURCES: int = 7
## Tipos do manifesto e orcamento de triangulos por modelo (depois da reducao) e altura nominal (m, antes da
## escala da instancia). "pedra" = pedrinhas/pedregulhos de decoracao e do canteiro.
const KINDS: PackedStringArray = ["rocha", "penhasco", "pedra"]
const TRIS: Dictionary = {"rocha": Vector2i(400, 2500), "penhasco": Vector2i(800, 3000), "pedra": Vector2i(150, 500)}
const HEIGHT: Dictionary = {"rocha": Vector2(0.6, 3.5), "penhasco": Vector2(2.0, 8.0), "pedra": Vector2(0.12, 0.9)}
const MIN_KIND: Dictionary = {"rocha": 4, "penhasco": 3, "pedra": 3}
## O original tem pelo menos isto vezes os triangulos do reduzido (senao nao houve reducao).
const MIN_REDUCTION: float = 4.0
const TRIS_TOL: float = 0.02
const SIZE_TOL: float = 0.03
## Base centrada: menor y entre -BASE_SINK x altura (pode afundar um pouco) e +BASE_EPS; centro XZ da
## caixa a <= CENTER_TOL x o maior lado da pegada da origem.
const BASE_SINK: float = 0.15
const BASE_EPS: float = 0.01
const CENTER_TOL: float = 0.1
## Normal assado: detalhe (desvio de R e G) e diferente do normal original do Poly Haven (que e do layout
## de UV do original; copiar nao vale).
const NORMAL_DETAIL_MIN: float = 0.03
const NORMAL_DIFF_MIN: float = 0.02
const CMP_SIZE: int = 128

# --- dados ---------------------------------------------------------------------------------------
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const PARAMS: String = "res://data/rochas_realistas.tres"
const PARAMS_SCRIPT: String = "res://src/core/realistic_rocks_params.gd"
const SCAN_MIX: Vector2 = Vector2(0.2, 0.5)
const MOSS_MIX: Vector2 = Vector2(0.5, 0.85)
const AO_STRENGTH: Vector2 = Vector2(0.3, 1.0)
const SCAN_NORMAL: Vector2 = Vector2(0.5, 2.0)
## Ids de pedra que saem do mundo aberto (fora ruinas, pontes e vaus, que sao da D-153).
const OLD_ROCK_RE: String = "^(rock_|stone_|cliff_|Rock_)"
## Regras de decoracao que continuam com a D-119/D-153 (ruinas e travessias).
const KEEP_RULES: PackedStringArray = ["ruinas", "ponte", "vau"]

# --- mundo ---------------------------------------------------------------------------------------
const GEO_SEEDS: Array[int] = [7001, 7002, 7003, 7004]
const VARIETY_SEEDS: Array[int] = [7001, 7002, 7003, 7004, 7005, 7006]
const USED_MIN: Dictionary = {"rocha": 5, "borda_rocha": 3, "deco": 3}
const ROCK_SOURCES_USED_MIN: int = 4
const MAX_SHARE: float = 0.45
const SCALE_SPREAD: float = 1.5
const YAW_BINS_MIN: int = 9
## Assentado: a base (y do item) fica a <= FLOAT_TOL acima do chao mais baixo sob a pegada encolhida
## a FOOT_FRAC (rocha nao flutua em declive); vale em >= SEATED_MIN das rochas.
const FLOAT_TOL: float = 0.3
const FOOT_FRAC: float = 0.5
const SEATED_MIN: float = 0.95
## Pedra decorativa sobre chao andavel so se for baixa (pedrinha), para nada parecer obstaculo onde se anda.
const DECO_WALK_MAX_H: float = 0.6
const EDGE_TOL: float = 0.3
const SAMPLE: float = 0.5

# --- modo ----------------------------------------------------------------------------------------
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const MODE_SEEDS: Array[int] = [1001, 7001, 7002]
const ROCK_SHADER: String = "res://src/core/rocha_textura.gdshader"
## Orcamento so das rochas escaneadas (dentro dos limites travados da D-119: Arena3D <= 120.000 e
## Decoracao3D <= 150.000 triangulos, <= 64 e <= 48 draws na tela). Medido no main 42c5a36 (rochas do
## Kenney/Quaternius): ~35-45 mil no Arena3D e ~5 mil na Decoracao3D; o resto fica para a vegetacao.
const ARENA_ROCK_TRIS: int = 60000
const DECO_ROCK_TRIS: int = 20000

# --- cor (espelho RockTexture, mesma formula do shader) ------------------------------------------
const MIRROR: String = "res://src/core/rock_texture.gd"
const SAMPLES_PER_MODEL: int = 160
## Faixas da D-151 (albedo sRGB antes da luz): luma media, p99, saturacao, razao rocha/chao.
const ROCK_LUMA: Vector2 = Vector2(0.15, 0.42)
const ROCK_P99_MAX: float = 0.60
const ROCK_SAT_MAX: float = 0.25
const MOSS_SAT_MAX: float = 0.35
const GROUND_RATIO: Vector2 = Vector2(0.6, 1.8)
## O albedo escaneado conta: no mesmo ponto do mundo, trocar so o UV muda a luma (desvio >= isto).
const SCAN_STD_MIN: float = 0.01
## O shader da D-151 conta: o mesmo UV em pontos do mundo distantes muda a luma (media |dif| >= isto).
const WORLD_DIFF_MIN: float = 0.005
## Musgo continua verde nos modelos com musgo.
const MOSS_GREEN_FRAC: float = 0.08
const GREEN_HUE: Vector2 = Vector2(0.17, 0.42)
const GREEN_SAT: float = 0.10

var _worlds: Dictionary = {}
var _modes: Dictionary = {}


# === helpers =====================================================================================

func _manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		fail_test("D-154: falta %s (manifesto das rochas escaneadas)" % MANIFEST)
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not (d is Dictionary):
		fail_test("D-154: %s nao e um objeto JSON" % MANIFEST)
		return {}
	return d


func _entries(m: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for v: Variant in m.get("models", []):
		if v is Dictionary and str((v as Dictionary).get("name", "")) != "":
			out[str((v as Dictionary)["name"])] = v
	return out


static func _re(pat: String) -> RegEx:
	var r: RegEx = RegEx.new()
	r.compile(pat)
	return r


func _rules() -> Resource:
	if not ResourceLoader.exists(RULES_DATA):
		fail_test("contrato: falta %s" % RULES_DATA)
		return null
	return load(RULES_DATA)


func _world(seed: int) -> Dictionary:
	if _worlds.has(seed):
		return _worlds[seed]
	var err: Array = []
	var w: Dictionary = Obs.world(seed, err)
	if w.is_empty():
		fail_test("\n".join(PackedStringArray(err)) if not err.is_empty() else "contrato: mundo da semente %d vazio" % seed)
	_worlds[seed] = w
	return w


## Itens de pedra do mundo: blocos rocha/borda_rocha/canteiro (so os de pedra no canteiro) e decoracao
## fora das ruinas e travessias. [{it, cat}] com cat = "rocha" | "borda_rocha" | "canteiro" | "deco".
func _rock_items(w: Dictionary, entries: Dictionary) -> Array:
	var old: RegEx = _re(OLD_ROCK_RE)
	var out: Array = []
	for v: Variant in w.get("blockers", []):
		var it: Dictionary = v
		var rule: String = str(it.get("rule", ""))
		var id: String = str(it.get("m", ""))
		if rule == "rocha" or rule == "borda_rocha":
			out.append({"it": it, "cat": rule})
		elif rule == "canteiro" and (entries.has(id) or old.search(id) != null):
			out.append({"it": it, "cat": "canteiro"})
	for v: Variant in w.get("items", []):
		var it: Dictionary = v
		if KEEP_RULES.has(str(it.get("rule", ""))):
			continue
		var id: String = str(it.get("m", ""))
		if entries.has(id) or old.search(id) != null:
			out.append({"it": it, "cat": "deco"})
	return out


## Modo montado (semente) e dados medidos; os nos saem com o teste.
func _mode(seed: int) -> Node:
	var m: Node = spawn_mode(SCENE, {"level": "facil", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": seed})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await wait_physics_frames(3)
	return m


func _mirror() -> GDScript:
	var s: GDScript = need_script(MIRROR)
	if s == null or not need_method(s, "scanned_albedo"):
		return null
	return s


## Amostras de um modelo: [{p, n, uv}] (centroides dos maiores triangulos, espaco local da malha).
func _model_samples(id: String, lib: TerrainLibrary) -> Array:
	var out: Array = []
	var mesh: ArrayMesh = DecorationBuilder.model_mesh(id, lib)
	if mesh == null:
		return out
	var tris: Array = []
	for si: int in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if arr[Mesh.ARRAY_TEX_UV] == null:
			continue
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n_tri: int = (idx.size() if not idx.is_empty() else vs.size()) / 3
		for t: int in n_tri:
			var i0: int = idx[t * 3] if not idx.is_empty() else t * 3
			var i1: int = idx[t * 3 + 1] if not idx.is_empty() else t * 3 + 1
			var i2: int = idx[t * 3 + 2] if not idx.is_empty() else t * 3 + 2
			var cr: Vector3 = (vs[i1] - vs[i0]).cross(vs[i2] - vs[i0])
			if cr.length() < 1e-6:
				continue
			tris.append([(vs[i0] + vs[i1] + vs[i2]) / 3.0, cr.normalized(), (uvs[i0] + uvs[i1] + uvs[i2]) / 3.0, cr.length()])
	tris.sort_custom(func(a: Array, b: Array) -> bool: return float(a[3]) > float(b[3]))
	var stride: int = maxi(1, tris.size() / SAMPLES_PER_MODEL)
	for k: int in range(0, tris.size(), stride):
		var t: Array = tris[k]
		out.append({"p": t[0], "n": t[1], "uv": t[2]})
		if out.size() >= SAMPLES_PER_MODEL:
			break
	return out


func _image_of(path: String) -> Image:
	var abs_path: String = ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
	if not FileAccess.file_exists(abs_path):
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(abs_path)
	var img: Image = Image.new()
	var low: String = abs_path.to_lower().trim_suffix("_")
	var err: int = img.load_png_from_buffer(bytes) if low.ends_with(".png") else img.load_jpg_from_buffer(bytes)
	if err != OK:
		return null
	img.convert(Image.FORMAT_RGB8)
	img.resize(CMP_SIZE, CMP_SIZE, Image.INTERPOLATE_BILINEAR)
	return img


# === pipeline (assets sao codigo) =================================================================

func test_pipeline_no_blender_reduz_e_assa_o_normal() -> void:
	var path: String = Deco.repo_path(PIPELINE)
	if not FileAccess.file_exists(path):
		fail_test("D-154: falta %s (assets sao codigo: o script importa, reduz, assa o normal e exporta)" % PIPELINE)
		return
	var code: String = FileAccess.get_file_as_string(path)
	assert_string_contains(code, VENDOR, "D-154: o pipeline le os modelos ja baixados em %s (nada de download)" % VENDOR)
	assert_string_contains(code, "rochas_realistas", "D-154: o pipeline exporta para game/assets/rochas_realistas")
	assert_string_contains(code, "DECIMATE", "D-154: reducao de triangulos com o modificador Decimate do Blender")
	assert_true(code.contains("bake(") or code.contains("bake_type"), "D-154: o normal map e assado do original no reduzido (bpy.ops.object.bake)")
	assert_string_contains(code, "NORMAL", "D-154: bake do tipo NORMAL (selected-to-active, do original para o reduzido)")
	assert_string_contains(code, "manifest.json", "D-154: o pipeline escreve o manifest.json")


# === manifesto e modelos exportados ================================================================

func test_manifesto_das_rochas_escaneadas() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	assert_eq(str(m.get("script", "")), PIPELINE, "manifesto: script = %s" % PIPELINE)
	assert_eq(str(m.get("source_dir", "")), VENDOR, "manifesto: source_dir = %s" % VENDOR)
	var lic: String = str(m.get("license", ""))
	assert_string_contains(lic, "CC0", "manifesto: licenca CC0")
	assert_string_contains(lic.to_lower(), "poly haven", "manifesto: licenca cita o Poly Haven")
	var entries: Dictionary = _entries(m)
	assert_gte(entries.size(), MIN_MODELS, "D-154: >= %d rochas escaneadas no manifesto" % MIN_MODELS)
	var id_re: RegEx = _re(ID_RE)
	var sources: Dictionary = {}
	var per_kind: Dictionary = {}
	var problems: PackedStringArray = []
	for id: String in entries:
		var e: Dictionary = entries[id]
		if id_re.search(id) == null:
			problems.append("%s: id fora de %s (prefixo rr_, nao colide com os ids do Kenney/Quaternius)" % [id, ID_RE])
		for key: String in ["file", "source", "author", "url", "kind", "tris", "tris_original", "height", "footprint", "surfaces", "textures", "moss"]:
			if not e.has(key):
				problems.append("%s: manifesto sem \"%s\"" % [id, key])
		var src: String = str(e.get("source", ""))
		if not ROCK_SOURCES.has(src):
			problems.append("%s: source '%s' nao e um dos modelos de rocha baixados %s" % [id, src, ROCK_SOURCES])
			continue
		sources[src] = true
		if not DirAccess.dir_exists_absolute(Deco.repo_path(VENDOR.path_join(src))):
			problems.append("%s: origem %s/%s nao existe" % [id, VENDOR, src])
		if str(e.get("url", "")) != "https://polyhaven.com/a/%s" % src:
			problems.append("%s: url = https://polyhaven.com/a/%s" % [id, src])
		var lic_txt: String = FileAccess.get_file_as_string(Deco.repo_path(VENDOR.path_join(src).path_join("LICENSE.txt")))
		if str(e.get("author", "")) == "" or not lic_txt.contains(str(e.get("author", "@"))):
			problems.append("%s: autor '%s' nao bate com o LICENSE.txt de %s" % [id, e.get("author", ""), src])
		if str(e.get("file", "")) != id + ".glb":
			problems.append("%s: file = %s.glb" % [id, id])
		var kind: String = str(e.get("kind", ""))
		if not KINDS.has(kind):
			problems.append("%s: kind '%s' fora de %s" % [id, kind, KINDS])
			continue
		per_kind[kind] = int(per_kind.get(kind, 0)) + 1
		var tr: Vector2i = TRIS[kind]
		var t: int = int(e.get("tris", 0))
		if t < tr.x or t > tr.y:
			problems.append("%s (%s): %d triangulos fora de [%d, %d] (D-002)" % [id, kind, t, tr.x, tr.y])
		if float(e.get("tris_original", 0)) < float(t) * MIN_REDUCTION:
			problems.append("%s: tris_original %s < %.0fx os %d reduzidos (o original escaneado tem dezenas de milhares)" % [id, e.get("tris_original", 0), MIN_REDUCTION, t])
		var hr: Vector2 = HEIGHT[kind]
		if float(e.get("height", 0.0)) < hr.x or float(e.get("height", 0.0)) > hr.y:
			problems.append("%s (%s): altura nominal %.2f m fora de [%.2f, %.2f]" % [id, kind, float(e.get("height", 0.0)), hr.x, hr.y])
		if int(e.get("surfaces", 0)) != 1:
			problems.append("%s: %d superficies (1 material = 1 draw por MultiMesh)" % [id, int(e.get("surfaces", 0))])
		if bool(e.get("moss", false)) != MOSS_SOURCES.has(src):
			problems.append("%s: moss = %s (so os rock_moss_set_* tem musgo)" % [id, MOSS_SOURCES.has(src)])
		var fp: Variant = e.get("footprint", [])
		if not (fp is Array) or (fp as Array).size() != 2 or float((fp as Array)[0]) <= 0.0 or float((fp as Array)[1]) <= 0.0:
			problems.append("%s: footprint = [largura x, profundidade z] em m" % id)
		var tex: Variant = e.get("textures", {})
		if not (tex is Dictionary) or not (tex as Dictionary).has("albedo") or not (tex as Dictionary).has("normal") \
				or not ((tex as Dictionary).has("roughness") or (tex as Dictionary).has("arm")):
			problems.append("%s: textures = {albedo, normal, roughness|arm}" % id)
	assert_gte(sources.size(), MIN_SOURCES, "D-154: >= %d modelos do Poly Haven diferentes (tem %s)" % [MIN_SOURCES, sources.keys()])
	for src: String in CLIFF_SOURCES + PackedStringArray(["boulder_01"]):
		assert_true(sources.has(src), "D-154: '%s' entra no manifesto" % src)
	assert_true(sources.has(MOSS_SOURCES[0]) or sources.has(MOSS_SOURCES[1]), "D-154: pelo menos um rock_moss_set (rochas com musgo)")
	for kind: String in MIN_KIND:
		assert_gte(int(per_kind.get(kind, 0)), int(MIN_KIND[kind]), "D-154: >= %d modelos do tipo '%s'" % [MIN_KIND[kind], kind])
	var cliffs_from_faces: int = 0
	for id: String in entries:
		var e2: Dictionary = entries[id]
		if str(e2.get("kind", "")) == "penhasco" and CLIFF_SOURCES.has(str(e2.get("source", ""))):
			cliffs_from_faces += 1
	assert_gte(cliffs_from_faces, 2, "D-154: rock_face_01 e rock_face_02 viram penhascos (kind penhasco)")
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 16)))


func test_modelos_reduzidos_com_base_centrada_e_material_fosco() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var entries: Dictionary = _entries(m)
	assert_gt(entries.size(), 0, "manifesto com modelos")
	var problems: PackedStringArray = []
	for id: String in entries:
		var e: Dictionary = entries[id]
		var path: String = DIR.path_join(id + ".glb")
		if not ResourceLoader.exists(path):
			problems.append("%s: falta %s" % [id, path])
			continue
		var ps: PackedScene = load(path) as PackedScene
		var baked: Dictionary = TerrainBuilder.bake(ps)
		var mesh: ArrayMesh = baked["mesh"] as ArrayMesh
		if mesh == null:
			problems.append("%s: .glb sem malha" % id)
			continue
		if mesh.get_surface_count() != 1:
			problems.append("%s: %d superficies no .glb (1)" % [id, mesh.get_surface_count()])
		var t: int = Deco.mesh_tris(mesh)
		if absf(float(t) - float(e.get("tris", 0))) > float(e.get("tris", 0)) * TRIS_TOL + 1.0:
			problems.append("%s: .glb com %d triangulos, manifesto diz %s" % [id, t, e.get("tris", 0)])
		var bb: AABB = mesh.get_aabb()
		var h: float = bb.end.y
		if absf(h - float(e.get("height", 0.0))) > maxf(float(e.get("height", 0.0)), 0.01) * SIZE_TOL:
			problems.append("%s: altura %.2f no .glb, manifesto %.2f" % [id, h, float(e.get("height", 0.0))])
		if bb.position.y < -BASE_SINK * h or bb.position.y > BASE_EPS:
			problems.append("%s: base em y = %.3f (base em 0, afundada no maximo %.0f%% da altura; nunca flutuando)" % [id, bb.position.y, BASE_SINK * 100.0])
		var fp: Array = e.get("footprint", [0.0, 0.0]) if e.get("footprint", null) is Array else [0.0, 0.0]
		if fp.size() == 2 and (absf(bb.size.x - float(fp[0])) > float(fp[0]) * SIZE_TOL + 0.01 or absf(bb.size.z - float(fp[1])) > float(fp[1]) * SIZE_TOL + 0.01):
			problems.append("%s: pegada %.2f x %.2f no .glb, manifesto %s" % [id, bb.size.x, bb.size.z, fp])
		var c: Vector3 = bb.get_center()
		if Vector2(c.x, c.z).length() > CENTER_TOL * maxf(bb.size.x, bb.size.z):
			problems.append("%s: centro da pegada em (%.2f, %.2f), longe da origem (base centrada)" % [id, c.x, c.z])
		if mesh.get_surface_count() == 0:
			continue
		var arr: Array = mesh.surface_get_arrays(0)
		if arr[Mesh.ARRAY_TEX_UV] == null:
			problems.append("%s: sem UV (o normal assado e o albedo escaneado precisam de UV)" % id)
		var mat: BaseMaterial3D = mesh.surface_get_material(0) as BaseMaterial3D
		if mat == null:
			problems.append("%s: superficie sem StandardMaterial3D no .glb" % id)
			continue
		if Obs.family(mat.resource_name) != "pedra":
			problems.append("%s: material '%s' (nome com rock/stone e sem moss/leaf: familia pedra da D-119/D-151)" % [id, mat.resource_name])
		if mat.albedo_texture == null:
			problems.append("%s: material sem textura de cor (albedo escaneado)" % id)
		if not mat.normal_enabled or mat.normal_texture == null:
			problems.append("%s: material sem o normal map assado" % id)
		if mat.metallic > Obs.MAX_METALLIC or mat.roughness < Obs.MIN_ROUGHNESS:
			problems.append("%s: fosco (metallic %.2f <= %.2f, roughness %.2f >= %.2f)" % [id, mat.metallic, Obs.MAX_METALLIC, mat.roughness, Obs.MIN_ROUGHNESS])
		if mat.emission_enabled:
			problems.append("%s: emissivo (nada brilha no cenario, D-119)" % id)
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 16)))


func test_texturas_assadas_importadas_e_diferentes_do_original() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var entries: Dictionary = _entries(m)
	var problems: PackedStringArray = []
	var checked: int = 0
	for id: String in entries:
		var e: Dictionary = entries[id]
		var tex: Dictionary = e.get("textures", {}) if e.get("textures", null) is Dictionary else {}
		for kind: String in tex:
			var p: String = str(tex[kind])
			if not p.begins_with(DIR + "/"):
				problems.append("%s: textura %s fora de %s" % [id, p, DIR])
				continue
			for pr: String in Tex.import_problems(p, kind == "normal"):
				problems.append("%s: %s" % [id, pr])
		if not tex.has("normal"):
			continue
		var baked: Image = _image_of(str(tex["normal"]))
		var src: String = str(e.get("source", ""))
		var orig: Image = _image_of(Deco.repo_path(VENDOR.path_join(src).path_join("textures").path_join(src + "_nor_gl_1k.jpg_")))
		if baked == null:
			problems.append("%s: normal %s nao abre como imagem" % [id, tex["normal"]])
			continue
		checked += 1
		var rs: PackedFloat32Array = PackedFloat32Array()
		var gs: PackedFloat32Array = PackedFloat32Array()
		var diff: float = 0.0
		for y: int in CMP_SIZE:
			for x: int in CMP_SIZE:
				var c: Color = baked.get_pixel(x, y)
				rs.append(c.r)
				gs.append(c.g)
				if orig != null:
					var o: Color = orig.get_pixel(x, y)
					diff += (absf(c.r - o.r) + absf(c.g - o.g) + absf(c.b - o.b)) / 3.0
		diff /= float(CMP_SIZE * CMP_SIZE)
		if (Tex.std(rs) + Tex.std(gs)) * 0.5 < NORMAL_DETAIL_MIN:
			problems.append("%s: normal assado liso (desvio %.3f < %.2f): o detalhe do original some" % [id, (Tex.std(rs) + Tex.std(gs)) * 0.5, NORMAL_DETAIL_MIN])
		if orig != null and diff < NORMAL_DIFF_MIN:
			problems.append("%s: normal igual ao do Poly Haven (dif. %.3f): precisa ser assado do original no reduzido" % [id, diff])
	assert_gt(checked, 0, "D-154: normais assados conferidos")
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 16)))


func test_credito_cc0_das_rochas_escaneadas() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var text: String = Tex.credit_text(DIR)
	var global: String = FileAccess.get_file_as_string("res://assets/CREDITOS.md") if FileAccess.file_exists("res://assets/CREDITOS.md") else ""
	assert_string_contains(text, "CC0", "%s/CREDITOS.md com a licenca CC0" % DIR)
	var seen: Dictionary = {}
	for id: String in _entries(m):
		var e: Dictionary = _entries(m)[id]
		var src: String = str(e.get("source", ""))
		if seen.has(src):
			continue
		seen[src] = true
		assert_string_contains(text, "polyhaven.com/a/%s" % src, "credito de %s com o link" % src)
		assert_string_contains(text, str(e.get("author", "?")), "credito de %s com o autor" % src)
		assert_string_contains(global, src, "res://assets/CREDITOS.md lista %s" % src)


# === dados: tipos do mundo so com rochas escaneadas ================================================

func test_dados_rocha_penhasco_e_pedras_so_escaneadas() -> void:
	var r: Resource = _rules()
	var m: Dictionary = _manifest()
	if r == null or m.is_empty():
		return
	var entries: Dictionary = _entries(m)
	var bm: Dictionary = r.get("blocker_models")
	var problems: PackedStringArray = []
	var want: Dictionary = {"rocha": ["rocha", "pedra"], "borda_rocha": ["penhasco"]}
	for key: String in want:
		var ids: PackedStringArray = PackedStringArray(bm.get(key, PackedStringArray()))
		var srcs: Dictionary = {}
		var moss: bool = false
		for id: String in ids:
			if not entries.has(id):
				problems.append("blocker_models['%s']: '%s' nao e rocha escaneada (manifesto de %s)" % [key, id, DIR])
				continue
			var e: Dictionary = entries[id]
			srcs[str(e.get("source", ""))] = true
			moss = moss or bool(e.get("moss", false))
			if not (want[key] as Array).has(str(e.get("kind", ""))):
				problems.append("blocker_models['%s']: '%s' e do tipo '%s' (esperado %s)" % [key, id, e.get("kind", ""), want[key]])
		var need: int = 5 if key == "rocha" else 3
		if ids.size() < need:
			problems.append("blocker_models['%s']: >= %d modelos (tem %d)" % [key, need, ids.size()])
		if key == "rocha" and srcs.size() < ROCK_SOURCES_USED_MIN:
			problems.append("blocker_models['rocha']: >= %d modelos do Poly Haven diferentes (tem %s)" % [ROCK_SOURCES_USED_MIN, srcs.keys()])
		if key == "rocha" and not moss:
			problems.append("blocker_models['rocha']: alguma rocha com musgo (rock_moss_set)")
	var old: RegEx = _re(OLD_ROCK_RE)
	for id: String in PackedStringArray(bm.get("canteiro", PackedStringArray())):
		if old.search(id) != null:
			problems.append("blocker_models['canteiro']: '%s' (as pedras do canteiro viram rochas escaneadas)" % id)
	for ru: Resource in r.get("world_rules"):
		if ru == null or KEEP_RULES.has(str(ru.get("id"))):
			continue
		for id: String in PackedStringArray(ru.get("assets")):
			if old.search(id) != null:
				problems.append("regra '%s': '%s' (pedra do Kenney/Quaternius; use uma rocha escaneada rr_*)" % [ru.get("id"), id])
			elif entries.has(id) and str((entries[id] as Dictionary).get("kind", "")) == "penhasco":
				problems.append("regra '%s': '%s' e penhasco (decoracao usa pedra ou rocha)" % [ru.get("id"), id])
	var lib: Resource = load(LIBRARY) if ResourceLoader.exists(LIBRARY) else null
	for id: String in entries:
		var used: bool = false
		for key: String in bm:
			used = used or PackedStringArray(bm[key]).has(id)
		if not used:
			continue
		var mesh: ArrayMesh = DecorationBuilder.model_mesh(id, lib as TerrainLibrary)
		if mesh == null:
			problems.append("'%s': DecorationBuilder.model_mesh nao acha o modelo (MODEL_DIRS com %s)" % [id, DIR])
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 16)))


func test_parametros_do_material_em_dados() -> void:
	if not ResourceLoader.exists(PARAMS):
		fail_test("D-154: falta %s (mistura do albedo escaneado com o shader da D-151 em dados)" % PARAMS)
		return
	var p: Resource = load(PARAMS)
	if p == null or p.get_script() == null or (p.get_script() as Script).resource_path != PARAMS_SCRIPT:
		fail_test("D-154: %s usa o script %s" % [PARAMS, PARAMS_SCRIPT])
		return
	assert_between(num(p, "scan_albedo_mix"), SCAN_MIX.x, SCAN_MIX.y, "scan_albedo_mix: peso do albedo escaneado sobre a cor da D-151")
	assert_between(num(p, "moss_albedo_mix"), MOSS_MIX.x, MOSS_MIX.y, "moss_albedo_mix: nas rochas com musgo o albedo escaneado pesa mais (o musgo aparece)")
	assert_between(num(p, "scan_ao_strength"), AO_STRENGTH.x, AO_STRENGTH.y, "scan_ao_strength: oclusao assada escurece as frestas")
	assert_between(num(p, "scan_normal_strength"), SCAN_NORMAL.x, SCAN_NORMAL.y, "scan_normal_strength: forca do normal assado")


# === mundo gerado ===================================================================================

func test_mundo_aberto_so_com_rochas_escaneadas_variadas() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var entries: Dictionary = _entries(m)
	var used: Dictionary = {"rocha": {}, "borda_rocha": {}, "deco": {}}
	var counts: Dictionary = {}
	var rock_srcs: Dictionary = {}
	var scales: Array[float] = []
	var yaw_bins: Dictionary = {}
	var rock_total: int = 0
	var problems: PackedStringArray = []
	for s: int in VARIETY_SEEDS:
		var w: Dictionary = _world(s)
		if w.is_empty():
			return
		for v: Variant in _rock_items(w, entries):
			var it: Dictionary = (v as Dictionary)["it"]
			var cat: String = (v as Dictionary)["cat"]
			var id: String = str(it.get("m", ""))
			if not entries.has(id):
				if problems.size() < 12:
					problems.append("semente %d: %s '%s' em (%.0f, %.0f) nao e rocha escaneada" % [s, cat, id, float(it.get("x", 0.0)), float(it.get("z", 0.0))])
				continue
			if used.has(cat):
				(used[cat] as Dictionary)[id] = true
			if cat == "rocha":
				rock_total += 1
				counts[id] = int(counts.get(id, 0)) + 1
				rock_srcs[str((entries[id] as Dictionary).get("source", ""))] = true
				scales.append(float(it.get("scale", 1.0)))
				yaw_bins[int(fposmod(float(it.get("rot", 0.0)), 360.0) / 30.0)] = true
	assert_eq(problems.size(), 0, "D-154: nenhum rock_*/stone_*/cliff_* do Kenney nem Rock_* da Quaternius no mundo aberto (fora ruinas, pontes e vaus):\n" + "\n".join(problems))
	for cat: String in USED_MIN:
		assert_gte((used[cat] as Dictionary).size(), int(USED_MIN[cat]), "D-154: '%s' com >= %d rochas escaneadas diferentes nas sementes (tem %s)" % [cat, USED_MIN[cat], (used[cat] as Dictionary).keys()])
	assert_gte(rock_srcs.size(), ROCK_SOURCES_USED_MIN, "D-154: afloramentos com >= %d modelos do Poly Haven diferentes" % ROCK_SOURCES_USED_MIN)
	if rock_total > 0:
		for id: String in counts:
			assert_lte(float(counts[id]) / float(rock_total), MAX_SHARE, "D-154: '%s' em %.0f%% das rochas (<= %.0f%%; variedade)" % [id, 100.0 * float(counts[id]) / float(rock_total), MAX_SHARE * 100.0])
		scales.sort()
		assert_gte(scales[scales.size() - 1] / maxf(scales[0], 0.001), SCALE_SPREAD, "D-154: escala das rochas varia (max/min >= %.1f)" % SCALE_SPREAD)
		assert_gte(yaw_bins.size(), YAW_BINS_MIN, "D-154: giro das rochas em >= %d faixas de 30 graus" % YAW_BINS_MIN)
	else:
		fail_test("D-154: nenhum bloco 'rocha' com rocha escaneada")


func test_rochas_assentadas_sem_flutuar_nem_ocupar_o_andavel() -> void:
	var m: Dictionary = _manifest()
	if m.is_empty():
		return
	var entries: Dictionary = _entries(m)
	var total: int = 0
	var seated: int = 0
	var float_ex: PackedStringArray = []
	var walk_bad: PackedStringArray = []
	for s: int in GEO_SEEDS:
		var w: Dictionary = _world(s)
		if w.is_empty():
			return
		var map: Object = w["map"]
		for v: Variant in _rock_items(w, entries):
			var it: Dictionary = (v as Dictionary)["it"]
			var cat: String = (v as Dictionary)["cat"]
			var id: String = str(it.get("m", ""))
			if not entries.has(id):
				continue
			var b: Dictionary = Obs.box(id)
			if not bool(b["ok"]):
				continue
			var aabb: AABB = b["aabb"]
			# Assentado: chao mais baixo sob a pegada encolhida a FOOT_FRAC.
			var xf: Transform3D = DecorationBuilder.item_transform(it)
			var lo: float = INF
			for i: int in 3:
				for j: int in 3:
					var lp: Vector3 = aabb.get_center() + Vector3((float(i) - 1.0) * aabb.size.x * FOOT_FRAC * 0.5, 0.0, (float(j) - 1.0) * aabb.size.z * FOOT_FRAC * 0.5)
					var wp: Vector3 = xf * Vector3(lp.x, 0.0, lp.z)
					lo = minf(lo, float(map.call(&"get_ground_height", wp.x, wp.z)))
			total += 1
			var base: float = float(it.get("y", 0.0)) + aabb.position.y * float(it.get("scale", 1.0))
			if base <= lo + FLOAT_TOL:
				seated += 1
			elif float_ex.size() < 5:
				float_ex.append("semente %d: '%s' (%s) base %.2f, chao %.2f" % [s, id, cat, base, lo])
			# Pedra decorativa alta nao fica sobre o andavel (parece obstaculo e nao e).
			if cat == "deco" and Obs.height_of(it, aabb) > DECO_WALK_MAX_H:
				var r: Rect2 = Obs.bounds_xz(it, aabb)
				var x: float = r.position.x + SAMPLE * 0.5
				var hit: bool = false
				while x < r.end.x and not hit:
					var z: float = r.position.y + SAMPLE * 0.5
					while z < r.end.y and not hit:
						if Obs.in_footprint(it, aabb, Vector2(x, z), EDGE_TOL) and bool(map.call(&"is_walkable", x, z)):
							hit = true
							if walk_bad.size() < 6:
								walk_bad.append("semente %d: '%s' (%.2f m) sobre o andavel em (%.1f, %.1f)" % [s, id, Obs.height_of(it, aabb), x, z])
						z += SAMPLE
					x += SAMPLE
	assert_gt(total, 0, "D-154: rochas escaneadas no mundo")
	if total > 0:
		assert_gte(float(seated) / float(total), SEATED_MIN, "D-154: >= %.0f%% das rochas assentadas (base <= chao mais baixo sob a pegada + %.1f m); %d de %d. Ex.:\n%s" % [SEATED_MIN * 100.0, FLOAT_TOL, seated, total, "\n".join(float_ex)])
	assert_eq(walk_bad.size(), 0, "D-154: pedra decorativa com mais de %.1f m sobre chao andavel:\n%s" % [DECO_WALK_MAX_H, "\n".join(walk_bad)])


# === modo: material, MultiMesh e orcamento ==========================================================

func test_modo_desenha_as_rochas_com_o_shader_e_no_orcamento() -> void:
	var mf: Dictionary = _manifest()
	var r: Resource = _rules()
	if mf.is_empty() or r == null:
		return
	var entries: Dictionary = _entries(mf)
	var keep: Dictionary = {}
	var bm: Dictionary = r.get("blocker_models")
	for id: String in PackedStringArray(bm.get("ruina", PackedStringArray())) + PackedStringArray(r.get("bridge_models")) + PackedStringArray(r.get("ford_models")):
		keep[id] = true
	for ru: Resource in r.get("world_rules"):
		if ru != null and str(ru.get("id")) == "ruinas":
			for id: String in PackedStringArray(ru.get("assets")):
				keep[id] = true
	var old: RegEx = _re(OLD_ROCK_RE)
	var problems: PackedStringArray = []
	for s: int in MODE_SEEDS:
		var m: Node = await _mode(s)
		if m == null:
			return
		var tris: Dictionary = {"Arena3D": 0, "Decoracao3D": 0}
		var rr_mmis: int = 0
		for root_name: String in ["Arena3D", "Decoracao3D"]:
			var root: Node = m.get_node_or_null(root_name)
			if root == null:
				fail_test("contrato: o modo tem %s" % root_name)
				return
			for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
				var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
				var id: String = Deco.model_of(mmi)
				if old.search(id) != null and not keep.has(id):
					if problems.size() < 20:
						problems.append("semente %d: %s desenha '%s' (pedra low-poly; D-154 troca por rocha escaneada)" % [s, root_name, id])
					continue
				if not entries.has(id) or mmi.multimesh == null or mmi.multimesh.mesh == null:
					continue
				rr_mmis += 1
				var mesh: Mesh = mmi.multimesh.mesh
				if mmi.is_visible_in_tree():
					var mm: MultiMesh = mmi.multimesh
					tris[root_name] = int(tris[root_name]) + Deco.mesh_tris(mesh) * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
				if mesh.get_surface_count() != 1:
					problems.append("semente %d: '%s' com %d superficies (1 draw por MultiMesh)" % [s, id, mesh.get_surface_count()])
				var mat: Material = mmi.material_override if mmi.material_override != null else mesh.surface_get_material(0)
				var sm: ShaderMaterial = mat as ShaderMaterial
				if sm == null or sm.shader == null or sm.shader.resource_path != ROCK_SHADER:
					problems.append("semente %d: '%s' sem o shader das rochas %s (D-151 + D-154)" % [s, id, ROCK_SHADER])
					continue
				if sm.next_pass != null:
					problems.append("semente %d: '%s' com next_pass (draw a mais)" % [s, id])
				var bound: PackedStringArray = Tex.bound_paths(sm)
				var tex: Dictionary = (entries[id] as Dictionary).get("textures", {})
				for kind: String in ["albedo", "normal"]:
					if not bound.has(str(tex.get(kind, "?"))):
						problems.append("semente %d: '%s' nao liga a textura %s do modelo (%s)" % [s, id, kind, tex.get(kind, "?")])
				var code: String = Tex.code_without_comments(sm.shader.code)
				if Tex.writes(code, "EMISSION"):
					problems.append("shader das rochas escreve EMISSION (nada brilha)")
				if Tex.sampler_count(sm.shader) > Tex.MAX_SAMPLERS:
					problems.append("shader das rochas com %d samplers (> %d)" % [Tex.sampler_count(sm.shader), Tex.MAX_SAMPLERS])
		assert_gt(rr_mmis, 0, "D-154: semente %d: o mundo desenha rochas escaneadas (MultiMesh com meta modelo rr_*)" % s)
		assert_lte(int(tris["Arena3D"]), ARENA_ROCK_TRIS, "D-154/D-002: semente %d: rochas escaneadas no Arena3D com %d triangulos (<= %d; o total do Arena3D continua <= 120.000)" % [s, tris["Arena3D"], ARENA_ROCK_TRIS])
		assert_lte(int(tris["Decoracao3D"]), DECO_ROCK_TRIS, "D-154/D-002: semente %d: rochas escaneadas na Decoracao3D com %d triangulos (<= %d)" % [s, tris["Decoracao3D"], DECO_ROCK_TRIS])
		m.queue_free()
		await wait_physics_frames(1)
	var uniq: Dictionary = {}
	for p: String in problems:
		uniq[p] = true
	assert_eq(uniq.size(), 0, "\n".join(PackedStringArray(uniq.keys()).slice(0, 16)))


# === cor e claridade (espelho na CPU) ===============================================================

func test_cor_e_claridade_casando_com_o_chao() -> void:
	var mi: GDScript = _mirror()
	var mf: Dictionary = _manifest()
	if mi == null or mf.is_empty():
		return
	var entries: Dictionary = _entries(mf)
	var lib: TerrainLibrary = load(LIBRARY) as TerrainLibrary
	var gen: GDScript = need_script(GENERATOR)
	if gen == null:
		return
	var w: Dictionary = _world(GEO_SEEDS[0])
	if w.is_empty():
		return
	var map: Object = w["map"]
	var bnd: Rect2 = map.get("bounds")
	var gl: Array[float] = []
	var z: float = bnd.position.y + 2.0
	while z < bnd.end.y:
		var x: float = bnd.position.x + 2.0
		while x < bnd.end.x:
			if bool(map.call(&"is_walkable", x, z)):
				gl.append(Tex.luma(gen.call(&"ground_color", w, x, z)))
			x += 6.0
		z += 6.0
	var gm: float = Tex.mean(gl)
	var problems: PackedStringArray = []
	var all_l: Array[float] = []
	for id: String in entries:
		var e: Dictionary = entries[id]
		var group: String = "borda_rocha" if str(e.get("kind", "")) == "penhasco" else "rocha"
		var moss: bool = bool(e.get("moss", false))
		var ss: Array = _model_samples(id, lib)
		if ss.is_empty():
			problems.append("%s: sem amostras (malha com UV)" % id)
			continue
		var ls: Array[float] = []
		var sat: float = 0.0
		var green: int = 0
		var origin: Vector3 = Vector3(37.0, 0.0, -21.0)
		var far: Vector3 = Vector3(-83.0, 0.0, 64.0)
		var world_diff: float = 0.0
		var same_pt: PackedFloat32Array = PackedFloat32Array()
		for sm: Dictionary in ss:
			var c: Color = mi.call(&"scanned_albedo", id, group, origin + (sm["p"] as Vector3), sm["n"], sm["uv"])
			var c2: Color = mi.call(&"scanned_albedo", id, group, far + (sm["p"] as Vector3), sm["n"], sm["uv"])
			var c3: Color = mi.call(&"scanned_albedo", id, group, origin, Vector3.UP, sm["uv"])
			ls.append(Tex.luma(c))
			sat += c.s
			if c.h >= GREEN_HUE.x and c.h <= GREEN_HUE.y and c.s >= GREEN_SAT:
				green += 1
			world_diff += absf(Tex.luma(c) - Tex.luma(c2))
			same_pt.append(Tex.luma(c3))
		all_l.append_array(ls)
		ls.sort()
		var mean: float = Tex.mean(ls)
		sat /= float(ls.size())
		world_diff /= float(ls.size())
		if mean < ROCK_LUMA.x or mean > ROCK_LUMA.y:
			problems.append("%s: luma media %.3f fora de [%.2f, %.2f] (faixa da D-151)" % [id, mean, ROCK_LUMA.x, ROCK_LUMA.y])
		if ls[int(float(ls.size() - 1) * 0.99)] > ROCK_P99_MAX:
			problems.append("%s: p99 da luma %.3f > %.2f (estourada)" % [id, ls[int(float(ls.size() - 1) * 0.99)], ROCK_P99_MAX])
		if sat > (MOSS_SAT_MAX if moss else ROCK_SAT_MAX):
			problems.append("%s: saturacao media %.3f > %.2f" % [id, sat, MOSS_SAT_MAX if moss else ROCK_SAT_MAX])
		if moss and float(green) / float(ss.size()) < MOSS_GREEN_FRAC:
			problems.append("%s: musgo some (%.0f%% verde < %.0f%%)" % [id, 100.0 * float(green) / float(ss.size()), MOSS_GREEN_FRAC * 100.0])
		if Tex.std(same_pt) < SCAN_STD_MIN:
			problems.append("%s: o albedo escaneado nao aparece (no mesmo ponto, trocar o UV muda a luma so %.4f)" % [id, Tex.std(same_pt)])
		if world_diff < WORLD_DIFF_MIN:
			problems.append("%s: a textura da D-151 nao aparece (o mesmo UV em pontos distantes muda %.4f)" % [id, world_diff])
	var all_mean: float = Tex.mean(all_l)
	if gm > 0.0:
		assert_between(all_mean / gm, GROUND_RATIO.x, GROUND_RATIO.y, "D-154: rocha/chao = %.2f (luma %.3f / %.3f; faixa da D-151)" % [all_mean / gm, all_mean, gm])
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 16)))
