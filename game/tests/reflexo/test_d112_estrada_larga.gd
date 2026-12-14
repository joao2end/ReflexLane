extends "res://tests/_support/projeteis_d110.gd"
## D-112 (refina D-088/D-090): com a estrada ligada, a estrada do Reflexo tem SEMPRE 5 faixas de
## 4,5 m (22,5 m) em todos os elos (antes 3 a 5 faixas de 4 m). A dificuldade por elo vem de
## quantas faixas sao bloqueadas ao mesmo tempo, da velocidade e da mistura, nao da largura. A
## camera da estrada mostra as duas bordas (trilhos) sempre, com a heroina no terco de baixo da
## tela. Saida garantida (D-055/D-064) e o Kiting / Reflexo sem estrada nao mudam.
## Pedido do usuario: "a area atual onde posso me movimentar no jogo de reflexo esta muito reduzida".
## Contrato: tests/CONTRATO_terreno_reflexo.md, secao "D-112".

const E88 = preload("res://tests/_support/estrada_d088.gd")

## D-112: numeros fixos da decisao (nao vem dos dados: e o que os dados precisam ter).
const D112_LANES: int = 5
const D112_LANE_W: float = 4.5
const D112_ROAD: float = 22.5
const D112_HALF: float = 11.25
const EPS: float = 0.001
## Trilhos (D-090): borda de fora a ~0,42 m alem da borda da estrada (offset 0,12 + largura 0,3)
## e 0,45 m de altura. Os pontos conferidos na tela sao a borda de fora, no chao e no topo.
const RAIL_OUTER: float = 0.45
const RAIL_TOP: float = 0.45
## Resolucoes tipicas (16:9) em que as duas bordas precisam aparecer.
const RESOLUTIONS: Array[Vector2] = [Vector2(1920.0, 1080.0), Vector2(1280.0, 720.0)]
## Terco de baixo: y da heroina (pes) na tela >= 2/3 da altura, e dentro da tela (margem).
const LOWER_THIRD: float = 2.0 / 3.0
const SCREEN_MARGIN: float = 0.02
## Quadros para a camera assentar depois de mudar a heroina de lugar (segue com ease).
const SETTLE_FRAMES: int = 90
## Folga do robo de escape da D-110 (igual ao teste travado da D-110).
const BOT_HITS: int = 2
## Proposta do testador (a confirmar pelo gerente): teto de faixas bloqueadas ao mesmo tempo por
## elo (campo novo `max_blocked_lanes` em TerrenoReflexoParams). Igual ao teto de hoje
## (lane_count - 1 com 3/3/3/4/4/4/5/5/5/5 faixas): a dificuldade por elo nao muda com a estrada
## larga, so ganha espaco. Usada so quando o dado nao existe (o teste de dados cobra a falta).
const PROPOSAL_MAX_BLOCKED: Dictionary = {
	"ferro": 2, "bronze": 2, "prata": 2, "ouro": 3, "platina": 3, "esmeralda": 3,
	"diamante": 4, "mestre": 4, "grao_mestre": 4, "desafiante": 4,
}


func after_all() -> void:
	await wait_physics_frames(10)


# --- apoio ---------------------------------------------------------------------------------

func _terrain(m: Node) -> Node:
	var t: Node = m.get_node_or_null(NODE_NAME)
	if t == null:
		fail_test("sem o no %s no Reflexo com a estrada" % NODE_NAME)
	return t


static func bits(x: int) -> int:
	var n: int = 0
	while x > 0:
		n += x & 1
		x >>= 1
	return n


## Teto de faixas bloqueadas do elo (dado `max_blocked_lanes`, ou a proposta sem falhar).
func elo_max_blocked(elo: String) -> int:
	var e: Resource = Perigos.entry(DATA, elo)
	if e != null and "max_blocked_lanes" in e:
		return int(e.get("max_blocked_lanes"))
	return int(PROPOSAL_MAX_BLOCKED[elo])


