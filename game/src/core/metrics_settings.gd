class_name MetricsSettings
extends RefCounted
## D-150: the "Registrar métricas de desempenho" option (on by default), saved as a ConfigFile
## (section [metricas], key enabled). Same shape as GraphicsSettings/AudioSettings: the Opcoes
## screen and the Metricas autoload share one instance (shared()). Contract:
## tests/CONTRATO_metricas_d150.md.

signal changed(enabled: bool)

const DEFAULT_PATH: String = "user://metricas.cfg"
const SECTION: String = "metricas"
const KEY_ENABLED: String = "enabled"
const TRUE_TEXT: String = "true"
const FALSE_TEXT: String = "false"

static var _default_path: String = ""
static var _shared: MetricsSettings

var _path: String = ""
var _enabled: bool = true


## "" goes back to DEFAULT_PATH. Always drops the shared instance (next shared() reads again).
static func set_default_path(path: String) -> void:
	_default_path = path
	_shared = null


static func get_default_path() -> String:
	return _default_path if _default_path != "" else DEFAULT_PATH


static func shared() -> MetricsSettings:
	if _shared == null:
		_shared = MetricsSettings.new()
	return _shared


func _init(path: String = "") -> void:
	_path = path if path != "" else get_default_path()
	reload()


func get_path() -> String:
	return _path


## Reads the file again. Missing/corrupt file or a non-bool value = on (parsed by hand:
## ConfigFile.load logs an engine error on a bad file).
func reload() -> void:
	_enabled = true
	if not FileAccess.file_exists(_path):
		return
	var raw: String = _read_value(FileAccess.get_file_as_string(_path))
	if raw == FALSE_TEXT:
		_enabled = false


func save() -> bool:
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value(SECTION, KEY_ENABLED, _enabled)
	return cf.save(_path) == OK


func is_enabled() -> bool:
	return _enabled


## Memory only (save() writes). Emits `changed` when the value really changes.
func set_enabled(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	changed.emit(on)


## Raw text of [metricas] enabled; "" when missing or the file is corrupt.
static func _read_value(text: String) -> String:
	var section: String = ""
	var out: String = ""
	for line: String in text.replace("\r", "").split("\n"):
		var t: String = line.strip_edges()
		if t == "" or t.begins_with(";") or t.begins_with("#"):
			continue
		if t.begins_with("[") and t.ends_with("]"):
			section = t.substr(1, t.length() - 2).strip_edges()
			continue
		var eq: int = t.find("=")
		if eq <= 0:
			return ""
		if section == SECTION and t.substr(0, eq).strip_edges() == KEY_ENABLED:
			out = t.substr(eq + 1).strip_edges()
	return out
