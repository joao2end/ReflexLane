extends "res://tests/_support/contract_test.gd"
## D-156: agua realista nos rios e pocos. Hoje nao ha superficie de agua: o rio e o Chao3D no fundo
## do leito pintado de azul. Passa a existir o no Agua3D na altura da agua do gerador, com um material
## (res://src/core/agua.gdshader): normal animado em duas camadas (no rio a A segue o fluxo do curso
## do gerador e a B corre de lado; na agua parada quase param), cor por profundidade (rasa translucida
## mostrando o leito de lama/pedras da D-151, funda escura), fresnel/reflexo do ceu do dia e noite,
## especular contido e espuma suave na margem e nas pedras do vau. Mapas de normal gerados por ruido.
## Dados em res://data/agua.tres (WaterParams); espelho na CPU em WaterSurface. A agua continua nao
## andavel (vaus andaveis) exatamente como hoje, sem colisao nem script por quadro, dentro do orcamento.
## Claridade e legibilidade renderizadas: tests/visual/agua_d156.tscn (shot.ps1).
## Contrato: tests/CONTRATO_agua_d156.md.

const Obs = preload("res://tests/_support/obstaculos.gd")

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const DATA: String = "res://data/agua.tres"
const PARAMS_SCRIPT: String = "res://src/core/water_params.gd"
const SURFACE: String = "res://src/core/water_surface.gd"
const SHADER_PATH: String = "res://src/core/agua.gdshader"
const GROUND: String = "res://src/core/blended_ground.gd"
const NODE_NAME: String = "Agua3D"
const WATER_TEX_DIR: String = "res://assets/texturas/agua/"

const MODE_SEEDS: Array[int] = [1001, 7002]
const SAMPLE_SEEDS: Array[int] = [1001, 7002]
const GEO_SEEDS: Array[int] = [1001, 7001, 7002, 7003, 7004]
const BED_SEEDS: Array[int] = [1001, 7001]

# --- amostra e fluxo ----------------------------------------------------------------------------
const KINDS: PackedStringArray = ["rio", "vau", "parada", ""]
const LEVEL_TOL: float = 0.01
const DEPTH_TOL: float = 0.05
const RIVER_SPEED: Vector2 = Vector2(0.1, 1.5)
const STILL_SPEED_MAX: float = 0.06
## Ponto de eixo "rio" a pelo menos isto de um vau; agua "parada" a pelo menos isto de todo eixo.
const AXIS_FORD_GAP: float = 4.0
const STILL_AXIS_GAP: float = 12.0
const FLOW_COS: float = 0.9
const FLOW_SHARE: float = 0.95
const HASH_CELL: float = 4.0

# --- camadas ------------------------------------------------------------------------------------
const LAYER_A_COS: float = 0.966
const LAYER_A_SPEED: Vector2 = Vector2(0.05, 1.5)
const LAYER_B_SPEED: Vector2 = Vector2(0.02, 1.5)
const LAYER_B_ANGLE: Vector2 = Vector2(20.0, 75.0)
const LAYERS_MIN_ANGLE: float = 20.0
const STILL_LAYER_SPEED: Vector2 = Vector2(0.002, 0.06)
const STILL_LAYERS_MIN_ANGLE: float = 30.0
const NORMAL_MIN_Y: float = 0.6
const NORMAL_TIME_DIFF: float = 0.02

# --- profundidade, espuma, leito ----------------------------------------------------------------
const SHALLOW_PROBE: float = 0.05
const SHALLOW_ALPHA_MAX: float = 0.55
const DEEP_ALPHA_MIN: float = 0.8
const DEEP_COLOR_TOL: float = 0.03
const FOAM_EDGE_MIN: float = 0.05
const FOAM_SHARE: float = 0.3
const FOAM_OPEN_MAX: float = 0.02
const FOAM_OPEN_DRY: float = 2.5
const FOAM_OPEN_STONE: float = 2.0
const FOAM_STONE_R: float = 0.9
const FOAM_STONE_DRY: float = 1.2
const BED_LAYERS_MIN: float = 0.55
const BED_MUD_MIN: float = 0.15
const BED_ROCKY_MIN: float = 0.15
const BED_BASE_MAX: float = 0.40
const BED_BLUE_MAX: float = 0.02

# --- malha e orcamento --------------------------------------------------------------------------
const VERT_TOL: float = 0.08
const VERT_SHARE: float = 0.95
const COVER_SHARE: float = 0.97
const COVER_SAMPLES: int = 600
const DRY_FAR: float = 2.5
const MAX_TRIS: int = 40000
const MAX_MESHES: int = 256
const MAX_SAMPLERS: int = 4
const FORBIDDEN: PackedStringArray = ["hint_screen_texture", "hint_depth_texture", "EMISSION", "unshaded",
	"depth_test_disabled", "depth_draw_always", "cull_disabled"]

## Mundos e modos medidos (por semente), para nao gerar/montar de novo em cada teste.
static var _mode_cache: Dictionary = {}


# === helpers ====================================================================================

func _params() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("D-156: falta %s (parametros da agua, script %s)" % [DATA, PARAMS_SCRIPT])
		return null
	var r: Resource = load(DATA)
	var s: Script = r.get_script() as Script if r != null else null
	if s == null or s.resource_path != PARAMS_SCRIPT:
		fail_test("D-156: %s deveria usar o script %s" % [DATA, PARAMS_SCRIPT])
		return null
	return r


func _surface(methods: PackedStringArray) -> GDScript:
	var gd: GDScript = need_script(SURFACE)
	if gd == null:
		return null
	for m: String in methods:
		if not gd.has_method(m):
			fail_test("contrato: WaterSurface (%s) sem a funcao estatica %s()" % [SURFACE, m])
			return null
	return gd


func _world(seed: int) -> Dictionary:
	var err: Array = []
	var w: Dictionary = Obs.world(seed, err)
	if w.is_empty():
		fail_test("\n".join(PackedStringArray(err)))
	return w


static func _wet(level: float) -> bool:
	return is_finite(level) and level > -1.0e20


static func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


static func _angle_deg(a: Vector2, b: Vector2) -> float:
	if a.length() < 1e-6 or b.length() < 1e-6:
		return 0.0
	return rad_to_deg(absf(a.angle_to(b)))


static func _mean(v: Array) -> float:
	if v.is_empty():
		return 0.0
	var s: float = 0.0
	for x: Variant in v:
		s += float(x)
	return s / float(v.size())


