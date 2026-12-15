extends Node
## Screenshot helper (D-101/D-103): the Kiting map with its decoration (Decoracao3D).
##   .\scripts\shot.ps1 -Name deco_clareira -Scene res://harness/scenes/decoracao_preview.tscn -Frames 30
##   .\scripts\shot.ps1 -Name deco_canto -Scene res://harness/scenes/decoracao_preview.tscn -Frames 30 -ExtraArgs '--pos=-28,-28'
## --pos=x,z puts the heroine there (default: the clearing); --nofog hides the fog of war
## (to look at the whole decoration). D-103: nature only in the Kiting (planters inside the map).
## D-115: --seed=n fixes the world (map_seed); the two enemies stand near the heroine.
## D-117: --time=s puts the day/night clock at match time s (D-125); --walk=x,z makes her walk
## there (playing over the relief).

const ARG_POS: String = "--pos="
const ARG_SEED: String = "--seed="
const ARG_NOFOG: String = "--nofog"
const ARG_TIME: String = "--time="
const ARG_WALK: String = "--walk="
const ENEMIES: Array = [[-6, 0, -5], [5, 0, -7]]


func _ready() -> void:
	var pos: Array = [0.0, 0.0, 0.0]
	var cfg: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(ARG_POS):
			var xz: PackedStringArray = a.substr(ARG_POS.length()).split(",")
			if xz.size() == 2:
				pos = [float(xz[0]), 0.0, float(xz[1])]
		elif a.begins_with(ARG_SEED):
			cfg["map_seed"] = int(a.substr(ARG_SEED.length()))
	var enemies: Array = []
	for e: Array in ENEMIES:
		enemies.append([float(pos[0]) + float(e[0]), 0.0, float(pos[2]) + float(e[2])])
	cfg.merge({"player_pos": pos, "enemies": enemies, "enemies_passive": true})
	var mode: Node = Flow.build_mode("kiting", "facil", cfg)
	mode.set(&"auto_navigate", false)
	add_child(mode)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(ARG_TIME) and mode.has_method(&"get_day_night"):
			var dn: Node = mode.call(&"get_day_night") as Node
			if dn != null:
				dn.call(&"set_match_time", float(a.substr(ARG_TIME.length())))
		elif a.begins_with(ARG_WALK):
			var w: PackedStringArray = a.substr(ARG_WALK.length()).split(",")
			if w.size() == 2:
				var p: Node3D = mode.call(&"get_player") as Node3D
				p.call_deferred(&"command_move", Vector3(float(w[0]), 0.0, float(w[1])))
	if OS.get_cmdline_user_args().has(ARG_NOFOG):
		var fog: Node = mode.call(&"get_fog") as Node
		if fog != null:
			fog.queue_free()
