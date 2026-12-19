class_name ArmorPiece
extends Resource
## D-159: one piece of an armor's outfit worn by the heroine (res://data/armaduras_vestidas.tres).
## The scene (res://assets/armaduras/<id>.glb, made by art/blender/armaduras.py) is modeled in the
## heroine's skeleton space in her rest pose; HeroOutfit puts it under a BoneAttachment3D of `bone`
## and undoes the bone's rest transform, so it sits where it was modeled and follows the bone.
## Contract: tests/CONTRATO_armadura_vestida_d159.md.

## Unique inside the outfit.
@export var id: String = ""
## cabeca, ombro_l/_r, peito, braco_l/_r, coxa_l/_r, perna_l/_r, cintura or capa.
@export var slot: String = ""
## Bone of the heroine's Skeleton3D that carries the piece.
@export var bone: String = ""
@export var scene: PackedScene
## Fine adjustment in the skeleton rest space (m, degrees, scale), applied before the bone.
@export var offset: Vector3 = Vector3.ZERO
@export var rotation_deg: Vector3 = Vector3.ZERO
@export var piece_scale: Vector3 = Vector3.ONE
## true = skinned on the heroine's skeleton; false = rigid under a BoneAttachment3D.
@export var skinned: bool = false


## Transform of the piece relative to its bone, given the bone's rest pose in the skeleton.
func local_transform(bone_rest: Transform3D) -> Transform3D:
	var r: Vector3 = rotation_deg * (PI / 180.0)
	var adjust: Transform3D = Transform3D(Basis.from_euler(r).scaled(piece_scale), offset)
	return bone_rest.affine_inverse() * adjust
