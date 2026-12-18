extends "res://tests/_support/contract_test.gd"
## D-101 (Kiting): camada de decoracao do mapa. Natureza do Ultimate Nature (D-084, modelos do
## pipeline res://assets/natureza/) misturada a props futuristas da biblioteca de terreno,
## FORA da area de jogo e em ilhas/canteiros nao andaveis; nada dentro de ponto andavel, nada
## tapando a visao da camera, sem colisao propria; variacao de escala e giro; montada uma vez
## pelo DecorationBuilder com MultiMesh (poucos nos), dentro do orcamento (D-002) e legivel (D-019).
## D-107: os itens vem do gerador semantico (SemanticMapGenerator.generate com a semente da
## partida), nao mais de uma lista fixa em JSON; mesma semente, mesma decoracao. As partidas deste
## teste fixam a semente (scenario_setup "map_seed"); as regras valem para qualquer semente
## (tests/kiting/test_mapa_semantico.gd testa 20).
## A decoracao e cenario estatico: a nevoa (D-075/D-078) cobre ela como cobre o terreno.
## D-103: a natureza e do Kiting e aparece de verdade na camera do jogo: de posicoes normais da
## heroina (centro da clareira, meio de cada rota, perto das plataformas) varias instancias de
## natureza, dentro dos muros, caem no quadro da camera e com a nevoa clara (dentro/perto da
## visao). Ilhas e canteiros nao andaveis dentro do mapa valem (obstaculos, cantos, beiradas).
## Contrato: tests/CONTRATO_cenario_detalhes.md (+ tests/CONTRATO_mapa_semantico.md, D-107).
## D-115 (tests/CONTRATO_mundo_aberto.md): mundo aberto montado por blocos ativos. O mapa andavel de
## referencia e o do modo (get_terrain_map()), a amostragem e a janela de 40 m em volta do inicio,
## itens com etiqueta "ponte" podem ficar sobre o andavel (caminho sobre o rio) e os pontos de vista
## da D-103 (mesmas coordenadas, a ate ~28 m do inicio) perderam os nomes do layout (rotas/plataformas). test_decoracao_vem_dos_dados_pelo_builder saiu (ver
## test_mundo_aberto_jogo: decoracao = itens do generate_world nos blocos ativos).
## D-119, complemento de 2026-12-18 (tests/CONTRATO_obstaculos_modelos.md): os props futuristas/procedurais
## da biblioteca sairam do mundo aberto; a decoracao e so de modelos baixados (Quaternius/Kenney).

