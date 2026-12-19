extends "res://tests/_support/contract_test.gd"
## D-161 na partida: ativacao por proximidade + tecla interagir (G, fase 3) e o efeito, a recompensa
## e a punicao de cada evento de mapa — Circulo da Mare (6 s dentro, sair zera, inimigos chamados,
## carta; dourado = item raro), Altar da Cobica (+25 de ouro e inimigos +5% na pressao ate o fim),
## Poco Calmo (puxa todos os orbes), Estatua Antiga (carta + item sem custo), Selo do Chefe (proximo
## chefe mais forte e com escolta maior, solta 2 baus), Desafio da Formacao (formacao de elite, 40 s
## sem dano = item raro; falhar nao pune alem do combate) e Mercador da Nevoa (so a noite, 3 itens
## por ouro). Reinicio de fase, partida nova e o robo que usa os eventos por regra fixa.
## Lua cheia: tests/kiting/test_eventos_lua_cheia_d161.gd. HUD: tests/hud/test_eventos_hud_d161.gd.
## Depende da fase 3 da D-158 (ouro, itens, baus, elites, tecla G): CONTRATO_progressao_d158_f3.md.
## Contrato: tests/CONTRATO_eventos_d161.md (§5, §6, §9).

const E := preload("res://tests/_support/eventos_d161.gd")
const I := preload("res://tests/_support/itens_d158.gd")
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const DN := preload("res://tests/_support/dia_noite.gd")
const MAP_SEED: int = 1001
const EPS: float = 0.0005
const FORMATIONS_MISTO: PackedStringArray = ["cerco", "barreira", "cunha", "pinca"]


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED, "events": true, "leveling": true, "loot": true,
		"pickups": false, "pickup_drop_chance": 0.0, "item_drop_chance": 0.0, "elite_chance": 0.0,
		"elite_chest_chance": 0.0, "chest_count": 0, "unlocked_items": Array(I.ids()), "full_moon": false}
	full.merge(cfg, true)
	if full.has("enemies") and full["enemies"] == null:
		full.erase("enemies")  # sem a chave: as levas normais (com chefe, D-134)
	var m: Node = spawn_mode(E.SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_map_events", "get_loot", "get_leveling", "get_player", "get_enemies", "get_run",
			"get_ground_height", "is_walkable", "get_pressure", "get_day_night"]:
		if not need_method(m, meth):
			return null
	await _step(3)
	return m


func _ev(m: Node) -> Node:
	var ev: Node = m.call(&"get_map_events") as Node if m != null else null
	if ev == null:
		fail_test("contrato D-161: get_map_events() com 'events' = true")
		return null
	for meth: String in ["get_events", "get_event_node", "activate", "interact", "get_circle_progress",
			"get_enemy_bonus", "is_seal_armed", "get_challenge_left", "get_offers", "buy_offer"]:
		if not need_method(ev, meth):
			return null
	return ev


func _loot(m: Node) -> Node:
	var l: Node = m.call(&"get_loot") as Node if m != null else null
	if l == null:
		fail_test("D-161 depende da fase 3 da D-158: get_loot() com 'loot' = true")
		return null
	for meth: String in ["get_gold", "add_gold", "get_items", "get_chests", "get_stacks"]:
		if not need_method(l, meth):
			return null
	return l


func _lev(m: Node) -> Node:
	var lv: Node = m.call(&"get_leveling") as Node if m != null else null
	if lv == null:
		fail_test("D-161 depende da fase 2 da D-158: get_leveling() com 'leveling' = true")
	return lv


func _state(ev: Node, i: int) -> String:
	var l: Array = ev.call(&"get_events") as Array
	return str((l[i] as Dictionary).get("state", "")) if i >= 0 and i < l.size() else ""


func _pos(ev: Node, i: int) -> Vector3:
	var l: Array = ev.call(&"get_events") as Array
	if i < 0 or i >= l.size():
		fail_test("evento %d nao existe (%d eventos)" % [i, l.size()])
		return Vector3.ZERO
	return (l[i] as Dictionary)["pos"] as Vector3


func _place(m: Node, x: float, z: float) -> void:
	var p: Node3D = m.call(&"get_player") as Node3D
	p.call(&"stop")
	p.global_position = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
	p.reset_physics_interpolation()


