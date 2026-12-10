extends "res://tests/_support/contract_test.gd"
## Farm como lane de verdade (D-065, refina D-007/D-027). Contrato: tests/CONTRATO_farm_lane.md.
## Posicoes calculadas a partir das torres da cena: A = torre aliada, E = torre inimiga,
## dir = A -> E no plano XZ, M = meio da lane.

const SCENE: String = "res://src/modes/farm/farm_mode.tscn"
const OBJ_PATH: String = "res://src/modes/farm/farm_objectives.gd"
const MATCH_RESULT_PATH: String = "res://src/core/match_result.gd"
const PROGRESS_PATH: String = "res://src/core/progress_store.gd"
const RESULT: String = "res://src/ui/resultado.tscn"
const IDS: Array[String] = ["cs_por_minuto", "last_hit_sob_torre", "canhao", "vida"]
const MODE_METHODS: Array[String] = [
	"get_player", "get_minions", "get_minion_count", "get_cs", "get_clock", "is_match_over",
	"get_towers", "get_opponent", "get_objectives", "get_wave_count", "spawn_minion",
	"get_result", "get_result_screen", "get_elo",
]
## D-036: piso da faixa de cada elo (meta do objetivo cs_por_minuto).
const CS_TARGETS: Dictionary = {
	"bronze": 5.0, "prata": 5.5, "ouro": 6.3, "platina": 7.0, "esmeralda": 7.4,
	"diamante": 8.0, "mestre": 9.0, "grao_mestre": 10.0, "desafiante": 11.0,
}


# --- helpers -----------------------------------------------------------------

## Cena estatica por padrao: sem waves, minions parados, torres sem atirar, adversario parado.
func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {
		"elo": "bronze", "first_wave_delay": 0.1, "waves_enabled": false, "minions_ai": false,
		"towers_active": false, "opponent_ai": false,
	}
	full.merge(cfg, true)
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return null
	var m: Node = packed.instantiate()
	if not need_prop(m, "auto_navigate") or not need_method(m, "scenario_setup"):
		m.free()
		return null
	m.set("auto_navigate", false)
	m.call(&"scenario_setup", full)
	add_child_autofree(m)
	for meth: String in MODE_METHODS:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(2)
	return m


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return _flat(a).distance_to(_flat(b))


func _geo(m: Node) -> Dictionary:
	var towers: Array = m.call(&"get_towers") as Array
	if towers.size() != 2:
		fail_test("D-065: esperava 2 torres (aliada e inimiga), veio %d" % towers.size())
		return {}
	var ally: Node3D = null
	var enemy: Node3D = null
	for t: Variant in towers:
		var n: Node3D = t as Node3D
		if n == null or not need_prop(n, "team") or not need_prop(n, "attack_range") \
				or not need_prop(n, "attack_interval"):
			return {}
		match str(n.get("team")):
			"ally": ally = n
			"enemy": enemy = n
	if ally == null or enemy == null:
		fail_test("D-065: uma torre com team 'ally' e outra com team 'enemy'")
		return {}
	var a: Vector3 = _flat(ally.global_position)
	var e: Vector3 = _flat(enemy.global_position)
	var dir: Vector3 = (e - a).normalized()
	return {
		"A": a, "E": e, "dir": dir, "side": Vector3(-dir.z, 0.0, dir.x), "M": (a + e) * 0.5,
		"Ra": float(ally.get("attack_range")), "Re": float(enemy.get("attack_range")),
		"ally": ally, "enemy": enemy,
	}


func _spawn(m: Node, team: String, pos: Vector3, kind: String = "normal") -> Node3D:
	var n: Node3D = m.call(&"spawn_minion", team, pos, kind) as Node3D
	if n == null:
		fail_test("contrato: spawn_minion(%s, %s) devolveu null" % [team, kind])
	return n


func _put_player(m: Node, pos: Vector3) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	if p.has_method(&"stop"):
		p.call(&"stop")
	p.global_position = pos
	return p


func _minions(m: Node, team: String) -> Array:
	return m.call(&"get_minions", team) as Array


func _opponent(m: Node) -> Node3D:
	var o: Node3D = m.call(&"get_opponent") as Node3D
	if o == null:
		fail_test("D-065: get_opponent() nao pode ser null")
	return o


func _objective(m: Node, id: String) -> Dictionary:
	for o: Variant in m.call(&"get_objectives") as Array:
		if o is Dictionary and str((o as Dictionary).get("id", "")) == id:
			return o as Dictionary
	fail_test("D-065: falta o objetivo %s em get_objectives()" % id)
	return {}


