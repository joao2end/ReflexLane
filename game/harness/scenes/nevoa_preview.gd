extends Node
## Screenshot helper (D-078): the fog of war penumbra and its soft edge.
##   .\scripts\shot.ps1 -Name nevoa_kiting -Scene res://harness/scenes/nevoa_preview.tscn -Frames 45
##   .\scripts\shot.ps1 -Name nevoa_reflexo -Scene res://harness/scenes/nevoa_preview.tscn -Frames 45 -ExtraArgs '--case=reflexo'
## kiting: heroine in the clearing, enemies inside and outside the sight.
## reflexo: heroine in a corner, every hazard fired far away (in the penumbra) so their
## warnings show above the fog.

const PROGRESS_FILE: String = "user://preview_progresso.json"
const FIRE_EVERY: float = 0.5
const HERO: Vector3 = Vector3(-9.0, 0.0, -9.0)
const FAR_FROM: Vector3 = Vector3(17.0, 0.0, 17.0)
## Targets of the far hazards (beyond the sight radius + the edge ramp).
const FAR_TARGETS: Array[Vector3] = [Vector3(6.0, 0.0, 6.0), Vector3(9.0, 0.0, 2.0),
	Vector3(2.0, 0.0, 10.0), Vector3(10.0, 0.0, 10.0)]

var _case: String = "kiting"
var _mode: Node
var _t: float = 0.0
var _next: float = 0.3
var _i: int = 0


func _ready() -> void:
	ProgressStore.set_default_path(PROGRESS_FILE)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			_case = a.trim_prefix("--case=")
	if _case == "reflexo":
		_mode = Flow.build_mode("reflexo", "ouro", {"spawn": "manual", "augments": "off",
			"max_hits": 999, "player_pos": [HERO.x, HERO.y, HERO.z]})
	else:
		_mode = Flow.build_mode("kiting", "ouro", {
			"player_pos": [0, 0, 0], "enemies_passive": true,
			"enemies": [[5.0, 0, 3.0], [-16.0, 0, 4.0], {"pos": [10.0, 0, -12.0], "type": "ranged"},
				{"pos": [3.0, 0, -9.0], "type": "ranged"}],
		})
	_mode.set(&"auto_navigate", false)
	add_child(_mode)


func _process(delta: float) -> void:
	if _case != "reflexo":
		return
	_t += delta
	if _t < _next:
		return
	_next += FIRE_EVERY
	var type: String = ReflexoSkill.TYPES[_i % ReflexoSkill.TYPES.size()]
	_mode.call(&"fire_skill", type, FAR_FROM, FAR_TARGETS[_i % FAR_TARGETS.size()])
	_i += 1
