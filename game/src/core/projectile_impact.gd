class_name ProjectileImpact
extends Node3D
## D-073: the short hit flash of a projectile (tests/CONTRATO_projeteis_vfx.md): a glowing
## camera-facing flash that pops and fades plus a one-shot burst of sparks, in the colors
## of the projectile's style. Pooled by ProjectileImpacts (hidden when idle, never freed).
## D-002: play() only swaps shared, prewarmed resources; the per-frame tick allocates nothing.

const GROUP: StringName = &"projectile_impact"
const SECONDS: float = 0.32
## Flash quad scale (x the size) from the hit to the end, and the height above the ground.
const FLASH_START: float = 0.6
const FLASH_PEAK: float = 1.35
const FLASH_PEAK_AT: float = 0.25
const HEIGHT: float = 0.9
const BURST_AMOUNT: int = 14
const BURST_LIFETIME: float = 0.3
const BURST_BOX: float = 2.0

var _flash: MeshInstance3D
var _burst: GPUParticles3D
var _left: float = 0.0
var _size: float = 1.0
var _style: int = ProjectileVfx.STYLE_FLAME


func _init() -> void:
	name = "Impact"
	add_to_group(GROUP)
	visible = false
	set_physics_process(false)
	_flash = MeshInstance3D.new()
	_flash.name = "Flash"
	_flash.mesh = ProjectileVfx.core_quad()
	_flash.material_override = ProjectileVfx.core_material(ProjectileVfx.STYLE_FLAME)
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)
	_burst = GPUParticles3D.new()
	_burst.name = "Burst"
	_burst.amount = BURST_AMOUNT
	_burst.lifetime = BURST_LIFETIME
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.local_coords = false
	_burst.fixed_fps = 0
	_burst.emitting = false
	_burst.visibility_aabb = AABB(-Vector3.ONE * BURST_BOX, Vector3.ONE * BURST_BOX * 2.0)
	_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burst.process_material = ProjectileVfx.burst_process(ProjectileVfx.STYLE_FLAME)
	_burst.draw_pass_1 = ProjectileVfx.spark_quad(ProjectileVfx.STYLE_FLAME)
	add_child(_burst)


## Shows the impact of `style` at the ground point `at` (`size` x the base size).
func play(at: Vector3, style: int, size: float) -> void:
	_size = maxf(size, 0.3)
	_style = style
	_flash.material_override = ProjectileVfx.impact_material(style)
	_burst.process_material = ProjectileVfx.burst_process(style)
	_burst.draw_pass_1 = ProjectileVfx.spark_quad(style)
	position = Vector3(at.x, HEIGHT, at.z)
	scale = Vector3.ONE * _size
	reset_physics_interpolation()
	_left = SECONDS
	_flash.scale = Vector3.ONE * FLASH_START
	_flash.set_instance_shader_parameter(&"fade", 1.0)
	visible = true
	_burst.emitting = true
	_burst.restart()
	set_physics_process(true)


## D-126: style of the projectile that hit ("" for non-weapon styles) and the impact kind.
func get_style_id() -> String:
	return ProjectileVfx.style_id_of(_style)


func get_impact_id() -> String:
	return ProjectileVfx.impact_id_of(_style)


func is_playing() -> bool:
	return visible


func time_left() -> float:
	return _left


func stop() -> void:
	_left = 0.0
	visible = false
	_burst.emitting = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		stop()
		return
	var k: float = 1.0 - _left / SECONDS
	var grow: float = minf(k / FLASH_PEAK_AT, 1.0)
	_flash.scale = Vector3.ONE * lerpf(FLASH_START, FLASH_PEAK, 1.0 - (1.0 - grow) * (1.0 - grow))
	_flash.set_instance_shader_parameter(&"fade", 1.0 - k * k)
