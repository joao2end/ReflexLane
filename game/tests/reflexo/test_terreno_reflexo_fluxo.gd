extends "res://tests/_support/estrada_d088.gd"
## D-088 (refina a D-085), parte EM JOGO: (1) a estrada acelera a cada turno ate o teto e
## desacelera suave depois de um acerto; (2) faixas (API, linhas no shader, elementos em faixas
## inteiras); (3) elementos vem dos padroes da biblioteca, um tipo novo por vez; (4) rampa logo
## antes de um bloqueio; (5) perigo automatico nao cai na faixa de um obstaculo chegando;
## (6) cada obstaculo chega a linha da heroina na batida; (7) mais velocidade = menos
## bloqueios vivos ao mesmo tempo, intervalo entre chegadas em tempo.
## Contrato: tests/CONTRATO_terreno_reflexo.md (secao D-088). Dados: test_terreno_reflexo_padroes.gd.

const EPS: float = 0.001


func _auto(elo: String, seed_value: int, rs: float, extra: Dictionary = {}, autofree: bool = false) -> Node:
	if not d088_ok(elo):
		return null
	var cfg: Dictionary = {"elo": elo, "terrain": "auto", "round_seconds": rs, "seed": seed_value}
	cfg.merge(extra, true)
	var m: Node = await mode(cfg, autofree)
	if m == null:
		return null
	if not d088_methods(m):
		if not autofree:
			drop(m)
		return null
	return m


## Mascara de faixas que o intervalo atravessado cobre (faixas com interior dentro dele).
static func covered_mask(cspan: Vector2, n: int) -> int:
	var mask: int = 0
	for i: int in n:
		var lo: float = lane_lo(n, i)
		var hi: float = lane_lo(n, i + 1)
		if cspan.x < hi - 0.01 and cspan.y > lo + 0.01:
			mask |= 1 << i
	return mask


# =============================================================================
# (1) Curva de velocidade
# =============================================================================

func test_velocidade_sobe_por_turno_ate_o_teto() -> void:
	## Sem acerto: comeca em road_speed, nunca desce, e speed_ease_seconds depois do inicio de
	## cada turno r vale min(road_speed + step x (r-1), road_speed_max). O deslocamento continua
	## sendo a soma de velocidade x dt.
	var elo: String = "desafiante"
	if not d088_ok(elo):
		return
	var rs: float = g("speed_ease_seconds") + 1.5
	var m: Node = await mode({"elo": elo, "round_seconds": rs})
	if m == null:
		return
	assert_almost_eq(road_speed(m), e_num(elo, "road_speed"), EPS, "turno 1 comeca em road_speed (velocidade inicial)")
	var ease_f: int = frames_of(g("speed_ease_seconds")) + 2
	var last_round: int = int(m.call(&"get_round"))
	var round_start: int = Engine.get_physics_frames()
	var prev_v: float = road_speed(m)
	var prev_o: float = road_offset(m)
	var bad_mono: int = 0
	var bad_off: int = 0
	var bad_target: int = 0
	var checked: int = 0
	var worst: String = ""
	for i: int in frames_of(rs * float(MATCH_ROUNDS) + 0.5):
		await tick_frames(1)
		var r: int = int(m.call(&"get_round"))
		var v: float = road_speed(m)
		var o: float = road_offset(m)
		if r != last_round:
			last_round = r
			round_start = Engine.get_physics_frames()
		if v < prev_v - 0.0001:
			bad_mono += 1
		var dlt: float = o - prev_o
		if absf(dlt - v * dt()) > 0.0001 and absf(dlt - prev_v * dt()) > 0.0001:
			bad_off += 1
		if Engine.get_physics_frames() - round_start >= ease_f:
			checked += 1
			var want: float = speed_target(elo, r)
			if absf(v - want) > 0.01 * want:
				bad_target += 1
				if worst == "":
					worst = "turno %d: %.3f m/s, esperado %.3f" % [r, v, want]
		prev_v = v
		prev_o = o
	assert_gte(last_round, MATCH_ROUNDS, "passaram %d turnos" % MATCH_ROUNDS)
	assert_gt(checked, 0, "quadros medidos")
	assert_eq(bad_mono, 0, "sem acerto a velocidade nunca desce")
	assert_eq(bad_target, 0, "velocidade de cada turno = min(inicial + degrau x (turno-1), teto) (%s)" % worst)
	assert_eq(bad_off, 0, "get_road_offset() soma get_road_speed() x dt")
	assert_almost_eq(road_speed(m), e_num(elo, "road_speed_max"), 0.01 * e_num(elo, "road_speed_max"), "no fim esta no teto")


