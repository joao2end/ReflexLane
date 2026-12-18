extends Node
## Screenshot helper (D-072): detailed animations seen up close in Kiting.
##   .\scripts\shot.ps1 -Name anim_attack -Scene res://harness/scenes/animacoes_preview.tscn -Frames 50 -ExtraArgs '--case=attack'
## Cases (--case=): attack (heroine recoil after her shot + Imp windup), hit (damage
## reaction on a chasing Imp and on the heroine), death (Imp body mid-death, bars hidden),
## dust (heroine running with W: ability glow), rastro (D-132: running trail only),
## d142 (GPU particles: Q/E/W/R splashes and mist, projectile impact dust, then running steps). --far keeps the mode camera.

const PROGRESS_FILE: String = "user://preview_progresso.json"
const CAMERA_OFFSET: Vector3 = Vector3(3.2, 2.6, 4.2)

var _mode: Node
var _case: String = "attack"
var _far: bool = false
var _start: float = 0.0
var _t: float = 0.0
var _step: int = 0
var _cam: Camera3D


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			_case = a.trim_prefix("--case=")
		elif a.begins_with("--start="):
			_start = float(a.trim_prefix("--start="))
		elif a == "--far":
			_far = true
	ProgressStore.set_default_path(PROGRESS_FILE)
	var enemies: Array = [[1.5, 0, 0.6]]
	match _case:
		"hit":
			enemies = [[5.0, 0, 1.5], [1.4, 0, -0.6]]
		"death":
			enemies = [[1.8, 0, 0.8], [-6.0, 0, -6.0]]
		"dust", "rastro":
			enemies = [[-12.0, 0, -12.0]]
		"d142":
			enemies = [[4.5, 0, 0.5]]
	_mode = Flow.build_mode("kiting", "medio", {
		"player_pos": [0, 0, 0], "enemies": enemies, "enemies_passive": _case == "death" or _case == "dust" or _case == "rastro" or _case == "d142",
		"day_night_start": _start,
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)
	if not _far:
		_cam = Camera3D.new()
		_cam.fov = 45.0
		add_child(_cam)
		_cam.make_current()


func _process(delta: float) -> void:
	_t += delta
	var p: Node3D = _mode.call(&"get_player") as Node3D
	if p == null:
		return
	p.call(&"grant_invulnerability", 999.0)
	var enemies: Array = _mode.call(&"get_enemies") as Array
	match _case:
		"attack":
			if _step == 0 and _t > 0.8 and not enemies.is_empty():
				var e: Node3D = enemies[0] as Node3D
				e.set("max_hp", 1.0e9)
				e.set("hp", 1.0e9)
				p.call(&"command_attack", e)
				_step = 1
		"hit":
			if _t > 0.5 and _t - float(_step) * 0.4 > 0.5 and not enemies.is_empty():
				for e: Variant in enemies:
					(e as Node).call(&"take_damage", 1.0, true)
				_step += 1
		"death":
			if _step == 0 and _t > 0.6 and not enemies.is_empty():
				(enemies[0] as Node).call(&"take_damage", 1.0e9, true)
				_step = 1
		"d142":
			_d142(p, enemies)
		"dust", "rastro":
			if _step == 0 and _t > 0.4:
				p.call(&"command_move", Vector3(14.0, 0.0, 6.0))
				if _case == "dust":
					p.call(&"cast_w")
				_step = 1
	if _cam != null:
		var at: Vector3 = p.global_position + Vector3(0.0, 0.9, 0.0)
		_cam.global_position = at + CAMERA_OFFSET
		_cam.look_at(at)


## D-142: Q, E, W, R at 0.3 s, then a shot at the Imp, then running (steps).
func _d142(p: Node3D, enemies: Array) -> void:
	if _step == 0 and _t > 0.3:
		p.call(&"cast_e")
		p.call(&"cast_r")
		p.call(&"cast_w")
		_step = 1
	elif _step == 1 and _t > 0.5 and not enemies.is_empty():
		var e: Node3D = enemies[0] as Node3D
		e.set("max_hp", 1.0e9)
		e.set("hp", 1.0e9)
		p.call(&"cast_q", Vector3(0.0, 0.0, 1.5))
		p.call(&"command_attack", e)
		_step = 2
	elif _step == 2 and _t > 2.2:
		p.call(&"command_move", Vector3(-14.0, 0.0, -6.0))
		_step = 3
