class_name ArmorOutfits
extends Resource
## D-159: the outfit (pieces worn on the heroine's bones) of each armor of the arsenal (D-116).
## Data: res://data/armaduras_vestidas.tres, written by art/blender/armaduras.py with the pieces.
## Contract: tests/CONTRATO_armadura_vestida_d159.md.

const PATH: String = "res://data/armaduras_vestidas.tres"

## Armor id -> Array of ArmorPiece.
@export var outfits: Dictionary = {}
## The belt emblem (the D-116 ArmorDetail in the armor colour): bone and position in the skeleton
## rest space (front of the belts).
@export var emblem_bone: String = "pelvis"
@export var emblem_position: Vector3 = Vector3.ZERO
## Emblem: radius and thickness (m), sides and roughness (matte, D-125 style A).
@export var emblem_radius: float = 0.03
@export var emblem_thickness: float = 0.012
@export var emblem_sides: int = 6
@export var emblem_roughness: float = 0.8

static var _default: ArmorOutfits


static func get_default() -> ArmorOutfits:
	if _default == null:
		_default = load(PATH) as ArmorOutfits
	return _default


## The pieces (ArmorPiece) of the outfit of `armor_id` (empty for an unknown id).
func pieces_of(armor_id: String) -> Array:
	return outfits.get(armor_id, []) as Array
