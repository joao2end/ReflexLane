extends Node
## Visual check of D-165 (run hidden, D-022/D-128): a real G key press next to a paid chest
## without gold (the chest shakes and shows "Faltam N de ouro"), then with gold (it opens).
##   .\scripts\shot.ps1 -Name d165 -Scene res://harness/scenes/d165_bau_tour.tscn -Frames 400

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PROGRESS_FILE: String = "user://preview_loot.json"
const SETUP: Dictionary = {"level": "medio", "submode": "misto", "phase": 1, "player_pos": [0, 0, 0],
	"map_seed": 1001, "enemies_passive": true, "pickups": false, "loot": true, "chest_count": 0,
	"item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0,
	"enemies": [[40, 0, 40]]}

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _player: Player
var _loot: KitingLoot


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
	_loot = _mode.call(&"get_loot") as KitingLoot
	_run.call_deferred()


func _press_g() -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = KEY_G
	ev.keycode = KEY_G
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(1)
	var up: InputEventKey = ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


func _run() -> void:
	_player.grant_invulnerability(3600.0)
	await _frames(30)
	var at: Vector3 = _player.global_position
	var i: int = _loot.spawn_chest(at.x + 1.6, at.z - 0.6, false)
	await _frames(10)
	print("TOUR gold ", _loot.get_gold(), " price ", _loot.get_chest_price())
	await _press_g()
	await _frames(4)
	print("TOUR denied ", _loot.get_denied_feedback(i), " shaking ", _loot.is_chest_shaking(i))
	await _shot("d165_1_sem_ouro")
	await _frames(120)
	print("TOUR after ", _loot.get_denied_feedback(i))
	_loot.add_gold(float(_loot.get_chest_price()))
	await _press_g()
	await _frames(12)
	print("TOUR opened items ", _loot.get_items() if _loot.has_method(&"get_items") else "?", " gold ", _loot.get_gold())
	await _shot("d165_2_com_ouro_abre")
	print("TOUR done")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
