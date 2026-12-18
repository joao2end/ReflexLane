extends Node
## Visual tour of D-155 (game cursor + click marker on the ground) in the real Kiting match, run
## hidden (D-022/D-128): shot.ps1 -Scene res://harness/scenes/d155_tour.tscn -Frames 260.
## Real mouse events (Input.parse_input_event, like the tests): the default cursor over the
## ground, the target cursor over an enemy, the move marker after a right click on the ground
## and the attack marker after a right click on the enemy. Movie Maker does not draw the system
## cursor, so each capture also gets a copy with the applied cursor texture drawn at the mouse
## (for checking only) and a 3x crop around it; plus a sheet of both cursor states.
## Saves PNGs to the user arg --out=<dir> (default res://../out/shots).

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {"level": "facil", "submode": "misto", "phase": 1, "player_pos": [0, 0, 0],
	"map_seed": 1001, "pickups": false, "enemies_passive": true,
	"enemies": [[4.5, 0, 1.5], {"pos": [-7, 0, -6], "type": "ranged"}]}
const CROP: int = 200
const ZOOM: int = 3
const SHEET_SCALE: int = 4

var _out: String = ProjectSettings.globalize_path("res://").path_join("../out/shots")
var _mode: Node
var _mouse: Vector2 = Vector2.ZERO


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_run.call_deferred()


func _run() -> void:
	await _frames(40)
	_sheet()
	var hero: Node3D = _mode.call(&"get_player")
	var enemy: Node3D = (_mode.call(&"get_enemies") as Array)[0]
	var ground: Vector3 = _ground(hero.global_position.x - 3.5, hero.global_position.z + 2.5)
	await _hover(ground)
	await _shot("d155_1_cursor_padrao")
	await _hover(enemy.global_position)
	await _shot("d155_2_cursor_alvo")
	await _click(ground, MOUSE_BUTTON_RIGHT)
	await _frames(2)
	await _shot("d155_3_marcador_mover")
	await _frames(40)
	await _hover(enemy.global_position)
	await _click(enemy.global_position, MOUSE_BUTTON_RIGHT)
	await _frames(2)
	await _shot("d155_4_marcador_ataque")
	print("TOUR done")
	get_tree().quit(0)


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, float(_mode.call(&"get_ground_height", x, z)), z)


## Window pixel of a world point: unproject gives the 1920x1080 content space (stretch
## canvas_items); parse_input_event and the captured image use the window pixels.
func _screen(p: Vector3) -> Vector2:
	var vp: Viewport = get_viewport()
	return vp.get_final_transform() * vp.get_camera_3d().unproject_position(p)


func _hover(p: Vector3) -> void:
	_mouse = _screen(p)
	var ev: InputEventMouseMotion = InputEventMouseMotion.new()
	ev.position = _mouse
	ev.global_position = _mouse
	Input.parse_input_event(ev)
	await _frames(3)


func _click(p: Vector3, button: MouseButton) -> void:
	_mouse = _screen(p)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = _mouse
		ev.global_position = _mouse
		Input.parse_input_event(ev)
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(_out.path_join(shot_name + ".png"))
	# Copy with the applied cursor drawn at the mouse (Movie Maker has no system cursor).
	var tex: Texture2D = GameCursor.get_applied_texture()
	if tex != null:
		var cur: Image = tex.get_image()
		cur.convert(Image.FORMAT_RGBA8)
		var hot: Vector2 = GameCursor.get_hotspot(GameCursor.get_applied_state(), GameCursor.get_applied_size())
		var at: Vector2i = Vector2i(_mouse - hot)
		img.blend_rect(cur, Rect2i(Vector2i.ZERO, cur.get_size()), at)
	img.save_png(_out.path_join(shot_name + "_com_cursor.png"))
	var r: Rect2i = Rect2i(Vector2i(_mouse) - Vector2i.ONE * (CROP / 2), Vector2i.ONE * CROP)
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop: Image = img.get_region(r)
	crop.resize(r.size.x * ZOOM, r.size.y * ZOOM, Image.INTERPOLATE_NEAREST)
	crop.save_png(_out.path_join(shot_name + "_zoom.png"))
	var f: Object = _mode.call(&"get_click_feedback")
	print("TOUR shot ", shot_name, " cursor=", GameCursor.get_applied_state(), " size=",
		GameCursor.get_applied_size(), " marker=", f.call(&"get_marker_kind"), " visible=",
		f.call(&"is_marker_visible"), " at=", f.call(&"get_marker_position"))


## Both cursor states at the 720p and 1080p sizes, 4x, over a dark and a light strip.
func _sheet() -> void:
	var sizes: Array[int] = [GameCursor.size_for_height(720), GameCursor.size_for_height(1080)]
	var cell: int = 64 * SHEET_SCALE
	var sheet: Image = Image.create_empty(cell * 4, cell * 2, false, Image.FORMAT_RGBA8)
	var p: ClickFeedbackParams = GameCursor.params()
	sheet.fill_rect(Rect2i(0, 0, cell * 4, cell), p.cor_sombra.lerp(p.cor_mover, 0.25))
	sheet.fill_rect(Rect2i(0, cell, cell * 4, cell), p.cor_contorno.lerp(p.cor_mover, 0.35))
	var col: int = 0
	for state: String in [GameCursor.STATE_DEFAULT, GameCursor.STATE_TARGET]:
		for s: int in sizes:
			var img: Image = GameCursor.get_texture(state, s).get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(s * SHEET_SCALE, s * SHEET_SCALE, Image.INTERPOLATE_NEAREST)
			for row: int in 2:
				sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(col * cell + 16, row * cell + 16))
			col += 1
	sheet.save_png(_out.path_join("d155_0_cursores.png"))
