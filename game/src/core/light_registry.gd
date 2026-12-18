class_name LightRegistry
extends RefCounted
## D-141 + D-144: the lights that reveal enemies (the heroine's light and the pooled effect
## lights, mirrored by DynamicLights.bind_registry). Fixed capacity with slots allocated up
## front: lighting, moving, sampling and removing allocate nothing (D-002). A light is a point
## on the ground (x, z; height ignored) with a radius and a normalized intensity (1 = lights
## fully, not the Godot light_energy), falling as LightConcealment.point_light.
## Contract: tests/CONTRATO_ocultacao_luz_d141.md.

const CAPACITY: int = 32
const NO_NODE: int = 0

var _params: LightConcealmentParams
var _active: PackedByteArray = PackedByteArray()
var _pos: PackedVector3Array = PackedVector3Array()
var _radius: PackedFloat32Array = PackedFloat32Array()
var _intensity: PackedFloat32Array = PackedFloat32Array()
## Instance id of the followed Node3D (0 = a fixed light).
var _follow: PackedInt64Array = PackedInt64Array()
var _count: int = 0
## One past the highest slot ever used since the last clear (sample scans only up to it).
var _high: int = 0


func _init(params: LightConcealmentParams = null) -> void:
	_params = params if params != null else LightConcealmentParams.get_default()
	_active.resize(CAPACITY)
	_pos.resize(CAPACITY)
	_radius.resize(CAPACITY)
	_intensity.resize(CAPACITY)
	_follow.resize(CAPACITY)
	clear()


func get_params() -> LightConcealmentParams:
	return _params


## A fixed light; -1 when full or radius <= 0.
func add_light(pos: Vector3, radius: float, intensity: float) -> int:
	var i: int = _free_slot(radius)
	if i < 0:
		return -1
	_pos[i] = pos
	_radius[i] = radius
	_intensity[i] = intensity
	_follow[i] = NO_NODE
	return i


## A light at `node` (read on each sample); a freed node lights nothing.
func add_follow_light(node: Node3D, radius: float, intensity: float) -> int:
	if node == null:
		return -1
	var i: int = _free_slot(radius)
	if i < 0:
		return -1
	_pos[i] = node.global_position if node.is_inside_tree() else node.position
	_radius[i] = radius
	_intensity[i] = intensity
	_follow[i] = node.get_instance_id()
	return i


func set_light(id: int, pos: Vector3, radius: float, intensity: float) -> void:
	if not is_active(id):
		return
	_pos[id] = pos
	_radius[id] = radius
	_intensity[id] = intensity
	_follow[id] = NO_NODE


func set_light_intensity(id: int, intensity: float) -> void:
	if is_active(id):
		_intensity[id] = intensity


func remove_light(id: int) -> void:
	if not is_active(id):
		return
	_active[id] = 0
	_follow[id] = NO_NODE
	_count -= 1


func clear() -> void:
	for i: int in CAPACITY:
		_active[i] = 0
		_follow[i] = NO_NODE
		_intensity[i] = 0.0
	_count = 0
	_high = 0


func is_active(id: int) -> bool:
	return id >= 0 and id < CAPACITY and _active[id] != 0


func get_count() -> int:
	return _count


func get_capacity() -> int:
	return CAPACITY


func get_light_position(id: int) -> Vector3:
	if not is_active(id):
		return Vector3.ZERO
	_update_follow(id)
	return _pos[id]


func get_light_radius(id: int) -> float:
	return _radius[id] if is_active(id) else 0.0


func get_light_intensity(id: int) -> float:
	return _intensity[id] if is_active(id) else 0.0


## Sum of the active lights at `pos` (ground distance), capped at 1.
func sample(pos: Vector3) -> float:
	if _count == 0:
		return 0.0
	var total: float = 0.0
	for i: int in _high:
		if _active[i] == 0 or _intensity[i] <= 0.0:
			continue
		if _follow[i] != NO_NODE and not _update_follow(i):
			continue
		var lp: Vector3 = _pos[i]
		var dx: float = pos.x - lp.x
		var dz: float = pos.z - lp.z
		var r: float = _radius[i]
		if dx * dx + dz * dz >= r * r:
			continue
		total += LightConcealment.point_light(_params, sqrt(dx * dx + dz * dz), r, _intensity[i])
		if total >= 1.0:
			return 1.0
	return minf(total, 1.0)


func _free_slot(radius: float) -> int:
	if radius <= 0.0:
		return -1
	for i: int in CAPACITY:
		if _active[i] == 0:
			_active[i] = 1
			_count += 1
			_high = maxi(_high, i + 1)
			return i
	return -1


## Refreshes the position of a following light; false when its node is gone.
func _update_follow(i: int) -> bool:
	var fid: int = _follow[i]
	if fid == NO_NODE:
		return true
	var n: Node3D = instance_from_id(fid) as Node3D
	if n == null:
		return false
	_pos[i] = n.global_position if n.is_inside_tree() else n.position
	return true
