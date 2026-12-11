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
const META_MODEL: StringName = &"modelo"
const ROOT_NAME: String = "Decoracao"
const FIELD_ITEMS: String = "items"
const FIELD_MODEL: String = "m"
## Optional list of model ids that cast shadows (the rest does not: half the draws, D-002).
const FIELD_SHADOWS: String = "shadows"
const FLOATS_PER_XFORM: int = 12
## Option keys of build(): cap of the emission energy of the materials (the Reflexo sides keep
## the hazards and the rails as the brightest thing, D-088) and shadows of the props.
const OPT_MAX_EMISSION: String = "max_emission"
const OPT_SHADOWS: String = "shadows"

## Meshes with the emission capped, by "<mesh id>:<cap>".
static var _capped: Dictionary = {}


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


## Transform of one item: yaw `rot` (deg), uniform `scale`, at (x, y, z).
static func item_transform(it: Dictionary) -> Transform3D:
	var s: float = float(it.get("scale", 1.0))
	var b: Basis = Basis(Vector3.UP, deg_to_rad(float(it.get("rot", 0.0)))).scaled(Vector3(s, s, s))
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
	if opts.has(OPT_MAX_EMISSION):
		mesh = _cap_emission(mesh, float(opts[OPT_MAX_EMISSION]))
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


## Baked mesh of a library module (prop) or of a nature model (null if neither).
static func model_mesh(id: String, library: TerrainLibrary) -> ArrayMesh:
	var m: TerrainModule = library.get_module(id) if library != null else null
	if m != null and m.scene != null:
		return TerrainBuilder.bake(m.scene)["mesh"] as ArrayMesh
	var path: String = NATURE_DIR.path_join(id + ".glb")
	if not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	return TerrainBuilder.bake(ps)["mesh"] as ArrayMesh if ps != null else null


## XZ radius (m, scale 1) of the box of model `id` around its origin (0 if unknown).
static func model_radius(id: String, library: TerrainLibrary) -> float:
	var mesh: ArrayMesh = model_mesh(id, library)
	if mesh == null:
		return 0.0
	var a: AABB = mesh.get_aabb()
	var r: float = 0.0
	for i: int in 8:
		var p: Vector3 = a.get_endpoint(i)
		r = maxf(r, Vector2(p.x, p.z).length())
	return r


## Copy of `mesh` whose emissive materials glow at most `cap` (cached; same mesh if none does).
static func _cap_emission(mesh: ArrayMesh, cap: float) -> ArrayMesh:
	var key: String = "%d:%.3f" % [mesh.get_instance_id(), cap]
	if _capped.has(key):
		return _capped[key]
	var out: ArrayMesh = mesh
	for si: int in mesh.get_surface_count():
		var mat: BaseMaterial3D = mesh.surface_get_material(si) as BaseMaterial3D
		if mat == null or not mat.emission_enabled or mat.emission_energy_multiplier <= cap:
			continue
		if out == mesh:
			out = mesh.duplicate() as ArrayMesh
		var dim: BaseMaterial3D = mat.duplicate() as BaseMaterial3D
		dim.emission_energy_multiplier = cap
		out.surface_set_material(si, dim)
	_capped[key] = out
	return out
