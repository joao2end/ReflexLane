extends "res://tests/_support/contract_test.gd"
## D-151, parte 2: tipos de terreno do chao andavel. O chao do mundo aberto do Kiting mescla a base
## Coast Sand Rocks 02 (D-149) com cinco fotos do Poly Haven (CC0): Brown Mud 03 (lama), Forest
## Leaves 02 (folhas), Rocky Terrain 02 e 03 (chao pedregoso, fotos aereas de 90 m) e Burned Ground
## 01 (chao queimado), por bioma/regras do gerador e ruido de grande escala, com transicao suave.
## Headless: arquivos, importacao, credito, dados, material do Chao3D e o chao pela funcao espelho
## (D-117: ground_color e ground_layer_weights seguem a formula do shader). A claridade renderizada
## fica no tests/visual/terrenos_d151.tscn (shot.ps1). Rochas (parte 1): test_rochas_textura_d151.
## Contrato: tests/CONTRATO_terrenos_d151.md.

const Tex = preload("res://tests/_support/texturas_d151.gd")

const DIR: String = "res://assets/texturas/chao"
const VENDOR: String = "art/vendor/polyhaven"
## Ordem das camadas (dados): a base primeiro.
const LAYERS: PackedStringArray = ["coast_sand_rocks_02", "brown_mud_03", "forest_leaves_02",
	"rocky_terrain_02", "rocky_terrain_03", "burned_ground_01"]
const BASE: int = 0
const MUD: int = 1
const LEAVES: int = 2
const ROCKY_02: int = 3
const ROCKY_03: int = 4
const BURNED: int = 5
## Nome de cada textura (credito) e do autor (LICENSE.txt do Poly Haven em art/vendor).
const NAMES: PackedStringArray = ["Coast Sand Rocks 02", "Brown Mud 03", "Forest Leaves 02",
	"Rocky Terrain 02", "Rocky Terrain 03", "Burned Ground 01"]
const AUTHORS: PackedStringArray = ["Rob Tuytel", "Rob Tuytel", "Rob Tuytel", "Amal Kumar", "Amal Kumar", "Rob Tuytel"]
## Arquivo de cor de cada camada (o Forest Leaves 02 vem como "diffuse").
const DIFF_SUFFIX: Dictionary = {"forest_leaves_02": "_diffuse_2k.jpg"}
## Escala: metros por repeticao. Fotos de perto (lama 1,3 m, folhas 3 m, queimado 1 m): de 0,8x a 3x
## o tamanho real (um pouco maior que o real evita repeticao miuda vista da camera isometrica). Fotos
## aereas de 90 m: de 0,1x a 1x (na escala real sao 23 px/m; menor da mais detalhe por metro).
## A base continua com o tile_m da D-149 (chao_textura.tres, 12 a 18 m).
const REAL_M: PackedFloat32Array = [15.0, 1.3, 3.0, 90.0, 90.0, 1.0]
const TILE_RANGE: Array[Vector2] = [Vector2(12.0, 18.0), Vector2(1.04, 3.9), Vector2(2.4, 9.0),
	Vector2(9.0, 90.0), Vector2(9.0, 90.0), Vector2(0.8, 3.0)]

const DATA: String = "res://data/terrenos_chao.tres"
const DATA_SCRIPT: String = "res://src/core/ground_layers_params.gd"
const D149_DATA: String = "res://data/chao_textura.tres"
## Ruido de grande escala que mistura as camadas (1/m): manchas de 10 m a 200 m.
const MIX_NOISE_SCALE: Vector2 = Vector2(1.0 / 200.0, 1.0 / 10.0)

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const BLENDED: String = "res://src/core/blended_ground.gd"
const SEEDS: Array[int] = [1001, 7001]