## D-112: faixas bloqueadas ao mesmo tempo no degrau L do elo = min(degrau, teto do elo, 5 - 1).
func d112_max_blocked(elo: String, level: int) -> int:
	var st: Array = steps()
	if st.is_empty():
		return -1
	var d: Dictionary = st[clampi(level, 0, st.size() - 1)]
	return mini(mini(int(d["max_blocked"]), elo_max_blocked(elo)), D112_LANES - 1)


## Ponto na tela (x, y) e profundidade (z) de `w` vista pela camera `cam` numa tela `size`, com a
## projecao da propria camera (fov, keep_aspect, h/v_offset). z <= near: atras da camera.
static func project(cam: Camera3D, w: Vector3, size: Vector2) -> Vector3:
	var l: Vector3 = cam.get_camera_transform().affine_inverse() * w
	var depth: float = -l.z
	if depth <= cam.near:
		return Vector3(NAN, NAN, depth)
	var aspect: float = size.x / size.y
	var t: float = tan(deg_to_rad(cam.fov) * 0.5)
	var tv: float = t
	var th: float = t * aspect
	if cam.keep_aspect == Camera3D.KEEP_WIDTH:
		th = t
		tv = t / aspect
	var nx: float = l.x / (depth * th)
	var ny: float = l.y / (depth * tv)
	return Vector3((nx + 1.0) * 0.5 * size.x, (1.0 - ny) * 0.5 * size.y, depth)


static func inside(p: Vector3, size: Vector2, margin: float = 0.0) -> bool:
	if is_nan(p.x) or is_nan(p.y):
		return false
	var mx: float = size.x * margin
	var my: float = size.y * margin
	return p.x >= mx and p.x <= size.x - mx and p.y >= my and p.y <= size.y - my


## Pior distancia ate uma saida (como E88.escape_need, mas com a largura de faixa dada).
static func escape_need_w(exits: Array[bool], n: int, w: float, body_r: float) -> float:
	if not exits.has(true):
		return INF
	var worst: float = 0.0
	var i: int = 0
	while i < n:
		if exits[i]:
			i += 1
			continue
		var a: int = i
		while i < n and not exits[i]:
			i += 1
		var b: int = i - 1
		var run: float = float(b - a + 1) * w
		worst = maxf(worst, run * 0.5 if (a > 0 and b < n - 1) else run)
	return worst + body_r if worst > 0.0 else 0.0


static func shift_need_w(ea: Array[bool], eb: Array[bool], n: int, w: float, body_r: float) -> float:
	var worst: float = 0.0
	for la: int in n:
		if not ea[la]:
			continue
		var best: float = INF
		for lb: int in n:
			if eb[lb]:
				best = minf(best, 0.0 if la == lb else float(absi(la - lb)) * w + body_r)
		worst = maxf(worst, best)
	return worst


## O padrao serve ao elo com a estrada da D-112 (5 faixas, so tipos do elo).
func usable5(p: Variant, elo: String) -> bool:
	if int(E88.pget(p, "lane_count", -1)) != D112_LANES:
		return false
	var types: PackedStringArray = e_types(elo)
	for t: String in E88.pattern_types(p):
		if not types.has(t):
			return false
	return true


## Maior numero de faixas bloqueadas (buraco/barreira) numa linha do padrao.
static func pattern_blocked(p: Variant) -> int:
	var rows: Dictionary = E88.rows_of(p)
	var worst: int = 0
	for r: Variant in rows:
		var mk: Vector2i = E88.row_masks(rows[r])
		var n: int = 0
		for i: int in D112_LANES:
			if mk.x & (1 << i):
				n += 1
		worst = maxi(worst, n)
	return worst


## Tempo de ver chegar no teto do elo e deslocamento possivel em `seconds` (como a D-088).
func lead_top(elo: String) -> float:
	return (g("spawn_distance") - max_half_depth() - ARENA_HALF) / e_num(elo, "road_speed_max")


func walk_budget(elo: String, seconds: float) -> float:
	return speed(elo) * (seconds - reaction(elo)) * Perigos.SAFETY


