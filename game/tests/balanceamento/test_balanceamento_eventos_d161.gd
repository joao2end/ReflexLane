extends "res://tests/_support/contract_test.gd"
## D-161: balanceamento com os eventos ligados. O BalanceRunner com `events = true` joga com tudo da
## fase 3 da D-158 (`loot`: quedas, experiencia e cartas pela regra fixa, ouro, itens e baus) mais os
## eventos de mapa, usados pela regra fixa do modo (`events_auto`: cada evento sorteado e ativado
## sozinho, na ordem do sorteio, a partir de auto_first_s e a cada auto_gap_s do relogio, sem andar;
## o mercador so a noite, comprando o que o ouro paga) e a lua cheia sorteada pela semente. Com isso:
## (1) sem `events` nada muda e o resultado traz os campos novos vazios;
## (2) mesma semente, mesmo resultado;
## (3) cada partida sorteia 4-6 eventos e o robo usa eventos de verdade;
## (4) faixas da progressao: robo tipico vence o proprio nivel em 35-90% nos 4 niveis x 3 submodos,
##     o nivel acima nao e mais facil e o perfeito vence o Expert.
## Contrato: tests/CONTRATO_eventos_d161.md (§9).

const E := preload("res://tests/_support/eventos_d161.gd")
const RUNNER: String = "res://src/sim/balance_runner.gd"
const SUBS: PackedStringArray = ["misto", "range", "melee"]
const LEVELS: PackedStringArray = ["facil", "medio", "dificil", "expert"]
const TYPICAL_REACTION_MS: Dictionary = {"facil": 400.0, "medio": 300.0, "dificil": 200.0, "expert": 140.0}
const TYPICAL_ACCURACY: float = 0.9
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
const BAND_MIN: float = 0.35
const BAND_MAX: float = 0.9
const SEEDS: int = 8
const PERFECT_SEEDS: int = 2
const FIRST_SEED: int = 1
const CURVE_LEVEL: String = "medio"
const MIN_USED_MEAN: float = 2.0
const MEAN_WALL_SECONDS_MAX: float = 3.0
const FILE_WALL_SECONDS_MAX: float = 650.0
const RESULT_KEYS: PackedStringArray = ["events_drawn", "events", "event_times", "items", "gold_total", "level", "picks"]

static var _cache: Dictionary = {}
static var _wall_usec: int = 0
static var _runs: int = 0


func _script() -> GDScript:
	return need_script(RUNNER)


func _runner() -> Object:
	var s: GDScript = _script()
	if s == null:
		return null
	var r: Object = s.new()
	if not need_method(r, "run_kiting") or not need_prop(r, "events"):
		return null
	r.set("events", true)
	return r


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
	for k: String in RESULT_KEYS:
		if not res.has(k):
			fail_test("contrato D-161: o resultado do run_kiting traz '%s' (tem %s)" % [k, res.keys()])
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


# === ligado so quando pedido ===================================================================

func test_1_runner_padrao_sem_eventos() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	var plain: Object = s.new()
	if not need_prop(plain, "events"):
		return
	assert_false(bool(plain.get("events")), "BalanceRunner.events comeca false (as suites atuais nao mudam)")
	var r0: Dictionary = plain.call(&"run_kiting", self, "medio", 300.0, TYPICAL_ACCURACY, 1, "misto") as Dictionary
	assert_eq((r0.get("events_drawn", [1]) as Array).size(), 0, "sem eventos: nada sorteado")
	assert_eq((r0.get("events", [1]) as Array).size(), 0, "sem eventos: nada usado")
	assert_eq((r0.get("event_times", [1]) as Array).size(), 0, "sem eventos: sem tempos")
	# Com os itens mas sem eventos: o mesmo resultado de antes (a fase 3 sozinha).
	if "loot" in plain:
		var a: Object = s.new()
		a.set("loot", true)
		var b: Object = s.new()
		b.set("loot", true)
		b.set("events", false)
		var ra: Dictionary = a.call(&"run_kiting", self, "medio", 300.0, TYPICAL_ACCURACY, 2, "misto") as Dictionary
		var rb: Dictionary = b.call(&"run_kiting", self, "medio", 300.0, TYPICAL_ACCURACY, 2, "misto") as Dictionary
		for k: String in ["won", "phase", "seconds", "items", "gold_total", "picks"]:
			assert_eq(rb.get(k), ra.get(k), "events = false nao muda '%s'" % k)