func test_chave_road_speed_fixa_a_velocidade() -> void:
	## A chave road_speed do scenario_setup fixa a velocidade: sem curva e sem desacelerar no acerto.
	if not d088_ok("ouro"):
		return
	var m: Node = await mode({"elo": "ouro", "road_speed": 3.0, "round_seconds": 1.0})
	if m == null:
		return
	var p: Player = player(m)
	add(m, "buraco", p.global_position)
	var bad: int = 0
	for i: int in frames_of(4.5):
		await tick_frames(1)
		if absf(road_speed(m) - 3.0) > EPS:
			bad += 1
	assert_gt(int(m.call(&"get_round")), 3, "turnos passaram")
	assert_gte(hits(m), 1, "houve acerto")
	assert_eq(bad, 0, "road_speed fixo: 3 m/s em todos os turnos, mesmo depois do acerto")


func test_acerto_desacelera_e_recupera_suave() -> void:
	## Depois de um acerto (aqui, buraco): em ate speed_ease_seconds a estrada desce sem tranco
	## ate velocidade x hit_slow_factor, fica assim ate hit_slow_seconds depois do acerto e volta
	## sem tranco a velocidade do turno em hit_recover_seconds.
	var elo: String = "ouro"
	if not d088_ok(elo):
		return
	var m: Node = await mode({"elo": elo})
	if m == null:
		return
	var p: Player = player(m)
	var v0: float = road_speed(m)
	var f: float = g("hit_slow_factor")
	var low: float = v0 * f
	var ease_f: int = frames_of(g("speed_ease_seconds"))
	var slow_f: int = frames_of(g("hit_slow_seconds"))
	var rec_f: int = frames_of(g("hit_recover_seconds"))
	var max_drop: float = 2.5 * (v0 - low) / float(maxi(ease_f, 1)) + 0.0001
	var max_rise: float = 2.5 * (v0 - low) / float(maxi(rec_f, 1)) + 0.0001
	add(m, "buraco", p.global_position)
	var samples: Array[Vector2] = []  # (quadro, velocidade)
	for i: int in 60:
		await tick_frames(1)
		samples.append(Vector2(Engine.get_physics_frames(), road_speed(m)))
		if hits(m) >= 1:
			break
	var hh: Array[Dictionary] = events("hit")
	if hh.is_empty():
		fail_test("o buraco embaixo dela nao deu acerto")
		return
	var hf: int = int(hh[0].get("frame", 0))
	for i: int in slow_f + rec_f + 30:
		await tick_frames(1)
		samples.append(Vector2(Engine.get_physics_frames(), road_speed(m)))
	assert_eq(hits(m), 1, "um acerto so")
	var errs: Dictionary = {"desce": 0, "tranco_descendo": 0, "lenta": 0, "sobe": 0, "tranco_subindo": 0, "voltou": 0}
	var first: Dictionary = {}
	var saw_low: bool = false
	for k: int in range(1, samples.size()):
		var fr: int = int(samples[k].x) - hf
		var v: float = samples[k].y
		var dv: float = v - samples[k - 1].y
		var key: String = ""
		if fr >= 0 and fr <= ease_f:
			if dv > 0.0001:
				key = "desce"
			elif -dv > max_drop:
				key = "tranco_descendo"
		elif fr > ease_f + 1 and fr < slow_f - 1:
			saw_low = true
			if absf(v - low) > 0.02 * v0:
				key = "lenta"
		elif fr > slow_f + 1 and fr <= slow_f + rec_f:
			if dv < -0.0001:
				key = "sobe"
			elif dv > max_rise:
				key = "tranco_subindo"
		elif fr > slow_f + rec_f + 2:
			if absf(v - v0) > 0.01 * v0:
				key = "voltou"
		if key != "":
			errs[key] = int(errs[key]) + 1
			if not first.has(key):
				first[key] = "quadro +%d: %.3f m/s (dv %.4f)" % [fr, v, dv]
	assert_true(saw_low, "mediu o trecho lento")
	assert_eq(errs["desce"], 0, "ate speed_ease_seconds a velocidade so desce %s" % first.get("desce", ""))
	assert_eq(errs["tranco_descendo"], 0, "desce sem tranco (<= %.4f por quadro) %s" % [max_drop, first.get("tranco_descendo", "")])
	assert_eq(errs["lenta"], 0, "fica em %.2f x %.2f = %.3f m/s ate hit_slow_seconds %s" % [v0, f, low, first.get("lenta", "")])
	assert_eq(errs["sobe"], 0, "na volta a velocidade so sobe %s" % first.get("sobe", ""))
	assert_eq(errs["tranco_subindo"], 0, "volta sem tranco (<= %.4f por quadro) %s" % [max_rise, first.get("tranco_subindo", "")])
	assert_eq(errs["voltou"], 0, "depois de hit_recover_seconds volta a %.3f m/s %s" % [v0, first.get("voltou", "")])


