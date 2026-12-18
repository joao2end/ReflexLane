extends Node
## D-137 visual check (run hidden, D-022): the real Kiting match with the real HUD, by day and by
## night, with abilities recharging, a weapon and buffs, and then with a boss on the field.
##   .\scripts\shot.ps1 -Name _d137hud -Scene res://harness/scenes/d137_hud_shot.tscn -Frames 1200
##       -Resolution 1920x1080 -ExtraArgs '--suffix=_1080'
## User args: --out=<dir>, --suffix=<text>. Writes d137hud_{dia,noite,chefe}<suffix>.png in out/shots.

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PICKUPS: String = "res://data/coletaveis_kiting.tres"
const SETUP: Dictionary = {"level": "medio", "phase": 2, "player_pos": [0, 0, 0], "map_seed": 1001,
	"day_night_start": 0.0, "enemies": [[6, 0, 4], {"pos": [-5, 0, 6], "type": "ranged"}, [4, 0, -6]]}
const DAY_TIME: float = 45.0
const NIGHT_TIME: float = 185.0
const PLAY_FRAMES: int = 75

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _suffix: String = ""
var _mode: Node
var _player: Node3D
var _tick: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--suffix="):
			_suffix = a.trim_prefix("--suffix=")
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Node3D
	_player.call(&"grant_invulnerability", 3600.0)
	_run.call_deferred()


func _item(id: String) -> Resource:
	for it: Resource in (load(PICKUPS) as Resource).get(&"items") as Array:
		if str(it.get(&"id")) == id:
			return it
	return null


func _run() -> void:
	var dn: Node = _mode.call(&"get_day_night")
	await _play(60)
	_player.call(&"equip_weapon", _item("canhao_mare"))
	_player.call(&"start_buff", _item("velocidade"), 30.0)
	_player.call(&"cast_r")
	_player.call(&"cast_heal")
	_player.set(&"hp", float(_player.get(&"max_hp")) * 0.72)
	dn.call(&"set_match_time", DAY_TIME)
	await _play(PLAY_FRAMES)
	await _shot("d137hud_dia" + _suffix)
	dn.call(&"set_match_time", NIGHT_TIME)
	_player.call(&"cast_q", _player.global_position + Vector3(2, 0, 0))
	await _play(PLAY_FRAMES)
	print("HUD night=%.2f" % float(dn.call(&"get_night_factor")))
	await _shot("d137hud_noite" + _suffix)
	dn.call(&"set_match_time", DAY_TIME)
	for e: Variant in (_mode.call(&"get_enemies") as Array).duplicate():
		var u: Node = e as Node
		if u != null and is_instance_valid(u):
			u.call(&"take_damage", 1.0e9, true)
	for i: int in 120:
		await get_tree().physics_frame
		if _mode.call(&"get_boss") != null:
			break
	await _play(PLAY_FRAMES)
	await _shot("d137hud_chefe" + _suffix)
	print("HUD done")
	get_tree().quit(0)


func _play(n: int) -> void:
	var pts: Array[Vector3] = [Vector3(5, 0, 2), Vector3(-3, 0, 5), Vector3(2, 0, -4), Vector3(-4, 0, -2)]
	for i: int in n:
		if _tick % 45 == 0:
			_player.call(&"command_attack_move", pts[int(_tick / 45.0) % pts.size()])
		_tick += 1
		await get_tree().physics_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("HUD shot ", path)
