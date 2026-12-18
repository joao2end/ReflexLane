class_name GraphicsSettings
extends RefCounted
## D-063: graphics options (sun shadows, sky, depth of field, motion blur) plus the D-076
## expensive effects (neon glow, volumetric fog), all on by default. Saved as a ConfigFile: section [graficos], option = bool. The modes and the
## Opcoes screen share one instance (shared()); its `changed` signal applies a change
## to the open mode right away (SceneEnvironment). Contract:
## tests/CONTRATO_iluminacao_efeitos.md.

signal changed(key: String, enabled: bool)

const DEFAULT_PATH: String = "user://graficos.cfg"
const SECTION: String = "graficos"
const SUN_SHADOWS: String = "sun_shadows"
const SKY: String = "sky"
const DOF: String = "dof"
const MOTION_BLUR: String = "motion_blur"
const GLOW: String = "glow"
const VOLUMETRIC_FOG: String = "volumetric_fog"
const VSYNC: String = "vsync"
## D-143: short camera shake on a hit (feel option, not a graphics quality setting).
const CAMERA_SHAKE: String = "camera_shake"
const KEYS: Array[String] = [SUN_SHADOWS, SKY, DOF, MOTION_BLUR, GLOW, VOLUMETRIC_FOG, VSYNC, CAMERA_SHAKE]
## Keys that are not graphics quality (a "minimum quality" check must skip them).
const NON_QUALITY_KEYS: Array[String] = [VSYNC, CAMERA_SHAKE]
## D-139: with VSync on, the frame cap is FACTOR x the monitor refresh rate (never below MIN).
const FRAME_CAP_FACTOR: int = 2
const FRAME_CAP_MIN: int = 120
const DISABLE_VSYNC_ARG: String = "--disable-vsync"
const TRUE_TEXT: String = "true"
const FALSE_TEXT: String = "false"

static var _default_path: String = ""
static var _shared: GraphicsSettings
static var _display_hz: float = 0.0

var _path: String = ""
var _values: Dictionary = {}


## "" goes back to DEFAULT_PATH. Always drops the shared instance (next shared() reads again).
static func set_default_path(path: String) -> void:
	_default_path = path
	_shared = null


static func get_default_path() -> String:
	return _default_path if _default_path != "" else DEFAULT_PATH


static func defaults() -> Dictionary:
	var d: Dictionary = {}
	for k: String in KEYS:
		d[k] = true
	return d


## The one instance of the default path (modes and the Opcoes screen use it).
static func shared() -> GraphicsSettings:
	if _shared == null:
		_shared = GraphicsSettings.new()
	return _shared


## D-139: frame cap for a monitor refresh rate; invalid rates (0, negative, NAN, INF) give the minimum.
static func frame_cap(refresh_hz: float) -> int:
	if not is_finite(refresh_hz) or refresh_hz <= 0.0:
		return FRAME_CAP_MIN
	return maxi(FRAME_CAP_MIN, roundi(FRAME_CAP_FACTOR * refresh_hz))


## D-139: VSync mailbox + frame cap when enabled; no VSync and no cap when disabled.
static func apply_display(enabled: bool, refresh_hz: float) -> void:
	if enabled:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_MAILBOX)
		Engine.max_fps = frame_cap(refresh_hz)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0


## `--disable-vsync` (harness measurements, D-123) leaves the display as it is.
static func display_override_by_cmdline(args: PackedStringArray) -> bool:
	return args.has(DISABLE_VSYNC_ARG)


## The engine consumes `--disable-vsync`, so OS.get_cmdline_args() never has it. Rebuilds it:
## headless (tests, probes) or a project that asks for VSync but starts with it disabled.
static func startup_args() -> PackedStringArray:
	var args: PackedStringArray = OS.get_cmdline_args()
	var asked: bool = int(ProjectSettings.get_setting("display/window/vsync/vsync_mode", 0)) != 0
	if DisplayServer.get_name() == "headless" 			or (asked and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED):
		args.append(DISABLE_VSYNC_ARG)
	return args


## Called once at game start. Returns false (and touches nothing) with --disable-vsync.
static func apply_startup(args: PackedStringArray, refresh_hz: float) -> bool:
	if display_override_by_cmdline(args):
		return false
	_display_hz = refresh_hz
	var s: GraphicsSettings = shared()
	apply_display(s.is_enabled(VSYNC), refresh_hz)
	var cb: Callable = Callable(GraphicsSettings, "_on_display_changed")
	if not s.changed.is_connected(cb):
		s.changed.connect(cb)
	return true


static func _on_display_changed(key: String, enabled: bool) -> void:
	if key == VSYNC:
		apply_display(enabled, _display_hz)


func _init(path: String = "") -> void:
	_path = path if path != "" else get_default_path()
	reload()


func get_path() -> String:
	return _path


## Reads the file again. Missing/corrupt file = defaults; non-bool values and unknown
## keys are ignored. Parsed by hand: ConfigFile.load logs an engine error on a bad file.
func reload() -> void:
	_values = defaults()
	if not FileAccess.file_exists(_path):
		return
	var entries: Dictionary = _read_section(FileAccess.get_file_as_string(_path))
	for k: String in entries:
		if not _values.has(k):
			continue
		var raw: String = str(entries[k])
		if raw == TRUE_TEXT:
			_values[k] = true
		elif raw == FALSE_TEXT:
			_values[k] = false


func save() -> bool:
	var cf: ConfigFile = ConfigFile.new()
	for k: String in KEYS:
		cf.set_value(SECTION, k, bool(_values[k]))
	return cf.save(_path) == OK


func is_enabled(key: String) -> bool:
	return bool(_values.get(key, false))


## Memory only (save() writes). Emits `changed` when the value really changes.
func set_enabled(key: String, enabled: bool) -> bool:
	if not _values.has(key):
		return false
	if bool(_values[key]) == enabled:
		return true
	_values[key] = enabled
	changed.emit(key, enabled)
	return true


## D-142: true when every quality option (all but NON_QUALITY_KEYS) is off (particles use their simple variant).
func is_minimum() -> bool:
	for k: String in KEYS:
		if not NON_QUALITY_KEYS.has(k) and bool(_values.get(k, false)):
			return false
	return true


func get_all() -> Dictionary:
	return _values.duplicate()


## Raw `key = value` texts of the [graficos] section; a line that is not a section,
## a comment or `key=value` marks the file corrupt ({}).
static func _read_section(text: String) -> Dictionary:
	var out: Dictionary = {}
	var section: String = ""
	for line: String in text.replace("\r", "").split("\n"):
		var t: String = line.strip_edges()
		if t == "" or t.begins_with(";") or t.begins_with("#"):
			continue
		if t.begins_with("[") and t.ends_with("]"):
			section = t.substr(1, t.length() - 2).strip_edges()
			continue
		var eq: int = t.find("=")
		if eq <= 0:
			return {}
		var key: String = t.substr(0, eq).strip_edges()
		if not key.is_valid_ascii_identifier():
			return {}
		if section == SECTION:
			out[key] = t.substr(eq + 1).strip_edges()
	return out
