extends "res://tests/_support/contract_test.gd"
## D-107 (Kiting): o mapa e montado por modulos semanticos, com regras e semente.
## - Tipos de terreno (laje, grama, trilha, agua, rocha, clareira) sao dados (TerrainType: id, cor do
##   estilo B, walkable), num campo de tipos com formas organicas (nao celulas), bordas suaves e
##   deterministico por semente. Agua so fora do andavel (ou so visual).
## - O chao e um unico material misturado (Chao3D: mascara de tipos mais fina que a celula + ruido),
##   sem ladrilhos por celula com emendas retas.
## - Modulos de assets com etiquetas (AssetModule) e regras por tipo (PlacementRule: lista de
##   permissao, densidade, espacamento minimo, faixas de escala e giro, afinidade e evitacao).
## - Gerador com semente (SemanticMapGenerator.generate): mesma semente, mesmo mapa; sementes
##   diferentes, mapas diferentes, e as regras valem em 20 sementes; afinidades medidas na soma.
## - Proibicoes: nada em ponto andavel, arvore alta longe da rota, nada alto do lado da camera.
## - Partida: semente nova por partida (opcao nos dados e no scenario_setup para fixar), montada uma
##   vez, MultiMesh, dentro do tempo de geracao e do teto de instancias. A lista fixa offline sai.
## A geometria de jogo nao muda (guarda: test_mapa_semantico_guardas.gd).
## Contrato: tests/CONTRATO_mapa_semantico.md.

