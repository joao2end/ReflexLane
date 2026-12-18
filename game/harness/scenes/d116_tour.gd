extends Node
## Visual check of D-116 (run hidden, D-022/D-128): the montagem screen with a scratch save (some
## items unlocked, some locked), then a Kiting match with each armor (and one of the new weapons)
## from the game camera and from a close camera on the heroine (weapon in hand, armor band,
## ability bar, weapon HUD, a mission toast). PNGs go to --out=<dir> (default res://../out/shots).
##   .\scripts\shot.ps1 -Name d116 -Scene res://harness/scenes/d116_tour.tscn -Frames 3000

const SAVE: String = "user://d116_tour.json"
const LOADOUT: String = "res://src/ui/montagem.tscn"
const COMBOS: Array = [
	["traje_mare", ["jato_agua", "arco_longo"]],
	["armadura_vento", ["disco_bumerangue", "besta_rapida"]],
	["armadura_pedra", ["lanca_geada"]],
	["armadura_relampago", ["orbe_ricochete", "canhao_mare"]],
]

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
## --only=<armor>,<armor>: just those matches, no montagem (shot.ps1 stops after 300 s).
var _only: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	ProgressStore.set_default_path(SAVE)
	var st: ProgressStore = ProgressStore.new()
	st.add_mission_stats({"kills": 61, "phase_won_any": 3, "near_misses": 39, "survivor_seconds": 200.0,
		"e_blocks": 12})
	st.set_loadout("armadura_pedra", ["arco_longo", "besta_rapida"])
	_run.call_deferred()


func _run() -> void:
	if _only.is_empty():
		var screen: Node = (load(LOADOUT) as PackedScene).instantiate()
		screen.set(&"auto_navigate", false)
		screen.call(&"setup", {"level": "medio", "submode": "misto", "duration_s": 300.0})
		add_child(screen)
		await _frames(20)
		await _shot("d116_montagem")
		screen.queue_free()
		await _frames(2)
	for combo: Array in COMBOS:
		if not _only.is_empty() and not _only.has(str(combo[0])):
			continue
		await _match(str(combo[0]), combo[1] as Array)
	print("TOUR done")
	get_tree().quit()


func _match(armor: String, weapons: Array) -> void:
	var mode: Node = Flow.build_mode("kiting", "medio", {"player_pos": [0, 0, 0], "armor": armor, "weapons": weapons,
		"enemies": [[5, 0, 0], [6.5, 0, 1.5], [7, 0, -1.5]], "enemies_passive": true, "pickups": false,
		"day_night_start": 20.0})
	mode.set(&"auto_navigate", false)
	add_child(mode)
	await _frames(40)
	var p: Node3D = mode.call(&"get_player") as Node3D
	p.call(&"grant_invulnerability", 999.0)
	for e: Variant in mode.call(&"get_enemies") as Array:
		(e as Node).set("max_hp", 1.0e6)
		(e as Node).set("hp", 1.0e6)
	var es: Array = mode.call(&"get_enemies") as Array
	p.call(&"command_attack", es[0])
	await _frames(25)
	p.call(&"cast_w")
	p.call(&"cast_e", p.global_position + Vector3(0.0, 0.0, 1.0))
	await _frames(6)
	await _shot("d116_%s_1_jogo" % armor)
	var close: Camera3D = Camera3D.new()
	close.fov = 40.0
	mode.add_child(close)
	var h: Vector3 = p.global_position
	close.global_position = h + Vector3(1.6, 1.7, 2.6)
	close.look_at(h + Vector3(0.0, 1.0, 0.0))
	close.make_current()
	await _frames(3)
	await _shot("d116_%s_2_perto" % armor)
	close.queue_free()
	# A mission toast over the match (the 50th kill of the save above... already done: show one fresh).
	mode.call(&"fire_shot", h + Vector3(7.0, 0.0, 0.85), h + Vector3(-7.0, 0.0, 0.85), "tour")
	if weapons.size() > 1:
		p.call(&"select_weapon", 1)
	p.call(&"cast_r")
	await _frames(45)
	await _shot("d116_%s_3_jogo_r" % armor)
	mode.queue_free()
	await _frames(3)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