const Deco = preload("res://tests/_support/decoracao.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const LAYOUT: String = "res://data/terreno/layouts/kiting_futurista.json"
const BUILDER: String = "res://src/core/decoration_builder.gd"
## D-107: gerador semantico e regras (tests/CONTRATO_mapa_semantico.md).
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
## Semente fixa das partidas deste teste (D-107: sem ela cada partida tem um mapa novo).
const MAP_SEED: int = 1001
const NODE: String = "Decoracao3D"
const ARENA_NODE: String = "Arena3D"
const MAP_SCRIPT: String = "res://src/core/terrain_map.gd"
const LAYOUT_BUILDER: String = "res://src/core/terrain_builder.gd"
const MODE_API: PackedStringArray = ["get_map_bounds", "is_walkable", "get_player", "get_enemies"]

## Quantidades (D-101: "mais detalhes").
const MIN_NATURE: int = 60
const MIN_NATURE_MODELS: int = 8
const REQUIRED_KINDS: PackedStringArray = ["arvore", "arbusto", "pedra", "grama", "flor"]
## Instancias perto do mapa (a ate NEAR_EDGE m fora dos limites, ou dentro): aparecem no jogo.
const MIN_NEAR: int = 20
const NEAR_EDGE: float = 10.0
## Variacao: escala max/min entre as instancias de natureza, giros distintos (arredondados).
const MIN_SCALE_SPREAD: float = 1.3
const MIN_YAWS: int = 8
const YAW_ROUND: float = 5.0
## Em pe (sem tombar): eixo Y da instancia x cima.
const MIN_UPRIGHT: float = 0.98
## Altura da origem da instancia (m) ACIMA DO CHAO no ponto dela (D-117: o chao tem relevo; antes
## era a altura absoluta, com chao 0): no chao, em cima de obstaculo baixo, nunca voando.
const MIN_Y: float = -0.2
const MAX_Y: float = 2.5
## Amostragem da pegada XZ (m).
const FOOT_STEP: float = 0.25
## Visao (mesma camera do teste do mapa: pitch -55, yaw 45, raio de 8 m a 1 m do chao).
const CAM_PITCH_DEG: float = -55.0
const CAM_YAW_DEG: float = 45.0
const VIS_H: float = 1.0
const VIS_RAY: float = 8.0
const VIS_EVERY: int = 2
const GRID: float = 1.0
const MAX_OCCLUDED: float = 0.01
const BIN: float = 4.0
## Orcamento (D-002).
const MAX_MESH_INSTANCES: int = 2
const MAX_DRAWS: int = 48
const MAX_TRIS: int = 150000
const MAX_LIGHTS: int = 4
const FRAMES: int = 60
## Legibilidade perto da area de jogo (limites do mapa + READ_MARGIN m).
const READ_MARGIN: float = 6.0
const MAX_LUMA: float = 0.8
const MAX_SAT: float = 0.85
const MIN_RED_GAP: float = 0.1
const MAX_EMISSION: float = 1.5
## D-103: visivel na camera do jogo. Posicoes tipicas da heroina (mundo, no chao andavel).
const VIEW_SPOTS: Dictionary = {
	"canto da clareira": Vector3(-13, 0, 13),
	"leste do inicio": Vector3(24, 0, 0),
	"oeste do inicio": Vector3(-24, 0, 0),
	"sul do inicio (+Z)": Vector3(0, 0, 24),
	"norte do inicio (-Z)": Vector3(0, 0, -24),
	"nordeste do inicio": Vector3(15, 0, -23),
	"sudoeste do inicio": Vector3(-15, 0, 21),
}
## D-115: meio-lado (m) da janela em volta do inicio; etiqueta dos itens de ponte.
const WORLD_WINDOW: float = 40.0
const TAG_BRIDGE: String = "ponte"
## Por posicao: instancias de natureza distintas no quadro, tipos distintos, arvores.
const MIN_VIEW_NATURE: int = 8
const MIN_VIEW_KINDS: int = 3
const MIN_VIEW_TREES: int = 1
## Densidade maxima da nevoa (0 claro, 1 penumbra cheia) na parte mais clara da pegada XZ da
## instancia (amostra de FOG_STEP m): parte da silhueta dentro ou perto da visao (a borda
## gradual da D-078 passa por ~0,5 perto do raio de visao; celula bloqueada escurece depois da
## face que olha a heroina, entao em ilha/obstaculo vale a beirada iluminada).
const MAX_VIEW_FOG: float = 0.5
const FOG_STEP: float = 0.5
## Margem dentro da tela (fracao da meia altura): a instancia aparece, nao so encosta na borda.
const VIEW_MARGIN: float = 0.03
## Tela do jogo (o headless roda numa janela minuscula: o quadro e medido na resolucao do projeto).
const VIEW_W_SETTING: String = "display/window/size/viewport_width"
const VIEW_H_SETTING: String = "display/window/size/viewport_height"

var _cache: Dictionary = {}


func _mode() -> Node:
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]],
		"enemies_passive": true, "map_seed": MAP_SEED})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in MODE_API:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(3)
	return m


func _deco(m: Node) -> Node3D:
	if m == null:
		return null
	var n: Node = m.get_node_or_null(NODE)
	if n == null or not (n is Node3D):
		fail_test("contrato: o modo Kiting nao tem o filho Node3D %s (decoracao D-101, montada dos dados)" % NODE)
		return null
	return n as Node3D


func _library() -> Resource:
	return load(LIBRARY) if ResourceLoader.exists(LIBRARY) else null


