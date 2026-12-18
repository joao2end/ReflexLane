extends "res://tests/_support/contract_test.gd"
## D-151, parte 1: rochas. As pedras, penhascos e ruinas do mundo aberto (modelos da D-119: Kenney
## rock_*/stone_*/cliff_*/statue_*/pontes de pedra e Quaternius Rock_*/Rock_Moss_*) e as faces de
## rocha do relevo (penhascos do Chao3D, D-117/D-129) passam a usar cinco fotos do Poly Haven (CC0):
## Rock Wall 17 e Marble Rock 02 nas laterais, Aerial Rocks 01 e 02 nos topos, Defense Wall 02 nas
## ruinas; mescladas pelo mundo (ruido de grande escala e variacao por instancia), projecao triplanar
## em espaco de mundo (sem esticar), com normal e rugosidade, escurecidas para casar com o chao da
## D-149. Headless: arquivos, importacao, credito, dados, materiais no modo e a funcao espelho
## RockTexture (mesma formula do shader). Contrato: tests/CONTRATO_terrenos_d151.md.

const Tex = preload("res://tests/_support/texturas_d151.gd")
const Obs = preload("res://tests/_support/obstaculos.gd")

const DIR: String = "res://assets/texturas/rochas"
const LAYERS: PackedStringArray = ["rock_wall_17", "marble_rock_02", "aerial_rocks_01", "aerial_rocks_02", "defense_wall_02"]
const WALL: int = 0
const MARBLE: int = 1
const AERIAL_01: int = 2
const AERIAL_02: int = 3
const DEFENSE: int = 4
const NAMES: PackedStringArray = ["Rock Wall 17", "Marble Rock 02", "Aerial Rocks 01", "Aerial Rocks 02", "Defense Wall 02"]
const AUTHORS: PackedStringArray = ["Dimitrios Savva", "Amal Kumar", "Rob Tuytel", "Rob Tuytel", "Rob Tuytel"]
## Escala (m por repeticao). Paredes de perto (1,8 m e 2 m): de 0,67x a 2x o real. Fotos aereas (80 m
## e 50 m) nos topos de pedras de 1 a 5 m: de 0,1x a 1x (na escala real ficam com 25-40 px/m). Muro
## lavrado (12 m): de 0,5x a 1,5x.
const REAL_M: PackedFloat32Array = [1.8, 2.0, 80.0, 50.0, 12.0]
const TILE_RANGE: Array[Vector2] = [Vector2(1.2, 3.6), Vector2(1.33, 4.0), Vector2(8.0, 80.0), Vector2(5.0, 50.0), Vector2(6.0, 18.0)]
const NORMAL_STRENGTH: Vector2 = Vector2(0.05, 2.0)
## Fosco (estilo A e o teste da D-119): rugosidade final nunca abaixo disso.
const ROUGHNESS_FLOOR_MIN: float = 0.6
const MIX_NOISE_SCALE: Vector2 = Vector2(1.0 / 200.0, 1.0 / 4.0)

const DATA: String = "res://data/rochas_textura.tres"
const DATA_SCRIPT: String = "res://src/core/rock_texture_params.gd"
const MIRROR: String = "res://src/core/rock_texture.gd"
const ROCK_SHADER: String = "res://src/core/rocha_textura.gdshader"
## Grupos: as etiquetas `rule` dos blocos (D-119) e "relevo" (faces de rocha do Chao3D).
const GROUPS: PackedStringArray = ["rocha", "borda_rocha", "ruina", "relevo"]
const NATURAL: PackedStringArray = ["rocha", "borda_rocha", "relevo"]

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const SEEDS: Array[int] = [1001, 7001]
## Modelos de pedra (ids da D-119) cujas superficies de pedra usam o shader das rochas. D-154: as rochas
## escaneadas (rr_*, assets/rochas_realistas) usam o mesmo shader (com o normal assado do modelo).
const STONE_MODEL_RE: String = "^(rr_|rock_|stone_|cliff_|statue_|Rock_|bridge_(side|center)_stone|path_stone)"
## Modelos com musgo: a superficie de musgo continua com o material do estilo A. rock_largeA e
## rock_tallA (Kenney) nao tem superficie de musgo no .glb e saem do mundo com a D-154 (rochas
## escaneadas), entao nao entram na regra (ajuste de 2026-12-18).
const MOSS_MODELS: PackedStringArray = ["Rock_Moss_2"]

