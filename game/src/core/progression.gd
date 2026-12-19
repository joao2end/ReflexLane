class_name Progression
extends Resource
## D-158 (phase 1): meta-progression data (res://data/progressao.tres): the permanent currency
## (Pearls) earned at the end of each match, its formula, the shop and the weapon slots.
## Contract: tests/CONTRATO_progressao_d158_f1.md.

const PATH: String = "res://data/progressao.tres"
const SUBMODE_SURVIVOR: String = "survivor"

@export var currency_name: String = "Pérolas"
## Per finished match, per phase won, per kill, per boss, per Survivor minute and win bonus.
@export var pearls_per_match: float = 5.0
@export var pearls_per_phase: float = 6.0
@export var pearls_per_kill: float = 0.5
@export var pearls_per_boss: float = 8.0
@export var pearls_per_survivor_minute: float = 8.0
@export var pearls_win_bonus: float = 15.0
## Multiplier per difficulty level (unknown or empty level = 1.0).
@export var level_mult: Dictionary = {"facil": 0.8, "medio": 1.0, "dificil": 1.3, "expert": 1.6}
## Survivor ignores level, phases and win (D-096).
@export var survivor_mult: float = 1.0
## Missions done that make the 2nd and the 3rd weapon slot available.
@export var slot_missions: Array[int] = [5, 15]
@export var shop: Array[ShopItemDef] = []
## D-158 phase 4: shop items that are not loadout pieces (the Seletor), shown apart.
@export var extras: Array[ShopItemDef] = []

static var _default: Progression


static func get_default() -> Progression:
	if _default == null:
		_default = load(PATH) as Progression
	return _default


func get_item(id: String) -> ShopItemDef:
	for it: ShopItemDef in shop:
		if it != null and it.id == id:
			return it
	for it: ShopItemDef in extras:
		if it != null and it.id == id:
			return it
	return null


## Pearls of a match. summary: {"submode", "level", "phases_won", "kills", "bosses", "seconds",
## "won"}; missing or negative numbers count as 0; never negative.
func pearls_for(summary: Dictionary) -> int:
	var kills: float = _num(summary, "kills")
	var bosses: float = _num(summary, "bosses")
	var total: float = pearls_per_match + pearls_per_kill * kills + pearls_per_boss * bosses
	if str(summary.get("submode", "")) == SUBMODE_SURVIVOR:
		total += pearls_per_survivor_minute * _num(summary, "seconds") / 60.0
		total *= survivor_mult
	else:
		total += pearls_per_phase * _num(summary, "phases_won")
		if summary.get("won", false) == true:
			total += pearls_win_bonus
		total *= float(level_mult.get(str(summary.get("level", "")), 1.0))
	return maxi(roundi(total), 0)


static func _num(d: Dictionary, key: String) -> float:
	var v: Variant = d.get(key, 0.0)
	if not (v is float or v is int):
		return 0.0
	return maxf(float(v), 0.0)
