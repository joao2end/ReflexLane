class_name RockTexture
extends RefCounted
## D-151: the rocks of the open world with the Poly Haven photos (RockTextureParams,
## res://data/rochas_textura.tres). The stone surfaces of the stone models (Arena3D and
## Decoracao3D, D-119) use rocha_textura.gdshader: triplanar projection in world space, the layer
## weights by group (blocker label: rocha, borda_rocha, ruina; the cliffs of the ground: relevo),
## normal and roughness, matte, no emission. The same model (stone_largeB) is a natural rock and a
## ruin: the shader reads a world mask of the ruins at the instance origin (ruin_mask), so the
## MultiMesh stays one per model and chunk (D-129) and its buffer keeps 12 floats per instance.
## layer_weights / albedo are the CPU mirror of the shader (same formula; the ground shader uses
## the "relevo" group on its cliffs, BlendedGround.ground_color). Contract:
## tests/CONTRATO_terrenos_d151.md.

const SHADER: Shader = preload("res://src/core/rocha_textura.gdshader")
## Stone models (D-119 ids) whose stone surfaces take the rock shader.
## D-153: the carved ruins of the estruturas pack (ruina_lavrada_*) are dressed stone too.
## D-154: the scanned Poly Haven rocks (rr_*) too.
const STONE_MODEL_RE: String = "^(rr_|rock_|stone_|cliff_|statue_|Rock_|bridge_(side|center)_stone|path_stone|ruina_lavrada_)"
## D-154: scanned rocks (res://assets/rochas_realistas, manifest kind penhasco = cliff edge).
const SCAN_MODEL_RE: String = "^rr_"
const SCAN_KIND_CLIFF: String = "penhasco"
const META_SCAN_MATERIALS: String = "_scan_materials"
## Texels darker than this (luma) are the empty part of a scan atlas (left out of its mean).
const SCAN_EMPTY_LUMA: float = 0.02
## Models always drawn as dressed stone (ruins) or as cliff edges, whatever their label.
const RUIN_MODEL_RE: String = "^(statue_|bridge_(side|center)_stone|ruina_lavrada_)"
const EDGE_MODEL_RE: String = "^cliff_"
## Labels of the blockers/items that mark the ruin mask.
const RUIN_RULES: PackedStringArray = ["ruina"]
## Ruin mask texel (m): one texel per blocker origin.
const RUIN_MASK_STEP: float = 1.0
## Noise uv offset of the Aerial 01/02 swap (the Rock Wall/Marble swap has none).
const TOP_NOISE_OFFSET: Vector2 = Vector2(0.5, 0.5)
## uv offset of each layer (decorrelates the layers on the same face).
const LAYER_UV_OFFSET: Vector2 = Vector2(0.37, 0.61)
const META_MATERIALS: String = "_rock_materials"
const META_MESHES: String = "_rock_meshes"
## Triplanar axes under this weight are not sampled (the shader skips them too).
const AXIS_MIN: float = 0.001
const LUMA_W: Vector3 = Vector3(0.2126, 0.7152, 0.0722)

static var _re: RegEx
static var _ruin_re: RegEx
static var _edge_re: RegEx
static var _scan_re: RegEx
static var _scan_entries: Dictionary = {}
static var _scan_loaded: bool = false
static var _scan_luma: Dictionary = {}


static func params() -> RockTextureParams:
	return RockTextureParams.get_default()


## True for a stone model id (D-119).
static func is_stone_model(id: String) -> bool:
	if _re == null:
		_re = RegEx.create_from_string(STONE_MODEL_RE)
		_ruin_re = RegEx.create_from_string(RUIN_MODEL_RE)
		_edge_re = RegEx.create_from_string(EDGE_MODEL_RE)
	return _re.search(id) != null


## Stone surface: material of the "pedra" family of the D-119 (role with stone/rock/cliff, not the
## moss, leaves or wood). The pipelines name the materials "<model>_<role>": the role of model `id`
## is read without the model id (Rock_Moss_2_Rock is rock, Rock_Moss_2_Green is moss).
static func is_stone_material(mat: Material, id: String = "") -> bool:
	if mat == null:
		return false
	var low: String = mat.resource_name.to_lower()
	if id != "" and low.begins_with(id.to_lower() + "_"):
		low = low.substr(id.length() + 1)
	for k: String in ["fall", "autumn", "snow", "dead", "leaf", "green", "grass", "plant", "bush", "moss"]:
		if low.contains(k):
			return false
	for k: String in ["stone", "rock", "cliff"]:
		if low.contains(k):
			return true
	return false


