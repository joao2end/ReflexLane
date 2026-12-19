extends "res://tests/_support/arsenal.gd"
## D-159: apoio dos testes da armadura vestida (pecas presas aos ossos da heroina, uma roupa por
## armadura do arsenal da D-116). Contrato: tests/CONTRATO_armadura_vestida_d159.md.
## Nao e teste (nao comeca com test_).

const OUTFITS_DATA: String = "res://data/armaduras_vestidas.tres"
const OUTFITS_SCRIPT: String = "res://src/core/armor_outfits.gd"
const PIECE_SCRIPT: String = "res://src/core/armor_piece.gd"
const HERO_OUTFIT_SCRIPT: String = "res://src/core/hero_outfit.gd"
const ASSETS_DIR: String = "res://assets/armaduras/"
const MANIFEST: String = "res://assets/armaduras/manifest.json"
const CREDITS: String = "res://assets/CREDITOS.md"
const BLENDER_SCRIPT_REL: String = "../art/blender/armaduras.py"
const HERO_MODEL: String = "res://assets/models/heroina.glb"

const META_ARMOR: String = "armadura"
const META_SLOT: String = "peca"
const META_BONE: String = "osso"
const DETAIL_NODE: String = "ArmorDetail"
const WEAPON_SLOT_NODE: String = "ArmaNaMao"
const MUZZLE_NODE: String = "Boca"

## Pecas possiveis e os ossos (do esqueleto da heroina, 65 ossos da Quaternius) em que cada uma
## pode ficar. Mao, dedos e pes ficam de fora (a mao segura a arma, D-120/D-130).
const SLOT_BONES: Dictionary = {
	"cabeca": ["Head", "neck_01"],
	"ombro_l": ["clavicle_l", "upperarm_l"],
	"ombro_r": ["clavicle_r", "upperarm_r"],
	"peito": ["spine_02", "spine_03"],
	"braco_l": ["lowerarm_l"],
	"braco_r": ["lowerarm_r"],
	"coxa_l": ["thigh_l"],
	"coxa_r": ["thigh_r"],
	"perna_l": ["calf_l"],
	"perna_r": ["calf_r"],
	"cintura": ["pelvis", "spine_01"],
	"capa": ["spine_03", "spine_02", "neck_01"],
}
## Pares que entram juntos (os dois lados ou nenhum). Ombreira pode ser de um lado so (Vento).
const PAIRS: Array = [["braco_l", "braco_r"], ["perna_l", "perna_r"], ["coxa_l", "coxa_r"]]
## Vistas de cima (camera do jogo): toda roupa tem pelo menos uma destas.
const TOP_SLOTS: PackedStringArray = ["cabeca", "ombro_l", "ombro_r", "capa"]
const MIN_PIECES: int = 5

## Orcamento (D-002, D-159).
const MAX_SET_TRIS: int = 3000
const MAX_SET_SURFACES: int = 9
const MAX_ARMOR_SURFACES_VISIBLE: int = 10
const MAX_SET_MATERIALS: int = 3
const MAX_HERO_TRIS: int = 20000

## Geometria por peca (m, no mundo, heroina parada): centro da caixa ate o osso e maior lado.
const DEFAULT_BONE_DIST: float = 0.30
const BONE_DIST: Dictionary = {"peito": 0.35, "capa": 0.60}
const DEFAULT_MAX_SIDE: float = 0.55
const MAX_SIDE: Dictionary = {"peito": 0.60, "capa": 1.20, "cabeca": 0.50}
const MIN_SIDE: float = 0.04
## Topo da roupa abaixo da barra de vida (Player.BAR_HEIGHT = 2.15) e largura vista de cima.
const MAX_TOP: float = 2.10
const MAX_FOOTPRINT: float = 1.0
## Emblema do cinto (o antigo ArmorDetail): pequeno e perto da cintura.
const DETAIL_MAX_SIDE: float = 0.15
const DETAIL_BONES: PackedStringArray = ["pelvis", "spine_01"]
const DETAIL_BONE_DIST: float = 0.35

## Silhuetas distintas: diferenca minima numa medida da caixa da roupa (m) ou nas pecas.
const SIL_MIN_DIFF: float = 0.06
const SLOT_MIN_DIFF: int = 2
## Cores: distancia RGB minima entre as cores medias de duas roupas; teto de saturacao/valor.
const COLOR_MIN_DIST: float = 0.12
const MAX_SATURATION: float = 0.65
const MAX_VALUE: float = 0.85
const MIN_ROUGHNESS: float = 0.3

