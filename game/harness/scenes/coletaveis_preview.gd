extends Node
## Screenshot helper (D-093): collectible weapons/buffs on the Kiting map and their HUD.
##   .\scripts\shot.ps1 -Name coletaveis_mapa -Scene res://harness/scenes/coletaveis_preview.tscn -Frames 45
##   .\scripts\shot.ps1 -Name coletaveis_hud -Scene res://harness/scenes/coletaveis_preview.tscn -Frames 45 -ExtraArgs '--case=hud'
## mapa: heroine between three items in the west of the map (others hidden by the fog).
## hud: same view with the Canhao da Mare equipped and upgrade stacks (D-157).
## arma (D-120): the heroine holding the Arco Longo near the augment models.
##   .\scripts\shot.ps1 -Name d120_arma_e_itens -Scene res://harness/scenes/coletaveis_preview.tscn -Frames 45 -ExtraArgs '--case=arma'


const PROGRESS_FILE: String = "user://preview_progresso.json"
const HERO: Vector3 = Vector3(-21.0, 0.0, -7.0)
const CLOSE_UP_SIZE: float = 9.0

var _case: String = "mapa"
var _mode: Node


func _ready() -> void:
	ProgressStore.set_default_path(PROGRESS_FILE)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			_case = a.trim_prefix("--case=")
	_mode = Flow.build_mode("kiting", "medio", {
		"player_pos": [HERO.x, HERO.y, HERO.z], "enemies_passive": true,
		"enemies": [[-14.0, 0, -2.0]],
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	_drop_items()
	if _case == "hud":
		var set: PickupSet = PickupSet.get_default()
		var p: Player = _mode.call(&"get_player") as Player
		p.equip_weapon(set.get_item("canhao_mare"))
		p.add_upgrade(set.get_item("velocidade"))
		p.add_upgrade(set.get_item("velocidade"))
		p.add_upgrade(set.get_item("ataque"))
	elif _case == "arma":
		var p2: Player = _mode.call(&"get_player") as Player
		p2.equip_weapon(PickupSet.get_default().get_item("arco_longo"))
		_close_up.call_deferred(p2)


## D-133: nothing lies on the map by itself; the preview drops the 3 buffs around her.
func _drop_items() -> void:
	var pk: KitingPickups = _mode.call(&"get_pickups") as KitingPickups
	if pk == null:
		return
	var k: int = 0
	for id: String in ["velocidade", "recarga", "ataque"]:
		var a: float = TAU * float(k) / 3.0 + 0.4
		k += 1
		pk.drop_item(id, HERO.x + cos(a) * 5.0, HERO.z + sin(a) * 5.0)


## D-120 close-up: the heroine 2.2 m from the velocidade potion, camera zoomed in.
func _close_up(p: Player) -> void:
	for i: int in 3:
		await get_tree().physics_frame
	var pk: KitingPickups = _mode.call(&"get_pickups") as KitingPickups
	for i: int in pk.get_count():
		if pk.get_item_id(i) == "velocidade":
			var q: Vector3 = pk.get_point(i)
			p.global_position = q + Vector3(2.2, 0.0, 0.6)
			p.reset_physics_interpolation()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		cam.size = CLOSE_UP_SIZE
