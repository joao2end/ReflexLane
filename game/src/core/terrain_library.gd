class_name TerrainLibrary
extends Resource
## Library of terrain modules (D-062): res://data/terreno/modulos.tres.

## Meters per layout cell.
@export var cell_size: float = 2.0
@export var modules: Array[TerrainModule] = []

var _by_id: Dictionary = {}


## Module with `id`, or null.
func get_module(id: String) -> TerrainModule:
	if _by_id.size() != modules.size():
		_by_id.clear()
		for m: TerrainModule in modules:
			if m != null:
				_by_id[m.id] = m
	return _by_id.get(id, null) as TerrainModule


## Ids of the modules carrying `tag`, in library order.
func ids_with_tag(tag: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for m: TerrainModule in modules:
		if m != null and m.tags.has(tag):
			out.append(m.id)
	return out
