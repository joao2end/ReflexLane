extends Node
## Screenshot helper (shot.ps1 -Scene res://harness/scenes/resultado_preview.tscn):
## a Kiting match on Ouro that clears phase 1, restarts twice and runs out of
## time, so the result overlay (D-047) shows over the arena.
## With `-- --augments` (D-066): a full Reflexo result with 10 chosen augments
## (the longest names, the worst case for the 1280x720 layout).


const PREVIEW_PATH: String = "user://preview_progresso.json"
const AUGMENTS_ARG: String = "--augments"
const AUGMENT_COUNT: int = 10
const RESULT_SCENE: String = "res://src/ui/resultado.tscn"


func _ready() -> void:
	ProgressStore.set_default_path(PREVIEW_PATH)  # never touch the real save
	if OS.get_cmdline_user_args().has(AUGMENTS_ARG):
		_reflexo_with_augments()
		return
	var mode: Node = Flow.build_mode("kiting", "ouro")
	mode.set(&"auto_navigate", false)
	add_child(mode)
	var run: KitingRun = mode.call(&"get_run") as KitingRun
	run.on_phase_cleared()
	run.on_player_hit()
	run.on_player_hit()
	run.tick(Rules.MAX_MATCH_SECONDS * 0.5)
	run.tick(Rules.MAX_MATCH_SECONDS)


func _reflexo_with_augments() -> void:
	var r: Dictionary = MatchResult.reflexo("grao_mestre", "time_up", 34, 6, 312.0, Rules.MAX_MATCH_SECONDS)
	var augs: Array[Augment] = AugmentSet.load_default().augments.duplicate()
	augs.sort_custom(func(a: Augment, b: Augment) -> bool: return a.name.length() > b.name.length())
	var ids: Array[String] = []
	for i: int in mini(AUGMENT_COUNT, augs.size()):
		ids.append(augs[i].id)
	r["augments"] = ids
	var s: Node = (load(RESULT_SCENE) as PackedScene).instantiate()
	s.set(&"auto_navigate", false)
	s.call(&"setup", r)
	add_child(s)
