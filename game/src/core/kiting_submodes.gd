class_name KitingSubmodes
extends Resource
## D-096: per-submode tuning of the Kiting Range and Melee on top of the calibration row numbers
## (Difficulty.params, res://data/elos.tres): for each submode, EloParams fields times a
## multiplier per elo (one entry per Rules.ELOS, in order). The Misto has no entry and is
## exactly today's Kiting. The instance lives in res://data/kiting_submodos.tres.

const PATH: String = "res://data/kiting_submodos.tres"

static var _cached: KitingSubmodes
## "<submode>|<elo>" -> EloParams (built once).
static var _by_key: Dictionary = {}

## submode -> {EloParams field name: PackedFloat32Array, one multiplier per Rules.ELOS}.
@export var multipliers: Dictionary = {}
## D-105: enemy types of each phase of the Misto and the Range: submode -> 5 lists (list i =
## the types of phase i + 1, KitingRun.ENEMY_*). The Melee is all melee (not listed here).
@export var phase_types: Dictionary = {}
## D-134: boss type of each phase: submode ("misto", "range", "melee") -> 5 types (KitingRun.ENEMY_*,
## each one of the types of that phase).
@export var boss_types: Dictionary = {}
## D-134: the boss model is this many times the height of a regular of its type.
@export var boss_scale: float = 1.7
## D-134: name on screen of each boss type (type -> name).
@export var boss_names: Dictionary = {}


static func get_default() -> KitingSubmodes:
	if _cached == null:
		_cached = load(PATH) as KitingSubmodes
		if _cached == null:
			_cached = KitingSubmodes.new()
	return _cached


## The numbers of `elo` in `submode`: Difficulty.params(elo) when the submode has no
## multipliers (Misto), else a tuned copy. Null for an unknown elo.
static func params(elo: String, submode: String) -> EloParams:
	var base: EloParams = Difficulty.params(elo)
	if base == null:
		return null
	var table: Dictionary = get_default().multipliers
	if not table.has(submode):
		return base
	var key: String = "%s|%s" % [submode, elo]
	if _by_key.has(key):
		return _by_key[key]
	var out: EloParams = base.duplicate() as EloParams
	var i: int = Rules.ELOS.find(elo)
	var fields: Dictionary = table[submode]
	for f: Variant in fields:
		var arr: PackedFloat32Array = PackedFloat32Array(fields[f])
		if i < arr.size():
			out.set(StringName(str(f)), float(out.get(StringName(str(f)))) * arr[i])
	_by_key[key] = out
	return out


## D-136: the numbers of a difficulty level in `submode` (the level's calibration row times the
## multipliers of that row's column). Null for an unknown level.
static func level_params(level: String, submode: String) -> EloParams:
	if not Difficulty.has_level(level):
		return null
	return params(Difficulty.source_elo(level), submode)


## Forgets the tuned copies (tools that change `multipliers` in memory).
static func clear_cache() -> void:
	_by_key.clear()