## Ids de props futuristas: modulos da biblioteca com tag decoracao/luz e sem natureza.
func _prop_ids() -> Dictionary:
	var out: Dictionary = {}
	var lib: Resource = _library()
	if lib == null:
		return out
	for mod: Resource in lib.get("modules"):
		if mod == null:
			continue
		var tags: PackedStringArray = mod.get("tags")
		if (tags.has("decoracao") or tags.has("luz")) and not tags.has("natureza"):
			out[str(mod.get("id"))] = true
	return out


## D-115: mapa andavel da partida (TerrainMap do mundo, get_terrain_map()).
func _map(m: Node) -> RefCounted:
	if m == null or not need_method(m, "get_terrain_map"):
		return null
	return m.call(&"get_terrain_map") as RefCounted


## Dados de uma partida montada (so dados, sem nos: o modo e liberado no fim de cada teste):
## limites, grade andavel, instancias e triangulos da decoracao, mapa andavel.
func _geo() -> Dictionary:
	if not _cache.is_empty():
		if not bool(_cache["ok"]):
			fail_test("contrato: decoracao indisponivel (ver o primeiro teste que falhou)")
		return _cache
	_cache = {"ok": false}
	var m: Node = await _mode()
	var d: Node3D = _deco(m)
	var map: RefCounted = _map(m)
	if d == null or map == null:
		return _cache
	var b: Variant = m.call(&"get_map_bounds")
	if not (b is Rect2):
		fail_test("contrato: get_map_bounds() deveria devolver Rect2")
		return _cache
	var walk: Dictionary = {}
	var rect: Rect2 = (b as Rect2).intersection(Rect2(-WORLD_WINDOW, -WORLD_WINDOW, WORLD_WINDOW * 2.0, WORLD_WINDOW * 2.0))
	for i: int in int(rect.size.x / GRID):
		for j: int in int(rect.size.y / GRID):
			var x: float = rect.position.x + (float(i) + 0.5) * GRID
			var z: float = rect.position.y + (float(j) + 0.5) * GRID
			walk[Vector2i(i, j)] = bool(m.call(&"is_walkable", x, z))
	var tris: Array[Dictionary] = Deco.triangles(d)
	_cache = {"ok": true, "bounds": rect, "walk": walk, "map": map,
		"inst": Deco.instances(d), "tris": tris, "bins": Deco.bins(tris, BIN)}
	return _cache


## D-115: ids de AssetModule com a etiqueta ponte (caminho sobre o rio).
func _bridge_ids() -> Dictionary:
	var out: Dictionary = {}
	if not ResourceLoader.exists(RULES_DATA):
		return out
	var r: Resource = load(RULES_DATA)
	if r == null or not ("assets" in r):
		return out
	for a: Resource in r.get("assets"):
		if a != null and (a.get("tags") as PackedStringArray).has(TAG_BRIDGE):
			out[str(a.get("id"))] = true
	return out


func _nature(insts: Array) -> Array[Dictionary]:
	var nm: Dictionary = Deco.nature_models()
	var out: Array[Dictionary] = []
	for i: Dictionary in insts:
		if nm.has(str(i["m"])):
			out.append(i)
	return out


# --- dados ----------------------------------------------------------------------------------------

## D-107: a lista fixa (data/terreno/decoracao/kiting_futurista.json, gerada offline) saiu; os
## dados agora sao as regras semanticas (test_mapa_semantico.gd testa dados, regras e sementes).