## Menor tempo entre linhas do elo: o menor entre a curva por turno (D-088) e a das levas (D-109).
func min_gap(elo: String) -> float:
	var m: float = INF
	for r: int in range(1, 11):
		m = minf(m, maxf(e_num(elo, "spawn_interval") * pow(g("turn_interval_factor"), float(r - 1)), g("min_spawn_interval")))
	for lv: int in steps().size():
		m = minf(m, eff_interval(elo, lv))
	return m


# =============================================================================
# (1) Dados: 5 faixas de 4,5 m em todo elo
# =============================================================================

func test_d112_dados_cinco_faixas_de_4_5_m_em_todo_elo() -> void:
	if not data_ok("bronze"):
		return
	assert_almost_eq(g("lane_width"), D112_LANE_W, EPS, "D-112: lane_width = 4,5 m (hoje %.2f)" % g("lane_width"))
	for elo: String in Rules.ELOS:
		var n: float = e_num(elo, "lane_count")
		assert_eq(int(n), D112_LANES, "D-112: %s com %d faixas (hoje %d)" % [elo, D112_LANES, int(n)])
		assert_almost_eq(n * g("lane_width"), D112_ROAD, EPS, "D-112: %s estrada de 22,5 m (hoje %.1f m)" % [elo, n * g("lane_width")])
	## O material da estrada (dados) desenha 5 faixas de 4,5 m.
	var road: ShaderMaterial = g_res("road_material") as ShaderMaterial
	if road != null:
		assert_eq(int(road.get_shader_parameter(&"lane_count")), D112_LANES, "road_material: lane_count = 5 nos dados")
		assert_almost_eq(float(road.get_shader_parameter(&"lane_width")), D112_LANE_W, EPS, "road_material: lane_width = 4,5 nos dados")


func test_d112_dados_teto_de_faixas_bloqueadas_por_elo() -> void:
	## A dificuldade por elo vem de quantas faixas sao bloqueadas ao mesmo tempo (D-112), nao da
	## largura: teto por elo `max_blocked_lanes` (1..4, sempre deixa uma faixa livre), nunca menor
	## num elo mais alto (D-010), e o Desafiante bloqueia mais que o Ferro.
	if not data_ok("bronze"):
		return
	var prev: int = 0
	for elo: String in Rules.ELOS:
		var e: Resource = entry(elo)
		if e == null or not need_prop(e, "max_blocked_lanes"):
			return
		var v: float = float(e.get("max_blocked_lanes"))
		assert_almost_eq(v, float(int(v)), EPS, "%s: max_blocked_lanes inteiro" % elo)
		assert_between(int(v), 1, D112_LANES - 1, "%s: max_blocked_lanes 1..4 (deixa pelo menos uma faixa livre)" % elo)
		assert_gte(int(v), prev, "%s: teto de faixas bloqueadas nao menor que o do elo anterior (D-010)" % elo)
		prev = int(v)
	assert_lt(elo_max_blocked("ferro"), elo_max_blocked("desafiante"), "D-112: o Desafiante bloqueia mais faixas ao mesmo tempo que o Ferro")


func test_d112_dados_toda_leva_deixa_uma_faixa_livre() -> void:
	## Em todo elo e degrau, as faixas bloqueadas ao mesmo tempo (fora de trecho de habilidade)
	## deixam pelo menos uma das 5 livre.
	var st: Array = steps()
	if st.is_empty():
		return
	for elo: String in Rules.ELOS:
		for lv: int in st.size():
			var b: int = d112_max_blocked(elo, lv)
			assert_between(b, 1, D112_LANES - 1, "%s degrau %d: bloqueia %d de 5 faixas" % [elo, lv, b])


# =============================================================================
# (2) API: largura, centros e trilhos batem com 22,5 m
# =============================================================================

