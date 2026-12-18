extends RefCounted
## D-152 (vegetacao realista do mundo aberto com os modelos/texturas do Poly Haven): apoio estatico dos
## testes (tests/CONTRATO_vegetacao_d152.md). Nao e teste. Uso:
## const Veg = preload("res://tests/_support/vegetacao_d152.gd").

const DIR: String = "res://assets/vegetacao_realista"
const MANIFEST: String = "res://assets/vegetacao_realista/manifest.json"
const SCRIPT_PATH: String = "art/blender/vegetacao_realista.py"
const VENDOR: String = "art/vendor/polyhaven"
const LOOK: String = "realista"
const QUATERNIUS_MANIFEST: String = "res://assets/natureza/manifest.json"
const KENNEY_MANIFEST: String = "res://assets/natureza_kenney/manifest.json"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const BUILDER: String = "res://src/core/decoration_builder.gd"

## Tipos de vegetacao (campo "kind" do manifesto; a etiqueta do AssetModule inclui o tipo).
const KINDS: PackedStringArray = ["arvore", "arbusto", "grama", "junco", "flor", "planta", "toco"]
## Etiquetas de vegetacao dos AssetModule (kiting.tres).
const VEG_TAGS: PackedStringArray = ["arvore", "arbusto", "grama", "junco", "flor", "planta", "toco"]
## Tipos low-poly que saem do mundo aberto: Quaternius (D-084) e Kenney (D-119).
const LOWPOLY_QUATERNIUS_KINDS: PackedStringArray = ["arvore", "arbusto", "grama", "flor", "planta"]
const LOWPOLY_KENNEY_KINDS: PackedStringArray = ["arbusto", "toco", "planta"]

## Teto de triangulos por modelo (malha cozida como no jogo, DecorationBuilder.model_mesh). Contas no
## contrato: no inicio da semente 1001 o Arena3D desenha ~670 arbustos e o Decoracao3D ~60 arvores, ~100
## tufos de grama e ~80 plantas; os limites travados do Arena3D (120 mil) e do Decoracao3D (150 mil) ja
## estao quase cheios com a vegetacao low-poly, entao a realista usa cartas e gasta menos.
const TRIS_MAX: Dictionary = {"arvore": 700, "arbusto": 96, "grama": 32, "junco": 32, "flor": 96, "planta": 160, "toco": 400}
## Superficies (= draws por MultiMesh): uma, ou duas na arvore (tronco opaco + copa recortada).
const SURF_MAX: Dictionary = {"arvore": 2, "arbusto": 1, "grama": 1, "junco": 1, "flor": 1, "planta": 1, "toco": 1}
## Tecnica por tipo (campo "technique").
const TECHNIQUE: Dictionary = {"arvore": ["tronco_e_copa"], "arbusto": ["cartas"], "grama": ["cartas"], "junco": ["cartas"],
	"flor": ["cartas"], "planta": ["cartas"], "toco": ["malha_reduzida"]}
## Tipos com cartas recortadas (alfa): pelo menos uma superficie com scissor/hash.
const CARD_KINDS: PackedStringArray = ["arvore", "arbusto", "grama", "junco", "flor", "planta"]
## Minimo de modelos por tipo no manifesto (variedade; D-119 pede >= 3 por tipo de bloco).
const MIN_PER_KIND: Dictionary = {"arvore": 2, "arbusto": 2, "grama": 2, "junco": 1, "flor": 1, "planta": 2, "toco": 2}

## Origens (pastas do Poly Haven ja baixadas) aceitas: modelos em art/vendor/polyhaven/models/<id>,
## texturas em art/vendor/polyhaven/<id>.
const SOURCE_MODELS: PackedStringArray = ["fern_02", "shrub_03", "shrub_04", "shrub_sorrel_01", "weed_plant_02",
	"nettle_plant", "grass_medium_02", "pine_sapling_small", "fir_sapling", "tree_stump_01", "tree_stump_02",
	"dead_tree_trunk_02", "pine_roots"]
const SOURCE_TEXTURES: PackedStringArray = ["bark_brown_02", "knotted_pine_bark", "moss_wood"]
const BARKS: PackedStringArray = ["bark_brown_02", "knotted_pine_bark"]
const STUMPS: PackedStringArray = ["tree_stump_01", "tree_stump_02", "dead_tree_trunk_02", "pine_roots"]
const HERBS_FLOR: PackedStringArray = ["shrub_sorrel_01", "weed_plant_02", "nettle_plant"]

