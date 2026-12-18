class_name MetricsRecorder
extends Node
## D-150: performance metrics recorded on the player's PC (autoload Metricas). One JSON Lines
## file per session in user://logs/metricas: a `sessao` header (machine, screen, VSync, options),
## one `intervalo` line per interval (frame times, frame split, draw calls, pipelines, game
## counters, events, context), one `engasgo` line per hitch, `limite` and `fim`.
## D-002: push_frame allocates nothing and writes nothing (pre-sized Packed arrays and numeric
## fields); dictionaries/strings are only built when an interval closes or on a hitch; the
## file is written in batches (flush_interval_s and on close).
## Contract: tests/CONTRATO_metricas_d150.md.

const C_CHUNKS_ACTIVATED: int = 0
const C_CHUNKS_BUILT: int = 1
const C_ENEMIES_SPAWNED: int = 2
const C_PROJECTILES_FIRED: int = 3
const C_EFFECTS_STARTED: int = 4
const COUNTER_NAMES: PackedStringArray = ["chunks_ativados", "chunks_montados", "inimigos_surgidos",
	"projeteis_disparados", "efeitos_iniciados"]

const EV_PHASE_START: StringName = &"fase_inicio"
const EV_PHASE_RESTART: StringName = &"fase_reinicio"
const EV_BOSS_SPAWN: StringName = &"chefe_surge"
const EV_BOSS_DEATH: StringName = &"chefe_morre"
const EV_FORMATION: StringName = &"formacao"
const EV_ABILITY: StringName = &"habilidade"
const EV_DAYTIME: StringName = &"hora_do_dia"
const EV_PAUSE: StringName = &"pausa"
const EV_LOADING: StringName = &"carregamento"
const EV_SCENE: StringName = &"cena"

const ARG_OFF: String = "--metricas=off"
const ARG_ON: String = "--metricas=on"
const BUILD_COMMIT_PATH: String = "res://build_commit.txt"
const FILE_REGEX: String = "^\\d{4}-\\d{2}-\\d{2}_\\d{2}-\\d{2}-\\d{2}(_\\d+)?\\.jsonl$"
const FILE_FORMAT: int = 1
const DEV_COMMIT: String = "dev"
const HEADLESS_DISPLAY: String = "headless"
const REASON_EXIT: String = "saida"
const REASON_OFF: String = "desligado"
const MS_PER_S: float = 1000.0
const BYTES_PER_MB: float = 1048576.0
const EPS_MS: float = 0.000001
const P50: float = 0.5
const P95: float = 0.95
const P99: float = 0.99
const WINDOW_MODES: PackedStringArray = ["janela", "minimizada", "maximizada", "tela_cheia", "tela_cheia_exclusiva"]
const VSYNC_NAMES: PackedStringArray = ["desligado", "ligado", "adaptativo", "mailbox"]
## RenderingDevice.DeviceType order (other, integrated, discrete, virtual, cpu).
const GPU_TYPES: PackedStringArray = ["outra", "integrada", "discreta", "virtual", "cpu"]

var _params: MetricsParams
var _file: FileAccess
var _path: String = ""
var _recording: bool = false
var _vp_rid: RID = RID()
var _ctx_source: Node
var _last_scene_id: int = 0

# Session totals.
var _session_ms: float = 0.0
var _frames: int = 0
var _intervals: int = 0
var _hitches: int = 0
var _last_pipes: int = 0

# Current interval (numbers and pre-sized arrays only).
var _interval_ms_target: float = 0.0
var _iv_ms: float = 0.0
var _iv_frames: int = 0
var _iv_stored: int = 0
var _ft: PackedFloat64Array = PackedFloat64Array()
var _ft_sum: float = 0.0
var _ft_max: float = 0.0
var _slow: int = 0
var _severe: int = 0
var _iv_hitches: int = 0
var _iv_hitch_lines: int = 0
var _proc_sum: float = 0.0
var _proc_max: float = 0.0
var _phys_sum: float = 0.0
var _phys_max: float = 0.0
var _rcpu_sum: float = 0.0
var _rcpu_max: float = 0.0
var _gpu_sum: float = 0.0
var _gpu_max: float = 0.0
var _dc_sum: float = 0.0
var _dc_max: int = 0
var _prim_sum: float = 0.0
var _prim_max: int = 0
var _pipes: int = 0
var _ref_median: float = 0.0