## Amostragem das superficies de pedra do mundo: ate MAX_INSTANCES por semente e ate TRIS_PER
## instancia (centroides ponderados pela area).
const MAX_INSTANCES: int = 220
const TRIS_PER: int = 24
## Mistura pelo mundo (area de pedra, as duas sementes): cada camada >= MIN_SHARE e nenhuma > MAX_SHARE.
const MIN_SHARE: PackedFloat32Array = [0.08, 0.08, 0.05, 0.05, 0.03]
const MAX_SHARE: float = 0.55
## Ruinas: o muro lavrado domina (>= 50%); rochas naturais quase sem ele (<= 5%).
const RUIN_DEFENSE_MIN: float = 0.5
const NATURAL_DEFENSE_MAX: float = 0.05
## Variedade: entre as pedras de `rocha`, Rock Wall e Marble Rock sao, cada um, a camada lateral
## dominante em >= 15% das instancias (a mesma pedra nao sai igual no mundo todo).
const DOMINANT_MIN: float = 0.15
## Mistura suave numa mesma face (normal constante): passos de 0,25 m, p99 da variacao <= 0,1.
const FACE_STEP: float = 0.25
const FACE_STEPS: int = 24
const FACE_STEP_P99: float = 0.10
## Sem esticar: retalho de 1 m (16 x 16 a cada 1/16 m) em planos de varias orientacoes; detalhe
## (desvio do passa-alta) >= 0,01 e, em cada orientacao, de 0,5x a 2x o do plano de referencia; razao
## entre o detalhe ao longo dos dois eixos do retalho de 0,5 a 2 (textura esticada fica lisa num eixo).
const PATCH_N: int = 16
const PATCH_STEP: float = 1.0 / 16.0
const PATCH_DETAIL_MIN: float = 0.01
const ORIENT_RATIO: Vector2 = Vector2(0.5, 2.0)
const AXIS_RATIO: Vector2 = Vector2(0.5, 2.0)
const PATCHES: int = 16
## Claridade (albedo sRGB antes da luz): escurecido e dessaturado para casar com o chao da D-149
## (luma media do chao em [0,20; 0,36]); fosco e legivel.
const ROCK_LUMA: Vector2 = Vector2(0.15, 0.42)
const ROCK_P99_MAX: float = 0.60
const ROCK_SAT_MAX: float = 0.25
const GROUND_RATIO: Vector2 = Vector2(0.6, 1.8)
## Penhascos do relevo: ground_color (D-117, espelho do shader do chao) igual ao RockTexture "relevo"
## (|luma| medio <= 0,05) e com detalhe (janelas de 2 m, mediana >= 0,008).
const CLIFF_MIN_DEG: float = 42.0
const CLIFF_LUMA_DIFF: float = 0.05
const CLIFF_DETAIL_MIN: float = 0.008
const CLIFF_WIN_STEP: float = 0.125
const CLIFF_WIN_N: int = 16

var _worlds: Dictionary = {}
var _samples: Dictionary = {}


# === helpers =====================================================================================

func _world(seed: int) -> Dictionary:
	if _worlds.has(seed):
		return _worlds[seed]
	var gen: GDScript = need_script(GENERATOR)
	if gen == null or not need_method(gen, "generate_world"):
		return {}
	var w: Variant = gen.call(&"generate_world", load(RULES_DATA), load(LIBRARY), seed)
	if not (w is Dictionary) or not (w as Dictionary).has("map"):
		fail_test("contrato: generate_world devolve Dictionary com 'map'")
		return {}
	_worlds[seed] = w
	return w


func _mirror() -> GDScript:
	var s: GDScript = need_script(MIRROR)
	if s == null or not need_method(s, "layer_weights") or not need_method(s, "albedo"):
		return null
	return s


func _maps(i: int) -> Dictionary:
	var id: String = LAYERS[i]
	return {"albedo": DIR.path_join(id + "_diff_2k.jpg"), "normal": DIR.path_join(id + "_nor_gl_2k.jpg"),
		"roughness": DIR.path_join(id + "_rough_2k.jpg")}


func _params() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("D-151: falta %s (texturas das rochas em dados)" % DATA)
		return null
	var p: Resource = load(DATA)
	if p == null or p.get_script() == null or (p.get_script() as Script).resource_path != DATA_SCRIPT:
		fail_test("D-151: %s usa o script %s" % [DATA, DATA_SCRIPT])
		return null
	return p


static func _is_rock_material(mat: Material) -> bool:
	return mat is ShaderMaterial and (mat as ShaderMaterial).shader != null \
		and (mat as ShaderMaterial).shader.resource_path == ROCK_SHADER


