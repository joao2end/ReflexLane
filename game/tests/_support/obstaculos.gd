extends RefCounted
## D-119 (obstaculos e estruturas do mundo aberto com os modelos baixados): apoio estatico dos testes
## (tests/CONTRATO_obstaculos_modelos.md). Nao e teste. Uso:
## const Obs = preload("res://tests/_support/obstaculos.gd").

const QUATERNIUS_DIR: String = "res://assets/natureza"
const KENNEY_DIR: String = "res://assets/natureza_kenney"
const KENNEY_MANIFEST: String = "res://assets/natureza_kenney/manifest.json"
const QUATERNIUS_MANIFEST: String = "res://assets/natureza/manifest.json"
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
const ALLOWED: Dictionary = {
	"rocha": ["^rock_large[A-Z]$", "^rock_tall[A-Z]$", "^stone_[A-Za-z]+$", "^Rock_[0-9]+$", "^Rock_Moss_[0-9]+$"],
	"ruina": ["^statue_(column|columnDamaged|obelisk|block)$", "^stone_[A-Za-z]+$"],
	"bosque": ["^(CommonTree|PineTree|BirchTree)_[0-9]+$", "^tree_[A-Za-z]+$", "^(Bush|BushBerries)_[0-9]+$",
		"^plant_bush[A-Za-z]*$", "^TreeStump[A-Za-z_]*$", "^stump_[A-Za-z]+$"],
	"borda_rocha": ["^cliff_[A-Za-z]+$"],
	"borda_floresta": ["^(CommonTree|PineTree|BirchTree)_[0-9]+$", "^tree_[A-Za-z]+$", "^(Bush|BushBerries)_[0-9]+$",
		"^plant_bush[A-Za-z]*$", "^TreeStump[A-Za-z_]*$", "^stump_[A-Za-z]+$"],
	"canteiro": ["^(Rock|Rock_Moss)_[0-9]+$", "^(Bush|BushBerries)_[0-9]+$", "^Plant_[0-9]+$", "^Flowers$",
		"^Grass[A-Za-z_0-9]*$", "^TreeStump[A-Za-z_]*$", "^(stone|rock)_small[A-Za-z]*$", "^plant_[A-Za-z]+$",
		"^stump_[A-Za-z]+$", "^grass[A-Za-z]*$"],
	"ponte": ["^bridge_(stone|wood)[A-Za-z]*$"],
	"vau": ["^path_stone[A-Za-z]*$", "^stone_smallFlat[A-Z]$"],
}
## Modelos de pegada grande o bastante para contar como "estrutura" ao cobrir a area bloqueada.
const MIN_COVER_HEIGHT: float = 0.6
## Props procedurais que a D-119 deixa so como detalhe pequeno (cristais) e juncos da agua.
const PROCEDURAL_ACCENTS: PackedStringArray = ["cristal_violeta", "junco"]
const ACCENT_MAX_HEIGHT: float = 1.2
## Ids procedurais que nao podem mais aparecer no mundo aberto (D-119).
const FORBIDDEN_PROCEDURAL: PackedStringArray = ["ilha_pedra", "muro_pedra_baixo", "ruina_coluna", "ruina_arco",
	"piso_liso", "piso_fundo", "obstaculo_baixo"]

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


static func _names(m: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var models: Variant = m.get("models", [])
	if models is Array:
		for v: Variant in models:
			if v is Dictionary and str((v as Dictionary).get("name", "")) != "":
				out[str((v as Dictionary)["name"])] = v
	return out


## "quaternius" | "kenney" | "" : o id e um .glb baixado (arquivo + entrada no manifesto da pasta).
static func source_of(id: String) -> String:
	if _names(quaternius_manifest()).has(id) and ResourceLoader.exists(QUATERNIUS_DIR.path_join(id + ".glb")):
		return "quaternius"
	if _names(kenney_manifest()).has(id) and ResourceLoader.exists(KENNEY_DIR.path_join(id + ".glb")):
		return "kenney"
	return ""


static func path_of(id: String) -> String:
	match source_of(id):
		"quaternius":
			return QUATERNIUS_DIR.path_join(id + ".glb")
		"kenney":
			return KENNEY_DIR.path_join(id + ".glb")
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
