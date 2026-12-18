extends Node
## Screenshot helper (D-078): the fog of war penumbra and its soft edge.
##   .\scripts\shot.ps1 -Name nevoa_kiting -Scene res://harness/scenes/nevoa_preview.tscn -Frames 45
## Heroine in the clearing, enemies inside and outside the sight.

const PROGRESS_FILE: String = "user://preview_progresso.json"

var _mode: Node


func _ready() -> void:
	ProgressStore.set_default_path(PROGRESS_FILE)
	_mode = Flow.build_mode("kiting", "medio", {
		"player_pos": [0, 0, 0], "enemies_passive": true,
		"enemies": [[5.0, 0, 3.0], [-16.0, 0, 4.0], {"pos": [10.0, 0, -12.0], "type": "ranged"},
			{"pos": [3.0, 0, -9.0], "type": "ranged"}],
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
