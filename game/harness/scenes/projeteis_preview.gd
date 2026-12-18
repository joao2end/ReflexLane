extends Node
## Screenshot helper (D-073): projectiles in flight, trails and hit flashes.
##   .\scripts\shot.ps1 -Name proj_kiting -Scene res://harness/scenes/projeteis_preview.tscn -Frames 75
## kiting: the heroine attacks (basic, Q-empowered, E) while two shooters fire at her.

const PROGRESS_FILE: String = "user://preview_progresso.json"
const ATTACK_EVERY: float = 0.35

var _mode: Node
var _t: float = 0.0
var _next: float = 0.6
var _i: int = 0


func _ready() -> void:
	ProgressStore.set_default_path(PROGRESS_FILE)
	_mode = Flow.build_mode("kiting", "medio", {
		"player_pos": [0, 0, 0],
		"enemies": [[4.5, 0, 1.0], [-4.0, 0, -1.5], {"pos": [7.5, 0, -3.0], "type": "ranged"},
			{"pos": [-7.0, 0, 3.5], "type": "ranged"}],
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)


func _process(delta: float) -> void:
	_t += delta
	if _t < _next:
		return
	_next += ATTACK_EVERY
	var p: Node3D = _mode.call(&"get_player") as Node3D
	var enemies: Array = _mode.call(&"get_enemies") as Array
	if enemies.is_empty():
		return
	var e: Node3D = enemies[_i % mini(2, enemies.size())] as Node3D
	match _i % 4:
		1:
			p.call(&"cast_q", p.global_position + Vector3(0.0, 0.0, 1.0))
			p.call(&"command_attack", e)
		2:
			p.call(&"cast_e", e)
		_:
			p.call(&"command_attack", e)
	_i += 1
