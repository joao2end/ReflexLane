class_name ProgressStore
extends RefCounted
## D-054/D-136: small local JSON save with the match history and the menu choices
## (difficulty level, length, submode). Not an autoload: create an instance where needed.
## Writes only at match end and when a menu choice changes. Saves from before D-136 still
## load: their "highest_elo" is read and ignored, old records keep "elo_played"/"rating".

const DEFAULT_PATH: String = "user://progresso.json"
const FORMAT_VERSION: int = 1
## Oldest records are dropped past this, keeping the JSON small (D-002).
const MAX_RECORDS: int = 500
const KEY_VERSION: String = "version"
const KEY_HISTORY: String = "history"
## D-094: Kiting training length in minutes (menu choice).
const KEY_KITING_MINUTES: String = "kiting_minutes"
const KITING_MINUTES: Array[int] = [1, 2, 3, 5, 10]
const DEFAULT_KITING_MINUTES: int = 5
## D-096: Kiting submode (menu choice) and the Survivor record.
const KEY_KITING_SUBMODE: String = "kiting_submode"
const DEFAULT_KITING_SUBMODE: String = "misto"
const KEY_SURVIVOR_BEST: String = "survivor_best"
## D-136: Kiting difficulty level (menu choice).
const KEY_KITING_LEVEL: String = "kiting_level"
## Result keys that become record fields; the rest goes to "stats".
const RECORD_KEYS: Array[String] = ["mode", "level_played"]
## Keys of results in the format from before D-136 (old saves, harness): kept on the record as is.
const LEGACY_RECORD_KEYS: Array[String] = ["elo_played", "rating"]

static var _default_path: String = DEFAULT_PATH

var _path: String = ""
var _kiting_level: String = Difficulty.DEFAULT_LEVEL
var _kiting_minutes: int = DEFAULT_KITING_MINUTES
var _kiting_submode: String = DEFAULT_KITING_SUBMODE
var _best_seconds: float = 0.0
var _best_kills: int = 0
var _history: Array[Dictionary] = []
## Compact JSON of each record, parallel to _history: append serializes only the
## new record and save joins the cached strings (D-002, no full re-serialize).
var _history_json: PackedStringArray = PackedStringArray()
## Save file handle, open from the first save until the store is freed.
var _file: FileAccess


static func set_default_path(path: String) -> void:
	_default_path = DEFAULT_PATH if path == "" else path


static func get_default_path() -> String:
	return _default_path


func _init(path: String = "") -> void:
	_path = get_default_path() if path == "" else path
	reload()


func get_path() -> String:
	return _path


## Missing, empty, invalid or wrongly shaped file = empty progress.
func reload() -> void:
	_kiting_level = Difficulty.DEFAULT_LEVEL
	_kiting_minutes = DEFAULT_KITING_MINUTES
	_kiting_submode = DEFAULT_KITING_SUBMODE
	_best_seconds = 0.0
	_best_kills = 0
	_history.clear()
	_history_json.clear()
	if not FileAccess.file_exists(_path):
		return
	var text: String = FileAccess.get_file_as_string(_path)
	if text.strip_edges() == "":
		return
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		Log.event("progress", "save_invalid", {"path": _path})
		return
	var data: Dictionary = json.data as Dictionary
	var level: Variant = data.get(KEY_KITING_LEVEL, null)
	if level is String and Difficulty.has_level(level):
		_kiting_level = level
	var minutes: Variant = data.get(KEY_KITING_MINUTES, null)
	if (minutes is int or minutes is float) and float(minutes) == float(int(minutes)) and KITING_MINUTES.has(int(minutes)):
		_kiting_minutes = int(minutes)
	var submode: Variant = data.get(KEY_KITING_SUBMODE, null)
	if submode is String and KitingRun.SUBMODES.has(submode):
		_kiting_submode = submode
	var best: Variant = data.get(KEY_SURVIVOR_BEST, null)
	if best is Dictionary:
		var secs: Variant = (best as Dictionary).get("seconds", 0.0)
		var kills: Variant = (best as Dictionary).get("kills", 0)
		if (secs is float or secs is int) and (kills is float or kills is int) and float(secs) >= 0.0:
			_best_seconds = float(secs)
			_best_kills = maxi(int(kills), 0)
	var hist: Variant = data.get(KEY_HISTORY, [])
	if not (hist is Array):
		return
	for rec: Variant in (hist as Array):
		if rec is Dictionary and _is_valid(rec as Dictionary):
			_push(rec as Dictionary)
	_trim()


func save() -> bool:
	if _file == null:
		# Opened once and kept for the store's life: reopening a file that was just
		# closed waits for the OS (antivirus scan on close), ~7 ms per save.
		var mode: FileAccess.ModeFlags = FileAccess.READ_WRITE if FileAccess.file_exists(_path) else FileAccess.WRITE_READ
		_file = FileAccess.open(_path, mode)
		if _file == null:
			Log.event("progress", "save_failed", {"path": _path, "error": FileAccess.get_open_error()})
			return false
	# Same compact, sorted-key JSON as JSON.stringify of the whole save.
	_file.seek(0)
	var ok: bool = _file.store_string('{"%s":[%s],"%s":%s,"%s":%d,"%s":%s,"%s":%s,"%s":%d}' % [
		KEY_HISTORY, ",".join(_history_json), KEY_KITING_LEVEL, JSON.stringify(_kiting_level),
		KEY_KITING_MINUTES, _kiting_minutes, KEY_KITING_SUBMODE, JSON.stringify(_kiting_submode),
		KEY_SURVIVOR_BEST, JSON.stringify(survivor_best()), KEY_VERSION, FORMAT_VERSION])
	if ok:
		ok = _file.resize(_file.get_position()) == OK
	if not ok:
		Log.event("progress", "save_failed", {"path": _path, "error": _file.get_error()})
		_file = null
		return false
	_file.flush()
	return true


