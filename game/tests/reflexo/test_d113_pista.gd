extends "res://tests/_support/pista_d113.gd"
## D-113 (muda D-085/D-091/D-097; redireciona D-109/D-110/D-112): com a estrada ligada ("auto",
## o jogo do menu) a pista inteira e montada no inicio a partir dos padroes (D-088), com semente,
## em trechos que correspondem as levas (D-109) e ficam mais dificeis ao longo da distancia; os
## elementos ficam parados; a heroina anda pela pista com os comandos normais e a camera a segue;
## uma mare lenta avanca por tras (acerto + empurrao para a frente); os lancadores disparam pela
## posicao dela e pelo tempo (regras da D-110); desafio desde o 1o trecho; 22,5 m e >= 2 faixas
## livres em toda a pista. Contrato: tests/CONTRATO_pista_d113.md.

const GEO_EPS: float = 0.01
const SECTIONS_CHECKED: int = 6


# --- apoio ---------------------------------------------------------------------------------

func _rect(e: Dictionary) -> Rect2:
	var v: Variant = e.get("rect", null)
	if v is Rect2:
		return v as Rect2
	fail_test("contrato: get_track()[..].rect deve ser Rect2 (%s)" % e)
	return Rect2()


func _track_by_id(m: Node) -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in track(m):
		out[int(e.get("id", -1))] = e
	return out


func _tide_hit_logged() -> bool:
	for e: Dictionary in events("hit"):
		if str(data_of(e).get("type", "")) == "mare":
			return true
	return false


func _hazard_first() -> int:
	return int(wv("hazard_first_wave"))


func _ready_track(m: Node) -> bool:
	if m == null or not need_track(m):
		return false
	if track(m).is_empty():
		fail_test("D-113 (1): get_track() vazio: a pista inteira e montada no inicio da partida")
		return false
	return true


# =============================================================================
# Dados
# =============================================================================

func test_d113_dados_da_pista() -> void:
	if not ResourceLoader.exists(PISTA_DATA):
		fail_test("contrato: falta %s (classe PistaReflexo, script %s)" % [PISTA_DATA, PISTA_SCRIPT])
		return
	var p: Resource = pista()
	for f: String in PISTA_FIELDS:
		if not need_prop(p, f):
			return
	var pace: float = float(p.get("pace"))
	assert_between(pace, 2.5, 4.0, "pace (m/s) que dimensiona a pista")
	assert_between(float(p.get("lead_in")), 4.0, 12.0, "lead_in (m livres antes do trecho 1)")
	var slowest: float = INF
	for elo: String in Rules.ELOS:
		slowest = minf(slowest, speed(elo))
	var tide: Variant = p.get("tide_speed")
	assert_gte(int(tide.size()), 3, "tide_speed: um valor por trecho (>= 3)")
	var prev: float = 0.0
	for i: int in int(tide.size()):
		var v: float = float(tide[i])
		assert_between(v, 0.8, 0.6 * slowest, "tide_speed[%d] entre 0,8 e 60%% da velocidade mais lenta (%.2f)" % [i, 0.6 * slowest])
		assert_true(v <= pace + 0.001, "tide_speed[%d] <= pace (andando no ritmo ela se afasta da mare)" % i)
		assert_gte(v, prev - 0.0001, "tide_speed nunca cai de um trecho para o seguinte")
		prev = v
	assert_between(float(p.get("tide_start_gap")), 6.0, 14.0, "tide_start_gap (m atras dela no inicio)")
	assert_between(float(p.get("tide_push")), 2.0, 5.0, "tide_push (m para a frente ao encostar)")
	assert_between(float(p.get("tide_hit_cooldown")), 0.5, 2.0, "tide_hit_cooldown (s)")
	var mb: Variant = p.get("min_barriers")
	var mh: Variant = p.get("min_holes")
	var mz: Variant = p.get("min_hazards")
	for a: Variant in [mb, mh, mz]:
		assert_gte(int(a.size()), 3, "minimos por trecho: >= 3 valores")
	if int(mb.size()) < 3 or int(mh.size()) < 3 or int(mz.size()) < 3:
		return
	assert_gte(int(mb[0]), 1, "D-113 (4): o trecho 1 tem barreira (min_barriers[0] >= 1)")
	assert_gte(int(mh[0]), 1, "D-113 (4): o trecho 1 tem buraco (min_holes[0] >= 1)")
	assert_eq(int(mz[0]), 0, "D-113 (4): o trecho 1 e so terreno (min_hazards[0] = 0)")
	assert_gte(int(mz[1]), 1, "D-113 (4): o trecho 2 traz o primeiro projetil")
	assert_gte(int(mz[2]), 1, "D-113 (4): o trecho 3 mistura terreno e projetil (projeteis)")
	assert_gte(int(mb[2]) + int(mh[2]), 1, "D-113 (4): o trecho 3 mistura terreno e projetil (terreno)")
	for i: int in range(1, mini(int(mb.size()), int(mh.size()))):
		assert_gte(int(mb[i]) + int(mh[i]), int(mb[i - 1]) + int(mh[i - 1]), "minimo de bloqueios nunca cai ao longo da pista (trecho %d)" % (i + 1))
	assert_gte(float(p.get("active_ahead")), g("spawn_distance"), "active_ahead >= spawn_distance (ve chegar como hoje)")
	assert_between(float(p.get("active_behind")), 4.0, 20.0, "active_behind (m atras dela ainda ativos)")
	assert_eq(int(p.get("min_free_lanes")), D113_MIN_FREE, "D-113 (5): min_free_lanes = 2")
	## D-113 (4): o 2o trecho traz o primeiro projetil (antes a 3a leva, D-109).
	assert_eq(_hazard_first(), 2, "D-113 (4): levas_reflexo.hazard_first_wave = 2 (hoje %d)" % _hazard_first())
	## D-113 (4): buracos ja no trecho 1 em todo elo.
	for elo: String in Rules.ELOS:
		var ty: PackedStringArray = e_types(elo)
		assert_true(ty.has("barreira") and ty.has("buraco"), "D-113 (4): %s tem barreira e buraco nos tipos (%s)" % [elo, ty])


# =============================================================================
# (1) Pista montada no inicio, parada, deterministica, em trechos
# =============================================================================