func test_d112_api_das_faixas_e_trilhos_em_todo_elo() -> void:
	for elo: String in Rules.ELOS:
		var m: Node = await mode({"elo": elo, "road_speed": 0.0}, false)
		if m == null:
			return
		assert_eq(int(m.call(&"get_lane_count")), D112_LANES, "%s: get_lane_count() = 5" % elo)
		assert_almost_eq(float(m.call(&"get_lane_width")), D112_LANE_W, EPS, "%s: get_lane_width() = 4,5" % elo)
		for i: int in D112_LANES:
			var want: float = -D112_HALF + (float(i) + 0.5) * D112_LANE_W
			assert_almost_eq(float(m.call(&"get_lane_center", i)), want, EPS, "%s: centro da faixa %d em c = %.2f" % [elo, i, want])
		var tr: Node = _terrain(m)
		if tr != null:
			assert_almost_eq(float(tr.call(&"half_road")), D112_HALF, EPS, "%s: meia estrada 11,25 m" % elo)
			## Trilhos (D-090) nas bordas da estrada de 22,5 m.
			var rails: MeshInstance3D = tr.find_child("Guardas", true, false) as MeshInstance3D
			assert_not_null(rails, "%s: no dos trilhos (Guardas)" % elo)
			if rails != null and rails.mesh != null:
				var bb: AABB = rails.mesh.get_aabb()
				for x: float in [-bb.position.x, bb.end.x]:
					assert_between(x, D112_HALF, D112_HALF + 1.0, "%s: trilho na borda da estrada de 22,5 m (|x| de fora %.2f)" % [elo, x])
			## Material da estrada em jogo: as linhas desenham 5 faixas de 4,5 m.
			var road: MeshInstance3D = m.find_child(ROAD_NODE, true, false) as MeshInstance3D
			var mat: ShaderMaterial = road.material_override as ShaderMaterial if road != null else null
			if mat != null:
				assert_eq(int(mat.get_shader_parameter(&"lane_count")), D112_LANES, "%s: lane_count da Estrada = 5" % elo)
				assert_almost_eq(float(mat.get_shader_parameter(&"lane_width")), D112_LANE_W, EPS, "%s: lane_width da Estrada = 4,5" % elo)
		## Andavel ate a borda (menos o corpo), nao alem.
		var inner: Vector3 = at(m, 0.0, D112_HALF - body() - 0.1)
		var outer: Vector3 = at(m, 0.0, -(D112_HALF + 0.1))
		assert_true(walkable(m, inner.x, inner.z), "%s: c = %.2f (dentro da estrada de 22,5 m) e andavel" % [elo, D112_HALF - body() - 0.1])
		assert_false(walkable(m, outer.x, outer.z), "%s: alem do trilho (c = -11,35) nao e andavel" % elo)
		drop(m)


# =============================================================================
# (3) Ela anda ate um corpo de cada trilho
# =============================================================================

func test_d112_heroina_anda_ate_o_trilho_dos_dois_lados() -> void:
	for elo: String in ["ferro", "desafiante"]:
		var m: Node = await mode({"elo": elo, "road_speed": 0.0}, false)
		if m == null:
			return
		var p: Player = player(m)
		for side: float in [-1.0, 1.0]:
			var want: float = D112_HALF - body()
			p.command_move(at(m, 0.0, side * (D112_HALF + 3.0)))
			# Lado com sinal: no segundo lado ela ja esta em |c| = 10,85 do trilho oposto.
			await wait_until(func() -> bool:
				var cc: float = cross_of(m, flat(p.global_position))
				return signf(cc) == side and absf(cc) >= want - 0.05, 12.0)
			await tick_frames(20)
			var c: float = cross_of(m, flat(p.global_position))
			assert_almost_eq(signf(c), side, EPS, "%s: andou para o lado %+.0f" % [elo, side])
			assert_between(absf(c), want - 0.05, want + 0.01,
				"%s: ela chega a um corpo do trilho (|c| = %.2f, esperado %.2f = 11,25 - corpo)" % [elo, absf(c), want])
		drop(m)


# =============================================================================
# (4) Camera: as duas bordas na tela, a heroina no terco de baixo
# =============================================================================

