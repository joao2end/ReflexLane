extends Node
## Headless view (autoload "HeadlessView").
## The project scales the UI with the window (stretch canvas_items, base 1920x1080).
## Headless runs have a fixed 64x64 dummy window, so that stretch would map 1 window
## pixel to 30 logical units and mouse events sent by tests (in viewport coordinates,
## from Camera3D.unproject_position) would land far away. Headless only, this keeps
## the stretch mode and base size but sets content_scale_factor so the root window
## maps 1:1 again (same behavior as before the stretch). Real windows are untouched.


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		return
	var root: Window = get_tree().root
	var win: Vector2 = Vector2(root.size)
	var base: Vector2 = Vector2(root.content_scale_size)
	if win.x <= 0.0 or win.y <= 0.0 or base.x <= 0.0 or base.y <= 0.0:
		return
	root.content_scale_factor = 1.0 / minf(win.x / base.x, win.y / base.y)
