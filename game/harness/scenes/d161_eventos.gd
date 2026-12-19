extends Node
## Visual tour of D-161 (map events) in the real Kiting match (run hidden, D-022/D-128):
##   .\scripts\shot.ps1 -Name d161 -Scene res://harness/scenes/d161_eventos.tscn -Frames 1500
## The 7 map events of the map seed (forced list, the real placement), the heroine invulnerable,
## no enemies near. For each event she is put a few metres from it (inside the alert radius) and a
## PNG is saved; then the night with the merchant and the full moon alert. PNGs go to user arg
## --out=<dir> (default res://../out/shots/d161).

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const KINDS: Array = ["circulo_mare", "altar_cobica", "poco_calmo", "estatua_antiga", "selo_chefe",
	"desafio_formacao", "mercador_nevoa"]
const SETUP: Dictionary = {"level": "facil", "player_pos": [0, 0, 0], "map_seed": 1001, "events": true,
	"leveling": true, "loot": true, "pickups": false, "enemies": [[-60, 0, -60]], "enemies_passive": true,
	"event_kinds": KINDS, "full_moon": true, "chest_count": 0, "day_night_start": 30.0}
const START_FRAMES: int = 45
const PLAY_FRAMES: int = 30
## Where she stands from the event (m): inside the activation radius, so the alert shows "[G]".
const NEAR_M: float = 2.2

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots/d161")
var _mode: Node
var _player: Node3D


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Node3D
	_player.call(&"grant_invulnerability", 3600.0)
	_run.call_deferred()


func _run() -> void:
	await _play(START_FRAMES)
	await _shot("d161_0_comeco")
	var ev: Node = _mode.call(&"get_map_events")
	var list: Array = ev.call(&"get_events") as Array
	for i: int in list.size():
		var d: Dictionary = list[i]
		if str(d["kind"]) == "mercador_nevoa":
			continue
		await _visit(d["pos"] as Vector3)
		print("TOUR %s at %s state=%s" % [d["kind"], d["pos"], d["state"]])
		await _shot("d161_%d_%s" % [i + 1, d["kind"]])
	var dn: Node = _mode.call(&"get_day_night")
	var dp: Resource = dn.call(&"get_params") as Resource
	var night: float = float(dp.get(&"day_seconds")) + float(dp.get(&"dusk_seconds")) + float(dp.get(&"night_seconds")) * 0.5 \
		- float(dp.get(&"start_time_of_day")) * float(dp.get(&"cycle_seconds"))
	_player.call(&"stop")
	_player.global_position = Vector3(0.0, float(_mode.call(&"get_ground_height", 0.0, 0.0)), 0.0)
	_player.reset_physics_interpolation()
	await _play(10)
	dn.call(&"set_match_time", night)
	await _play(6)
	await _shot("d161_8_lua_cheia_alerta")
	for i: int in list.size():
		var d: Dictionary = list[i]
		if str(d["kind"]) == "mercador_nevoa":
			await _visit(d["pos"] as Vector3)
			ev.call(&"interact")
			await _play(4)
			await _shot("d161_9_mercador_noite")
	print("TOUR done")
	get_tree().quit(0)


func _visit(at: Vector3) -> void:
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0 + PI * 0.5
		var x: float = at.x + cos(a) * NEAR_M
		var z: float = at.z + sin(a) * NEAR_M
		if bool(_mode.call(&"is_walkable", x, z)):
			_player.call(&"stop")
			_player.global_position = Vector3(x, float(_mode.call(&"get_ground_height", x, z)), z)
			_player.reset_physics_interpolation()
			break
	await _play(PLAY_FRAMES)


func _play(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
