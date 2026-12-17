extends Node
## Visual tour of D-125 (day and night cycle, only lighting) in the real Kiting match (run
## hidden, D-022/D-128): the heroine plays (attack-move, invulnerable) against active enemies
## while the clock is fast-forwarded with DiaNoite.set_match_time to the morning, noon, dusk,
## night and dawn; between jumps the clock keeps running for real. Saves a PNG of each step to
## user arg --out=<dir> (default res://../out/shots).

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {"level": "facil", "phase": 3, "player_pos": [0, 0, 0], "map_seed": 1001,
	"day_night_start": 0.0, "enemies": [[6, 0, 4], {"pos": [-5, 0, 6], "type": "ranged"}, [4, 0, -6]]}
## Frames played after each jump before the shot (the sky settles, units move).
const PLAY_FRAMES: int = 90
## Frames played at the start of the match.
const START_FRAMES: int = 60
## Match times (s) of the shots: morning, noon, mid dusk, mid night, mid dawn, plus the
## entry into the dusk and the night (transitions running for real).
const STOPS: Array = [["d125_1_manha", 1.0], ["d125_2_meio_dia", 60.0], ["d125_3_entardecer", 135.0],
	["d125_4_noite", 180.0], ["d125_5_amanhecer", 225.0], ["d125_6_entrando_entardecer", 121.0],
	["d125_7_entrando_noite", 151.0]]

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _player: Node3D
var _tick: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Node3D
	_player.call(&"grant_invulnerability", 3600.0)
	_run.call_deferred()


func _run() -> void:
	await _play(START_FRAMES)
	var dn: Node = _mode.call(&"get_day_night")
	for stop: Array in STOPS:
		dn.call(&"set_match_time", float(stop[1]) - float(PLAY_FRAMES) / 60.0)
		await _play(PLAY_FRAMES)
		print("TOUR %s t=%.1f phase=%s night=%.2f fps=%d" % [stop[0], float(dn.call(&"get_match_time")),
			dn.call(&"get_phase"), float(dn.call(&"get_night_factor")), Engine.get_frames_per_second()])
		await _shot(str(stop[0]))
	print("TOUR done")
	get_tree().quit(0)


func _play(n: int) -> void:
	var pts: Array[Vector3] = [Vector3(5, 0, 2), Vector3(-3, 0, 5), Vector3(2, 0, -4), Vector3(-4, 0, -2)]
	for i: int in n:
		if _tick % 45 == 0:
			_player.call(&"command_attack_move", pts[int(_tick / 45.0) % pts.size()])
		_tick += 1
		await get_tree().physics_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
