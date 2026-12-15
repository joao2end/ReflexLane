extends "res://tests/_support/contract_test.gd"
## D-115 (Kiting em mundo aberto), parte 2: o jogo no mundo.
## - A partida monta o mundo da semente (sem layout fixo) por blocos: so os blocos perto da camera
##   ficam ativos (na arvore), com instancias em lote, dentro dos orcamentos de antes (D-002), sem
##   custo por frame e sem engasgo ao cruzar blocos.
## - Inimigos surgem em volta da heroina, fora da visao (nevoa), em ponto andavel e alcancavel, e vem
##   ate ela (fases e Survivor), tambem longe da origem. Submodos funcionam no mundo.
## - Coletaveis espalhados perto dela, reaparecem em volta dela e voltam para perto se ficarem longe.
## - Camera LoL sem caixa de arena (so presa na borda do mundo); nevoa no mundo inteiro; rio nao tapa
##   a visao; separacao sem a caixa de 30 x 30 m.
## Contrato: tests/CONTRATO_mundo_aberto.md.

const Deco = preload("res://tests/_support/decoracao.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const MODE_SCRIPT: String = "res://src/modes/kiting/kiting_mode.gd"
const RULES_DATA: String = "res://data/terreno/semantico/kiting.tres"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const GENERATOR: String = "res://src/core/semantic_map_generator.gd"
const WORLD_PARAMS_DATA: String = "res://data/kiting_mundo.tres"
const PICKUPS_DATA: String = "res://data/coletaveis_kiting.tres"
const MAP_SEED: int = 1001
const ARENA_NODE: String = "Arena3D"
const DECO_NODE: String = "Decoracao3D"
const GROUND_NODE: String = "Chao3D"
const MODE_API: PackedStringArray = ["get_map_bounds", "is_walkable", "get_ground_height", "get_player",
	"get_enemies", "get_fog", "get_terrain_map", "get_chunk_size", "get_active_chunks", "get_map_seed",
	"get_terrain_field", "get_run"]
const SUBMODES: PackedStringArray = ["misto", "range", "melee", "survivor"]

## Paradas longe da origem (direcoes; o ponto andavel mais perto a FAR_DIST m).
const FAR_DIST: float = 80.0
const FAR_DIRS: Array[Vector2] = [Vector2(1, 0.3), Vector2(-0.4, 1), Vector2(-1, -0.6)]
const SETTLE_S: float = 2.5
const SEARCH_R: int = 30
const CHUNK_SLACK: float = 2.0
## Orcamentos de antes (D-002; test_mapa_kiting / test_decoracao_kiting / test_mapa_semantico).
const ARENA_MAX_MESH: int = 10
const ARENA_MAX_DRAWS: int = 48
const ARENA_MAX_TRIS: int = 120000
const DECO_MAX_DRAWS: int = 48
const DECO_MAX_TRIS: int = 150000
const GROUND_MAX_DRAWS: int = 2
const GROUND_MAX_TRIS: int = 60000
const STILL_FRAMES: int = 60
const MAX_FRAME_MS: float = 33.0
const CROSS_DIST: float = 40.0
## Inimigos.
const RING_SLACK: float = 0.5
const REACH_SLACK: float = 1.5
const PATH_EXTRA: float = 2.0
const APPROACH_EXTRA_S: float = 3.0
const ATTACK_SLACK: float = 0.3
const MELEE_RANGE: float = 1.6
const SPAWN_PHASE: int = 3
const SURVIVOR_SPAWNS: int = 3
## Coletaveis.
const PICK_SLACK: float = 0.5
const PICK_CLEARANCE: float = 0.5
const MIN_QUADRANTS: int = 3
const RESPAWN_MOVE: float = 50.0
const RECALL_MOVE: float = 100.0
## Camera e nevoa.
const CAM_TOL: float = 1.5
const CAM_FAR: float = 70.0
const CAM_BORDER_GAP: float = 40.0
const FOG_FAR: float = 80.0
const FOG_CLEAR_MAX: float = 0.15
const FOG_FULL_MIN: float = 0.9
const FOG_RAMP: float = 4.0
const FOG_MAX_TEX: int = 128
const FOG_MAX_TEXEL: float = 1.0
const FOG_COVER_TOL: float = 0.5
const FOG_RAYS: int = 16
const FOG_RAY_LEN: float = 40.0
const FOG_AWAY: float = 100.0

static var _worlds: Dictionary = {}


# === helpers =====================================================================================

func _mode(cfg: Dictionary = {}, with_enemy: bool = true) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies_passive": true, "map_seed": MAP_SEED}
	if with_enemy:
		full["enemies"] = [[-12, 0, 12]]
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


func _world(seed: int) -> Dictionary:
	if _worlds.has(seed):
		return _worlds[seed]
	var gen: GDScript = need_script(GENERATOR)
	if gen == null or not need_method(gen, "generate_world"):
		return {}
	var w: Variant = gen.call(&"generate_world", load(RULES_DATA), load(LIBRARY), seed)
	if not (w is Dictionary) or not (w as Dictionary).has("map"):
		fail_test("contrato: generate_world devolve {map, field, items, blockers, ...}")
		return {}
	_worlds[seed] = w
	return w


func _rules() -> Resource:
	return load(RULES_DATA) if ResourceLoader.exists(RULES_DATA) else null


func _rule(name: String, fallback: float) -> float:
	var r: Resource = _rules()
	if r == null or not (name in r):
		fail_test("contrato D-115: %s sem %s" % [RULES_DATA, name])
		return fallback
	return float(r.get(name))


func _world_params() -> Resource:
	if not ResourceLoader.exists(WORLD_PARAMS_DATA):
		fail_test("contrato D-115: falta %s" % WORLD_PARAMS_DATA)
		return null
	return load(WORLD_PARAMS_DATA)


func _player(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _map(m: Node) -> Object:
	return m.call(&"get_terrain_map") as Object


func _walk(m: Node, x: float, z: float) -> bool:
	return bool(m.call(&"is_walkable", x, z))


## Ponto andavel mais perto de `q` (espiral de 1 m), ou null.
func _walkable_near(m: Node, q: Vector2) -> Variant:
	for r: int in SEARCH_R:
		for i: int in range(-r, r + 1):
			for j: int in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var x: float = q.x + float(i)
				var z: float = q.y + float(j)
				if _walk(m, x, z) and _walk(m, x + 0.6, z) and _walk(m, x - 0.6, z) and _walk(m, x, z + 0.6) and _walk(m, x, z - 0.6):
					return Vector3(x, 0.0, z)
	return null


func _far_spot(m: Node, dir: Vector2, dist: float) -> Variant:
	return _walkable_near(m, dir.normalized() * dist)


func _put(m: Node, p: Vector3) -> void:
	var pl: Node3D = _player(m)
	pl.call(&"reset_to", p)
	pl.global_position = Vector3(p.x, float(m.call(&"get_ground_height", p.x, p.z)), p.z)


func _camera(m: Node) -> Camera3D:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
	return cam


func _focus(cam: Camera3D) -> Vector2:
	var fwd: Vector3 = -cam.global_transform.basis.z
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(cam.global_position, fwd)
	return Vector2((hit as Vector3).x, (hit as Vector3).z) if hit != null else Vector2(INF, INF)


func _chunk_rect(m: Node, c: Vector2i) -> Rect2:
	var b: Rect2 = m.call(&"get_map_bounds")
	var cs: float = float(m.call(&"get_chunk_size"))
	return Rect2(b.position + Vector2(c) * cs, Vector2(cs, cs))


static func _rect_dist(r: Rect2, p: Vector2) -> float:
	var dx: float = maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz: float = maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dz).length()


func _active(m: Node) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for v: Variant in m.call(&"get_active_chunks"):
		out.append(v as Vector2i)
	return out


func _in_active(m: Node, act: Array[Vector2i], p: Vector2, grow: float) -> bool:
	for c: Vector2i in act:
		if _chunk_rect(m, c).grow(grow).has_point(p):
			return true
	return false


func _layer(m: Node, name: String) -> Node3D:
	var n: Node3D = m.get_node_or_null(name) as Node3D
	if n == null:
		fail_test("contrato: o modo tem o filho %s" % name)
	return n


## Paradas: inicio + 3 pontos longe.
func _stops(m: Node) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3.ZERO]
	for d: Vector2 in FAR_DIRS:
		var p: Variant = _far_spot(m, d, FAR_DIST)
		if p != null:
			out.append(p)
	return out