## The group whose weights apply to `group` (unknown labels are natural rock).
static func group_of(p: RockTextureParams, group: String) -> String:
	return group if p.side_weights.has(group) else RockTextureParams.GROUP_ROCHA


# === CPU mirror ==================================================================================

## The 5 layer weights (layer_ids order, sum 1) at world position `pos` with world normal `nrm`.
static func layer_weights(group: String, pos: Vector3, nrm: Vector3) -> PackedFloat32Array:
	var p: RockTextureParams = params()
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(RockTextureParams.LAYERS)
	if p == null:
		out[0] = 1.0
		return out
	var g: String = group_of(p, group)
	return _weights(p, PackedFloat32Array(p.side_weights[g]), PackedFloat32Array(p.top_weights[g]), pos, nrm.normalized())


static func _weights(p: RockTextureParams, sw: PackedFloat32Array, tw: PackedFloat32Array, pos: Vector3, n: Vector3) -> PackedFloat32Array:
	var t: float = smoothstep(p.top_range.x, p.top_range.y, n.y)
	var s: float = p.mix_noise_scale
	var m1: float = smoothstep(p.variation_window.x, p.variation_window.y, BlendedGround.noise_at(pos.x * s, pos.z * s))
	var m2: float = smoothstep(p.variation_window.x, p.variation_window.y,
		BlendedGround.noise_at(pos.x * s + TOP_NOISE_OFFSET.x, pos.z * s + TOP_NOISE_OFFSET.y))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(RockTextureParams.LAYERS)
	var sum: float = 0.0
	for i: int in RockTextureParams.LAYERS:
		var a: float = sw[i] if i < sw.size() else 0.0
		var b: float = tw[i] if i < tw.size() else 0.0
		# Rock Wall / Marble Rock swapped by m1, Aerial 01 / 02 by m2 (the pair keeps its total).
		var f: float = 1.0
		if i == 0:
			f = 2.0 * (1.0 - m1)
		elif i == 1:
			f = 2.0 * m1
		elif i == 2:
			f = 2.0 * (1.0 - m2)
		elif i == 3:
			f = 2.0 * m2
		out[i] = maxf(((1.0 - t) * a + t * b) * f, 0.0)
		sum += out[i]
	for i: int in out.size():
		out[i] = out[i] / sum if sum > 1e-6 else (1.0 if i == 0 else 0.0)
	return out


## Triplanar axis weights (|n|^sharpness, sum 1).
static func axis_weights(n: Vector3, sharp: float) -> Vector3:
	var a: Vector3 = Vector3(pow(absf(n.x), sharp), pow(absf(n.y), sharp), pow(absf(n.z), sharp))
	return a / maxf(a.x + a.y + a.z, 1e-6)


## Albedo (sRGB, before the light) of the rock of `group` at `pos` with normal `nrm`.
static func albedo(group: String, pos: Vector3, nrm: Vector3) -> Color:
	var p: RockTextureParams = params()
	if p == null:
		return Color.GRAY
	var g: String = group_of(p, group)
	var n: Vector3 = nrm.normalized()
	var w: PackedFloat32Array = _weights(p, PackedFloat32Array(p.side_weights[g]), PackedFloat32Array(p.top_weights[g]), pos, n)
	var tint: Color = p.group_tints.get(g, Color.WHITE)
	var c: Vector3 = _color(p, w, pos, n, Vector3(tint.r, tint.g, tint.b), float(p.group_detail.get(g, 1.0)))
	var out: Color = Color.BLACK
	out.r = c.x
	out.g = c.y
	out.b = c.z
	return out


