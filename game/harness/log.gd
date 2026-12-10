extends Node
## Structured game log (autoload "Log"). One JSON object per line (JSONL).
## Default file: user://logs/latest.jsonl (also copied per session).
## User args: --log-out=<abs path>   --log-state-hz=<n> (state snapshots, 0 = off)
##
## Game code:
##   Log.event("combat", "hit_taken", {"by": enemy.name, "dmg": 12})
##   Log.warn("ai", "no_path", {...})
## Nodes in group "log_state" that implement get_log_state() -> Dictionary are
## snapshotted --log-state-hz times per second. Engine errors/warnings are captured
## through a custom Logger (Godot 4.5+).
## Tests and scenarios can query the in-memory buffer with find().

const MAX_BUFFER: int = 5000

var _file: FileAccess
var _buffer: Array[Dictionary] = []
var _state_hz: float = 0.0
var _state_accum: float = 0.0
var _engine_logger: _EngineLogger
var _mutex: Mutex = Mutex.new()


class _EngineLogger extends Logger:
	var owner_log: Node

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var kind: String = ["error", "warning", "script_error", "shader_error"][clampi(error_type, 0, 3)]
		owner_log.call_deferred("_write", "engine", kind, {
			"msg": rationale if rationale != "" else code,
			"where": "%s:%d %s" % [file, line, function],
		}, "error" if error_type != 1 else "warn")

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var path: String = "user://logs/latest.jsonl"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--log-out="):
			path = arg.get_slice("=", 1)
		elif arg.begins_with("--log-state-hz="):
			_state_hz = arg.get_slice("=", 1).to_float()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	_file = FileAccess.open(path, FileAccess.WRITE)
	_engine_logger = _EngineLogger.new()
	_engine_logger.owner_log = self
	OS.add_logger(_engine_logger)
	_write("log", "session_start", {
		"godot": Engine.get_version_info().string,
		"args": OS.get_cmdline_user_args(),
		"file": ProjectSettings.globalize_path(path),
	}, "info")


func _exit_tree() -> void:
	if _engine_logger != null:
		OS.remove_logger(_engine_logger)
	if _file != null:
		_file.close()


func event(category: String, name: String, data: Dictionary = {}) -> void:
	_write(category, name, data, "info")


func warn(category: String, name: String, data: Dictionary = {}) -> void:
	_write(category, name, data, "warn")


func error(category: String, name: String, data: Dictionary = {}) -> void:
	_write(category, name, data, "error")


## Returns buffered entries matching category/name (empty string = any).
func find(category: String = "", name: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_mutex.lock()
	for e: Dictionary in _buffer:
		if (category == "" or e["cat"] == category) and (name == "" or e["ev"] == name):
			out.append(e)
	_mutex.unlock()
	return out


func clear_buffer() -> void:
	_mutex.lock()
	_buffer.clear()
	_mutex.unlock()


func _write(category: String, name: String, data: Dictionary, level: String) -> void:
	var entry: Dictionary = {
		"t_ms": Time.get_ticks_msec(),
		"frame": Engine.get_physics_frames(),
		"lvl": level,
		"cat": category,
		"ev": name,
		"data": data,
	}
	_mutex.lock()
	_buffer.append(entry)
	if _buffer.size() > MAX_BUFFER:
		_buffer.pop_front()
	_mutex.unlock()
	if _file != null:
		_file.store_line(JSON.stringify(entry))
		if level != "info":
			_file.flush()


func _physics_process(delta: float) -> void:
	if _state_hz <= 0.0:
		return
	_state_accum += delta
	if _state_accum < 1.0 / _state_hz:
		return
	_state_accum = 0.0
	var snap: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group(&"log_state"):
		if n.has_method(&"get_log_state"):
			snap[str(n.get_path())] = n.call(&"get_log_state")
	if not snap.is_empty():
		_write("state", "snapshot", snap, "info")
