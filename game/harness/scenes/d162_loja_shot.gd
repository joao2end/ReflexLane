extends Node
## D-162 screenshot: the real Loja or Montagem with a scratch save (arco_longo bought, besta_rapida
## available in the Loja, the rest locked), so the capture shows the three image states and never
## touches the player's save. User arg: --tela=loja|montagem.
##   .\scripts\shot.ps1 -Name d162_loja_1920 -Scene res://harness/scenes/d162_loja_shot.tscn -Resolution 1920x1080 -ExtraArgs @('--tela=loja')

const SHOP: String = "res://src/ui/loja.tscn"
const LOADOUT: String = "res://src/ui/montagem.tscn"
const SAVE: String = "user://d162_loja_shot.json"


func _ready() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	ProgressStore.set_default_path(SAVE)
	var screen: String = "loja"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tela="):
			screen = a.trim_prefix("--tela=")
	var st: ProgressStore = ProgressStore.new()
	st.add_mission_stats({"kills": 50})
	st.add_pearls(5000)
	st.buy("arco_longo")
	st.add_mission_stats({"phase_won_any": 3})
	var path: String = LOADOUT if screen == "montagem" else SHOP
	var node: Node = (load(path) as PackedScene).instantiate()
	node.set(&"auto_navigate", false)
	if node.has_method(&"setup"):
		node.call(&"setup", {"level": "medio", "submode": "misto", "duration_s": 300.0})
	add_child(node)
