extends Node
## Visual tour of D-144 (effect lights) at night in the real Kiting match (run hidden, D-022/D-128):
## abilities, hero shots with impact and enemy shots, each lighting the ground and the units
## near it. Saves PNGs to the user arg --out=<dir> (default res://../out/shots).

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {"level": "facil", "phase": 3, "player_pos": [0, 0, 0], "map_seed": 1001,
	"day_night_start": 180.0, "pickups": false,
	"enemies": [[5, 0, 3], {"pos": [-5, 0, 3], "type": "ranged"}, [3, 0, -5]]}
const MAX_WAIT: int = 400

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _player: Node3D
var _pool: Node


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Node3D
	_pool = _mode.call(&"get_dynamic_lights")
	_player.call(&"grant_invulnerability", 3600.0)
	_run.call_deferred()


func _run() -> void:
	await _frames(45)
	_player.call(&"cast_r")
	_player.call(&"cast_w")
	await _frames(8)
	await _shot("d144_1_habilidades")
	var enemies: Array = _mode.call(&"get_enemies")
	if not enemies.is_empty():
		_player.call(&"command_attack", enemies[0])
	if await _until(func() -> bool: return int(_pool.call(&"count_kind", &"projectile_hero")) >= 1):
		await _frames(2)
		await _shot("d144_2_tiro_heroina")
	if await _until(func() -> bool: return int(_pool.call(&"count_kind", &"impact_hero")) >= 1):
		await _shot("d144_3_impacto")
	if await _until(func() -> bool: return int(_pool.call(&"count_kind", &"projectile_enemy")) >= 1):
		await _frames(2)
		await _shot("d144_4_tiro_inimigo")
	print("TOUR done active=", _pool.call(&"get_active_count"))
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _until(cond: Callable) -> bool:
	for i: int in MAX_WAIT:
		if bool(cond.call()):
			return true
		await get_tree().physics_frame
	print("TOUR timeout")
	return false


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path, " active=", _pool.call(&"get_active_count"), " visible=", _pool.call(&"get_visible_count"))
