extends "res://tests/_support/contract_test.gd"
## D-158 fase 2: balanceamento com a progressao ligada. O BalanceRunner com `leveling = true` joga com
## tudo da D-157 (`drops`: itens ligados e coleta automatica) mais a experiencia (`xp_auto_collect`: o
## robo nunca deixa orbe para tras, pior caso) e escolhe as cartas por uma regra fixa e deterministica
## (`BalanceRunner.pick_card`). Com isso:
## (1) a regra do robo e fixa e o resultado se repete com a mesma semente;
## (2) curva: o robo tipico do Medio (Misto, Range, Melee) sobe em media 8-12 niveis numa partida de
##     5 min (pedido do usuario: "ex. 8-12") e 1-5 no 1o minuto;
## (3) os bonus de velocidade, ataque e recarga (queda + tomo) nunca passam dos tetos da D-157;
## (4) faixas: robo tipico vence o proprio nivel em 35-90% (complemento da D-157 para a heroina que
##     fica mais forte na partida) nos 4 niveis x 3 submodos, o robo de um nivel nao vence o nivel acima
##     mais do que o proprio, e o perfeito vence o Expert.
## Sem progressao as suites atuais nao mudam (runner padrao com leveling = false).
## Contrato: tests/CONTRATO_progressao_d158_f2.md (§10).

const RUNNER: String = "res://src/sim/balance_runner.gd"
const PARAMS: String = "res://data/nivel_partida.tres"
const PICKUPS: String = "res://data/coletaveis_kiting.tres"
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
const IDS: PackedStringArray = ["velocidade", "ataque", "recarga"]
const CURVE_LEVEL: String = "medio"
const CURVE_MINUTES: float = 5.0
const UPS_AT_5_MIN: Array = [8.0, 12.0]
const FIRST_MINUTE_S: float = 60.0
const UPS_FIRST_MINUTE: Array = [1.0, 5.0]
const MEAN_WALL_SECONDS_MAX: float = 3.0
const FILE_WALL_SECONDS_MAX: float = 650.0
const RESULT_KEYS: PackedStringArray = ["level", "xp_total", "level_times", "picks", "upgrades"]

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
	if not need_method(r, "run_kiting") or not need_prop(r, "leveling"):
		return null
	r.set("leveling", true)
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
			fail_test("contrato D-158: o resultado do run_kiting traz '%s' (tem %s)" % [k, res.keys()])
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


## Subidas de nivel com `xp` de experiencia total pela curva dos dados.
func _ups_for(xp: float) -> int:
	var p: Resource = load(PARAMS) if ResourceLoader.exists(PARAMS) else null
	if p == null or not need_method(p, "xp_to_next"):
		return -1
	var ups: int = 0
	var left: float = xp
	while ups < 200:
		var need: float = float(p.call(&"xp_to_next", ups + 1))
		if left + 1.0e-6 < need:
			break
		left -= need
		ups += 1
	return ups


static func _card(kind: String, id: String, stat: String = "") -> Dictionary:
	var c: Dictionary = {"kind": kind, "id": id, "name": id}
	if stat != "":
		c["stat"] = stat
	return c


# === regra fixa do robo ========================================================================

func test_1_regra_fixa_de_escolha_do_robo() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	if not (&"pick_card" in s.get_script_method_list().map(func(d: Dictionary) -> StringName: return StringName(d["name"]))):
		fail_test("contrato D-158: static func pick_card(cards: Array) -> int no BalanceRunner")
		return
	var cases: Array = [
		[[_card("arma", "arco_longo"), _card("tomo", "vida"), _card("tomo", "ataque")], 2],
		[[_card("cura", "cura"), _card("arma", "besta_rapida"), _card("melhoria_arma", "jato_agua", "alcance")], 2],
		[[_card("tomo", "coleta"), _card("tomo", "experiencia"), _card("tomo", "vida")], 2],
		[[_card("tomo", "velocidade"), _card("melhoria_arma", "jato_agua", "cadencia"), _card("tomo", "dano")], 2],
		[[_card("tomo", "recarga"), _card("melhoria_arma", "jato_agua", "dano"), _card("tomo", "dano")], 1],
		[[_card("tomo", "recarga"), _card("tomo", "velocidade"), _card("tomo", "vida")], 1],
		[[_card("tomo", "vida"), _card("tomo", "vida"), _card("cura", "cura")], 0],
	]
	for c: Array in cases:
		var cards: Array = c[0] as Array
		var got: int = int(s.call(&"pick_card", cards))
		assert_eq(got, int(c[1]), "pick_card escolhe pela ordem fixa do contrato (%s)" % str(cards.map(
			func(x: Dictionary) -> String: return "%s:%s%s" % [x["kind"], x["id"], (":" + str(x["stat"])) if x.has("stat") else ""])))
		assert_eq(int(s.call(&"pick_card", cards)), got, "pick_card sem sorteio (mesma entrada, mesma saida)")