## Cobertura (media dos pesos no chao andavel, grade de GRID_STEP m, as duas sementes juntas).
const GRID_STEP: float = 3.0
const MIN_FRACTION: PackedFloat32Array = [0.25, 0.03, 0.04, 0.03, 0.03, 0.005]
const MAX_FRACTION: PackedFloat32Array = [0.65, 0.30, 0.30, 0.30, 0.30, 0.06]
## Em cada semente, nenhuma camada passa disso (nenhum tipo domina tudo).
const SEED_MAX_FRACTION: float = 0.70
## Bioma: peso medio da camada na zona dela >= BIOME_RATIO x o peso medio fora da zona.
const BIOME_RATIO: float = 2.0
const NEAR_WATER_M: float = 5.0
const LOW_FRACTION: float = 0.2
const NEAR_FOREST_M: float = 6.0
const NEAR_ROCK_M: float = 6.0
const NEAR_RUIN_M: float = 8.0
const MIN_ZONE_SAMPLES: int = 30
## Transicao suave: passos de 0,5 m no chao andavel com declive <= SMOOTH_MAX_DEG (fora das bordas
## do relevo). Peso de cada camada: p99 da variacao <= 0,12 e maximo <= 0,30 por passo. Cor: luma
## media num disco de 1 m (9 pontos) muda p99 <= 0,04 e no maximo 0,08 por passo (degrau = borda dura).
const STEP_M: float = 0.5
const SMOOTH_MAX_DEG: float = 20.0
const WEIGHT_STEP_P99: float = 0.12
const WEIGHT_STEP_MAX: float = 0.30
const COLOR_STEP_P99: float = 0.04
const COLOR_STEP_MAX: float = 0.08
const SMOOTH_LINES: int = 40
const LINE_STEPS: int = 40
## Detalhe por camada: janelas de 2 m (16 x 16 a cada 0,125 m) onde a camada pesa >= 0,7; mediana
## do desvio do passa-alta >= 0,008 (textura de verdade, nao cor lisa). Luma media da camada na
## faixa [0,10; 0,40] (nem buraco preto nem mancha clara; a D-149 pede media do chao em [0,20; 0,36]).
const WIN_STEP: float = 0.125
const WIN_N: int = 16
const LAYER_DOMINANT: float = 0.7
const LAYER_DETAIL_MIN: float = 0.008
const LAYER_LUMA: Vector2 = Vector2(0.10, 0.40)
const MIN_LAYER_WINDOWS: int = 3

var _worlds: Dictionary = {}
var _grids: Dictionary = {}


# === helpers =====================================================================================

func _world(seed: int) -> Dictionary:
	if _worlds.has(seed):
		return _worlds[seed]
	var gen: GDScript = need_script(GENERATOR)
	if gen == null or not need_method(gen, "generate_world") or not need_method(gen, "ground_color"):
		return {}
	var w: Variant = gen.call(&"generate_world", load(RULES_DATA), load(LIBRARY), seed)
	if not (w is Dictionary) or not (w as Dictionary).has("map"):
		fail_test("contrato: generate_world devolve Dictionary com 'map'")
		return {}
	_worlds[seed] = w
	return w


func _blended() -> GDScript:
	var b: GDScript = need_script(BLENDED)
	if b == null or not need_method(b, "ground_layer_weights"):
		return null
	return b


## Pesos das camadas (ordem LAYERS) no ponto: BlendedGround.ground_layer_weights(world, x, z).
func _weights(b: GDScript, w: Dictionary, x: float, z: float) -> PackedFloat32Array:
	return PackedFloat32Array(b.call(&"ground_layer_weights", w, x, z))


func _color(w: Dictionary, x: float, z: float) -> Color:
	return (load(GENERATOR) as GDScript).call(&"ground_color", w, x, z)


func _albedo_file(i: int) -> String:
	var id: String = LAYERS[i]
	return id + str(DIFF_SUFFIX.get(id, "_diff_2k.jpg"))


func _maps(i: int) -> Dictionary:
	var id: String = LAYERS[i]
	return {"albedo": DIR.path_join(_albedo_file(i)), "normal": DIR.path_join(id + "_nor_gl_2k.jpg"),
		"roughness": DIR.path_join(id + "_rough_2k.jpg")}


func _params() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("D-151: falta %s (camadas do chao em dados)" % DATA)
		return null
	var p: Resource = load(DATA)
	if p == null or p.get_script() == null or (p.get_script() as Script).resource_path != DATA_SCRIPT:
		fail_test("D-151: %s usa o script %s" % [DATA, DATA_SCRIPT])
		return null
	return p


## Distancia (m) de (x, z) ao item mais proximo de `items`.
static func _near(items: Array, x: float, z: float) -> float:
	var best: float = 1.0e9
	for v: Variant in items:
		var it: Dictionary = v
		best = minf(best, Vector2(float(it.get("x", 0.0)) - x, float(it.get("z", 0.0)) - z).length())
	return best