const Deco = preload("res://tests/_support/decoracao.gd")
const Estilo = preload("res://tests/_support/estilo_d104.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const MODE_SCRIPT: String = "res://src/modes/kiting/kiting_mode.gd"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const LAYOUT: String = "res://data/terreno/layouts/kiting_futurista.json"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const RULES_SCRIPT: String = "res://src/core/semantic_map_rules.gd"
const TYPE_SCRIPT: String = "res://src/core/terrain_type.gd"
const ASSET_SCRIPT: String = "res://src/core/asset_module.gd"
const RULE_SCRIPT: String = "res://src/core/placement_rule.gd"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const DECO_BUILDER: String = "res://src/core/decoration_builder.gd"
const MAP_SCRIPT: String = "res://src/core/terrain_map.gd"
const LAYOUT_BUILDER: String = "res://src/core/terrain_builder.gd"
const OLD_DATA: String = "res://data/terreno/decoracao/kiting_futurista.json"
const OLD_DATA_REF: String = "decoracao/kiting_futurista.json"
const OLD_GENERATOR: String = "art/terreno/gerar_decoracao_kiting.py"
const ARENA_NODE: String = "Arena3D"
const DECO_NODE: String = "Decoracao3D"
const GROUND_NODE: String = "Chao3D"
const MODE_API: PackedStringArray = ["get_map_bounds", "is_walkable", "get_ground_height", "get_player"]

const TYPE_IDS: PackedStringArray = ["laje", "grama", "trilha", "agua", "rocha", "clareira"]
const ASSET_TAGS: PackedStringArray = ["arvore", "arbusto", "pedra", "grama", "flor", "junco", "cristal",
	"ruina", "poste_runa"]
const WALKABLE_REF: String = "andavel"

## Sementes: 20 para as regras; 3 para a varredura fina do campo; 4 montando a decoracao.
const SEED0: int = 1001
const SEEDS_N: int = 20
const FIELD_SEEDS: Array[int] = [1001, 1002, 1003]
const WALK_SEEDS: Array[int] = [1001, 1002, 1003, 1004, 1005]
const CAMERA_SEEDS: Array[int] = [1001, 1006, 1011, 1016]
const TIME_SEEDS: Array[int] = [2001, 2002, 2003, 2004, 2005]
const MODE_SEED: int = 1001
const DATA_SEED: int = 4242

# --- dados ---------------------------------------------------------------------------------
const MAX_GEN_MS: float = 50.0
const MIN_INSTANCES_CAP: int = 60
const MAX_INSTANCES_CAP: int = 2000
const MIN_OUTER: float = 8.0
const MAX_OUTER: float = 32.0
## Cores (estilo B).
const STONE_TOL: float = 0.12
const WATER_HUE_TOL: float = 0.06
const WATER_MIN_SAT: float = 0.3
const WATER_MAX_LUMA: float = 0.4
const GRASS_HUE: Vector2 = Vector2(0.25, 0.55)
const GRASS_MAX_V: float = 0.5
const TRAIL_HUE: Vector2 = Vector2(0.02, 0.17)
const TRAIL_GRAY_SAT: float = 0.2
const TRAIL_MAX_LUMA: float = 0.3
const CLEAR_HUE: Vector2 = Vector2(0.2, 0.55)
const CLEAR_GRAY_SAT: float = 0.15
const CLEAR_MAX_LUMA: float = 0.35
const MIN_TYPE_COLOR_DIST: float = 0.03
const MIN_MARKER_LUMA_GAP: float = 0.2
const MIN_RED_HUE_GAP: float = 0.1
const SAT_COLORED: float = 0.15

# --- campo ---------------------------------------------------------------------------------
const GRID_COARSE: float = 1.0
const GRID_FINE: float = 0.5
const FIELD_SWEEP_GROW: float = 4.0
const MAX_CELL_EDGE_FRAC: float = 0.45
const MIN_AXIS_FRAC: float = 0.2
const MIN_BOUNDARIES: int = 50
const MAX_WEIGHT_STEP: float = 0.5
const WEIGHT_SUM_TOL: float = 0.02
const MIN_LAJE_WALK_SHARE: float = 0.2
const MIN_WALK_TYPES: int = 2
const MIN_WALK_TYPE_SHARE: float = 0.02
const MIN_FIELD_DIFF: float = 0.05

# --- itens ---------------------------------------------------------------------------------
const MIN_Y: float = -0.2
const MAX_Y: float = 2.5
const MIN_NATURE: int = 60
const DENSITY_SLACK: float = 1.25
const DENSITY_EXTRA: int = 3
const FOOT_STEP: float = 0.25
const WALK_STEP: float = 0.5
const ON_ISLAND_GROW: float = 0.5
## Arvore alta (topo > TALL_TREE m) com a pegada a >= TREE_ROUTE_GAP m de ponto andavel.
const TALL_TREE: float = 2.5
const TREE_ROUTE_GAP: float = 2.0
## Visao (mesma regra de test_decoracao_kiting).
const CAM_PITCH_DEG: float = -55.0
const CAM_YAW_DEG: float = 45.0
const VIS_H: float = 1.0
const VIS_RAY: float = 8.0
const VIS_EVERY: int = 2
const MAX_OCCLUDED: float = 0.01
const BIN: float = 4.0

# --- afinidades ----------------------------------------------------------------------------
const MIN_TAG_ITEMS: int = 10
const REED_WATER_DIST: float = 2.5
const REED_MIN_FRAC: float = 0.8
const ROCK_WATER_DIST: float = 4.0
const ROCK_ENRICH: float = 1.5
const TREE_WATER_DIST: float = 8.0
const TREE_ENRICH: float = 1.3
const FLOWER_MIN_FRAC: float = 0.5
const FLOWER_ENRICH: float = 2.0
const POST_TRAIL_DIST: float = 2.5
const POST_MIN_FRAC: float = 0.8
const ENRICH_CAP: float = 0.95
const BASE_GRID: float = 2.0

# --- chao ----------------------------------------------------------------------------------
const MIN_TEXELS_PER_M: float = 2.0
const MAX_GROUND_MESHES: int = 2
const MAX_GROUND_DRAWS: int = 2
const MAX_GROUND_TRIS: int = 60000
const FLOOR_NY: float = 0.7
const FLOOR_TOL: float = 0.1
const TILE_TOL: float = 0.15
const COLOR_TOL: float = 0.01
const FRAMES: int = 60

static var _gen_cache: Dictionary = {}
static var _grid_cache: Dictionary = {}
static var _aabb_cache: Dictionary = {}


# === apoio ======================================================================================

func _library() -> Resource:
	if not ResourceLoader.exists(LIBRARY):
		fail_test("contrato: falta %s" % LIBRARY)
		return null
	return load(LIBRARY)


func _layout() -> Dictionary:
	var tb: GDScript = need_script(LAYOUT_BUILDER)
	if tb == null:
		return {}
	var d: Variant = tb.call(&"load_layout", LAYOUT)
	return d if d is Dictionary else {}


func _rules() -> Resource:
	if not ResourceLoader.exists(RULES_DATA):
		fail_test("contrato: falta %s (SemanticMapRules do Kiting, D-107)" % RULES_DATA)
		return null
	var r: Resource = load(RULES_DATA)
	if r == null:
		fail_test("contrato: %s nao carregou" % RULES_DATA)
		return null
	for p: String in ["terrain_types", "assets", "rules", "map_seed", "max_generation_ms", "max_instances", "outer_margin"]:
		if not need_prop(r, p):
			return null
	return r


func _map() -> RefCounted:
	var tm: GDScript = need_script(MAP_SCRIPT)
	var lib: Resource = _library()
	var layout: Dictionary = _layout()
	if tm == null or lib == null or layout.is_empty():
		return null
	return tm.call(&"for_layout", layout, lib) as RefCounted


func _bounds() -> Rect2:
	var map: RefCounted = _map()
	return map.get("bounds") if map != null else Rect2()


## Saida do gerador para `seed` (em cache; o gerador e deterministico). {} e falha se faltar.
func _generate(seed: int, fresh: bool = false) -> Dictionary:
	if not fresh and _gen_cache.has(seed):
		return _gen_cache[seed]
	var g: GDScript = need_script(GENERATOR)
	var rules: Resource = _rules()
	var lib: Resource = _library()
	var layout: Dictionary = _layout()
	if g == null or rules == null or lib == null or layout.is_empty() or not need_method(g, "generate"):
		return {}
	var out: Variant = g.call(&"generate", layout, lib, rules, seed)
	if not (out is Dictionary) or not (out as Dictionary).has("items") or not (out as Dictionary).has("field"):
		fail_test("contrato: SemanticMapGenerator.generate devolve {seed, field, items}")
		return {}
	var f: Object = (out as Dictionary)["field"] as Object
	for meth: String in ["type_at", "weights_at", "get_rect"]:
		if not need_method(f, meth):
			return {}
	if not fresh:
		_gen_cache[seed] = out
	return out


func _items(g: Dictionary) -> Array:
	return g.get("items", []) if g.get("items", []) is Array else []


func _type(f: Object, x: float, z: float) -> String:
	return str(f.call(&"type_at", x, z))


## Grade de tipos de 1 m sobre o retangulo do campo: {rect, cells: {Vector2i: id}}.
func _grid(seed: int) -> Dictionary:
	if _grid_cache.has(seed):
		return _grid_cache[seed]
	var g: Dictionary = _generate(seed)
	if g.is_empty():
		return {}
	var f: Object = g["field"]
	var r: Rect2 = f.call(&"get_rect")
	var cells: Dictionary = {}
	for i: int in int(r.size.x / GRID_COARSE):
		for j: int in int(r.size.y / GRID_COARSE):
			cells[Vector2i(i, j)] = _type(f, r.position.x + (float(i) + 0.5) * GRID_COARSE,
				r.position.y + (float(j) + 0.5) * GRID_COARSE)
	var out: Dictionary = {"rect": r, "cells": cells}
	_grid_cache[seed] = out
	return out


## Ha amostra do tipo `id` (grade de 1 m) a ate `d` m de (x, z)?
func _near_type(grid: Dictionary, id: String, x: float, z: float, d: float) -> bool:
	var r: Rect2 = grid["rect"]
	var cells: Dictionary = grid["cells"]
	var p: Vector2 = Vector2(x, z)
	for i: int in range(floori((x - d - r.position.x) / GRID_COARSE), floori((x + d - r.position.x) / GRID_COARSE) + 1):
		for j: int in range(floori((z - d - r.position.y) / GRID_COARSE), floori((z + d - r.position.y) / GRID_COARSE) + 1):
			if str(cells.get(Vector2i(i, j), "")) != id:
				continue
			var c: Vector2 = Vector2(r.position.x + (float(i) + 0.5) * GRID_COARSE, r.position.y + (float(j) + 0.5) * GRID_COARSE)
			if c.distance_to(p) <= d:
				return true
	return false


## Ha ponto andavel (grade de 0,5 m) a ate `d` m de (x, z)?
func _near_walk(map: RefCounted, x: float, z: float, d: float) -> bool:
	var n: int = ceili(d / WALK_STEP)
	for a: int in range(-n, n + 1):
		for b: int in range(-n, n + 1):
			var dx: float = float(a) * WALK_STEP
			var dz: float = float(b) * WALK_STEP
			if Vector2(dx, dz).length() <= d and bool(map.call(&"is_walkable", x + dx, z + dz)):
				return true
	return false


func _near_ref(grid: Dictionary, map: RefCounted, ref: String, x: float, z: float, d: float) -> bool:
	if ref == WALKABLE_REF:
		return _near_walk(map, x, z, d)
	return _near_type(grid, ref, x, z, d)


func _xf(it: Dictionary) -> Transform3D:
	var s: float = float(it.get("scale", 1.0))
	var b: Basis = Basis(Vector3.UP, deg_to_rad(float(it.get("rot", 0.0)))).scaled(Vector3(s, s, s))
	return Transform3D(b, Vector3(float(it.get("x", 0.0)), float(it.get("y", 0.0)), float(it.get("z", 0.0))))


func _aabb(id: String) -> AABB:
	if _aabb_cache.has(id):
		return _aabb_cache[id]
	var b: GDScript = need_script(DECO_BUILDER)
	var lib: Resource = _library()
	var out: AABB = AABB()
	if b != null and lib != null:
		var mesh: Mesh = b.call(&"model_mesh", id, lib) as Mesh
		if mesh != null:
			out = mesh.get_aabb()
	_aabb_cache[id] = out
	return out


func _inst(it: Dictionary) -> Dictionary:
	return {"m": str(it.get("m", "")), "xf": _xf(it), "aabb": _aabb(str(it.get("m", "")))}


func _foot(it: Dictionary) -> Rect2:
	return Deco.xz_rect(Deco.corners(_inst(it)))


func _top(it: Dictionary) -> float:
	var top: float = -INF
	for p: Vector3 in Deco.corners(_inst(it)):
		top = maxf(top, p.y)
	return top


## {asset id: tags}
func _asset_tags() -> Dictionary:
	var out: Dictionary = {}
	var r: Resource = _rules()
	if r == null:
		return out
	for a: Resource in r.get("assets"):
		if a != null:
			out[str(a.get("id"))] = PackedStringArray(a.get("tags"))
	return out


func _rule_map() -> Dictionary:
	var out: Dictionary = {}
	var r: Resource = _rules()
	if r == null:
		return out
	for ru: Resource in r.get("rules"):
		if ru != null:
			out[str(ru.get("id"))] = ru
	return out


func _type_map() -> Dictionary:
	var out: Dictionary = {}
	var r: Resource = _rules()
	if r == null:
		return out
	for t: Resource in r.get("terrain_types"):
		if t != null:
			out[str(t.get("id"))] = t
	return out


## Ilhas: componentes 4-conectados das celulas nao andaveis com centro dentro do mapa (Rect2 por celula).
func _islands() -> Array:
	var lib: Resource = _library()
	var layout: Dictionary = _layout()
	var b: Rect2 = _bounds()
	var out: Array = []
	if lib == null or layout.is_empty():
		return out
	var cs: float = float(lib.get("cell_size"))
	var inner: Dictionary = {}
	for v: Variant in layout.get("cells", []):
		var c: Dictionary = v
		var mod: Resource = lib.call(&"get_module", str(c.get("m", ""))) as Resource
		if mod == null or bool(mod.get("walkable")):
			continue
		var fp: Vector2i = mod.get("footprint")
		var r: Rect2 = Rect2(float(c.get("x", 0)) * cs, float(c.get("z", 0)) * cs, float(fp.x) * cs, float(fp.y) * cs)
		if b.has_point(r.get_center()):
			inner[Vector2i(int(c.get("x", 0)), int(c.get("z", 0)))] = r
	var seen: Dictionary = {}
	for k: Vector2i in inner:
		if seen.has(k):
			continue
		var comp: Array[Rect2] = []
		var stack: Array[Vector2i] = [k]
		seen[k] = true
		while not stack.is_empty():
			var q: Vector2i = stack.pop_back()
			comp.append(inner[q])
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = q + d
				if inner.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
		out.append(comp)
	return out


func _seeds() -> Array[int]:
	var out: Array[int] = []
	for i: int in SEEDS_N:
		out.append(SEED0 + i)
	return out


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true}
	full.merge(cfg, true)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in MODE_API:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(3)
	return m


