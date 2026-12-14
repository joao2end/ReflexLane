extends "res://tests/_support/levas_d109.gd"
## D-109 (1): so no Reflexo com a estrada "auto", os obstaculos e perigos chegam em levas
## (~12 s) separadas por um respiro (~2,5 s, estrada livre e aviso "Leva N"). A dificuldade sobe
## leva a leva por uma curva em dados (velocidade, intervalo, faixas bloqueadas, tipos misturados,
## trechos de pulo/gancho/investida); perigos automaticos a partir da leva 3; tipo novo estreia
## sozinho numa leva mais calma; acerto baixa um degrau; sempre com saida. Turnos de 30 s e cartas
## (D-068) continuam. Contrato: tests/CONTRATO_levas_reflexo.md.

const WAVE_TOL_FRAMES: int = 2
const TIME_TOL: float = 0.02


# --- apoio ---------------------------------------------------------------------------

## Roda `frames` quadros registrando: chegadas dos elementos a hero_line ({id, type, frame}),
## velocidade da estrada por quadro ({frame, speed}), e problemas do aviso "Leva N".
func run_track(m: Node, frames: int) -> Dictionary:
	var line: float = g("hero_line")
	var d: Vector2 = dir2(m)
	var prev: Dictionary = {}
	var arrivals: Array[Dictionary] = []
	var speeds: Array[Vector2] = []
	var banner_bad: Array[String] = []
	var banner_seen: Dictionary = {}
	for i: int in frames:
		await tick_frames(1)
		var f: int = Engine.get_physics_frames()
		var now: Dictionary = {}
		for v: Variant in patches(m):
			var pd: Dictionary = v as Dictionary
			var id: int = int(pd.get("id", -1))
			var front: float = span(rect_of(pd), d).y
			now[id] = front
			if prev.has(id) and float(prev[id]) < line and front >= line:
				arrivals.append({"id": id, "type": str(pd.get("type", "")), "frame": f})
		prev = now
		speeds.append(Vector2(float(f), road_speed(m)))
		var w: int = int(m.call(&"get_wave"))
		if bool(m.call(&"is_breather")):
			if banner_text(m, "Leva %d" % w) == "":
				if banner_bad.size() < 5:
					banner_bad.append("respiro antes da leva %d sem aviso (quadro %d)" % [w, f])
			else:
				banner_seen[w] = true
		elif w >= 1 and banner_text(m, "Leva ") != "" and wave_frame(w) >= 0 and f - wave_frame(w) > frames_of(0.5):
			if banner_bad.size() < 5:
				banner_bad.append("aviso 'Leva' ainda visivel no meio da leva %d (quadro %d)" % [w, f])
	return {"arrivals": arrivals, "speeds": speeds, "banner_bad": banner_bad, "banner_seen": banner_seen}


## spawn id -> dados do terrain_spawn (+ frame).
func spawn_info() -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in events("terrain_spawn"):
		var dd: Dictionary = data_of(e).duplicate()
		dd["frame"] = frame_of(e)
		out[int(dd.get("id", -1))] = dd
	return out


func hits_between(f0: int, f1: int) -> int:
	var n: int = 0
	for e: Dictionary in events("hit"):
		if frame_of(e) >= f0 and frame_of(e) < f1:
			n += 1
	return n


## Confere a regra do degrau entre cada par de levas logadas (e hits_prev contra o log de hit).
func check_curve(tag: String) -> void:
	var st: Array = steps()
	if st.is_empty():
		return
	var last: int = st.size() - 1
	var ws: Array[Dictionary] = wave_events()
	for i: int in range(1, ws.size()):
		var a: Dictionary = data_of(ws[i - 1])
		var b: Dictionary = data_of(ws[i])
		var la: int = int(a.get("level", -1))
		var lb: int = int(b.get("level", -1))
		var hp: int = int(b.get("hits_prev", -1))
		assert_eq(hp, hits_between(frame_of(ws[i - 1]), frame_of(ws[i])),
			"%s: hits_prev da leva %d = acertos logados na leva anterior" % [tag, int(b.get("wave", -1))])
		var want: int = mini(la + 1, last)
		var why: String = "sem acerto sobe um degrau"
		if hp > 0:
			want = maxi(la - 1, 0)
			why = "acerto baixa um degrau"
		elif str(b.get("new_type", "")) != "":
			want = la
			why = "estreia: leva mais calma (nao sobe)"
		assert_eq(lb, want, "%s: leva %d degrau %d -> %d (%s)" % [tag, int(b.get("wave", -1)), la, lb, why])
		if hp == 0:
			assert_gte(lb, la, "%s: sem acerto o degrau nunca cai" % tag)


