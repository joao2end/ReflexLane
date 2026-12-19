class_name WorldChunks
extends Node
## D-115: the open world drawn by chunks (tests/CONTRATO_mundo_aberto.md). The world is cut in
## chunk_size squares (chunk (i, j) covers bounds.position + (i, j) * chunk_size). Only the
## chunks near the focus of the active camera (rect distance <= chunk_active_radius; kept
## until chunk_size / 2 farther, hysteresis) are shown: the blockers (ARENA_NODE) and the
## decoration (DECORATION_NODE).
## D-129 (tests/CONTRATO_blocos_d129.md): every chunk is built whole while loading (build_step,
## a few chunks per loading step): one Node3D per chunk and layer holding one
## MultiMeshInstance3D per model with that chunk's instances, buffer sent once. Walking only
## shows or hides the chunk nodes (no node created or freed, no buffer sent, nothing reordered);
## get_stats() counts it. The layers never process and are not physics-interpolated (D-123);
## this node only reads the camera every frame (no allocation).

const NODE_NAME: String = "Blocos"
const ARENA_NODE: String = "Arena3D"
const DECORATION_NODE: String = "Decoracao3D"
const META_CHUNKS: String = "_chunk_buffers"
const FLOATS: int = DecorationBuilder.FLOATS_PER_XFORM
## The focus is re-evaluated after it moved this much (m).
const FOCUS_EPS: float = 0.5
## D-119: blockers cast shadows only for the models marked in the data (AssetModule.cast_shadow:
## the tall rocks, statues and trees); low rocks, bushes and cliffs stay flat-lit (half the draws).

## D-117: the camera focus is on the plane at this node's height (the heroine); null = y 0.
var follow: Node3D = null
var _bounds: Rect2 = Rect2()
var _cs: float = 16.0
var _radius: float = 60.0
var _ni: int = 0
var _nj: int = 0
## Per layer: {model id: {chunk index: PackedFloat32Array}}, its root, the chunk nodes (one per
## chunk index, null where the chunk has nothing) and the chunks still to build.
var _bufs: Array = []
var _roots: Array[Node3D] = []
var _nodes: Array = []
var _todo: PackedInt32Array = PackedInt32Array()
var _library: TerrainLibrary
## D-151: the world (its rock materials and stone meshes, RockTexture.world_mesh).
var _world: Dictionary = {}
var _shadows: Array = []
var _materials: Array[Material] = []
var _mat_ids: PackedStringArray = []
var _mat_next: int = 0
var _stats: Dictionary = {"activations": 0, "deactivations": 0, "nodes_created": 0, "nodes_freed": 0,
	"buffer_uploads": 0, "instances_uploaded": 0}
var _active: Array[Vector2i] = []
var _active_set: PackedByteArray = PackedByteArray()
var _last_focus: Vector2 = Vector2.INF
var _scratch: PackedByteArray = PackedByteArray()


## Adds Arena3D, Decoracao3D and this node under `parent` for `world` (generate_world). The chunks
## are built by build_step (all at once with `build_all`).
static func attach(parent: Node3D, world: Dictionary, library: TerrainLibrary, rules: SemanticMapRules,
		focus: Vector2, build_all: bool = true, defer_materials: bool = false) -> WorldChunks:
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
	c._library = library
	c._world = world
	if not world.has(META_CHUNKS):
		world[META_CHUNKS] = [c._split(world["blockers"]), c._split(world["items"])]
	c._bufs = world[META_CHUNKS]
	c._shadows = world.get("shadows", [])
	for layer_name: String in [ARENA_NODE, DECORATION_NODE]:
		var root: Node3D = Node3D.new()
		root.name = layer_name
		parent.add_child(root)
		c._roots.append(root)
		c._count_node()
		var per: Array = []
		per.resize(c._ni * c._nj)
		c._nodes.append(per)
	c._list_material_ids()
	if not defer_materials:
		c.collect_materials_step(INF)
	for k: int in c._ni * c._nj:
		c._todo.append(k)
	parent.add_child(c)
	c.update_focus(focus)
	if build_all:
		while c.build_step(INF):
			pass
	return c


