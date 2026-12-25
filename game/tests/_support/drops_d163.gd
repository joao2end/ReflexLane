extends RefCounted
## D-163: apoio dos testes do visual das quedas (nao e teste). Funcoes puras de geometria, cor,
## silhueta e material, usadas por tests/arte/test_drops_dados_d163.gd, tests/kiting/test_drops_visual_d163.gd
## e pela checagem renderizada tests/visual/drops_d163.gd. Contrato: tests/CONTRATO_visual_drops_d163.md.

const MODELS_DATA: String = "res://data/modelos_itens.tres"
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const PICKUPS_SCRIPT: String = "res://src/modes/kiting/kiting_pickups.gd"
const LEVELING_SCRIPT: String = "res://src/modes/kiting/kiting_leveling.gd"
const LOOT_SCRIPT: String = "res://src/modes/kiting/kiting_loot.gd"
const CREDITS: String = "res://assets/CREDITOS.md"
const SYMBOLS_DIR: String = "res://assets/simbolos/"
const PASSIVES_DIR: String = "res://assets/itens_partida/"
const ITEMS_DIR: String = "res://assets/itens/"

## Metas do visual de cada queda (no raiz do visual).
const META_KIND: StringName = &"drop_kind"
const META_ID: StringName = &"drop_id"
const META_MODEL: StringName = &"modelo"
const META_SYMBOL: StringName = &"simbolo"
const NODE_STAND: String = "Suporte"
const NODE_SYMBOL: String = "Simbolo"
const KINDS: PackedStringArray = ["arma", "melhoria", "item", "xp", "ouro"]

## Ids.
const WEAPONS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const DROP_WEAPONS: PackedStringArray = ["arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const UPGRADES: PackedStringArray = ["velocidade", "ataque", "recarga"]
const TOMES: PackedStringArray = ["velocidade", "ataque", "recarga", "dano", "vida", "coleta", "experiencia",
	"multiplicacao", "volume", "impeto", "sanguessuga", "couraca"]  # D-171: 12 tomos (5 novos)

## O que o objeto de cada melhoria representa (o caminho da cena contem uma das palavras, minusculas).
## velocidade = bota/pena/asa; ataque = lamina/pedra de amolar; recarga = ampulheta. Tomo = livro.
const UPGRADE_HINTS: Dictionary = {
	"velocidade": ["boot", "bota", "feather", "pena", "wing", "asa"],
	"ataque": ["whetstone", "amolar", "blade", "lamina", "sword", "espada", "dagger", "adaga"],
	"recarga": ["hourglass", "ampulheta"],
}
const TOME_HINTS: PackedStringArray = ["book", "livro", "tomo", "tome"]
const STAND_HINTS: PackedStringArray = ["pedestal", "suporte", "plinth", "base"]

## Tela de referencia: 1080 linhas (D-163). A camera do Kiting e ortografica (size = altura em metros).
const REF_HEIGHT: float = 1080.0
## Tamanho minimo do maior lado na tela (px em 1080p, o menor valor ao longo do giro).
const MIN_PX_WEAPON: float = 48.0
const MIN_PX_UPGRADE: float = 36.0
const MIN_PX_ITEM: float = 32.0
const MIN_PX_SYMBOL: float = 20.0
## Orbes e moedas: pequenos, bem menores que os itens.
const ORB_PX: Vector2 = Vector2(8.0, 22.0)
const COIN_PX: Vector2 = Vector2(10.0, 24.0)
const SMALL_VS_ITEM: float = 0.6

## Silhuetas: IoU (com o maior lado normalizado e alinhada pelo eixo principal) entre dois modelos.
const SIL_GRID: int = 32
const MAX_IOU_WEAPON: float = 0.75
const MAX_IOU_UPGRADE: float = 0.75
const MAX_IOU_SYMBOL_UPGRADE: float = 0.6
const MAX_IOU_SYMBOL_ITEM: float = 0.85

## Cores (paleta, sem neon): saturacao maxima e distancia RGB minima entre cores que precisam diferir.
const MAX_SAT: float = 0.70
const MIN_VAL: float = 0.40
const MIN_DIST_UPGRADE: float = 0.20
const MIN_DIST_TOME: float = 0.15
const MIN_DIST_ORB_COIN: float = 0.30
const COLOR_TOL: float = 0.10

## Brilho e anel nao engolem o modelo: forca do Halo (alfa x energia) quando ele cobre o modelo,
## energia do anel e raio externo do anel.
const MAX_HALO_OVER_MODEL: float = 0.15
const MAX_RING_ENERGY: float = 1.0
const MAX_RING_RADIUS: float = 0.75
## Materiais realistas (D-149..D-154): emissao no modelo/suporte no maximo isto.
const MAX_MODEL_EMISSION: float = 0.3

## Orcamentos (D-002).
const MAX_TRIS_WEAPON: int = 2500
const MAX_TRIS_UPGRADE: int = 2500
const MAX_TRIS_PASSIVE: int = 1500
const MAX_TRIS_TOME: int = 1200
const MAX_TRIS_STAND: int = 600
const MAX_SURF_MODEL: int = 4
const MAX_SURF_PASSIVE: int = 3
const MAX_SURF_STAND: int = 2
const MAX_TRIS_VISUAL: int = 3500
const MAX_SURF_VISUAL: int = 7
const MAX_TRIS_SMALL: int = 400
const MAX_SURF_SMALL: int = 2
const MAX_SURF_PICKUPS_FULL: int = 42

## Sem alocacao por quadro (mesma regex de tests/kiting/test_nevoa_guerra.gd).
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "refresh", "_refresh",
]
const FORBIDDEN: String = "\\.new\\(|\\.duplicate\\(|\\.instantiate\\(|(?<!pre)load\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.push_front\\(|\\.insert\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}|Image\\.create|\\.get_image\\(|\\.duplicate"