func popcount(x: int) -> int:
	var n: int = 0
	while x != 0:
		n += x & 1
		x >>= 1
	return n


# =============================================================================
# Dados
# =============================================================================

func test_dados_das_levas() -> void:
	var w: Resource = waves()
	if w == null:
		return
	assert_between(wv("wave_seconds"), 10.0, 14.0, "D-109: leva de ~10-14 s")
	assert_between(wv("breather_seconds"), 2.0, 3.0, "D-109: respiro ~2,5 s")
	assert_eq(int(wv("hazard_first_wave")), 3, "D-109: lancadores e perigos aereos a partir da 3a leva")
	assert_true(str(w.get("banner_format")).contains("Leva %d"), "aviso 'Leva N'")
	var st: Array = steps()
	assert_gte(st.size(), 6, "curva com pelo menos 6 degraus")
	if st.size() < 2:
		return
	var s0: Dictionary = st[0]
	assert_eq(int(s0["skills"]), 0, "degrau 0 sem trechos de habilidade")
	assert_eq(int(s0["max_blocked"]), 1, "degrau 0 bloqueia 1 faixa por vez")
	assert_eq(int(s0["mix"]), 1, "degrau 0 com 1 tipo")
	var any_skill: bool = false
	for i: int in st.size():
		var d: Dictionary = st[i]
		assert_between(float(d["speed"]), 0.0, 1.0, "degrau %d: speed e fracao 0..1" % i)
		assert_gt(float(d["interval"]), 0.0, "degrau %d: interval > 0" % i)
		assert_gte(int(d["max_blocked"]), 1, "degrau %d: max_blocked >= 1" % i)
		assert_gte(int(d["mix"]), 1, "degrau %d: mix >= 1" % i)
		any_skill = any_skill or int(d["skills"]) >= 1
		if i == 0:
			continue
		var p: Dictionary = st[i - 1]
		assert_gte(float(d["speed"]), float(p["speed"]), "degrau %d: velocidade nao cai" % i)
		assert_lte(float(d["interval"]), float(p["interval"]), "degrau %d: intervalo nao cresce" % i)
		assert_gte(int(d["max_blocked"]), int(p["max_blocked"]), "degrau %d: faixas bloqueadas nao caem" % i)
		assert_gte(int(d["mix"]), int(p["mix"]), "degrau %d: tipos misturados nao caem" % i)
		assert_gte(int(d["skills"]), int(p["skills"]), "degrau %d: trechos de habilidade nao caem" % i)
	assert_true(any_skill, "algum degrau pede pulo/gancho/investida")
	var lastd: Dictionary = st[st.size() - 1]
	assert_gt(float(lastd["speed"]), float(s0["speed"]), "ultimo degrau mais rapido")
	assert_lt(float(lastd["interval"]), float(s0["interval"]), "ultimo degrau mais denso")


func test_biblioteca_tem_trechos_de_habilidade() -> void:
	var lib: Dictionary = library()
	var found: Dictionary = {}
	for id: String in lib:
		var p: Dictionary = lib[id]
		var need: String = str(p.get("needs", ""))
		if need == "":
			continue
		assert_true(NEEDS.has(need), "%s: needs '%s' valido" % [id, need])
		var n: int = int(p.get("lane_count", 0))
		var full: int = (1 << n) - 1
		found["%s_%d" % [need, n]] = true
		var rows: Dictionary = {}
		for cv: Variant in p.get("chunks", []) as Array:
			var ch: Dictionary = cv as Dictionary
			var r: int = int(ch.get("row", 0))
			if not rows.has(r):
				rows[r] = {"block": 0, "types": []}
			var t: String = str(ch.get("type", ""))
			if t in BLOCKERS:
				rows[r]["block"] = int(rows[r]["block"]) | int(ch.get("lanes", 0))
				(rows[r]["types"] as Array).append(t)
		var closed: int = 0
		for r: int in rows:
			if int(rows[r]["block"]) & full != full:
				continue
			closed += 1
			for t: String in rows[r]["types"] as Array:
				if need == "investida":
					assert_eq(t, "barreira", "%s: a investida so atravessa barreiras" % id)
		assert_eq(closed, 1, "%s: exatamente uma linha fecha todas as faixas" % id)
	for need: String in NEEDS:
		for n: int in [3, 4, 5]:
			assert_true(found.has("%s_%d" % [need, n]), "falta padrao needs=%s para %d faixas" % [need, n])
	var dd: float = g("barrier_depth") + 2.0 * body()
	assert_lte(dd, kv("e_dash_distance"), "barreira + corpo cabe na investida")