## Seguir o osso: desvio maximo da peca em relacao ao osso entre dois quadros da animacao.
const FOLLOW_POS_EPS: float = 0.003
const FOLLOW_BASIS_EPS: float = 0.01
const BONE_MOVED_MIN: float = 0.005
const MUZZLE_MARGIN: float = 0.03


# --- dados -----------------------------------------------------------------------------

func outfits() -> Resource:
	need_script(OUTFITS_SCRIPT)
	need_script(PIECE_SCRIPT)
	if not ResourceLoader.exists(OUTFITS_DATA):
		fail_test("contrato D-159: falta o recurso %s" % OUTFITS_DATA)
		return null
	var r: Resource = load(OUTFITS_DATA)
	if r == null:
		fail_test("contrato D-159: %s nao carregou" % OUTFITS_DATA)
		return null
	if not need_prop(r, "outfits") or not need_method(r, "pieces_of"):
		return null
	return r


## As pecas (ArmorPiece) da roupa da armadura `armor_id`, conferindo os campos.
func piece_defs(armor_id: String) -> Array:
	var r: Resource = outfits()
	if r == null:
		return []
	var out: Array = r.call(&"pieces_of", armor_id) as Array
	if out == null or out.is_empty():
		fail_test("contrato D-159: %s sem pecas para '%s'" % [OUTFITS_DATA, armor_id])
		return []
	for v: Variant in out:
		var d: Resource = v as Resource
		for prop: String in ["id", "slot", "bone", "scene", "offset", "rotation_deg", "piece_scale", "skinned"]:
			if not need_prop(d, prop):
				return []
	return out


# --- heroina e roupa --------------------------------------------------------------------

## A roupa (HeroOutfit) de quem tem get_outfit() (Player ou a montagem).
func outfit_of(owner: Object) -> Object:
	need_script(HERO_OUTFIT_SCRIPT)
	if not need_method(owner, "get_outfit"):
		return null
	var o: Object = owner.call(&"get_outfit") as Object
	if o == null:
		fail_test("contrato D-159: get_outfit() devolveu null")
		return null
	for meth: String in ["show_armor", "get_armor_id", "pieces", "visible_pieces"]:
		if not need_method(o, meth):
			return null
	return o


func nodes(v: Variant) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if v is Array:
		for x: Variant in (v as Array):
			var n: Node3D = x as Node3D
			if n != null:
				out.append(n)
	return out


func skeleton_of(n: Node) -> Skeleton3D:
	var s: Skeleton3D = n.find_child("Skeleton3D", true, false) as Skeleton3D
	if s == null:
		var all: Array[Node] = n.find_children("*", "Skeleton3D", true, false)
		s = all[0] as Skeleton3D if not all.is_empty() else null
	return s


## O Skeleton3D acima de uma peca (null se ela nao estiver presa a um esqueleto).
func skeleton_above(n: Node) -> Skeleton3D:
	var p: Node = n.get_parent()
	while p != null:
		if p is Skeleton3D:
			return p as Skeleton3D
		p = p.get_parent()
	return null


func attachment_above(n: Node) -> BoneAttachment3D:
	var p: Node = n.get_parent()
	while p != null and not (p is Skeleton3D):
		if p is BoneAttachment3D:
			return p as BoneAttachment3D
		p = p.get_parent()
	return null


static func meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		out.append(c as MeshInstance3D)
	return out


static func tris(n: Node) -> int:
	var t: int = 0
	for mi: MeshInstance3D in meshes(n):
		if mi.mesh != null:
			t += mi.mesh.get_faces().size() / 3
	return t


static func surfaces(n: Node) -> int:
	var s: int = 0
	for mi: MeshInstance3D in meshes(n):
		if mi.mesh != null:
			s += mi.mesh.get_surface_count()
	return s


static func materials(n: Node) -> Array[Material]:
	var out: Array[Material] = []
	for mi: MeshInstance3D in meshes(n):
		if mi.mesh == null:
			continue
		for k: int in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(k)
			if m != null and not out.has(m):
				out.append(m)
	return out


