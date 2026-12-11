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
const KEYS: Array[String] = [SUN_SHADOWS, SKY, DOF, MOTION_BLUR, GLOW, VOLUMETRIC_FOG]
const TRUE_TEXT: String = "true"
const FALSE_TEXT: String = "false"

static var _default_path: String = ""
static var _shared: GraphicsSettings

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
