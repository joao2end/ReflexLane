extends RefCounted
## D-119 (obstaculos e estruturas do mundo aberto com os modelos baixados) + complemento de
## 2026-12-18 (estilo A da D-125, sem runas ciano, cristais roxos nem blocos abstratos): apoio
## estatico dos testes (tests/CONTRATO_obstaculos_modelos.md). Nao e teste. Uso:
## const Obs = preload("res://tests/_support/obstaculos.gd").

const QUATERNIUS_DIR: String = "res://assets/natureza"
const KENNEY_DIR: String = "res://assets/natureza_kenney"
const KENNEY_MANIFEST: String = "res://assets/natureza_kenney/manifest.json"
const QUATERNIUS_MANIFEST: String = "res://assets/natureza/manifest.json"
## D-152: vegetacao realista gerada dos modelos/texturas do Poly Haven ja baixados (art/vendor/polyhaven).
const VEG_DIR: String = "res://assets/vegetacao_realista"
const VEG_MANIFEST: String = "res://assets/vegetacao_realista/manifest.json"
const POLYHAVEN_VENDOR: String = "art/vendor/polyhaven"
## Ids da vegetacao realista (D-152): prefixo veg_.
const VEG_ID: String = "^veg_[a-z0-9_]+$"
## Pacotes ja baixados no repositorio (nada de download novo): a origem de todo modelo do mundo.
const KENNEY_VENDOR: String = "art/vendor/kenney3d/nature-kit"
const QUATERNIUS_VENDOR: String = "art/vendor/quaternius/nature/fbx"
## D-154 (rochas e penhascos realistas): rochas escaneadas do Poly Haven (CC0, ja baixadas em
## art/vendor/polyhaven/models), reduzidas por art/blender/rochas_realistas.py para
## game/assets/rochas_realistas/<id>.glb + manifest.json. Ids com o prefixo "rr_" (nao colidem com
## os rock_*/stone_* do Kenney nem com os Rock_* da Quaternius). Contrato: tests/CONTRATO_rochas_d154.md.
const REALISTIC_DIR: String = "res://assets/rochas_realistas"
const REALISTIC_MANIFEST: String = "res://assets/rochas_realistas/manifest.json"
const POLYHAVEN_MODELS_VENDOR: String = "art/vendor/polyhaven/models"
const REALISTIC_ID_RE: String = "^rr_[a-z0-9_]+$"
## D-153: pontes, vaus e ruinas realistas num pacote proprio gerado por script
## (art/blender/estruturas.py), so com texturas e pedras escaneadas do Poly Haven ja baixadas (CC0).
## A origem de cada modelo e a lista `source` do manifesto (arquivos em art/vendor/polyhaven).
const ESTRUTURAS_DIR: String = "res://assets/estruturas"
const ESTRUTURAS_MANIFEST: String = "res://assets/estruturas/manifest.json"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const BUILDER: String = "res://src/core/terrain_builder.gd"

## Tipos de obstaculo (chave de `blocker_models` e etiqueta `rule` dos blocos) e das travessias.
const KEY_ROCK: String = "rocha"
const KEY_RUIN: String = "ruina"
const KEY_GROVE: String = "bosque"
const KEY_BORDER_ROCK: String = "borda_rocha"
const KEY_BORDER_FOREST: String = "borda_floresta"
const KEY_BED: String = "canteiro"
const KEY_BRIDGE: String = "ponte"
const KEY_FORD: String = "vau"
## Chaves de `blocker_models` obrigatorias.
const BLOCKER_KEYS: PackedStringArray = ["rocha", "ruina", "bosque", "borda_rocha", "borda_floresta", "canteiro"]