func _child3d(m: Node, name: String) -> Node3D:
	if m == null:
		return null
	var n: Node = m.get_node_or_null(name)
	if n == null or not (n is Node3D):
		fail_test("contrato: o modo Kiting nao tem o filho Node3D %s (D-107)" % name)
		return null
	return n as Node3D


static func _to_color(v: Variant) -> Variant:
	if v is Color:
		return v
	if v is Vector3:
		return Color((v as Vector3).x, (v as Vector3).y, (v as Vector3).z)
	if v is Vector4:
		return Color((v as Vector4).x, (v as Vector4).y, (v as Vector4).z, (v as Vector4).w)
	return null


static func _in_hue(c: Color, range_h: Vector2) -> bool:
	return c.h >= range_h.x and c.h <= range_h.y


# === 1. dados ===================================================================================

func _type_color_problem(id: String, c: Color) -> String:
	match id:
		"laje":
			if Estilo.rgb_dist(c, Estilo.pedra_chao()) > STONE_TOL:
				return "laje %s: laje escura ~ pedra_chao #1d2a33 (<= %.2f)" % [c.to_html(false), STONE_TOL]
		"rocha":
			if Estilo.rgb_dist(c, Estilo.pedra_bloco()) > STONE_TOL:
				return "rocha %s: pedra ~ pedra_bloco #3a4656 (<= %.2f)" % [c.to_html(false), STONE_TOL]
		"agua":
			if Estilo.hue_gap(c, Palette.AGUA_BASE) > WATER_HUE_TOL or c.s < WATER_MIN_SAT or c.get_luminance() > WATER_MAX_LUMA:
				return "agua %s: ciano/azul-petroleo da agua_base, saturada e escura (luminancia <= %.2f)" % [c.to_html(false), WATER_MAX_LUMA]
		"grama":
			if not _in_hue(c, GRASS_HUE) or c.v > GRASS_MAX_V:
				return "grama %s: verde ao luar puxado para azul-petroleo (matiz %s, V <= %.2f)" % [c.to_html(false), GRASS_HUE, GRASS_MAX_V]
		"trilha":
			if not (_in_hue(c, TRAIL_HUE) or c.s < TRAIL_GRAY_SAT) or c.get_luminance() > TRAIL_MAX_LUMA:
				return "trilha %s: terra escura (matiz %s ou cinza; luminancia <= %.2f)" % [c.to_html(false), TRAIL_HUE, TRAIL_MAX_LUMA]
		"clareira":
			if not (_in_hue(c, CLEAR_HUE) or c.s < CLEAR_GRAY_SAT) or c.get_luminance() > CLEAR_MAX_LUMA:
				return "clareira %s: verde/azul-petroleo calmo (luminancia <= %.2f)" % [c.to_html(false), CLEAR_MAX_LUMA]
	return ""


func test_scripts_das_classes_semanticas_existem() -> void:
	for p: String in [RULES_SCRIPT, TYPE_SCRIPT, ASSET_SCRIPT, RULE_SCRIPT, GENERATOR]:
		need_script(p)
	assert_not_null(_rules(), "dados do mapa semantico do Kiting")


func test_tipos_de_terreno_sao_modulos_de_dados_com_cor_do_estilo_b() -> void:
	var r: Resource = _rules()
	if r == null:
		return
	var types: Dictionary = {}
	var problems: PackedStringArray = []
	for t: Resource in r.get("terrain_types"):
		if t == null:
			problems.append("tipo nulo em terrain_types")
			continue
		for p: String in ["id", "color", "walkable", "tags"]:
			if not need_prop(t, p):
				return
		var id: String = str(t.get("id"))
		if types.has(id):
			problems.append("id de tipo repetido: %s" % id)
		types[id] = t
	for id: String in TYPE_IDS:
		if not types.has(id):
			problems.append("falta o tipo de terreno '%s' (D-107)" % id)
			continue
		var c: Color = (types[id] as Resource).get("color")
		var p: String = _type_color_problem(id, c)
		if p != "":
			problems.append(p)
	var ids: Array = types.keys()
	for i: int in ids.size():
		var a: Resource = types[ids[i]]
		var ca: Color = a.get("color")
		for j: int in range(i + 1, ids.size()):
			var cb: Color = (types[ids[j]] as Resource).get("color")
			if Estilo.rgb_dist(ca, cb) < MIN_TYPE_COLOR_DIST:
				problems.append("tipos %s e %s com a mesma cor (%s): o chao precisa mostrar a diferenca" % [ids[i], ids[j], ca.to_html(false)])
		if bool(a.get("walkable")):
			for mk: String in ["time_aliado", "time_inimigo", "alcance"]:
				var m: Color = Palette.ALL[mk]
				if m.get_luminance() - ca.get_luminance() < MIN_MARKER_LUMA_GAP:
					problems.append("tipo andavel %s %s: pouco contraste com %s" % [ids[i], ca.to_html(false), mk])
			if ca.s >= SAT_COLORED and Estilo.hue_gap(ca, Palette.TIME_INIMIGO) < MIN_RED_HUE_GAP:
				problems.append("tipo andavel %s %s: matiz perto do vermelho inimigo" % [ids[i], ca.to_html(false)])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_assets_com_etiquetas_e_regras_por_tipo() -> void:
	var r: Resource = _rules()
	var b: GDScript = need_script(DECO_BUILDER)
	var lib: Resource = _library()
	if r == null or b == null or lib == null:
		return
	var problems: PackedStringArray = []
	var assets: Dictionary = {}
	var tags: Dictionary = {}
	for a: Resource in r.get("assets"):
		if a == null or not need_prop(a, "id") or not need_prop(a, "tags"):
			return
		var id: String = str(a.get("id"))
		if assets.has(id):
			problems.append("asset repetido: %s" % id)
		assets[id] = true
		for t: String in PackedStringArray(a.get("tags")):
			tags[t] = true
		var mesh: Mesh = b.call(&"model_mesh", id, lib) as Mesh
		if mesh == null or mesh.get_surface_count() == 0:
			problems.append("asset %s: nao e modelo do manifesto da natureza nem modulo da biblioteca (DecorationBuilder.model_mesh)" % id)
	for t: String in ASSET_TAGS:
		if not tags.has(t):
			problems.append("nenhum asset com a etiqueta '%s' (D-107)" % t)
	var types: Dictionary = _type_map()
	var per_type: Dictionary = {}
	var rule_ids: Dictionary = {}
	for ru: Resource in r.get("rules"):
		if ru == null:
			problems.append("regra nula")
			continue
		for p: String in ["id", "terrain", "assets", "density", "min_spacing", "scale_range", "yaw_range",
				"affinity", "affinity_distance", "avoid", "avoid_distance"]:
			if not need_prop(ru, p):
				return
		var id: String = str(ru.get("id"))
		if rule_ids.has(id):
			problems.append("regra repetida: %s" % id)
		rule_ids[id] = true
		var ter: String = str(ru.get("terrain"))
		if not types.has(ter):
			problems.append("regra %s: tipo de terreno desconhecido '%s'" % [id, ter])
		per_type[ter] = true
		var al: PackedStringArray = PackedStringArray(ru.get("assets"))
		if al.is_empty():
			problems.append("regra %s sem assets permitidos" % id)
		for aid: String in al:
			if not assets.has(aid):
				problems.append("regra %s: asset desconhecido %s" % [id, aid])
		if float(ru.get("density")) < 0.0:
			problems.append("regra %s: densidade negativa" % id)
		if float(ru.get("min_spacing")) <= 0.0:
			problems.append("regra %s: espacamento minimo > 0" % id)
		var sr: Vector2 = ru.get("scale_range")
		if sr.x <= 0.0 or sr.y < sr.x:
			problems.append("regra %s: scale_range invalida %s" % [id, sr])
		var yr: Vector2 = ru.get("yaw_range")
		if yr.y < yr.x or yr.y - yr.x > 360.0:
			problems.append("regra %s: yaw_range invalida %s" % [id, yr])
		for f: String in ["affinity", "avoid"]:
			var ref: String = str(ru.get(f))
			if ref != "" and ref != WALKABLE_REF and not types.has(ref):
				problems.append("regra %s: %s '%s' nao e tipo nem '%s'" % [id, f, ref, WALKABLE_REF])
	for id: String in TYPE_IDS:
		if not per_type.has(id):
			problems.append("nenhuma regra para o tipo %s" % id)
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_dados_de_semente_tempo_e_teto() -> void:
	var r: Resource = _rules()
	if r == null:
		return
	assert_eq(int(r.get("map_seed")), -1, "D-107: por padrao a partida usa uma semente nova (map_seed = -1 nos dados)")
	var ms: float = float(r.get("max_generation_ms"))
	assert_true(ms > 0.0 and ms <= MAX_GEN_MS, "max_generation_ms em (0; %.0f] (veio %.1f)" % [MAX_GEN_MS, ms])
	var cap: int = int(r.get("max_instances"))
	assert_true(cap >= MIN_INSTANCES_CAP and cap <= MAX_INSTANCES_CAP, "max_instances em [%d; %d] (veio %d)" % [MIN_INSTANCES_CAP, MAX_INSTANCES_CAP, cap])
	var om: float = float(r.get("outer_margin"))
	assert_true(om >= MIN_OUTER and om <= MAX_OUTER, "outer_margin em [%.0f; %.0f] (veio %.1f)" % [MIN_OUTER, MAX_OUTER, om])


