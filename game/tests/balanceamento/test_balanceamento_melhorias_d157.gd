extends "res://tests/_support/contract_test.gd"
## D-157: balanceamento com as melhorias permanentes ligadas. O BalanceRunner com `drops = true` joga
## com os itens ligados e a coleta automatica (`pickup_auto_collect`: toda melhoria que cai vira pilha
## na hora, o pior caso: o robo nunca deixa uma para tras). Com isso:
## (1) curva de progressao: o robo tipico do Medio (Misto, Range e Melee) ganha melhorias num ritmo em
##     que o bonus esperado de cada atributo aos 5 min fica entre 35% e 80% do teto, e no 1o minuto no
##     maximo 35% do teto;
## (2) as faixas da D-136/D-147 com as quedas ligadas (complemento do gerente na D-157, 2026-12-18: as
##     melhorias deixam a heroina mais forte ao longo da partida, entao a faixa sobe para 35-90%):
##     robo tipico vence o proprio nivel em 35-90% nos 4 niveis e nos 3 submodos; o robo de um nivel
##     nao vence o nivel acima mais do que o proprio; e o robo perfeito vence o Expert.
##     Medicao do implementador: Misto 75/63/63/63%, Range 88/88/63/100%, Melee 100/63/50/100%: o Expert
##     com 100% no Range e no Melee fica fora do teto de 90%, e o implementador ajusta os dados.
## As suites travadas sem itens (test_balanceamento*.gd) continuam como estao (o runner padrao e sem
## itens). Contrato: tests/CONTRATO_melhorias_d157.md.

const RUNNER: String = "res://src/sim/balance_runner.gd"
const DATA: String = "res://data/coletaveis_kiting.tres"
const SUBS: PackedStringArray = ["misto", "range", "melee"]
const LEVELS: PackedStringArray = ["facil", "medio", "dificil", "expert"]
const TYPICAL_REACTION_MS: Dictionary = {"facil": 400.0, "medio": 300.0, "dificil": 200.0, "expert": 140.0}
const TYPICAL_ACCURACY: float = 0.9
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
## Faixa com quedas (D-157, complemento do gerente); as suites sem itens seguem em 40-80%.
const BAND_MIN: float = 0.35
const BAND_MAX: float = 0.9
## 8 sementes por nivel e submodo, como as suites dos submodos (a faixa aceita 4, 5 ou 6 vitorias).
const SEEDS: int = 8
const PERFECT_SEEDS: int = 2
const FIRST_SEED: int = 1
const IDS: PackedStringArray = ["velocidade", "ataque", "recarga"]
## Curva (D-157): bonus esperado de cada atributo / teto.
const CURVE_LEVEL: String = "medio"
const CURVE_MINUTES: float = 5.0
const CURVE_AT_5_MIN: Array = [0.35, 0.80]
## Por atributo (a divisao entre os 3 e sorteada): faixa mais folgada.
const CURVE_AT_5_MIN_EACH: Array = [0.25, 0.90]
const FIRST_MINUTE_S: float = 60.0
const CURVE_FIRST_MINUTE_MAX: float = 0.35
## Orcamento: ~180 partidas (com a ordem entre niveis); mesma media por partida das suites travadas (D-147: 3,0 s).
const MEAN_WALL_SECONDS_MAX: float = 3.0
const FILE_WALL_SECONDS_MAX: float = 650.0

static var _cache: Dictionary = {}
static var _wall_usec: int = 0
static var _runs: int = 0


func _runner() -> Object:
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return null
	var r: Object = s.new()
	if not need_method(r, "run_kiting") or not need_prop(r, "drops"):
		return null
	r.set("drops", true)
	return r


## Uma partida com as quedas ligadas (cacheada pelo arquivo).
func _match(sub: String, level: String, reaction_ms: float, accuracy: float, seed: int) -> Dictionary:
	var key: String = "%s|%s|%.1f|%.3f|%d" % [sub, level, reaction_ms, accuracy, seed]
	if _cache.has(key):
		return _cache[key]
	var r: Object = _runner()
	if r == null:
		return {}
	var t0: int = Time.get_ticks_usec()
	var res: Dictionary = r.call(&"run_kiting", self, level, reaction_ms, accuracy, seed, sub) as Dictionary
	_wall_usec += Time.get_ticks_usec() - t0
	_runs += 1
	for k: String in ["upgrades", "upgrade_times"]:
		if not res.has(k):
			fail_test("contrato D-157: o resultado do run_kiting traz '%s' (tem %s)" % [k, res.keys()])
			return {}
	_cache[key] = res
	return res


