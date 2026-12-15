class_name BlendedGround
extends RefCounted
## D-107: the blended ground (node Chao3D) of a semantic map. One MeshInstance3D with one
## ShaderMaterial (chao_misturado.gdshader) over every floor cell of the layout: a quad per
## cell at its height (platforms, ramps sloped) plus short skirts where a floor cell stands
## above its floor neighbor (the platform rims). The material paints the terrain types of
## the TerrainField from its type masks (2 texels per meter) with noise-warped soft edges,
## so the floor shows organic patches instead of tiles. Built once per match; nothing runs
## per frame. Contract: tests/CONTRATO_mapa_semantico.md.

const NODE_NAME: String = "Chao3D"
const MESH_NAME: String = "Chao"
const SHADER: Shader = preload("res://src/core/chao_misturado.gdshader")
## Platform rims: the skirt drops this much (m) below a raised floor (the stone base of the
## platform module starts there).
const SKIRT_DEPTH: float = 0.25
## Edge noise image (tiling) size and frequency.
const NOISE_SIZE: int = 128
const NOISE_FREQUENCY: float = 0.06
const NOISE_SEED: int = 107
const MAX_TYPES: int = 8
## D-115: the world plane (quads per side) and the meta caching the world material.
const WORLD_SUBDIVIDE: int = 7
const META_MATERIAL: StringName = &"ground_material"
## D-117: relief mesh step (m), finite difference of its normals (m), slope at full G mask
## (degrees), wetness bias (m, the chamfer of the cells is a bit short at a corner) and "far".
const WORLD_STEP: float = 2.0
const NORMAL_FD: float = 0.5
const RELIEF_SLOPE_FULL: float = 45.0
const WET_BIAS: float = 0.2
const BIG_DISTANCE: float = 1.0e6
const META_MESH: String = "_ground_mesh"
## D-117 ground color on the relief (the shader uniforms of the same name).
const ROCK_SLOPE: Vector2 = Vector2(14.0, 34.0)
const ROCK_CALM: float = 0.7
const HEIGHT_TONE: float = 0.36
const HEIGHT_PIVOT: float = 0.65
const HEIGHT_TINT: Vector3 = Vector3(0.05, 0.04, -0.03)
const WET_TINT: Vector3 = Vector3(0.62, 0.8, 0.7)
const RELIEF_NOISE_SCALE: Vector2 = Vector2(0.035, 0.31)
const RELIEF_NOISE: float = 0.1
const NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

static var _noise_tex: Texture2D
static var _noise_img: Image


## Builds Chao3D under `parent` for `layout` and the types of `field` (colors from `rules`).
static func build(parent: Node3D, layout: Dictionary, library: TerrainLibrary, field: TerrainField,
		rules: SemanticMapRules) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = NODE_NAME
	parent.add_child(root)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = MESH_NAME
	mi.mesh = _mesh(layout, library)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = material(field, rules)
	root.add_child(mi)
	return root


## D-115: Chao3D of the open world, with the blended material of the world field (built once per
## world, shared by its matches). D-117: the ground is a mesh following the relief (a vertex
## every WORLD_STEP m at the ground height) with the masks in COLOR per vertex: R = height
## normalized by the relief, G = slope / RELIEF_SLOPE_FULL degrees, B = wetness (1 in the water, 0
## at wet_distance m); the material reads them (ground_color, D-104 style B).
static func build_world(parent: Node3D, world: Dictionary, rules: SemanticMapRules) -> Node3D:
	var field: TerrainField = world["field"]
	var root: Node3D = Node3D.new()
	root.name = NODE_NAME
	parent.add_child(root)
	if not world.has(META_MESH):
		world[META_MESH] = _relief_mesh(world)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = MESH_NAME
	mi.mesh = world[META_MESH] as ArrayMesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not field.has_meta(META_MATERIAL):
		var mat: ShaderMaterial = _world_material(field, rules)
		mat.set_shader_parameter(&"relief_masks", true)
		mat.set_shader_parameter(&"rock_color", world.get("rock_color", Color.GRAY))
		field.set_meta(META_MATERIAL, mat)
	mi.material_override = field.get_meta(META_MATERIAL) as ShaderMaterial
	root.add_child(mi)
	return root


