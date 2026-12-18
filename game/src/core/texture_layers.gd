class_name TextureLayers
extends RefCounted
## D-151: Texture2DArray of imported textures (Poly Haven maps of the ground layers and the rocks):
## one sampler per map kind instead of one per texture (D-002). The array keeps the compressed GPU
## format of the imported textures (no recompression) and can drop the first mip levels (2K -> 1K)
## to save video memory. It carries the meta META_LAYER_PATHS (resource_path of each layer, in order)
## so the tests know what each layer holds. Also the CPU copies (RGBA8, one mip level) the shader
## mirrors sample. Built once per process (cached).

const META_LAYER_PATHS: StringName = &"layer_paths"

static var _arrays: Dictionary = {}
static var _cpu: Dictionary = {}


## The array of `textures` (all the same size and format) without their first `drop_mips` levels.
static func array_of(textures: Array[Texture2D], drop_mips: int) -> Texture2DArray:
	var paths: PackedStringArray = PackedStringArray()
	for t: Texture2D in textures:
		paths.append(t.resource_path if t != null else "")
	var key: String = _key(textures, drop_mips)
	if _arrays.has(key):
		return _arrays[key]
	var images: Array[Image] = []
	for t: Texture2D in textures:
		var img: Image = t.get_image() if t != null else null
		if img == null:
			_arrays[key] = null
			return null
		images.append(drop_levels(img, drop_mips))
	var arr: Texture2DArray = Texture2DArray.new()
	if arr.create_from_images(images) != OK:
		push_warning("TextureLayers: array de %s falhou" % key)
		_arrays[key] = null
		return null
	arr.set_meta(META_LAYER_PATHS, paths)
	_arrays[key] = arr
	return arr


## Builds the first missing array of `sets` ([textures, drop_mips] each); true while some are left
## (the loading screen spreads them over its steps).
static func warm_step(sets: Array) -> bool:
	var built: bool = false
	for v: Variant in sets:
		var pair: Array = v
		var tex: Array[Texture2D] = pair[0]
		if has_array(tex, int(pair[1])):
			continue
		if built:
			return true
		array_of(tex, int(pair[1]))
		built = true
	return false


static func has_array(textures: Array[Texture2D], drop_mips: int) -> bool:
	return _arrays.has(_key(textures, drop_mips))


static func _key(textures: Array[Texture2D], drop_mips: int) -> String:
	var paths: PackedStringArray = PackedStringArray()
	for t: Texture2D in textures:
		paths.append(t.resource_path if t != null else "")
	return "%s|%d" % [",".join(paths), drop_mips]


## `img` without its first `levels` mip levels (same compressed format, no recompression).
static func drop_levels(img: Image, levels: int) -> Image:
	var n: int = mini(levels, img.get_mipmap_count())
	if n <= 0 or not img.has_mipmaps():
		return img
	var off: int = img.get_mipmap_offset(n)
	var data: PackedByteArray = img.get_data().slice(off)
	return Image.create_from_data(maxi(img.get_width() >> n, 1), maxi(img.get_height() >> n, 1), true, img.get_format(), data)


## CPU copy (RGBA8, no mipmaps) of mip `level` of `tex` (null without image data).
static func cpu_image(tex: Texture2D, level: int) -> Image:
	if tex == null:
		return null
	var key: String = "%s|%d" % [tex.resource_path, level]
	if _cpu.has(key):
		return _cpu[key]
	var img: Image = tex.get_image()
	if img == null:
		return null
	img = img.duplicate() as Image
	var n: int = mini(level, img.get_mipmap_count())
	if n > 0 and img.has_mipmaps():
		var off: int = img.get_mipmap_offset(n)
		var end: int = img.get_mipmap_offset(n + 1) if n + 1 <= img.get_mipmap_count() else img.get_data().size()
		img = Image.create_from_data(maxi(img.get_width() >> n, 1), maxi(img.get_height() >> n, 1), false, img.get_format(), img.get_data().slice(off, end))
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	_cpu[key] = img
	return img


## Bilinear sample (repeat) of `img` at uv, as the GPU samples a repeating texture.
static func sample(img: Image, u: float, v: float) -> Vector3:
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
