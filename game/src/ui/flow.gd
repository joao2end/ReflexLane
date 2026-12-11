class_name Flow
extends RefCounted
## D-047: navigation between menu, modes and result screen. Stateless.
## Every navigable screen emits `scene_requested(next)` with the next screen
## already built; when its `auto_navigate` is true it then calls go_to(self, next).

const MENU_SCENE: String = "res://src/ui/menu.tscn"
const RESULT_SCENE: String = "res://src/ui/resultado.tscn"
const HISTORY_SCENE: String = "res://src/ui/historico.tscn"
## Canvas layer of the result overlay (above the HUD).
const RESULT_LAYER: int = 10
const MODE_SCENES: Dictionary = {
	"kiting": "res://src/modes/kiting/kiting_mode.tscn",
	"reflexo": "res://src/modes/reflexo/reflexo_mode.tscn",
}
## Button / title text for each mode (menu order). D-077: only Kiting and Reflexo.
const MODE_NAMES: Dictionary = {
	"kiting": "Kiting",
	"reflexo": "Reflexo",
}
## D-009: display names for Rules.ELOS.
const ELO_NAMES: Dictionary = {
	"ferro": "Ferro", "bronze": "Bronze", "prata": "Prata", "ouro": "Ouro",
	"platina": "Platina", "esmeralda": "Esmeralda", "diamante": "Diamante",
	"mestre": "Mestre", "grao_mestre": "Grão-Mestre", "desafiante": "Desafiante",
}


## Result screen, loaded once and kept (modes list it in get_prewarm_list(), so the
## end of the match never loads a resource mid-play: tests/CONTRATO_preaquecimento.md).
static var _result_packed: PackedScene


## The resultado.tscn PackedScene (loaded on the first call, then cached).
static func result_scene() -> PackedScene:
	if _result_packed == null:
		_result_packed = load(RESULT_SCENE) as PackedScene
	return _result_packed


## Builds the mode scene and configures it (outside the tree). `extra` is merged
## into the scenario_setup config ({"elo": elo} wins). Unknown mode = null.
static func build_mode(mode: String, elo: String, extra: Dictionary = {}) -> Node:
	if not MODE_SCENES.has(mode):
		return null
	var packed: PackedScene = load(str(MODE_SCENES[mode])) as PackedScene
	if packed == null:
		return null
	var node: Node = packed.instantiate()
	var cfg: Dictionary = {"elo": elo}
	cfg.merge(extra, false)
	if node.has_method(&"scenario_setup"):
		node.call(&"scenario_setup", cfg)
	return node


## D-079: setup keys of a real match of `mode` (menu and "Jogar de novo"): the Reflexo
## has the dynamic terrain on. Flow.build_mode without extra keeps it off (tests, perf).
## D-094: Kiting also gets the training length (`duration_s`, default 300 s).
## D-096: and the submode (`submode`, when given); the Survivor has no duration.
static func play_extra(mode: String, duration_s: float = 0.0, submode: String = "") -> Dictionary:
	if mode == "reflexo":
		return {"terrain": "auto"}
	var out: Dictionary = {}
	if mode != "kiting":
		return out
	if submode != "":
		out["submode"] = submode
	if duration_s > 0.0 and submode != KitingRun.SUBMODE_SURVIVOR:
		out["duration_s"] = duration_s
	return out


static func build_menu() -> Node:
	var packed: PackedScene = load(MENU_SCENE) as PackedScene
	return packed.instantiate() if packed != null else null


## D-096: display names of the Kiting submodes (menu order).
const SUBMODE_NAMES: Dictionary = {
	"misto": "Misto", "range": "Range", "melee": "Melee", "survivor": "Survivor",
}


static func submode_name(submode: String) -> String:
	return str(SUBMODE_NAMES.get(submode, SUBMODE_NAMES["misto"]))


static func elo_name(elo: String) -> String:
	return str(ELO_NAMES.get(elo, elo.capitalize()))


static func mode_name(mode: String) -> String:
	return str(MODE_NAMES.get(mode, mode.capitalize()))


## Replaces the current scene with `next` (used when auto_navigate is true).
## Deferred, so it is safe from inside input, physics and signal callbacks.
static func go_to(from: Node, next: Node) -> void:
	if next == null or from == null or not from.is_inside_tree():
		return
	var tree: SceneTree = from.get_tree()
	var old: Node = tree.current_scene
	if old == null:
		old = from
	_swap.call_deferred(tree, old, next)


static func _swap(tree: SceneTree, old: Node, next: Node) -> void:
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