func test_d113_pista_montada_inteira_no_inicio() -> void:
	for elo: String in ["ferro", "ouro", "desafiante"]:
		Log.clear_buffer()
		var m: Node = await game_mode(elo, 5, {"augments": "off"})
		if not _ready_track(m):
			drop(m)
			return
		var length: float = float(m.call(&"get_track_length"))
		var duration: float = float((m.call(&"get_clock") as Object).get("duration"))
		var pace: float = float(pv("pace"))
		assert_true(length >= duration * pace - GEO_EPS,
			"D-113 (1): %s: a pista cobre a partida no ritmo pace (%.0f m >= %.0f s x %.1f m/s)" % [elo, length, duration, pace])
		var count: int = int(m.call(&"get_section_count"))
		assert_gte(count, ceili((duration * pace - float(pv("lead_in"))) / (section_len() + breather_len()) - 0.001),
			"D-113 (1): %s: trechos suficientes para a partida inteira" % elo)
		for n: int in range(1, count + 1):
			var r: Vector2 = section_range(m, n)
			var want: Vector2 = expected_range(n)
			assert_almost_eq(r.x, want.x, 0.05, "%s: trecho %d comeca em lead_in + (n-1) x (trecho + respiro)" % [elo, n])
			assert_almost_eq(r.y, want.y, 0.05, "%s: trecho %d mede wave_seconds x pace" % [elo, n])
			assert_true(r.y <= length + GEO_EPS, "%s: trecho %d dentro da pista" % [elo, n])
		var bad: Array[String] = []
		for e: Dictionary in track(m):
			var n2: int = int(e.get("section", 0))
			var ps: Vector2 = prog_span(m, _rect(e))
			var cs: Vector2 = span(_rect(e), cross2(m))
			if n2 < 1 or n2 > count:
				bad.append("id %d sem trecho valido (%d)" % [int(e.get("id", -1)), n2])
				continue
			var r2: Vector2 = section_range(m, n2)
			if ps.x < r2.x - GEO_EPS or ps.y > r2.y + GEO_EPS:
				bad.append("id %d (%s) fora do trecho %d: [%.2f, %.2f] em [%.2f, %.2f]" % [int(e.get("id", -1)), str(e.get("type", "")), n2, ps.x, ps.y, r2.x, r2.y])
			if cs.x < -D113_HALF - GEO_EPS or cs.y > D113_HALF + GEO_EPS:
				bad.append("id %d fora da estrada de 22,5 m (c %.2f..%.2f)" % [int(e.get("id", -1)), cs.x, cs.y])
			if not (str(e.get("type", "")) in TYPES):
				bad.append("id %d tipo desconhecido %s" % [int(e.get("id", -1)), str(e.get("type", ""))])
		assert_true(bad.size() == 0, "D-113 (1): %s: cada elemento no seu trecho, nada no comeco nem nos respiros: %s" % [elo, bad.slice(0, 6)])
		var logs: Array[Dictionary] = events("track")
		assert_eq(logs.size(), 1, "D-113: um log reflexo/track no inicio (%s)" % elo)
		if not logs.is_empty():
			var d: Dictionary = data_of(logs[0])
			for k: String in ["seed", "length", "sections", "elements"]:
				assert_true(d.has(k), "log track traz '%s'" % k)
			assert_eq(int(d.get("elements", -1)), track(m).size(), "log track: elements = tamanho de get_track()")
		## Montada uma vez: 2 s depois a pista e a mesma (ids e retangulos).
		var before: Dictionary = _track_by_id(m)
		await wait_physics_frames(frames_of(2.0))
		var after: Dictionary = _track_by_id(m)
		assert_eq(after.size(), before.size(), "D-113 (1): %s: a pista nao muda nem cresce durante a partida" % elo)
		var moved: int = 0
		for id: int in before:
			if not after.has(id) or (_rect(before[id]) as Rect2).position.distance_to(_rect(after[id]).position) > 0.0001:
				moved += 1
		assert_eq(moved, 0, "D-113 (1): %s: nenhum elemento da pista se move" % elo)
		drop(m)


func test_d113_elementos_parados_e_estrada_nao_corre() -> void:
	var m: Node = await game_mode("ouro", 3, {"augments": "off"}, true)
	if not _ready_track(m):
		return
	var p: Player = player(m)
	var by_id: Dictionary = _track_by_id(m)
	var start: Vector3 = p.global_position
	var off0: float = road_offset(m)
	var seen: Dictionary = {}
	var moved_patch: Array[String] = []
	var not_in_track: Array[String] = []
	for i: int in frames_of(3.0):
		await tick_frames(1)
		assert_almost_eq(road_speed(m), 0.0, 0.0001, "D-113 (1): a estrada nao corre sozinha (get_road_speed = 0)")
		for v: Variant in patches(m):
			var d: Dictionary = v as Dictionary
			var id: int = int(d.get("id", -1))
			var r: Rect2 = rect_of(d)
			if seen.has(id) and (seen[id] as Rect2).position.distance_to(r.position) > 0.0001 and moved_patch.size() < 5:
				moved_patch.append("id %d" % id)
			seen[id] = r
			if not by_id.has(id):
				if not_in_track.size() < 5:
					not_in_track.append("id %d" % id)
			elif _rect(by_id[id]).position.distance_to(r.position) > 0.001 and not_in_track.size() < 5:
				not_in_track.append("id %d em outro lugar" % id)
		if road_speed(m) > 0.0001:
			break
	assert_almost_eq(road_offset(m), off0, 0.0001, "D-113 (1): road_offset parado")
	assert_true(moved_patch.is_empty(), "D-113 (1): elementos parados no mundo: %s" % [moved_patch])
	assert_true(not_in_track.is_empty(), "D-113: os elementos ativos sao os da pista montada, no mesmo lugar: %s" % [not_in_track])
	assert_true(flat(p.global_position).distance_to(flat(start)) < 0.001,
		"D-113 (2): parada, ela nao e arrastada nem empurrada pela estrada (andou %.3f m)" % flat(p.global_position).distance_to(flat(start)))


func test_d113_mesma_seed_mesma_pista() -> void:
	var sigs: Array[String] = []
	for sd: int in [21, 21, 22]:
		var m: Node = await game_mode("esmeralda", sd, {"augments": "off"})
		if not _ready_track(m):
			drop(m)
			return
		var parts: PackedStringArray = []
		for e: Dictionary in track(m):
			var r: Rect2 = _rect(e)
			parts.append("%s:%d:%.3f,%.3f,%.3f,%.3f:%s" % [str(e.get("type", "")), int(e.get("section", 0)),
				r.position.x - origin_s(m) * dir2(m).x, r.position.y - origin_s(m) * dir2(m).y, r.size.x, r.size.y, str(e.get("needs", ""))])
		for rg: Variant in m.call(&"get_track_rings") as Array:
			var pos: Vector3 = (rg as Dictionary).get("position", Vector3.ZERO) as Vector3
			parts.append("ring:%.2f,%.2f" % [prog_of(m, flat(pos)), cross_of(m, flat(pos))])
		sigs.append("|".join(parts))
		drop(m)
	assert_eq(sigs[0], sigs[1], "D-113 (1): mesma semente, mesma pista (elementos e argolas)")
	assert_ne(sigs[0], sigs[2], "D-113 (1): outra semente, outra pista")


