extends "res://tests/_support/estrada_d088.gd"
## D-088 (refina a D-085), parte de DADOS: curva de velocidade por elo (1), faixas por elo (2),
## biblioteca de padroes montados com saida garantida e um tipo novo por vez (3), rampa com
## proposito e salto que alcanca o bloqueio (4), densidade que nao cresce com a velocidade (7),
## e ver chegar na velocidade maxima (D-055). O comportamento em jogo esta em
## test_terreno_reflexo_fluxo.gd. Contrato: tests/CONTRATO_terreno_reflexo.md (secao D-088).

const EPS: float = 0.001


# =============================================================================
# (1) Curva de velocidade e (2) faixas: dados por elo
# =============================================================================

func test_d088_dados_por_elo() -> void:
	if not d088_ok("bronze"):
		return
	var prev: String = ""
	for elo: String in Rules.ELOS:
		var start: float = e_num(elo, "road_speed")
		var step: float = e_num(elo, "road_speed_step")
		var top: float = e_num(elo, "road_speed_max")
		var n: int = lanes_of(elo)
		assert_between(n, 3, 5, "%s: lane_count 3..5" % elo)
		assert_almost_eq(e_num(elo, "lane_count"), float(n), EPS, "%s: lane_count inteiro" % elo)
		assert_gt(step, 0.0, "%s: a estrada acelera a cada turno (road_speed_step > 0)" % elo)
		assert_lte(step, 3.0, "%s: road_speed_step <= 3 m/s por turno" % elo)
		assert_gte(top, start + step - EPS, "%s: teto acima da inicial (pelo menos um degrau)" % elo)
		assert_lte(top, 12.0, "%s: teto <= 12 m/s" % elo)
		assert_gte(start + step * float(MATCH_ROUNDS - 1), top - EPS,
			"%s: chega ao teto ate o turno %d (inicio %.2f + %d x %.2f >= %.2f)" % [elo, MATCH_ROUNDS, start, MATCH_ROUNDS - 1, step, top])
		var types: PackedStringArray = e_types(elo)
		var has_blocker: bool = false
		for t: String in BLOCKERS:
			has_blocker = has_blocker or types.has(t)
		assert_true(has_blocker, "%s: tem rampa, entao tem barreira ou buraco para ela pular (D-088 item 4)" % elo)
		if prev != "":
			assert_gte(top, e_num(prev, "road_speed_max") - EPS, "%s: teto nao menor que o de %s (D-010)" % [elo, prev])
		prev = elo


func test_d088_dados_globais() -> void:
	if not d088_ok("bronze"):
		return
	var ease: float = g("speed_ease_seconds")
	assert_between(ease, 0.1, 2.0, "speed_ease_seconds 0,1..2 (desacelera suave, sem tranco)")
	assert_between(g("hit_slow_factor"), 0.3, 0.9, "hit_slow_factor 0,3..0,9")
	assert_gt(g("hit_slow_seconds"), ease, "hit_slow_seconds > speed_ease_seconds (chega a desacelerar)")
	assert_lte(g("hit_slow_seconds"), 6.0, "hit_slow_seconds <= 6")
	assert_between(g("hit_recover_seconds"), 0.3, 4.0, "hit_recover_seconds 0,3..4 (volta suave)")
	assert_between(g("ramp_follow_max"), 0.0, 3.0, "ramp_follow_max 0..3 m")
	assert_between(g("hero_line"), -ARENA_HALF * 0.5, ARENA_HALF * 0.5, "hero_line dentro da metade central da arena")
	assert_between(g("no_stack_seconds"), 0.2, 2.0, "no_stack_seconds 0,2..2")
	## Decisao do gerente (D-088 item 2): faixas estreitas, troca rapida; estrada = faixas x largura.
	var lw: float = g("lane_width")
	assert_between(lw, 3.5, 4.5, "lane_width 3,5..4,5 m")
	assert_lte(g("escape_gap_min"), lw - 2.0 * body() + EPS, "uma faixa livre entre dois bloqueios cabe o corredor minimo")
	for elo: String in Rules.ELOS:
		var road: float = float(lanes_of(elo)) * lw
		assert_lte(2.0 * max_half_blocker() + 2.0 * body() + g("escape_gap_min"), road - 2.0 * body(),
			"%s: um bloqueio dos dados deixa corredor dentro da estrada de %.1f m" % [elo, road])


func test_d088_ver_chegar_na_velocidade_maxima() -> void:
	## D-055 com a curva: no teto do elo, um bloqueio dos dados (tamanho de add_terrain) ainda
	## da tempo de sair de lado vindo do horizonte (o teste antigo usa a velocidade inicial).
	if not d088_ok("bronze"):
		return
	for elo: String in Rules.ELOS:
		var lead: float = lead_max(elo)
		var need: float = max_half_blocker() + body()
		assert_gte(budget(elo, lead), need, "%s: no teto anda %.2f m depois de reagir, precisa %.2f m (chega em %.2f s)" % [
			elo, budget(elo, lead), need, lead])


