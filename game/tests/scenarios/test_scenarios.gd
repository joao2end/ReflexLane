extends GutTest
## Runs every scenario JSON under res://tests/scenarios (files starting with "_" are ignored).
## status "pending" -> reported as pending; anything else must pass.

const ROOT: String = "res://tests/scenarios"


static func _collect(dir_path: String, out: Array) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for f: String in dir.get_files():
		if f.ends_with(".json") and not f.begins_with("_"):
			out.append(dir_path.path_join(f))
	for d: String in dir.get_directories():
		_collect(dir_path.path_join(d), out)


static func all_scenarios() -> Array:
	var out: Array = []
	_collect(ROOT, out)
	out.sort()
	return out


func test_cenario(path: String = use_parameters(all_scenarios())) -> void:
	var data: Dictionary = ScenarioRunner.load_file(path)
	gut.p("cenario: %s  (%s)" % [path, data.get("decisions", [])])
	if str(data.get("status", "active")) == "pending":
		pending("cenario pendente: %s" % path)
		return
	var runner: ScenarioRunner = ScenarioRunner.new()
	var result: Dictionary = await runner.run(get_tree(), data)
	for f: String in result["failures"]:
		fail_test("%s: %s" % [path.get_file(), f])
	if result["ok"]:
		pass_test("%s ok em %d frames" % [path.get_file(), result["frames"]])
