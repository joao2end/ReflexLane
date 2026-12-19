class_name BalanceRunner
extends RefCounted
## D-029/D-055/D-077: plays the Kiting mode with a bot, synchronously and at the
## game's fixed physics step, to measure win rate per difficulty level (D-136)
## (tests/CONTRATO_balanceamento.md). Tool code: never runs in the normal game.
## The modes read their own numbers (scenario_setup "level"; a calibration row id goes as the
## legacy "elo" key); this runner never touches the data files.
## D-115: each match is played in the open world of map_seed = map_seeds[seed % size]: only 2
## fixed worlds (less noise; the match seed still drives the bot). A world is
## generated once and cached by the generator, so the suite keeps its time; the result carries
## "map_seed" and "kills" (the Survivor runs here too).

const KITING_SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
## The terrain library the Kiting mode builds its world with (kiting_mode.gd LIBRARY_PATH).
const KITING_LIBRARY_PATH: String = "res://data/terreno/modulos.tres"
const MS_PER_SECOND: float = 1000.0
## Typical reaction (ms) of a player of each calibration row (D-055, CONTRATO_balanceamento.md),
## written in seconds (arsenal/boss/monster tests still play the rows).
const TYPICAL_REACTION_MS: Dictionary = {
	"ferro": 0.45 * MS_PER_SECOND, "bronze": 0.40 * MS_PER_SECOND, "prata": 0.35 * MS_PER_SECOND,
	"ouro": 0.30 * MS_PER_SECOND, "platina": 0.26 * MS_PER_SECOND, "esmeralda": 0.23 * MS_PER_SECOND,
	"diamante": 0.20 * MS_PER_SECOND, "mestre": 0.18 * MS_PER_SECOND,
	"grao_mestre": 0.16 * MS_PER_SECOND, "desafiante": 0.14 * MS_PER_SECOND,
}
## D-136: typical reaction (ms) of a player of each difficulty level (= its calibration row).
const LEVEL_REACTION_MS: Dictionary = {
	"facil": 0.40 * MS_PER_SECOND, "medio": 0.30 * MS_PER_SECOND,
	"dificil": 0.20 * MS_PER_SECOND, "expert": 0.14 * MS_PER_SECOND,
}
const TYPICAL_ACCURACY: float = 0.9
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
## Level steps above the own level used by the "+1" column.
const HARDER_STEPS: int = 1
## Perfect bot seeds used by table_text at most (the balance test uses 2).
const TABLE_PERFECT_SEEDS: int = 2
## Simulated matches save here, never over the player's real save (D-054).
const SIM_SAVE_PATH: String = "user://sim_balance_progresso.json"
## Extra steps allowed past the 5 minutes before the runner gives up (safety).
const EXTRA_STEPS: int = 120
## D-157: the upgrades counted in the result ("upgrades").
const UPGRADE_IDS: PackedStringArray = ["velocidade", "ataque", "recarga"]
## D-158: the bot's card order (highest first; "*" = any weapon / any id of that kind).
const PICK_ORDER: PackedStringArray = ["tomo:ataque", "melhoria_arma:*:dano", "tomo:dano",
	"melhoria_arma:*:cadencia", "tomo:velocidade", "tomo:recarga", "melhoria_arma:*:alcance", "tomo:vida",
	"tomo:experiencia", "tomo:coleta", "arma:*", "cura"]

## D-115: the 2 fixed worlds of the balance (typical worlds, picked by sweeping seeds).
const MAP_SEED_A: int = 4
const MAP_SEED_B: int = 6

