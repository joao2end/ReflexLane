extends Node
## D-145 screenshot: the real main menu (src/ui/menu.tscn) with a scratch save, so the capture
## shows a fixed choice (default Misto, 5 min, Medio: all three selectors) and never touches the
## player's save. Optional user args: --submode=<id>, --focus=<button text>.
##   .\scripts\shot.ps1 -Name d145_menu_1920 -Scene res://harness/scenes/d145_menu_shot.tscn -Resolution 1920x1080

const MENU: String = "res://src/ui/menu.tscn"
const SAVE: String = "user://d145_menu_shot.json"


func _ready() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	ProgressStore.set_default_path(SAVE)
	var submode: String = "misto"
	var focus: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--submode="):
			submode = a.trim_prefix("--submode=")
		elif a.begins_with("--focus="):
			focus = a.trim_prefix("--focus=")
	ProgressStore.new().set_kiting_submode(submode)
	var menu: Node = (load(MENU) as PackedScene).instantiate()
	menu.set(&"auto_navigate", false)
	add_child(menu)
	if focus != "":
		_focus.call_deferred(menu, focus)


func _focus(root: Node, text: String) -> void:
	await get_tree().process_frame
	for b: Node in root.find_children("*", "Button", true, false):
		if (b as Button).text == text and (b as Button).is_visible_in_tree():
			(b as Button).grab_focus()
			return
