class_name SceneEnvironment
extends Node
## D-063: lighting and effects of every mode (built by Arena.build). Sun ("Sol") with
## shadows fitted to the isometric orthographic camera (D-003), procedural sky lighting
## the scene, light far depth of field that keeps the play area sharp, and the motion
## blur CompositorEffect, whose intensity a MotionBlurDriver child ties to the heroine's
## speed (D-071). D-076 (cinematic look): low sun with soft shadows, filmic/ACES tonemap
## and color correction (always on, cheap), neon glow above an HDR threshold and light
## volumetric fog (each an option, zero cost when off). Each effect follows GraphicsSettings.shared() and changes the
## moment an option changes (signal `changed`). Look numbers: res://data/graficos.tres.

## D-091: far blur start limit (m) for a perspective camera looking past the horizon.
const PERSPECTIVE_FAR_DEPTH: float = 80.0
const NODE_NAME: String = "SceneEnvironment"
const SUN_NAME: String = "Sol"
## Ambient with the sky off (the old flat look, D-019 palette).
const FLAT_AMBIENT_ENERGY: float = 0.35

var _params: GraphicsParams
var _env: Environment
var _sun: DirectionalLight3D
var _cam: Camera3D
var _sky: Sky
var _attrs: CameraAttributesPractical
var _compositor: Compositor
var _blur: MotionBlurEffect
var _blur_driver: MotionBlurDriver
var _settings: GraphicsSettings


## Builds WorldEnvironment + Sol under `parent`, hooks them and `cam` to the options.
static func attach(parent: Node3D, cam: Camera3D) -> SceneEnvironment:
	var se: SceneEnvironment = SceneEnvironment.new()
	se.name = NODE_NAME
	se._params = GraphicsParams.get_params()
	se._cam = cam
	se._build(parent)
	se.add_child(se._blur_driver)  # D-071: blur follows the heroine's speed
	parent.add_child(se)
	se.apply_all()
	return se


func _enter_tree() -> void:
	_settings = GraphicsSettings.shared()
	if not _settings.changed.is_connected(_on_changed):
		_settings.changed.connect(_on_changed)
	if _env != null:
		apply_all()


func _exit_tree() -> void:
	if _settings != null and _settings.changed.is_connected(_on_changed):
		_settings.changed.disconnect(_on_changed)
	_settings = null


func get_sun() -> DirectionalLight3D:
	return _sun


func get_environment() -> Environment:
	return _env


func get_motion_blur_driver() -> MotionBlurDriver:
	return _blur_driver


func _build(parent: Node3D) -> void:
	var p: GraphicsParams = _params
	_env = Environment.new()
	_env.ambient_light_color = Palette.NEUTRO_CLARO
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = _env
	parent.add_child(world)

	var mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	mat.sky_top_color = p.sky_top_color
	mat.sky_horizon_color = p.sky_horizon_color
	mat.ground_horizon_color = p.ground_horizon_color
	mat.ground_bottom_color = p.ground_bottom_color
	mat.sky_curve = p.sky_curve
	mat.ground_curve = p.ground_curve
	mat.energy_multiplier = p.sky_energy
	mat.sun_angle_max = mat.sun_angle_max * p.sun_disk_scale
	_sky = Sky.new()
	_sky.sky_material = mat
	_sky.process_mode = Sky.PROCESS_MODE_QUALITY  # static sky: radiance updates only on change

	_sun = DirectionalLight3D.new()
	_sun.name = SUN_NAME
	_sun.rotation_degrees = p.sun_rotation_deg
	_sun.light_energy = p.sun_energy
	_sun.light_color = p.sun_color
	# Two splits: SHADOW_ORTHOGONAL casts nothing with the orthographic camera (seen in
	# screenshots); the split sits right past the play area so it gets most of the atlas.
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = p.shadow_max_distance
	_sun.directional_shadow_split_1 = p.shadow_split
	_sun.directional_shadow_fade_start = 1.0
	_sun.shadow_bias = p.shadow_bias
	_sun.shadow_normal_bias = p.shadow_normal_bias
	_sun.shadow_blur = p.shadow_blur
	_sun.shadow_opacity = p.shadow_opacity
	_sun.light_volumetric_fog_energy = p.volumetric_fog_light_energy
	parent.add_child(_sun)

	# D-076: tonemap + color correction (cheap, always on).
	_env.tonemap_mode = p.tonemap_mode as Environment.ToneMapper
	_env.tonemap_exposure = p.tonemap_exposure
	_env.tonemap_white = p.tonemap_white
	_env.adjustment_enabled = true
	_env.adjustment_brightness = p.adjustment_brightness
	_env.adjustment_contrast = p.adjustment_contrast
	_env.adjustment_saturation = p.adjustment_saturation
	# Glow and fog numbers (enabled by the options in apply()).
	_env.glow_intensity = p.glow_intensity
	_env.glow_strength = p.glow_strength
	_env.glow_bloom = p.glow_bloom
	_env.glow_hdr_threshold = p.glow_hdr_threshold
	_env.glow_blend_mode = p.glow_blend_mode as Environment.GlowBlendMode
	_env.volumetric_fog_density = p.volumetric_fog_density
	_env.volumetric_fog_albedo = p.volumetric_fog_albedo
	_env.volumetric_fog_emission = p.volumetric_fog_emission
	_env.volumetric_fog_length = p.volumetric_fog_length
	_env.volumetric_fog_anisotropy = p.volumetric_fog_anisotropy
	_env.volumetric_fog_ambient_inject = p.volumetric_fog_ambient_inject
	_env.volumetric_fog_sky_affect = 0.0  # the sky stays clean; fog only over the arena

	# Global DoF quality: the bokeh pass is the most expensive effect at 1080p (D-002).
	RenderingServer.camera_attributes_set_dof_blur_quality(
		p.dof_quality as RenderingServer.DOFBlurQuality, false)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(
		p.dof_bokeh_shape as RenderingServer.DOFBokehShape)
	_attrs = CameraAttributesPractical.new()
	_attrs.dof_blur_amount = p.dof_amount
	_attrs.dof_blur_far_transition = p.dof_transition
	_attrs.dof_blur_near_enabled = false

	_blur = MotionBlurEffect.new()
	_compositor = Compositor.new()
	_compositor.compositor_effects = [_blur]
	_blur_driver = MotionBlurDriver.create(_blur)


