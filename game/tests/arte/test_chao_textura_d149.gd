extends "res://tests/_support/contract_test.gd"
## D-149: chao realista do mundo aberto com a textura Coast Sand Rocks 02 (Poly Haven, CC0, Rob
## Tuytel; foto aerea de grama com rocha e musgo, 15 m x 15 m). Headless: arquivos, importacao,
## dados, material do Chao3D e o albedo final do chao pela funcao espelho ground_color (D-117: a
## mesma formula do shader). A claridade da cena renderizada (dia/noite) fica no
## tests/visual/chao_d149_claridade.tscn (shot.ps1). Obstaculos (D-119) NAO entram aqui.
## Contrato: tests/CONTRATO_chao_d149.md.

const Tex = preload("res://tests/_support/texturas_d151.gd")

const DIR: String = "res://assets/texturas/chao"
## Mapas obrigatorios (o AO e opcional; se existir, segue as mesmas regras).
const MAPS: Dictionary = {
	"albedo": "coast_sand_rocks_02_diff_2k.jpg",
	"normal": "coast_sand_rocks_02_nor_gl_2k.jpg",
	"roughness": "coast_sand_rocks_02_rough_2k.jpg",
}
const AO_FILE: String = "coast_sand_rocks_02_ao_2k.jpg"
const CREDIT_FILES: PackedStringArray = ["CREDITOS.md", "LICENSE.txt"]
const CREDIT_WORDS: PackedStringArray = ["Coast Sand Rocks 02", "Rob Tuytel", "CC0", "polyhaven.com"]
## compress/mode aceitos: 2 = VRAM Compressed, 4 = Basis Universal (os dois com mipmaps na GPU).
const VRAM_MODES: Array[int] = [2, 4]
const TEX_SIZE: Vector2i = Vector2i(1024, 2048)

const DATA: String = "res://data/chao_textura.tres"
const DATA_SCRIPT: String = "res://src/core/ground_texture_params.gd"
const TILE_M: Vector2 = Vector2(12.0, 18.0)
const NORMAL_STRENGTH: Vector2 = Vector2(0.05, 2.0)

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
## Semente do tour da D-125 (clareira de inicio) e uma do relevo (D-117).
const SEEDS: Array[int] = [1001, 7001]

## Albedo final do chao andavel (sRGB, luma Rec. 709), em grade de GRID_STEP m. Hoje: media 0,508,
## p99 0,652, saturacao media 0,394 (semente 1001). A textura crua: luma 0,265, saturacao 0,425.
const GRID_STEP: float = 3.0
const ALBEDO_MEAN: Vector2 = Vector2(0.20, 0.36)
const ALBEDO_P99_MAX: float = 0.50
const ALBEDO_SAT: Vector2 = Vector2(0.12, 0.38)
## Detalhe: janela de WIN_N x WIN_N amostras a cada WIN_STEP m (2 m); passa-alta = luma menos a media
## dos 4 vizinhos (tira gradientes de altura, umidade, sombreado e bordas de tipo); detalhe = desvio do
## passa-alta (mediana das janelas). Textura crua: 0,023 (0,014 escurecida a 60%); chao liso de hoje:
## mediana 0,005, maximo 0,0088 (semente 1001).
const WIN_STEP: float = 0.125
const WIN_N: int = 16
const DETAIL_MIN: float = 0.011
const FLAT_MAX_DEG: float = 6.0
const SLOPE_DEG: Vector2 = Vector2(12.0, 26.0)
const MIN_WINDOWS: int = 24
const ANCHOR_STEP: float = 7.0
## Repeticao: correlacao media do detalhe entre a janela em p e em p + tile_m (x e z).
const TILE_CORR_MAX: float = 0.5
const MIN_PAIRS: int = 16

var _worlds: Dictionary = {}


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


static func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func _color(w: Dictionary, x: float, z: float) -> Color:
	return (load(GENERATOR) as GDScript).call(&"ground_color", w, x, z)


