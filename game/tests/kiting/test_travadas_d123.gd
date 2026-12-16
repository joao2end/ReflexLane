extends "res://tests/_support/contract_test.gd"
## D-123 (travadas no mundo aberto): a busca dos pontos de surgimento dos inimigos (inicio de fase e
## cada surgimento do Survivor) nao pode travar o jogo. Medicao no main: achar 5 pontos de fase chega
## a 450 ms e 1 ponto do Survivor a 95 ms, sobretudo perto de rios e das bordas do mundo.
## - Orcamento de tempo de find_spawn_points(5, hero) e find_survivor_spawn(hero) em 3 sementes x 60
##   posicoes da heroina (metade de proposito a ate 6 m de chao nao andavel).
## - Os pontos devolvidos continuam cumprindo as regras de surgimento da D-115.
## - No jogo: o quadro em que a fase seguinte comeca, na pior posicao conhecida, cabe em 33 ms.
## Contrato: tests/CONTRATO_travadas_d123.md.

## D-134: a fase so termina quando o chefe cai (apoio que mata os comuns e o chefe).
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const WORLD_PARAMS_DATA: String = "res://data/kiting_mundo.tres"

## Orcamentos (ms por chamada, headless).
const MAX_PHASE_SEARCH_MS: float = 8.0
const MAX_SURVIVOR_SEARCH_MS: float = 3.0
## Orcamento do quadro (perf-budget.json).
const MAX_FRAME_MS: float = 33.0
## Taxa maxima de null do Survivor nas posicoes sorteadas.
const MAX_SURVIVOR_NULL_RATE: float = 0.05
## Espalhamento "quando houver": taxa maxima de posicoes com arco dos 5 pontos < spawn_min_spread_deg
## (no main: 1 de 180, perto da borda).
const MAX_SHORT_ARC_RATE: float = 0.05

## Amostra.
const SEEDS: Array[int] = [7, 11, 23]
const HERO_POSITIONS: int = 60
const HERO_RNG_SEED: int = 1230
## Quantas das posicoes ficam de proposito perto de chao nao andavel (rio, borda, obstaculo).
const NEAR_BLOCKED_POSITIONS: int = 30
const NEAR_BLOCKED_DIST: float = 6.0
const NEAR_BLOCKED_DIRS: int = 16
## A heroina fica em ponto onde ela cabe (andavel tambem a 0,6 m nas 4 direcoes).
const HERO_CLEARANCE: float = 0.6
const MAX_SAMPLE_TRIES: int = 200000
const PHASE_POINTS: int = 5
## Chamadas de aquecimento antes de cronometrar (por semente).
const WARMUP_CALLS: int = 2

## Regras de cada ponto (as mesmas folgas de test_mundo_aberto_jogo.gd).
const RING_SLACK: float = 0.5
const REACH_SLACK: float = 1.5
const PATH_EXTRA: float = 2.0
## Folga em volta do ponto: andavel a esta distancia nas 8 direcoes.
const SPAWN_CLEARANCE: float = 0.5

## Teste de jogo: semente e posicao da heroina onde a busca de 5 pontos era a mais lenta no main
## (sonda D-123). A partida comeca na fase 4; matar os 4 abre a fase 5 (5 pontos).
## Sonda no main: 190-400 ms por busca de 5 pontos nesta posicao (beira de rio, semente 7).
const GAME_SEED: int = 7
const GAME_HERO: Vector3 = Vector3(97.507, 0.0, 79.945)
const GAME_START_PHASE: int = 4
const GAME_MAX_STEPS: int = 240
const STEP_DELTA: float = 1.0 / 60.0

static var _cache: Dictionary = {}


# === helpers (estaticos: a sonda de medicao usa os mesmos) =======================================

static func _standable(map: TerrainMap, x: float, z: float) -> bool:
	return map.is_walkable(x, z) and map.is_walkable(x + HERO_CLEARANCE, z) \
		and map.is_walkable(x - HERO_CLEARANCE, z) and map.is_walkable(x, z + HERO_CLEARANCE) \
		and map.is_walkable(x, z - HERO_CLEARANCE)


