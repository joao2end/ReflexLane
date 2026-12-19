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
const META_ARRAYS: String = "_ground_arrays"
## D-117 ground color on the relief (the shader uniforms of the same name).
const ROCK_SLOPE: Vector2 = Vector2(14.0, 34.0)
const ROCK_CALM: float = 0.7
const HEIGHT_TONE: float = 0.36
const HEIGHT_PIVOT: float = 0.65
const HEIGHT_TINT: Vector3 = Vector3(0.05, 0.04, -0.03)
const WET_TINT: Vector3 = Vector3(0.62, 0.8, 0.7)
const RELIEF_NOISE_SCALE: Vector2 = Vector2(0.035, 0.31)
const RELIEF_NOISE: float = 0.1
## D-123 masks: texel size (m) after the low-pass filter; edge warp (shader noise_scale,
## noise_warp and the uv offset of its second channel).
const MASK_STEP: float = 2.0
const MASK_BLOCK: int = 4
const META_MASKS: String = "_ground_masks"
const NOISE_SCALE: float = 0.03
const NOISE_WARP: float = 0.0
const WARP_OFFSET: Vector2 = Vector2(0.37, 0.71)
## D-117 baked relief shading: strength (per unit of n.L above flat) and its range. D-149: softer
## (the photo brings its own light and shade; the night needs a narrower albedo range).
const SHADE_STRENGTH: float = 0.85
const SHADE_RANGE: Vector2 = Vector2(0.7, 1.2)
## On cliffs (past the walkable slope) the shading fades: exposed rock keeps its color.
const CLIFF_CALM: Vector2 = Vector2(30.0, 40.0)
## Luma weights (Rec. 709) and the headroom over the brightest walkable type color.
const LUMA_W: Vector3 = Vector3(0.2126, 0.7152, 0.0722)
const LUMA_HEADROOM: float = 0.07
const NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## D-151: terrain types read by the layer weights, the layers (GroundLayersParams order) and the
## weight under which a layer is not sampled (shader layer_min_weight).
const T_TRAIL: String = "trilha"
const T_LAJE: String = "laje"
const L_MUD: int = 1
const L_LEAVES: int = 2
const L_ROCKY_02: int = 3
const L_ROCKY_03: int = 4
const L_BURNED: int = 5
const LAYER_MIN_WEIGHT: float = 0.002
const META_BIOME: String = "_biome_mask"
const META_BIOME_B: String = "_biome_mask_b"
## Mip level of the CPU copies of the new layers (1K: the shader mirror, less memory).
const CPU_LEVEL: int = 1
const BIOME_FOREST: PackedStringArray = ["bosque", "borda_floresta"]
const BIOME_ROCK: PackedStringArray = ["rocha", "borda_rocha"]
const BIOME_RUIN: PackedStringArray = ["ruina"]
## D-156: the bed mask reaches this many 1 m cells past the water (muddy rim of the banks).
const BED_DILATE: int = 1
## D-156: the waterline mask is full within SHORE_REACH.x m of a waterline cell, none past .y.
const SHORE_REACH: Vector2 = Vector2(0.0, 2.5)

static var _rock_inner_cache: Dictionary = {}

## D-149: 32-bit hash constants of the bombing cells (the shader's cell_hash).
const HASH_K: PackedInt64Array = [2376512323, 3625334849, 2146121005, 2221713035]
const MASK32: int = 0xFFFFFFFF

static var _noise_tex: Texture2D
static var _noise_img: Image
## D-149: CPU copy of the albedo map (decompressed, level 0) for the ground_color mirror.
static var _tex_img: Image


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
	# D-129: a still layer (no physics interpolation).
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not field.has_meta(META_MATERIAL):
		# The GPU gets each MASK_STEP texel as a block of MASK_BLOCK x MASK_BLOCK texels (nearest,
		# MASK_TEXELS_PER_M or finer) and samples the B-spline on the blocks' centers: the same
		# weights as blend_weights on the coarse images.
		var fine: Array[Image] = []
		for img: Image in world_masks(world):
			var big: Image = img.duplicate() as Image
			big.resize(img.get_width() * MASK_BLOCK, img.get_height() * MASK_BLOCK, Image.INTERPOLATE_NEAREST)
			fine.append(big)
		var mat: ShaderMaterial = _material_from(fine, field, rules)
		mat.set_shader_parameter(&"mask_block", float(MASK_BLOCK))
		var look: Dictionary = world.get("ground_look", {})
		mat.set_shader_parameter(&"relief_masks", true)
		mat.set_shader_parameter(&"rock_color", world.get("rock_color", Color.GRAY))
		mat.set_shader_parameter(&"edge_sharpness", float(look.get("edge_sharpness", rules.edge_sharpness)))
		mat.set_shader_parameter(&"shade_dir", look.get("shade_dir", rules.relief_shade_dir.normalized()))
		mat.set_shader_parameter(&"shade_strength", SHADE_STRENGTH)
		mat.set_shader_parameter(&"shade_range", SHADE_RANGE)
		mat.set_shader_parameter(&"luma_floor", float(look.get("min_luma", rules.min_ground_luma)))
		mat.set_shader_parameter(&"luma_cap", float(look.get("max_luma", 1.0)))
		_bind_texture(mat, GroundTextureParams.get_default(), world)
		field.set_meta(META_MATERIAL, mat)
	mi.material_override = field.get_meta(META_MATERIAL) as ShaderMaterial
	root.add_child(mi)
	return root


