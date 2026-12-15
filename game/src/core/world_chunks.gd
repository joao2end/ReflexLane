class_name WorldChunks
extends Node
## D-115: the open world drawn by chunks (tests/CONTRATO_mundo_aberto.md). The world is cut in
## chunk_size squares (chunk (i, j) covers bounds.position + (i, j) * chunk_size). Only the
## chunks near the focus of the active camera (rect distance <= chunk_active_radius; kept
## until chunk_size / 2 farther, hysteresis) are drawn: the blockers (ARENA_NODE) and the
## decoration (DECORATION_NODE) of those chunks, one MultiMeshInstance3D per model and
## layer, its buffer the active chunks' instances (an inactive chunk has nothing in the
## tree). The per-chunk transform buffers are built once per world (cached in it); a change
## of the active set only concatenates them and uploads one buffer per model. The two layers
## never process; this node only reads the camera every frame (no allocation) and rebuilds
## when the active set changes.

const NODE_NAME: String = "Blocos"
const ARENA_NODE: String = "Arena3D"
const DECORATION_NODE: String = "Decoracao3D"
const META_CHUNKS: String = "_chunk_buffers"
const FLOATS: int = DecorationBuilder.FLOATS_PER_XFORM
## The focus is re-evaluated after it moved this much (m).
const FOCUS_EPS: float = 0.5
## Models whose blockers cast shadows (rocks; bushes stay flat-lit, half the draws).
const BLOCKER_SHADOWS: bool = true

## D-117: the camera focus is on the plane at this node's height (the heroine); null = y 0.
var follow: Node3D = null
var _bounds: Rect2 = Rect2()
var _cs: float = 16.0
var _radius: float = 60.0
var _ni: int = 0
var _nj: int = 0
## Per layer: {model id: {chunk index: PackedFloat32Array}} and the MultiMeshes by model.
var _bufs: Array = []
var _mms: Array[Dictionary] = []
var _active: Array[Vector2i] = []
var _active_set: PackedByteArray = PackedByteArray()
var _last_focus: Vector2 = Vector2.INF
var _scratch: PackedByteArray = PackedByteArray()


## Builds Arena3D and Decoracao3D under `parent` for `world` (generate_world) and this node.
static func attach(parent: Node3D, world: Dictionary, library: TerrainLibrary, rules: SemanticMapRules,
		focus: Vector2) -> WorldChunks:
	var c: WorldChunks = WorldChunks.new()
	c.name = NODE_NAME
	c._bounds = (world["map"] as TerrainMap).bounds
	c._cs = rules.chunk_size
	c._radius = rules.chunk_active_radius
	c._ni = maxi(roundi(c._bounds.size.x / c._cs), 1)
	c._nj = maxi(roundi(c._bounds.size.y / c._cs), 1)
	c._active_set.resize(c._ni * c._nj)
	c._active_set.fill(0)
	c._scratch.resize(c._ni * c._nj)
	if not world.has(META_CHUNKS):
		world[META_CHUNKS] = [c._split(world["blockers"]), c._split(world["items"])]
	c._bufs = world[META_CHUNKS]
	var shadows: Array = world.get("shadows", [])
	var arena: Node3D = Node3D.new()
	arena.name = ARENA_NODE
	parent.add_child(arena)
	var deco: Node3D = Node3D.new()
	deco.name = DECORATION_NODE
	parent.add_child(deco)
	c._mms.append(c._layer(arena, c._bufs[0], library, func(_id: String) -> bool: return BLOCKER_SHADOWS))
	c._mms.append(c._layer(deco, c._bufs[1], library, func(id: String) -> bool: return shadows.has(id)))
	parent.add_child(c)
	c.update_focus(focus)
	return c


## Chunks drawn now, sorted (j, then i).
func get_active_chunks() -> Array[Vector2i]:
	return _active.duplicate()


func get_chunk_size() -> float:
	return _cs


