extends "res://tests/_support/contract_test.gd"
## Modo Controle de Wave: cena (D-012, D-048, D-050, D-027, D-008, D-010, D-047).
## Contrato: tests/CONTRATO_modo_wave.md. As posicoes sao calculadas a partir
## das torres da propria cena (sem coordenadas fixas): A = torre aliada,
## E = torre inimiga, dir = A -> E no plano XZ, M = meio da lane.

const SCENE: String = "res://src/modes/wave/wave_mode.tscn"
const OBJECTIVES_PATH: String = "res://src/modes/wave/wave_objectives.gd"
const ELO_SCORE_PATH: String = "res://src/core/elo_score.gd"
const MATCH_RESULT_PATH: String = "res://src/core/match_result.gd"
const FLOW: String = "res://src/ui/flow.gd"
const MENU: String = "res://src/ui/menu.tscn"
const RESULT: String = "res://src/ui/resultado.tscn"
const OBJECTIVES: Array[String] = ["freeze", "fight", "protect", "deny", "recall"]
const DISPLAY: Dictionary = {
	"freeze": "Congelar", "fight": "Lutar", "protect": "Proteger",
	"deny": "Negar farm", "recall": "Voltar à base",
}
const MODE_METHODS: Array[String] = [
	"get_elo", "get_player", "get_objective", "objective_hold_seconds", "objective_progress",
	"is_objective_met", "objective_condition", "snapshot", "get_params", "get_towers",
	"get_minions", "spawn_minion", "get_enemy_laner", "get_cs", "get_clock", "is_match_over",
	"get_result", "get_result_screen", "back_to_menu",
]

## Pecas postas por _setup(), para _break() mexer nelas.
var _placed: Dictionary = {}


# --- helpers -----------------------------------------------------------------