func _check_framing(elo: String) -> void:
	var m: Node = await mode({"elo": elo, "road_speed": 0.0}, false)
	if m == null:
		return
	var p: Player = player(m)
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem Camera3D com a estrada")
		drop(m)
		return
	assert_eq(cam.projection, Camera3D.PROJECTION_PERSPECTIVE, "camera da estrada em perspectiva (D-091)")
	var spawn: float = g("spawn_distance")
	var lat: float = D112_HALF - body()
	var spots: Array[Vector2] = []
	for s: float in [ARENA_HALF - body() - 0.3, 0.0, -(spawn - body() - 0.3)]:
		for c: float in [-lat, 0.0, lat]:
			spots.append(Vector2(s, c))
	var sane: bool = false
	for spot: Vector2 in spots:
		p.global_position = at(m, spot.x, spot.y)
		await tick_frames(SETTLE_FRAMES)
		cam = m.get_viewport().get_camera_3d()
		var me: Vector3 = p.global_position
		var hs: float = along_of(m, flat(me))
		var tag: String = "%s, ela em s=%.1f c=%.1f" % [elo, hs, cross_of(m, flat(me))]
		if not sane:
			## A projecao do teste bate com a da engine na tela de agora.
			var vp: Vector2 = m.get_viewport().get_visible_rect().size
			var mine: Vector3 = project(cam, me, vp)
			assert_lt(Vector2(mine.x, mine.y).distance_to(cam.unproject_position(me)), 1.5,
				"projecao do teste = unproject_position da camera (tela %s)" % vp)
			sane = true
		for size: Vector2 in RESOLUTIONS:
			var res: String = "%dx%d" % [int(size.x), int(size.y)]
			var hp: Vector3 = project(cam, me, size)
			assert_true(inside(hp, size, SCREEN_MARGIN), "%s, %s: heroina na tela (%s)" % [tag, res, hp])
			assert_gte(hp.y, size.y * LOWER_THIRD,
				"%s, %s: heroina no terco de baixo (y %.0f, precisa >= %.0f)" % [tag, res, hp.y, size.y * LOWER_THIRD])
			var off: PackedStringArray = []
			for line_s: float in [hs, -spawn]:
				for side: float in [-1.0, 1.0]:
					for y: float in [0.0, RAIL_TOP]:
						var w: Vector3 = at(m, line_s, side * (D112_HALF + RAIL_OUTER)) + Vector3.UP * y
						var q: Vector3 = project(cam, w, size)
						if not inside(q, size):
							off.append("trilho %s em s=%.1f y=%.2f -> (%.0f, %.0f)" % ["esq" if side < 0.0 else "dir", line_s, y, q.x, q.y])
			assert_true(off.is_empty(), "%s, %s: as duas bordas (trilhos da estrada de 22,5 m) na tela; fora: %s" % [tag, res, "; ".join(off)])
	drop(m)


func test_d112_camera_mostra_os_dois_trilhos_e_heroina_no_terco_de_baixo_ferro() -> void:
	await _check_framing("ferro")


func test_d112_camera_mostra_os_dois_trilhos_e_heroina_no_terco_de_baixo_desafiante() -> void:
	await _check_framing("desafiante")


# =============================================================================
# (5) Em jogo: toda linha deixa uma faixa livre (fora dos trechos de habilidade)
# =============================================================================

