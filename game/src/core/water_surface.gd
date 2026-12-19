class_name WaterSurface
extends RefCounted
## D-156: the water surface of the open world (node Agua3D) and its CPU mirror. One MeshInstance3D
## with one ShaderMaterial (res://src/core/agua.gdshader) over every water cell of the generator
## (rivers, fords, still water), at the water level of TerrainMap.get_water_level: a vertex inside
## each cell (VERTEX_OFFSET m from its corner, so it reads that cell's level), quads between the
## vertices of 2 x 2 cells with at least one wet cell (the dry corners stay at the water level
## and fade out: a soft shoreline, no 1 m cell steps). Per vertex: UV = flow
## (unit, source to mouth), UV2 = (still factor, depth m: negative where the bank stands above
## the water, the shoreline fades there), COLOR.r = foam (0..1 of foam_strength), COLOR.g = edge fade (0 on
## the dry cells, 1 from edge_fade_m into the water).
## Nothing here runs per frame (the animation is TIME in the shader), no collision
## (the generator's water rules stay). Numbers: res://data/agua.tres (WaterParams).
## Contract: tests/CONTRATO_agua_d156.md.

const NODE_NAME: String = "Agua3D"
const MESH_NAME: String = "Agua"
const SHADER: Shader = preload("res://src/core/agua.gdshader")
const KIND_RIVER: String = "rio"
const KIND_FORD: String = "vau"
const KIND_STILL: String = "parada"
const FORD_CROSSING: String = "vau"
const FORD_RULE: String = "vau"
## Vertex position inside its cell (m from the cell's low corner; off the quad diagonals of the
## 1 m grid samples).
const VERTEX_OFFSET: float = 0.25
## Axis hash cell (m) and the axis tangent span (points each way, 1 m apart).
const HASH_CELL: float = 4.0
const TANGENT_SPAN: int = 2
## A cell whose ground is this much above the water is under a bridge deck.
const DECK_GAP: float = 0.05
const BIG: float = 1.0e6
## A ford far from the listed river courses takes the flow of the nearest one within this (m).
const FORD_AXIS_REACH: float = 24.0
const CHAMFER_DIAG: float = 1.41421356
## Box blur passes of the edge fade (a smooth shoreline over the 1 m water cells).
const EDGE_BLUR_PASSES: int = 2
## Cells around a dry corner searched for the water level and flow it takes.
const DRY_REACH: int = 2
const META_AXIS: String = "_water_axis"
const META_FIELD: String = "_water_field"
const META_ARRAYS: String = "_water_arrays"
const META_MESH: String = "_water_mesh"

static var _material: ShaderMaterial
static var _images: Dictionary = {}


# === mirror ======================================================================================

## Water at (x, z) of a generate_world world: {kind ("rio", "vau", "parada" or "" when dry), level,
## depth (level - bed, >= 0), flow (unit Vector2, source to mouth; +X in still water), speed (m/s)}.
static func sample(world: Dictionary, x: float, z: float) -> Dictionary:
	var map: TerrainMap = world["map"]
	var level: float = map.get_water_level(x, z)
	if not _wet(level):
		return {"kind": "", "level": level, "depth": 0.0, "flow": Vector2.ZERO, "speed": 0.0}
	var p: WaterParams = WaterParams.get_default()
	var depth: float = level - map.get_ground_height(x, z)
	if depth < -DECK_GAP and _in_crossing(world, p, Vector2(x, z), false):
		depth = p.under_deck_depth_m if p != null else 0.5
	depth = maxf(depth, 0.0)
	var reach: float = p.river_reach_m if p != null else 8.0
	var near: Array = _nearest_axis(world, Vector2(x, z), reach)
	var kind: String = KIND_STILL
	if _in_crossing(world, p, Vector2(x, z), true):
		kind = KIND_FORD
	elif not near.is_empty():
		kind = KIND_RIVER
	var flow: Vector2 = Vector2.RIGHT
	var speed: float = p.still_speed.x if p != null else 0.02
	if kind != KIND_STILL:
		speed = p.river_speed.x if p != null else 0.4
		if not near.is_empty():
			flow = near[1]
		else:
			near = _nearest_axis(world, Vector2(x, z), FORD_AXIS_REACH)
			flow = near[1] if not near.is_empty() else Vector2.RIGHT
	return {"kind": kind, "level": level, "depth": depth, "flow": flow, "speed": speed}


