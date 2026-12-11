class_name PickupSet
extends Resource
## D-093: the Kiting collectibles (res://data/coletaveis_kiting.tres): the 6 items, the fixed
## map points where they lie (outside the central clearing of the D-074 map) and the
## timings. Same numbers in every elo. Contract: tests/CONTRATO_coletaveis_kiting.md.

const PATH: String = "res://data/coletaveis_kiting.tres"

@export var items: Array[PickupItem] = []
## Fixed points: {"item": <id>, "x": float, "z": float}, in this order (KitingPickups index).
@export var spawns: Array[Dictionary] = []
## Seconds until a collected item comes back.
@export var respawn_seconds: float = 30.0
## Ground distance (m) heroine-item that collects it.
@export var pickup_radius: float = 1.2
## D-093: buffs last 20 s (picking one again renews it, never stacks).
@export var buff_seconds: float = 20.0
## HUD name of the weapon she starts with (no item).
@export var default_weapon_name: String = ""
## HUD icon text of the default weapon.
@export var default_weapon_icon: String = ""


static func get_default() -> PickupSet:
	return load(PATH) as PickupSet


## The item with this id, or null.
func get_item(item_id: String) -> PickupItem:
	for it: PickupItem in items:
		if it != null and it.id == item_id:
			return it
	return null