## D-149/D-151: binds the photographic ground layers (Texture2DArrays), their numbers (data), the
## biome mask of `world` and the rock textures of the cliffs to the world material.
static func _bind_texture(mat: ShaderMaterial, tp: GroundTextureParams, world: Dictionary = {}) -> void:
	var lp: GroundLayersParams = GroundLayersParams.get_default()
	if tp == null or lp == null or lp.albedo_textures.size() < GroundLayersParams.LAYERS:
		return
	var alb: Texture2DArray = TextureLayers.array_of(lp.albedo_textures, lp.albedo_drop_mips)
	var nor: Texture2DArray = TextureLayers.array_of(lp.normal_textures, lp.normal_drop_mips)
	var rough: Texture2DArray = TextureLayers.array_of(lp.roughness_textures, lp.roughness_drop_mips)
	if alb == null or nor == null or rough == null:
		return
	mat.set_shader_parameter(&"ground_texture", true)
	mat.set_shader_parameter(&"tex_albedo", alb)
	mat.set_shader_parameter(&"tex_normal", nor)
	mat.set_shader_parameter(&"tex_roughness", rough)
	mat.set_shader_parameter(&"tex_cell_m", tp.cell_m)
	mat.set_shader_parameter(&"tex_blend_sharpness", tp.blend_sharpness)
	mat.set_shader_parameter(&"tex_hash_seed", tp.hash_seed & MASK32)
	mat.set_shader_parameter(&"tex_detail_contrast", tp.detail_contrast)
	mat.set_shader_parameter(&"tex_photo_gain", tp.photo_gain)
	mat.set_shader_parameter(&"tex_type_gain", tp.type_gain)
	mat.set_shader_parameter(&"tex_type_tint", tp.type_tint)
	mat.set_shader_parameter(&"tex_saturation", tp.saturation)
	mat.set_shader_parameter(&"tex_rock_gain", tp.rock_gain)
	mat.set_shader_parameter(&"tex_normal_strength", tp.normal_strength)
	mat.set_shader_parameter(&"tex_roughness_mix", tp.roughness_mix)
	mat.set_shader_parameter(&"tex_roughness_floor", tp.roughness_floor)
	var means: PackedVector3Array = PackedVector3Array()
	var colors: PackedVector3Array = PackedVector3Array()
	for i: int in GroundLayersParams.LAYERS:
		var m: Color = tp.albedo_mean if i == 0 else lp.albedo_means[i]
		means.append(Vector3(m.r, m.g, m.b))
		var c: Color = lp.layer_colors[i]
		colors.append(Vector3(c.r, c.g, c.b))
	var tiles: PackedFloat32Array = lp.tile_m.duplicate()
	tiles[0] = tp.tile_m
	mat.set_shader_parameter(&"layer_tile", tiles)
	mat.set_shader_parameter(&"layer_mean", means)
	mat.set_shader_parameter(&"layer_color", colors)
	mat.set_shader_parameter(&"layer_contrast", lp.contrast)
	mat.set_shader_parameter(&"layer_gain", lp.layer_gains)
	mat.set_shader_parameter(&"layer_noise_offset", lp.noise_offsets)
	mat.set_shader_parameter(&"layer_noise_scale", lp.mix_noise_scale)
	mat.set_shader_parameter(&"layer_base_score", lp.base_score)
	mat.set_shader_parameter(&"layer_noise_floor", lp.noise_floor)
	mat.set_shader_parameter(&"layer_trail_rock", lp.trail_rock_share)
	mat.set_shader_parameter(&"layer_burned_noise", lp.burned_noise)
	mat.set_shader_parameter(&"layer_min_weight", LAYER_MIN_WEIGHT)
	var wp: WaterParams = WaterParams.get_default()
	if wp != null:
		mat.set_shader_parameter(&"bed_color", Vector3(wp.bed_color.r, wp.bed_color.g, wp.bed_color.b))
		mat.set_shader_parameter(&"bed_gains", Vector3(wp.bed_base_cut, wp.bed_mud_gain, wp.bed_rock_gain))
		mat.set_shader_parameter(&"shore_color", Vector3(wp.shore_color.r, wp.shore_color.g, wp.shore_color.b))
		mat.set_shader_parameter(&"shore_strength", wp.shore_strength)
		mat.set_shader_parameter(&"shore_ramp", wp.shore_ramp)
	if not world.is_empty():
		mat.set_shader_parameter(&"biome_mask", ImageTexture.create_from_image(biome_mask(world)))
		mat.set_shader_parameter(&"biome_mask_b", ImageTexture.create_from_image(biome_mask_b(world)))
		var r: Rect2 = (world["map"] as TerrainMap).bounds
		mat.set_shader_parameter(&"biome_rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	if RockTexture.bind(mat, RockTextureParams.GROUP_RELEVO):
		mat.set_shader_parameter(&"rock_texture", true)


## D-149: low 32 bits of a * b (a, b < 2^32) without overflowing the 64-bit int.
static func _mul32(a: int, b: int) -> int:
	return (a * (b & 0xFFFF) + (((a * (b >> 16)) & 0xFFFF) << 16)) & MASK32


## D-149: the shader's cell_hash (uint math) of bombing cell (cx, cz).
static func _cell_hash(cx: int, cz: int, seed: int) -> int:
	var h: int = _mul32(cx & MASK32, HASH_K[0]) ^ _mul32(cz & MASK32, HASH_K[1]) ^ (seed & MASK32)
	h ^= h >> 16
	h = _mul32(h, HASH_K[2])
	h ^= h >> 15
	h = _mul32(h, HASH_K[3])
	h ^= h >> 16
	return h


## D-149: bilinear sample (repeat) of the albedo map at uv, sRGB, as the shader samples it.
static func _tex_at(img: Image, u: float, v: float) -> Vector3:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var fx: float = fposmod(u, 1.0) * float(w) - 0.5
	var fy: float = fposmod(v, 1.0) * float(h) - 0.5
	var x0: int = floori(fx)
	var y0: int = floori(fy)
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	var a: Color = img.get_pixel(posmod(x0, w), posmod(y0, h)).lerp(img.get_pixel(posmod(x0 + 1, w), posmod(y0, h)), tx)
	var b: Color = img.get_pixel(posmod(x0, w), posmod(y0 + 1, h)).lerp(img.get_pixel(posmod(x0 + 1, w), posmod(y0 + 1, h)), tx)
	var c: Color = a.lerp(b, ty)
	return Vector3(c.r, c.g, c.b)


## D-149: the CPU albedo map (null without texture data).
static func _texture_image(tp: GroundTextureParams) -> Image:
	if _tex_img == null and tp != null and tp.albedo_texture != null:
		var img: Image = tp.albedo_texture.get_image()
		if img != null:
			img = img.duplicate() as Image
			if img.is_compressed():
				img.decompress()
			img.clear_mipmaps()
			img.convert(Image.FORMAT_RGBA8)
			_tex_img = img
	return _tex_img


## D-149: the bombed photo at (x, z) (sRGB): the 4 cells around the point, each rotated and offset
## by its hash, blended with sharpened bilinear weights and a variance-preserving sum (shader).
static func ground_texture_at(tp: GroundTextureParams, img: Image, x: float, z: float) -> Vector3:
	var mean: Vector3 = Vector3(tp.albedo_mean.r, tp.albedo_mean.g, tp.albedo_mean.b)
	var t: Vector3 = mean + bombed_detail(tp, img, mean, tp.tile_m, x, z) * tp.detail_contrast
	return Vector3(maxf(t.x, 0.0), maxf(t.y, 0.0), maxf(t.z, 0.0))


## D-151: the bombed detail (photo minus `mean`, variance-preserving sum of the 4 cells, the cells
## of the base) of `img` repeated every `tile` m at (x, z).
static func bombed_detail(tp: GroundTextureParams, img: Image, mean: Vector3, tile: float, x: float, z: float) -> Vector3:
	var gx: float = x / tp.cell_m - 0.5
	var gz: float = z / tp.cell_m - 0.5
	var ix: int = floori(gx)
	var iz: int = floori(gz)
	var fx: float = gx - float(ix)
	var fz: float = gz - float(iz)
	var qx: float = x / tile
	var qz: float = z / tile
	var ws: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var wsum: float = 0.0
	for k: int in 4:
		var wx: float = fx if k % 2 == 1 else 1.0 - fx
		var wz: float = fz if k / 2 == 1 else 1.0 - fz
		ws[k] = pow(wx * wz, tp.blend_sharpness)
		wsum += ws[k]
	var acc: Vector3 = Vector3.ZERO
	var w2: float = 0.0
	for k: int in 4:
		var wk: float = ws[k] / maxf(wsum, 1e-6)
		var h: int = _cell_hash(ix + k % 2, iz + k / 2, tp.hash_seed)
		var ang: float = float(h & 65535) / 65536.0 * TAU
		var ox: float = float((h >> 16) & 255) / 256.0
		var oz: float = float(h >> 24) / 256.0
		var cs: float = cos(ang)
		var sn: float = sin(ang)
		acc += (_tex_at(img, cs * qx - sn * qz + ox, sn * qx + cs * qz + oz) - mean) * wk
		w2 += wk * wk
	return acc / sqrt(maxf(w2, 1e-6))


## D-151: biome mask of `world` (cached; RGBA8, GroundLayersParams.mask_step m texels over the map
## bounds, sampled bilinear by the shader and by ground_layer_weights): R = near water (wet grid) or
## in the lows of the relief, G = near the groves (bosque, borda_floresta blockers), B = near the
## rocks (rocha, borda_rocha), A = near the ruins; each 1 at the near end of its ramp, 0 past it.
static func biome_mask(world: Dictionary) -> Image:
	if world.has(META_BIOME):
		return world[META_BIOME]
	var lp: GroundLayersParams = GroundLayersParams.get_default()
	var step: float = lp.mask_step if lp != null else 2.0
	var map: TerrainMap = world["map"]
	var r: Rect2 = map.bounds
	var nx: int = maxi(roundi(r.size.x / step), 1)
	var nz: int = maxi(roundi(r.size.y / step), 1)
	var rel: Vector2 = world.get("relief", Vector2(0.0, 1.0))
	var span: float = maxf(rel.y - rel.x, 0.001)
	var wet: PackedFloat32Array = world.get("wet", PackedFloat32Array())
	var cnx: int = roundi(r.size.x)
	var cnz: int = roundi(r.size.y)
	var ramps: Array[Vector2] = [Vector2(2.0, 9.0), Vector2(2.0, 9.0), Vector2(2.0, 9.0), Vector2(3.0, 11.0)]
	var low: Vector2 = Vector2(0.1, 0.28)
	if lp != null:
		ramps = [lp.water_ramp, lp.forest_ramp, lp.rock_ramp, lp.ruin_ramp]
		low = lp.low_ramp
	var dist: Array[PackedFloat32Array] = []
	for rules: PackedStringArray in [BIOME_FOREST, BIOME_ROCK, BIOME_RUIN]:
		var d: PackedFloat32Array = PackedFloat32Array()
		d.resize(nx * nz)
		d.fill(BIG_DISTANCE)
		var reach: float = ramps[dist.size() + 1].y + step
		var rad: int = ceili(reach / step)
		for v: Variant in world.get("blockers", []):
			var it: Dictionary = v
			if not rules.has(str(it.get("rule", ""))):
				continue
			var bx: float = float(it.get("x", 0.0))
			var bz: float = float(it.get("z", 0.0))
			# D-154: a scanned rock counts from the inside of its footprint (fewer, bigger rocks keep
			# the same smooth rocky ground around the outcrop).
			var inner: float = _rock_inner(str(it.get("m", ""))) * float(it.get("scale", 1.0)) if rules == BIOME_ROCK else 0.0
			var ci: int = floori((bx - r.position.x) / step)
			var cj: int = floori((bz - r.position.y) / step)
			var rad_i: int = rad + ceili(inner / step)
			for j: int in range(maxi(cj - rad_i, 0), mini(cj + rad_i, nz - 1) + 1):
				var tz: float = r.position.y + (float(j) + 0.5) * step
				for i: int in range(maxi(ci - rad_i, 0), mini(ci + rad_i, nx - 1) + 1):
					var tx: float = r.position.x + (float(i) + 0.5) * step
					var dd: float = maxf(Vector2(tx - bx, tz - bz).length() - inner, 0.0)
					if dd < d[j * nx + i]:
						d[j * nx + i] = dd
		dist.append(d)
	var data: PackedByteArray = PackedByteArray()
	data.resize(nx * nz * 4)
	for j: int in nz:
		var z: float = r.position.y + (float(j) + 0.5) * step
		for i: int in nx:
			var x: float = r.position.x + (float(i) + 0.5) * step
			var wd: float = BIG_DISTANCE
			var ci: int = floori(x - r.position.x)
			var cj: int = floori(z - r.position.y)
			if not wet.is_empty() and ci >= 0 and cj >= 0 and ci < cnx and cj < cnz:
				wd = wet[cj * cnx + ci]
			var hn: float = clampf((map.get_ground_height(x, z) - rel.x) / span, 0.0, 1.0)
			var k: int = j * nx + i
			var mud: float = maxf(1.0 - smoothstep(ramps[0].x, ramps[0].y, wd), 1.0 - smoothstep(low.x, low.y, hn))
			var vals: Array[float] = [mud, 1.0 - smoothstep(ramps[1].x, ramps[1].y, dist[0][k]),
				1.0 - smoothstep(ramps[2].x, ramps[2].y, dist[1][k]), 1.0 - smoothstep(ramps[3].x, ramps[3].y, dist[2][k])]
			for c: int in 4:
				data[k * 4 + c] = clampi(roundi(vals[c] * 255.0), 0, 255)
	var img: Image = Image.create_from_data(nx, nz, false, Image.FORMAT_RGBA8, data)
	world[META_BIOME] = img
	return img


## D-154: inner half size (m, unscaled) of the footprint of a scanned rock (rr_*); 0 for the others.
static func _rock_inner(id: String) -> float:
	if not RockTexture.is_scan_model(id):
		return 0.0
	if _rock_inner_cache.has(id):
		return _rock_inner_cache[id]
	var mesh: ArrayMesh = DecorationBuilder.model_mesh(id, null)
	var v: float = 0.0
	if mesh != null:
		var a: AABB = mesh.get_aabb()
		v = minf(a.size.x, a.size.z) * 0.5
	_rock_inner_cache[id] = v
	return v


## D-151: second biome mask of `world` (cached; RGBA8, same texels as biome_mask): R = near the
## trail cells (trilha), G = near the paving cells (laje), from the generator's type of each cell
## (smooth distance ramps: the blended type weights change too fast for a soft layer border).
static func biome_mask_b(world: Dictionary) -> Image:
	if world.has(META_BIOME_B):
		return world[META_BIOME_B]
	var lp: GroundLayersParams = GroundLayersParams.get_default()
	var step: float = lp.mask_step if lp != null else 2.0
	var ramps: Array[Vector2] = [Vector2(0.5, 9.0), Vector2(0.5, 9.0)]
	if lp != null:
		ramps = [lp.trail_ramp, lp.laje_ramp]
	var map: TerrainMap = world["map"]
	var field: TerrainField = world["field"]
	var r: Rect2 = map.bounds
	var fr: Rect2 = field.get_rect()
	var nx: int = maxi(roundi(r.size.x / step), 1)
	var nz: int = maxi(roundi(r.size.y / step), 1)
	var data: PackedByteArray = PackedByteArray()
	data.resize(nx * nz * 4)
	data.fill(0)
	for c: int in 2:
		var t: int = field.ids.find(T_TRAIL if c == 0 else T_LAJE)
		if t < 0:
			continue
		var d: PackedFloat32Array = PackedFloat32Array()
		d.resize(nx * nz)
		d.fill(BIG_DISTANCE)
		var rad: int = ceili((ramps[c].y + step) / step)
		for k: int in field.best.size():
			if field.best[k] != t:
				continue
			var bx: float = fr.position.x + (float(k % field.nx) + 0.5) * field.step
			var bz: float = fr.position.y + (float(k / field.nx) + 0.5) * field.step
			var ci: int = floori((bx - r.position.x) / step)
			var cj: int = floori((bz - r.position.y) / step)
			for j: int in range(maxi(cj - rad, 0), mini(cj + rad, nz - 1) + 1):
				var tz: float = r.position.y + (float(j) + 0.5) * step
				for i: int in range(maxi(ci - rad, 0), mini(ci + rad, nx - 1) + 1):
					var dd: float = Vector2(r.position.x + (float(i) + 0.5) * step - bx, tz - bz).length()
					if dd < d[j * nx + i]:
						d[j * nx + i] = dd
		for k: int in nx * nz:
			data[k * 4 + c] = clampi(roundi((1.0 - smoothstep(ramps[c].x, ramps[c].y, d[k])) * 255.0), 0, 255)
	_bed_channel(world, data, nx, nz, step)
	var img: Image = Image.create_from_data(nx, nz, false, Image.FORMAT_RGBA8, data)
	world[META_BIOME_B] = img
	return img


## D-156: channels B and A of biome_mask_b. B: the river/pool bed (WaterParams bed_depth_ramp of
## the water depth of each 1 m cell, the largest over the texel and BED_DILATE cells around it: the
## muddy rim of the bank too). A: the waterline (nearness, SHORE_REACH, to the water cells whose bank
## stands above the surface, shore_depth_m).
static func _bed_channel(world: Dictionary, data: PackedByteArray, nx: int, nz: int, step: float) -> void:
	var wp: WaterParams = WaterParams.get_default()
	if wp == null:
		return
	var map: TerrainMap = world["map"]
	var r: Rect2 = map.bounds
	var cnx: int = roundi(r.size.x)
	var cnz: int = roundi(r.size.y)
	var bed: PackedFloat32Array = PackedFloat32Array()
	bed.resize(cnx * cnz)
	var rim: PackedFloat32Array = PackedFloat32Array()
	rim.resize(cnx * cnz)
	for j: int in cnz:
		for i: int in cnx:
			var x: float = r.position.x + float(i) + 0.5
			var z: float = r.position.y + float(j) + 0.5
			var lv: float = map.get_water_level(x, z)
			if is_finite(lv) and lv > -1.0e20:
				var dep: float = lv - map.get_ground_height(x, z)
				# Under a bridge deck the map reads the deck: still a bed.
				bed[j * cnx + i] = 1.0 if dep < 0.0 else smoothstep(wp.bed_depth_ramp.x, wp.bed_depth_ramp.y, dep)
				# The waterline: a water cell whose bank stands above the surface (not a deck).
				if dep < wp.shore_depth_m and not WaterSurface.under_bridge(world, x, z):
					rim[j * cnx + i] = 1.0
	var per: int = maxi(roundi(step), 1)
	for tj: int in nz:
		for ti: int in nx:
			var v: float = 0.0
			for j: int in range(maxi(tj * per - BED_DILATE, 0), mini((tj + 1) * per + BED_DILATE, cnz)):
				for i: int in range(maxi(ti * per - BED_DILATE, 0), mini((ti + 1) * per + BED_DILATE, cnx)):
					v = maxf(v, bed[j * cnx + i])
			data[(tj * nx + ti) * 4 + 2] = clampi(roundi(v * 255.0), 0, 255)
			# Nearness of the texel center to the waterline cells (A: a smooth line, not dots).
			var cx: float = (float(ti) + 0.5) * float(per)
			var cz: float = (float(tj) + 0.5) * float(per)
			var best: float = SHORE_REACH.y + 1.0
			for j: int in range(maxi(floori(cz - SHORE_REACH.y), 0), mini(ceili(cz + SHORE_REACH.y), cnz)):
				for i: int in range(maxi(floori(cx - SHORE_REACH.y), 0), mini(ceili(cx + SHORE_REACH.y), cnx)):
					if rim[j * cnx + i] > 0.0:
						best = minf(best, Vector2(float(i) + 0.5 - cx, float(j) + 0.5 - cz).length())
			var rv: float = clampf(1.0 - (best - SHORE_REACH.x) / (SHORE_REACH.y - SHORE_REACH.x), 0.0, 1.0)
			data[(tj * nx + ti) * 4 + 3] = clampi(roundi(rv * 255.0), 0, 255)


## D-151: the 6 layer weights (GroundLayersParams order, sum 1) of the ground at (x, z) of a
## generate_world world: the shader's scores (biome mask, trail/paving weights, large scale noise).
static func ground_layer_weights(world: Dictionary, x: float, z: float) -> PackedFloat32Array:
	return _layer_weights(world, x, z)


static func _layer_weights(world: Dictionary, x: float, z: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(GroundLayersParams.LAYERS)
	var lp: GroundLayersParams = GroundLayersParams.get_default()
	if lp == null:
		out[0] = 1.0
		return out
	var r: Rect2 = (world["map"] as TerrainMap).bounds
	var bu: float = (x - r.position.x) / r.size.x
	var bv: float = (z - r.position.y) / r.size.y
	var bm: Color = _sample(biome_mask(world), bu, bv)
	var bb: Color = _sample(biome_mask_b(world), bu, bv)
	var nz: PackedFloat32Array = PackedFloat32Array()
	nz.resize(GroundLayersParams.LAYERS)
	for j: int in GroundLayersParams.LAYERS:
		var o: Vector2 = lp.noise_offsets[j] if j < lp.noise_offsets.size() else Vector2.ZERO
		nz[j] = noise_at(x * lp.mix_noise_scale + o.x, z * lp.mix_noise_scale + o.y)
	var g: PackedFloat32Array = lp.layer_gains
	var nf: float = lp.noise_floor
	# D-156: the bed under the water (biome_mask_b B): less base, more mud and stones.
	var wp: WaterParams = WaterParams.get_default()
	var bed: Vector3 = Vector3(0.0, 0.0, 0.0)
	if wp != null:
		bed = Vector3(wp.bed_base_cut, wp.bed_mud_gain, wp.bed_rock_gain) * bb.b
	out[0] = lp.base_score * (1.0 - bed.x)
	out[L_MUD] = (g[L_MUD] * bm.r + bed.y) * (nf + nz[L_MUD])
	out[L_LEAVES] = g[L_LEAVES] * bm.g * (nf + nz[L_LEAVES])
	out[L_ROCKY_02] = (g[L_ROCKY_02] * clampf(bb.r + lp.trail_rock_share * bm.b, 0.0, 1.0) + bed.z) * (nf + nz[L_ROCKY_02])
	out[L_ROCKY_03] = (g[L_ROCKY_03] * bm.b + bed.z) * (nf + nz[L_ROCKY_03])
	out[L_BURNED] = g[L_BURNED] * maxf(bm.a, bb.g) * smoothstep(lp.burned_noise.x, lp.burned_noise.y, nz[L_BURNED])
	var sum: float = 0.0
	for v: float in out:
		sum += v
	for j: int in out.size():
		out[j] /= maxf(sum, 1e-6)
	return out


## D-151: the graded ground layers at (x, z) (shader): [color (Vector3, sRGB), base photo luma ratio].
static func _layers_color(tp: GroundTextureParams, x: float, z: float, base: Vector3, lw: PackedFloat32Array) -> Array:
	var lp: GroundLayersParams = GroundLayersParams.get_default()
	var mean0: Vector3 = Vector3(tp.albedo_mean.r, tp.albedo_mean.g, tp.albedo_mean.b)
	var tx: Vector3 = ground_texture_at(tp, _texture_image(tp), x, z)
	var gc: Vector3 = (tx * tp.photo_gain).lerp(base * tp.type_gain * tx / mean0.max(Vector3(0.001, 0.001, 0.001)), tp.type_tint)
	var l0: float = LUMA_W.dot(gc)
	gc = Vector3(l0, l0, l0).lerp(gc, tp.saturation)
	var gm: Vector3 = (mean0 * tp.photo_gain).lerp(base * tp.type_gain, tp.type_tint)
	var lm: float = LUMA_W.dot(gm)
	gm = Vector3(lm, lm, lm).lerp(gm, tp.saturation)
	var lr: float = LUMA_W.dot(tx) / maxf(LUMA_W.dot(mean0), 0.001)
	if lp == null:
		return [gc, lr]
	var smooth_c: Vector3 = gm * lw[0]
	var dev: Vector3 = (gc - gm) * lw[0]
	var lw2: float = lw[0] * lw[0]
	for j: int in range(1, GroundLayersParams.LAYERS):
		if lw[j] < LAYER_MIN_WEIGHT:
			continue
		var c: Color = lp.layer_colors[j]
		var m: Color = lp.albedo_means[j]
		var img: Image = TextureLayers.cpu_image(lp.albedo_textures[j], CPU_LEVEL)
		var d: Vector3 = Vector3.ZERO
		if img != null:
			d = bombed_detail(tp, img, Vector3(m.r, m.g, m.b), lp.tile_m[j], x, z) * lp.contrast[j]
		smooth_c += Vector3(c.r, c.g, c.b) * lw[j]
		dev += d * lw[j]
		lw2 += lw[j] * lw[j]
	return [smooth_c + dev / sqrt(maxf(lw2, 1e-6)), lr]


## D-117: the relief mesh of `world`: a grid of WORLD_STEP m over the map, vertices on the ground,
## smooth normals and the masks in COLOR (see build_world).
static func _relief_mesh(world: Dictionary) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, prepare_world(world))
	return mesh


## D-122/D-117: the CPU part of the ground of `world` (mesh arrays and the filtered type masks),
## cached in it; safe on a worker thread (no RenderingServer), so the loading screen only
## uploads them on the main thread.
static func prepare_world(world: Dictionary) -> Array:
	world_masks(world)
	biome_mask(world)
	biome_mask_b(world)
	if world.has(META_ARRAYS):
		return world[META_ARRAYS]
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
	world[META_ARRAYS] = arrays
	return arrays


## D-123: the type masks of a generate_world world (cached in it): one-hot weights of the 1 m
## cells, low-pass filtered (Lanczos down to MASK_STEP m texels), so the borders between types
## are smooth curves and not 1 m stairs. The shader samples exactly these images (linear).
static func world_masks(world: Dictionary) -> Array[Image]:
	if world.has(META_MASKS):
		var cached: Array[Image] = []
		cached.assign(world[META_MASKS])
		return cached
	var field: TerrainField = world["field"]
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
	var out: Array[Image] = []
	var w: int = maxi(roundi(float(field.nx) * field.step / MASK_STEP), 1)
	var h: int = maxi(roundi(float(field.nz) * field.step / MASK_STEP), 1)
	for d: PackedByteArray in [d0, d1]:
		var img: Image = Image.create_from_data(field.nx, field.nz, false, Image.FORMAT_RGBA8, d)
		img.resize(w, h, Image.INTERPOLATE_LANCZOS)
		out.append(img)
	world[META_MASKS] = out
	return out


## D-123: blend weights {type id: weight} (sum 1) the ground shader uses at (x, z): the edge
## noise warp, the filtered masks (linear) and the sharpening (edge_sharpness).
static func blend_weights(world: Dictionary, x: float, z: float) -> Dictionary:
	var field: TerrainField = world["field"]
	var masks: Array[Image] = world_masks(world)
	var look: Dictionary = world.get("ground_look", {})
	var e: float = float(look.get("edge_sharpness", 1.0))
	var r: Rect2 = field.get_rect()
	var wx: float = noise_at(x * NOISE_SCALE, z * NOISE_SCALE) - 0.5
	var wz: float = noise_at(x * NOISE_SCALE + WARP_OFFSET.x, z * NOISE_SCALE + WARP_OFFSET.y) - 0.5
	var u: float = (x + wx * 2.0 * NOISE_WARP - r.position.x) / r.size.x
	var v: float = (z + wz * 2.0 * NOISE_WARP - r.position.y) / r.size.y
	var out: Dictionary = {}
	var sum: float = 0.0
	var nt: int = mini(field.ids.size(), MAX_TYPES)
	for m: int in masks.size():
		var c: Color = _sample_bspline(masks[m], u, v)
		for ch: int in TerrainField.TYPES_PER_MASK:
			var t: int = m * TerrainField.TYPES_PER_MASK + ch
			if t >= nt:
				break
			var k: float = pow(maxf(c[ch], 0.0), e)
			out[field.ids[t]] = k
			sum += k
	for id: Variant in out:
		out[id] = float(out[id]) / maxf(sum, 0.0001)
	return out


## Cubic B-spline sample of `img` at uv (texel centers at (i + 0.5) / size, clamped): the
## smooth sampling of the ground shader (its borders are curves, without the kinks of linear).
static func _sample_bspline(img: Image, u: float, v: float) -> Color:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var sx: float = u * float(w) - 0.5
	var sy: float = v * float(h) - 0.5
	var ix: int = floori(sx)
	var iy: int = floori(sy)
	var wx: Vector4 = _bspline_weights(sx - float(ix))
	var wy: Vector4 = _bspline_weights(sy - float(iy))
	var out: Color = Color.BLACK
	out.a = 0.0
	for b: int in 4:
		var yy: int = clampi(iy - 1 + b, 0, h - 1)
		var row: Color = Color.BLACK
		row.a = 0.0
		for a: int in 4:
			row += img.get_pixel(clampi(ix - 1 + a, 0, w - 1), yy) * wx[a]
		out += row * wy[b]
	return out


static func _bspline_weights(f: float) -> Vector4:
	var f2: float = f * f
	var f3: float = f2 * f
	return Vector4((1.0 - f) * (1.0 - f) * (1.0 - f), 4.0 - 6.0 * f2 + 3.0 * f3, 1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3, f3) / 6.0


## Linear sample of `img` at uv (texel centers at (i + 0.5) / size, clamped to the edge).
static func _sample(img: Image, u: float, v: float) -> Color:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var fx: float = clampf(u * float(w) - 0.5, 0.0, float(w - 1))
	var fy: float = clampf(v * float(h) - 0.5, 0.0, float(h - 1))
	var x0: int = mini(int(fx), w - 1)
	var y0: int = mini(int(fy), h - 1)
	var x1: int = mini(x0 + 1, w - 1)
	var y1: int = mini(y0 + 1, h - 1)
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	return img.get_pixel(x0, y0).lerp(img.get_pixel(x1, y0), tx).lerp(img.get_pixel(x0, y1).lerp(img.get_pixel(x1, y1), tx), ty)


## Rec. 709 luma of an sRGB color (the readability rules of the ground use it).
static func luma(c: Color) -> float:
	return LUMA_W.x * c.r + LUMA_W.y * c.g + LUMA_W.z * c.b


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
	mat.set_shader_parameter(&"noise_scale", NOISE_SCALE)
	mat.set_shader_parameter(&"noise_warp", NOISE_WARP)
	mat.set_shader_parameter(&"edge_sharpness", rules.edge_sharpness)
	return mat


## Tiling noise image shared by every match (also the rock shader's edge_noise, D-151).
static func noise_texture() -> Texture2D:
	return _noise()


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
	var look: Dictionary = world.get("ground_look", {})
	var base: Vector3 = Vector3.ZERO
	var ws: Dictionary = blend_weights(world, x, z)
	for t: int in mini(field.ids.size(), colors.size()):
		var wt: float = float(ws.get(field.ids[t], 0.0))
		base += Vector3(colors[t].r, colors[t].g, colors[t].b) * wt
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
	var rock_c: Vector3 = Vector3(rock.r, rock.g, rock.b)
	# D-149/D-151: the photographic ground layers (fade out past the walkable slope).
	var tp: GroundTextureParams = GroundTextureParams.get_default()
	var img: Image = _texture_image(tp)
	if img != null:
		# D-156: the river/pool bed is earth and stones (the blue comes from the water surface).
		var wp: WaterParams = WaterParams.get_default()
		if wp != null:
			var bed: float = _sample(biome_mask_b(world), (x - b.position.x) / b.size.x, (z - b.position.y) / b.size.y).b
			base = base.lerp(Vector3(wp.bed_color.r, wp.bed_color.g, wp.bed_color.b), bed)
		var fade: float = 1.0 - smoothstep(CLIFF_CALM.x, CLIFF_CALM.y, slope)
		var lc: Array = _layers_color(tp, x, z, base, _layer_weights(world, x, z))
		base = base.lerp(lc[0] as Vector3, fade)
		rock_c = rock_c.lerp(rock_c * tp.rock_gain * float(lc[1]), fade)
	# D-151: the cliffs take the rock textures (group relevo, normal of the relief).
	var gx: float = (map.get_ground_height(x + NORMAL_FD, z) - map.get_ground_height(x - NORMAL_FD, z)) / (2.0 * NORMAL_FD)
	var gz: float = (map.get_ground_height(x, z + NORMAL_FD) - map.get_ground_height(x, z - NORMAL_FD)) / (2.0 * NORMAL_FD)
	var nrm: Vector3 = Vector3(-gx, 1.0, -gz).normalized()
	var cliff: float = smoothstep(CLIFF_CALM.x, CLIFF_CALM.y, slope) if RockTexture.params() != null else 0.0
	if cliff > 0.001:
		var rc: Color = RockTexture.albedo(RockTextureParams.GROUP_RELEVO, Vector3(x, map.get_ground_height(x, z), z), nrm)
		rock_c = rock_c.lerp(Vector3(rc.r, rc.g, rc.b), cliff)
	var rk: float = smoothstep(ROCK_SLOPE.x, ROCK_SLOPE.y, slope)
	var c: Vector3 = base.lerp(rock_c, rk)
	# D-151: the textured cliffs keep the rock photo (no height tone, wetness or noise on them).
	var calm: float = (1.0 - ROCK_CALM * rk) * (1.0 - cliff)
	c *= 1.0 + calm * hn * HEIGHT_TONE
	c += HEIGHT_TINT * (calm * hn)
	c = c.lerp(c * WET_TINT, wetness * (1.0 - cliff))
	var n: float = (noise_at(x * RELIEF_NOISE_SCALE.x, z * RELIEF_NOISE_SCALE.x) - 0.5) * 1.2 \
		+ (noise_at(x * RELIEF_NOISE_SCALE.y, z * RELIEF_NOISE_SCALE.y) - 0.5) * 0.8
	c *= 1.0 + calm * RELIEF_NOISE * n
	# D-156: the light waterline on the bank cells of the water.
	var wpp: WaterParams = WaterParams.get_default()
	if img != null and wpp != null:
		var rim: float = _sample(biome_mask_b(world), (x - b.position.x) / b.size.x, (z - b.position.y) / b.size.y).a
		var sh: float = smoothstep(wpp.shore_ramp.x, wpp.shore_ramp.y, rim) * wpp.shore_strength
		c = c.lerp(Vector3(wpp.shore_color.r, wpp.shore_color.g, wpp.shore_color.b), sh)
	# Relief shading baked in the ground (D-117): slopes facing shade_dir lighter, the others darker.
	var shade: float = relief_shade(nrm, look.get("shade_dir", Vector3.UP))
	c *= lerpf(shade, 1.0, smoothstep(CLIFF_CALM.x, CLIFF_CALM.y, slope))
	return _luma_clamp(c, float(look.get("min_luma", 0.0)), float(look.get("max_luma", 1.0)))


## D-117: the baked relief shading factor of a ground with normal `nrm` (1 on flat ground).
static func relief_shade(nrm: Vector3, dir: Vector3) -> float:
	return clampf(1.0 + SHADE_STRENGTH * (nrm.dot(dir) - dir.y), SHADE_RANGE.x, SHADE_RANGE.y)


## Color `c` (sRGB) scaled so its luma stays in [lo, hi].
static func _luma_clamp(c: Vector3, lo: float, hi: float) -> Color:
	var col: Color = Color.BLACK
	col.r = maxf(c.x, 0.0)
	col.g = maxf(c.y, 0.0)
	col.b = maxf(c.z, 0.0)
	var l: float = luma(col)
	if l > 0.0001 and (l < lo or l > hi):
		var f: float = clampf(l, lo, hi) / l
		col.r *= f
		col.g *= f
		col.b *= f
	return col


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
