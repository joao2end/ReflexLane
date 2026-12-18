extends "res://tests/_support/contract_test.gd"
## D-096: apoio do balanceamento por bots dos submodos Range e Melee do Kiting
## (tests/CONTRATO_submodos_kiting.md, secao "Balanceamento"). Nao e teste (nao comeca com test_).
## D-136: mesmas regras do Misto (tests/CONTRATO_balanceamento.md), agora por NIVEL: bot tipico
## vence o proprio nivel em 40-80%, vence menos o nivel acima, e a escada de 4 niveis e monotona
## para o bot tipico do Medio; o bot perfeito vence o Expert.
## Custo: 8 sementes por submodo (o Misto usa 10; subiu de 5 por ruido, D-136), documentado no contrato.

const RUNNER: String = "res://src/sim/balance_runner.gd"

## Mesma tabela do Misto (D-136): reacao tipica por nivel (= a do elo de origem).
const LEVELS: PackedStringArray = ["facil", "medio", "dificil", "expert"]
const TYPICAL_REACTION_MS: Dictionary = {"facil": 400.0, "medio": 300.0, "dificil": 200.0, "expert": 140.0}
const TYPICAL_ACCURACY: float = 0.9
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
const BAND_MIN: float = 0.4
const BAND_MAX: float = 0.8
const HARDER_STEPS: int = 1
const MONOTONIC_BOT_LEVEL: String = "medio"
## 8 sementes: a faixa 40-80% aceita 4, 5 ou 6 vitorias.
const SUBMODE_SEEDS: int = 8
const PERFECT_SEEDS: int = 2
const FIRST_SEED: int = 1
const KITING_KEYS: PackedStringArray = ["won", "phase", "restarts", "hits", "seconds", "steps", "submode"]
## Orcamento por arquivo (~130 partidas a ~1,8 s, com folga) e media por partida (a do Misto;
## D-147: 2,5 -> 3,0 s com as formacoes da D-138).
const FILE_WALL_SECONDS_MAX: float = 400.0
const MEAN_WALL_SECONDS_MAX: float = 3.0

static var _cache: Dictionary = {}
static var _wall_usec: Dictionary = {}
static var _runs: Dictionary = {}


func _runner() -> Object:
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return null
	var r: Object = s.new()
	if not need_method(r, "run_kiting"):
		return null
	return r


## Nomes dos argumentos de BalanceRunner.run_kiting.
func run_kiting_args() -> PackedStringArray:
	var out: PackedStringArray = []
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return out
	for m: Dictionary in s.get_script_method_list():
		if str(m.get("name", "")) == "run_kiting":
			for a: Dictionary in m.get("args", []):
				out.append(str(a.get("name", "")))
	return out


## Uma partida; `submode` null = chamada sem o 6o argumento (o padrao do runner).
func run_match(submode: Variant, elo: String, reaction_ms: float, accuracy: float, seed: int,
		use_cache: bool = true) -> Dictionary:
	var key: String = "%s|%s|%.1f|%.3f|%d" % [str(submode), elo, reaction_ms, accuracy, seed]
	if use_cache and _cache.has(key):
		return _cache[key]
	var r: Object = _runner()
	if r == null:
		return {}
	if not run_kiting_args().has("submode"):
		fail_test("contrato: BalanceRunner.run_kiting(parent, level, reaction_ms, accuracy, seed, submode = \"misto\")")
		return {}
	var t0: int = Time.get_ticks_usec()
	var res: Variant
	if submode == null:
		res = r.call(&"run_kiting", self, elo, reaction_ms, accuracy, seed)
	else:
		res = r.call(&"run_kiting", self, elo, reaction_ms, accuracy, seed, str(submode))
	var dt: int = Time.get_ticks_usec() - t0
	var sk: String = str(submode)
	_wall_usec[sk] = int(_wall_usec.get(sk, 0)) + dt
	_runs[sk] = int(_runs.get(sk, 0)) + 1
	if not (res is Dictionary):
		fail_test("contrato: run_kiting devolve Dictionary")
		return {}
	var d: Dictionary = res
	for k: String in KITING_KEYS:
		if not d.has(k):
			fail_test("contrato: resultado de run_kiting sem '%s' (%s)" % [k, d])
			return {}
	if submode != null:
		assert_eq(str(d["submode"]), str(submode), "o runner jogou o submodo pedido")
	if use_cache:
		_cache[key] = d
	return d