# =============================================================================
# Liga / desliga
# =============================================================================

func test_auto_liga_as_levas_por_padrao() -> void:
	var m: Node = await wave_mode({"spawn": "manual"})
	if m == null:
		return
	await wait_physics_frames(frames_of(g("first_spawn_seconds") + 1.0))
	var ws: Array[Dictionary] = wave_events()
	assert_gt(ws.size(), 0, "D-109: com a estrada auto a partida comeca em levas (log reflexo/wave)")
	if ws.is_empty():
		return
	var d: Dictionary = data_of(ws[0])
	assert_eq(int(d.get("wave", -1)), 1, "primeira leva = 1")
	assert_eq(int(d.get("level", -1)), 0, "primeira leva no degrau 0")
	for k: String in ["speed", "interval", "max_blocked", "mix", "skills", "hazards", "new_type", "hits_prev"]:
		assert_true(d.has(k), "log wave traz '%s'" % k)
	assert_eq(int(m.call(&"get_wave")), 1, "get_wave() = 1")
	assert_eq(int(m.call(&"get_wave_level")), 0, "get_wave_level() = 0")
	assert_false(bool(m.call(&"is_breather")), "na leva, nao e respiro")
	for e: Dictionary in events("terrain_spawn"):
		assert_eq(int(data_of(e).get("wave", -1)), 1, "terrain_spawn traz a leva")


func test_sem_levas_no_manual_off_e_com_waves_false() -> void:
	for cfg: Dictionary in [{"terrain": "manual"}, {"terrain": "off"}, {"terrain": "auto", "waves": false}]:
		Log.clear_buffer()
		var full: Dictionary = {"elo": "ouro", "spawn": "manual", "seed": 3}
		full.merge(cfg, true)
		var m: Node = await mode(full, false)
		if m == null:
			return
		await wait_physics_frames(frames_of(g("first_spawn_seconds") + 2.0))
		assert_eq(wave_events().size(), 0, "%s: sem levas" % [cfg])
		if m.has_method("get_wave"):
			assert_eq(int(m.call(&"get_wave")), 0, "%s: get_wave() = 0" % [cfg])
		if cfg.get("waves", true) == false:
			assert_gt(events("terrain_spawn").size(), 0, "waves false: a agenda continua da D-088 segue funcionando")
		drop(m)


func test_menu_e_jogar_de_novo_tem_levas() -> void:
	var menu: Node = Flow.build_menu()
	menu.set("auto_navigate", false)
	add_child(menu)
	await wait_physics_frames(2)
	menu.call(&"select_mode", "reflexo")
	var n: Node = menu.call(&"start") as Node
	remove_child(menu)
	menu.free()
	if n == null:
		fail_test("menu.start() nao construiu o Reflexo")
		return
	n.set("auto_navigate", false)
	add_child_autofree(n)
	await wait_physics_frames(frames_of(g("first_spawn_seconds") + 1.0))
	assert_gt(wave_events().size(), 0, "D-109: o jogo pelo menu tem levas")


# =============================================================================
# Tempo da leva, respiro e aviso
# =============================================================================

