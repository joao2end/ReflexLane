extends Node3D
## D-122 / D-125: live background of the main menu. A small daytime low-poly clearing of the
## game world (grass, stones, a few trees, the heroine idle in the middle) seen by a camera
## in a slow orbit. Built once in _ready from a FIXED layout (no randomness: same scene on
## every open) with the game's nature models, one MultiMesh per model (D-002: few draws, no
## collision); the per-frame work is only the orbit (no allocation).
## "Fireflies" in the contract are daytime pollen motes here (D-125: no glow).
## Contract: tests/CONTRATO_menu_d122.md.

const HERO_MODEL: PackedScene = preload("res://assets/models/heroina.glb")
const HERO_ANIM: StringName = &"idle"
const HERO_POS: Vector3 = Vector3(0.0, 0.0, 0.0)
const HERO_YAW_DEG: float = 25.0
const CENTER: Vector3 = Vector3.ZERO
## Orbit: radius and height of the camera, point it looks at, speed (rad/s), start angle.
const ORBIT_RADIUS: float = 7.0
const ORBIT_HEIGHT: float = 2.4
const LOOK_HEIGHT: float = 1.0
const ORBIT_SPEED: float = 0.05
const ORBIT_START: float = 0.6
const CAMERA_FOV: float = 50.0
## Sideways lens shift (m): the clearing sits right of the menu panel, the view keeps aiming
## at the center (no rotation).
const CAMERA_H_OFFSET: float = -3.6
const GROUND_SIZE: float = 90.0
## Dirt patches: [x, z, radius].
const DIRT: Array = [[0.0, 0.0, 2.2], [-3.2, 1.6, 1.1], [2.6, -2.4, 0.9]]
## Fixed layout: [model, x, z, yaw degrees, scale]. Near the center only low props (the camera
## orbits at ORBIT_RADIUS), the trees and bushes stand past the orbit as the backdrop.
const LAYOUT: Array = [
	["Rock_1", 2.1, 1.4, 20.0, 1.0], ["Rock_3", -2.4, -1.2, 75.0, 1.1], ["Rock_5", 3.6, -1.0, 140.0, 1.0],
	["Rock_Moss_2", -1.6, 2.9, 200.0, 1.2], ["Rock_Moss_2", 1.2, -3.6, 299.0, 0.9],
	["Rock_3", -3.9, 3.4, 10.0, 0.8], ["TreeStump_Moss", -3.4, -3.1, 45.0, 1.0],
	["WoodLog", 3.7, 2.9, 110.0, 0.9],
	["Flowers", 1.5, 2.6, 0.0, 1.0], ["Flowers", -2.6, 0.6, 90.0, 0.9], ["Flowers", 0.4, -2.3, 180.0, 1.0],
	["Plant_1", -0.9, -3.9, 60.0, 1.0], ["Plant_3", 4.4, 0.6, 15.0, 0.9],
	["Grass_Short", 1.3, 0.9, 0.0, 1.2], ["Grass_Short", -1.4, 1.2, 40.0, 1.2], ["Grass_Short", 0.6, -1.5, 80.0, 1.2],
	["Grass_Short", -1.0, -1.9, 120.0, 1.2], ["Grass_Short", 2.7, -0.3, 160.0, 1.2], ["Grass_Short", -2.9, -0.4, 200.0, 1.2],
	["Grass_Short", 2.2, 3.6, 240.0, 1.2], ["Grass_Short", -0.3, 3.8, 280.0, 1.2], ["Grass_Short", -4.1, 1.9, 320.0, 1.2],
	["Grass_Short", 4.0, -2.9, 10.0, 1.2], ["Grass_Short", -2.4, -3.8, 50.0, 1.2], ["Grass_Short", 3.1, 1.9, 90.0, 1.2],
	["Grass", 4.6, 3.9, 30.0, 1.0], ["Grass", -4.6, -1.8, 70.0, 1.0], ["Grass_2", 0.8, 4.6, 110.0, 1.0],
	["Grass_2", -3.6, 4.4, 150.0, 1.0], ["Grass", 4.9, -1.9, 190.0, 1.0], ["Grass_2", -0.6, -4.8, 230.0, 1.0],
	["Bush_1", 10.5, 3.0, 0.0, 1.3], ["Bush_2", -10.8, -2.5, 80.0, 1.4], ["BushBerries_1", 3.5, 10.6, 160.0, 1.3],
	["Bush_1", -4.0, -10.9, 240.0, 1.2], ["Bush_2", 8.2, -8.4, 299.0, 1.3], ["BushBerries_1", -8.6, 7.9, 30.0, 1.2],
	["Rock_Moss_2", 11.6, -3.4, 0.0, 2.4], ["Rock_3", -11.2, 4.6, 90.0, 2.2],
	["CommonTree_1", 14.0, 2.5, 0.0, 1.35], ["CommonTree_3", 6.5, 14.2, 70.0, 1.3], ["PineTree_2", -6.0, 15.5, 140.0, 1.3],
	["BirchTree_2", -14.5, 5.5, 210.0, 1.2], ["CommonTree_1", -15.0, -5.0, 280.0, 1.35], ["PineTree_2", -7.0, -14.5, 350.0, 1.3],
	["CommonTree_3", 4.5, -15.0, 40.0, 1.3], ["BirchTree_2", 12.8, -9.5, 110.0, 1.2], ["CommonTree_1", 21.0, 12.0, 180.0, 1.5],
	["PineTree_2", -20.0, -14.0, 250.0, 1.5],
]
## Models that cast a shadow (the tall ones); the small props do not (D-002).
const SHADOW_MODELS: PackedStringArray = ["CommonTree_1", "CommonTree_3", "PineTree_2", "BirchTree_2"]
## Daytime light, sky and colors: res://data/menu_fundo.tres (MenuFundoParams).
## Pollen motes drifting in the light (the contract's "fireflies"): count, box, look.
const MOTES: int = 24
const MOTE_BOX: Vector3 = Vector3(5.0, 1.0, 5.0)
const MOTE_HEIGHT: float = 1.6
const MOTE_SIZE: float = 0.07
const MOTE_TEXTURE_PX: int = 32
const MOTE_LIFETIME: float = 6.0

