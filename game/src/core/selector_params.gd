class_name SelectorParams
extends Resource
## D-158 phase 4: the Seletor (res://data/seletor.tres): the categories the player can take out of
## the level-up card draw (bought weapons, tomes and, from phase 3 on, items), the least options
## that stay on in each one, and where the options of each category come from. The on/off state
## lives in ProgressStore ("selector_off", keys "category:id"). Contract:
## tests/CONTRATO_progressao_d158_f4.md, "Dados".
##
## Phase 3 hook: items need only (a) ids in the "item" category (source "dados" + "ids", or a new
## source here) and (b) the item draw asking KitingLeveling.is_card_allowed with kind "item".

const PATH: String = "res://data/seletor.tres"
const CAT_WEAPON: String = "arma"
const CAT_TOME: String = "tomo"
const CAT_ITEM: String = "item"
## Where the options of a category come from.
const SOURCE_WEAPONS: String = "armas"
const SOURCE_TOMES: String = "tomos"
const SOURCE_DATA: String = "dados"
## D-158 phase 3: the passive items bought in the shop (like the weapons: the ones free from the
## start are always in the draw), data order of res://data/itens_partida.tres.
const SOURCE_ITEMS: String = "itens"

## {id, name, min_enabled, source} (+ "ids" for source "dados"), screen order.
@export var categories: Array[Dictionary] = []

static var _default: SelectorParams


static func get_default() -> SelectorParams:
	if _default == null:
		_default = load(PATH) as SelectorParams
	return _default


func category_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for c: Dictionary in categories:
		out.append(str(c.get("id", "")))
	return out


func has_category(cat: String) -> bool:
	return not _category(cat).is_empty()


func category_name(cat: String) -> String:
	return str(_category(cat).get("name", ""))


func min_enabled(cat: String) -> int:
	return maxi(int(_category(cat).get("min_enabled", 0)), 0)


## Selectable ids of `cat`: "armas" = weapons bought in the shop (the default weapon never),
## "tomos" = LevelingParams.tome_ids(), "dados" = the category's own "ids". `store` is a ProgressStore
## (null = no weapon bought).
func option_ids(cat: String, store: Object) -> PackedStringArray:
	var c: Dictionary = _category(cat)
	var out: PackedStringArray = PackedStringArray()
	match str(c.get("source", "")):
		SOURCE_WEAPONS:
			if store != null and store.has_method(&"unlocked_weapons"):
				var def: String = Arsenal.get_default().default_weapon
				for id: Variant in store.call(&"unlocked_weapons") as Array:
					if str(id) != def:
						out.append(str(id))
		SOURCE_TOMES:
			var lp: LevelingParams = LevelingParams.get_default()
			if lp != null:
				out = lp.tome_ids()
		SOURCE_ITEMS:
			if store != null and store.has_method(&"owned_items"):
				var owned: Array = store.call(&"owned_items") as Array
				var loot: LootParams = LootParams.get_default()
				for id: String in (loot.item_ids() if loot != null else PackedStringArray()):
					if owned.has(id):
						out.append(id)
		SOURCE_DATA:
			for id: Variant in c.get("ids", []) as Array:
				if not out.has(str(id)):
					out.append(str(id))
	return out


## Name of an option on screen (weapon: the arsenal name; tome: its PickupItem name; else the id).
func option_name(cat: String, id: String) -> String:
	match str(_category(cat).get("source", "")):
		SOURCE_WEAPONS:
			var n: String = Arsenal.get_default().item_name(id)
			return n if n != "" else id
		SOURCE_TOMES:
			var lp: LevelingParams = LevelingParams.get_default()
			var t: PickupItem = lp.get_tome(id) if lp != null else null
			return t.name if t != null and t.name != "" else id
		SOURCE_ITEMS:
			var loot: LootParams = LootParams.get_default()
			var it: PassiveItemDef = loot.get_item(id) if loot != null else null
			return it.name if it != null and it.name != "" else id
	return id


func key(cat: String, id: String) -> String:
	return "%s:%s" % [cat, id]


## Category of a level-up card kind ("arma", "tomo", "item"); "" = never filtered (cura,
## melhoria_arma, unknown).
func card_category(kind: String) -> String:
	return kind if has_category(kind) else ""


func _category(cat: String) -> Dictionary:
	for c: Dictionary in categories:
		if str(c.get("id", "")) == cat:
			return c
	return {}