func test_quantidade_e_variedade_da_natureza_e_dos_props() -> void:
	var g: Dictionary = await _geo()
	if not bool(g["ok"]):
		return
	var insts: Array = g["inst"]
	var nat: Array[Dictionary] = _nature(insts)
	var nm: Dictionary = Deco.nature_models()
	var props: Dictionary = _prop_ids()
	assert_gte(nat.size(), MIN_NATURE, "D-101: >= %d instancias de natureza (Ultimate Nature) no Kiting" % MIN_NATURE)
	var models: Dictionary = {}
	var kinds: Dictionary = {}
	for i: Dictionary in nat:
		models[i["m"]] = true
		kinds[str((nm[i["m"]] as Dictionary).get("kind", ""))] = true
	assert_gte(models.size(), MIN_NATURE_MODELS, "variedade: >= %d modelos de natureza (usados: %s)" % [MIN_NATURE_MODELS, models.keys()])
	for k: String in REQUIRED_KINDS:
		assert_true(kinds.has(k), "D-101: o Kiting mostra %s (tipos usados: %s)" % [k, kinds.keys()])
	var nprops: int = 0
	for i: Dictionary in insts:
		if props.has(str(i["m"])):
			nprops += 1
	# Complemento da D-119 (2026-12-18): os props procedurais da biblioteca (cristais, postes de runa,
	# ruinas de StonePiece) sairam do mundo aberto; a decoracao e so de modelos baixados. Era ">= 8".
	assert_eq(nprops, 0, "D-119 (complemento): nenhum prop procedural da biblioteca na decoracao do mundo aberto (veio %d)" % nprops)
	var b: Rect2 = g["bounds"]
	var near: int = 0
	for i: Dictionary in insts:
		var o: Vector3 = (i["xf"] as Transform3D).origin
		if b.grow(NEAR_EDGE).has_point(Vector2(o.x, o.z)):
			near += 1
	assert_gte(near, MIN_NEAR, "decoracao que aparece no jogo: >= %d instancias a ate %.0f m do mapa" % [MIN_NEAR, NEAR_EDGE])


func test_variacao_de_escala_e_giro_e_em_pe_no_chao() -> void:
	var g: Dictionary = await _geo()
	if not bool(g["ok"]):
		return
	var nat: Array[Dictionary] = _nature(g["inst"])
	if nat.is_empty():
		fail_test("sem natureza na decoracao")
		return
	var smin: float = INF
	var smax: float = 0.0
	var yaws: Dictionary = {}
	var problems: PackedStringArray = []
	for i: Dictionary in nat:
		var xf: Transform3D = i["xf"]
		var s: float = Deco.scale_of(xf)
		smin = minf(smin, s)
		smax = maxf(smax, s)
		yaws[int(round(Deco.yaw_of(xf) / YAW_ROUND)) % int(360.0 / YAW_ROUND)] = true
		if xf.basis.y.normalized().dot(Vector3.UP) < MIN_UPRIGHT and problems.size() < 5:
			problems.append("%s tombado em %s" % [i["m"], xf.origin])
		var above: float = xf.origin.y - float((g["map"] as RefCounted).call(&"get_ground_height", xf.origin.x, xf.origin.z))
		if (above < MIN_Y or above > MAX_Y) and problems.size() < 5:
			problems.append("%s fora do chao (%.2f m acima do chao) em %s" % [i["m"], above, xf.origin])
	assert_gte(smax / maxf(smin, 0.0001), MIN_SCALE_SPREAD, "variacao de escala (%.2f..%.2f)" % [smin, smax])
	assert_gte(yaws.size(), MIN_YAWS, "variacao de giro: >= %d giros distintos (nao so 0/90/180/270)" % MIN_YAWS)
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_nada_em_ponto_andavel() -> void:
	# D-101: fora da area de jogo ou em ilhas/canteiros nao andaveis; a pegada XZ de cada
	# instancia (caixa da malha transformada) nao cobre nenhum ponto andavel do mapa.
	var g: Dictionary = await _geo()
	if not bool(g["ok"]):
		return
	var map: RefCounted = g["map"]
	var b: Rect2 = g["bounds"]
	var bad: PackedStringArray = []
	var n: int = 0
	var bridges: Dictionary = _bridge_ids()
	for i: Dictionary in g["inst"]:
		var r: Rect2 = Deco.xz_rect(Deco.corners(i))
		if not r.intersects(b) or bridges.has(str(i["m"])):
			continue
		n += 1
		var hit: bool = false
		var x: float = r.position.x + FOOT_STEP * 0.5
		while x < r.end.x and not hit:
			var z: float = r.position.y + FOOT_STEP * 0.5
			while z < r.end.y and not hit:
				if b.has_point(Vector2(x, z)) and bool(map.call(&"is_walkable", x, z)):
					hit = true
					if bad.size() < 6:
						bad.append("%s em %s cobre o ponto andavel (%.2f, %.2f)" % [i["m"], (i["xf"] as Transform3D).origin, x, z])
				z += FOOT_STEP
			x += FOOT_STEP
	assert_eq(bad.size(), 0, "decoracao em cima de chao andavel:\n" + "\n".join(bad))
	gut.p("instancias dentro/encostadas no mapa verificadas: %d" % n)