func _rate(sub: String, level: String, reaction_ms: float, accuracy: float, seeds: int) -> float:
	var won: int = 0
	for s: int in seeds:
		var r: Dictionary = _match(sub, level, reaction_ms, accuracy, FIRST_SEED + s)
		if r.is_empty():
			return -1.0
		if bool(r.get("won", false)):
			won += 1
	return float(won) / float(seeds)


func _curve(id: String) -> Array:
	var d: Resource = load(DATA) if ResourceLoader.exists(DATA) else null
	if d == null or not d.has_method("get_item"):
		fail_test("contrato: %s com get_item(id)" % DATA)
		return []
	var it: Resource = d.call(&"get_item", id) as Resource
	if it == null:
		fail_test("contrato D-157: falta a melhoria %s" % id)
		return []
	for p: String in ["stack_bonus", "stack_decay", "stack_cap"]:
		if not need_prop(it, p):
			return []
	return [float(it.get("stack_bonus")), float(it.get("stack_decay")), float(it.get("stack_cap"))]


static func _bonus_of(c: Array, n: float) -> float:
	var b: float = float(c[0])
	var d: float = float(c[1])
	if n <= 0.0:
		return 0.0
	var raw: float = b * n if absf(1.0 - d) < 1.0e-6 else b * (1.0 - pow(d, n)) / (1.0 - d)
	return minf(float(c[2]), raw)


# === runner ====================================================================================

func test_1_runner_padrao_sem_itens_e_com_quedas_quando_pedido() -> void:
	var s: GDScript = need_script(RUNNER)
	if s == null:
		return
	var plain: Object = s.new()
	if not need_prop(plain, "drops"):
		return
	assert_false(bool(plain.get("drops")), "BalanceRunner.drops comeca false (as suites travadas jogam sem itens)")
	var r0: Dictionary = plain.call(&"run_kiting", self, "medio", 300.0, TYPICAL_ACCURACY, 1, "misto") as Dictionary
	var up0: Dictionary = r0.get("upgrades", {}) as Dictionary
	var sum0: int = 0
	for id: String in IDS:
		sum0 += int(up0.get(id, 0))
	assert_eq(sum0, 0, "sem drops: nenhuma pilha (%s)" % up0)
	var r1: Dictionary = _match("misto", "medio", 300.0, TYPICAL_ACCURACY, 1)
	if r1.is_empty():
		return
	var up: Dictionary = r1["upgrades"] as Dictionary
	var times: Array = r1["upgrade_times"] as Array
	var total: int = 0
	for id: String in IDS:
		assert_true(up.has(id), "upgrades tem a chave %s" % id)
		total += int(up.get(id, 0))
	assert_gt(total, 0, "com drops o robo junta melhorias (chefes soltam garantido)")
	assert_eq(times.size(), total, "upgrade_times tem um tempo (s da partida) por pilha ganha")
	var prev: float = -1.0
	for t: Variant in times:
		assert_gte(float(t), prev, "upgrade_times em ordem")
		assert_lte(float(t), float(r1.get("seconds", 0.0)) + 0.1, "dentro da partida")
		prev = float(t)


# === curva de progressao =======================================================================

