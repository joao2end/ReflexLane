class_name KeyBindings
extends RefCounted
## M6: keyboard remapping (D-004, D-033 defaults; contract tests/CONTRATO_controles_remap.md).
## One physical key per keyboard action (Rules.KEY_ACTIONS); mouse actions are read only.
## A key already used by another action is swapped, so two actions never share a key.
## Saved as a ConfigFile: section [keys], action = physical_keycode.

const DEFAULT_PATH: String = "user://controles.cfg"
const SECTION: String = "keys"
## D-047: Esc is reserved for "back to the menu"; menu_back stays on it.
const RESERVED_KEY: Key = KEY_ESCAPE
const FIXED_ACTIONS: Array[String] = ["menu_back"]

static var _default_path: String = ""

var _path: String = ""
var _keys: Dictionary = {}


static func set_default_path(path: String) -> void:
	_default_path = path


static func get_default_path() -> String:
	return _default_path if _default_path != "" else DEFAULT_PATH


## Copy of the default keys (action -> physical_keycode).
static func defaults() -> Dictionary:
	return Rules.KEY_ACTIONS.duplicate()


static func key_label(keycode: int) -> String:
	return OS.get_keycode_string(keycode as Key)


## True for keyboard actions the player can change.
static func is_remappable(action: String) -> bool:
	return Rules.KEY_ACTIONS.has(action) and not FIXED_ACTIONS.has(action)


func _init(path: String = "") -> void:
	_path = path if path != "" else get_default_path()
	reload()


func get_path() -> String:
	return _path


## Reads the file again. Missing/corrupt file, or two actions on one key = defaults.
func reload() -> void:
	_keys = defaults()
	if not FileAccess.file_exists(_path):
		return
	var entries: Dictionary = _read_keys_section(FileAccess.get_file_as_string(_path))
	if entries.is_empty():
		return
	var loaded: Dictionary = defaults()
	for action: String in entries:
		if not is_remappable(action):
			continue
		var raw: String = str(entries[action])
		if not raw.is_valid_int():
			continue
		var code: int = raw.to_int()
		if code == KEY_NONE or code == RESERVED_KEY:
			continue
		loaded[action] = code
	var seen: Dictionary = {}
	for action: String in loaded:
		var code: int = int(loaded[action])
		if seen.has(code):
			return  # invalid file: keep the defaults
		seen[code] = action
	_keys = loaded


## Raw `key = value` texts of the [keys] section of a ConfigFile text. Parsed by hand
## so a corrupt file is just "no saved controls" (ConfigFile.load logs an engine error).
## Any line that is not a section, a comment or `key=value` marks the file corrupt ({}).
static func _read_keys_section(text: String) -> Dictionary:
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


func save() -> bool:
	var cf: ConfigFile = ConfigFile.new()
	for action: String in _keys:
		cf.set_value(SECTION, action, int(_keys[action]))
	return cf.save(_path) == OK


## Current key of `action`; KEY_NONE for mouse or unknown actions.
func get_key(action: String) -> int:
	return int(_keys.get(action, KEY_NONE))


func get_bindings() -> Dictionary:
	return _keys.duplicate()


## Memory only. Swaps with the action that already uses `keycode`.
func rebind(action: String, keycode: int) -> bool:
	if not is_remappable(action) or keycode == KEY_NONE or keycode == RESERVED_KEY:
		return false
	var old: int = get_key(action)
	if old == keycode:
		return true
	for other: String in _keys:
		if other != action and int(_keys[other]) == keycode:
			_keys[other] = old
	_keys[action] = keycode
	return true


func reset() -> void:
	_keys = defaults()


## Writes the keys into the Input Map: one InputEventKey per keyboard action.
## Mouse events are left alone.
func apply() -> void:
	for action: String in _keys:
		var name: StringName = StringName(action)
		if not InputMap.has_action(name):
			InputMap.add_action(name)
		for ev: InputEvent in InputMap.action_get_events(name):
			if ev is InputEventKey:
				InputMap.action_erase_event(name, ev)
		var k: InputEventKey = InputEventKey.new()
		k.physical_keycode = int(_keys[action]) as Key
		InputMap.action_add_event(name, k)
