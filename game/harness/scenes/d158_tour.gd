extends Node
## Visual tour of D-158 phase 2 (experience, level and cards) in the real Kiting match (run
## hidden, D-022/D-128): enemies around the heroine die by her hand and drop experience orbs,
## she walks over them (magnet), the bar fills and the level up opens the 3 card panel.
## Saves PNGs to the user arg --out=<dir> (default res://../out/shots).
##   .\scripts\shot.ps1 -Name d158_tour -Scene res://harness/scenes/d158_tour.tscn -Frames 900

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PROGRESS_FILE: String = "user://preview_progresso.json"
const SETUP: Dictionary = {"level": "medio", "submode": "misto", "phase": 1, "player_pos": [0, 0, 0],
	"map_seed": 1001, "enemies_passive": true, "pickup_drop_chance": 0.0, "leveling": true,
	"unlocked_weapons": ["jato_agua", "arco_longo", "lanca_geada", "canhao_mare"],
	"enemies": [{"pos": [5, 0, 3], "type": "goo"}, {"pos": [-5, 0, 4], "type": "melee"},
		{"pos": [4, 0, -5], "type": "ranged"}, {"pos": [-6, 0, -3], "type": "stunner"}, [7, 0, -1], [30, 0, 30]]}
const KILLS: int = 5
const MAX_WAIT: int = 600

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _player: Player
var _lv: KitingLeveling


func _ready() -> void:
	ProgressStore.set_default_path(PROGRESS_FILE)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Player
	_lv = _mode.call(&"get_leveling") as KitingLeveling
	_run.call_deferred()


func _run() -> void:
	_player.grant_invulnerability(3600.0)
	await _frames(30)
	var enemies: Array = (_mode.call(&"get_enemies") as Array).duplicate()
	for k: int in mini(KILLS, enemies.size()):
		(enemies[k] as Unit).take_damage(999999.0, true)
		await _frames(4)
	await _frames(40)
	print("TOUR orbs ", _lv.get_orbs())
	await _shot("d158_1_orbes")
	# Walks to the nearest orb (the magnet pulls it in), keeping a little xp for the bar.
	var orbs: Array = _lv.get_orbs()
	if not orbs.is_empty():
		var target: Vector3 = (orbs[0] as Dictionary)["pos"] as Vector3
		_player.command_move(target)
		for f: int in MAX_WAIT:
			await get_tree().physics_frame
			if _lv.get_total_xp() > 0.0:
				break
	await _frames(20)
	print("TOUR xp ", _lv.get_xp(), "/", _lv.get_xp_to_next(), " level ", _lv.get_level())
	await _shot("d158_2_barra")
	# Collects the rest: the level up opens the card panel.
	for o: Variant in _lv.get_orbs():
		_player.command_move((o as Dictionary)["pos"] as Vector3)
		for f: int in MAX_WAIT:
			await get_tree().physics_frame
			if _lv.is_choosing() or (_lv.get_orbs().size() < 1):
				break
		if _lv.is_choosing():
			break
	if not _lv.is_choosing():
		_lv.add_xp(_lv.get_xp_to_next())
	await _frames(40)
	print("TOUR cards ", _lv.get_cards())
	await _shot("d158_3_cartas")
	print("TOUR done")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