## The shader's rock_color(): graded layer colors plus the variance-preserving photo detail.
static func _color(p: RockTextureParams, w: PackedFloat32Array, pos: Vector3, n: Vector3, tint: Vector3, detail: float) -> Vector3:
	var a: Vector3 = axis_weights(n, p.triplanar_sharpness)
	var a_norm: float = 1.0 / sqrt(maxf(a.x * a.x + a.y * a.y + a.z * a.z, 1e-6))
	var base: Vector3 = Vector3.ZERO
	var dev: Vector3 = Vector3.ZERO
	var w2: float = 0.0
	for i: int in RockTextureParams.LAYERS:
		if w[i] <= 0.0:
			continue
		var lc: Color = p.layer_colors[i]
		base += Vector3(lc.r, lc.g, lc.b) * w[i]
		w2 += w[i] * w[i]
		var img: Image = TextureLayers.cpu_image(p.albedo_textures[i], 1)
		if img == null:
			continue
		var mc: Color = p.albedo_means[i]
		var mean: Vector3 = Vector3(mc.r, mc.g, mc.b)
		var inv: float = 1.0 / p.tile_m[i]
		var off: Vector2 = LAYER_UV_OFFSET * float(i)
		var d: Vector3 = Vector3.ZERO
		if a.x > AXIS_MIN:
			d += (TextureLayers.sample(img, pos.z * inv + off.x, -pos.y * inv + off.y) - mean) * a.x
		if a.y > AXIS_MIN:
			d += (TextureLayers.sample(img, pos.x * inv + off.x, pos.z * inv + off.y) - mean) * a.y
		if a.z > AXIS_MIN:
			d += (TextureLayers.sample(img, pos.x * inv + off.x, -pos.y * inv + off.y) - mean) * a.z
		dev += d * (a_norm * p.contrast[i] * w[i])
	var c: Vector3 = (base + dev * (detail / sqrt(maxf(w2, 1e-6)))) * tint
	var l: float = LUMA_W.dot(c)
	c = Vector3(l, l, l).lerp(c, p.saturation)
	return Vector3(maxf(c.x, 0.0), maxf(c.y, 0.0), maxf(c.z, 0.0))


# === materials ===================================================================================

