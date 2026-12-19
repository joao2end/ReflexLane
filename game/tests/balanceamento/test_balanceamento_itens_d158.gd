extends "res://tests/_support/contract_test.gd"
## D-158 fase 3: balanceamento com os itens ligados. O BalanceRunner com `loot = true` joga com tudo da
## fase 2 (`leveling`: quedas da D-157, experiencia e cartas pela regra fixa) mais o ouro, os itens e os
## baus, no pior caso: todos os itens liberados, coleta automatica de moedas e itens, baus gratis
## abertos na hora e baus pagos abertos sempre que o ouro paga (`loot_auto_open`; o robo nao anda ate
## eles). A pressao dos inimigos (get_pressure) conta os itens. Com isso:
## (1) sem `loot` nada muda e o resultado traz os campos novos zerados;
## (2) mesma semente, mesmo resultado;
## (3) curva: robo tipico do Medio ganha em media 4-10 itens e 50-200 de ouro por 5 min, 1-5 baus pagos,
##     e no maximo 2 itens no 1o minuto;
## (4) os bonus dos itens nunca passam dos tetos;
## (5) faixas: robo tipico vence o proprio nivel em 35-90% nos 4 niveis x 3 submodos, o nivel acima nao
##     e mais facil e o perfeito vence o Expert.
## Contrato: tests/CONTRATO_progressao_d158_f3.md (§10).

const I := preload("res://tests/_support/itens_d158.gd")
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
const CURVE_MINUTES: float = 5.0
const ITEMS_AT_5_MIN: Array = [4.0, 10.0]
const GOLD_AT_5_MIN: Array = [50.0, 200.0]
const CHESTS_AT_5_MIN: Array = [1.0, 5.0]
const FIRST_MINUTE_S: float = 60.0
const ITEMS_FIRST_MINUTE_MAX: float = 2.0
const MEAN_WALL_SECONDS_MAX: float = 3.0
const FILE_WALL_SECONDS_MAX: float = 650.0
const RESULT_KEYS: PackedStringArray = ["gold_total", "items", "item_times", "chests_opened", "item_bonus", "level", "picks"]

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
	if not need_method(r, "run_kiting") or not need_prop(r, "loot"):
		return null
	r.set("loot", true)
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
			fail_test("contrato D-158 f3: o resultado do run_kiting traz '%s' (tem %s)" % [k, res.keys()])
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


static func _mean(a: Array[float]) -> float:
	var s: float = 0.0
	for v: float in a:
		s += v
	return s / maxf(float(a.size()), 1.0)


# === ligado so quando pedido ===================================================================

func test_1_runner_padrao_sem_itens() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	var plain: Object = s.new()
	if not need_prop(plain, "loot"):
		return
	assert_false(bool(plain.get("loot")), "BalanceRunner.loot comeca false (as suites atuais nao mudam)")
	var r0: Dictionary = plain.call(&"run_kiting", self, "medio", 300.0, TYPICAL_ACCURACY, 1, "misto") as Dictionary
	assert_almost_eq(float(r0.get("gold_total", -1.0)), 0.0, 1.0e-6, "sem itens: sem ouro")
	assert_eq((r0.get("items", [1]) as Array).size(), 0, "sem itens: nenhum item")
	assert_eq(int(r0.get("chests_opened", -1)), 0, "sem itens: nenhum bau")


func test_2_mesma_semente_mesmo_resultado() -> void:
	var a: Dictionary = _match("misto", CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, 1)
	if a.is_empty():
		return
	var r: Object = _runner()
	var b: Dictionary = r.call(&"run_kiting", self, CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, 1, "misto") as Dictionary
	for k: String in ["won", "phase", "seconds", "level", "picks", "items", "gold_total", "chests_opened"]:
		assert_eq(b.get(k), a.get(k), "deterministico: '%s' igual com a mesma semente" % k)
	assert_gt((a["items"] as Array).size(), 0, "o robo ganhou itens")
	assert_eq((a["item_times"] as Array).size(), (a["items"] as Array).size(), "item_times: um tempo por item")


# === curva =====================================================================================