func test_leva_respiro_e_nada_chega_no_respiro() -> void:
	var m: Node = await wave_mode({"elo": "ouro", "spawn": "manual"})
	if m == null:
		return
	var total: float = g("first_spawn_seconds") + 2.0 * (wv("wave_seconds") + wv("breather_seconds")) + 1.0
	var tr: Dictionary = await run_track(m, frames_of(total))
	var w1: int = wave_frame(1)
	var b2: int = breather_frame(2)
	var w2: int = wave_frame(2)
	var b3: int = breather_frame(3)
	var w3: int = wave_frame(3)
	assert_true(w1 >= 0 and b2 > w1 and w2 > b2 and b3 > w2 and w3 > b3, "log wave/breather em ordem (%d %d %d %d %d)" % [w1, b2, w2, b3, w3])
	if not (w1 >= 0 and b2 > w1 and w2 > b2 and b3 > w2 and w3 > b3):
		return
	assert_between(b2 - w1, frames_of(wv("wave_seconds")) - WAVE_TOL_FRAMES, frames_of(wv("wave_seconds")) + WAVE_TOL_FRAMES, "leva 1 dura wave_seconds")
	assert_between(w2 - b2, frames_of(wv("breather_seconds")) - WAVE_TOL_FRAMES, frames_of(wv("breather_seconds")) + WAVE_TOL_FRAMES, "respiro dura breather_seconds")
	assert_between(b3 - w2, frames_of(wv("wave_seconds")) - WAVE_TOL_FRAMES, frames_of(wv("wave_seconds")) + WAVE_TOL_FRAMES, "leva 2 dura wave_seconds")
	var arr: Array = tr["arrivals"]
	assert_gt(arr.size(), 3, "chegaram elementos nas levas")
	var bad: Array[String] = []
	for a: Dictionary in arr:
		var f: int = int(a["frame"])
		var in_wave: bool = (f >= w1 and f < b2) or (f >= w2 and f < b3) or f >= w3
		if not in_wave:
			bad.append("%s q%d" % [a["type"], f])
	assert_true(bad.is_empty(), "D-109: nada chega nela fora das levas (respiro livre): %s" % ", ".join(bad))
	assert_true((tr["banner_bad"] as Array).is_empty(), "aviso: %s" % "; ".join(tr["banner_bad"] as Array))
	assert_true((tr["banner_seen"] as Dictionary).has(2) and (tr["banner_seen"] as Dictionary).has(3),
		"aviso 'Leva 2' e 'Leva 3' visivel nos respiros")


func test_perigos_so_a_partir_da_leva_3_e_nunca_no_respiro() -> void:
	var m: Node = await wave_mode({"elo": "ouro", "spawn": "auto"})
	if m == null:
		return
	var total: float = g("first_spawn_seconds") + 2.0 * (wv("wave_seconds") + wv("breather_seconds")) + wv("wave_seconds") + 1.0
	await wait_physics_frames(frames_of(total))
	var w3: int = wave_frame(3)
	assert_gt(w3, 0, "chegou a leva 3")
	if w3 < 0:
		return
	var warns: Array[Dictionary] = events("warn")
	var early: int = 0
	var in3: int = 0
	var hazard_ids: Dictionary = {}
	for e: Dictionary in warns:
		hazard_ids[int(data_of(e).get("id", -1))] = true
		if frame_of(e) < w3:
			early += 1
		else:
			in3 += 1
	assert_eq(early, 0, "D-109: nenhum perigo automatico antes da leva 3 (houve %d)" % early)
	assert_gt(in3, 0, "D-109: na leva 3 vem perigo automatico")
	var bad: Array[String] = []
	for name: String in ["warn", "hit", "dodge"]:
		for e: Dictionary in events(name):
			if name != "warn" and not hazard_ids.has(int(data_of(e).get("id", -1))):
				continue
			if name == "hit" and str(data_of(e).get("kind", "")) == "terrain":
				continue
			var at: Array = wave_at_frame(frame_of(e))
			if bool(at[1]):
				bad.append("%s q%d" % [name, frame_of(e)])
	assert_true(bad.is_empty(), "D-109: perigo nao nasce nem resolve no respiro: %s" % ", ".join(bad))


# =============================================================================
# Curva
# =============================================================================

