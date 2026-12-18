extends Node
## Screenshot helper (shot.ps1 -Scene res://harness/scenes/resultado_preview.tscn):
## a Kiting match on Medio (D-136) that clears phase 1, restarts twice and runs out of
## time, so the result overlay (D-047) shows over the arena.


const PREVIEW_PATH: String = "user://preview_progresso.json"


func _ready() -> void:
	ProgressStore.set_default_path(PREVIEW_PATH)  # never touch the real save
	var mode: Node = Flow.build_mode("kiting", "medio")
	mode.set(&"auto_navigate", false)
	add_child(mode)
	var run: KitingRun = mode.call(&"get_run") as KitingRun
	run.on_phase_cleared()
	run.on_player_hit()
	run.on_player_hit()
	run.tick(Rules.MAX_MATCH_SECONDS * 0.5)
	run.tick(Rules.MAX_MATCH_SECONDS)