## Superficie de pedra: material da familia "pedra" (nome do material do modelo, D-119) ou ja com o
## shader das rochas.
static func _stone_surface(mat: Material) -> bool:
	if mat == null:
		return false
	return _is_rock_material(mat) or Obs.family(mat.resource_name) == "pedra"


## Amostras das superficies de pedra dos blocos de uma semente: [{g: grupo, i: instancia, p, n, a}].
func _surface_samples(seed: int) -> Array:
	if _samples.has(seed):
		return _samples[seed]
	var out: Array = []
	var w: Dictionary = _world(seed)
	if w.is_empty():
		return out
	var lib: TerrainLibrary = load(LIBRARY) as TerrainLibrary
	var picked: Array = []
	for v: Variant in w.get("blockers", []):
		var it: Dictionary = v
		if ["rocha", "borda_rocha", "ruina"].has(str(it.get("rule", ""))):
			picked.append(it)
	var stride: int = maxi(1, picked.size() / MAX_INSTANCES)
	var inst: int = 0
	for k: int in range(0, picked.size(), stride):
		var it: Dictionary = picked[k]
		var mesh: ArrayMesh = DecorationBuilder.model_mesh(str(it.get("m", "")), lib)
		if mesh == null:
			continue
		var xf: Transform3D = DecorationBuilder.item_transform(it)
		var tris: Array = []
		var total: float = 0.0
		for si: int in mesh.get_surface_count():
			if not _stone_surface(mesh.surface_get_material(si)):
				continue
			var arr: Array = mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var n_tri: int = (idx.size() if not idx.is_empty() else vs.size()) / 3
			for t: int in n_tri:
				var a: Vector3 = xf * vs[idx[t * 3] if not idx.is_empty() else t * 3]
				var b: Vector3 = xf * vs[idx[t * 3 + 1] if not idx.is_empty() else t * 3 + 1]
				var c: Vector3 = xf * vs[idx[t * 3 + 2] if not idx.is_empty() else t * 3 + 2]
				var cr: Vector3 = (b - a).cross(c - a)
				var area: float = cr.length() * 0.5
				if area < 1e-5:
					continue
				tris.append([(a + b + c) / 3.0, cr.normalized(), area])
				total += area
		if tris.is_empty():
			continue
		tris.sort_custom(func(x: Array, y: Array) -> bool: return float(x[2]) > float(y[2]))
		for t: int in mini(TRIS_PER, tris.size()):
			var tr: Array = tris[t]
			out.append({"g": str(it.get("rule", "")), "i": inst, "p": tr[0], "n": tr[1], "a": float(tr[2])})
		inst += 1
	_samples[seed] = out
	return out


func _weights(m: GDScript, group: String, p: Vector3, n: Vector3) -> PackedFloat32Array:
	return PackedFloat32Array(m.call(&"layer_weights", group, p, n))


func _albedo(m: GDScript, group: String, p: Vector3, n: Vector3) -> Color:
	return m.call(&"albedo", group, p, n)


## Retalho PATCH_N x PATCH_N de lumas no plano por `o` com eixos u, v (unitarios).
func _patch(m: GDScript, group: String, o: Vector3, u: Vector3, v: Vector3) -> PackedFloat32Array:
	var n: Vector3 = u.cross(v).normalized()
	var l: PackedFloat32Array = PackedFloat32Array()
	for j: int in PATCH_N:
		for i: int in PATCH_N:
			l.append(Tex.luma(_albedo(m, group, o + u * (float(i) * PATCH_STEP) + v * (float(j) * PATCH_STEP), n)))
	return l


# === arquivos, importacao e credito ==============================================================

func test_texturas_das_rochas_copiadas_e_importadas() -> void:
	var problems: PackedStringArray = []
	for i: int in LAYERS.size():
		var maps: Dictionary = _maps(i)
		for kind: String in maps:
			problems.append_array(Tex.import_problems(str(maps[kind]), kind == "normal"))
		var ao: String = DIR.path_join(LAYERS[i] + "_ao_2k.jpg")
		if FileAccess.file_exists(ao):
			problems.append_array(Tex.import_problems(ao, false))
	assert_eq(problems.size(), 0, "D-151: as cinco texturas de rocha copiadas de art/vendor/polyhaven/<id>/ para %s com mipmaps, compressao na GPU e o normal como normal map:\n%s" % [DIR, "\n".join(problems.slice(0, 16))])