func test_sem_colisao_propria() -> void:
	# Bloqueio dentro do mapa vem so das celulas do layout (camada 2); a decoracao nao tem corpo.
	var d: Node3D = _deco(await _mode())
	if d == null:
		return
	var bodies: Array[Node] = d.find_children("*", "CollisionObject3D", true, false)
	assert_eq(bodies.size(), 0, "%s nao tem CollisionObject3D (tem %d)" % [NODE, bodies.size()])


func test_decoracao_nao_tapa_a_visao_da_camera() -> void:
	var g: Dictionary = await _geo()
	if not bool(g["ok"]):
		return
	var dir: Vector3 = Basis.from_euler(Vector3(deg_to_rad(CAM_PITCH_DEG), deg_to_rad(CAM_YAW_DEG), 0.0)).z.normalized()
	var b: Rect2 = g["bounds"]
	var walk: Dictionary = g["walk"]
	var total: int = 0
	var blocked: int = 0
	var example: String = ""
	var k: int = 0
	for key: Vector2i in walk:
		if not bool(walk[key]):
			continue
		k += 1
		if k % VIS_EVERY != 0:
			continue
		total += 1
		var from: Vector3 = Vector3(b.position.x + (float(key.x) + 0.5) * GRID, VIS_H, b.position.y + (float(key.y) + 0.5) * GRID)
		from.y += float((g["map"] as RefCounted).call(&"get_ground_height", from.x, from.z))
		if Deco.segment_blocked(g["tris"], g["bins"], BIN, from, from + dir * VIS_RAY):
			blocked += 1
			if example == "":
				example = str(from)
	assert_gt(total, 0)
	assert_lte(float(blocked) / float(maxi(total, 1)), MAX_OCCLUDED,
		"D-101: decoracao esconde %d de %d pontos andaveis da camera (ex.: %s); coisas altas so longe dos lados +X/+Z" % [blocked, total, example])


func test_decoracao_dentro_do_orcamento() -> void:
	var m: Node = await _mode()
	var d: Node3D = _deco(m)
	if d == null:
		return
	# D-129: todos os blocos montados (inativos escondidos): uma MultiMesh por modelo em cada bloco, um no
	# por bloco e a raiz; draws so do que toca o frustum da camera.
	var b: Rect2 = m.call(&"get_map_bounds")
	var cs: float = float(m.call(&"get_chunk_size"))
	var pairs: int = Deco.chunk_model_pairs(d, b, cs)
	var max_nodes: int = pairs + Deco.chunk_count(b, cs) + 1
	var nodes: int = d.find_children("*", "", true, false).size()
	assert_lte(nodes, max_nodes, "%s com %d nos (> %d): uma MultiMesh por modelo por bloco" % [NODE, nodes, max_nodes])
	var mmis: int = d.find_children("*", "MultiMeshInstance3D", true, false).size()
	assert_gt(mmis, 0, "decoracao montada com MultiMeshInstance3D")
	assert_lte(mmis, pairs, "%d MultiMeshInstance3D (> %d pares bloco-modelo)" % [mmis, pairs])
	assert_lte(d.find_children("*", "MeshInstance3D", true, false).size(), MAX_MESH_INSTANCES,
		"instancias repetidas viram MultiMesh, nao MeshInstance3D")
	var draws: int = Deco.draws_in_view(d, m.get_viewport().get_camera_3d())
	assert_lte(draws, MAX_DRAWS, "%d draw calls estimados na tela (sombra conta em dobro) > %d" % [draws, MAX_DRAWS])
	var tris: int = Deco.triangle_count(d)
	assert_lte(tris, MAX_TRIS, "%d triangulos de decoracao > %d" % [tris, MAX_TRIS])
	var lights: Array[Node] = d.find_children("*", "Light3D", true, false)
	assert_lte(lights.size(), MAX_LIGHTS, "%d luzes na decoracao (> %d)" % [lights.size(), MAX_LIGHTS])
	for l: Node in lights:
		assert_false((l as Light3D).shadow_enabled, "luz %s com sombra" % l.name)


