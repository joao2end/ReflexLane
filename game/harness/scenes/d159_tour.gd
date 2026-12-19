extends Node
## Visual check of D-159 (run hidden, D-022/D-128): the heroine wearing each of the 4 armors on
## the montagem screen (and a close camera on her there), then in a Kiting match from the game
## camera (attacking, day and night) and from close cameras (front, back, walking). PNGs go to
## --out=<dir> (default res://../out/shots/d159).
##   .\scripts\shot.ps1 -Name d159 -Scene res://harness/scenes/d159_tour.tscn -Frames 6000

const SAVE: String = "user://d159_tour.json"
const LOADOUT: String = "res://src/ui/montagem.tscn"
const ARMORS: Array = [
	["traje_mare", "jato_agua"],
	["armadura_vento", "arco_longo"],
	["armadura_pedra", "jato_agua"],
	["armadura_relampago", "arco_longo"],
]
const DAY: float = 30.0
const NIGHT: float = 170.0

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots/d159")
## --parte=montagem|dia|noite (default: all) and --only=<armor>,<armor> (shot.ps1 stops after 300 s).
var _part: String = ""
var _only: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--parte="):
			_part = a.trim_prefix("--parte=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	ProgressStore.set_default_path(SAVE)
	var st: ProgressStore = ProgressStore.new()
	st.add_mission_stats({"kills": 320, "phase_won_any": 3, "near_misses": 40, "survivor_seconds": 200.0,
		"e_blocks": 12})
	st.set_loadout("traje_mare", ["jato_agua"])
	_run.call_deferred()


func _run() -> void:
	if _part in ["", "montagem"]:
		await _montagem()
	for combo: Array in ARMORS:
		if _part in ["", "dia"] and (_only.is_empty() or _only.has(str(combo[0]))):
			await _match(str(combo[0]), str(combo[1]), DAY, true)
	for combo: Array in ARMORS:
		if _part in ["", "noite"] and (_only.is_empty() or _only.has(str(combo[0]))):
			await _match(str(combo[0]), str(combo[1]), NIGHT, false)
	print("TOUR done")
	get_tree().quit()


func _montagem() -> void:
	var screen: Node = (load(LOADOUT) as PackedScene).instantiate()
	screen.set(&"auto_navigate", false)
	screen.call(&"setup", {"level": "medio", "submode": "misto", "duration_s": 300.0})
	add_child(screen)
	await _frames(20)
	for combo: Array in ARMORS:
		var id: String = str(combo[0])
		screen.call(&"select_armor", id)
		await _frames(4)
		await _shot("montagem_%s" % id)
		var o: HeroOutfit = screen.call(&"get_outfit") as HeroOutfit
		if o == null:
			continue
		var skel: Skeleton3D = o.skeleton
		var cam: Camera3D = Camera3D.new()
		cam.fov = 35.0
		skel.add_child(cam)
		var front: Vector3 = skel.global_basis.z.normalized()
		var side: Vector3 = skel.global_basis.x.normalized()
		var base: Vector3 = skel.global_position
		cam.global_position = base + front * 3.2 - side * 1.1 + Vector3.UP * 1.25
		cam.look_at(base + Vector3.UP * 1.05)
		cam.make_current()
		await _frames(3)
		await _shot("montagem_%s_perto" % id)
		cam.global_position = base - front * 3.2 - side * 1.1 + Vector3.UP * 1.35
		cam.look_at(base + Vector3.UP * 1.1)
		await _frames(2)
		await _shot("montagem_%s_costas" % id)
		cam.queue_free()
		await _frames(2)
	screen.queue_free()
	await _frames(3)


func _match(armor: String, weapon: String, start: float, close_ups: bool) -> void:
	var mode: Node = Flow.build_mode("kiting", "medio", {"player_pos": [0, 0, 0], "armor": armor, "weapons": [weapon],
		"enemies": [[5, 0, 0], [6.5, 0, 1.5], [7, 0, -1.5]], "enemies_passive": true, "pickups": false,
		"day_night_start": start})
	mode.set(&"auto_navigate", false)
	add_child(mode)
	await _frames(40)
	var p: Node3D = mode.call(&"get_player") as Node3D
	p.call(&"grant_invulnerability", 999.0)
	var es: Array = mode.call(&"get_enemies") as Array
	for e: Variant in es:
		(e as Node).set("max_hp", 1.0e6)
		(e as Node).set("hp", 1.0e6)
	var tag: String = "dia" if close_ups else "noite"
	p.call(&"command_attack", es[0])
	await _frames(14)
	await _shot("%s_%s_jogo" % [armor, tag])
	if not close_ups:
		mode.queue_free()
		await _frames(3)
		return
	var close: Camera3D = Camera3D.new()
	close.fov = 35.0
	mode.add_child(close)
	var h: Vector3 = p.global_position
	# Attacking, from her front-left (she faces the enemies at +X).
	close.global_position = h + Vector3(2.6, 1.5, 1.4)
	close.look_at(h + Vector3(0.0, 1.0, 0.0))
	close.make_current()
	await _frames(3)
	await _shot("%s_perto_atacando" % armor)
	# Standing still, from her back.
	if p.has_method(&"stop"):
		p.call(&"stop")
	await _frames(30)
	close.global_position = h + Vector3(-2.6, 1.6, -1.2)
	close.look_at(h + Vector3(0.0, 1.0, 0.0))
	await _frames(3)
	await _shot("%s_perto_costas" % armor)
	# Walking toward the camera's side.
	p.call(&"command_move", h + Vector3(0.0, 0.0, 9.0))
	await _frames(18)
	var w: Vector3 = p.global_position
	close.global_position = w + Vector3(2.3, 1.4, 1.6)
	close.look_at(w + Vector3(0.0, 1.0, 0.0))
	await _frames(1)
	await _shot("%s_perto_andando" % armor)
	close.queue_free()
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
