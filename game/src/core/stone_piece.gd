class_name StonePiece
extends TerrainPiece
## D-104 (estilo B, ruinas bioluminescentes): a terrain module wrapper made of simple
## flat-shaded stone shapes instead of a Kenney kit piece: chamfered stone blocks and slabs,
## violet crystals, cyan glowing flowers and runes. The wrapper scene only lists its `parts`;
## the meshes are built when the property is set (so TerrainBuilder.bake, which instances the
## scene without adding it to the tree, sees them), one MeshInstance3D per palette role
## (TerrainPiece.material_for: shared materials, one draw per role once baked).
##
## Part: {"shape": ..., "role": <TerrainPiece role>, "size": Vector3, "pos": Vector3 (center
## of the base), "rot": Vector3 (degrees), "bevel": float}. Shapes:
##   "bloco"   chamfered block: size x/z footprint, y height; the top edge is cut `bevel` m in
##             and down (45 degrees when the two match). Closed (with its bottom face).
##   "espinho" crystal spike: `sides` faces, radius size.x, height size.y, shoulder at 70 %.
##   "flor"    small octahedron bud of radius size.x (glowing flowers).
##   "coluna"  prism of `sides` faces, radius size.x, height size.y (columns, urns).

const SHAPE_BLOCK: String = "bloco"
const SHAPE_SPIKE: String = "espinho"
const SHAPE_BUD: String = "flor"
const SHAPE_COLUMN: String = "coluna"
const DEFAULT_SIDES: int = 6
const SPIKE_SHOULDER: float = 0.7
const SPIKE_SHOULDER_RADIUS: float = 0.85

@export var parts: Array = []:
	set(v):
		parts = v
		_rebuild()


func _rebuild() -> void:
	for c: Node in get_children():
		if c.has_meta(&"stone_part"):
			remove_child(c)
			c.free()
	var tools: Dictionary = {}
	var order: Array[StringName] = []
	for v: Variant in parts:
		if not (v is Dictionary):
			continue
		var p: Dictionary = v
		var role: StringName = StringName(str(p.get("role", "pedra")))
		if not tools.has(role):
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[role] = st
			order.append(role)
		var rot: Vector3 = p.get("rot", Vector3.ZERO)
		var xf: Transform3D = Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y),
			deg_to_rad(rot.z))), p.get("pos", Vector3.ZERO))
		_shape(tools[role], str(p.get("shape", SHAPE_BLOCK)), p, xf)
	for role: StringName in order:
		var mesh: ArrayMesh = (tools[role] as SurfaceTool).commit()
		mesh.surface_set_material(0, TerrainPiece.material_for(role))
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Pedra_%s" % role
		mi.mesh = mesh
		mi.set_meta(&"stone_part", true)
		add_child(mi)


static func _shape(st: SurfaceTool, shape: String, p: Dictionary, xf: Transform3D) -> void:
	var size: Vector3 = p.get("size", Vector3.ONE)
	match shape:
		SHAPE_BLOCK:
			_block(st, xf, size, float(p.get("bevel", 0.0)))
		SHAPE_SPIKE:
			_spike(st, xf, size.x, size.y, int(p.get("sides", DEFAULT_SIDES)))
		SHAPE_BUD:
			_bud(st, xf, size.x)
		SHAPE_COLUMN:
			_column(st, xf, size.x, size.y, int(p.get("sides", DEFAULT_SIDES)))


## Chamfered block standing on y = 0 of `xf`, centered in x/z.
static func _block(st: SurfaceTool, xf: Transform3D, size: Vector3, bevel: float) -> void:
	var hx: float = size.x * 0.5
	var hz: float = size.z * 0.5
	var b: float = clampf(bevel, 0.0, minf(minf(hx, hz) * 0.9, size.y))
	var y1: float = size.y - b
	var lo: Array[Vector3] = [Vector3(-hx, 0.0, -hz), Vector3(hx, 0.0, -hz), Vector3(hx, 0.0, hz), Vector3(-hx, 0.0, hz)]
	var mid: Array[Vector3] = []
	var top: Array[Vector3] = []
	for v: Vector3 in lo:
		mid.append(Vector3(v.x, y1, v.z))
		top.append(Vector3(v.x - signf(v.x) * b, size.y, v.z - signf(v.z) * b))
	for i: int in 4:
		var j: int = (i + 1) % 4
		if y1 > 0.0001:
			_quad(st, xf, lo[i], lo[j], mid[j], mid[i])
		if b > 0.0001:
			_quad(st, xf, mid[i], mid[j], top[j], top[i])
	_quad(st, xf, top[0], top[1], top[2], top[3])
	_quad(st, xf, lo[0], lo[1], lo[2], lo[3])


