class_name LootParams
extends Resource
## D-158 phase 3 (Megabonk-style progression, mechanics only, D-013): passive items with rarity,
## the gold of the match and the chests (res://data/itens_partida.tres). Enemies destroyed by the
## heroine drop gold coins (gold_by_type; an elite x gold_elite_mult, a boss gold_boss), collected
## up close with a short magnet; a regular drops a passive item with item_drop_chance, an elite a
## free chest with elite_chest_chance and a boss a guaranteed free chest of boss_chest_min_rarity
## or better. chest_count paid chests lie around the map; each paid chest opened raises the price
## (chest_price). The rarity draw uses rarity_weights improved by luck (rarity_weights_for).
## Contract: tests/CONTRATO_progressao_d158_f3.md.

const PATH: String = "res://data/itens_partida.tres"
## The item stats (effects keys and stat_caps keys).
const STAT_DAMAGE: String = "dano"
const STAT_MOVE: String = "velocidade"
const STAT_ATTACK: String = "ataque"
const STAT_COOLDOWN: String = "recarga"
const STAT_HP: String = "vida"
const STAT_HEAL_ON_KILL: String = "cura_abate"
const STAT_PICKUP: String = "coleta"
const STAT_GOLD: String = "ouro"
const STAT_CRIT: String = "critico"
const STAT_CRIT_DAMAGE: String = "dano_critico"
const STAT_LUCK: String = "sorte"
const STAT_XP: String = "experiencia"
const STAT_SHIELD_LEVEL: String = "escudo_nivel"
const STAT_SHIELD_PHASE: String = "escudo_fase"
const STAT_BOUNCE: String = "ricochete"
const STAT_DODGE: String = "esquiva"
const STAT_SECOND_CHANCE: String = "segunda_chance"
const STAT_EXTRA_SHOT: String = "tiro_extra"
const RARITY_COMMON: String = "comum"

@export_group("Raridades")
## From the most common to the rarest.
@export var rarities: PackedStringArray = PackedStringArray(["comum", "incomum", "raro", "lendario"])
@export var rarity_names: Dictionary = {}
## Base draw weight per rarity (no luck).
@export var rarity_weights: Dictionary = {}
@export var rarity_colors: Dictionary = {}
@export_group("Itens")
@export var items: Array[PassiveItemDef] = []
## Stat -> cap of the summed bonus of every item.
@export var stat_caps: Dictionary = {}
@export var crit_mult_base: float = 1.5
## Damage of each item bounce when the weapon itself does not bounce (jump k: x mult^k).
@export var bounce_damage_mult: float = 0.6
## Reach (m) of an item bounce when the weapon itself does not bounce.
@export var bounce_radius: float = 4.0
@export var extra_shot_damage_mult: float = 0.5
@export var second_chance_seconds: float = 2.0
## Shield charges given by the items never go past this.
@export var item_shield_max: int = 3
@export_group("Ouro")
## Enemy type (KitingRun.ENEMY_*) -> gold of its coin.
@export var gold_by_type: Dictionary = {}
@export var gold_elite_mult: float = 3.0
@export var gold_boss: float = 10.0
@export var coin_pickup_radius: float = 0.9
@export var coin_magnet_radius: float = 3.0
@export var coin_magnet_speed: float = 12.0
## Coins lying on the floor at once (pool); a new one past it adds to the oldest.
@export var coin_max: int = 64
## The gold of the coins on the HUD (the coin icon) and of the coin fallback mesh.
@export var gold_color: Color = Color.WHITE
@export_group("Quedas")
## A regular killed by her drops a passive item with this chance.
@export var item_drop_chance: float = 0.02
@export var item_pickup_radius: float = 1.0
## Items lying on the floor at once (pool).
@export var item_drop_max: int = 8
@export_group("Elites")
@export var elite_chance: float = 0.06
@export var elite_hp_mult: float = 2.5
@export var elite_scale: float = 1.25
@export var elite_chest_chance: float = 0.5
## Matte colour of the elite mark (ring on the ground and band over the head).
@export var elite_color: Color = Color.WHITE
@export_group("Baus")
@export var boss_chest: bool = true
@export var boss_chest_min_rarity: String = "incomum"
@export var chest_count: int = 8
@export var chest_min_spacing: float = 25.0
@export var chest_min_from_start: float = 15.0
@export var chest_base_price: int = 20
@export var chest_price_mult: float = 1.35
## Tint of the chest's iron bands (the pack's metal trim, matte).
@export var chest_metal_tint: Color = Color.WHITE
@export var chest_open_radius: float = 2.5
## D-165: a refused chest (short of gold) shows "Faltam N de ouro" for denied_feedback_s, its model
## shakes for denied_shake_s up to denied_shake_amp (m) and the Sfx event denied_sound plays.
@export var denied_feedback_s: float = 1.5
@export var denied_shake_s: float = 0.35
@export var denied_shake_amp: float = 0.12
@export var denied_sound: String = "e_shield_block"
## Free chests (elite, boss) at once (pool, besides the map ones).
@export var free_chest_max: int = 6
## Gold a chest gives when no item is left in the draw.
@export var fallback_gold: int = 10
@export_group("Pressao")
## Rarity -> power of one item stack for the D-158 enemy pressure.
@export var pressure_weight_by_rarity: Dictionary = {}
## "submode:level" (or just "level") -> extra x on the item power (missing = 1), on top of the
## phase 2 multipliers: those were tuned for levels and tomes (the Misto feels half of the power, the
## Fácil 2.5x), so without this the items would make the Misto Médio and up easier than the Fácil.
@export var pressure_item_mult: Dictionary = {}