## Passa-alta da janela WIN_N x WIN_N com canto em (x, z): luma menos a media dos 4 vizinhos, nos
## pontos internos; [] se algum ponto nao e andavel.
func _window(w: Dictionary, x: float, z: float) -> PackedFloat32Array:
	var map: Object = w["map"]
	var l: PackedFloat32Array = PackedFloat32Array()
	for j: int in WIN_N:
		for i: int in WIN_N:
			var px: float = x + float(i) * WIN_STEP
			var pz: float = z + float(j) * WIN_STEP
			if not bool(map.call(&"is_walkable", px, pz)):
				return PackedFloat32Array()
			l.append(_luma(_color(w, px, pz)))
	var out: PackedFloat32Array = PackedFloat32Array()
	for j: int in range(1, WIN_N - 1):
		for i: int in range(1, WIN_N - 1):
			var k: int = j * WIN_N + i
			out.append(l[k] - (l[k - 1] + l[k + 1] + l[k - WIN_N] + l[k + WIN_N]) * 0.25)
	return out


static func _std(v: PackedFloat32Array) -> float:
	var m: float = 0.0
	for x: float in v:
		m += x
	m /= float(maxi(v.size(), 1))
	var s: float = 0.0
	for x: float in v:
		s += (x - m) * (x - m)
	return sqrt(s / float(maxi(v.size(), 1)))