# =============================================================================
# (2) Faixas
# =============================================================================

func test_faixas_api_e_linhas_no_shader() -> void:
	for elo: String in ["ferro", "desafiante"]:
		if not d088_ok(elo):
			return
		var m: Node = await mode({"elo": elo, "road_speed": 0.0}, false)
		if m == null:
			return
		if not d088_methods(m):
			drop(m)
			return
		var n: int = lanes_of(elo)
		assert_eq(int(m.call(&"get_lane_count")), n, "%s: get_lane_count() = lane_count do elo" % elo)
		assert_almost_eq(float(m.call(&"get_lane_width")), lane_w(n), EPS, "%s: largura = 36 / faixas" % elo)
		for i: int in n:
			assert_almost_eq(float(m.call(&"get_lane_center", i)), lane_mid(n, i), EPS,
				"%s: centro da faixa %d (c atravessado, faixa 0 em c = -18)" % [elo, i])
		var road: MeshInstance3D = m.find_child(ROAD_NODE, true, false) as MeshInstance3D
		var mat: ShaderMaterial = null
		if road != null:
			mat = road.material_override as ShaderMaterial
			if mat == null and road.mesh != null and road.mesh.get_surface_count() > 0:
				mat = road.get_surface_override_material(0) as ShaderMaterial
		assert_not_null(mat, "%s: estrada com ShaderMaterial" % elo)
		if mat != null:
			assert_eq(int(mat.get_shader_parameter(LANE_UNIFORM)), n, "%s: uniform %s = %d (linhas das faixas)" % [elo, LANE_UNIFORM, n])
		drop(m)