func test_2_runner_padrao_sem_progressao() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	var plain: Object = s.new()
	if not need_prop(plain, "leveling"):
		return
	assert_false(bool(plain.get("leveling")), "BalanceRunner.leveling comeca false (as suites atuais nao mudam)")
	var r0: Dictionary = plain.call(&"run_kiting", self, "medio", 300.0, TYPICAL_ACCURACY, 1, "misto") as Dictionary
	assert_eq(int(r0.get("level", -1)), 1, "sem progressao: nivel 1")
	assert_almost_eq(float(r0.get("xp_total", -1.0)), 0.0, 1.0e-6, "sem progressao: sem experiencia")
	assert_eq((r0.get("picks", [1]) as Array).size(), 0, "sem progressao: sem escolhas")


func test_3_mesma_semente_mesmo_resultado() -> void:
	var a: Dictionary = _match("misto", CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, 1)
	if a.is_empty():
		return
	var r: Object = _runner()
	var b: Dictionary = r.call(&"run_kiting", self, CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, 1, "misto") as Dictionary
	_runs += 1
	for k: String in ["won", "phase", "seconds", "level", "picks", "upgrades"]:
		assert_eq(b.get(k), a.get(k), "deterministico: '%s' igual com a mesma semente" % k)
	assert_gt((a["picks"] as Array).size(), 0, "o robo escolheu cartas")
	assert_gte((a["picks"] as Array).size(), int(a["level"]) - 1, "ao menos uma escolha por subida (mais as do chefe)")
	assert_eq((a["level_times"] as Array).size(), int(a["level"]) - 1, "level_times: um tempo por subida")


# === curva de niveis ===========================================================================

func test_4_curva_de_niveis_do_robo_tipico_do_medio() -> void:
	var ups5: Array[float] = []
	var first: Array[float] = []
	for sub: String in SUBS:
		for s: int in SEEDS:
			var r: Dictionary = _match(sub, CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, FIRST_SEED + s)
			if r.is_empty():
				return
			var sec: float = maxf(float(r.get("seconds", 0.0)), 1.0)
			var xp5: float = float(r["xp_total"]) / (sec / 60.0) * CURVE_MINUTES
			ups5.append(float(_ups_for(xp5)))
			if sec >= FIRST_MINUTE_S:
				var n: int = 0
				for t: Variant in r["level_times"] as Array:
					if float(t) < FIRST_MINUTE_S:
						n += 1
				first.append(float(n))
	var mean5: float = 0.0
	for v: float in ups5:
		mean5 += v
	mean5 /= maxf(float(ups5.size()), 1.0)
	assert_between(mean5, float(UPS_AT_5_MIN[0]), float(UPS_AT_5_MIN[1]),
		"subidas esperadas em 5 min (media de %d partidas do Medio): %.1f" % [ups5.size(), mean5])
	if not first.is_empty():
		var m1: float = 0.0
		for v: float in first:
			m1 += v
		m1 /= float(first.size())
		assert_between(m1, float(UPS_FIRST_MINUTE[0]), float(UPS_FIRST_MINUTE[1]),
			"subidas no 1o minuto (media): %.1f" % m1)


func test_5_bonus_das_tres_melhorias_dentro_dos_tetos_da_d157() -> void:
	var set_res: Resource = load(PICKUPS)
	for sub: String in SUBS:
		for s: int in SEEDS:
			var r: Dictionary = _match(sub, CURVE_LEVEL, 300.0, TYPICAL_ACCURACY, FIRST_SEED + s)
			if r.is_empty():
				return
			var up: Dictionary = r["upgrades"] as Dictionary
			for id: String in IDS:
				var it: Resource = set_res.call(&"get_item", id) as Resource
				var n: int = int(up.get(id, 0))
				var bonus: float = float(it.call(&"bonus_for", n))
				assert_lte(bonus, float(it.get("stack_cap")) + 1.0e-6, "%s %d: %s (queda + tomo) <= teto" % [sub, s, id])


# === faixas ====================================================================================

func test_6_robo_tipico_vence_o_proprio_nivel_na_faixa() -> void:
	for sub: String in SUBS:
		for level: String in LEVELS:
			var rate: float = _rate(sub, level, float(TYPICAL_REACTION_MS[level]), TYPICAL_ACCURACY, SEEDS)
			if rate < 0.0:
				return
			assert_between(rate, BAND_MIN, BAND_MAX,
				"%s %s com progressao: robo tipico vence o proprio nivel em 35-90%% (%d%%)" % [sub, level, roundi(rate * 100.0)])


func test_7_nivel_acima_nao_e_mais_facil() -> void:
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


func test_8_robo_perfeito_vence_o_expert() -> void:
	for sub: String in SUBS:
		var rate: float = _rate(sub, "expert", PERFECT_REACTION_MS, PERFECT_ACCURACY, PERFECT_SEEDS)
		if rate < 0.0:
			return
		assert_eq(rate, 1.0, "%s: robo perfeito vence o Expert com progressao" % sub)


func test_9_orcamento_de_tempo() -> void:
	if _runs == 0:
		fail_test("nenhuma partida rodou (contrato D-158 ausente)")
		return
	var total: float = float(_wall_usec) / 1.0e6
	assert_lte(total / float(_runs), MEAN_WALL_SECONDS_MAX, "media <= 3,0 s por partida (D-147): %.2f s" % (total / float(_runs)))
	assert_lte(total, FILE_WALL_SECONDS_MAX, "arquivo < 650 s (%.0f s em %d partidas)" % [total, _runs])
