extends Node
## Visual tour of D-122 in the real game (run hidden, see scripts): menu with the live
## background, Jogar, loading screen, a bit of the match (the heroine moves and attacks),
## pause, "Sair do jogo?" in the pause, back to the menu and its "Sair do jogo?" dialog.
## Saves a PNG of each step to user arg --out=<dir> (default res://../out/shots). The quit
## hook is replaced, so nothing closes the game but the tour itself.

const MENU_FRAMES: int = 90
const MATCH_FRAMES: int = 150
const SETTLE_FRAMES: int = 20

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	Flow.quit_hook = func() -> void: print("TOUR quit requested (hooked)")
	_run.call_deferred()


func _run() -> void:
	var tree: SceneTree = get_tree()
	var menu: Node = Flow.build_menu()
	tree.root.add_child(menu)
	tree.current_scene = menu
	await _frames(MENU_FRAMES)
	await _shot("d128_1_menu")
	menu.call(&"start")
	var saw_loading: bool = false
	var t0: int = Time.get_ticks_msec()
	var worst: float = 0.0
	var prev: int = Time.get_ticks_usec()
	while true:
		await tree.process_frame
		var now: int = Time.get_ticks_usec()
		var cur: Node = tree.current_scene
		if cur != null and cur.scene_file_path == Flow.LOADING_SCENE:
			var ms: float = float(now - prev) / 1000.0
			worst = maxf(worst, ms)
			if ms > 33.0:
				print("TOUR slow loading frame ms ", ms, " at ", cur.call(&"get_progress"))
			if not saw_loading and float(cur.call(&"get_progress")) >= 0.3:
				saw_loading = true
				await _shot("d128_2_carregamento")
				now = Time.get_ticks_usec()  # the shot's read-back frame does not count
		elif cur != null and cur.has_method(&"get_player"):
			break
		prev = now
		if Time.get_ticks_msec() - t0 > 30000:
			print("TOUR loading timeout")
			tree.quit(1)
			return
	print("TOUR loading ms ", Time.get_ticks_msec() - t0, " worst frame ms ", worst, " shot ", saw_loading)
	var mode: Node = tree.current_scene
	await _frames(SETTLE_FRAMES)
	var player: Node3D = mode.call(&"get_player") as Node3D
	var pts: Array[Vector3] = [Vector3(4, 0, 2), Vector3(-3, 0, 4), Vector3(2, 0, -3)]
	for i: int in MATCH_FRAMES:
		if i % 50 == 0:
			player.call(&"command_attack_move", player.global_position + pts[int(i / 50.0) % pts.size()])
		await tree.process_frame
	await _shot("d128_3_partida")
	mode.call(&"pause")
	await _frames(SETTLE_FRAMES)
	await _shot("d128_4_pausa")
	var pm: Node = mode.call(&"get_pause_menu")
	pm.call(&"press_exit_game")
	await _frames(SETTLE_FRAMES)
	await _shot("d128_5_pausa_sair_do_jogo")
	pm.call(&"cancel_exit_game")
	pm.call(&"press_quit")
	await _frames(5)
	pm.call(&"confirm_quit")  # Sair para o menu
	await _frames(SETTLE_FRAMES * 3)
	var back: Node = tree.current_scene
	print("TOUR back to ", back.scene_file_path)
	if back.has_method(&"press_quit"):
		back.call(&"press_quit")
		await _frames(SETTLE_FRAMES)
		await _shot("d128_6_menu_sair")
		back.call(&"confirm_quit")
	print("TOUR done; real quit through Flow.request_quit")
	Flow.quit_hook = Callable()
	Flow.request_quit(self)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join(name + ".png")
	img.save_png(path)
	print("TOUR shot ", path)