## Poe a heroina ao lado do evento i (0,4 m), no chao.
func _go(m: Node, ev: Node, i: int) -> void:
	var at: Vector3 = _pos(ev, i)
	_place(m, at.x + 0.4, at.z)


## Poe a heroina num ponto andavel a >= `dist` m do evento i (dentro de 60 m dele).
func _leave(m: Node, ev: Node, i: int, dist: float) -> void:
	var at: Vector3 = _pos(ev, i)
	for k: int in 64:
		var a: float = TAU * float(k) / 16.0
		var r: float = dist + float(k / 16) * 4.0
		var x: float = at.x + cos(a) * r
		var z: float = at.z + sin(a) * r
		if bool(m.call(&"is_walkable", x, z)):
			_place(m, x, z)
			return
	fail_test("pre-condicao: ponto andavel a %.0f m do evento %d" % [dist, i])


func _press_g() -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_G
		ev.keycode = KEY_G
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


func _total_stacks(l: Node) -> int:
	var n: int = 0
	for e: Variant in l.call(&"get_items") as Array:
		n += int((e as Dictionary).get("stacks", 0))
	return n


func _last_item(l: Node) -> Dictionary:
	var it: Array = l.call(&"get_items") as Array
	return it[it.size() - 1] as Dictionary if not it.is_empty() else {}


func _event_enemies(m: Node, kind: String) -> Array:
	var out: Array = []
	for e: Variant in m.call(&"get_enemies") as Array:
		var o: Object = e as Object
		if o != null and o.has_meta(E.ENEMY_META) and str(o.get_meta(E.ENEMY_META)) == kind:
			out.append(e)
	return out


func _param(kind: String, key: String) -> float:
	var p: Resource = E.params()
	if p == null or not p.has_method(&"get_event"):
		fail_test("contrato D-161: falta %s" % E.PARAMS)
		return NAN
	var d: Resource = p.call(&"get_event", kind) as Resource
	return float((d.get("params") as Dictionary).get(key, NAN)) if d != null else NAN


# === ativacao ==================================================================================

func test_g_ativa_o_evento_perto_e_longe_nao() -> void:
	var m: Node = await _mode({"event_kinds": ["altar_cobica", "estatua_antiga"]})
	var ev: Node = _ev(m)
	if ev == null or _loot(m) == null:
		return
	assert_false(bool(ev.call(&"interact")), "longe de todo evento: interagir nao faz nada")
	assert_false(bool(ev.call(&"activate", 0)), "activate(i) longe nao ativa")
	assert_eq(_state(ev, 0), "disponivel", "continua disponivel")
	_go(m, ev, 0)
	await _step(2)
	await _press_g()
	await _step(2)
	assert_eq(_state(ev, 0), "concluido", "G perto do altar ativa (tecla interagir da fase 3)")
	assert_eq(_state(ev, 1), "disponivel", "so o evento perto")
	assert_gt(Log.find(E.LOG_CAT, "activated").size(), 0, "log event/activated")
	assert_false(bool(ev.call(&"activate", 0)), "um uso por evento")


func test_circulo_nao_usa_a_tecla() -> void:
	var m: Node = await _mode({"event_kinds": ["circulo_mare"], "circle_seconds": 60.0, "circle_summon_units": 0})
	var ev: Node = _ev(m)
	if ev == null:
		return
	_leave(m, ev, 0, 20.0)
	await _step(2)
	assert_false(bool(ev.call(&"interact")), "fora do anel nada acontece")
	assert_almost_eq(float(ev.call(&"get_circle_progress", 0)), 0.0, EPS, "sem progresso fora do anel")
	_go(m, ev, 0)
	await _step(10)
	assert_gt(float(ev.call(&"get_circle_progress", 0)), 0.0, "dentro do anel o progresso anda sozinho (sem G)")
	assert_eq(_state(ev, 0), "ativo", "carregando: estado 'ativo'")


# === Circulo da Mare ===========================================================================