# === 2. campo de tipos ==========================================================================

func test_campo_tem_os_seis_tipos_em_cada_semente() -> void:
	var r: Resource = _rules()
	if r == null:
		return
	var want: Rect2 = _bounds().grow(float(r.get("outer_margin")))
	var problems: PackedStringArray = []
	for s: int in _seeds():
		var grid: Dictionary = _grid(s)
		if grid.is_empty():
			return
		var rect: Rect2 = grid["rect"]
		if not rect.grow(0.01).encloses(want):
			problems.append("semente %d: o campo %s nao cobre o mapa + outer_margin %s" % [s, rect, want])
		var seen: Dictionary = {}
		for k: Vector2i in grid["cells"]:
			seen[(grid["cells"] as Dictionary)[k]] = true
		for id: String in TYPE_IDS:
			if not seen.has(id):
				problems.append("semente %d: sem %s no campo (tipos: %s)" % [s, id, seen.keys()])
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 12)))


func test_campo_organico_com_bordas_suaves() -> void:
	# Fronteiras em celulas dariam 100% dos pares cruzando uma aresta de celula; formas organicas ~25%.
	var lib: Resource = _library()
	if lib == null:
		return
	var cs: float = float(lib.get("cell_size"))
	var area: Rect2 = _bounds().grow(FIELD_SWEEP_GROW)
	var problems: PackedStringArray = []
	for s: int in FIELD_SEEDS:
		var g: Dictionary = _generate(s)
		if g.is_empty():
			return
		var f: Object = g["field"]
		var nx: int = int(area.size.x / GRID_FINE)
		var nz: int = int(area.size.y / GRID_FINE)
		var types: Array = []
		var weights: Array = []
		var bad_sum: int = 0
		var bad_arg: int = 0
		for j: int in nz:
			for i: int in nx:
				var x: float = area.position.x + (float(i) + 0.5) * GRID_FINE
				var z: float = area.position.y + (float(j) + 0.5) * GRID_FINE
				var w: Dictionary = f.call(&"weights_at", x, z)
				var best: String = ""
				var bw: float = -1.0
				var sum: float = 0.0
				for k: Variant in w:
					sum += float(w[k])
					if float(w[k]) > bw:
						bw = float(w[k])
						best = str(k)
				if absf(sum - 1.0) > WEIGHT_SUM_TOL:
					bad_sum += 1
				if (i + j) % 7 == 0 and _type(f, x, z) != best:
					bad_arg += 1
				types.append(best)
				weights.append(w)
		var total: int = 0
		var edge: int = 0
		var horiz: int = 0
		var vert: int = 0
		var max_step: float = 0.0
		for j: int in nz:
			for i: int in nx:
				var k: int = j * nx + i
				for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
					if i + d.x >= nx or j + d.y >= nz:
						continue
					var k2: int = (j + d.y) * nx + i + d.x
					var wa: Dictionary = weights[k]
					var wb: Dictionary = weights[k2]
					for key: Variant in wa:
						max_step = maxf(max_step, absf(float(wa[key]) - float(wb.get(key, 0.0))))
					for key: Variant in wb:
						max_step = maxf(max_step, absf(float(wb[key]) - float(wa.get(key, 0.0))))
					if types[k] == types[k2]:
						continue
					total += 1
					var xa: float = area.position.x + (float(i) + 0.5) * GRID_FINE
					var za: float = area.position.y + (float(j) + 0.5) * GRID_FINE
					var crosses: bool = false
					if d.x == 1:
						horiz += 1
						crosses = floori(xa / cs) != floori((xa + GRID_FINE) / cs)
					else:
						vert += 1
						crosses = floori(za / cs) != floori((za + GRID_FINE) / cs)
					if crosses:
						edge += 1
		var edge_frac: float = float(edge) / float(maxi(total, 1))
		gut.p("semente %d: %d fronteiras, %.0f%% em aresta de celula, horizontais %d, verticais %d, maior passo de peso %.2f" % [
			s, total, edge_frac * 100.0, horiz, vert, max_step])
		if total < MIN_BOUNDARIES:
			problems.append("semente %d: so %d fronteiras entre tipos no mapa (>= %d)" % [s, total, MIN_BOUNDARIES])
			continue
		if edge_frac > MAX_CELL_EDGE_FRAC:
			problems.append("semente %d: %.0f%% das fronteiras caem em arestas de celula (<= %.0f%%): tipos em quadrados, nao em manchas" % [s, edge_frac * 100.0, MAX_CELL_EDGE_FRAC * 100.0])
		if float(horiz) / float(total) < MIN_AXIS_FRAC or float(vert) / float(total) < MIN_AXIS_FRAC:
			problems.append("semente %d: fronteiras quase so num eixo (h %d, v %d): faixas retas, nao curvas" % [s, horiz, vert])
		if max_step > MAX_WEIGHT_STEP:
			problems.append("semente %d: peso de tipo salta %.2f em 0,5 m (<= %.2f): borda dura, nao misturada" % [s, max_step, MAX_WEIGHT_STEP])
		if bad_sum > 0:
			problems.append("semente %d: %d pontos com pesos que nao somam 1" % [s, bad_sum])
		if bad_arg > 0:
			problems.append("semente %d: %d pontos com type_at diferente do maior peso" % [s, bad_arg])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_tipos_do_chao_andavel() -> void:
	var map: RefCounted = _map()
	var types: Dictionary = _type_map()
	if map == null or types.is_empty():
		if map != null:
			fail_test("contrato: sem tipos de terreno")
		return
	var b: Rect2 = map.get("bounds")
	var problems: PackedStringArray = []
	for s: int in WALK_SEEDS:
		var g: Dictionary = _generate(s)
		if g.is_empty():
			return
		var f: Object = g["field"]
		var count: Dictionary = {}
		var walk: int = 0
		var bad: Dictionary = {}
		for i: int in int(b.size.x / GRID_COARSE):
			for j: int in int(b.size.y / GRID_COARSE):
				var x: float = b.position.x + (float(i) + 0.5) * GRID_COARSE
				var z: float = b.position.y + (float(j) + 0.5) * GRID_COARSE
				if not bool(map.call(&"is_walkable", x, z)):
					continue
				walk += 1
				var t: String = _type(f, x, z)
				count[t] = int(count.get(t, 0)) + 1
				var tr: Resource = types.get(t, null)
				if tr == null or not bool(tr.get("walkable")):
					bad[t] = Vector2(x, z)
		for t: String in bad:
			problems.append("semente %d: tipo %s (walkable = false ou desconhecido) em ponto andavel, ex.: %s" % [s, t, bad[t]])
		var laje: float = float(count.get("laje", 0)) / float(maxi(walk, 1))
		if laje < MIN_LAJE_WALK_SHARE:
			problems.append("semente %d: laje so em %.0f%% do chao andavel (>= %.0f%%, D-104)" % [s, laje * 100.0, MIN_LAJE_WALK_SHARE * 100.0])
		var big: int = 0
		for t: String in count:
			if float(count[t]) / float(maxi(walk, 1)) >= MIN_WALK_TYPE_SHARE:
				big += 1
		if big < MIN_WALK_TYPES:
			problems.append("semente %d: chao andavel com so %d tipo(s) (>= %d com >= %.0f%%): %s" % [s, big, MIN_WALK_TYPES, MIN_WALK_TYPE_SHARE * 100.0, count])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_gerador_deterministico_por_semente() -> void:
	var a: Dictionary = _generate(SEED0)
	var b: Dictionary = _generate(SEED0, true)
	if a.is_empty() or b.is_empty():
		return
	assert_eq(JSON.stringify(_items(a)), JSON.stringify(_items(b)), "mesma semente, mesmos itens")
	var fa: Object = a["field"]
	var fb: Object = b["field"]
	var r: Rect2 = fa.call(&"get_rect")
	var diff: int = 0
	for i: int in int(r.size.x / 2.0):
		for j: int in int(r.size.y / 2.0):
			var x: float = r.position.x + float(i) * 2.0 + 0.7
			var z: float = r.position.y + float(j) * 2.0 + 0.3
			if _type(fa, x, z) != _type(fb, x, z):
				diff += 1
	assert_eq(diff, 0, "mesma semente, mesmo campo de tipos")
	var sigs: Dictionary = {}
	for s: int in _seeds():
		var g: Dictionary = _generate(s)
		if g.is_empty():
			return
		sigs[JSON.stringify(_items(g))] = s
	assert_eq(sigs.size(), SEEDS_N, "sementes diferentes, mapas diferentes (%d listas distintas de %d)" % [sigs.size(), SEEDS_N])
	var g1: Dictionary = _grid(SEED0)
	var g2: Dictionary = _grid(SEED0 + 1)
	var n: int = 0
	var d: int = 0
	for k: Vector2i in g1["cells"]:
		n += 1
		if (g1["cells"] as Dictionary)[k] != (g2["cells"] as Dictionary).get(k, ""):
			d += 1
	assert_gte(float(d) / float(maxi(n, 1)), MIN_FIELD_DIFF, "sementes diferentes mudam o campo de tipos (%d de %d amostras)" % [d, n])