func rate(submode: String, elo: String, reaction_ms: float, accuracy: float, seeds: int) -> float:
	var won: int = 0
	for i: int in seeds:
		var d: Dictionary = run_match(submode, elo, reaction_ms, accuracy, FIRST_SEED + i)
		if d.is_empty():
			return -1.0
		if bool(d["won"]):
			won += 1
	return float(won) / float(seeds)


func typical_rate(submode: String, bot_elo: String, played_elo: String) -> float:
	return rate(submode, played_elo, TYPICAL_REACTION_MS[bot_elo], TYPICAL_ACCURACY, SUBMODE_SEEDS)


# --- verificacoes (chamadas pelos test_* de cada submodo) ----------------------------

func check_runner_accepts_submode() -> void:
	var args: PackedStringArray = run_kiting_args()
	assert_eq(args, PackedStringArray(["parent", "level", "reaction_ms", "accuracy", "seed", "submode"]),
		"BalanceRunner.run_kiting(parent, level, reaction_ms, accuracy, seed, submode = \"misto\")")


func check_band(submode: String) -> void:
	for elo: String in LEVELS:
		var r: float = typical_rate(submode, elo, elo)
		if r < 0.0:
			return
		assert_between(r, BAND_MIN, BAND_MAX, "%s: bot tipico de %s (%d ms) venceu %s em %d%% (faixa %d-%d%%, %d sementes)" % [
			submode, elo, int(TYPICAL_REACTION_MS[elo]), elo, roundi(r * 100.0),
			roundi(BAND_MIN * 100.0), roundi(BAND_MAX * 100.0), SUBMODE_SEEDS])


func check_harder(submode: String) -> void:
	for i: int in LEVELS.size() - HARDER_STEPS:
		var elo: String = LEVELS[i]
		var harder: String = LEVELS[i + HARDER_STEPS]
		var own: float = typical_rate(submode, elo, elo)
		var up: float = typical_rate(submode, elo, harder)
		if own < 0.0 or up < 0.0:
			return
		assert_lt(up, own, "%s: bot tipico de %s venceu %s em %d%%, nao menos que %s (%d%%)" % [
			submode, elo, harder, roundi(up * 100.0), elo, roundi(own * 100.0)])


func check_monotonic(submode: String) -> void:
	var prev: float = -1.0
	var prev_elo: String = ""
	for elo: String in LEVELS:
		var r: float = typical_rate(submode, MONOTONIC_BOT_LEVEL, elo)
		if r < 0.0:
			return
		if prev >= 0.0:
			assert_lte(r, prev, "%s: bot tipico de %s venceu mais em %s (%d%%) que em %s (%d%%)" % [
				submode, MONOTONIC_BOT_LEVEL, elo, roundi(r * 100.0), prev_elo, roundi(prev * 100.0)])
		prev = r
		prev_elo = elo


func check_perfect_wins_top(submode: String) -> void:
	var top: String = LEVELS[LEVELS.size() - 1]
	for i: int in PERFECT_SEEDS:
		var d: Dictionary = run_match(submode, top, PERFECT_REACTION_MS, PERFECT_ACCURACY, FIRST_SEED + i)
		if d.is_empty():
			return
		assert_true(bool(d["won"]), "%s: bot perfeito perdeu em %s (semente %d): fase %d, %d reinicios" % [
			submode, top, FIRST_SEED + i, int(d["phase"]), int(d["restarts"])])


func check_budget(submode: String) -> void:
	var n: int = int(_runs.get(submode, 0))
	var total: float = float(_wall_usec.get(submode, 0)) / 1e6
	gut.p("balanceamento %s: %d partidas em %.1f s reais (media %.2f s)" % [submode, n, total, total / maxf(float(n), 1.0)])
	if n == 0:
		fail_test("contrato: nenhuma partida simulada no %s" % submode)
		return
	assert_lt(total / float(n), MEAN_WALL_SECONDS_MAX, "%s: media por partida acima do orcamento" % submode)
	assert_lt(total, FILE_WALL_SECONDS_MAX, "%s: %.1f s (limite %.0f s)" % [submode, total, FILE_WALL_SECONDS_MAX])