func test_montada_uma_vez_e_deterministica() -> void:
	var g: Dictionary = await _geo()
	if not bool(g["ok"]):
		return
	var m: Node = await _mode()
	var d: Node3D = _deco(m)
	if d == null:
		return
	var tris: Array[Dictionary] = Deco.triangles(d)
	assert_eq(tris.size(), (g["tris"] as Array).size(), "mesma decoracao em duas partidas com a mesma semente (D-107)")
	assert_almost_eq(Deco.sum(tris).distance_to(Deco.sum(g["tris"])), 0.0, 1.0, "mesmas posicoes em duas partidas com a mesma semente")
	var before: Dictionary = {}
	for n: Node in d.find_children("*", "", true, false):
		before[n.get_instance_id()] = true
	var bufs: Array = Deco.buffers(d)
	var id: int = d.get_instance_id()
	var p: Node3D = m.call(&"get_player") as Node3D
	p.call(&"command_move", Vector3(6, 0, 4))
	await wait_physics_frames(FRAMES / 2)
	p.call(&"take_hit", 1.0, "teste")  # reinicia a fase (D-023)
	await wait_physics_frames(FRAMES / 2)
	var now: Node = m.get_node_or_null(NODE)
	assert_true(now != null and now.get_instance_id() == id, "%s foi recriado" % NODE)
	var after: Array[Node] = d.find_children("*", "", true, false)
	assert_eq(after.size(), before.size(), "nos da decoracao mudaram durante a partida")
	for n: Node in after:
		assert_true(before.has(n.get_instance_id()), "no novo na decoracao: %s" % n.name)
		assert_false(n.is_processing() or n.is_physics_processing(), "%s processa por frame (decoracao e estatica)" % n.name)
	assert_false(d.is_processing() or d.is_physics_processing(), "%s processa por frame" % NODE)
	assert_eq(Deco.buffers(d), bufs, "buffers de MultiMesh reescritos durante a partida")


func test_decoracao_legivel_perto_da_area_de_jogo() -> void:
	# D-101/D-019: fundo calmo; perto do mapa nada claro/saturado demais, nada vermelho, sem neon forte.
	var g: Dictionary = await _geo()
	if not bool(g["ok"]):
		return
	var area: Rect2 = (g["bounds"] as Rect2).grow(READ_MARGIN)
	var seen: Dictionary = {}
	var problems: PackedStringArray = []
	for t: Dictionary in g["tris"]:
		var c: Vector3 = Deco.center(t)
		if not area.has_point(Vector2(c.x, c.z)):
			continue
		var key: String = str(t["mat"].get_instance_id() if t["mat"] != null else 0)
		if t["mat"] is BaseMaterial3D:
			key += Deco.effective_color(t).to_html(false)
		if seen.has(key):
			continue
		seen[key] = true
		var p: String = Deco.readability_problem(t, "decoracao", MAX_LUMA, MAX_SAT, MIN_RED_GAP, MAX_EMISSION)
		if p != "" and problems.size() < 12:
			problems.append(p)
	assert_gt(seen.size(), 0, "nenhum material de decoracao perto do mapa")
	assert_eq(problems.size(), 0, "\n".join(problems))


# --- D-103: visivel na camera do jogo ------------------------------------------------------------