func test_2_mesma_semente_mesmo_resultado() -> void:
	var a: Dictionary = _match("misto", CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, 1)
	if a.is_empty():
		return
	var r: Object = _runner()
	var b: Dictionary = r.call(&"run_kiting", self, CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, 1, "misto") as Dictionary
	for k: String in ["won", "phase", "seconds", "level", "picks", "items", "gold_total", "events_drawn", "events", "event_times"]:
		assert_eq(b.get(k), a.get(k), "deterministico: '%s' igual com a mesma semente" % k)


func test_3_sorteio_e_uso_dos_eventos_pelo_robo() -> void:
	var used: Array[float] = []
	for sub: String in SUBS:
		for s: int in SEEDS:
			var r: Dictionary = _match(sub, CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, FIRST_SEED + s)
			if r.is_empty():
				return
			var drawn: Array = r["events_drawn"] as Array
			var ev: Array = r["events"] as Array
			var times: Array = r["event_times"] as Array
			assert_between(drawn.size(), 4, 6, "%s %d: 4-6 eventos sorteados" % [sub, s])
			assert_eq(times.size(), ev.size(), "%s %d: um tempo por evento usado" % [sub, s])
			var j: int = 0
			for k: Variant in ev:
				assert_true(str(k) in E.MAP_KINDS, "%s %d: evento conhecido (%s)" % [sub, s, k])
				while j < drawn.size() and str(drawn[j]) != str(k):
					j += 1
				assert_lt(j, drawn.size(), "%s %d: usados na ordem do sorteio (%s em %s)" % [sub, s, ev, drawn])
				j += 1
			for i: int in range(1, times.size()):
				assert_gte(float(times[i]), float(times[i - 1]), "%s %d: tempos em ordem" % [sub, s])
			used.append(float(ev.size()))
	var mean: float = 0.0
	for u: float in used:
		mean += u
	mean /= maxf(float(used.size()), 1.0)
	assert_gte(mean, MIN_USED_MEAN, "o robo do Medio usa em media >= %.0f eventos por partida (%.1f)" % [MIN_USED_MEAN, mean])


# === faixas ====================================================================================

func test_4_robo_tipico_vence_o_proprio_nivel_na_faixa() -> void:
	for sub: String in SUBS:
		for level: String in LEVELS:
			var rate: float = _rate(sub, level, float(TYPICAL_REACTION_MS[level]), TYPICAL_ACCURACY, SEEDS)
			if rate < 0.0:
				return
			assert_between(rate, BAND_MIN, BAND_MAX,
				"%s %s com eventos: robo tipico vence o proprio nivel em 35-90%% (%d%%)" % [sub, level, roundi(rate * 100.0)])


func test_5_nivel_acima_nao_e_mais_facil() -> void:
	for sub: String in SUBS:
		for i: int in LEVELS.size() - 1:
			var level: String = LEVELS[i]
			var ms: float = float(TYPICAL_REACTION_MS[level])
			var own: float = _rate(sub, level, ms, TYPICAL_ACCURACY, SEEDS)
			var up: float = _rate(sub, LEVELS[i + 1], ms, TYPICAL_ACCURACY, SEEDS)
			if own < 0.0 or up < 0.0:
				return
			assert_lte(up, own, "%s com eventos: robo do %s nao vence o %s mais que o proprio (%d%% vs %d%%)" % [
				sub, level, LEVELS[i + 1], roundi(up * 100.0), roundi(own * 100.0)])


func test_6_robo_perfeito_vence_o_expert() -> void:
	for sub: String in SUBS:
		var rate: float = _rate(sub, "expert", PERFECT_REACTION_MS, PERFECT_ACCURACY, PERFECT_SEEDS)
		if rate < 0.0:
			return
		assert_eq(rate, 1.0, "%s: robo perfeito vence o Expert com eventos" % sub)


func test_7_orcamento_de_tempo() -> void:
	if _runs == 0:
		fail_test("nenhuma partida rodou (contrato D-161 ausente)")
		return
	var total: float = float(_wall_usec) / 1.0e6
	assert_lte(total / float(_runs), MEAN_WALL_SECONDS_MAX, "media <= 3,0 s por partida (D-147): %.2f s" % (total / float(_runs)))
	assert_lte(total, FILE_WALL_SECONDS_MAX, "arquivo < 650 s (%.0f s em %d partidas)" % [total, _runs])