## Ids permitidos por tipo (regex de ids; D-119). Quaternius = CamelCase, Kenney = snake/camel do kit.
## D-154: rocha (afloramentos), borda_rocha (penhascos) e as pedras do canteiro passam a ser so as rochas
## escaneadas (rr_*); os rock_*/stone_*/cliff_* do Kenney e os Rock_*/Rock_Moss_* da Quaternius saem
## desses tipos. Ruinas, pontes e vaus continuam como estavam (frente da D-153).
const ALLOWED: Dictionary = {
	"rocha": ["^rr_[a-z0-9_]+$"],
	# D-153: as estatuas lisas do Kenney (statue_*) saem; ruinas = pedra lavrada do pacote estruturas.
	"ruina": ["^ruina_lavrada_[a-z_]+$", "^stone_[A-Za-z]+$"],
	"bosque": ["^(CommonTree|PineTree|BirchTree|Willow)_[0-9]+$", "^tree_[A-Za-z]+$", "^(Bush|BushBerries)_[0-9]+$",
		"^plant_bush[A-Za-z]*$", "^TreeStump[A-Za-z_]*$", "^stump_[A-Za-z]+$", "^WoodLog(_Moss)?$", "^log[A-Za-z]*$",
		VEG_ID],
	"borda_rocha": ["^rr_[a-z0-9_]+$"],
	"borda_floresta": ["^(CommonTree|PineTree|BirchTree|Willow)_[0-9]+$", "^tree_[A-Za-z]+$", "^(Bush|BushBerries)_[0-9]+$",
		"^plant_bush[A-Za-z]*$", "^TreeStump[A-Za-z_]*$", "^stump_[A-Za-z]+$", VEG_ID],
	"canteiro": ["^rr_[a-z0-9_]+$", "^(Bush|BushBerries)_[0-9]+$", "^Plant_[0-9]+$", "^Flowers$",
		"^Grass[A-Za-z_0-9]*$", "^TreeStump[A-Za-z_]*$", "^plant_[A-Za-z]+$",
		"^stump_[A-Za-z]+$", "^grass[A-Za-z_]*$", "^flower_[a-z]+[A-Z]$", VEG_ID],
	# D-153: pontes de tabuas/pedra e vaus de pedras escaneadas (pacote estruturas) no lugar das pecas
	# lisas do Kenney (bridge_*, path_stone*, stone_smallFlat*).
	"ponte": ["^ponte_(center|side)_[a-z_]+$"],
	"vau": ["^vau_[a-z0-9_]+$"],
}
## Modelos de pegada grande o bastante para contar como "estrutura" ao cobrir a area bloqueada.
const MIN_COVER_HEIGHT: float = 0.6
## Complemento de 2026-12-18: nada procedural no mundo aberto, nem como detalhe. Os cristais violeta,
## os juncos recoloridos ao luar e os postes de runa saem junto com as ilhas e os muros de pedra.
## Ids procedurais (StonePiece / biblioteca do terreno) que nao podem aparecer no mundo aberto.
const FORBIDDEN_PROCEDURAL: PackedStringArray = ["ilha_pedra", "muro_pedra_baixo", "ruina_coluna", "ruina_arco",
	"piso_liso", "piso_fundo", "obstaculo_baixo", "cristal_violeta", "junco", "poste_runa"]
## Materiais compartilhados dos papeis do terreno procedural (TerrainPiece.material_for: "terreno_<papel>",
## runa ciano, cristal violeta, pedra azul-ardosia da D-104...): nenhuma geometria do mundo os usa.
const PROCEDURAL_MATERIAL_PREFIX: String = "terreno_"

