class_name PickupSet
extends Resource
## D-093: the Kiting collectibles (res://data/coletaveis_kiting.tres): the 6 items, the list
## of items lying on the map and the timings. Same numbers in every difficulty level.
## D-133: nothing lies on the map by itself: an enemy destroyed by the heroine drops one item
## where it died (drop_chance, per enemy type in drop_chance_by_type), at most max_items on the
## floor at once (D-127), each vanishing after lifetime_seconds (blinking in the last
## blink_seconds). Weapons only drop when already unlocked (D-127/D-116). Contract:
## tests/CONTRATO_coletaveis_kiting.md (section D-133).

const PATH: String = "res://data/coletaveis_kiting.tres"
## D-116: the default weapon (never needs to drop).
const DEFAULT_WEAPON_ID: String = "jato_agua"

@export var items: Array[PickupItem] = []
## D-093 field kept for old data: D-133 has no fixed points (always empty).
@export var spawns: Array[Dictionary] = []
## D-127/D-133: most items lying on the floor at once (the pool size).
@export var max_items: int = 5
## D-133: chance that an enemy destroyed by the heroine drops an item.
@export var drop_chance: float = 0.12
## D-133: enemy type (KitingRun.ENEMY_*) -> its own drop chance (missing type: drop_chance).
@export var drop_chance_by_type: Dictionary = {}
## D-133: share of the drops that are a weapon, when some unlocked weapon can drop.
@export var weapon_drop_share: float = 0.3
## D-133: seconds a dropped item lies on the floor before vanishing.
@export var lifetime_seconds: float = 20.0
## D-133: it blinks during its last blink_seconds.
@export var blink_seconds: float = 3.0
## Ground distance (m) heroine-item that collects it.
@export var pickup_radius: float = 1.2
## D-157: upgrades every boss destroyed by the heroine drops, always (no chance roll).
@export var boss_drop_count: int = 1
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


## D-133: drop chance of an enemy of type `enemy_type`.
func chance_for(enemy_type: String) -> float:
	return float(drop_chance_by_type.get(enemy_type, drop_chance))
