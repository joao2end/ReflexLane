extends Node
## Visual check of D-158 phase 1 (run hidden, D-022/D-128): the shop with a scratch save showing
## the three states (travada / liberada / comprada) before and after buying the 2nd slot, the
## menu with the "Loja" button and the result screen with the Pearls and the missions done.
## PNGs go to --out=<dir> (default res://../out/shots).
##   .\scripts\shot.ps1 -Name d158 -Scene res://harness/scenes/d158_tour.tscn -Frames 900

const SAVE: String = "user://d158_tour.json"
const SHOP: String = "res://src/ui/loja.tscn"
const RESULT: String = "res://src/ui/resultado.tscn"

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	ProgressStore.set_default_path(SAVE)
	var st: ProgressStore = ProgressStore.new()
	# 5 missions of D-116 done: their pieces and the 2nd slot are available.
	st.add_mission_stats({"kills": 61, "phase_won_any": 3, "near_misses": 40, "survivor_seconds": 200.0,
		"e_blocks": 30})
	st.add_pearls(520)
	st.buy("arco_longo")
	_run.call_deferred()


func _run() -> void:
	var shop: Node = _screen(SHOP)
	await _frames(20)
	await _shot("d158_loja")
	shop.call(&"buy", "slot_2")
	await _frames(4)
	await _shot("d158_loja_comprada")
	shop.queue_free()
	await _frames(2)
	var menu: Node = Flow.build_menu()
	menu.set(&"auto_navigate", false)
	add_child(menu)
	await _frames(20)
	await _shot("d158_menu")
	menu.queue_free()
	await _frames(2)
	var result: Dictionary = MatchResult.kiting("medio", "time_up", 3, 0, 300.0, 300.0, "misto")
	result["pearls"] = 62
	result["pearls_total"] = 432
	result["missions_done"] = ["abates_50", "chefes_10"]
	var res: Node = (load(RESULT) as PackedScene).instantiate()
	res.set(&"auto_navigate", false)
	res.call(&"setup", result)
	add_child(res)
	await _frames(6)
	await _shot("d158_resultado")
	print("TOUR done")
	get_tree().quit()


func _screen(path: String) -> Node:
	var s: Node = (load(path) as PackedScene).instantiate()
	s.set(&"auto_navigate", false)
	add_child(s)
	return s


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
