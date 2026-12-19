extends Node
## Visual tour of D-158 phase 3 (run hidden, D-022/D-128) in the real Kiting match: gold coins
## falling from the enemies she destroys, a paid chest with its price (short of gold and paying),
## the chest opening, one item of each rarity on the floor and the HUD with the gold and the items.
## PNGs go to --out=<dir> (default res://../out/shots).
##   .\scripts\shot.ps1 -Name d158f3 -Scene res://harness/scenes/d158_loot_tour.tscn -Frames 900

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PROGRESS_FILE: String = "user://preview_loot.json"
const ALL_ITEMS: Array = ["concha_vital", "botas_de_junco", "pedra_de_amolar", "seiva_de_salgueiro", "rede_de_pesca",
	"bolsa_de_couro", "olho_de_coral", "trevo_do_brejo", "corda_tensa", "bussola_de_cobre", "escama_reativa",
	"ampulheta_de_areia", "seixo_saltitante", "lasca_de_vidro_marinho", "veu_de_nevoa", "casco_de_tartaruga",
	"lagrima_da_lua", "tridente_partido", "coracao_do_rio", "concha_dourada"]
const SETUP: Dictionary = {"level": "medio", "submode": "misto", "phase": 1, "player_pos": [0, 0, 0],
	"map_seed": 1001, "enemies_passive": true, "pickups": false, "loot": true, "chest_count": 0,
	"item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0, "unlocked_items": ALL_ITEMS,
	"enemies": [[4, 0, 3], [-4, 0, 3], [3, 0, -4], [-5, 0, -2], [5, 0, -1], [40, 0, 40]]}
const KILLS: int = 5
const ONE_OF_EACH: Array = ["concha_vital", "olho_de_coral", "seixo_saltitante", "lagrima_da_lua"]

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


func _run() -> void:
	_player.grant_invulnerability(3600.0)
	await _frames(30)
	# 1: the enemies around her die by her hand and drop gold.
	var enemies: Array = (_mode.call(&"get_enemies") as Array).duplicate()
	for k: int in mini(KILLS, enemies.size()):
		(enemies[k] as Unit).take_damage(999999.0, true)
		await _frames(3)
	await _frames(12)
	print("TOUR coins ", _loot.get_coins().size())
	await _shot("d158f3_1_ouro_caindo")
	await _frames(150)
	print("TOUR gold ", _loot.get_gold())
	# 2: a paid chest next to her (short of gold, then paying) and one farther away.
	var at: Vector3 = _player.global_position
	var near: int = _loot.spawn_chest(at.x + 2.0, at.z - 0.6, false)
	_loot.spawn_chest(at.x - 4.5, at.z - 3.0, false)
	await _frames(10)
	await _shot("d158f3_2_bau_preco_sem_ouro")
	_loot.add_gold(40.0)
	await _frames(6)
	await _shot("d158f3_2b_bau_preco_paga")
	# 3: it opens.
	_loot.open_chest(near)
	await _frames(9)
	await _shot("d158f3_3_bau_abrindo")
	await _frames(40)
	await _shot("d158f3_3b_bau_aberto")
	# 4: one item of each rarity on the floor around her.
	var offs: Array[Vector2] = [Vector2(-2.2, 1.6), Vector2(-0.7, 2.4), Vector2(0.9, 2.4), Vector2(2.4, 1.6)]
	for i: int in ONE_OF_EACH.size():
		_loot.drop_passive(at.x + offs[i].x, at.z + offs[i].y, str(ONE_OF_EACH[i]))
	_loot.spawn_chest(at.x + 0.2, at.z - 2.6, true, "raro")
	await _frames(20)
	await _shot("d158f3_4_itens_raridades")
	# 5: the HUD with the gold and the items of the match.
	for id: String in ["pedra_de_amolar", "pedra_de_amolar", "botas_de_junco", "olho_de_coral", "trevo_do_brejo",
			"seixo_saltitante", "veu_de_nevoa", "lagrima_da_lua", "coracao_do_rio"]:
		_loot.add_item(id)
	_loot.add_gold(57.0)
	await _frames(10)
	await _shot("d158f3_5_hud_itens")
	print("TOUR done")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