# === 4. regras semanticas em 20 sementes ========================================================

func test_regras_de_colocacao_em_20_sementes() -> void:
	var rules: Resource = _rules()
	var map: RefCounted = _map()
	if rules == null or map == null:
		return
	var rmap: Dictionary = _rule_map()
	var nature: Dictionary = Deco.nature_models()
	var islands: Array = _islands()
	var cap: int = int(rules.get("max_instances"))
	var problems: PackedStringArray = []
	var live: Dictionary = {}
	for s: int in _seeds():
		var g: Dictionary = _generate(s)
		if g.is_empty():
			return
		var f: Object = g["field"]
		var grid: Dictionary = _grid(s)
		var rect: Rect2 = f.call(&"get_rect")
		var items: Array = _items(g)
		if items.size() > cap:
			problems.append("semente %d: %d itens > max_instances %d" % [s, items.size(), cap])
		var by_rule: Dictionary = {}
		var nat: int = 0
		var on_island: Dictionary = {}
		for v: Variant in items:
			var it: Dictionary = v if v is Dictionary else {}
			var miss: PackedStringArray = []
			for fld: String in ["m", "x", "z", "y", "rot", "scale", "t", "rule"]:
				if not it.has(fld):
					miss.append(fld)
			if not miss.is_empty():
				problems.append("semente %d: item sem %s: %s" % [s, ", ".join(miss), it])
				continue
			var rid: String = str(it["rule"])
			var ru: Resource = rmap.get(rid, null)
			var x: float = float(it["x"])
			var z: float = float(it["z"])
			var tag: String = "semente %d, %s (%s) em (%.1f, %.1f)" % [s, it["m"], rid, x, z]
			if ru == null:
				problems.append("%s: regra desconhecida" % tag)
				continue
			if not by_rule.has(rid):
				by_rule[rid] = []
			(by_rule[rid] as Array).append(Vector2(x, z))
			live[rid] = int(live.get(rid, 0)) + (1 if (by_rule[rid] as Array).size() == 1 else 0)
			if nature.has(str(it["m"])):
				nat += 1
			var here: String = _type(f, x, z)
			if str(it["t"]) != str(ru.get("terrain")) or here != str(it["t"]):
				problems.append("%s: tipo do item %s, da regra %s, do campo %s" % [tag, it["t"], ru.get("terrain"), here])
			if not PackedStringArray(ru.get("assets")).has(str(it["m"])):
				problems.append("%s: asset fora da lista de permissao da regra" % tag)
			var sr: Vector2 = ru.get("scale_range")
			var sc: float = float(it["scale"])
			if sc < sr.x - 0.001 or sc > sr.y + 0.001:
				problems.append("%s: escala %.2f fora de %s" % [tag, sc, sr])
			var yr: Vector2 = ru.get("yaw_range")
			var width: float = yr.y - yr.x
			if width < 359.99:
				var dy: float = fposmod(float(it["rot"]) - yr.x, 360.0)
				if dy > width + 0.01 and dy < 359.99:
					problems.append("%s: giro %.1f fora de %s" % [tag, float(it["rot"]), yr])
			if not rect.grow(0.01).has_point(Vector2(x, z)):
				problems.append("%s: fora do campo %s" % [tag, rect])
			var y: float = float(it["y"])
			if y < MIN_Y or y > MAX_Y:
				problems.append("%s: y = %.2f fora de [%.1f; %.1f]" % [tag, y, MIN_Y, MAX_Y])
			var aff: String = str(ru.get("affinity"))
			if aff != "" and not _near_ref(grid, map, aff, x, z, float(ru.get("affinity_distance"))):
				problems.append("%s: longe de %s (afinidade <= %.1f m)" % [tag, aff, float(ru.get("affinity_distance"))])
			var av: String = str(ru.get("avoid"))
			if av != "" and float(ru.get("avoid_distance")) > 0.0 and _near_ref(grid, map, av, x, z, float(ru.get("avoid_distance")) - 0.01):
				problems.append("%s: perto de %s (evitar < %.1f m)" % [tag, av, float(ru.get("avoid_distance"))])
			for ii: int in islands.size():
				for cr: Rect2 in islands[ii]:
					if cr.grow(ON_ISLAND_GROW).has_point(Vector2(x, z)):
						on_island[ii] = true
		if nat < MIN_NATURE:
			problems.append("semente %d: so %d itens de natureza (>= %d, D-101)" % [s, nat, MIN_NATURE])
		for ii: int in islands.size():
			if not on_island.has(ii):
				problems.append("semente %d: ilha em %s sem nada em cima (D-103/D-104)" % [s, (islands[ii] as Array)[0].position])
		# Espacamento (Poisson) e densidade por regra.
		var area: Dictionary = {}
		for k: Vector2i in grid["cells"]:
			var t: String = (grid["cells"] as Dictionary)[k]
			area[t] = float(area.get(t, 0.0)) + GRID_COARSE * GRID_COARSE
		for rid: String in by_rule:
			var ru: Resource = rmap[rid]
			var pts: Array = by_rule[rid]
			var sp: float = float(ru.get("min_spacing"))
			var close: int = 0
			for a: int in pts.size():
				for c: int in range(a + 1, pts.size()):
					if (pts[a] as Vector2).distance_to(pts[c]) < sp - 0.001:
						close += 1
			if close > 0:
				problems.append("semente %d, regra %s: %d pares a menos de %.2f m (espacamento minimo)" % [s, rid, close, sp])
			var lim: float = float(ru.get("density")) * float(area.get(str(ru.get("terrain")), 0.0)) / 100.0 * DENSITY_SLACK + float(DENSITY_EXTRA)
			if float(pts.size()) > lim:
				problems.append("semente %d, regra %s: %d itens > densidade (%.0f)" % [s, rid, pts.size(), lim])
	for rid: String in rmap:
		if int(live.get(rid, 0)) * 2 < SEEDS_N:
			problems.append("regra %s colocou itens em so %d de %d sementes (regra morta)" % [rid, int(live.get(rid, 0)), SEEDS_N])
	assert_eq(problems.size(), 0, "%d problemas:\n%s" % [problems.size(), "\n".join(problems.slice(0, 20))])


