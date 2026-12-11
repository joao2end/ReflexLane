extends "res://tests/_support/terreno_reflexo.gd"
## D-079: terreno dinamico do Reflexo. A cada turno de 30 s (D-068) o terreno muda a partir de
## dados por elo (quantas mudancas, aviso, tipos: rampa, buraco, piso molhado, piso pegajoso),
## sempre com aviso antes, nunca em cima do jogador e sem fechar todas as rotas de fuga.
## Este arquivo: dados, chave "terrain", virada de turno, log, determinismo, posicionamento,
## pool, alocacao e visual. O comportamento de cada piso esta em test_terreno_reflexo_piso.gd.
## Contrato: tests/CONTRATO_terreno_reflexo.md.

## Escrita estrutural proibida nas funcoes por frame (mesma regra de test_projeteis_sem_alocacao.gd).
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "advance", "_advance",
]
const FORBIDDEN: String = "\\.new\\(|\\.duplicate\\(|\\.instantiate\\(|(?<!pre)load\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.push_front\\(|\\.insert\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}"
const MAX_TERRAIN_NODES: int = 64
const EPS: float = 0.001


## Turno curto para ver varias viradas: aviso + subida da rampa + folga.
func _short_round(elo: String) -> float:
	return warn_s(elo) + g("ramp_rise_seconds") + 1.5


## Modo "auto" com turnos curtos, jogador parado em `pos`, ate o turno `last` comecar.
func _auto_run(elo: String, seed_value: int, pos: Vector2, last: int, autofree: bool = true) -> Node:
	if not data_ok(elo):
		return null
	var rs: float = _short_round(elo)
	var m: Node = await mode({"elo": elo, "terrain": "auto", "round_seconds": rs, "seed": seed_value,
		"player_pos": [pos.x, 0, pos.y]}, autofree)
	if m == null:
		return null
	if not await wait_round(m, last, rs * float(last) + 5.0):
		fail_test("turno %d nao chegou (round_seconds %.2f)" % [last, rs])
	await wait_physics_frames(2)
	return m


