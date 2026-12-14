extends "res://tests/_support/projeteis_d110.gd"
## D-110 (refina D-109 e D-095): so no Reflexo com a estrada "auto" e as levas ligadas, os
## projeteis/perigos lancados seguem uma progressao propria por leva: comecam na 3a leva com UM
## tipo so; cada tipo novo estreia sozinho numa leva mais adiante; a mistura cresce por uma curva
## em dados; no maximo N no ar ao mesmo tempo e intervalo minimo entre disparos (dados por degrau);
## nunca dois do mesmo tipo juntos; nada no respiro; nunca no mesmo lugar e momento de um
## obstaculo novo (D-088); sempre ha rota livre (robo de escape); os disparos continuam na batida
## (D-080); deterministico com a seed; sem alocacao por quadro (D-002).
## Contrato: tests/CONTRATO_projeteis_d110.md. Medida do comportamento de hoje: no contrato.

const NO_STACK_SLACK: float = 0.02
## Folga do robo de escape (simples, zonas conservadoras): projeteis que ele pode tomar por leva.
const BOT_HITS_PER_WAVE: int = 2
## Determinismo: tolerancia (m) de de/para dos projeteis entre duas partidas iguais.
const POS_TOL: float = 0.15


# --- apoio ---------------------------------------------------------------------------

