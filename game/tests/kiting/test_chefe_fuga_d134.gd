extends "res://tests/_support/contract_test.gd"
## D-134 + D-055: com o chefe em campo sempre ha rota de fuga.
##  Dados: o chefe corpo a corpo (Misto, Melee e Survivor) e mais lento que a heroina.
##  Robo: o KitingBot de sempre (tests/CONTRATO_balanceamento.md), com o tempo de reacao tipico de
##  cada elo, enfrenta sozinho o chefe de cada tipo de cada submodo e o derruba sem levar acerto em
##  pelo menos 1 de 3 sementes; o robo perfeito derruba todos sem acerto. Partida passo a passo,
##  sincrona, no passo fixo do jogo (como o BalanceRunner), no mundo fixo do balanceamento.
## Contrato: tests/CONTRATO_chefe_d134.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const SUBS: PackedStringArray = ["misto", "range", "melee"]
const SEEDS: int = 3
const MIN_CLEAN_WINS: int = 1
## Tempo maximo (s simulados) de uma luta contra o chefe.
const FIGHT_SECONDS: float = 90.0
const TYPICAL_ACCURACY: float = 0.9


func _reaction_ms(elo: String) -> float:
	return float(BalanceRunner.TYPICAL_REACTION_MS[elo])


## Primeira fase de cada tipo de chefe do submodo: {tipo: fase}.
func _boss_phases(sub: String) -> Dictionary:
	var out: Dictionary = {}
	var r: KitingRun = KitingRun.new("ouro", 1, 300.0, sub)
	if not need_method(r, "boss_type_for_phase"):
		return out
	for p: int in range(1, KitingRun.LAST_PHASE + 1):
		var t: String = str(r.call(&"boss_type_for_phase", p, sub))
		if not out.has(t):
			out[t] = p
	return out


# --- partida sincrona (mesmo passo do BalanceRunner) --------------------------------

var _nodes: Array[Node] = []
var _dirty: bool = true
var _removed: Array = []


func _on_added(_n: Node) -> void:
	_dirty = true


func _on_removed(n: Node) -> void:
	_dirty = true
	_removed.append(n)


func _collect(n: Node) -> void:
	if n.get_script() != null and n.has_method(&"_physics_process"):
		_nodes.append(n)
	for c: Node in n.get_children():
		_collect(c)


func _phys(mode: Node, delta: float) -> void:
	if _dirty:
		_dirty = false
		_nodes.clear()
		_collect(mode)
	for n: Node in _nodes:
		if n.is_inside_tree() and n.is_physics_processing():
			n.call(&"_physics_process", delta)
	for n: Node in _nodes:
		if n.is_queued_for_deletion() and n.is_inside_tree():
			n.get_parent().remove_child(n)


## Luta do robo contra o chefe da fase `phase` do submodo. Devolve {"defeated", "hits", "boss"}.
func _boss_fight(sub: String, elo: String, phase: int, reaction_ms: float, accuracy: float, seed: int) -> Dictionary:
	var out: Dictionary = {"defeated": false, "hits": 0, "boss": false}
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return out
	var runner: BalanceRunner = BalanceRunner.new()
	# Guarda as regras/biblioteca do mundo entre as lutas (o gerador reaproveita o mundo).
	BalanceRunner._hold_world_resources()
	var mode: Node = packed.instantiate()
	mode.call(&"scenario_setup", {"elo": elo, "submode": sub, "phase": phase, "pickups": false,
		"map_seed": runner.map_seed_for(seed)})
	mode.set(&"auto_navigate", false)
	mode.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(mode)
	MusicDirector.stop_playlist()
	var tree: SceneTree = get_tree()
	tree.node_added.connect(_on_added)
	tree.node_removed.connect(_on_removed)
	_dirty = true
	var run: KitingRun = mode.call(&"get_run") as KitingRun
	# Comuns mortos de saida: o robo enfrenta so o chefe.
	CHEFE.kill_living(mode)
	var boss: Array = CHEFE.bosses(mode.call(&"get_enemies") as Array)
	out["boss"] = not boss.is_empty()
	if not boss.is_empty():
		var bot: KitingBot = KitingBot.new(reaction_ms, accuracy, seed)
		bot.attach(mode)
		var delta: float = 1.0 / float(Engine.physics_ticks_per_second)
		var steps: int = int(FIGHT_SECONDS * float(Engine.physics_ticks_per_second))
		for i: int in steps:
			if run.phase != phase or not run.is_running() or run.hits_taken > 0:
				break
			bot.step(delta)
			_phys(mode, delta)
		out["defeated"] = run.phase != phase or run.state == KitingRun.STATE_WON
		out["hits"] = run.hits_taken
	tree.node_added.disconnect(_on_added)
	tree.node_removed.disconnect(_on_removed)
	_nodes.clear()
	remove_child(mode)
	mode.free()
	for n: Variant in _removed:
		if is_instance_valid(n):
			var node: Node = n as Node
			if node.is_queued_for_deletion() and node.get_parent() == null:
				node.free()
	_removed.clear()
	return out


