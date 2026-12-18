class_name PickupSet
extends Resource
## D-093: the Kiting collectibles (res://data/coletaveis_kiting.tres): the 6 items, the list
## of items lying on the map and the timings. Same numbers in every difficulty level.
## D-115: no fixed points; the items lie scattered around the heroine (scatter_distance m from
## her, scatter_spacing m apart), come back around where she is now and are brought back
## near her when one lies farther than recall_distance. Contract: tests/CONTRATO_coletaveis_kiting.md,
## tests/CONTRATO_mundo_aberto.md.

const PATH: String = "res://data/coletaveis_kiting.tres"

@export var items: Array[PickupItem] = []
## Items on the map: {"item": <id>}, in this order (KitingPickups index).
@export var spawns: Array[Dictionary] = []
## Seconds until a collected item comes back.
@export var respawn_seconds: float = 30.0
## D-115: [near, far] ground distance (m) from the heroine where an item is laid down.
@export var scatter_distance: Vector2 = Vector2(6.0, 22.0)
## D-115: smallest distance (m) between two items lying on the map.
@export var scatter_spacing: float = 6.0
## D-115: an item lying farther than this (m) from her is laid down near her again.
@export var recall_distance: float = 48.0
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