# --- estilo A (D-125: "Clareira low-poly"; paleta de verdes, terra e cinza claro) -----------------
## Manifesto dos modelos do mundo (Quaternius e Kenney): "look" do estilo A; "luar" (D-104) saiu.
const LOOK_A: String = "clareira"
## Folhagem (folha, grama, planta, arbusto, musgo): verde natural, nem petroleo ao luar nem escuro.
const FOLIAGE_HUE: Vector2 = Vector2(0.17, 0.42)
const FOLIAGE_SAT: Vector2 = Vector2(0.2, 0.75)
const FOLIAGE_V: Vector2 = Vector2(0.3, 0.8)
## Pedra e rocha: cinza claro (o cinza-azulado escuro #3a4656 do estilo B saiu).
const STONE_MAX_SAT: float = 0.2
const STONE_V: Vector2 = Vector2(0.45, 0.85)
## Madeira e terra: marrom puxado para o amarelo, longe do vermelho do time inimigo (matiz >= 0,115).
const WOOD_HUE: Vector2 = Vector2(0.115, 0.17)
const WOOD_SAT: Vector2 = Vector2(0.15, 0.6)
const WOOD_V: Vector2 = Vector2(0.3, 0.75)
## Em qualquer material: nada de ciano nem violeta/roxo saturados (runas, cristais, frutos ao luar).
const VIVID_SAT: float = 0.35
const CYAN_HUE: Vector2 = Vector2(0.45, 0.56)
const VIOLET_HUE: Vector2 = Vector2(0.68, 0.86)
## Legibilidade do fundo (mesmos limites de test_decoracao_kiting: D-101/D-019).
const MAX_LUMA: float = 0.8
const MAX_SAT: float = 0.85
const GRAY_SAT: float = 0.15
const MIN_RED_GAP: float = 0.1
## Fosco: pedra e madeira nao sao metal.
const MAX_METALLIC: float = 0.15
const MIN_ROUGHNESS: float = 0.6
const GLB_COLOR_TOL: float = 0.03
const EMIT_EPS: float = 0.02


## Familia do material pelo nome (sem o prefixo do modelo): "folhagem" | "pedra" | "madeira" | "outro".
static func family(mat_name: String) -> String:
	var low: String = mat_name.to_lower()
	for k: String in ["fall", "autumn", "snow", "dead"]:
		if low.contains(k):
			return "outro"
	for k: String in ["leaf", "green", "grass", "plant", "bush", "moss"]:
		if low.contains(k):
			return "folhagem"
	for k: String in ["stone", "rock", "cliff"]:
		if low.contains(k):
			return "pedra"
	for k: String in ["wood", "bark", "dirt", "stump", "log", "trunk"]:
		if low.contains(k):
			return "madeira"
	return "outro"


static func _hue_gap(a: float, b: float) -> float:
	var g: float = absf(a - b)
	return minf(g, 1.0 - g)


static func _in(v: float, r: Vector2) -> bool:
	return v >= r.x and v <= r.y


## Cor saturada de ciano ou violeta/roxo (runa, cristal, fruto ao luar).
static func vivid_cyan_or_violet(c: Color) -> bool:
	return c.s >= VIVID_SAT and (_in(c.h, CYAN_HUE) or _in(c.h, VIOLET_HUE))


