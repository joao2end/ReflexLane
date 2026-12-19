class_name HeroOutfit
extends RefCounted
## D-159: the heroine wears the equipped armor. The pieces of the 4 outfits
## (res://data/armaduras_vestidas.tres) are instanced once (pool, D-002) under BoneAttachment3D
## nodes ("Armadura_<bone>", one per bone, children of her Skeleton3D); show_armor() only toggles
## visibility, so swapping the armor creates, frees or moves no node. Every piece node carries the
## metas "armadura", "peca" and "osso". The belt emblem "ArmorDetail" (D-116: the armor colour on
## her) sits on the front of the belt and is repainted with paint_emblem().
## Contract: tests/CONTRATO_armadura_vestida_d159.md.

const ATTACH_PREFIX: String = "Armadura_"
const DETAIL_NODE: String = "ArmorDetail"
const META_ARMOR: StringName = &"armadura"
const META_SLOT: StringName = &"peca"
const META_BONE: StringName = &"osso"
const META_SKINNED: StringName = &"skinned"

var skeleton: Skeleton3D
## The emblem (ArmorDetail node) and its mesh.
var emblem: Node3D
var _emblem_mesh: MeshInstance3D
var _emblem_mat: StandardMaterial3D
## Armor id -> Array of piece nodes (the same objects always).
var _pieces: Dictionary = {}
var _all: Array[Node3D] = []
var _armor_id: String = ""


## Builds the pool of the 4 outfits on the Skeleton3D found in `model` and shows `armor_id`'s
## (null when there is no skeleton, e.g. a test double).
static func attach(model: Node3D, armor_id: String) -> HeroOutfit:
	var data: ArmorOutfits = ArmorOutfits.get_default()
	if model == null or data == null:
		return null
	var skel: Skeleton3D = model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		var found: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
		skel = found[0] as Skeleton3D if not found.is_empty() else null
	if skel == null:
		return null
	var o: HeroOutfit = HeroOutfit.new()
	o.skeleton = skel
	for id: Variant in data.outfits:
		var list: Array = []
		for v: Variant in data.pieces_of(str(id)):
			var def: ArmorPiece = v as ArmorPiece
			if def == null or def.scene == null:
				continue
			var bi: int = skel.find_bone(def.bone)
			if bi < 0:
				continue
			var n: Node3D = def.scene.instantiate() as Node3D
			if n == null:
				continue
			n.name = def.id
			n.transform = def.local_transform(skel.get_bone_global_rest(bi))
			n.set_meta(META_ARMOR, str(id))
			n.set_meta(META_SLOT, def.slot)
			n.set_meta(META_BONE, def.bone)
			n.set_meta(META_SKINNED, false)
			n.visible = false
			for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			o._attachment(def.bone).add_child(n)
			list.append(n)
			o._all.append(n)
		o._pieces[str(id)] = list
	o._build_emblem(data)
	o.show_armor(armor_id)
	return o


## Shows the pieces of `id` and hides the others (visibility only).
func show_armor(id: String) -> void:
	_armor_id = id
	for n: Node3D in _all:
		n.visible = str(n.get_meta(META_ARMOR, "")) == id


func get_armor_id() -> String:
	return _armor_id


## The piece nodes of `armor_id`'s outfit (the same objects always).
func pieces(armor_id: String) -> Array:
	return _pieces.get(armor_id, []) as Array


func visible_pieces() -> Array:
	return pieces(_armor_id)


## Every piece node of the 4 outfits.
func all_pieces() -> Array[Node3D]:
	return _all


## D-116: the emblem in the armor colour (matte).
func paint_emblem(color: Color) -> void:
	if _emblem_mat != null:
		_emblem_mat.albedo_color = color


func _attachment(bone: String) -> BoneAttachment3D:
	var nm: String = ATTACH_PREFIX + bone
	var att: BoneAttachment3D = skeleton.get_node_or_null(NodePath(nm)) as BoneAttachment3D
	if att == null:
		att = BoneAttachment3D.new()
		att.name = nm
		att.bone_name = bone
		skeleton.add_child(att)
	return att


## The belt emblem: a small matte medallion on the front of the belt, facing forward.
func _build_emblem(data: ArmorOutfits) -> void:
	var bi: int = skeleton.find_bone(data.emblem_bone)
	if bi < 0:
		return
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = data.emblem_radius
	disc.bottom_radius = data.emblem_radius
	disc.height = data.emblem_thickness
	disc.radial_segments = data.emblem_sides
	disc.rings = 1
	_emblem_mat = StandardMaterial3D.new()
	_emblem_mat.roughness = data.emblem_roughness
	disc.material = _emblem_mat
	emblem = Node3D.new()
	emblem.name = DETAIL_NODE
	# The disc's axis (Y) faces forward (+Z of the skeleton), a flat side up.
	var face: Basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI / float(data.emblem_sides))
	var rest: Transform3D = skeleton.get_bone_global_rest(bi)
	emblem.transform = rest.affine_inverse() * Transform3D(face, data.emblem_position)
	_emblem_mesh = MeshInstance3D.new()
	_emblem_mesh.name = "Emblema"
	_emblem_mesh.mesh = disc
	_emblem_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emblem.add_child(_emblem_mesh)
	_attachment(data.emblem_bone).add_child(emblem)