## Displacement (m, XZ) of the layers A and B at time t for the water sample `s` (the pattern
## moves by it: the shader samples at position - offset). It wraps every flow_period_s seconds
## (the second phase, half a period later, covers the wrap).
static func layer_offsets(params: Resource, s: Dictionary, t: float) -> PackedVector2Array:
	var p: WaterParams = params as WaterParams
	var d: Array = _layer_dirs(p, s.get("flow", Vector2.RIGHT), 1.0 if str(s.get("kind", "")) == KIND_STILL else 0.0)
	var ph: float = fposmod(t / p.flow_period_s, 1.0) * p.flow_period_s
	return PackedVector2Array([(d[0] as Vector2) * ph, (d[1] as Vector2) * ph])


## Surface normal (world, Y up) at (x, z), time t: the two layers of the normal maps sampled at
## position - offset, two phases cross-faded (the shader formula).
static func normal_at(params: Resource, s: Dictionary, x: float, z: float, t: float) -> Vector3:
	var p: WaterParams = params as WaterParams
	var ia: Image = _image(p.normal_texture_a)
	var ib: Image = _image(p.normal_texture_b)
	if ia == null or ib == null:
		return Vector3.UP
	var d: Array = _layer_dirs(p, s.get("flow", Vector2.RIGHT), 1.0 if str(s.get("kind", "")) == KIND_STILL else 0.0)
	var pos: Vector2 = Vector2(x, z)
	var xy: Vector2 = Vector2.ZERO
	for k: int in 2:
		var ph: float = fposmod(t / p.flow_period_s + 0.5 * float(k), 1.0)
		var w: float = 1.0 - absf(2.0 * ph - 1.0)
		var shift: Vector2 = p.phase_shift * float(k)
		var ua: Vector2 = (pos - (d[0] as Vector2) * ph * p.flow_period_s) / p.normal_tile_m.x + shift
		var ub: Vector2 = (pos - (d[1] as Vector2) * ph * p.flow_period_s) / p.normal_tile_m.y + shift
		xy += (_decode(ia, ua) + _decode(ib, ub)) * w
	return _tilt_normal(p, xy)


## Color (sRGB) and opacity (a) of the water `depth` m deep, before the light.
static func depth_color(params: Resource, depth: float) -> Color:
	var p: WaterParams = params as WaterParams
	var t: float = smoothstep(0.0, 1.0, clampf(depth / maxf(p.depth_full_m, 0.001), 0.0, 1.0))
	var c: Color = p.shallow_color.lerp(p.deep_color, t)
	c.a = lerpf(p.shallow_opacity, p.deep_opacity, t)
	return c


## Foam (0..foam_strength) at (x, z): the per vertex field of the mesh, bilinear.
static func foam(world: Dictionary, params: Resource, x: float, z: float) -> float:
	var p: WaterParams = params as WaterParams
	var f: Dictionary = _field(world, p)
	var nx: int = f["nx"]
	var nz: int = f["nz"]
	var b: Rect2 = f["rect"]
	var fo: PackedFloat32Array = f["foam"]
	var gx: float = clampf(x - b.position.x - VERTEX_OFFSET, 0.0, float(nx - 1))
	var gz: float = clampf(z - b.position.y - VERTEX_OFFSET, 0.0, float(nz - 1))
	var i0: int = mini(int(gx), nx - 2)
	var j0: int = mini(int(gz), nz - 2)
	var tx: float = gx - float(i0)
	var tz: float = gz - float(j0)
	var k: int = j0 * nx + i0
	var a: float = lerpf(fo[k], fo[k + 1], tx)
	var c: float = lerpf(fo[k + nx], fo[k + nx + 1], tx)
	return clampf(lerpf(a, c, tz), 0.0, 1.0) * p.foam_strength