func test_nada_em_ponto_andavel_e_arvore_alta_longe_da_rota_em_20_sementes() -> void:
	var map: RefCounted = _map()
	if map == null:
		return
	var b: Rect2 = map.get("bounds")
	var tags: Dictionary = _asset_tags()
	var problems: PackedStringArray = []
	var tall_seen: int = 0
	for s: int in _seeds():
		var g: Dictionary = _generate(s)
		if g.is_empty():
			return
		for v: Variant in _items(g):
			var it: Dictionary = v
			var r: Rect2 = _foot(it)
			var id: String = str(it.get("m", ""))
			if r.grow(TREE_ROUTE_GAP).intersects(b) and (tags.get(id, PackedStringArray()) as PackedStringArray).has("arvore") \
					and _top(it) > TALL_TREE:
				tall_seen += 1
				var rr: Rect2 = r.grow(TREE_ROUTE_GAP)
				var x: float = rr.position.x
				var hit: bool = false
				while x <= rr.end.x and not hit:
					var z: float = rr.position.y
					while z <= rr.end.y and not hit:
						if bool(map.call(&"is_walkable", x, z)):
							hit = true
							problems.append("semente %d: arvore alta %s (topo %.1f m) a menos de %.1f m da rota em (%.1f, %.1f)" % [s, id, _top(it), TREE_ROUTE_GAP, x, z])
						z += WALK_STEP
					x += WALK_STEP
			if not r.intersects(b):
				continue
			var x2: float = r.position.x + FOOT_STEP * 0.5
			var on_walk: bool = false
			while x2 < r.end.x and not on_walk:
				var z2: float = r.position.y + FOOT_STEP * 0.5
				while z2 < r.end.y and not on_walk:
					if bool(map.call(&"is_walkable", x2, z2)):
						on_walk = true
						problems.append("semente %d: %s em (%.1f, %.1f) cobre o ponto andavel (%.2f, %.2f)" % [s, id, float(it["x"]), float(it["z"]), x2, z2])
					z2 += FOOT_STEP
				x2 += FOOT_STEP
	gut.p("arvores altas perto do mapa verificadas: %d" % tall_seen)
	assert_eq(problems.size(), 0, "%d problemas:\n%s" % [problems.size(), "\n".join(problems.slice(0, 16))])


func test_nada_alto_do_lado_da_camera_em_varias_sementes() -> void:
	var map: RefCounted = _map()
	var b_script: GDScript = need_script(DECO_BUILDER)
	var lib: Resource = _library()
	if map == null or b_script == null or lib == null:
		return
	var b: Rect2 = map.get("bounds")
	var dir: Vector3 = Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH_DEG), deg_to_rad(CAM_YAW_DEG), 0.0)).z.normalized()
	var problems: PackedStringArray = []
	for s: int in CAMERA_SEEDS:
		var g: Dictionary = _generate(s)
		if g.is_empty():
			return
		var parent: Node3D = Node3D.new()
		add_child_autofree(parent)
		var root: Node3D = b_script.call(&"build", parent, g, lib) as Node3D
		var tris: Array[Dictionary] = Deco.triangles(root)
		var bins: Dictionary = Deco.bins(tris, BIN)
		var total: int = 0
		var blocked: int = 0
		var example: String = ""
		var k: int = 0
		for i: int in int(b.size.x / GRID_COARSE):
			for j: int in int(b.size.y / GRID_COARSE):
				var x: float = b.position.x + (float(i) + 0.5) * GRID_COARSE
				var z: float = b.position.y + (float(j) + 0.5) * GRID_COARSE
				if not bool(map.call(&"is_walkable", x, z)):
					continue
				k += 1
				if k % VIS_EVERY != 0:
					continue
				total += 1
				var from: Vector3 = Vector3(x, VIS_H + float(map.call(&"get_ground_height", x, z)), z)
				if Deco.segment_blocked(tris, bins, BIN, from, from + dir * VIS_RAY):
					blocked += 1
					if example == "":
						example = str(from)
		var frac: float = float(blocked) / float(maxi(total, 1))
		if frac > MAX_OCCLUDED:
			problems.append("semente %d: decoracao esconde %d de %d pontos andaveis da camera (ex.: %s)" % [s, blocked, total, example])
		parent.queue_free()
	assert_eq(problems.size(), 0, "nada alto do lado da camera (+X/+Z):\n" + "\n".join(problems))


func test_afinidades_estatisticas_em_20_sementes() -> void:
	var map: RefCounted = _map()
	var tags: Dictionary = _asset_tags()
	if map == null or tags.is_empty():
		if map != null:
			fail_test("contrato: sem assets nos dados")
		return
	var n: Dictionary = {}
	var hit: Dictionary = {}
	var base_n: int = 0
	var base_rock: int = 0
	var base_tree: int = 0
	var base_clear: int = 0
	var keys: PackedStringArray = ["junco", "pedra", "arvore", "cristal", "ruina", "flor", "poste_runa"]
	for k: String in keys:
		n[k] = 0
		hit[k] = 0
	for s: int in _seeds():
		var g: Dictionary = _generate(s)
		var grid: Dictionary = _grid(s)
		if g.is_empty() or grid.is_empty():
			return
		var f: Object = g["field"]
		var rect: Rect2 = grid["rect"]
		# Base: pontos nao andaveis da area do campo (grade de 2 m).
		for i: int in int(rect.size.x / BASE_GRID):
			for j: int in int(rect.size.y / BASE_GRID):
				var x: float = rect.position.x + (float(i) + 0.5) * BASE_GRID
				var z: float = rect.position.y + (float(j) + 0.5) * BASE_GRID
				if bool(map.call(&"is_walkable", x, z)):
					continue
				base_n += 1
				if _near_type(grid, "agua", x, z, ROCK_WATER_DIST):
					base_rock += 1
				if _near_type(grid, "agua", x, z, TREE_WATER_DIST):
					base_tree += 1
				if _type(f, x, z) == "clareira":
					base_clear += 1
		for v: Variant in _items(g):
			var it: Dictionary = v
			var t: PackedStringArray = tags.get(str(it.get("m", "")), PackedStringArray())
			var x: float = float(it.get("x", 0.0))
			var z: float = float(it.get("z", 0.0))
			if t.has("junco"):
				n["junco"] += 1
				hit["junco"] += 1 if _near_type(grid, "agua", x, z, REED_WATER_DIST) else 0
			if t.has("pedra"):
				n["pedra"] += 1
				hit["pedra"] += 1 if _near_type(grid, "agua", x, z, ROCK_WATER_DIST) else 0
			if t.has("arvore"):
				n["arvore"] += 1
				hit["arvore"] += 1 if _near_type(grid, "agua", x, z, TREE_WATER_DIST) else 0
			for kk: String in ["cristal", "ruina"]:
				if t.has(kk):
					n[kk] += 1
					hit[kk] += 1 if _type(f, x, z) == "laje" else 0
			if t.has("flor"):
				n["flor"] += 1
				hit["flor"] += 1 if _type(f, x, z) == "clareira" else 0
			if t.has("poste_runa"):
				n["poste_runa"] += 1
				hit["poste_runa"] += 1 if _near_type(grid, "trilha", x, z, POST_TRAIL_DIST) else 0
	var fr: Dictionary = {}
	for k: String in keys:
		fr[k] = float(hit[k]) / float(maxi(int(n[k]), 1))
	var bn: float = float(maxi(base_n, 1))
	var b_rock: float = float(base_rock) / bn
	var b_tree: float = float(base_tree) / bn
	var b_clear: float = float(base_clear) / bn
	gut.p("afinidades (20 sementes): itens %s; fracoes %s; base agua<=4m %.2f, agua<=8m %.2f, clareira %.2f" % [n, fr, b_rock, b_tree, b_clear])
	var problems: PackedStringArray = []
	for k: String in ["junco", "cristal", "ruina", "poste_runa"]:
		if int(n[k]) < MIN_TAG_ITEMS:
			problems.append("%s: so %d itens em 20 sementes (>= %d)" % [k, n[k], MIN_TAG_ITEMS])
	if float(fr["junco"]) < REED_MIN_FRAC:
		problems.append("juncos na margem do rio: %.0f%% a <= %.1f m da agua (>= %.0f%%)" % [fr["junco"] * 100.0, REED_WATER_DIST, REED_MIN_FRAC * 100.0])
	if float(fr["pedra"]) < minf(ROCK_ENRICH * b_rock, ENRICH_CAP):
		problems.append("pedras perto do rio: %.0f%% a <= %.0f m da agua, base %.0f%% (>= %.1fx)" % [fr["pedra"] * 100.0, ROCK_WATER_DIST, b_rock * 100.0, ROCK_ENRICH])
	if float(fr["arvore"]) < minf(TREE_ENRICH * b_tree, ENRICH_CAP):
		problems.append("arvores perto da agua: %.0f%% a <= %.0f m, base %.0f%% (>= %.1fx)" % [fr["arvore"] * 100.0, TREE_WATER_DIST, b_tree * 100.0, TREE_ENRICH])
	for k: String in ["cristal", "ruina"]:
		if int(n[k]) > 0 and float(fr[k]) < 1.0:
			problems.append("%s fora da laje: %.0f%% na laje (100%%)" % [k, fr[k] * 100.0])
	if float(fr["flor"]) < maxf(FLOWER_MIN_FRAC, minf(FLOWER_ENRICH * b_clear, ENRICH_CAP)):
		problems.append("flores em clareiras: %.0f%% na clareira, base %.0f%% (>= %.0f%% e >= %.0fx a base)" % [fr["flor"] * 100.0, b_clear * 100.0, FLOWER_MIN_FRAC * 100.0, FLOWER_ENRICH])
	if float(fr["poste_runa"]) < POST_MIN_FRAC:
		problems.append("postes de runa ao longo da trilha: %.0f%% a <= %.1f m da trilha (>= %.0f%%)" % [fr["poste_runa"] * 100.0, POST_TRAIL_DIST, POST_MIN_FRAC * 100.0])
	assert_eq(problems.size(), 0, "\n".join(problems))