# Game counters: the frame being built, the previous frame, interval sum and max.
var _cnt_cur: PackedInt64Array = PackedInt64Array()
var _cnt_prev: PackedInt64Array = PackedInt64Array()
var _cnt_sum: PackedInt64Array = PackedInt64Array()
var _cnt_max: PackedInt64Array = PackedInt64Array()

# Events of the interval (fixed capacity); those after _ev_stamped wait for their frame.
var _ev_kind: PackedStringArray = PackedStringArray()
var _ev_detail: PackedStringArray = PackedStringArray()
var _ev_t: PackedFloat64Array = PackedFloat64Array()
var _ev_frame: PackedInt64Array = PackedInt64Array()
var _ev_n: int = 0
var _ev_stamped: int = 0
var _ev_dropped: int = 0
var _last_ev_kind: String = ""
var _last_ev_detail: String = ""
var _last_ev_ms: float = -1.0
var _pend_ev_kind: String = ""
var _pend_ev_detail: String = ""
var _pend_ev: bool = false

# Output.
var _pending: PackedStringArray = PackedStringArray()
var _pending_bytes: int = 0
var _written_bytes: int = 0
var _limit_hit: bool = false
var _flushes: int = 0
var _last_flush_ms: float = 0.0
var _last_interval: Dictionary = {}
var _settings_cb: Callable = Callable()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_cb = _on_settings_changed


func _ready() -> void:
	var s: MetricsSettings = MetricsSettings.shared()
	_connect_settings(s)
	if should_autostart(OS.get_cmdline_user_args(), DisplayServer.get_name(), s.is_enabled()):
		start_session()


func _process(delta: float) -> void:
	if not _recording:
		return
	sample_frame(delta)
	var cs: Node = get_tree().current_scene
	var id: int = cs.get_instance_id() if cs != null else 0
	if id != _last_scene_id:
		_last_scene_id = id
		note_event(EV_SCENE, cs.scene_file_path if cs != null else "")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		close_session(REASON_EXIT)


func _exit_tree() -> void:
	close_session(REASON_EXIT)


# === rules ======================================================================================

static func should_autostart(args: PackedStringArray, display_name: String, enabled: bool) -> bool:
	if args.has(ARG_OFF):
		return false
	if args.has(ARG_ON):
		return true
	if display_name == HEADLESS_DISPLAY:
		return false
	return enabled


static func session_file_name(dt: Dictionary) -> String:
	return "%04d-%02d-%02d_%02d-%02d-%02d.jsonl" % [int(dt.get("year", 0)), int(dt.get("month", 0)),
		int(dt.get("day", 0)), int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))]


## Deletes the oldest metrics files of `dir` (by name) until at most max_files - 1 remain and
## they total <= max_total_bytes. Other files are left alone. Returns how many were deleted.
static func rotate(dir: String, max_files: int, max_total_bytes: int) -> int:
	var abs_dir: String = ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return 0
	var re: RegEx = RegEx.create_from_string(FILE_REGEX)
	var names: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(abs_dir):
		if re.search(f) != null:
			names.append(f)
	names.sort()
	var sizes: PackedInt64Array = PackedInt64Array()
	var total: int = 0
	for f: String in names:
		var fa: FileAccess = FileAccess.open(abs_dir.path_join(f), FileAccess.READ)
		var sz: int = fa.get_length() if fa != null else 0
		sizes.append(sz)
		total += sz
	var removed: int = 0
	var keep: int = maxi(max_files - 1, 0)
	var i: int = 0
	while i < names.size() and (names.size() - i > keep or total > max_total_bytes):
		if DirAccess.remove_absolute(abs_dir.path_join(names[i])) == OK:
			removed += 1
		total -= sizes[i]
		i += 1
	return removed


# === session ====================================================================================

func start_if_enabled(params: MetricsParams = null, dir_override: String = "") -> bool:
	if not MetricsSettings.shared().is_enabled():
		return false
	return start_session(params, dir_override)


func start_session(params: MetricsParams = null, dir_override: String = "") -> bool:
	if _recording:
		close_session(REASON_EXIT)
	_params = params if params != null else MetricsParams.get_default()
	var dir: String = dir_override if dir_override != "" else _params.dir
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	rotate(dir, _params.max_files, _params.max_total_bytes)
	var path: String = _free_name(dir)
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_warning("metricas: could not open %s" % path)
		return false
	_path = path
	_reset_session()
	_recording = true
	_connect_settings(MetricsSettings.shared())
	if is_inside_tree():
		_vp_rid = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(_vp_rid, true)
	_last_pipes = _pipeline_total()
	_append(_header())
	flush()
	Log.event("metricas", "sessao", {"arquivo": ProjectSettings.globalize_path(path)})
	return true


