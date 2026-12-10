class_name BalanceRunner
extends RefCounted
## D-029/D-055: plays the Kiting and Farm modes with a bot, synchronously and at the
## game's fixed physics step, to measure win rate / CS per minute per elo
## (tests/CONTRATO_balanceamento.md). Tool code: never runs in the normal game.
## The modes read their own numbers (Difficulty.params via scenario_setup "elo");
## this runner never touches game/data/elos.tres.

const KITING_SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const FARM_SCENE: String = "res://src/modes/farm/farm_mode.tscn"
const MS_PER_SECOND: float = 1000.0
## Typical reaction (ms) of a player of each elo (D-055, CONTRATO_balanceamento.md),
## written in seconds.
const TYPICAL_REACTION_MS: Dictionary = {
	"ferro": 0.45 * MS_PER_SECOND, "bronze": 0.40 * MS_PER_SECOND, "prata": 0.35 * MS_PER_SECOND,
	"ouro": 0.30 * MS_PER_SECOND, "platina": 0.26 * MS_PER_SECOND, "esmeralda": 0.23 * MS_PER_SECOND,
	"diamante": 0.20 * MS_PER_SECOND, "mestre": 0.18 * MS_PER_SECOND,
	"grao_mestre": 0.16 * MS_PER_SECOND, "desafiante": 0.14 * MS_PER_SECOND,
}
const TYPICAL_ACCURACY: float = 0.9
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
## Elo steps above the own elo used by the "+2" column.
const HARDER_STEPS: int = 2
## Farm seeds used by table_text at most (the balance test uses 3).
const TABLE_FARM_SEEDS: int = 3
## Perfect bot seeds used by table_text at most (the balance test uses 2).
const TABLE_PERFECT_SEEDS: int = 2
## D-027: 6 minions every 30 s = at most 12 CS/min.
const FARM_MAX_CS_PER_MIN: float = 12.0
## Simulated matches save here, never over the player's real save (D-054).
const SIM_SAVE_PATH: String = "user://sim_balance_progresso.json"
## Extra steps allowed past the 5 minutes before the runner gives up (safety).
const EXTRA_STEPS: int = 120

## Nodes whose _physics_process the runner calls each step (rebuilt when the tree changes).
var _phys_nodes: Array[Node] = []
var _dirty: bool = true
## Nodes taken out of the tree during the match: the ones the mode queued for
## deletion are freed when the match ends (no frame end runs while the runner steps).
var _removed: Array = []
## Save path in use before the match (restored after it).
var _saved_path: String = ""


func run_kiting(parent: Node, elo: String, reaction_ms: float, accuracy: float, seed: int) -> Dictionary:
	var mode: Node = _start(KITING_SCENE, parent, elo)
	var bot: KitingBot = KitingBot.new(reaction_ms, accuracy, seed)
	bot.attach(mode)
	var run: KitingRun = mode.call(&"get_run") as KitingRun
	var delta: float = _delta()
	var max_steps: int = _max_steps()
	var steps: int = 0
	while run.is_running() and steps < max_steps:
		bot.step(delta)
		_physics_step(mode, delta)
		steps += 1
	var out: Dictionary = {
		"won": run.state == KitingRun.STATE_WON,
		"phase": run.phase,
		"restarts": run.phase_restarts,
		"hits": run.hits_taken,
		"seconds": run.clock.elapsed,
		"steps": steps,
	}
	_finish(mode, parent)
	return out


func run_farm(parent: Node, elo: String, reaction_ms: float, accuracy: float, seed: int) -> Dictionary:
	var mode: Node = _start(FARM_SCENE, parent, elo)
	var bot: FarmBot = FarmBot.new(reaction_ms, accuracy, seed)
	bot.attach(mode)
	var clock: MatchClock = mode.call(&"get_clock") as MatchClock
	var delta: float = _delta()
	var max_steps: int = _max_steps()
	var steps: int = 0
	while not clock.is_over() and steps < max_steps:
		bot.step(delta)
		_physics_step(mode, delta)
		steps += 1
	var cs: int = int(mode.call(&"get_cs"))
	var seconds: float = clock.elapsed
	var out: Dictionary = {
		"cs": cs,
		"cs_per_min": float(cs) / (seconds / 60.0) if seconds > 0.0 else 0.0,
		"seconds": seconds,
		"steps": steps,
	}
	_finish(mode, parent)
	return out


