class_name ShopItemDef
extends Resource
## D-158: one piece sold in the shop (res://data/progressao.tres): a weapon or armor (made
## available by its mission) or a weapon slot (made available by the number of missions done).
## Contract: tests/CONTRATO_progressao_d158_f1.md.

const KIND_WEAPON: String = "arma"
const KIND_ARMOR: String = "armadura"
const KIND_SLOT: String = "slot"
## D-158 phase 4: a resource (the Seletor), made available by the number of missions done.
const KIND_RESOURCE: String = "recurso"

@export var id: String = ""
@export var kind: String = KIND_WEAPON
## Shown in the shop for the slots; weapons and armors use the arsenal name.
@export var name: String = ""
## D-168: short effect text for the player (shop details and tooltip), with the numbers of this resource.
@export_multiline var description: String = ""
@export var price: int = 0
## Slots and resources: missions done that make the slot available (0 for weapons/armors).
@export var missions_required: int = 0