func test_credito_cc0_das_rochas() -> void:
	var text: String = Tex.credit_text(DIR)
	assert_ne(text, "", "D-151: %s/CREDITOS.md com origem, autor e licenca" % DIR)
	var all: String = FileAccess.get_file_as_string("res://assets/CREDITOS.md") if FileAccess.file_exists("res://assets/CREDITOS.md") else ""
	var missing: PackedStringArray = []
	for i: int in LAYERS.size():
		for word: String in [NAMES[i], AUTHORS[i], "polyhaven.com/a/" + LAYERS[i]]:
			if not text.contains(word):
				missing.append("%s/CREDITOS.md sem '%s'" % [DIR, word])
		if not all.contains(NAMES[i]):
			missing.append("assets/CREDITOS.md sem '%s'" % NAMES[i])
	if not text.contains("CC0"):
		missing.append("%s/CREDITOS.md sem 'CC0'" % DIR)
	assert_eq(missing.size(), 0, "D-151: credito das texturas (CC0, Poly Haven):\n%s" % "\n".join(missing))


# === dados =======================================================================================

func test_texturas_das_rochas_em_dados() -> void:
	var p: Resource = _params()
	if p == null:
		return
	for prop: String in ["layer_ids", "albedo_textures", "normal_textures", "roughness_textures", "tile_m",
			"side_weights", "top_weights", "mix_noise_scale", "normal_strength", "roughness_floor"]:
		if not need_prop(p, prop):
			return
	assert_eq(PackedStringArray(p.get("layer_ids")), LAYERS, "D-151: layer_ids das rochas na ordem do contrato")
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
		problems.append("tile_m com %d valores" % tiles.size())
	else:
		for i: int in LAYERS.size():
			if tiles[i] < TILE_RANGE[i].x or tiles[i] > TILE_RANGE[i].y:
				problems.append("tile_m[%s] = %.2f m fora de [%.2f, %.2f] (a foto cobre %.1f m)" % [LAYERS[i], tiles[i], TILE_RANGE[i].x, TILE_RANGE[i].y, REAL_M[i]])
	for prop: String in ["side_weights", "top_weights"]:
		var d: Dictionary = p.get(prop)
		for g: String in GROUPS:
			if not d.has(g):
				problems.append("%s sem o grupo '%s'" % [prop, g])
				continue
			var ws: PackedFloat32Array = PackedFloat32Array(d[g])
			if ws.size() != LAYERS.size():
				problems.append("%s['%s'] com %d pesos" % [prop, g, ws.size()])
				continue
			var sum: float = 0.0
			for x: float in ws:
				sum += maxf(x, 0.0)
			if sum <= 0.0:
				problems.append("%s['%s'] sem peso" % [prop, g])
				continue
			if NATURAL.has(g) and ws[DEFENSE] > 0.0:
				problems.append("%s['%s']: Defense Wall (pedra lavrada) so nas ruinas" % [prop, g])
			if g == "ruina" and ws[DEFENSE] < _max(ws):
				problems.append("%s['ruina']: Defense Wall e a camada de maior peso" % prop)
			if prop == "side_weights" and NATURAL.has(g) and (ws[WALL] + ws[MARBLE]) / sum < 0.5:
				problems.append("side_weights['%s']: Rock Wall + Marble Rock >= 50%% nas laterais" % g)
			if prop == "side_weights" and g == "relevo" and (ws[WALL] <= 0.0 or ws[MARBLE] <= 0.0):
				problems.append("side_weights['relevo']: penhascos do relevo com Rock Wall e Marble Rock")
			if prop == "top_weights" and (g == "rocha" or g == "borda_rocha") and (ws[AERIAL_01] + ws[AERIAL_02]) / sum < 0.5:
				problems.append("top_weights['%s']: Aerial Rocks 01 + 02 >= 50%% nos topos" % g)
	var ms: float = float(p.get("mix_noise_scale"))
	if ms < MIX_NOISE_SCALE.x or ms > MIX_NOISE_SCALE.y:
		problems.append("mix_noise_scale %.4f /m fora de [%.4f, %.4f]" % [ms, MIX_NOISE_SCALE.x, MIX_NOISE_SCALE.y])
	if float(p.get("normal_strength")) < NORMAL_STRENGTH.x or float(p.get("normal_strength")) > NORMAL_STRENGTH.y:
		problems.append("normal_strength %.2f fora de [%.2f, %.2f]" % [float(p.get("normal_strength")), NORMAL_STRENGTH.x, NORMAL_STRENGTH.y])
	if float(p.get("roughness_floor")) < ROUGHNESS_FLOOR_MIN:
		problems.append("roughness_floor %.2f < %.2f (fosco, estilo A)" % [float(p.get("roughness_floor")), ROUGHNESS_FLOOR_MIN])
	assert_eq(problems.size(), 0, "D-151: %s\n%s" % [DATA, "\n".join(problems)])