func _ground(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Comprimento do caminho do TerrainMap de a ate b (INF se nao chega a REACH_SLACK de b).
func _path_len(map: Object, a: Vector3, b: Vector3) -> float:
	var out: PackedVector3Array = PackedVector3Array()
	var goal: Variant = map.call(&"find_path", a, b, out)
	if not (goal is Vector3) or _ground(goal, b) > REACH_SLACK:
		return INF
	var pts: Array[Vector3] = [a]
	for p: Vector3 in out:
		pts.append(p)
	pts.append(goal)
	var length: float = 0.0
	for i: int in pts.size() - 1:
		length += _ground(pts[i], pts[i + 1])
	return length


## Menor arco (graus) que contem as direcoes de `pts` vistas de `c`.
static func _min_arc(c: Vector3, pts: Array[Vector3]) -> float:
	var angs: Array[float] = []
	for p: Vector3 in pts:
		angs.append(fposmod(rad_to_deg(atan2(p.z - c.z, p.x - c.x)), 360.0))
	angs.sort()
	var gap: float = 0.0
	for i: int in angs.size():
		var nxt: float = angs[(i + 1) % angs.size()] + (360.0 if i == angs.size() - 1 else 0.0)
		gap = maxf(gap, nxt - angs[i])
	return 360.0 - gap


## Problemas de um surgimento em `p` com a heroina em `hero` (lista vazia = ok).
func _spawn_problems(m: Node, p: Vector3, hero: Vector3) -> PackedStringArray:
	var out: PackedStringArray = []
	var wp: Resource = _world_params()
	var fog: Object = m.call(&"get_fog") as Object
	if wp == null or fog == null:
		out.append("sem dados/nevoa")
		return out
	var ring: Vector2 = wp.get("spawn_ring")
	var factor: float = float(wp.get("spawn_path_factor"))
	var vision: float = float(fog.get("vision_radius"))
	var d: float = _ground(p, hero)
	if d < vision + ring.x - RING_SLACK or d > vision + ring.y + RING_SLACK:
		out.append("%s a %.1f m dela, fora do anel [%.1f; %.1f]" % [p, d, vision + ring.x, vision + ring.y])
	if not _walk(m, p.x, p.z):
		out.append("%s nao andavel" % p)
	if bool(fog.call(&"is_point_visible", p.x, p.z)):
		out.append("%s nasceu dentro da visao" % p)
	var length: float = _path_len(_map(m), p, hero)
	if length > factor * d + PATH_EXTRA:
		out.append("%s: caminho ate ela %.1f m (reta %.1f, fator %.1f)" % [p, length, d, factor])
	return out


# === semente, camadas e blocos ===================================================================

func test_semente_gera_o_mundo_da_partida_sem_layout() -> void:
	var m: Node = await _mode()
	var w: Dictionary = _world(MAP_SEED)
	if m == null or w.is_empty():
		return
	var map: Object = _map(m)
	var ref: Object = w["map"]
	assert_eq(m.call(&"get_map_bounds"), ref.get("bounds"), "get_map_bounds() = limites do mundo")
	var f: Object = m.call(&"get_terrain_field") as Object
	var b: Rect2 = ref.get("bounds")
	var diff: int = 0
	var tdiff: int = 0
	for i: int in 20:
		for j: int in 20:
			var x: float = b.position.x + b.size.x * (float(i) + 0.37) / 20.0
			var z: float = b.position.y + b.size.y * (float(j) + 0.61) / 20.0
			if bool(map.call(&"is_walkable", x, z)) != bool(ref.call(&"is_walkable", x, z)):
				diff += 1
			if str(f.call(&"type_at", x, z)) != str((w["field"] as Object).call(&"type_at", x, z)):
				tdiff += 1
	assert_eq(diff, 0, "get_terrain_map() = mapa do generate_world(map_seed)")
	assert_eq(tdiff, 0, "get_terrain_field() = campo do generate_world(map_seed)")
	var src: String = FileAccess.get_file_as_string(MODE_SCRIPT)
	for bad: String in ["kiting_futurista", "LAYOUT_PATH", "load_layout"]:
		assert_false(src.contains(bad), "D-115: kiting_mode.gd nao usa mais o layout fixo (%s)" % bad)
	assert_true(src.contains("generate_world"), "kiting_mode.gd monta o mundo com generate_world")


func test_blocos_ativos_por_distancia_da_camera() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var r: float = _rule("chunk_active_radius", 64.0)
	var cs_data: float = _rule("chunk_size", 32.0)
	assert_almost_eq(float(m.call(&"get_chunk_size")), cs_data, 0.001, "get_chunk_size() = chunk_size dos dados")
	var cam: Camera3D = _camera(m)
	if cam == null:
		return
	var b: Rect2 = m.call(&"get_map_bounds")
	var cs: float = float(m.call(&"get_chunk_size"))
	var nx: int = int(round(b.size.x / cs))
	var nz: int = int(round(b.size.y / cs))
	for stop: Vector3 in _stops(m):
		_put(m, stop)
		await wait_seconds(SETTLE_S)
		var f: Vector2 = _focus(cam)
		var act: Array[Vector2i] = _active(m)
		var missing: Array = []
		var extra: Array = []
		for i: int in nx:
			for j: int in nz:
				var c: Vector2i = Vector2i(i, j)
				var d: float = _rect_dist(_chunk_rect(m, c), f)
				if d <= r and not act.has(c):
					missing.append(c)
				if act.has(c) and d > r + cs:
					extra.append(c)
		assert_eq(missing.size(), 0, "foco %s: blocos a <= %.0f m inativos: %s" % [f, r, missing.slice(0, 6)])
		assert_eq(extra.size(), 0, "foco %s: blocos ativos longe demais: %s" % [f, extra.slice(0, 6)])


func test_so_a_geometria_dos_blocos_ativos() -> void:
	var m: Node = await _mode()
	var w: Dictionary = _world(MAP_SEED)
	if m == null or w.is_empty():
		return
	var stops: Array[Vector3] = _stops(m)
	for stop: Vector3 in [stops[0], stops[stops.size() - 1]]:
		_put(m, stop)
		await wait_seconds(SETTLE_S)
		var act: Array[Vector2i] = _active(m)
		for pair: Array in [[ARENA_NODE, "blockers"], [DECO_NODE, "items"]]:
			var root: Node3D = _layer(m, pair[0])
			if root == null:
				return
			var outside: int = 0
			var got: Dictionary = {}
			for inst: Dictionary in Deco.instances(root):
				var o: Vector3 = (inst["xf"] as Transform3D).origin
				if not _in_active(m, act, Vector2(o.x, o.z), CHUNK_SLACK):
					outside += 1
				got[inst["m"]] = int(got.get(inst["m"], 0)) + 1
			assert_eq(outside, 0, "parada %s: %d instancias de %s fora dos blocos ativos" % [stop, outside, pair[0]])
			var want: Dictionary = {}
			for v: Variant in w[pair[1]]:
				var it: Dictionary = v as Dictionary
				if _in_active(m, act, Vector2(float(it["x"]), float(it["z"])), 0.0):
					want[str(it["m"])] = int(want.get(str(it["m"]), 0)) + 1
			assert_gt(want.size(), 0, "parada %s: %s dos blocos ativos nao vazio" % [stop, pair[1]])
			for k: Variant in want:
				assert_eq(int(got.get(k, 0)), int(want[k]), "parada %s: %s tem %d '%s' (generate_world nos blocos ativos: %d)" % [stop, pair[0], int(got.get(k, 0)), k, int(want[k])])


func test_orcamento_ao_atravessar_o_mundo() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	for stop: Vector3 in _stops(m):
		_put(m, stop)
		await wait_seconds(SETTLE_S)
		var a: Node3D = _layer(m, ARENA_NODE)
		var d: Node3D = _layer(m, DECO_NODE)
		var g: Node3D = _layer(m, GROUND_NODE)
		if a == null or d == null or g == null:
			return
		var where: String = "parada %s" % stop
		# D-129: todos os blocos montados (inativos escondidos). Nos: no maximo uma MultiMesh por modelo em
		# cada bloco + um no por bloco + a raiz; draws: so o que toca o frustum da camera (o que a placa desenha).
		var cam: Camera3D = _camera(m)
		var b: Rect2 = m.call(&"get_map_bounds")
		var cs: float = float(m.call(&"get_chunk_size"))
		var a_pairs: int = Deco.chunk_model_pairs(a, b, cs)
		var d_pairs: int = Deco.chunk_model_pairs(d, b, cs)
		var chunks: int = Deco.chunk_count(b, cs)
		assert_lte(a.find_children("*", "", true, false).size(), a_pairs + chunks + 1, "%s: Arena3D <= %d nos (uma MultiMesh por modelo por bloco)" % [where, a_pairs + chunks + 1])
		assert_lt(a.find_children("*", "MeshInstance3D", true, false).size(), ARENA_MAX_MESH, "%s: Arena3D em MultiMesh" % where)
		assert_lte(Deco.draws_in_view(a, cam), ARENA_MAX_DRAWS, "%s: Arena3D <= %d draws na tela" % [where, ARENA_MAX_DRAWS])
		assert_lte(Deco.triangle_count(a), ARENA_MAX_TRIS, "%s: Arena3D <= %d triangulos" % [where, ARENA_MAX_TRIS])
		assert_lte(d.find_children("*", "", true, false).size(), d_pairs + chunks + 1, "%s: Decoracao3D <= %d nos (uma MultiMesh por modelo por bloco)" % [where, d_pairs + chunks + 1])
		assert_lte(d.find_children("*", "MultiMeshInstance3D", true, false).size(), d_pairs, "%s: Decoracao3D <= %d MultiMesh (pares bloco-modelo)" % [where, d_pairs])
		assert_lte(Deco.draws_in_view(d, cam), DECO_MAX_DRAWS, "%s: Decoracao3D <= %d draws na tela" % [where, DECO_MAX_DRAWS])
		assert_lte(Deco.triangle_count(d), DECO_MAX_TRIS, "%s: Decoracao3D <= %d triangulos" % [where, DECO_MAX_TRIS])
		assert_lte(Deco.draws(g), GROUND_MAX_DRAWS, "%s: Chao3D <= %d draws" % [where, GROUND_MAX_DRAWS])
		assert_lte(Deco.triangle_count(g), GROUND_MAX_TRIS, "%s: Chao3D <= %d triangulos" % [where, GROUND_MAX_TRIS])


func test_sem_custo_por_frame_nos_mesmos_blocos() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	await wait_seconds(1.0)
	var layers: Array[Node3D] = []
	for n: String in [ARENA_NODE, DECO_NODE, GROUND_NODE]:
		var l: Node3D = _layer(m, n)
		if l == null:
			return
		layers.append(l)
	var ids: Dictionary = {}
	var bufs: Array = []
	for l: Node3D in layers:
		for n: Node in l.find_children("*", "", true, false):
			ids[n.get_instance_id()] = true
			assert_false(n.is_processing() or n.is_physics_processing(), "%s processa por frame (cenario estatico)" % n.name)
		assert_false(l.is_processing() or l.is_physics_processing(), "%s processa por frame" % l.name)
		bufs.append(Deco.buffers(l))
	## O primeiro await de uma corrotina cria 1 objeto do motor (medido: quadro 0 de um teste vazio,
	## igual com o modo na arvore; nenhum depois). Base apos esse quadro, mesmo await no laco (D-110).
	await get_tree().physics_frame
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in STILL_FRAMES:
		await get_tree().physics_frame
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_eq(after, before, "parada: %d objetos criados em %d frames" % [after - before, STILL_FRAMES])
	var act0: Array[Vector2i] = _active(m)
	_player(m).call(&"command_move", Vector3(4.0, 0.0, 3.0))
	await wait_seconds(3.0)
	if _active(m) != act0:
		return  # cruzou um bloco: a regra so vale dentro dos mesmos blocos
	var now: int = 0
	for i: int in layers.size():
		for n: Node in layers[i].find_children("*", "", true, false):
			now += 1
			assert_true(ids.has(n.get_instance_id()), "no novo em %s sem mudar de bloco: %s" % [layers[i].name, n.name])
		assert_eq(Deco.buffers(layers[i]), bufs[i], "buffers de %s reescritos sem mudar de bloco" % layers[i].name)
	assert_eq(now, ids.size(), "nos das camadas mudaram sem mudar de bloco")


func test_cruzar_blocos_sem_engasgo() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var target: Variant = _far_spot(m, Vector2(1, 0.2), CROSS_DIST)
	if target == null:
		fail_test("sem ponto andavel a %.0f m" % CROSS_DIST)
		return
	var p: Node3D = _player(m)
	p.call(&"grant_invulnerability", 999.0)
	var act0: Array[Vector2i] = _active(m)
	p.call(&"command_move", target)
	var speed: float = maxf(float(p.get("move_speed")), 1.0)
	var frames: int = int((CROSS_DIST * 2.0 / speed + 3.0) * 60.0)
	var worst: float = 0.0
	var t_prev: int = Time.get_ticks_usec()
	for i: int in frames:
		await get_tree().physics_frame
		var t: int = Time.get_ticks_usec()
		worst = maxf(worst, float(t - t_prev) / 1000.0)
		t_prev = t
		if _ground(p.global_position, target) < 0.5:
			break
	assert_ne(_active(m), act0, "andar %.0f m muda os blocos ativos" % CROSS_DIST)
	assert_lte(worst, MAX_FRAME_MS, "frame de fisica mais lento ao cruzar blocos: %.1f ms (> %.0f, perf-budget)" % [worst, MAX_FRAME_MS])


# === inimigos ====================================================================================

func test_fases_nascem_em_anel_fora_da_visao_alcancaveis() -> void:
	var wp: Resource = _world_params()
	if wp == null:
		return
	var spread: float = float(wp.get("spawn_min_spread_deg"))
	var m0: Node = await _mode({"phase": SPAWN_PHASE}, false)
	if m0 == null:
		return
	var far: Variant = _far_spot(m0, Vector2(0.7, 0.7), 60.0)
	var starts: Array = [Vector3.ZERO]
	if far != null:
		starts.append(far)
	else:
		fail_test("sem ponto andavel a ~60 m para comecar longe")
	for start: Variant in starts:
		var st: Vector3 = start
		var m: Node = await _mode({"phase": SPAWN_PHASE, "player_pos": [st.x, 0.0, st.z]}, false)
		if m == null:
			return
		var hero: Vector3 = _player(m).global_position
		var pts: Array[Vector3] = []
		var problems: PackedStringArray = []
		for e: Node in m.call(&"get_enemies"):
			var p: Vector3 = (e as Node3D).global_position
			pts.append(p)
			problems.append_array(_spawn_problems(m, p, hero))
		assert_gte(pts.size(), 2, "fase %d tem 2+ inimigos" % SPAWN_PHASE)
		assert_eq(problems.size(), 0, "inicio %s: %s" % [st, "; ".join(problems)])
		if pts.size() >= 2:
			assert_gte(_min_arc(hero, pts), spread, "inicio %s: inimigos de lados diferentes (arco %.0f graus)" % [st, _min_arc(hero, pts)])


func test_inimigo_vem_ate_a_heroina_no_mundo() -> void:
	var m: Node = await _mode({"phase": 1, "enemies_passive": false}, false)
	if m == null:
		return
	var p: Node3D = _player(m)
	p.call(&"grant_invulnerability", 999.0)
	var es: Array = m.call(&"get_enemies")
	if es.is_empty():
		fail_test("fase 1 sem inimigo")
		return
	var e: Node3D = es[0]
	var length: float = _path_len(_map(m), e.global_position, p.global_position)
	assert_true(length < INF, "o inimigo tem caminho ate ela")
	if length == INF:
		return
	var speed: float = maxf(float(e.get("move_speed")), 0.5)
	var limit: float = length / speed + APPROACH_EXTRA_S
	var ok: bool = false
	for i: int in int(limit * 60.0):
		await get_tree().physics_frame
		if not is_instance_valid(e):
			break
		if _ground(e.global_position, p.global_position) <= MELEE_RANGE + ATTACK_SLACK:
			ok = true
			break
	assert_true(ok, "o inimigo chega nela em %.1f s (caminho %.1f m)" % [limit, length])


func test_survivor_surge_em_anel_fora_da_visao_alcancavel() -> void:
	var m: Node = await _mode({"submode": "survivor"}, false)
	if m == null:
		return
	_player(m).call(&"grant_invulnerability", 1.0e6)
	var seen: Dictionary = {}
	var problems: PackedStringArray = []
	var frames: int = 0
	while seen.size() < SURVIVOR_SPAWNS and frames < 60 * 30:
		await get_tree().physics_frame
		frames += 1
		var hero: Vector3 = _player(m).global_position
		for e: Node in m.call(&"get_enemies"):
			var id: int = e.get_instance_id()
			if seen.has(id):
				continue
			seen[id] = true
			problems.append_array(_spawn_problems(m, (e as Node3D).global_position, hero))
	assert_gte(seen.size(), SURVIVOR_SPAWNS, "Survivor: %d surgimentos em 30 s" % SURVIVOR_SPAWNS)
	assert_eq(problems.size(), 0, "Survivor: %s" % "; ".join(problems))


func test_submodos_funcionam_no_mundo_aberto() -> void:
	var w: Dictionary = _world(MAP_SEED)
	if w.is_empty():
		return
	for sub: String in SUBMODES:
		var m: Node = await _mode({"submode": sub, "phase": 2}, false)
		if m == null:
			return
		assert_eq(m.call(&"get_map_bounds"), (w["map"] as Object).get("bounds"), "%s: no mundo aberto" % sub)
		_player(m).call(&"grant_invulnerability", 999.0)
		await wait_seconds(4.0)
		var es: Array = m.call(&"get_enemies")
		assert_gt(es.size(), 0, "%s: tem inimigos em 4 s" % sub)
		for e: Node in es:
			var q: Vector3 = (e as Node3D).global_position
			assert_true(_walk(m, q.x, q.z), "%s: inimigo em ponto andavel %s" % [sub, q])
		if sub != "survivor":
			var run: Object = m.call(&"get_run") as Object
			var want: Array = KitingRun.enemy_types_for_phase(int(run.get("phase")), sub)
			assert_eq(es.size() <= want.size(), true, "%s: no maximo os inimigos da fase" % sub)


func test_separacao_so_em_ponto_andavel() -> void:
	var probe: Node = await _mode()
	if probe == null:
		return
	# Ponto andavel encostado (<= 1 m) num ponto nao andavel, perto do inicio.
	var spot: Variant = null
	for r: float in [24.0, 28.0, 32.0, 36.0]:
		for k: int in 72:
			var a: float = TAU * float(k) / 72.0
			var x: float = cos(a) * r
			var z: float = sin(a) * r
			if _walk(probe, x, z) and not _walk(probe, x + cos(a), z + sin(a)):
				spot = Vector3(x, 0.0, z)
				break
		if spot != null:
			break
	if spot == null:
		fail_test("sem borda de obstaculo perto do inicio")
		return
	var s: Vector3 = spot
	var c: Array = [s.x, 0.0, s.z]
	var m: Node = await _mode({"phase": 4, "enemies": [c, c, c, c]})
	if m == null:
		return
	_player(m).call(&"grant_invulnerability", 999.0)
	var bad: String = ""
	for i: int in 60:
		await get_tree().physics_frame
		for e: Node in m.call(&"get_enemies"):
			var q: Vector3 = (e as Node3D).global_position
			if not _walk(m, q.x, q.z) and bad == "":
				bad = str(q)
	assert_eq(bad, "", "a separacao empurrou inimigo para ponto nao andavel (%s), sem caixa de arena" % bad)


# === coletaveis ==================================================================================

func _pickup_data() -> Resource:
	if not ResourceLoader.exists(PICKUPS_DATA):
		fail_test("falta %s" % PICKUPS_DATA)
		return null
	var d: Resource = load(PICKUPS_DATA)
	for k: String in ["scatter_distance", "scatter_spacing", "recall_distance"]:
		if not (k in d):
			fail_test("contrato D-115: %s sem %s" % [PICKUPS_DATA, k])
			return null
	return d


## Problemas da distribuicao dos itens disponiveis em volta de `hero`.
func _scatter_problems(m: Node, pk: Object, d: Resource, hero: Vector3, only: int = -1) -> PackedStringArray:
	var out: PackedStringArray = []
	var sd: Vector2 = d.get("scatter_distance")
	var spacing: float = float(d.get("scatter_spacing"))
	var pts: Array[Vector3] = []
	for i: int in int(pk.call(&"get_count")):
		if not bool(pk.call(&"is_available", i)):
			continue
		var q: Vector3 = pk.call(&"get_point", i)
		pts.append(q)
		if only >= 0 and i != only:
			continue
		var dist: float = _ground(q, hero)
		if dist < sd.x - PICK_SLACK or dist > sd.y + PICK_SLACK:
			out.append("item %d a %.1f m dela (faixa %s)" % [i, dist, sd])
		if not _walk(m, q.x, q.z):
			out.append("item %d em ponto nao andavel %s" % [i, q])
		for k: int in 8:
			var a: float = TAU * float(k) / 8.0
			if not _walk(m, q.x + cos(a) * PICK_CLEARANCE, q.z + sin(a) * PICK_CLEARANCE):
				out.append("item %d encostado em obstaculo %s" % [i, q])
				break
		if absf(q.y - float(m.call(&"get_ground_height", q.x, q.z))) > 0.05:
			out.append("item %d fora do chao %s" % [i, q])
	for a: int in pts.size():
		for b: int in range(a + 1, pts.size()):
			if (only < 0) and _ground(pts[a], pts[b]) < spacing - 0.01:
				out.append("itens %s e %s a menos de %.1f m" % [pts[a], pts[b], spacing])
	return out


func test_coletaveis_espalhados_perto_dela() -> void:
	var d: Resource = _pickup_data()
	var m: Node = await _mode()
	if d == null or m == null or not need_method(m, "get_pickups"):
		return
	var pk: Object = m.call(&"get_pickups") as Object
	if pk == null:
		fail_test("sem coletaveis")
		return
	var hero: Vector3 = _player(m).global_position
	var problems: PackedStringArray = _scatter_problems(m, pk, d, hero)
	assert_eq(problems.size(), 0, "D-115: itens espalhados perto dela:\n%s" % "\n".join(problems))
	var quads: Dictionary = {}
	for i: int in int(pk.call(&"get_count")):
		var q: Vector3 = pk.call(&"get_point", i)
		quads[Vector2i(int(signf(q.x - hero.x)), int(signf(q.z - hero.z)))] = true
	if int(pk.call(&"get_count")) >= 4:
		assert_gte(quads.size(), MIN_QUADRANTS, "itens em >= %d quadrantes em volta dela" % MIN_QUADRANTS)


func test_coletavel_reaparece_em_volta_da_posicao_atual() -> void:
	var d: Resource = _pickup_data()
	var m: Node = await _mode({"pickup_respawn_seconds": 1.0})
	if d == null or m == null:
		return
	var pk: Object = m.call(&"get_pickups") as Object
	var p: Node3D = _player(m)
	p.call(&"grant_invulnerability", 999.0)
	var q0: Vector3 = pk.call(&"get_point", 0)
	_put(m, q0)
	await wait_physics_frames(3)
	assert_false(bool(pk.call(&"is_available", 0)), "coletou o item 0")
	var far: Variant = _far_spot(m, Vector2(-1, 0.5), RESPAWN_MOVE + 10.0)
	if far == null:
		fail_test("sem ponto andavel longe")
		return
	_put(m, far)
	await wait_seconds(1.6)
	assert_true(bool(pk.call(&"is_available", 0)), "o item 0 reapareceu")
	var problems: PackedStringArray = _scatter_problems(m, pk, d, _player(m).global_position, 0)
	assert_eq(problems.size(), 0, "D-115: reaparece em volta da posicao atual dela:\n%s" % "\n".join(problems))


func test_coletavel_longe_volta_para_perto_dela() -> void:
	var d: Resource = _pickup_data()
	var m: Node = await _mode()
	if d == null or m == null:
		return
	var pk: Object = m.call(&"get_pickups") as Object
	_player(m).call(&"grant_invulnerability", 999.0)
	var far: Variant = _far_spot(m, Vector2(0.3, -1), RECALL_MOVE)
	if far == null:
		fail_test("sem ponto andavel longe")
		return
	_put(m, far)
	await wait_seconds(1.2)
	var problems: PackedStringArray = _scatter_problems(m, pk, d, _player(m).global_position)
	assert_eq(problems.size(), 0, "D-115: itens longe (> recall_distance) voltam para perto dela:\n%s" % "\n".join(problems))


# === camera e nevoa ==============================================================================

func test_camera_segue_longe_da_origem_sem_caixa_de_arena() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var cam: Camera3D = _camera(m)
	if cam == null:
		return
	var b: Rect2 = m.call(&"get_map_bounds")
	var n: int = 0
	for dir: Vector2 in [Vector2(1, 0.2), Vector2(-0.3, -1)]:
		var q: Variant = _far_spot(m, dir, CAM_FAR + 5.0)
		if q == null:
			continue
		var qq: Vector3 = q
		if Vector2(qq.x, qq.z).length() < CAM_FAR or not b.grow(-CAM_BORDER_GAP).has_point(Vector2(qq.x, qq.z)):
			continue
		n += 1
		_put(m, qq)
		await wait_seconds(SETTLE_S)
		var f: Vector2 = _focus(cam)
		assert_lt(f.distance_to(Vector2(qq.x, qq.z)), CAM_TOL, "D-115: camera segue a heroina em %s (foco %s), sem caixa de arena" % [qq, f])
	assert_gt(n, 0, "achou pontos longe da origem")


func test_camera_presa_so_na_borda_do_mundo() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var cam: Camera3D = _camera(m)
	if cam == null:
		return
	var b: Rect2 = m.call(&"get_map_bounds")
	var map: Object = _map(m)
	for corner: Vector2 in [b.position, b.end, Vector2(b.position.x, b.end.y), Vector2(b.end.x, b.position.y)]:
		# Ponto andavel mais perto do canto, andando para o centro.
		var q: Variant = null
		var t: float = 0.0
		while t <= 1.0 and q == null:
			var p: Vector2 = corner.lerp(Vector2.ZERO, t)
			if bool(map.call(&"is_walkable", p.x, p.y)):
				q = Vector3(p.x, 0.0, p.y)
			t += 0.01
		if q == null:
			fail_test("sem ponto andavel do canto %s ao centro" % corner)
			continue
		_put(m, q)
		await wait_seconds(SETTLE_S)
		var f: Vector2 = _focus(cam)
		assert_true(b.has_point(f), "heroina perto do canto %s (%s): foco %s dentro do mundo %s" % [corner, q, f, b])


func test_nevoa_cobre_o_mundo_inteiro() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var fog: Object = m.call(&"get_fog") as Object
	if fog == null or not need_method(fog, "get_fog_window"):
		return
	var look: Resource = load("res://data/nevoa.tres")
	var edge: float = float(look.get("edge_width")) if look != null and "edge_width" in look else 7.0
	var q: Variant = _far_spot(m, Vector2(-1, -0.2), FOG_FAR)
	if q == null:
		fail_test("sem ponto andavel longe")
		return
	var hero: Vector3 = q
	_put(m, hero)
	fog.call(&"refresh")
	await wait_physics_frames(6)
	fog.call(&"refresh")
	var r: float = float(fog.get("vision_radius"))
	var win: Rect2 = fog.call(&"get_fog_window")
	var disc: Rect2 = Rect2(hero.x - r - edge, hero.z - r - edge, 2.0 * (r + edge), 2.0 * (r + edge))
	assert_true(win.grow(0.01).encloses(disc), "janela da nevoa %s cobre a visao dela %s" % [win, disc])
	var tex: Texture2D = fog.call(&"get_fog_texture") as Texture2D
	if tex != null:
		assert_true(tex.get_width() <= FOG_MAX_TEX and tex.get_height() <= FOG_MAX_TEX, "textura <= %d" % FOG_MAX_TEX)
		assert_lte(win.size.x / float(tex.get_width()), FOG_MAX_TEXEL + 0.001, "texel <= 1 m da janela")
		assert_lte(win.size.y / float(tex.get_height()), FOG_MAX_TEXEL + 0.001, "texel <= 1 m da janela")
	assert_lte(float(fog.call(&"get_density", hero.x, hero.z)), FOG_CLEAR_MAX, "claro onde ela esta (%s)" % hero)
	var bad: PackedStringArray = []
	for k: int in FOG_RAYS:
		var a: float = TAU * float(k) / float(FOG_RAYS)
		var dd: float = r + FOG_RAMP
		while dd <= FOG_RAY_LEN:
			var x: float = hero.x + cos(a) * dd
			var z: float = hero.z + sin(a) * dd
			if float(fog.call(&"get_density", x, z)) < FOG_FULL_MIN or bool(fog.call(&"is_point_visible", x, z)):
				bad.append("(%.0f, %.0f)" % [x, z])
			dd += 2.0
	for away: Vector2 in [Vector2(FOG_AWAY, 0), Vector2(0, FOG_AWAY), Vector2(-FOG_AWAY, 0), Vector2(0, -FOG_AWAY)]:
		var p: Vector2 = Vector2(hero.x, hero.z) + away
		if (m.call(&"get_map_bounds") as Rect2).has_point(p):
			if float(fog.call(&"get_density", p.x, p.y)) < FOG_FULL_MIN:
				bad.append("longe (%.0f, %.0f)" % [p.x, p.y])
	assert_eq(bad.size(), 0, "penumbra fora da visao dela longe da origem: %s" % ", ".join(bad.slice(0, 8)))
	var geo: Array[Node] = (fog as Node).find_children("*", "MeshInstance3D", true, false)
	assert_eq(geo.size(), 1, "1 desenho da nevoa")
	if geo.size() == 1:
		var mi: MeshInstance3D = geo[0] as MeshInstance3D
		var box: AABB = mi.global_transform * mi.get_aabb()
		var b: Rect2 = m.call(&"get_map_bounds")
		assert_true(box.position.x <= b.position.x + FOG_COVER_TOL and box.position.z <= b.position.y + FOG_COVER_TOL
			and box.end.x >= b.end.x - FOG_COVER_TOL and box.end.z >= b.end.y - FOG_COVER_TOL,
			"o desenho da nevoa cobre o mundo (mundo %s, nevoa %s)" % [b, box])


func test_rio_nao_tapa_a_visao() -> void:
	var m: Node = await _mode()
	var w: Dictionary = _world(MAP_SEED)
	if m == null or w.is_empty():
		return
	var fog: Object = m.call(&"get_fog") as Object
	var map: Object = _map(m)
	var field: Object = m.call(&"get_terrain_field") as Object
	var cs: float = float(map.call(&"get_cell_size"))
	var r: float = float(fog.get("vision_radius"))
	var cases: int = 0
	for v: Variant in w["crossings"]:
		var c: Dictionary = v as Dictionary
		var a: Vector3 = c["a"]
		var b: Vector3 = c["b"]
		var along: Vector3 = (b - a).normalized()
		var side: Vector3 = Vector3(-along.z, 0.0, along.x)
		var mid: Vector3 = (a + b) * 0.5
		for off: float in [3.0, -3.0, 4.0, -4.0, 5.0, -5.0]:
			var t: Vector3 = mid + side * (off + float(c.get("width", 0.0)) * 0.5 * signf(off))
			if str(field.call(&"type_at", t.x, t.z)) != "agua" or _ground(a, t) > r - 2.0:
				continue
			# Nada na reta a -> t tapa a visao (celulas do TerrainMap).
			var blocked: bool = false
			var n: int = int(ceil(_ground(a, t) / 0.25))
			for s: int in n + 1:
				var p: Vector3 = a.lerp(t, float(s) / float(n))
				if bool(map.call(&"is_cell_blocked", floori(p.x / cs), floori(p.z / cs))):
					blocked = true
					break
			if blocked:
				continue
			_put(m, a)
			fog.call(&"refresh")
			assert_true(bool(fog.call(&"is_point_visible", t.x, t.z)), "da margem %s ela ve o rio em %s (rio nao tapa a visao)" % [a, t])
			cases += 1
			break
		if cases >= 2:
			break
	assert_gt(cases, 0, "achou rio visivel de uma margem")