func _done(m: Node, id: String) -> bool:
	return bool(_objective(m, id).get("done", false))


func _failed(m: Node, id: String) -> bool:
	return bool(_objective(m, id).get("failed", false))


func _progress(m: Node, id: String) -> float:
	return float(_objective(m, id).get("progress", -1.0))


## Last hit scriptado do jogador: deixa o minion com 1 de vida e manda atacar.
func _last_hit(m: Node, target: Node3D) -> bool:
	var p: Node3D = m.call(&"get_player") as Node3D
	if not need_method(p, "command_attack"):
		return false
	var before: int = int(m.call(&"get_cs"))
	target.set("hp", 1.0)
	_put_player(m, target.global_position - Vector3(1.5, 0.0, 0.0))
	p.call(&"command_attack", target)
	await wait_until(func() -> bool: return int(m.call(&"get_cs")) > before, 6.0)
	if int(m.call(&"get_cs")) <= before:
		fail_test("o jogador nao conseguiu o last hit scriptado em 6 s")
		return false
	return true


func _end_match(m: Node) -> void:
	var clock: Object = m.call(&"get_clock") as Object
	clock.call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(3)


func _collect(n: Node, texts: Array[String]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Button:
		texts.append((n as Button).text)
	elif n is Label:
		texts.append((n as Label).text)
	elif n is RichTextLabel:
		texts.append((n as RichTextLabel).get_parsed_text())
	for c: Node in n.get_children():
		_collect(c, texts)


func _text(root: Node) -> String:
	var ts: Array[String] = []
	_collect(root, ts)
	return "\n".join(ts)


# --- torres --------------------------------------------------------------------

func test_duas_torres_na_lane() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	assert_lt((g.A as Vector3).x, (g.E as Vector3).x, "torre aliada no lado de x menor (inimigos vem de +x)")
	assert_gt(float(g.Ra), 0.0)
	assert_gt(float(g.Re), 0.0)
	assert_gt(_flat_dist(g.A, g.E), float(g.Ra) + float(g.Re), "os alcances das torres nao se encostam")


func _shot_wait(g: Dictionary) -> float:
	return maxf(float((g.ally as Node).get("attack_interval")), float((g.enemy as Node).get("attack_interval"))) * 2.0 + 1.5


func test_torres_atiram_em_minions_do_outro_time() -> void:
	var m: Node = await _mode({"towers_active": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var dir: Vector3 = g.dir
	var foe_a: Node3D = _spawn(m, "enemy", (g.A as Vector3) + dir * (float(g.Ra) * 0.5))
	var foe_e: Node3D = _spawn(m, "ally", (g.E as Vector3) - dir * (float(g.Re) * 0.5))
	var own_a: Node3D = _spawn(m, "ally", (g.A as Vector3) + dir * (float(g.Ra) * 0.3) + (g.side as Vector3) * 0.8)
	var far: Node3D = _spawn(m, "enemy", g.M)
	if foe_a == null or foe_e == null or own_a == null or far == null:
		return
	foe_a.set("hp", 1.0)
	foe_e.set("hp", 1.0)
	_put_player(m, (g.A as Vector3) - dir * 1.5)
	await wait_until(func() -> bool:
		return bool(foe_a.call(&"is_dead")) and bool(foe_e.call(&"is_dead")), _shot_wait(g))
	assert_true(bool(foe_a.call(&"is_dead")), "a torre aliada mata o minion inimigo no alcance")
	assert_true(bool(foe_e.call(&"is_dead")), "a torre inimiga mata o minion aliado no alcance")
	assert_eq(int(m.call(&"get_cs")), 0, "kill de torre nao da CS")
	assert_almost_eq(num(own_a, "hp"), num(own_a, "max_hp"), 0.001, "torre nao atira no proprio time")
	assert_almost_eq(num(far, "hp"), num(far, "max_hp"), 0.001, "fora do alcance nao toma tiro")


func test_torre_inimiga_atira_no_jogador_sem_minion_no_alcance() -> void:
	var m: Node = await _mode({"towers_active": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var p: Node3D = _put_player(m, (g.E as Vector3) - (g.dir as Vector3) * (float(g.Re) * 0.5))
	var max_hp: float = num(p, "max_hp")
	await wait_until(func() -> bool: return float(p.get("hp")) < max_hp, _shot_wait(g))
	assert_lt(num(p, "hp"), max_hp, "a torre inimiga atira no jogador no alcance")


func test_torre_inimiga_prefere_minion_ao_jogador() -> void:
	var m: Node = await _mode({"towers_active": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var e: Vector3 = g.E
	var dir: Vector3 = g.dir
	var ally: Node3D = _spawn(m, "ally", e - dir * (float(g.Re) * 0.4))
	if ally == null:
		return
	var p: Node3D = _put_player(m, e - dir * (float(g.Re) * 0.6) + (g.side as Vector3) * 1.0)
	var max_hp: float = num(p, "max_hp")
	await wait_until(func() -> bool: return float(ally.get("hp")) < float(ally.get("max_hp")), _shot_wait(g))
	assert_lt(num(ally, "hp"), num(ally, "max_hp"), "a torre inimiga atira no minion aliado no alcance")
	assert_almost_eq(num(p, "hp"), max_hp, 0.001, "com minion no alcance, a torre nao atira no jogador")


func test_torre_aliada_nao_atira_no_jogador() -> void:
	var m: Node = await _mode({"towers_active": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var p: Node3D = _put_player(m, (g.A as Vector3) + (g.dir as Vector3) * 0.8)
	await wait_seconds(_shot_wait(g))
	assert_almost_eq(num(p, "hp"), num(p, "max_hp"), 0.001)


# --- waves ---------------------------------------------------------------------

func _mean_advance(nodes: Array, g: Dictionary) -> float:
	var s: float = 0.0
	for n: Variant in nodes:
		s += (_flat((n as Node3D).global_position) - (g.A as Vector3)).dot(g.dir as Vector3)
	return s / maxf(1.0, float(nodes.size()))


func test_waves_dos_dois_times_nascem_e_lutam() -> void:
	# Padrao do jogo: waves, minions com IA e dano entre minions (wave_damage_enabled padrao = true).
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return
	var m: Node = packed.instantiate()
	m.set("auto_navigate", false)
	m.call(&"scenario_setup", {"elo": "bronze", "first_wave_delay": 0.1, "opponent_ai": false})
	add_child_autofree(m)
	for meth: String in MODE_METHODS:
		if not need_method(m, meth):
			return
	await wait_until(func() -> bool:
		return _minions(m, "ally").size() >= 6 and _minions(m, "enemy").size() >= 6, 3.0)
	var allies: Array = _minions(m, "ally").duplicate()
	var enemies: Array = _minions(m, "enemy").duplicate()
	assert_eq(allies.size(), 6, "D-027: wave aliada de 6")
	assert_eq(enemies.size(), 6, "D-027: wave inimiga de 6")
	assert_eq((m.call(&"get_minions") as Array).size(), enemies.size(), "get_minions() sem argumento = inimigos")
	var g: Dictionary = _geo(m)
	if g.is_empty() or allies.is_empty() or enemies.is_empty():
		return
	for n: Variant in allies:
		assert_eq(str((n as Node).get("team")), "ally")
	for n: Variant in enemies:
		assert_eq(str((n as Node).get("team")), "enemy")
	var a0: float = _mean_advance(allies, g)
	var e0: float = _mean_advance(enemies, g)
	await wait_seconds(1.0)
	assert_gt(_mean_advance(allies, g), a0 + 0.3, "aliados andam de A para E")
	assert_lt(_mean_advance(enemies, g), e0 - 0.3, "inimigos andam de E para A")
	var hurt := func(list: Array) -> bool:
		for n: Variant in list:
			if not is_instance_valid(n) or bool((n as Node).call(&"is_dead")) \
					or float((n as Node).get("hp")) < float((n as Node).get("max_hp")):
				return true
		return false
	await wait_until(func() -> bool: return hurt.call(allies) and hurt.call(enemies), 20.0)
	assert_true(hurt.call(allies), "minions aliados tomam dano da wave inimiga")
	assert_true(hurt.call(enemies), "minions inimigos tomam dano da wave aliada")
	assert_eq(int(m.call(&"get_cs")), 0, "jogador parado nao ganha CS")


func test_canhao_na_terceira_wave_inimiga() -> void:
	var m: Node = await _mode({"waves_enabled": true, "wave_interval": 0.7, "wave_damage_enabled": false})
	if m == null:
		return
	var count_siege := func() -> int:
		var n: int = 0
		for u: Variant in _minions(m, "enemy"):
			if str((u as Node).get("kind")) == "cerco":
				n += 1
		return n
	await wait_until(func() -> bool: return int(m.call(&"get_wave_count")) >= 2, 4.0)
	assert_eq(int(m.call(&"get_wave_count")), 2)
	assert_gte(_minions(m, "enemy").size(), 12, "2 waves inimigas de 6")
	assert_eq(int(count_siege.call()), 0, "sem canhao nas waves 1 e 2")
	await wait_until(func() -> bool: return int(m.call(&"get_wave_count")) >= 3, 3.0)
	assert_eq(int(m.call(&"get_wave_count")), 3)
	assert_gte(_minions(m, "enemy").size(), 18, "3a wave tambem tem pelo menos 6")
	assert_eq(int(count_siege.call()), 1, "D-065: a 3a wave inimiga tem exatamente 1 minion de cerco")


func test_cerco_tem_mais_vida_que_minion_normal() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var n: Node3D = _spawn(m, "enemy", g.M)
	var c: Node3D = _spawn(m, "enemy", (g.M as Vector3) + (g.dir as Vector3) * 2.0, "cerco")
	if n == null or c == null:
		return
	assert_eq(str(c.get("kind")), "cerco")
	assert_ne(str(n.get("kind")), "cerco")
	assert_gt(num(c, "max_hp"), num(n, "max_hp"), "canhao tem mais vida")


# --- adversario ------------------------------------------------------------------

func test_adversario_existe_e_usa_dados_do_elo() -> void:
	var last: float = -1.0
	for elo: String in ["ferro", "bronze", "ouro", "desafiante"]:
		var m: Node = await _mode({"elo": elo})
		if m == null:
			return
		var o: Node3D = _opponent(m)
		if o == null:
			return
		assert_true(o is Unit, "o adversario e um Unit (o jogador pode ataca-lo)")
		for prop: String in ["cs", "attack_range", "harass_interval", "harass_damage", "retreat_hp_ratio"]:
			if not need_prop(o, prop):
				return
		assert_eq(int(o.get("cs")), 0)
		assert_gt(num(o, "attack_range"), 0.0)
		assert_gt(num(o, "harass_interval"), 0.0)
		assert_between(num(o, "retreat_hp_ratio"), 0.01, 0.99)
		var params: EloParams = Difficulty.params(elo)
		if not need_prop(params, "opponent_harass_damage"):
			return
		assert_almost_eq(num(o, "harass_damage"), float(params.get("opponent_harass_damage")), 0.001,
			"dano da provocacao vem de elos.tres (%s)" % elo)
		assert_gt(num(o, "harass_damage"), 0.0)
		assert_gte(num(o, "harass_damage"), last, "D-010: provocacao nunca fica mais fraca subindo de elo")
		last = num(o, "harass_damage")


func test_adversario_farma_minions_aliados() -> void:
	var m: Node = await _mode({"opponent_ai": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	var o: Node3D = _opponent(m)
	if g.is_empty() or o == null:
		return
	_put_player(m, (g.A as Vector3) - (g.dir as Vector3) * 1.5)
	var ally: Node3D = _spawn(m, "ally", g.M)
	if ally == null:
		return
	ally.set("hp", 1.0)
	o.global_position = (g.M as Vector3) + (g.dir as Vector3) * 3.0
	await wait_until(func() -> bool: return int(o.get("cs")) >= 1, 8.0)
	assert_eq(int(num(o, "cs")), 1, "o adversario da o ultimo golpe nos nossos minions")
	assert_eq(int(m.call(&"get_cs")), 0, "farm do adversario nao e CS do jogador")


func test_adversario_provoca_o_jogador_no_alcance() -> void:
	var m: Node = await _mode({"opponent_ai": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	var o: Node3D = _opponent(m)
	if g.is_empty() or o == null:
		return
	o.global_position = g.M
	var p: Node3D = _put_player(m, (g.M as Vector3) - (g.dir as Vector3) * (num(o, "attack_range") * 0.6))
	var max_hp: float = num(p, "max_hp")
	await wait_until(func() -> bool: return float(p.get("hp")) < max_hp, num(o, "harass_interval") * 2.0 + 3.0)
	assert_lt(num(p, "hp"), max_hp, "D-065: o adversario provoca o jogador que esta no alcance dele")


func test_adversario_parado_pelo_knob_nao_provoca() -> void:
	var m: Node = await _mode({"opponent_ai": false})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	var o: Node3D = _opponent(m)
	if g.is_empty() or o == null:
		return
	o.global_position = g.M
	var p: Node3D = _put_player(m, (g.M as Vector3) - (g.dir as Vector3) * (num(o, "attack_range") * 0.6))
	await wait_seconds(num(o, "harass_interval") * 2.0 + 1.0)
	assert_almost_eq(num(p, "hp"), num(p, "max_hp"), 0.001, "opponent_ai=false: nao ataca")


func test_jogador_bate_no_adversario_que_nao_morre_de_vez() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var g: Dictionary = _geo(m)
	var o: Node3D = _opponent(m)
	if g.is_empty() or o == null:
		return
	o.global_position = g.M
	var p: Node3D = _put_player(m, (g.M as Vector3) - (g.dir as Vector3) * 2.0)
	if not need_method(p, "command_attack"):
		return
	var max_hp: float = num(o, "max_hp")
	p.call(&"command_attack", o)
	await wait_until(func() -> bool: return float(o.get("hp")) < max_hp, 6.0)
	assert_lt(num(o, "hp"), max_hp, "o jogador pode atacar o adversario")
	o.call(&"take_damage", 1.0e6, true)
	await wait_until(func() -> bool:
		var cur: Node = m.call(&"get_opponent") as Node
		return cur != null and is_instance_valid(cur) and not bool(cur.call(&"is_dead")) \
			and float(cur.get("hp")) >= float(cur.get("max_hp")) - 0.001, 12.0)
	var now: Node = m.call(&"get_opponent") as Node
	assert_not_null(now, "o adversario volta")
	if now != null and is_instance_valid(now):
		assert_false(bool(now.call(&"is_dead")), "o adversario nao morre de vez (volta em ate 10 s)")
		assert_almost_eq(num(now, "hp"), num(now, "max_hp"), 0.001, "volta com vida cheia")
	assert_eq(int(m.call(&"get_cs")), 0, "abater o adversario nao conta CS")


func test_adversario_ferido_recua_para_a_torre() -> void:
	var m: Node = await _mode({"opponent_ai": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	var o: Node3D = _opponent(m)
	if g.is_empty() or o == null:
		return
	_put_player(m, (g.A as Vector3) - (g.dir as Vector3) * 1.5)
	o.global_position = g.M
	o.set("hp", num(o, "max_hp") * num(o, "retreat_hp_ratio") * 0.5)
	await wait_until(func() -> bool: return _flat_dist(o.global_position, g.E) <= float(g.Re), 10.0)
	assert_lte(_flat_dist(o.global_position, g.E), float(g.Re), "ferido, o adversario recua para baixo da torre inimiga")


# --- objetivos -------------------------------------------------------------------

func test_objetivos_estrutura_inicial() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var objs: Array = m.call(&"get_objectives") as Array
	assert_eq(objs.size(), 4, "4 objetivos")
	for i: int in mini(objs.size(), IDS.size()):
		var o: Dictionary = objs[i] as Dictionary
		assert_eq(str(o.get("id", "")), IDS[i], "ordem dos objetivos")
		assert_ne(str(o.get("name", "")).strip_edges(), "", "%s tem nome de exibicao" % IDS[i])
		assert_between(float(o.get("progress", -1.0)), 0.0, 1.0)
		assert_false(bool(o.get("done", true)), "%s nao comeca cumprido" % IDS[i])
		assert_false(bool(o.get("failed", true)), "%s nao comeca falho" % IDS[i])
	assert_almost_eq(_progress(m, "cs_por_minuto"), 0.0, 0.0001)
	assert_almost_eq(_progress(m, "last_hit_sob_torre"), 0.0, 0.0001)
	var s: GDScript = need_script(OBJ_PATH)
	if s != null:
		var consts: Dictionary = s.get_script_constant_map()
		assert_eq(Array(consts.get("IDS", [])), Array(IDS), "FarmObjectives.IDS")
		assert_almost_eq(float(consts.get("MIN_HP_RATIO", -1.0)), 0.3, 0.0001, "D-065: 30% de vida")


func test_meta_de_cs_por_minuto_por_elo() -> void:
	var s: GDScript = need_script(OBJ_PATH)
	if s == null:
		return
	for elo: String in CS_TARGETS:
		assert_almost_eq(float(s.call(&"cs_per_min_target", elo)), float(CS_TARGETS[elo]), 0.0001,
			"D-036: meta de CS/min em %s" % elo)


func test_cs_por_minuto_progresso_e_falha_no_fim() -> void:
	var m: Node = await _mode({"elo": "bronze"})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var clock: Object = m.call(&"get_clock") as Object
	clock.call(&"tick", 120.0)
	for i: int in 2:
		var t: Node3D = _spawn(m, "enemy", (g.M as Vector3) + (g.side as Vector3) * (float(i) - 0.5))
		if t == null:
			return
		t.call(&"take_damage", 1.0e6, true)
	await wait_physics_frames(3)
	assert_eq(int(m.call(&"get_cs")), 2)
	var cpm: float = 2.0 / (float(clock.get("elapsed")) / 60.0)
	assert_almost_eq(_progress(m, "cs_por_minuto"), clampf(cpm / 5.0, 0.0, 1.0), 0.02,
		"progresso = CS/min / meta (bronze 5,0)")
	assert_false(_done(m, "cs_por_minuto"), "so se decide no fim")
	assert_false(_failed(m, "cs_por_minuto"), "so se decide no fim")
	await _end_match(m)
	assert_true(_failed(m, "cs_por_minuto"), "1 CS/min no fim nao bate a meta do bronze")
	assert_false(_done(m, "cs_por_minuto"))


func test_cs_por_minuto_cumprido_no_fim() -> void:
	var m: Node = await _mode({"elo": "bronze"})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	for i: int in 26:
		var t: Node3D = _spawn(m, "enemy", (g.M as Vector3) + (g.side as Vector3) * 0.5 * float(i % 3))
		if t == null:
			return
		t.call(&"take_damage", 1.0e6, true)
		await wait_physics_frames(1)
	assert_eq(int(m.call(&"get_cs")), 26)
	assert_false(_done(m, "cs_por_minuto"), "so se decide no fim")
	await _end_match(m)
	assert_true(_done(m, "cs_por_minuto"), "26 CS em 5 min = 5,2 CS/min >= 5,0 (bronze)")
	assert_false(_failed(m, "cs_por_minuto"))


func test_last_hit_sob_a_torre_aliada() -> void:
	var m: Node = await _mode({"tower_last_hits_target": 2})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var a: Vector3 = g.A
	var dir: Vector3 = g.dir
	var o: Dictionary = _objective(m, "last_hit_sob_torre")
	assert_eq(int(o.get("target", -1)), 2, "knob tower_last_hits_target")
	assert_eq(int(o.get("count", -1)), 0)
	var under: Node3D = _spawn(m, "enemy", a + dir * (float(g.Ra) * 0.5))
	if under == null or not await _last_hit(m, under):
		return
	await wait_physics_frames(2)
	assert_eq(int(_objective(m, "last_hit_sob_torre").get("count", -1)), 1, "last hit sob a torre conta")
	assert_almost_eq(_progress(m, "last_hit_sob_torre"), 0.5, 0.0001)
	assert_false(_done(m, "last_hit_sob_torre"))
	var outside: Node3D = _spawn(m, "enemy", a + dir * (float(g.Ra) + 3.0))
	if outside == null or not await _last_hit(m, outside):
		return
	await wait_physics_frames(2)
	assert_eq(int(m.call(&"get_cs")), 2)
	assert_eq(int(_objective(m, "last_hit_sob_torre").get("count", -1)), 1, "fora do alcance da torre aliada nao conta")
	var killed_by_other: Node3D = _spawn(m, "enemy", a + dir * (float(g.Ra) * 0.4))
	if killed_by_other == null:
		return
	killed_by_other.call(&"take_damage", 1.0e6, false)
	await wait_physics_frames(2)
	assert_eq(int(_objective(m, "last_hit_sob_torre").get("count", -1)), 1, "so last hit do jogador conta")
	var under2: Node3D = _spawn(m, "enemy", a + dir * (float(g.Ra) * 0.6) + (g.side as Vector3) * 0.8)
	if under2 == null or not await _last_hit(m, under2):
		return
	await wait_physics_frames(2)
	assert_true(_done(m, "last_hit_sob_torre"), "2 de 2: cumprido na hora")
	assert_almost_eq(_progress(m, "last_hit_sob_torre"), 1.0, 0.0001)
	await _end_match(m)
	assert_true(_done(m, "last_hit_sob_torre"), "cumprido fica travado")
	assert_false(_failed(m, "last_hit_sob_torre"))


func test_last_hit_sob_a_torre_falha_no_fim_sem_meta() -> void:
	var m: Node = await _mode({"tower_last_hits_target": 3})
	if m == null:
		return
	await _end_match(m)
	assert_true(_failed(m, "last_hit_sob_torre"))
	assert_false(_done(m, "last_hit_sob_torre"))


func test_canhao_falha_quando_outra_coisa_mata() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var c: Node3D = _spawn(m, "enemy", g.M, "cerco")
	if c == null:
		return
	await wait_physics_frames(2)
	assert_false(_failed(m, "canhao"))
	c.call(&"take_damage", 1.0e6, false)
	await wait_physics_frames(2)
	assert_true(_failed(m, "canhao"), "canhao morto por outra coisa falha o objetivo na hora")
	assert_false(_done(m, "canhao"))
	await _end_match(m)
	assert_true(_failed(m, "canhao"), "falha fica travada")
	assert_false(_done(m, "canhao"))


func test_canhao_falha_quando_minion_aliado_mata() -> void:
	var m: Node = await _mode({"minions_ai": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	_put_player(m, (g.A as Vector3) - (g.dir as Vector3) * 1.5)
	var c: Node3D = _spawn(m, "enemy", g.M, "cerco")
	var ally: Node3D = _spawn(m, "ally", (g.M as Vector3) - (g.dir as Vector3) * 1.0)
	if c == null or ally == null:
		return
	c.set("hp", 1.0)
	await wait_until(func() -> bool: return _failed(m, "canhao"), 10.0)
	assert_true(bool(c.call(&"is_dead")), "o minion aliado matou o canhao")
	assert_true(_failed(m, "canhao"), "canhao morto por minion aliado falha o objetivo")
	assert_eq(int(m.call(&"get_cs")), 0)


func test_canhao_last_hit_do_jogador_cumpre() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var c: Node3D = _spawn(m, "enemy", g.M, "cerco")
	if c == null:
		return
	await wait_physics_frames(2)
	assert_almost_eq(_progress(m, "canhao"), 0.0, 0.0001, "1 canhao vivo, nenhum abatido")
	if not await _last_hit(m, c):
		return
	await wait_physics_frames(2)
	assert_eq(int(m.call(&"get_cs")), 1, "canhao conta CS")
	assert_almost_eq(_progress(m, "canhao"), 1.0, 0.0001, "1 de 1 canhao abatido pelo jogador")
	assert_false(_failed(m, "canhao"))
	await _end_match(m)
	assert_true(_done(m, "canhao"), "todos os canhoes pelo jogador: cumprido no fim")
	assert_false(_failed(m, "canhao"))


func test_vida_falha_abaixo_de_30_por_cento() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node = m.call(&"get_player") as Node
	var max_hp: float = num(p, "max_hp")
	p.set("hp", max_hp * 0.35)
	await wait_physics_frames(3)
	assert_false(_failed(m, "vida"), "35% ainda nao falha")
	p.set("hp", max_hp * 0.25)
	await wait_physics_frames(3)
	assert_true(_failed(m, "vida"), "D-065: abaixo de 30% de vida falha na hora")
	p.set("hp", max_hp)
	await wait_physics_frames(3)
	assert_true(_failed(m, "vida"), "a falha fica travada mesmo com a vida de volta")
	await _end_match(m)
	assert_false(_done(m, "vida"))


func test_vida_cumprida_no_fim_sem_cair() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node = m.call(&"get_player") as Node
	p.set("hp", num(p, "max_hp") * 0.31)
	await wait_physics_frames(3)
	assert_false(_failed(m, "vida"))
	assert_false(_done(m, "vida"), "so se cumpre no fim")
	await _end_match(m)
	assert_true(_done(m, "vida"), "nunca abaixo de 30%: cumprido no fim")
	assert_false(_failed(m, "vida"))


# --- HUD, fim e resultado --------------------------------------------------------

func test_painel_objetivos_no_hud() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	await wait_physics_frames(3)
	var txt: String = _text(m).to_lower()
	assert_true(txt.contains("objetivos"), "painel com o titulo Objetivos. Texto: %s" % txt)
	for o: Variant in m.call(&"get_objectives") as Array:
		var nm: String = str((o as Dictionary).get("name", "")).to_lower()
		assert_true(nm != "" and txt.contains(nm), "HUD mostra o objetivo '%s'. Texto: %s" % [nm, txt])


func test_fim_decide_todos_os_objetivos_e_monta_o_resultado() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var store_script: GDScript = need_script(PROGRESS_PATH)
	if store_script == null:
		return
	var before: int = (store_script.new().call(&"history", "farm") as Array).size()
	var t: Node3D = _spawn(m, "enemy", g.M)
	if t == null:
		return
	t.call(&"take_damage", 1.0e6, true)
	await wait_physics_frames(2)
	assert_true((m.call(&"get_result") as Dictionary).is_empty(), "sem resultado enquanto roda")
	await _end_match(m)
	assert_true(bool(m.call(&"is_match_over")))
	var objs: Array = m.call(&"get_objectives") as Array
	assert_eq(objs.size(), 4)
	for o: Variant in objs:
		var d: Dictionary = o as Dictionary
		assert_ne(bool(d.get("done", false)), bool(d.get("failed", false)),
			"no fim, %s fica cumprido OU falho: %s" % [d.get("id"), d])
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("mode")), "farm")
	assert_eq(str(r.get("elo_played")), "ouro")
	assert_eq(int(r.get("cs", -1)), 1)
	assert_true(r.has("cs_per_min") and r.has("hp_ratio") and r.has("rating"), "chaves antigas continuam")
	var ro: Array = r.get("objectives", []) as Array
	assert_eq(ro.size(), 4, "MatchResult.farm ganha objectives")
	for i: int in mini(ro.size(), objs.size()):
		var a: Dictionary = ro[i] as Dictionary
		var b: Dictionary = objs[i] as Dictionary
		assert_eq(str(a.get("id")), str(b.get("id")))
		assert_eq(str(a.get("name")), str(b.get("name")))
		assert_eq(bool(a.get("done")), bool(b.get("done")))
	var after: int = (store_script.new().call(&"history", "farm") as Array).size()
	assert_eq(after, before + 1, "D-054: o Farm continua gravando um registro de progresso")
	var screen: Node = m.call(&"get_result_screen") as Node
	assert_not_null(screen, "tela de resultado abre no fim")
	if screen != null:
		var txt: String = _text(screen).to_lower()
		for o: Variant in objs:
			var nm: String = str((o as Dictionary).get("name", "")).to_lower()
			assert_true(txt.contains(nm), "resultado lista '%s'. Texto: %s" % [nm, txt])


func _farm_result(objs: Array) -> Dictionary:
	var s: GDScript = need_script(MATCH_RESULT_PATH)
	if s == null:
		return {}
	return s.call(&"farm", "prata", 30, 300.0, 0.8, objs) as Dictionary


func test_match_result_farm_com_objetivos_e_tela() -> void:
	var objs: Array = [
		{"id": "cs_por_minuto", "name": "Meta CS teste", "progress": 1.0, "done": true, "failed": false},
		{"id": "last_hit_sob_torre", "name": "Sob a torre teste", "progress": 0.4, "done": false, "failed": true},
		{"id": "canhao", "name": "Canhao teste", "progress": 1.0, "done": true, "failed": false},
		{"id": "vida", "name": "Vida teste", "progress": 0.0, "done": false, "failed": true},
	]
	var r: Dictionary = _farm_result(objs)
	if r.is_empty():
		return
	assert_eq(str(r.get("mode")), "farm")
	assert_eq(int(r.get("cs", -1)), 30)
	assert_eq(str(r.get("rating")), EloScore.rate(6.0, 0.8, 300.0), "rating continua EloScore.rate")
	var ro: Array = r.get("objectives", []) as Array
	assert_eq(ro.size(), 4)
	for i: int in mini(ro.size(), 4):
		assert_eq(str((ro[i] as Dictionary).get("id")), str((objs[i] as Dictionary).get("id")))
		assert_eq(bool((ro[i] as Dictionary).get("done")), bool((objs[i] as Dictionary).get("done")))
	var packed: PackedScene = need_scene(RESULT)
	if packed == null:
		return
	var screen: Node = packed.instantiate()
	screen.set("auto_navigate", false)
	screen.call(&"setup", r)
	add_child_autofree(screen)
	await wait_physics_frames(2)
	var txt: String = _text(screen)
	for o: Variant in objs:
		assert_true(txt.contains(str((o as Dictionary).get("name"))), "resultado lista %s. Texto: %s" % [(o as Dictionary).get("name"), txt])
	assert_eq(txt.count("✓"), 2, "um ✓ por objetivo cumprido. Texto: %s" % txt)
	assert_eq(txt.count("✗"), 2, "um ✗ por objetivo nao cumprido. Texto: %s" % txt)
	assert_true(txt.contains("6.0") or txt.contains("6,0"), "CS/min continua na tela")


func test_match_result_farm_sem_objetivos_continua_valendo() -> void:
	var s: GDScript = need_script(MATCH_RESULT_PATH)
	if s == null:
		return
	var r: Dictionary = s.call(&"farm", "bronze", 10, 120.0, 1.0) as Dictionary
	assert_eq(str(r.get("mode")), "farm")
	assert_almost_eq(float(r.get("cs_per_min", -1.0)), 5.0, 0.0001)
	assert_eq((r.get("objectives", []) as Array).size(), 0, "sem objetivos = lista vazia")