## D-117: the relief mesh of `world`: a grid of WORLD_STEP m over the map, vertices on the ground,
## smooth normals and the masks in COLOR (see build_world).
static func _relief_mesh(world: Dictionary) -> ArrayMesh:
	var map: TerrainMap = world["map"]
	var r: Rect2 = map.bounds
	var nx: int = maxi(roundi(r.size.x / WORLD_STEP), 1)
	var nz: int = maxi(roundi(r.size.y / WORLD_STEP), 1)
	var rel: Vector2 = world.get("relief", Vector2(0.0, 1.0))
	var span: float = maxf(rel.y - rel.x, 0.001)
	var wet: PackedFloat32Array = world.get("wet", PackedFloat32Array())
	var wet_d: float = maxf(float(world.get("wet_distance", 8.0)), 0.001)
	var cnx: int = roundi(r.size.x)
	var cnz: int = roundi(r.size.y)
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	verts.resize((nx + 1) * (nz + 1))
	normals.resize(verts.size())
	colors.resize(verts.size())
	for j: int in nz + 1:
		for i: int in nx + 1:
			var x: float = r.position.x + float(i) * WORLD_STEP
			var z: float = r.position.y + float(j) * WORLD_STEP
			var h: float = map.get_ground_height(x, z)
			var k: int = j * (nx + 1) + i
			verts[k] = Vector3(x, h, z)
			var gx: float = map.get_ground_height(x + NORMAL_FD, z) - map.get_ground_height(x - NORMAL_FD, z)
			var gz: float = map.get_ground_height(x, z + NORMAL_FD) - map.get_ground_height(x, z - NORMAL_FD)
			normals[k] = Vector3(-gx, 2.0 * NORMAL_FD, -gz).normalized()
			# Wetness: nearest water among the cells touching this corner (chamfer, m).
			var d: float = BIG_DISTANCE
			if not wet.is_empty():
				var ci: int = roundi(x - r.position.x)
				var cj: int = roundi(z - r.position.y)
				for b: int in range(maxi(cj - 1, 0), mini(cj, cnz - 1) + 1):
					for a: int in range(maxi(ci - 1, 0), mini(ci, cnx - 1) + 1):
						d = minf(d, wet[b * cnx + a])
				d += WET_BIAS
			# Masks (data, not a palette color): R height, G slope, B wetness.
			var mask: Color = Color.WHITE
			mask.r = clampf((h - rel.x) / span, 0.0, 1.0)
			mask.g = clampf(map.get_slope_deg(x, z) / RELIEF_SLOPE_FULL, 0.0, 1.0)
			mask.b = clampf(1.0 - d / wet_d, 0.0, 1.0)
			colors[k] = mask
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize(nx * nz * 6)
	var n: int = 0
	for j: int in nz:
		for i: int in nx:
			var k: int = j * (nx + 1) + i
			# Clockwise seen from above (Godot's front face up).
			idx[n] = k
			idx[n + 1] = k + 1
			idx[n + 2] = k + nx + 2
			idx[n + 3] = k
			idx[n + 4] = k + nx + 2
			idx[n + 5] = k + nx + 1
			n += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Material of a one-hot world field: the masks come straight from the dominant type of each
## sample (no per-weight loop), then are upscaled bilinearly (the soft edges).
static func _world_material(field: TerrainField, rules: SemanticMapRules) -> ShaderMaterial:
	var nt: int = field.ids.size()
	var masks: int = ceili(float(mini(nt, MAX_TYPES)) / float(TerrainField.TYPES_PER_MASK))
	# Two local buffers (types 0..3 and 4..7): writing through an Array of packed arrays would
	# copy the buffer on every write.
	var d0: PackedByteArray = PackedByteArray()
	d0.resize(field.nx * field.nz * 4)
	d0.fill(0)
	var d1: PackedByteArray = d0.duplicate()
	var best: PackedByteArray = field.best
	for k: int in best.size():
		var t: int = best[k]
		if t < TerrainField.TYPES_PER_MASK:
			d0[k * 4 + t] = 255
		elif t < 2 * TerrainField.TYPES_PER_MASK:
			d1[k * 4 + t - TerrainField.TYPES_PER_MASK] = 255
	var data: Array[PackedByteArray] = [d0, d1]
	var up: int = maxi(1, ceili(TerrainField.MASK_TEXELS_PER_M * field.step))
	var images: Array[Image] = []
	for m: int in masks:
		var img: Image = Image.create_from_data(field.nx, field.nz, false, Image.FORMAT_RGBA8, data[m])
		img.resize(field.nx * up, field.nz * up, Image.INTERPOLATE_BILINEAR)
		images.append(img)
	return _material_from(images, field, rules)


## The blended material of `field` (one instance for the whole ground).
static func material(field: TerrainField, rules: SemanticMapRules) -> ShaderMaterial:
	return _material_from(field.mask_images(), field, rules)