func test_circulo_seis_segundos_dentro_da_uma_carta() -> void:
	assert_almost_eq(_param("circulo_mare", "seconds"), 6.0, 1.0e-6, "dados: 6 s dentro do anel")
	var m: Node = await _mode({"event_kinds": ["circulo_mare"], "circle_seconds": 0.5, "circle_summon_units": 0,
		"circle_golden_chance": 0.0})
	var ev: Node = _ev(m)
	var lv: Node = _lev(m)
	if ev == null or lv == null:
		return
	var pend0: int = int(lv.call(&"get_pending_choices"))
	_go(m, ev, 0)
	await _step(20)
	assert_eq(_state(ev, 0), "ativo", "ainda carregando com 0,33 s")
	await _step(25)
	assert_eq(_state(ev, 0), "concluido", "0,5 s dentro: circulo concluido")
	assert_eq(int(lv.call(&"get_pending_choices")), pend0 + 1, "recompensa: uma escolha de carta (fase 2)")
	assert_true(bool(lv.call(&"is_choosing")), "o painel de cartas abre")
	var logs: Array[Dictionary] = Log.find(E.LOG_CAT, "completed")
	assert_gt(logs.size(), 0, "log event/completed")
	if not logs.is_empty():
		assert_eq(str((logs[0].get("data", logs[0]) as Dictionary).get("reward", "")), "carta", "recompensa 'carta' no log")


func test_circulo_sair_zera_o_progresso() -> void:
	var m: Node = await _mode({"event_kinds": ["circulo_mare"], "circle_seconds": 1.0, "circle_summon_units": 0,
		"circle_golden_chance": 0.0})
	var ev: Node = _ev(m)
	if ev == null:
		return
	_go(m, ev, 0)
	await _step(30)
	assert_almost_eq(float(ev.call(&"get_circle_progress", 0)), 0.5, 0.1, "0,5 s dentro")
	_leave(m, ev, 0, _param("circulo_mare", "radius") + 3.0)
	await _step(2)
	assert_almost_eq(float(ev.call(&"get_circle_progress", 0)), 0.0, EPS, "saiu: progresso zera")
	assert_eq(_state(ev, 0), "disponivel", "saiu: volta a disponivel")
	assert_gt(Log.find(E.LOG_CAT, "circle_reset").size(), 0, "log circle_reset")
	_go(m, ev, 0)
	await _step(40)
	assert_ne(_state(ev, 0), "concluido", "voltou: comeca do zero (0,67 s < 1 s)")
	await _step(30)
	assert_eq(_state(ev, 0), "concluido", "1 s seguido dentro: concluido")


func test_circulo_chama_inimigos_uma_vez() -> void:
	var units: int = 3
	var m: Node = await _mode({"event_kinds": ["circulo_mare"], "circle_seconds": 2.0, "circle_summon_units": units})
	var ev: Node = _ev(m)
	if ev == null:
		return
	assert_eq(_event_enemies(m, "circulo_mare").size(), 0, "antes de entrar: ninguem chamado")
	_go(m, ev, 0)
	await _step(4)
	var got: Array = _event_enemies(m, "circulo_mare")
	assert_eq(got.size(), units, "ao comecar a carregar, %d inimigos atacam (meta 'evento')" % units)
	var at: Vector3 = _pos(ev, 0)
	for e: Variant in got:
		assert_gt(E.flat((e as Node3D).global_position, at), _param("circulo_mare", "radius"), "chamados fora do anel")
	_leave(m, ev, 0, _param("circulo_mare", "radius") + 3.0)
	await _step(2)
	_go(m, ev, 0)
	await _step(4)
	assert_eq(_event_enemies(m, "circulo_mare").size(), units, "reentrar nao chama de novo")


func test_circulo_dourado_da_item_raro() -> void:
	var m: Node = await _mode({"event_kinds": ["circulo_mare"], "circle_seconds": 0.3, "circle_summon_units": 0,
		"circle_golden_chance": 1.0})
	var ev: Node = _ev(m)
	var l: Node = _loot(m)
	var lv: Node = _lev(m)
	if ev == null or l == null or lv == null:
		return
	assert_true(bool(((ev.call(&"get_events") as Array)[0] as Dictionary).get("golden", false)), "golden_chance 1: dourado")
	var n: Node3D = ev.call(&"get_event_node", 0) as Node3D
	if n != null:
		assert_true(n.has_meta(&"dourado") and bool(n.get_meta(&"dourado")), "no do circulo dourado marcado (meta 'dourado')")
	var st0: int = _total_stacks(l)
	var pend0: int = int(lv.call(&"get_pending_choices"))
	_go(m, ev, 0)
	await _step(30)
	assert_eq(_state(ev, 0), "concluido", "dourado concluido")
	assert_eq(_total_stacks(l), st0 + 1, "dourado: um item (fase 3)")
	var it: Dictionary = _last_item(l)
	assert_gte(E.rarity_rank(str(it.get("rarity", ""))), E.rarity_rank("raro"), "item raro ou melhor (%s)" % it.get("rarity", ""))
	assert_eq(int(lv.call(&"get_pending_choices")), pend0, "dourado troca a carta pelo item raro")