func _warns_of_round(r: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in events("terrain_warn"):
		if int(data_of(e).get("round", -1)) == r:
			out.append(e)
	return out


# =============================================================================
# Dados por elo (D-010: elo alto nunca mais facil; D-055: aviso >= reacao)
# =============================================================================

func test_dados_existem_para_todo_elo() -> void:
	if table() == null:
		return
	for elo: String in Rules.ELOS:
		var e: Resource = entry(elo)
		if e == null:
			continue
		for f: String in ELO_FIELDS:
			assert_true(f in e, "%s: campo %s" % [elo, f])
		if not ("types" in e and "changes_per_turn" in e and "warn_seconds" in e):
			continue
		var n: Variant = e.get("changes_per_turn")
		assert_eq(typeof(n), TYPE_INT, "%s: changes_per_turn inteiro" % elo)
		assert_between(int(n), 1, 4, "%s: 1..4 mudancas por turno" % elo)
		assert_gt(float(e.get("warn_seconds")), 0.0, "%s: aviso > 0" % elo)
		var types: PackedStringArray = PackedStringArray(e.get("types"))
		assert_gt(types.size(), 0, "%s: pelo menos um tipo" % elo)
		var seen: Dictionary = {}
		for t: String in types:
			assert_true(TYPES.has(t), "%s: tipo desconhecido %s" % [elo, t])
			assert_false(seen.has(t), "%s: tipo repetido %s" % [elo, t])
			seen[t] = true


func test_dados_elo_alto_nunca_mais_facil() -> void:
	if table() == null:
		return
	var prev: String = ""
	for elo: String in Rules.ELOS:
		if not data_ok(elo):
			return
		if prev != "":
			assert_gte(int(e_num(elo, "changes_per_turn")), int(e_num(prev, "changes_per_turn")),
				"%s nao tem menos mudancas que %s" % [elo, prev])
			assert_lte(warn_s(elo), warn_s(prev) + EPS, "%s nao tem aviso maior que %s" % [elo, prev])
			for t: String in e_types(prev):
				assert_true(e_types(elo).has(t), "%s mantem o tipo %s de %s" % [elo, t, prev])
		prev = elo
	assert_gt(int(e_num("desafiante", "changes_per_turn")), int(e_num("ferro", "changes_per_turn")),
		"desafiante tem mais mudancas por turno que ferro")
	assert_lt(warn_s("desafiante"), warn_s("ferro"), "desafiante tem aviso menor que ferro")
	for t: String in TYPES:
		assert_true(e_types("desafiante").has(t), "desafiante sorteia %s" % t)


func test_aviso_do_buraco_cabe_na_reacao_do_elo() -> void:
	## D-055/D-079: quem esta no centro de um buraco avisado sai andando antes de ele abrir.
	if table() == null:
		return
	for elo: String in Rules.ELOS:
		if not data_ok(elo):
			return
		var budget: float = speed(elo) * (warn_s(elo) - reaction(elo)) * Perigos.SAFETY
		var need: float = g("hole_size") * 0.5 + body()
		assert_gte(budget, need, "%s: anda %.2f m depois de reagir, precisa %.2f m (aviso %.2f s, reacao %.2f s)" % [
			elo, budget, need, warn_s(elo), reaction(elo)])


func test_dados_globais_tamanhos_inercia_e_fator() -> void:
	if not data_ok("bronze"):
		return
	assert_between(g("safe_radius"), 2.5, 8.0, "safe_radius")
	assert_between(g("hole_size"), 2.0, 6.0, "hole_size")
	assert_between(g("wet_size"), 2.0, 8.0, "wet_size")
	assert_between(g("sticky_size"), 2.0, 8.0, "sticky_size")
	assert_between(g("ramp_size"), 2.0, 8.0, "ramp_size")
	assert_between(g("ramp_length"), 1.0, 4.0, "ramp_length")
	assert_lte(g("ramp_size") + 2.0 * g("ramp_length"), 10.0 + EPS, "rampa inteira <= 10 m")
	assert_between(g("ramp_height"), 0.3, 1.5, "ramp_height")
	assert_lte(g("ramp_height") / g("ramp_length"), 0.5 + EPS, "inclinacao da rampa <= 0,5")
	assert_gte(g("ramp_rise_seconds"), g("ramp_height") / (MAX_DY * tps()) - EPS, "sobe no maximo 0,12 m por quadro")
	assert_lte(g("ramp_rise_seconds"), 2.0, "sobe em ate 2 s")
	var wi: float = g("wet_inertia")
	assert_between(wi, 0.0001, 0.9999, "0 < wet_inertia < 1")
	var tau: float = -1.0 / log(wi)
	assert_between(tau, 0.25, 1.0, "molhado: tau = -1/ln(wet_inertia) entre 0,25 e 1 s (tau %.3f)" % tau)
	assert_between(g("sticky_factor"), 0.3, 0.85, "pegajoso: fator entre 0,3 e 0,85")


func test_rotas_de_fuga_cobrem_todo_perigo() -> void:
	## A rota de fuga livre tem que ser longa o bastante para sair de qualquer perigo registrado.
	if not data_ok("bronze"):
		return
	var length: float = g("escape_path_min")
	assert_lte(length, 12.0, "escape_path_min <= 12 m")
	var types: PackedStringArray = Perigos.registered_types()
	assert_gt(types.size(), 0, "perigos registrados")
	for elo: String in Rules.ELOS:
		for t: String in types:
			var need: float = Perigos.need(t, elo, body())
			if is_nan(need):
				continue
			assert_gte(length, need - EPS, "%s/%s: rota de %.2f m, escape precisa %.2f m" % [t, elo, length, need])


func test_materiais_legiveis_e_distintos() -> void:
	if not data_ok("bronze"):
		return
	var mats: Dictionary = {}
	for f: String in ["warn_material", "wet_material", "sticky_material", "hole_material", "hole_rim_material", "ramp_material"]:
		var r: Resource = g_res(f)
		assert_true(r is BaseMaterial3D, "%s e um BaseMaterial3D (%s)" % [f, r])
		if r is BaseMaterial3D:
			mats[f] = r
	if mats.size() < 6:
		return
	var warn: BaseMaterial3D = mats["warn_material"]
	assert_ne(warn.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "aviso translucido")
	assert_lt(warn.albedo_color.a, 1.0, "aviso com alfa < 1")
	var wet: BaseMaterial3D = mats["wet_material"]
	var wh: float = wet.albedo_color.h * 360.0
	assert_between(wh, 180.0, 250.0, "molhado azul (matiz %.0f)" % wh)
	assert_gte(wet.albedo_color.s, 0.3, "molhado saturado")
	assert_lte(wet.roughness, 0.2, "molhado brilhante (roughness %.2f)" % wet.roughness)
	var sticky: BaseMaterial3D = mats["sticky_material"]
	var sh: float = sticky.albedo_color.h * 360.0
	assert_true((sh >= 75.0 and sh <= 165.0) or (sh >= 260.0 and sh <= 320.0),
		"pegajoso verde ou roxo (matiz %.0f)" % sh)
	assert_gte(sticky.albedo_color.s, 0.3, "pegajoso saturado")
	assert_gte(sticky.roughness, 0.5, "pegajoso fosco (roughness %.2f)" % sticky.roughness)
	var hole: BaseMaterial3D = mats["hole_material"]
	assert_lte(luminance(hole.albedo_color), 0.08, "buraco escuro (luminancia %.3f)" % luminance(hole.albedo_color))
	var rim: BaseMaterial3D = mats["hole_rim_material"]
	assert_true(rim.emission_enabled, "borda do buraco emissiva")
	assert_gte(rim.emission_energy_multiplier, 1.0, "borda do buraco brilha")
	assert_gte(hue_from_red_deg(rim.emission), 90.0, "brilho da borda longe do vermelho inimigo (matiz %.0f)" % (rim.emission.h * 360.0))
	var keys: Array[String] = ["wet_material", "sticky_material", "hole_material", "ramp_material"]
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			var a: Color = (mats[keys[i]] as BaseMaterial3D).albedo_color
			var b: Color = (mats[keys[j]] as BaseMaterial3D).albedo_color
			assert_gte(rgb_dist(a, b), 0.2, "%s e %s distintos" % [keys[i], keys[j]])


# =============================================================================
# Chave "terrain": padrao "off" (testes antigos); menu e "Jogar de novo" ligam "auto"
# =============================================================================

func test_padrao_off_nao_muda_nada() -> void:
	for cfg: Dictionary in [{}, {"terrain": "off"}]:
		Log.clear_buffer()
		var full: Dictionary = {"spawn": "manual", "augments": "off", "round_seconds": 1.0, "max_hits": 100000}
		full.merge(cfg, true)
		var m: Node = await mode(full, false, true)
		if m == null:
			return
		assert_eq(str(m.call(&"get_terrain_setting")), "off", "padrao do scenario_setup = off (%s)" % [cfg])
		assert_eq(add(m, "buraco", Vector3(5, 0, 5)), -1, "off: add_terrain devolve -1")
		await wait_round(m, 4, 6.0)
		assert_eq(events("terrain_warn").size(), 0, "off: nenhuma mudanca em 3 viradas de turno")
		assert_eq(patches(m).size(), 0, "off: nenhuma mudanca viva")
		for x: float in [-10.0, 0.0, 5.0, 10.0]:
			assert_eq(floor_at(m, x, x), "normal", "off: piso normal")
			assert_almost_eq(ground(m, x, x), 0.0, EPS, "off: chao em 0")
			assert_true(walkable(m, x, x), "off: andavel")
		drop(m)


func test_add_terrain_recusa_tipo_desconhecido() -> void:
	var m: Node = await mode({})
	if m == null:
		return
	assert_eq(str(m.call(&"get_terrain_setting")), "manual")
	assert_eq(add(m, "lava", Vector3(5, 0, 5)), -1, "tipo desconhecido = -1")
	for t: String in TYPES:
		assert_gte(add(m, t, Vector3(-12.0 + 8.0 * TYPES.find(t), 0, 10)), 0, "add_terrain(%s) aceito" % t)
	assert_eq(patches(m).size(), TYPES.size(), "uma mudanca viva por chamada")


func test_menu_e_jogar_de_novo_ligam_auto() -> void:
	var menu: Node = Flow.build_menu()
	if menu == null:
		fail_test("Flow.build_menu() nulo")
		return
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
	if not need_method(n, "get_terrain_setting"):
		return
	assert_eq(str(n.call(&"get_terrain_setting")), "auto", "D-079: o jogo pelo menu tem terreno dinamico")
	## "Jogar de novo" da tela de resultado do Reflexo.
	var packed: PackedScene = Flow.result_scene()
	var res: Node = packed.instantiate()
	res.call(&"setup", {"mode": "reflexo", "elo_played": "ouro", "state": "time_up"})
	res.set("auto_navigate", false)
	var got: Array[Node] = []
	res.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	add_child_autofree(res)
	await wait_physics_frames(1)
	res.call(&"play_again")
	assert_eq(got.size(), 1, "play_again pediu uma cena")
	if got.size() == 1 and got[0] != null:
		add_child_autofree(got[0])
		await wait_physics_frames(2)
		assert_eq(str(got[0].call(&"get_terrain_setting")), "auto", "D-079: Jogar de novo mantem o terreno dinamico")
	## Flow.build_mode sem extra continua desligado (testes e perf antigos).
	var plain: Node = Flow.build_mode("reflexo", "ouro")
	plain.set("auto_navigate", false)
	add_child_autofree(plain)
	await wait_physics_frames(2)
	assert_eq(str(plain.call(&"get_terrain_setting")), "off", "Flow.build_mode sem extra = off")


# =============================================================================
# Virada de turno (D-068): quantidade e tipos do elo, aviso, ativacao, fim, log
# =============================================================================

func test_auto_muda_so_na_virada_do_turno_na_quantidade_do_elo() -> void:
	for elo: String in ["ferro", "desafiante"]:
		Log.clear_buffer()
		var m: Node = await _auto_run(elo, 3, Vector2.ZERO, 6, false)
		if m == null:
			return
		var n: int = int(e_num(elo, "changes_per_turn"))
		var wf: int = frames_of(warn_s(elo))
		var r2: int = round_frame(2)
		assert_gt(r2, 0, "%s: log reflexo/round do turno 2" % elo)
		for e: Dictionary in events("terrain_warn"):
			var d: Dictionary = data_of(e)
			assert_gte(int(d.get("round", -1)), 2, "%s: o turno 1 e o terreno original" % elo)
			assert_gte(int(e.get("frame", -1)), r2 - 1, "%s: nada antes da primeira virada" % elo)
			assert_true(e_types(elo).has(str(d.get("type", ""))), "%s: tipo %s permitido" % [elo, d.get("type")])
			assert_almost_eq(float(d.get("warn_s", -1.0)), warn_s(elo), EPS, "%s: warn_s = warn_seconds" % elo)
		for r: int in range(2, 6):
			var ws: Array[Dictionary] = _warns_of_round(r)
			assert_eq(ws.size(), n, "%s: turno %d tem %d mudancas" % [elo, r, n])
			var rf: int = round_frame(r)
			var next_rf: int = round_frame(r + 1)
			for e: Dictionary in ws:
				var id: int = int(data_of(e).get("id", -1))
				assert_almost_eq(int(e.get("frame", -1)), rf, 1, "%s: aviso no quadro da virada do turno %d" % [elo, r])
				var act: Dictionary = event_for("terrain_active", id)
				assert_false(act.is_empty(), "%s: mudanca %d ativou" % [elo, id])
				if not act.is_empty():
					assert_almost_eq(int(act.get("frame", -1)) - int(e.get("frame", -1)), wf, 2,
						"%s: ativa %d quadros depois do aviso" % [elo, wf])
				if next_rf > 0:
					var fim: Dictionary = event_for("terrain_end", id)
					assert_false(fim.is_empty(), "%s: mudanca %d terminou na virada seguinte" % [elo, id])
					if not fim.is_empty():
						assert_almost_eq(int(fim.get("frame", -1)), next_rf, 1, "%s: termina na virada do turno %d" % [elo, r + 1])
		drop(m)


func test_auto_saco_tem_cada_tipo_uma_vez_por_bloco() -> void:
	var elo: String = "desafiante"
	if not data_ok(elo):
		return
	var types: PackedStringArray = e_types(elo)
	var n: int = maxi(int(e_num(elo, "changes_per_turn")), 1)
	var rounds: int = ceili(float(types.size() * 2) / float(n))
	var m: Node = await _auto_run(elo, 5, Vector2.ZERO, rounds + 2)
	if m == null:
		return
	var seq: Array[String] = []
	for e: Dictionary in events("terrain_warn"):
		seq.append(str(data_of(e).get("type", "")))
	assert_gte(seq.size(), types.size() * 2, "dois sacos inteiros")
	var b: int = 0
	while (b + 1) * types.size() <= seq.size():
		var block: Array = seq.slice(b * types.size(), (b + 1) * types.size())
		for t: String in types:
			assert_eq(block.count(t), 1, "saco %d tem %s uma vez (%s)" % [b, t, block])
		b += 1


func test_auto_log_tem_os_campos() -> void:
	var elo: String = "ouro"
	var pos: Vector2 = Vector2(3, -4)
	var m: Node = await _auto_run(elo, 9, pos, 5)
	if m == null:
		return
	var warns: Array[Dictionary] = events("terrain_warn")
	assert_gt(warns.size(), 0, "houve mudancas")
	for e: Dictionary in warns:
		var d: Dictionary = data_of(e)
		for k: String in ["id", "type", "rect", "outer", "warn_s", "round", "player"]:
			assert_true(d.has(k), "terrain_warn tem %s" % k)
		var t: String = str(d.get("type", ""))
		if not TYPES.has(t):
			continue
		var rect: Rect2 = arr_rect(d.get("rect"))
		var outer: Rect2 = arr_rect(d.get("outer"))
		assert_almost_eq(rect.size.x, type_size(t), 0.01, "%s: lado do rect = dado" % t)
		assert_almost_eq(rect.size.y, type_size(t), 0.01, "%s: quadrado" % t)
		var grow: float = g("ramp_length") if t == "rampa" else 0.0
		assert_almost_eq(outer.position.x, rect.position.x - grow, 0.01, "%s: outer = rect + rampa" % t)
		assert_almost_eq(outer.size.x, rect.size.x + 2.0 * grow, 0.01, "%s: outer = rect + rampa" % t)
		assert_almost_eq(outer.size.y, rect.size.y + 2.0 * grow, 0.01, "%s: outer = rect + rampa" % t)
		assert_lt(arr_v2(d.get("player")).distance_to(pos), 0.05, "player = posicao do jogador no aviso")
	for name: String in ["terrain_active", "terrain_end"]:
		for e: Dictionary in events(name):
			assert_true(data_of(e).has("id") and data_of(e).has("type"), "%s tem id e type" % name)


func test_auto_deterministico_com_seed() -> void:
	var elo: String = "desafiante"
	var runs: Array = []
	for i: int in 2:
		Log.clear_buffer()
		var m: Node = await _auto_run(elo, 11, Vector2(2, 2), 5, false)
		if m == null:
			return
		var seq: Array[String] = []
		for e: Dictionary in events("terrain_warn"):
			var d: Dictionary = data_of(e)
			seq.append("%s %s %d" % [d.get("type"), arr_rect(d.get("rect")), int(d.get("round", -1))])
		runs.append(seq)
		drop(m)
	assert_gt((runs[0] as Array).size(), 0, "houve mudancas")
	assert_eq(runs[0], runs[1], "mesma seed, jogador parado: mesma sequencia de tipos e retangulos")


func test_auto_posicionamento_respeita_jogador_e_rotas_de_fuga() -> void:
	var elo: String = "desafiante"
	if not data_ok(elo):
		return
	var safe: float = g("safe_radius")
	var length: float = g("escape_path_min")
	for pos: Vector2 in [Vector2.ZERO, Vector2(12, -12), Vector2(-15, 15)]:
		for seed_value: int in [1, 2]:
			Log.clear_buffer()
			var m: Node = await _auto_run(elo, seed_value, pos, 7, false)
			if m == null:
				return
			for r: int in range(2, 7):
				var ws: Array[Dictionary] = _warns_of_round(r)
				var outers: Array[Rect2] = []
				var blockers: Array[Rect2] = []
				for e: Dictionary in ws:
					var d: Dictionary = data_of(e)
					var o: Rect2 = arr_rect(d.get("outer"))
					var tag: String = "%s turno %d seed %d em %s" % [d.get("type"), r, seed_value, pos]
					assert_true(o.position.x >= -ARENA_HALF - EPS and o.end.x <= ARENA_HALF + EPS
						and o.position.y >= -ARENA_HALF - EPS and o.end.y <= ARENA_HALF + EPS, "%s: dentro da arena (%s)" % [tag, o])
					assert_gte(rect_dist(pos, o), safe - 0.01, "%s: a >= safe_radius do jogador" % tag)
					for other: Rect2 in outers:
						assert_false(o.intersects(other, false), "%s: nao sobrepoe outra do turno" % tag)
					outers.append(o)
					if str(d.get("type", "")) in ["buraco", "pegajoso"]:
						blockers.append(o)
				var routes: Vector2i = escape_routes(pos, blockers, length)
				assert_gte(routes.x, mini(ESCAPE_FREE_MIN, routes.y),
					"turno %d seed %d em %s: %d rotas livres de %d da arena" % [r, seed_value, pos, routes.x, routes.y])
			drop(m)


# =============================================================================
# D-002: pool, sem alocacao por frame
# =============================================================================

func test_pool_nao_cresce_entre_turnos() -> void:
	var elo: String = "desafiante"
	var m: Node = await _auto_run(elo, 4, Vector2.ZERO, 3)
	if m == null:
		return
	var root: Node = m.find_child(NODE_NAME, true, false)
	assert_not_null(root, "contrato: no %s no modo" % NODE_NAME)
	if root == null:
		return
	var n3: int = count_nodes(root)
	var all3: int = count_nodes(m)
	if not await wait_round(m, 9, _short_round(elo) * 7.0 + 5.0):
		fail_test("turno 9 nao chegou")
		return
	await wait_physics_frames(2)
	assert_eq(count_nodes(root), n3, "nos do %s iguais no turno 3 e no 9 (pool)" % NODE_NAME)
	assert_lte(count_nodes(root), MAX_TERRAIN_NODES, "no maximo %d nos de terreno" % MAX_TERRAIN_NODES)
	assert_eq(count_nodes(m), all3, "nos do modo nao crescem com os turnos")


func test_sem_alocacao_nas_funcoes_por_frame() -> void:
	var s: GDScript = need_script(TERRAIN_SCRIPT)
	if s == null:
		return
	var consts: Dictionary = s.get_script_constant_map()
	assert_true(consts.has("TYPES"), "contrato: %s tem TYPES" % TERRAIN_SCRIPT)
	if consts.has("TYPES"):
		assert_eq(PackedStringArray(consts["TYPES"]), TYPES, "TYPES = rampa, buraco, molhado, pegajoso")
	var re: RegEx = RegEx.create_from_string(FORBIDDEN)
	var funcs: Dictionary = _functions(s.source_code)
	for fname: String in funcs:
		if not _per_frame(fname):
			continue
		var m: RegExMatch = re.search(str(funcs[fname]))
		assert_null(m, "%s: %s() aloca por frame (%s)" % [TERRAIN_SCRIPT, fname, m.get_string() if m != null else ""])


func test_sem_alocacao_com_pisos_ativos_e_jogador_andando() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo, "player_pos": [-5, 0, 0]})
	if m == null:
		return
	var wet: int = add(m, "molhado", Vector3(0, 0, 0), 14.0)
	add(m, "pegajoso", Vector3(12, 0, 12))
	add(m, "rampa", Vector3(-11, 0, -11))
	add(m, "buraco", Vector3(12, 0, -12))
	if not await wait_active(m, wet, elo):
		fail_test("molhado nao ativou")
		return
	await wait_physics_frames(frames_of(g("ramp_rise_seconds")) + 3)
	var p: Player = player(m)
	p.command_move(Vector3(5, 0, 0))
	## Aquecimento (primeiros passos) fora da janela medida.
	await tick_frames(30)
	## Um quadro de folga: o retorno do await do GUT ainda solta/cria objetos dele mesmo.
	await tick_frames(1)
	var counts: PackedInt64Array = PackedInt64Array()
	for i: int in 60:
		await tick_frames(1)
		if i == 30:
			p.command_move(Vector3(-5, 0, 0))
		counts.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	var lo: int = counts[0]
	var hi: int = counts[0]
	for c: int in counts:
		lo = mini(lo, c)
		hi = maxi(hi, c)
	assert_eq(hi - lo, 0, "Objects do motor estaveis andando no molhado com pisos ativos (%d..%d)" % [lo, hi])