## Binds the rock maps and numbers (uniforms rk_*) to `mat` (the rock shader or the ground shader,
## which uses the "relevo" group on its cliffs) with the weights of `group`.
static func bind(mat: ShaderMaterial, group: String) -> bool:
	var p: RockTextureParams = params()
	if p == null or p.albedo_textures.size() < RockTextureParams.LAYERS:
		return false
	var alb: Texture2DArray = TextureLayers.array_of(p.albedo_textures, p.albedo_drop_mips)
	var nor: Texture2DArray = TextureLayers.array_of(p.normal_textures, p.normal_drop_mips)
	var rough: Texture2DArray = TextureLayers.array_of(p.roughness_textures, p.roughness_drop_mips)
	if alb == null or nor == null or rough == null:
		return false
	mat.set_shader_parameter(&"rk_albedo", alb)
	mat.set_shader_parameter(&"rk_normal", nor)
	mat.set_shader_parameter(&"rk_roughness", rough)
	var g: String = group_of(p, group)
	var means: PackedVector3Array = PackedVector3Array()
	var colors: PackedVector3Array = PackedVector3Array()
	for i: int in RockTextureParams.LAYERS:
		var m: Color = p.albedo_means[i]
		means.append(Vector3(m.r, m.g, m.b))
		var c: Color = p.layer_colors[i]
		colors.append(Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter(&"rk_mean", means)
	mat.set_shader_parameter(&"rk_color", colors)
	mat.set_shader_parameter(&"rk_tile", p.tile_m)
	mat.set_shader_parameter(&"rk_contrast", p.contrast)
	mat.set_shader_parameter(&"rk_side", PackedFloat32Array(p.side_weights[g]))
	mat.set_shader_parameter(&"rk_top", PackedFloat32Array(p.top_weights[g]))
	var ruin: String = group_of(p, RockTextureParams.GROUP_RUINA)
	mat.set_shader_parameter(&"rk_ruin_side", PackedFloat32Array(p.side_weights[ruin]))
	mat.set_shader_parameter(&"rk_ruin_top", PackedFloat32Array(p.top_weights[ruin]))
	var t: Color = p.group_tints.get(g, Color.WHITE)
	mat.set_shader_parameter(&"rk_tint", Vector3(t.r, t.g, t.b))
	var rt: Color = p.group_tints.get(ruin, Color.WHITE)
	mat.set_shader_parameter(&"rk_ruin_tint", Vector3(rt.r, rt.g, rt.b))
	mat.set_shader_parameter(&"rk_detail", float(p.group_detail.get(g, 1.0)))
	mat.set_shader_parameter(&"rk_ruin_detail", float(p.group_detail.get(ruin, 1.0)))
	mat.set_shader_parameter(&"rk_saturation", p.saturation)
	mat.set_shader_parameter(&"rk_top_range", p.top_range)
	mat.set_shader_parameter(&"rk_sharpness", p.triplanar_sharpness)
	mat.set_shader_parameter(&"rk_variation", p.variation_window)
	mat.set_shader_parameter(&"rk_noise_scale", p.mix_noise_scale)
	mat.set_shader_parameter(&"rk_top_noise_offset", TOP_NOISE_OFFSET)
	mat.set_shader_parameter(&"rk_layer_offset", LAYER_UV_OFFSET)
	mat.set_shader_parameter(&"rk_normal_strength", p.normal_strength)
	mat.set_shader_parameter(&"rk_roughness_floor", p.roughness_floor)
	mat.set_shader_parameter(&"edge_noise", BlendedGround.noise_texture())
	return true


## Material kind of a stone model: "ruina" (always dressed stone), "borda_rocha" (cliff edges) or
## "rocha" (natural; the ruin mask turns the ones inside the ruins into dressed stone).
static func model_group(id: String) -> String:
	is_stone_model(id)
	if is_scan_model(id):
		var kind: String = str(scan_entry(id).get("kind", ""))
		return "borda_rocha" if kind == SCAN_KIND_CLIFF else RockTextureParams.GROUP_ROCHA
	if _ruin_re.search(id) != null:
		return RockTextureParams.GROUP_RUINA
	if _edge_re.search(id) != null:
		return "borda_rocha"
	return RockTextureParams.GROUP_ROCHA


## The rock material of `world` for the models of `group` (built once per world).
static func world_material(world: Dictionary, group: String) -> ShaderMaterial:
	if not world.has(META_MATERIALS):
		world[META_MATERIALS] = {}
	var mats: Dictionary = world[META_MATERIALS]
	if mats.has(group):
		return mats[group]
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.resource_name = "rocha_textura_%s" % group
	if not bind(mat, group):
		mats[group] = null
		return null
	var map: TerrainMap = world["map"]
	var r: Rect2 = map.bounds
	mat.set_shader_parameter(&"ruin_mask", ruin_mask(world))
	mat.set_shader_parameter(&"ruin_rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	mat.set_shader_parameter(&"ruin_force", 1.0 if group == RockTextureParams.GROUP_RUINA else 0.0)
	mats[group] = mat
	return mat


## World mask of the ruins (R8, RUIN_MASK_STEP m texels): 1 on the texel of every ruin blocker
## origin. The rock shader reads it at the instance origin (nearest).
static func ruin_mask(world: Dictionary) -> ImageTexture:
	if world.has("_ruin_mask"):
		return world["_ruin_mask"]
	var map: TerrainMap = world["map"]
	var r: Rect2 = map.bounds
	var nx: int = maxi(roundi(r.size.x / RUIN_MASK_STEP), 1)
	var nz: int = maxi(roundi(r.size.y / RUIN_MASK_STEP), 1)
	var data: PackedByteArray = PackedByteArray()
	data.resize(nx * nz)
	data.fill(0)
	for key: String in ["blockers", "items"]:
		for v: Variant in world.get(key, []):
			var it: Dictionary = v
			if not RUIN_RULES.has(str(it.get("rule", ""))):
				continue
			var i: int = clampi(floori((float(it.get("x", 0.0)) - r.position.x) / RUIN_MASK_STEP), 0, nx - 1)
			var j: int = clampi(floori((float(it.get("z", 0.0)) - r.position.y) / RUIN_MASK_STEP), 0, nz - 1)
			data[j * nx + i] = 255
	var tex: ImageTexture = ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_R8, data))
	world["_ruin_mask"] = tex
	return tex