## Caixa no mundo das malhas visiveis sob `n`.
static func world_aabb(n: Node) -> AABB:
	var have: bool = false
	var box: AABB = AABB()
	for mi: MeshInstance3D in meshes(n):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if not have else box.merge(b)
		have = true
	return box


## Caixa das pecas no espaco do esqueleto (corrigida pela escala do esqueleto, em metros).
static func skeleton_space_aabb(skel: Skeleton3D, pieces: Array[Node3D]) -> AABB:
	var inv: Transform3D = skel.global_transform.affine_inverse()
	var sc: Vector3 = skel.global_transform.basis.get_scale()
	var have: bool = false
	var box: AABB = AABB()
	for pc: Node3D in pieces:
		for mi: MeshInstance3D in meshes(pc):
			if mi.mesh == null:
				continue
			var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
			b = AABB(b.position * sc, b.size * sc)
			box = b if not have else box.merge(b)
			have = true
	return box


## Transform global do osso `bone` do esqueleto.
static func bone_global(skel: Skeleton3D, bone: String) -> Transform3D:
	var i: int = skel.find_bone(bone)
	if i < 0:
		return Transform3D()
	return skel.global_transform * skel.get_bone_global_pose(i)


static func slots_of(pieces: Array[Node3D]) -> PackedStringArray:
	var out: PackedStringArray = []
	for pc: Node3D in pieces:
		var s: String = str(pc.get_meta(META_SLOT, ""))
		if not out.has(s):
			out.append(s)
	out.sort()
	return out


static func slot_diff(a: PackedStringArray, b: PackedStringArray) -> int:
	var n: int = 0
	for s: String in a:
		if not b.has(s):
			n += 1
	for s: String in b:
		if not a.has(s):
			n += 1
	return n


## Cor media (sRGB) de um material: albedo_color x media da textura de albedo (se houver).
static func material_mean(mat: BaseMaterial3D) -> Color:
	var tint: Color = mat.albedo_color
	var tex: Texture2D = mat.albedo_texture
	if tex == null:
		return Color(tint.r, tint.g, tint.b)
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return Color(tint.r, tint.g, tint.b)
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(8, 8, Image.INTERPOLATE_BILINEAR)
	var sum: Vector3 = Vector3.ZERO
	var n: float = 0.0
	for j: int in 8:
		for i: int in 8:
			var c: Color = img.get_pixel(i, j)
			if c.a < 0.5:
				continue
			sum += Vector3(c.r, c.g, c.b)
			n += 1.0
	if n <= 0.0:
		return Color(tint.r, tint.g, tint.b)
	sum /= n
	return Color(sum.x * tint.r, sum.y * tint.g, sum.z * tint.b)


## Cor media da roupa: media das superficies das pecas, pesada pelos triangulos.
static func outfit_mean(pieces: Array[Node3D]) -> Color:
	var sum: Vector3 = Vector3.ZERO
	var w: float = 0.0
	for pc: Node3D in pieces:
		for mi: MeshInstance3D in meshes(pc):
			if mi.mesh == null:
				continue
			for k: int in mi.mesh.get_surface_count():
				var bm: BaseMaterial3D = mi.get_active_material(k) as BaseMaterial3D
				if bm == null:
					continue
				var arr: Array = mi.mesh.surface_get_arrays(k)
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] as PackedInt32Array if arr.size() > Mesh.ARRAY_INDEX else PackedInt32Array()
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
				var t: float = float(idx.size() / 3) if not idx.is_empty() else float(verts.size() / 3)
				var c: Color = material_mean(bm)
				sum += Vector3(c.r, c.g, c.b) * t
				w += t
	if w <= 0.0:
		return Color(0, 0, 0)
	sum /= w
	return Color(sum.x, sum.y, sum.z)


static func rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## Ponto da boca (D-126) da arma visivel na mao da heroina (null sem arma).
func muzzle_of(p: Node3D) -> Node3D:
	var slot: Node3D = p.find_child(WEAPON_SLOT_NODE, true, false) as Node3D
	if slot == null:
		return null
	for c: Node in slot.get_children():
		var n: Node3D = c as Node3D
		if n != null and n.visible:
			return n.get_node_or_null(MUZZLE_NODE) as Node3D
	return null


## Troca a armadura de uma heroina viva pelo arsenal (D-116 set_armor).
func wear(p: Node3D, armor_id: String) -> void:
	var r: Resource = armor(armor_id)
	if r != null:
		p.call(&"set_armor", r)
