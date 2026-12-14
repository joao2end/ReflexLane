extends "res://tests/_support/contract_test.gd"
## D-104 (estilo visual B: ruinas bioluminescentes), parte 1: KITING. Substitui o visual "neon de
## computador" (D-062/D-070) sem mudar mecanica nem colisao (tests/kiting/test_mapa_kiting.gd
## continua valendo). Referencia: docs/img/estilo/estilo_B_bioluminescente.png.
## - Paleta: pedra_chao #1d2a33 e pedra_bloco #3a4656 em art/palette.json (+ palette.gd gerado).
## - Muros (celulas nao andaveis encostadas no mapa): blocos de pedra chanfrados (albedo ~ pedra_bloco,
##   rugosidade uniforme, sem metal), runa/cristal ciano (agua_base) emissivo so no topo.
## - Obstaculos internos: ilhas de pedra baixas com plantas (natureza), >= 1 cristal violeta
##   (cristal_acento) e flores emissivas ciano em cada ilha.
## - Chao: laje escura (~ pedra_chao) com placas sutis; sem grade neon (emissao ~ 0, pouco contraste
##   entre as placas); legivel contra aneis e marcadores.
## - Emissao do cenario so em runas/cristais/flores (ciano agua, violeta cristal, rosa planta).
## - Natureza recolorida ao luar (verde x 0,45-0,7 puxado para azul-petroleo), auditada no manifesto.
## - Luz: luar #a9c2ff fraco com sombra suave; luz quente #ffd9a0 seguindo a heroina com o raio da
##   visao, sem sombra; glow leve; ceu de noite.
## - Vaga-lumes so fora das celulas andaveis, em pool, quantidade limitada.
## - Rim na cor do time (heroina azul, inimigos vermelhos); cores de time/alcance/dano iguais.
## - Orcamento estrutural (draws/tris/luzes) mantido; perf_kiting_mapa = passo manual do gerente.
## Contrato: tests/CONTRATO_estilo_b.md.
## D-107 (tests/CONTRATO_mapa_semantico.md): o chao andavel e o Chao3D, um material misturado por
## tipos de terreno; o chao e medido pela cor de cada tipo x a fracao do chao andavel que ele cobre
## (get_terrain_field), alem de qualquer tampo que sobrar no Arena3D. A laje continua ~ pedra_chao;
## os outros tipos do chao andavel ficam perto da luminancia dela ("tipos sutis"). Semente fixa.

const Deco = preload("res://tests/_support/decoracao.gd")
const Estilo = preload("res://tests/_support/estilo_d104.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const LAYOUT: String = "res://data/terreno/layouts/kiting_futurista.json"
const BUILDER: String = "res://src/core/terrain_builder.gd"
const PARAMS: String = "res://src/core/graphics_params.gd"
const PARAMS_DATA: String = "res://data/graficos.tres"
const ARENA_NODE: String = "Arena3D"
const DECO_NODE: String = "Decoracao3D"
const FIREFLIES_NODE: String = "Vagalumes"
## D-107: chao misturado, regras semanticas (cores dos tipos) e semente fixa das partidas do teste.
const GROUND_NODE: String = "Chao3D"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const MAP_SEED: int = 1001
const MODE_API: PackedStringArray = ["get_map_bounds", "is_walkable", "get_ground_height", "get_player",
	"get_enemies", "get_fog"]

# --- muros ---------------------------------------------------------------------------------
## Pedra: albedo medio (por area) a no maximo isto (RGB) de pedra_bloco.
const STONE_TOL: float = 0.1
const STONE_MIN_ROUGHNESS: float = 0.6
const STONE_ROUGHNESS_SPREAD: float = 0.2
const STONE_MAX_METALLIC: float = 0.15
## Runa: fracao da area emissiva do muro, posicao (fracao da altura) e brilho minimo.
const RUNE_MAX_AREA: float = 0.15
const RUNE_MIN_HEIGHT_FRAC: float = 0.7
## Chanfro: area de faces inclinadas (0,3 < |n.y| < 0,95) / area total.
const CHAMFER_MIN_FRAC: float = 0.03
const CHAMFER_NY_LO: float = 0.3
const CHAMFER_NY_HI: float = 0.95
## Celula "encostada no mapa": o retangulo dela fica a ate isto (m) dos limites.
const BORDER_TOUCH: float = 1.0
# --- ilhas ---------------------------------------------------------------------------------
const ISLAND_MIN_H: float = 0.45
const ISLAND_MAX_H: float = 1.2
## Instancia/triangulo "na ilha": XZ dentro do retangulo da celula + isto.
const ON_ISLAND_GROW: float = 0.5
## Cristal/flor da ilha: centro do triangulo emissivo dentro da pegada e acima disto (m).
const CRYSTAL_MIN_Y: float = 0.2
# --- chao ----------------------------------------------------------------------------------
const FLOOR_NORMAL_Y: float = 0.7
## Cada tom do chao: RGB a ate isto de pedra_chao e luminancia a ate FLOOR_LUMA_TOL.
const FLOOR_COLOR_TOL: float = 0.12
const FLOOR_LUMA_TOL: float = 0.06
## Placas sutis: >= 2 tons com >= 2% da area cada; diferenca maxima de luminancia entre eles.
const FLOOR_MIN_TONES: int = 2
const FLOOR_TONE_MIN_SHARE: float = 0.02
const FLOOR_MAX_LUMA_SPREAD: float = 0.08
## Sem grade neon: emissao (max(rgb) x energia) do chao no maximo isto.
const FLOOR_MAX_EMISSION: float = 0.05
const FLOOR_Y_TOL: float = 0.15
## Legibilidade: luminancia do anel/marcador - luminancia do chao.
const MIN_MARKER_LUMA_GAP: float = 0.2
# --- emissao do cenario ---------------------------------------------------------------------
const SCENERY_MARGIN: float = 10.0
const MAX_EMISSIVE_AREA_FRAC: float = 0.05
# --- natureza ao luar ----------------------------------------------------------------------
const GREEN_HUE_LO: float = 0.17
const GREEN_HUE_HI: float = 0.45
const GREEN_MIN_SAT: float = 0.2
const MOON_V_LO: float = 0.45
const MOON_V_HI: float = 0.70
const TEAL_MIN_SHIFT: float = 0.03
const TEAL_MAX_HUE: float = 0.55
const MIN_FOLIAGE_ENTRIES: int = 5
const GLB_COLOR_TOL: float = 0.03
# --- vaga-lumes ----------------------------------------------------------------------------
const FIREFLIES_MIN: int = 8
const FIREFLIES_MAX: int = 96
const FIREFLY_EMITTERS_MAX: int = 8
const FIREFLY_SAMPLE: float = 0.5
const FRAMES: int = 60
# --- orcamento (D-002) ---------------------------------------------------------------------
const MAX_ARENA_DRAWS: int = 48
const MAX_ARENA_TRIS: int = 120000
const MAX_DECO_DRAWS: int = 48
const MAX_DECO_TRIS: int = 150000
## Luzes do modo: ate 6 do terreno (test_mapa_kiting) + luar + luz quente + folga das coletaveis.
const MAX_SCENE_LIGHTS: int = 10

## Cache da cena (montada uma vez): {ok, bounds, walk (Dictionary Vector2i -> altura ou null),
## tris (Arena3D + Decoracao3D), arena_tris, nature (instancias), islands, border_ids, island_ids}.
static var _c: Dictionary = {}


func before_each() -> void:
	super()


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": MAP_SEED}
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


func _library() -> Resource:
	if not ResourceLoader.exists(LIBRARY):
		fail_test("contrato: falta %s" % LIBRARY)
		return null
	return load(LIBRARY)


func _layout() -> Dictionary:
	var b: GDScript = need_script(BUILDER)
	if b == null:
		return {}
	var d: Variant = b.call(&"load_layout", LAYOUT)
	if not (d is Dictionary) or (d as Dictionary).is_empty():
		fail_test("contrato: layout %s nao carregou" % LAYOUT)
		return {}
	return d


func _cell_rect(c: Dictionary, lib: Resource) -> Rect2:
	var m: Resource = lib.call(&"get_module", str(c.get("m", ""))) as Resource
	var fp: Vector2i = m.get("footprint") if m != null else Vector2i.ONE
	var cs: float = float(lib.get("cell_size"))
	return Rect2(float(c.get("x", 0)) * cs, float(c.get("z", 0)) * cs, float(fp.x) * cs, float(fp.y) * cs)


static func _wkey(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x * 2.0), floori(z * 2.0))


