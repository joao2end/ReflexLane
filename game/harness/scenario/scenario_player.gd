extends Node
## Plays one scenario in a window (or headless) and quits with 0 = pass, 1 = fail.
## User args: --scenario=res://tests/scenarios/x/y.json  --shots=<abs dir>


func _ready() -> void:
	var path: String = ""
	var shots: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			path = arg.get_slice("=", 1)
		elif arg.begins_with("--shots="):
			shots = arg.get_slice("=", 1)
	if path == "":
		printerr("scenario_player: falta --scenario=")
		get_tree().quit(2)
		return
	var runner: ScenarioRunner = ScenarioRunner.new()
	var result: Dictionary = await runner.run(get_tree(), ScenarioRunner.load_file(path), shots)
	Log.event("scenario", "result", {"path": path, "ok": result["ok"], "failures": result["failures"]})
	if result["ok"]:
		print("CENARIO OK: %s (%d frames)" % [path, result["frames"]])
	else:
		for f: String in result["failures"]:
			printerr("CENARIO FALHOU: ", f)
	get_tree().quit(0 if result["ok"] else 1)