## Imagem RGBA8 (sem mipmaps) de uma textura; espera o NoiseTexture2D gerar (assincrono).
func _tex_image(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var t0: int = Time.get_ticks_msec()
	var img: Image = tex.get_image()
	while (img == null or img.is_empty()) and Time.get_ticks_msec() - t0 < 10000:
		await get_tree().process_frame
		img = tex.get_image()
	if img == null or img.is_empty():
		return null
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Pontos do eixo dos rios: [[pos (Vector2), tangente da nascente para a foz (Vector2)], ...].
static func _axis(w: Dictionary) -> Array:
	var out: Array = []
	for rv: Variant in w.get("rivers", []):
		var run: PackedVector3Array = rv
		var n: int = run.size()
		for i: int in n:
			var p0: Vector3 = run[maxi(i - 2, 0)]
			var p1: Vector3 = run[mini(i + 2, n - 1)]
			var t: Vector2 = Vector2(p1.x - p0.x, p1.z - p0.z)
			if t.length() < 1e-4:
				continue
			out.append([Vector2(run[i].x, run[i].z), t.normalized()])
	return out


static func _hash(points: Array) -> Dictionary:
	var h: Dictionary = {}
	for e: Variant in points:
		var p: Vector2 = (e as Array)[0]
		var key: Vector2i = Vector2i(floori(p.x / HASH_CELL), floori(p.y / HASH_CELL))
		if not h.has(key):
			h[key] = []
		(h[key] as Array).append(e)
	return h


## Distancia de `p` ao ponto mais perto do hash (ate `r`; INF alem).
static func _near_dist(h: Dictionary, p: Vector2, r: float) -> float:
	var best: float = INF
	var c: int = ceili(r / HASH_CELL)
	var k0: Vector2i = Vector2i(floori(p.x / HASH_CELL), floori(p.y / HASH_CELL))
	for dj: int in range(-c, c + 1):
		for di: int in range(-c, c + 1):
			var key: Vector2i = k0 + Vector2i(di, dj)
			if not h.has(key):
				continue
			for e: Variant in h[key]:
				var d: float = p.distance_to((e as Array)[0])
				if d < best:
					best = d
	return best if best <= r else INF


static func _fords(w: Dictionary) -> Array:
	var out: Array = []
	for cv: Variant in w.get("crossings", []):
		var cr: Dictionary = cv
		if str(cr.get("kind", "")) == "vau":
			out.append(cr)
	return out


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _ford_dist(fords: Array, p: Vector2) -> float:
	var best: float = INF
	for cv: Variant in fords:
		var cr: Dictionary = cv
		var a: Vector3 = cr["a"]
		var b: Vector3 = cr["b"]
		best = minf(best, _seg_dist(p, Vector2(a.x, a.z), Vector2(b.x, b.z)))
	return best


## Centros das pedras dos vaus (itens com rule "vau").
static func _ford_stones(w: Dictionary) -> Array:
	var out: Array = []
	for v: Variant in w.get("items", []):
		var it: Dictionary = v
		if str(it.get("rule", "")) == Obs.KEY_FORD:
			out.append([Vector2(float(it["x"]), float(it["z"]))])
	return out


## Distancia (m) ate o seco (sem nivel de agua), aneis de 0,25 m e 16 direcoes ate `max_r`; INF alem.
static func _dry_dist(map: Object, x: float, z: float, max_r: float) -> float:
	if not _wet(float(map.call(&"get_water_level", x, z))):
		return 0.0
	var r: float = 0.25
	while r <= max_r + 1e-4:
		for i: int in 16:
			var a: float = TAU * float(i) / 16.0
			if not _wet(float(map.call(&"get_water_level", x + cos(a) * r, z + sin(a) * r))):
				return r
		r += 0.25
	return INF


## Pontos de agua (nivel finito) numa grade de `step` m sobre o mapa, no maximo `cap` (passo uniforme).
static func _water_points(map: Object, step: float, cap: int) -> Array[Vector2]:
	var b: Rect2 = map.get("bounds")
	var all: Array[Vector2] = []
	var z: float = b.position.y + step * 0.5
	while z < b.end.y:
		var x: float = b.position.x + step * 0.5
		while x < b.end.x:
			if _wet(float(map.call(&"get_water_level", x, z))):
				all.append(Vector2(x, z))
			x += step
		z += step
	if all.size() <= cap:
		return all
	var out: Array[Vector2] = []
	var stride: float = float(all.size()) / float(cap)
	for i: int in cap:
		out.append(all[int(float(i) * stride)])
	return out


## Primeiro ponto de rio (kind "rio") e de agua parada (kind "parada") de uma semente: [rio, parada]
## (dicionarios {p, s}, vazios se nao achou).
func _river_and_still(surf: GDScript, w: Dictionary, many: int) -> Array:
	var rivers: Array = []
	var stills: Array = []
	var axis: Array = _axis(w)
	var fords: Array = _fords(w)
	var step: int = maxi(axis.size() / maxi(many * 2, 1), 1)
	for i: int in range(0, axis.size(), step):
		var p: Vector2 = (axis[i] as Array)[0]
		if _ford_dist(fords, p) < AXIS_FORD_GAP:
			continue
		var s: Dictionary = surf.call(&"sample", w, p.x, p.y)
		if str(s.get("kind", "")) == "rio":
			rivers.append({"p": p, "s": s, "t": (axis[i] as Array)[1]})
		if rivers.size() >= many:
			break
	var h: Dictionary = _hash(axis)
	for p: Vector2 in _water_points(w["map"], 3.0, 4000):
		if _near_dist(h, p, STILL_AXIS_GAP) < INF:
			continue
		var s: Dictionary = surf.call(&"sample", w, p.x, p.y)
		if str(s.get("kind", "")) == "parada":
			stills.append({"p": p, "s": s})
		if stills.size() >= many:
			break
	return [rivers, stills]


# === dados e mapas de normal ====================================================================

func test_dados_da_agua_em_tres_com_faixas() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var ranges: Dictionary = {"normal_strength": Vector2(0.1, 1.5), "cross_angle_deg": Vector2(20.0, 75.0),
		"still_angle_deg": Vector2(30.0, 150.0), "shallow_opacity": Vector2(0.1, 0.5), "deep_opacity": Vector2(0.8, 1.0),
		"depth_full_m": Vector2(0.35, 1.2), "roughness": Vector2(0.02, 0.25), "specular": Vector2(0.1, 0.5),
		"fresnel_power": Vector2(2.0, 8.0), "foam_width_m": Vector2(0.2, 1.5), "foam_strength": Vector2(0.1, 0.6),
		"stone_foam_m": Vector2(0.2, 1.2)}
	for k: String in ranges:
		if need_prop(p, k):
			var r: Vector2 = ranges[k]
			assert_between(float(p.get(k)), r.x, r.y, "D-156: %s em [%.2f; %.2f]" % [k, r.x, r.y])
	for k: String in ["normal_texture_a", "normal_texture_b"]:
		if need_prop(p, k):
			assert_true(p.get(k) is Texture2D, "D-156: %s e uma Texture2D (normal map)" % k)
	if need_prop(p, "normal_tile_m"):
		var t: Vector2 = p.get("normal_tile_m")
		assert_true(t.x >= 1.0 and t.x <= 16.0 and t.y >= 1.0 and t.y <= 16.0, "D-156: normal_tile_m %s em [1; 16] m" % t)
		assert_gte(maxf(t.x, t.y) / maxf(minf(t.x, t.y), 0.001), 1.2, "D-156: escalas das duas camadas diferentes (razao >= 1,2): %s" % t)
	if need_prop(p, "river_speed"):
		var v: Vector2 = p.get("river_speed")
		assert_between(v.x, 0.15, 1.2, "D-156: river_speed.x (camada A no rio, m/s)")
		assert_between(v.y, 0.05, 1.0, "D-156: river_speed.y (camada B no rio, m/s)")
	if need_prop(p, "still_speed"):
		var v: Vector2 = p.get("still_speed")
		assert_true(v.x >= 0.003 and v.x <= 0.06 and v.y >= 0.003 and v.y <= 0.06, "D-156: still_speed %s em [0,003; 0,06] m/s (poco quase parado, nao congelado)" % v)
	if need_prop(p, "render_priority"):
		assert_lte(int(p.get("render_priority")), -1, "D-156: render_priority da agua <= -1 (primeiro transparente)")
	if need_prop(p, "shallow_color") and need_prop(p, "deep_color"):
		var sc: Color = p.get("shallow_color")
		var dc: Color = p.get("deep_color")
		assert_between(_luma(sc), 0.12, 0.45, "D-156: shallow_color %s com luma em [0,12; 0,45]" % sc.to_html(false))
		assert_between(sc.h, 0.25, 0.60, "D-156: shallow_color %s verde-azulada (matiz [0,25; 0,60])" % sc.to_html(false))
		assert_lte(_luma(dc), 0.14, "D-156: deep_color %s escura (luma <= 0,14)" % dc.to_html(false))
		assert_between(dc.h, 0.40, 0.62, "D-156: deep_color %s azul-esverdeada (matiz [0,40; 0,62])" % dc.to_html(false))
		assert_gte(dc.s, 0.2, "D-156: deep_color %s com saturacao >= 0,2" % dc.to_html(false))
		assert_lte(_luma(dc), _luma(sc) - 0.04, "D-156: funda pelo menos 0,04 mais escura que a rasa")


func test_mapas_de_normal_gerados_sem_emenda_e_diferentes() -> void:
	var p: Resource = _params()
	if p == null or not need_prop(p, "normal_texture_a") or not need_prop(p, "normal_texture_b"):
		return
	var imgs: Array[Image] = []
	for k: String in ["normal_texture_a", "normal_texture_b"]:
		var tex: Texture2D = p.get(k) as Texture2D
		if tex == null:
			fail_test("D-156: %s vazio" % k)
			return
		if tex is NoiseTexture2D:
			var nt: NoiseTexture2D = tex as NoiseTexture2D
			assert_true(nt.seamless, "D-156: %s NoiseTexture2D sem emenda (seamless)" % k)
			assert_true(nt.as_normal_map, "D-156: %s NoiseTexture2D como normal map (as_normal_map)" % k)
			assert_true(nt.generate_mipmaps, "D-156: %s com mipmaps" % k)
		else:
			var path: String = tex.resource_path
			assert_true(path.begins_with(WATER_TEX_DIR), "D-156: %s gerado por script ou CC0 fica em %s (veio %s)" % [k, WATER_TEX_DIR, path])
			var imp: String = FileAccess.get_file_as_string(path + ".import")
			assert_true(imp.contains("mipmaps/generate=true"), "D-156: %s importado com mipmaps" % path)
			assert_true(imp.contains("compress/normal_map=1"), "D-156: %s importado como normal map" % path)
			var cred: String = FileAccess.get_file_as_string(WATER_TEX_DIR + "CREDITOS.md")
			assert_true(cred.contains("CC0") or cred.contains("art/"), "D-156: %sCREDITOS.md com a origem (script versionado ou CC0)" % WATER_TEX_DIR)
		var img: Image = await _tex_image(tex)
		if img == null:
			fail_test("D-156: %s sem imagem (nao gerou?)" % k)
			return
		imgs.append(img)
		var w: int = img.get_width()
		var h: int = img.get_height()
		assert_true(w >= 256 and w <= 2048 and h >= 256 and h <= 2048, "D-156: %s com %dx%d px (256 a 2048)" % [k, w, h])
		# Canais de normal map: azul alto, R e G em volta de 0,5 e com variacao.
		var sr: float = 0.0
		var sg: float = 0.0
		var sb: float = 0.0
		var sr2: float = 0.0
		var n: int = 0
		for y: int in range(0, h, 4):
			for x: int in range(0, w, 4):
				var c: Color = img.get_pixel(x, y)
				sr += c.r
				sg += c.g
				sb += c.b
				sr2 += c.r * c.r
				n += 1
		var mr: float = sr / float(n)
		assert_between(mr, 0.44, 0.56, "D-156: %s canal R medio ~0,5 (normal map)" % k)
		assert_between(sg / float(n), 0.44, 0.56, "D-156: %s canal G medio ~0,5 (normal map)" % k)
		assert_gte(sb / float(n), 0.75, "D-156: %s canal B medio >= 0,75 (normal map)" % k)
		assert_gte(sqrt(maxf(sr2 / float(n) - mr * mr, 0.0)), 0.02, "D-156: %s com relevo (desvio do R >= 0,02)" % k)
		# Sem emenda: a costura (ultima coluna/linha contra a primeira) nao destoa dos vizinhos de dentro.
		var seam_x: float = 0.0
		var in_x: float = 0.0
		var seam_y: float = 0.0
		var in_y: float = 0.0
		var cnt: int = 0
		for i: int in range(0, mini(w, h), 2):
			var a: Color = img.get_pixel(w - 1, i)
			var b: Color = img.get_pixel(0, i)
			seam_x += absf(a.r - b.r) + absf(a.g - b.g)
			var c0: Color = img.get_pixel(w / 2, i)
			var c1: Color = img.get_pixel(w / 2 + 1, i)
			in_x += absf(c0.r - c1.r) + absf(c0.g - c1.g)
			var d: Color = img.get_pixel(i, h - 1)
			var e: Color = img.get_pixel(i, 0)
			seam_y += absf(d.r - e.r) + absf(d.g - e.g)
			var f0: Color = img.get_pixel(i, h / 2)
			var f1: Color = img.get_pixel(i, h / 2 + 1)
			in_y += absf(f0.r - f1.r) + absf(f0.g - f1.g)
			cnt += 1
		assert_lte(seam_x / float(cnt), 1.5 * in_x / float(cnt) + 0.004, "D-156: %s sem emenda na horizontal (costura %.4f, dentro %.4f)" % [k, seam_x / float(cnt), in_x / float(cnt)])
		assert_lte(seam_y / float(cnt), 1.5 * in_y / float(cnt) + 0.004, "D-156: %s sem emenda na vertical (costura %.4f, dentro %.4f)" % [k, seam_y / float(cnt), in_y / float(cnt)])
	if imgs.size() < 2:
		return
	var a: Image = imgs[0].duplicate() as Image
	var b: Image = imgs[1].duplicate() as Image
	a.resize(128, 128, Image.INTERPOLATE_BILINEAR)
	b.resize(128, 128, Image.INTERPOLATE_BILINEAR)
	var va: PackedFloat32Array = PackedFloat32Array()
	var vb: PackedFloat32Array = PackedFloat32Array()
	for y: int in 128:
		for x: int in 128:
			va.append(a.get_pixel(x, y).r)
			vb.append(b.get_pixel(x, y).r)
	var ma: float = 0.0
	var mb: float = 0.0
	for i: int in va.size():
		ma += va[i]
		mb += vb[i]
	ma /= float(va.size())
	mb /= float(vb.size())
	var cov: float = 0.0
	var da: float = 0.0
	var db: float = 0.0
	for i: int in va.size():
		cov += (va[i] - ma) * (vb[i] - mb)
		da += (va[i] - ma) * (va[i] - ma)
		db += (vb[i] - mb) * (vb[i] - mb)
	var corr: float = cov / maxf(sqrt(da * db), 1e-6)
	assert_lt(absf(corr), 0.5, "D-156: as duas camadas usam ruidos diferentes (correlacao %.2f)" % corr)


# === espelho na CPU: tipo, nivel, profundidade, fluxo ==========================================

func test_amostra_tipo_nivel_e_profundidade_da_agua() -> void:
	var surf: GDScript = _surface(["sample"])
	if surf == null:
		return
	for seed: int in SAMPLE_SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var map: Object = w["map"]
		var b: Rect2 = map.get("bounds")
		var problems: PackedStringArray = []
		var counts: Dictionary = {"rio": 0, "vau": 0, "parada": 0, "": 0}
		var z: float = b.position.y + 1.5
		while z < b.end.y:
			var x: float = b.position.x + 1.5
			while x < b.end.x:
				var level: float = float(map.call(&"get_water_level", x, z))
				var s: Dictionary = surf.call(&"sample", w, x, z)
				var kind: String = str(s.get("kind", "?"))
				if not KINDS.has(kind):
					problems.append("(%.1f, %.1f): kind '%s' fora de %s" % [x, z, kind, KINDS])
				elif _wet(level) != (kind != ""):
					problems.append("(%.1f, %.1f): kind '%s' com nivel %.2f (agua <=> kind nao vazio)" % [x, z, kind, level])
				else:
					counts[kind] = int(counts[kind]) + 1
				if _wet(level) and kind != "":
					if absf(float(s.get("level", NAN)) - level) > LEVEL_TOL:
						problems.append("(%.1f, %.1f): level %.3f != get_water_level %.3f" % [x, z, float(s.get("level", NAN)), level])
					var ground: float = float(map.call(&"get_ground_height", x, z))
					if ground < level - 0.01 and absf(float(s.get("depth", NAN)) - (level - ground)) > DEPTH_TOL:
						problems.append("(%.1f, %.1f): depth %.3f != nivel - leito %.3f" % [x, z, float(s.get("depth", NAN)), level - ground])
					var sp: float = float(s.get("speed", NAN))
					if kind == "parada" and not (sp >= 0.0 and sp <= STILL_SPEED_MAX):
						problems.append("(%.1f, %.1f): agua parada com speed %.3f (<= %.2f)" % [x, z, sp, STILL_SPEED_MAX])
					elif kind != "parada" and not (sp >= RIVER_SPEED.x and sp <= RIVER_SPEED.y):
						problems.append("(%.1f, %.1f): %s com speed %.3f fora de %s m/s" % [x, z, kind, sp, RIVER_SPEED])
				x += 3.0
			z += 3.0
		# Classes nos lugares certos.
		var fords: Array = _fords(w)
		for cr: Variant in fords:
			var a: Vector3 = (cr as Dictionary)["a"]
			var bb: Vector3 = (cr as Dictionary)["b"]
			var mid: Vector3 = (a + bb) * 0.5
			var s: Dictionary = surf.call(&"sample", w, mid.x, mid.z)
			if str(s.get("kind", "")) != "vau":
				problems.append("meio do vau %s com kind '%s' (esperado vau)" % [mid, s.get("kind", "")])
		var axis: Array = _axis(w)
		var n_axis: int = 0
		for i: int in range(0, axis.size(), 3):
			var p: Vector2 = (axis[i] as Array)[0]
			if _ford_dist(fords, p) < AXIS_FORD_GAP:
				continue
			n_axis += 1
			var s: Dictionary = surf.call(&"sample", w, p.x, p.y)
			if str(s.get("kind", "")) != "rio":
				problems.append("eixo do rio %s com kind '%s' (esperado rio)" % [p, s.get("kind", "")])
		var h: Dictionary = _hash(axis)
		var n_still: int = 0
		for p: Vector2 in _water_points(map, 3.0, 3000):
			if _near_dist(h, p, STILL_AXIS_GAP) < INF:
				continue
			n_still += 1
			var s: Dictionary = surf.call(&"sample", w, p.x, p.y)
			if str(s.get("kind", "")) != "parada":
				problems.append("agua a >= %.0f m de rio %s com kind '%s' (esperado parada)" % [STILL_AXIS_GAP, p, s.get("kind", "")])
		assert_gt(n_axis, 20, "pre-condicao: semente %d com pontos de eixo de rio" % seed)
		assert_gt(n_still, 20, "pre-condicao: semente %d com agua parada (borda funda)" % seed)
		assert_gt(int(counts["rio"]), 0, "D-156: semente %d com agua de rio" % seed)
		assert_gt(int(counts["parada"]), 0, "D-156: semente %d com agua parada (pocos)" % seed)
		assert_eq(problems.size(), 0, "D-156: semente %d (%d problemas):\n%s" % [seed, problems.size(), "\n".join(problems.slice(0, 14))])


func test_fluxo_dos_rios_segue_o_curso_do_gerador() -> void:
	var surf: GDScript = _surface(["sample"])
	if surf == null:
		return
	var total: int = 0
	var ok: int = 0
	var ex: String = ""
	for seed: int in GEO_SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		for e: Variant in _axis(w).slice(0, 100000, 3):
			var p: Vector2 = (e as Array)[0]
			var t: Vector2 = (e as Array)[1]
			var side: Vector2 = Vector2(-t.y, t.x)
			for off: float in [0.0, 1.0, -1.0]:
				var q: Vector2 = p + side * off
				var s: Dictionary = surf.call(&"sample", w, q.x, q.y)
				var kind: String = str(s.get("kind", ""))
				if kind != "rio" and kind != "vau":
					continue
				total += 1
				var f: Vector2 = s.get("flow", Vector2.ZERO)
				if f.length() >= 0.9 and f.length() <= 1.1 and f.normalized().dot(t) >= FLOW_COS:
					ok += 1
				elif ex == "":
					ex = "semente %d em %s: flow %s, curso %s" % [seed, q, f, t]
	assert_gt(total, 50, "pre-condicao: amostras de rio nas sementes %s" % [GEO_SEEDS])
	if total > 0:
		assert_gte(float(ok) / float(total), FLOW_SHARE, "D-156: fluxo unitario na direcao do curso (nascente -> foz) em %d de %d amostras (ex.: %s)" % [ok, total, ex])


# === camadas animadas e normal ==================================================================

func test_camadas_rolam_em_direcoes_diferentes() -> void:
	var p: Resource = _params()
	var surf: GDScript = _surface(["sample", "layer_offsets"])
	if p == null or surf == null:
		return
	var problems: PackedStringArray = []
	var n_r: int = 0
	var n_s: int = 0
	for seed: int in [1001, 7002]:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var rs: Array = _river_and_still(surf, w, 10)
		for e: Variant in rs[0]:
			var d: Dictionary = e
			var s: Dictionary = d["s"]
			var flow: Vector2 = (s.get("flow", Vector2.ZERO) as Vector2).normalized()
			var o0: PackedVector2Array = surf.call(&"layer_offsets", p, s, 0.0)
			var o2: PackedVector2Array = surf.call(&"layer_offsets", p, s, 2.0)
			if o0.size() != 2 or o2.size() != 2:
				problems.append("layer_offsets deveria devolver 2 deslocamentos (A, B)")
				break
			n_r += 1
			var da: Vector2 = o2[0] - o0[0]
			var db: Vector2 = o2[1] - o0[1]
			if da.length() < 1e-5 or da.normalized().dot(flow) < LAYER_A_COS:
				problems.append("rio %s: camada A %s nao segue o fluxo %s" % [d["p"], da, flow])
			if da.length() / 2.0 < LAYER_A_SPEED.x or da.length() / 2.0 > LAYER_A_SPEED.y:
				problems.append("rio %s: camada A a %.3f m/s (fora de %s)" % [d["p"], da.length() / 2.0, LAYER_A_SPEED])
			var ab: float = _angle_deg(db, flow)
			if ab < LAYER_B_ANGLE.x or ab > LAYER_B_ANGLE.y:
				problems.append("rio %s: camada B a %.0f graus do fluxo (fora de %s)" % [d["p"], ab, LAYER_B_ANGLE])
			if _angle_deg(da, db) < LAYERS_MIN_ANGLE:
				problems.append("rio %s: camadas A e B quase na mesma direcao (%.0f graus)" % [d["p"], _angle_deg(da, db)])
			if db.length() / 2.0 < LAYER_B_SPEED.x or db.length() / 2.0 > LAYER_B_SPEED.y:
				problems.append("rio %s: camada B a %.3f m/s (fora de %s)" % [d["p"], db.length() / 2.0, LAYER_B_SPEED])
		for e: Variant in rs[1]:
			var d: Dictionary = e
			var s: Dictionary = d["s"]
			var o0: PackedVector2Array = surf.call(&"layer_offsets", p, s, 0.0)
			var o2: PackedVector2Array = surf.call(&"layer_offsets", p, s, 2.0)
			if o0.size() != 2 or o2.size() != 2:
				break
			n_s += 1
			var da: Vector2 = o2[0] - o0[0]
			var db: Vector2 = o2[1] - o0[1]
			for pair: Array in [[da, "A"], [db, "B"]]:
				var v: float = (pair[0] as Vector2).length() / 2.0
				if v <= STILL_LAYER_SPEED.x or v > STILL_LAYER_SPEED.y:
					problems.append("parada %s: camada %s a %.4f m/s (quase parada: (%.3f; %.2f])" % [d["p"], pair[1], v, STILL_LAYER_SPEED.x, STILL_LAYER_SPEED.y])
			if _angle_deg(da, db) < STILL_LAYERS_MIN_ANGLE:
				problems.append("parada %s: camadas a %.0f graus (>= %.0f)" % [d["p"], _angle_deg(da, db), STILL_LAYERS_MIN_ANGLE])
	assert_gt(n_r, 5, "pre-condicao: pontos de rio")
	assert_gt(n_s, 5, "pre-condicao: pontos de agua parada")
	var uniq: Dictionary = {}
	for s: String in problems:
		uniq[s] = true
	assert_eq(uniq.size(), 0, "D-156:\n" + "\n".join(PackedStringArray(uniq.keys()).slice(0, 14)))


func test_normal_animado_muda_com_o_tempo() -> void:
	var p: Resource = _params()
	var surf: GDScript = _surface(["sample", "normal_at"])
	if p == null or surf == null or not need_prop(p, "normal_texture_a") or not need_prop(p, "normal_texture_b"):
		return
	# O ruido gera em outra thread: espera as duas imagens antes do espelho amostrar.
	await _tex_image(p.get("normal_texture_a") as Texture2D)
	await _tex_image(p.get("normal_texture_b") as Texture2D)
	var w: Dictionary = _world(1001)
	if w.is_empty():
		return
	var rs: Array = _river_and_still(surf, w, 32)
	var bad_y: String = ""
	for pair: Array in [[rs[0], "rio"], [rs[1], "parada"]]:
		var diffs: Array[float] = []
		for e: Variant in pair[0]:
			var d: Dictionary = e
			var q: Vector2 = d["p"]
			var n0: Vector3 = surf.call(&"normal_at", p, d["s"], q.x, q.y, 0.0)
			var n1: Vector3 = surf.call(&"normal_at", p, d["s"], q.x, q.y, 1.5)
			for n: Vector3 in [n0, n1]:
				if (n.y < NORMAL_MIN_Y or absf(n.length() - 1.0) > 0.05) and bad_y == "":
					bad_y = "%s %s: normal %s (unitaria, y >= %.1f)" % [pair[1], q, n, NORMAL_MIN_Y]
			diffs.append((n1 - n0).length())
		assert_gt(diffs.size(), 5, "pre-condicao: pontos de %s" % pair[1])
		assert_gte(_mean(diffs), NORMAL_TIME_DIFF, "D-156: %s: o tempo muda a normal amostrada (media |n(0) - n(1,5)| = %.4f)" % [pair[1], _mean(diffs)])
	assert_eq(bad_y, "", "D-156: normal da agua para cima")


# === cor por profundidade, espuma e leito =======================================================

func test_cor_por_profundidade_rasa_translucida_funda_escura() -> void:
	var p: Resource = _params()
	var surf: GDScript = _surface(["depth_color"])
	if p == null or surf == null or not need_prop(p, "depth_full_m") or not need_prop(p, "deep_color") or not need_prop(p, "shallow_opacity"):
		return
	var full: float = float(p.get("depth_full_m"))
	var prev: Color = surf.call(&"depth_color", p, 0.0)
	var mono: String = ""
	for i: int in range(1, 41):
		var d: float = float(i) * 0.05
		var c: Color = surf.call(&"depth_color", p, d)
		if (c.a < prev.a - 0.001 or _luma(c) > _luma(prev) + 0.005) and mono == "":
			mono = "%.2f m: opacidade %.3f (antes %.3f), luma %.3f (antes %.3f)" % [d, c.a, prev.a, _luma(c), _luma(prev)]
		prev = c
	assert_eq(mono, "", "D-156: mais fundo = mais opaco e mais escuro")
	var sh: Color = surf.call(&"depth_color", p, SHALLOW_PROBE)
	assert_lte(sh.a, minf(float(p.get("shallow_opacity")) + 0.05, SHALLOW_ALPHA_MAX), "D-156: rasa (%.2f m) translucida, o leito aparece (opacidade %.2f)" % [SHALLOW_PROBE, sh.a])
	var dp: Color = surf.call(&"depth_color", p, full)
	var dc: Color = p.get("deep_color")
	assert_gte(dp.a, DEEP_ALPHA_MIN, "D-156: funda (%.2f m) quase opaca (%.2f)" % [full, dp.a])
	assert_true(absf(dp.r - dc.r) <= DEEP_COLOR_TOL and absf(dp.g - dc.g) <= DEEP_COLOR_TOL and absf(dp.b - dc.b) <= DEEP_COLOR_TOL,
		"D-156: a %.2f m a cor e a deep_color (%s vs %s)" % [full, dp.to_html(false), dc.to_html(false)])
	assert_lt(_luma(dp), _luma(sh), "D-156: funda mais escura que a rasa")


func test_espuma_suave_na_margem_e_nas_pedras_do_vau() -> void:
	var p: Resource = _params()
	var surf: GDScript = _surface(["foam"])
	if p == null or surf == null or not need_prop(p, "foam_width_m") or not need_prop(p, "foam_strength"):
		return
	var fw: float = float(p.get("foam_width_m"))
	var fs: float = float(p.get("foam_strength"))
	var edge: Array[float] = []
	var open: Array[float] = []
	var stone: Array[float] = []
	var out_range: String = ""
	for seed: int in GEO_SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var map: Object = w["map"]
		var stones: Array = _ford_stones(w)
		var sh: Dictionary = _hash(stones)
		var h: Dictionary = _hash(_axis(w))
		var pts: Array[Vector2] = []
		for q: Vector2 in _water_points(map, 1.5, 6000):
			if _near_dist(h, q, 10.0) < INF:
				pts.append(q)
		for i: int in range(0, pts.size(), maxi(pts.size() / 700, 1)):
			var q: Vector2 = pts[i]
			var f: float = float(surf.call(&"foam", w, p, q.x, q.y))
			if (f < -0.001 or f > fs + 0.001) and out_range == "":
				out_range = "semente %d %s: espuma %.3f fora de [0; %.2f]" % [seed, q, f, fs]
			var dd: float = _dry_dist(map, q.x, q.y, 3.0)
			if dd <= fw:
				edge.append(f)
			elif dd >= FOAM_OPEN_DRY and _near_dist(sh, q, FOAM_OPEN_STONE) == INF:
				open.append(f)
		for e: Variant in stones:
			var c: Vector2 = (e as Array)[0]
			for r: float in [0.5, 0.7, FOAM_STONE_R]:
				for k: int in 8:
					var q: Vector2 = c + Vector2.from_angle(TAU * float(k) / 8.0) * r
					if _dry_dist(map, q.x, q.y, FOAM_STONE_DRY) < FOAM_STONE_DRY:
						continue
					stone.append(float(surf.call(&"foam", w, p, q.x, q.y)))
	assert_eq(out_range, "", "D-156: espuma suave (<= foam_strength)")
	assert_gt(edge.size(), 20, "pre-condicao: agua na margem")
	assert_gt(open.size(), 20, "pre-condicao: agua aberta")
	assert_gte(_mean(edge), maxf(FOAM_EDGE_MIN, FOAM_SHARE * fs), "D-156: linha clara na margem (espuma media %.3f a <= %.2f m do seco)" % [_mean(edge), fw])
	assert_lte(_mean(open), FOAM_OPEN_MAX, "D-156: sem espuma na agua aberta (media %.3f)" % _mean(open))
	if stone.size() < 10:
		pending("D-156: poucas amostras em volta das pedras de vau longe da margem (%d)" % stone.size())
		return
	assert_gte(_mean(stone), FOAM_SHARE * fs, "D-156: espuma em volta das pedras do vau (media %.3f)" % _mean(stone))


func test_leito_com_lama_e_pedras_debaixo_da_agua() -> void:
	var gd: GDScript = need_script(GROUND)
	if gd == null or not need_method(gd, "ground_layer_weights") or not need_method(gd, "ground_color"):
		return
	for seed: int in BED_SEEDS:
		var w: Dictionary = _world(seed)
		if w.is_empty():
			return
		var map: Object = w["map"]
		var lay: Array[Array] = [[], [], [], [], [], []]
		var blue: Array[float] = []
		for q: Vector2 in _water_points(map, 3.0, 800):
			var level: float = float(map.call(&"get_water_level", q.x, q.y))
			if float(map.call(&"get_ground_height", q.x, q.y)) >= level:
				continue
			var lw: PackedFloat32Array = gd.call(&"ground_layer_weights", w, q.x, q.y)
			for j: int in mini(lw.size(), 6):
				lay[j].append(lw[j])
			var c: Color = gd.call(&"ground_color", w, q.x, q.y)
			blue.append(c.b - c.r)
		assert_gt(blue.size(), 30, "pre-condicao: semente %d com agua sobre o leito" % seed)
		var mud: float = _mean(lay[1])
		var rocky: float = _mean(lay[3]) + _mean(lay[4])
		assert_gte(mud + rocky, BED_LAYERS_MIN, "D-156: semente %d: leito de lama + pedregoso (D-151) debaixo da agua (%.2f)" % [seed, mud + rocky])
		assert_gte(mud, BED_MUD_MIN, "D-156: semente %d: lama (Brown Mud 03) no leito (%.2f)" % [seed, mud])
		assert_gte(rocky, BED_ROCKY_MIN, "D-156: semente %d: pedras (Rocky Terrain 02/03) no leito (%.2f)" % [seed, rocky])
		assert_lte(_mean(lay[0]), BED_BASE_MAX, "D-156: semente %d: pouca grama (Coast Sand Rocks 02) no leito (%.2f)" % [seed, _mean(lay[0])])
		assert_lte(_mean(blue), BED_BLUE_MAX, "D-156: semente %d: leito de terra/pedra, nao azul pintado (media b - r = %.3f; o azul vem da superficie)" % [seed, _mean(blue)])


# === modo real: material, malha, ordem, jogabilidade e orcamento ================================

## Monta o modo da semente e mede o Agua3D (cacheado): {found, mats, mis, surfaces, tris, verts,
## tri_xz, shadow_on, collisions, processing, visible, others (prioridades de outros transparentes),
## walk_ok, walk_bad, map}.
func _mode_info(seed: int) -> Dictionary:
	if _mode_cache.has(seed):
		return _mode_cache[seed]
	var w: Dictionary = _world(seed)
	if w.is_empty():
		return {}
	# Retrato da jogabilidade em volta da agua ANTES de montar o modo.
	var map0: Object = w["map"]
	var h: Dictionary = _hash(_axis(w))
	var snap: Array = []
	var b: Rect2 = map0.get("bounds")
	var z: float = b.position.y + 0.5
	while z < b.end.y and snap.size() < 6000:
		var x: float = b.position.x + 0.5
		while x < b.end.x and snap.size() < 6000:
			if _near_dist(h, Vector2(x, z), 6.0) < INF:
				snap.append([x, z, bool(map0.call(&"is_walkable", x, z)), float(map0.call(&"get_water_level", x, z))])
			x += 1.0
		z += 2.0
	var info: Dictionary = {"found": false}
	var m: Node = spawn_mode(SCENE, {"level": "facil", "player_pos": [0, 0, 0], "map_seed": seed,
		"enemies_passive": true, "enemies": [[6, 0, 4], {"pos": [-5, 0, 6], "type": "ranged"}]})
	if m == null:
		return {}
	await wait_physics_frames(4)
	var water: Node = m.find_child(NODE_NAME, true, false)
	var map: Object = m.call(&"get_terrain_map")
	info["map"] = map
	var walk_bad: PackedStringArray = []
	for e: Variant in snap:
		var a: Array = e
		var wk: bool = bool(map.call(&"is_walkable", a[0], a[1]))
		var lv: float = float(map.call(&"get_water_level", a[0], a[1]))
		if wk != bool(a[2]) or _wet(lv) != _wet(float(a[3])) or (_wet(lv) and absf(lv - float(a[3])) > 1e-4):
			walk_bad.append("(%.1f, %.1f): andavel %s -> %s, agua %.3f -> %.3f" % [a[0], a[1], a[2], wk, a[3], lv])
	info["walk_n"] = snap.size()
	info["walk_bad"] = walk_bad
	# Outros materiais transparentes do modo (fora do Agua3D).
	var others: Array = []
	for n: Node in m.find_children("*", "GeometryInstance3D", true, false):
		if water != null and (n == water or water.is_ancestor_of(n)):
			continue
		for mat: Material in _materials_of(n as GeometryInstance3D):
			if _is_transparent(mat):
				others.append([str(m.get_path_to(n)), mat.render_priority])
	info["others"] = others
	if water != null:
		info["found"] = true
		info["visible"] = (water as Node3D).is_visible_in_tree() if water is Node3D else false
		var mats: Array = []
		var surfaces: int = 0
		var tris: int = 0
		var shadow_on: int = 0
		var verts: PackedVector3Array = PackedVector3Array()
		var tri_xz: PackedVector2Array = PackedVector2Array()
		var mis: Array[Node] = water.find_children("*", "MeshInstance3D", true, false)
		if water is MeshInstance3D:
			mis.append(water)
		for n: Node in mis:
			var mi: MeshInstance3D = n as MeshInstance3D
			mats.append(mi.material_override)
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadow_on += 1
			if mi.mesh == null:
				continue
			var xf: Transform3D = mi.global_transform
			surfaces += mi.mesh.get_surface_count()
			for si: int in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var base: int = verts.size()
				for v: Vector3 in vs:
					verts.append(xf * v)
				var nt: int = idx.size() / 3 if not idx.is_empty() else vs.size() / 3
				tris += nt
				for t: int in nt:
					for c: int in 3:
						var vi: int = idx[t * 3 + c] if not idx.is_empty() else t * 3 + c
						var wv: Vector3 = verts[base + vi]
						tri_xz.append(Vector2(wv.x, wv.z))
		info["mats"] = mats
		info["mis"] = mis.size()
		info["surfaces"] = surfaces
		info["tris"] = tris
		info["shadow_on"] = shadow_on
		info["verts"] = verts
		info["tri_xz"] = tri_xz
		var col: int = 0
		var proc: int = 0
		var all: Array = [water]
		all.append_array(water.find_children("*", "Node", true, false))
		for n: Node in all:
			if n is CollisionObject3D or n is CollisionShape3D:
				col += 1
			if n.is_processing() or n.is_physics_processing():
				proc += 1
		info["collisions"] = col
		info["processing"] = proc
		var pre: Array = m.call(&"get_prewarm_list") if m.has_method(&"get_prewarm_list") else []
		info["prewarmed"] = info["visible"] or (not mats.is_empty() and pre.has(mats[0]))
	m.queue_free()
	await wait_physics_frames(1)
	_mode_cache[seed] = info
	return info


static func _materials_of(g: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if g.material_override != null:
		out.append(g.material_override)
	if g.material_overlay != null:
		out.append(g.material_overlay)
	var mesh: Mesh = null
	if g is MeshInstance3D:
		var mi: MeshInstance3D = g as MeshInstance3D
		mesh = mi.mesh
		for i: int in mi.get_surface_override_material_count():
			if mi.get_surface_override_material(i) != null:
				out.append(mi.get_surface_override_material(i))
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	if mesh != null and g.material_override == null:
		for i: int in mesh.get_surface_count():
			if mesh.surface_get_material(i) != null:
				out.append(mesh.surface_get_material(i))
	return out


## Material desenhado na fila transparente (mistura de alfa ou soma; alfa recortado/hash e opaco).
static func _is_transparent(mat: Material) -> bool:
	if mat is BaseMaterial3D:
		var t: int = (mat as BaseMaterial3D).transparency
		return t == BaseMaterial3D.TRANSPARENCY_ALPHA or t == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS \
			or (mat as BaseMaterial3D).blend_mode != BaseMaterial3D.BLEND_MODE_MIX
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var code: String = (mat as ShaderMaterial).shader.code
		if code.contains("blend_add") or code.contains("blend_sub") or code.contains("blend_mul"):
			return true
		var re: RegEx = RegEx.create_from_string("\\bALPHA\\s*=")
		if re.search(code) != null and not (code.contains("ALPHA_SCISSOR_THRESHOLD") or code.contains("ALPHA_HASH_SCALE")):
			return true
	return false


func _need_water(info: Dictionary, seed: int) -> bool:
	if info.is_empty():
		return false
	if not bool(info.get("found", false)):
		fail_test("D-156: semente %d: o modo nao tem o no %s (superficie de agua; hoje o rio e so o chao no fundo do leito)" % [seed, NODE_NAME])
		return false
	return true


func test_material_do_modo_com_normal_animado_e_um_material() -> void:
	var p: Resource = _params()
	for seed: int in MODE_SEEDS:
		var info: Dictionary = await _mode_info(seed)
		if not _need_water(info, seed):
			return
		assert_true(bool(info["visible"]), "D-156: %s visivel" % NODE_NAME)
		var mats: Array = info["mats"]
		assert_gt(mats.size(), 0, "D-156: %s com MeshInstance3D" % NODE_NAME)
		if mats.is_empty():
			return
		var mat: ShaderMaterial = mats[0] as ShaderMaterial
		for x: Variant in mats:
			assert_same(x, mats[0], "D-156: um material so (o mesmo ShaderMaterial em todo o %s)" % NODE_NAME)
		if mat == null or mat.shader == null:
			fail_test("D-156: material_override do %s e um ShaderMaterial com shader" % NODE_NAME)
			return
		assert_eq(mat.shader.resource_path, SHADER_PATH, "D-156: shader da agua")
		var code: String = mat.shader.code
		assert_true(code.contains("shader_type spatial"), "D-156: shader spatial")
		for tok: String in ["TIME", "ALBEDO", "NORMAL_MAP", "ROUGHNESS", "VIEW"]:
			assert_true(code.contains(tok), "D-156: o shader usa %s (normal animado na GPU, cor, rugosidade, fresnel)" % tok)
		for tok: String in FORBIDDEN:
			assert_false(code.contains(tok), "D-156: o shader da agua nao usa %s" % tok)
		var samplers: int = RegEx.create_from_string("uniform\\s+sampler").search_all(code).size()
		assert_between(samplers, 1, MAX_SAMPLERS, "D-156: %d samplers (<= %d)" % [samplers, MAX_SAMPLERS])
		assert_gte(code.count("texture("), 2, "D-156: duas camadas de normal amostradas (>= 2 leituras texture())")
		if p != null and need_prop(p, "normal_texture_a") and need_prop(p, "normal_texture_b"):
			var bound: Array = []
			for u: Dictionary in mat.shader.get_shader_uniform_list():
				bound.append(mat.get_shader_parameter(StringName(str(u["name"]))))
			assert_true(bound.has(p.get("normal_texture_a")), "D-156: o material liga normal_texture_a dos dados")
			assert_true(bound.has(p.get("normal_texture_b")), "D-156: o material liga normal_texture_b dos dados")
			if need_prop(p, "render_priority"):
				assert_eq(mat.render_priority, int(p.get("render_priority")), "D-156: render_priority do material vem dos dados")
		assert_eq(int(info["shadow_on"]), 0, "D-156: a agua nao projeta sombra")
		assert_true(bool(info.get("prewarmed", false)), "D-156/D-129: material da agua pre-aquecido (visivel no add_child ou em get_prewarm_list)")


func test_agua_desenhada_antes_dos_outros_transparentes() -> void:
	var info: Dictionary = await _mode_info(MODE_SEEDS[0])
	if not _need_water(info, MODE_SEEDS[0]):
		return
	var mats: Array = info["mats"]
	if mats.is_empty() or not (mats[0] is ShaderMaterial):
		fail_test("D-156: %s sem ShaderMaterial" % NODE_NAME)
		return
	var mat: ShaderMaterial = mats[0]
	if not _is_transparent(mat):
		pass_test("D-156: agua opaca (sem ALPHA): nao entra na fila transparente")
		return
	assert_lte(mat.render_priority, -1, "D-156: agua transparente com render_priority <= -1")
	var worst: String = ""
	for e: Variant in info["others"]:
		var a: Array = e
		if int(a[1]) <= mat.render_priority and worst == "":
			worst = "%s (prioridade %d)" % [a[0], a[1]]
	assert_eq(worst, "", "D-156: a agua (prioridade %d) e desenhada antes de todo outro transparente (marcador, nevoa, barras, contorno, efeitos)" % mat.render_priority)
	assert_gt((info["others"] as Array).size(), 0, "pre-condicao: o modo tem outros materiais transparentes")


func test_malha_na_altura_da_agua_cobrindo_rios_e_pocos() -> void:
	for seed: int in MODE_SEEDS:
		var info: Dictionary = await _mode_info(seed)
		if not _need_water(info, seed):
			return
		var map: Object = info["map"]
		var w: Dictionary = _world(seed)
		if w.is_empty() or map == null:
			return
		# Vertices na altura da agua.
		var verts: PackedVector3Array = info["verts"]
		var on: int = 0
		var good: int = 0
		var ex: String = ""
		for v: Vector3 in verts:
			var lv: float = float(map.call(&"get_water_level", v.x, v.z))
			if not _wet(lv):
				continue
			on += 1
			if absf(v.y - lv) <= VERT_TOL:
				good += 1
			elif ex == "":
				ex = "%s com agua a %.2f" % [v, lv]
		assert_gt(on, 50, "D-156: semente %d: vertices do %s sobre a agua" % [seed, NODE_NAME])
		if on > 0:
			assert_gte(float(good) / float(on), VERT_SHARE, "D-156: semente %d: %d de %d vertices a +-%.2f m da agua (ex.: %s)" % [seed, good, on, VERT_TOL, ex])
		# Cobertura: triangulos por celula de 4 m.
		var tri: PackedVector2Array = info["tri_xz"]
		var grid: Dictionary = {}
		for t: int in tri.size() / 3:
			var a: Vector2 = tri[t * 3]
			var b: Vector2 = tri[t * 3 + 1]
			var c: Vector2 = tri[t * 3 + 2]
			var lo: Vector2 = Vector2(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)))
			var hi: Vector2 = Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)))
			for j: int in range(floori(lo.y / HASH_CELL), floori(hi.y / HASH_CELL) + 1):
				for i: int in range(floori(lo.x / HASH_CELL), floori(hi.x / HASH_CELL) + 1):
					var key: Vector2i = Vector2i(i, j)
					if not grid.has(key):
						grid[key] = PackedInt32Array()
					var arr: PackedInt32Array = grid[key]
					arr.append(t)
					grid[key] = arr
		var covered: Callable = func(q: Vector2) -> bool:
			var key: Vector2i = Vector2i(floori(q.x / HASH_CELL), floori(q.y / HASH_CELL))
			if not grid.has(key):
				return false
			for t: int in grid[key]:
				if Geometry2D.point_is_inside_triangle(q, tri[t * 3], tri[t * 3 + 1], tri[t * 3 + 2]):
					return true
			return false
		var wpts: Array[Vector2] = _water_points(map, 2.0, COVER_SAMPLES)
		var cov: int = 0
		var miss: String = ""
		for q: Vector2 in wpts:
			if covered.call(q):
				cov += 1
			elif miss == "":
				miss = str(q)
		assert_gt(wpts.size(), 50, "pre-condicao: agua na semente %d" % seed)
		if not wpts.is_empty():
			assert_gte(float(cov) / float(wpts.size()), COVER_SHARE, "D-156: semente %d: %d de %d amostras de agua (rios, vaus, pocos) sob a superficie (ex. descoberta: %s)" % [seed, cov, wpts.size(), miss])
		# Nao invade o seco andavel longe da agua (grade wet do mundo, 1 m).
		var wet: PackedFloat32Array = w.get("wet", PackedFloat32Array())
		var b: Rect2 = map.get("bounds")
		var cnx: int = roundi(b.size.x)
		var bad: int = 0
		var bad_ex: String = ""
		if wet.size() > 0:
			var z: float = b.position.y + 0.5
			while z < b.end.y:
				var x: float = b.position.x + 0.5
				while x < b.end.x:
					var k: int = int(z - b.position.y) * cnx + int(x - b.position.x)
					if k >= 0 and k < wet.size() and wet[k] >= DRY_FAR and bool(map.call(&"is_walkable", x, z)) and covered.call(Vector2(x, z)):
						bad += 1
						if bad_ex == "":
							bad_ex = "(%.1f, %.1f) a %.1f m da agua" % [x, z, wet[k]]
					x += 4.0
				z += 4.0
		assert_eq(bad, 0, "D-156: semente %d: a agua nao cobre chao andavel seco a >= %.1f m dela (ex.: %s)" % [seed, DRY_FAR, bad_ex])