func test_3_curva_de_itens_e_ouro_do_robo_tipico_do_medio() -> void:
	var items5: Array[float] = []
	var gold5: Array[float] = []
	var chests5: Array[float] = []
	var first: Array[float] = []
	for sub: String in SUBS:
		for s: int in SEEDS:
			var r: Dictionary = _match(sub, CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, FIRST_SEED + s)
			if r.is_empty():
				return
			var mins: float = maxf(float(r.get("seconds", 0.0)), 1.0) / 60.0
			items5.append(float((r["items"] as Array).size()) / mins * CURVE_MINUTES)
			gold5.append(float(r["gold_total"]) / mins * CURVE_MINUTES)
			chests5.append(float(r["chests_opened"]) / mins * CURVE_MINUTES)
			if float(r.get("seconds", 0.0)) >= FIRST_MINUTE_S:
				var n: int = 0
				for t: Variant in r["item_times"] as Array:
					if float(t) < FIRST_MINUTE_S:
						n += 1
				first.append(float(n))
	assert_between(_mean(items5), float(ITEMS_AT_5_MIN[0]), float(ITEMS_AT_5_MIN[1]),
		"itens por 5 min (media de %d partidas do Medio): %.1f" % [items5.size(), _mean(items5)])
	assert_between(_mean(gold5), float(GOLD_AT_5_MIN[0]), float(GOLD_AT_5_MIN[1]), "ouro por 5 min: %.0f" % _mean(gold5))
	assert_between(_mean(chests5), float(CHESTS_AT_5_MIN[0]), float(CHESTS_AT_5_MIN[1]), "baus pagos por 5 min: %.1f" % _mean(chests5))
	if not first.is_empty():
		assert_lte(_mean(first), ITEMS_FIRST_MINUTE_MAX, "itens no 1o minuto (media): %.1f" % _mean(first))


func test_4_bonus_dos_itens_dentro_dos_tetos() -> void:
	var p: Resource = load(I.PARAMS) if ResourceLoader.exists(I.PARAMS) else null
	if p == null:
		fail_test("contrato D-158 f3: falta %s" % I.PARAMS)
		return
	var caps: Dictionary = p.get("stat_caps") as Dictionary
	for sub: String in SUBS:
		for s: int in SEEDS:
			var r: Dictionary = _match(sub, CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, FIRST_SEED + s)
			if r.is_empty():
				return
			var b: Dictionary = r["item_bonus"] as Dictionary
			for st: Variant in b:
				assert_lte(float(b[st]), float(caps.get(st, 0.0)) + 1.0e-6, "%s %d: %s <= teto" % [sub, s, st])


# === faixas ====================================================================================

func test_5_robo_tipico_vence_o_proprio_nivel_na_faixa() -> void:
	for sub: String in SUBS:
		for level: String in LEVELS:
			var rate: float = _rate(sub, level, float(TYPICAL_REACTION_MS[level]), TYPICAL_ACCURACY, SEEDS)
			if rate < 0.0:
				return
			assert_between(rate, BAND_MIN, BAND_MAX,
				"%s %s com itens: robo tipico vence o proprio nivel em 35-90%% (%d%%)" % [sub, level, roundi(rate * 100.0)])


func test_6_nivel_acima_nao_e_mais_facil() -> void:
	for sub: String in SUBS:
		for i: int in LEVELS.size() - 1:
			var level: String = LEVELS[i]
			var ms: float = float(TYPICAL_REACTION_MS[level])
			var own: float = _rate(sub, level, ms, TYPICAL_ACCURACY, SEEDS)
			var up: float = _rate(sub, LEVELS[i + 1], ms, TYPICAL_ACCURACY, SEEDS)
			if own < 0.0 or up < 0.0:
				return
			assert_lte(up, own, "%s: robo do %s nao vence o %s mais que o proprio (%d%% vs %d%%)" % [
				sub, level, LEVELS[i + 1], roundi(up * 100.0), roundi(own * 100.0)])


func test_7_robo_perfeito_vence_o_expert() -> void:
	for sub: String in SUBS:
		var rate: float = _rate(sub, "expert", PERFECT_REACTION_MS, PERFECT_ACCURACY, PERFECT_SEEDS)
		if rate < 0.0:
			return
		assert_eq(rate, 1.0, "%s: robo perfeito vence o Expert com itens" % sub)


func test_8_orcamento_de_tempo() -> void:
	if _runs == 0:
		fail_test("nenhuma partida rodou (contrato D-158 f3 ausente)")
		return
	var total: float = float(_wall_usec) / 1.0e6
	assert_lte(total / float(_runs), MEAN_WALL_SECONDS_MAX, "media <= 3,0 s por partida (D-147): %.2f s" % (total / float(_runs)))
	assert_lte(total, FILE_WALL_SECONDS_MAX, "arquivo < 650 s (%.0f s em %d partidas)" % [total, _runs])