## D-115: map seeds the matches cycle through (match seed % size).
var map_seeds: PackedInt32Array = PackedInt32Array([MAP_SEED_A, MAP_SEED_B])
## D-115: the world rules and terrain library the mode loads, held for the whole run: the
## generator caches a world per rules instance and seed, and without a holder the resources
## are freed after each match (new instance, cache miss, ~1 s to build the world again).
static var _world_rules: Resource
static var _world_library: Resource
## Nodes whose _physics_process the runner calls each step (rebuilt when the tree changes).
var _phys_nodes: Array[Node] = []
var _dirty: bool = true
## Nodes taken out of the tree during the match: the ones the mode queued for
## deletion are freed when the match ends (no frame end runs while the runner steps).
var _removed: Array = []
## Save path in use before the match (restored after it).
var _saved_path: String = ""
## D-157: true plays with the drops on and auto collect (upgrades apply the moment they drop);
## false (default) is the validated table without items.
var drops: bool = false
## D-158 phase 2: true plays with everything of `drops` plus experience and level (xp_auto_collect:
## no orb is left behind, worst case); the bot takes each card by the fixed rule pick_card.
var leveling: bool = false
## D-158 phase 3: true plays with everything of `leveling` plus the gold, the passive items and the
## chests, worst case: every item unlocked, coins and floor items collected at once, free chests
## opened as they appear and paid ones whenever the gold pays (loot_auto_open; the bot never walks
## to them).
var loot: bool = false
## D-161: true plays with everything of `loot` plus the map events by the mode's fixed rule
## (events_auto: event i of the draw starts by itself at auto_first_s + i x auto_gap_s, without
## walking; the merchant waits for the night) and the full moon of the seed.
var events: bool = false
## D-157: match clock (s) at each upgrade stack of the current match.
var _upgrade_times: Array[float] = []
var _run_clock: KitingRun = null


## D-096: `submode` goes to the mode's scenario_setup ("misto" = today's Kiting); the bot
## never knows the level nor the submode. `level` is a difficulty level or, for the arsenal/boss
## tests, a calibration row id.
func run_kiting(parent: Node, level: String, reaction_ms: float, accuracy: float, seed: int,
		submode: String = "misto") -> Dictionary:
	return _run_kiting(parent, level, reaction_ms, accuracy, seed, submode, {})


## D-116: like run_kiting, wearing `armor` with `weapon` in her hand (the bot does not know the
## loadout); the result also carries "armor" and "weapon".
func run_kiting_loadout(parent: Node, level: String, reaction_ms: float, accuracy: float, seed: int,
		submode: String, armor: String, weapon: String) -> Dictionary:
	var out: Dictionary = _run_kiting(parent, level, reaction_ms, accuracy, seed, submode,
		{"armor": armor, "weapons": [weapon]})
	out["armor"] = armor
	out["weapon"] = weapon
	return out


func _run_kiting(parent: Node, level: String, reaction_ms: float, accuracy: float, seed: int,
		submode: String, extra: Dictionary) -> Dictionary:
	var mode: Node = _start(KITING_SCENE, parent, level, submode, map_seed_for(seed), extra)
	var bot: KitingBot = KitingBot.new(reaction_ms, accuracy, seed)
	bot.attach(mode)
	var run: KitingRun = mode.call(&"get_run") as KitingRun
	var player: Player = mode.call(&"get_player") as Player
	_upgrade_times.clear()
	_run_clock = run
	player.upgrade_added.connect(_on_upgrade_added)
	var delta: float = _delta()
	var max_steps: int = _max_steps()
	var steps: int = 0
	var lv: KitingLeveling = mode.call(&"get_leveling") as KitingLeveling
	while run.is_running() and steps < max_steps:
		bot.step(delta)
		_physics_step(mode, delta)
		steps += 1
		if lv != null:
			_take_cards(lv)
	if lv != null:
		_take_cards(lv)
	var out: Dictionary = {
		"won": run.state == KitingRun.STATE_WON,
		"phase": run.phase,
		"restarts": run.phase_restarts,
		"hits": run.hits_taken,
		"seconds": run.clock.elapsed,
		"steps": steps,
		"submode": str(mode.call(&"get_submode")),
		"map_seed": int(mode.call(&"get_map_seed")),
		"kills": int(mode.call(&"get_kills")),
		"upgrades": {},
		"upgrade_times": _upgrade_times.duplicate(),
		"level": lv.get_level() if lv != null else 1,
		"xp_total": lv.get_total_xp() if lv != null else 0.0,
		"level_times": lv.get_level_times() if lv != null else [],
		"picks": lv.get_picks() if lv != null else [],
		"gold_total": 0.0,
		"items": [],
		"item_times": [],
		"chests_opened": 0,
		"item_bonus": {},
		"events_drawn": [],
		"events": [],
		"event_times": [],
	}
	var ev: KitingEvents = mode.call(&"get_map_events") as KitingEvents
	if ev != null:
		out["events_drawn"] = ev.get_drawn()
		out["events"] = ev.get_used()
		out["event_times"] = ev.get_used_times()
	var lt: KitingLoot = mode.call(&"get_loot") as KitingLoot
	if lt != null:
		out["gold_total"] = lt.get_gold_total()
		out["items"] = lt.get_item_history()
		out["item_times"] = lt.get_item_times()
		out["chests_opened"] = lt.get_chests_opened()
		out["item_bonus"] = lt.get_bonuses()
	for id: String in UPGRADE_IDS:
		(out["upgrades"] as Dictionary)[id] = player.get_upgrade_stacks(id)
	_run_clock = null
	_finish(mode, parent)
	return out