func _check_rows(elo: String) -> void:
	var st: Array = steps()
	if st.is_empty():
		return
	var start: int = st.size()  # degrau mais alto
	Log.clear_buffer()
	var m: Node = await wave_mode({"elo": elo, "spawn": "manual", "wave_start": start, "seed": 11}, false)
	if m == null:
		return
	assert_eq(int(m.call(&"get_lane_count")), D112_LANES, "%s: estrada de 5 faixas nas levas" % elo)
	var total: float = g("first_spawn_seconds") + 2.0 * (wv("wave_seconds") + wv("breather_seconds"))
	await wait_physics_frames(frames_of(total))
	var levels: Dictionary = {}
	for e: Dictionary in wave_events():
		var d: Dictionary = data_of(e)
		var n: int = int(d.get("wave", -1))
		var lv: int = int(d.get("level", -1))
		levels[n] = lv
		assert_eq(int(d.get("max_blocked", -1)), d112_max_blocked(elo, lv),
			"%s leva %d: max_blocked do log = min(degrau, teto do elo %d, 4)" % [elo, n, elo_max_blocked(elo)])
	assert_false(levels.is_empty(), "%s: houve levas" % elo)
	var rows: Dictionary = {}
	for e: Dictionary in events("terrain_spawn"):
		var s: Dictionary = data_of(e)
		var key: String = "%d/%d" % [int(s.get("pattern_seq", -1)), int(s.get("row", -1))]
		if not rows.has(key):
			rows[key] = {"block": 0, "all": 0, "needs": str(s.get("needs", "")), "wave": int(s.get("wave", -1))}
		var lanes: int = int(s.get("lanes", 0))
		rows[key]["all"] = int(rows[key]["all"]) | lanes
		if str(s.get("type", "")) in BLOCKERS:
			rows[key]["block"] = int(rows[key]["block"]) | lanes
	assert_gt(rows.size(), 2, "%s: as levas trouxeram linhas" % elo)
	var bad: PackedStringArray = []
	for key: String in rows:
		var r: Dictionary = rows[key]
		assert_lt(int(r["all"]), 1 << D112_LANES, "%s linha %s: mascara dentro das 5 faixas" % [elo, key])
		if str(r["needs"]) != "":
			continue
		var nb: int = bits(int(r["block"]))
		var cap: int = d112_max_blocked(elo, int(levels.get(int(r["wave"]), start - 1)))
		if nb > cap or nb >= D112_LANES:
			bad.append("%s: %d faixas (teto %d)" % [key, nb, cap])
	assert_true(bad.is_empty(), "%s: linhas fora de trecho de habilidade deixam faixa livre e respeitam o teto: %s" % [elo, ", ".join(bad)])
	drop(m)


func test_d112_linhas_deixam_faixa_livre_no_degrau_mais_alto_ferro() -> void:
	await _check_rows("ferro")


func test_d112_linhas_deixam_faixa_livre_no_degrau_mais_alto_desafiante() -> void:
	await _check_rows("desafiante")


# =============================================================================
# (6) Padroes validos para 5 faixas de 4,5 m em todo elo
# =============================================================================

