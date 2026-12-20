class_name Flow
extends RefCounted
## D-047: navigation between menu, modes and result screen. Stateless.
## Every navigable screen emits `scene_requested(next)` with the next screen
## already built; when its `auto_navigate` is true it then calls go_to(self, next).

const MENU_SCENE: String = "res://src/ui/menu.tscn"
const RESULT_SCENE: String = "res://src/ui/resultado.tscn"
const HISTORY_SCENE: String = "res://src/ui/historico.tscn"
## D-122: loading screen shown before every match (menu, montagem, "Jogar de novo").
const LOADING_SCENE: String = "res://src/ui/carregamento.tscn"
## Canvas layer of the result overlay (above the HUD).
const RESULT_LAYER: int = 10
const MODE_SCENES: Dictionary = {
	"kiting": "res://src/modes/kiting/kiting_mode.tscn",
}
## Button / title text for each mode (menu order). D-114: only Kiting.
const MODE_NAMES: Dictionary = {
	"kiting": "Kiting",
}


## Result screen, loaded once and kept (modes list it in get_prewarm_list(), so the
## end of the match never loads a resource mid-play: tests/CONTRATO_preaquecimento.md).
static var _result_packed: PackedScene

## D-122: replaces get_tree().quit() in request_quit when valid (tests inject it).
static var quit_hook: Callable = Callable()


## D-122: closes the game (menu "Sair", pause "Sair do jogo"), or calls quit_hook instead.
static func request_quit(from: Node) -> void:
	if quit_hook.is_valid():
		quit_hook.call()
	elif from != null and from.is_inside_tree():
		from.get_tree().quit()


## D-122: a match mode not yet prepared (has prepare_step) goes through the loading screen.
static func needs_loading(next: Node) -> bool:
	if next == null or not next.has_method(&"prepare_step"):
		return false
	return not (next.has_method(&"is_prepared") and bool(next.call(&"is_prepared")))


## D-122: `next` wrapped by the loading screen when it needs one, else `next` itself.
static func wrap_for_loading(next: Node) -> Node:
	if not needs_loading(next):
		return next
	var packed: PackedScene = load(LOADING_SCENE) as PackedScene
	if packed == null:
		return next
	var screen: Node = packed.instantiate()
	screen.call(&"setup", next)
	return screen


## The resultado.tscn PackedScene (loaded on the first call, then cached).
static func result_scene() -> PackedScene:
	if _result_packed == null:
		_result_packed = load(RESULT_SCENE) as PackedScene
	return _result_packed


## Builds the mode scene and configures it (outside the tree). `extra` is merged
## into the scenario_setup config ({"level": level} wins, D-136). Unknown mode = null.
static func build_mode(mode: String, level: String, extra: Dictionary = {}) -> Node:
	if not MODE_SCENES.has(mode):
		return null
	var packed: PackedScene = load(str(MODE_SCENES[mode])) as PackedScene
	if packed == null:
		return null
	var node: Node = packed.instantiate()
	var cfg: Dictionary = {"level": level}
	cfg.merge(extra, false)
	if node.has_method(&"scenario_setup"):
		node.call(&"scenario_setup", cfg)
	return node


## Setup keys of a real match of `mode` (menu and "Jogar de novo").
## D-094: Kiting gets the training length (`duration_s`, default 300 s).
## D-096: and the submode (`submode`, when given); the Survivor has no duration.
static func play_extra(mode: String, duration_s: float = 0.0, submode: String = "") -> Dictionary:
	var out: Dictionary = {}
	if mode != "kiting":
		return out
	if submode != "":
		out["submode"] = submode
	out["leveling"] = true  # D-158 phase 2: experience, level and cards in every submode
	out["loot"] = true  # D-158 phase 3: gold, passive items and chests in every submode
	out["events"] = true  # D-161: map events and the full moon in every submode
	out["minimap"] = true  # D-166: the minimap in the top-right corner
	if duration_s > 0.0 and submode != KitingRun.SUBMODE_SURVIVOR:
		out["duration_s"] = duration_s
	return out


## D-116: setup keys of a loadout (armor, weapons and the saved upgrade levels).
static func loadout_extra(armor: String, weapons: Array) -> Dictionary:
	return {"armor": armor, "weapons": weapons.duplicate(), "weapon_levels": ProgressStore.new().weapon_levels()}


## D-116: the loadout screen (montagem) that comes before a Kiting match.
const LOADOUT_SCENE: String = "res://src/ui/montagem.tscn"


static func build_loadout(setup: Dictionary) -> Node:
	var packed: PackedScene = load(LOADOUT_SCENE) as PackedScene
	if packed == null:
		return null
	var node: Node = packed.instantiate()
	node.call(&"setup", setup)
	return node


static func build_menu() -> Node:
	var packed: PackedScene = load(MENU_SCENE) as PackedScene
	return packed.instantiate() if packed != null else null


## D-096: display names of the Kiting submodes (menu order).
const SUBMODE_NAMES: Dictionary = {
	"misto": "Misto", "range": "Range", "melee": "Melee", "survivor": "Survivor",
}


static func submode_name(submode: String) -> String:
	return str(SUBMODE_NAMES.get(submode, SUBMODE_NAMES["misto"]))


## D-136: name on screen of a difficulty level ("" if unknown).
static func level_name(level: String) -> String:
	return Difficulty.level_name(level)


static func mode_name(mode: String) -> String:
	return str(MODE_NAMES.get(mode, mode.capitalize()))


## Replaces the current scene with `next` (used when auto_navigate is true).
## Deferred, so it is safe from inside input, physics and signal callbacks.
## D-122: a match not yet prepared enters through the loading screen (wrap_for_loading).
static func go_to(from: Node, next: Node) -> void:
	if next == null or from == null or not from.is_inside_tree():
		return
	next = wrap_for_loading(next)
	var tree: SceneTree = from.get_tree()
	var old: Node = tree.current_scene
	if old == null:
		old = from
	_swap.call_deferred(tree, old, next)


static func _swap(tree: SceneTree, old: Node, next: Node) -> void:
	# D-160: a match warmed behind the loading screen is already under the root (kept there, no
	# re-entry); anywhere else it changes parent.
	var parent: Node = next.get_parent()
	if parent != tree.root:
		if parent != null:
			parent.remove_child(next)
		tree.root.add_child(next)
	tree.current_scene = next
	if is_instance_valid(old) and old != next:
		old.queue_free()


## Opens the result screen over a finished mode (D-047): a CanvasLayer child of
## `mode_root` holding resultado.tscn, which inherits the mode's auto_navigate.
static func show_result(mode_root: Node, result: Dictionary, auto_navigate: bool) -> Node:
	var packed: PackedScene = result_scene()
	if packed == null:
		return null
	var screen: Node = packed.instantiate()
	screen.set(&"auto_navigate", auto_navigate)
	screen.call(&"setup", result)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ResultLayer"
	layer.layer = RESULT_LAYER
	layer.add_child(screen)
	mode_root.add_child(layer)
	return screen
