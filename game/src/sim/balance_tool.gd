extends SceneTree
## D-029/D-136: prints the balance table (BalanceRunner.table_text) and quits. Headless only:
##   godot --headless --path game -s res://src/sim/balance_tool.gd -- [seeds=10] [level ...]
## Levels: facil, medio, dificil, expert (none = all).

const DEFAULT_SEEDS: int = 10
## Loaded at run time: the runner depends on autoloads (Log), which do not exist yet
## when this script is compiled by -s.
const RUNNER_PATH: String = "res://src/sim/balance_runner.gd"
const DIFFICULTY_PATH: String = "res://src/core/difficulty.gd"

var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var seeds: int = DEFAULT_SEEDS
	var difficulty: GDScript = load(DIFFICULTY_PATH) as GDScript
	var levels: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			seeds = maxi(arg.to_int(), 1)
		elif bool(difficulty.call(&"has_level", arg)):
			levels.append(arg)
	var t0: int = Time.get_ticks_msec()
	var runner: Object = (load(RUNNER_PATH) as GDScript).new()
	print(str(runner.call(&"table_text", root, seeds, levels)))
	print("(%d sementes, %.1f s)" % [seeds, float(Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)
	return false
