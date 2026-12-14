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
	assert_eq(int(w.get("hazard_first_wave")), 3, "D-110: projeteis a partir da 3a leva")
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

func test_d110_primeira_leva_com_projeteis_tem_um_tipo_e_um_no_ar() -> void:
	## O bug: na leva 3 vinham todos os tipos de uma vez (13 no ar, um a cada 0,1 s). Agora a
	## leva 3 tem so hazard_order[0], um por vez, a >= min_launch_interval um do outro.
	var r: Array = await play("ferro", 3, 3)
	if r.is_empty():
		return
	var m: Node = r[0]
	var order: PackedStringArray = haz_order()
	var st0: Dictionary = haz_step(0)
	var w3: int = wave_frame(3)
	var b4: int = breather_frame(4)
	assert_true(w3 > 0 and b4 > w3, "leva 3 rodou inteira")
	var ls: Array[Dictionary] = launches()
	var types: Dictionary = {}
	var max_air: int = 0
	var min_gap: int = 1 << 30
	var n3: int = 0
	for i: int in ls.size():
		if int(ls[i]["frame"]) < w3:
			continue
		n3 += 1
		types[str(ls[i]["type"])] = true
		max_air = maxi(max_air, in_air_at(ls, i))
		if i > 0 and int(ls[i - 1]["frame"]) >= w3:
			min_gap = mini(min_gap, int(ls[i]["frame"]) - int(ls[i - 1]["frame"]))
	assert_gte(n3, 2, "leva 3 tem projeteis")
	assert_eq(types.keys(), [order[0]], "D-110: a leva 3 tem um tipo so (%s), veio %s" % [order[0], ",".join(types.keys())])
	assert_eq(max_air, 1, "D-110: um projetil no ar por vez na primeira leva (houve %d)" % max_air)
	assert_gte(min_gap, frames_of(float(st0["min_launch_interval"])) - 1, "D-110: >= %.2f s entre disparos (menor: %.2f s)" % [float(st0["min_launch_interval"]), float(min_gap) * dt()])
	assert_eq(str(wave_data(3).get("hazard_new", "?")), order[0], "log wave 3: hazard_new = %s" % order[0])
	drop(m)


func test_d110_progressao_e_limites_por_leva_ouro() -> void:
	var r: Array = await play("ouro", 3, 7)
	if r.is_empty():
		return
	check_run("ouro seed 3", r[0], 3, 0, 0, 7, r[1])
	drop(r[0])


func test_d110_progressao_e_limites_por_leva_desafiante() -> void:
	var r: Array = await play("desafiante", 4, 7)
	if r.is_empty():
		return
	check_run("desafiante seed 4", r[0], 3, 0, 0, 7, r[1])
	drop(r[0])


# =============================================================================
# Pior degrau: rota livre e limites
# =============================================================================

func test_d110_rota_livre_no_degrau_mais_alto() -> void:
	## Chave de teste hazard_start {level, debuted}: a partida comeca (wave_start 3) no degrau
	## mais alto dos projeteis com todos os tipos ja estreados (sem estreia): o maximo no ar, o
	## menor intervalo e a maior mistura. O robo de escape com a reacao do elo nao fica sem rota.
	var last: int = haz_steps().size() - 1
	var all: int = haz_order().size()
	for elo: String in ["ferro", "ouro", "desafiante"]:
		for seed_v: int in [2, 9]:
			var r: Array = await play(elo, seed_v, 4, {"wave_start": 3, "hazard_start": {"level": last, "debuted": all}})
			if r.is_empty():
				return
			check_run("%s seed %d degrau %d" % [elo, seed_v, last], r[0], 3, last, all, 4, r[1])
			drop(r[0])


# =============================================================================
# Determinismo e desempenho
# =============================================================================

