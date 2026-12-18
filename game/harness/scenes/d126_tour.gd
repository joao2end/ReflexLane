extends Node
## Visual check of D-126 in the real Kiting mode (run hidden, D-022/D-128): for every weapon the
## game can equip today the heroine fires at a passive enemy; saves the shot leaving the tip of
## the weapon, in flight and its impact, from a close camera, plus one view from the game
## camera. PNGs go to user arg --out=<dir> (default res://../out/shots).
##   .\scripts\shot.ps1 -Name d126 -Scene res://harness/scenes/d126_tour.tscn -Frames 2000

const WEAPONS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare"]
const PICKUPS: String = "res://data/coletaveis_kiting.tres"
const PROGRESS_FILE: String = "user://preview_progresso.json"
const TARGET: Vector3 = Vector3(6.0, 0.0, 0.0)

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _landed: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	ProgressStore.set_default_path(PROGRESS_FILE)
	_mode = Flow.build_mode("kiting", "medio", {"player_pos": [0, 0, 0],
		"enemies": [[TARGET.x, 0, TARGET.z]], "enemies_passive": true, "pickups": false})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	_run.call_deferred()


func _run() -> void:
	await _frames(40)
	var p: Node3D = _mode.call(&"get_player") as Node3D
	p.call(&"grant_invulnerability", 999.0)
	var e: Node3D = (_mode.call(&"get_enemies") as Array)[0] as Node3D
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	p.connect(&"attack_landed", func(_t: Node3D) -> void: _landed += 1)
	var game_cam: Camera3D = get_viewport().get_camera_3d()
	var close: Camera3D = Camera3D.new()
	close.fov = 50.0
	add_child(close)
	close.global_position = Vector3(2.4, 2.6, 5.4)
	close.look_at(Vector3(3.0, 1.2, 0.0))
	for id: String in WEAPONS:
		_equip(p, id)
		p.call(&"stop")
		await _frames(30)
		close.make_current()
		var before: int = _landed
		var fx: Object = p.call(&"get_fx")
		p.call(&"command_attack", e)
		await _until(func() -> bool: return int(fx.call(&"active_shots")) > 0, 60)
		await _shot("d126_%s_1_saida" % id)
		await _frames(1)
		await _shot("d126_%s_2_voo" % id)
		await _until(func() -> bool: return _landed > before, 120)
		await _frames(2)
		await _shot("d126_%s_3_impacto" % id)
		p.call(&"stop")
		if game_cam != null:
			game_cam.make_current()
			p.call(&"command_attack", e)
			await _until(func() -> bool: return int(fx.call(&"active_shots")) > 0, 60)
			await _frames(3)
			await _shot("d126_%s_4_camera_do_jogo" % id)
			p.call(&"stop")
		await _frames(40)
	print("TOUR done")
	get_tree().quit()


func _equip(p: Node, id: String) -> void:
	if id == "jato_agua":
		p.call(&"equip_weapon", null)
		return
	for v: Variant in (load(PICKUPS) as Resource).get("items") as Array:
		var it: Resource = v as Resource
		if it != null and str(it.get("id")) == id:
			p.call(&"equip_weapon", it)
			return
	print("TOUR no item ", id)


func _until(cond: Callable, frames: int) -> void:
	for i: int in frames:
		if bool(cond.call()):
			return
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