func close_session(reason: String = REASON_EXIT) -> void:
	if not _recording:
		return
	if _iv_frames >= 1:
		_close_interval()
	_force_append({"tipo": "fim", "t_s": _session_ms / MS_PER_S, "quadros": _frames, "intervalos": _intervals,
		"engasgos": _hitches, "motivo": reason, "fim": Time.get_datetime_string_from_system(false, false)})
	flush()
	_recording = false
	if _vp_rid.is_valid():
		RenderingServer.viewport_set_measure_render_time(_vp_rid, false)
	_vp_rid = RID()
	if _file != null:
		_file.close()
	_file = null


func is_recording() -> bool:
	return _recording


func get_session_path() -> String:
	return _path


func get_params() -> MetricsParams:
	return _params


func get_interval_count() -> int:
	return _intervals


func get_hitch_count() -> int:
	return _hitches


func get_frame_count() -> int:
	return _frames


func get_flush_count() -> int:
	return _flushes


func get_pending_line_count() -> int:
	return _pending.size()


func get_last_interval() -> Dictionary:
	return _last_interval.duplicate(true)


func get_frame_capacity() -> int:
	return _ft.size()


func set_context_source(node: Node) -> void:
	_ctx_source = node


# === per frame ==================================================================================

## Reads the engine monitors of the frame just measured and records it.
func sample_frame(delta: float) -> void:
	if not _recording:
		return
	var rcpu: float = 0.0
	var gpu: float = 0.0
	if _vp_rid.is_valid():
		rcpu = RenderingServer.viewport_get_measured_render_time_cpu(_vp_rid) + RenderingServer.get_frame_setup_time_cpu()
		gpu = RenderingServer.viewport_get_measured_render_time_gpu(_vp_rid)
	var pipes_total: int = _pipeline_total()
	var pipes: int = maxi(pipes_total - _last_pipes, 0)
	_last_pipes = pipes_total
	push_frame(delta * MS_PER_S,
		Performance.get_monitor(Performance.TIME_PROCESS) * MS_PER_S,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * MS_PER_S,
		rcpu, gpu,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		pipes)


func push_frame(frame_ms: float, process_ms: float, physics_ms: float, render_cpu_ms: float, gpu_ms: float,
		draw_calls: int, primitives: int, pipelines: int) -> void:
	if not _recording:
		return
	_frames += 1
	_session_ms += frame_ms
	_iv_ms += frame_ms
	_iv_frames += 1
	# Events noted since the last frame belong to this one.
	while _ev_stamped < _ev_n:
		_ev_t[_ev_stamped] = _session_ms
		_ev_stamped += 1
	if _pend_ev:
		_pend_ev = false
		_last_ev_kind = _pend_ev_kind
		_last_ev_detail = _pend_ev_detail
		_last_ev_ms = _session_ms
	if _iv_stored < _ft.size():
		_ft[_iv_stored] = frame_ms
		_iv_stored += 1
	_ft_sum += frame_ms
	_ft_max = maxf(_ft_max, frame_ms)
	if frame_ms > _params.slow_frame_ms:
		_slow += 1
	if frame_ms > _params.severe_frame_ms:
		_severe += 1
	_proc_sum += process_ms
	_proc_max = maxf(_proc_max, process_ms)
	_phys_sum += physics_ms
	_phys_max = maxf(_phys_max, physics_ms)
	_rcpu_sum += render_cpu_ms
	_rcpu_max = maxf(_rcpu_max, render_cpu_ms)
	_gpu_sum += gpu_ms
	_gpu_max = maxf(_gpu_max, gpu_ms)
	_dc_sum += draw_calls
	_dc_max = maxi(_dc_max, draw_calls)
	_prim_sum += primitives
	_prim_max = maxi(_prim_max, primitives)
	_pipes += pipelines
	var limit: float = maxf(_params.hitch_min_ms, _params.hitch_median_factor * _ref_median)
	if frame_ms > limit:
		_hitches += 1
		_iv_hitches += 1
		if _iv_hitch_lines < _params.max_hitch_lines_per_interval:
			_iv_hitch_lines += 1
			_append(_hitch_line(frame_ms, limit, process_ms, physics_ms, render_cpu_ms, gpu_ms, draw_calls,
				primitives, pipelines))
	for i: int in _cnt_cur.size():
		var c: int = _cnt_cur[i]
		_cnt_sum[i] += c
		if c > _cnt_max[i]:
			_cnt_max[i] = c
		_cnt_prev[i] = c
		_cnt_cur[i] = 0
	if _iv_ms >= _interval_ms_target - EPS_MS:
		_close_interval()
		if _session_ms - _last_flush_ms >= _params.flush_interval_s * MS_PER_S - EPS_MS:
			flush()