static func _near_blocked(map: TerrainMap, x: float, z: float) -> bool:
	var r: float = 1.0
	while r <= NEAR_BLOCKED_DIST + 0.01:
		for k: int in NEAR_BLOCKED_DIRS:
			var a: float = TAU * float(k) / float(NEAR_BLOCKED_DIRS)
			if not map.is_walkable(x + cos(a) * r, z + sin(a) * r):
				return true
		r += 1.0
	return false


## 60 posicoes andaveis da heroina, sorteadas com semente fixa: NEAR_BLOCKED_POSITIONS a ate 6 m de
## chao nao andavel e o resto em qualquer lugar andavel.
static func hero_positions(map: TerrainMap, map_seed: int) -> Array[Vector3]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = HERO_RNG_SEED + map_seed
	var b: Rect2 = map.bounds
	var near: Array[Vector3] = []
	var any: Array[Vector3] = []
	var tries: int = 0
	while (near.size() < NEAR_BLOCKED_POSITIONS or any.size() < HERO_POSITIONS - NEAR_BLOCKED_POSITIONS) and tries < MAX_SAMPLE_TRIES:
		tries += 1
		var x: float = b.position.x + rng.randf() * b.size.x
		var z: float = b.position.y + rng.randf() * b.size.y
		if not _standable(map, x, z):
			continue
		var p: Vector3 = Vector3(x, 0.0, z)
		if _near_blocked(map, x, z):
			if near.size() < NEAR_BLOCKED_POSITIONS:
				near.append(p)
		elif any.size() < HERO_POSITIONS - NEAR_BLOCKED_POSITIONS:
			any.append(p)
	var out: Array[Vector3] = []
	out.append_array(near)
	out.append_array(any)
	return out