## "" se a cor `c` do material `mat_name` (modelo `model`) cabe no estilo A; senao, o problema.
static func color_problem_a(model: String, mat_name: String, c: Color) -> String:
	var what: String = "%s/%s %s" % [model, mat_name, c.to_html(false)]
	if vivid_cyan_or_violet(c):
		return "%s: ciano/violeta saturado (matiz %.2f, sat %.2f); runas e cristais do estilo B sairam (D-119, complemento)" % [what, c.h, c.s]
	if c.get_luminance() > MAX_LUMA:
		return "%s: clara demais (luminancia %.2f > %.2f), fundo calmo" % [what, c.get_luminance(), MAX_LUMA]
	if c.s > MAX_SAT:
		return "%s: saturada demais (%.2f > %.2f)" % [what, c.s, MAX_SAT]
	if c.s >= GRAY_SAT and (_hue_gap(c.h, Palette.TIME_INIMIGO.h) < MIN_RED_GAP or _hue_gap(c.h, Palette.DANO.h) < MIN_RED_GAP):
		return "%s: matiz perto do vermelho do time inimigo/dano" % what
	# A Quaternius prefixa o material com o nome do modelo (Rock_Moss_2_Rock): a familia vem do resto.
	match family(mat_name.trim_prefix(model + "_")):
		"folhagem":
			if not (_in(c.h, FOLIAGE_HUE) and _in(c.s, FOLIAGE_SAT) and _in(c.v, FOLIAGE_V)):
				return "%s: folhagem do estilo A = verde natural (matiz %.2f-%.2f, sat %.2f-%.2f, V %.2f-%.2f); veio matiz %.2f sat %.2f V %.2f (o verde-petroleo escuro do luar saiu)" % [
					what, FOLIAGE_HUE.x, FOLIAGE_HUE.y, FOLIAGE_SAT.x, FOLIAGE_SAT.y, FOLIAGE_V.x, FOLIAGE_V.y, c.h, c.s, c.v]
		"pedra":
			if c.s > STONE_MAX_SAT or not _in(c.v, STONE_V):
				return "%s: pedra do estilo A = cinza claro (sat <= %.2f, V %.2f-%.2f); veio sat %.2f V %.2f (a pedra azul-ardosia do estilo B saiu)" % [
					what, STONE_MAX_SAT, STONE_V.x, STONE_V.y, c.s, c.v]
		"madeira":
			if not (_in(c.h, WOOD_HUE) and _in(c.s, WOOD_SAT) and _in(c.v, WOOD_V)):
				return "%s: madeira/terra do estilo A = marrom (matiz %.3f-%.2f, sat %.2f-%.2f, V %.2f-%.2f); veio matiz %.3f sat %.2f V %.2f" % [
					what, WOOD_HUE.x, WOOD_HUE.y, WOOD_SAT.x, WOOD_SAT.y, WOOD_V.x, WOOD_V.y, c.h, c.s, c.v]
	return ""


## Problemas de estilo A de um manifesto (look e cores finais por material) e do .glb de cada modelo
## (albedo = final do manifesto, fosco, sem emissao). `only` nao vazio: so estes nomes de modelo.
static func manifest_problems_a(m: Dictionary, dir: String, only: Dictionary = {}) -> PackedStringArray:
	var problems: PackedStringArray = []
	if str(m.get("look", "")) != LOOK_A:
		problems.append("%s/manifest.json: \"look\": \"%s\" (estilo A da D-125; veio \"%s\", o recolor ao luar do estilo B saiu)" % [dir, LOOK_A, m.get("look", "")])
	for v: Variant in m.get("models", []):
		var e: Dictionary = v
		var name: String = str(e.get("name", ""))
		if not only.is_empty() and not only.has(name):
			continue
		var cols: Variant = e.get("colors", null)
		if not (cols is Array) or (cols as Array).is_empty():
			problems.append("%s: manifesto sem \"colors\" [{material, original, final}]" % name)
			continue
		var by_mat: Dictionary = {}
		for cv: Variant in cols:
			var ce: Dictionary = cv
			var mat_name: String = str(ce.get("material", ""))
			var fin: Color = Color(str(ce.get("final", "#000000")))
			by_mat[mat_name] = fin
			if mat_name.begins_with("_"):
				continue  # material padrao do glTF/FBX sem cor propria
			var p: String = color_problem_a(name, mat_name, fin)
			if p != "":
				problems.append(p)
		var path: String = dir.path_join(str(e.get("file", name + ".glb")))
		if not ResourceLoader.exists(path):
			problems.append("%s: falta %s" % [name, path])
			continue
		var inst: Node = (load(path) as PackedScene).instantiate()
		for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh == null:
				continue
			for si: int in mi.mesh.get_surface_count():
				var mat: BaseMaterial3D = mi.get_active_material(si) as BaseMaterial3D
				if mat == null:
					problems.append("%s: superficie %d sem BaseMaterial3D" % [name, si])
					continue
				var mn: String = mat.resource_name
				var a: Color = mat.albedo_color
				if not by_mat.has(mn):
					problems.append("%s: material %s do .glb sem entrada em \"colors\"" % [name, mn])
				else:
					var f: Color = by_mat[mn]
					if Vector3(a.r - f.r, a.g - f.g, a.b - f.b).length() > GLB_COLOR_TOL:
						problems.append("%s/%s: albedo do .glb %s != final do manifesto %s" % [name, mn, a.to_html(false), f.to_html(false)])
				if mat.metallic > MAX_METALLIC:
					problems.append("%s/%s: metallic %.2f > %.2f (fosco)" % [name, mn, mat.metallic, MAX_METALLIC])
				if mat.roughness < MIN_ROUGHNESS:
					problems.append("%s/%s: rugosidade %.2f < %.2f (fosco)" % [name, mn, mat.roughness, MIN_ROUGHNESS])
				if mat.emission_enabled and mat.emission_energy_multiplier * maxf(mat.emission.r, maxf(mat.emission.g, mat.emission.b)) > EMIT_EPS:
					problems.append("%s/%s: emissivo (estilo A: nada brilha no cenario; runas e cristais sairam)" % [name, mn])
		inst.free()
	return problems


