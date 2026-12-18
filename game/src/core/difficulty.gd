class_name Difficulty
extends RefCounted
## D-136: the player picks a difficulty level (res://data/dificuldades.tres: Facil, Medio,
## Dificil, Expert). Each level uses the numbers of one calibration row of res://data/elos.tres
## (D-010; the 10 rows stay as an internal calibration table, never shown to the player).

const DATA_PATH: String = "res://data/elos.tres"
const LEVELS_PATH: String = "res://data/dificuldades.tres"
## D-136: level of the menu when nothing was chosen yet.
const DEFAULT_LEVEL: String = "facil"
static var _by_elo: Dictionary = {}
static var _levels: Array[DifficultyLevel] = []
static var _level_ids: PackedStringArray = []
## Old elo id -> level id (DifficultyLevel.covers_elos).
static var _elo_to_level: Dictionary = {}


## Returns the parameters of a calibration row (see Rules.ELOS), or null if unknown.
static func params(elo: String) -> EloParams:
	if _by_elo.is_empty():
		_load()
	return _by_elo.get(elo, null) as EloParams


## D-136: the level ids, easiest first.
static func levels() -> PackedStringArray:
	_load_levels()
	return _level_ids


static func has_level(id: String) -> bool:
	return level_index(id) >= 0


## Position of `id` in levels() (-1 if it is not a level).
static func level_index(id: String) -> int:
	_load_levels()
	return _level_ids.find(id)


## Name on screen of a level ("" if unknown).
static func level_name(id: String) -> String:
	var lv: DifficultyLevel = _level(id)
	return lv.display_name if lv != null else ""


## Calibration row whose numbers the level uses ("" if unknown).
static func source_elo(level: String) -> String:
	var lv: DifficultyLevel = _level(level)
	return lv.source_elo if lv != null else ""


## The numbers of a level (the same resource as its calibration row); null if unknown.
static func level_params(level: String) -> EloParams:
	var lv: DifficultyLevel = _level(level)
	if lv == null:
		return null
	return params(lv.source_elo)


## Level equivalent to an old elo id, for saves before D-136 ("" if unknown).
static func level_of_elo(elo: String) -> String:
	_load_levels()
	return str(_elo_to_level.get(elo, ""))


static func _level(id: String) -> DifficultyLevel:
	var i: int = level_index(id)
	return _levels[i] if i >= 0 else null


static func _load() -> void:
	var table: EloTable = load(DATA_PATH) as EloTable
	if table == null:
		push_error("Difficulty: cannot load %s" % DATA_PATH)
		return
	for p: EloParams in table.entries:
		_by_elo[p.elo] = p


static func _load_levels() -> void:
	if not _levels.is_empty():
		return
	var table: DifficultyLevels = load(LEVELS_PATH) as DifficultyLevels
	if table == null:
		push_error("Difficulty: cannot load %s" % LEVELS_PATH)
		return
	for lv: DifficultyLevel in table.entries:
		_levels.append(lv)
		_level_ids.append(lv.id)
		for elo: String in lv.covers_elos:
			_elo_to_level[elo] = lv.id
