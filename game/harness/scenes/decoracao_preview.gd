extends Node
## Screenshot helper (D-101/D-103): the Kiting map with its decoration (Decoracao3D).
##   .\scripts\shot.ps1 -Name deco_clareira -Scene res://harness/scenes/decoracao_preview.tscn -Frames 30
##   .\scripts\shot.ps1 -Name deco_canto -Scene res://harness/scenes/decoracao_preview.tscn -Frames 30 -ExtraArgs '--pos=-28,-28'
## --pos=x,z puts the heroine there (default: the clearing); --nofog hides the fog of war
## (to look at the whole decoration). D-103: nature only in the Kiting (planters inside the map).

const ARG_POS: String = "--pos="
const ARG_NOFOG: String = "--nofog"
const ENEMIES: Array = [[-6, 0, -5], [5, 0, -7]]


func _ready() -> void:
	var pos: Array = [0.0, 0.0, 0.0]
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(ARG_POS):
			var xz: PackedStringArray = a.substr(ARG_POS.length()).split(",")
			if xz.size() == 2:
				pos = [float(xz[0]), 0.0, float(xz[1])]
	var mode: Node = Flow.build_mode("kiting", "bronze", {
		"player_pos": pos, "enemies": ENEMIES, "enemies_passive": true,
	})
	mode.set(&"auto_navigate", false)
	add_child(mode)
	if OS.get_cmdline_user_args().has(ARG_NOFOG):
		var fog: Node = mode.call(&"get_fog") as Node
		if fog != null:
			fog.queue_free()
