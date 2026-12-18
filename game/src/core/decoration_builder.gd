class_name DecorationBuilder
extends RefCounted
## D-101 scenery decoration: nature models of the Ultimate Nature pipeline (D-084,
## res://assets/natureza/<name>.glb, listed in its manifest.json) mixed with futuristic props
## of the terrain library (modules tagged decoracao/luz, no natureza). Data:
## {"items": [{"m": <model or module id>, "x", "z", "y"?, "rot" (deg, Y), "scale"}]}.
## Each model is baked once into one mesh (one surface per material, like TerrainBuilder) and
## all its items become instances of one MultiMeshInstance3D (buffer upload, named after the
## model, meta "modelo"). No collision (blocking comes from the layout cells) and no lights
## (props glow by emission). Contract: tests/CONTRATO_cenario_detalhes.md.

const NATURE_DIR: String = "res://assets/natureza"
## D-119: the Kenney Nature Kit pipeline (art/blender/natureza_kenney.py), same lookup by id.
const KENNEY_DIR: String = "res://assets/natureza_kenney"
## D-153: bridges, fords and ruins made from the Poly Haven photos/scans (art/blender/estruturas.py).
const ESTRUTURAS_DIR: String = "res://assets/estruturas"
## D-152: the realistic vegetation pipeline (art/blender/vegetacao_realista.py, Poly Haven cards).
const VEGETATION_DIR: String = "res://assets/vegetacao_realista"
## D-154: the scanned Poly Haven rocks (art/blender/rochas_realistas.py), ids rr_*.
const REALISTIC_ROCKS_DIR: String = "res://assets/rochas_realistas"
const MODEL_DIRS: PackedStringArray = [NATURE_DIR, KENNEY_DIR, ESTRUTURAS_DIR, VEGETATION_DIR, REALISTIC_ROCKS_DIR]
const META_MODEL: StringName = &"modelo"
const ROOT_NAME: String = "Decoracao"
const FIELD_ITEMS: String = "items"
const FIELD_MODEL: String = "m"
## Optional list of model ids that cast shadows (the rest does not: half the draws, D-002).
const FIELD_SHADOWS: String = "shadows"
const FLOATS_PER_XFORM: int = 12
## Option key of build()/place(): the props cast shadows.
const OPT_SHADOWS: String = "shadows"


## Data dictionary from a JSON file ({} on failure).
static func load_data(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("decoracao: %s nao existe" % path)
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		push_warning("decoracao: %s invalido" % path)
		return {}
	return d as Dictionary


## Transform of one item: yaw `rot` (deg), uniform `scale`, at (x, y, z). D-117: an optional lean
## `tilt` (deg) toward the azimuth `tilt_az` (deg, from +X toward +Z; downhill).
static func item_transform(it: Dictionary) -> Transform3D:
	var s: float = float(it.get("scale", 1.0))
	var b: Basis = Basis(Vector3.UP, deg_to_rad(float(it.get("rot", 0.0)))).scaled(Vector3(s, s, s))
	var tilt: float = float(it.get("tilt", 0.0))
	if tilt > 0.0:
		var az: float = deg_to_rad(float(it.get("tilt_az", 0.0)))
		var axis: Vector3 = Vector3.UP.cross(Vector3(cos(az), 0.0, sin(az))).normalized()
		b = Basis(axis, deg_to_rad(tilt)) * b
	return Transform3D(b, Vector3(float(it.get("x", 0.0)), float(it.get("y", 0.0)), float(it.get("z", 0.0))))


## Builds the items of `data` under a new Node3D child of `parent` and returns it.
static func build(parent: Node3D, data: Dictionary, library: TerrainLibrary, opts: Dictionary = {}) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = ROOT_NAME
	parent.add_child(root)
	var items: Variant = data.get(FIELD_ITEMS, [])
	if not (items is Array):
		return root
	var order: Array[String] = []
	var placed: Dictionary = {}
	for v: Variant in items:
		if not (v is Dictionary):
			continue
		var it: Dictionary = v
		var id: String = str(it.get(FIELD_MODEL, ""))
		if not placed.has(id):
			placed[id] = []
			order.append(id)
		(placed[id] as Array).append(item_transform(it))
	var shadows: Variant = data.get(FIELD_SHADOWS, [])
	for id: String in order:
		var o: Dictionary = opts
		if shadows is Array and (shadows as Array).has(id):
			o = opts.duplicate()
			o[OPT_SHADOWS] = true
		place(root, id, placed[id], library, o)
	return root


## One MultiMeshInstance3D with `xfs` instances of model `id` under `root` (null if unknown).
static func place(root: Node3D, id: String, xfs: Array, library: TerrainLibrary, opts: Dictionary = {}) -> MultiMeshInstance3D:
	var mesh: ArrayMesh = model_mesh(id, library)
	if mesh == null or mesh.get_surface_count() == 0:
		push_warning("decoracao: modelo desconhecido '%s'" % id)
		return null
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	mm.buffer = _buffer(xfs)
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = id
	mmi.set_meta(META_MODEL, id)
	mmi.multimesh = mm
	var shadows: bool = bool(opts.get(OPT_SHADOWS, false))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	return mmi


## MultiMesh buffer (3x4 row-major per instance) of `xfs`: one upload for all instances.
static func _buffer(xfs: Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(xfs.size() * FLOATS_PER_XFORM)
	var k: int = 0
	for v: Variant in xfs:
		var xf: Transform3D = v
		for row: int in 3:
			out[k] = xf.basis.x[row]
			out[k + 1] = xf.basis.y[row]
			out[k + 2] = xf.basis.z[row]
			out[k + 3] = xf.origin[row]
			k += 4
	return out


## Path of the downloaded model `id` (Quaternius, Kenney or realistic vegetation pipeline), "" if none has it.
static func model_path(id: String) -> String:
	for dir: String in MODEL_DIRS:
		var path: String = dir.path_join(id + ".glb")
		if ResourceLoader.exists(path):
			return path
	return ""


## Baked mesh of a library module (prop) or of a nature model (null if neither).
static func model_mesh(id: String, library: TerrainLibrary) -> ArrayMesh:
	var m: TerrainModule = library.get_module(id) if library != null else null
	if m != null and m.scene != null:
		return TerrainBuilder.bake(m.scene)["mesh"] as ArrayMesh
	var path: String = model_path(id)
	if path == "":
		return null
	var ps: PackedScene = load(path) as PackedScene
	return TerrainBuilder.bake(ps)["mesh"] as ArrayMesh if ps != null else null