# === Altar da Cobica ===========================================================================

func test_altar_da_ouro_e_os_inimigos_ficam_mais_fortes_ate_o_fim() -> void:
	var m: Node = await _mode({"event_kinds": ["altar_cobica"], "leveling": false})
	var ev: Node = _ev(m)
	var l: Node = _loot(m)
	if ev == null or l == null:
		return
	var regs: Array = CHEFE.regulars(m.call(&"get_enemies") as Array)
	if regs.is_empty():
		fail_test("pre-condicao: um inimigo comum")
		return
	var hp0: float = float((regs[0] as Object).get("max_hp"))
	var g0: int = int(l.call(&"get_gold"))
	var pr0: Vector2 = m.call(&"get_pressure") as Vector2
	_go(m, ev, 0)
	await _step(2)
	assert_true(bool(ev.call(&"interact")), "G perto do altar")
	await _step(2)
	assert_eq(int(l.call(&"get_gold")) - g0, 25, "+25 de ouro da partida")
	assert_almost_eq(float(ev.call(&"get_enemy_bonus")), 0.05, EPS, "inimigos +5%")
	var pr: Vector2 = m.call(&"get_pressure") as Vector2
	assert_almost_eq(pr.x - pr0.x, 0.05, EPS, "a cobica soma 0,05 na pressao de vida")
	assert_almost_eq(pr.y - pr0.y, 0.05, EPS, "e na de dano")
	assert_gt(Log.find(E.LOG_CAT, "completed").size(), 0, "log completed")
	# Quem entra depois ja vem mais forte: o reinicio da fase recoloca o comum com a pressao nova.
	var p: Node = m.call(&"get_player") as Node
	p.call(&"take_hit", 1.0, "teste")
	await _step(3)
	var regs2: Array = CHEFE.regulars(m.call(&"get_enemies") as Array)
	if not regs2.is_empty():
		assert_almost_eq(float((regs2[0] as Object).get("max_hp")) / hp0, pr.x / pr0.x, 0.01,
			"depois da cobica o inimigo que entra tem +5% de vida")
	assert_almost_eq(float(ev.call(&"get_enemy_bonus")), 0.05, EPS, "vale ate o fim da partida (reinicio nao tira)")
	assert_eq(_state(ev, 0), "concluido", "altar continua usado depois do reinicio")


# === Poco Calmo ================================================================================

func test_poco_puxa_todos_os_orbes_do_mapa() -> void:
	var m: Node = await _mode({"event_kinds": ["poco_calmo"], "xp_auto_collect": false})
	var ev: Node = _ev(m)
	var lv: Node = _lev(m)
	if ev == null or lv == null or not need_method(lv, "drop_xp") or not need_method(lv, "get_orbs"):
		return
	_go(m, ev, 0)
	await _step(2)
	var at: Vector3 = _pos(ev, 0)
	var dropped: float = 0.0
	var k: int = 0
	var n: int = 0
	while n < 5 and k < 400:
		var a: float = float(k) * 2.399963
		var r: float = 10.0 + fposmod(float(k) * 1.7, 20.0)
		var x: float = cos(a) * r
		var z: float = sin(a) * r
		k += 1
		if bool(m.call(&"is_walkable", x, z)) and E.flat(Vector3(x, 0, z), at) > 8.0:
			if bool(lv.call(&"drop_xp", x, z, 0.5)):
				dropped += 0.5
				n += 1
	assert_eq(n, 5, "pre-condicao: 5 orbes no chao longe do poco")
	await _step(2)
	assert_eq((lv.call(&"get_orbs") as Array).size(), 5, "orbes parados longe (fora do ima)")
	var xp0: float = float(lv.call(&"get_total_xp"))
	assert_true(bool(ev.call(&"interact")), "G no poco")
	var limit: int = int(ceil((_param("poco_calmo", "pull_seconds") + 0.5) * 60.0))
	await _step(limit)
	assert_eq((lv.call(&"get_orbs") as Array).size(), 0, "o poco puxou todos os orbes do mapa")
	assert_almost_eq(float(lv.call(&"get_total_xp")) - xp0, dropped, 0.01, "a experiencia de todos entrou")
	assert_eq(_state(ev, 0), "concluido", "poco usado")


