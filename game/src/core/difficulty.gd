class_name Difficulty
extends RefCounted
## D-010: difficulty is fixed per chosen elo. Numbers come from res://data/elos.tres.

const DATA_PATH: String = "res://data/elos.tres"

static var _by_elo: Dictionary = {}


## Returns the parameters for an elo id (see Rules.ELOS), or null if unknown.
static func params(elo: String) -> EloParams:
	if _by_elo.is_empty():
		_load()
	return _by_elo.get(elo, null) as EloParams


static func _load() -> void:
	var table: EloTable = load(DATA_PATH) as EloTable
	if table == null:
		push_error("Difficulty: cannot load %s" % DATA_PATH)
		return
	for p: EloParams in table.entries:
		_by_elo[p.elo] = p
