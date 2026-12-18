extends Node
## Visual check of D-134 in the real Kiting mode (run hidden, D-022/D-128): the honest bot plays
## phase 1 of the Misto (heroine invulnerable, so the tour never restarts), and the tour saves the
## boss coming in (the "Chefe!" warning), the fight with the boss bar at the top and a close look
## at the boss (bigger model, crown and ring) next to the heroine. PNGs go to user arg --out=<dir>.
##   .\scripts\shot.ps1 -Name d134 -Scene res://harness/scenes/d134_tour.tscn -Frames 3000

const PROGRESS_FILE: String = "user://preview_progresso.json"
const BOT_REACTION_MS: float = 200.0
const BOT_ACCURACY: float = 1.0
const BOT_SEED: int = 1
const NEAR_M: float = 7.0

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _bot: KitingBot
var _bot_on: bool = false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	ProgressStore.set_default_path(PROGRESS_FILE)
	_mode = Flow.build_mode("kiting", "medio", {"pickups": false, "day_night_start": 30.0})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	_run.call_deferred()


func _physics_process(delta: float) -> void:
	if _bot_on and _bot != null:
		_bot.step(delta)


func _run() -> void:
	await _frames(30)
	var p: Node3D = _mode.call(&"get_player") as Node3D
	p.call(&"grant_invulnerability", 1.0e6)
	_bot = KitingBot.new(BOT_REACTION_MS, BOT_ACCURACY, BOT_SEED)
	_bot.attach(_mode)
	_bot_on = true
	await _until(func() -> bool: return _mode.call(&"get_boss") != null, 60 * 120)
	var boss: Node3D = _mode.call(&"get_boss") as Node3D
	if boss == null:
		print("TOUR no boss")
		get_tree().quit()
		return
	await _frames(3)
	await _shot("d134_1_chefe_chega_aviso")
	# Let the bot keep fighting until the boss is near her, in sight.
	await _until(func() -> bool:
		return boss.visible and boss.global_position.distance_to(p.global_position) < NEAR_M, 60 * 30)
	await _until(func() -> bool: return float(boss.get("hp")) < float(boss.get("max_hp")) * 0.8, 60 * 20)
	await _shot("d134_2_luta_barra_no_topo")
	# Close look: freeze the fight, camera near the boss.
	_bot_on = false
	boss.set("passive", true)
	p.call(&"stop")
	await _frames(20)
	var close: Camera3D = Camera3D.new()
	close.fov = 50.0
	add_child(close)
	var mid: Vector3 = (boss.global_position + p.global_position) * 0.5
	var side: Vector3 = (boss.global_position - p.global_position).cross(Vector3.UP).normalized()
	close.global_position = mid + side * 7.0 + Vector3(0.0, 4.0, 0.0)
	close.look_at(mid + Vector3(0.0, 1.4, 0.0))
	close.make_current()
	await _frames(10)
	await _shot("d134_3_chefe_maior_com_marca")
	print("TOUR done")
	get_tree().quit()


func _until(cond: Callable, frames: int) -> void:
	for i: int in frames:
		if bool(cond.call()):
			return
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
