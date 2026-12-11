class_name TerrenoReflexoTable
extends Resource
## D-079: res://data/terreno_reflexo.tres. One TerrenoReflexoParams per elo of Rules.ELOS
## plus the global numbers and materials of the dynamic terrain of the Reflexo mode.
## Contract: tests/CONTRATO_terreno_reflexo.md.

const DATA_PATH: String = "res://data/terreno_reflexo.tres"

@export var entries: Array[TerrenoReflexoParams] = []
@export_group("Placement")
## No automatic change is born closer than this to the player (center to `outer` edge, m).
@export var safe_radius: float = 4.0
## Length of each escape route kept free of holes and sticky floor (m).
@export var escape_path_min: float = 7.0
@export_group("Sizes")
## Side of the square hole (m).
@export var hole_size: float = 3.0
## Side of the wet floor (m).
@export var wet_size: float = 5.0
## Side of the sticky floor (m).
@export var sticky_size: float = 4.0
## Side of the ramp plateau (m).
@export var ramp_size: float = 4.0
## Width of the slope around the plateau, on all four sides (m).
@export var ramp_length: float = 1.6
## Height of the plateau (m).
@export var ramp_height: float = 0.6
## Seconds for the plateau to rise (and to go back down).
@export var ramp_rise_seconds: float = 0.8
@export_group("Floors")
## Fraction of the speed difference left after 1 s on wet floor (tau = -1 / ln).
@export var wet_inertia: float = 0.19
## Move speed multiplier on sticky floor.
@export var sticky_factor: float = 0.6
@export_group("Materials")
@export var warn_material: BaseMaterial3D
@export var wet_material: BaseMaterial3D
@export var sticky_material: BaseMaterial3D
@export var hole_material: BaseMaterial3D
@export var hole_rim_material: BaseMaterial3D
@export var ramp_material: BaseMaterial3D


static func load_table() -> TerrenoReflexoTable:
	return load(DATA_PATH) as TerrenoReflexoTable


## Entry of `elo` in `table`, or null.
static func params_in(table: TerrenoReflexoTable, elo: String) -> TerrenoReflexoParams:
	if table == null:
		return null
	for p: TerrenoReflexoParams in table.entries:
		if p.elo == elo:
			return p
	return null
