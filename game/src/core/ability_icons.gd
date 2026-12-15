class_name AbilityIcons
extends Resource
## D-121: ability id -> icon file (SVG/PNG in assets/ui/icones). Armors (D-116) may carry their
## own instance. Textures are loaded once and cached, so the bar never reloads per frame.

## id (String) -> "res://assets/ui/icones/<file>".
@export var icons: Dictionary = {}
## Generic icon for an unknown or empty id.
@export var fallback: String = ""

var _cache: Dictionary = {}


## Path of the icon for `id`, or `fallback` when the id is unknown or empty.
func get_path_for(id: String) -> String:
	return str(icons.get(id, fallback))


## Texture of `id` (or of the fallback); cached, same instance on every call.
func get_texture(id: String) -> Texture2D:
	var p: String = get_path_for(id)
	var t: Texture2D = _cache.get(p, null) as Texture2D
	if t == null:
		t = load(p) as Texture2D
		_cache[p] = t
	return t
