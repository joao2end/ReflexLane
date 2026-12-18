extends RefCounted
## D-101 (cenario com mais detalhes): apoio estatico dos testes da decoracao (Kiting) e do pipeline da natureza (tests/CONTRATO_cenario_detalhes.md).
## Nao e teste. Uso: const Deco = preload("res://tests/_support/decoracao.gd").

const NATURE_DIR: String = "res://assets/natureza"
const NATURE_MANIFEST: String = "res://assets/natureza/manifest.json"
## D-152: vegetacao realista (Poly Haven, art/blender/vegetacao_realista.py). Conta como natureza junto
## com a da Quaternius (nature_models): os modelos de vegetacao low-poly sairam do mundo aberto.
const VEG_DIR: String = "res://assets/vegetacao_realista"
const VEG_MANIFEST: String = "res://assets/vegetacao_realista/manifest.json"
## D-154: rochas escaneadas (Poly Haven). Suas pedras (kind "pedra") sao o tipo pedra da decoracao,
## ja que a D-154 tirou os Rock_* da Quaternius da decoracao (fora ruinas, pontes e vaus).
const ROCKS_MANIFEST: String = "res://assets/rochas_realistas/manifest.json"
## Meta opcional de uma MultiMeshInstance3D/MeshInstance3D da decoracao com o id do modelo
## (sem ela vale o nome do no).
const META_MODEL: String = "modelo"
## Saturacao abaixo da qual a cor conta como cinza (mesma regra do chao do Kiting).
const GRAY_SAT: float = 0.15


# --- manifesto da natureza ----------------------------------------------------------------------

## Manifesto do pipeline da natureza ({} se faltar ou for invalido).
static func manifest() -> Dictionary:
	if not FileAccess.file_exists(NATURE_MANIFEST):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(NATURE_MANIFEST))
	return d if d is Dictionary else {}


## Manifesto da vegetacao realista da D-152 ({} se faltar ou for invalido).
static func veg_manifest() -> Dictionary:
	if not FileAccess.file_exists(VEG_MANIFEST):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(VEG_MANIFEST))
	return d if d is Dictionary else {}


## {nome do modelo: entrada do manifesto}: Quaternius (D-084) + vegetacao realista (D-152; mesmos campos
## "name" e "kind") + pedras escaneadas da D-154 (so as de kind "pedra").
static func nature_models() -> Dictionary:
	var out: Dictionary = {}
	if FileAccess.file_exists(ROCKS_MANIFEST):
		var rd: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROCKS_MANIFEST))
		var rm: Variant = (rd as Dictionary).get("models", []) if rd is Dictionary else []
		if rm is Array:
			for v: Variant in rm:
				if v is Dictionary and str((v as Dictionary).get("kind", "")) == "pedra" \
						and str((v as Dictionary).get("name", "")) != "":
					out[str((v as Dictionary)["name"])] = v
	for m: Dictionary in [manifest(), veg_manifest()]:
		var models: Variant = m.get("models", [])
		if models is Array:
			for v: Variant in models:
				if v is Dictionary and str((v as Dictionary).get("name", "")) != "":
					out[str((v as Dictionary)["name"])] = v
	return out


