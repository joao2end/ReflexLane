class_name HeldWeapon
extends RefCounted
## D-120: the heroine holds the 3D model of the equipped weapon. A BoneAttachment3D on the
## hand bone (ItemModels.hand_bone, "hand_r") of her Skeleton3D carries the node "ArmaNaMao"
## (meta "arma" = equipped weapon id) with one child per weapon model of the mapping
## (res://data/modelos_itens.tres), instanced once here (pool, D-002). show_weapon() only
## toggles visibility and the meta: no node is created, freed or moved when swapping.
## Contract: tests/CONTRATO_modelos_d120.md.

const SLOT_NODE: String = "ArmaNaMao"
const ATTACH_NODE: String = "MaoDireita"
const META_WEAPON: StringName = &"arma"
## D-126: child of every pooled model at its entry's "muzzle" (tests/CONTRATO_projetil_arma_d126.md).
const MUZZLE_NODE: String = "Boca"

var slot: Node3D
## Weapon id -> pooled model (ids sharing a scene share the model).
var _by_id: Dictionary = {}
var _shown: Node3D = null
## D-130: weapon id -> attack pose ("esticar" / "apontar", ItemModels.POSE_*).
var _pose_by_id: Dictionary = {}


## Builds the pool under the Skeleton3D found in `model` (null when there is no skeleton or
## bone, e.g. a test double). `initial_id` starts visible.
static func attach(model: Node3D, initial_id: String) -> HeldWeapon:
	var data: ItemModels = ItemModels.load_default()
	if model == null or data == null:
		return null
	var skel: Skeleton3D = model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		var found: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
		skel = found[0] as Skeleton3D if not found.is_empty() else null
	if skel == null or skel.find_bone(data.hand_bone) < 0:
		return null
	var hw: HeldWeapon = HeldWeapon.new()
	var att: BoneAttachment3D = BoneAttachment3D.new()
	att.name = ATTACH_NODE
	att.bone_name = data.hand_bone
	skel.add_child(att)
	hw.slot = Node3D.new()
	hw.slot.name = SLOT_NODE
	att.add_child(hw.slot)
	var by_scene: Dictionary = {}
	for id: Variant in data.weapons:
		var entry: Dictionary = data.get_weapon(str(id))
		var key: String = str(entry.get(ItemModels.KEY_SCENE, ""))
		var n: Node3D = by_scene.get(key, null) as Node3D
		if n == null:
			n = ItemModels.instance(entry)
			if n == null:
				continue
			n.name = str(id)
			# D-130: the entry's grip lands on the palm; "offset" stays a fine adjustment.
			var grip: Vector3 = entry.get(ItemModels.KEY_GRIP, Vector3.ZERO) as Vector3
			n.position = data.palm - n.basis * grip + (entry.get(ItemModels.KEY_OFFSET, Vector3.ZERO) as Vector3)
			n.set_meta(META_WEAPON, str(id))
			n.visible = false
			for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# D-126: the tip the basic attack leaves from (follows the hand bone and the clip).
			var boca: Node3D = Node3D.new()
			boca.name = MUZZLE_NODE
			boca.position = entry.get(ItemModels.KEY_MUZZLE, Vector3.ZERO) as Vector3
			n.add_child(boca)
			hw.slot.add_child(n)
			by_scene[key] = n
		hw._by_id[str(id)] = n
		hw._pose_by_id[str(id)] = str(entry.get(ItemModels.KEY_ATTACK_POSE, ItemModels.POSE_AIM))
	hw.show_weapon(initial_id)
	return hw


## D-126: the "Boca" node of weapon `id`'s model (null when the weapon has no model).
func muzzle_of(id: String) -> Node3D:
	var n: Node3D = _by_id.get(id, null) as Node3D
	return n.get_node_or_null(MUZZLE_NODE) as Node3D if n != null else null


## D-130: attack pose of weapon `id` (ItemModels.POSE_STRETCH or POSE_AIM).
func pose_of(id: String) -> String:
	return str(_pose_by_id.get(id, ItemModels.POSE_AIM))


## Shows the model of weapon `id` (hides the others) and sets the slot meta.
func show_weapon(id: String) -> void:
	slot.set_meta(META_WEAPON, id)
	var n: Node3D = _by_id.get(id, null) as Node3D
	if _shown != null and _shown != n:
		_shown.visible = false
	if n != null:
		# Shared model (padrao = jato_agua): its meta follows the id shown.
		n.set_meta(META_WEAPON, id)
		n.visible = true
	_shown = n