func test_d112_padroes_de_5_faixas_validos_e_cobrem_todo_elo() -> void:
	var lib5: Array = []
	var lib_r: Resource = load(PATTERNS_DATA)
	if lib_r == null or not ("patterns" in lib_r):
		fail_test("falta %s" % PATTERNS_DATA)
		return
	for p: Variant in lib_r.get("patterns") as Array:
		if int(E88.pget(p, "lane_count", -1)) == D112_LANES:
			lib5.append(p)
	assert_gt(lib5.size(), 0, "ha padroes de 5 faixas")
	## Validade de cada padrao de 5 faixas (D-088 + D-109).
	var needs_seen: Dictionary = {}
	for p: Variant in lib5:
		var id: String = str(E88.pget(p, "id", "?"))
		var need: String = str(E88.pget(p, "needs", ""))
		var rows: Dictionary = E88.rows_of(p)
		var closed: int = 0
		for r: Variant in rows:
			var used: int = 0
			for ch: Variant in rows[r]:
				var mask: int = int(E88.pget(ch, "lanes", 0))
				assert_true(E88.mask_ok(mask, D112_LANES), "%s linha %d: mascara %d contigua dentro das 5 faixas" % [id, int(r), mask])
				if str(E88.pget(ch, "type", "")) == "rampa":
					continue  # a rampa divide faixas com o bloqueio dela (D-088)
				assert_eq(used & mask, 0, "%s linha %d: pedacos nao dividem faixa" % [id, int(r)])
				used |= mask
			var mk: Vector2i = E88.row_masks(rows[r])
			if mk.x != 0 and not E88.exits_of(mk.x, mk.y, D112_LANES).has(true):
				closed += 1
		if need == "":
			assert_eq(closed, 0, "%s: toda linha com bloqueio tem saida" % id)
		else:
			needs_seen[need] = true
			assert_eq(closed, 1, "%s (%s): exatamente uma linha fecha as 5 faixas" % [id, need])
	for nd: String in NEEDS:
		assert_true(needs_seen.has(nd), "ha trecho de habilidade '%s' com 5 faixas" % nd)
	## Cobertura por elo: introducao de cada tipo e, em cada degrau, um padrao normal que cabe no
	## teto de faixas bloqueadas do elo.
	if not data_ok("bronze"):
		return
	var st: Array = steps()
	for elo: String in Rules.ELOS:
		var intros: Dictionary = {}
		var normal_blocked: Array[int] = []
		for p: Variant in lib5:
			if not usable5(p, elo) or str(E88.pget(p, "needs", "")) != "":
				continue
			var intro: String = str(E88.pget(p, "intro", ""))
			if intro == "":
				normal_blocked.append(pattern_blocked(p))
			else:
				intros[intro] = true
		for t: String in e_types(elo):
			assert_true(intros.has(t), "%s: introducao de %s com 5 faixas" % [elo, t])
		for lv: int in st.size():
			var cap: int = d112_max_blocked(elo, lv)
			var fits: bool = false
			for b: int in normal_blocked:
				fits = fits or b <= cap
			assert_true(fits, "%s degrau %d: padrao normal de 5 faixas com <= %d faixas bloqueadas (tem %s)" % [elo, lv, cap, normal_blocked])


func test_d112_padroes_de_5_faixas_cabem_na_reacao_com_faixas_de_4_5_m() -> void:
	## D-055 com a estrada larga: (a) vindo do horizonte no teto do elo, de qualquer ponto de uma
	## faixa sem saida ate uma saida (faixas de 4,5 m); (b) entre duas linhas com bloqueio do mesmo
	## padrao, troca de faixa no menor intervalo do elo (turnos ou levas).
	var lib_r: Resource = load(PATTERNS_DATA)
	if lib_r == null or not data_ok("bronze"):
		return
	for elo: String in Rules.ELOS:
		var see: float = walk_budget(elo, lead_top(elo))
		for p: Variant in lib_r.get("patterns") as Array:
			if not usable5(p, elo) or str(E88.pget(p, "needs", "")) != "":
				continue
			if pattern_blocked(p) > elo_max_blocked(elo):
				continue  # o elo nunca recebe este padrao (teto de faixas bloqueadas)
			var id: String = str(E88.pget(p, "id", "?"))
			var rows: Dictionary = E88.rows_of(p)
			var keys: Array = rows.keys()
			keys.sort()
			var last_row: int = -1
			var last_ex: Array[bool] = []
			for r: Variant in keys:
				var mk: Vector2i = E88.row_masks(rows[r])
				if mk.x == 0:
					continue
				var ex: Array[bool] = E88.exits_of(mk.x, mk.y, D112_LANES)
				var need: float = escape_need_w(ex, D112_LANES, D112_LANE_W, body())
				assert_lte(need, see, "%s/%s linha %d: anda %.2f m ate a saida, da %.2f m vendo chegar" % [elo, id, int(r), need, see])
				if last_row >= 0:
					var secs: float = float(int(r) - last_row) * min_gap(elo)
					var shift: float = shift_need_w(last_ex, ex, D112_LANES, D112_LANE_W, body())
					if shift > 0.0:
						assert_lte(shift, walk_budget(elo, secs), "%s/%s linhas %d->%d: troca de %.2f m em %.2f s (da %.2f m)" % [
							elo, id, last_row, int(r), shift, secs, walk_budget(elo, secs)])
				last_row = int(r)
				last_ex = ex