func test_auto_elementos_em_faixas_inteiras() -> void:
	## Todo elemento do "auto" cobre faixas inteiras: atravessado = [borda da primeira faixa,
	## borda da ultima] da mascara `lanes` do log; profundidade dos dados; nasce inteiro fora da
	## arena; os que nao sao rampa nascem com o centro no horizonte (ate um quadro de estrada).
	for elo: String in ["ferro", "desafiante"]:
		Log.clear_buffer()
		var m: Node = await _auto(elo, 3, 30.0)
		if m == null:
			return
		await tick_frames(frames_of(14.0))
		var n: int = lanes_of(elo)
		var d: Vector2 = dir2(m)
		var c: Vector2 = cross2(m)
		var tol_s: float = e_num(elo, "road_speed_max") * dt() + 0.05
		var sp: Array[Dictionary] = events("terrain_spawn")
		assert_gt(sp.size(), 3, "%s: nasceram elementos" % elo)
		for e: Dictionary in sp:
			var dd: Dictionary = data_of(e)
			for key: String in ["lanes", "pattern", "pattern_seq", "row"]:
				assert_true(dd.has(key), "%s: terrain_spawn tem %s" % [elo, key])
			var t: String = str(dd.get("type", ""))
			var mask: int = int(dd.get("lanes", 0))
			if not TYPES.has(t) or not mask_ok(mask, n):
				assert_true(mask_ok(mask, n), "%s: mascara %d contigua em %d faixas" % [elo, mask, n])
				continue
			var lanes: Array[int] = mask_lanes(mask, n)
			var r: Rect2 = arr_rect(dd.get("rect"))
			var sc: Vector2 = span(r, c)
			var sa: Vector2 = span(r, d)
			assert_almost_eq(sc.x, lane_lo(n, lanes[0]), 0.01, "%s %s: borda da faixa %d" % [elo, t, lanes[0]])
			assert_almost_eq(sc.y, lane_lo(n, lanes[lanes.size() - 1] + 1), 0.01, "%s %s: borda da faixa %d" % [elo, t, lanes[lanes.size() - 1]])
			assert_almost_eq(sa.y - sa.x, dims(t).y, 0.01, "%s %s: profundidade dos dados" % [elo, t])
			assert_lte(sa.y, -ARENA_HALF + 0.01, "%s %s: nasce inteiro fora da arena (ver chegar)" % [elo, t])
			if t != "rampa":
				assert_almost_eq((sa.x + sa.y) * 0.5, -g("spawn_distance"), tol_s, "%s %s: nasce no horizonte" % [elo, t])
		drop(m)


# =============================================================================
# (3) Padroes montados, um tipo novo por vez
# =============================================================================

## pattern_seq -> {id, items: Array[String] "tipo|faixas|linha", first: indice do 1o spawn}
func _groups() -> Dictionary:
	var out: Dictionary = {}
	var k: int = 0
	for e: Dictionary in events("terrain_spawn"):
		var dd: Dictionary = data_of(e)
		var seq: int = int(dd.get("pattern_seq", -1))
		if not out.has(seq):
			out[seq] = {"id": str(dd.get("pattern", "")), "items": [], "types": [], "first": k, "ids": []}
		var gr: Dictionary = out[seq]
		(gr["items"] as Array).append("%s|%d|%d" % [dd.get("type"), int(dd.get("lanes", 0)), int(dd.get("row", -1))])
		(gr["types"] as Array).append(str(dd.get("type", "")))
		(gr["ids"] as Array).append(str(dd.get("pattern", "")))
		k += 1
	return out


func test_auto_segue_os_padroes_da_biblioteca() -> void:
	## Substitui o saco embaralhado da D-085: cada bloco de elementos (pattern_seq) e um padrao
	## inteiro da biblioteca (mesmos tipos, faixas e linhas), para o numero de faixas do elo.
	var elo: String = "desafiante"
	var m: Node = await _auto(elo, 5, 30.0)
	if m == null or pattern_list().is_empty():
		if m != null:
			drop(m)
		return
	await tick_frames(frames_of(20.0))
	var groups: Dictionary = _groups()
	var seqs: Array = groups.keys()
	seqs.sort()
	assert_gt(seqs.size(), 2, "varios padroes em 20 s")
	for idx: int in seqs.size():
		var gr: Dictionary = groups[seqs[idx]]
		var id: String = str(gr["id"])
		for other: Variant in gr["ids"]:
			assert_eq(str(other), id, "bloco %s: um padrao so" % seqs[idx])
		var p: Variant = pattern_by_id(id)
		assert_not_null(p, "padrao %s existe na biblioteca" % id)
		if p == null:
			continue
		assert_true(usable(p, elo), "%s: padrao do numero de faixas e dos tipos do elo" % id)
		var want: Array[String] = []
		for ch: Variant in chunks_of(p):
			want.append("%s|%d|%d" % [pget(ch, "type"), int(pget(ch, "lanes", 0)), int(pget(ch, "row", -1))])
		want.sort()
		var got: Array[String] = []
		for it: Variant in gr["items"]:
			got.append(str(it))
		got.sort()
		if idx < seqs.size() - 1:
			assert_eq(got, want, "bloco %s = padrao %s inteiro" % [seqs[idx], id])
		else:
			for it: String in got:
				assert_true(want.has(it), "ultimo bloco (ainda chegando) so tem pedacos do padrao %s" % id)
	drop(m)