func test_2_curva_de_progressao_nao_fica_rapida() -> void:
	var minutes: float = 0.0
	var per_id: Dictionary = {}
	var early: int = 0
	var matches: int = 0
	for id: String in IDS:
		per_id[id] = 0
	for sub: String in SUBS:
		for s: int in SEEDS:
			var r: Dictionary = _match(sub, CURVE_LEVEL, float(TYPICAL_REACTION_MS[CURVE_LEVEL]), TYPICAL_ACCURACY, FIRST_SEED + s)
			if r.is_empty():
				return
			minutes += float(r.get("seconds", 0.0)) / 60.0
			matches += 1
			for id: String in IDS:
				per_id[id] = int(per_id[id]) + int((r["upgrades"] as Dictionary).get(id, 0))
			for t: Variant in r["upgrade_times"] as Array:
				if float(t) < FIRST_MINUTE_S:
					early += 1
	assert_gt(minutes, 0.0, "pre-condicao: minutos jogados")
	var total: int = 0
	for id: String in IDS:
		total += int(per_id[id])
	var per_min: float = float(total) / minutes
	var n5_mean: float = per_min * CURVE_MINUTES / 3.0
	var n1_mean: float = float(early) / float(matches) / 3.0
	var report: String = "%d melhorias em %.1f min (%.2f/min): %s; no 1o minuto %.2f por atributo" % [
		total, minutes, per_min, per_id, n1_mean]
	gut.p("D-157 curva: " + report)
	for id: String in IDS:
		var c: Array = _curve(id)
		if c.is_empty():
			return
		var cap: float = float(c[2])
		var at5: float = _bonus_of(c, n5_mean) / cap
		assert_between(at5, float(CURVE_AT_5_MIN[0]), float(CURVE_AT_5_MIN[1]),
			"%s: bonus esperado aos 5 min = %.0f%% do teto (faixa 35-80%%; %s)" % [id, at5 * 100.0, report])
		var each: float = _bonus_of(c, float(per_id[id]) / minutes * CURVE_MINUTES) / cap
		assert_between(each, float(CURVE_AT_5_MIN_EACH[0]), float(CURVE_AT_5_MIN_EACH[1]),
			"%s: pelas pilhas dele, %.0f%% do teto aos 5 min (faixa 25-90%%)" % [id, each * 100.0])
		var at1: float = _bonus_of(c, n1_mean) / cap
		assert_lte(at1, CURVE_FIRST_MINUTE_MAX, "%s: no 1o minuto no maximo 35%% do teto (veio %.0f%%)" % [id, at1 * 100.0])


# === faixas da D-136/D-147 com quedas ==========================================================

func test_3_robo_tipico_vence_o_proprio_nivel_na_faixa_com_quedas() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var table: PackedStringArray = PackedStringArray()
	for sub: String in SUBS:
		for level: String in LEVELS:
			var rate: float = _rate(sub, level, float(TYPICAL_REACTION_MS[level]), TYPICAL_ACCURACY, SEEDS)
			if rate < 0.0:
				return
			table.append("%s/%s %d%%" % [sub, level, roundi(rate * 100.0)])
			if rate < BAND_MIN - 0.001 or rate > BAND_MAX + 0.001:
				bad.append("%s/%s %d%%" % [sub, level, roundi(rate * 100.0)])
	gut.p("D-157 faixas com quedas: " + ", ".join(table))
	assert_true(bad.is_empty(), "D-136/D-147 com as quedas da D-157: robo tipico vence o proprio nivel em 35-90%%; fora: %s" % ", ".join(bad))


func test_3b_robo_de_um_nivel_nao_vence_o_de_cima_mais_que_o_proprio() -> void:
	var bad: PackedStringArray = PackedStringArray()
	for sub: String in SUBS:
		for i: int in LEVELS.size() - 1:
			var own: String = LEVELS[i]
			var above: String = LEVELS[i + 1]
			var r_own: float = _rate(sub, own, float(TYPICAL_REACTION_MS[own]), TYPICAL_ACCURACY, SEEDS)
			var r_up: float = _rate(sub, above, float(TYPICAL_REACTION_MS[own]), TYPICAL_ACCURACY, SEEDS)
			if r_own < 0.0 or r_up < 0.0:
				return
			if r_up > r_own + 0.001:
				bad.append("%s: robo %s vence %s %d%% > %d%% do proprio" % [sub, own, above, roundi(r_up * 100.0), roundi(r_own * 100.0)])
	assert_true(bad.is_empty(), "D-157 (complemento do gerente): robo de um nivel nao vence o de cima mais que o proprio; fora: %s" % "; ".join(bad))


func test_4_robo_perfeito_vence_o_expert_com_quedas() -> void:
	for sub: String in SUBS:
		var rate: float = _rate(sub, "expert", PERFECT_REACTION_MS, PERFECT_ACCURACY, PERFECT_SEEDS)
		if rate < 0.0:
			return
		assert_almost_eq(rate, 1.0, 0.001, "%s: robo perfeito vence o Expert com as quedas" % sub)


func test_zz_dentro_do_orcamento() -> void:
	if _runs == 0:
		pending("nenhuma partida rodou")
		return
	var mean: float = float(_wall_usec) / 1.0e6 / float(_runs)
	assert_lt(mean, MEAN_WALL_SECONDS_MAX, "media por partida com quedas %.2f s (< %.1f s)" % [mean, MEAN_WALL_SECONDS_MAX])
	assert_lt(float(_wall_usec) / 1.0e6, FILE_WALL_SECONDS_MAX, "arquivo inteiro < %.0f s" % FILE_WALL_SECONDS_MAX)