static func _max(ws: PackedFloat32Array) -> float:
	var m: float = -1.0e9
	for x: float in ws:
		m = maxf(m, x)
	return m


# === materiais no modo ===========================================================================

func test_pedras_do_mundo_usam_o_shader_das_rochas() -> void:
	var m: Node = spawn_mode(SCENE, {"level": "facil", "player_pos": [0, 0, 0], "enemies_passive": true,
		"map_seed": SEEDS[0], "enemies": []})
	if m == null:
		return
	await wait_physics_frames(3)
	var re: RegEx = RegEx.new()
	re.compile(STONE_MODEL_RE)
	var lib: TerrainLibrary = load(LIBRARY) as TerrainLibrary
	var problems: PackedStringArray = []
	var stone_mmis: int = 0
	var rock_mat: ShaderMaterial = null
	var seen: Dictionary = {}
	for root_name: String in ["Arena3D", "Decoracao3D"]:
		var root: Node = m.get_node_or_null(root_name)
		if root == null:
			problems.append("contrato: %s" % root_name)
			continue
		for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
			var id: String = str(mmi.get_meta(&"modelo", ""))
			if id == "" or re.search(id) == null or mmi.multimesh == null or mmi.multimesh.mesh == null:
				continue
			stone_mmis += 1
			var mesh: Mesh = mmi.multimesh.mesh
			var rock_surfaces: int = 0
			var other_surfaces: int = 0
			for si: int in mesh.get_surface_count():
				var mat: Material = mmi.material_override if mmi.material_override != null else mesh.surface_get_material(si)
				if _is_rock_material(mat):
					rock_surfaces += 1
					rock_mat = mat as ShaderMaterial
					if (mat as ShaderMaterial).next_pass != null:
						problems.append("%s: material das rochas com next_pass (draw a mais, D-002)" % id)
				else:
					other_surfaces += 1
					if mat != null and Obs.family(mat.resource_name) == "pedra" and not seen.has(id):
						problems.append("%s: superficie de pedra '%s' sem o shader das rochas" % [id, mat.resource_name])
			if rock_surfaces == 0 and not seen.has(id):
				problems.append("%s: nenhuma superficie com %s" % [id, ROCK_SHADER])
			if MOSS_MODELS.has(id) and other_surfaces == 0 and not seen.has(id):
				problems.append("%s: o musgo some (a superficie de musgo continua com o material do estilo A)" % id)
			var ref: ArrayMesh = DecorationBuilder.model_mesh(id, lib)
			if ref != null and mesh.get_surface_count() != ref.get_surface_count() and not seen.has(id):
				problems.append("%s: %d superficies (o modelo tem %d; sem draw a mais)" % [id, mesh.get_surface_count(), ref.get_surface_count()])
			seen[id] = true
	assert_gte(stone_mmis, 6, "modelos de pedra no mundo (semente %d)" % SEEDS[0])
	if rock_mat != null:
		var bound: PackedStringArray = Tex.bound_paths(rock_mat)
		var missing: PackedStringArray = []
		for i: int in LAYERS.size():
			var maps: Dictionary = _maps(i)
			for kind: String in maps:
				if not bound.has(str(maps[kind])):
					missing.append(str(maps[kind]).get_file())
		assert_eq(missing.size(), 0, "D-151: o shader das rochas liga as 15 texturas (Texture2D ou Texture2DArray com meta '%s'); faltam: %s" % [Tex.META_LAYER_PATHS, ", ".join(missing)])
		var code: String = rock_mat.shader.code
		assert_true(Tex.writes(code, "ALBEDO"), "D-151: rochas escrevem ALBEDO")
		assert_true(Tex.writes(code, "NORMAL_MAP") or Tex.writes(code, "NORMAL"), "D-151: rochas com o mapa normal (NORMAL_MAP/NORMAL)")
		assert_true(Tex.writes(code, "ROUGHNESS"), "D-151: rochas com a rugosidade")
		assert_false(Tex.writes(code, "EMISSION"), "estilo A: nada brilha (D-119)")
		assert_lte(Tex.sampler_count(rock_mat.shader), Tex.MAX_SAMPLERS, "D-151/D-002: samplers do shader das rochas (<= %d)" % Tex.MAX_SAMPLERS)
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 16)))