func test_d113_dificuldade_sobe_ao_longo_da_pista() -> void:
	for elo: String in ["ouro", "desafiante"]:
		var m: Node = await game_mode(elo, 3, {"augments": "off"})
		if not _ready_track(m):
			drop(m)
			return
		var count: int = mini(int(m.call(&"get_section_count")), SECTIONS_CHECKED)
		var blockers: Array[int] = []
		var last_level: int = steps().size() - 1
		for n: int in range(1, count + 1):
			var nb: int = 0
			var nh: int = 0
			var kinds: Dictionary = {}
			var needs: Dictionary = {}
			var rows: Dictionary = {}
			for e: Dictionary in track(m):
				if int(e.get("section", 0)) != n:
					continue
				var ty: String = str(e.get("type", ""))
				if ty == "barreira":
					nb += 1
				elif ty == "buraco":
					nh += 1
				if ty != "rampa":
					kinds[ty] = true
				if str(e.get("needs", "")) != "":
					needs[str(e.get("needs", ""))] = int(needs.get(str(e.get("needs", "")), 0)) + 1
					continue
				if ty in BLOCKERS:
					var key: int = int(roundf(prog_span(m, _rect(e)).x * 4.0))
					rows[key] = int(rows.get(key, 0)) | lanes_of_span(span(_rect(e), cross2(m)))
			assert_true(nb >= int(pv_at("min_barriers", n)), "D-113 (4): %s trecho %d: %d barreiras (min %d)" % [elo, n, nb, int(pv_at("min_barriers", n))])
			assert_true(nh >= int(pv_at("min_holes", n)), "D-113 (4): %s trecho %d: %d buracos (min %d)" % [elo, n, nh, int(pv_at("min_holes", n))])
			blockers.append(nb + nh)
			## Degrau do trecho n = n - 1 (limitado): a curva da D-109 ao longo da distancia.
			var lv: int = mini(n - 1, last_level)
			var worst: int = 0
			for k: int in rows:
				worst = maxi(worst, popcount5(int(rows[k])))
			var cap: int = eff_max_blocked(elo, lv)
			var ent: Resource = entry(elo)
			if ent != null and "max_blocked_lanes" in ent:
				cap = mini(cap, int(ent.get("max_blocked_lanes")))
			assert_true(worst <= cap, "D-112/D-113: %s trecho %d: no maximo %d faixas bloqueadas por linha (degrau %d e teto do elo), achei %d" % [elo, n, cap, lv, worst])
			assert_true(kinds.size() <= maxi(eff_mix(elo, lv), 2), "D-113: %s trecho %d: tipos misturados <= mix do degrau %d (+ a estreia): %s" % [elo, n, lv, kinds.keys()])
			var sk: int = int(steps()[lv]["skills"])
			assert_true(needs.size() <= sk, "D-113: %s trecho %d: trechos de habilidade <= skills do degrau (%d): %s" % [elo, n, sk, needs])
			if sk >= 1:
				assert_gt(needs.size(), 0, "D-113: %s trecho %d: degrau com skills >= 1 tem trecho de habilidade" % [elo, n])
		if blockers.size() >= 2:
			assert_gt(blockers[blockers.size() - 1], blockers[0], "D-113 (1): %s: o trecho %d tem mais bloqueios que o 1 (%s)" % [elo, blockers.size(), blockers])
		## D-109 (estreia, agora na pista): do trecho 2 em diante, o primeiro padrao (pattern_seq)
		## com um tipo que ainda nao apareceu na pista vem sozinho (so esse tipo, fora a rampa).
		var seen: Dictionary = {}
		var seqs: Dictionary = {}
		for e: Dictionary in track(m):
			var sq: int = int(e.get("pattern_seq", -1))
			if not seqs.has(sq):
				seqs[sq] = {"section": int(e.get("section", 0)), "types": {}, "p": prog_span(m, _rect(e)).x}
			(seqs[sq]["types"] as Dictionary)[str(e.get("type", ""))] = true
			seqs[sq]["p"] = minf(float(seqs[sq]["p"]), prog_span(m, _rect(e)).x)
		var order_seq: Array = seqs.keys()
		order_seq.sort_custom(func(a: Variant, b: Variant) -> bool: return float(seqs[a]["p"]) < float(seqs[b]["p"]))
		for sq: Variant in order_seq:
			var info: Dictionary = seqs[sq]
			var tys: Dictionary = info["types"]
			var fresh: Array = []
			for ty: String in tys:
				if ty != "rampa" and not seen.has(ty):
					fresh.append(ty)
			if int(info["section"]) >= 2 and not fresh.is_empty():
				var others: int = 0
				for ty2: String in tys:
					if ty2 != "rampa" and not fresh.has(ty2):
						others += 1
				assert_true(fresh.size() == 1 and others == 0, "D-109/D-113: %s: estreia de %s no trecho %d vem sozinha (padrao com %s)" % [elo, fresh, int(info["section"]), tys.keys()])
			for ty3: String in tys:
				seen[ty3] = true
		drop(m)


# =============================================================================
# (5) Area sempre larga
# =============================================================================

func test_d113_area_larga_em_toda_a_pista() -> void:
	for elo: String in ["ferro", "ouro", "desafiante"]:
		for sd: int in [1, 2]:
			var m: Node = await game_mode(elo, sd, {"augments": "off"})
			if not _ready_track(m):
				drop(m)
				return
			assert_eq(int(m.call(&"get_lane_count")), D113_LANES, "D-112/D-113: 5 faixas")
			assert_almost_eq(float(m.call(&"get_lane_width")), D113_LANE_W, 0.001, "D-112/D-113: faixas de 4,5 m")
			var length: float = float(m.call(&"get_track_length"))
			var spans: Array[Dictionary] = []
			for e: Dictionary in track(m):
				if str(e.get("type", "")) in BLOCKERS:
					spans.append({"p": prog_span(m, _rect(e)), "mask": lanes_of_span(span(_rect(e), cross2(m))),
						"needs": str(e.get("needs", "")), "type": str(e.get("type", "")), "rect": _rect(e)})
			var bad: Array[String] = []
			var walls: Array[Dictionary] = []
			var p: float = 0.0
			while p < length:
				var mask: int = 0
				var skill: String = ""
				for sp: Dictionary in spans:
					var ps: Vector2 = sp["p"]
					if ps.y <= p or ps.x >= p + 0.25:
						continue
					mask |= int(sp["mask"])
					if str(sp["needs"]) != "":
						skill = str(sp["needs"])
				var free: int = D113_LANES - popcount5(mask)
				if free < D113_MIN_FREE and skill == "" and bad.size() < 6:
					bad.append("prog %.2f: %d faixas livres" % [p, free])
				if free == 0 and skill != "" and (walls.is_empty() or p - float(walls[walls.size() - 1]["p"]) > 1.0):
					walls.append({"p": p, "needs": skill})
				p += 0.25
			assert_true(bad.is_empty(), "D-113 (5): %s seed %d: >= 2 faixas livres em todo ponto fora dos trechos de habilidade: %s" % [elo, sd, bad])
			## Paredes de habilidade (D-109) com a saida pela habilidade, agora andando (sem estrada).
			for wl: Dictionary in walls:
				var need: String = str(wl["needs"])
				for sp: Dictionary in spans:
					var ps2: Vector2 = sp["p"]
					if str(sp["needs"]) != need or absf(ps2.x - float(wl["p"])) > 0.5:
						continue
					var depth: float = ps2.y - ps2.x
					match need:
						"investida":
							assert_eq(str(sp["type"]), "barreira", "investida: so barreiras")
							assert_true(depth + 2.0 * body() <= kv("e_dash_distance") + 0.01, "investida: profundidade %.2f + corpo cabe no dash" % depth)
						"pulo":
							var air: float = 2.0 * sqrt(2.0 * kv("space_jump_apex") / maxf(kv("space_jump_gravity"), 0.01))
							assert_true(depth + 2.0 * body() <= air * speed(elo) + 0.01, "pulo: profundidade %.2f + corpo cabe no ar do Espaco andando (%.2f m)" % [depth, air * speed(elo)])
						"gancho":
							var ok: bool = false
							for rg: Variant in m.call(&"get_track_rings") as Array:
								var rp: Vector3 = (rg as Dictionary).get("position", Vector3.ZERO) as Vector3
								var rprog: float = prog_of(m, flat(rp))
								if rprog >= ps2.y + body() + 0.3 - 0.01 and rprog <= ps2.y + kv("r_hook_range") - 1.0:
									ok = true
							assert_true(ok, "gancho: argola parada alem da parede, ao alcance (prog %.1f)" % ps2.y)
			drop(m)


