extends Node
## D-143 screenshot helper: an enemy next to the heroine takes a hit on frame --hit-frame
## (default 40) so the last captured frame shows the white flash.
##   .\scripts\shot.ps1 -Name d143_flash -Scene res://harness/scenes/d143_preview.tscn -Frames 42

const PROGRESS_FILE: String = "user://preview_progresso.json"
const CAMERA_OFFSET: Vector3 = Vector3(3.2, 2.6, 4.2)

var _mode: Node
var _cam: Camera3D
var _frame: int = 0
var _hit_frame: int = 40


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--hit-frame="):
			_hit_frame = int(a.trim_prefix("--hit-frame="))
	ProgressStore.set_default_path(PROGRESS_FILE)
	_mode = Flow.build_mode("kiting", "medio", {
		"player_pos": [0, 0, 0], "enemies": [[1.8, 0, 0.8]], "enemies_passive": true, "pickups": false,
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	add_child(_cam)
	_cam.make_current()


func _process(_delta: float) -> void:
	_frame += 1
	var p: Node3D = _mode.call(&"get_player") as Node3D
	if p == null:
		return
	p.call(&"grant_invulnerability", 999.0)
	var enemies: Array = _mode.call(&"get_enemies") as Array
	if _frame == _hit_frame and not enemies.is_empty():
		var e: Node = enemies[0] as Node
		e.set("max_hp", 1.0e9)
		e.set("hp", 1.0e9)
		e.call(&"take_damage", 1.0, true)
	var at: Vector3 = p.global_position + Vector3(0.0, 0.9, 0.0)
	_cam.global_position = at + CAMERA_OFFSET
	_cam.look_at(at)