# --- materiais -----------------------------------------------------------------------------------
## Imagem do albedo reduzida para medir (px de largura).
const SAMPLE_W: int = 128
const OPAQUE_A: float = 0.5
const MIN_OPAQUE_TEXELS: int = 200
## Detalhe fotografico (sRGB, luma Rec. 709): desvio das lumas dos texels opacos e mediana do passa-alta
## (luma menos a media dos 4 vizinhos opacos). Cor lisa (low-poly) da 0 nos dois.
const MIN_LUMA_STD: float = 0.035
const MIN_HIGHPASS: float = 0.006
## Cor media (texels opacos x albedo_color): natural, casando com o chao fotografico (D-149: luma do chao
## andavel 0,20-0,36, saturacao 0,12-0,38). Folhagem (superficie recortada) no matiz de verde/oliva.
const LUMA_RANGE: Vector2 = Vector2(0.05, 0.45)
const MAX_SAT: float = 0.5
const FOLIAGE_MAX_SAT: float = 0.45
const FOLIAGE_HUE: Vector2 = Vector2(0.10, 0.45)
## Tinta (albedo_color) so gradua a foto: nao vira a cor (valor >= isto).
const MIN_TINT_V: float = 0.35
const MIN_ROUGHNESS: float = 0.6
const MAX_METALLIC: float = 0.15
## Cartas: recorte do alfa e fracao de texels transparentes/opacos do atlas.
const SCISSOR_RANGE: Vector2 = Vector2(0.2, 0.8)
const CLEAR_A: float = 0.1
const SOLID_A: float = 0.9
const MIN_CLEAR_FRAC: float = 0.1
const MIN_SOLID_FRAC: float = 0.1


static func luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func manifest() -> Dictionary:
	return _json(MANIFEST)