# =============================================================================
# Pool e culling (D-002)
# =============================================================================

func test_d113_pool_e_culling() -> void:
	var m: Node = await game_mode("desafiante", 4, {"augments": "off"}, true)
	if not _ready_track(m):
		return
	var tr: Node = m.get_node_or_null(NODE_NAME)
	if tr == null:
		fail_test("sem o no %s" % NODE_NAME)
		return
	var total: int = track(m).size()
	var ahead: float = float(pv("active_ahead"))
	var behind: float = float(pv("active_behind"))
	var worst_active: int = 0
	var out_window: Array[String] = []
	var nodes0: int = -1
	var obj0: int = -1
	var st: Dictionary = {"s0": 0.0}
	var prev: Vector2 = flat(player(m).global_position)
	for f: int in frames_of(40.0):
		walk_tick(m, "desafiante", st, f)
		await tick_frames(1)
		walk_measure(m, st, prev)
		prev = flat(player(m).global_position)
		var me_p: float = prog_of(m, prev)
		var act: Array = patches(m)
		worst_active = maxi(worst_active, act.size())
		for v: Variant in act:
			var ps: Vector2 = prog_span(m, rect_of(v as Dictionary))
			if (ps.y < me_p - behind - 1.0 or ps.x > me_p + ahead + 1.0) and out_window.size() < 5:
				out_window.append("prog %.1f..%.1f com ela em %.1f" % [ps.x, ps.y, me_p])
		if f == frames_of(8.0):
			nodes0 = count_nodes(tr)
			obj0 = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_true(out_window.is_empty(), "D-113/D-002: so os elementos perto dela ficam ativos (janela -%.0f..+%.0f m): %s" % [behind, ahead, out_window])
	assert_lt(worst_active, total, "D-113/D-002: culling: ativos (%d) < pista inteira (%d)" % [worst_active, total])
	assert_true(worst_active <= 52, "D-002: no maximo 52 elementos ativos (pool de slots), achei %d" % worst_active)
	assert_true(count_nodes(tr) <= nodes0, "D-002: nos do terreno nao crescem andando pela pista (%d -> %d)" % [nodes0, count_nodes(tr)])
	var obj1: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_true(obj1 <= obj0 + 8, "D-002: Objects nao crescem andando pela pista (%d -> %d)" % [obj0, obj1])


# =============================================================================
# (2) Ela anda; a camera segue; comandos sempre movem
# =============================================================================

func test_d113_ela_anda_e_a_camera_segue() -> void:
	for ws: int in [1, 4]:
		var m: Node = await game_mode("ouro", 6, {"augments": "off", "spawn": "manual", "wave_start": ws}, true)
		if not _ready_track(m):
			return
		var p: Player = player(m)
		var cam: Camera3D = cam_of(m)
		var me0: Vector2 = flat(p.global_position)
		var prog0: float = prog_of(m, me0)
		if ws > 1:
			assert_almost_eq(prog0, section_range(m, ws).x - breather_len(), 0.3, "wave_start %d: ela comeca no respiro antes do trecho %d" % [ws, ws])
		assert_true(walkable(m, me0.x, me0.y), "D-113: o ponto de partida e andavel (wave_start %d)" % ws)
		await wait_physics_frames(SETTLE)
		var gap0: float = along_of(m, flat(cam.global_position)) - along_of(m, flat(p.global_position))
		var y0: float = screen_y(cam, p.global_position)
		var c: float = cross_of(m, me0)
		var goal: Vector3 = at(m, origin_s(m) - (prog0 + 5.0), c)
		p.command_move(goal)
		await tick_frames(1)
		assert_gt(prog_of(m, flat(p.global_position)), prog0, "D-113 (2): a ordem de andar para a frente move no quadro seguinte")
		await wait_until(func() -> bool: return flat(p.global_position).distance_to(flat(goal)) < 0.05, 5.0 / speed("ouro") + 1.0)
		assert_true(flat(p.global_position).distance_to(flat(goal)) < 0.05,
			"D-113 (2): ela anda 5 m para a frente pela pista (falta %.2f m)" % flat(p.global_position).distance_to(flat(goal)))
		await wait_physics_frames(SETTLE)
		var gap1: float = along_of(m, flat(cam.global_position)) - along_of(m, flat(p.global_position))
		assert_almost_eq(gap1, gap0, 0.3, "D-113 (2): a camera da estrada a segue para a frente (atras dela a mesma distancia)")
		assert_almost_eq(screen_y(cam, p.global_position), y0, 0.03, "D-113 (2): ela continua no mesmo lugar da tela (terco de baixo)")
		assert_gte(screen_y(cam, p.global_position), 2.0 / 3.0 - 0.02, "D-112: heroina no terco de baixo")


const SETTLE: int = 90