func add_count(counter: int, n: int = 1) -> void:
	if not _recording or counter < 0 or counter >= _cnt_cur.size():
		return
	_cnt_cur[counter] += n


func note_event(kind: StringName, detail: String = "") -> void:
	if not _recording:
		return
	_pend_ev = true
	_pend_ev_kind = String(kind)
	_pend_ev_detail = detail
	if _ev_n >= _ev_kind.size():
		_ev_dropped += 1
		return
	_ev_kind[_ev_n] = _pend_ev_kind
	_ev_detail[_ev_n] = detail
	_ev_frame[_ev_n] = _frames + 1
	_ev_t[_ev_n] = -1.0
	_ev_n += 1


# === output =====================================================================================

func flush() -> void:
	if _file == null:
		return
	if not _pending.is_empty():
		_file.store_string("".join(_pending))
		_written_bytes += _pending_bytes
		_pending.clear()
		_pending_bytes = 0
	_file.flush()
	_flushes += 1
	_last_flush_ms = _session_ms


func _append(line: Dictionary) -> void:
	if _limit_hit:
		return
	var text: String = JSON.stringify(line) + "\n"
	var size: int = text.to_utf8_buffer().size()
	if _written_bytes + _pending_bytes + size > _params.max_file_bytes:
		_limit_hit = true
		_force_append({"tipo": "limite", "t_s": _session_ms / MS_PER_S})
		return
	_pending.append(text)
	_pending_bytes += size


func _force_append(line: Dictionary) -> void:
	var text: String = JSON.stringify(line) + "\n"
	_pending.append(text)
	_pending_bytes += text.to_utf8_buffer().size()


func _free_name(dir: String) -> String:
	var base: String = session_file_name(Time.get_datetime_dict_from_system())
	var path: String = dir.path_join(base)
	var k: int = 2
	while FileAccess.file_exists(path):
		path = dir.path_join("%s_%d.jsonl" % [base.get_basename(), k])
		k += 1
	return path


func _reset_session() -> void:
	_session_ms = 0.0
	_frames = 0
	_intervals = 0
	_hitches = 0
	_ref_median = 0.0
	_interval_ms_target = _params.interval_s * MS_PER_S
	_ft.resize(maxi(_params.frame_capacity, 1))
	_ft.fill(0.0)
	var n: int = COUNTER_NAMES.size()
	_cnt_cur.resize(n)
	_cnt_prev.resize(n)
	_cnt_sum.resize(n)
	_cnt_max.resize(n)
	_cnt_cur.fill(0)
	_cnt_prev.fill(0)
	var cap: int = maxi(_params.max_events_per_interval, 0)
	_ev_kind.resize(cap)
	_ev_detail.resize(cap)
	_ev_t.resize(cap)
	_ev_frame.resize(cap)
	_pend_ev = false
	_last_ev_ms = -1.0
	_last_ev_kind = ""
	_last_ev_detail = ""
	_pending.clear()
	_pending_bytes = 0
	_written_bytes = 0
	_limit_hit = false
	_flushes = 0
	_last_flush_ms = 0.0
	_last_interval = {}
	_reset_interval()


func _reset_interval() -> void:
	_iv_ms = 0.0
	_iv_frames = 0
	_iv_stored = 0
	_ft_sum = 0.0
	_ft_max = 0.0
	_slow = 0
	_severe = 0
	_iv_hitches = 0
	_iv_hitch_lines = 0
	_proc_sum = 0.0
	_proc_max = 0.0
	_phys_sum = 0.0
	_phys_max = 0.0
	_rcpu_sum = 0.0
	_rcpu_max = 0.0
	_gpu_sum = 0.0
	_gpu_max = 0.0
	_dc_sum = 0.0
	_dc_max = 0
	_prim_sum = 0.0
	_prim_max = 0
	_pipes = 0
	_cnt_sum.fill(0)
	_cnt_max.fill(0)
	_ev_n = 0
	_ev_stamped = 0
	_ev_dropped = 0