# === Estatua Antiga ============================================================================

func test_estatua_da_carta_e_item_sem_custo() -> void:
	var m: Node = await _mode({"event_kinds": ["estatua_antiga"]})
	var ev: Node = _ev(m)
	var l: Node = _loot(m)
	var lv: Node = _lev(m)
	if ev == null or l == null or lv == null:
		return
	l.call(&"add_gold", 30.0)
	var g0: int = int(l.call(&"get_gold"))
	var st0: int = _total_stacks(l)
	var pend0: int = int(lv.call(&"get_pending_choices"))
	_go(m, ev, 0)
	await _step(2)
	assert_true(bool(ev.call(&"interact")), "G na estatua")
	await _step(3)
	assert_eq(int(lv.call(&"get_pending_choices")), pend0 + 1, "uma escolha de carta gratis")
	assert_eq(_total_stacks(l), st0 + 1, "mais um item")
	assert_eq(int(l.call(&"get_gold")), g0, "sem custo: o ouro nao muda")
	assert_eq(_state(ev, 0), "concluido", "estatua usada")


# === Selo do Chefe =============================================================================

func _boss_after_regulars(m: Node) -> Node3D:
	(m.call(&"get_player") as Node3D).call(&"grant_invulnerability", 36000.0)
	for k: int in 8:
		for e: Variant in CHEFE.regulars(m.call(&"get_enemies") as Array):
			var o: Object = e as Object
			if o.has_meta(E.ENEMY_META):
				continue
			(e as Node).call(&"take_damage", 1.0e9, true)
		await _step(2)
		var b: Node3D = m.call(&"get_boss") as Node3D if m.has_method(&"get_boss") else null
		if b != null:
			await _step(3)  # a escolta entra no passo seguinte (D-146)
			return b
	fail_test("D-134: limpos os comuns, o chefe nao entrou")
	return null


func _free_chests(l: Node) -> int:
	var n: int = 0
	for c: Variant in l.call(&"get_chests") as Array:
		if bool((c as Dictionary).get("free", false)):
			n += 1
	return n


func test_selo_chefe_mais_forte_escolta_maior_e_dois_baus() -> void:
	# Controle: sem o selo.
	var c: Node = await _mode({"event_kinds": ["selo_chefe"], "enemies": null, "leveling": false})
	var lc: Node = _loot(c)
	if lc == null or _ev(c) == null:
		return
	var bc: Node3D = await _boss_after_regulars(c)
	if bc == null:
		return
	var hp_c: float = float(bc.get("max_hp"))
	var dmg_c: float = float(bc.get("attack_damage"))
	var esc_c: int = CHEFE.regulars(c.call(&"get_enemies") as Array).size()
	var ch_c: int = _free_chests(lc)
	bc.call(&"take_damage", 1.0e9, true)
	await _step(3)
	assert_eq(_free_chests(lc) - ch_c, 1, "sem selo: o chefe solta 1 bau (fase 3)")
	c.queue_free()
	await _step(2)
	# Com o selo.
	var m: Node = await _mode({"event_kinds": ["selo_chefe"], "enemies": null, "leveling": false})
	var ev: Node = _ev(m)
	var l: Node = _loot(m)
	if ev == null or l == null:
		return
	_go(m, ev, 0)
	await _step(2)
	assert_true(bool(ev.call(&"interact")), "G no selo")
	assert_true(bool(ev.call(&"is_seal_armed")), "selo armado ate o proximo chefe")
	assert_eq(_state(ev, 0), "ativo", "selo ativo (esperando o chefe)")
	var b: Node3D = await _boss_after_regulars(m)
	if b == null:
		return
	assert_almost_eq(float(b.get("max_hp")) / hp_c, _param("selo_chefe", "boss_hp_mult"), 0.01, "chefe do selo com mais vida")
	assert_almost_eq(float(b.get("attack_damage")) / dmg_c, _param("selo_chefe", "boss_damage_mult"), 0.01, "e mais dano")
	var esc: int = CHEFE.regulars(m.call(&"get_enemies") as Array).size()
	assert_eq(esc - esc_c, int(_param("selo_chefe", "extra_escort")), "escolta maior (+extra_escort guardas)")
	var ch0: int = _free_chests(l)
	b.call(&"take_damage", 1.0e9, true)
	await _step(3)
	assert_eq(_free_chests(l) - ch0, 2, "chefe do selo derrubado pela heroina: 2 baus gratis")
	assert_false(bool(ev.call(&"is_seal_armed")), "o selo vale so para um chefe")
	assert_eq(_state(ev, 0), "concluido", "selo concluido")


