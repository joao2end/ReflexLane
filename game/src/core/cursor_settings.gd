class_name CursorSettings
extends RefCounted
## D-155: the "Marcador de clique no chão" option (on by default), saved as a ConfigFile
## (section [cursor], key marker), apart from the graphics options (like MetricsSettings, D-150).
## The Opcoes screen and ClickFeedback share one instance (shared()), read at each click.
## Contract: tests/CONTRATO_cursor_d155.md.

signal changed(enabled: bool)

const DEFAULT_PATH: String = "user://cursor.cfg"
const SECTION: String = "cursor"
const KEY_MARKER: String = "marker"
const FALSE_TEXT: String = "false"

static var _default_path: String = ""
static var _shared: CursorSettings

var _path: String = ""
var _marker: bool = true


## "" goes back to DEFAULT_PATH. Always drops the shared instance (next shared() reads again).
static func set_default_path(path: String) -> void:
	_default_path = path
	_shared = null


static func get_default_path() -> String:
	return _default_path if _default_path != "" else DEFAULT_PATH


static func shared() -> CursorSettings:
	if _shared == null:
		_shared = CursorSettings.new()
	return _shared


func _init(path: String = "") -> void:
	_path = path if path != "" else get_default_path()
	reload()


func get_path() -> String:
	return _path


## Reads the file again. Missing/corrupt file or a non-bool value = on (parsed by hand:
## ConfigFile.load logs an engine error on a bad file).
func reload() -> void:
	_marker = true
	if not FileAccess.file_exists(_path):
		return
	if _read_value(FileAccess.get_file_as_string(_path)) == FALSE_TEXT:
		_marker = false


## The option lives in the shared instance (static, so callers and the contract reach it from
## the class): save() writes shared() to its file.
static func save() -> bool:
	var s: CursorSettings = shared()
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value(SECTION, KEY_MARKER, s._marker)
	return cf.save(s._path) == OK


static func is_marker_enabled() -> bool:
	return shared()._marker


## Memory only (save() writes). Emits `changed` when the value really changes.
static func set_marker_enabled(on: bool) -> void:
	var s: CursorSettings = shared()
	if s._marker == on:
		return
	s._marker = on
	s.changed.emit(on)


## Raw text of [cursor] marker; "" when missing or the file is corrupt.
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
		if section == SECTION and t.substr(0, eq).strip_edges() == KEY_MARKER:
			out = t.substr(eq + 1).strip_edges()
	return out