## Extra x of the item power in `submode` at `level` (pressure_item_mult; 1 when missing).
func item_pressure_mult(submode: String, level: String) -> float:
	return float(pressure_item_mult.get("%s:%s" % [submode, level], pressure_item_mult.get(level, 1.0)))

static var _default: LootParams


static func get_default() -> LootParams:
	if _default == null:
		_default = load(PATH) as LootParams
	return _default


func rarity_name(rarity: String) -> String:
	return str(rarity_names.get(rarity, rarity))


func rarity_color(rarity: String) -> Color:
	var c: Variant = rarity_colors.get(rarity, Color.WHITE)
	return c as Color if c is Color else Color.WHITE


## The item `id`, or null.
func get_item(id: String) -> PassiveItemDef:
	for it: PassiveItemDef in items:
		if it != null and it.id == id:
			return it
	return null


## Every item id, data order.
func item_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for it: PassiveItemDef in items:
		if it != null:
			out.append(it.id)
	return out


## The items of `rarity`, data order.
func items_of(rarity: String) -> Array:
	var out: Array = []
	for it: PassiveItemDef in items:
		if it != null and it.rarity == rarity:
			out.append(it)
	return out


## Weights with luck: w[i] x (1 + max(luck, 0))^i (i = 0 comum ... 3 lendario).
func rarity_weights_for(luck: float) -> Dictionary:
	var out: Dictionary = {}
	var l: float = maxf(luck, 0.0)
	for i: int in rarities.size():
		out[rarities[i]] = float(rarity_weights.get(rarities[i], 0.0)) * pow(1.0 + l, float(i))
	return out


## One rng.randf() per draw: walks from min_rarity up, the first whose weight takes r below 0.
func roll_rarity(rng: RandomNumberGenerator, luck: float, min_rarity: String = RARITY_COMMON) -> String:
	var w: Dictionary = rarity_weights_for(luck)
	var start: int = maxi(rarities.find(min_rarity), 0)
	var total: float = 0.0
	for i: int in range(start, rarities.size()):
		total += float(w[rarities[i]])
	var r: float = rng.randf() * total
	for i: int in range(start, rarities.size()):
		r -= float(w[rarities[i]])
		if r < 0.0:
			return rarities[i]
	return rarities[rarities.size() - 1]


## Price of a paid chest after `opened` paid chests: round(base x mult^opened).
func chest_price(opened: int) -> int:
	return roundi(float(chest_base_price) * pow(chest_price_mult, float(maxi(opened, 0))))


## Gold of a coin of `enemy_type` (elite: x gold_elite_mult).
func gold_of(enemy_type: String, elite: bool = false) -> float:
	var g: float = float(gold_by_type.get(enemy_type, gold_by_type.get("melee", 1.0)))
	return g * gold_elite_mult if elite else g


## Item ids free from the start, data order.
func starting_item_ids() -> Array:
	var out: Array = []
	for it: PassiveItemDef in items:
		if it != null and it.starts_unlocked:
			out.append(it.id)
	return out


## Every item stat (the keys of stat_caps).
func stats() -> Array:
	return stat_caps.keys()
