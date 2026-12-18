extends Node
## Visual tour of D-119 (obstacles and structures of the open world with the downloaded models,
## estilo A) in the real Kiting match (run hidden, D-022/D-128). Arguments (user args):
## --seed=<map seed> (default 1001), --out=<dir> (default res://../out/shots). The heroine is put
## next to the start clearing, a rock outcrop, a ruin, a grove, the border, a bridge and a ford
## (taken from the generated world of the seed), by day and at night; one PNG per stop.

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const PLAY_FRAMES: int = 50
const DAY_T: float = 60.0
const NIGHT_T: float = 180.0
## How far (m) from an obstacle / crossing the heroine is put (first walkable point found).
const NEAR: Array[float] = [3.0, 5.0, 7.0, 9.0, 12.0]

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _seed: int = 1001
var _mode: Node
var _player: Node3D


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", {"level": "facil", "phase": 1, "player_pos": [0, 0, 0], "map_seed": _seed,
		"day_night_start": DAY_T, "pickups": false, "enemies": [[-60, 0, -60]], "enemies_passive": true})
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Node3D
	_player.call(&"grant_invulnerability", 3600.0)
	_run.call_deferred()


func _stops() -> Array:
	var world: Dictionary = SemanticMapGenerator.generate_world(SemanticMapRules.kiting(), load(LIBRARY) as TerrainLibrary, _seed)
	var out: Array = [["inicio", Vector2.ZERO]]
	var want: Dictionary = {"rocha": 2, "ruina": 2, "bosque": 1}
	for v: Variant in world.get("obstacles", []):
		var ob: Dictionary = v
		var kind: String = str(ob["kind"])
		if int(want.get(kind, 0)) <= 0:
			continue
		var pos: Vector3 = ob["pos"]
		if Vector2(pos.x, pos.z).length() > 90.0:
			continue
		var p: Vector2 = _walkable_near(Vector2(pos.x, pos.z), float(ob["radius"]))
		if p != Vector2.INF:
			want[kind] = int(want[kind]) - 1
			out.append(["%s%d" % [kind, int(want[kind])], p])
	var kinds: Dictionary = {}
	for v: Variant in world.get("crossings", []):
		var c: Dictionary = v
		var kind: String = str(c["kind"])
		if kinds.has(kind):
			continue
		var a: Vector3 = c["a"]
		kinds[kind] = true
		out.append([kind, Vector2(a.x, a.z) - (Vector2((c["b"] as Vector3).x, (c["b"] as Vector3).z) - Vector2(a.x, a.z)).normalized() * 2.0])
	var b: Rect2 = _mode.call(&"get_map_bounds")
	var edge: Vector2 = _walkable_near(Vector2(b.end.x - 4.0, 0.0), 1.0)
	if edge != Vector2.INF:
		out.append(["borda", edge])
	return out


func _walkable_near(c: Vector2, r: float) -> Vector2:
	for d: float in NEAR:
		for k: int in 16:
			var ang: float = TAU * float(k) / 16.0
			# Camera side (+X/+Z) first: the obstacle stays in front of the heroine on screen.
			var p: Vector2 = c + Vector2(cos(ang + PI * 0.25), sin(ang + PI * 0.25)) * (r + d)
			if bool(_mode.call(&"is_walkable", p.x, p.y)):
				return p
	return Vector2.INF


func _run() -> void:
	await _play(30)
	var dn: Node = _mode.call(&"get_day_night")
	for stop: Array in _stops():
		var p: Vector2 = stop[1]
		for night: bool in [false, true]:
			dn.call(&"set_match_time", NIGHT_T if night else DAY_T)
			_player.global_position = Vector3(p.x, float(_mode.call(&"get_ground_height", p.x, p.y)), p.y)
			await _play(PLAY_FRAMES)
			await _shot("d119_%d_%s_%s" % [_seed, stop[0], "noite" if night else "dia"])
	print("TOUR done")
	get_tree().quit(0)


func _play(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