# =============================================================================
# (7) Robo de escape continua passando na estrada larga
# =============================================================================

func test_d112_robo_de_escape_na_estrada_larga() -> void:
	## O robo da D-110 (reacao do elo) no degrau mais alto dos projeteis, levas 3 e 4: na estrada
	## de 22,5 m sempre ha ponto livre e ele toma no maximo 2 projeteis por leva.
	var last: int = haz_steps().size() - 1
	var all: int = haz_order().size()
	for elo: String in ["ferro", "desafiante"]:
		Log.clear_buffer()
		var m: Node = await haz_mode({"elo": elo, "seed": 2, "wave_start": 3, "hazard_start": {"level": last, "debuted": all}})
		if m == null:
			return
		assert_almost_eq(road_half_m(m), D112_HALF, EPS, "%s: o robo joga na estrada de 22,5 m" % elo)
		var br: Dictionary = await bot_run(m, elo, frames_of(seconds_to_wave_end(4, 3) - 0.5))
		assert_eq(int(br["blocked"]), 0, "%s: sempre ha ponto livre dos perigos na estrada (%s)" % [elo, br["blocked_at"]])
		for n: int in [3, 4]:
			var f0: int = wave_frame(n)
			var f1: int = breather_frame(n + 1)
			assert_gt(f0, 0, "%s: chegou a leva %d" % [elo, n])
			if f0 < 0 or f1 < 0:
				continue
			assert_lte(hazard_hits_between(f0, f1 + frames_of(wv("breather_seconds"))), BOT_HITS,
				"%s leva %d: robo de escape toma no maximo %d projeteis" % [elo, n, BOT_HITS])
		assert_eq(int(m.call(&"get_lane_count")), D112_LANES, "%s: 5 faixas" % elo)
		drop(m)


# =============================================================================
# (8) Guardas: Reflexo sem estrada e Kiting nao mudam
# =============================================================================

func test_d112_guarda_reflexo_sem_estrada_nao_muda() -> void:
	var m: Node = await mode({"elo": "ouro", "terrain": "off"}, false)
	if m == null:
		return
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	assert_not_null(cam, "camera do Reflexo sem estrada")
	if cam != null:
		assert_eq(cam.projection, Camera3D.PROJECTION_ORTHOGONAL, "sem estrada: camera ortogonal (como antes)")
		assert_almost_eq(cam.size, 24.0, 0.01, "sem estrada: mesmo enquadramento ortogonal (size 24)")
	assert_null(m.find_child(ReflexoRoadCamera.NODE_NAME, true, false), "sem estrada: sem a camera da estrada")
	## A arena inteira continua andavel (nada de trilhos de 22,5 m).
	for c: float in [-15.0, 15.0]:
		var q: Vector3 = Vector3(c, 0.0, 0.0)
		assert_true(walkable(m, q.x, q.z), "sem estrada: x = %.0f andavel (arena de 36 m)" % c)
	var p: Player = player(m)
	p.command_move(Vector3(15.0, 0.0, 0.0))
	await wait_until(func() -> bool: return p.global_position.x > 14.9, 8.0)
	assert_gt(p.global_position.x, 14.9, "sem estrada: ela anda ate x = 15 (alem da borda da estrada)")
	drop(m)


func test_d112_guarda_kiting_nao_muda() -> void:
	var k: Node = spawn_mode(KITING_SCENE, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]], "enemies_passive": true})
	if k == null:
		return
	await wait_physics_frames(3)
	var cam: Camera3D = k.get_viewport().get_camera_3d()
	assert_not_null(cam, "camera do Kiting")
	if cam != null:
		assert_eq(cam.projection, Camera3D.PROJECTION_ORTHOGONAL, "Kiting: camera ortogonal (como antes)")
	assert_null(k.find_child(ReflexoRoadCamera.NODE_NAME, true, false), "Kiting: sem a camera da estrada")
	assert_null(k.find_child(NODE_NAME, true, false), "Kiting: sem a estrada do Reflexo")
