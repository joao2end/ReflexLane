class_name MenuFundoParams
extends Resource
## D-122 / D-125: look of the menu's live background (daytime clearing). The instance lives
## in res://data/menu_fundo.tres (the colors live there only).

const PATH: String = "res://data/menu_fundo.tres"

@export var ground_color: Color = Color.WHITE
@export var dirt_color: Color = Color.WHITE
@export var sun_color: Color = Color.WHITE
@export var sun_energy: float = 1.15
@export var sun_rotation_deg: Vector3 = Vector3(-42.0, 35.0, 0.0)
@export var sky_top_color: Color = Color.WHITE
@export var sky_horizon_color: Color = Color.WHITE
@export var ground_bottom_color: Color = Color.WHITE
@export var ambient_energy: float = 0.7
@export var fog_color: Color = Color.WHITE
@export var fog_density: float = 0.012
## Pollen motes drifting in the light (the contract's "fireflies"; D-125: no glow).
@export var mote_color: Color = Color.WHITE


static func get_default() -> MenuFundoParams:
	var p: MenuFundoParams = load(PATH) as MenuFundoParams if ResourceLoader.exists(PATH) else null
	return p if p != null else MenuFundoParams.new()
