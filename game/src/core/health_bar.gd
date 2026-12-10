class_name HealthBar
extends Node3D
## Health bar above a unit, always facing the fixed isometric camera (D-003).
## Direct child "HealthBar" of every unit (Player and Unit). The node copies the
## active camera's global rotation every frame (one Basis write, no allocation),
## so it never inherits the unit's rotation. The fill is a child pivot scaled on x
## from the left edge; the HealthBar node itself is never scaled.
## Colors (D-019, D-042): ally blue for the player, enemy red for the others.

const WIDTH: float = 1.2
const HEIGHT: float = 0.2
const BORDER: float = 0.05
## Fill sits slightly in front of the background (toward the camera).
const FILL_DEPTH: float = 0.01
const MIN_FILL_SCALE: float = 0.001
const NODE_NAME: String = "HealthBar"

static var _back_mesh: QuadMesh
static var _fill_mesh: QuadMesh
static var _back_material: StandardMaterial3D
static var _fill_materials: Dictionary = {}

var _ratio: float = 1.0
var _fill_pivot: Node3D


## Builds a bar named HealthBar under `owner_unit`, `height` meters above its origin.
static func attach(owner_unit: Node3D, height: float, color: Color) -> HealthBar:
	var fill_mat: StandardMaterial3D = fill_material(color)
	var bar: HealthBar = HealthBar.new()
	bar.name = NODE_NAME
	bar.position = Vector3(0.0, height, 0.0)
	var back: MeshInstance3D = MeshInstance3D.new()
	back.name = "Back"
	back.mesh = _back_mesh
	back.material_override = back_material()
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.add_child(back)
	bar._fill_pivot = Node3D.new()
	bar._fill_pivot.name = "FillPivot"
	bar._fill_pivot.position = Vector3(-WIDTH * 0.5, 0.0, FILL_DEPTH)
	bar.add_child(bar._fill_pivot)
	var fill: MeshInstance3D = MeshInstance3D.new()
	fill.name = "Fill"
	fill.mesh = _fill_mesh
	fill.material_override = fill_mat
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar._fill_pivot.add_child(fill)
	owner_unit.add_child(bar)
	return bar


## Shared background material (same object on every bar; mode prewarm lists).
static func back_material() -> StandardMaterial3D:
	_ensure_shared()
	return _back_material


## Shared fill material of `color` (same object on every bar of that color).
static func fill_material(color: Color) -> StandardMaterial3D:
	_ensure_shared()
	var key: String = color.to_html()
	if not _fill_materials.has(key):
		_fill_materials[key] = _overlay_material(color, 1)
	return _fill_materials[key] as StandardMaterial3D


static func _ensure_shared() -> void:
	if _back_mesh != null:
		return
	_back_mesh = QuadMesh.new()
	_back_mesh.size = Vector2(WIDTH + BORDER * 2.0, HEIGHT + BORDER * 2.0)
	_fill_mesh = QuadMesh.new()
	_fill_mesh.size = Vector2(WIDTH, HEIGHT)
	# Left edge at the pivot so scaling x shrinks toward the left.
	_fill_mesh.center_offset = Vector3(WIDTH * 0.5, 0.0, 0.0)
	_back_material = _overlay_material(Palette.NEUTRO_ESCURO, 0)


## Unshaded, drawn over the models (no depth test) so the bar is never hidden.
static func _overlay_material(color: Color, priority: int) -> StandardMaterial3D:
	var m: StandardMaterial3D = Arena.material(color, true)
	m.no_depth_test = true
	m.render_priority = priority
	return m


## hp / max_hp shown by the bar (1 full, 0 empty).
func get_fill_ratio() -> float:
	return _ratio


func set_ratio(ratio: float) -> void:
	_ratio = clampf(ratio, 0.0, 1.0)
	visible = _ratio > 0.0
	if _fill_pivot != null:
		_fill_pivot.scale = Vector3(maxf(_ratio, MIN_FILL_SCALE), 1.0, 1.0)


func _ready() -> void:
	_face_camera()


func _process(_delta: float) -> void:
	_face_camera()


func _face_camera() -> void:
	if not is_inside_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		global_basis = cam.global_basis.orthonormalized()
