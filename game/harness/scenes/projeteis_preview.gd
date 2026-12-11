extends Node
## Screenshot helper (D-073): projectiles in flight, trails and hit flashes.
##   .\scripts\shot.ps1 -Name proj_kiting -Scene res://harness/scenes/projeteis_preview.tscn -Frames 75
##   ... -ExtraArgs '--mode=wave'
## kiting: the heroine attacks (basic, Q-empowered, E) while two shooters fire at her.
## wave: both towers fire at minions in front of them.

const PROGRESS_FILE: String = "user://preview_progresso.json"
const ATTACK_EVERY: float = 0.35

var _mode: Node
var _kind: String = "kiting"
var _t: float = 0.0
var _next: float = 0.6
var _i: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			_kind = a.trim_prefix("--mode=")
	ProgressStore.set_default_path(PROGRESS_FILE)
	if _kind == "wave":
		_mode = Flow.build_mode("wave", "ouro", {"waves_enabled": false, "minions_ai": false, "hold_seconds": 999.0})
	else:
		_mode = Flow.build_mode("kiting", "ouro", {
			"player_pos": [0, 0, 0],
			"enemies": [[4.5, 0, 1.0], [-4.0, 0, -1.5], {"pos": [7.5, 0, -3.0], "type": "ranged"},
				{"pos": [-7.0, 0, 3.5], "type": "ranged"}],
		})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	if _kind == "wave":
		var towers: Array = _mode.call(&"get_towers") as Array
		var ally_t: Vector3 = (towers[0] as Node3D).global_position
		var enemy_t: Vector3 = (towers[1] as Node3D).global_position
		var dir: Vector3 = (enemy_t - ally_t).normalized()
		for i: int in 3:
			_mode.call(&"spawn_minion", "ally", enemy_t - dir * 4.0 + Vector3(0.0, 0.0, 0.7 * float(i - 1)))
			_mode.call(&"spawn_minion", "enemy", ally_t + dir * 4.0 + Vector3(0.0, 0.0, 0.7 * float(i - 1)))


func _process(delta: float) -> void:
	if _kind == "wave":
		return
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
