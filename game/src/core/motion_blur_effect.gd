class_name MotionBlurEffect
extends CompositorEffect
## D-063: per-pixel motion blur (Godot 4 has none built in). Two compute passes after the
## transparent pass: one copy of the color buffer, then each pixel averages that copy
## along its motion vector (Forward+ velocity buffer, requested with needs_motion_vectors).
## Turned on/off with `enabled`; when off the Compositor skips it (no cost). Headless has
## no RenderingDevice: everything is guarded by `_rd == null`.

const COPY_SHADER: String = "res://src/core/motion_blur_copy.glsl"
const BLUR_SHADER: String = "res://src/core/motion_blur.glsl"
const GROUP_SIZE: int = 8
const PUSH_BYTES: int = 32
const FLOAT_BYTES: int = 4
const COLOR_FORMAT: RenderingDevice.DataFormat = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT

## [0, 1]: fraction of a reference frame the shutter stays open. Starts at the base of
## data/graficos.tres; MotionBlurDriver moves it with the heroine's speed (D-071).
var intensity: float = 0.5

var _params: GraphicsParams
var _rd: RenderingDevice
var _copy_file: RDShaderFile
var _blur_file: RDShaderFile
var _copy_shader: RID
var _blur_shader: RID
var _copy_pipeline: RID
var _blur_pipeline: RID
var _sampler: RID
var _temp: RID
var _temp_size: Vector2i = Vector2i.ZERO
var _copy_set: RID
var _blur_set: RID
## Textures the cached uniform sets were built with.
var _set_color: RID
var _set_velocity: RID
var _set_temp: RID
var _push: PackedByteArray = PackedByteArray()
var _ready_gpu: bool = false
var _failed: bool = false


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	_params = GraphicsParams.get_params()
	intensity = clampf(_params.motion_blur_intensity, 0.01, 1.0)
	_push.resize(PUSH_BYTES)
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	_copy_file = load(COPY_SHADER) as RDShaderFile
	_blur_file = load(BLUR_SHADER) as RDShaderFile


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or _rd == null:
		return
	if _temp.is_valid():
		_rd.free_rid(_temp)
	if _sampler.is_valid():
		_rd.free_rid(_sampler)
	# Freeing a shader also frees its pipelines and uniform sets.
	if _copy_shader.is_valid():
		_rd.free_rid(_copy_shader)
	if _blur_shader.is_valid():
		_rd.free_rid(_blur_shader)


## Render thread, once: shaders, pipelines and the sampler.
func _init_gpu() -> bool:
	if _ready_gpu:
		return true
	if _failed or _copy_file == null or _blur_file == null:
		return false
	_copy_shader = _rd.shader_create_from_spirv(_copy_file.get_spirv())
	_blur_shader = _rd.shader_create_from_spirv(_blur_file.get_spirv())
	if not _copy_shader.is_valid() or not _blur_shader.is_valid():
		_failed = true
		push_warning("motion blur: shader did not compile")
		return false
	_copy_pipeline = _rd.compute_pipeline_create(_copy_shader)
	_blur_pipeline = _rd.compute_pipeline_create(_blur_shader)
	var ss: RDSamplerState = RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = _rd.sampler_create(ss)
	_ready_gpu = true
	return true


func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if _rd == null or callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT or not _init_gpu():
		return
	if intensity <= 0.0:
		return  # D-071: heroine standing still, nothing to blur
	var buffers: RenderSceneBuffersRD = render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size: Vector2i = buffers.get_internal_size()
	if size.x <= 0 or size.y <= 0:
		return
	var color: RID = buffers.get_color_layer(0)
	var velocity: RID = buffers.get_velocity_layer(0)
	if not color.is_valid() or not velocity.is_valid():
		return
	_ensure_temp(size)
	_ensure_sets(color, velocity)
	_write_push(size)
	var gx: int = (size.x - 1) / GROUP_SIZE + 1
	var gy: int = (size.y - 1) / GROUP_SIZE + 1
	var cl: int = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _copy_pipeline)
	_rd.compute_list_bind_uniform_set(cl, _copy_set, 0)
	_rd.compute_list_set_push_constant(cl, _push, PUSH_BYTES)
	_rd.compute_list_dispatch(cl, gx, gy, 1)
	_rd.compute_list_end()
	cl = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _blur_pipeline)
	_rd.compute_list_bind_uniform_set(cl, _blur_set, 0)
	_rd.compute_list_set_push_constant(cl, _push, PUSH_BYTES)
	_rd.compute_list_dispatch(cl, gx, gy, 1)
	_rd.compute_list_end()


## The copy target, recreated only when the render size changes.
func _ensure_temp(size: Vector2i) -> void:
	if _temp.is_valid() and _temp_size == size:
		return
	if _temp.is_valid():
		_rd.free_rid(_temp)
	var fmt: RDTextureFormat = RDTextureFormat.new()
	fmt.format = COLOR_FORMAT
	fmt.width = size.x
	fmt.height = size.y
	fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	_temp = _rd.texture_create(fmt, RDTextureView.new())
	_temp_size = size


## Uniform sets, rebuilt only when a texture changed (resize) or the set was freed.
func _ensure_sets(color: RID, velocity: RID) -> void:
	var same: bool = color == _set_color and velocity == _set_velocity and _temp == _set_temp
	if same and _rd.uniform_set_is_valid(_copy_set) and _rd.uniform_set_is_valid(_blur_set):
		return
	if _copy_set.is_valid() and _rd.uniform_set_is_valid(_copy_set):
		_rd.free_rid(_copy_set)
	if _blur_set.is_valid() and _rd.uniform_set_is_valid(_blur_set):
		_rd.free_rid(_blur_set)
	_copy_set = _rd.uniform_set_create([
		_image(0, color),
		_image(1, _temp),
	], _copy_shader, 0)
	_blur_set = _rd.uniform_set_create([
		_sampled(0, _temp),
		_sampled(1, velocity),
		_image(2, color),
	], _blur_shader, 0)
	_set_color = color
	_set_velocity = velocity
	_set_temp = _temp


func _image(binding: int, tex: RID) -> RDUniform:
	var u: RDUniform = RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(tex)
	return u


func _sampled(binding: int, tex: RID) -> RDUniform:
	var u: RDUniform = RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(_sampler)
	u.add_id(tex)
	return u


## Push constants written in place (no per-frame allocation): size, velocity scale,
## sample count and the longest blur in UV units.
func _write_push(size: Vector2i) -> void:
	var fps: float = maxf(float(Engine.get_frames_per_second()), _params.motion_blur_reference_fps)
	var scale: float = intensity * fps / maxf(_params.motion_blur_reference_fps, 1.0)
	var longest: float = float(maxi(size.x, size.y))
	_push.encode_float(0, float(size.x))
	_push.encode_float(FLOAT_BYTES, float(size.y))
	_push.encode_float(FLOAT_BYTES * 2, scale)
	_push.encode_float(FLOAT_BYTES * 3, float(maxi(_params.motion_blur_samples, 2)))
	_push.encode_float(FLOAT_BYTES * 4, _params.motion_blur_max_pixels / longest)