## D-158: while the panel is open the bot takes the card of the fixed rule (no match time spent).
static func _take_cards(lv: KitingLeveling) -> void:
	var guard: int = 0
	while lv.is_choosing() and guard < 100:
		lv.choose_card(pick_card(lv.get_cards()))
		guard += 1


## D-158: the bot's fixed choice: the card highest in PICK_ORDER, ties to the lowest index.
static func pick_card(cards: Array) -> int:
	var best: int = 0
	var best_rank: int = PICK_ORDER.size()
	for i: int in cards.size():
		var r: int = _pick_rank(cards[i] as Dictionary)
		if r < best_rank:
			best_rank = r
			best = i
	return best


static func _pick_rank(card: Dictionary) -> int:
	if card == null:
		return PICK_ORDER.size()
	var kind: String = str(card.get("kind", ""))
	var id: String = str(card.get("id", ""))
	var stat: String = str(card.get("stat", ""))
	for k: int in PICK_ORDER.size():
		var parts: PackedStringArray = PICK_ORDER[k].split(":")
		if parts[0] != kind:
			continue
		if parts.size() == 1:
			return k
		if parts.size() == 2 and (parts[1] == "*" or parts[1] == id):
			return k
		if parts.size() == 3 and (parts[1] == "*" or parts[1] == id) and parts[2] == stat:
			return k
	return PICK_ORDER.size()


func _on_upgrade_added(_id: String, _stacks: int) -> void:
	_upgrade_times.append(_run_clock.clock.elapsed if _run_clock != null else 0.0)


## D-115: world of the match `seed` (one of map_seeds).
func map_seed_for(seed: int) -> int:
	if map_seeds.is_empty():
		return seed
	return map_seeds[posmod(seed, map_seeds.size())]


## Win rate of the typical bot in its own level and one above and of the perfect bot,
## one line per requested level (empty = all of Difficulty.levels()).
func table_text(parent: Node, seeds: int, levels: PackedStringArray = PackedStringArray()) -> String:
	var n: int = maxi(seeds, 1)
	var all: PackedStringArray = Difficulty.levels()
	if levels.is_empty():
		levels = all
	var lines: PackedStringArray = []
	lines.append("nivel | reacao_ms | vitoria_propria | vitoria_+1 | vitoria_perfeito")
	for level: String in levels:
		var i: int = all.find(level)
		if i < 0:
			continue
		var ms: float = roundf(float(LEVEL_REACTION_MS[level]))
		var own: float = _rate(parent, level, ms, TYPICAL_ACCURACY, n)
		var up_txt: String = "-"
		if i + HARDER_STEPS < all.size():
			up_txt = "%d%%" % roundi(_rate(parent, all[i + HARDER_STEPS], ms, TYPICAL_ACCURACY, n) * 100.0)
		var perfect: float = _rate(parent, level, PERFECT_REACTION_MS, PERFECT_ACCURACY, mini(n, TABLE_PERFECT_SEEDS))
		lines.append("%s | %d | %d%% | %s | %d%%" % [
			level, int(ms), roundi(own * 100.0), up_txt, roundi(perfect * 100.0)])
	return "\n".join(lines)