func test_penhascos_do_relevo_usam_as_texturas_de_rocha() -> void:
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
		for i: int in [WALL, MARBLE]:
			var maps: Dictionary = _maps(i)
			for kind: String in maps:
				if not bound.has(str(maps[kind])):
					missing.append(str(maps[kind]).get_file())
		assert_eq(missing.size(), 0, "D-151: as faces de rocha do relevo (penhascos do Chao3D) usam Rock Wall 17 e Marble Rock 02; faltam: %s" % ", ".join(missing))


# === espelho na CPU (RockTexture, mesma formula do shader) =======================================

func test_rochas_mescladas_pelo_mundo_sem_uma_dominar() -> void:
	var mi: GDScript = _mirror()
	if mi == null:
		return
	var share: PackedFloat32Array = PackedFloat32Array()
	share.resize(LAYERS.size())
	var total: float = 0.0
	var ruin_def: float = 0.0
	var ruin_tot: float = 0.0
	var nat_def: float = 0.0
	var nat_tot: float = 0.0
	var dom: Dictionary = {}
	var rock_inst: Dictionary = {}
	for seed: int in SEEDS:
		var ss: Array = _surface_samples(seed)
		assert_gt(ss.size(), 300, "amostras de superficie de pedra (semente %d)" % seed)
		var per_inst: Dictionary = {}
		for s: Dictionary in ss:
			var ws: PackedFloat32Array = _weights(mi, str(s["g"]), s["p"], s["n"])
			if ws.size() != LAYERS.size():
				fail_test("D-151: RockTexture.layer_weights devolve %d pesos (esperado %d)" % [ws.size(), LAYERS.size()])
				return
			var a: float = float(s["a"])
			for i: int in LAYERS.size():
				share[i] += ws[i] * a
			total += a
			if str(s["g"]) == "ruina":
				ruin_def += ws[DEFENSE] * a
				ruin_tot += a
			else:
				nat_def += ws[DEFENSE] * a
				nat_tot += a
			if str(s["g"]) == "rocha" and absf((s["n"] as Vector3).y) < 0.6:
				var key: String = "%d_%d" % [seed, int(s["i"])]
				var acc: Vector2 = per_inst.get(key, Vector2.ZERO)
				per_inst[key] = acc + Vector2(ws[WALL], ws[MARBLE]) * a
		for key: String in per_inst:
			var acc: Vector2 = per_inst[key]
			rock_inst[key] = true
			var d: String = "wall" if acc.x >= acc.y else "marble"
			dom[d] = int(dom.get(d, 0)) + 1
	if total <= 0.0:
		return
	for i: int in LAYERS.size():
		var f: float = share[i] / total
		assert_gte(f, MIN_SHARE[i], "D-151: '%s' cobre %.1f%% da area de pedra (>= %.0f%%)" % [LAYERS[i], f * 100.0, MIN_SHARE[i] * 100.0])
		assert_lte(f, MAX_SHARE, "D-151: '%s' cobre %.1f%% da area de pedra (<= %.0f%%: nenhuma domina)" % [LAYERS[i], f * 100.0, MAX_SHARE * 100.0])
	assert_gte(ruin_def / maxf(ruin_tot, 0.001), RUIN_DEFENSE_MIN, "D-151: ruinas com Defense Wall 02 (%.0f%% da area)" % (100.0 * ruin_def / maxf(ruin_tot, 0.001)))
	assert_lte(nat_def / maxf(nat_tot, 0.001), NATURAL_DEFENSE_MAX, "D-151: rochas naturais quase sem pedra lavrada (%.1f%%)" % (100.0 * nat_def / maxf(nat_tot, 0.001)))
	var n_inst: float = float(maxi(rock_inst.size(), 1))
	assert_gte(rock_inst.size(), 40, "pedras de 'rocha' medidas")
	assert_gte(float(dom.get("wall", 0)) / n_inst, DOMINANT_MIN, "D-151: Rock Wall 17 domina as laterais de %d de %d pedras (>= %.0f%%)" % [int(dom.get("wall", 0)), rock_inst.size(), DOMINANT_MIN * 100.0])
	assert_gte(float(dom.get("marble", 0)) / n_inst, DOMINANT_MIN, "D-151: Marble Rock 02 domina as laterais de %d de %d pedras (>= %.0f%%)" % [int(dom.get("marble", 0)), rock_inst.size(), DOMINANT_MIN * 100.0])