## {nome: entrada} de um manifesto.
static func names(m: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var models: Variant = m.get("models", [])
	if models is Array:
		for v: Variant in models:
			if v is Dictionary and str((v as Dictionary).get("name", "")) != "":
				out[str((v as Dictionary)["name"])] = v
	return out


static func models() -> Dictionary:
	return names(manifest())


static func kind_of(id: String) -> String:
	var e: Variant = models().get(id, null)
	return str((e as Dictionary).get("kind", "")) if e is Dictionary else ""


## O id e um modelo de vegetacao low-poly antigo (Quaternius/Kenney) que saiu do mundo aberto.
static func is_lowpoly_veg(id: String) -> bool:
	var q: Variant = names(_json(QUATERNIUS_MANIFEST)).get(id, null)
	if q is Dictionary and LOWPOLY_QUATERNIUS_KINDS.has(str((q as Dictionary).get("kind", ""))):
		return true
	var k: Variant = names(_json(KENNEY_MANIFEST)).get(id, null)
	if k is Dictionary and LOWPOLY_KENNEY_KINDS.has(str((k as Dictionary).get("kind", ""))):
		return true
	return false


## Pasta da origem `src` no repositorio ("" se nao existe): modelo ou textura do Poly Haven.
static func source_dir(src: String, repo_root: String) -> String:
	for rel: String in [VENDOR.path_join("models").path_join(src), VENDOR.path_join(src)]:
		if FileAccess.file_exists(repo_root.path_join(rel).path_join("LICENSE.txt")):
			return repo_root.path_join(rel)
	return ""


static func rules() -> Resource:
	return load(RULES_DATA) if ResourceLoader.exists(RULES_DATA) else null


static func library() -> Resource:
	return load(LIBRARY) if ResourceLoader.exists(LIBRARY) else null


## Malha cozida como o jogo (DecorationBuilder.model_mesh) ou null.
static func baked(id: String) -> ArrayMesh:
	if not ResourceLoader.exists(BUILDER):
		return null
	var b: GDScript = load(BUILDER) as GDScript
	var mesh: Variant = b.call(&"model_mesh", id, library())
	return mesh as ArrayMesh if mesh is ArrayMesh else null


static func mesh_tris(mesh: Mesh) -> int:
	var t: int = 0
	for si: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(si)
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			t += (idx as PackedInt32Array).size() / 3
		else:
			t += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


## {etiquetas por id} dos AssetModule de kiting.tres.
static func asset_tags(r: Resource) -> Dictionary:
	var out: Dictionary = {}
	if r == null or not ("assets" in r):
		return out
	for a: Resource in r.get("assets"):
		if a != null:
			out[str(a.get("id"))] = PackedStringArray(a.get("tags"))
	return out


static func asset_shadow(r: Resource) -> Dictionary:
	var out: Dictionary = {}
	if r == null or not ("assets" in r):
		return out
	for a: Resource in r.get("assets"):
		if a != null and "cast_shadow" in a:
			out[str(a.get("id"))] = bool(a.get("cast_shadow"))
	return out


## Listas de ids do mundo aberto: {"rule:<id>": ids} das regras (`rules` + `world_rules`, que o gerador
## do mundo usa juntas) e {"blocker:<chave>": ids} de `blocker_models`.
static func world_lists(r: Resource) -> Dictionary:
	var out: Dictionary = {}
	if r == null:
		return out
	for prop: String in ["rules", "world_rules"]:
		if prop in r:
			for ru: Resource in r.get(prop):
				if ru != null:
					out["rule:%s" % ru.get("id")] = PackedStringArray(ru.get("assets"))
	if "blocker_models" in r:
		var bm: Dictionary = r.get("blocker_models")
		for k: Variant in bm:
			out["blocker:%s" % k] = PackedStringArray(bm[k])
	return out


## Medidas do albedo de um material (sRGB). {ok, why, opaque, std, highpass, mean (Color), clear, solid,
## has_alpha, mipmaps}.
static func albedo_stats(mat: BaseMaterial3D) -> Dictionary:
	var out: Dictionary = {"ok": false, "why": ""}
	var tex: Texture2D = mat.albedo_texture
	if tex == null:
		out["why"] = "sem albedo_texture (cor lisa)"
		return out
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		out["why"] = "albedo_texture sem imagem"
		return out
	img = img.duplicate() as Image
	out["mipmaps"] = img.has_mipmaps()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var w: int = mini(SAMPLE_W, img.get_width())
	var h: int = maxi(1, int(round(float(img.get_height()) * float(w) / float(img.get_width()))))
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var lum: PackedFloat32Array = PackedFloat32Array()
	lum.resize(w * h)
	var op: PackedByteArray = PackedByteArray()
	op.resize(w * h)
	var sum: Color = Color(0, 0, 0, 0)
	var n: int = 0
	var clear: int = 0
	var solid: int = 0
	var tint: Color = mat.albedo_color
	for j: int in h:
		for i: int in w:
			var c: Color = img.get_pixel(i, j)
			var k: int = j * w + i
			if c.a < CLEAR_A:
				clear += 1
			if c.a > SOLID_A:
				solid += 1
			if c.a >= OPAQUE_A:
				op[k] = 1
				var cc: Color = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b)
				lum[k] = luma(cc)
				sum += cc
				n += 1
	out["opaque"] = n
	out["clear"] = float(clear) / float(w * h)
	out["solid"] = float(solid) / float(w * h)
	out["has_alpha"] = img.detect_alpha() != Image.ALPHA_NONE
	if n < MIN_OPAQUE_TEXELS:
		out["why"] = "so %d texels opacos (>= %d)" % [n, MIN_OPAQUE_TEXELS]
		return out
	var mean: Color = Color(sum.r / n, sum.g / n, sum.b / n)
	out["mean"] = mean
	var m: float = 0.0
	var vals: PackedFloat32Array = PackedFloat32Array()
	for k: int in w * h:
		if op[k] == 1:
			vals.append(lum[k])
			m += lum[k]
	m /= float(vals.size())
	var s: float = 0.0
	for v: float in vals:
		s += (v - m) * (v - m)
	out["std"] = sqrt(s / float(vals.size()))
	var hp: Array = []
	for j: int in range(1, h - 1):
		for i: int in range(1, w - 1):
			var k: int = j * w + i
			if op[k] == 1 and op[k - 1] == 1 and op[k + 1] == 1 and op[k - w] == 1 and op[k + w] == 1:
				hp.append(absf(lum[k] - (lum[k - 1] + lum[k + 1] + lum[k - w] + lum[k + w]) * 0.25))
	hp.sort()
	out["highpass"] = float(hp[hp.size() / 2]) if not hp.is_empty() else 0.0
	out["ok"] = true
	return out


## A superficie e de carta recortada (alfa por scissor ou hash).
static func is_cutout(mat: BaseMaterial3D) -> bool:
	return mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR \
		or mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH


## Ids de vegetacao realista sob `root` (todas as MultiMesh, visiveis ou nao): {id: instancias}.
static func veg_instances(root: Node, only_visible: bool) -> Dictionary:
	var out: Dictionary = {}
	if root == null:
		return out
	var veg: Dictionary = models()
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		if only_visible and not mmi.is_visible_in_tree():
			continue
		var id: String = str(mmi.get_meta(&"modelo", mmi.name))
		if veg.has(id):
			out[id] = int(out.get(id, 0)) + mmi.multimesh.instance_count
	return out
