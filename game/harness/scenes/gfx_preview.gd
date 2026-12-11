extends Node
## Screenshot helper (D-063): a mode with the graphics options forced, never touching the
## player's user://graficos.cfg.
##   .\scripts\shot.ps1 -Name gfx_kiting_on -Scene res://harness/scenes/gfx_preview.tscn -ExtraArgs '--mode=kiting'
##   ... -ExtraArgs '--mode=reflexo','--gfx=off'
## --gfx=on|off sets all four options; --off=<key> turns one off. "reflexo" shows the
## arena preview (enemy warnings in flight). --run=<mul> (D-071): the heroine runs in a
## straight line at <mul> x her normal speed (1 = normal), to see the speed motion blur.
## --cast=w (D-069): after CAST_DELAY_FRAMES the heroine walks and uses W (Current fx + HUD).

const GFX_FILE: String = "user://preview_graficos.cfg"
const PROGRESS_FILE: String = "user://preview_progresso.json"
const ARENA_PREVIEW: String = "res://harness/scenes/arena_preview.tscn"
const CAST_DELAY_FRAMES: int = 20
const CAST_RETRY_FRAMES: int = 120
const CAST_WALK: Vector3 = Vector3(6.0, 0.0, 2.0)


func _ready() -> void:
	var mode: String = "kiting"
	var all_on: bool = true
	var off: Array[String] = []
	var run: float = 0.0
	var cast: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.trim_prefix("--mode=")
		elif a == "--gfx=off":
			all_on = false
		elif a.begins_with("--cast="):
			cast = a.trim_prefix("--cast=")
		elif a.begins_with("--off="):
			off.append(a.trim_prefix("--off="))
		elif a.begins_with("--run="):
			run = a.trim_prefix("--run=").to_float()
	GraphicsSettings.set_default_path(GFX_FILE)
	var g: GraphicsSettings = GraphicsSettings.shared()
	for k: String in GraphicsSettings.KEYS:
		g.set_enabled(k, all_on and not off.has(k))
	print("GFX_PREVIEW ", mode, " ", g.get_all())
	ProgressStore.set_default_path(PROGRESS_FILE)
	if mode == "reflexo":
		add_child((load(ARENA_PREVIEW) as PackedScene).instantiate())
		return
	var node: Node = Flow.build_mode(mode, "ouro")
	node.set(&"auto_navigate", false)
	add_child(node)
	if cast == "w":
		_cast_w_later(node)
	if run > 0.0 and node.has_method(&"get_player"):
		_run(node.call(&"get_player") as Player, run)


## Speeds the heroine up by `mul` (like a speed card) and sends her far to the right.
func _run(hero: Player, mul: float) -> void:
	if hero == null:
		return
	if not is_equal_approx(mul, 1.0):
		var aug: Augment = Augment.new()
		aug.effects = [{"stat": "move_speed", "op": Augment.OP_MUL, "value": mul}]
		hero.apply_augment(aug)
	hero.command_move(hero.global_position + Vector3(1000.0, 0.0, -1000.0))


func _cast_w_later(node: Node) -> void:
	for i: int in CAST_DELAY_FRAMES:
		await get_tree().physics_frame
	var p: Player = node.call(&"get_player") as Player
	if p == null:
		return
	# The mode may hold the player inactive or restart the phase (which resets W): keep
	# walking and re-casting W whenever it is off and ready.
	for i: int in CAST_RETRY_FRAMES:
		if not p.is_w_active() and p.cooldown_remaining("w") <= 0.0:
			p.command_move(p.global_position + CAST_WALK)
			p.cast_w()
		await get_tree().physics_frame
