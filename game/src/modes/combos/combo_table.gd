class_name ComboTable
extends Resource
## Numbers of the Combos mode (D-049): res://data/combos.tres.
## The order of `exercises` is the menu order; the first is the default.

const PATH: String = "res://data/combos.tres"

@export var exercises: Array[ComboExercise] = []
@export var attempts_per_session: int = 10
## Pause between the end of an attempt and the start of the next (s).
@export var pause_seconds: float = 1.0
## The drill target is passive and must never die from a combo.
@export var target_max_hp: float = 100000.0


static func load_table() -> ComboTable:
	return load(PATH) as ComboTable


## Exercise with `id`, or the first one (default) when unknown.
func find(id: String) -> ComboExercise:
	for ex: ComboExercise in exercises:
		if ex.id == id:
			return ex
	return exercises[0] if not exercises.is_empty() else null


## Display name of `id` (the id itself when unknown).
static func display_name_of(id: String) -> String:
	var t: ComboTable = load_table()
	if t != null:
		for ex: ComboExercise in t.exercises:
			if ex.id == id:
				return ex.display_name
	return id