## Win rate of the typical bot in its own elo and two above, the perfect bot, and
## the Farm CS/min, one line per requested elo.
func table_text(parent: Node, seeds: int, elos: PackedStringArray = Rules.ELOS) -> String:
	var n: int = maxi(seeds, 1)
	var lines: PackedStringArray = []
	lines.append("elo | reacao_ms | vitoria_propria | vitoria_+2 | vitoria_perfeito | cs_min | meta_cs_min")
	for elo: String in elos:
		var i: int = Rules.ELOS.find(elo)
		if i < 0:
			continue
		var ms: float = roundf(float(TYPICAL_REACTION_MS[elo]))
		var own: float = _rate(parent, elo, ms, TYPICAL_ACCURACY, n)
		var up_txt: String = "-"
		if i + HARDER_STEPS < Rules.ELOS.size():
			up_txt = "%d%%" % roundi(_rate(parent, Rules.ELOS[i + HARDER_STEPS], ms, TYPICAL_ACCURACY, n) * 100.0)
		var perfect: float = _rate(parent, elo, PERFECT_REACTION_MS, PERFECT_ACCURACY, mini(n, TABLE_PERFECT_SEEDS))
		var farm_n: int = mini(n, TABLE_FARM_SEEDS)
		var cpm: float = 0.0
		for s: int in farm_n:
			cpm += float(run_farm(parent, elo, ms, TYPICAL_ACCURACY, 1 + s)["cs_per_min"])
		cpm /= float(farm_n)
		var band: Vector2 = cs_band(i)
		lines.append("%s | %d | %d%% | %s | %d%% | %.2f | [%.1f, %.1f)" % [
			elo, int(ms), roundi(own * 100.0), up_txt, roundi(perfect * 100.0), cpm, band.x, band.y])
	return "\n".join(lines)


## [min, max) CS/min of the typical bot of the elo with index `i` (D-036).
static func cs_band(i: int) -> Vector2:
	var t: PackedFloat64Array = EloScore.CS_THRESHOLDS
	var lo: float = 0.0 if i == 0 else t[i - 1]
	var up: int = i + HARDER_STEPS - 1
	var hi: float = t[up] if up < t.size() else FARM_MAX_CS_PER_MIN
	return Vector2(lo, hi)


func _rate(parent: Node, elo: String, reaction_ms: float, accuracy: float, seeds: int) -> float:
	var won: int = 0
	for s: int in seeds:
		if bool(run_kiting(parent, elo, reaction_ms, accuracy, 1 + s)["won"]):
			won += 1
	return float(won) / float(seeds)


# --- stepping ------------------------------------------------------------------

func _start(scene_path: String, parent: Node, elo: String) -> Node:
	_saved_path = ProgressStore.get_default_path()
	ProgressStore.set_default_path(SIM_SAVE_PATH)
	var packed: PackedScene = load(scene_path) as PackedScene
	var mode: Node = packed.instantiate()
	mode.call(&"scenario_setup", {"elo": elo})
	mode.set(&"auto_navigate", false)
	# The runner drives the physics step; the engine must not run it again.
	mode.process_mode = Node.PROCESS_MODE_DISABLED
	parent.add_child(mode)
	var tree: SceneTree = parent.get_tree()
	tree.node_added.connect(_on_tree_changed)
	tree.node_removed.connect(_on_node_removed)
	_dirty = true
	return mode


func _finish(mode: Node, parent: Node) -> void:
	var tree: SceneTree = parent.get_tree()
	tree.node_added.disconnect(_on_tree_changed)
	tree.node_removed.disconnect(_on_node_removed)
	_phys_nodes.clear()
	parent.remove_child(mode)
	mode.free()
	for n: Variant in _removed:
		if is_instance_valid(n):
			var node: Node = n as Node
			if node.is_queued_for_deletion() and node.get_parent() == null:
				node.free()
	_removed.clear()
	ProgressStore.set_default_path(_saved_path)
	if FileAccess.file_exists(SIM_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SIM_SAVE_PATH))


func _on_tree_changed(_node: Node) -> void:
	_dirty = true


func _on_node_removed(node: Node) -> void:
	_dirty = true
	_removed.append(node)


## One physics step of the mode and every node under it, in tree order, over a copy
## of the node list (a hit can restart the phase and remove nodes mid step).
func _physics_step(mode: Node, delta: float) -> void:
	if _dirty:
		_dirty = false
		_phys_nodes.clear()
		_collect(mode)
	# Nothing is freed while the runner steps (queue_free waits for a frame end), so
	# a node taken out of the tree mid step is only skipped.
	for n: Node in _phys_nodes:
		if n.is_inside_tree():
			n.call(&"_physics_process", delta)


func _collect(n: Node) -> void:
	if n.get_script() != null and n.has_method(&"_physics_process"):
		_phys_nodes.append(n)
	for c: Node in n.get_children():
		_collect(c)


static func _delta() -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)


static func _max_steps() -> int:
	return int(ceil(Rules.MAX_MATCH_SECONDS * float(Engine.physics_ticks_per_second))) + EXTRA_STEPS