func test_leva_segue_a_curva_do_degrau() -> void:
	var elo: String = "diamante"
	var start: int = 4
	var m: Node = await wave_mode({"elo": elo, "spawn": "manual", "wave_start": start, "seed": 5})
	if m == null:
		return
	var total: float = g("first_spawn_seconds") + wv("wave_seconds") + wv("breather_seconds") + 1.0
	var tr: Dictionary = await run_track(m, frames_of(total))
	var d: Dictionary = wave_data(start)
	assert_false(d.is_empty(), "log da leva %d" % start)
	if d.is_empty():
		return
	var level: int = int(d.get("level", -1))
	assert_eq(level, start - 1, "wave_start %d comeca no degrau %d" % [start, start - 1])
	assert_almost_eq(float(d.get("speed", NAN)), eff_speed(elo, level), 0.01, "speed do log = curva")
	assert_almost_eq(float(d.get("interval", NAN)), eff_interval(elo, level), 0.01, "interval do log = curva")
	assert_eq(int(d.get("max_blocked", -1)), eff_max_blocked(elo, level), "max_blocked do log = curva")
	assert_eq(int(d.get("mix", -1)), eff_mix(elo, level), "mix do log = curva")
	var w0: int = wave_frame(start)
	var b1: int = breather_frame(start + 1)
	if b1 < 0:
		b1 = Engine.get_physics_frames()
	## Velocidade: depois do ease do inicio da leva, sem acerto antes da amostra.
	var first_hit: int = 1 << 30
	for e: Dictionary in events("hit"):
		first_hit = mini(first_hit, frame_of(e))
	var checked: int = 0
	for sv: Vector2 in tr["speeds"] as Array:
		var f: int = int(sv.x)
		if f > w0 + frames_of(g("speed_ease_seconds") + 0.1) and f < b1 and f < first_hit:
			checked += 1
			if absf(sv.y - eff_speed(elo, level)) > 0.01:
				fail_test("velocidade da estrada %.3f no quadro %d, a curva pede %.3f" % [sv.y, f, eff_speed(elo, level)])
				break
	assert_gt(checked, 0, "amostras de velocidade na leva sem acerto")
	## Linhas: faixas bloqueadas, tipos misturados, intervalo.
	var info: Dictionary = spawn_info()
	var rows: Dictionary = {}
	var kinds: Dictionary = {}
	for id: int in info:
		var s: Dictionary = info[id]
		if int(s.get("wave", -1)) != start:
			continue
		var t: String = str(s.get("type", ""))
		if t != "rampa":
			kinds[t] = true
		var key: String = "%d/%d" % [int(s.get("pattern_seq", -1)), int(s.get("row", -1))]
		if not rows.has(key):
			rows[key] = {"block": 0, "needs": str(s.get("needs", "")), "ids": []}
		if t in BLOCKERS:
			rows[key]["block"] = int(rows[key]["block"]) | int(s.get("lanes", 0))
		(rows[key]["ids"] as Array).append(id)
	assert_gt(rows.size(), 1, "a leva trouxe linhas")
	for key: String in rows:
		if str(rows[key]["needs"]) != "":
			continue
		assert_lte(popcount(int(rows[key]["block"])), eff_max_blocked(elo, level),
			"linha %s: faixas bloqueadas <= max_blocked do degrau" % key)
	assert_lte(kinds.size(), eff_mix(elo, level), "tipos misturados na leva <= mix (%s)" % [kinds.keys()])
	var row_t: Dictionary = {}
	for a: Dictionary in tr["arrivals"] as Array:
		var s2: Dictionary = info.get(int(a["id"]), {})
		if int(s2.get("wave", -1)) != start:
			continue
		var key2: String = "%d/%d" % [int(s2.get("pattern_seq", -1)), int(s2.get("row", -1))]
		row_t[key2] = mini(int(row_t.get(key2, 1 << 30)), int(a["frame"]))
	var ts: Array = row_t.values()
	ts.sort()
	for i: int in range(1, ts.size()):
		var gap: float = float(int(ts[i]) - int(ts[i - 1])) * dt()
		assert_gte(gap, eff_interval(elo, level) - TIME_TOL, "linhas seguidas chegam com >= interval do degrau (%.2f s)" % gap)