func _close_interval() -> void:
	var n: int = _iv_frames
	var dur_s: float = _iv_ms / MS_PER_S
	var sorted: PackedFloat64Array = _ft.slice(0, _iv_stored)
	sorted.sort()
	var p50: float = _percentile(sorted, P50)
	var counts: Dictionary = {}
	var counts_max: Dictionary = {}
	for i: int in COUNTER_NAMES.size():
		counts[COUNTER_NAMES[i]] = _cnt_sum[i]
		counts_max[COUNTER_NAMES[i]] = _cnt_max[i]
	var events: Array = []
	for i: int in _ev_stamped:
		events.append({"t_s": _ev_t[i] / MS_PER_S, "tipo": _ev_kind[i], "detalhe": _ev_detail[i]})
	var fn: float = float(maxi(n, 1))
	var iv: Dictionary = {
		"tipo": "intervalo", "t_s": _session_ms / MS_PER_S, "dur_s": dur_s, "quadros": n,
		"fps": float(n) / dur_s if dur_s > 0.0 else 0.0,
		"ft_media_ms": _ft_sum / fn, "ft_p50_ms": p50, "ft_p95_ms": _percentile(sorted, P95),
		"ft_p99_ms": _percentile(sorted, P99), "ft_max_ms": _ft_max,
		"acima_33": _slow, "acima_50": _severe, "engasgos": _iv_hitches,
		"process_media_ms": _proc_sum / fn, "process_max_ms": _proc_max,
		"fisica_media_ms": _phys_sum / fn, "fisica_max_ms": _phys_max,
		"render_cpu_media_ms": _rcpu_sum / fn, "render_cpu_max_ms": _rcpu_max,
		"gpu_media_ms": _gpu_sum / fn, "gpu_max_ms": _gpu_max,
		"draw_calls_media": _dc_sum / fn, "draw_calls_max": _dc_max,
		"primitivas_media": _prim_sum / fn, "primitivas_max": _prim_max,
		"pipelines": _pipes, "contadores": counts, "contadores_max": counts_max,
		"objetos": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nos": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"nos_orfaos": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"mem_estatica_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / BYTES_PER_MB,
		"mem_video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / BYTES_PER_MB,
		"eventos": events, "eventos_descartados": _ev_dropped, "ctx": _context(),
	}
	_ref_median = p50
	_intervals += 1
	_last_interval = iv
	_append(iv)
	# Events noted after this frame (none stamped yet) move to the next interval.
	var carry: int = _ev_n - _ev_stamped
	var from: int = _ev_stamped
	_reset_interval()
	for i: int in carry:
		_ev_kind[i] = _ev_kind[from + i]
		_ev_detail[i] = _ev_detail[from + i]
		_ev_frame[i] = _ev_frame[from + i]
		_ev_t[i] = -1.0
	_ev_n = carry


func _hitch_line(frame_ms: float, limit: float, process_ms: float, physics_ms: float, render_cpu_ms: float,
		gpu_ms: float, draw_calls: int, primitives: int, pipelines: int) -> Dictionary:
	var counts: Dictionary = {}
	for i: int in COUNTER_NAMES.size():
		counts[COUNTER_NAMES[i]] = _cnt_cur[i] + _cnt_prev[i]
	var events: Array = []
	for i: int in _ev_stamped:
		if _ev_frame[i] >= _frames - 1:
			events.append({"t_s": _ev_t[i] / MS_PER_S, "tipo": _ev_kind[i], "detalhe": _ev_detail[i]})
	var last: Variant = null
	if _last_ev_ms >= 0.0:
		last = {"tipo": _last_ev_kind, "detalhe": _last_ev_detail, "ha_ms": _session_ms - _last_ev_ms}
	return {
		"tipo": "engasgo", "t_s": _session_ms / MS_PER_S, "quadro": _frames, "ft_ms": frame_ms,
		"limiar_ms": limit, "mediana_ms": _ref_median, "process_ms": process_ms, "fisica_ms": physics_ms,
		"render_cpu_ms": render_cpu_ms, "gpu_ms": gpu_ms, "draw_calls": draw_calls, "primitivas": primitives,
		"pipelines": pipelines, "contadores": counts, "eventos": events, "ultimo_evento": last, "ctx": _context(),
	}