## The mesh of stone model `id` drawn in `world`: the baked model (DecorationBuilder.model_mesh)
## with its stone surfaces on the rock material (same surfaces, same order; the moss keeps the
## style A material). Other models: the baked mesh itself.
static func world_mesh(world: Dictionary, id: String, library: TerrainLibrary) -> ArrayMesh:
	var mesh: ArrayMesh = DecorationBuilder.model_mesh(id, library)
	if mesh == null or not is_stone_model(id):
		return mesh
	if not world.has(META_MESHES):
		world[META_MESHES] = {}
	var cache: Dictionary = world[META_MESHES]
	if cache.has(id):
		return cache[id]
	var mat: ShaderMaterial = model_material(world, id)
	if mat == null:
		cache[id] = mesh
		return mesh
	var out: ArrayMesh = ArrayMesh.new()
	out.resource_name = mesh.resource_name
	for si: int in mesh.get_surface_count():
		var src: Material = mesh.surface_get_material(si)
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(si), mesh.surface_get_arrays(si))
		out.surface_set_material(si, mat if is_stone_material(src, id) else src)
	out.custom_aabb = mesh.custom_aabb
	cache[id] = out
	return out


## The rock material of model `id` in `world`: the group material of the D-151, or for a scanned
## rock (D-154) its own copy with the maps of the model.
static func model_material(world: Dictionary, id: String) -> ShaderMaterial:
	if is_scan_model(id):
		return scan_material(world, id)
	return world_material(world, model_group(id))


# === D-154: scanned rocks ========================================================================

static func scan_params() -> RealisticRocksParams:
	return RealisticRocksParams.get_default()


## True for a scanned Poly Haven rock id (rr_*).
static func is_scan_model(id: String) -> bool:
	if _scan_re == null:
		_scan_re = RegEx.create_from_string(SCAN_MODEL_RE)
	return _scan_re.search(id) != null


## Manifest entry of scanned rock `id` ({} if unknown).
static func scan_entry(id: String) -> Dictionary:
	if not _scan_loaded:
		_scan_loaded = true
		if FileAccess.file_exists(RealisticRocksParams.MANIFEST):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RealisticRocksParams.MANIFEST))
			if d is Dictionary:
				for v: Variant in (d as Dictionary).get("models", []):
					if v is Dictionary:
						_scan_entries[str((v as Dictionary).get("name", ""))] = v
	return _scan_entries.get(id, {})