## Altura do chao andavel em (x, z) ou null (nao andavel / fora do mapa), pela grade de 0,5 m.
func _walk_h(x: float, z: float) -> Variant:
	return (_c["walk"] as Dictionary).get(_wkey(x, z), null)


func _island_at(p: Vector2, grow: float) -> int:
	var islands: Array = _c["islands"]
	for i: int in islands.size():
		for r: Rect2 in islands[i]:
			if r.grow(grow).has_point(p):
				return i
	return -1


## Monta a cena uma vez e guarda o que os testes leem.
func _ensure() -> bool:
	if not _c.is_empty():
		if not bool(_c.get("ok", false)):
			fail_test("contrato: cena do Kiting indisponivel (ver o primeiro teste que falhou)")
		return bool(_c.get("ok", false))
	_c["ok"] = false
	var lib: Resource = _library()
	var layout: Dictionary = _layout()
	if lib == null or layout.is_empty():
		return false
	var m: Node = await _mode()
	if m == null:
		return false
	var arena: Node3D = m.get_node_or_null(ARENA_NODE) as Node3D
	var deco: Node3D = m.get_node_or_null(DECO_NODE) as Node3D
	if arena == null or deco == null:
		fail_test("contrato: o modo Kiting precisa dos filhos %s e %s" % [ARENA_NODE, DECO_NODE])
		return false
	var b: Rect2 = m.call(&"get_map_bounds")
	var walk: Dictionary = {}
	var nx: int = int(b.size.x * 2.0)
	var nz: int = int(b.size.y * 2.0)
	for i: int in nx:
		for j: int in nz:
			var x: float = b.position.x + (float(i) + 0.5) * 0.5
			var z: float = b.position.y + (float(j) + 0.5) * 0.5
			if bool(m.call(&"is_walkable", x, z)):
				walk[_wkey(x, z)] = float(m.call(&"get_ground_height", x, z))
	# Celulas nao andaveis: muros (encostados nos limites, por fora) e ilhas (dentro).
	var border_ids: Dictionary = {}
	var inner: Dictionary = {}
	var inner_ids: Dictionary = {}
	var cs: float = float(lib.get("cell_size"))
	for v: Variant in layout.get("cells", []):
		var c: Dictionary = v
		var mod: Resource = lib.call(&"get_module", str(c.get("m", ""))) as Resource
		if mod == null or bool(mod.get("walkable")):
			continue
		var r: Rect2 = _cell_rect(c, lib)
		if b.has_point(r.get_center()):
			inner[Vector2i(int(c.get("x", 0)), int(c.get("z", 0)))] = r
			inner_ids[str(c.get("m"))] = true
		elif b.grow(BORDER_TOUCH).intersects(r):
			border_ids[str(c.get("m"))] = true
	# Ilhas = componentes 4-conectados das celulas nao andaveis de dentro.
	var islands: Array = []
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
		islands.append(comp)
	var nature_names: Dictionary = Deco.nature_models()
	var nature: Array[Dictionary] = []
	for inst: Dictionary in Deco.instances(deco):
		if nature_names.has(str(inst["m"])):
			nature.append(inst)
	var arena_tris: Array[Dictionary] = Deco.triangles(arena)
	var tris: Array[Dictionary] = arena_tris.duplicate()
	tris.append_array(Deco.triangles(deco))
	# D-107: tipo de terreno de cada ponto andavel (campo da partida) e cores dos tipos (dados).
	var walk_types: Dictionary = {}
	if m.has_method(&"get_terrain_field") and m.get_node_or_null(GROUND_NODE) != null:
		var field: Object = m.call(&"get_terrain_field") as Object
		if field != null and field.has_method(&"type_at"):
			for k: Vector2i in walk:
				walk_types[k] = str(field.call(&"type_at", (float(k.x) + 0.5) * 0.5, (float(k.y) + 0.5) * 0.5))
	var type_colors: Dictionary = {}
	if ResourceLoader.exists(RULES_DATA):
		var rules: Resource = load(RULES_DATA)
		if rules != null and "terrain_types" in rules:
			for t: Resource in rules.get("terrain_types"):
				if t != null:
					type_colors[str(t.get("id"))] = t.get("color")
	var ground_emits: bool = false
	var ground: Node = m.get_node_or_null(GROUND_NODE)
	if ground != null:
		for n: Node in ground.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh == null:
				continue
			for si: int in mi.mesh.get_surface_count():
				var mat: Material = mi.get_active_material(si)
				if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null 						and (mat as ShaderMaterial).shader.code.contains("EMISSION"):
					ground_emits = true
				elif mat is BaseMaterial3D and Estilo.emission_level(mat) > FLOOR_MAX_EMISSION:
					ground_emits = true
	_c = {"ok": true, "bounds": b, "walk": walk, "tris": tris, "arena_tris": arena_tris, "nature": nature,
		"islands": islands, "border_ids": border_ids.keys(), "island_ids": inner_ids.keys(), "cell_size": cs,
		"walk_types": walk_types, "type_colors": type_colors, "ground_emits": ground_emits}
	return true