## O id vem de um pacote ja baixado no repositorio: Kenney Nature Kit (.glb) ou Quaternius
## Ultimate Nature (.fbx), em art/vendor. `repo_root` = raiz do repositorio (caminho do sistema).
## D-152: ou um modelo da vegetacao realista cujas origens ("sources" no manifesto) sao pastas do Poly
## Haven ja baixadas (art/vendor/polyhaven/<id> ou art/vendor/polyhaven/models/<id>).
## D-153: ou um modelo do pacote estruturas cuja origem (`source` no manifesto, >= 1 arquivo) esta
## toda em art/vendor/polyhaven.
static func vendor_exists(id: String, repo_root: String) -> bool:
	if FileAccess.file_exists(repo_root.path_join(KENNEY_VENDOR).path_join(id + ".glb")) \
			or FileAccess.file_exists(repo_root.path_join(QUATERNIUS_VENDOR).path_join(id + ".fbx")):
		return true
	var ev: Variant = _names(veg_manifest()).get(id, null)
	if ev is Dictionary:
		var srcs: Variant = (ev as Dictionary).get("sources", [])
		if not (srcs is Array) or (srcs as Array).is_empty():
			return false
		for s: Variant in srcs:
			var base: String = repo_root.path_join(POLYHAVEN_VENDOR)
			if not FileAccess.file_exists(base.path_join(str(s)).path_join("LICENSE.txt")) 					and not FileAccess.file_exists(base.path_join("models").path_join(str(s)).path_join("LICENSE.txt")):
				return false
		return true
	# D-154: rocha escaneada (rr_*): a origem ("source", pasta) tem LICENSE.txt em art/vendor/polyhaven/models.
	var r: Variant = _names(realistic_manifest()).get(id, null)
	if r is Dictionary:
		var rsrc: Variant = (r as Dictionary).get("sources", (r as Dictionary).get("source", ""))
		var rlist: Array = rsrc as Array if rsrc is Array else [rsrc]
		if rlist.is_empty():
			return false
		for s: Variant in rlist:
			if str(s) == "" or not FileAccess.file_exists(repo_root.path_join(POLYHAVEN_MODELS_VENDOR).path_join(str(s)).path_join("LICENSE.txt")):
				return false
		return true
	var e: Variant = _names(estruturas_manifest()).get(id, null)
	if not (e is Dictionary):
		return false
	var src: Variant = (e as Dictionary).get("source", [])
	if not (src is Array) or (src as Array).is_empty():
		return false
	for s: Variant in src:
		var rel: String = str(s)
		if not rel.begins_with(POLYHAVEN_VENDOR + "/") or not FileAccess.file_exists(repo_root.path_join(rel)):
			return false
	return true

static var _boxes: Dictionary = {}
static var _worlds: Dictionary = {}


static func matches(key: String, id: String) -> bool:
	for pat: String in ALLOWED.get(key, []):
		var re: RegEx = RegEx.new()
		re.compile(pat)
		if re.search(id) != null:
			return true
	return false


static func kenney_manifest() -> Dictionary:
	if not FileAccess.file_exists(KENNEY_MANIFEST):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(KENNEY_MANIFEST))
	return d if d is Dictionary else {}


