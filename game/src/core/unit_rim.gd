class_name UnitRim
extends RefCounted
## D-076 / D-104: rim light on the units. D-104 (estilo B): a light rim in the TEAM color
## (heroine blue, enemies red), drawn as a material_overlay (unit_rim.gdshader, unshaded
## fresnel) on every mesh of the model. One ShaderMaterial per team color (and tint) shared by
## every unit, created once (D-002: nothing per unit or per frame, prewarm lists get the same
## object through overlay()). Numbers: GraphicsParams.rim_amount (strength).

const SHADER: Shader = preload("res://src/core/unit_rim.gdshader")
const COLOR_PARAM: StringName = &"rim_color"
const STRENGTH_PARAM: StringName = &"rim_strength"
const TINT_PARAM: StringName = &"tint_color"
const FLASH_COLOR_PARAM: StringName = &"flash_color"

## Shared overlays by key (team html + tint html).
static var _overlays: Dictionary = {}


## Puts the team rim overlay on every GeometryInstance3D under `root` (and `root` itself).
static func apply(root: Node, team: Color) -> void:
	var mat: ShaderMaterial = overlay(team)
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).material_overlay = mat
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).material_overlay = mat


## The shared rim overlay of `team` (optionally washing the model with `tint`, alpha = amount).
static func overlay(team: Color, tint: Color = Color.TRANSPARENT) -> ShaderMaterial:
	var key: String = team.to_html() + "/" + tint.to_html()
	if _overlays.has(key):
		return _overlays[key]
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	var c: Color = team
	c.a = 1.0
	m.set_shader_parameter(COLOR_PARAM, c)
	m.set_shader_parameter(STRENGTH_PARAM, GraphicsParams.get_params().rim_amount)
	m.set_shader_parameter(TINT_PARAM, tint)
	m.set_shader_parameter(FLASH_COLOR_PARAM, ImpactParams.get_params().flash_color)  # D-143
	m.resource_name = "rim_" + key
	_overlays[key] = m
	return m
