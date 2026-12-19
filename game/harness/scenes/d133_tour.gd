extends Node
## Visual tour of D-133 (items and buffs drop from the destroyed enemies) in the real Kiting
## match (run hidden, D-022/D-128): enemies around the heroine die by her hand and drop items
## (hop), the items settle with ring and glow, she walks over a buff (HUD timer) and over a
## weapon (D-127: the same model goes to her hand). Saves PNGs to the user arg --out=<dir>
## (default res://../out/shots).
##   .\scripts\shot.ps1 -Name d133_tour -Scene res://harness/scenes/d133_tour.tscn -Frames 900

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PROGRESS_FILE: String = "user://preview_progresso.json"
const SETUP: Dictionary = {"level": "medio", "submode": "misto", "phase": 1, "player_pos": [0, 0, 0],
	"map_seed": 1001, "enemies_passive": true, "pickup_drop_chance": 1.0, "pickup_lifetime_seconds": 60.0,
	"unlocked_weapons": ["jato_agua", "arco_longo", "lanca_geada", "canhao_mare"],
	"enemies": [[5, 0, 3], [-5, 0, 4], [4, 0, -5], [-6, 0, -3], [7, 0, -1], [30, 0, 30]]}
const KILLS: int = 5
const MAX_WAIT: int = 600

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _player: Player
var _pk: KitingPickups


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
	_pk = _mode.call(&"get_pickups") as KitingPickups
	_run.call_deferred()


func _run() -> void:
	_player.grant_invulnerability(3600.0)
	await _frames(30)
	var enemies: Array = (_mode.call(&"get_enemies") as Array).duplicate()
	for k: int in mini(KILLS, enemies.size()):
		(enemies[k] as Unit).take_damage(999999.0, true)
		await _frames(4)
	await _frames(6)
	_list("caindo")
	await _shot("d133_1_caindo")
	await _frames(70)
	await _shot("d133_2_no_chao")
	if await _walk_to(false):
		await _frames(10)
		await _shot("d133_3_aprimoramento_coletado")
	if await _walk_to(true):
		await _frames(20)
		await _shot("d133_4_arma_coletada")
	print("TOUR done")
	get_tree().quit(0)


func _list(tag: String) -> void:
	for i: int in _pk.get_count():
		if _pk.is_available(i):
			print("TOUR ", tag, " slot ", i, " ", _pk.get_item_id(i), " ", _pk.get_point(i))


## Walks (real move order) to the nearest buff (or weapon) on the floor until it is collected.
func _walk_to(weapon: bool) -> bool:
	var best: int = -1
	var best_d: float = INF
	for i: int in _pk.get_count():
		var it: PickupItem = _pk.get_item(i)
		if not _pk.is_available(i) or it == null or it.is_weapon() != weapon:
			continue
		var d: float = _pk.get_point(i).distance_to(_player.global_position)
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		print("TOUR no item weapon=", weapon)
		return false
	_player.command_move(_pk.get_point(best))
	for f: int in MAX_WAIT:
		await get_tree().physics_frame
		if not _pk.is_available(best):
			print("TOUR collected ", best, " weapon=", _player.get_weapon_id())
			return true
	print("TOUR timeout")
	return false


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