func test_d110_deterministico_com_seed() -> void:
	var runs: Array = []
	for i: int in 2:
		var r: Array = await play("esmeralda", 21, 4, {"wave_start": 3, "hazard_start": {"level": 3, "debuted": 4}}, false)
		if r.is_empty():
			return
		## Plano das levas (exato) e projeteis: tipo e t exatos; de/para com POS_TOL (o terreno
		## empurra a heroina parada por fracoes de quadro, e a mira segue a heroina).
		var seq: Array = []
		for e: Dictionary in wave_events():
			var d: Dictionary = data_of(e)
			var parts: Array[String] = []
			for k: String in HAZ_LOG_KEYS:
				assert_true(d.has(k), "log wave tem %s" % k)
				parts.append(str(d.get(k, "?")))
			seq.append(["wave %d %s" % [int(d.get("wave", -1)), " ".join(parts)], Vector2.ZERO, Vector2.ZERO])
		for e: Dictionary in events("warn"):
			var d2: Dictionary = data_of(e)
			seq.append(["%s t%.2f" % [d2.get("type"), float(d2.get("t", -1.0))], arr_v2(d2.get("from")), arr_v2(d2.get("to"))])
		runs.append(seq)
		drop(r[0])
	var a: Array = runs[0]
	var b: Array = runs[1]
	assert_gt(a.size(), 3, "houve levas e projeteis")
	var diff: String = "" if a.size() == b.size() else "tamanhos %d e %d" % [a.size(), b.size()]
	for i: int in mini(a.size(), b.size()):
		var x: Array = a[i]
		var y: Array = b[i]
		if x[0] != y[0] or (x[1] as Vector2).distance_to(y[1] as Vector2) > POS_TOL or (x[2] as Vector2).distance_to(y[2] as Vector2) > POS_TOL:
			diff = "item %d: '%s %s %s' x '%s %s %s'" % [i, x[0], x[1], x[2], y[0], y[1], y[2]]
			break
	assert_eq(diff, "", "D-110: mesma seed, mesmos projeteis (tipo, t, de/para +-%.2f m) e mesmo plano de leva" % POS_TOL)


func test_d110_projeteis_nao_alocam_por_quadro() -> void:
	## Dinamico: no degrau mais alto, depois de uma leva de aquecimento (todos os tipos ja
	## lancados uma vez), a leva seguinte nao cresce Objects nem nos do modo.
	Log.clear_buffer()
	var m: Node = await haz_mode({"elo": "diamante", "seed": 8, "wave_start": 3,
		"hazard_start": {"level": haz_steps().size() - 1, "debuted": haz_order().size()}}, true)
	if m == null:
		return
	## Sfx.play cria um AudioStreamPlayback temporario por som (RefCounted do motor, nao vazamento
	## do jogo): silencia o banco de sons so durante a medicao e restaura no fim.
	var sfx_streams: Dictionary = (Sfx.get("_streams") as Dictionary).duplicate()
	(Sfx.get("_streams") as Dictionary).clear()
	## Aquecimento: duas levas inteiras (mix ate 4 tipos por leva, entao uma leva so nao poola
	## todos) e mais um pouco para passar das inicializacoes preguicosas do motor/terreno.
	await wait_physics_frames(frames_of(seconds_to_wave_end(4, 3) + 1.5))
	## Um quadro pelo mesmo caminho da medicao (as corrotinas do await, que o motor conta como
	## objetos, ja estao no mesmo estado) antes de tomar a base.
	await tick_frames(1)
	var obj0: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes0: int = count_nodes(m)
	var hi: int = obj0
	var n0: int = events("warn").size()
	for i: int in frames_of(wv("wave_seconds")):
		await tick_frames(1)
		var oc: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		hi = maxi(hi, oc)
	assert_gt(events("warn").size(), n0, "houve projeteis na leva medida")
	assert_lte(hi, obj0, "D-002/D-110: Objects nao crescem com os projeteis (base %d, pico %d)" % [obj0, hi])
	assert_lte(count_nodes(m), nodes0, "nos do modo nao crescem")
	(Sfx.get("_streams") as Dictionary).merge(sfx_streams, true)
