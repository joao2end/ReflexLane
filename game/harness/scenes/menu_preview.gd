extends Node
## Screenshot helper (shot.ps1 -Scene res://harness/scenes/menu_preview.tscn): the main menu over
## a fake save (never the real user://progresso.json) on the Misto submode with Medio picked, so
## the difficulty section (D-136: Facil, Medio, Dificil, Expert) is on screen.

const PREVIEW_PATH: String = "user://preview_menu.json"


func _ready() -> void:
	var f: FileAccess = FileAccess.open(PREVIEW_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "kiting_level": "medio", "kiting_submode": "misto",
		"kiting_minutes": 5, "history": []}))
	f.close()
	ProgressStore.set_default_path(PREVIEW_PATH)
	var menu: Node = (load(Flow.MENU_SCENE) as PackedScene).instantiate()
	menu.set(&"auto_navigate", false)
	add_child(menu)
