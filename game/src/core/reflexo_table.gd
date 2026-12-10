class_name ReflexoTable
extends Resource
## Container resource for res://data/reflexo.tres: one ReflexoParams per elo in Rules.ELOS.

const DATA_PATH: String = "res://data/reflexo.tres"

@export var entries: Array[ReflexoParams] = []


## The entry for `elo` in res://data/reflexo.tres, or null.
static func params(elo: String) -> ReflexoParams:
	var table: ReflexoTable = load(DATA_PATH) as ReflexoTable
	if table == null:
		return null
	for p: ReflexoParams in table.entries:
		if p.elo == elo:
			return p
	return null
