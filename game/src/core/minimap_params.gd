class_name MinimapParams
extends Resource
## D-166: numbers and colors of the Kiting minimap (KitingMinimap). Data: res://data/minimapa.tres.
## Sizes in logical px of the 1920x1080 UI (real values in the data). Colors from the D-137 HUD palette (moss, creme, earth;
## no neon). Contract: tests/CONTRATO_minimapa_d166.md.

const DEFAULT_PATH: String = "res://data/minimapa.tres"

## Side of the square (logical px) and its gap to the top and right edges.
@export var size_px: float = 256.0
@export var margin_px: float = 24.0
## Marker / fog-memory updates per second (never per frame, D-002).
@export var update_hz: float = 8.0
## Side (px) of the terrain image, built once per match.
@export var image_px: int = 256
## Side (cells) of the "seen" memory grid over the world (D-075).
@export var explored_px: int = 128
## Gap (logical px) between the world diamond and the frame.
@export var inset_px: float = 5.0
## Marker sizes (logical px).
@export var hero_px: float = 12.0
@export var enemy_px: float = 6.0
@export var boss_px: float = 12.0
@export var event_px: float = 10.0
@export var chest_px: float = 9.0
## Ground classes (seen) and the never-seen dark.
@export var color_walkable: Color = Color.WHITE
@export var color_water: Color = Color.WHITE
@export var color_blocked: Color = Color.WHITE
@export var color_unexplored: Color = Color.BLACK
## Relief shading of the ground (0 = flat colors): light from the top-left of the screen.
@export var relief_shade: float = 0.10
## Markers and the camera frame.
@export var color_hero: Color = Color.WHITE
@export var color_enemy: Color = Color.WHITE
@export var color_boss: Color = Color.WHITE
@export var color_event: Color = Color.WHITE
@export var color_chest: Color = Color.WHITE
@export var color_camera: Color = Color.WHITE
## Dark outline around every marker (readable on any ground).
@export var color_outline: Color = Color.BLACK
## Frame of the square (D-137 creme outline at low alpha) and its corner radius.
@export var color_frame: Color = Color.WHITE
@export var corner_radius: int = 14


static func get_default() -> MinimapParams:
	var p: MinimapParams = load(DEFAULT_PATH) as MinimapParams if ResourceLoader.exists(DEFAULT_PATH) else null
	return p if p != null else MinimapParams.new()
