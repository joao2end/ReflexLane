extends Node
## Visual check of D-158 phase 4 (run hidden, D-022/D-128): the montagem with the "Seletor" button
## locked, the Loja with the Seletor under RECURSOS, then (Seletor and the Arco Longo bought, two
## tomes off) the montagem with the button on and the Seletor screen.
## PNGs go to --out=<dir> (default res://../out/shots).
##   .\scripts\shot.ps1 -Name d158f4 -Scene res://harness/scenes/d158_f4_tour.tscn -Frames 900

const SAVE: String = "user://d158_f4_tour.json"
const SHOP: String = "res://src/ui/loja.tscn"
const LOADOUT: String = "res://src/ui/montagem.tscn"
const SELECTOR: String = "res://src/ui/seletor.tscn"

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	ProgressStore.set_default_path(SAVE)
	_run.call_deferred()


func _run() -> void:
	var st: ProgressStore = ProgressStore.new()
	await _show(LOADOUT, "d158f4_montagem_travado")
	st.add_mission_stats({"kills": 1000, "phase_won_any": 5, "phase_won_misto": 5, "phase_won_melee": 5,
		"phase_won_range": 5, "survivor_seconds": 600.0, "near_misses": 40, "e_blocks": 30, "flawless_phases": 10,
		"bosses": 40, "won_medio": 1, "won_dificil": 1, "won_expert": 1, "won_armor_traje_mare": 1})
	st.add_pearls(300)
	await _show(SHOP, "d158f4_loja")
	st.buy(ProgressStore.SELECTOR_ID)
	st.buy("arco_longo")
	st.set_selector_enabled("tomo", "coleta", false)
	st.set_selector_enabled("tomo", "experiencia", false)
	await _show(LOADOUT, "d158f4_montagem")
	await _show(SELECTOR, "d158f4_seletor")
	print("TOUR done")
	get_tree().quit()


func _show(path: String, shot: String) -> void:
	var s: Node = (load(path) as PackedScene).instantiate()
	s.set(&"auto_navigate", false)
	add_child(s)
	await _frames(20)
	await _shot(shot)
	s.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