# --- dados ----------------------------------------------------------------------------

func test_chefe_corpo_a_corpo_mais_lento_que_a_heroina() -> void:
	for sub: String in SUBS:
		var types: Dictionary = _boss_phases(sub)
		if not types.has("melee"):
			continue
		for elo: String in Rules.ELOS:
			var p: Object = KitingSubmodes.params(elo, sub)
			if p == null or not need_prop(p, "boss_speed_mult"):
				return
			var boss_speed: float = float(p.get("enemy_move_speed")) * float(p.get("boss_speed_mult"))
			assert_lt(boss_speed, float(p.get("player_move_speed")),
				"D-055 %s/%s: chefe corpo a corpo (%.2f m/s) mais lento que a heroina (%.2f m/s)" % [
				sub, elo, boss_speed, float(p.get("player_move_speed"))])


# --- robo -----------------------------------------------------------------------------

func test_robo_tipico_de_cada_elo_escapa_e_derruba_o_chefe() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for sub: String in SUBS:
		var types: Dictionary = _boss_phases(sub)
		if types.is_empty():
			fail_test("%s: sem tipos de chefe (KitingRun.boss_type_for_phase)" % sub)
			return
		for t: String in types:
			var phase: int = int(types[t])
			for elo: String in Rules.ELOS:
				var clean: int = 0
				var notes: PackedStringArray = PackedStringArray()
				for s: int in SEEDS:
					var r: Dictionary = _boss_fight(sub, elo, phase, _reaction_ms(elo), TYPICAL_ACCURACY, 1 + s)
					if not bool(r["boss"]):
						fail_test("D-134 %s fase %d: limpos os comuns, nenhum chefe surgiu" % [sub, phase])
						return
					if bool(r["defeated"]) and int(r["hits"]) == 0:
						clean += 1
						break
					notes.append("semente %d: derrubou=%s acertos=%d" % [1 + s, r["defeated"], r["hits"]])
				if clean < MIN_CLEAN_WINS:
					problems.append("%s chefe '%s' (fase %d) no %s (%d ms): %s" % [sub, t, phase, elo,
						int(_reaction_ms(elo)), ", ".join(notes)])
	assert_eq(problems.size(), 0,
		"D-055: com a reacao tipica do elo o robo derruba o chefe sem acerto em >= %d de %d sementes:\n  %s" % [
		MIN_CLEAN_WINS, SEEDS, "\n  ".join(problems)])


func test_robo_perfeito_derruba_todos_os_chefes_sem_acerto() -> void:
	for sub: String in SUBS:
		var types: Dictionary = _boss_phases(sub)
		for t: String in types:
			var phase: int = int(types[t])
			var r: Dictionary = _boss_fight(sub, "desafiante", phase, 0.0, 1.0, 1)
			assert_true(bool(r["boss"]), "%s fase %d: chefe surgiu" % [sub, phase])
			assert_true(bool(r["defeated"]) and int(r["hits"]) == 0,
				"robo perfeito derruba o chefe '%s' do %s (fase %d) no Desafiante sem acerto (derrubou=%s, acertos=%d)" % [
				t, sub, phase, r["defeated"], r["hits"]])