## Nearest-rank percentile (same as PerfProbe): sorted values, index ceil(p*n)-1.
static func _percentile(sorted: PackedFloat64Array, p: float) -> float:
	if sorted.is_empty():
		return 0.0
	var idx: int = clampi(int(ceil(p * sorted.size())) - 1, 0, sorted.size() - 1)
	return sorted[idx]


func _context() -> Dictionary:
	var src: Node = _ctx_source if is_instance_valid(_ctx_source) else null
	if src == null and is_inside_tree():
		src = get_tree().current_scene
	if src != null and src.has_method(&"get_metrics_context"):
		var ctx: Variant = src.call(&"get_metrics_context")
		if ctx is Dictionary:
			return ctx
	var cs: Node = get_tree().current_scene if is_inside_tree() else null
	return {"cena": cs.scene_file_path if cs != null else ""}


func _pipeline_total() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))


func _header() -> Dictionary:
	var mem: Dictionary = OS.get_memory_info()
	var gpu_type: int = int(RenderingServer.get_video_adapter_type())
	var vs: int = int(DisplayServer.window_get_vsync_mode())
	var wm: int = int(DisplayServer.window_get_mode())
	var screen: Vector2i = DisplayServer.screen_get_size()
	var win: Vector2i = DisplayServer.window_get_size()
	var p: MetricsParams = _params
	return {
		"tipo": "sessao", "formato": FILE_FORMAT,
		"versao": str(ProjectSettings.get_setting("application/config/version", "")),
		"commit": _build_commit(),
		"godot": str(Engine.get_version_info().get("string", "")),
		"inicio": Time.get_datetime_string_from_system(false, false),
		"so": "%s %s" % [OS.get_name(), OS.get_version()],
		"maquina": {
			"cpu": OS.get_processor_name(), "nucleos": OS.get_processor_count(),
			"memoria_mb": float(mem.get("physical", 0)) / BYTES_PER_MB,
			"gpu": RenderingServer.get_video_adapter_name(),
			"gpu_fabricante": RenderingServer.get_video_adapter_vendor(),
			"gpu_tipo": GPU_TYPES[gpu_type] if gpu_type >= 0 and gpu_type < GPU_TYPES.size() else GPU_TYPES[0],
			"gpu_driver": " ".join(OS.get_video_adapter_driver_info()),
			"api_video": RenderingServer.get_video_adapter_api_version(),
			"renderizador": RenderingServer.get_current_rendering_method(),
		},
		"tela": {
			"resolucao_tela": [screen.x, screen.y], "janela": [win.x, win.y],
			"modo_janela": WINDOW_MODES[wm] if wm >= 0 and wm < WINDOW_MODES.size() else WINDOW_MODES[0],
			"hz": float(DisplayServer.screen_get_refresh_rate()), "escala": float(DisplayServer.screen_get_scale()),
		},
		"vsync": VSYNC_NAMES[vs] if vs >= 0 and vs < VSYNC_NAMES.size() else VSYNC_NAMES[0],
		"max_fps": Engine.max_fps,
		"graficos": GraphicsSettings.shared().get_all(),
		"parametros": {"interval_s": p.interval_s, "hitch_min_ms": p.hitch_min_ms,
			"hitch_median_factor": p.hitch_median_factor, "slow_frame_ms": p.slow_frame_ms,
			"severe_frame_ms": p.severe_frame_ms},
		"args": Array(OS.get_cmdline_user_args()),
	}


static func _build_commit() -> String:
	if not FileAccess.file_exists(BUILD_COMMIT_PATH):
		return DEV_COMMIT
	var c: String = FileAccess.get_file_as_string(BUILD_COMMIT_PATH).strip_edges()
	return c if c != "" else DEV_COMMIT


# === option =====================================================================================

func _connect_settings(s: MetricsSettings) -> void:
	if not s.changed.is_connected(_settings_cb):
		s.changed.connect(_settings_cb)


func _on_settings_changed(enabled: bool) -> void:
	if not enabled:
		close_session(REASON_OFF)
	elif not _recording and should_autostart(OS.get_cmdline_user_args(), DisplayServer.get_name(), true):
		start_session()
