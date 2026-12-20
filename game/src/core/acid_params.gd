class_name AcidParams
extends Resource
## D-167: look of the Gosmento's acid (the goo in flight and its puddle) as realistic toxic water,
## in the language of the D-156 water: the same generated noise normal maps (res://data/agua.tres)
## rolling slowly in two directions, dark green by depth (deep center, lighter shallow rim),
## fresnel and the scene light (sun/moon) for the reflection, an irregular edge. No neon, no
## outline: a faint emission (emission_energy <= 0.2) only so it still reads at night.
## The instance lives in res://data/acido.tres; shader res://src/core/acido.gdshader.
## Contract: tests/CONTRATO_acido_d167.md.

const PATH: String = "res://data/acido.tres"

static var _cached: AcidParams

@export_group("Color")
## sRGB colors of the deep middle and the shallow rim (before the light).
@export var deep_color: Color = Color.BLACK
@export var shallow_color: Color = Color.BLACK
## Opacity in the middle and at the rim (the ground shows a little through the rim).
@export var opacity_deep: float = 0.95
@export var opacity_rim: float = 0.6
## Faint scum spots (sRGB color, amount 0..1) carried by the ripples.
@export var scum_color: Color = Color.BLACK
@export var scum_amount: float = 0.25
## Self light so the acid still reads at night (kept low: no neon).
@export var emission_energy: float = 0.12

@export_group("Surface")
@export var roughness: float = 0.1
@export var specular: float = 0.45
@export var fresnel_power: float = 4.0
## Meters per repetition of the two normal layers (x, y) and their strength.
@export var normal_tile_m: Vector2 = Vector2(1.4, 0.9)
@export var normal_strength: float = 0.55
## m/s of the slow ripple (layer B runs at ripple_cross of it, at another angle).
@export var ripple_speed: float = 0.12
@export var ripple_cross: float = 0.7
## How much the ripple crests/troughs lighten and darken the color.
@export var ripple_shade: float = 0.35
## Reflected sky film (sRGB color, amount), stronger on the ripple crests and at grazing views.
@export var sheen_color: Color = Color.BLACK
@export var sheen_amount: float = 0.25

@export_group("Shape")
## Points on the rim of a puddle and fraction of the radius the rim can come in (irregular edge).
@export var rim_points: int = 48
@export var edge_irregularity: float = 0.18
## Distinct rim shapes built once (each puddle takes one, turned).
@export var shape_variants: int = 4
## Seed of the rim shapes (fixed: the shapes are part of the look, not of the match).
@export var shape_seed: int = 167


## The shared instance (res://data/acido.tres; a default instance if missing).
static func get_default() -> AcidParams:
	if _cached == null:
		if ResourceLoader.exists(PATH):
			_cached = load(PATH) as AcidParams
		if _cached == null:
			_cached = AcidParams.new()
	return _cached