func test_estreia_sozinha_e_numa_leva_mais_calma() -> void:
	var elo: String = "platina"
	var m: Node = await wave_mode({"elo": elo, "spawn": "manual", "seed": 9})
	if m == null:
		return
	var total: float = g("first_spawn_seconds") + 5.0 * (wv("wave_seconds") + wv("breather_seconds"))
	await wait_physics_frames(frames_of(total))
	var order: Array[String] = []
	var prev_debut: bool = false
	var prev_level: int = -1
	for e: Dictionary in wave_events():
		var d: Dictionary = data_of(e)
		var nt: String = str(d.get("new_type", ""))
		if nt != "":
			order.append(nt)
			assert_false(prev_debut, "estreias nunca em levas seguidas (leva %d)" % int(d.get("wave", -1)))
			if prev_level >= 0:
				assert_lte(int(d.get("level", 99)), prev_level, "leva %d da estreia de %s nao sobe de degrau" % [int(d.get("wave", -1)), nt])
		prev_debut = nt != ""
		prev_level = int(d.get("level", -1))
	assert_gte(order.size(), 2, "estrearam tipos nas levas (%s)" % [order])
	var types: PackedStringArray = e_types(elo)
	for i: int in order.size():
		assert_eq(order[i], types[i], "estreias na ordem dos tipos do elo")
	## Sozinho: do primeiro spawn do tipo ao fim dos elementos do padrao dele, so ele.
	var info: Dictionary = spawn_info()
	var ends: Dictionary = {}
	for e: Dictionary in events("terrain_end"):
		ends[int(data_of(e).get("id", -1))] = frame_of(e)
	var ids: Array = info.keys()
	ids.sort()
	for t: String in order:
		var first: int = -1
		for id: Variant in ids:
			if str((info[id] as Dictionary).get("type", "")) == t:
				first = int(id)
				break
		if first < 0:
			continue
		var seq: int = int((info[first] as Dictionary).get("pattern_seq", -1))
		var f0: int = int((info[first] as Dictionary).get("frame", -1))
		var f1: int = f0
		for id: Variant in ids:
			var s: Dictionary = info[id]
			if int(s.get("pattern_seq", -2)) == seq:
				f1 = maxi(f1, int(ends.get(int(id), Engine.get_physics_frames())))
		for id: Variant in ids:
			var s: Dictionary = info[id]
			var f: int = int(s.get("frame", -1))
			if f >= f0 and f <= f1:
				assert_eq(int(s.get("pattern_seq", -2)), seq, "estreia de %s vem sozinha (elemento %s %s no meio)" % [t, id, s.get("type")])
	check_curve("platina")


func test_acerto_baixa_um_degrau_na_leva_seguinte() -> void:
	var m: Node = await wave_mode({"elo": "ouro", "spawn": "manual", "wave_start": 4, "seed": 4})
	if m == null:
		return
	await wait_physics_frames(frames_of(g("first_spawn_seconds") + 2.0))
	var p: Player = player(m)
	add(m, "buraco", p.global_position)
	await wait_until(func() -> bool: return wave_frame(5) >= 0, wv("wave_seconds") + wv("breather_seconds") + 3.0)
	var d4: Dictionary = wave_data(4)
	var d5: Dictionary = wave_data(5)
	assert_false(d5.is_empty(), "chegou a leva 5")
	if d5.is_empty():
		return
	assert_gt(int(d5.get("hits_prev", 0)), 0, "houve acerto na leva 4")
	assert_eq(int(d5.get("level", -1)), maxi(int(d4.get("level", 0)) - 1, 0), "D-109: acerto baixa um degrau na leva seguinte")
	check_curve("acerto")


# =============================================================================
# Saida garantida e trechos de habilidade
# =============================================================================

