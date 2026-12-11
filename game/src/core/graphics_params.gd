class_name GraphicsParams
extends Resource
## D-063 look numbers (sun, sky, depth of field, motion blur). The instance lives in
## res://data/graficos.tres; SceneEnvironment and MotionBlurEffect read it.

const PATH: String = "res://data/graficos.tres"

static var _cached: GraphicsParams

@export_group("Sun")
## Sun direction (degrees, like Node3D.rotation_degrees).
@export var sun_rotation_deg: Vector3 = Vector3(-55.0, 20.0, 0.0)
@export var sun_energy: float = 1.0
@export var sun_color: Color = Color.WHITE
## Shadow reach from the camera (m): just the arena seen by the isometric camera.
@export var shadow_max_distance: float = 60.0
## End of the first split, as a fraction of shadow_max_distance.
@export var shadow_split: float = 0.6
@export var shadow_bias: float = 0.04
@export var shadow_normal_bias: float = 1.0
## Soft edge (DirectionalLight3D.shadow_blur).
@export var shadow_blur: float = 1.5
@export var shadow_opacity: float = 0.8

@export_group("Sky")
@export var sky_top_color: Color = Color.SKY_BLUE
@export var sky_horizon_color: Color = Color.LIGHT_CYAN
@export var ground_horizon_color: Color = Color.SLATE_GRAY
@export var ground_bottom_color: Color = Color.DARK_SLATE_BLUE
@export var sky_curve: float = 0.15
@export var ground_curve: float = 0.05
@export var sky_energy: float = 1.0
## Ambient light from the sky (Environment.ambient_light_energy with the sky on).
@export var sky_ambient_energy: float = 0.8
@export var sky_ambient_contribution: float = 1.0
@export var sun_disk_scale: float = 1.0

@export_group("Depth of field")
## Light blur (D-063: at most 0.25).
@export var dof_amount: float = 0.08
## Where the far blur starts, between the depth of the screen center ground (0) and the
## depth of the ground at the top edge of the screen (1).
@export var dof_start_fraction: float = 0.7
## Fade length (m) after the start.
@export var dof_transition: float = 6.0
## RenderingServer.DOFBlurQuality (0 very low .. 3 high).
@export var dof_quality: int = RenderingServer.DOF_BLUR_QUALITY_LOW
## RenderingServer.DOFBokehShape (0 box: cheapest, 1 hexagon, 2 circle).
@export var dof_bokeh_shape: int = RenderingServer.DOF_BOKEH_BOX

@export_group("Motion blur")
## (0, 1]: fraction of a reference frame the "shutter" stays open. D-071: this is the
## base, reached at the heroine's normal speed (MotionBlurDriver).
@export var motion_blur_intensity: float = 0.5
## D-071: intensity cap when running faster than normal (W, Q, cards). Above the base, <= 1.
@export var motion_blur_max: float = 0.9
## D-071: largest intensity change per second (smooth transition, no flicker).
@export var motion_blur_change_per_second: float = 2.0
## Frame rate the intensity refers to (blur length does not shrink at high FPS).
@export var motion_blur_reference_fps: float = 60.0
@export var motion_blur_samples: int = 8
## Longest blur, in pixels.
@export var motion_blur_max_pixels: float = 24.0


## The data instance (loaded once); defaults when the file is missing.
static func get_params() -> GraphicsParams:
	if _cached == null:
		_cached = load(PATH) as GraphicsParams if ResourceLoader.exists(PATH) else null
		if _cached == null:
			_cached = GraphicsParams.new()
	return _cached
