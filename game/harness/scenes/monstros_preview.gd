extends Node
## Screenshot helper (D-105): the Gosmento's goo and puddle, the Atordoador's telegraph and
## stunning bolt, and the E shield (water bubble) of the Kiting.
##   .\scripts\shot.ps1 -Name d105_gosma -Scene res://harness/scenes/monstros_preview.tscn -Frames 40 -ExtraArgs '--case=goo'
##   .\scripts\shot.ps1 -Name d105_atordoador -Scene res://harness/scenes/monstros_preview.tscn -Frames 40 -ExtraArgs '--case=stun'
##   .\scripts\shot.ps1 -Name d105_escudo -Scene res://harness/scenes/monstros_preview.tscn -Frames 40 -ExtraArgs '--case=shield'
## goo: a puddle by the heroine and a goo half way through its arc over its landing mark.
## stun: the Atordoador winding up (wide magenta line), a bolt in flight, the heroine stunned.
## shield: the bubble up while a fire shot and a stunning bolt hit it.

const PROGRESS_FILE: String = "user://preview_progresso.json"
const HERO: Vector3 = Vector3(0.0, 0.0, 0.0)

var _case: String = "goo"
var _mode: Node
var _frame: int = 0


func _ready() -> void:
	ProgressStore.set_default_path(PROGRESS_FILE)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			_case = a.trim_prefix("--case=")
	var enemies: Array = [{"pos": [6.0, 0, -2.5], "type": "goo"}, {"pos": [-5.5, 0, -3.0], "type": "stunner"},
		{"pos": [4.0, 0, 4.5], "type": "ranged"}, [-4.0, 0, 4.0]]
	_mode = Flow.build_mode("kiting", "medio", {
		"player_pos": [HERO.x, HERO.y, HERO.z], "enemies_passive": true, "enemies": enemies, "pickups": false,
	})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)


func _physics_process(_delta: float) -> void:
	_frame += 1
	var p: Player = _mode.call(&"get_player") as Player
	if _frame == 2:
		p.grant_invulnerability(1.0e6)
	match _case:
		"goo":
			if _frame == 2:
				_mode.call(&"spawn_puddle", Vector3(1.6, 0, 1.2), 30.0, "Enemy0")
			if _frame == 50:
				_mode.call(&"fire_goo", Vector3(6.0, 0, -2.5), Vector3(-1.5, 0, -1.8), "Enemy0")
		"stun":
			if _frame == 2:
				_telegraph("stunner", true)
			if _frame == 62:
				_mode.call(&"fire_stun", Vector3(-5.5, 0, -3.0), Vector3(1.0, 0, 3.0), "Enemy1")
			if _frame == 40:
				p.apply_stun(5.0)
		"shield":
			if _frame == 60:
				p.cast_e()
			if _frame == 64:
				_mode.call(&"fire_stun", Vector3(-4.0, 0, -2.5), HERO, "Enemy1")
				_mode.call(&"spawn_puddle", Vector3(2.2, 0, 1.0), 30.0, "Enemy0")


## Shows the telegraph line of the first enemy of `type` aimed at the heroine (preview only).
func _telegraph(type: String, on: bool) -> void:
	for e: Variant in _mode.call(&"get_enemies") as Array:
		var n: Node3D = e as Node3D
		if str(n.get("enemy_type")) != type:
			continue
		var tel: Node3D = n.get_node_or_null(^"Telegraph") as Node3D
		if tel != null:
			tel.visible = on
			var to: Vector3 = HERO - n.global_position
			tel.rotation.y = atan2(to.x, to.z)
		return