func test_mistura_suave_numa_mesma_face() -> void:
	var mi: GDScript = _mirror()
	if mi == null:
		return
	var steps: Array[float] = []
	var worst: String = ""
	var max_d: float = 0.0
	for seed: int in SEEDS:
		var ss: Array = _surface_samples(seed)
		for k: int in range(0, ss.size(), maxi(1, ss.size() / 30)):
			var s: Dictionary = ss[k]
			var n: Vector3 = s["n"]
			var u: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			var prev: PackedFloat32Array = PackedFloat32Array()
			for j: int in FACE_STEPS:
				var p: Vector3 = (s["p"] as Vector3) + u * (float(j) * FACE_STEP)
				var ws: PackedFloat32Array = _weights(mi, str(s["g"]), p, n)
				if prev.size() == ws.size():
					var d: float = 0.0
					for i: int in ws.size():
						d = maxf(d, absf(ws[i] - prev[i]))
					steps.append(d)
					if d > max_d:
						max_d = d
						worst = "%s %s (grupo %s)" % [p, n, s["g"]]
				prev = ws
	assert_gt(steps.size(), 200, "passos medidos nas faces")
	if steps.is_empty():
		return
	steps.sort()
	var p99: float = steps[int(float(steps.size()) * 0.99)]
	assert_lte(p99, FACE_STEP_P99, "D-151: mistura das texturas numa mesma face muda %.3f (p99) a cada %.2f m (<= %.2f: sem borda dura; pior em %s)" % [p99, FACE_STEP, FACE_STEP_P99, worst])


func test_rochas_nao_esticam_em_nenhuma_orientacao() -> void:
	var mi: GDScript = _mirror()
	if mi == null:
		return
	# Planos: topo (normal para cima), laterais (+x, +z, diagonal) e inclinados a 45 graus.
	var orients: Array = [["topo", Vector3.UP], ["lateral_x", Vector3.RIGHT], ["lateral_z", Vector3.BACK],
		["lateral_diag", Vector3(1, 0, 1).normalized()], ["incl_x", Vector3(1, 1, 0).normalized()],
		["incl_z", Vector3(0, 1, -1).normalized()], ["baixo_45", Vector3(1, -1, 0).normalized()]]
	for group: String in ["rocha", "borda_rocha", "ruina", "relevo"]:
		var ref: float = -1.0
		for o: Array in orients:
			var n: Vector3 = o[1]
			if group == "relevo" and str(o[0]) == "topo":
				continue  # topo do relevo e chao andavel (parte 2)
			var u: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			var v: Vector3 = n.cross(u).normalized()
			var details: Array = []
			var axis: Array = []
			for k: int in PATCHES:
				var origin: Vector3 = Vector3(-90.0 + 11.3 * float(k), 1.0 + 0.37 * float(k % 5), 40.0 - 7.9 * float(k))
				var l: PackedFloat32Array = _patch(mi, group, origin, u, v)
				details.append(Tex.std(Tex.highpass(l, PATCH_N)))
				var su: float = Tex.std(Tex.highpass_axis(l, PATCH_N, 0))
				var sv: float = Tex.std(Tex.highpass_axis(l, PATCH_N, 1))
				axis.append(su / maxf(sv, 1e-6))
			var med: float = Tex.median(details)
			var ar: float = Tex.median(axis)
			assert_gte(med, PATCH_DETAIL_MIN, "D-151: %s/%s: detalhe da textura %.4f (>= %.3f)" % [group, o[0], med, PATCH_DETAIL_MIN])
			assert_between(ar, AXIS_RATIO.x, AXIS_RATIO.y, "D-151: %s/%s: detalhe ao longo dos dois eixos (razao %.2f; textura esticada fica lisa num eixo)" % [group, o[0], ar])
			if ref < 0.0:
				ref = med
			elif ref > 0.0:
				assert_between(med / ref, ORIENT_RATIO.x, ORIENT_RATIO.y, "D-151: %s/%s: detalhe %.4f vs %.4f do primeiro plano (projecao triplanar: mesma escala em qualquer orientacao)" % [group, o[0], med, ref])