# === 5. partida, semente, orcamento =============================================================

func test_semente_nova_por_partida_e_semente_fixa() -> void:
	var a: Node = await _mode()
	if a == null or not need_method(a, "get_map_seed") or not need_method(a, "get_terrain_field"):
		return
	var b: Node = await _mode()
	if b == null:
		return
	var sa: int = int(a.call(&"get_map_seed"))
	var sb: int = int(b.call(&"get_map_seed"))
	assert_ne(sa, sb, "D-107: cada partida usa uma semente nova (veio %d e %d)" % [sa, sb])
	var da: Node3D = _child3d(a, DECO_NODE)
	var db: Node3D = _child3d(b, DECO_NODE)
	if da != null and db != null:
		assert_ne(Deco.buffers(da), Deco.buffers(db), "D-107: os detalhes variam a cada partida")
	var c: Node = await _mode({"map_seed": MODE_SEED})
	var d: Node = await _mode({"map_seed": MODE_SEED})
	if c == null or d == null:
		return
	assert_eq(int(c.call(&"get_map_seed")), MODE_SEED, "scenario_setup map_seed fixa a semente")
	var dc: Node3D = _child3d(c, DECO_NODE)
	var dd: Node3D = _child3d(d, DECO_NODE)
	if dc != null and dd != null:
		assert_eq(Deco.buffers(dc), Deco.buffers(dd), "mesma semente, mesma decoracao")
	# Opcao nos dados: map_seed >= 0 fixa a semente (o modo le o recurso em cache).
	var rules: Resource = _rules()
	if rules == null:
		return
	var old: Variant = rules.get("map_seed")
	rules.set("map_seed", DATA_SEED)
	var e: Node = await _mode()
	var got: int = int(e.call(&"get_map_seed")) if e != null else -999
	rules.set("map_seed", old)
	assert_eq(got, DATA_SEED, "map_seed dos dados (%s) fixa a semente da partida" % RULES_DATA)


func test_decoracao_e_campo_da_partida_vem_do_gerador() -> void:
	var m: Node = await _mode({"map_seed": MODE_SEED})
	if m == null or not need_method(m, "get_map_seed") or not need_method(m, "get_terrain_field"):
		return
	var deco: Node3D = _child3d(m, DECO_NODE)
	var arena: Node = m.get_node_or_null(ARENA_NODE)
	var g: Dictionary = _generate(MODE_SEED)
	var b: GDScript = need_script(DECO_BUILDER)
	var lib: Resource = _library()
	if deco == null or g.is_empty() or b == null or lib == null:
		return
	if arena != null:
		assert_false(arena.is_ancestor_of(deco), "%s fica fora de %s" % [DECO_NODE, ARENA_NODE])
	var parent: Node3D = Node3D.new()
	add_child_autofree(parent)
	var ref: Array[Dictionary] = Deco.triangles(b.call(&"build", parent, g, lib) as Node3D)
	var mine: Array[Dictionary] = Deco.triangles(deco)
	assert_eq(mine.size(), ref.size(), "%s = DecorationBuilder.build(SemanticMapGenerator.generate(..., %d))" % [DECO_NODE, MODE_SEED])
	assert_almost_eq(Deco.sum(mine).distance_to(Deco.sum(ref)), 0.0, 1.0, "mesmas posicoes")
	var f: Object = m.call(&"get_terrain_field") as Object
	if not need_method(f, "type_at"):
		return
	var gf: Object = g["field"]
	var r: Rect2 = gf.call(&"get_rect")
	var diff: int = 0
	for i: int in 20:
		for j: int in 20:
			var x: float = r.position.x + r.size.x * (float(i) + 0.37) / 20.0
			var z: float = r.position.y + r.size.y * (float(j) + 0.61) / 20.0
			if _type(f, x, z) != _type(gf, x, z):
				diff += 1
	assert_eq(diff, 0, "get_terrain_field() = o campo do gerador com a semente da partida")


func test_chao_misturado_num_unico_material() -> void:
	var m: Node = await _mode({"map_seed": MODE_SEED})
	var ground: Node3D = _child3d(m, GROUND_NODE)
	var rules: Resource = _rules()
	if ground == null or rules == null:
		return
	var arena: Node = m.get_node_or_null(ARENA_NODE)
	if arena != null:
		assert_false(arena.is_ancestor_of(ground), "%s fica fora de %s" % [GROUND_NODE, ARENA_NODE])
	var meshes: Array[Node] = ground.find_children("*", "MeshInstance3D", true, false)
	assert_true(meshes.size() >= 1 and meshes.size() <= MAX_GROUND_MESHES, "%s: 1..%d MeshInstance3D (veio %d)" % [GROUND_NODE, MAX_GROUND_MESHES, meshes.size()])
	assert_eq(ground.find_children("*", "MultiMeshInstance3D", true, false).size(), 0, "chao sem ladrilhos instanciados (MultiMesh)")
	var mats: Dictionary = {}
	for n: Node in meshes:
		var mi: MeshInstance3D = n as MeshInstance3D
		assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "chao plano nao projeta sombra")
		if mi.mesh == null:
			continue
		for si: int in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(si)
			mats[mat.get_instance_id() if mat != null else 0] = mat
	assert_eq(mats.size(), 1, "um unico material misturado em todo o chao (veio %d)" % mats.size())
	var sm: ShaderMaterial = null
	for k: Variant in mats:
		sm = mats[k] as ShaderMaterial
	if sm == null or sm.shader == null:
		fail_test("contrato: o chao usa um ShaderMaterial (mascara de tipos + ruido)")
		return
	var code: String = sm.shader.code
	var re: RegEx = RegEx.new()
	re.compile("uniform\\s+sampler2D\\s+type_mask\\b")
	assert_not_null(re.search(code), "shader do chao: uniform sampler2D type_mask")
	re.compile("uniform\\s+vec4\\s+mask_rect\\b")
	assert_not_null(re.search(code), "shader do chao: uniform vec4 mask_rect")
	re.compile("uniform\\s+[^;]*noise[^;]*;")
	assert_not_null(re.search(code), "shader do chao: um uniform de ruido (nome com 'noise') para a borda irregular")
	re.compile("\\bEMISSION\\b")
	assert_null(re.search(code), "shader do chao nao escreve EMISSION (sem neon no chao, D-104)")
	var tex: Variant = sm.get_shader_parameter(&"type_mask")
	var mr: Variant = sm.get_shader_parameter(&"mask_rect")
	var rect: Rect2 = Rect2()
	if mr is Vector4:
		rect = Rect2((mr as Vector4).x, (mr as Vector4).y, (mr as Vector4).z, (mr as Vector4).w)
	elif mr is Color:
		rect = Rect2((mr as Color).r, (mr as Color).g, (mr as Color).b, (mr as Color).a)
	else:
		fail_test("contrato: parametro mask_rect (vec4: x0, z0, largura, profundidade)")
	var b: Rect2 = m.call(&"get_map_bounds")
	assert_true(rect.grow(0.01).encloses(b), "mask_rect %s cobre o mapa %s" % [rect, b])
	if not (tex is Texture2D):
		fail_test("contrato: parametro type_mask (Texture2D da mascara de tipos)")
	elif rect.size.x > 0.0 and rect.size.y > 0.0:
		var t: Texture2D = tex
		var tpm: Vector2 = Vector2(float(t.get_width()) / rect.size.x, float(t.get_height()) / rect.size.y)
		assert_true(tpm.x >= MIN_TEXELS_PER_M and tpm.y >= MIN_TEXELS_PER_M,
			"mascara mais fina que a celula: >= %.0f texels/m (veio %.2f x %.2f)" % [MIN_TEXELS_PER_M, tpm.x, tpm.y])
	var cols: Variant = sm.get_shader_parameter(&"type_colors")
	var want: Array = rules.get("terrain_types")
	var got: Array = []
	if cols is Array or cols is PackedColorArray or cols is PackedVector3Array or cols is PackedVector4Array:
		for v: Variant in cols:
			got.append(_to_color(v))
	assert_eq(got.size(), want.size(), "type_colors com uma cor por tipo de terreno, na ordem dos dados")
	for i: int in mini(got.size(), want.size()):
		var c: Variant = got[i]
		var w: Color = (want[i] as Resource).get("color")
		assert_true(c is Color and Estilo.rgb_dist(c, w) <= COLOR_TOL, "type_colors[%d] = cor do tipo %s %s (veio %s)" % [i, (want[i] as Resource).get("id"), w.to_html(false), c])
	assert_lte(Deco.draws(ground), MAX_GROUND_DRAWS, "%s: <= %d draws" % [GROUND_NODE, MAX_GROUND_DRAWS])
	assert_lte(Deco.triangle_count(ground), MAX_GROUND_TRIS, "%s: <= %d triangulos" % [GROUND_NODE, MAX_GROUND_TRIS])