# === Desafio da Formacao =======================================================================

func _start_challenge(m: Node, ev: Node) -> Array:
	_go(m, ev, 0)
	await _step(2)
	assert_true(bool(ev.call(&"interact")), "G no desafio")
	await _step(4)
	return _event_enemies(m, "desafio_formacao")


func test_desafio_surge_formacao_de_elite() -> void:
	var units: int = int(_param("desafio_formacao", "units"))
	var m: Node = await _mode({"event_kinds": ["desafio_formacao"]})
	var ev: Node = _ev(m)
	if ev == null or _loot(m) == null:
		return
	var got: Array = await _start_challenge(m, ev)
	assert_eq(got.size(), units, "%d inimigos do desafio (meta 'evento')" % units)
	for e: Variant in got:
		assert_true((e as Object).has_method(&"is_elite") and bool((e as Object).call(&"is_elite")), "todos elite (fase 3)")
	assert_almost_eq(float(ev.call(&"get_challenge_left")), _param("desafio_formacao", "seconds"), 0.2, "40 s no relogio")
	assert_eq(_state(ev, 0), "ativo", "desafio em andamento")
	var logs: Array[Dictionary] = Log.find(E.LOG_CAT, "challenge_start")
	assert_eq(logs.size(), 1, "log challenge_start")
	if not logs.is_empty():
		var d: Dictionary = logs[0].get("data", logs[0]) as Dictionary
		assert_true(str(d.get("formation", "")) in FORMATIONS_MISTO, "formacao da D-138 compativel com o Misto (%s)" % d.get("formation", ""))
		assert_eq(int(d.get("units", -1)), units, "log com as unidades")


func test_desafio_vencido_sem_dano_da_item_raro() -> void:
	var m: Node = await _mode({"event_kinds": ["desafio_formacao"]})
	var ev: Node = _ev(m)
	var l: Node = _loot(m)
	if ev == null or l == null:
		return
	var got: Array = await _start_challenge(m, ev)
	if got.is_empty():
		return
	var st0: int = _total_stacks(l)
	for e: Variant in got:
		(e as Node).call(&"take_damage", 1.0e9, true)
	await _step(3)
	assert_eq(_state(ev, 0), "concluido", "formacao derrotada a tempo e sem dano")
	assert_eq(_total_stacks(l), st0 + 1, "recompensa: um item")
	assert_gte(E.rarity_rank(str(_last_item(l).get("rarity", ""))), E.rarity_rank("raro"), "item raro ou melhor")
	assert_lt(float(ev.call(&"get_challenge_left")), 0.0, "sem desafio em andamento (-1)")


func test_desafio_falha_ao_levar_dano_sem_punicao_extra() -> void:
	var m: Node = await _mode({"event_kinds": ["desafio_formacao"]})
	var ev: Node = _ev(m)
	var l: Node = _loot(m)
	if ev == null or l == null:
		return
	l.call(&"add_gold", 40.0)
	var got: Array = await _start_challenge(m, ev)
	if got.is_empty():
		return
	var g0: int = int(l.call(&"get_gold"))
	var st0: int = _total_stacks(l)
	var pr0: Vector2 = m.call(&"get_pressure") as Vector2
	(m.call(&"get_player") as Node).call(&"take_hit", 1.0, "teste")
	await _step(3)
	assert_eq(_state(ev, 0), "falhou", "levou dano: desafio falhou")
	assert_gt(Log.find(E.LOG_CAT, "failed").size(), 0, "log failed")
	assert_eq(_total_stacks(l), st0, "sem item")
	assert_eq(int(l.call(&"get_gold")), g0, "nao tira ouro")
	assert_eq(m.call(&"get_pressure") as Vector2, pr0, "nao muda a pressao")
	assert_almost_eq(float(ev.call(&"get_enemy_bonus")), 0.0, EPS, "nao deixa os inimigos mais fortes")
	assert_false(bool(ev.call(&"activate", 0)), "o desafio nao recomeca")


