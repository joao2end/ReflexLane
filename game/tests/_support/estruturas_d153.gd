extends RefCounted
## D-153 (pontes, vaus e ruinas realistas com texturas e pedras escaneadas do Poly Haven): apoio
## estatico dos testes (tests/CONTRATO_pontes_d153.md). Nao e teste. Uso:
## const Est = preload("res://tests/_support/estruturas_d153.gd").

const DIR: String = "res://assets/estruturas"
const MANIFEST: String = "res://assets/estruturas/manifest.json"
const SCRIPT_PATH: String = "art/blender/estruturas.py"
const TEX_DIR: String = "res://assets/texturas/estruturas"
const VENDOR: String = "art/vendor/polyhaven"

## Texturas de madeira das pontes (uma familia de ponte para cada) e a de pedra; Moss Wood e opcional
## (vigas/postes). Arquivos copiados: <id>_diff_2k.jpg, <id>_nor_gl_2k.jpg, <id>_rough_2k.jpg.
const PLANKS: PackedStringArray = ["old_planks_02", "brown_planks_05"]
const BRIDGE_STONE: String = "mossy_stone_wall"
const MOSS_WOOD: String = "moss_wood"
const SURFACE_TEXTURES: PackedStringArray = ["old_planks_02", "brown_planks_05", "mossy_stone_wall", "moss_wood"]
const SURFACE_NAMES: Dictionary = {"old_planks_02": "Old Planks 02", "brown_planks_05": "Brown Planks 05",
	"mossy_stone_wall": "Mossy Stone Wall", "moss_wood": "Moss Wood"}
const SURFACE_AUTHORS: Dictionary = {"old_planks_02": "Rob Tuytel", "brown_planks_05": "Rob Tuytel",
	"mossy_stone_wall": "Amal Kumar", "moss_wood": "Rob Tuytel"}
## Pedras escaneadas dos vaus (modelos do Poly Haven). Texturas copiadas: <id>_diff_1k.jpg,
## <id>_nor_gl_1k.jpg, <id>_arm_1k.jpg (AO/rugosidade/metal: rugosidade no canal verde).
const SCANS: PackedStringArray = ["stone_01", "namaqualand_stones_01", "rock_07", "rock_09"]
const SCAN_NAMES: Dictionary = {"stone_01": "Stone 01", "namaqualand_stones_01": "Namaqualand Stones 01",
	"rock_07": "Rock 07", "rock_09": "Rock 09"}
const SCAN_AUTHORS: Dictionary = {"stone_01": "Dario Barresi", "namaqualand_stones_01": "Greg Zaal",
	"rock_07": "Jenelle van Heerden", "rock_09": "Jenelle van Heerden"}
## Pedra lavrada das ruinas: a mesma Defense Wall 02 da D-151 (shader das rochas ou a textura ligada).
const DEFENSE: String = "defense_wall_02"
const ROCK_SHADER: String = "res://src/core/rocha_textura.gdshader"

const KIND_BRIDGE: String = "ponte"
const KIND_FORD: String = "vau"
const KIND_RUIN: String = "ruina"
const BRIDGE_RE: String = "^ponte_(center|side)_([a-z_]+)$"
const FORD_RE: String = "^vau_[a-z0-9_]+$"
const RUIN_RE: String = "^ruina_lavrada_[a-z_]+$"
## Ruinas que o pacote precisa ter (formas diferentes: coluna, coluna quebrada, obelisco, muro, bloco).
const RUIN_IDS: PackedStringArray = ["ruina_lavrada_coluna", "ruina_lavrada_coluna_quebrada",
	"ruina_lavrada_obelisco", "ruina_lavrada_muro", "ruina_lavrada_bloco"]
## Ids lisos do Kenney que saem das pontes, vaus e ruinas.
const OLD_RE: String = "^(bridge_|path_stone|stone_smallFlat|rock_smallFlat|statue_)"


static func manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return d if d is Dictionary else {}