## Builds chunks (both layers) for up to `budget_ms`; true while some are left.
func build_step(budget_ms: float) -> bool:
	var t0: int = Time.get_ticks_usec()
	while not _todo.is_empty():
		var k: int = _todo[_todo.size() - 1]
		_todo.remove_at(_todo.size() - 1)
		for layer: int in _roots.size():
			_build_chunk(layer, k)
		if float(Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			break
	return not _todo.is_empty()


## True once every chunk is built.
func is_built() -> bool:
	return _todo.is_empty()


## D-129 counters since this node was made (see the contract).
func get_stats() -> Dictionary:
	return _stats.duplicate()


## Materials of every model drawn by the chunks (the mode prewarms them while loading).
func get_materials() -> Array[Material]:
	return _materials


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
	for k: int in _scratch.size():
		if _scratch[k] == _active_set[k]:
			continue
		var on: bool = _scratch[k] == 1
		_stats["activations" if on else "deactivations"] += 1
		if on:
			Metricas.add_count(MetricsRecorder.C_CHUNKS_ACTIVATED)  # D-150
		for layer: int in _nodes.size():
			var n: Node3D = (_nodes[layer] as Array)[k]
			if n != null:
				n.visible = on
	var t: PackedByteArray = _active_set
	_active_set = _scratch
	_scratch = t
	_active.clear()
	for j: int in _nj:
		for i: int in _ni:
			if _active_set[j * _ni + i] == 1:
				_active.append(Vector2i(i, j))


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


## The chunk node of chunk `k` in `layer`: one MultiMeshInstance3D per model it holds, shown when
## the chunk is active.
func _build_chunk(layer: int, k: int) -> void:
	var bufs: Dictionary = _bufs[layer]
	var ids: Array = []
	for id: Variant in bufs:
		if (bufs[id] as Dictionary).has(k):
			ids.append(id)
	if ids.is_empty():
		return
	ids.sort()
	var node: Node3D = Node3D.new()
	node.name = "B%d_%d" % [k % _ni, k / _ni]
	node.visible = _active_set[k] == 1
	_roots[layer].add_child(node)
	_count_node()
	Metricas.add_count(MetricsRecorder.C_CHUNKS_BUILT)  # D-150
	(_nodes[layer] as Array)[k] = node
	for id: Variant in ids:
		var buf: PackedFloat32Array = (bufs[id] as Dictionary)[k]
		var shadow: bool = _shadows.has(id)
		var mmi: MultiMeshInstance3D = DecorationBuilder.place(node, str(id), [], _library, {DecorationBuilder.OPT_SHADOWS: shadow})
		if mmi == null:
			continue
		# D-151: stone models with the rock material on their stone surfaces (same surfaces).
		var mesh: ArrayMesh = RockTexture.world_mesh(_world, str(id), _library)
		if mesh != null and mesh != mmi.multimesh.mesh:
			mmi.multimesh.mesh = mesh
		# D-123: still models (no physics interpolation).
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mmi.multimesh.instance_count = buf.size() / FLOATS
		mmi.multimesh.buffer = buf
		_count_node()
		_stats["buffer_uploads"] += 1
		_stats["instances_uploaded"] += buf.size() / FLOATS


func _count_node() -> void:
	_stats["nodes_created"] += 1


func _list_material_ids() -> void:
	var seen: Dictionary = {}
	for layer: int in _bufs.size():
		for id: Variant in (_bufs[layer] as Dictionary):
			if not seen.has(id):
				seen[id] = true
				_mat_ids.append(str(id))


## D-160: collects the materials of the chunk models for about `budget_ms` (the loading screen
## spreads it over frames); true while some models are left.
func collect_materials_step(budget_ms: float) -> bool:
	var t0: int = Time.get_ticks_usec()
	while _mat_next < _mat_ids.size():
		_collect_model_materials(_mat_ids[_mat_next])
		_mat_next += 1
		if float(Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			break
	return _mat_next < _mat_ids.size()


func _collect_model_materials(id: String) -> void:
	var mesh: ArrayMesh = DecorationBuilder.model_mesh(id, _library)
	if mesh == null:
		return
	# D-151: the stone surfaces are drawn with the rock material of the world (the stone
	# meshes themselves are made when their first chunk is built).
	var stone: bool = RockTexture.is_stone_model(id)
	for si: int in mesh.get_surface_count():
		var mat: Material = mesh.surface_get_material(si)
		if stone and RockTexture.is_stone_material(mat, id):
			var rm: Material = RockTexture.model_material(_world, id)
			mat = rm if rm != null else mat
		if mat != null and not _materials.has(mat):
			_materials.append(mat)