func test_levas_altas_nunca_fecham_fora_dos_trechos_de_habilidade() -> void:
	## Reusa a regra de test_auto_nunca_fecha_todos_os_caminhos (D-088), com levas e num degrau
	## alto: uma parede sem corredor >= escape_gap_min e sem rampa so pode ser de um trecho `needs`.
	var elo: String = "desafiante"
	if not data_ok(elo):
		return
	var gap_min: float = g("escape_gap_min")
	var follow: float = g("ramp_follow_max")
	for seed_value: int in [1, 2]:
		Log.clear_buffer()
		var m: Node = await wave_mode({"elo": elo, "spawn": "manual", "wave_start": 8, "seed": seed_value}, false)
		if m == null:
			return
		var d: Vector2 = dir2(m)
		var c: Vector2 = cross2(m)
		var half: float = float(m.call(&"get_lane_count")) * float(m.call(&"get_lane_width")) * 0.5
		var closed: Array[String] = []
		var seen: int = 0
		for i: int in frames_of(g("first_spawn_seconds") + wv("wave_seconds")):
			await tick_frames(1)
			var info: Dictionary = spawn_info()
			var blockers: Array[Dictionary] = []
			var ramps: Array[Rect2] = []
			for v: Variant in patches(m):
				var pd: Dictionary = v as Dictionary
				var t: String = str(pd.get("type", ""))
				if t in BLOCKERS:
					blockers.append(pd)
				elif t == "rampa":
					ramps.append(rect_of(pd))
			seen = maxi(seen, blockers.size())
			for b: Dictionary in blockers:
				var ba: Vector2 = span(rect_of(b), d)
				var wall: Array[Rect2] = []
				var spans: Array[Vector2] = []
				var needs: bool = false
				for o: Dictionary in blockers:
					var oa: Vector2 = span(rect_of(o), d)
					if oa.x < ba.y + 2.0 * body() and oa.y > ba.x - 2.0 * body():
						wall.append(rect_of(o))
						spans.append(span(rect_of(o), c))
						var si: Dictionary = info.get(int(o.get("id", -1)), {})
						needs = needs or str(si.get("needs", "")) != ""
				if widest_gap(spans, body(), -half + body(), half - body()) >= gap_min - 0.01:
					continue
				var jump: bool = false
				for w: Rect2 in wall:
					for rp: Rect2 in ramps:
						var fol: float = span(rp, d).x - span(w, d).y
						var rc: Vector2 = span(rp, c)
						var wc: Vector2 = span(w, c)
						if fol >= -0.01 and fol <= follow + 0.01 and rc.x >= wc.x - 0.01 and rc.y <= wc.y + 0.01:
							jump = true
				if not jump and not needs and closed.size() < 5:
					closed.append("q%d id %d" % [Engine.get_physics_frames(), int(b.get("id", -1))])
		assert_gt(seen, 1, "seed %d: bloqueios vivos" % seed_value)
		assert_true(closed.is_empty(), "seed %d: parede fechada fora de trecho de habilidade: %s" % [seed_value, ", ".join(closed)])
		drop(m)


func test_trechos_de_habilidade_aparecem_e_tem_saida_pela_habilidade() -> void:
	var elo: String = "diamante"
	if not data_ok(elo):
		return
	var st: Array = steps()
	var lvl: int = -1
	for i: int in st.size():
		if lvl < 0 and int((st[i] as Dictionary)["skills"]) >= 1:
			lvl = i
	if lvl < 0:
		fail_test("nenhum degrau com skills")
		return
	var m: Node = await wave_mode({"elo": elo, "spawn": "manual", "wave_start": lvl + 1, "seed": 6})
	if m == null:
		return
	var d: Vector2 = dir2(m)
	var air: float = 2.0 * sqrt(2.0 * kv("space_jump_gravity") * kv("space_jump_apex")) / kv("space_jump_gravity")
	var above: float = 2.0 * sqrt(2.0 * maxf(kv("space_jump_apex") - g("barrier_height"), 0.0) / kv("space_jump_gravity"))
	var bad: Array[String] = []
	var rows_seen: Dictionary = {}
	var ring_ok: Dictionary = {}
	for i: int in frames_of(g("first_spawn_seconds") + wv("wave_seconds")):
		await tick_frames(1)
		var info: Dictionary = spawn_info()
		for v: Variant in patches(m):
			var pd: Dictionary = v as Dictionary
			var si: Dictionary = info.get(int(pd.get("id", -1)), {})
			var need: String = str(si.get("needs", ""))
			if need == "" or not (str(pd.get("type", "")) in BLOCKERS):
				continue
			var key: String = "%d/%d" % [int(si.get("pattern_seq", -1)), int(si.get("row", -1))]
			var r: Rect2 = rect_of(pd)
			var depth: float = span(r, d).y - span(r, d).x
			var t: String = str(pd.get("type", ""))
			if not rows_seen.has(key):
				rows_seen[key] = {"need": need, "frame": Engine.get_physics_frames()}
			match need:
				"pulo":
					if t == "buraco" and depth > air * road_speed(m) + 0.01:
						bad.append("pulo: buraco de %.2f m nao cabe no ar (%.2f m)" % [depth, air * road_speed(m)])
					if t == "barreira" and depth + 2.0 * body() > above * road_speed(m) + 0.01:
						bad.append("pulo: barreira de %.2f m nao passa no pulo" % depth)
				"investida":
					if t != "barreira" or depth + 2.0 * body() > kv("e_dash_distance"):
						bad.append("investida: %s de %.2f m" % [t, depth])
				"gancho":
					for rv: Variant in m.call(&"get_rings") as Array:
						var q: Vector3 = (rv as Dictionary).get("position", Vector3.INF) as Vector3
						var gap: float = span(r, d).x - flat(q).dot(d)
						if gap >= body() + 0.3 - 0.01 and gap <= kv("r_hook_range") - 1.0 + 0.01:
							ring_ok[key] = true
	for key: String in rows_seen:
		if str(rows_seen[key]["need"]) == "gancho" and not ring_ok.has(key):
			bad.append("gancho %s sem argola do lado do horizonte no alcance" % key)
	assert_true(bad.is_empty(), "; ".join(bad))
	var needs_seq: Dictionary = {}
	for key: String in rows_seen:
		needs_seq[key.split("/")[0]] = true
	var skills: int = int((st[lvl] as Dictionary)["skills"])
	assert_gte(needs_seq.size(), 1, "D-109: numa leva com skills >= 1 aparece trecho de habilidade")
	assert_lte(needs_seq.size(), skills, "trechos de habilidade na leva <= skills do degrau")