static func _material_from(masks: Array[Image], field: TerrainField, rules: SemanticMapRules) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"type_mask", ImageTexture.create_from_image(masks[0]))
	if masks.size() > 1:
		mat.set_shader_parameter(&"type_mask_b", ImageTexture.create_from_image(masks[1]))
	var r: Rect2 = field.get_rect()
	mat.set_shader_parameter(&"mask_rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	# vec4 array uniform: PackedVector4Array (sRGB rgba of each type, data order).
	var colors: PackedVector4Array = PackedVector4Array()
	var rough: PackedFloat32Array = PackedFloat32Array()
	for t: TerrainType in rules.terrain_types:
		colors.append(Vector4(t.color.r, t.color.g, t.color.b, t.color.a))
		rough.append(t.roughness)
	mat.set_shader_parameter(&"type_colors", colors)
	mat.set_shader_parameter(&"type_roughness", rough)
	mat.set_shader_parameter(&"type_count", mini(colors.size(), MAX_TYPES))
	mat.set_shader_parameter(&"edge_noise", _noise())
	return mat


## Tiling noise image shared by every match.
static func _noise() -> Texture2D:
	if _noise_tex != null:
		return _noise_tex
	var n: FastNoiseLite = FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = NOISE_SEED
	n.frequency = NOISE_FREQUENCY
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 3
	var img: Image = n.get_seamless_image(NOISE_SIZE, NOISE_SIZE)
	_noise_img = img.duplicate() as Image
	img.generate_mipmaps()
	_noise_tex = ImageTexture.create_from_image(img)
	return _noise_tex


## D-117: the edge noise (0..1) at uv (repeat, bilinear), as the shader samples it.
static func noise_at(u: float, v: float) -> float:
	if _noise_img == null:
		_noise()
	var w: int = _noise_img.get_width()
	var h: int = _noise_img.get_height()
	var fx: float = fposmod(u, 1.0) * float(w) - 0.5
	var fy: float = fposmod(v, 1.0) * float(h) - 0.5
	var x0: int = floori(fx)
	var y0: int = floori(fy)
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	var a: float = lerpf(_noise_img.get_pixel(posmod(x0, w), posmod(y0, h)).r, _noise_img.get_pixel(posmod(x0 + 1, w), posmod(y0, h)).r, tx)
	var b: float = lerpf(_noise_img.get_pixel(posmod(x0, w), posmod(y0 + 1, h)).r, _noise_img.get_pixel(posmod(x0 + 1, w), posmod(y0 + 1, h)).r, tx)
	return lerpf(a, b, ty)


## D-117: final ground color (albedo before the light, sRGB) at (x, z) of a generate_world world,
## the formula of the ground shader (chao_misturado.gdshader, relief_masks) on the dominant type.
static func ground_color(world: Dictionary, x: float, z: float) -> Color:
	var map: TerrainMap = world["map"]
	var field: TerrainField = world["field"]
	var colors: PackedColorArray = world.get("colors", PackedColorArray())
	var t: int = field.type_index_at(x, z)
	var base: Color = colors[t] if t >= 0 and t < colors.size() else Color.GRAY
	var rock: Color = world.get("rock_color", Color.GRAY)
	var rel: Vector2 = world.get("relief", Vector2(0.0, 1.0))
	var hn: float = clampf((map.get_ground_height(x, z) - rel.x) / maxf(rel.y - rel.x, 0.001), 0.0, 1.0) - HEIGHT_PIVOT
	var slope: float = minf(map.get_slope_deg(x, z), RELIEF_SLOPE_FULL)
	var wet: PackedFloat32Array = world.get("wet", PackedFloat32Array())
	var wd: float = BIG_DISTANCE
	var b: Rect2 = map.bounds
	var ci: int = floori(x - b.position.x)
	var cj: int = floori(z - b.position.y)
	var cnx: int = roundi(b.size.x)
	if not wet.is_empty() and ci >= 0 and cj >= 0 and ci < cnx and cj < roundi(b.size.y):
		wd = wet[cj * cnx + ci]
	var wetness: float = clampf(1.0 - wd / maxf(float(world.get("wet_distance", 8.0)), 0.001), 0.0, 1.0)
	var rk: float = smoothstep(ROCK_SLOPE.x, ROCK_SLOPE.y, slope)
	var c: Vector3 = Vector3(base.r, base.g, base.b).lerp(Vector3(rock.r, rock.g, rock.b), rk)
	var calm: float = 1.0 - ROCK_CALM * rk
	c *= 1.0 + calm * hn * HEIGHT_TONE
	c += HEIGHT_TINT * (calm * hn)
	c = c.lerp(c * WET_TINT, wetness)
	var n: float = (noise_at(x * RELIEF_NOISE_SCALE.x, z * RELIEF_NOISE_SCALE.x) - 0.5) * 1.2 \
		+ (noise_at(x * RELIEF_NOISE_SCALE.y, z * RELIEF_NOISE_SCALE.y) - 0.5) * 0.8
	c *= 1.0 + calm * RELIEF_NOISE * n
	var out: Color = Color.BLACK
	out.r = maxf(c.x, 0.0)
	out.g = maxf(c.y, 0.0)
	out.b = maxf(c.z, 0.0)
	return out


## Floor cells of `layout`: {Vector2i: [y, rise, high_dir (Vector2)]}.
static func _floors(layout: Dictionary, library: TerrainLibrary) -> Dictionary:
	var out: Dictionary = {}
	var cells: Variant = layout.get(TerrainBuilder.FIELD_CELLS, [])
	if not (cells is Array):
		return out
	for v: Variant in cells:
		if not (v is Dictionary):
			continue
		var c: Dictionary = v
		var m: TerrainModule = library.get_module(str(c.get(TerrainBuilder.FIELD_MODULE, "")))
		if m == null or not m.walkable:
			continue
		var rot: float = deg_to_rad(float(c.get(TerrainBuilder.FIELD_ROT, 0)))
		var high: Vector3 = Basis(Vector3.UP, rot) * Vector3.RIGHT
		var ramp: bool = m.tags.has(TerrainMap.TAG_RAMP)
		for di: int in m.footprint.x:
			for dj: int in m.footprint.y:
				out[Vector2i(int(c.get(TerrainBuilder.FIELD_X, 0)) + di, int(c.get(TerrainBuilder.FIELD_Z, 0)) + dj)] = [
					float(c.get(TerrainBuilder.FIELD_Y, 0.0)), m.rise if ramp else 0.0,
					Vector2(roundf(high.x), roundf(high.z))]
	return out


## Height of floor cell `k` (data `f`) at its local corner (u, v) in {0, 1}^2 (TerrainMap rule).
static func _corner(f: Array, u: float, v: float) -> float:
	var d: Vector2 = f[2]
	var t: float = clampf(0.5 + (u - 0.5) * d.x + (v - 0.5) * d.y, 0.0, 1.0)
	return float(f[0]) + float(f[1]) * t


static func _mesh(layout: Dictionary, library: TerrainLibrary) -> ArrayMesh:
	var cs: float = library.cell_size
	var floors: Dictionary = _floors(layout, library)
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	for k: Vector2i in floors:
		var f: Array = floors[k]
		var x0: float = float(k.x) * cs
		var z0: float = float(k.y) * cs
		var h00: float = _corner(f, 0.0, 0.0)
		var h10: float = _corner(f, 1.0, 0.0)
		var h01: float = _corner(f, 0.0, 1.0)
		var h11: float = _corner(f, 1.0, 1.0)
		var p00: Vector3 = Vector3(x0, h00, z0)
		var p10: Vector3 = Vector3(x0 + cs, h10, z0)
		var p01: Vector3 = Vector3(x0, h01, z0 + cs)
		var p11: Vector3 = Vector3(x0 + cs, h11, z0 + cs)
		_tri(verts, normals, p00, p01, p11)
		_tri(verts, normals, p00, p11, p10)
		# Rims toward lower floor neighbors.
		var edges: Array = [[p10, p11, Vector2i(1, 0)], [p01, p00, Vector2i(-1, 0)],
			[p11, p01, Vector2i(0, 1)], [p00, p10, Vector2i(0, -1)]]
		for e: Array in edges:
			var nk: Vector2i = k + (e[2] as Vector2i)
			if not floors.has(nk):
				continue
			var a: Vector3 = e[0]
			var b: Vector3 = e[1]
			var nf: Array = floors[nk]
			var na: float = _height_at(nf, nk, cs, a)
			var nb: float = _height_at(nf, nk, cs, b)
			if a.y - na <= 0.01 and b.y - nb <= 0.01:
				continue
			var ba: Vector3 = Vector3(a.x, maxf(na, a.y - SKIRT_DEPTH), a.z)
			var bb: Vector3 = Vector3(b.x, maxf(nb, b.y - SKIRT_DEPTH), b.z)
			_tri(verts, normals, a, b, bb)
			_tri(verts, normals, a, bb, ba)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh: ArrayMesh = ArrayMesh.new()
	if not verts.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Height of floor cell `k` at world point `p` (on its border).
static func _height_at(f: Array, k: Vector2i, cs: float, p: Vector3) -> float:
	return _corner(f, clampf((p.x - float(k.x) * cs) / cs, 0.0, 1.0), clampf((p.z - float(k.y) * cs) / cs, 0.0, 1.0))


## Flat triangle a, b, c (counter-clockwise seen from the side of its normal (b - a) x (c - a));
## stored clockwise, Godot's front face, so the lit side faces up/out.
static func _tri(verts: PackedVector3Array, normals: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	verts.append(a)
	verts.append(c)
	verts.append(b)
	for i: int in 3:
		normals.append(n)