## Crystal: a prism of `sides` faces up to SPIKE_SHOULDER of the height, then a point.
static func _spike(st: SurfaceTool, xf: Transform3D, r: float, h: float, sides: int) -> void:
	var n: int = maxi(3, sides)
	var base: Array[Vector3] = []
	var shoulder: Array[Vector3] = []
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		base.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
		shoulder.append(Vector3(cos(a) * r * SPIKE_SHOULDER_RADIUS, h * SPIKE_SHOULDER, sin(a) * r * SPIKE_SHOULDER_RADIUS))
	var tip: Vector3 = Vector3(0.0, h, 0.0)
	for i: int in n:
		var j: int = (i + 1) % n
		_quad(st, xf, base[i], base[j], shoulder[j], shoulder[i])
		_tri(st, xf, shoulder[i], shoulder[j], tip)


## Octahedron of radius `r` centered on `xf` (glowing flower bud).
static func _bud(st: SurfaceTool, xf: Transform3D, r: float) -> void:
	var up: Vector3 = Vector3(0.0, r, 0.0)
	var down: Vector3 = -up
	var ring: Array[Vector3] = [Vector3(r, 0.0, 0.0), Vector3(0.0, 0.0, r), Vector3(-r, 0.0, 0.0), Vector3(0.0, 0.0, -r)]
	for i: int in 4:
		var j: int = (i + 1) % 4
		_tri(st, xf, ring[i], ring[j], up)
		_tri(st, xf, ring[j], ring[i], down)


## Prism of `sides` faces, radius `r`, from y = 0 to `h` (with its top cap).
static func _column(st: SurfaceTool, xf: Transform3D, r: float, h: float, sides: int) -> void:
	var n: int = maxi(3, sides)
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		lo.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
		hi.append(Vector3(cos(a) * r, h, sin(a) * r))
	var c: Vector3 = Vector3(0.0, h, 0.0)
	for i: int in n:
		var j: int = (i + 1) % n
		_quad(st, xf, lo[i], lo[j], hi[j], hi[i])
		_tri(st, xf, hi[i], hi[j], c)


## Quad a-b-c-d (convex loop) facing away from the shape (outward normal from the winding).
static func _quad(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, xf, a, b, c)
	_tri(st, xf, a, c, d)


## Flat triangle; the normal points away from the local origin axis (outward for these
## convex shapes) and the winding is Godot's front face for it.
static func _tri(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length() < 0.0000001:
		return
	n = n.normalized()
	var center: Vector3 = (a + b + c) / 3.0
	var axis: Vector3 = Vector3(0.0, clampf(center.y, 0.0, INF), 0.0)
	var out: Vector3 = center - axis
	if out.length() < 0.0001 or absf(n.dot(out.normalized())) < 0.05:
		out = Vector3.UP if center.y > 0.0 else Vector3.DOWN
	if n.dot(out) < 0.0:
		n = -n
		var t: Vector3 = b
		b = c
		c = t
	var wn: Vector3 = (xf.basis * n).normalized()
	var wa: Vector3 = xf * a
	var wb: Vector3 = xf * b
	var wc: Vector3 = xf * c
	# Godot front faces wind clockwise seen from the normal side.
	if (wb - wa).cross(wc - wa).dot(wn) > 0.0:
		var t2: Vector3 = wb
		wb = wc
		wc = t2
	st.set_normal(wn)
	st.add_vertex(wa)
	st.add_vertex(wb)
	st.add_vertex(wc)