func test_desafio_falha_por_tempo_e_a_formacao_continua() -> void:
	var m: Node = await _mode({"event_kinds": ["desafio_formacao"], "challenge_seconds": 0.5})
	var ev: Node = _ev(m)
	var l: Node = _loot(m)
	if ev == null or l == null:
		return
	(m.call(&"get_player") as Node3D).call(&"grant_invulnerability", 36000.0)
	var got: Array = await _start_challenge(m, ev)
	if got.is_empty():
		return
	await _step(45)
	assert_eq(_state(ev, 0), "falhou", "o tempo acabou: falhou")
	var alive: int = 0
	for e: Variant in got:
		if is_instance_valid(e) and not bool((e as Node).call(&"is_dead")):
			alive += 1
	assert_eq(alive, got.size(), "a formacao continua em campo (so o combate)")
	var st0: int = _total_stacks(l)
	for e: Variant in got:
		(e as Node).call(&"take_damage", 1.0e9, true)
	await _step(3)
	assert_eq(_total_stacks(l), st0, "derrotar depois do tempo nao da o item")


func test_inimigos_de_evento_nao_seguram_a_fase() -> void:
	var m: Node = await _mode({"event_kinds": ["desafio_formacao"], "enemies": null, "leveling": false})
	var ev: Node = _ev(m)
	if ev == null or _loot(m) == null:
		return
	var got: Array = await _start_challenge(m, ev)
	if got.is_empty():
		return
	var b: Node3D = await _boss_after_regulars(m)
	assert_not_null(b, "com o desafio vivo, limpar os comuns da fase ainda chama o chefe")


# === Mercador da Nevoa =========================================================================

func test_mercador_so_a_noite_vende_3_itens_por_ouro() -> void:
	var m: Node = await _mode({"event_kinds": ["mercador_nevoa"]})
	var ev: Node = _ev(m)
	var l: Node = _loot(m)
	if ev == null or l == null:
		return
	_go(m, ev, 0)
	await _step(2)
	assert_eq(_state(ev, 0), "oculto", "de dia o mercador nao aparece")
	assert_false(bool(ev.call(&"interact")), "de dia nao ha com quem negociar")
	var dn: Object = m.call(&"get_day_night") as Object
	var p: Resource = DN.params()
	dn.call(&"set_match_time", DN.mid_of(p, &"noite"))
	await _step(3)
	assert_eq(_state(ev, 0), "disponivel", "a noite o mercador aparece")
	var n: Node3D = ev.call(&"get_event_node", 0) as Node3D
	if n != null:
		assert_true(n.is_visible_in_tree(), "no do mercador visivel a noite")
	var offers: Array = ev.call(&"get_offers", 0) as Array
	assert_eq(offers.size(), 3, "3 itens a venda")
	var prices: Dictionary = E.params().get("merchant_prices") as Dictionary
	var ids: Dictionary = {}
	for o: Variant in offers:
		var d: Dictionary = o as Dictionary
		ids[str(d.get("id", ""))] = true
		assert_true(str(d.get("id", "")) in I.ids(), "item conhecido (%s)" % d.get("id", ""))
		assert_eq(int(d.get("price", -1)), int(prices.get(str(d.get("rarity", "")), -2)), "preco da raridade em ouro")
		assert_false(bool(d.get("sold", true)), "comeca a venda")
	assert_eq(ids.size(), 3, "3 itens diferentes")
	assert_false(bool(ev.call(&"buy_offer", 0, 0)), "sem ouro nao compra")
	l.call(&"add_gold", 500.0)
	var g0: int = int(l.call(&"get_gold"))
	var st0: int = _total_stacks(l)
	assert_true(bool(ev.call(&"buy_offer", 0, 0)), "com ouro e perto compra")
	assert_eq(g0 - int(l.call(&"get_gold")), int((offers[0] as Dictionary)["price"]), "cobra o preco")
	assert_eq(_total_stacks(l), st0 + 1, "o item entra")
	assert_true(bool(((ev.call(&"get_offers", 0) as Array)[0] as Dictionary).get("sold", false)), "oferta vendida")
	assert_false(bool(ev.call(&"buy_offer", 0, 0)), "nao vende duas vezes")
	assert_gt(Log.find(E.LOG_CAT, "merchant_bought").size(), 0, "log merchant_bought")
	_leave(m, ev, 0, 10.0)
	await _step(2)
	assert_false(bool(ev.call(&"buy_offer", 0, 1)), "longe nao compra")
	dn.call(&"set_match_time", DN.mid_of(p, &"dia") + float(p.get(&"cycle_seconds")))
	await _step(3)
	assert_eq(_state(ev, 0), "oculto", "o dia volta: o mercador some")