static func _blockers(w: Dictionary, rules: PackedStringArray) -> Array:
	var out: Array = []
	for v: Variant in w.get("blockers", []):
		if rules.has(str((v as Dictionary).get("rule", ""))):
			out.append(v)
	return out


## Distancia (m) a agua pela grade "wet" do mundo (1 m; a mesma que o chao usa para a umidade).
static func _water_dist(w: Dictionary, x: float, z: float) -> float:
	var wet: PackedFloat32Array = w.get("wet", PackedFloat32Array())
	var b: Rect2 = (w["map"] as Object).get("bounds")
	var ci: int = floori(x - b.position.x)
	var cj: int = floori(z - b.position.y)
	var nx: int = roundi(b.size.x)
	if wet.is_empty() or ci < 0 or cj < 0 or ci >= nx or cj >= roundi(b.size.y):
		return 1.0e9
	return wet[cj * nx + ci]


## Amostras do chao andavel na grade de GRID_STEP m de uma semente: [{x, z, w: PackedFloat32Array,
## c: Color, slope, h, t: Dictionary (pesos dos tipos)}].
func _grid(b: GDScript, seed: int) -> Array:
	if _grids.has(seed):
		return _grids[seed]
	var w: Dictionary = _world(seed)
	var out: Array = []
	if w.is_empty():
		return out
	var gen: GDScript = load(GENERATOR) as GDScript
	var map: Object = w["map"]
	var bounds: Rect2 = map.get("bounds")
	var z: float = bounds.position.y + 1.0
	while z < bounds.end.y:
		var x: float = bounds.position.x + 1.0
		while x < bounds.end.x:
			if bool(map.call(&"is_walkable", x, z)):
				out.append({"x": x, "z": z, "w": _weights(b, w, x, z), "c": _color(w, x, z),
					"slope": float(map.call(&"get_slope_deg", x, z)), "h": float(map.call(&"get_ground_height", x, z)),
					"t": gen.call(&"blend_weights", w, x, z) if gen.has_method(&"blend_weights") else {}})
			x += GRID_STEP
		z += GRID_STEP
	_grids[seed] = out
	return out


# === arquivos, importacao e credito ==============================================================

func test_texturas_de_terreno_copiadas_e_importadas() -> void:
	var problems: PackedStringArray = []
	for i: int in range(1, LAYERS.size()):
		var maps: Dictionary = _maps(i)
		for kind: String in maps:
			problems.append_array(Tex.import_problems(str(maps[kind]), kind == "normal"))
		var ao: String = DIR.path_join(LAYERS[i] + "_ao_2k.jpg")
		if FileAccess.file_exists(ao):
			problems.append_array(Tex.import_problems(ao, false))
	assert_eq(problems.size(), 0, "D-151: as cinco texturas de terreno copiadas de %s/<id>/ para %s com mipmaps, compressao na GPU e o normal como normal map:\n%s" % [VENDOR, DIR, "\n".join(problems.slice(0, 16))])


func test_credito_cc0_dos_tipos_de_terreno() -> void:
	var text: String = Tex.credit_text(DIR)
	assert_ne(text, "", "D-151: %s/CREDITOS.md com origem, autor e licenca" % DIR)
	var all: String = FileAccess.get_file_as_string("res://assets/CREDITOS.md") if FileAccess.file_exists("res://assets/CREDITOS.md") else ""
	var missing: PackedStringArray = []
	for i: int in range(1, LAYERS.size()):
		for word: String in [NAMES[i], AUTHORS[i], "polyhaven.com/a/" + LAYERS[i]]:
			if not text.contains(word):
				missing.append("%s/CREDITOS.md sem '%s'" % [DIR, word])
		if not all.contains(NAMES[i]):
			missing.append("assets/CREDITOS.md sem '%s'" % NAMES[i])
	if not text.contains("CC0"):
		missing.append("%s/CREDITOS.md sem 'CC0'" % DIR)
	assert_eq(missing.size(), 0, "D-151: credito das texturas (CC0, Poly Haven):\n%s" % "\n".join(missing))


# === dados =======================================================================================