func test_rochas_escurecidas_para_casar_com_o_chao() -> void:
	var mi: GDScript = _mirror()
	if mi == null:
		return
	var gen: GDScript = load(GENERATOR) as GDScript
	for seed: int in SEEDS:
		var ss: Array = _surface_samples(seed)
		if ss.is_empty():
			return
		var ls: Array[float] = []
		var sat: float = 0.0
		for s: Dictionary in ss:
			var c: Color = _albedo(mi, str(s["g"]), s["p"], s["n"])
			ls.append(Tex.luma(c))
			sat += c.s
		ls.sort()
		var mean: float = Tex.mean(ls)
		sat /= float(ls.size())
		assert_between(mean, ROCK_LUMA.x, ROCK_LUMA.y, "D-151: albedo das rochas com luma media em [%.2f, %.2f] (semente %d; veio %.3f)" % [ROCK_LUMA.x, ROCK_LUMA.y, seed, mean])
		assert_lte(ls[int(float(ls.size()) * 0.99)], ROCK_P99_MAX, "D-151: rochas sem estourar (p99 da luma, semente %d)" % seed)
		assert_lte(sat, ROCK_SAT_MAX, "D-151: rochas dessaturadas (saturacao media %.3f, semente %d)" % [sat, seed])
		# Mesmo tom do chao andavel (D-149): nem rocha clara lavada sobre chao escuro, nem buraco preto.
		var w: Dictionary = _world(seed)
		var map: Object = w["map"]
		var b: Rect2 = map.get("bounds")
		var gl: Array[float] = []
		var z: float = b.position.y + 2.0
		while z < b.end.y:
			var x: float = b.position.x + 2.0
			while x < b.end.x:
				if bool(map.call(&"is_walkable", x, z)):
					gl.append(Tex.luma(gen.call(&"ground_color", w, x, z)))
				x += 6.0
			z += 6.0
		var gm: float = Tex.mean(gl)
		if gm > 0.0:
			assert_between(mean / gm, GROUND_RATIO.x, GROUND_RATIO.y, "D-151: rocha/chao = %.2f (luma %.3f / %.3f, semente %d)" % [mean / gm, mean, gm, seed])


func test_penhascos_do_relevo_com_textura_de_rocha_no_ground_color() -> void:
	var mi: GDScript = _mirror()
	if mi == null:
		return
	var gen: GDScript = load(GENERATOR) as GDScript
	for seed: int in SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var map: Object = w["map"]
		var b: Rect2 = map.get("bounds")
		var diffs: Array[float] = []
		var details: Array = []
		var z: float = b.position.y + 3.0
		while z < b.end.y - 3.0:
			var x: float = b.position.x + 3.0
			while x < b.end.x - 3.0:
				var s: float = float(map.call(&"get_slope_deg", x, z))
				if s >= CLIFF_MIN_DEG and not bool(map.call(&"is_walkable", x, z)):
					var h: float = float(map.call(&"get_ground_height", x, z))
					var gx: float = (float(map.call(&"get_ground_height", x + 0.5, z)) - float(map.call(&"get_ground_height", x - 0.5, z)))
					var gz: float = (float(map.call(&"get_ground_height", x, z + 0.5)) - float(map.call(&"get_ground_height", x, z - 0.5)))
					var n: Vector3 = Vector3(-gx, 1.0, -gz).normalized()
					var gc: Color = gen.call(&"ground_color", w, x, z)
					var rc: Color = _albedo(mi, "relevo", Vector3(x, h, z), n)
					diffs.append(absf(Tex.luma(gc) - Tex.luma(rc)))
					if details.size() < 30:
						var l: PackedFloat32Array = PackedFloat32Array()
						for j: int in CLIFF_WIN_N:
							for i: int in CLIFF_WIN_N:
								l.append(Tex.luma(gen.call(&"ground_color", w, x + float(i) * CLIFF_WIN_STEP, z + float(j) * CLIFF_WIN_STEP)))
						details.append(Tex.std(Tex.highpass(l, CLIFF_WIN_N)))
				x += 2.0
			z += 2.0
		assert_gte(diffs.size(), 12, "pontos de penhasco do relevo (semente %d)" % seed)
		if diffs.is_empty():
			continue
		assert_lte(Tex.mean(diffs), CLIFF_LUMA_DIFF, "D-151/D-117: ground_color dos penhascos espelha a rocha do shader (|luma| medio %.3f, semente %d)" % [Tex.mean(diffs), seed])
		assert_gte(Tex.median(details), CLIFF_DETAIL_MIN, "D-151: penhascos do relevo com textura de rocha (detalhe %.4f, semente %d; hoje a cor e lisa)" % [Tex.median(details), seed])
