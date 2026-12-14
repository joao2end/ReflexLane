class_name KitingPuddle
extends Node3D
## D-105: the goo puddle left where a Gosmento's goo lands (tests/CONTRATO_monstros_escudo.md).
## A flat toxic-green pool of `radius` that lasts goo_puddle_seconds; KitingHazards counts its
## time, checks whether the heroine stands in it and slows/ticks her. Always drawn (also in
## the fog: a warning on the ground). Pooled. Visual: translucent glowing disc, a brighter
## rim and a few blobs that bubble slowly (scale only, no allocation per frame).

const HEIGHT: float = 0.03
const FILL_ALPHA: float = 0.55
const RIM_ALPHA: float = 0.9
const RIM_INNER: float = 0.92
const BUBBLES: int = 4
const BUBBLE_RADIUS: float = 0.16
const BUBBLE_HZ: float = 1.3
## The pool shrinks a little over its last FADE_SECONDS (its hit area stays `radius`).
const FADE_SECONDS: float = 0.4
const FADE_SCALE: float = 0.8
const SEGMENTS: int = 40

static var _disc_mesh: CylinderMesh
static var _rim_mesh: TorusMesh
static var _bubble_mesh: SphereMesh
static var _disc_mat: StandardMaterial3D
static var _rim_mat: StandardMaterial3D
static var _bubble_mat: StandardMaterial3D

var radius: float = 1.0
## Name of the thrower (take_hit source of the ticks).
var source: String = ""

var _left: float = 0.0
var _age: float = 0.0
var _body: Node3D
var _bubbles: Array[MeshInstance3D] = []


static func shared_materials() -> Array[Material]:
	_ensure_shared()
	return [_disc_mat, _rim_mat, _bubble_mat]


static func _ensure_shared() -> void:
	if _disc_mesh != null:
		return
	var goo: Color = ProjectileVfx.color_of(ProjectileVfx.STYLE_GOO)
	_disc_mesh = CylinderMesh.new()
	_disc_mesh.top_radius = 1.0
	_disc_mesh.bottom_radius = 1.0
	_disc_mesh.height = 0.02
	_disc_mesh.radial_segments = SEGMENTS
	_disc_mesh.rings = 1
	_rim_mesh = TorusMesh.new()
	_rim_mesh.inner_radius = RIM_INNER
	_rim_mesh.outer_radius = 1.0
	_rim_mesh.rings = SEGMENTS
	_rim_mesh.ring_segments = 6
	_bubble_mesh = SphereMesh.new()
	_bubble_mesh.radius = BUBBLE_RADIUS
	_bubble_mesh.height = BUBBLE_RADIUS * 2.0
	_bubble_mesh.radial_segments = 8
	_bubble_mesh.rings = 4
	_disc_mat = KitingGoo._glow(Palette.PLANTA_BASE.darkened(0.35), FILL_ALPHA, 0.7)
	_rim_mat = KitingGoo._glow(goo, RIM_ALPHA, 1.8)
	_bubble_mat = KitingGoo._glow(goo.lerp(Color.WHITE, 0.2), 0.8, 1.4)


func _init() -> void:
	_ensure_shared()
	name = "Puddle"
	_body = Node3D.new()
	_body.name = "Pool"
	_body.add_child(KitingGoo._mi(_disc_mesh, _disc_mat, "Disc"))
	var rim: MeshInstance3D = KitingGoo._mi(_rim_mesh, _rim_mat, "Rim")
	rim.position = Vector3(0.0, 0.01, 0.0)
	_body.add_child(rim)
	for i: int in BUBBLES:
		var b: MeshInstance3D = KitingGoo._mi(_bubble_mesh, _bubble_mat, "Bubble%d" % i)
		var a: float = TAU * float(i) / float(BUBBLES) + 0.4
		var d: float = 0.35 + 0.18 * float(i % 2)
		# In unit-radius space; the bubble meshes are flattened back by the pool scale.
		b.position = Vector3(cos(a) * d, 0.0, sin(a) * d)
		_body.add_child(b)
		_bubbles.append(b)
	add_child(_body)


## Sets up a puddle of `p_radius` m at `at` (ground point) for `seconds`; call before add_child.
func launch(at: Vector3, p_radius: float, seconds: float, by: String) -> void:
	radius = p_radius
	source = by
	_left = maxf(seconds, 0.0)
	_age = 0.0
	position = Vector3(at.x, at.y + HEIGHT, at.z)
	_body.scale = Vector3(radius, 1.0, radius)
	_pose()
	reset_physics_interpolation()


## Counts down; returns false once it is over.
func advance(delta: float) -> bool:
	_left = maxf(_left - delta, 0.0)
	_age += delta
	return _left > KitingGoo.FLOAT_EPS


## Bubbling and the final shrink (only when drawn).
func animate() -> void:
	_pose()


func _pose() -> void:
	var s: float = radius
	if _left < FADE_SECONDS:
		s *= lerpf(FADE_SCALE, 1.0, _left / FADE_SECONDS)
	_body.scale = Vector3(s, 1.0, s)
	for i: int in _bubbles.size():
		var w: float = 0.5 + 0.5 * sin((_age * BUBBLE_HZ + float(i) * 0.37) * TAU)
		# Undo the X/Z stretch of the pool so the bubbles stay round.
		var r: float = (0.5 + 0.5 * w) / maxf(s, 0.01)
		_bubbles[i].scale = Vector3(r, 0.5 + 0.5 * w, r)


func get_time_left() -> float:
	return _left


## Ground distance from the center to `p`.
func ground_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()