func test_camadas_do_chao_em_dados() -> void:
	var p: Resource = _params()
	if p == null:
		return
	for prop: String in ["layer_ids", "albedo_textures", "normal_textures", "roughness_textures", "tile_m", "mix_noise_scale"]:
		if not need_prop(p, prop):
			return
	assert_eq(PackedStringArray(p.get("layer_ids")), LAYERS, "D-151: layer_ids na ordem do contrato (a base Coast Sand Rocks 02 primeiro)")
	var problems: PackedStringArray = []
	for kind: String in ["albedo", "normal", "roughness"]:
		var arr: Array = p.get("%s_textures" % kind)
		if arr.size() != LAYERS.size():
			problems.append("%s_textures com %d texturas (esperado %d)" % [kind, arr.size(), LAYERS.size()])
			continue
		for i: int in LAYERS.size():
			var t: Texture2D = arr[i] as Texture2D
			var want: String = str(_maps(i)[kind])
			if t == null or t.resource_path != want:
				problems.append("%s_textures[%d] = %s (esperado %s)" % [kind, i, t.resource_path if t != null else "null", want])
	var tiles: PackedFloat32Array = PackedFloat32Array(p.get("tile_m"))
	if tiles.size() != LAYERS.size():
		problems.append("tile_m com %d valores (esperado %d)" % [tiles.size(), LAYERS.size()])
	else:
		for i: int in LAYERS.size():
			if tiles[i] < TILE_RANGE[i].x or tiles[i] > TILE_RANGE[i].y:
				problems.append("tile_m[%s] = %.2f m fora de [%.2f, %.2f] (a foto cobre %.1f m)" % [LAYERS[i], tiles[i], TILE_RANGE[i].x, TILE_RANGE[i].y, REAL_M[i]])
		if ResourceLoader.exists(D149_DATA):
			var d149: Resource = load(D149_DATA)
			if d149 != null and "tile_m" in d149 and absf(float(d149.get("tile_m")) - tiles[0]) > 0.001:
				problems.append("tile_m da base (%.2f) diferente do chao_textura.tres da D-149 (%.2f)" % [tiles[0], float(d149.get("tile_m"))])
	var ms: float = float(p.get("mix_noise_scale"))
	if ms < MIX_NOISE_SCALE.x or ms > MIX_NOISE_SCALE.y:
		problems.append("mix_noise_scale %.4f /m fora de [%.4f, %.4f] (manchas de 10 a 200 m)" % [ms, MIX_NOISE_SCALE.x, MIX_NOISE_SCALE.y])
	assert_eq(problems.size(), 0, "D-151: %s\n%s" % [DATA, "\n".join(problems)])


# === material do chao do mundo aberto ============================================================

func test_chao_do_mundo_usa_todas_as_camadas_com_poucos_samplers() -> void:
	var m: Node = spawn_mode(SCENE, {"level": "facil", "player_pos": [0, 0, 0], "enemies_passive": true,
		"map_seed": SEEDS[0], "enemies": []})
	if m == null:
		return
	await wait_physics_frames(2)
	var ground: Node3D = m.get_node_or_null("Chao3D") as Node3D
	if ground == null:
		fail_test("contrato: o modo tem o filho Chao3D")
		return
	var mats: Array[ShaderMaterial] = []
	for mi: MeshInstance3D in ground.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override is ShaderMaterial:
			mats.append(mi.material_override as ShaderMaterial)
	assert_gt(mats.size(), 0, "o chao (Chao3D) tem ShaderMaterial")
	for mat: ShaderMaterial in mats:
		var bound: PackedStringArray = Tex.bound_paths(mat)
		var missing: PackedStringArray = []
		for i: int in LAYERS.size():
			var maps: Dictionary = _maps(i)
			for kind: String in maps:
				if not bound.has(str(maps[kind])):
					missing.append(str(maps[kind]).get_file())
		assert_eq(missing.size(), 0, "D-151: o material do chao liga cor, normal e rugosidade das 6 camadas (Texture2D ou Texture2DArray com meta '%s'); faltam: %s" % [Tex.META_LAYER_PATHS, ", ".join(missing)])
		var n: int = Tex.sampler_count(mat.shader)
		assert_lte(n, Tex.MAX_SAMPLERS, "D-151/D-002: o shader do chao usa %d samplers (<= %d: camadas em Texture2DArray, nao 1 sampler por mapa)" % [n, Tex.MAX_SAMPLERS])
		assert_true(Tex.writes(mat.shader.code, "NORMAL_MAP"), "D-151: o chao escreve NORMAL_MAP")
		assert_true(Tex.writes(mat.shader.code, "ROUGHNESS"), "D-151: o chao escreve ROUGHNESS")
		assert_false(Tex.writes(mat.shader.code, "EMISSION"), "estilo A: o chao nao brilha")
	assert_eq(mats.size(), 1, "D-123/D-129: um material para o chao todo")