# === cor ==============================================================================

## Neon proibido (D-137): ciano/azul eletrico ou roxo/magenta saturado e claro.
static func is_neon(c: Color) -> bool:
	if c.a < 0.05:
		return false
	var h: float = c.h * 360.0
	if c.s < 0.45 or c.v < 0.55:
		return false
	return (h >= 165.0 and h <= 220.0) or (h >= 250.0 and h <= 330.0)


static func rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


static func hex(c: Color) -> String:
	return "#" + c.to_html(false)


## Cor "da paleta": sem neon, saturacao <= MAX_SAT, brilho >= MIN_VAL (legivel sobre o chao).
static func palette_problem(c: Color) -> String:
	if is_neon(c):
		return "neon (%s)" % hex(c)
	if c.s > MAX_SAT:
		return "saturacao %.2f > %.2f (%s)" % [c.s, MAX_SAT, hex(c)]
	if c.v < MIN_VAL:
		return "escura demais v=%.2f < %.2f (%s)" % [c.v, MIN_VAL, hex(c)]
	return ""


static func image_of(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var src: Image = tex.get_image()
	if src == null:
		return null
	var img: Image = src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Cor media dos pixels opacos (alfa >= 0,5) da imagem.
static func mean_opaque(img: Image) -> Color:
	var s: Vector3 = Vector3.ZERO
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a >= 0.5:
				s += Vector3(c.r, c.g, c.b)
				n += 1
	if n == 0:
		return Color(0, 0, 0, 0)
	s /= float(n)
	return Color(s.x, s.y, s.z)


## Mascara de alfa (>= 0,5) da imagem reamostrada para g x g.
static func alpha_mask(img: Image, g: int = SIL_GRID) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(g * g)
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y: int in g:
		for x: int in g:
			var px: int = clampi(int((float(x) + 0.5) / float(g) * float(w)), 0, w - 1)
			var py: int = clampi(int((float(y) + 0.5) / float(g) * float(h)), 0, h - 1)
			out[y * g + x] = 1 if img.get_pixel(px, py).a >= 0.5 else 0
	return out


static func opaque_fraction(img: Image) -> float:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a >= 0.5:
				n += 1
	return float(n) / float(maxi(img.get_width() * img.get_height(), 1))


# === malhas e materiais ===============================================================

## Malhas visiveis sob n (inclui n), com a transformacao relativa a `root` calculada sem a arvore.
## Devolve [[MeshInstance3D, Transform3D], ...].
static func meshes_rel(n: Node, root: Node, only_visible: bool = false) -> Array:
	var out: Array = []
	_collect_rel(n, _rel_xform(n, root), out, only_visible)
	return out


static func _rel_xform(n: Node, root: Node) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


static func _collect_rel(n: Node, xf: Transform3D, out: Array, only_visible: bool) -> void:
	if only_visible and n is Node3D and not (n as Node3D).visible:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append([n, xf])
	for c: Node in n.get_children():
		var cx: Transform3D = xf * (c as Node3D).transform if c is Node3D else xf
		_collect_rel(c, cx, out, only_visible)


## Malhas visiveis na arvore sob n (inclui n), com a transformacao global.
static func visible_meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree() and (n as MeshInstance3D).mesh != null:
		out.append(n as MeshInstance3D)
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh != null:
			out.append(mi)
	return out


static func tris_of(mis: Array) -> int:
	var t: int = 0
	for mi: Variant in mis:
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m != null:
			t += m.get_faces().size() / 3
	return t


static func surfaces_of(mis: Array) -> int:
	var s: int = 0
	for mi: Variant in mis:
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m != null:
			s += m.get_surface_count()
	return s


## Materiais efetivos de uma malha (override > surface override > material da malha).
static func materials_of(mi: MeshInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if mi.material_override != null:
		out.append(mi.material_override)
		return out
	if mi.mesh == null:
		return out
	for s: int in mi.mesh.get_surface_count():
		var m: Material = mi.get_surface_override_material(s)
		if m == null:
			m = mi.mesh.surface_get_material(s)
		if m != null:
			out.append(m)
	return out


static func emission_strength(mat: Material) -> float:
	if mat is BaseMaterial3D:
		var b: BaseMaterial3D = mat
		if not b.emission_enabled:
			return 0.0
		return b.emission_energy_multiplier * maxf(b.emission.r, maxf(b.emission.g, b.emission.b))
	return 0.0


## Problemas de "material realista" (D-149..D-154) nas malhas: sem unshaded, sem emissao forte,
## sem neon, e ao menos um material com textura de cor (ou ShaderMaterial).
static func realism_problems(what: String, mis: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var textured: bool = false
	var any: bool = false
	for mi: Variant in mis:
		for mat: Material in materials_of(mi as MeshInstance3D):
			any = true
			if mat is ShaderMaterial:
				textured = true
				continue
			if not (mat is BaseMaterial3D):
				continue
			var b: BaseMaterial3D = mat
			if b.albedo_texture != null:
				textured = true
			if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				out.append("%s: material sem luz (unshaded)" % what)
			if emission_strength(b) > MAX_MODEL_EMISSION:
				out.append("%s: emissao %.2f > %.2f (sem neon/brilho proprio no modelo)" % [what, emission_strength(b), MAX_MODEL_EMISSION])
			if b.albedo_texture == null and is_neon(b.albedo_color):
				out.append("%s: cor neon %s" % [what, hex(b.albedo_color)])
	if not any:
		out.append("%s: sem material" % what)
	elif not textured:
		out.append("%s: nenhum material com textura (albedo_texture) — materiais realistas da D-149..D-154" % what)
	return out


## Cena glb: [raiz instanciada, malhas relativas]. Quem chama libera a raiz.
static func load_scene(path: String) -> Node:
	if not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return null
	return ps.instantiate()


## Pontos (vertices dos triangulos) de malhas relativas [[mi, xf], ...].
static func points_of(rel: Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for e: Variant in rel:
		var pair: Array = e as Array
		var mi: MeshInstance3D = pair[0]
		var xf: Transform3D = pair[1]
		for v: Vector3 in mi.mesh.get_faces():
			out.append(xf * v)
	return out


static func aabb_of(pts: PackedVector3Array) -> AABB:
	if pts.is_empty():
		return AABB()
	var a: AABB = AABB(pts[0], Vector3.ZERO)
	for p: Vector3 in pts:
		a = a.expand(p)
	return a


## Pontos globais das malhas visiveis sob n.
static func global_points(n: Node) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for mi: MeshInstance3D in visible_meshes(n):
		var xf: Transform3D = mi.global_transform
		for v: Vector3 in mi.mesh.get_faces():
			out.append(xf * v)
	return out


# === projecao na camera do jogo ======================================================

## Camera do modo (a atual ou a primeira).
static func camera_of(mode: Node) -> Camera3D:
	var first: Camera3D = null
	for c: Node in mode.find_children("*", "Camera3D", true, false):
		var cam: Camera3D = c as Camera3D
		if first == null:
			first = cam
		if cam.current:
			return cam
	return first


## Pixels por metro em 1080p na camera (ortografica: size = altura vista em metros).
static func px_per_m(cam: Camera3D) -> float:
	if cam == null or cam.projection != Camera3D.PROJECTION_ORTHOGONAL or cam.size <= 0.0:
		return 0.0
	return REF_HEIGHT / cam.size


## Extensao (largura, altura) em px 1080p dos pontos globais vistos pela camera.
static func screen_extent(pts: PackedVector3Array, cam: Camera3D) -> Vector2:
	if pts.is_empty() or cam == null:
		return Vector2.ZERO
	var rx: Vector3 = cam.global_basis.x.normalized()
	var ry: Vector3 = cam.global_basis.y.normalized()
	var x0: float = INF
	var x1: float = -INF
	var y0: float = INF
	var y1: float = -INF
	for p: Vector3 in pts:
		var sx: float = p.dot(rx)
		var sy: float = p.dot(ry)
		x0 = minf(x0, sx)
		x1 = maxf(x1, sx)
		y0 = minf(y0, sy)
		y1 = maxf(y1, sy)
	var k: float = px_per_m(cam)
	return Vector2((x1 - x0) * k, (y1 - y0) * k)


## Triangulos 2D (no plano da camera) dos pontos globais (3 por triangulo).
static func project_cam(pts: PackedVector3Array, cam: Camera3D) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var rx: Vector3 = cam.global_basis.x.normalized()
	var ry: Vector3 = cam.global_basis.y.normalized()
	for p: Vector3 in pts:
		out.append(Vector2(p.dot(rx), -p.dot(ry)))
	return out


## Triangulos 2D da maior das 3 projecoes por eixo (a vista "deitada" do modelo).
static func project_largest_axis(pts: PackedVector3Array) -> PackedVector2Array:
	var a: AABB = aabb_of(pts)
	var areas: Array[float] = [a.size.y * a.size.z, a.size.x * a.size.z, a.size.x * a.size.y]
	var axis: int = 0
	for i: int in 3:
		if areas[i] > areas[axis]:
			axis = i
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector3 in pts:
		match axis:
			0:
				out.append(Vector2(p.z, p.y))
			1:
				out.append(Vector2(p.x, p.z))
			_:
				out.append(Vector2(p.x, p.y))
	return out


# === silhuetas =======================================================================

## Mascara g x g da silhueta dos triangulos 2D (3 pontos por triangulo), alinhada pelo eixo principal,
## centrada e com o maior lado normalizado (compara forma, nao tamanho nem giro).
static func silhouette(tri2d: PackedVector2Array, g: int = SIL_GRID) -> PackedByteArray:
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(g * g)
	if tri2d.size() < 3:
		return mask
	var c: Vector2 = Vector2.ZERO
	for p: Vector2 in tri2d:
		c += p
	c /= float(tri2d.size())
	var cxx: float = 0.0
	var cyy: float = 0.0
	var cxy: float = 0.0
	for p: Vector2 in tri2d:
		var d: Vector2 = p - c
		cxx += d.x * d.x
		cyy += d.y * d.y
		cxy += d.x * d.y
	var ang: float = 0.5 * atan2(2.0 * cxy, cxx - cyy)
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(tri2d.size())
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for i: int in tri2d.size():
		var q: Vector2 = (tri2d[i] - c).rotated(-ang)
		pts[i] = q
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	var span: float = maxf(hi.x - lo.x, hi.y - lo.y)
	if span <= 1e-6:
		return mask
	var s: float = float(g - 1) / span
	var off: Vector2 = (Vector2(float(g - 1), float(g - 1)) - (hi - lo) * s) * 0.5
	for i: int in range(0, pts.size() - 2, 3):
		var a: Vector2 = (pts[i] - lo) * s + off
		var b: Vector2 = (pts[i + 1] - lo) * s + off
		var d: Vector2 = (pts[i + 2] - lo) * s + off
		_fill_tri(mask, g, a, b, d)
	return mask


static func _edge(a: Vector2, b: Vector2, p: Vector2) -> float:
	return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)


static func _fill_tri(mask: PackedByteArray, g: int, a: Vector2, b: Vector2, c: Vector2) -> void:
	var x0: int = clampi(int(floor(minf(a.x, minf(b.x, c.x)))), 0, g - 1)
	var x1: int = clampi(int(ceil(maxf(a.x, maxf(b.x, c.x)))), 0, g - 1)
	var y0: int = clampi(int(floor(minf(a.y, minf(b.y, c.y)))), 0, g - 1)
	var y1: int = clampi(int(ceil(maxf(a.y, maxf(b.y, c.y)))), 0, g - 1)
	var area: float = _edge(a, b, c)
	if absf(area) < 1e-9:
		# triangulo degenerado: marca os vertices
		for p: Vector2 in [a, b, c]:
			mask[clampi(int(round(p.y)), 0, g - 1) * g + clampi(int(round(p.x)), 0, g - 1)] = 1
		return
	# Orientacao positiva; um ponto conta se fica a ate meia celula para fora de cada aresta
	# (pecas finas, como a haste de uma lanca, nao somem entre as celulas).
	if area < 0.0:
		var t: Vector2 = b
		b = c
		c = t
	var lab: float = maxf(a.distance_to(b), 1e-6)
	var lbc: float = maxf(b.distance_to(c), 1e-6)
	var lca: float = maxf(c.distance_to(a), 1e-6)
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var p: Vector2 = Vector2(float(x), float(y))
			if _edge(b, c, p) / lbc >= -0.5 and _edge(c, a, p) / lca >= -0.5 and _edge(a, b, p) / lab >= -0.5:
				mask[y * g + x] = 1


## IoU entre duas mascaras g x g; a maior entre as 4 versoes espelhadas de b (forma, nao lado).
static func iou(a: PackedByteArray, b: PackedByteArray, g: int = SIL_GRID) -> float:
	var best: float = 0.0
	for flip: int in 4:
		var inter: int = 0
		var uni: int = 0
		for y: int in g:
			for x: int in g:
				var bx: int = (g - 1 - x) if (flip & 1) != 0 else x
				var by: int = (g - 1 - y) if (flip & 2) != 0 else y
				var va: int = a[y * g + x]
				var vb: int = b[by * g + bx]
				if va == 1 and vb == 1:
					inter += 1
				if va == 1 or vb == 1:
					uni += 1
		if uni > 0:
			best = maxf(best, float(inter) / float(uni))
	return best


## Razao maior/menor lado da caixa alinhada pelo eixo principal dos pontos 2D (>= 1).
static func aspect(tri2d: PackedVector2Array) -> float:
	if tri2d.size() < 2:
		return 1.0
	var c: Vector2 = Vector2.ZERO
	for p: Vector2 in tri2d:
		c += p
	c /= float(tri2d.size())
	var cxx: float = 0.0
	var cyy: float = 0.0
	var cxy: float = 0.0
	for p: Vector2 in tri2d:
		var d: Vector2 = p - c
		cxx += d.x * d.x
		cyy += d.y * d.y
		cxy += d.x * d.y
	var ang: float = 0.5 * atan2(2.0 * cxy, cxx - cyy)
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for p: Vector2 in tri2d:
		var q: Vector2 = (p - c).rotated(-ang)
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	var s: Vector2 = hi - lo
	return maxf(s.x, s.y) / maxf(minf(s.x, s.y), 1e-4)


## Duas silhuetas sao "a mesma forma" quando a IoU normalizada passa de max_iou E as proporcoes
## (aspect) diferem menos que MIN_ASPECT_RATIO (um cajado 9:1 e uma lanca 18:1 sao formas diferentes).
const MIN_ASPECT_RATIO: float = 1.5


static func same_shape(mask_a: PackedByteArray, asp_a: float, mask_b: PackedByteArray, asp_b: float, max_iou: float) -> bool:
	var r: float = maxf(asp_a, asp_b) / maxf(minf(asp_a, asp_b), 1e-4)
	return iou(mask_a, mask_b) > max_iou and r < MIN_ASPECT_RATIO


static func filled(mask: PackedByteArray) -> int:
	var n: int = 0
	for v: int in mask:
		n += v
	return n


# === codigo (sem alocacao por quadro) ================================================

static func functions(source: String) -> Dictionary:
	var out: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("^(\\s*)(static\\s+)?func\\s+(\\w+)")
	var lines: PackedStringArray = source.split("\n")
	var i: int = 0
	while i < lines.size():
		var mt: RegExMatch = re.search(lines[i])
		if mt == null:
			i += 1
			continue
		var indent: int = mt.get_string(1).length()
		var fname: String = mt.get_string(3)
		var body: PackedStringArray = PackedStringArray()
		var j: int = i + 1
		while j < lines.size():
			var l: String = lines[j]
			var stripped: String = l.strip_edges()
			if stripped != "" and not stripped.begins_with("#"):
				var ind: int = l.length() - l.lstrip("\t ").length()
				if ind <= indent:
					break
			var hash_at: int = l.find("#")
			body.append(l.substr(0, hash_at) if hash_at >= 0 else l)
			j += 1
		out[fname] = "\n".join(body)
		i = j
	return out


static func per_frame(fname: String) -> bool:
	for p: String in PER_FRAME_PREFIXES:
		if fname.begins_with(p):
			return true
	return false
