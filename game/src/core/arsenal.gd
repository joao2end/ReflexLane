class_name Arsenal
extends Resource
## D-116: the Kiting kit = 1 armor + up to 2 weapons, unlocked by missions saved between matches
## (res://data/arsenal.tres). Contract: tests/CONTRATO_arsenal_d116.md.

const PATH: String = "res://data/arsenal.tres"
## Mission counters: summed over matches / best value kept.
## D-158: bosses beaten and matches won per level, armor and weapon are sums too.
const SUM_STATS: PackedStringArray = ["kills", "near_misses", "e_blocks", "flawless_phases", "bosses",
	"won_facil", "won_medio", "won_dificil", "won_expert",
	"won_armor_traje_mare", "won_armor_armadura_vento", "won_armor_armadura_pedra", "won_armor_armadura_relampago",
	"won_weapon_jato_agua", "won_weapon_arco_longo", "won_weapon_besta_rapida", "won_weapon_canhao_mare",
	"won_weapon_disco_bumerangue", "won_weapon_orbe_ricochete", "won_weapon_lanca_geada"]
const MAX_STATS: PackedStringArray = ["phase_won_any", "phase_won_misto", "phase_won_range", "phase_won_melee",
	"survivor_seconds"]

@export var weapons: Array[WeaponDef] = []
@export var armors: Array[ArmorDef] = []
@export var missions: Array[MissionDef] = []
@export var default_armor: String = "traje_mare"
@export var default_weapon: String = "jato_agua"
## D-158: up to 3 weapon slots (the 2nd and 3rd bought in the shop).
@export var max_weapons: int = 3
## A monster shot that ends without hitting/being blocked and passed this close (m, ground,
## centre to centre) is a near miss.
@export var near_miss_distance: float = 1.0
## Seconds a mission toast stays on screen.
@export var toast_seconds: float = 4.0

static var _default: Arsenal


static func get_default() -> Arsenal:
	if _default == null:
		_default = load(PATH) as Arsenal
	return _default


static func is_stat(key: String) -> bool:
	return SUM_STATS.has(key) or MAX_STATS.has(key)


static func is_max_stat(key: String) -> bool:
	return MAX_STATS.has(key)


func get_weapon(id: String) -> WeaponDef:
	for w: WeaponDef in weapons:
		if w != null and w.id == id:
			return w
	return null


func get_armor(id: String) -> ArmorDef:
	for a: ArmorDef in armors:
		if a != null and a.id == id:
			return a
	return null


func get_mission(id: String) -> MissionDef:
	for m: MissionDef in missions:
		if m != null and m.id == id:
			return m
	return null


## The mission that rewards `item_id` with a weapon or armor (null for the defaults).
func mission_unlocking(item_id: String) -> MissionDef:
	for m: MissionDef in missions:
		if m != null and m.reward == item_id and (m.reward_kind == MissionDef.KIND_WEAPON or m.reward_kind == MissionDef.KIND_ARMOR):
			return m
	return null


## Display name of a weapon or armor id ("" if unknown).
func item_name(item_id: String) -> String:
	var w: WeaponDef = get_weapon(item_id)
	if w != null:
		return w.name
	var a: ArmorDef = get_armor(item_id)
	return a.name if a != null else ""