func test_d113_comandos_de_movimento_sempre_movem() -> void:
	## Longe da origem (trecho 4), no respiro antes dele (nada parado no caminho): cada comando
	## produz movimento (D-113 (2)): botao direito, Q, E, Espaco, D (Flash).
	var kinds: PackedStringArray = ["move", "q", "e", "space", "flash"]
	for kind: String in kinds:
		var m: Node = await game_mode("ouro", 6, {"augments": "off", "spawn": "manual", "wave_start": 4}, true)
		if not _ready_track(m):
			return
		var p: Player = player(m)
		var me: Vector2 = flat(p.global_position)
		var prog0: float = prog_of(m, me)
		var ahead: Vector3 = at(m, origin_s(m) - (prog0 + 3.0), cross_of(m, me))
		var side: Vector3 = at(m, origin_s(m) - prog0, cross_of(m, me) + 3.0)
		match kind:
			"move":
				p.command_move(side)
			"q":
				p.call(&"cast_q", side)
			"e":
				p.call(&"cast_e_dash", ahead)
			"space":
				p.call(&"cast_space_jump")
			"flash":
				p.call(&"cast_flash", side)
		var moved: float = 0.0
		var air: bool = false
		for i: int in 20:
			await tick_frames(1)
			moved = maxf(moved, flat(p.global_position).distance_to(me))
			air = air or p.is_airborne()
		if kind == "space":
			assert_true(air, "D-113 (2): Espaco pula longe da origem (trecho 4)")
		else:
			assert_gt(moved, 0.5, "D-113 (2): '%s' move a heroina longe da origem (andou %.2f m)" % [kind, moved])
		if kind == "e":
			assert_gt(prog_of(m, flat(p.global_position)), prog0 + 0.8 * kv("e_dash_distance"), "D-106/D-113: E avanca para a frente pela pista")


func test_d113_e_nunca_para_tras() -> void:
	var m: Node = await game_mode("ouro", 8, {"augments": "off", "spawn": "manual", "wave_start": 2}, true)
	if not _ready_track(m):
		return
	var p: Player = player(m)
	for aim: Vector2 in [Vector2(0.0, 6.0), Vector2(6.0, 0.5), Vector2(-6.0, 0.5), Vector2(1.0, -6.0)]:
		await wait_until(func() -> bool: return p.cooldown_remaining("e") <= 0.0, 10.0)
		var me: Vector2 = flat(p.global_position)
		var prog0: float = prog_of(m, me)
		## aim.x = atravessado, aim.y = adiante (negativo = cursor para tras).
		p.call(&"cast_e_dash", at(m, origin_s(m) - (prog0 + aim.y), cross_of(m, me) + aim.x))
		var worst: float = prog0
		for i: int in frames_of(0.8):
			await tick_frames(1)
			worst = minf(worst, prog_of(m, flat(p.global_position)))
		assert_true(worst >= prog0 - 0.001, "D-106/D-111/D-113: o E nunca a leva para tras (cursor %s: %.3f m para tras)" % [aim, prog0 - worst])


# =============================================================================
# (3) Mare
# =============================================================================

func test_d113_mare_avanca_e_empurra_para_frente() -> void:
	Log.clear_buffer()
	var m: Node = await game_mode("ouro", 6, {"augments": "off", "spawn": "manual"}, true)
	if not _ready_track(m):
		return
	var p: Player = player(m)
	var prog0: float = prog_of(m, flat(p.global_position))
	var t0: float = float(m.call(&"get_tide_progress"))
	assert_almost_eq(t0, prog0 - float(pv("tide_start_gap")), 0.2, "D-113 (3): a mare comeca tide_start_gap m atras dela")
	var last_t: float = t0
	var back: int = 0
	var hit_frames: Array[int] = []
	var pushes: Array[float] = []
	var prev_prog: float = prog0
	var window: Array[float] = [t0]
	var slow: Array[String] = []
	for i: int in frames_of(20.0):
		await tick_frames(1)
		var tp: float = float(m.call(&"get_tide_progress"))
		if tp < last_t - 0.0001:
			back += 1
		last_t = tp
		window.append(tp)
		if window.size() > frames_of(1.0):
			var adv: float = tp - window[0]
			window.remove_at(0)
			var sec: int = maxi(1, int(m.call(&"get_wave")))
			if adv < pv_at("tide_speed", sec) * 1.0 - 0.05 and slow.size() < 4:
				slow.append("q%d: %.2f m/s (min %.2f)" % [Engine.get_physics_frames(), adv, pv_at("tide_speed", sec)])
		var pr: float = prog_of(m, flat(p.global_position))
		assert_true(pr >= prev_prog - 0.001, "D-113 (3): a mare nunca a empurra para tras (%.3f -> %.3f)" % [prev_prog, pr])
		if pr > prev_prog + 0.05:
			pushes.append(pr - prev_prog)
		prev_prog = pr
	assert_eq(back, 0, "D-113 (3): a mare so avanca")
	assert_true(slow.is_empty(), "D-113 (3): a mare avanca pelo menos tide_speed do trecho: %s" % [slow])
	var tide_hits: Array[Dictionary] = []
	for e: Dictionary in events("hit"):
		if str(data_of(e).get("type", "")) == "mare":
			tide_hits.append(e)
	assert_gt(tide_hits.size(), 0, "D-113 (3): parada, a mare a alcanca: log reflexo/hit com type 'mare'")
	var push_total: float = 0.0
	for v: float in pushes:
		push_total += v
	assert_true(push_total >= 0.8 * float(pv("tide_push")), "D-113 (3): encostar na mare a empurra para a frente (>= %.1f m, andou %.2f)" % [0.8 * float(pv("tide_push")), push_total])
	for i: int in range(1, tide_hits.size()):
		assert_true(frame_of(tide_hits[i]) - frame_of(tide_hits[i - 1]) >= frames_of(float(pv("tide_hit_cooldown"))) - 1,
			"D-113 (3): no maximo um acerto da mare a cada tide_hit_cooldown")
	assert_gte(hits(m), tide_hits.size(), "D-113 (3): o acerto da mare conta nos acertos da partida")
	assert_true(prog_of(m, flat(p.global_position)) > float(m.call(&"get_tide_progress")), "D-113 (3): depois do empurrao ela fica a frente da mare")