## Confere todas as regras da D-110 no log da partida que acabou de rodar (com o robo).
## `first` = primeira leva com perigos; `level0`/`debuted0` = chave hazard_start; `last_full` =
## ultima leva que rodou inteira; `br` = resultado de bot_run.
func check_run(tag: String, m: Node, first: int, level0: int, debuted0: int, last_full: int, br: Dictionary) -> void:
	var plan: Dictionary = expected_plan(first, level0, debuted0)
	var ls: Array[Dictionary] = launches()
	var w_first: int = wave_frame(first)
	assert_gt(w_first, 0, "%s: chegou a leva %d" % [tag, first])
	## Plano no log (campos novos do reflexo/wave).
	for e: Dictionary in wave_events():
		var d: Dictionary = data_of(e)
		var n: int = int(d.get("wave", 0))
		if not plan.has(n):
			continue
		var want: Dictionary = plan[n]
		var miss: Array[String] = []
		for k: String in HAZ_LOG_KEYS:
			if not d.has(k):
				miss.append(k)
		if not miss.is_empty():
			assert_true(false, "%s: log wave %d sem %s (contrato D-110)" % [tag, n, ", ".join(miss)])
			continue
		assert_eq(int(d["hazard_level"]), int(want["level"]), "%s: leva %d degrau dos projeteis" % [tag, n])
		assert_eq(str(d["hazard_new"]), str(want["new"]), "%s: leva %d estreia de projetil" % [tag, n])
		var logged: PackedStringArray = PackedStringArray(d["hazard_types"])
		logged.sort()
		var pool: PackedStringArray = (want["pool"] as PackedStringArray).duplicate()
		pool.sort()
		assert_eq(logged, pool, "%s: leva %d tipos liberados" % [tag, n])
		assert_eq(int(d["hazard_mix"]), int(want["mix"]), "%s: leva %d tipos que podem se misturar" % [tag, n])
		assert_eq(int(d["max_in_air"]), int(want["in_air"]), "%s: leva %d maximo no ar" % [tag, n])
		assert_almost_eq(float(d["min_interval"]), float(want["interval"]), 0.001, "%s: leva %d intervalo minimo" % [tag, n])
	## Lancamentos contra o plano.
	var per_wave: Dictionary = {}
	var bad: Array[String] = []
	var prev: Dictionary = {}
	var last_of_type: Dictionary = {}
	for i: int in ls.size():
		var l: Dictionary = ls[i]
		var n: int = int(l["wave"])
		var f: int = int(l["frame"])
		if n < first or bool(l["breather"]):
			bad.append("%s q%d fora de leva com perigos (leva %d, respiro %s)" % [l["type"], f, n, l["breather"]])
			continue
		var want: Dictionary = plan.get(n, {}) as Dictionary
		if want.is_empty():
			continue
		if not per_wave.has(n):
			per_wave[n] = []
		(per_wave[n] as Array).append(str(l["type"]))
		if not (want["pool"] as PackedStringArray).has(str(l["type"])):
			bad.append("leva %d: %s nao liberado (%s)" % [n, l["type"], ",".join(want["pool"] as PackedStringArray)])
		var air: int = in_air_at(ls, i)
		if air > int(want["in_air"]):
			bad.append("leva %d q%d: %d no ar (max %d)" % [n, f, air, int(want["in_air"])])
		var min_f: int = frames_of(float(want["interval"])) - 1
		if not prev.is_empty() and f - int(prev["frame"]) < min_f:
			bad.append("leva %d q%d: %s %d quadros depois de %s (min %d)" % [n, f, l["type"], f - int(prev["frame"]), prev["type"], min_f])
		if last_of_type.has(str(l["type"])) and f - int(last_of_type[str(l["type"])]) < min_f:
			bad.append("leva %d q%d: dois %s juntos (%d quadros)" % [n, f, l["type"], f - int(last_of_type[str(l["type"])])])
		var ge: float = grid_err(m, float(l["t"]))
		if is_nan(ge) or ge > dt() + 0.0001:
			bad.append("leva %d q%d: fora da batida (%.3f s)" % [n, f, ge])
		prev = l
		last_of_type[str(l["type"])] = f
	assert_true(bad.is_empty(), "%s: D-110: %d problemas: %s" % [tag, bad.size(), "; ".join(bad.slice(0, 12))])
	## Mistura por leva e quantidade minima de disparos.
	var mixed_seen: bool = false
	var mix_possible: bool = false
	for n: int in range(first, last_full + 1):
		var want: Dictionary = plan.get(n, {}) as Dictionary
		if want.is_empty():
			continue
		var used: Dictionary = {}
		for t: String in per_wave.get(n, []):
			used[t] = true
		assert_lte(used.size(), int(want["mix"]), "%s: leva %d mistura %d tipos (max %d: %s)" % [tag, n, used.size(), int(want["mix"]), ",".join(used.keys())])
		if str(want["new"]) != "":
			assert_true(used.size() <= 1 and (used.is_empty() or used.has(str(want["new"]))),
				"%s: leva %d e a estreia de %s: so ele (%s)" % [tag, n, want["new"], ",".join(used.keys())])
		assert_gte((per_wave.get(n, []) as Array).size(), 2, "%s: leva %d com perigos tem disparos (>= 2)" % [tag, n])
		if int(want["mix"]) >= 2 and (per_wave.get(n, []) as Array).size() >= 3:
			mix_possible = true
			if used.size() >= 2:
				mixed_seen = true
	if mix_possible:
		assert_true(mixed_seen, "%s: com mistura liberada alguma leva mistura >= 2 tipos" % tag)
	## Sem empilhar com obstaculo novo (D-088 item 5), com as levas.
	var tt: float = g("no_stack_seconds")
	var arr: Array[Dictionary] = []
	for a: Dictionary in br["arrivals"] as Array:
		if str(a["type"]) != "rampa":
			arr.append(a)
	var stack: Array[String] = []
	for e: Dictionary in events("warn"):
		var wd: Dictionary = data_of(e)
		if not wd.has("aim") or not wd.has("t"):
			stack.append("warn %d sem aim/t" % int(wd.get("id", -1)))
			continue
		var t0: float = float(wd["t"]) - tt - NO_STACK_SLACK
		var t1: float = float(wd["t"]) + float(wd.get("warn_s", 0.0)) + tt + NO_STACK_SLACK
		var lane: int = lane_index(m, cross_of(m, arr_v2(wd["aim"])))
		for a: Dictionary in arr:
			if float(a["t"]) > t0 and float(a["t"]) < t1 and lanes_mask(m, a["cspan"] as Vector2) & (1 << lane) != 0:
				stack.append("%s na faixa %d com %s %d chegando em %.2f" % [wd.get("type"), lane, a["type"], a["id"], a["t"]])
	assert_true(stack.is_empty(), "%s: D-088/D-110 sem empilhar: %s" % [tag, "; ".join(stack.slice(0, 6))])
	## Rota livre (robo de escape).
	assert_eq(int(br["blocked"]), 0, "%s: D-110 sempre ha rota livre dos perigos no ar (%s)" % [tag, ", ".join(br["blocked_at"] as Array)])
	for n: int in range(first, last_full + 1):
		var f0: int = wave_frame(n)
		var f1: int = breather_frame(n + 1)
		if f0 < 0 or f1 < 0:
			continue
		assert_lte(hazard_hits_between(f0, f1 + frames_of(wv("breather_seconds"))), BOT_HITS_PER_WAVE,
			"%s: robo de escape (reacao de %d ms) toma no maximo %d projeteis na leva %d" % [tag, int(reaction(str(m.call(&"get_elo"))) * 1000.0), BOT_HITS_PER_WAVE, n])


## Partida com levas e perigos, robo de escape ate o fim da leva `last`.
func play(elo: String, seed_v: int, last: int, extra: Dictionary = {}, use_bot: bool = true) -> Array:
	Log.clear_buffer()
	var cfg: Dictionary = {"elo": elo, "seed": seed_v}
	cfg.merge(extra, true)
	var m: Node = await haz_mode(cfg)
	if m == null:
		return []
	var ws: int = int(extra.get("wave_start", 1))
	var br: Dictionary = await bot_run(m, elo, frames_of(seconds_to_wave_end(last, ws) - 0.5), use_bot)
	return [m, br]


# =============================================================================
# Dados
# =============================================================================