static func _corr(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var ma: float = 0.0
	var mb: float = 0.0
	for i: int in a.size():
		ma += a[i]
		mb += b[i]
	ma /= float(a.size())
	mb /= float(b.size())
	var sab: float = 0.0
	var saa: float = 0.0
	var sbb: float = 0.0
	for i: int in a.size():
		sab += (a[i] - ma) * (b[i] - mb)
		saa += (a[i] - ma) * (a[i] - ma)
		sbb += (b[i] - mb) * (b[i] - mb)
	if saa <= 1e-12 or sbb <= 1e-12:
		return 1.0
	return sab / sqrt(saa * sbb)


## Cantos de janela (Vector2) em chao andavel com declive em [lo, hi] graus no centro da janela.
func _anchors(w: Dictionary, lo: float, hi: float) -> Array[Vector2]:
	var map: Object = w["map"]
	var b: Rect2 = map.get("bounds")
	var out: Array[Vector2] = []
	var half: float = WIN_STEP * float(WIN_N) * 0.5
	var z: float = b.position.y + ANCHOR_STEP
	while z < b.end.y - ANCHOR_STEP:
		var x: float = b.position.x + ANCHOR_STEP
		while x < b.end.x - ANCHOR_STEP:
			if bool(map.call(&"is_walkable", x + half, z + half)):
				var s: float = float(map.call(&"get_slope_deg", x + half, z + half))
				if s >= lo and s <= hi:
					out.append(Vector2(x, z))
			x += ANCHOR_STEP
		z += ANCHOR_STEP
	return out


func _params() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("contrato: falta %s (parametros do chao em dados)" % DATA)
		return null
	var p: Resource = load(DATA)
	if p == null or p.get_script() == null or (p.get_script() as Script).resource_path != DATA_SCRIPT:
		fail_test("contrato: %s usa o script %s" % [DATA, DATA_SCRIPT])
		return null
	return p


func _tile_m() -> float:
	var p: Resource = load(DATA) if ResourceLoader.exists(DATA) else null
	if p != null and "tile_m" in p:
		return float(p.get("tile_m"))
	return 15.0


# === arquivos, importacao e credito ==============================================================

func test_textura_copiada_para_assets_e_importada_com_mipmaps() -> void:
	var files: Dictionary = MAPS.duplicate()
	if FileAccess.file_exists(DIR.path_join(AO_FILE)):
		files["ao"] = AO_FILE
	for kind: String in files:
		var path: String = DIR.path_join(str(files[kind]))
		if not FileAccess.file_exists(path):
			fail_test("D-149: falta %s (copia de art/vendor/polyhaven/coast_sand_rocks_02)" % path)
			continue
		var cfg: ConfigFile = ConfigFile.new()
		if cfg.load(path + ".import") != OK:
			fail_test("D-149: %s sem .import" % path)
			continue
		assert_eq(str(cfg.get_value("remap", "importer", "")), "texture", "%s importado como textura" % kind)
		assert_true(bool(cfg.get_value("params", "mipmaps/generate", false)), "D-149/D-002: %s com mipmaps (sem serrilhado nem custo de banda ao longe)" % kind)
		assert_has(VRAM_MODES, int(cfg.get_value("params", "compress/mode", 0)), "D-002: %s comprimido na GPU (compress/mode 2 VRAM ou 4 Basis)" % kind)
		var nm: int = int(cfg.get_value("params", "compress/normal_map", 0))
		if kind == "normal":
			assert_eq(nm, 1, "D-149: o mapa normal (nor_gl, convencao OpenGL do Godot) importado como normal map")
		else:
			assert_ne(nm, 1, "D-149: %s nao e normal map" % kind)
		var tex: Texture2D = load(path) as Texture2D
		assert_not_null(tex, "%s carrega como Texture2D" % path)
		if tex != null:
			assert_between(tex.get_width(), TEX_SIZE.x, TEX_SIZE.y, "D-002: %s de 1K a 2K" % kind)


func test_credito_e_licenca_cc0_junto_da_textura() -> void:
	var text: String = ""
	for f: String in CREDIT_FILES:
		var p: String = DIR.path_join(f)
		if FileAccess.file_exists(p):
			text += FileAccess.get_file_as_string(p)
	if text == "":
		fail_test("D-149: falta %s/CREDITOS.md (ou LICENSE.txt) com origem, autor e licenca" % DIR)
		return
	for word: String in CREDIT_WORDS:
		assert_string_contains(text, word, false)
	var all: String = FileAccess.get_file_as_string("res://assets/CREDITOS.md") if FileAccess.file_exists("res://assets/CREDITOS.md") else ""
	assert_string_contains(all, "Coast Sand Rocks 02", false)


# === dados =======================================================================================

func test_parametros_do_chao_em_dados() -> void:
	var p: Resource = _params()
	if p == null:
		return
	for k: String in MAPS:
		var prop: String = "%s_texture" % k
		if not need_prop(p, prop):
			continue
		var t: Texture2D = p.get(prop) as Texture2D
		assert_not_null(t, "%s.%s e uma Texture2D" % [DATA, prop])
		if t != null:
			assert_eq(t.resource_path, DIR.path_join(str(MAPS[k])), "%s aponta para a textura importada" % prop)
	if need_prop(p, "ao_texture") and p.get("ao_texture") != null:
		assert_eq((p.get("ao_texture") as Texture2D).resource_path, DIR.path_join(AO_FILE), "ao_texture aponta para o AO importado")
	if need_prop(p, "tile_m"):
		assert_between(float(p.get("tile_m")), TILE_M.x, TILE_M.y, "D-149: escala do mundo coerente (a foto cobre 15 m; tile_m em [%.0f, %.0f] m)" % [TILE_M.x, TILE_M.y])
	if need_prop(p, "normal_strength"):
		assert_between(float(p.get("normal_strength")), NORMAL_STRENGTH.x, NORMAL_STRENGTH.y, "D-149: normal aplicada (normal_strength)")


# === material do chao do mundo aberto ============================================================

func test_chao_do_mundo_usa_a_textura_com_normal_e_rugosidade() -> void:
	var p: Resource = _params()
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
	if p == null:
		return
	for mat: ShaderMaterial in mats:
		# D-151: a Coast Sand Rocks 02 continua como base, mas pode vir como uma camada de um
		# Texture2DArray (meta "layer_paths" com as texturas de cada camada) junto com os tipos de
		# terreno; Tex.bound_paths aceita Texture2D direto ou as camadas do array.
		var bound: PackedStringArray = Tex.bound_paths(mat)
		for k: String in MAPS:
			var want: String = DIR.path_join(str(MAPS[k]))
			assert_has(bound, want, "D-149: o material do chao usa %s (%s)" % [want.get_file(), k])
		var code: String = mat.shader.code
		assert_string_contains(code, "NORMAL_MAP", false)
		assert_string_contains(code, "ROUGHNESS", false)


# === albedo final (ground_color, mesma formula do shader) ========================================

func test_albedo_do_chao_escurecido_e_dessaturado_sem_estourar() -> void:
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var map: Object = w["map"]
		var b: Rect2 = map.get("bounds")
		var ls: Array[float] = []
		var sat: float = 0.0
		var z: float = b.position.y + 1.0
		while z < b.end.y:
			var x: float = b.position.x + 1.0
			while x < b.end.x:
				if bool(map.call(&"is_walkable", x, z)):
					var c: Color = _color(w, x, z)
					ls.append(_luma(c))
					sat += c.s
				x += GRID_STEP
			z += GRID_STEP
		assert_gt(ls.size(), 500, "amostras de chao andavel (semente %d)" % seed)
		if ls.is_empty():
			continue
		ls.sort()
		var mean: float = 0.0
		for l: float in ls:
			mean += l
		mean /= float(ls.size())
		var p99: float = ls[int(float(ls.size()) * 0.99)]
		sat /= float(ls.size())
		assert_between(mean, ALBEDO_MEAN.x, ALBEDO_MEAN.y, "D-149: albedo do chao andavel com luma media em [%.2f, %.2f] (semente %d; veio %.3f)" % [ALBEDO_MEAN.x, ALBEDO_MEAN.y, seed, mean])
		assert_lte(p99, ALBEDO_P99_MAX, "D-149: albedo nao estoura (p99 da luma %.3f <= %.2f, semente %d)" % [p99, ALBEDO_P99_MAX, seed])
		assert_between(sat, ALBEDO_SAT.x, ALBEDO_SAT.y, "D-149: albedo dessaturado para o estilo A, sem virar cinza (saturacao media %.3f, semente %d)" % [sat, seed])


func test_textura_visivel_no_chao_plano_e_nas_rampas_do_relevo() -> void:
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		for band: Array in [[0.0, FLAT_MAX_DEG, "plano"], [SLOPE_DEG.x, SLOPE_DEG.y, "rampas e encostas andaveis"]]:
			var stds: Array[float] = []
			for a: Vector2 in _anchors(w, float(band[0]), float(band[1])):
				var win: PackedFloat32Array = _window(w, a.x, a.y)
				if not win.is_empty():
					stds.append(_std(win))
				if stds.size() >= MIN_WINDOWS * 2:
					break
			assert_gte(stds.size(), MIN_WINDOWS, "janelas de chao %s (semente %d)" % [band[2], seed])
			if stds.is_empty():
				continue
			stds.sort()
			var med: float = stds[stds.size() / 2]
			assert_gte(med, DETAIL_MIN, "D-149: detalhe da textura no chao %s (desvio do passa-alta em janelas de %.0f m: %.4f >= %.3f, semente %d)" % [band[2], WIN_STEP * WIN_N, med, DETAIL_MIN, seed])


func test_repeticao_da_textura_quebrada() -> void:
	var tile: float = _tile_m()
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var corrs: Array[float] = []
		var flat_detail: Array[float] = []
		for a: Vector2 in _anchors(w, 0.0, FLAT_MAX_DEG):
			var w0: PackedFloat32Array = _window(w, a.x, a.y)
			if w0.is_empty():
				continue
			flat_detail.append(_std(w0))
			for d: Vector2 in [Vector2(tile, 0.0), Vector2(0.0, tile)]:
				var w1: PackedFloat32Array = _window(w, a.x + d.x, a.y + d.y)
				if not w1.is_empty():
					corrs.append(_corr(w0, w1))
			if corrs.size() >= MIN_PAIRS * 3:
				break
		assert_gte(corrs.size(), MIN_PAIRS, "pares de janelas a %.1f m (semente %d)" % [tile, seed])
		if corrs.is_empty():
			continue
		flat_detail.sort()
		if flat_detail[flat_detail.size() / 2] < DETAIL_MIN:
			fail_test("D-149: sem detalhe de textura no chao plano para medir a repeticao (semente %d)" % seed)
			continue
		var mean: float = 0.0
		for c: float in corrs:
			mean += c
		mean /= float(corrs.size())
		assert_lt(mean, TILE_CORR_MAX, "D-149: repeticao quebrada: correlacao media do detalhe a cada %.1f m = %.2f (< %.2f; textura so repetida da ~1)" % [tile, mean, TILE_CORR_MAX])