func _rate(parent: Node, level: String, reaction_ms: float, accuracy: float, seeds: int) -> float:
	var won: int = 0
	for s: int in seeds:
		if bool(run_kiting(parent, level, reaction_ms, accuracy, 1 + s)["won"]):
			won += 1
	return float(won) / float(seeds)


# --- stepping ------------------------------------------------------------------

func _start(scene_path: String, parent: Node, level: String, submode: String = "misto", map_seed: int = 0,
		extra: Dictionary = {}) -> Node:
	_hold_world_resources()
	_saved_path = ProgressStore.get_default_path()
	ProgressStore.set_default_path(SIM_SAVE_PATH)
	var packed: PackedScene = load(scene_path) as PackedScene
	var mode: Node = packed.instantiate()
	# D-093: the validated balance table is played without the map collectibles.
	var cfg: Dictionary = {"submode": submode, "pickups": false, "map_seed": map_seed}
	var with_loot: bool = loot or events
	if drops or leveling or with_loot:
		# D-157: drops on, every upgrade picked the moment it drops (the bot never knows items);
		# only the default weapon is unlocked in the simulation, so only upgrades drop.
		cfg["pickups"] = true
		cfg["pickup_auto_collect"] = true
		cfg["unlocked_weapons"] = [PickupSet.DEFAULT_WEAPON_ID]
	if leveling or with_loot:
		cfg["leveling"] = true
		cfg["xp_auto_collect"] = true
		cfg["selector_off"] = []  # D-158 phase 4: the bots never use the Seletor
	if events:
		cfg["events"] = true
		cfg["events_auto"] = true
	if with_loot:
		cfg["loot"] = true
		cfg["loot_auto_collect"] = true
		cfg["loot_auto_open"] = true
		cfg["unlocked_items"] = Array(LootParams.get_default().item_ids())
	cfg["level" if Difficulty.has_level(level) else "elo"] = level
	cfg.merge(extra, true)
	mode.call(&"scenario_setup", cfg)
	mode.set(&"auto_navigate", false)
	# The runner drives the physics step; the engine must not run it again.
	mode.process_mode = Node.PROCESS_MODE_DISABLED
	parent.add_child(mode)
	# D-124: the mode starts the playlist, a random track whose clock is the audio driver's
	# (wall time): a hand-stepped match would get an attack grid that depends on the machine's
	# speed and on the track drawn. The simulation plays on the synthesizer grid (musica.tres)
	# carried by the match clock: deterministic, as the validated balance.
	MusicDirector.stop_playlist()
	var tree: SceneTree = parent.get_tree()
	tree.node_added.connect(_on_tree_changed)
	tree.node_removed.connect(_on_node_removed)
	_dirty = true
	return mode


static func _hold_world_resources() -> void:
	if _world_rules == null:
		_world_rules = load(SemanticMapRules.KITING_PATH)
	if _world_library == null:
		_world_library = load(KITING_LIBRARY_PATH)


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
	# a node taken out of the tree mid step is only skipped. Like the engine, a node that
	# turned its own physics step off (idle effect pools) is not stepped.
	for n: Node in _phys_nodes:
		if n.is_inside_tree() and n.is_physics_processing():
			n.call(&"_physics_process", delta)
	# Frame end: what the engine would delete now (e.g. a corpse whose death animation
	# ended, D-072) leaves the tree, so it is not stepped again; freed in _finish.
	for n: Node in _phys_nodes:
		if n.is_queued_for_deletion() and n.is_inside_tree():
			n.get_parent().remove_child(n)


func _collect(n: Node) -> void:
	if n.get_script() != null and n.has_method(&"_physics_process"):
		_phys_nodes.append(n)
	for c: Node in n.get_children():
		_collect(c)


static func _delta() -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)


static func _max_steps() -> int:
	return int(ceil(Rules.MAX_MATCH_SECONDS * float(Engine.physics_ticks_per_second))) + EXTRA_STEPS
