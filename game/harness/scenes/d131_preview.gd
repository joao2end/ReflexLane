extends Node
## Screenshot helper (D-131): enemies shooting without path lines, the heroine idle without the
## range ring, and the A armed with the ring.
##   .\scripts\shot.ps1 -Name d131_tiros -Scene res://harness/scenes/d131_preview.tscn -Frames 70 -ExtraArgs '--case=shoot'
##   ... -ExtraArgs '--case=idle'   /   '--case=armed'

const PROGRESS_FILE: String = "user://preview_progresso.json"

var _case: String = "shoot"
var _mode: Node
var _frame: int = 0


func _ready() -> void:
	ProgressStore.set_default_path(PROGRESS_FILE)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			_case = a.trim_prefix("--case=")
	var enemies: Array = []
	if _case == "shoot":
		enemies = [{"pos": [5.0, 0, -2.0], "type": "ranged"}, {"pos": [-5.0, 0, -2.5], "type": "stunner"},
			{"pos": [1.0, 0, 5.5], "type": "goo"}]
	_mode = Flow.build_mode("kiting", "medio", {
		"player_pos": [0.0, 0.0, 0.0], "enemies_passive": _case != "shoot", "enemies": enemies, "pickups": false,
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)


func _physics_process(_delta: float) -> void:
	_frame += 1
	var p: Player = _mode.call(&"get_player") as Player
	if _frame == 2:
		p.grant_invulnerability(1.0e6)
	if _case == "armed" and _frame == 10:
		var ev: InputEventAction = InputEventAction.new()
		ev.action = &"attack_move"
		ev.pressed = true
		Input.parse_input_event(ev)
