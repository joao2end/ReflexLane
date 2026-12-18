extends Node
## Visual tour of D-141 (enemies concealed by the light) in the real Kiting match (run hidden,
## D-022/D-128): three passive enemies on a line from the heroine, near her (lit at night), in
## the penumbra and at the edge of her sight (dark at night), shot by day, at dusk and at night,
## plus one night shot with an effect light (D-144) over the dark one. Saves PNGs to the user
## arg --out=<dir> (default res://../out/shots).

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {"level": "facil", "phase": 3, "player_pos": [0, 0, 0], "map_seed": 1001,
	"day_night_start": 60.0, "pickups": false, "enemies_passive": true,
	"enemies": [[3, 0, 0], {"pos": [8, 0, 0], "type": "ranged"}, {"pos": [11, 0, 0], "type": "ranged"}]}
## Distances (m) of the three enemies from the heroine: lit, penumbra, dark (at night).
const DISTS: Array = [2.5, 8.6, 11.3]
const DIRS: int = 24
const STOPS: Array = [["d141_1_dia", 60.0], ["d141_2_entardecer", 135.0], ["d141_3_noite", 180.0]]

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _player: Node3D
var _dir: Vector3 = Vector3.RIGHT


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
	await _frames(45)
	_pick_dir()
	var dn: Node = _mode.call(&"get_day_night")
	var oc: Node = _mode.call(&"get_light_concealment")
	for stop: Array in STOPS:
		dn.call(&"set_match_time", float(stop[1]))
		_place()
		await _frames(40)
		_report(str(stop[0]), oc)
		await _shot(str(stop[0]))
	# Night: an effect light (D-144) over the dark enemy reveals it.
	var enemies: Array = _mode.call(&"get_enemies")
	var far: Node3D = enemies[2] as Node3D
	var pool: Node = _mode.call(&"get_dynamic_lights")
	pool.call(&"flash", &"ability_r", far.global_position + Vector3(0.6, 0.0, 0.0))
	await _frames(14)
	_report("d141_4_noite_luz_efeito", oc)
	await _shot("d141_4_noite_luz_efeito")
	print("TOUR done")
	get_tree().quit(0)


## A direction where every enemy spot is in sight and walkable.
func _pick_dir() -> void:
	var fog: Node = _mode.call(&"get_fog")
	fog.call(&"refresh")
	var h: Vector3 = _player.global_position
	for k: int in DIRS:
		var a: float = TAU * float(k) / float(DIRS)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var ok: bool = true
		for dist: Variant in DISTS:
			var q: Vector3 = h + d * float(dist)
			if not bool(fog.call(&"is_point_visible", q.x, q.z)) or not bool(_mode.call(&"is_walkable", q.x, q.z)):
				ok = false
				break
		if ok:
			_dir = d
			return


func _place() -> void:
	var enemies: Array = _mode.call(&"get_enemies")
	var h: Vector3 = _player.global_position
	for i: int in mini(enemies.size(), DISTS.size()):
		var q: Vector3 = h + _dir * float(DISTS[i])
		q.y = float(_mode.call(&"get_ground_height", q.x, q.z))
		(enemies[i] as Node3D).global_position = q


func _report(name: String, oc: Node) -> void:
	var line: String = "TOUR %s night=%.2f" % [name, float((_mode.call(&"get_day_night") as Node).call(&"get_night_factor"))]
	for e: Variant in _mode.call(&"get_enemies"):
		line += " | %s vis=%.2f" % [str(oc.call(&"get_zone", e)), float(oc.call(&"get_visibility", e))]
	print(line)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