# =============================================================================
# Determinismo, turnos e cartas
# =============================================================================

func test_levas_deterministicas_com_seed() -> void:
	var runs: Array = []
	for i: int in 2:
		Log.clear_buffer()
		var m: Node = await wave_mode({"elo": "esmeralda", "spawn": "manual", "seed": 21, "wave_start": 2}, false)
		if m == null:
			return
		await wait_physics_frames(frames_of(g("first_spawn_seconds") + wv("wave_seconds") + wv("breather_seconds") + 3.0))
		var f0: int = frame_of(events("started")[0]) if events("started").size() > 0 else 0
		var seq: Array[String] = []
		for e: Dictionary in wave_events():
			var d: Dictionary = data_of(e)
			seq.append("wave %d %d %s q%d" % [int(d.get("wave", -1)), int(d.get("level", -1)), d.get("new_type", ""), frame_of(e) - f0])
		for e: Dictionary in events("terrain_spawn"):
			var d2: Dictionary = data_of(e)
			seq.append("%s %s q%d" % [d2.get("type"), arr_rect(d2.get("rect")), frame_of(e) - f0])
		runs.append(seq)
		drop(m)
	assert_gt((runs[0] as Array).size(), 2, "houve levas e elementos")
	assert_eq(runs[0], runs[1], "mesma seed: mesmas levas e elementos")


func test_turnos_e_cartas_continuam_com_as_levas() -> void:
	var rs: float = 8.0
	var m: Node = await wave_mode({"elo": "ouro", "spawn": "manual", "augments": "auto", "round_seconds": rs, "seed": 2})
	if m == null:
		return
	await wait_until(func() -> bool: return bool(m.call(&"is_choosing_augment")), 2.0 * rs + 2.0)
	assert_true(bool(m.call(&"is_choosing_augment")), "D-068: carta no fim do turno 2")
	assert_eq(int(m.call(&"get_round")), 2, "turno 2 com as levas correndo")
	var rl: Node = m.find_child("RoundLabel", true, false)
	assert_true(rl is Label and (rl as Label).text.contains("Turno"), "RoundLabel mostra o turno")
	var before: Dictionary = {}
	for v: Variant in patches(m):
		before[int((v as Dictionary).get("id", -1))] = rect_of(v as Dictionary)
	var nw: int = wave_events().size()
	var w_before: int = int(m.call(&"get_wave"))
	await tick_frames(30)
	for v: Variant in patches(m):
		var id: int = int((v as Dictionary).get("id", -1))
		if before.has(id):
			assert_eq(rect_of(v as Dictionary), before[id], "durante a carta os elementos nao andam")
	assert_eq(wave_events().size(), nw, "durante a carta a leva nao corre")
	assert_eq(int(m.call(&"get_wave")), w_before, "leva parada na carta")
	m.call(&"choose_augment", 0)
	await wait_physics_frames(frames_of(wv("wave_seconds") + wv("breather_seconds") + 1.0))
	assert_gt(wave_events().size(), nw, "depois da carta as levas continuam")
	assert_gte(int(m.call(&"get_round")), 3, "os turnos continuam")
