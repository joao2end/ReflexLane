extends Node3D
## Harness scene (not game code). Builds an isometric test arena procedurally.
## User args:
##   --stress=N            spawn N moving agents (default 6)
##   --asset=res://...glb  show one model in the center instead of a capsule
##   --anim=name           animation to play on the asset (default: idle if present)
## Deterministic: fixed RNG seed; motion driven by frame count, so Movie Maker
## screenshots are reproducible for visual regression.

const ISO_PITCH_DEG: float = -55.0
const ISO_YAW_DEG: float = 45.0
const CAMERA_DISTANCE: float = 22.0

var _agents: Array[Node3D] = []
var _phases: PackedFloat32Array = PackedFloat32Array()
var _frame: int = 0


func _ready() -> void:
	var stress: int = 6
	var asset_path: String = ""
	var anim: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--stress="):
			stress = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--asset="):
			asset_path = arg.get_slice("=", 1)
		elif arg.begins_with("--anim="):
			anim = arg.get_slice("=", 1)
	_build_environment()
	_build_camera(asset_path != "")
	if asset_path != "":
		_show_asset(asset_path, anim)
	_spawn_agents(stress)


func _build_environment() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Palette.NEUTRO_ESCURO
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Palette.NEUTRO_CLARO
	e.ambient_light_energy = 0.35
	env.environment = e
	add_child(env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)

	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	ground.mesh = plane
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Palette.ARENA_CHAO
	ground.material_override = mat
	add_child(ground)


func _build_camera(close_up: bool) -> void:
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 6.0 if close_up else 24.0
	cam.rotation_degrees = Vector3(ISO_PITCH_DEG, ISO_YAW_DEG, 0.0)
	var target: Vector3 = Vector3(0.0, 1.0 if close_up else 0.0, 0.0)
	cam.position = target + cam.basis.z * CAMERA_DISTANCE
	add_child(cam)
	cam.current = true


func _show_asset(path: String, anim: String) -> void:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		push_error("smoke: cannot load asset %s" % path)
		return
	var inst: Node3D = scene.instantiate() as Node3D
	add_child(inst)
	var players: Array[Node] = inst.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var ap: AnimationPlayer = players[0] as AnimationPlayer
	var names: PackedStringArray = ap.get_animation_list()
	var chosen: String = anim
	if chosen == "" and names.has("idle"):
		chosen = "idle"
	if chosen != "" and names.has(chosen):
		ap.play(chosen)
	print("smoke: animations = ", names)


func _spawn_agents(count: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1337
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.4
	var mat_enemy: StandardMaterial3D = StandardMaterial3D.new()
	mat_enemy.albedo_color = Palette.TIME_INIMIGO
	for i: int in count:
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = capsule
		m.material_override = mat_enemy
		m.position = Vector3(rng.randf_range(-12.0, 12.0), 0.7, rng.randf_range(-12.0, 12.0))
		add_child(m)
		_agents.append(m)
		_phases.append(rng.randf_range(0.0, TAU))


func _process(_delta: float) -> void:
	_frame += 1
	if PerfProbe.is_active() and _frame % 10 == 0:
		PerfProbe.mark_input(&"smoke_move")
	var t: float = float(_frame) / 60.0
	for i: int in _agents.size():
		var a: Node3D = _agents[i]
		var p: float = _phases[i] + t
		a.position.x += cos(p) * 0.05
		a.position.z += sin(p) * 0.05
	if PerfProbe.is_active() and _frame % 10 == 0:
		PerfProbe.mark_response(&"smoke_move")
