class_name Arena
extends RefCounted
## Placeholder arena shared by the modes: environment, light, ground, fixed
## isometric camera (D-003) and a HUD label. Art comes later (docs/arte.md).

const ISO_PITCH_DEG: float = -55.0
const ISO_YAW_DEG: float = 45.0
const CAMERA_DISTANCE: float = 30.0
const SUN_ROTATION_DEG: Vector3 = Vector3(-60.0, 30.0, 0.0)
const AMBIENT_ENERGY: float = 0.35
const HUD_MARGIN: Vector2 = Vector2(16.0, 16.0)
const HUD_FONT_SIZE: int = 22


## Builds environment + ground + camera centered on `center`. Returns the camera.
static func build(parent: Node3D, center: Vector3, ground_size: Vector2, ortho_size: float) -> Camera3D:
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Palette.NEUTRO_ESCURO
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Palette.NEUTRO_CLARO
	e.ambient_light_energy = AMBIENT_ENERGY
	env.environment = e
	parent.add_child(env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = SUN_ROTATION_DEG
	sun.shadow_enabled = true
	parent.add_child(sun)

	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "Ground"
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = ground_size
	ground.mesh = plane
	ground.material_override = material(Palette.ARENA_CHAO)
	ground.position = Vector3(center.x, 0.0, center.z)
	parent.add_child(ground)

	var cam: Camera3D = Camera3D.new()
	cam.name = "Camera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ortho_size
	cam.rotation_degrees = Vector3(ISO_PITCH_DEG, ISO_YAW_DEG, 0.0)
	cam.position = center + cam.basis.z * CAMERA_DISTANCE
	parent.add_child(cam)
	cam.current = true
	return cam


static func material(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func capsule(radius: float, height: float) -> CapsuleMesh:
	var c: CapsuleMesh = CapsuleMesh.new()
	c.radius = radius
	c.height = height
	return c


## Adds a HUD label (does not block mouse input) and returns it.
static func build_hud(parent: Node) -> Label:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "Hud"
	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = HUD_MARGIN
	label.add_theme_color_override(&"font_color", Palette.NEUTRO_CLARO)
	label.add_theme_font_size_override(&"font_size", HUD_FONT_SIZE)
	layer.add_child(label)
	parent.add_child(layer)
	return label


## Converts a JSON-style [x, y, z] array to Vector3 (scenario setup).
static func to_vec3(v: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if v is Vector3:
		return v
	if v is Array:
		var a: Array = v
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback
