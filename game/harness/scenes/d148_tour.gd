extends Node
## Visual tour of D-148 (shake + red edge vignette when the heroine takes damage) in the real
## Kiting match (run hidden, D-022/D-128): a real melee hit, a strong hit (cap) and the screen
## after the vignette faded. Movie Maker renders far slower than real time and the vignette
## fades by wall time, so right after each hit the tour holds the same peak (same color and
## shape, ImpactFeedback math) for the capture. Saves PNGs to the user arg --out=<dir> (default res://../out/shots).

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {"level": "facil", "submode": "misto", "phase": 1, "player_pos": [0, 0, 0],
	"map_seed": 1001, "pickups": false, "enemies": [[1.5, 0, 0], {"pos": [-6, 0, 3], "type": "ranged"}]}
const MAX_WAIT: int = 400

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _player: Node
var _hits: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player")
	_player.connect(&"hit_taken", _on_hit)
	_run.call_deferred()


func _run() -> void:
	await _frames(30)
	if await _until(func() -> bool: return _hits >= 1):
		await _shot("d148_1_golpe_inimigo")
	_player.call(&"grant_invulnerability", 3600.0)
	_vignette().call(&"clear")
	await _frames(20)
	# Strong hit (cap) through the real feedback path, then held for the capture.
	_mode.call(&"get_impact").call(&"on_player_hit", float(_player.get(&"max_hp")) * 0.3)
	_hold()
	await _shot("d148_2_golpe_forte")
	_vignette().call(&"clear")
	await _frames(30)
	await _shot("d148_3_depois")
	print("TOUR done")
	get_tree().quit(0)


func _on_hit(_amount: float, _kind: String) -> void:
	_hits += 1
	if _hits == 1:
		_hold()


func _vignette() -> Object:
	return _mode.call(&"get_damage_vignette")


## Keeps the peak the hit just lit (same color) for the slow Movie Maker frames.
func _hold() -> void:
	var p: ImpactParams = ImpactParams.get_params()
	print("TOUR hit alpha=", _vignette().call(&"get_alpha"))
	_vignette().call(&"flash", _vignette().call(&"get_alpha"), 60.0, p.vignette_color)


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
	var v: Object = _mode.call(&"get_damage_vignette")
	print("TOUR shot ", path, " alpha=", v.call(&"get_alpha"))