static func _ground(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Comprimento do caminho do TerrainMap de a ate b (INF se nao chega a REACH_SLACK de b).
static func path_len(map: TerrainMap, a: Vector3, b: Vector3) -> float:
	var out: PackedVector3Array = PackedVector3Array()
	var goal: Variant = map.find_path(a, b, out)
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


## Problemas de um ponto `p` com a heroina em `hero` (vazio = ok). Fora da visao: o anel comeca
## alem de vision_radius, entao a distancia ja garante (a nevoa so e conferida no teste de jogo).
static func spawn_problems(map: TerrainMap, wp: Resource, vision: float, p: Vector3, hero: Vector3) -> PackedStringArray:
	var out: PackedStringArray = []
	var ring: Vector2 = wp.get("spawn_ring")
	var factor: float = float(wp.get("spawn_path_factor"))
	var d: float = _ground(p, hero)
	if d < vision + ring.x - RING_SLACK or d > vision + ring.y + RING_SLACK:
		out.append("%s a %.1f m de %s, fora do anel [%.1f; %.1f]" % [p, d, hero, vision + ring.x, vision + ring.y])
	if not map.is_walkable(p.x, p.z):
		out.append("%s nao andavel" % p)
	else:
		for k: int in 8:
			var a: float = TAU * float(k) / 8.0
			if not map.is_walkable(p.x + cos(a) * SPAWN_CLEARANCE, p.z + sin(a) * SPAWN_CLEARANCE):
				out.append("%s sem folga de %.1f m em volta" % [p, SPAWN_CLEARANCE])
				break
	var length: float = path_len(map, p, hero)
	if length > factor * d + PATH_EXTRA:
		out.append("%s: caminho ate %s %.1f m (reta %.1f, fator %.1f)" % [p, hero, length, d, factor])
	return out


func _world_params() -> Resource:
	if not ResourceLoader.exists(WORLD_PARAMS_DATA):
		fail_test("contrato D-115: falta %s" % WORLD_PARAMS_DATA)
		return null
	return load(WORLD_PARAMS_DATA)


## Mede e confere uma semente (uma vez por execucao; os dois primeiros testes leem o resultado).
## Devolve {} se o contrato nao existe.
func _measure(map_seed: int) -> Dictionary:
	if _cache.has(map_seed):
		return _cache[map_seed]
	var wp: Resource = _world_params()
	if wp == null:
		return {}
	var m: Node = spawn_mode(SCENE, {"map_seed": map_seed, "enemies_passive": true})
	if m == null:
		return {}
	for meth: String in ["get_terrain_map", "get_fog", "find_spawn_points", "find_survivor_spawn"]:
		if not need_method(m, meth):
			return {}
	await get_tree().physics_frame
	var map: TerrainMap = m.call(&"get_terrain_map") as TerrainMap
	var vision: float = float((m.call(&"get_fog") as Object).get("vision_radius"))
	var spread: float = float(wp.get("spawn_min_spread_deg"))
	var heroes: Array[Vector3] = hero_positions(map, map_seed)
	for i: int in WARMUP_CALLS:
		m.call(&"find_spawn_points", PHASE_POINTS, Vector3.ZERO)
		m.call(&"find_survivor_spawn", Vector3.ZERO)
	var r: Dictionary = {
		"heroes": heroes.size(), "phase_worst_ms": 0.0, "phase_worst_at": Vector3.ZERO,
		"surv_worst_ms": 0.0, "surv_worst_at": Vector3.ZERO, "nulls": 0, "problems": PackedStringArray(),
		"short_arcs": 0, "short_arc_at": "",
	}
	for hero: Vector3 in heroes:
		var t: int = Time.get_ticks_usec()
		var pts: Variant = m.call(&"find_spawn_points", PHASE_POINTS, hero)
		var ms: float = float(Time.get_ticks_usec() - t) / 1000.0
		if ms > float(r["phase_worst_ms"]):
			r["phase_worst_ms"] = ms
			r["phase_worst_at"] = hero
		t = Time.get_ticks_usec()
		var one: Variant = m.call(&"find_survivor_spawn", hero)
		ms = float(Time.get_ticks_usec() - t) / 1000.0
		if ms > float(r["surv_worst_ms"]):
			r["surv_worst_ms"] = ms
			r["surv_worst_at"] = hero
		# Conferencia das regras, fora da cronometragem.
		var probs: PackedStringArray = r["problems"]
		if not (pts is Array):
			probs.append("find_spawn_points devolveu %s (esperava Array[Vector3])" % type_string(typeof(pts)))
		else:
			var list: Array[Vector3] = []
			for v: Variant in pts:
				list.append(v as Vector3)
			if list.size() != PHASE_POINTS:
				probs.append("heroina em %s: %d pontos de fase (pedidos %d)" % [hero, list.size(), PHASE_POINTS])
			for p: Vector3 in list:
				probs.append_array(spawn_problems(map, wp, vision, p, hero))
			if list.size() >= 2 and _min_arc(hero, list) < spread:
				r["short_arcs"] = int(r["short_arcs"]) + 1
				r["short_arc_at"] = "%s (%.0f graus)" % [hero, _min_arc(hero, list)]
		if one == null:
			r["nulls"] = int(r["nulls"]) + 1
		elif not (one is Vector3):
			probs.append("find_survivor_spawn devolveu %s (esperava Vector3 ou null)" % type_string(typeof(one)))
		else:
			for s: String in spawn_problems(map, wp, vision, one, hero):
				probs.append("Survivor: " + s)
		r["problems"] = probs
	_cache[map_seed] = r
	return r


# === testes ======================================================================================

func test_busca_de_surgimento_cabe_no_orcamento() -> void:
	for sd: int in SEEDS:
		var r: Dictionary = await _measure(sd)
		if r.is_empty():
			return
		assert_eq(int(r["heroes"]), HERO_POSITIONS, "semente %d: %d posicoes da heroina sorteadas" % [sd, HERO_POSITIONS])
		assert_lte(float(r["phase_worst_ms"]), MAX_PHASE_SEARCH_MS,
			"semente %d: find_spawn_points(%d) mais lento %.1f ms com a heroina em %s (orcamento %.0f ms)" % [
				sd, PHASE_POINTS, r["phase_worst_ms"], r["phase_worst_at"], MAX_PHASE_SEARCH_MS])
		assert_lte(float(r["surv_worst_ms"]), MAX_SURVIVOR_SEARCH_MS,
			"semente %d: find_survivor_spawn mais lento %.1f ms com a heroina em %s (orcamento %.0f ms)" % [
				sd, r["surv_worst_ms"], r["surv_worst_at"], MAX_SURVIVOR_SEARCH_MS])


func test_pontos_da_busca_cumprem_as_regras() -> void:
	for sd: int in SEEDS:
		var r: Dictionary = await _measure(sd)
		if r.is_empty():
			return
		var probs: PackedStringArray = r["problems"]
		assert_eq(probs.size(), 0, "semente %d: %d problemas: %s" % [sd, probs.size(), "; ".join(probs.slice(0, 8))])
		var rate: float = float(r["nulls"]) / float(maxi(int(r["heroes"]), 1))
		assert_lte(rate, MAX_SURVIVOR_NULL_RATE,
			"semente %d: find_survivor_spawn deu null em %d de %d posicoes" % [sd, r["nulls"], r["heroes"]])
		var arcs: float = float(r["short_arcs"]) / float(maxi(int(r["heroes"]), 1))
		assert_lte(arcs, MAX_SHORT_ARC_RATE, "semente %d: %d de %d posicoes com os 5 pontos num arco < spawn_min_spread_deg (ex.: %s)" % [
			sd, r["short_arcs"], r["heroes"], r["short_arc_at"]])


func test_quadro_da_fase_seguinte_cabe_no_orcamento() -> void:
	var m: Node = spawn_mode(SCENE, {"map_seed": GAME_SEED, "enemies_passive": true, "phase": GAME_START_PHASE,
		"player_pos": [GAME_HERO.x, 0.0, GAME_HERO.z]})
	if m == null:
		return
	for meth: String in ["get_run", "get_enemies", "get_player"]:
		if not need_method(m, meth):
			return
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	var phase0: int = int(run.get("phase"))
	assert_eq(phase0, GAME_START_PHASE, "a partida comeca na fase %d" % GAME_START_PHASE)
	# Daqui em diante so os passos que o teste dispara rodam o modo.
	m.set_physics_process(false)
	# Copia: cada morte tira o inimigo da lista do modo.
	var alive: Array = (m.call(&"get_enemies") as Array).duplicate()
	assert_eq(alive.size(), GAME_START_PHASE, "fase %d com %d inimigos" % [GAME_START_PHASE, GAME_START_PHASE])
	# D-134: a ultima morte chama o chefe (busca do ponto de surgimento): entra no quadro medido.
	var t_kill: int = Time.get_ticks_usec()
	for e: Node in alive:
		(e as Object).call(&"take_damage", 99999.0, true)
	var kill_ms: float = float(Time.get_ticks_usec() - t_kill) / 1000.0
	assert_eq(CHEFE.regulars(m.call(&"get_enemies") as Array).size(), 0, "todos os inimigos da fase %d mortos" % GAME_START_PHASE)
	var worst: float = kill_ms
	var started: bool = false
	for i: int in GAME_MAX_STEPS:
		var t: int = Time.get_ticks_usec()
		m.call(&"_physics_process", STEP_DELTA)
		worst = maxf(worst, float(Time.get_ticks_usec() - t) / 1000.0)
		await get_tree().physics_frame
		# D-134: na fase antiga so o chefe fica em campo; ele cai (o surgimento dele ja entrou
		# no quadro medido, la em cima, dentro do take_damage) e a fase seguinte comeca.
		if int(run.get("phase")) == phase0:
			var t_boss: int = Time.get_ticks_usec()
			CHEFE.kill_boss(m)
			worst = maxf(worst, float(Time.get_ticks_usec() - t_boss) / 1000.0)
		if int(run.get("phase")) > phase0 and not (m.call(&"get_enemies") as Array).is_empty():
			started = true
			break
	assert_true(started, "a fase %d comeca em %d passos depois de matar todos" % [phase0 + 1, GAME_MAX_STEPS])
	var hero: Vector3 = (m.call(&"get_player") as Node3D).global_position
	assert_lte(worst, MAX_FRAME_MS, "semente %d, heroina em %s: quadro mais lento ate a fase %d comecar %.1f ms (> %.0f)" % [
		GAME_SEED, hero, phase0 + 1, worst, MAX_FRAME_MS])