## Texture `kind` (albedo, normal, arm, roughness) of scanned rock `id` (null if missing).
static func scan_texture(id: String, kind: String) -> Texture2D:
	var tex: Dictionary = scan_entry(id).get("textures", {})
	var path: String = str(tex.get(kind, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## The occlusion/roughness map of `id`: the ARM map, else the roughness map ({tex, arm}).
static func _scan_rough(id: String) -> Dictionary:
	var arm: Texture2D = scan_texture(id, "arm")
	if arm != null:
		return {"tex": arm, "arm": true}
	return {"tex": scan_texture(id, "roughness"), "arm": false}


## Numbers of scanned rock `id`: {mix, gain, saturation, ao, arm, tint} (the shader uniforms).
static func scan_numbers(id: String) -> Dictionary:
	var p: RealisticRocksParams = scan_params()
	var e: Dictionary = scan_entry(id)
	var moss: bool = bool(e.get("moss", false))
	var alb: Texture2D = scan_texture(id, "albedo")
	# Measured by the pipeline (manifest albedo_luma); read from the map only if missing.
	var mean: float = float(e.get("albedo_luma", -1.0))
	if mean <= 0.0:
		mean = _mean_luma(alb, p.stats_mip if p != null else 4)
	var r: Dictionary = _scan_rough(id)
	if p == null:
		return {"mix": 0.0, "gain": 1.0, "saturation": 1.0, "ao": 0.0, "arm": bool(r["arm"]), "tint": Color.WHITE}
	return {"mix": p.moss_albedo_mix if moss else p.scan_albedo_mix, "gain": p.scan_luma / maxf(mean, 0.01),
		"saturation": p.moss_saturation if moss else p.scan_saturation, "ao": p.scan_ao_strength, "arm": bool(r["arm"]),
		"tint": p.moss_tint if moss else Color.WHITE}


## Mean luma (raw sRGB) of `tex` at mip `level` (cached per texture).
static func _mean_luma(tex: Texture2D, level: int) -> float:
	if tex == null:
		return 0.5
	if _scan_luma.has(tex.resource_path):
		return _scan_luma[tex.resource_path]
	var img: Image = TextureLayers.cpu_image(tex, level)
	var sum: float = 0.0
	var n: int = 0
	if img != null:
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				var l: float = LUMA_W.dot(Vector3(c.r, c.g, c.b))
				# The unused (black) part of a set atlas is not the stone.
				if l > SCAN_EMPTY_LUMA:
					sum += l
					n += 1
	var m: float = sum / float(n) if n > 0 else 0.5
	_scan_luma[tex.resource_path] = m
	return m


## The material of scanned rock `id` in `world` (one per model, D-129: a copy of the group
## material of the D-151 with the maps of the model; built once per world).
static func scan_material(world: Dictionary, id: String) -> ShaderMaterial:
	if not world.has(META_SCAN_MATERIALS):
		world[META_SCAN_MATERIALS] = {}
	var mats: Dictionary = world[META_SCAN_MATERIALS]
	if mats.has(id):
		return mats[id]
	var base: ShaderMaterial = world_material(world, model_group(id))
	var alb: Texture2D = scan_texture(id, "albedo")
	var nor: Texture2D = scan_texture(id, "normal")
	var r: Dictionary = _scan_rough(id)
	if base == null or alb == null or nor == null or r["tex"] == null:
		mats[id] = base
		return base
	var mat: ShaderMaterial = base.duplicate() as ShaderMaterial
	mat.resource_name = "rocha_textura_%s" % id
	var n: Dictionary = scan_numbers(id)
	var p: RealisticRocksParams = scan_params()
	var rp: RockTextureParams = params()
	mat.set_shader_parameter(&"scan_albedo", alb)
	mat.set_shader_parameter(&"scan_normal", nor)
	mat.set_shader_parameter(&"scan_arm", r["tex"])
	mat.set_shader_parameter(&"scan_on", 1.0)
	mat.set_shader_parameter(&"scan_mix", float(n["mix"]))
	mat.set_shader_parameter(&"scan_gain", float(n["gain"]))
	mat.set_shader_parameter(&"scan_saturation", float(n["saturation"]))
	var tint: Color = n["tint"]
	mat.set_shader_parameter(&"scan_tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter(&"scan_ao", float(n["ao"]))
	mat.set_shader_parameter(&"scan_is_arm", 1.0 if bool(n["arm"]) else 0.0)
	mat.set_shader_parameter(&"scan_normal_depth", p.scan_normal_strength if p != null else 1.0)
	if p != null and rp != null:
		mat.set_shader_parameter(&"rk_normal_strength", rp.normal_strength * p.scan_triplanar_normal)
	mats[id] = mat
	return mat


## D-154 CPU mirror of the shader: albedo (sRGB, before the light) of scanned rock `model_id` with
## the weights of `group` at world position `pos`, world normal `nrm` and mesh uv `uv`.
static func scanned_albedo(model_id: String, group: String, pos: Vector3, nrm: Vector3, uv: Vector2) -> Color:
	var c: Color = albedo(group, pos, nrm)
	var alb: Texture2D = scan_texture(model_id, "albedo")
	if alb == null:
		return c
	var n: Dictionary = scan_numbers(model_id)
	var img: Image = TextureLayers.cpu_image(alb, 0)
	if img == null:
		return c
	var s: Vector3 = TextureLayers.sample(img, uv.x, uv.y)
	var l: float = LUMA_W.dot(s)
	var tint: Color = n["tint"]
	var g: Vector3 = Vector3(l, l, l).lerp(s, float(n["saturation"])) * float(n["gain"]) * Vector3(tint.r, tint.g, tint.b)
	var ao: float = 1.0
	if bool(n["arm"]):
		var arm_img: Image = TextureLayers.cpu_image(_scan_rough(model_id)["tex"], 0)
		if arm_img != null:
			ao = lerpf(1.0, TextureLayers.sample(arm_img, uv.x, uv.y).x, float(n["ao"]))
	var base: Vector3 = Vector3(c.r, c.g, c.b)
	var out: Vector3 = base.lerp(g, float(n["mix"])) * ao
	var res: Color = Color.BLACK
	res.r = maxf(out.x, 0.0)
	res.g = maxf(out.y, 0.0)
	res.b = maxf(out.z, 0.0)
	return res
