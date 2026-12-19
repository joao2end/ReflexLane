class_name WaterParams
extends Resource
## D-156: the water surface of the rivers, fords and still water (node Agua3D, shader
## res://src/core/agua.gdshader) and its CPU mirror (WaterSurface). The instance lives in
## res://data/agua.tres. Contract: tests/CONTRATO_agua_d156.md.
##
## Normal: two seamless noise normal maps (NoiseTexture2D, generated: Poly Haven has no water)
## rolling in two directions. In a river layer A follows the course of the generator (source to
## mouth) at river_speed.x and layer B runs cross_angle_deg off it at river_speed.y; in still water
## both barely move (still_speed), still_angle_deg apart. The offsets wrap every flow_period_s
## seconds and two phases half a period apart cross-fade (no stretching over time).
## Color by depth (water level - bed): shallow translucent (the bed shows), deep dark; the sky and
## the sun/moon of the day and night cycle come from the scene light (specular, fresnel), never a
## painted sky. Soft foam on the banks and around the ford stones.

const PATH: String = "res://data/agua.tres"

static var _cached: WaterParams

@export_group("Normal")
@export var normal_texture_a: Texture2D
@export var normal_texture_b: Texture2D
## Meters per repetition of the layers A (x) and B (y).
@export var normal_tile_m: Vector2 = Vector2(4.0, 2.6)
## Strength of the summed normal (tangent xy).
@export var normal_strength: float = 0.6
## Longest tangent xy of the normal (keeps it pointing up).
@export var normal_max_tilt: float = 0.75

@export_group("Flow")
## m/s of the layers A (x) and B (y) in a river or ford.
@export var river_speed: Vector2 = Vector2(0.45, 0.22)
## Angle (degrees) of the layer B with the flow.
@export var cross_angle_deg: float = 40.0
## m/s of the two layers in still water.
@export var still_speed: Vector2 = Vector2(0.025, 0.018)
## Direction (degrees from +X) of the layer A in still water and the angle of B from A.
@export var still_dir_deg: float = 25.0
@export var still_angle_deg: float = 110.0
## Seconds before the offsets wrap (two phases half a period apart cross-fade).
@export var flow_period_s: float = 6.0
## uv shift of the second phase (decorrelates it from the first).
@export var phase_shift: Vector2 = Vector2(0.37, 0.61)
## Water within this distance (m) of a river axis point is a river; farther, still water.
@export var river_reach_m: float = 8.0
## A ford is the water within min(width / 2 + ford_margin_m, ford_reach_max_m) of its segment.
@export var ford_margin_m: float = 0.5
@export var ford_reach_max_m: float = 3.0

@export_group("Color")
## sRGB colors of the shallow and the deep water (before the light). Every color lives in the
## data (res://data/agua.tres).
@export var shallow_color: Color = Color.BLACK
@export var deep_color: Color = Color.BLACK
@export var shallow_opacity: float = 0.3
@export var deep_opacity: float = 0.92
## Depth (m) of the full deep color.
@export var depth_full_m: float = 0.7
## Depth (m) given to the water under a bridge deck (the map reads the deck there).
@export var under_deck_depth_m: float = 0.6
@export var roughness: float = 0.08
@export var specular: float = 0.3
## Fresnel: (1 - N.V)^fresnel_power raises the opacity by up to fresnel_alpha.
@export var fresnel_power: float = 5.0
@export var fresnel_alpha: float = 0.5

@export_group("Foam")
## Foam (m) from the dry edge, its strength (0..1 mix toward foam_color) and the ford stones.
@export var foam_width_m: float = 0.9
## Also foam where the bed comes within this depth (m) of the surface (the waterline).
@export var foam_depth_m: float = 0.12
@export var foam_strength: float = 0.35
@export var stone_foam_m: float = 0.9
## Radius (m) of full foam around a ford stone center.
@export var stone_foam_inner_m: float = 0.2
@export var foam_color: Color = Color.BLACK
## Extra opacity of the foam and the noise that breaks it (0 = flat line).
@export var foam_alpha: float = 0.5
@export var foam_breakup: float = 0.6
## Roughness of the foam (matte).
@export var foam_roughness: float = 0.7
## Depth (m) over which the surface fades in from the shoreline (soft edge on the bank).
@export var shore_fade_m: float = 0.06
## Distance (m) from the dry cells over which the surface fades in (no 1 m cell steps).
@export var edge_fade_m: float = 1.0

@export_group("Mesh")
## Under the dry corners the surface dips this much below the ground (hidden by the bank).
@export var bank_dip_m: float = 0.05
@export var render_priority: int = -20

@export_group("Bed")
## D-156 bed under the water (BlendedGround / chao_misturado.gdshader): the terrain type color
## gives way to bed_color, the base layer shrinks by bed_base_cut and Brown Mud 03 / Rocky Terrain
## 02 and 03 gain these scores (x noise, like the D-151 layers); full at bed_depth_ramp.y m deep.
@export var bed_color: Color = Color.BLACK
@export var bed_base_cut: float = 0.8
@export var bed_mud_gain: float = 2.0
@export var bed_rock_gain: float = 1.6
@export var bed_depth_ramp: Vector2 = Vector2(0.0, 0.12)
## The waterline on the bank: the water cells shallower than shore_depth_m (the bank comes up to or
## above the surface) take shore_color (sRGB) by shore_strength over shore_ramp of the mask.
@export var shore_depth_m: float = 0.02
@export var shore_color: Color = Color.BLACK
@export var shore_strength: float = 0.3
@export var shore_ramp: Vector2 = Vector2(0.4, 1.0)


## The shared instance (res://data/agua.tres; null if missing).
static func get_default() -> WaterParams:
	if _cached == null and ResourceLoader.exists(PATH):
		_cached = load(PATH) as WaterParams
	return _cached
