extends SceneTree
## Compiles every .gd under the given res:// dirs WITH autoloads registered
## (Log, PerfProbe...), unlike --check-only. Used by scripts/lint.ps1.
## godot --headless --path game -s res://harness/tools/lint_parse.gd -- res://src [res://other]
## Prints "PARSE FAIL: <path>" per broken script; exit 0 = all compile, 1 = failures.

var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true  # autoloads are in the tree by the first frame
	var dirs: PackedStringArray = OS.get_cmdline_user_args()
	var files: Array[String] = []
	for d: String in dirs:
		_collect(d, files)
	var failed: int = 0
	for path: String in files:
		var s: Script = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Script
		if s == null or not s.can_instantiate():
			printerr("PARSE FAIL: ", path)
			failed += 1
	print("lint_parse: %d scripts, %d failed" % [files.size(), failed])
	quit(1 if failed > 0 else 0)
	return false


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for f: String in dir.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	for sub: String in dir.get_directories():
		_collect(dir_path.path_join(sub), out)