## {name: entrada} do manifesto.
static func entries() -> Dictionary:
	var out: Dictionary = {}
	for v: Variant in manifest().get("models", []):
		if v is Dictionary and str((v as Dictionary).get("name", "")) != "":
			out[str((v as Dictionary)["name"])] = v
	return out


static func re_match(pattern: String, s: String) -> RegExMatch:
	var re: RegEx = RegEx.new()
	re.compile(pattern)
	return re.search(s)


## Familia de uma peca de ponte (ponte_center_<familia> / ponte_side_<familia>), "" se nao for.
static func bridge_family(id: String) -> String:
	var m: RegExMatch = re_match(BRIDGE_RE, id)
	return m.get_string(2) if m != null else ""


static func tex_maps(layer: String) -> Dictionary:
	return {"albedo": TEX_DIR.path_join(layer + "_diff_2k.jpg"), "normal": TEX_DIR.path_join(layer + "_nor_gl_2k.jpg"),
		"roughness": TEX_DIR.path_join(layer + "_rough_2k.jpg")}


static func scan_maps(scan: String) -> Dictionary:
	return {"albedo": TEX_DIR.path_join(scan + "_diff_1k.jpg"), "normal": TEX_DIR.path_join(scan + "_nor_gl_1k.jpg"),
		"roughness": TEX_DIR.path_join(scan + "_arm_1k.jpg")}


## Varredura de origem de um vau (pelo `source` do manifesto), "" se nenhuma.
static func scan_of(entry: Dictionary) -> String:
	for s: Variant in entry.get("source", []):
		for scan: String in SCANS:
			if str(s).begins_with(VENDOR.path_join("models").path_join(scan) + "/"):
				return scan
	return ""


# --- geometria ---------------------------------------------------------------------------------

## Triangulos de uma malha (todas as superficies): [[a, b, c, surface, normal], ...]. A normal e a
## media das normais dos vertices (o sentido da malha, sem depender da ordem dos vertices).
static func triangles(mesh: Mesh) -> Array:
	var out: Array = []
	if mesh == null:
		return out
	for si: int in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n_tri: int = (idx.size() if not idx.is_empty() else vs.size()) / 3
		for t: int in n_tri:
			var i0: int = idx[t * 3] if not idx.is_empty() else t * 3
			var i1: int = idx[t * 3 + 1] if not idx.is_empty() else t * 3 + 1
			var i2: int = idx[t * 3 + 2] if not idx.is_empty() else t * 3 + 2
			var n: Vector3 = Vector3.ZERO
			if ns.size() == vs.size():
				n = (ns[i0] + ns[i1] + ns[i2]).normalized()
			out.append([vs[i0], vs[i1], vs[i2], si, n])
	return out


static var _pts: Dictionary = {}


const SAMPLE_STEP: float = 0.1


## Pontos espalhados sobre as faces da malha (grade baricentrica, passo <= SAMPLE_STEP m): medidas
## por faixa nao dependem de onde ficam os vertices (uma tabua de 6 m so tem vertices nas pontas).
static func points(mesh: Mesh) -> PackedVector3Array:
	if mesh == null:
		return PackedVector3Array()
	var key: int = mesh.get_instance_id()
	if _pts.has(key):
		return _pts[key]
	var out: PackedVector3Array = PackedVector3Array()
	for t: Array in triangles(mesh):
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var longest: float = maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
		var n: int = clampi(ceili(longest / SAMPLE_STEP), 1, 64)
		for i: int in n + 1:
			for j: int in n + 1 - i:
				var u: float = float(i) / float(n)
				var v: float = float(j) / float(n)
				out.append(a + (b - a) * u + (c - a) * v)
	_pts[key] = out
	return out


static func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 1000.0), roundi(p.y * 1000.0), roundi(p.z * 1000.0))


static func _find(parent: PackedInt32Array, i: int) -> int:
	var r: int = i
	while parent[r] != r:
		r = parent[r]
	var j: int = i
	while parent[j] != r:
		var nx: int = parent[j]
		parent[j] = r
		j = nx
	return r