func test_d113_mare_nunca_prende_contra_obstaculo() -> void:
	## Parada logo atras de uma barreira do trecho 1: a mare a empurra para um lugar livre (nunca
	## para dentro da barreira nem a deixa presa entre a mare e ela) e depois ela anda.
	Log.clear_buffer()
	var m: Node = await game_mode("ouro", 6, {"augments": "off", "spawn": "manual"}, true)
	if not _ready_track(m):
		return
	var bar: Dictionary = {}
	for e: Dictionary in track(m):
		if str(e.get("type", "")) == "barreira" and int(e.get("section", 0)) == 1:
			bar = e
			break
	if bar.is_empty():
		fail_test("D-113 (4): o trecho 1 nao tem barreira (seed 6)")
		return
	var ps: Vector2 = prog_span(m, _rect(bar))
	var cs: Vector2 = span(_rect(bar), cross2(m))
	var c: float = (cs.x + cs.y) * 0.5
	teleport(m, ps.x - body() - 0.05, c)
	var p: Player = player(m)
	var got: bool = await wait_until(_tide_hit_logged, 40.0)
	assert_true(got, "D-113 (3): a mare chegou nela")
	await tick_frames(2)
	var me: Vector2 = flat(p.global_position)
	for b: Dictionary in live_blockers(m):
		assert_true(rect_dist(me, b["rect"] as Rect2) >= body() - 0.01, "D-113 (3): empurrada pela mare, nunca dentro de um bloqueio")
	assert_true(absf(cross_of(m, me)) <= D113_HALF - body() + 0.01, "D-113 (3): empurrada, continua na estrada")
	assert_gt(prog_of(m, me), float(m.call(&"get_tide_progress")), "D-113 (3): empurrada para a frente da mare (sem ficar presa entre a mare e a barreira)")
	var side: Vector3 = at(m, along_of(m, me), cross_of(m, me) + (3.0 if cross_of(m, me) < 0.0 else -3.0))
	p.command_move(side)
	await tick_frames(5)
	assert_gt(flat(p.global_position).distance_to(me), 0.05, "D-113 (3): depois do empurrao ela anda (nao ficou presa)")


# =============================================================================
# (4) Perigos desenhados enquanto ela anda (regras da D-110)
# =============================================================================

func _hazard_walk(elo: String, seed_value: int, sections: int, extra: Dictionary = {}) -> Dictionary:
	Log.clear_buffer()
	var cfg: Dictionary = {"augments": "off"}
	cfg.merge(extra, true)
	var m: Node = await game_mode(elo, seed_value, cfg)
	if not _ready_track(m):
		drop(m)
		return {}
	var blocked: Array[int] = [0]
	var cb: Callable = func(mm: Node, _rec: Dictionary) -> void:
		var all: Array[Object] = []
		for s: Object in mm.call(&"get_active_skills") as Array:
			all.append(s)
		if not all.is_empty() and _walk_free_spot(mm, elo, all, flat(player(mm).global_position)) == Vector2.INF:
			blocked[0] += 1
	var run: Dictionary = await walk_until(m, elo, section_range(m, sections).y, 150.0, cb)
	run["m"] = m
	run["blocked"] = blocked[0]
	return run


func _check_hazards(elo: String, run: Dictionary, top: bool = false) -> void:
	var m: Node = run["m"] as Node
	var by_frame: Dictionary = run["by_frame"]
	var list: Array[Dictionary] = launches()
	var order: PackedStringArray = haz_order()
	assert_gt(list.size(), 0, "D-113 (4): %s: houve projeteis andando pela pista" % elo)
	var first_sec: int = 99
	var bad: Array[String] = []
	var per_wave_types: Dictionary = {}
	for i: int in list.size():
		var l: Dictionary = list[i]
		var rec: Dictionary = rec_at(by_frame, int(l["frame"]))
		if rec.is_empty():
			continue
		var w: int = int(rec["wave"])
		var br: bool = bool(rec["breather"])
		if br or w < 1:
			bad.append("q%d: lancado com ela fora de um trecho (leva %d, respiro %s)" % [int(l["frame"]), w, br])
			continue
		first_sec = mini(first_sec, w)
		var wd: Dictionary = wave_data(w)
		var types: Array = wd.get("hazard_types", []) as Array
		if not (str(l["type"]) in types):
			bad.append("q%d: tipo %s fora dos liberados no trecho %d %s" % [int(l["frame"]), str(l["type"]), w, types])
		if in_air_at(list, i) > int(wd.get("max_in_air", 0)):
			bad.append("q%d: %d no ar (max %d)" % [int(l["frame"]), in_air_at(list, i), int(wd.get("max_in_air", 0))])
		if i > 0 and int(l["frame"]) - int(list[i - 1]["frame"]) < frames_of(float(wd.get("min_interval", 0.0))) - 1:
			bad.append("q%d: %d quadros depois do anterior (min %.2f s)" % [int(l["frame"]), int(l["frame"]) - int(list[i - 1]["frame"]), float(wd.get("min_interval", 0.0))])
		if grid_err(m, float(l["t"])) > dt() + 0.0001:
			bad.append("q%d: fora da batida (%.3f s)" % [int(l["frame"]), grid_err(m, float(l["t"]))])
		var aim: Vector2 = arr_v2(l["aim"])
		var me_prog: float = float(rec["prog"])
		if aim.is_finite():
			if prog_of(m, aim) < me_prog - 2.0:
				bad.append("q%d: mira %.1f m atras dela" % [int(l["frame"]), me_prog - prog_of(m, aim)])
			for e: Dictionary in track(m):
				if str(e.get("type", "")) in BLOCKERS and rect_dist(aim, _rect(e)) < body() + 0.3:
					bad.append("q%d: mira em cima de um obstaculo (id %d)" % [int(l["frame"]), int(e.get("id", -1))])
					break
		var tset: Dictionary = per_wave_types.get(w, {}) as Dictionary
		tset[str(l["type"])] = true
		per_wave_types[w] = tset
	assert_true(bad.is_empty(), "D-113 (4)/D-110: %s: regras dos lancamentos: %s" % [elo, bad.slice(0, 8)])
	assert_eq(first_sec, _hazard_first(), "D-113 (4): %s: o primeiro projetil vem no trecho %d" % [elo, _hazard_first()])
	## Plano dos projeteis por trecho (D-110: degrau proprio H, estreias, mix, limites), agora com
	## os trechos na ordem em que ela entra neles.
	var plan: Dictionary = expected_plan(_hazard_first(), haz_steps().size() - 1 if top else 0, order.size() if top else 0)
	for e: Dictionary in wave_events():
		var d: Dictionary = data_of(e)
		var n: int = int(d.get("wave", 0))
		if not plan.has(n):
			continue
		var want: Dictionary = plan[n]
		assert_eq(int(d.get("hazard_level", -9)), int(want["level"]), "D-110/D-113: %s trecho %d: hazard_level" % [elo, n])
		assert_eq(str(d.get("hazard_new", "?")), str(want["new"]), "D-110/D-113: %s trecho %d: hazard_new" % [elo, n])
		assert_eq(int(d.get("max_in_air", -9)), int(want["in_air"]), "D-110/D-113: %s trecho %d: max_in_air" % [elo, n])
	if not top and per_wave_types.has(_hazard_first()) and not order.is_empty():
		assert_eq((per_wave_types[_hazard_first()] as Dictionary).keys(), [order[0]], "D-110/D-113: %s: o primeiro trecho com projeteis tem um tipo so (%s)" % [elo, order[0]])
	assert_eq(int(run["blocked"]), 0, "D-110/D-113: %s: sempre existe um ponto livre com projeteis no ar (%d quadros sem)" % [elo, int(run["blocked"])])
	for n: int in per_wave_types:
		var f0: int = wave_frame(n)
		var f1: int = breather_frame(n + 1)
		if f0 >= 0 and f1 > f0:
			assert_true(hazard_hits_between(f0, f1) <= BOT_HITS_PER_SECTION, "D-110/D-113: %s: o robo toma <= %d projeteis no trecho %d (tomou %d)" % [elo, BOT_HITS_PER_SECTION, n, hazard_hits_between(f0, f1)])