# =============================================================================
# Visual (dados): aviso e aparencia de cada tipo
# =============================================================================

func test_visual_aviso_e_cada_tipo_com_o_material_dos_dados() -> void:
	var elo: String = "ouro"
	var m: Node = await mode({"elo": elo, "player_pos": [-14, 0, -14]})
	if m == null:
		return
	var warn_mat: Material = g_res("warn_material") as Material
	var centers: Dictionary = {
		"rampa": Vector3(6, 0, 6), "buraco": Vector3(-6, 0, 6), "molhado": Vector3(6, 0, -6), "pegajoso": Vector3(-4, 0, -4),
	}
	var ids: Dictionary = {}
	for t: String in TYPES:
		ids[t] = add(m, t, centers[t])
	await wait_physics_frames(1)
	for t: String in TYPES:
		var d: Dictionary = patch(m, int(ids[t]))
		assert_eq(str(d.get("state", "")), "warning", "%s: em aviso" % t)
		var node: Node3D = d.get("node", null) as Node3D
		assert_not_null(node, "%s: get_terrain_patches() tem o node" % t)
		if node == null:
			continue
		assert_not_null(m.find_child(NODE_NAME, true, false), "contrato: no %s" % NODE_NAME)
		var root: Node = m.find_child(NODE_NAME, true, false)
		if root != null:
			assert_true(root.is_ancestor_of(node), "%s: node dentro de %s" % [t, NODE_NAME])
		assert_true(node.is_visible_in_tree(), "%s: visivel no aviso" % t)
		assert_true(any_covers(meshes_using(node, warn_mat), rect_of(d, "outer")),
			"%s: malha com warn_material cobrindo a pegada no aviso" % t)
	await wait_physics_frames(frames_of(warn_s(elo)) + frames_of(g("ramp_rise_seconds")) + 4)
	for t: String in TYPES:
		var d: Dictionary = patch(m, int(ids[t]))
		assert_eq(str(d.get("state", "")), "active", "%s: ativo" % t)
		var node: Node3D = d.get("node", null) as Node3D
		if node == null:
			continue
		var mat: Material = g_res(str(MATERIAL_FIELD[t])) as Material
		var area: Rect2 = rect_of(d, "outer") if t == "rampa" else rect_of(d, "rect")
		var list: Array[MeshInstance3D] = meshes_using(node, mat)
		assert_true(any_covers(list, area), "%s: malha com %s cobrindo a area" % [t, MATERIAL_FIELD[t]])
		if t == "buraco":
			assert_gt(meshes_using(node, g_res("hole_rim_material") as Material).size(), 0, "buraco: borda brilhante")
		if t == "rampa":
			var top: float = -INF
			for mi: MeshInstance3D in list:
				top = maxf(top, world_aabb(mi).end.y)
			assert_almost_eq(top, g("ramp_height"), 0.1, "rampa: placas no alto do plato")


# --- apoio: parser das funcoes (igual ao de test_projeteis_sem_alocacao.gd) ------------

static func _functions(source: String) -> Dictionary:
	var out: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("^(\\s*)(static\\s+)?func\\s+(\\w+)")
	var lines: PackedStringArray = source.split("\n")
	var i: int = 0
	while i < lines.size():
		var m: RegExMatch = re.search(lines[i])
		if m == null:
			i += 1
			continue
		var indent: int = m.get_string(1).length()
		var fname: String = m.get_string(3)
		var body_lines: PackedStringArray = PackedStringArray()
		var j: int = i + 1
		while j < lines.size():
			var l: String = lines[j]
			var stripped: String = l.strip_edges()
			if stripped != "" and not stripped.begins_with("#"):
				var ind: int = l.length() - l.lstrip("\t ").length()
				if ind <= indent:
					break
			var hash_at: int = l.find("#")
			body_lines.append(l.substr(0, hash_at) if hash_at >= 0 else l)
			j += 1
		out[fname] = "\n".join(body_lines)
		i = j
	return out


static func _per_frame(fname: String) -> bool:
	for p: String in PER_FRAME_PREFIXES:
		if fname.begins_with(p):
			return true
	return false