# === build =======================================================================================

## Agua3D under `parent` for `world` (mesh arrays from prepare, cached in the world).
static func build(parent: Node3D, world: Dictionary) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = NODE_NAME
	parent.add_child(root)
	var p: WaterParams = WaterParams.get_default()
	if p == null:
		return root
	if not world.has(META_MESH):
		var arrays: Array = prepare(world)
		var mesh: ArrayMesh = ArrayMesh.new()
		if not (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		world[META_MESH] = mesh
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = MESH_NAME
	mi.mesh = world[META_MESH] as ArrayMesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.material_override = material()
	root.add_child(mi)
	return root


## The one water material (shared by every match).
static func material() -> ShaderMaterial:
	if _material != null:
		return _material
	var p: WaterParams = WaterParams.get_default()
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	if p != null:
		mat.render_priority = p.render_priority
		mat.set_shader_parameter(&"normal_a", p.normal_texture_a)
		mat.set_shader_parameter(&"normal_b", p.normal_texture_b)
		mat.set_shader_parameter(&"tile_m", p.normal_tile_m)
		mat.set_shader_parameter(&"normal_strength", p.normal_strength)
		mat.set_shader_parameter(&"normal_max_tilt", p.normal_max_tilt)
		mat.set_shader_parameter(&"river_speed", p.river_speed)
		mat.set_shader_parameter(&"cross_angle", deg_to_rad(p.cross_angle_deg))
		mat.set_shader_parameter(&"still_speed", p.still_speed)
		mat.set_shader_parameter(&"still_dir", deg_to_rad(p.still_dir_deg))
		mat.set_shader_parameter(&"still_angle", deg_to_rad(p.still_angle_deg))
		mat.set_shader_parameter(&"flow_period", p.flow_period_s)
		mat.set_shader_parameter(&"phase_shift", p.phase_shift)
		mat.set_shader_parameter(&"shallow_color", Vector3(p.shallow_color.r, p.shallow_color.g, p.shallow_color.b))
		mat.set_shader_parameter(&"deep_color", Vector3(p.deep_color.r, p.deep_color.g, p.deep_color.b))
		mat.set_shader_parameter(&"opacity", Vector2(p.shallow_opacity, p.deep_opacity))
		mat.set_shader_parameter(&"depth_full", p.depth_full_m)
		mat.set_shader_parameter(&"water_roughness", p.roughness)
		mat.set_shader_parameter(&"water_specular", p.specular)
		mat.set_shader_parameter(&"fresnel_power", p.fresnel_power)
		mat.set_shader_parameter(&"fresnel_alpha", p.fresnel_alpha)
		mat.set_shader_parameter(&"foam_strength", p.foam_strength)
		mat.set_shader_parameter(&"foam_color", Vector3(p.foam_color.r, p.foam_color.g, p.foam_color.b))
		mat.set_shader_parameter(&"foam_alpha", p.foam_alpha)
		mat.set_shader_parameter(&"foam_breakup", p.foam_breakup)
		mat.set_shader_parameter(&"foam_roughness", p.foam_roughness)
		mat.set_shader_parameter(&"shore_fade", p.shore_fade_m)
	_material = mat
	return mat


## The mesh arrays of the water of `world` (cached in it). CPU only: safe on a worker thread.
static func prepare(world: Dictionary) -> Array:
	if world.has(META_ARRAYS):
		return world[META_ARRAYS]
	var p: WaterParams = WaterParams.get_default()
	var f: Dictionary = _field(world, p)
	var map: TerrainMap = world["map"]
	var nx: int = f["nx"]
	var nz: int = f["nz"]
	var b: Rect2 = f["rect"]
	var wl: PackedFloat32Array = f["level"]
	var fo: PackedFloat32Array = f["foam"]
	var ef: PackedFloat32Array = f["edge"]
	var reach: float = p.river_reach_m if p != null else 8.0
	var dip: float = p.bank_dip_m if p != null else 0.05
	var deck_depth: float = p.under_deck_depth_m if p != null else 0.5
	# Quads (low corner cell) with at least one wet vertex cell.
	var used: PackedInt32Array = PackedInt32Array()
	used.resize(nx * nz)
	used.fill(-1)
	var quads: PackedInt32Array = PackedInt32Array()
	for j: int in nz - 1:
		for i: int in nx - 1:
			var k: int = j * nx + i
			if _wet(wl[k]) or _wet(wl[k + 1]) or _wet(wl[k + nx]) or _wet(wl[k + nx + 1]):
				quads.append(k)
				for c: int in [k, k + 1, k + nx, k + nx + 1]:
					used[c] = 0
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var uv2s: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var pending: PackedInt32Array = PackedInt32Array()
	for k: int in nx * nz:
		if used[k] < 0:
			continue
		used[k] = verts.size()
		var x: float = b.position.x + float(k % nx) + VERTEX_OFFSET
		var z: float = b.position.y + float(k / nx) + VERTEX_OFFSET
		# The ground as drawn (Chao3D, a vertex every 2 m): the shoreline fade meets it exactly.
		var ground: float = _drawn_ground(map, x, z)
		var col: Color = Color.WHITE
		col.r = fo[k]
		col.g = ef[k]
		col.b = 0.0
		if _wet(wl[k]):
			# Negative where the bank cell stands above the water (the shoreline fades there).
			var depth: float = wl[k] - ground
			if depth < -DECK_GAP and _in_crossing(world, p, Vector2(x, z), false):
				depth = deck_depth
			var near: Array = _nearest_axis(world, Vector2(x, z), reach)
			var still: float = 1.0 if near.is_empty() and not _in_crossing(world, p, Vector2(x, z), true) else 0.0
			var flow: Vector2 = Vector2.RIGHT
			if still < 0.5:
				if near.is_empty():
					near = _nearest_axis(world, Vector2(x, z), FORD_AXIS_REACH)
				flow = near[1] if not near.is_empty() else Vector2.RIGHT
			verts.append(Vector3(x, wl[k], z))
			uvs.append(flow)
			uv2s.append(Vector2(still, depth))
		else:
			# Dry corner: the mean level of the wet neighbors (flat; the edge fade hides it, and the
			# bank where it stands above the water).
			var s: float = 0.0
			var n: int = 0
			var i: int = k % nx
			var j: int = k / nx
			for bj: int in range(maxi(j - DRY_REACH, 0), mini(j + DRY_REACH, nz - 1) + 1):
				for bi: int in range(maxi(i - DRY_REACH, 0), mini(i + DRY_REACH, nx - 1) + 1):
					if _wet(wl[bj * nx + bi]):
						s += wl[bj * nx + bi]
						n += 1
			var h: float = s / float(n) if n > 0 else ground - dip
			verts.append(Vector3(x, h, z))
			uvs.append(Vector2.ZERO)
			uv2s.append(Vector2(0.0, h - ground))
			pending.append(verts.size() - 1)
		normals.append(Vector3.UP)
		colors.append(col)
	# The dry corners take the flow of their wet neighbors (no seam in the pattern).
	var vi: PackedInt32Array = used
	for v: int in pending:
		var pos: Vector3 = verts[v]
		var i: int = floori(pos.x - b.position.x)
		var j: int = floori(pos.z - b.position.y)
		var fl: Vector2 = Vector2.ZERO
		var st: float = 0.0
		var n: int = 0
		for bj: int in range(maxi(j - DRY_REACH, 0), mini(j + DRY_REACH, nz - 1) + 1):
			for bi: int in range(maxi(i - DRY_REACH, 0), mini(i + DRY_REACH, nx - 1) + 1):
				var c: int = bj * nx + bi
				if _wet(wl[c]) and vi[c] >= 0:
					fl += uvs[vi[c]]
					st += uv2s[vi[c]].x
					n += 1
		if n > 0:
			uvs[v] = fl.normalized() if fl.length() > 1e-4 else Vector2.RIGHT
			uv2s[v] = Vector2(st / float(n), uv2s[v].y)
		else:
			uvs[v] = Vector2.RIGHT
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize(quads.size() * 6)
	var m: int = 0
	for k: int in quads:
		var v00: int = vi[k]
		var v10: int = vi[k + 1]
		var v01: int = vi[k + nx]
		var v11: int = vi[k + nx + 1]
		# Split on the anti-diagonal; clockwise seen from above (Godot's front face up).
		idx[m] = v00
		idx[m + 1] = v10
		idx[m + 2] = v01
		idx[m + 3] = v10
		idx[m + 4] = v11
		idx[m + 5] = v01
		m += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	world[META_ARRAYS] = arrays
	return arrays


# === helpers =====================================================================================

static func _wet(level: float) -> bool:
	return is_finite(level) and level > -1.0e20


## [dir A * speed A, dir B * speed B] (m/s) of the layers for `flow` and a still factor (0 river,
## 1 still water): the shader formula.
static func _layer_dirs(p: WaterParams, flow: Vector2, still: float) -> Array:
	var f: Vector2 = flow.normalized() if flow.length() > 1e-6 else Vector2.RIGHT
	var ra: Vector2 = f * p.river_speed.x
	var rb: Vector2 = f.rotated(deg_to_rad(p.cross_angle_deg)) * p.river_speed.y
	var sd: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(p.still_dir_deg))
	var sa: Vector2 = sd * p.still_speed.x
	var sb: Vector2 = sd.rotated(deg_to_rad(p.still_angle_deg)) * p.still_speed.y
	return [ra.lerp(sa, still), rb.lerp(sb, still)]


