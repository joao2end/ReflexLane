class_name ProgressStore
extends RefCounted
## D-054/D-136: small local JSON save with the match history and the menu choices
## (difficulty level, length, submode). Not an autoload: create an instance where needed.
## Writes only at match end and when a menu choice changes. Saves from before D-136 still
## load: their "highest_elo" is read and ignored, old records keep "elo_played"/"rating".
## D-116: the mission counters, the missions done (and so the weapons/armors unlocked) and the
## saved loadout (format 2: keys "missions" and "loadout"; a save without them is still format 1
## and gets retroactive credit from its history). Contract: tests/CONTRATO_arsenal_d116.md.

const DEFAULT_PATH: String = "user://progresso.json"
const FORMAT_VERSION: int = 1
## D-116: format of a save that carries missions or a loadout.
const FORMAT_VERSION_ARSENAL: int = 2
const KEY_MISSIONS: String = "missions"
const KEY_LOADOUT: String = "loadout"
const KEY_STATS: String = "stats"
const KEY_DONE: String = "done"
const KEY_ARMOR: String = "armor"
const KEY_WEAPONS: String = "weapons"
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
## D-116: mission counters (stat -> value), missions done (ids, mission order) and the saved
## loadout as written ("" / [] = none saved: the default).
var _stats: Dictionary = {}
var _done: Array[String] = []
var _loadout_armor: String = ""
var _loadout_weapons: Array[String] = []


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
	_stats.clear()
	_done.clear()
	_loadout_armor = ""
	_loadout_weapons.clear()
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
	_read_loadout(data.get(KEY_LOADOUT, null))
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
	if hist is Array:
		for rec: Variant in (hist as Array):
			if rec is Dictionary and _is_valid(rec as Dictionary):
				_push(rec as Dictionary)
		_trim()
	if data.get(KEY_MISSIONS, null) is Dictionary:
		_read_missions(data[KEY_MISSIONS] as Dictionary)
	elif not data.has(KEY_MISSIONS):
		_credit_from_history()
	_mark_reached()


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
	# D-116: the arsenal keys only when there is something in them (else the save is format 1).
	var extra: String = ""
	var version: int = FORMAT_VERSION
	if _loadout_armor != "" or not _loadout_weapons.is_empty():
		extra += '"%s":%s,' % [KEY_LOADOUT, JSON.stringify({KEY_ARMOR: _loadout_armor, KEY_WEAPONS: _loadout_weapons})]
		version = FORMAT_VERSION_ARSENAL
	if not _stats.is_empty() or not _done.is_empty():
		extra += '"%s":%s,' % [KEY_MISSIONS, JSON.stringify({KEY_DONE: _done, KEY_STATS: _stats})]
		version = FORMAT_VERSION_ARSENAL
	var ok: bool = _file.store_string('{"%s":[%s],"%s":%s,"%s":%d,"%s":%s,%s"%s":%s,"%s":%d}' % [
		KEY_HISTORY, ",".join(_history_json), KEY_KITING_LEVEL, JSON.stringify(_kiting_level),
		KEY_KITING_MINUTES, _kiting_minutes, KEY_KITING_SUBMODE, JSON.stringify(_kiting_submode), extra,
		KEY_SURVIVOR_BEST, JSON.stringify(survivor_best()), KEY_VERSION, version])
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


# --- D-116: missions, unlocks and loadout --------------------------------------------

## Adds a match's counters (sum or best value per stat), marks the missions that reached their
## target (unlocking their rewards), saves, and returns only the ids completed now, in mission order.
func add_mission_stats(delta: Dictionary) -> Array:
	for key: Variant in delta:
		var k: String = str(key)
		var v: Variant = delta[key]
		if not Arsenal.is_stat(k) or not (v is float or v is int) or float(v) <= 0.0:
			continue
		var now: float = float(_stats.get(k, 0.0))
		_stats[k] = maxf(now, float(v)) if Arsenal.is_max_stat(k) else now + float(v)
	var fresh: Array = _mark_reached()
	save()
	return fresh


func mission_stat(key: String) -> float:
	return float(_stats.get(key, 0.0))


func mission_progress(id: String) -> float:
	var m: MissionDef = _arsenal().get_mission(id)
	if m == null:
		return 0.0
	return minf(mission_stat(m.stat), m.target)


func is_mission_done(id: String) -> bool:
	return _done.has(id)


## Ids of the missions done, in mission order.
func completed_missions() -> Array:
	return Array(_done)


## Default weapon + every weapon a mission done rewards (arsenal order).
func unlocked_weapons() -> Array:
	var a: Arsenal = _arsenal()
	var out: Array = []
	for w: WeaponDef in a.weapons:
		if w.id == a.default_weapon or _rewarded(w.id, MissionDef.KIND_WEAPON):
			out.append(w.id)
	return out


func unlocked_armors() -> Array:
	var a: Arsenal = _arsenal()
	var out: Array = []
	for r: ArmorDef in a.armors:
		if r.id == a.default_armor or _rewarded(r.id, MissionDef.KIND_ARMOR):
			out.append(r.id)
	return out


func is_unlocked(id: String) -> bool:
	return unlocked_weapons().has(id) or unlocked_armors().has(id)