var _p: MenuFundoParams = MenuFundoParams.get_default()
var _camera: Camera3D
var _hero: Node3D
var _hero_player: AnimationPlayer
var _angle: float = ORBIT_START
var _props: int = 0
var _motes: GPUParticles3D


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_props()
	_build_hero()
	_build_motes()
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = CAMERA_FOV
	_camera.h_offset = CAMERA_H_OFFSET
	_camera.current = true
	add_child(_camera)
	_place_camera()


func _process(delta: float) -> void:
	advance(delta)


func get_camera() -> Camera3D:
	return _camera


func get_center() -> Vector3:
	return CENTER


func get_orbit_speed() -> float:
	return ORBIT_SPEED


## One orbit step: same radius and height, always aiming at the center.
func advance(delta: float) -> void:
	_angle = wrapf(_angle + ORBIT_SPEED * delta, 0.0, TAU)
	_place_camera()


func get_hero() -> Node3D:
	return _hero


func get_hero_animation() -> StringName:
	return HERO_ANIM


func get_firefly_count() -> int:
	return _motes.amount if _motes != null else 0


func get_prop_count() -> int:
	return _props


## Hash of the fixed layout (same value on every instance).
func get_layout_signature() -> int:
	return hash([LAYOUT, DIRT, HERO_POS, HERO_YAW_DEG])


func _place_camera() -> void:
	if _camera == null:
		return
	var p: Vector3 = CENTER + Vector3(cos(_angle) * ORBIT_RADIUS, ORBIT_HEIGHT, sin(_angle) * ORBIT_RADIUS)
	_camera.transform = Transform3D(Basis.IDENTITY, p).looking_at(CENTER + Vector3(0.0, LOOK_HEIGHT, 0.0), Vector3.UP)