const BOT_HITS_PER_SECTION: int = 2


func test_d113_projeteis_no_degrau_mais_alto() -> void:
	## Antes test_d110_rota_livre_no_degrau_mais_alto / test_d112_robo_de_escape_na_estrada_larga:
	## com hazard_start no ultimo degrau e todos os tipos, andando pela pista de 22,5 m sempre ha
	## ponto livre e o robo toma no maximo 2 projeteis por trecho.
	var last: int = haz_steps().size() - 1
	var all: int = haz_order().size()
	for elo: String in ["ferro", "desafiante"]:
		var run: Dictionary = await _hazard_walk(elo, 2, 4, {"hazard_start": {"level": last, "debuted": all}})
		if run.is_empty():
			return
		_check_hazards(elo, run, true)
		drop(run["m"] as Node)


func test_d113_projeteis_pela_posicao_dela_ouro() -> void:
	var run: Dictionary = await _hazard_walk("ouro", 7, 5)
	if run.is_empty():
		return
	_check_hazards("ouro", run)
	drop(run["m"] as Node)


func test_d113_projeteis_pela_posicao_dela_desafiante() -> void:
	var run: Dictionary = await _hazard_walk("desafiante", 7, 5)
	if run.is_empty():
		return
	_check_hazards("desafiante", run)
	drop(run["m"] as Node)


func test_d113_parada_no_trecho_os_projeteis_seguem_pelo_tempo() -> void:
	## D-113 (4): "pela posicao e pelo tempo": no respiro antes do trecho 2 nada; parada dentro do
	## trecho 2 eles continuam vindo no tempo.
	Log.clear_buffer()
	var m: Node = await game_mode("ouro", 12, {"augments": "off", "wave_start": 2}, true)
	if not _ready_track(m):
		return
	await wait_physics_frames(frames_of(2.0))
	assert_eq(events("warn").size(), 0, "D-113 (4): parada no respiro antes do trecho 2, nenhum projetil")
	var r: Vector2 = section_range(m, 2)
	var spot: float = -INF
	var probe: float = r.x + 1.5
	while probe < r.y - 1.0 and spot == -INF:
		for c: float in [-9.0, -4.5, 0.0, 4.5, 9.0]:
			var ok: bool = true
			var q3: Vector3 = at(m, origin_s(m) - probe, c)
			for e: Dictionary in track(m):
				if str(e.get("type", "")) in BLOCKERS and rect_dist(Vector2(q3.x, q3.z), _rect(e)) < body() + 0.5:
					ok = false
			if ok:
				spot = c
				break
		if spot == -INF:
			probe += 0.5
	teleport(m, probe, spot)
	await wait_physics_frames(frames_of(8.0))
	var warns: Array[Dictionary] = events("warn")
	assert_gte(warns.size(), 2, "D-113 (4): parada dentro do trecho 2, os projeteis seguem vindo pelo tempo (%d em 8 s)" % warns.size())
	for e: Dictionary in warns:
		assert_eq(str(data_of(e).get("type", "")), haz_order()[0] if not haz_order().is_empty() else "", "D-110: no trecho 2 so o primeiro tipo")


# =============================================================================
# (7) Levas como trechos: "Leva N" pela posicao; turnos e cartas
# =============================================================================

func test_d113_leva_e_respiro_pela_posicao_dela() -> void:
	Log.clear_buffer()
	var m: Node = await game_mode("ouro", 9, {"augments": "off", "spawn": "manual"}, true)
	if not _ready_track(m):
		return
	assert_ne(banner_text(m, "Leva 1"), "", "D-113 (7): no comeco (antes do trecho 1) o aviso 'Leva 1' aparece")
	await wait_physics_frames(frames_of(1.0))
	assert_eq(wave_events().size(), 0, "D-113 (7): parada antes do trecho 1, a leva 1 nao comeca pelo tempo")
	var r1: Vector2 = section_range(m, 1)
	var r2: Vector2 = section_range(m, 2)
	var banner_bad: Array[String] = []
	var cb: Callable = func(mm: Node, rec: Dictionary) -> void:
		var pr: float = float(rec["prog"])
		var in1: bool = pr >= r1.x and pr < r1.y
		var inb: bool = pr >= r1.y and pr < r2.x
		if in1 and (int(rec["wave"]) != 1 or bool(rec["breather"])) and banner_bad.size() < 4:
			banner_bad.append("prog %.1f no trecho 1 mas get_wave %d respiro %s" % [pr, int(rec["wave"]), rec["breather"]])
		if inb and (int(rec["wave"]) != 2 or not bool(rec["breather"])) and banner_bad.size() < 4:
			banner_bad.append("prog %.1f no respiro mas get_wave %d respiro %s" % [pr, int(rec["wave"]), rec["breather"]])
		if inb and banner_text(mm, "Leva 2") == "" and banner_bad.size() < 4:
			banner_bad.append("prog %.1f no respiro sem o aviso 'Leva 2'" % pr)
		if in1 and pr > r1.x + 4.0 and banner_text(mm, "Leva ") != "" and banner_bad.size() < 4:
			banner_bad.append("prog %.1f no meio do trecho 1 com o aviso" % pr)
	var run: Dictionary = await walk_until(m, "ouro", r2.x + 1.0, 60.0, cb)
	assert_true(banner_bad.is_empty(), "D-113 (7): leva/respiro e aviso pela posicao: %s" % [banner_bad])
	var by_frame: Dictionary = run["by_frame"]
	var f1: int = wave_frame(1)
	assert_gte(f1, 0, "D-113 (7): log wave 1 quando ela entra no trecho 1")
	if f1 >= 0:
		var rec: Dictionary = rec_at(by_frame, f1)
		if not rec.is_empty():
			assert_almost_eq(float(rec["prog"]), r1.x, speed("ouro") * dt() * 2.0 + 0.3, "D-113 (7): a leva 1 comeca quando ela cruza o inicio do trecho 1")
		var d: Dictionary = wave_data(1)
		for k: String in ["wave", "level", "hazards", "hazard_level", "hazard_types", "max_in_air", "min_interval"]:
			assert_true(d.has(k), "log wave continua com '%s'" % k)
	var fb: int = breather_frame(2)
	assert_gte(fb, 0, "D-113 (7): log breather (next_wave 2) quando ela sai do trecho 1")
	if fb >= 0:
		var rec2: Dictionary = rec_at(by_frame, fb)
		if not rec2.is_empty():
			assert_almost_eq(float(rec2["prog"]), r1.y, speed("ouro") * dt() * 2.0 + 0.3, "D-113 (7): o respiro comeca quando ela cruza o fim do trecho 1")


