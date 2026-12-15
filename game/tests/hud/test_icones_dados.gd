extends "res://tests/_support/contract_test.gd"
## D-121: dados dos icones das habilidades e qualidade das imagens (64 px, paleta B).
## Contrato: tests/CONTRATO_icones_habilidades.md.

const DATA: String = "res://data/icones_habilidades.tres"
const IDS: PackedStringArray = ["deslize", "correnteza", "escudo_mare", "hora_cheia", "flash", "curar"]
const PX: int = 64
const COVER_MIN: float = 0.15
const COVER_MAX: float = 0.85
const DIFF_MIN: float = 0.04
const PALETTE_SHARE_MIN: float = 0.70
const PALETTE_DIST: float = 0.15


func _icons() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("falta %s" % DATA)
		return null
	var r: Resource = load(DATA) as Resource
	if r == null:
		fail_test("%s nao carrega" % DATA)
		return null
	for p: String in ["icons", "fallback"]:
		if not need_prop(r, p):
			return null
	for m: String in ["get_path_for", "get_texture"]:
		if not need_method(r, m):
			return null
	return r


func _image(tex: Texture2D) -> Image:
	var img: Image = tex.get_image()
	if img == null:
		return null
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
	return img


## id -> Image 64x64 de cada icone, mais "" (o generico).
func _images(r: Resource) -> Dictionary:
	var out: Dictionary = {}
	var keys: Array = IDS.duplicate()
	keys.append("")
	for id: String in keys:
		var t: Texture2D = r.call(&"get_texture", id) as Texture2D
		if t == null:
			fail_test("get_texture('%s') devolveu null" % id)
			return {}
		var img: Image = _image(t)
		if img == null:
			fail_test("sem imagem para '%s'" % id)
			return {}
		out[id] = img
	return out


func test_dados_tem_os_seis_ids_e_arquivos_originais() -> void:
	var r: Resource = _icons()
	if r == null:
		return
	var icons: Dictionary = r.get(&"icons")
	var paths: Array = []
	for id: String in IDS:
		assert_true(icons.has(id), "falta o id %s" % id)
		var p: String = str(icons.get(id, ""))
		assert_true(p.begins_with("res://assets/ui/icones/"), "%s fora de assets/ui/icones: %s" % [id, p])
		assert_true(p.ends_with(".svg") or p.ends_with(".png"), "%s nao e svg/png" % id)
		assert_true(ResourceLoader.exists(p), "arquivo inexistente: %s" % p)
		paths.append(p)
	var fb: String = str(r.get(&"fallback"))
	assert_true(fb.begins_with("res://assets/ui/icones/") and ResourceLoader.exists(fb), "fallback invalido: %s" % fb)
	paths.append(fb)
	for i: int in paths.size():
		for j: int in range(i + 1, paths.size()):
			assert_ne(paths[i], paths[j], "dois ids usam o mesmo arquivo")


func test_get_texture_nunca_nulo_e_com_cache() -> void:
	var r: Resource = _icons()
	if r == null:
		return
	for id: String in IDS:
		var t: Texture2D = r.call(&"get_texture", id) as Texture2D
		assert_not_null(t, "textura de %s" % id)
		assert_same(r.call(&"get_texture", id), t, "sem cache para %s" % id)
	var fb: Texture2D = r.call(&"get_texture", "id_que_nao_existe") as Texture2D
	assert_not_null(fb, "id desconhecido cai no generico")
	assert_eq(str(r.call(&"get_path_for", "id_que_nao_existe")), str(r.get(&"fallback")))
	assert_eq(str(r.call(&"get_path_for", "")), str(r.get(&"fallback")), "id vazio")
	assert_same(r.call(&"get_texture", "outro_inexistente"), fb, "o generico e a mesma instancia")
	assert_ne(str(r.call(&"get_path_for", "flash")), str(r.get(&"fallback")))


func test_icones_legiveis_em_64px() -> void:
	var r: Resource = _icons()
	if r == null:
		return
	var imgs: Dictionary = _images(r)
	for id: String in imgs:
		var img: Image = imgs[id]
		var n: int = 0
		for y: int in PX:
			for x: int in PX:
				if img.get_pixel(x, y).a > 0.1:
					n += 1
		var cover: float = float(n) / float(PX * PX)
		assert_between(cover, COVER_MIN, COVER_MAX, "cobertura de alfa de '%s'" % id)


func test_icones_distintos_entre_si() -> void:
	var r: Resource = _icons()
	if r == null:
		return
	var imgs: Dictionary = _images(r)
	var keys: Array = imgs.keys()
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			var a: Image = imgs[keys[i]]
			var b: Image = imgs[keys[j]]
			var sum: float = 0.0
			for y: int in PX:
				for x: int in PX:
					var ca: Color = a.get_pixel(x, y)
					var cb: Color = b.get_pixel(x, y)
					sum += (absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) + absf(ca.a - cb.a)) / 4.0
			assert_gt(sum / float(PX * PX), DIFF_MIN, "'%s' e '%s' parecidos demais" % [keys[i], keys[j]])


func test_icones_na_paleta_b() -> void:
	var r: Resource = _icons()
	if r == null:
		return
	var imgs: Dictionary = _images(r)
	for id: String in imgs:
		var img: Image = imgs[id]
		var solid: int = 0
		var inside: int = 0
		for y: int in PX:
			for x: int in PX:
				var c: Color = img.get_pixel(x, y)
				if c.a < 0.9:
					continue
				solid += 1
				for pc: Color in Palette.ALL.values():
					if Vector3(c.r - pc.r, c.g - pc.g, c.b - pc.b).length() <= PALETTE_DIST:
						inside += 1
						break
		assert_gt(solid, 0, "'%s' sem pixels opacos" % id)
		if solid > 0:
			assert_gte(float(inside) / float(solid), PALETTE_SHARE_MIN, "'%s' foge da paleta B" % id)