## Pecas soltas da malha (triangulos ligados por vertices na mesma posicao, a 1 mm): AABB de cada
## uma. Tabuas separadas, vigas, postes e blocos de muro sao pecas diferentes.
static func components(mesh: Mesh) -> Array[AABB]:
	var tris: Array = triangles(mesh)
	var ids: Dictionary = {}
	var parent: PackedInt32Array = PackedInt32Array()
	var tri_v: PackedInt32Array = PackedInt32Array()
	for t: Array in tris:
		for k: int in 3:
			var key: Vector3i = _key(t[k])
			if not ids.has(key):
				ids[key] = parent.size()
				parent.append(parent.size())
			tri_v.append(int(ids[key]))
	for t: int in tris.size():
		var a: int = _find(parent, tri_v[t * 3])
		for k: int in [1, 2]:
			var b: int = _find(parent, tri_v[t * 3 + k])
			if a != b:
				parent[b] = a
	var boxes: Dictionary = {}
	for t: int in tris.size():
		var r: int = _find(parent, tri_v[t * 3])
		var tr: Array = tris[t]
		var bb: AABB = AABB(tr[0], Vector3.ZERO).expand(tr[1]).expand(tr[2])
		if boxes.has(r):
			var prev: AABB = boxes[r]
			bb = prev.merge(bb)
		boxes[r] = bb
	var out: Array[AABB] = []
	for r: Variant in boxes:
		out.append(boxes[r])
	return out


## Maior y da superficie na faixa |z| <= band (faixa de passagem da ponte, eixo local Z = largura).
static func max_y_in_band(mesh: Mesh, band: float) -> float:
	var m: float = -INF
	for p: Vector3 in points(mesh):
		if absf(p.z) <= band:
			m = maxf(m, p.y)
	return m


## Maior y da superficie com |z| >= edge (bordas: guarda-corpo / mureta).
static func max_y_at_edges(mesh: Mesh, edge: float) -> float:
	var m: float = -INF
	for p: Vector3 in points(mesh):
		if absf(p.z) >= edge:
			m = maxf(m, p.y)
	return m


## Maior raio horizontal (distancia ao eixo Y) da superficie com y em [y0, y1].
static func radius_between(mesh: Mesh, y0: float, y1: float) -> float:
	var r: float = 0.0
	for p: Vector3 in points(mesh):
		if p.y >= y0 and p.y <= y1:
			r = maxf(r, Vector2(p.x, p.z).length())
	return r


## Desvio-padrao (ponderado pela area) da altura dos triangulos virados para cima (normal da malha
## com y >= 0,3) com centro em y >= min_y: uma laje ou um topo liso da ~0; uma pedra escaneada ou
## uma fratura tem relevo.
static func top_relief(mesh: Mesh, min_y: float = -INF) -> float:
	var ws: float = 0.0
	var m: float = 0.0
	var vals: Array = []
	for t: Array in triangles(mesh):
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var n: Vector3 = t[4]
		var area: float = (b - a).cross(c - a).length() * 0.5
		var y: float = (a.y + b.y + c.y) / 3.0
		if area < 1e-7 or n.y < 0.3 or y < min_y:
			continue
		vals.append([y, area])
		m += y * area
		ws += area
	if ws <= 0.0:
		return 0.0
	m /= ws
	var s: float = 0.0
	for v: Array in vals:
		s += (float(v[0]) - m) * (float(v[0]) - m) * float(v[1])
	return sqrt(s / ws)


## Fracao da area das faces viradas para cima (normal y >= 0,3) com centro em y >= min_y que e
## plano horizontal (normal y >= 0,98): corte reto ou degraus de capitel ~1; fratura < 0,5.
static func flat_up_share(mesh: Mesh, min_y: float) -> float:
	var up: float = 0.0
	var flat: float = 0.0
	for t: Array in triangles(mesh):
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var n: Vector3 = t[4]
		var area: float = (b - a).cross(c - a).length() * 0.5
		if n.y < 0.3 or (a.y + b.y + c.y) / 3.0 < min_y:
			continue
		up += area
		if n.y >= 0.98:
			flat += area
	return flat / up if up > 0.0 else 1.0


