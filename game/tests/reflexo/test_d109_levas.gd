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
	assert_eq(int(wv("hazard_first_wave")), 2, "D-113 (4) (antes D-109: 3a leva): o primeiro projetil vem no 2o trecho")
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
	await _walk_into_first_section(m)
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
		assert_gte(int(data_of(e).get("wave", -1)), 1, "terrain_spawn traz a leva (D-113: o trecho do elemento)")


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
	await wait_physics_frames(2)
	await _walk_into_first_section(n)
	assert_gt(wave_events().size(), 0, "D-109: o jogo pelo menu tem levas")


## D-113: a leva 1 comeca quando ela entra no trecho 1 (pela posicao, nao pelo tempo): anda
## 14 m para a frente pelo comeco livre da pista (lead_in <= 12 m) e espera chegar.
func _walk_into_first_section(m: Node) -> void:
	var p: Player = player(m)
	var me: Vector2 = flat(p.global_position)
	p.command_move(at(m, along_of(m, me) - 14.0, cross_of(m, me)))
	await wait_physics_frames(frames_of(maxf(g("first_spawn_seconds") + 1.0, 14.0 / speed("ouro") + 1.0)))


# =============================================================================
# Tempo da leva, respiro e aviso
# =============================================================================

## Retirado pela D-113 (levas viram trechos da pista montada, pela posicao dela; ver tests/CONTRATO_pista_d113.md): test_leva_respiro_e_nada_chega_no_respiro


## Retirado pela D-113 (levas viram trechos da pista montada, pela posicao dela; ver tests/CONTRATO_pista_d113.md): test_perigos_so_a_partir_da_leva_3_e_nunca_no_respiro


# =============================================================================
# Curva
# =============================================================================

## Retirado pela D-113 (levas viram trechos da pista montada, pela posicao dela; ver tests/CONTRATO_pista_d113.md): test_leva_segue_a_curva_do_degrau


## Retirado pela D-113 (levas viram trechos da pista montada, pela posicao dela; ver tests/CONTRATO_pista_d113.md): test_estreia_sozinha_e_numa_leva_mais_calma


## Retirado pela D-113 (levas viram trechos da pista montada, pela posicao dela; ver tests/CONTRATO_pista_d113.md): test_acerto_baixa_um_degrau_na_leva_seguinte


# =============================================================================
# Saida garantida e trechos de habilidade
# =============================================================================

## Retirado pela D-113 (levas viram trechos da pista montada, pela posicao dela; ver tests/CONTRATO_pista_d113.md): test_levas_altas_nunca_fecham_fora_dos_trechos_de_habilidade


## Retirado pela D-113 (levas viram trechos da pista montada, pela posicao dela; ver tests/CONTRATO_pista_d113.md): test_trechos_de_habilidade_aparecem_e_tem_saida_pela_habilidade


# =============================================================================
# Determinismo, turnos e cartas
# =============================================================================

## Retirado pela D-113 (levas viram trechos da pista montada, pela posicao dela; ver tests/CONTRATO_pista_d113.md): test_levas_deterministicas_com_seed


## Retirado pela D-113 (levas viram trechos da pista montada, pela posicao dela; ver tests/CONTRATO_pista_d113.md): test_turnos_e_cartas_continuam_com_as_levas

