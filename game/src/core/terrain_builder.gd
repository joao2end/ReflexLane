class_name TerrainBuilder
extends RefCounted
## Builds a grid layout of terrain modules (D-062). Layout JSON:
## {"id", "style", "cells": [{"m": <module id>, "x", "z", "rot": 0|90|180|270, "y"?}]}.
## Cell (x, z) of a module with footprint (fx, fz) covers [x*cs, (x+fx)*cs] x
## [z*cs, (z+fz)*cs]; floors have their top at the optional cell "y" (m, default 0:
## raised platforms, D-074). Each module is baked once into a
## single mesh (one surface per material) and all its cells become instances of one
## MultiMeshInstance3D, so a layout costs about one draw per module material (D-002).
## Contract: tests/CONTRATO_arenas_reflexo.md.

const ROOT_NAME: String = "Terreno"
const FIELD_CELLS: String = "cells"
const FIELD_MODULE: String = "m"
const FIELD_X: String = "x"
const FIELD_Z: String = "z"
const FIELD_ROT: String = "rot"
const FIELD_Y: String = "y"
const FLOATS_PER_XFORM: int = 12

## Baked modules by wrapper scene path: {mesh: ArrayMesh, lights: Array[PackedScene]}.
static var _baked: Dictionary = {}
## Parsed layouts by path (load_layout).
static var _layouts: Dictionary = {}


## Layout dictionary from a JSON file ({} on failure). Parsed once per path and shared
## (read-only data: a match start or the semantic generator never parses it again, D-002).
static func load_layout(path: String) -> Dictionary:
	if _layouts.has(path):
		return _layouts[path]
	if not FileAccess.file_exists(path):
		push_warning("terreno: layout %s nao existe" % path)
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		push_warning("terreno: layout %s invalido" % path)
		return {}
	_layouts[path] = data
	return data as Dictionary


## Builds `layout` with `library` under a new Node3D child of `parent` and returns it.
static func build(parent: Node3D, layout: Dictionary, library: TerrainLibrary) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = ROOT_NAME
	parent.add_child(root)
	if library == null:
		push_warning("terreno: sem biblioteca")
		return root
	var cs: float = library.cell_size
	var order: Array[String] = []
	var placed: Dictionary = {}
	var cells: Variant = layout.get(FIELD_CELLS, [])
	if not (cells is Array):
		return root
	for v: Variant in cells:
		if not (v is Dictionary):
			continue
		var c: Dictionary = v
		var id: String = str(c.get(FIELD_MODULE, ""))
		var m: TerrainModule = library.get_module(id)
		if m == null or m.scene == null:
			push_warning("terreno: modulo desconhecido '%s'" % id)
			continue
		var center: Vector3 = Vector3((float(c.get(FIELD_X, 0)) + m.footprint.x * 0.5) * cs, float(c.get(FIELD_Y, 0.0)),
			(float(c.get(FIELD_Z, 0)) + m.footprint.y * 0.5) * cs)
		var basis: Basis = Basis(Vector3.UP, deg_to_rad(float(c.get(FIELD_ROT, 0))))
		if not placed.has(id):
			placed[id] = []
			order.append(id)
		(placed[id] as Array).append(Transform3D(basis, center))
	for id: String in order:
		_place(root, library.get_module(id), placed[id])
	return root


static func _place(root: Node3D, m: TerrainModule, xfs: Array) -> void:
	var baked: Dictionary = _bake(m.scene)
	var mesh: ArrayMesh = baked["mesh"]
	if mesh.get_surface_count() > 0:
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		mm.buffer = _buffer(xfs)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = m.id
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if m.cast_shadow \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	for ps: PackedScene in baked["lights"]:
		for xf: Transform3D in xfs:
			var light: Light3D = ps.instantiate() as Light3D
			light.shadow_enabled = false
			light.transform = xf * light.transform
			root.add_child(light)


## MultiMesh buffer (3x4 row-major per instance) of `xfs`: one upload for all cells.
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


## Baked module of `scene` ({mesh: ArrayMesh, lights}), cached (also read by TerrainMap).
static func bake(scene: PackedScene) -> Dictionary:
	return _bake(scene)


## Bakes a wrapper scene into one mesh (surfaces grouped by final material) plus its
## lights (transforms relative to the wrapper root). Cached per scene.
static func _bake(scene: PackedScene) -> Dictionary:
	var key: String = scene.resource_path
	if _baked.has(key):
		return _baked[key]
	var inst: Node3D = scene.instantiate() as Node3D
	var recolor: Dictionary = (inst as TerrainPiece).recolor if inst is TerrainPiece else {}
	var tools: Dictionary = {}
	var mats: Array[Material] = []
	for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf: Transform3D = _local(inst, mi)
		for si: int in mi.mesh.get_surface_count():
			var mat: Material = TerrainPiece.resolve(recolor, mi.get_active_material(si))
			if not tools.has(mat):
				var st: SurfaceTool = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[mat] = st
				mats.append(mat)
			(tools[mat] as SurfaceTool).append_from(mi.mesh, si, xf)
	var mesh: ArrayMesh = ArrayMesh.new()
	for mat: Material in mats:
		(tools[mat] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var lights: Array[PackedScene] = []
	for n: Node in inst.find_children("*", "Light3D", true, false):
		var l: Light3D = (n as Light3D).duplicate(0) as Light3D
		l.transform = _local(inst, n as Node3D)
		var ps: PackedScene = PackedScene.new()
		ps.pack(l)
		l.free()
		lights.append(ps)
	inst.free()
	var out: Dictionary = {"mesh": mesh, "lights": lights}
	_baked[key] = out
	return out


static func _local(root: Node3D, n: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var p: Node = n
	while p != root and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf
