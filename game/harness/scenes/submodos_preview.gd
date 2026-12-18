extends Node
## Screenshot / perf helper (D-096): the Kiting submodes.
##   .\scripts\shot.ps1 -Name menu_range -Scene res://harness/scenes/submodos_preview.tscn -ExtraArgs '--case=menu_range'
##   .\scripts\shot.ps1 -Name menu_survivor -Scene res://harness/scenes/submodos_preview.tscn -ExtraArgs '--case=menu_survivor'
##   .\scripts\shot.ps1 -Name survivor -Scene res://harness/scenes/submodos_preview.tscn -Frames 300 -ExtraArgs '--case=survivor'
##   .\scripts\shot.ps1 -Name survivor_resultado -Scene res://harness/scenes/submodos_preview.tscn -ExtraArgs '--case=survivor_result'
##   .\scripts\perf.ps1 -Name kiting_survivor -Scene res://harness/scenes/perf_survivor.tscn -Seconds 15
## menu_<submode>: the menu with that submode picked. survivor: a Survivor match 4 min in,
## heroine invulnerable and still, enemies coming at her. survivor_stress (perf_survivor.tscn):
## the curve at its cap, heroine invulnerable running a loop. survivor_result: the result
## screen of a Survivor run over a saved record.

const PROGRESS_FILE: String = "user://preview_progresso.json"
const CASE_ARG: String = "--case="
const MENU_PREFIX: String = "menu_"
const SURVIVOR_START_S: float = 240.0
## Stress: start this far past the curve cap; the loop the heroine runs (m, s per leg).
const STRESS_PAST_CAP_S: float = 10.0
const LOOP_RADIUS: float = 9.0
const LOOP_POINTS: int = 6
const LEG_SECONDS: float = 1.5

## The case when no --case= is given (perf_survivor.tscn sets survivor_stress).
@export var default_case: String = "menu_misto"

var _case: String = ""
var _mode: Node
var _t: float = 0.0
var _leg: int = -1


func _ready() -> void:
	ProgressStore.set_default_path(PROGRESS_FILE)  # never touch the real save
	if FileAccess.file_exists(PROGRESS_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_FILE))
	_case = default_case
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(CASE_ARG):
			_case = a.trim_prefix(CASE_ARG)
	if _case.begins_with(MENU_PREFIX):
		var menu: Node = Flow.build_menu()
		menu.set(&"auto_navigate", false)
		add_child(menu)
		menu.call(&"select_submode", _case.trim_prefix(MENU_PREFIX))
	elif _case == "survivor" or _case == "survivor_stress":
		_mode = Flow.build_mode("kiting", "medio", {"submode": "survivor"})
		_mode.set(&"auto_navigate", false)
		add_child(_mode)
		(_mode.call(&"get_player") as Player).grant_invulnerability(1.0e6)
		var start: float = SURVIVOR_START_S
		if _case == "survivor_stress":
			var times: PackedFloat32Array = SurvivorParams.get_default().times
			start = times[times.size() - 1] + STRESS_PAST_CAP_S
		(_mode.call(&"get_run") as KitingRun).tick(start)
	elif _case == "survivor_result":
		ProgressStore.new().append(MatchResult.survivor(185.0, 27))
		var screen: Node = Flow.result_scene().instantiate()
		screen.set(&"auto_navigate", false)
		screen.call(&"setup", MatchResult.survivor(212.4, 31))
		add_child(screen)


func _process(delta: float) -> void:
	if _case != "survivor_stress" or _mode == null:
		return
	_t += delta
	var leg: int = int(_t / LEG_SECONDS) % LOOP_POINTS
	if leg == _leg:
		return
	_leg = leg
	var a: float = TAU * float(leg) / float(LOOP_POINTS)
	(_mode.call(&"get_player") as Player).command_move(Vector3(cos(a), 0.0, sin(a)) * LOOP_RADIUS)