## Natureza que a camera do jogo mostra com a heroina em `spot`: instancias de natureza com a
## origem dentro dos limites do mapa (dentro dos muros), com o centro da caixa no quadro da
## camera do jogo (_in_game_frame: frustum da Camera3D na resolucao do projeto, com margem) e
## nevoa clara em parte da pegada (min de FogOfWar.get_density <= MAX_VIEW_FOG). Devolve {n, kinds, trees, ok, why}.
func _seen_from(spot: Vector3, seed: int) -> Dictionary:
	var out: Dictionary = {"ok": false, "n": 0, "kinds": {}, "trees": 0, "why": "", "stages": ""}
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "player_pos": [spot.x, spot.y, spot.z],
		"enemies": [[-10, 0, -10]], "enemies_passive": true, "map_seed": seed})
	if m == null:
		out["why"] = "modo nao abriu"
		return out
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await wait_physics_frames(3)
	var deco: Node3D = _deco(m)
	if deco == null or not need_method(m, "get_fog") or not need_method(m, "get_camera_controller"):
		_free_mode(m)
		out["why"] = "sem Decoracao3D / get_fog / get_camera_controller"
		return out
	if not bool(m.call(&"is_walkable", spot.x, spot.z)):
		out["why"] = "ponto do teste %s nao e andavel no layout atual" % spot
	var ctl: Node = m.call(&"get_camera_controller") as Node
	if ctl != null and ctl.has_method(&"snap"):
		ctl.call(&"snap")
	var fog: Node = m.call(&"get_fog") as Node
	if fog == null or not fog.has_method(&"refresh") or not fog.has_method(&"get_density"):
		_free_mode(m)
		out["why"] = "sem FogOfWar (get_density/refresh)"
		return out
	fog.call(&"refresh")
	var cams: Array[Node] = m.find_children("*", "Camera3D", true, false)
	var cam: Camera3D = null
	for c: Node in cams:
		if (c as Camera3D).current:
			cam = c as Camera3D
	if cam == null and not cams.is_empty():
		cam = cams[0] as Camera3D
	if cam == null:
		_free_mode(m)
		out["why"] = "sem Camera3D no modo"
		return out
	# A medida so vale se a propria heroina aparece no quadro da camera.
	var hero: Vector3 = (m.call(&"get_player") as Node3D).global_position + Vector3.UP
	if not _in_game_frame(cam, hero):
		out["why"] = "medida invalida: a heroina em %s nao esta no quadro da camera" % hero
	var b: Rect2 = m.call(&"get_map_bounds")
	var nm: Dictionary = Deco.nature_models()
	var kinds: Dictionary = {}
	var n: int = 0
	var trees: int = 0
	var total: int = 0
	var inside: int = 0
	var framed: int = 0
	var framed_out: int = 0
	var near_d: float = INF
	var near_p: Vector2 = Vector2.ZERO
	for i: Dictionary in Deco.instances(deco):
		if not nm.has(str(i["m"])):
			continue
		total += 1
		var xf: Transform3D = i["xf"]
		var c: Vector3 = xf * (i["aabb"] as AABB).get_center()
		var in_frame: bool = _in_game_frame(cam, c)
		if Vector2(xf.origin.x - spot.x, xf.origin.z - spot.z).length() < near_d:
			near_d = Vector2(xf.origin.x - spot.x, xf.origin.z - spot.z).length()
			near_p = Vector2(xf.origin.x, xf.origin.z)
		if not b.has_point(Vector2(xf.origin.x, xf.origin.z)):
			if in_frame:
				framed_out += 1
			continue
		inside += 1
		if not in_frame:
			continue
		framed += 1
		if _min_fog(fog, Deco.xz_rect(Deco.corners(i))) > MAX_VIEW_FOG:
			continue
		n += 1
		var kind: String = str((nm[i["m"]] as Dictionary).get("kind", ""))
		kinds[kind] = true
		if kind == "arvore":
			trees += 1
	_free_mode(m)
	out["stages"] = "natureza %d, dentro dos muros %d, dentro e no quadro %d, + nevoa clara %d (fora dos muros no quadro: %d); natureza mais perto a %.1f m, em %s" % [
		total, inside, framed, n, framed_out, near_d, near_p]
	out["ok"] = true
	out["n"] = n
	out["kinds"] = kinds
	out["trees"] = trees
	return out