## MatchResult dictionary -> record; appends, saves and returns it ({} if invalid).
func append(result: Dictionary) -> Dictionary:
	if not _is_valid(result):
		return {}
	var stats: Dictionary = {}
	for key: Variant in result:
		if not RECORD_KEYS.has(str(key)) and not LEGACY_RECORD_KEYS.has(str(key)):
			stats[key] = result[key]
	var rec: Dictionary = {
		"date": Time.get_datetime_string_from_system(),
		"mode": str(result["mode"]),
		"stats": stats,
	}
	for key: String in LEGACY_RECORD_KEYS:
		if result.has(key):
			rec[key] = str(result[key])
	# D-096: a Survivor match has no level.
	if result.has("level_played"):
		rec["level_played"] = str(result["level_played"])
	if MatchResult.is_survivor(result):
		_update_best(float(result.get("seconds", 0.0)), int(result.get("kills", 0)))
	_push(rec)
	_trim()
	save()
	return rec


## Records of `mode` ("" = all), oldest first.
func history(mode: String = "") -> Array:
	var out: Array = []
	for rec: Dictionary in _history:
		if mode == "" or str(rec.get("mode", "")) == mode:
			out.append(rec)
	return out


## The `n` most recent records of `mode`, newest first.
func recent(mode: String, n: int) -> Array:
	var out: Array = []
	var i: int = _history.size() - 1
	while i >= 0 and out.size() < n:
		var rec: Dictionary = _history[i]
		if mode == "" or str(rec.get("mode", "")) == mode:
			out.append(rec)
		i -= 1
	return out


## D-136: difficulty level of a record or result: its "level_played", else the level equivalent
## to an old "elo_played"; "" for the Survivor and when there is no (valid) data.
func level_of(rec: Dictionary) -> String:
	var level: String = str(rec.get("level_played", ""))
	if Difficulty.has_level(level):
		return level
	return Difficulty.level_of_elo(str(rec.get("elo_played", "")))


func kiting_level() -> String:
	return _kiting_level


## D-136: remembers the Kiting difficulty level; false (nothing changes) when not a level.
func set_kiting_level(id: String) -> bool:
	if not Difficulty.has_level(id):
		return false
	_kiting_level = id
	return save()


func kiting_minutes() -> int:
	return _kiting_minutes


## D-094: remembers the Kiting length; false (nothing changes) when not an option.
func set_kiting_minutes(minutes: int) -> bool:
	if not KITING_MINUTES.has(minutes):
		return false
	_kiting_minutes = minutes
	return save()


func kiting_submode() -> String:
	return _kiting_submode


## D-096: remembers the Kiting submode; false (nothing changes) when not a submode.
func set_kiting_submode(id: String) -> bool:
	if not KitingRun.SUBMODES.has(id):
		return false
	_kiting_submode = id
	return save()


## D-096: best Survivor match ({"seconds": 0.0, "kills": 0} when none).
func survivor_best() -> Dictionary:
	return {"seconds": _best_seconds, "kills": _best_kills}


## Longer survival wins; same seconds, more kills wins.
func _update_best(seconds: float, kills: int) -> void:
	if seconds > _best_seconds or (is_equal_approx(seconds, _best_seconds) and kills > _best_kills):
		_best_seconds = seconds
		_best_kills = kills


## Records a finished match (D-054): one history record (D-136: no promotion).
## Called once by each mode when its result is built.
static func record_match(result: Dictionary) -> void:
	ProgressStore.new().append(result)


## A result/record needs a mode and a level (D-136; records from before it have a "rating");
## D-096: a Kiting Survivor one has neither (its submode is on the result or, in a saved
## record, in its stats).
static func _is_valid(d: Dictionary) -> bool:
	if not d.has("mode"):
		return false
	if d.has("level_played") or d.has("rating"):
		return true
	if str(d["mode"]) != MatchResult.MODE_KITING:
		return false
	var stats: Variant = d.get("stats", {})
	return MatchResult.is_survivor(d) or (stats is Dictionary and MatchResult.is_survivor(stats as Dictionary))


func _push(rec: Dictionary) -> void:
	_history.append(rec)
	_history_json.append(JSON.stringify(rec))


func _trim() -> void:
	var extra: int = _history.size() - MAX_RECORDS
	if extra <= 0:
		return
	if extra == 1:
		# The usual case (append on a full history): no array copy.
		_history.remove_at(0)
		_history_json.remove_at(0)
	else:
		_history = _history.slice(extra)
		_history_json = _history_json.slice(extra)