func test_jogabilidade_da_agua_intacta() -> void:
	for seed: int in MODE_SEEDS:
		var info: Dictionary = await _mode_info(seed)
		if info.is_empty():
			return
		var bad: PackedStringArray = info.get("walk_bad", PackedStringArray())
		assert_gt(int(info.get("walk_n", 0)), 500, "pre-condicao: amostras em volta dos rios (semente %d)" % seed)
		assert_eq(bad.size(), 0, "D-156: semente %d: andavel e nivel da agua iguais aos do gerador:\n%s" % [seed, "\n".join(bad.slice(0, 10))])
		if not _need_water(info, seed):
			return
		assert_eq(int(info["collisions"]), 0, "D-156: a superficie da agua nao tem colisao (a agua continua do gerador)")
		assert_eq(int(info["processing"]), 0, "D-156: nada sob %s processa por quadro (animacao no shader)" % NODE_NAME)


func test_orcamento_da_agua() -> void:
	for seed: int in MODE_SEEDS:
		var info: Dictionary = await _mode_info(seed)
		if not _need_water(info, seed):
			return
		assert_between(int(info["tris"]), 1, MAX_TRIS, "D-156/D-002: semente %d: triangulos da agua (<= %d)" % [seed, MAX_TRIS])
		assert_between(int(info["mis"]), 1, MAX_MESHES, "D-156/D-002: semente %d: MeshInstance3D da agua (<= %d, um por bloco)" % [seed, MAX_MESHES])
		assert_eq(int(info["surfaces"]), int(info["mis"]), "D-156/D-002: uma superficie por malha da agua")