## Upgrade levels of weapon `id` (missions of kind "melhoria" done; kept even while it is locked).
func weapon_level(id: String) -> int:
	var n: int = 0
	for m: MissionDef in _arsenal().missions:
		if m.reward_kind == MissionDef.KIND_UPGRADE and m.reward == id and _done.has(m.id):
			n += 1
	return n


## Upgrade levels of every weapon that has at least one.
func weapon_levels() -> Dictionary:
	var out: Dictionary = {}
	for w: WeaponDef in _arsenal().weapons:
		var lv: int = weapon_level(w.id)
		if lv > 0:
			out[w.id] = lv
	return out


## The saved loadout {"armor", "weapons"}; a missing, unknown or locked part = the default.
func loadout() -> Dictionary:
	var a: Arsenal = _arsenal()
	var armor: String = a.default_armor
	if _loadout_armor != "" and unlocked_armors().has(_loadout_armor):
		armor = _loadout_armor
	var weapons: Array = Array(_loadout_weapons) if _valid_weapons(_loadout_weapons) else [a.default_weapon]
	return {KEY_ARMOR: armor, KEY_WEAPONS: weapons}


## Saves the loadout (weapon 1, weapon 2); false (nothing changes) for an unknown or locked armor,
## 0 or more than max_weapons weapons, a repeated, unknown or locked weapon.
func set_loadout(armor: String, weapons: Array) -> bool:
	if _arsenal().get_armor(armor) == null or not unlocked_armors().has(armor):
		return false
	var list: Array[String] = []
	for w: Variant in weapons:
		if not (w is String or w is StringName):
			return false
		list.append(str(w))
	if not _valid_weapons(list):
		return false
	_loadout_armor = armor
	_loadout_weapons = list
	return save()


func _valid_weapons(list: Array[String]) -> bool:
	var a: Arsenal = _arsenal()
	if list.is_empty() or list.size() > a.max_weapons:
		return false
	var unlocked: Array = unlocked_weapons()
	for i: int in list.size():
		if not unlocked.has(list[i]) or list.find(list[i]) != i:
			return false
	return true


func _rewarded(item_id: String, kind: String) -> bool:
	for m: MissionDef in _arsenal().missions:
		if m.reward == item_id and m.reward_kind == kind and _done.has(m.id):
			return true
	return false


## Marks every mission whose counter reached its target; returns the ids marked now.
func _mark_reached() -> Array:
	var fresh: Array = []
	var all: Array[String] = []
	for m: MissionDef in _arsenal().missions:
		var done: bool = _done.has(m.id)
		if not done and mission_stat(m.stat) >= m.target:
			done = true
			fresh.append(m.id)
		if done:
			all.append(m.id)
	_done = all
	return fresh


func _read_missions(d: Dictionary) -> void:
	var stats: Variant = d.get(KEY_STATS, {})
	if stats is Dictionary:
		for key: Variant in (stats as Dictionary):
			var v: Variant = (stats as Dictionary)[key]
			if Arsenal.is_stat(str(key)) and (v is float or v is int) and float(v) > 0.0:
				_stats[str(key)] = float(v)
	var done: Variant = d.get(KEY_DONE, [])
	if done is Array:
		for id: Variant in (done as Array):
			if (id is String) and _arsenal().get_mission(str(id)) != null and not _done.has(str(id)):
				_done.append(str(id))


func _read_loadout(v: Variant) -> void:
	if not (v is Dictionary):
		return
	var d: Dictionary = v as Dictionary
	if d.get(KEY_ARMOR, null) is String:
		_loadout_armor = str(d[KEY_ARMOR])
	var ws: Variant = d.get(KEY_WEAPONS, [])
	if ws is Array:
		for w: Variant in (ws as Array):
			# A non-text entry makes the list invalid (loadout() falls back to the default).
			_loadout_weapons.append(str(w) if w is String else "")


## Format 1 (no missions yet): the history proves the best phase won per submode (a record
## without submode = Misto), the Survivor record and the Survivor kills.
func _credit_from_history() -> void:
	var kills: float = 0.0
	for rec: Dictionary in _history:
		if str(rec.get("mode", "")) != MatchResult.MODE_KITING:
			continue
		var st: Variant = rec.get("stats", {})
		if not (st is Dictionary):
			continue
		var stats: Dictionary = st as Dictionary
		var sub: String = str(stats.get("submode", KitingRun.SUBMODE_MISTO))
		if sub == KitingRun.SUBMODE_SURVIVOR:
			var k: Variant = stats.get("kills", 0)
			if (k is int or k is float) and float(k) > 0.0:
				kills += float(k)
			continue
		var ph: Variant = stats.get("phases_cleared", 0)
		if not (ph is int or ph is float) or float(ph) <= 0.0:
			continue
		for key: String in ["phase_won_any", "phase_won_" + sub]:
			if Arsenal.is_stat(key):
				_stats[key] = maxf(float(_stats.get(key, 0.0)), float(ph))
	if kills > 0.0:
		_stats["kills"] = kills
	if _best_seconds > 0.0:
		_stats["survivor_seconds"] = _best_seconds


static func _arsenal() -> Arsenal:
	return Arsenal.get_default()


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