## The summed tangent xy of the layers to a world normal (tangent +X, binormal -Z, as the shader).
static func _tilt_normal(p: WaterParams, xy: Vector2) -> Vector3:
	var t: Vector2 = xy * p.normal_strength
	if t.length() > p.normal_max_tilt:
		t = t.normalized() * p.normal_max_tilt
	var nz: float = sqrt(maxf(1.0 - t.length_squared(), 0.0))
	return Vector3(t.x, nz, -t.y).normalized()


## CPU copy (RGBA8, level 0) of a normal map (null until a NoiseTexture2D is generated).
static func _image(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var id: int = tex.get_instance_id()
	if _images.has(id):
		return _images[id]
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return null
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	_images[id] = img
	return img


## Tangent xy (-1..1) of the normal map at uv (bilinear, repeat).
static func _decode(img: Image, uv: Vector2) -> Vector2:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var fx: float = fposmod(uv.x, 1.0) * float(w) - 0.5
	var fy: float = fposmod(uv.y, 1.0) * float(h) - 0.5
	var x0: int = floori(fx)
	var y0: int = floori(fy)
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	var a: Color = img.get_pixel(posmod(x0, w), posmod(y0, h)).lerp(img.get_pixel(posmod(x0 + 1, w), posmod(y0, h)), tx)
	var c: Color = img.get_pixel(posmod(x0, w), posmod(y0 + 1, h)).lerp(img.get_pixel(posmod(x0 + 1, w), posmod(y0 + 1, h)), tx)
	var m: Color = a.lerp(c, ty)
	return Vector2(m.r * 2.0 - 1.0, m.g * 2.0 - 1.0)


## Axis points of the rivers in a hash (cached in the world): {Vector2i: [positions, tangents]}.
static func _axis(world: Dictionary) -> Dictionary:
	if world.has(META_AXIS):
		return world[META_AXIS]
	var h: Dictionary = {}
	for rv: Variant in world.get("rivers", []):
		var run: PackedVector3Array = rv
		var n: int = run.size()
		for i: int in n:
			var p0: Vector3 = run[maxi(i - TANGENT_SPAN, 0)]
			var p1: Vector3 = run[mini(i + TANGENT_SPAN, n - 1)]
			var t: Vector2 = Vector2(p1.x - p0.x, p1.z - p0.z)
			if t.length() < 1e-4:
				continue
			var p: Vector2 = Vector2(run[i].x, run[i].z)
			var key: Vector2i = Vector2i(floori(p.x / HASH_CELL), floori(p.y / HASH_CELL))
			if not h.has(key):
				h[key] = [PackedVector2Array(), PackedVector2Array()]
			var e: Array = h[key]
			var ps: PackedVector2Array = e[0]
			var ts: PackedVector2Array = e[1]
			ps.append(p)
			ts.append(t.normalized())
			e[0] = ps
			e[1] = ts
	world[META_AXIS] = h
	return h


## [distance, tangent] of the axis point nearest to `p` within `r` m ([] when none).
static func _nearest_axis(world: Dictionary, p: Vector2, r: float) -> Array:
	var h: Dictionary = _axis(world)
	if h.is_empty():
		return []
	var best: float = INF
	var tan: Vector2 = Vector2.ZERO
	var k0: Vector2i = Vector2i(floori(p.x / HASH_CELL), floori(p.y / HASH_CELL))
	var ring: int = 0
	var max_ring: int = ceili(r / HASH_CELL)
	var keys: Array[Vector2i] = []
	while ring <= max_ring:
		# The cells of this ring (its perimeter).
		keys.clear()
		if ring == 0:
			keys.append(k0)
		else:
			for di: int in range(-ring, ring + 1):
				keys.append(k0 + Vector2i(di, -ring))
				keys.append(k0 + Vector2i(di, ring))
			for dj: int in range(-ring + 1, ring):
				keys.append(k0 + Vector2i(-ring, dj))
				keys.append(k0 + Vector2i(ring, dj))
		for key: Vector2i in keys:
			if not h.has(key):
				continue
			var e: Array = h[key]
			var ps: PackedVector2Array = e[0]
			for i: int in ps.size():
				var d: float = p.distance_squared_to(ps[i])
				if d < best:
					best = d
					tan = (e[1] as PackedVector2Array)[i]
		# Every point in a farther ring is at least ring * HASH_CELL away.
		if best < INF and sqrt(best) <= float(ring) * HASH_CELL:
			break
		ring += 1
	if best == INF or sqrt(best) > r:
		return []
	return [sqrt(best), tan]


## True under a bridge deck (within the reach of a bridge crossing's segment).
static func under_bridge(world: Dictionary, x: float, z: float) -> bool:
	return _in_crossing(world, WaterParams.get_default(), Vector2(x, z), false)


## True inside a ford (`ford`) or under a bridge: within the reach of the crossing's segment.
static func _in_crossing(world: Dictionary, p: WaterParams, q: Vector2, ford: bool) -> bool:
	var margin: float = p.ford_margin_m if p != null else 0.5
	var cap: float = p.ford_reach_max_m if p != null else 3.0
	for cv: Variant in world.get("crossings", []):
		var cr: Dictionary = cv
		if (str(cr.get("kind", "")) == FORD_CROSSING) != ford:
			continue
		var a3: Vector3 = cr["a"]
		var b3: Vector3 = cr["b"]
		var a: Vector2 = Vector2(a3.x, a3.z)
		var ab: Vector2 = Vector2(b3.x, b3.z) - a
		var t: float = clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		if q.distance_to(a + ab * t) <= minf(float(cr.get("width", 2.0)) * 0.5 + margin, cap):
			return true
	return false


## Height of the drawn ground (BlendedGround relief mesh: a vertex every WORLD_STEP m on the
## ground, split on the (0, 0)-(1, 1) diagonal) at (x, z).
static func _drawn_ground(map: TerrainMap, x: float, z: float) -> float:
	var st: float = BlendedGround.WORLD_STEP
	var b: Rect2 = map.bounds
	var gx: float = (x - b.position.x) / st
	var gz: float = (z - b.position.y) / st
	var i: float = floorf(gx)
	var j: float = floorf(gz)
	var fx: float = gx - i
	var fz: float = gz - j
	var x0: float = b.position.x + i * st
	var z0: float = b.position.y + j * st
	var h00: float = map.get_ground_height(x0, z0)
	var h10: float = map.get_ground_height(x0 + st, z0)
	var h01: float = map.get_ground_height(x0, z0 + st)
	var h11: float = map.get_ground_height(x0 + st, z0 + st)
	if fx >= fz:
		return h00 + (h10 - h00) * fx + (h11 - h10) * fz
	return h00 + (h01 - h00) * fz + (h11 - h01) * fx


## 3 x 3 box blur of a per cell field (separable; the map edge repeats its cells).
static func _box_blur(src: PackedFloat32Array, nx: int, nz: int) -> PackedFloat32Array:
	var tmp: PackedFloat32Array = PackedFloat32Array()
	tmp.resize(nx * nz)
	for j: int in nz:
		var row: int = j * nx
		for i: int in nx:
			tmp[row + i] = (src[row + maxi(i - 1, 0)] + src[row + i] + src[row + mini(i + 1, nx - 1)]) / 3.0
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(nx * nz)
	for j: int in nz:
		var up: int = maxi(j - 1, 0) * nx
		var row: int = j * nx
		var dn: int = mini(j + 1, nz - 1) * nx
		for i: int in nx:
			out[row + i] = (tmp[up + i] + tmp[row + i] + tmp[dn + i]) / 3.0
	return out


## Per cell fields of `world` (cached): {nx, nz, rect, level (water level per cell, -INF dry),
## foam (0..1 at the vertex of each cell)}.
static func _field(world: Dictionary, p: WaterParams) -> Dictionary:
	if world.has(META_FIELD):
		return world[META_FIELD]
	var map: TerrainMap = world["map"]
	var b: Rect2 = map.bounds
	var nx: int = roundi(b.size.x)
	var nz: int = roundi(b.size.y)
	var wl: PackedFloat32Array = PackedFloat32Array()
	wl.resize(nx * nz)
	for j: int in nz:
		for i: int in nx:
			wl[j * nx + i] = map.get_water_level(b.position.x + float(i) + 0.5, b.position.y + float(j) + 0.5)
	# Chamfer distance (m, cell centers) of every wet cell to the nearest dry cell.
	var d: PackedFloat32Array = PackedFloat32Array()
	d.resize(nx * nz)
	for k: int in nx * nz:
		d[k] = BIG if _wet(wl[k]) else 0.0
	for j: int in nz:
		for i: int in nx:
			var k: int = j * nx + i
			if d[k] == 0.0:
				continue
			var v: float = d[k]
			if i > 0:
				v = minf(v, d[k - 1] + 1.0)
			if j > 0:
				v = minf(v, d[k - nx] + 1.0)
				if i > 0:
					v = minf(v, d[k - nx - 1] + CHAMFER_DIAG)
				if i < nx - 1:
					v = minf(v, d[k - nx + 1] + CHAMFER_DIAG)
			d[k] = v
	for j: int in range(nz - 1, -1, -1):
		for i: int in range(nx - 1, -1, -1):
			var k: int = j * nx + i
			if d[k] == 0.0:
				continue
			var v: float = d[k]
			if i < nx - 1:
				v = minf(v, d[k + 1] + 1.0)
			if j < nz - 1:
				v = minf(v, d[k + nx] + 1.0)
				if i < nx - 1:
					v = minf(v, d[k + nx + 1] + CHAMFER_DIAG)
				if i > 0:
					v = minf(v, d[k + nx - 1] + CHAMFER_DIAG)
			d[k] = v
	var fw: float = p.foam_width_m if p != null else 0.9
	var fo: PackedFloat32Array = PackedFloat32Array()
	fo.resize(nx * nz)
	# Edge fade (0 on the dry cells, 1 from edge_fade_m into the water): the shoreline is soft.
	var ef: PackedFloat32Array = PackedFloat32Array()
	ef.resize(nx * nz)
	var efm: float = p.edge_fade_m if p != null else 1.0
	for k: int in nx * nz:
		ef[k] = smoothstep(0.0, efm, d[k] - 0.5) if d[k] > 0.0 else 0.0
	# Blurred (3 x 3 boxes): the fade follows a smooth curve instead of the 1 m cell steps.
	for pass_i: int in EDGE_BLUR_PASSES:
		ef = _box_blur(ef, nx, nz)
	var fd: float = p.foam_depth_m if p != null else 0.12
	for k: int in nx * nz:
		# Distance of the vertex to the dry border (the cell center is half a cell inside).
		# Dry corners take none: the band fades out over the bank instead of ending in a step.
		if d[k] <= 0.0:
			fo[k] = 0.0
			continue
		var dd: float = maxf(d[k] - 1.0, 0.0)
		fo[k] = 1.0 - smoothstep(0.0, fw, dd)
		if fo[k] < 1.0:
			# The waterline inside the water cells: where the bed comes up to the surface.
			var vx: float = b.position.x + float(k % nx) + VERTEX_OFFSET
			var vz: float = b.position.y + float(k / nx) + VERTEX_OFFSET
			var dep: float = wl[k] - map.get_ground_height(vx, vz)
			if dep < -DECK_GAP and _in_crossing(world, p, Vector2(vx, vz), false):
				continue
			fo[k] = maxf(fo[k], 1.0 - smoothstep(0.0, fd, dep))
	# Around the ford stones.
	var inner: float = p.stone_foam_inner_m if p != null else 0.2
	var sr: float = p.stone_foam_m if p != null else 0.9
	var rad: int = ceili(inner + sr) + 1
	for v: Variant in world.get("items", []):
		var it: Dictionary = v
		if str(it.get("rule", "")) != FORD_RULE:
			continue
		var c: Vector2 = Vector2(float(it.get("x", 0.0)), float(it.get("z", 0.0)))
		var ci: int = floori(c.x - b.position.x)
		var cj: int = floori(c.y - b.position.y)
		for j: int in range(maxi(cj - rad, 0), mini(cj + rad, nz - 1) + 1):
			for i: int in range(maxi(ci - rad, 0), mini(ci + rad, nx - 1) + 1):
				var q: Vector2 = Vector2(b.position.x + float(i) + VERTEX_OFFSET, b.position.y + float(j) + VERTEX_OFFSET)
				var s: float = 1.0 - smoothstep(inner, inner + sr, q.distance_to(c))
				var k: int = j * nx + i
				fo[k] = maxf(fo[k], s)
	# The foam line follows a smooth curve too (not the 1 m cell steps).
	fo = _box_blur(fo, nx, nz)
	# The dry corners (the border of the mesh) take none of either: the fade ends at 0 there.
	for k: int in nx * nz:
		if not _wet(wl[k]):
			fo[k] = 0.0
			ef[k] = 0.0
	var out: Dictionary = {"nx": nx, "nz": nz, "rect": b, "level": wl, "foam": fo, "edge": ef}
	world[META_FIELD] = out
	return out