func test_chao_cobre_o_andavel_sem_ladrilhos() -> void:
	var m: Node = await _mode({"map_seed": MODE_SEED})
	var ground: Node3D = _child3d(m, GROUND_NODE)
	var arena: Node3D = _child3d(m, ARENA_NODE)
	if ground == null or arena == null:
		return
	var b: Rect2 = m.call(&"get_map_bounds")
	var gt: Array[Dictionary] = Deco.triangles(ground)
	var bins: Dictionary = Deco.bins(gt, BIN)
	var missing: int = 0
	var walk: int = 0
	var example: String = ""
	for i: int in int(b.size.x / GRID_COARSE):
		for j: int in int(b.size.y / GRID_COARSE):
			var x: float = b.position.x + (float(i) + 0.5) * GRID_COARSE
			var z: float = b.position.y + (float(j) + 0.5) * GRID_COARSE
			if not bool(m.call(&"is_walkable", x, z)):
				continue
			walk += 1
			var h: float = float(m.call(&"get_ground_height", x, z))
			var ok: bool = false
			for k: Variant in bins.get(Vector2i(floori(x / BIN), floori(z / BIN)), []):
				var t: Dictionary = gt[int(k)]
				if absf(Estilo.tri_normal(t).y) < FLOOR_NY:
					continue
				var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x, 1000.0, z), Vector3.DOWN, t["a"], t["b"], t["c"])
				if hit != null and absf((hit as Vector3).y - h) <= FLOOR_TOL:
					ok = true
					break
			if not ok:
				missing += 1
				if example == "":
					example = "(%.1f, %.1f) chao %.2f" % [x, z, h]
	assert_gt(walk, 0, "nenhum ponto andavel")
	assert_eq(missing, 0, "%d de %d pontos andaveis sem o chao misturado (%s) na altura do chao (ex.: %s)" % [missing, walk, GROUND_NODE, example])
	var tiles: int = 0
	var tex: String = ""
	for t: Dictionary in Deco.triangles(arena):
		if absf(Estilo.tri_normal(t).y) < FLOOR_NY:
			continue
		var c: Vector3 = Deco.center(t)
		if not b.has_point(Vector2(c.x, c.z)) or not bool(m.call(&"is_walkable", c.x, c.z)):
			continue
		if absf(c.y - float(m.call(&"get_ground_height", c.x, c.z))) <= TILE_TOL:
			tiles += 1
			if tex == "":
				tex = str(c)
	assert_eq(tiles, 0, "%s ainda desenha %d triangulos de ladrilho no chao andavel (ex.: %s): o chao e so o %s, sem emendas por celula" % [ARENA_NODE, tiles, tex, GROUND_NODE])


func test_chao_e_semente_montados_uma_vez() -> void:
	var m: Node = await _mode({"map_seed": MODE_SEED})
	var ground: Node3D = _child3d(m, GROUND_NODE)
	if ground == null or not need_method(m, "get_map_seed"):
		return
	var before: Dictionary = {}
	for n: Node in ground.find_children("*", "", true, false):
		before[n.get_instance_id()] = true
	var id: int = ground.get_instance_id()
	var p: Node3D = m.call(&"get_player") as Node3D
	p.call(&"command_move", Vector3(6, 0, 4))
	await wait_physics_frames(FRAMES / 2)
	p.call(&"take_hit", 1.0, "teste")  # reinicia a fase (D-023)
	await wait_physics_frames(FRAMES / 2)
	assert_eq(int(m.call(&"get_map_seed")), MODE_SEED, "reinicio de fase nao troca a semente")
	var now: Node = m.get_node_or_null(GROUND_NODE)
	assert_true(now != null and now.get_instance_id() == id, "%s foi recriado" % GROUND_NODE)
	var after: Array[Node] = ground.find_children("*", "", true, false)
	assert_eq(after.size(), before.size(), "nos do chao mudaram durante a partida")
	for n: Node in after:
		assert_true(before.has(n.get_instance_id()), "no novo no chao: %s" % n.name)
		assert_false(n.is_processing() or n.is_physics_processing(), "%s processa por frame" % n.name)
	assert_false(ground.is_processing() or ground.is_physics_processing(), "%s processa por frame" % GROUND_NODE)


func test_tempo_de_geracao_dentro_do_orcamento() -> void:
	var rules: Resource = _rules()
	if rules == null or _generate(SEED0).is_empty():
		return
	var budget: float = float(rules.get("max_generation_ms"))
	_generate(SEED0 + 100, true)  # aquecimento
	var times: Array[float] = []
	for s: int in TIME_SEEDS:
		var t0: int = Time.get_ticks_usec()
		var g: Dictionary = _generate(s, true)
		times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		if g.is_empty():
			return
	times.sort()
	var med: float = times[times.size() / 2]
	gut.p("generate (headless): %s ms; mediana %.1f ms; orcamento %.1f ms" % [times, med, budget])
	assert_lte(med, budget, "SemanticMapGenerator.generate leva %.1f ms (mediana) > %.1f ms (max_generation_ms, D-002)" % [med, budget])


func test_lista_fixa_offline_saiu() -> void:
	assert_false(FileAccess.file_exists(OLD_DATA), "D-107: %s (lista fixa da D-101/D-103) deixa de existir" % OLD_DATA)
	assert_false(FileAccess.file_exists(Deco.repo_path(OLD_GENERATOR)), "D-107: o gerador offline %s sai" % OLD_GENERATOR)
	if ResourceLoader.exists(MODE_SCRIPT):
		assert_false(FileAccess.get_file_as_string(MODE_SCRIPT).contains(OLD_DATA_REF), "kiting_mode.gd nao le mais %s" % OLD_DATA_REF)
		assert_true(FileAccess.get_file_as_string(MODE_SCRIPT).contains("SemanticMapGenerator"), "kiting_mode.gd monta o mapa com o SemanticMapGenerator")