## Re-evaluates the active chunks around `f` (world x, z); rebuilds the layers on a change.
func update_focus(f: Vector2) -> void:
	_last_focus = f
	var changed: bool = false
	for j: int in _nj:
		for i: int in _ni:
			var k: int = j * _ni + i
			var d: float = _rect_dist(i, j, f)
			var on: int = _active_set[k]
			if d <= _radius:
				on = 1
			elif d > _radius + _cs * 0.5:
				on = 0
			_scratch[k] = on
			if on != _active_set[k]:
				changed = true
	if not changed and not _active.is_empty():
		return
	var t: PackedByteArray = _active_set
	_active_set = _scratch
	_scratch = t
	_active.clear()
	for j: int in _nj:
		for i: int in _ni:
			if _active_set[j * _ni + i] == 1:
				_active.append(Vector2i(i, j))
	_rebuild()


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var o: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	if absf(fwd.y) < 0.0001:
		return
	var t: float = ((follow.global_position.y if follow != null else 0.0) - o.y) / fwd.y
	var f: Vector2 = Vector2(o.x + fwd.x * t, o.z + fwd.z * t)
	if f.distance_squared_to(_last_focus) >= FOCUS_EPS * FOCUS_EPS:
		update_focus(f)


func _rect_dist(i: int, j: int, p: Vector2) -> float:
	var x0: float = _bounds.position.x + float(i) * _cs
	var z0: float = _bounds.position.y + float(j) * _cs
	var dx: float = maxf(maxf(x0 - p.x, 0.0), p.x - (x0 + _cs))
	var dz: float = maxf(maxf(z0 - p.y, 0.0), p.y - (z0 + _cs))
	return sqrt(dx * dx + dz * dz)


## {model: {chunk index: buffer}} of `items` (by the chunk holding each origin).
func _split(items: Array) -> Dictionary:
	var out: Dictionary = {}
	for v: Variant in items:
		var it: Dictionary = v
		var id: String = str(it.get(DecorationBuilder.FIELD_MODEL, ""))
		var i: int = clampi(floori((float(it.get("x", 0.0)) - _bounds.position.x) / _cs), 0, _ni - 1)
		var j: int = clampi(floori((float(it.get("z", 0.0)) - _bounds.position.y) / _cs), 0, _nj - 1)
		var k: int = j * _ni + i
		if not out.has(id):
			out[id] = {}
		var per: Dictionary = out[id]
		var buf: PackedFloat32Array = per.get(k, PackedFloat32Array())
		var xf: Transform3D = DecorationBuilder.item_transform(it)
		for row: int in 3:
			buf.append(xf.basis.x[row])
			buf.append(xf.basis.y[row])
			buf.append(xf.basis.z[row])
			buf.append(xf.origin[row])
		per[k] = buf
	return out


## One empty MultiMeshInstance3D per model of `bufs` under `root`: {model: MultiMesh}.
func _layer(root: Node3D, bufs: Dictionary, library: TerrainLibrary, shadow: Callable) -> Dictionary:
	var out: Dictionary = {}
	var ids: Array = bufs.keys()
	ids.sort()
	for id: Variant in ids:
		var opts: Dictionary = {DecorationBuilder.OPT_SHADOWS: bool(shadow.call(str(id)))}
		var mmi: MultiMeshInstance3D = DecorationBuilder.place(root, str(id), [], library, opts)
		if mmi != null:
			# D-123: still models; with interpolation on, reordering the buffer when the active
			# chunks change drew each instance between another one's old place and its new one.
			mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			out[str(id)] = mmi.multimesh
	return out


func _rebuild() -> void:
	for layer: int in _mms.size():
		var mms: Dictionary = _mms[layer]
		var bufs: Dictionary = _bufs[layer]
		for id: Variant in mms:
			var per: Dictionary = bufs[id]
			var buf: PackedFloat32Array = PackedFloat32Array()
			for c: Vector2i in _active:
				var k: int = c.y * _ni + c.x
				if per.has(k):
					buf.append_array(per[k])
			var mm: MultiMesh = mms[id]
			mm.instance_count = buf.size() / FLOATS
			if buf.size() > 0:
				mm.buffer = buf