## Caminho absoluto de um arquivo dado relativo a raiz do repositorio.
static func repo_path(rel: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").path_join(rel).simplify_path()


# --- instancias ---------------------------------------------------------------------------------

## Transform da instancia `i` lido do buffer da MultiMesh (o servidor de render "dummy" do
## headless so guarda o buffer: get_instance_transform volta zerado). Formato 3D, com cor e
## dados extras opcionais (passo 12/16/20 floats).
static func mm_xform(mm: MultiMesh, i: int) -> Transform3D:
	var stride: int = 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var bf: PackedFloat32Array = mm.buffer
	var k: int = i * stride
	if k + 11 >= bf.size():
		return Transform3D()
	return Transform3D(Basis(Vector3(bf[k], bf[k + 4], bf[k + 8]), Vector3(bf[k + 1], bf[k + 5], bf[k + 9]),
		Vector3(bf[k + 2], bf[k + 6], bf[k + 10])), Vector3(bf[k + 3], bf[k + 7], bf[k + 11]))


static func model_of(n: Node) -> String:
	return str(n.get_meta(META_MODEL, n.name))


## Todas as instancias desenhadas sob `root`: [{m, xf (mundo), aabb (local da malha)}].
static func instances(root: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if root == null:
		return out
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
			continue
		var mm: MultiMesh = mmi.multimesh
		var count: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		var aabb: AABB = mm.mesh.get_aabb()
		for i: int in count:
			out.append({"m": model_of(mmi), "xf": mmi.global_transform * mm_xform(mm, i), "aabb": aabb})
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null and mi.is_visible_in_tree():
			out.append({"m": model_of(mi), "xf": mi.global_transform, "aabb": mi.mesh.get_aabb()})
	return out


## 8 cantos (mundo) da caixa da malha da instancia.
static func corners(inst: Dictionary) -> PackedVector3Array:
	var a: AABB = inst["aabb"]
	var xf: Transform3D = inst["xf"]
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in 8:
		out.append(xf * a.get_endpoint(i))
	return out


## Retangulo XZ que cobre os cantos.
static func xz_rect(cs: PackedVector3Array) -> Rect2:
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for p: Vector3 in cs:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	return Rect2(lo, hi - lo)


## Escala uniforme aproximada (media dos eixos) e giro em Y (graus, 0..360) da instancia.
static func scale_of(xf: Transform3D) -> float:
	return (xf.basis.x.length() + xf.basis.y.length() + xf.basis.z.length()) / 3.0


static func yaw_of(xf: Transform3D) -> float:
	var x: Vector3 = xf.basis.x
	return fposmod(rad_to_deg(atan2(-x.z, x.x)), 360.0)


# --- geometria ---------------------------------------------------------------------------------

static func _append_mesh(out: Array[Dictionary], mesh: Mesh, xf: Transform3D, override: Material, mi: MeshInstance3D) -> void:
	for si: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var mat: Material = override
		if mat == null:
			mat = mi.get_active_material(si) if mi != null else mesh.surface_get_material(si)
		var count: int = idx.size() if idx.size() > 0 else verts.size()
		for t: int in range(0, count - 2, 3):
			var i0: int = idx[t] if idx.size() > 0 else t
			var i1: int = idx[t + 1] if idx.size() > 0 else t + 1
			var i2: int = idx[t + 2] if idx.size() > 0 else t + 2
			var tri: Dictionary = {"a": xf * verts[i0], "b": xf * verts[i1], "c": xf * verts[i2], "mat": mat}
			if uvs.size() > i2:
				tri["uv"] = (uvs[i0] + uvs[i1] + uvs[i2]) / 3.0
			if cols.size() > i2:
				tri["vc"] = (cols[i0] + cols[i1] + cols[i2]) / 3.0
			out.append(tri)


## Triangulos (mundo) visiveis sob `root` (MeshInstance3D + instancias de MultiMesh).
static func triangles(root: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if root == null:
		return out
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null and mi.is_visible_in_tree():
			_append_mesh(out, mi.mesh, mi.global_transform, mi.material_override, mi)
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
			continue
		var mm: MultiMesh = mmi.multimesh
		var count: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i: int in count:
			_append_mesh(out, mm.mesh, mmi.global_transform * mm_xform(mm, i), mmi.material_override, null)
	return out


## Contagem de triangulos sem montar a lista (orcamento).
static func triangle_count(root: Node) -> int:
	var total: int = 0
	if root == null:
		return 0
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null and mi.is_visible_in_tree():
			total += mesh_tris(mi.mesh)
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
			continue
		var mm: MultiMesh = mmi.multimesh
		var count: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		total += mesh_tris(mm.mesh) * count
	return total


static func mesh_tris(mesh: Mesh) -> int:
	var t: int = 0
	for si: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(si)
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			t += (idx as PackedInt32Array).size() / 3
		else:
			t += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


## Triangulos de todas as malhas de uma cena instanciada (modelo .glb).
static func scene_tris(root: Node) -> int:
	var t: int = 0
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null:
			t += mesh_tris(mi.mesh)
	return t


## Draw calls estimados: uma por superficie; quem projeta sombra conta em dobro (passe de sombra).
static func draws(root: Node) -> int:
	var d: int = 0
	if root == null:
		return 0
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var surfaces: int = 0
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			surfaces = (gi as MeshInstance3D).mesh.get_surface_count()
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null \
				and (gi as MultiMeshInstance3D).multimesh.mesh != null:
			surfaces = (gi as MultiMeshInstance3D).multimesh.mesh.get_surface_count()
		var shadow: bool = gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d += surfaces * (2 if shadow else 1)
	return d


static func sum(tris: Array[Dictionary]) -> Vector3:
	var s: Vector3 = Vector3.ZERO
	for t: Dictionary in tris:
		s += (t["a"] as Vector3) + (t["b"] as Vector3) + (t["c"] as Vector3)
	return s


static func max_y(t: Dictionary) -> float:
	return maxf(maxf((t["a"] as Vector3).y, (t["b"] as Vector3).y), (t["c"] as Vector3).y)


static func center(t: Dictionary) -> Vector3:
	return ((t["a"] as Vector3) + (t["b"] as Vector3) + (t["c"] as Vector3)) / 3.0


# --- bins XZ para raios ---------------------------------------------------------------------------

static func bins(tris: Array[Dictionary], size: float) -> Dictionary:
	var out: Dictionary = {}
	for i: int in tris.size():
		var a: Vector3 = tris[i]["a"]
		var b: Vector3 = tris[i]["b"]
		var c: Vector3 = tris[i]["c"]
		var lo: Vector2i = Vector2i(floori(minf(minf(a.x, b.x), c.x) / size), floori(minf(minf(a.z, b.z), c.z) / size))
		var hi: Vector2i = Vector2i(floori(maxf(maxf(a.x, b.x), c.x) / size), floori(maxf(maxf(a.z, b.z), c.z) / size))
		for bx: int in range(lo.x, hi.x + 1):
			for bz: int in range(lo.y, hi.y + 1):
				var k: Vector2i = Vector2i(bx, bz)
				if not out.has(k):
					out[k] = []
				(out[k] as Array).append(i)
	return out


## O segmento from -> to bate em algum triangulo (que sobe acima de from.y) dos bins.
static func segment_blocked(tris: Array[Dictionary], bin_map: Dictionary, size: float, from: Vector3, to: Vector3) -> bool:
	var a: Vector2i = Vector2i(floori(minf(from.x, to.x) / size), floori(minf(from.z, to.z) / size))
	var b: Vector2i = Vector2i(floori(maxf(from.x, to.x) / size), floori(maxf(from.z, to.z) / size))
	var seen: Dictionary = {}
	for bx: int in range(a.x, b.x + 1):
		for bz: int in range(a.y, b.y + 1):
			for i: Variant in bin_map.get(Vector2i(bx, bz), []):
				if seen.has(i):
					continue
				seen[i] = true
				var t: Dictionary = tris[int(i)]
				if max_y(t) <= from.y:
					continue
				if Geometry3D.segment_intersects_triangle(from, to, t["a"], t["b"], t["c"]) != null:
					return true
	return false


# --- cor / legibilidade -----------------------------------------------------------------------------

static var _images: Dictionary = {}


## Cor efetiva do triangulo (albedo x cor de vertice x textura no UV medio).
static func effective_color(t: Dictionary) -> Color:
	var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
	var c: Color = mat.albedo_color
	if mat.vertex_color_use_as_albedo and t.has("vc"):
		c *= t["vc"] as Color
	var tex: Texture2D = mat.albedo_texture
	if tex != null and t.has("uv"):
		var key: int = tex.get_instance_id()
		if not _images.has(key):
			var img: Image = tex.get_image()
			if img != null and img.is_compressed():
				img.decompress()
			_images[key] = img
		var img: Image = _images[key]
		if img != null and not img.is_empty():
			var uv: Vector2 = t["uv"]
			var px: Vector2i = Vector2i(
				clampi(int(fposmod(uv.x, 1.0) * img.get_width()), 0, img.get_width() - 1),
				clampi(int(fposmod(uv.y, 1.0) * img.get_height()), 0, img.get_height() - 1))
			c *= img.get_pixelv(px)
	return c


static func hue_gap(a: Color, b: Color) -> float:
	var g: float = absf(a.h - b.h)
	return minf(g, 1.0 - g)


## D-151: as pedras de vau/ponte usam o ShaderMaterial das rochas (fotos Poly Haven, triplanar).
const ROCK_SHADER_PATH: String = "res://src/core/rocha_textura.gdshader"


static func _is_rock_shader_material(mat: Variant) -> bool:
	return mat is ShaderMaterial and (mat as ShaderMaterial).shader != null \
		and (mat as ShaderMaterial).shader.resource_path == ROCK_SHADER_PATH


## Legibilidade do shader das rochas: sem emissao (nenhum EMISSION no codigo nem no .gdshaderinc),
## fosco (METALLIC = 0.0, ROUGHNESS escrito) e sem next_pass (D-002). A claridade e a saturacao do
## albedo ficam a cargo de test_rochas_textura_d151.gd (luma 0,15-0,42, p99 <= 0,60, sat <= 0,25),
## que mede o espelho em CPU das fotos; aqui nao ha albedo_color para ler.
static func _rock_shader_problem(mat: ShaderMaterial, what: String) -> String:
	var code: String = mat.shader.code
	var inc: String = "res://src/core/rocha_textura.gdshaderinc"
	if FileAccess.file_exists(inc):
		code += FileAccess.get_file_as_string(inc)
	if code.contains("EMISSION"):
		return "%s: o shader das rochas escreve EMISSION perto da area de jogo" % what
	if not code.contains("METALLIC = 0.0") or not code.contains("ROUGHNESS"):
		return "%s: o shader das rochas nao e fosco (METALLIC = 0.0 e ROUGHNESS)" % what
	if mat.next_pass != null:
		return "%s: o shader das rochas com next_pass (draw a mais, D-002)" % what
	return ""


## Problema de legibilidade de um triangulo de decoracao ("" = ok). Regras (D-101, D-019):
## material BaseMaterial3D (a regra le a cor); cor efetiva com luminancia <= max_luma e
## saturacao <= max_sat; cor saturada (s >= GRAY_SAT) longe do vermelho inimigo e do dano
## (matiz >= min_red_gap); emissao (se ligada) com energia <= max_emission e longe do vermelho.
static func readability_problem(t: Dictionary, what: String, max_luma: float, max_sat: float,
		min_red_gap: float, max_emission: float) -> String:
	if _is_rock_shader_material(t["mat"]):
		return _rock_shader_problem(t["mat"] as ShaderMaterial, what)
	if not (t["mat"] is BaseMaterial3D):
		return "%s: material %s nao e BaseMaterial3D nem o ShaderMaterial das rochas (a regra de legibilidade le albedo/emissao)" % [what, t["mat"]]
	var mat: BaseMaterial3D = t["mat"] as BaseMaterial3D
	var c: Color = effective_color(t)
	if c.get_luminance() > max_luma:
		return "%s: cor %s clara demais (luminancia %.2f > %.2f) perto da area de jogo" % [what, c.to_html(false), c.get_luminance(), max_luma]
	if c.s > max_sat:
		return "%s: cor %s saturada demais (%.2f > %.2f): fundo calmo" % [what, c.to_html(false), c.s, max_sat]
	if c.s >= GRAY_SAT and (hue_gap(c, Palette.TIME_INIMIGO) < min_red_gap or hue_gap(c, Palette.DANO) < min_red_gap):
		return "%s: cor %s com matiz perto do vermelho inimigo/dano" % [what, c.to_html(false)]
	if mat.emission_enabled and mat.emission_energy_multiplier > 0.0:
		if mat.emission_energy_multiplier > max_emission:
			return "%s: emissao %.2f > %.2f perto da area de jogo" % [what, mat.emission_energy_multiplier, max_emission]
		var e: Color = mat.emission
		if e.s >= GRAY_SAT and (hue_gap(e, Palette.TIME_INIMIGO) < min_red_gap or hue_gap(e, Palette.DANO) < min_red_gap):
			return "%s: emissao %s com matiz perto do vermelho inimigo/dano" % [what, e.to_html(false)]
	return ""


## Buffers das MultiMesh sob `root` (na ordem de find_children).
static func buffers(root: Node) -> Array:
	var out: Array = []
	if root == null:
		return out
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		out.append(mm.buffer if mm != null else PackedFloat32Array())
	return out


# --- D-129: orcamento por bloco (todos os blocos montados, so os ativos visiveis) ------------------

## Caixa (mundo) de uma GeometryInstance3D: MeshInstance3D pela malha; MultiMeshInstance3D pela uniao das
## caixas das instancias ate visible_instance_count (o servidor "dummy" do headless nao calcula a da MultiMesh).
static func world_aabb(gi: GeometryInstance3D) -> AABB:
	if gi is MeshInstance3D:
		var mi: MeshInstance3D = gi as MeshInstance3D
		return mi.global_transform * mi.mesh.get_aabb() if mi.mesh != null else AABB()
	var mmi: MultiMeshInstance3D = gi as MultiMeshInstance3D
	if mmi == null or mmi.multimesh == null or mmi.multimesh.mesh == null:
		return AABB()
	var mm: MultiMesh = mmi.multimesh
	var a: AABB = mm.mesh.get_aabb()
	var count: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	var out: AABB = AABB()
	for i: int in count:
		var b: AABB = (mmi.global_transform * mm_xform(mm, i)) * a
		out = b if i == 0 else out.merge(b)
	return out


## Caixa fora do frustum (os 8 cantos do lado de fora de um mesmo plano de Camera3D.get_frustum()).
static func outside_frustum(a: AABB, planes: Array[Plane]) -> bool:
	for pl: Plane in planes:
		var out: int = 0
		for k: int in 8:
			if pl.is_point_over(a.get_endpoint(k)):
				out += 1
		if out == 8:
			return true
	return false


## Draws estimados como draws() (superficies; sombra conta em dobro), so das GeometryInstance3D visiveis
## cuja caixa toca o frustum de `cam`: o que a placa desenha com o mundo montado em blocos (D-129).
static func draws_in_view(root: Node, cam: Camera3D) -> int:
	var d: int = 0
	if root == null or cam == null:
		return 0
	var planes: Array[Plane] = cam.get_frustum()
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var surfaces: int = 0
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			surfaces = (gi as MeshInstance3D).mesh.get_surface_count()
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null \
				and (gi as MultiMeshInstance3D).multimesh.mesh != null:
			surfaces = (gi as MultiMeshInstance3D).multimesh.mesh.get_surface_count()
		if surfaces == 0 or outside_frustum(world_aabb(gi), planes):
			continue
		var shadow: bool = gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d += surfaces * (2 if shadow else 1)
	return d


## Pares (bloco, modelo) com instancias montadas sob `root` (visiveis ou nao), pelo bloco da origem de cada
## instancia: teto de MultiMeshInstance3D de uma camada montada por blocos (uma por modelo em cada bloco).
static func chunk_model_pairs(root: Node, bounds: Rect2, chunk_size: float) -> int:
	var pairs: Dictionary = {}
	if root == null or chunk_size <= 0.0:
		return 0
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh == null:
			continue
		var mm: MultiMesh = mmi.multimesh
		var id: String = model_of(mmi)
		for i: int in mm.instance_count:
			var o: Vector3 = (mmi.global_transform * mm_xform(mm, i)).origin
			var c: Vector2i = Vector2i(floori((o.x - bounds.position.x) / chunk_size), floori((o.z - bounds.position.y) / chunk_size))
			pairs[[c, id]] = true
	return pairs.size()


## Numero de blocos (chunk_size) do mundo `bounds`.
static func chunk_count(bounds: Rect2, chunk_size: float) -> int:
	if chunk_size <= 0.0:
		return 0
	return maxi(roundi(bounds.size.x / chunk_size), 1) * maxi(roundi(bounds.size.y / chunk_size), 1)