func apply_all() -> void:
	var s: GraphicsSettings = _settings if _settings != null else GraphicsSettings.shared()
	for k: String in GraphicsSettings.KEYS:
		apply(k, s.is_enabled(k))


func apply(key: String, on: bool) -> void:
	match key:
		GraphicsSettings.SUN_SHADOWS:
			_sun.shadow_enabled = on
		GraphicsSettings.SKY:
			_apply_sky(on)
		GraphicsSettings.DOF:
			_apply_dof(on)
		GraphicsSettings.MOTION_BLUR:
			_blur.enabled = on
			_cam.compositor = _compositor if on else null
			_blur_driver.set_active(on)
		GraphicsSettings.GLOW:
			_env.glow_enabled = on
		GraphicsSettings.VOLUMETRIC_FOG:
			_env.volumetric_fog_enabled = on


func _on_changed(key: String, on: bool) -> void:
	apply(key, on)


func _apply_sky(on: bool) -> void:
	if on:
		_env.sky = _sky
		_env.background_mode = Environment.BG_SKY
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		_env.ambient_light_energy = _params.sky_ambient_energy
		_env.ambient_light_sky_contribution = _params.sky_ambient_contribution
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	else:
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Palette.NEUTRO_ESCURO
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_energy = FLAT_AMBIENT_ENERGY
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		_env.sky = null  # no sky radiance work when off


func _apply_dof(on: bool) -> void:
	if not on:
		_attrs.dof_blur_far_enabled = false
		_cam.attributes = null
		return
	_attrs.dof_blur_far_distance = far_blur_start(_cam, _params.dof_start_fraction)
	_attrs.dof_blur_far_enabled = true
	_cam.attributes = _attrs


## Far blur start for an orthographic camera looking down at the ground (y = 0):
## `fraction` of the way from the depth of the ground at the screen center (play area)
## to the depth of the ground at the top edge of the screen.
## D-091 perspective camera (Reflexo road): the same, with the ground seen along the ray
## through the top edge of the screen (or, past the horizon, a far depth).
static func far_blur_start(cam: Camera3D, fraction: float) -> float:
	var center: float = _ground_depth(cam, 0.0)
	var top: float = _ground_depth(cam, cam.size * 0.5)
	if cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
		top = _ground_depth_ray(cam, deg_to_rad(cam.fov) * 0.5)
	return center + (top - center) * clampf(fraction, 0.0, 1.0)


## Perspective: depth (along the view direction) of the ground hit by the ray `up` radians above
## the view direction; PERSPECTIVE_FAR_DEPTH when that ray misses the ground.
static func _ground_depth_ray(cam: Camera3D, up: float) -> float:
	var t: Transform3D = cam.transform if not cam.is_inside_tree() else cam.global_transform
	var fwd: Vector3 = -t.basis.z.normalized()
	var ray: Vector3 = fwd.rotated(t.basis.x.normalized(), up)
	if ray.y > -0.001 or t.origin.y <= 0.0:
		return PERSPECTIVE_FAR_DEPTH
	var hit: Vector3 = t.origin + ray * (-t.origin.y / ray.y)
	return minf((hit - t.origin).dot(fwd), PERSPECTIVE_FAR_DEPTH)


## Depth (along the view direction) of the ground point seen `up` m above the screen center.
static func _ground_depth(cam: Camera3D, up: float) -> float:
	var t: Transform3D = cam.transform if not cam.is_inside_tree() else cam.global_transform
	var fwd: Vector3 = -t.basis.z.normalized()
	var o: Vector3 = t.origin + t.basis.y.normalized() * up
	if absf(fwd.y) < 0.001:
		return 0.0
	var hit: Vector3 = o + fwd * (-o.y / fwd.y)
	return (hit - t.origin).dot(fwd)
