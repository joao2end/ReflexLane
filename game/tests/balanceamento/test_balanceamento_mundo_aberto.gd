extends "res://tests/_support/contract_test.gd"
## D-115: o harness de balanceamento joga no mundo aberto. Cada partida usa um mundo gerado por
## semente (deterministico pela semente da partida), o bot nao tem mais a arena fixa em volta da
## origem e anda pelo terreno, e o Survivor roda no runner. As metas de sempre (D-055/D-096) seguem
## nos arquivos test_balanceamento*.gd, que agora rodam no mundo aberto.
## Contrato: tests/CONTRATO_mundo_aberto.md (secao 8).

const RUNNER: String = "res://src/sim/balance_runner.gd"
const KITING_BOT: String = "res://src/sim/kiting_bot.gd"
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
const SURVIVOR_PERFECT_MIN_S: float = 60.0

static var _cache: Dictionary = {}


func _run(submode: String, seed: int) -> Dictionary:
	var key: String = "%s|%d" % [submode, seed]
	if _cache.has(key):
		return _cache[key]
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return {}
	var r: Object = s.new()
	if not need_method(r, "run_kiting"):
		return {}
	var res: Variant = r.call(&"run_kiting", self, "bronze", PERFECT_REACTION_MS, PERFECT_ACCURACY, seed, submode)
	if not (res is Dictionary):
		fail_test("run_kiting devolve Dictionary")
		return {}
	_cache[key] = res
	return res


func test_cada_partida_do_balanceamento_tem_a_semente_do_mapa() -> void:
	var a: Dictionary = _run("misto", 1)
	if a.is_empty():
		return
	assert_true(a.has("map_seed"), "D-115: run_kiting devolve map_seed (mundo da partida)")
	if not a.has("map_seed"):
		return
	var a2: Dictionary = _run("misto", 1)
	assert_eq(int(a2.get("map_seed", -1)), int(a["map_seed"]), "mesma semente de partida, mesmo mundo")
	var seen: Dictionary = {int(a["map_seed"]): true}
	for s: int in [2, 3]:
		seen[int(_run("misto", s).get("map_seed", -1))] = true
	assert_gte(seen.size(), 2, "sementes 1, 2, 3 jogam em >= 2 mundos diferentes (veio %s)" % str(seen.keys()))


func test_balanceamento_joga_em_2_mapas_fixos() -> void:
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return
	var r: Object = s.new()
	var seeds: Variant = r.get(&"map_seeds")
	assert_true(seeds is PackedInt32Array, "D-115: BalanceRunner.map_seeds (PackedInt32Array) fixa os mapas do balanceamento")
	if not (seeds is PackedInt32Array):
		return
	var fixed: PackedInt32Array = seeds
	assert_eq(fixed.size(), 2, "map_seeds tem exatamente 2 sementes de mapa")
	var distinct: Dictionary = {}
	for v: int in fixed:
		distinct[v] = true
	assert_eq(distinct.size(), 2, "as 2 sementes de mapa sao distintas")
	var used: Dictionary = {}
	for m: int in [1, 2, 3, 4]:
		var ms: int = int(_run("misto", m).get("map_seed", -1))
		used[ms] = true
		assert_true(distinct.has(ms), "semente de partida %d joga num dos mapas fixos (veio %d)" % [m, ms])
	assert_eq(used.size(), 2, "as sementes de partida 1..4 usam os 2 mapas")


func test_bot_sem_arena_fixa_e_ciente_do_terreno() -> void:
	if not ResourceLoader.exists(KITING_BOT):
		fail_test("falta %s" % KITING_BOT)
		return
	var src: String = (load(KITING_BOT) as GDScript).source_code
	assert_false(src.contains("ARENA_RADIUS"), "D-115: o bot nao fica preso num circulo em volta da origem (ARENA_RADIUS)")
	assert_true(src.contains("is_walkable"), "D-115: o bot consulta o terreno (is_walkable) para escolher para onde fugir")


func test_survivor_no_runner_bot_perfeito_sobrevive() -> void:
	var r: Dictionary = _run("survivor", 1)
	if r.is_empty():
		return
	assert_eq(str(r.get("submode", "")), "survivor", "o runner joga o Survivor")
	assert_true(r.has("kills"), "D-115: run_kiting devolve kills (Survivor)")
	assert_gte(float(r.get("seconds", 0.0)), SURVIVOR_PERFECT_MIN_S,
		"bot perfeito sobrevive >= %.0f s no Survivor do mundo aberto (veio %.1f s)" % [SURVIVOR_PERFECT_MIN_S, float(r.get("seconds", 0.0))])
