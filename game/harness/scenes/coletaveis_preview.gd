extends Node
## Screenshot helper (D-093): collectible weapons/buffs on the Kiting map and their HUD.
##   .\scripts\shot.ps1 -Name coletaveis_mapa -Scene res://harness/scenes/coletaveis_preview.tscn -Frames 45
##   .\scripts\shot.ps1 -Name coletaveis_hud -Scene res://harness/scenes/coletaveis_preview.tscn -Frames 45 -ExtraArgs '--case=hud'
## mapa: heroine between three items in the west of the map (others hidden by the fog).
## hud: same view with the Canhao da Mare equipped and two buffs running.
## arma (D-120): the heroine holding the Arco Longo near the augment models.
##   .\scripts\shot.ps1 -Name d120_arma_e_itens -Scene res://harness/scenes/coletaveis_preview.tscn -Frames 45 -ExtraArgs '--case=arma'


const PROGRESS_FILE: String = "user://preview_progresso.json"
const HERO: Vector3 = Vector3(-21.0, 0.0, -7.0)

var _case: String = "mapa"
var _mode: Node


func _ready() -> void:
	ProgressStore.set_default_path(PROGRESS_FILE)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			_case = a.trim_prefix("--case=")
	_mode = Flow.build_mode("kiting", "ouro", {
		"player_pos": [HERO.x, HERO.y, HERO.z], "enemies_passive": true,
		"enemies": [[-14.0, 0, -2.0]],
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	if _case == "hud":
		var set: PickupSet = PickupSet.get_default()
		var p: Player = _mode.call(&"get_player") as Player
		p.equip_weapon(set.get_item("canhao_mare"))
		p.start_buff(set.get_item("velocidade"), 20.0)
		p.start_buff(set.get_item("ataque"), 9.0)
	elif _case == "arma":
		var p2: Player = _mode.call(&"get_player") as Player
		p2.equip_weapon(PickupSet.get_default().get_item("arco_longo"))