func test_auto_introduz_um_tipo_novo_por_vez() -> void:
	## A primeira vez que um tipo aparece e num padrao de introducao (intro = o tipo) que so tem
	## esse tipo (a rampa pode vir com bloqueios ja apresentados).
	var elo: String = "desafiante"
	var m: Node = await _auto(elo, 7, 30.0)
	if m == null or pattern_list().is_empty():
		if m != null:
			drop(m)
		return
	await tick_frames(frames_of(28.0))
	var groups: Dictionary = _groups()
	var seqs: Array = groups.keys()
	seqs.sort()
	var seen: Dictionary = {}
	for s: Variant in seqs:
		var gr: Dictionary = groups[s]
		var news: Array[String] = []
		for t: Variant in gr["types"]:
			if not seen.has(str(t)) and not news.has(str(t)):
				news.append(str(t))
		if news.is_empty():
			continue
		var p: Variant = pattern_by_id(str(gr["id"]))
		var intro: String = str(pget(p, "intro", "")) if p != null else ""
		assert_eq(news.size(), 1, "bloco %s apresenta um tipo novo por vez (%s)" % [s, news])
		assert_eq(intro, news[0], "bloco %s: primeira vez de %s num padrao de introducao (%s)" % [s, news[0], gr["id"]])
		for t: Variant in gr["types"]:
			if str(t) == news[0]:
				continue
			assert_true(news[0] == "rampa" and str(t) in BLOCKERS and seen.has(str(t)),
				"bloco %s: introducao de %s so tem %s (tem %s)" % [s, news[0], news[0], t])
		for t: String in news:
			seen[t] = true
	assert_gte(seen.size(), 3, "apareceram pelo menos 3 tipos em 28 s (%s)" % [seen.keys()])


# =============================================================================
# (4) Rampa com proposito
# =============================================================================

func test_rampa_vem_logo_antes_de_um_bloqueio() -> void:
	## Toda rampa nasce no mesmo quadro de um bloqueio (barreira/buraco) da mesma linha do mesmo
	## padrao que cobre as faixas dela, com a rampa na frente (chega antes) e a folga entre a
	## traseira da rampa e a frente do bloqueio em [0, ramp_follow_max].
	var ramps: int = 0
	for seed_value: int in [2, 3]:
		Log.clear_buffer()
		var m: Node = await _auto("desafiante", seed_value, 30.0)
		if m == null:
			return
		await tick_frames(frames_of(20.0))
		var d: Vector2 = dir2(m)
		var c: Vector2 = cross2(m)
		var sp: Array[Dictionary] = events("terrain_spawn")
		for e: Dictionary in sp:
			var dd: Dictionary = data_of(e)
			if str(dd.get("type", "")) != "rampa":
				continue
			ramps += 1
			var rr: Rect2 = arr_rect(dd.get("rect"))
			var ok: bool = false
			var why: String = "sem bloqueio no mesmo quadro/linha"
			for o: Dictionary in sp:
				var od: Dictionary = data_of(o)
				if not (str(od.get("type", "")) in BLOCKERS):
					continue
				if int(o.get("frame", -1)) != int(e.get("frame", -2)) or int(od.get("pattern_seq", -1)) != int(dd.get("pattern_seq", -2)) \
						or int(od.get("row", -1)) != int(dd.get("row", -2)):
					continue
				var br: Rect2 = arr_rect(od.get("rect"))
				var rc: Vector2 = span(rr, c)
				var bc: Vector2 = span(br, c)
				var gap: float = span(rr, d).x - span(br, d).y
				if bc.x <= rc.x + 0.01 and bc.y >= rc.y - 0.01 and gap >= -0.01 and gap <= g("ramp_follow_max") + 0.01:
					ok = true
				else:
					why = "bloqueio %s, folga %.2f m, faixas %s x %s" % [od.get("type"), gap, rc, bc]
			assert_true(ok, "seed %d: rampa %s logo antes de um bloqueio (%s)" % [seed_value, dd.get("id"), why])
		drop(m)
	assert_gt(ramps, 0, "apareceram rampas")