static func quaternius_manifest() -> Dictionary:
	if not FileAccess.file_exists(QUATERNIUS_MANIFEST):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(QUATERNIUS_MANIFEST))
	return d if d is Dictionary else {}


## D-154: manifesto das rochas escaneadas ({} se ainda nao existe).
static func realistic_manifest() -> Dictionary:
	if not FileAccess.file_exists(REALISTIC_MANIFEST):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(REALISTIC_MANIFEST))
	return d if d is Dictionary else {}


static func veg_manifest() -> Dictionary:
	if not FileAccess.file_exists(VEG_MANIFEST):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(VEG_MANIFEST))
	return d if d is Dictionary else {}


static func estruturas_manifest() -> Dictionary:
	if not FileAccess.file_exists(ESTRUTURAS_MANIFEST):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ESTRUTURAS_MANIFEST))
	return d if d is Dictionary else {}


static func _names(m: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var models: Variant = m.get("models", [])
	if models is Array:
		for v: Variant in models:
			if v is Dictionary and str((v as Dictionary).get("name", "")) != "":
				out[str((v as Dictionary)["name"])] = v
	return out


## "quaternius" | "kenney" | "polyhaven" | "vegetacao" | "estruturas" | "" : o id e um .glb baixado/gerado
## (arquivo + entrada no manifesto da pasta). "polyhaven" = rocha escaneada da D-154 (assets/rochas_realistas);
## "vegetacao" = vegetacao realista da D-152; "estruturas" = pontes, vaus e ruinas realistas da D-153.
static func source_of(id: String) -> String:
	if _names(quaternius_manifest()).has(id) and ResourceLoader.exists(QUATERNIUS_DIR.path_join(id + ".glb")):
		return "quaternius"
	if _names(kenney_manifest()).has(id) and ResourceLoader.exists(KENNEY_DIR.path_join(id + ".glb")):
		return "kenney"
	if _names(realistic_manifest()).has(id) and ResourceLoader.exists(REALISTIC_DIR.path_join(id + ".glb")):
		return "polyhaven"
	if _names(veg_manifest()).has(id) and ResourceLoader.exists(VEG_DIR.path_join(id + ".glb")):
		return "vegetacao"
	if _names(estruturas_manifest()).has(id) and ResourceLoader.exists(ESTRUTURAS_DIR.path_join(id + ".glb")):
		return "estruturas"
	return ""


static func path_of(id: String) -> String:
	match source_of(id):
		"quaternius":
			return QUATERNIUS_DIR.path_join(id + ".glb")
		"kenney":
			return KENNEY_DIR.path_join(id + ".glb")
		"polyhaven":
			return REALISTIC_DIR.path_join(id + ".glb")
		"vegetacao":
			return VEG_DIR.path_join(id + ".glb")
		"estruturas":
			return ESTRUTURAS_DIR.path_join(id + ".glb")
	return ""


static func rules() -> Resource:
	return load(RULES_DATA) if ResourceLoader.exists(RULES_DATA) else null


static func library() -> Resource:
	return load(LIBRARY) if ResourceLoader.exists(LIBRARY) else null


## O id e um modulo procedural da biblioteca do terreno (StonePiece etc.).
static func is_library_module(id: String) -> bool:
	var lib: Resource = library()
	if lib == null:
		return false
	return lib.call(&"get_module", id) != null


## Caixa local (AABB da malha cozida, como o jogo) de um modelo baixado; {ok, aabb}.
static func box(id: String) -> Dictionary:
	if _boxes.has(id):
		return _boxes[id]
	var out: Dictionary = {"ok": false, "aabb": AABB()}
	var path: String = path_of(id)
	var lib: Resource = library()
	if path == "" and lib != null and is_library_module(id):
		var mod: Resource = lib.call(&"get_module", id) as Resource
		var sc0: PackedScene = mod.get("scene") as PackedScene
		if sc0 != null:
			var baked0: Dictionary = (load(BUILDER) as GDScript).call(&"bake", sc0)
			var mesh0: ArrayMesh = baked0["mesh"] as ArrayMesh
			if mesh0 != null:
				out = {"ok": true, "aabb": mesh0.get_aabb()}
	elif path != "":
		var sc: PackedScene = load(path) as PackedScene
		if sc != null:
			var baked: Dictionary = (load(BUILDER) as GDScript).call(&"bake", sc)
			var mesh: ArrayMesh = baked["mesh"] as ArrayMesh
			if mesh != null:
				out = {"ok": true, "aabb": mesh.get_aabb()}
	_boxes[id] = out
	return out


static func basis_of(it: Dictionary) -> Basis:
	var s: float = float(it.get("scale", 1.0))
	return Basis(Vector3.UP, deg_to_rad(float(it.get("rot", 0.0)))).scaled(Vector3(s, s, s))


## O ponto XZ `p` cai na pegada (caixa local da malha, girada e escalada) encolhida de `shrink` m.
static func in_footprint(it: Dictionary, aabb: AABB, p: Vector2, shrink: float) -> bool:
	var s: float = maxf(float(it.get("scale", 1.0)), 0.0001)
	var d: Vector3 = Vector3(p.x - float(it.get("x", 0.0)), 0.0, p.y - float(it.get("z", 0.0)))
	var l: Vector3 = basis_of(it).inverse() * d
	var k: float = shrink / s
	return l.x >= aabb.position.x + k and l.x <= aabb.end.x - k and l.z >= aabb.position.z + k and l.z <= aabb.end.z - k


## Retangulo XZ (mundo) que contem a pegada girada do item.
static func bounds_xz(it: Dictionary, aabb: AABB) -> Rect2:
	var b: Basis = basis_of(it)
	var o: Vector3 = Vector3(float(it.get("x", 0.0)), 0.0, float(it.get("z", 0.0)))
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for i: int in 8:
		var w: Vector3 = o + b * aabb.get_endpoint(i)
		lo = Vector2(minf(lo.x, w.x), minf(lo.y, w.z))
		hi = Vector2(maxf(hi.x, w.x), maxf(hi.y, w.z))
	return Rect2(lo, hi - lo)


## Altura (m, mundo) do modelo do item acima da base.
static func height_of(it: Dictionary, aabb: AABB) -> float:
	return aabb.end.y * float(it.get("scale", 1.0))


## Mundo (generate_world) da semente, uma vez por semente; {} (e `err` preenchido) se falhar.
static func world(seed: int, err: Array) -> Dictionary:
	if _worlds.has(seed):
		return _worlds[seed]
	if not ResourceLoader.exists(GENERATOR):
		err.append("contrato: falta %s" % GENERATOR)
		return {}
	var gen: GDScript = load(GENERATOR) as GDScript
	var r: Resource = rules()
	var lib: Resource = library()
	if gen == null or r == null or lib == null or not gen.has_method(&"generate_world"):
		err.append("contrato: generate_world / regras / biblioteca indisponiveis")
		return {}
	var w: Variant = gen.call(&"generate_world", r, lib, seed)
	if not (w is Dictionary):
		err.append("contrato: generate_world deveria devolver Dictionary")
		return {}
	_worlds[seed] = w
	return w


## Itens que o jogo desenha como estrutura de uma semente, por categoria (etiqueta `rule`):
## {"rocha": [item...], ..., "ponte": [...], "vau": [...]} (blocos em `blockers`, travessias em `items`).
static func by_category(w: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for v: Variant in w.get("blockers", []):
		var it: Dictionary = v
		var k: String = str(it.get("rule", ""))
		if not out.has(k):
			out[k] = []
		(out[k] as Array).append(it)
	for v: Variant in w.get("items", []):
		var it: Dictionary = v
		var k: String = str(it.get("rule", ""))
		if k == KEY_BRIDGE or k == KEY_FORD:
			if not out.has(k):
				out[k] = []
			(out[k] as Array).append(it)
	return out
