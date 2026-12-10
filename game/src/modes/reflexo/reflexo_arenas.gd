class_name ReflexoArenas
extends RefCounted
## Futuristic arenas of the Reflexo mode (D-061): layouts of the modular terrain system
## (D-062) in res://data/terreno/layouts/, one drawn per match from the seed.
## Contract: tests/CONTRATO_arenas_reflexo.md.

const LAYOUTS_DIR: String = "res://data/terreno/layouts/"
const LIBRARY_PATH: String = "res://data/terreno/modulos.tres"
const IDS: PackedStringArray = ["estacao_orbital", "hangar_neon"]
const ARG_PREFIX: String = "--arena="


static func ids() -> PackedStringArray:
	return IDS


static func layout_path(id: String) -> String:
	return LAYOUTS_DIR + id + ".json"


static func is_valid(id: String) -> bool:
	return IDS.has(id)


## Arena of `seed_value` (deterministic).
static func pick(seed_value: int) -> String:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	return IDS[rng.randi_range(0, IDS.size() - 1)]


## Arena id given as --arena=<id> in `args`, or "".
static func from_args(args: PackedStringArray) -> String:
	for a: String in args:
		if a.begins_with(ARG_PREFIX):
			return a.substr(ARG_PREFIX.length())
	return ""


static func library() -> TerrainLibrary:
	return load(LIBRARY_PATH) as TerrainLibrary
