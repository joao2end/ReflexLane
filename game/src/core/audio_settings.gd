class_name AudioSettings
extends RefCounted
## D-080: music volume, effects volume (linear 0..1) and a global mute, saved as a
## ConfigFile (section [audio]) and applied to the Music, SFX and Master buses. Same
## shape as GraphicsSettings: the Opcoes screen and the autoloads share one instance
## (shared()). Contract: tests/CONTRATO_musica.md (section 7).

const DEFAULT_PATH: String = "user://audio.cfg"
const SECTION: String = "audio"
const MUSIC: String = "music"
const SFX: String = "sfx"
const MUTED: String = "muted"
const KEYS: Array[String] = [MUSIC, SFX]
const DEFAULT_VOLUME: float = 0.8
const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"
const SILENT_DB: float = -80.0
const TRUE_TEXT: String = "true"
const FALSE_TEXT: String = "false"

static var _default_path: String = ""
static var _shared: AudioSettings

var _path: String = ""
var _volumes: Dictionary = {}
var _muted: bool = false


## "" goes back to DEFAULT_PATH. Always drops the shared instance (next shared() reads again).
static func set_default_path(path: String) -> void:
	_default_path = path
	_shared = null


static func get_default_path() -> String:
	return _default_path if _default_path != "" else DEFAULT_PATH


static func shared() -> AudioSettings:
	if _shared == null:
		_shared = AudioSettings.new()
	return _shared


func _init(path: String = "") -> void:
	_path = path if path != "" else get_default_path()
	reload()


func get_path() -> String:
	return _path


## Reads the file again. Missing/corrupt file = defaults (parsed by hand: ConfigFile.load
## logs an engine error on a bad file).
func reload() -> void:
	for k: String in KEYS:
		_volumes[k] = DEFAULT_VOLUME
	_muted = false
	if not FileAccess.file_exists(_path):
		return
	var entries: Dictionary = _read_section(FileAccess.get_file_as_string(_path))
	for k: String in KEYS:
		if entries.has(k) and str(entries[k]).is_valid_float():
			_volumes[k] = clampf(float(str(entries[k])), 0.0, 1.0)
	if entries.has(MUTED):
		_muted = str(entries[MUTED]) == TRUE_TEXT


func save() -> bool:
	var cf: ConfigFile = ConfigFile.new()
	for k: String in KEYS:
		cf.set_value(SECTION, k, float(_volumes[k]))
	cf.set_value(SECTION, MUTED, _muted)
	return cf.save(_path) == OK


func get_volume(key: String) -> float:
	return float(_volumes.get(key, 0.0))


func set_volume(key: String, v: float) -> bool:
	if not _volumes.has(key):
		return false
	_volumes[key] = clampf(v, 0.0, 1.0)
	return true


func is_muted() -> bool:
	return _muted


func set_muted(on: bool) -> void:
	_muted = on


## Music/SFX bus volumes (linear_to_db; 0 = bus muted) and the Master mute.
func apply() -> void:
	_apply_bus(BUS_MUSIC, get_volume(MUSIC))
	_apply_bus(BUS_SFX, get_volume(SFX))
	var master: int = AudioServer.get_bus_index(BUS_MASTER)
	if master >= 0:
		AudioServer.set_bus_mute(master, _muted)


static func _apply_bus(bus: StringName, v: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, v <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(v) if v > 0.0 else SILENT_DB)


## Raw `key = value` texts of the [audio] section; a malformed line = corrupt ({}).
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