# === mistura (ground_layer_weights, mesma formula do shader) =====================================

func test_cada_tipo_cobre_uma_fracao_e_nenhum_domina() -> void:
	var b: GDScript = _blended()
	if b == null:
		return
	var total: PackedFloat32Array = PackedFloat32Array()
	total.resize(LAYERS.size())
	var n_all: int = 0
	var bad_sum: String = ""
	for seed: int in SEEDS:
		var g: Array = _grid(b, seed)
		assert_gt(g.size(), 500, "amostras de chao andavel (semente %d)" % seed)
		var acc: PackedFloat32Array = PackedFloat32Array()
		acc.resize(LAYERS.size())
		for s: Dictionary in g:
			var w: PackedFloat32Array = s["w"]
			if w.size() != LAYERS.size():
				fail_test("D-151: ground_layer_weights devolve %d pesos (esperado %d, ordem de layer_ids)" % [w.size(), LAYERS.size()])
				return
			var sum: float = 0.0
			for i: int in w.size():
				sum += w[i]
				acc[i] += w[i]
				total[i] += w[i]
				if w[i] < -0.0001 and bad_sum == "":
					bad_sum = "peso negativo %.3f em (%.1f, %.1f)" % [w[i], s["x"], s["z"]]
			if absf(sum - 1.0) > 0.01 and bad_sum == "":
				bad_sum = "pesos somam %.3f em (%.1f, %.1f)" % [sum, s["x"], s["z"]]
		n_all += g.size()
		for i: int in LAYERS.size():
			var f: float = acc[i] / float(maxi(g.size(), 1))
			assert_lte(f, SEED_MAX_FRACTION, "D-151: semente %d: '%s' cobre %.0f%% do chao andavel (> %.0f%%: um tipo dominando)" % [seed, LAYERS[i], f * 100.0, SEED_MAX_FRACTION * 100.0])
	assert_eq(bad_sum, "", "D-151: pesos das camadas >= 0 e somando 1")
	for i: int in LAYERS.size():
		var f: float = total[i] / float(maxi(n_all, 1))
		assert_between(f, MIN_FRACTION[i], MAX_FRACTION[i], "D-151: '%s' cobre %.1f%% do chao andavel nas sementes %s (esperado de %.1f%% a %.0f%%)" % [LAYERS[i], f * 100.0, SEEDS, MIN_FRACTION[i] * 100.0, MAX_FRACTION[i] * 100.0])


