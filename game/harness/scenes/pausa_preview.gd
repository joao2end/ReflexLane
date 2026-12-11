extends Node
## Screenshot helper (shot.ps1 -Scene res://harness/scenes/pausa_preview.tscn): a Kiting
## match paused after a few frames, to look at the pause menu (D-102).

const FRAMES_BEFORE_PAUSE: int = 20


func _ready() -> void:
	var mode: Node = Flow.build_mode("kiting", "bronze")
	mode.set(&"auto_navigate", false)
	add_child(mode)
	for i: int in FRAMES_BEFORE_PAUSE:
		await get_tree().physics_frame
	if not OS.get_cmdline_user_args().has("--nopause"):
		mode.call(&"pause")
		if OS.get_cmdline_user_args().has("--hidepanel"):
			(mode.call(&"get_pause_menu") as Control).visible = false  # frozen scene alone