func _params() -> Object:
	var s: GDScript = need_script(PARAMS)
	if s == null:
		return null
	return s.call(&"get_params") as Object


func _glow_threshold() -> float:
	var p: Object = _params()
	return float(p.get(&"glow_hdr_threshold")) if p != null else 1.0


## Monta um modulo sozinho pelo TerrainBuilder (mesmo recolor do jogo) e devolve os triangulos.
func _module_tris(id: String) -> Array[Dictionary]:
	var lib: Resource = _library()
	var b: GDScript = need_script(BUILDER)
	if lib == null or b == null:
		return []
	var parent: Node3D = Node3D.new()
	add_child_autofree(parent)
	var root: Node3D = b.call(&"build", parent, {"id": "t", "style": "t",
		"cells": [{"m": id, "x": 0, "z": 0, "rot": 0}]}, lib) as Node3D
	return Deco.triangles(root)


# === paleta ====================================================================================

func test_paleta_tem_as_pedras_da_d104() -> void:
	var j: Dictionary = Estilo.palette_json()
	var colors: Dictionary = j.get("colors", {}) if j.get("colors", {}) is Dictionary else {}
	assert_false(colors.is_empty(), "art/palette.json com o bloco colors")
	assert_eq(str(colors.get("pedra_chao", "")).to_lower(), Estilo.PEDRA_CHAO_HEX, "art/palette.json: pedra_chao = #1d2a33 (D-104)")
	assert_eq(str(colors.get("pedra_bloco", "")).to_lower(), Estilo.PEDRA_BLOCO_HEX, "art/palette.json: pedra_bloco = #3a4656 (D-104)")
	# palette.gd e gerado por scripts/palette.ps1 a partir do json.
	var all: Dictionary = Palette.ALL
	for k: String in ["pedra_chao", "pedra_bloco"]:
		assert_true(all.has(k), "game/data/palette.gd regerado (scripts/palette.ps1) com %s" % k)
		if all.has(k):
			var want: Color = Estilo.pedra_chao() if k == "pedra_chao" else Estilo.pedra_bloco()
			assert_lt(Estilo.rgb_dist(all[k] as Color, want), 0.002, "Palette %s = %s" % [k, want.to_html(false)])


func test_cores_de_time_alcance_e_dano_nao_mudam() -> void:
	var j: Dictionary = Estilo.palette_json()
	var colors: Dictionary = j.get("colors", {}) if j.get("colors", {}) is Dictionary else {}
	for k: String in Estilo.UNCHANGED:
		assert_eq(str(colors.get(k, "")).to_lower(), str(Estilo.UNCHANGED[k]), "D-104: %s nao muda de cor" % k)
		assert_true(Palette.ALL.has(k) and Estilo.rgb_dist(Palette.ALL[k], Color(str(Estilo.UNCHANGED[k]))) < 0.002,
			"Palette.%s = %s" % [k.to_upper(), Estilo.UNCHANGED[k]])


# === muros e ilhas (modulos) ====================================================================

func _stone_stats(tris: Array[Dictionary]) -> Dictionary:
	var total: float = 0.0
	var emissive: float = 0.0
	var chamfer: float = 0.0
	var stone_area: float = 0.0
	var stone_col: Vector3 = Vector3.ZERO
	var stone_max_y: float = -INF
	var top: float = -INF
	var rune_min_y: float = INF
	var rune_best: float = 0.0
	var rune_colors: Dictionary = {}
	var rough: Array[float] = []
	var metal: float = 0.0
	var non_base: int = 0
	for t: Dictionary in tris:
		var a: float = Estilo.tri_area(t)
		if a <= 0.0:
			continue
		total += a
		top = maxf(top, Deco.max_y(t))
		var n: Vector3 = Estilo.tri_normal(t)
		if absf(n.y) > CHAMFER_NY_LO and absf(n.y) < CHAMFER_NY_HI:
			chamfer += a
		var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
		if mat == null:
			non_base += 1
			continue
		var lvl: float = Estilo.emission_level(mat)
		if lvl > Estilo.EMIT_EPS:
			emissive += a
			rune_min_y = minf(rune_min_y, Deco.center(t).y)
			rune_best = maxf(rune_best, lvl)
			rune_colors[mat.emission.to_html(false)] = mat.emission
		else:
			var c: Color = Deco.effective_color(t)
			stone_col += Vector3(c.r, c.g, c.b) * a
			stone_area += a
			stone_max_y = maxf(stone_max_y, Deco.max_y(t))
			if not rough.has(mat.roughness):
				rough.append(mat.roughness)
			metal = maxf(metal, mat.metallic)
	var mean: Color = Color.BLACK
	if stone_area > 0.0:
		var v: Vector3 = stone_col / stone_area
		mean = Color(v.x, v.y, v.z)
	return {"total": total, "emissive": emissive, "chamfer": chamfer, "stone_area": stone_area, "stone_mean": mean,
		"stone_max_y": stone_max_y, "top": top, "rune_min_y": rune_min_y, "rune_best": rune_best,
		"rune_colors": rune_colors, "rough": rough, "metal": metal, "non_base": non_base}