## Esticamento do UV por triangulo da superficie `si`: [{a: area no mundo, m: metros por repeticao
## da textura (com uv_scale), aniso: razao entre os valores singulares do mapa UV -> mundo}].
static func uv_stretch(mesh: Mesh, si: int, uv_scale: Vector2) -> Array:
	var out: Array = []
	var arr: Array = mesh.surface_get_arrays(si)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if arr[Mesh.ARRAY_TEX_UV] == null:
		return out
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	if uvs.size() != vs.size():
		return out
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var n_tri: int = (idx.size() if not idx.is_empty() else vs.size()) / 3
	for t: int in n_tri:
		var i0: int = idx[t * 3] if not idx.is_empty() else t * 3
		var i1: int = idx[t * 3 + 1] if not idx.is_empty() else t * 3 + 1
		var i2: int = idx[t * 3 + 2] if not idx.is_empty() else t * 3 + 2
		var e1: Vector3 = vs[i1] - vs[i0]
		var e2: Vector3 = vs[i2] - vs[i0]
		var area: float = e1.cross(e2).length() * 0.5
		var d1: Vector2 = (uvs[i1] - uvs[i0]) * uv_scale
		var d2: Vector2 = (uvs[i2] - uvs[i0]) * uv_scale
		var det: float = d1.x * d2.y - d1.y * d2.x
		if area < 1e-6 or absf(det) < 1e-9:
			continue
		# Jacobiano mundo <- UV: colunas dP/du e dP/dv.
		var dpdu: Vector3 = (e1 * d2.y - e2 * d1.y) / det
		var dpdv: Vector3 = (e2 * d1.x - e1 * d2.x) / det
		var a11: float = dpdu.dot(dpdu)
		var a22: float = dpdv.dot(dpdv)
		var a12: float = dpdu.dot(dpdv)
		var tr: float = a11 + a22
		var disc: float = sqrt(maxf(tr * tr * 0.25 - (a11 * a22 - a12 * a12), 0.0))
		var s1: float = sqrt(maxf(tr * 0.5 + disc, 0.0))
		var s2: float = sqrt(maxf(tr * 0.5 - disc, 0.0))
		out.append({"a": area, "m": sqrt(s1 * s2), "aniso": s1 / maxf(s2, 1e-9)})
	return out


## Valor ponderado pela area no quantil q de uma lista [{a, <campo>}].
static func weighted_quantile(rows: Array, field: String, q: float) -> float:
	if rows.is_empty():
		return 0.0
	var c: Array = rows.duplicate()
	c.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x[field]) < float(y[field]))
	var total: float = 0.0
	for r: Dictionary in c:
		total += float(r["a"])
	var acc: float = 0.0
	for r: Dictionary in c:
		acc += float(r["a"])
		if acc >= q * total:
			return float(r[field])
	return float(c[c.size() - 1][field])


# --- materiais e texturas ----------------------------------------------------------------------

## resource_path das texturas de um material: BaseMaterial3D (albedo, normal, rugosidade, ORM) ou
## ShaderMaterial (Texture2D ou camadas de Texture2DArray com meta "layer_paths", como na D-151).
static func bound_paths(mat: Material) -> PackedStringArray:
	var out: PackedStringArray = []
	if mat is BaseMaterial3D:
		var b: BaseMaterial3D = mat
		for t: Texture2D in [b.albedo_texture, b.normal_texture, b.roughness_texture, b.ao_texture,
				b.get_texture(BaseMaterial3D.TEXTURE_METALLIC)]:
			if t != null and t.resource_path != "":
				out.append(t.resource_path)
		if mat is ORMMaterial3D and (mat as ORMMaterial3D).orm_texture != null:
			out.append((mat as ORMMaterial3D).orm_texture.resource_path)
	elif mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var sm: ShaderMaterial = mat
		for u: Dictionary in sm.shader.get_shader_uniform_list():
			var v: Variant = sm.get_shader_parameter(StringName(str(u["name"])))
			if v is Texture2D and (v as Texture2D).resource_path != "":
				out.append((v as Texture2D).resource_path)
			elif v is Texture2DArray and (v as Texture2DArray).has_meta(&"layer_paths"):
				out.append_array(PackedStringArray((v as Texture2DArray).get_meta(&"layer_paths")))
	return out