func test_mercador_ofertas_pela_semente() -> void:
	var a: Array = []
	for k: int in 2:
		var m: Node = await _mode({"event_kinds": ["mercador_nevoa"], "day_night_start": DN.mid_of(DN.params(), &"noite")})
		var ev: Node = _ev(m)
		if ev == null:
			return
		await _step(2)
		var ids: Array = []
		for o: Variant in ev.call(&"get_offers", 0) as Array:
			ids.append(str((o as Dictionary).get("id", "")))
		a.append(ids)
		m.queue_free()
		await _step(2)
	assert_eq(a[0], a[1], "mesma semente: mesmas ofertas")


func test_painel_do_mercador_abre_perto_e_fecha_longe() -> void:
	var m: Node = await _mode({"event_kinds": ["mercador_nevoa"], "day_night_start": DN.mid_of(DN.params(), &"noite")})
	var ev: Node = _ev(m)
	if ev == null:
		return
	_go(m, ev, 0)
	await _step(2)
	assert_true(bool(ev.call(&"interact")), "G no mercador abre a venda")
	await _step(2)
	var panel: Control = m.find_child("MerchantPanel", true, false) as Control
	assert_not_null(panel, "Control 'MerchantPanel'")
	if panel == null:
		return
	assert_true(panel.is_visible_in_tree(), "painel aberto perto")
	var cards: int = 0
	for c: Node in panel.find_children("*", "Control", true, false):
		if c.has_meta(&"offer_index"):
			cards += 1
	assert_eq(cards, 3, "uma oferta por Control (meta offer_index)")
	_leave(m, ev, 0, 10.0)
	await _step(3)
	assert_false(panel.is_visible_in_tree(), "longe: o painel fecha")


# === reinicio, partida nova e robo =============================================================

func test_partida_nova_comeca_com_eventos_novos() -> void:
	var m: Node = await _mode({"event_kinds": ["altar_cobica"]})
	var ev: Node = _ev(m)
	if ev == null:
		return
	_go(m, ev, 0)
	await _step(2)
	ev.call(&"interact")
	await _step(2)
	m.queue_free()
	await _step(2)
	var m2: Node = await _mode({"event_kinds": ["altar_cobica"]})
	var e2: Node = _ev(m2)
	if e2 == null:
		return
	assert_eq(_state(e2, 0), "disponivel", "partida nova: evento disponivel de novo")
	assert_almost_eq(float(e2.call(&"get_enemy_bonus")), 0.0, EPS, "partida nova: sem a cobica")


func test_robo_usa_os_eventos_pela_regra_fixa() -> void:
	var kinds: Array = ["altar_cobica", "estatua_antiga", "poco_calmo", "circulo_mare"]
	var m: Node = await _mode({"event_kinds": kinds, "events_auto": true, "events_auto_first_s": 0.2,
		"events_auto_gap_s": 0.2, "xp_auto_collect": true, "loot_auto_collect": true, "circle_summon_units": 0})
	var ev: Node = _ev(m)
	var lv: Node = _lev(m)
	if ev == null or lv == null:
		return
	for f: int in 150:
		if bool(lv.call(&"is_choosing")):
			lv.call(&"choose_card", 0)  # como o BalanceRunner: escolher nao gasta tempo de partida
		await get_tree().physics_frame
	var done: Array = []
	for i: int in kinds.size():
		if _state(ev, i) == "concluido":
			done.append(i)
	assert_eq(done, [0, 1, 2, 3], "o robo ativa cada evento sozinho, na ordem, sem andar (%s)" % [done])
	var logs: Array[Dictionary] = Log.find(E.LOG_CAT, "activated")
	assert_eq(logs.size(), kinds.size(), "um log activated por evento")
	for lg: Dictionary in logs:
		assert_true(bool((lg.get("data", lg) as Dictionary).get("auto", false)), "log com auto = true")