## O ponto `p` (mundo) cai no quadro que a Camera3D desenha na tela do jogo (resolucao do
## projeto, keep_aspect da camera), com margem VIEW_MARGIN, entre near e far.
func _in_game_frame(cam: Camera3D, p: Vector3) -> bool:
	var w: float = float(ProjectSettings.get_setting(VIEW_W_SETTING, 1920))
	var h: float = float(ProjectSettings.get_setting(VIEW_H_SETTING, 1080))
	var aspect: float = w / maxf(h, 1.0)
	var l: Vector3 = cam.global_transform.affine_inverse() * p
	var depth: float = -l.z
	if depth < cam.near or depth > cam.far:
		return false
	var half: float = 0.0
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		half = cam.size * 0.5
	else:
		half = depth * tan(deg_to_rad(cam.fov) * 0.5)
	var hx: float = half
	var hy: float = half
	if cam.keep_aspect == Camera3D.KEEP_HEIGHT:
		hx = half * aspect
	else:
		hy = half / aspect
	return absf(l.x) <= hx * (1.0 - VIEW_MARGIN) and absf(l.y) <= hy * (1.0 - VIEW_MARGIN)


## Menor densidade da nevoa na pegada XZ `r` (grade de FOG_STEP m, bordas incluidas).
func _min_fog(fog: Node, r: Rect2) -> float:
	var best: float = INF
	var nx: int = maxi(1, ceili(r.size.x / FOG_STEP))
	var nz: int = maxi(1, ceili(r.size.y / FOG_STEP))
	for a: int in nx + 1:
		for c: int in nz + 1:
			var x: float = r.position.x + r.size.x * float(a) / float(nx)
			var z: float = r.position.y + r.size.y * float(c) / float(nz)
			best = minf(best, float(fog.call(&"get_density", x, z)))
	return best


func _free_mode(m: Node) -> void:
	if m != null and is_instance_valid(m):
		if m.get_parent() != null:
			m.get_parent().remove_child(m)
		m.free()


func test_natureza_aparece_na_camera_do_jogo() -> void:
	# D-103: "o cenario de natureza precisa aparecer de verdade na camera atual". Antes, quase
	# tudo ficava fora dos muros, sob a penumbra ou escondido atras deles.
	var report: PackedStringArray = []
	var problems: PackedStringArray = []
	var k: int = 0
	for spot_name: String in VIEW_SPOTS:
		var spot: Vector3 = VIEW_SPOTS[spot_name]
		# D-107: uma semente diferente por posicao (a regra vale para qualquer mapa gerado).
		var r: Dictionary = await _seen_from(spot, MAP_SEED + k)
		k += 1
		if str(r["why"]) != "":
			problems.append("%s: %s" % [spot_name, r["why"]])
		if not bool(r["ok"]):
			continue
		var kinds: Dictionary = r["kinds"]
		report.append("%s %s: %d natureza, tipos %s, %d arvores [%s]" % [spot_name, spot, int(r["n"]), kinds.keys(), int(r["trees"]), r["stages"]])
		if int(r["n"]) < MIN_VIEW_NATURE:
			problems.append("%s: so %d instancias de natureza no quadro com nevoa <= %.1f (>= %d)" % [spot_name, int(r["n"]), MAX_VIEW_FOG, MIN_VIEW_NATURE])
		if kinds.size() < MIN_VIEW_KINDS:
			problems.append("%s: so %d tipos de natureza visiveis %s (>= %d)" % [spot_name, kinds.size(), kinds.keys(), MIN_VIEW_KINDS])
		if int(r["trees"]) < MIN_VIEW_TREES:
			problems.append("%s: nenhuma arvore visivel (>= %d, arvores baixas valem)" % [spot_name, MIN_VIEW_TREES])
	gut.p("D-103 natureza visivel na camera:
" + "
".join(report))
	assert_eq(problems.size(), 0, "D-103: natureza visivel na camera do jogo:
" + "
".join(problems))
