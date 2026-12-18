class_name DamageVignette
extends ColorRect
## D-148: red vignette at the screen edges when the heroine takes damage. Full-screen, never
## eats clicks, inside its own CanvasLayer below every HUD layer (over the 3D world). It lights
## at a peak opacity and fades out over ImpactParams.vignette_seconds of wall time. A new hit
## never adds up: it restarts the fade from the larger of the new peak and what is still lit
## (damage over time, like the goo, just re-lights it). alpha_at() is the exact math of the
## shader (damage_vignette.gdshader). No allocation per hit or per frame (D-002).
## Contract: tests/CONTRATO_dano_d148.md.

const SHADER: Shader = preload("res://src/core/damage_vignette.gdshader")
## Below the default CanvasLayer (1) of every HUD, still over the 3D world.
const LAYER: int = -1
## Half-size (in q = |uv - 0.5| * 2) of the middle square that always stays clear.
const INNER: float = 0.4
## r of a screen corner (sqrt(2)): full opacity there.
const CORNER_R: float = 1.4142135
const P_ALPHA: StringName = &"alpha"
const P_TINT: StringName = &"tint"
const P_INNER: StringName = &"inner"

var _peak: float = 0.0
var _seconds: float = 0.0
var _start_us: int = 0
var _shown: float = -1.0


## Builds the vignette (and its CanvasLayer) under `parent`, once per mode.
static func attach(parent: Node) -> DamageVignette:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "DamageVignetteLayer"
	layer.layer = LAYER
	var v: DamageVignette = DamageVignette.new()
	v.name = "DamageVignette"
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.color = Color.WHITE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(P_INNER, INNER)
	mat.set_shader_parameter(P_ALPHA, 0.0)
	v.material = mat
	v.visible = false
	layer.add_child(v)
	parent.add_child(layer)
	return v


## Lights the vignette at `peak` opacity (the caller caps it), fading over `seconds`.
func flash(peak: float, seconds: float, tint: Color) -> void:
	if peak <= 0.0 or seconds <= 0.0:
		return
	_peak = maxf(peak, get_alpha())
	_seconds = seconds
	_start_us = Time.get_ticks_usec()
	(material as ShaderMaterial).set_shader_parameter(P_TINT, tint)
	_apply()


## Current peak opacity (corners); 0 at rest.
func get_alpha() -> float:
	if _peak <= 0.0 or _seconds <= 0.0:
		return 0.0
	var s: float = float(Time.get_ticks_usec() - _start_us) / 1000000.0 / _seconds
	if s >= 1.0:
		return 0.0
	# Holds near the peak at first, then drops fast to 0.
	return _peak * (1.0 - s * s)


## Opacity at the normalized screen point `uv` (same math as the shader).
func alpha_at(uv: Vector2) -> float:
	var a: float = get_alpha()
	if a <= 0.0:
		return 0.0
	var qx: float = maxf(absf(uv.x - 0.5) * 2.0 - INNER, 0.0)
	var qy: float = maxf(absf(uv.y - 0.5) * 2.0 - INNER, 0.0)
	var r: float = sqrt(qx * qx + qy * qy) / (1.0 - INNER)
	return a * smoothstep(0.0, CORNER_R, r)


func clear() -> void:
	_peak = 0.0
	_apply()


func _process(_delta: float) -> void:
	if _shown != 0.0 or _peak > 0.0:
		_apply()


func _apply() -> void:
	var a: float = get_alpha()
	if a <= 0.0:
		_peak = 0.0
	if a == _shown:
		return
	_shown = a
	visible = a > 0.0
	(material as ShaderMaterial).set_shader_parameter(P_ALPHA, a)