static func is_rock_shader(mat: Material) -> bool:
	return mat is ShaderMaterial and (mat as ShaderMaterial).shader != null \
		and (mat as ShaderMaterial).shader.resource_path == ROCK_SHADER


## Problemas de "fosco, sem emissao" de um material.
static func matte_problems(what: String, mat: Material) -> PackedStringArray:
	var out: PackedStringArray = []
	if mat is BaseMaterial3D:
		var b: BaseMaterial3D = mat
		if b.emission_enabled and b.emission_energy_multiplier * maxf(b.emission.r, maxf(b.emission.g, b.emission.b)) > 0.02:
			out.append("%s: emissivo (estilo A: nada brilha no cenario)" % what)
		if b.metallic > 0.15:
			out.append("%s: metallic %.2f > 0,15 (fosco)" % [what, b.metallic])
		if b.roughness < 0.6:
			out.append("%s: rugosidade %.2f < 0,6 (fosco)" % [what, b.roughness])
		if not b.normal_enabled or b.normal_texture == null:
			out.append("%s: sem mapa normal (normal_enabled + normal_texture)" % what)
		if b.roughness_texture == null and not (mat is ORMMaterial3D and (mat as ORMMaterial3D).orm_texture != null):
			out.append("%s: sem textura de rugosidade" % what)
	elif mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var code: String = (mat as ShaderMaterial).shader.code
		var re: RegEx = RegEx.new()
		re.compile("\\bEMISSION\\s*[+\\-*]?=")
		if re.search(code) != null:
			out.append("%s: o shader escreve EMISSION (estilo A: nada brilha)" % what)
	else:
		out.append("%s: material %s (esperado BaseMaterial3D com texturas ou o shader das rochas)" % [what, mat])
	return out


## Imagem da foto copiada (arquivo original, lido do disco) reduzida a n x n, ou null.
static func photo(path: String, n: int) -> Image:
	var abs_path: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(path):
		return null
	var img: Image = Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	img.resize(n, n, Image.INTERPOLATE_BILINEAR)
	return img


static func luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## {mean: Color media (sRGB, ja multiplicada por `tint`), detail: desvio do passa-alta da luma}.
static func photo_stats(img: Image, tint: Color) -> Dictionary:
	var n: int = img.get_width()
	var l: PackedFloat32Array = PackedFloat32Array()
	var acc: Vector3 = Vector3.ZERO
	for y: int in n:
		for x: int in n:
			var c: Color = img.get_pixel(x, y)
			c = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b)
			acc += Vector3(c.r, c.g, c.b)
			l.append(luma(c))
	acc /= float(n * n)
	var hp: PackedFloat32Array = PackedFloat32Array()
	for y: int in range(1, n - 1):
		for x: int in range(1, n - 1):
			var k: int = y * n + x
			hp.append(l[k] - (l[k - 1] + l[k + 1] + l[k - n] + l[k + n]) * 0.25)
	var m: float = 0.0
	for v: float in hp:
		m += v
	m /= float(maxi(hp.size(), 1))
	var s: float = 0.0
	for v: float in hp:
		s += (v - m) * (v - m)
	return {"mean": Color(acc.x, acc.y, acc.z), "detail": sqrt(s / float(maxi(hp.size(), 1)))}