func _stone_problems(id: String, s: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	if int(s["non_base"]) > 0:
		out.append("%s: %d triangulos sem BaseMaterial3D (a regra le albedo/emissao)" % [id, s["non_base"]])
	if float(s["stone_area"]) <= 0.0:
		out.append("%s: sem superficie de pedra (nao emissiva)" % id)
		return out
	var mean: Color = s["stone_mean"]
	if Estilo.rgb_dist(mean, Estilo.pedra_bloco()) > STONE_TOL:
		out.append("%s: pedra cinza-azulada ~ pedra_bloco #3a4656, albedo medio veio %s (distancia %.2f > %.2f)"
			% [id, mean.to_html(false), Estilo.rgb_dist(mean, Estilo.pedra_bloco()), STONE_TOL])
	var rough: Array[float] = s["rough"]
	if not rough.is_empty():
		var lo: float = rough.min()
		var hi: float = rough.max()
		if lo < STONE_MIN_ROUGHNESS or hi - lo > STONE_ROUGHNESS_SPREAD:
			out.append("%s: pedra fosca e uniforme, rugosidade em [%.2f, 1] com variacao <= %.2f (veio %.2f..%.2f)"
				% [id, STONE_MIN_ROUGHNESS, STONE_ROUGHNESS_SPREAD, lo, hi])
	if float(s["metal"]) > STONE_MAX_METALLIC:
		out.append("%s: pedra nao e metal (metallic <= %.2f, veio %.2f)" % [id, STONE_MAX_METALLIC, s["metal"]])
	return out


func test_muros_sao_blocos_de_pedra_chanfrados_com_runa_ciano() -> void:
	if not await _ensure():
		return
	var ids: Array = _c["border_ids"]
	assert_gt(ids.size(), 0, "contrato: o layout do Kiting tem muros encostados nos limites do mapa")
	var threshold: float = _glow_threshold()
	var problems: PackedStringArray = []
	for v: Variant in ids:
		var id: String = str(v)
		var s: Dictionary = _stone_stats(_module_tris(id))
		if float(s["total"]) <= 0.0:
			problems.append("%s: sem geometria" % id)
			continue
		problems.append_array(_stone_problems(id, s))
		var em: float = float(s["emissive"]) / float(s["total"])
		if em <= 0.0:
			problems.append("%s: muro sem runa/cristal ciano emissivo no topo (D-104)" % id)
		else:
			if em > RUNE_MAX_AREA:
				problems.append("%s: muro emissivo demais (%.0f%% da area > %.0f%%): so a runa do topo brilha" % [id, em * 100.0, RUNE_MAX_AREA * 100.0])
			var lo: float = float(s["top"]) * RUNE_MIN_HEIGHT_FRAC
			if float(s["rune_min_y"]) < lo:
				problems.append("%s: emissao em y = %.2f, abaixo do topo (>= %.2f): a runa fica no topo do bloco" % [id, s["rune_min_y"], lo])
			for k: String in s["rune_colors"]:
				var c: Color = (s["rune_colors"] as Dictionary)[k]
				if not Estilo.same_family(c, Palette.AGUA_BASE):
					problems.append("%s: runa ciano agua_base #2fd6c8, emissao veio %s" % [id, k])
			if float(s["rune_best"]) <= threshold:
				problems.append("%s: runa acima do limiar do glow (%.2f), veio %.2f" % [id, threshold, s["rune_best"]])
		var ch: float = float(s["chamfer"]) / float(s["total"])
		if ch < CHAMFER_MIN_FRAC:
			problems.append("%s: bloco chanfrado (faces inclinadas >= %.0f%% da area), veio %.1f%%" % [id, CHAMFER_MIN_FRAC * 100.0, ch * 100.0])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_obstaculos_internos_sao_ilhas_de_pedra_baixas() -> void:
	if not await _ensure():
		return
	var ids: Array = _c["island_ids"]
	assert_gt(ids.size(), 0, "contrato: o mapa do Kiting tem obstaculos internos (ilhas)")
	var problems: PackedStringArray = []
	for v: Variant in ids:
		var id: String = str(v)
		if (_c["border_ids"] as Array).has(id):
			problems.append("%s: o mesmo modulo serve de muro alto com runa e de ilha baixa; separe em dois modulos (D-104)" % id)
		var s: Dictionary = _stone_stats(_module_tris(id))
		problems.append_array(_stone_problems(id, s))
		var h: float = float(s["stone_max_y"])
		if h < ISLAND_MIN_H or h > ISLAND_MAX_H:
			problems.append("%s: ilha de pedra baixa, topo da pedra em [%.2f, %.2f] m (veio %.2f)" % [id, ISLAND_MIN_H, ISLAND_MAX_H, h])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_cada_ilha_tem_plantas_cristal_violeta_e_flores_ciano() -> void:
	if not await _ensure():
		return
	var islands: Array = _c["islands"]
	assert_gt(islands.size(), 0, "contrato: nenhuma ilha (obstaculo interno) no mapa")
	var plants: Dictionary = {}
	for inst: Dictionary in _c["nature"]:
		var o: Vector3 = (inst["xf"] as Transform3D).origin
		var i: int = _island_at(Vector2(o.x, o.z), ON_ISLAND_GROW)
		if i >= 0:
			plants[i] = true
	var crystals: Dictionary = {}
	var flowers: Dictionary = {}
	for t: Dictionary in _c["tris"]:
		var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
		if mat == null or Estilo.emission_level(mat) <= Estilo.EMIT_EPS:
			continue
		var p: Vector3 = Deco.center(t)
		# Em cima da ilha (dentro da pegada, acima do chao): rampas e bordas vizinhas nao contam.
		var i: int = _island_at(Vector2(p.x, p.z), 0.0)
		if i < 0 or p.y < CRYSTAL_MIN_Y:
			continue
		if Estilo.same_family(mat.emission, Palette.CRISTAL_ACENTO):
			crystals[i] = true
		elif Estilo.same_family(mat.emission, Palette.AGUA_BASE):
			flowers[i] = true
	var problems: PackedStringArray = []
	for i: int in islands.size():
		var r: Rect2 = (islands[i] as Array)[0]
		var miss: PackedStringArray = []
		if not plants.has(i):
			miss.append("plantas (natureza)")
		if not crystals.has(i):
			miss.append("cristal violeta emissivo (cristal_acento)")
		if not flowers.has(i):
			miss.append("flores emissivas ciano (agua_base)")
		if not miss.is_empty():
			problems.append("ilha em %s: falta %s" % [r.position, ", ".join(miss)])
	assert_eq(problems.size(), 0, "%d de %d ilhas incompletas (D-104):\n%s" % [problems.size(), islands.size(), "\n".join(problems)])


# === chao ======================================================================================

## {cores: {chave: {c, area, emission, tipo}}, area} do chao andavel: tampos do Arena3D (faces para
## cima, na altura do chao; tipo "") e, D-107, os tipos de terreno do Chao3D (cor do tipo x fracao
## dos pontos andaveis da grade de 0,5 m).
func _floor() -> Dictionary:
	var tones: Dictionary = {}
	var total: float = 0.0
	var b: Rect2 = _c["bounds"]
	for t: Dictionary in _c["arena_tris"]:
		var n: Vector3 = Estilo.tri_normal(t)
		if n.y < FLOOR_NORMAL_Y:
			continue
		var p: Vector3 = Deco.center(t)
		if not b.has_point(Vector2(p.x, p.z)):
			continue
		var h: Variant = _walk_h(p.x, p.z)
		if h == null or absf(p.y - float(h)) > FLOOR_Y_TOL:
			continue
		var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
		if mat == null:
			continue
		var a: float = Estilo.tri_area(t)
		var c: Color = Deco.effective_color(t)
		var key: String = c.to_html(false)
		if not tones.has(key):
			tones[key] = {"c": c, "area": 0.0, "emission": 0.0}
		tones[key]["area"] = float(tones[key]["area"]) + a
		tones[key]["emission"] = maxf(float(tones[key]["emission"]), Estilo.emission_level(mat))
		total += a
	var types: Dictionary = _c.get("type_colors", {})
	var walk_types: Dictionary = _c.get("walk_types", {})
	for k: Vector2i in walk_types:
		var id: String = walk_types[k]
		var key: String = "tipo " + id
		if not tones.has(key):
			var col: Color = types.get(id, Color(1, 0, 1))
			tones[key] = {"c": col, "area": 0.0, "emission": 1.0 if bool(_c.get("ground_emits", false)) else 0.0, "tipo": id}
		tones[key]["area"] = float(tones[key]["area"]) + 0.25
		total += 0.25
	return {"tones": tones, "area": total}


func test_chao_de_laje_escura_sem_grade_neon() -> void:
	if not await _ensure():
		return
	var f: Dictionary = _floor()
	var total: float = float(f["area"])
	assert_gt(total, 0.0, "nenhum chao andavel no Arena3D nem no Chao3D")
	if total <= 0.0:
		return
	var problems: PackedStringArray = []
	var ref: Color = Estilo.pedra_chao()
	var big: Array[Color] = []
	for k: String in f["tones"]:
		var d: Dictionary = (f["tones"] as Dictionary)[k]
		var c: Color = d["c"]
		var share: float = float(d["area"]) / total
		if float(d["emission"]) > FLOOR_MAX_EMISSION:
			problems.append("chao %s (%.1f%% da area): emissao %.2f > %.2f, sem grade/linhas neon (D-104)" % [k, share * 100.0, d["emission"], FLOOR_MAX_EMISSION])
		# D-107: a laje (e todo tampo de piso) ~ pedra_chao; os outros tipos do chao andavel so perto da luminancia.
		var tipo: String = str(d.get("tipo", ""))
		if (tipo == "" or tipo == "laje") and Estilo.rgb_dist(c, ref) > FLOOR_COLOR_TOL:
			problems.append("chao %s (%.1f%% da area): laje escura azulada ~ pedra_chao #1d2a33" % [k, share * 100.0])
		if absf(c.get_luminance() - ref.get_luminance()) > FLOOR_LUMA_TOL:
			problems.append("chao %s %s (%.1f%% da area): escuro e calmo, luminancia a <= %.2f da pedra_chao" % [k, c.to_html(false), share * 100.0, FLOOR_LUMA_TOL])
		if share >= FLOOR_TONE_MIN_SHARE:
			big.append(c)
	if big.size() < FLOOR_MIN_TONES:
		problems.append("placas sutis: >= %d tons de chao com >= %.0f%% da area cada (veio %d)" % [FLOOR_MIN_TONES, FLOOR_TONE_MIN_SHARE * 100.0, big.size()])
	else:
		var lo: float = INF
		var hi: float = -INF
		for c: Color in big:
			lo = minf(lo, c.get_luminance())
			hi = maxf(hi, c.get_luminance())
		if hi - lo > FLOOR_MAX_LUMA_SPREAD:
			problems.append("placas sutis: diferenca de luminancia entre tons do chao <= %.2f (veio %.3f)" % [FLOOR_MAX_LUMA_SPREAD, hi - lo])
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_chao_legivel_contra_aneis_e_marcadores() -> void:
	if not await _ensure():
		return
	var f: Dictionary = _floor()
	var problems: PackedStringArray = []
	for k: String in f["tones"]:
		var c: Color = ((f["tones"] as Dictionary)[k] as Dictionary)["c"]
		for name: String in ["time_aliado", "time_inimigo", "alcance"]:
			var mk: Color = Palette.ALL[name]
			if mk.get_luminance() - c.get_luminance() < MIN_MARKER_LUMA_GAP:
				problems.append("chao %s: pouco contraste com %s (luminancia %.2f x %.2f)" % [k, name, c.get_luminance(), mk.get_luminance()])
	assert_gt((f["tones"] as Dictionary).size(), 0, "nenhum tom de chao")
	assert_eq(problems.size(), 0, "\n".join(problems))


# === emissao do cenario ========================================================================

func test_emissao_so_em_runas_cristais_e_flores() -> void:
	if not await _ensure():
		return
	var b: Rect2 = _c["bounds"]
	var near: Rect2 = b.grow(SCENERY_MARGIN)
	var total: float = 0.0
	var emissive: float = 0.0
	var problems: Dictionary = {}
	for t: Dictionary in _c["tris"]:
		var p: Vector3 = Deco.center(t)
		var a: float = Estilo.tri_area(t)
		if near.has_point(Vector2(p.x, p.z)):
			total += a
		var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
		if mat == null or Estilo.emission_level(mat) <= Estilo.EMIT_EPS:
			continue
		if near.has_point(Vector2(p.x, p.z)):
			emissive += a
		var e: Color = mat.emission
		var key: String = e.to_html(false)
		var violet: bool = Estilo.same_family(e, Palette.CRISTAL_ACENTO)
		if not (violet or Estilo.same_family(e, Palette.AGUA_BASE) or Estilo.same_family(e, Palette.PLANTA_ACENTO)):
			problems["cor " + key] = "emissao %s fora de runa/flor ciano (agua_base), cristal violeta (cristal_acento) ou flor rosa (planta_acento)" % key
		if b.has_point(Vector2(p.x, p.z)):
			var h: Variant = _walk_h(p.x, p.z)
			if h != null and p.y <= float(h) + FLOOR_Y_TOL:
				problems["chao " + key] = "emissao %s no chao andavel em %s (sem neon no chao)" % [key, p]
			if violet and _island_at(Vector2(p.x, p.z), 1.0) < 0:
				problems["violeta " + key] = "violeta %s fora das ilhas em %s: dentro do mapa o violeta e so dos cristais" % [key, p]
	var frac: float = emissive / maxf(total, 0.0001)
	assert_lte(frac, MAX_EMISSIVE_AREA_FRAC, "cenario nao e neon: area emissiva %.1f%% > %.0f%% (so runas/cristais/flores)" % [frac * 100.0, MAX_EMISSIVE_AREA_FRAC * 100.0])
	assert_eq(problems.size(), 0, "\n".join(PackedStringArray(problems.values())))


# === natureza ao luar ==========================================================================

func test_natureza_recolorida_ao_luar() -> void:
	# Contrato do pipeline (art/blender/natureza.py): o manifesto audita a cor de cada material
	# (original do FBX e final no .glb, sRGB). Folhagem = verde original com o valor (V do HSV)
	# x 0,45-0,7 e o matiz puxado para azul-petroleo.
	var m: Dictionary = Deco.manifest()
	assert_false(m.is_empty(), "contrato: manifesto da natureza")
	if m.is_empty():
		return
	assert_eq(str(m.get("look", "")), "luar", "manifesto: \"look\": \"luar\" (recolor da D-104)")
	var problems: PackedStringArray = []
	var foliage: int = 0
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
			var orig: Color = Color(str(ce.get("original", "#000000")))
			var fin: Color = Color(str(ce.get("final", "#000000")))
			by_mat[str(ce.get("material", ""))] = fin
			if orig.s >= GREEN_MIN_SAT and orig.h >= GREEN_HUE_LO and orig.h <= GREEN_HUE_HI:
				foliage += 1
				var ratio: float = fin.v / maxf(orig.v, 0.0001)
				if ratio < MOON_V_LO or ratio > MOON_V_HI:
					problems.append("%s/%s: folhagem ao luar = verde x %.2f-%.2f (V %.2f -> %.2f, x%.2f)" % [name, ce.get("material"), MOON_V_LO, MOON_V_HI, orig.v, fin.v, ratio])
				if fin.h - orig.h < TEAL_MIN_SHIFT or fin.h > TEAL_MAX_HUE:
					problems.append("%s/%s: folhagem puxada para azul-petroleo (matiz %.3f -> %.3f; +>= %.2f, <= %.2f)" % [name, ce.get("material"), orig.h, fin.h, TEAL_MIN_SHIFT, TEAL_MAX_HUE])
		# O .glb tem as cores finais do manifesto.
		var path: String = Deco.NATURE_DIR.path_join(str(e.get("file", "")))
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
					continue
				var mn: String = mat.resource_name
				if not by_mat.has(mn):
					problems.append("%s: material %s do .glb sem entrada em \"colors\"" % [name, mn])
				elif Estilo.rgb_dist(mat.albedo_color, by_mat[mn]) > GLB_COLOR_TOL:
					problems.append("%s/%s: albedo do .glb %s != final do manifesto %s" % [name, mn, mat.albedo_color.to_html(false), (by_mat[mn] as Color).to_html(false)])
		inst.free()
	assert_gte(foliage, MIN_FOLIAGE_ENTRIES, "manifesto: >= %d materiais de folhagem (verde original) auditados" % MIN_FOLIAGE_ENTRIES)
	assert_eq(problems.size(), 0, "\n".join(problems))


# === luz ======================================================================================

func test_dados_da_luz_noturna() -> void:
	var p: Object = _params()
	if p == null:
		return
	var problems: PackedStringArray = Estilo.data_light_problems(p)
	problems.append_array(Estilo.data_file_problems(PARAMS_DATA))
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_luar_e_luz_quente_seguindo_a_heroina_no_kiting() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var problems: PackedStringArray = Estilo.moon_problems("kiting", m)
	var fog: Object = m.call(&"get_fog") as Object
	var radius: float = float(fog.get(&"vision_radius")) if fog != null else 0.0
	assert_gt(radius, 0.0, "contrato: get_fog().vision_radius do Kiting")
	problems.append_array(Estilo.hero_light_problems("kiting", m, radius))
	problems.append_array(Estilo.light_budget_problems("kiting", m, MAX_SCENE_LIGHTS))
	var envs: Array[Node] = m.find_children("*", "WorldEnvironment", true, false)
	if envs.size() == 1 and (envs[0] as WorldEnvironment).environment != null:
		assert_true((envs[0] as WorldEnvironment).environment.glow_enabled, "glow ligado por padrao (D-104: glow leve)")
	assert_eq(problems.size(), 0, "\n".join(problems))
	if Estilo.hero_light(m) == null:
		return
	var player: Node3D = m.call(&"get_player") as Node3D
	player.call(&"grant_invulnerability", 999.0)
	for target: Vector3 in [Vector3(6, 0, -4), Vector3(-9, 0, 7)]:
		player.call(&"reset_to", target)
		await wait_physics_frames(6)
		var pr: String = Estilo.follow_problem("kiting", m, player)
		assert_eq(pr, "", pr)


# === vaga-lumes ================================================================================

## Pontos (mundo) da area de emissao de um emissor, crescida pelo deslocamento maximo da particula.
func _emitter_samples(n: Node3D) -> Dictionary:
	var shape: int = -1
	var box: Vector3 = Vector3.ZERO
	var radius: float = 0.0
	var points: PackedVector3Array = PackedVector3Array()
	var speed: float = 0.0
	var gravity: float = 0.0
	var life: float = 0.0
	var offset: Vector3 = Vector3.ZERO
	if n is GPUParticles3D:
		var g: GPUParticles3D = n as GPUParticles3D
		var pm: ParticleProcessMaterial = g.process_material as ParticleProcessMaterial
		if pm == null:
			return {"error": "%s: GPUParticles3D sem ParticleProcessMaterial" % n.name}
		shape = pm.emission_shape
		box = pm.emission_box_extents
		radius = maxf(pm.emission_sphere_radius, pm.emission_ring_radius)
		speed = pm.initial_velocity_max
		gravity = pm.gravity.length()
		life = g.lifetime
		offset = pm.emission_shape_offset
	elif n is CPUParticles3D:
		var c: CPUParticles3D = n as CPUParticles3D
		shape = c.emission_shape
		box = c.emission_box_extents
		radius = maxf(c.emission_sphere_radius, c.emission_ring_radius)
		points = c.emission_points
		speed = c.initial_velocity_max
		gravity = c.gravity.length()
		life = c.lifetime
	var drift: float = speed * life + 0.5 * gravity * life * life
	var local: PackedVector3Array = PackedVector3Array()
	match shape:
		ParticleProcessMaterial.EMISSION_SHAPE_POINT:
			local.append(offset)
		ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE, ParticleProcessMaterial.EMISSION_SHAPE_RING:
			box = Vector3(radius, radius, radius)
			var steps: int = maxi(1, int(ceil(radius / FIREFLY_SAMPLE)))
			for i: int in range(-steps, steps + 1):
				for k: int in range(-steps, steps + 1):
					var q: Vector3 = Vector3(float(i) * radius / float(steps), 0.0, float(k) * radius / float(steps))
					if Vector2(q.x, q.z).length() <= radius + 0.001:
						local.append(q + offset)
		ParticleProcessMaterial.EMISSION_SHAPE_BOX:
			var sx: int = maxi(1, int(ceil(box.x / FIREFLY_SAMPLE)))
			var sz: int = maxi(1, int(ceil(box.z / FIREFLY_SAMPLE)))
			for i: int in range(-sx, sx + 1):
				for k: int in range(-sz, sz + 1):
					local.append(Vector3(float(i) * box.x / float(sx), 0.0, float(k) * box.z / float(sz)) + offset)
		ParticleProcessMaterial.EMISSION_SHAPE_POINTS:
			if points.is_empty():
				return {"error": "%s: formato de pontos sem emission_points (use CPUParticles3D.emission_points, caixa ou esfera)" % n.name}
			local = points
		_:
			return {"error": "%s: formato de emissao %d nao suportado pelo teste (ponto, esfera, anel, caixa ou pontos)" % [n.name, shape]}
	var world: PackedVector3Array = PackedVector3Array()
	for q: Vector3 in local:
		world.append(n.global_transform * q)
	return {"points": world, "drift": drift}


func test_vagalumes_fora_da_area_andavel() -> void:
	if not await _ensure():
		return
	var m: Node = await _mode()
	if m == null:
		return
	var root: Node3D = m.get_node_or_null(FIREFLIES_NODE) as Node3D
	if root == null:
		fail_test("contrato: o modo Kiting nao tem o filho Node3D %s (vaga-lumes, D-104)" % FIREFLIES_NODE)
		return
	var emitters: Array[Node3D] = []
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if n is GPUParticles3D or n is CPUParticles3D:
			emitters.append(n as Node3D)
	assert_gt(emitters.size(), 0, "%s sem GPUParticles3D/CPUParticles3D" % FIREFLIES_NODE)
	assert_lte(emitters.size(), FIREFLY_EMITTERS_MAX, "poucos emissores de vaga-lumes (<= %d)" % FIREFLY_EMITTERS_MAX)
	var amount: int = 0
	var problems: PackedStringArray = []
	var b: Rect2 = _c["bounds"]
	for e: Node3D in emitters:
		amount += int(e.get(&"amount"))
		if bool(e.get(&"one_shot")):
			problems.append("%s: vaga-lumes continuos (one_shot = false)" % e.name)
		var s: Dictionary = _emitter_samples(e)
		if s.has("error"):
			problems.append(str(s["error"]))
			continue
		var drift: float = float(s["drift"])
		var bad: int = 0
		var example: Vector3 = Vector3.ZERO
		for q: Vector3 in s["points"]:
			for d: Vector2 in [Vector2.ZERO, Vector2(drift, 0), Vector2(-drift, 0), Vector2(0, drift), Vector2(0, -drift)]:
				var x: float = q.x + d.x
				var z: float = q.z + d.y
				if b.has_point(Vector2(x, z)) and _walk_h(x, z) != null:
					bad += 1
					example = Vector3(x, q.y, z)
					break
		if bad > 0:
			problems.append("%s: %d pontos da area de emissao (crescida %.2f m pelo voo) caem em celula andavel (ex.: %s)" % [e.name, bad, drift, example])
	assert_between(amount, FIREFLIES_MIN, FIREFLIES_MAX, "vaga-lumes esparsos: total de particulas em [%d, %d] (veio %d)" % [FIREFLIES_MIN, FIREFLIES_MAX, amount])
	assert_eq(problems.size(), 0, "\n".join(problems))
	# Em pool: os mesmos emissores a partida toda (nada criado depois, nem ao reiniciar a fase).
	var ids: Dictionary = {}
	for e: Node3D in emitters:
		ids[e.get_instance_id()] = true
	var player: Node3D = m.call(&"get_player") as Node3D
	await wait_physics_frames(FRAMES / 2)
	player.call(&"take_hit", 1.0, "teste")
	await wait_physics_frames(FRAMES / 2)
	var now: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
	var count: int = 0
	for n: Node in now:
		if n is GPUParticles3D or n is CPUParticles3D:
			count += 1
			assert_true(ids.has(n.get_instance_id()), "emissor de vaga-lumes novo durante a partida: %s (use pool)" % n.name)
	assert_eq(count, emitters.size(), "mesma quantidade de emissores depois de reiniciar a fase")


# === personagens ================================================================================

func test_rim_na_cor_do_time() -> void:
	var m: Node = await _mode({"enemies": [[-6, 0, -6], {"pos": [6, 0, -6], "type": "ranged"}]})
	if m == null:
		return
	var problems: PackedStringArray = []
	var player: Node = m.call(&"get_player") as Node
	var pr: String = Estilo.rim_problem("heroina", player, Palette.TIME_ALIADO)
	if pr != "":
		problems.append(pr)
	var enemies: Array = m.call(&"get_enemies")
	assert_gte(enemies.size(), 2, "cenario com inimigo corpo a corpo e atirador")
	for e: Variant in enemies:
		var pe: String = Estilo.rim_problem("inimigo %s" % (e as Node).name, e as Node, Palette.TIME_INIMIGO)
		if pe != "":
			problems.append(pe)
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_aneis_de_time_nao_mudam() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var units: Array = [[m.call(&"get_player"), Palette.TIME_ALIADO]]
	for e: Variant in m.call(&"get_enemies"):
		units.append([e, Palette.TIME_INIMIGO])
	for u: Array in units:
		var ring: GeometryInstance3D = (u[0] as Node).get_node_or_null(^"TeamRing") as GeometryInstance3D
		assert_not_null(ring, "%s com TeamRing" % (u[0] as Node).name)
		if ring == null:
			continue
		var mat: BaseMaterial3D = ring.material_override as BaseMaterial3D
		assert_not_null(mat, "TeamRing com material_override BaseMaterial3D")
		if mat != null:
			assert_lt(Estilo.rgb_dist(mat.albedo_color, u[1] as Color), 0.02,
				"anel de %s na cor do time %s (veio %s)" % [(u[0] as Node).name, (u[1] as Color).to_html(false), mat.albedo_color.to_html(false)])


# === orcamento (D-002) ==========================================================================

func test_orcamento_estrutural_mantido() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var arena: Node3D = m.get_node_or_null(ARENA_NODE) as Node3D
	var deco: Node3D = m.get_node_or_null(DECO_NODE) as Node3D
	if arena == null or deco == null:
		fail_test("contrato: %s e %s" % [ARENA_NODE, DECO_NODE])
		return
	assert_lte(Deco.draws(arena), MAX_ARENA_DRAWS * 2, "Arena3D: draws (com passe de sombra) dentro do orcamento")
	assert_lte(Deco.triangle_count(arena), MAX_ARENA_TRIS, "Arena3D: triangulos <= %d" % MAX_ARENA_TRIS)
	assert_lte(Deco.draws(deco), MAX_DECO_DRAWS * 2, "Decoracao3D: draws (com passe de sombra) dentro do orcamento")
	assert_lte(Deco.triangle_count(deco), MAX_DECO_TRIS, "Decoracao3D: triangulos <= %d" % MAX_DECO_TRIS)
	var problems: PackedStringArray = Estilo.light_budget_problems("kiting", m, MAX_SCENE_LIGHTS)
	assert_eq(problems.size(), 0, "\n".join(problems))
	# Passo manual do gerente (D-002), depois de implementar:
	#   .\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15  => PERF OK
	assert_true(ResourceLoader.exists("res://tests/perf/perf_kiting_mapa.tscn"), "cenario de perf do mapa do Kiting")