func test_d113_turnos_e_cartas_continuam() -> void:
	var rs: float = 10.0
	var m: Node = await game_mode("ouro", 2, {"augments": "auto", "round_seconds": rs, "spawn": "manual"}, true)
	if not _ready_track(m):
		return
	var run: Dictionary = await walk_until(m, "ouro", INF, 2.0 * rs + 1.0)
	assert_gte(int(m.call(&"get_round")), 2, "D-068: os turnos continuam pelo tempo andando pela pista")
	assert_true(bool(m.call(&"is_choosing_augment")), "D-068: a oferta de cartas abre no fim do turno 2")
	var p: Player = player(m)
	var pos: Vector3 = p.global_position
	var tide: float = float(m.call(&"get_tide_progress"))
	await wait_physics_frames(60)
	assert_almost_eq(float(m.call(&"get_tide_progress")), tide, 0.0001, "D-113: durante a escolha a mare nao anda")
	assert_true(flat(p.global_position).distance_to(flat(pos)) < 0.001, "D-113: durante a escolha ela nao e movida")
	m.call(&"choose_augment", 0)
	await wait_physics_frames(30)
	assert_gt(float(m.call(&"get_tide_progress")), tide, "D-113: depois da carta a mare volta a andar")
	assert_gt(int(run["recs"].size()), 0, "o robo andou")


# =============================================================================
# (7) Argolas e rampas paradas na pista
# =============================================================================

func test_d113_argolas_paradas_na_pista_e_gancho() -> void:
	var m: Node = await game_mode("ouro", 5, {"augments": "off", "spawn": "manual"}, true)
	if not _ready_track(m):
		return
	var rings: Array = m.call(&"get_track_rings") as Array
	assert_gt(rings.size(), 0, "D-113 (7): a pista tem argolas paradas")
	var count: int = mini(int(m.call(&"get_section_count")), SECTIONS_CHECKED)
	for n: int in range(1, count + 1):
		var r: Vector2 = section_range(m, n)
		var k: int = 0
		for rg: Variant in rings:
			var pr: float = prog_of(m, flat((rg as Dictionary).get("position", Vector3.ZERO) as Vector3))
			if pr >= r.x and pr <= r.y:
				k += 1
		assert_gt(k, 0, "D-106/D-113: argolas com frequencia: pelo menos uma no trecho %d" % n)
	for rg: Variant in rings:
		var rp: Vector3 = (rg as Dictionary).get("position", Vector3.ZERO) as Vector3
		for e: Dictionary in track(m):
			if str(e.get("type", "")) in BLOCKERS and str(e.get("needs", "")) == "":
				assert_true(rect_dist(flat(rp), _rect(e)) >= body(), "D-106: argola nunca em cima de outra ameaca")
	## Gancho: 3 m atras de uma argola do trecho 2, R prende nela.
	var target: Dictionary = {}
	var r2: Vector2 = section_range(m, 2)
	for rg: Variant in rings:
		var pr2: float = prog_of(m, flat((rg as Dictionary).get("position", Vector3.ZERO) as Vector3))
		if pr2 >= r2.x and pr2 <= r2.y:
			target = rg as Dictionary
			break
	if target.is_empty():
		return
	var tp: Vector3 = target.get("position", Vector3.ZERO) as Vector3
	var before: Vector3 = tp
	await wait_physics_frames(30)
	for rg: Variant in m.call(&"get_rings") as Array:
		if int((rg as Dictionary).get("id", -1)) == int(target.get("id", -2)):
			assert_true(flat((rg as Dictionary).get("position", Vector3.ZERO) as Vector3).distance_to(flat(before)) < 0.5, "D-113: a argola fica parada (so balanca de leve)")
	teleport(m, prog_of(m, flat(tp)) - 3.0, cross_of(m, flat(tp)))
	await tick_frames(2)
	var p: Player = player(m)
	p.call(&"cast_r")
	await wait_physics_frames(3)
	assert_true(p.is_hooked(), "D-106/D-113: R prende na argola parada ao alcance")


func test_d113_rampa_parada_e_salto() -> void:
	for sd: int in [5, 6, 7, 8, 9]:
		Log.clear_buffer()
		var m: Node = await game_mode("ouro", sd, {"augments": "off", "spawn": "manual"})
		if not _ready_track(m):
			drop(m)
			return
		var ramp: Dictionary = {}
		for e: Dictionary in track(m):
			if str(e.get("type", "")) == "rampa":
				ramp = e
				break
		if ramp.is_empty():
			drop(m)
			continue
		var ps: Vector2 = prog_span(m, _rect(ramp))
		var cs: Vector2 = span(_rect(ramp), cross2(m))
		var c: float = (cs.x + cs.y) * 0.5
		teleport(m, ps.x - 1.5, c)
		var p: Player = player(m)
		p.command_move(at(m, origin_s(m) - (ps.y + 4.0), c))
		var air: bool = false
		for i: int in frames_of(3.0):
			await tick_frames(1)
			air = air or p.is_airborne()
		assert_true(air, "D-085/D-097/D-113: andando pela rampa parada ela salta")
		assert_gt(events("jump").size(), 0, "D-113: log reflexo/jump ao sair da rampa")
		drop(m)
		return
	fail_test("D-113: nenhuma rampa na pista com as seeds 5-9 (ouro tem rampa nos tipos)")


# =============================================================================
# Guardas
# =============================================================================

func test_d113_guarda_estrada_desligada_manual_e_waves_false_sem_pista() -> void:
	for cfg: Dictionary in [{"terrain": "off"}, {"terrain": "manual"}, {"terrain": "auto", "waves": false}]:
		var full: Dictionary = {"elo": "ouro", "spawn": "manual", "seed": 3}
		full.merge(cfg, true)
		var m: Node = await mode(full, false)
		if m == null:
			return
		if m.has_method("get_track"):
			assert_eq((m.call(&"get_track") as Array).size(), 0, "D-113: %s sem pista montada" % [cfg])
		if m.has_method("get_tide_progress"):
			var t0: float = float(m.call(&"get_tide_progress"))
			await wait_physics_frames(30)
			assert_almost_eq(float(m.call(&"get_tide_progress")), t0, 0.0001, "D-113: %s sem mare" % [cfg])
		drop(m)
	var k: Node = spawn_mode(KITING_SCENE, {"elo": "ouro"})
	await wait_physics_frames(2)
	if k != null:
		assert_null(k.get_node_or_null(NODE_NAME), "Kiting sem a estrada/pista")
