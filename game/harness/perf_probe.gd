extends Node
## Performance probe (autoload "PerfProbe").
## Inactive unless the user args include --perf-out=<abs path>.
## Args: --perf-out=path.json  --perf-seconds=15  --perf-warmup=2
## Game code reports input latency with mark_input(action) / mark_response(action).

var _active: bool = false
var _out_path: String = ""
var _seconds: float = 15.0
var _warmup: float = 2.0
var _elapsed: float = 0.0
var _frame_ms: PackedFloat32Array = PackedFloat32Array()
var _draw_calls: PackedInt32Array = PackedInt32Array()
var _pending_inputs: Dictionary = {}  # action -> frame number when received
var _latency_frames: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--perf-out="):
			_out_path = arg.get_slice("=", 1)
			_active = true
		elif arg.begins_with("--perf-seconds="):
			_seconds = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--perf-warmup="):
			_warmup = arg.get_slice("=", 1).to_float()


func is_active() -> bool:
	return _active


## Call when a gameplay command is received (e.g. move order).
func mark_input(action: StringName) -> void:
	_pending_inputs[action] = Engine.get_process_frames()


## Call when the command's effect is applied to the game state.
func mark_response(action: StringName) -> void:
	if _pending_inputs.has(action):
		var start: int = _pending_inputs[action]
		_latency_frames.append(Engine.get_process_frames() - start)
		_pending_inputs.erase(action)


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _elapsed < _warmup:
		return
	_frame_ms.append(delta * 1000.0)
	_draw_calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if _elapsed >= _warmup + _seconds:
		_write_report()
		get_tree().quit(0)
		_active = false


func _percentile(sorted_values: Array, p: float) -> float:
	if sorted_values.is_empty():
		return 0.0
	var idx: int = clampi(int(ceil(p * sorted_values.size())) - 1, 0, sorted_values.size() - 1)
	return float(sorted_values[idx])


func _write_report() -> void:
	var ft: Array = Array(_frame_ms)
	ft.sort()
	var total_ms: float = 0.0
	for v: float in ft:
		total_ms += v
	var dc_total: int = 0
	var dc_max: int = 0
	for d: int in _draw_calls:
		dc_total += d
		dc_max = maxi(dc_max, d)
	var lat: Array = Array(_latency_frames)
	lat.sort()
	var report: Dictionary = {
		"godot": Engine.get_version_info().string,
		"scene": get_tree().current_scene.scene_file_path if get_tree().current_scene else "",
		"frames": ft.size(),
		"seconds": _seconds,
		"fps_avg": 1000.0 * ft.size() / maxf(total_ms, 0.001),
		"frame_ms_p50": _percentile(ft, 0.50),
		"frame_ms_p95": _percentile(ft, 0.95),
		"frame_ms_p99": _percentile(ft, 0.99),
		"frame_ms_max": _percentile(ft, 1.0),
		"draw_calls_avg": float(dc_total) / maxf(float(_draw_calls.size()), 1.0),
		"draw_calls_max": dc_max,
		"input_latency_samples": lat.size(),
		"input_latency_frames_p95": _percentile(lat, 0.95),
		"video_mem_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
	}
	var f: FileAccess = FileAccess.open(_out_path, FileAccess.WRITE)
	if f == null:
		push_error("PerfProbe: cannot write %s" % _out_path)
		return
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("PerfProbe report: ", _out_path)