func test_cada_tipo_aparece_no_seu_bioma() -> void:
	# Lama: perto da agua/vaus ou nas partes baixas. Folhas: perto dos bosques e bordas de floresta.
	# Pedregoso (02 + 03): perto dos afloramentos e penhascos de rocha ou na trilha. Queimado: perto
	# das ruinas ou na laje. Em cada zona a camada pesa >= BIOME_RATIO x o que pesa fora dela.
	var b: GDScript = _blended()
	if b == null:
		return
	var zone_sum: Dictionary = {}
	var zone_n: Dictionary = {}
	for k: String in ["mud_in", "mud_out", "leaves_in", "leaves_out", "rocky_in", "rocky_out", "burned_in", "burned_out"]:
		zone_sum[k] = 0.0
		zone_n[k] = 0
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		var g: Array = _grid(b, seed)
		if w.is_empty() or g.is_empty():
			return
		var rel: Vector2 = w.get("relief", Vector2(0.0, 1.0))
		var forest: Array = _blockers(w, PackedStringArray(["bosque", "borda_floresta"]))
		var rock: Array = _blockers(w, PackedStringArray(["rocha", "borda_rocha"]))
		var ruin: Array = _blockers(w, PackedStringArray(["ruina"]))
		for s: Dictionary in g:
			var x: float = s["x"]
			var z: float = s["z"]
			var ws: PackedFloat32Array = s["w"]
			if ws.size() != LAYERS.size():
				fail_test("D-151: ground_layer_weights com %d pesos" % ws.size())
				return
			var t: Dictionary = s["t"]
			var hn: float = clampf((float(s["h"]) - rel.x) / maxf(rel.y - rel.x, 0.001), 0.0, 1.0)
			var mud_zone: bool = _water_dist(w, x, z) <= NEAR_WATER_M or hn <= LOW_FRACTION
			var leaves_zone: bool = _near(forest, x, z) <= NEAR_FOREST_M
			var rocky_zone: bool = _near(rock, x, z) <= NEAR_ROCK_M or float(t.get("trilha", 0.0)) >= 0.5
			var burned_zone: bool = _near(ruin, x, z) <= NEAR_RUIN_M or float(t.get("laje", 0.0)) >= 0.5
			for pair: Array in [["mud", mud_zone, ws[MUD]], ["leaves", leaves_zone, ws[LEAVES]],
					["rocky", rocky_zone, ws[ROCKY_02] + ws[ROCKY_03]], ["burned", burned_zone, ws[BURNED]]]:
				var key: String = "%s_%s" % [pair[0], "in" if bool(pair[1]) else "out"]
				zone_sum[key] = float(zone_sum[key]) + float(pair[2])
				zone_n[key] = int(zone_n[key]) + 1
	for pair: Array in [["mud", "lama perto da agua/partes baixas"], ["leaves", "folhas perto dos bosques"],
			["rocky", "pedregoso perto das rochas/na trilha"], ["burned", "queimado perto das ruinas/na laje"]]:
		var k: String = pair[0]
		assert_gte(int(zone_n[k + "_in"]), MIN_ZONE_SAMPLES, "amostras na zona de %s" % pair[1])
		assert_gte(int(zone_n[k + "_out"]), MIN_ZONE_SAMPLES, "amostras fora da zona de %s" % pair[1])
		var inside: float = float(zone_sum[k + "_in"]) / float(maxi(int(zone_n[k + "_in"]), 1))
		var outside: float = float(zone_sum[k + "_out"]) / float(maxi(int(zone_n[k + "_out"]), 1))
		assert_gt(inside, 0.0, "D-151: %s aparece" % pair[1])
		assert_gte(inside, BIOME_RATIO * outside, "D-151: bioma: %s (peso medio %.3f dentro, %.3f fora; >= %.1fx)" % [pair[1], inside, outside, BIOME_RATIO])


func test_transicoes_suaves_sem_borda_dura() -> void:
	var b: GDScript = _blended()
	if b == null:
		return
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		var g: Array = _grid(b, seed)
		if w.is_empty() or g.is_empty():
			return
		var map: Object = w["map"]
		var wsteps: Array[float] = []
		var csteps: Array[float] = []
		var worst_w: String = ""
		var worst_c: String = ""
		var max_w: float = 0.0
		var max_c: float = 0.0
		var lines: int = 0
		var idx: int = 0
		# Linhas que cruzam as manchas: comecam onde ha mistura (nenhuma camada >= 0,95) ou em pontos
		# espalhados, e andam LINE_STEPS passos em x e em z.
		while idx < g.size() and lines < SMOOTH_LINES:
			var s: Dictionary = g[idx]
			idx += maxi(1, g.size() / (SMOOTH_LINES * 3))
			var ws0: PackedFloat32Array = s["w"]
			var mixed: bool = false
			for v: float in ws0:
				if v > 0.05 and v < 0.95:
					mixed = true
			if not mixed and lines % 2 == 0:
				continue
			lines += 1
			for dir: Vector2 in [Vector2(STEP_M, 0.0), Vector2(0.0, STEP_M)]:
				var p: Vector2 = Vector2(float(s["x"]), float(s["z"])) - dir * float(LINE_STEPS / 2)
				var prev_w: PackedFloat32Array = PackedFloat32Array()
				var prev_c: float = -1.0
				for k: int in LINE_STEPS:
					var q: Vector2 = p + dir * float(k)
					var ok: bool = bool(map.call(&"is_walkable", q.x, q.y)) and float(map.call(&"get_slope_deg", q.x, q.y)) <= SMOOTH_MAX_DEG
					if not ok:
						prev_w = PackedFloat32Array()
						prev_c = -1.0
						continue
					var cw: PackedFloat32Array = _weights(b, w, q.x, q.y)
					var cl: float = _disc_luma(w, q)
					if prev_w.size() == cw.size():
						var dw: float = 0.0
						for i: int in cw.size():
							dw = maxf(dw, absf(cw[i] - prev_w[i]))
						wsteps.append(dw)
						if dw > max_w:
							max_w = dw
							worst_w = "%s" % q
					if prev_c >= 0.0:
						var dc: float = absf(cl - prev_c)
						csteps.append(dc)
						if dc > max_c:
							max_c = dc
							worst_c = "%s" % q
					prev_w = cw
					prev_c = cl
		assert_gt(wsteps.size(), 200, "passos medidos (semente %d)" % seed)
		if wsteps.is_empty():
			continue
		wsteps.sort()
		csteps.sort()
		var wp99: float = wsteps[int(float(wsteps.size()) * 0.99)]
		var cp99: float = csteps[int(float(csteps.size()) * 0.99)]
		assert_lte(wp99, WEIGHT_STEP_P99, "D-151: semente %d: peso das camadas muda %.3f (p99) a cada %.1f m (<= %.2f: transicao suave)" % [seed, wp99, STEP_M, WEIGHT_STEP_P99])
		assert_lte(max_w, WEIGHT_STEP_MAX, "D-151: semente %d: borda dura de camada em %s (%.2f num passo de %.1f m)" % [seed, worst_w, max_w, STEP_M])
		assert_lte(cp99, COLOR_STEP_P99, "D-151: semente %d: cor media (disco de 1 m) muda %.3f (p99) por passo (<= %.2f)" % [seed, cp99, COLOR_STEP_P99])
		assert_lte(max_c, COLOR_STEP_MAX, "D-151: semente %d: degrau de cor em %s (%.3f num passo; <= %.2f)" % [seed, worst_c, max_c, COLOR_STEP_MAX])