# =============================================================================
# (6) Ritmo
# =============================================================================

func test_obstaculos_chegam_na_batida_velocidade_fixa() -> void:
	## Cada elemento que nao e rampa chega a linha da heroina (frente em s = hero_line) num ponto
	## da grade de batidas (get_beat_clock(), tempo get_music_time()) com +-1 quadro.
	var elo: String = "desafiante"
	var m: Node = await _auto(elo, 1, 30.0, {"road_speed": e_num(elo, "road_speed") if d088_ok(elo) else 0.0})
	if m == null:
		return
	var clock: RefCounted = beat(m)
	var res: Dictionary = await track(m, frames_of(18.0))
	var checked: int = 0
	for a: Dictionary in res["arrivals"]:
		if str(a["type"]) == "rampa":
			continue
		checked += 1
		var err: float = grid_error(clock, float(a["t"]))
		assert_lte(err, dt() + 0.0001, "%s %d chegou em %.4f s, a %.4f s da batida" % [a["type"], a["id"], a["t"], err])
	assert_gte(checked, 4, "chegaram obstaculos (%d)" % checked)
	drop(m)


func test_obstaculos_chegam_na_batida_com_a_curva() -> void:
	## Mesmo com a estrada acelerando entre turnos (turnos de 4 s: muda no meio do caminho).
	## Elementos que estavam na estrada durante a desaceleracao de um acerto ficam de fora.
	var elo: String = "desafiante"
	if not d088_ok(elo):
		return
	var window: int = frames_of(g("speed_ease_seconds") + g("hit_slow_seconds") + g("hit_recover_seconds")) + 2
	var checked: int = 0
	for seed_value: int in [1, 2]:
		Log.clear_buffer()
		var m: Node = await _auto(elo, seed_value, 4.0)
		if m == null:
			return
		var clock: RefCounted = beat(m)
		var res: Dictionary = await track(m, frames_of(18.0))
		var info: Dictionary = spawn_info()
		var hf: Array[int] = hit_frames()
		for a: Dictionary in res["arrivals"]:
			if str(a["type"]) == "rampa":
				continue
			var f0: int = int((info.get(int(a["id"]), {}) as Dictionary).get("frame", -1))
			var f1: int = int(a["frame"])
			var touched: bool = false
			for h: int in hf:
				if h <= f1 and h + window >= f0:
					touched = true
			if touched:
				continue
			checked += 1
			var err: float = grid_error(clock, float(a["t"]))
			assert_lte(err, dt() + 0.0001, "seed %d: %s %d chegou em %.4f s, a %.4f s da batida" % [seed_value, a["type"], a["id"], a["t"], err])
		drop(m)
	assert_gte(checked, 3, "obstaculos medidos fora de desaceleracao (%d)" % checked)


# =============================================================================
# (5) Sem empilhar ameacas
# =============================================================================