## Cena estatica por padrao: sem waves automaticas, minions parados, torres sem atirar.
func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {
		"elo": "bronze", "objective": "freeze", "first_wave_delay": 0.1,
		"waves_enabled": false, "minions_ai": false, "towers_active": false,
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


## {A, E, dir, side, M, Ra, Re} a partir de get_towers(); {} se o contrato falhar.
func _geo(m: Node) -> Dictionary:
	var towers: Array = m.call(&"get_towers") as Array
	if towers.size() != 2:
		fail_test("D-048: esperava 2 torres (aliada e inimiga), veio %d" % towers.size())
		return {}
	var ally: Node3D = null
	var enemy: Node3D = null
	for t: Variant in towers:
		var n: Node3D = t as Node3D
		if n == null or not need_prop(n, "team") or not need_prop(n, "attack_range"):
			return {}
		match str(n.get("team")):
			"ally": ally = n
			"enemy": enemy = n
	if ally == null or enemy == null:
		fail_test("D-048: uma torre com team 'ally' e outra com team 'enemy'")
		return {}
	var a: Vector3 = _flat(ally.global_position)
	var e: Vector3 = _flat(enemy.global_position)
	var dir: Vector3 = (e - a).normalized()
	return {
		"A": a, "E": e, "dir": dir, "side": Vector3(-dir.z, 0.0, dir.x),
		"M": (a + e) * 0.5,
		"Ra": float(ally.get("attack_range")), "Re": float(enemy.get("attack_range")),
		"ally": ally, "enemy": enemy,
	}


func _spawn(m: Node, team: String, pos: Vector3) -> Node3D:
	var n: Node3D = m.call(&"spawn_minion", team, pos) as Node3D
	if n == null:
		fail_test("contrato: spawn_minion(%s) devolveu null" % team)
	return n


func _put_player(m: Node, pos: Vector3) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	if p.has_method(&"stop"):
		p.call(&"stop")
	p.global_position = pos
	return p


func _kill(n: Node) -> void:
	n.call(&"take_damage", 1.0e6, false)


func _params(m: Node) -> Resource:
	return m.call(&"get_params") as Resource


func _progress(m: Node) -> float:
	return float(m.call(&"objective_progress"))


func _met(m: Node) -> bool:
	return bool(m.call(&"is_objective_met"))


# --- montagem de cada objetivo ------------------------------------------------

## Poe a cena num estado em que a condicao do objetivo vale (valid) ou nao vale.
func _setup(m: Node, g: Dictionary, obj: String, valid: bool) -> bool:
	_placed = {}
	var p: Resource = _params(m)
	var a: Vector3 = g.A
	var e: Vector3 = g.E
	var dir: Vector3 = g.dir
	var side: Vector3 = g.side
	var mid: Vector3 = g.M
	var ra: float = g.Ra
	var re: float = g.Re
	# Jogador longe de tudo por padrao (atras da torre aliada).
	_put_player(m, a - dir * 1.5)
	match obj:
		"freeze":
			var depth: float = num(p, "freeze_zone_depth")
			var front: Vector3 = a + dir * (ra + depth * 0.5) if valid else a + dir * (ra * 0.5)
			_placed["front"] = _spawn(m, "enemy", front)
			_placed["back"] = _spawn(m, "enemy", front + dir * 1.0 + side * 0.4)
		"fight":
			var adv: int = int(num(p, "fight_min_advantage"))
			var hw: float = num(p, "fight_zone_half_width")
			_placed["enemy"] = _spawn(m, "enemy", mid + dir * (hw * 0.25))
			var n: int = adv + 1 if valid else adv
			var allies: Array = []
			for i: int in n:
				allies.append(_spawn(m, "ally", mid - dir * (hw * 0.25) + side * (0.4 * float(i) - 0.6)))
			_placed["allies"] = allies
		"protect":
			var rad: float = num(p, "protect_radius")
			_placed["a1"] = _spawn(m, "ally", mid)
			_placed["a2"] = _spawn(m, "ally", mid + dir * 1.0)
			_placed["enemy"] = _spawn(m, "enemy", e - dir * 1.0)
			if valid:
				_put_player(m, mid - dir * minf(1.0, rad * 0.5))
			else:
				_put_player(m, mid + dir * 2.0)
		"deny":
			var dr: float = num(p, "deny_radius")
			_placed["ally"] = _spawn(m, "ally", mid)
			var laner: Node3D = m.call(&"get_enemy_laner") as Node3D
			if laner == null:
				fail_test("contrato: get_enemy_laner() nulo no objetivo deny")
				return false
			_placed["laner"] = laner
			laner.global_position = mid + dir * (dr + 2.0) if valid else mid + dir * (dr * 0.5)
		"recall":
			var need: int = int(num(p, "recall_min_minions"))
			var n: int = need if valid else need - 1
			var allies: Array = []
			for i: int in n:
				allies.append(_spawn(m, "ally", e - dir * (re * 0.5) + side * (0.35 * float(i) - 1.0)))
			_placed["allies"] = allies
	for v: Variant in _placed.values():
		if v == null:
			return false
	await wait_physics_frames(2)
	assert_eq(bool(m.call(&"objective_condition")), valid,
		"%s: montagem %s deveria deixar a condicao = %s" % [obj, "valida" if valid else "invalida", valid])
	return true


## A partir de uma montagem valida, quebra a condicao.
func _break(m: Node, g: Dictionary, obj: String) -> void:
	var p: Resource = _params(m)
	match obj:
		"freeze":
			(_placed["front"] as Node3D).global_position = (g.A as Vector3) + (g.dir as Vector3) * (float(g.Ra) * 0.5)
		"fight":
			_kill((_placed["allies"] as Array)[0])
		"protect":
			(_placed["enemy"] as Node3D).global_position = (g.A as Vector3) + (g.dir as Vector3) * (float(g.Ra) * 0.5)
		"deny":
			(_placed["laner"] as Node3D).global_position = (g.M as Vector3) + (g.dir as Vector3) * (num(p, "deny_radius") * 0.5)
		"recall":
			_kill((_placed["allies"] as Array)[0])


func _case_ok(obj: String) -> void:
	var m: Node = await _mode({"objective": obj, "hold_seconds": 1.0})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty() or not await _setup(m, g, obj, true):
		return
	await wait_until(func() -> bool: return _met(m), 3.0)
	assert_true(_met(m), "D-050: %s mantido por 1 s deveria cumprir" % obj)
	assert_almost_eq(_progress(m), 1.0, 0.0001)


func _case_fail(obj: String) -> void:
	var m: Node = await _mode({"objective": obj, "hold_seconds": 1.0})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty() or not await _setup(m, g, obj, false):
		return
	await wait_seconds(1.6)
	assert_false(_met(m), "%s: condicao falsa nao pode cumprir" % obj)
	assert_almost_eq(_progress(m), 0.0, 0.0001, "%s: sem condicao, progresso fica em 0" % obj)


func _case_break(obj: String) -> void:
	var m: Node = await _mode({"objective": obj, "hold_seconds": 2.0})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty() or not await _setup(m, g, obj, true):
		return
	await wait_seconds(0.8)
	var before: float = _progress(m)
	assert_gt(before, 0.15, "%s: progresso deveria ter subido em 0,8 s (veio %s)" % [obj, before])
	assert_lt(before, 1.0)
	_break(m, g, obj)
	await wait_physics_frames(3)
	assert_false(bool(m.call(&"objective_condition")), "%s: a quebra deveria desfazer a condicao" % obj)
	assert_almost_eq(_progress(m), 0.0, 0.0001, "D-050: %s quebrado antes do tempo zera o progresso" % obj)
	await wait_seconds(1.6)
	assert_false(_met(m), "%s: 0,8 s + 1,6 s com quebra no meio nao cumpre 2 s seguidos" % obj)


# --- cena e configuracao -------------------------------------------------------

func test_objetivo_configurado_padrao_e_desconhecido() -> void:
	for obj: String in OBJECTIVES:
		var m: Node = await _mode({"objective": obj})
		if m == null:
			return
		assert_eq(str(m.call(&"get_objective")), obj)
		assert_false(_met(m))
		assert_almost_eq(_progress(m), 0.0, 0.0001)
	var d: Node = await _mode({})
	if d != null:
		assert_eq(str(d.call(&"get_objective")), "freeze", "objetivo padrao = freeze")
	var u: Node = await _mode({"objective": "combo"})
	if u != null:
		assert_eq(str(u.call(&"get_objective")), "freeze", "objetivo desconhecido vira freeze")


func test_elo_define_o_jogador() -> void:
	var m: Node = await _mode({"elo": "desafiante"})
	if m == null:
		return
	assert_eq(str(m.call(&"get_elo")), "desafiante")
	var params: EloParams = Difficulty.params("desafiante")
	assert_almost_eq(num(m.call(&"get_player") as Object, "max_hp"), params.player_max_hp, 0.001,
		"D-010: o jogador usa os parametros do elo")


func test_tempo_do_objetivo_vem_dos_dados_ou_do_knob() -> void:
	for obj: String in OBJECTIVES:
		var m: Node = await _mode({"objective": obj})
		if m == null:
			return
		var p: Resource = _params(m)
		if not need_method(p, "hold_seconds_for"):
			return
		assert_almost_eq(float(m.call(&"objective_hold_seconds")), float(p.call(&"hold_seconds_for", obj)), 0.0001,
			"%s: tempo do objetivo vem de wave_mode.tres" % obj)
	var k: Node = await _mode({"objective": "recall", "hold_seconds": 1.25})
	if k != null:
		assert_almost_eq(float(k.call(&"objective_hold_seconds")), 1.25, 0.0001, "knob hold_seconds")


func test_duas_torres_na_lane() -> void:
	var m: Node = await _mode({})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var p: Resource = _params(m)
	assert_lt((g.A as Vector3).x, (g.E as Vector3).x, "torre aliada no lado de x menor")
	assert_almost_eq(float(g.Ra), num(p, "tower_range"), 0.0001, "alcance da torre vem dos dados")
	assert_almost_eq(float(g.Re), num(p, "tower_range"), 0.0001)
	assert_gt(_flat_dist(g.A, g.E), float(g.Ra) + float(g.Re) + 2.0 * num(p, "freeze_zone_depth"),
		"lane longa o bastante para as zonas dos objetivos")


func test_snapshot_reflete_a_cena() -> void:
	var m: Node = await _mode({"objective": "protect"})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var a1: Node3D = _spawn(m, "ally", g.M)
	var a2: Node3D = _spawn(m, "ally", (g.M as Vector3) + (g.dir as Vector3))
	var e1: Node3D = _spawn(m, "enemy", (g.E as Vector3) - (g.dir as Vector3))
	if a1 == null or a2 == null or e1 == null:
		return
	var ppos: Vector3 = (g.M as Vector3) - (g.dir as Vector3) * 0.5
	_put_player(m, ppos)
	await wait_physics_frames(2)
	assert_eq((m.call(&"get_minions", "ally") as Array).size(), 2)
	assert_eq((m.call(&"get_minions", "enemy") as Array).size(), 1)
	assert_eq(str(a1.get("team")), "ally")
	assert_eq(str(e1.get("team")), "enemy")
	var s: Dictionary = m.call(&"snapshot") as Dictionary
	for k: String in ["allied_tower", "enemy_tower", "allied_tower_range", "enemy_tower_range",
			"player", "allied", "enemy", "laner"]:
		assert_true(s.has(k), "snapshot tem a chave %s" % k)
	assert_lt(_flat_dist(s.get("allied_tower", Vector3.INF), g.A), 0.01)
	assert_lt(_flat_dist(s.get("enemy_tower", Vector3.INF), g.E), 0.01)
	assert_lt(_flat_dist(s.get("player", Vector3.INF), ppos), 0.05)
	assert_eq((s.get("allied", []) as Array).size(), 2)
	assert_eq((s.get("enemy", []) as Array).size(), 1)
	assert_null(s.get("laner", 0), "sem laner fora do deny")
	_kill(a2)
	await wait_physics_frames(2)
	s = m.call(&"snapshot") as Dictionary
	assert_eq((s.get("allied", []) as Array).size(), 1, "minion morto sai do snapshot")
	assert_eq((m.call(&"get_minions", "ally") as Array).size(), 1, "minion morto sai de get_minions")
	var obj_script: GDScript = need_script(OBJECTIVES_PATH)
	if obj_script != null:
		assert_eq(bool(m.call(&"objective_condition")),
			bool(obj_script.call(&"condition", "protect", s, _params(m))),
			"objective_condition() = WaveObjectives.condition(objetivo, snapshot(), params)")


func test_laner_inimigo_so_no_deny() -> void:
	var f: Node = await _mode({"objective": "freeze"})
	if f != null:
		assert_null(f.call(&"get_enemy_laner"), "sem laner fora do deny")
	var d: Node = await _mode({"objective": "deny"})
	if d == null:
		return
	var laner: Node3D = d.call(&"get_enemy_laner") as Node3D
	assert_not_null(laner, "deny tem o laner inimigo")
	if laner != null:
		assert_eq(int(num(laner, "cs")), 0)
		var s: Dictionary = d.call(&"snapshot") as Dictionary
		assert_true(s.get("laner") is Vector3, "snapshot.laner = posicao do laner")


# --- torres (D-048) -----------------------------------------------------------

func _shot_wait(m: Node) -> float:
	return num(_params(m), "tower_attack_interval") * 2.0 + 1.5


func _shots(team: String, target: String) -> int:
	var n: int = 0
	for e: Dictionary in Log.find("tower", "shot"):
		var data: Dictionary = e.get("data", e) as Dictionary
		if str(data.get("team", "")) == team and str(data.get("target", "")) == target:
			n += 1
	return n


func test_torre_aliada_atira_em_minion_inimigo_no_alcance() -> void:
	var m: Node = await _mode({"towers_active": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var a: Vector3 = g.A
	var dir: Vector3 = g.dir
	var inside: Node3D = _spawn(m, "enemy", a + dir * (float(g.Ra) * 0.5))
	var outside: Node3D = _spawn(m, "enemy", a + dir * (float(g.Ra) + 2.0))
	var own: Node3D = _spawn(m, "ally", a + dir * (float(g.Ra) * 0.3) + (g.side as Vector3) * 0.5)
	if inside == null or outside == null or own == null:
		return
	inside.set("hp", 1.0)
	Log.clear_buffer()
	await wait_until(func() -> bool: return bool(inside.call(&"is_dead")), _shot_wait(m))
	assert_true(bool(inside.call(&"is_dead")), "a torre aliada deveria matar o minion inimigo no alcance")
	assert_gte(_shots("ally", "minion"), 1, "falta log tower/shot {team: ally, target: minion}")
	assert_eq(int(m.call(&"get_cs")), 0, "kill da torre nao da CS")
	await wait_seconds(num(_params(m), "tower_attack_interval") + 0.3)
	assert_almost_eq(num(outside, "hp"), num(outside, "max_hp"), 0.001, "fora do alcance nao toma tiro")
	assert_almost_eq(num(own, "hp"), num(own, "max_hp"), 0.001, "torre nao atira no proprio time")


func test_torre_inimiga_atira_no_jogador_no_alcance() -> void:
	var m: Node = await _mode({"towers_active": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var p: Node3D = _put_player(m, (g.E as Vector3) - (g.dir as Vector3) * (float(g.Re) * 0.5))
	var max_hp: float = num(p, "max_hp")
	Log.clear_buffer()
	await wait_until(func() -> bool: return float(p.get("hp")) < max_hp, _shot_wait(m))
	assert_lt(num(p, "hp"), max_hp, "a torre inimiga deveria atirar no jogador no alcance")
	assert_gte(_shots("enemy", "player"), 1, "falta log tower/shot {team: enemy, target: player}")
	if p.has_method(&"get_hits_taken"):
		assert_gte(int(p.call(&"get_hits_taken")), 1, "tiro da torre chega por Player.take_hit")


func test_torres_nao_atiram_fora_do_alcance_nem_no_jogador_aliado() -> void:
	var m: Node = await _mode({"towers_active": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var e: Vector3 = g.E
	var dir: Vector3 = g.dir
	# Jogador dentro do alcance da torre ALIADA: ela nao atira nele.
	var p: Node3D = _put_player(m, (g.A as Vector3) + dir * 0.8)
	# Aliado logo fora do alcance da torre inimiga.
	var ally: Node3D = _spawn(m, "ally", e - dir * (float(g.Re) + 1.0))
	if ally == null:
		return
	Log.clear_buffer()
	await wait_seconds(_shot_wait(m))
	assert_almost_eq(num(p, "hp"), num(p, "max_hp"), 0.001, "torre aliada nao atira no jogador")
	assert_almost_eq(num(ally, "hp"), num(ally, "max_hp"), 0.001, "fora do alcance da torre inimiga")
	assert_eq(Log.find("tower", "shot").size(), 0, "nenhum tiro sem alvo valido no alcance")


func test_torres_desligadas_pelo_knob() -> void:
	var m: Node = await _mode({"towers_active": false})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var inside: Node3D = _spawn(m, "enemy", (g.A as Vector3) + (g.dir as Vector3) * (float(g.Ra) * 0.5))
	if inside == null:
		return
	await wait_seconds(_shot_wait(m))
	assert_almost_eq(num(inside, "hp"), num(inside, "max_hp"), 0.001, "towers_active=false: torre nao atira")


# --- waves (D-027) e last hit --------------------------------------------------

func _mean_advance(nodes: Array, g: Dictionary) -> float:
	var s: float = 0.0
	for n: Variant in nodes:
		s += (_flat((n as Node3D).global_position) - (g.A as Vector3)).dot(g.dir as Vector3)
	return s / maxf(1.0, float(nodes.size()))


func test_waves_dos_dois_times_andam_um_contra_o_outro() -> void:
	Log.clear_buffer()
	var m: Node = await _mode({"waves_enabled": true, "minions_ai": true, "first_wave_delay": 0.1})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var size: int = int(num(_params(m), "wave_size"))
	await wait_until(func() -> bool:
		return (m.call(&"get_minions", "ally") as Array).size() >= size \
			and (m.call(&"get_minions", "enemy") as Array).size() >= size, 3.0)
	var allies: Array = (m.call(&"get_minions", "ally") as Array).duplicate()
	var enemies: Array = (m.call(&"get_minions", "enemy") as Array).duplicate()
	assert_eq(allies.size(), 6, "D-027: wave aliada de 6")
	assert_eq(enemies.size(), 6, "D-027: wave inimiga de 6")
	var teams: Dictionary = {}
	for e: Dictionary in Log.find("wave", "spawned"):
		teams[str((e.get("data", e) as Dictionary).get("team", ""))] = true
	assert_true(teams.has("ally") and teams.has("enemy"), "log wave/spawned dos dois times: %s" % [teams.keys()])
	if allies.is_empty() or enemies.is_empty():
		return
	for n: Variant in allies:
		assert_eq(str((n as Node).get("team")), "ally")
	var a0: float = _mean_advance(allies, g)
	var e0: float = _mean_advance(enemies, g)
	await wait_seconds(1.0)
	assert_gt(_mean_advance(allies, g), a0 + 0.3, "aliados andam de A para E")
	assert_lt(_mean_advance(enemies, g), e0 - 0.3, "inimigos andam de E para A")


func test_sem_waves_quando_desligadas() -> void:
	var m: Node = await _mode({"waves_enabled": false, "first_wave_delay": 0.1})
	if m == null:
		return
	await wait_seconds(1.0)
	assert_eq((m.call(&"get_minions", "ally") as Array).size(), 0)
	assert_eq((m.call(&"get_minions", "enemy") as Array).size(), 0)


func test_last_hit_do_jogador_da_cs() -> void:
	var m: Node = await _mode({})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var pos: Vector3 = g.M
	var target: Node3D = _spawn(m, "enemy", pos)
	var other: Node3D = _spawn(m, "enemy", pos + (g.dir as Vector3) * 2.0)
	if target == null or other == null:
		return
	var p: Node3D = _put_player(m, pos - (g.dir as Vector3) * 2.0)
	if not need_method(p, "command_attack"):
		return
	target.set("hp", 1.0)
	p.call(&"command_attack", target)
	await wait_until(func() -> bool: return int(m.call(&"get_cs")) == 1, 6.0)
	assert_eq(int(m.call(&"get_cs")), 1, "last hit do jogador conta CS")
	_kill(other)
	await wait_physics_frames(2)
	assert_eq(int(m.call(&"get_cs")), 1, "kill que nao e do jogador nao conta")


func test_laner_inimigo_farma_minion_aliado() -> void:
	var m: Node = await _mode({"objective": "deny", "minions_ai": true})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	var laner: Node3D = m.call(&"get_enemy_laner") as Node3D
	if laner == null:
		fail_test("contrato: get_enemy_laner() nulo no deny")
		return
	var ally: Node3D = _spawn(m, "ally", g.M)
	if ally == null:
		return
	ally.set("hp", 1.0)
	laner.global_position = (g.M as Vector3) + (g.dir as Vector3) * 3.0
	await wait_until(func() -> bool: return int(laner.get("cs")) >= 1, 6.0)
	assert_eq(int(num(laner, "cs")), 1, "o laner inimigo da o ultimo golpe nos nossos minions")
	assert_eq(int(m.call(&"get_cs")), 0, "farm do laner nao e CS do jogador")


# --- objetivos: cumpre / nao cumpre / quebra e zera (D-050) --------------------

func test_freeze_cumpre() -> void:
	await _case_ok("freeze")


func test_freeze_nao_cumpre_com_wave_na_torre() -> void:
	await _case_fail("freeze")


func test_freeze_quebrado_zera() -> void:
	await _case_break("freeze")


func test_fight_cumpre() -> void:
	await _case_ok("fight")


func test_fight_nao_cumpre_sem_vantagem() -> void:
	await _case_fail("fight")


func test_fight_quebrado_zera() -> void:
	await _case_break("fight")


func test_protect_cumpre() -> void:
	await _case_ok("protect")


func test_protect_nao_cumpre_na_frente_da_wave() -> void:
	await _case_fail("protect")


func test_protect_quebrado_zera() -> void:
	await _case_break("protect")


func test_deny_cumpre() -> void:
	await _case_ok("deny")


func test_deny_nao_cumpre_com_laner_no_minion() -> void:
	await _case_fail("deny")


func test_deny_quebrado_zera() -> void:
	await _case_break("deny")


func test_recall_cumpre() -> void:
	await _case_ok("recall")


func test_recall_nao_cumpre_com_wave_pequena() -> void:
	await _case_fail("recall")


func test_recall_quebrado_zera() -> void:
	await _case_break("recall")


func test_progresso_cresce_aos_poucos() -> void:
	var m: Node = await _mode({"objective": "freeze", "hold_seconds": 2.0})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty() or not await _setup(m, g, "freeze", true):
		return
	await wait_seconds(0.5)
	var p1: float = _progress(m)
	assert_between(p1, 0.05, 0.6, "0,5 s de 2 s ~ 25%% (veio %s)" % p1)
	await wait_seconds(0.5)
	var p2: float = _progress(m)
	assert_gt(p2, p1, "progresso sobe enquanto a condicao vale")
	assert_false(_met(m))


# --- fim da partida e resultado -----------------------------------------------

func _rate_wave(met: int, seconds: float) -> String:
	var s: GDScript = need_script(ELO_SCORE_PATH)
	if s == null:
		return "?"
	return str(s.call(&"rate_wave", met, 1, seconds))


func _screen_ok(m: Node, r: Dictionary) -> void:
	var s: Node = m.call(&"get_result_screen") as Node
	assert_not_null(s, "ao fim da partida a tela de resultado aparece")
	if s == null:
		return
	assert_eq(s.scene_file_path, RESULT)
	assert_true(s.is_inside_tree() and m.is_ancestor_of(s), "a tela fica dentro do modo, na arvore")
	if s is CanvasItem:
		assert_true((s as CanvasItem).is_visible_in_tree(), "a tela esta visivel")
	if need_method(s, "get_rating"):
		assert_eq(str(s.call(&"get_rating")), str(r.get("rating")))
	if need_prop(s, "auto_navigate"):
		assert_false(bool(s.get("auto_navigate")), "a tela herda auto_navigate do modo")


func test_cumprir_o_objetivo_encerra_e_abre_resultado() -> void:
	var m: Node = await _mode({"elo": "ouro", "objective": "freeze", "hold_seconds": 0.5})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty():
		return
	Log.clear_buffer()
	if not await _setup(m, g, "freeze", true):
		return
	assert_true((m.call(&"get_result") as Dictionary).is_empty(), "sem resultado enquanto roda")
	assert_null(m.call(&"get_result_screen"), "sem tela enquanto roda")
	await wait_until(func() -> bool: return bool(m.call(&"is_match_over")), 3.0)
	await wait_physics_frames(3)
	assert_true(bool(m.call(&"is_match_over")), "cumprir o objetivo encerra a partida")
	assert_true(_met(m))
	assert_eq(Log.find("wave", "objective_met").size(), 1, "log wave/objective_met uma vez")
	assert_eq(Log.find("match", "ended").size(), 1, "log match/ended uma vez")
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("mode")), "wave")
	assert_eq(str(r.get("elo_played")), "ouro")
	assert_eq(str(r.get("objective")), "freeze")
	assert_eq(bool(r.get("met", false)), true)
	var secs: float = float(r.get("seconds", -1.0))
	assert_between(secs, 0.4, 5.0, "tempo da partida ate cumprir")
	assert_eq(str(r.get("rating")), _rate_wave(1, secs), "rating = EloScore.rate_wave(1, 1, segundos)")
	_screen_ok(m, r)
	# Depois de cumprido nada volta atras.
	(_placed["front"] as Node3D).global_position = (g.A as Vector3) + (g.dir as Vector3) * (float(g.Ra) * 0.5)
	await wait_physics_frames(3)
	assert_true(_met(m))
	assert_eq(Log.find("match", "ended").size(), 1)


func test_5_minutos_sem_cumprir_encerra_com_ferro() -> void:
	var m: Node = await _mode({"elo": "prata", "objective": "recall"})
	if m == null:
		return
	var g: Dictionary = _geo(m)
	if g.is_empty() or not await _setup(m, g, "recall", false):
		return
	Log.clear_buffer()
	var clock: Object = m.call(&"get_clock") as Object
	if not need_method(clock, "tick"):
		return
	clock.call(&"tick", Rules.MAX_MATCH_SECONDS - 0.5)
	await wait_physics_frames(2)
	assert_false(bool(m.call(&"is_match_over")))
	clock.call(&"tick", 1.0)
	await wait_physics_frames(3)
	assert_true(bool(m.call(&"is_match_over")), "D-008: acaba em 5 min")
	assert_false(_met(m))
	assert_eq(Log.find("match", "ended").size(), 1)
	assert_eq(Log.find("wave", "objective_met").size(), 0)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("objective")), "recall")
	assert_eq(bool(r.get("met", true)), false)
	assert_almost_eq(float(r.get("seconds", -1.0)), Rules.MAX_MATCH_SECONDS, 1.5)
	assert_eq(str(r.get("rating")), "ferro")
	_screen_ok(m, r)


# --- menu, Flow e tela de resultado (D-047) ------------------------------------

func _capture(n: Node) -> Array[Node]:
	var got: Array[Node] = []
	n.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	return got


func _adopt(nodes: Array[Node]) -> void:
	for n: Node in nodes:
		if n != null and is_instance_valid(n) and not n.is_inside_tree():
			autofree(n)


func _spawn_nav(path: String, setup: Variant = null) -> Node:
	var packed: PackedScene = need_scene(path)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not root.has_signal(&"scene_requested") or not need_prop(root, "auto_navigate"):
		fail_test("contrato: %s precisa de scene_requested e auto_navigate" % path)
		root.free()
		return null
	root.set("auto_navigate", false)
	if setup is Dictionary:
		if not need_method(root, "setup"):
			root.free()
			return null
		root.call(&"setup", setup)
	add_child_autofree(root)
	return root


func _collect(n: Node, buttons: Array[Button], texts: Array[String]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Button:
		buttons.append(n as Button)
		texts.append((n as Button).text)
	elif n is Label:
		texts.append((n as Label).text)
	elif n is RichTextLabel:
		texts.append((n as RichTextLabel).get_parsed_text())
	for c: Node in n.get_children():
		_collect(c, buttons, texts)


func _press(root: Node, text: String) -> bool:
	var bs: Array[Button] = []
	var ts: Array[String] = []
	_collect(root, bs, ts)
	for b: Button in bs:
		if b.text.strip_edges().to_lower() == text.to_lower():
			b.pressed.emit()
			return true
	fail_test("contrato: falta o botao \"%s\" em %s" % [text, root])
	return false


func _text(root: Node) -> String:
	var bs: Array[Button] = []
	var ts: Array[String] = []
	_collect(root, bs, ts)
	return "\n".join(ts).to_lower()


func test_flow_monta_o_modo_wave_com_objetivo() -> void:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	var consts: Dictionary = flow.get_script_constant_map()
	var scenes: Dictionary = consts.get("MODE_SCENES", {}) as Dictionary
	assert_eq(str(scenes.get("wave", "")), SCENE, "Flow.MODE_SCENES[wave]")
	var w: Node = flow.call(&"build_mode", "wave", "ouro") as Node
	assert_not_null(w, "build_mode(wave) devolveu null")
	if w != null:
		autofree(w)
		assert_eq(w.scene_file_path, SCENE)
		if need_method(w, "get_elo"):
			assert_eq(str(w.call(&"get_elo")), "ouro")
	var r: Node = flow.call(&"build_mode", "wave", "mestre", {"objective": "recall"}) as Node
	assert_not_null(r, "build_mode(wave, elo, opts) devolveu null")
	if r != null:
		autofree(r)
		if need_method(r, "get_objective"):
			assert_eq(str(r.call(&"get_objective")), "recall", "opts.objective chega ao scenario_setup")


func test_menu_controle_de_wave_e_objetivos() -> void:
	var m: Node = _spawn_nav(MENU)
	if m == null:
		return
	for meth: String in ["select_mode", "get_mode", "select_objective", "get_objective", "start"]:
		if not need_method(m, meth):
			return
	assert_eq(str(m.call(&"get_objective")), "freeze", "objetivo padrao = freeze")
	if _press(m, "Controle de Wave"):
		assert_eq(str(m.call(&"get_mode")), "wave", "botao Controle de Wave")
	for obj: String in OBJECTIVES:
		if _press(m, str(DISPLAY[obj])):
			assert_eq(str(m.call(&"get_objective")), obj, "botao %s" % DISPLAY[obj])
	m.call(&"select_objective", "fight")
	m.call(&"select_objective", "combo")
	assert_eq(str(m.call(&"get_objective")), "fight", "objetivo desconhecido e ignorado")


func test_menu_jogar_wave_com_elo_e_objetivo() -> void:
	var m: Node = _spawn_nav(MENU)
	if m == null:
		return
	for meth: String in ["select_mode", "select_elo", "select_objective", "start"]:
		if not need_method(m, meth):
			return
	var got: Array[Node] = _capture(m)
	m.call(&"select_mode", "wave")
	m.call(&"select_elo", "diamante")
	m.call(&"select_objective", "deny")
	m.call(&"start")
	assert_eq(got.size(), 1, "start() emite scene_requested")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, SCENE)
		if need_method(got[0], "get_elo") and need_method(got[0], "get_objective"):
			assert_eq(str(got[0].call(&"get_elo")), "diamante")
			assert_eq(str(got[0].call(&"get_objective")), "deny")
	_adopt(got)


func _wave_result(elo: String, obj: String, met: bool, seconds: float) -> Dictionary:
	var s: GDScript = need_script(MATCH_RESULT_PATH)
	if s == null:
		return {}
	var has: bool = false
	for md: Dictionary in s.get_script_method_list():
		has = has or str(md.get("name")) == "wave"
	if not has:
		fail_test("contrato: MatchResult nao tem a funcao estatica wave()")
		return {}
	return s.call(&"wave", elo, obj, met, seconds) as Dictionary


func test_tela_de_resultado_wave() -> void:
	var r: Dictionary = _wave_result("prata", "recall", true, 95.0)
	if r.is_empty():
		return
	var s: Node = _spawn_nav(RESULT, r)
	if s == null:
		return
	await wait_physics_frames(2)
	var txt: String = _text(s)
	var rating_name: String = str(r.get("rating")).replace("grao_mestre", "grão-mestre")
	assert_true(txt.contains(rating_name), "mostra o elo obtido (%s). Texto: %s" % [rating_name, txt])
	assert_true(txt.contains("voltar à base"), "mostra o objetivo. Texto: %s" % txt)
	assert_true(txt.contains("cumprido") and not txt.contains("não cumprido") and not txt.contains("nao cumprido"),
		"mostra cumprido. Texto: %s" % txt)
	assert_true(txt.contains("1:35"), "mostra o tempo 1:35. Texto: %s" % txt)
	var f: Dictionary = _wave_result("prata", "fight", false, 300.0)
	var s2: Node = _spawn_nav(RESULT, f)
	if s2 == null:
		return
	await wait_physics_frames(2)
	var t2: String = _text(s2)
	assert_true(t2.contains("não cumprido") or t2.contains("nao cumprido"), "mostra nao cumprido. Texto: %s" % t2)
	assert_true(t2.contains("lutar"), "mostra o objetivo Lutar. Texto: %s" % t2)
	assert_true(t2.contains("ferro"), "nao cumprido = Ferro. Texto: %s" % t2)


func test_resultado_wave_jogar_de_novo_repete_objetivo() -> void:
	var r: Dictionary = _wave_result("esmeralda", "protect", true, 40.0)
	if r.is_empty():
		return
	var s: Node = _spawn_nav(RESULT, r)
	if s == null:
		return
	var got: Array[Node] = _capture(s)
	if not _press(s, "Jogar de novo"):
		return
	assert_eq(got.size(), 1)
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, SCENE, "mesmo modo")
		if need_method(got[0], "get_elo") and need_method(got[0], "get_objective"):
			assert_eq(str(got[0].call(&"get_elo")), "esmeralda", "mesmo elo")
			assert_eq(str(got[0].call(&"get_objective")), "protect", "mesmo objetivo")
	_adopt(got)


func test_esc_no_wave_volta_ao_menu() -> void:
	var m: Node = await _mode({"elo": "prata"})
	if m == null:
		return
	var got: Array[Node] = _capture(m)
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_ESCAPE
		ev.keycode = KEY_ESCAPE
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(2)
	assert_eq(got.size(), 1, "Esc no Controle de Wave pede o menu")
	if got.size() >= 1:
		assert_eq(got[0].scene_file_path, MENU)
	_adopt(got)