## Luma media num disco de 1 m de diametro (centro + 8 pontos a 0,5 m): tira o detalhe da foto e
## deixa a cor de fundo da camada (o que vira "degrau" numa borda dura).
func _disc_luma(w: Dictionary, q: Vector2) -> float:
	var s: float = Tex.luma(_color(w, q.x, q.y))
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		s += Tex.luma(_color(w, q.x + 0.5 * cos(a), q.y + 0.5 * sin(a)))
	return s / 9.0


func test_cada_tipo_tem_textura_visivel_e_claridade_coerente() -> void:
	var b: GDScript = _blended()
	if b == null:
		return
	var details: Array = []
	var lumas: Array = []
	for i: int in LAYERS.size():
		details.append([])
		lumas.append([])
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		var g: Array = _grid(b, seed)
		if w.is_empty() or g.is_empty():
			return
		var map: Object = w["map"]
		for s: Dictionary in g:
			var ws: PackedFloat32Array = s["w"]
			if ws.size() != LAYERS.size():
				return
			for i: int in LAYERS.size():
				if ws[i] < LAYER_DOMINANT:
					continue
				(lumas[i] as Array).append(Tex.luma(s["c"]))
				if (details[i] as Array).size() >= 24:
					continue
				var x0: float = float(s["x"]) - WIN_STEP * float(WIN_N) * 0.5
				var z0: float = float(s["z"]) - WIN_STEP * float(WIN_N) * 0.5
				var l: PackedFloat32Array = PackedFloat32Array()
				var ok: bool = true
				for j: int in WIN_N:
					for k: int in WIN_N:
						var px: float = x0 + float(k) * WIN_STEP
						var pz: float = z0 + float(j) * WIN_STEP
						if not bool(map.call(&"is_walkable", px, pz)):
							ok = false
							break
						l.append(Tex.luma(_color(w, px, pz)))
					if not ok:
						break
				if ok:
					(details[i] as Array).append(Tex.std(Tex.highpass(l, WIN_N)))
	for i: int in LAYERS.size():
		var d: Array = details[i]
		assert_gte(d.size(), MIN_LAYER_WINDOWS, "D-151: janelas de chao onde '%s' domina (peso >= %.1f)" % [LAYERS[i], LAYER_DOMINANT])
		if d.is_empty():
			continue
		var med: float = Tex.median(d)
		assert_gte(med, LAYER_DETAIL_MIN, "D-151: textura de '%s' visivel (desvio do passa-alta %.4f >= %.3f)" % [LAYERS[i], med, LAYER_DETAIL_MIN])
		var lm: float = Tex.mean(lumas[i])
		assert_between(lm, LAYER_LUMA.x, LAYER_LUMA.y, "D-151: claridade de '%s' (luma media %.3f) em [%.2f, %.2f]" % [LAYERS[i], lm, LAYER_LUMA.x, LAYER_LUMA.y])