func test_perigo_automatico_nao_empilha_com_obstaculo() -> void:
	## Todo perigo automatico loga `aim` (ponto mirado). Nenhum obstaculo (elemento que nao e
	## rampa) cobrindo a faixa do `aim` chega a linha da heroina entre t - no_stack_seconds e
	## t + warn_s + no_stack_seconds (t = tempo do aviso).
	var elo: String = "ouro"
	if not d088_ok(elo):
		return
	var n: int = lanes_of(elo)
	var tt: float = g("no_stack_seconds")
	var warns_checked: int = 0
	var arrivals_seen: int = 0
	for seed_value: int in [1, 2, 3]:
		Log.clear_buffer()
		var m: Node = await _auto(elo, seed_value, 30.0, {"spawn": "auto"})
		if m == null:
			return
		var res: Dictionary = await track(m, frames_of(20.0))
		var t_end: float = music_time(m)
		var c: Vector2 = cross2(m)
		var arr: Array[Dictionary] = []
		for a: Dictionary in res["arrivals"]:
			if str(a["type"]) != "rampa":
				arr.append(a)
		arrivals_seen += arr.size()
		for w: Dictionary in events("warn"):
			var wd: Dictionary = data_of(w)
			assert_true(wd.has("aim"), "seed %d: reflexo/warn automatico tem aim" % seed_value)
			if not wd.has("aim") or not wd.has("t"):
				continue
			var t0: float = float(wd["t"]) - tt
			var t1: float = float(wd["t"]) + float(wd.get("warn_s", 0.0)) + tt
			if t1 > t_end:
				continue
			warns_checked += 1
			var lane: int = lane_at(n, arr_v2(wd["aim"]).dot(c))
			for a: Dictionary in arr:
				var at_t: float = float(a["t"])
				if at_t < t0 or at_t > t1:
					continue
				var mask: int = covered_mask(a["cspan"] as Vector2, n)
				assert_eq(mask & (1 << lane), 0, "seed %d: perigo %s mirou a faixa %d e %s %d chega nela em %.2f s (janela %.2f..%.2f)" % [
					seed_value, wd.get("type"), lane, a["type"], a["id"], at_t, t0, t1])
		drop(m)
	assert_gte(warns_checked, 5, "perigos medidos (%d)" % warns_checked)
	assert_gte(arrivals_seen, 5, "obstaculos chegando (%d)" % arrivals_seen)


# =============================================================================
# (7) Densidade casada com a velocidade
# =============================================================================

func test_densidade_menos_bloqueios_vivos_com_mais_velocidade() -> void:
	## Mesma seed, estrada fixa na velocidade inicial e no teto do elo: depois de a estrada
	## encher, a media de bloqueios vivos por quadro no teto e <= a da velocidade inicial; nos
	## dois casos as chegadas (obstaculos) ficam a >= intervalo do turno uma da outra.
	var elo: String = "desafiante"
	if not d088_ok(elo):
		return
	var v1: float = e_num(elo, "road_speed")
	var v2: float = e_num(elo, "road_speed_max")
	var warm: float = (g("spawn_distance") + g("despawn_distance") + 2.0 * max_half_depth()) / v1 + g("first_spawn_seconds") + 1.0
	var avg: Array[float] = []
	for v: float in [v1, v2]:
		Log.clear_buffer()
		var m: Node = await _auto(elo, 4, 120.0, {"road_speed": v})
		if m == null:
			return
		await tick_frames(frames_of(warm))
		var res: Dictionary = await track(m, frames_of(15.0))
		avg.append(float(res["blocker_avg"]))
		var times: Array[float] = []
		for a: Dictionary in res["arrivals"]:
			if str(a["type"]) == "rampa":
				continue
			if times.is_empty() or float(a["t"]) - times[times.size() - 1] > dt() * 0.5:
				times.append(float(a["t"]))
		assert_gt(times.size(), 2, "%.1f m/s: chegadas medidas" % v)
		var gap: float = gap_of(elo, 1)
		for k: int in range(1, times.size()):
			assert_gte(times[k] - times[k - 1], gap - dt() - 0.001, "%.1f m/s: chegadas a %.3f s uma da outra (minimo %.2f s)" % [
				v, times[k] - times[k - 1], gap])
		drop(m)
	if avg.size() == 2:
		assert_gt(avg[0], 0.0, "havia bloqueios vivos")
		assert_lte(avg[1], avg[0] * 1.05 + 0.05, "no teto (%.1f m/s) %.2f bloqueios vivos em media; na inicial (%.1f m/s) %.2f" % [
			v2, avg[1], v1, avg[0]])