func test_d110_dados_dos_projeteis() -> void:
	var w: Resource = waves()
	if w == null:
		return
	for f: String in HAZ_FIELDS:
		if not need_prop(w, f):
			return
	assert_eq(int(w.get("hazard_first_wave")), 2, "D-113 (4) (antes D-110: 3a leva): projeteis a partir do 2o trecho")
	var types: PackedStringArray = Perigos.registered_types()
	var order: PackedStringArray = PackedStringArray(w.get("hazard_order"))
	assert_gte(order.size(), 2, "hazard_order tem a ordem de estreia (>= 2 tipos)")
	var seen: Dictionary = {}
	for t: String in order:
		assert_true(types.has(t), "hazard_order: '%s' e um tipo de ReflexoSkill.TYPES" % t)
		assert_false(seen.has(t), "hazard_order: '%s' repetido" % t)
		seen[t] = true
	assert_gte(int(w.get("hazard_debut_every")), 2, "D-110: tipo novo pelo menos uma leva inteira depois da estreia anterior (debut_every >= 2)")
	var st: Array = w.get("hazard_steps") as Array
	assert_gte(st.size(), 4, "hazard_steps: curva com >= 4 degraus")
	var keys_ok: bool = true
	for v: Variant in st:
		var d: Dictionary = v as Dictionary
		if d == null:
			keys_ok = false
			continue
		for k: String in HAZ_STEP_KEYS:
			if not d.has(k):
				keys_ok = false
	assert_true(keys_ok, "cada degrau de hazard_steps e um Dictionary com %s" % ", ".join(HAZ_STEP_KEYS))
	if not keys_ok or st.size() < 2:
		return
	var s0: Dictionary = st[0]
	assert_eq(int(s0["max_hazards_in_air"]), 1, "D-110: 1 projetil no ar na primeira leva com projeteis")
	assert_eq(int(s0["hazard_mix"]), 1, "D-110: um tipo so no comeco")
	assert_between(float(s0["min_launch_interval"]), INTERVAL_FIRST_MIN, INTERVAL_FIRST_MAX, "D-110: intervalo minimo ~1,2 s no comeco")
	for i: int in st.size():
		var d: Dictionary = st[i]
		assert_between(int(d["max_hazards_in_air"]), 1, IN_AIR_CEIL, "degrau %d: no ar entre 1 e o teto %d" % [i, IN_AIR_CEIL])
		assert_gte(float(d["min_launch_interval"]), INTERVAL_FLOOR - 0.0001, "degrau %d: intervalo nunca abaixo de ~0,6 s" % i)
		assert_between(int(d["hazard_mix"]), 1, order.size(), "degrau %d: mistura entre 1 e os tipos da ordem" % i)
		if i == 0:
			continue
		var p: Dictionary = st[i - 1]
		assert_between(int(d["max_hazards_in_air"]) - int(p["max_hazards_in_air"]), 0, 1, "degrau %d: no ar nunca cai e sobe devagar (+1 no maximo)" % i)
		assert_between(int(d["hazard_mix"]) - int(p["hazard_mix"]), 0, 1, "degrau %d: mistura nunca cai e sobe aos poucos (+1 no maximo)" % i)
		assert_lte(float(d["min_launch_interval"]), float(p["min_launch_interval"]) + 0.0001, "degrau %d: intervalo nunca aumenta" % i)
	var last: Dictionary = st[st.size() - 1]
	assert_gte(int(last["max_hazards_in_air"]), 2, "a curva chega a mais de 1 no ar")
	assert_gte(int(last["hazard_mix"]), 2, "a curva chega a misturar tipos")
	assert_lt(float(last["min_launch_interval"]), float(s0["min_launch_interval"]), "o intervalo encurta ao longo da curva")


# =============================================================================
# Progressao natural (pedido do usuario)
# =============================================================================

## Retirado pela D-113 (projeteis desenhados pela posicao dela na pista; regras em tests/reflexo/test_d113_pista.gd): test_d110_primeira_leva_com_projeteis_tem_um_tipo_e_um_no_ar


## Retirado pela D-113 (projeteis desenhados pela posicao dela na pista; regras em tests/reflexo/test_d113_pista.gd): test_d110_progressao_e_limites_por_leva_ouro


## Retirado pela D-113 (projeteis desenhados pela posicao dela na pista; regras em tests/reflexo/test_d113_pista.gd): test_d110_progressao_e_limites_por_leva_desafiante


# =============================================================================
# Pior degrau: rota livre e limites
# =============================================================================

## Retirado pela D-113 (projeteis desenhados pela posicao dela na pista; regras em tests/reflexo/test_d113_pista.gd): test_d110_rota_livre_no_degrau_mais_alto


# =============================================================================
# Determinismo e desempenho
# =============================================================================

## Retirado pela D-113 (projeteis desenhados pela posicao dela na pista; regras em tests/reflexo/test_d113_pista.gd): test_d110_deterministico_com_seed


## Retirado pela D-113 (projeteis desenhados pela posicao dela na pista; regras em tests/reflexo/test_d113_pista.gd): test_d110_projeteis_nao_alocam_por_quadro