func _build_environment() -> void:
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = _p.sky_top_color
	sky_mat.sky_horizon_color = _p.sky_horizon_color
	sky_mat.ground_horizon_color = _p.sky_horizon_color
	sky_mat.ground_bottom_color = _p.ground_bottom_color
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = _p.ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = _p.fog_color
	env.fog_density = _p.fog_density
	var world: WorldEnvironment = WorldEnvironment.new()
	world.name = "Ambiente"
	world.environment = env
	add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sol"
	sun.rotation_degrees = _p.sun_rotation_deg
	sun.light_color = _p.sun_color
	sun.light_energy = _p.sun_energy
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)


func _build_ground() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	plane.material = _flat_material(_p.ground_color)
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "Chao"
	ground.mesh = plane
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 14
	disc.rings = 1
	disc.material = _flat_material(_p.dirt_color)
	var xfs: Array = []
	for d: Array in DIRT:
		var r: float = float(d[2])
		xfs.append(Transform3D(Basis.from_scale(Vector3(r, 1.0, r * 0.8)), Vector3(float(d[0]), 0.005, float(d[1]))))
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = disc
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Terra"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_props() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Natureza"
	add_child(root)
	var by_model: Dictionary = {}
	var order: Array[String] = []
	for item: Array in LAYOUT:
		var id: String = str(item[0])
		if not by_model.has(id):
			by_model[id] = []
			order.append(id)
		var s: float = float(item[4])
		var basis: Basis = Basis(Vector3.UP, deg_to_rad(float(item[3]))).scaled(Vector3(s, s, s))
		(by_model[id] as Array).append(Transform3D(basis, Vector3(float(item[1]), 0.0, float(item[2]))))
	for id: String in order:
		var opts: Dictionary = {DecorationBuilder.OPT_SHADOWS: SHADOW_MODELS.has(id)}
		var mmi: MultiMeshInstance3D = DecorationBuilder.place(root, id, by_model[id], null, opts)
		if mmi != null:
			_props += (by_model[id] as Array).size()


func _build_hero() -> void:
	_hero = Node3D.new()
	_hero.name = "Heroina"
	_hero.position = HERO_POS
	_hero.rotation_degrees = Vector3(0.0, HERO_YAW_DEG, 0.0)
	add_child(_hero)
	var model: Node3D = HERO_MODEL.instantiate() as Node3D
	_hero.add_child(model)
	var found: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		return
	_hero_player = found[0] as AnimationPlayer
	if _hero_player.has_animation(HERO_ANIM):
		_hero_player.get_animation(HERO_ANIM).loop_mode = Animation.LOOP_LINEAR
		_hero_player.play(HERO_ANIM)


func _build_motes() -> void:
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = MOTE_BOX
	pm.gravity = Vector3.ZERO
	pm.direction = Vector3(0.3, 1.0, 0.2)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.2
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color.TRANSPARENT)
	ramp.set_color(1, Color.TRANSPARENT)
	ramp.add_point(0.25, Color.WHITE)
	ramp.add_point(0.75, Color.WHITE)
	var tex: GradientTexture1D = GradientTexture1D.new()
	tex.gradient = ramp
	pm.color_ramp = tex
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = _p.mote_color
	mat.albedo_texture = _soft_dot()  # round, soft edged (a bare quad reads as a square pixel)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(MOTE_SIZE, MOTE_SIZE)
	quad.material = mat
	_motes = GPUParticles3D.new()
	_motes.name = "Polen"
	_motes.amount = MOTES
	_motes.lifetime = MOTE_LIFETIME
	_motes.preprocess = MOTE_LIFETIME
	_motes.fixed_fps = 30
	_motes.process_material = pm
	_motes.draw_pass_1 = quad
	_motes.position = CENTER + Vector3(0.0, MOTE_HEIGHT, 0.0)
	_motes.visibility_aabb = AABB(-MOTE_BOX * 2.0, MOTE_BOX * 4.0)
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes)


static func _soft_dot() -> GradientTexture2D:
	var g: Gradient = Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color.TRANSPARENT)
	var t: GradientTexture2D = GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = MOTE_TEXTURE_PX
	t.height = MOTE_TEXTURE_PX
	return t


static func _flat_material(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m