func test_d088_salto_alcanca_o_bloqueio_depois_da_rampa() -> void:
	## (4) A rampa vem ate ramp_follow_max antes do bloqueio: no ar, a estrada passa por baixo
	## a folga, o bloqueio inteiro e os corpos (velocidade inicial = a menor sem acerto).
	if not d088_ok("bronze"):
		return
	for elo: String in Rules.ELOS:
		var under: float = e_num(elo, "road_speed") * air_s(e_num(elo, "road_speed"))  # D-097
		var need: float = g("ramp_follow_max") + maxf(g("hole_size"), g("barrier_depth")) + 2.0 * body() + 0.5
		assert_gte(under, need, "%s: no ar passam %.2f m de estrada, precisa %.2f m" % [elo, under, need])


func test_d088_densidade_nao_cresce_com_a_velocidade() -> void:
	## (7) O intervalo entre chegadas e em tempo. Elementos vivos ao mesmo tempo ~ distancia
	## percorrida / (velocidade x intervalo): o espaco em metros entre linhas (v x intervalo)
	## nunca diminui de um turno para o seguinte.
	if not d088_ok("bronze"):
		return
	for elo: String in Rules.ELOS:
		var prev_space: float = -INF
		for r: int in range(1, MATCH_ROUNDS + 1):
			var space: float = speed_target(elo, r) * gap_of(elo, r)
			assert_gte(space, prev_space - EPS, "%s turno %d: %.2f m entre linhas, antes %.2f m (mais rapido = menos elementos)" % [
				elo, r, space, prev_space])
			prev_space = space


# =============================================================================
# (2) Linhas das faixas no material da estrada
# =============================================================================

func test_d088_shader_da_estrada_tem_lane_count() -> void:
	if not data_ok("bronze"):
		return
	var road: ShaderMaterial = g_res("road_material") as ShaderMaterial
	if road == null or road.shader == null:
		fail_test("road_material sem shader")
		return
	var names: Array[String] = []
	for u: Dictionary in road.shader.get_shader_uniform_list():
		names.append(str(u.get("name", "")))
	assert_true(names.has(LANE_UNIFORM), "shader da estrada tem o uniform %s (linhas das faixas) (%s)" % [LANE_UNIFORM, names])


# =============================================================================
# (3) Biblioteca de padroes
# =============================================================================

func test_padroes_biblioteca_existe() -> void:
	var list: Array = pattern_list()
	assert_gt(list.size(), 0, "biblioteca de padroes nao vazia")
	var ids: Dictionary = {}
	for p: Variant in list:
		for f: String in PATTERN_FIELDS:
			assert_true(has_key(p, f), "padrao tem o campo %s (%s)" % [f, p])
		var id: String = str(pget(p, "id", ""))
		assert_ne(id, "", "padrao com id")
		assert_false(ids.has(id), "id de padrao repetido: %s" % id)
		ids[id] = true
		for ch: Variant in chunks_of(p):
			for f: String in CHUNK_FIELDS:
				assert_true(has_key(ch, f), "%s: pedaco tem o campo %s" % [id, f])


func test_padroes_validos_com_saida_garantida() -> void:
	## Cada padrao: pedacos de faixas inteiras e contiguas, tipos conhecidos, linhas >= 0
	## comecando em 0, sem dois pedacos na mesma faixa e linha; toda linha com bloqueio tem
	## uma saida (faixa livre ou rampa); toda rampa tem na mesma linha um bloqueio que cobre as
	## faixas dela (rampa com proposito); padrao de introducao so tem o tipo novo.
	var list: Array = pattern_list()
	if list.is_empty():
		return
	for p: Variant in list:
		if str(pget(p, "needs", "")) != "":
			continue  # D-109: trecho de habilidade pode fechar todas as faixas (saida propria, ver test_d109_levas)
		var id: String = str(pget(p, "id", "?"))
		var n: int = int(pget(p, "lane_count", -1))
		assert_between(n, 3, 5, "%s: lane_count 3..5" % id)
		if n < 3 or n > 5:
			continue
		var chunks: Array = chunks_of(p)
		assert_gt(chunks.size(), 0, "%s: tem pedacos" % id)
		var min_row: int = 1 << 30
		for ch: Variant in chunks:
			var mask: int = int(pget(ch, "lanes", 0))
			var t: String = str(pget(ch, "type", ""))
			var row: int = int(pget(ch, "row", -1))
			assert_true(mask_ok(mask, n), "%s: mascara %d contigua dentro de %d faixas" % [id, mask, n])
			assert_true(TYPES.has(t), "%s: tipo conhecido (%s)" % [id, t])
			assert_gte(row, 0, "%s: linha >= 0" % id)
			min_row = mini(min_row, row)
		assert_eq(min_row, 0, "%s: a primeira linha e a 0" % id)
		var rows: Dictionary = rows_of(p)
		for r: Variant in rows:
			var in_row: Array = rows[r]
			var used: int = 0
			for ch: Variant in in_row:
				var mask: int = int(pget(ch, "lanes", 0))
				if str(pget(ch, "type", "")) == "rampa":
					continue  # a rampa divide faixas com um bloqueio da mesma linha
				assert_eq(used & mask, 0, "%s linha %s: dois pedacos na mesma faixa" % [id, r])
				used |= mask
			var mk: Vector2i = row_masks(in_row)
			if mk.x != 0:
				assert_true(exits_of(mk.x, mk.y, n).has(true), "%s linha %s: bloqueio sem saida (faixa livre ou rampa)" % [id, r])
			for ch: Variant in in_row:
				if str(pget(ch, "type", "")) != "rampa":
					continue
				var rm: int = int(pget(ch, "lanes", 0))
				var covered: bool = false
				for other: Variant in in_row:
					var om: int = int(pget(other, "lanes", 0))
					if str(pget(other, "type", "")) in BLOCKERS and (om & rm) == rm:
						covered = true
				assert_true(covered, "%s linha %s: rampa sem barreira/buraco cobrindo as faixas dela" % [id, r])
		var intro: String = str(pget(p, "intro", ""))
		if intro == "":
			continue
		assert_true(TYPES.has(intro), "%s: intro e um tipo conhecido (%s)" % [id, intro])
		var types: PackedStringArray = pattern_types(p)
		assert_true(types.has(intro), "%s: padrao de introducao tem o tipo %s" % [id, intro])
		for t: String in types:
			if t == intro:
				continue
			assert_true(intro == "rampa" and t in BLOCKERS,
				"%s: introducao de %s so tem %s (rampa pode vir com o bloqueio dela); tem %s" % [id, intro, intro, t])


func test_padroes_cobrem_cada_elo() -> void:
	## Todo elo tem padroes para o seu numero de faixas: um de introducao para cada tipo do elo
	## e pelo menos um padrao normal.
	if not d088_ok("bronze") or pattern_list().is_empty():
		return
	for elo: String in Rules.ELOS:
		var normal: int = 0
		var intros: Dictionary = {}
		for p: Variant in pattern_list():
			if not usable(p, elo):
				continue
			var intro: String = str(pget(p, "intro", ""))
			if intro == "":
				normal += 1
			else:
				intros[intro] = true
		assert_gt(normal, 0, "%s: pelo menos um padrao normal com %d faixas" % [elo, lanes_of(elo)])
		for t: String in e_types(elo):
			assert_true(intros.has(t), "%s: padrao de introducao de %s com %d faixas" % [elo, t, lanes_of(elo)])


func test_padroes_ver_chegar_e_trocar_de_faixa_cabem_na_reacao() -> void:
	## D-055 com faixas: (a) vindo do horizonte na velocidade maxima, de qualquer ponto de uma
	## faixa bloqueada da para chegar a uma saida da linha; (b) entre duas linhas com bloqueio
	## do mesmo padrao (k linhas de distancia = k x intervalo minimo do elo), de qualquer saida
	## da primeira da para chegar a uma saida da segunda.
	if not d088_ok("bronze") or pattern_list().is_empty():
		return
	for elo: String in Rules.ELOS:
		var n: int = lanes_of(elo)
		var see: float = budget(elo, lead_max(elo))
		for p: Variant in pattern_list():
			if not usable(p, elo):
				continue
			if str(pget(p, "needs", "")) != "":
				continue  # D-109: trecho de habilidade tem saida propria (ver test_d109_levas)
			var id: String = str(pget(p, "id", "?"))
			var rows: Dictionary = rows_of(p)
			var keys: Array = rows.keys()
			keys.sort()
			var last_row: int = -1
			var last_exits: Array[bool] = []
			for r: Variant in keys:
				var mk: Vector2i = row_masks(rows[r])
				if mk.x == 0:
					continue
				var ex: Array[bool] = exits_of(mk.x, mk.y, n)
				var need: float = escape_need(ex, n, body())
				assert_lte(need, see, "%s/%s linha %d: precisa andar %.2f m ate a saida, da %.2f m vendo chegar" % [
					elo, id, int(r), need, see])
				if last_row >= 0:
					var secs: float = float(int(r) - last_row) * gap_min(elo)
					var shift: float = shift_need(last_exits, ex, n, body())
					if shift > 0.0:
						assert_lte(shift, budget(elo, secs), "%s/%s linhas %d->%d: troca de %.2f m em %.2f s (da %.2f m)" % [
							elo, id, last_row, int(r), shift, secs, budget(elo, secs)])
				last_row = int(r)
				last_exits = ex
