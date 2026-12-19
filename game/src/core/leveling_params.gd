class_name LevelingParams
extends Resource
## D-158 phase 2 (Megabonk-style progression, mechanics only): experience and level inside the
## match (res://data/nivel_partida.tres). Enemies destroyed by the heroine drop experience orbs
## (xp_by_type, xp_boss), collected up close with a short magnet; each threshold
## (xp_to_next) is one level up, which pauses the match and offers cards_per_level cards
## (new weapon, weapon upgrade, attribute tome). The tomes velocidade, ataque and recarga are the
## very PickupItem of the D-157 drops (res://data/coletaveis_kiting.tres): same stacks, same cap.
## Contract: tests/CONTRATO_progressao_d158_f2.md.

const PATH: String = "res://data/nivel_partida.tres"
## Card kinds and the stats of the weapon upgrades.
const KIND_WEAPON: String = "arma"
const KIND_WEAPON_UPGRADE: String = "melhoria_arma"
const KIND_TOME: String = "tomo"
const KIND_HEAL: String = "cura"
const STAT_DAMAGE: String = "dano"
const STAT_RATE: String = "cadencia"
const STAT_RANGE: String = "alcance"
## Phase 2 boss reward ("bau" is reserved for phase 3).
const BOSS_REWARD_CHOICE: String = "escolha"

## Enemy type (KitingRun.ENEMY_*) -> experience of its orb.
@export var xp_by_type: Dictionary = {}
@export var xp_boss: float = 12.0
## Experience to go from level n to n + 1: xp_base + xp_step x (n - 1).
@export var xp_base: float = 4.0
@export var xp_step: float = 2.0
@export var max_level: int = 40
@export_group("Orbes")
## Ground distance (m) heroine-orb that collects it.
@export var orb_pickup_radius: float = 0.9
## Inside this ground distance (m) the orb flies to her (x the coleta tome).
@export var orb_magnet_radius: float = 3.0
@export var orb_magnet_speed: float = 12.0
## Orbs lying on the floor at once (pool); a new one past it adds to the oldest.
@export var orb_max: int = 48
@export_group("Cartas")
@export var cards_per_level: int = 3
## Card kind -> weight of the draw (uniform inside the kind).
@export var card_weights: Dictionary = {}
## Seconds (real time) the panel ignores keys and clicks after it opens.
@export var choice_lock_seconds: float = 0.5
## {stat, per_level, max_level, name}: per weapon of the kit, levels of dano / cadencia / alcance.
@export var weapon_upgrades: Array[Dictionary] = []
## Own tomes (kind "tomo"): dano, vida, coleta, experiencia.
@export var tomes: Array[PickupItem] = []
## The D-157 upgrades that are also tomes (the same PickupItem of coletaveis_kiting.tres).
@export var shared_tomes: PackedStringArray = PackedStringArray()
@export var boss_extra_choices: int = 1
@export var boss_reward: String = BOSS_REWARD_CHOICE
## Heal card (when fewer than cards_per_level valid cards): share of the max hp healed.
@export var fallback_heal_frac: float = 0.3
@export var heal_name: String = "Cura"

static var _default: LevelingParams


static func get_default() -> LevelingParams:
	if _default == null:
		_default = load(PATH) as LevelingParams
	return _default


func xp_to_next(level: int) -> float:
	return xp_base + xp_step * float(maxi(level, 1) - 1)


func xp_of(enemy_type: String) -> float:
	return float(xp_by_type.get(enemy_type, xp_by_type.get("melee", 1.0)))


## The tome `id` (own, or a shared D-157 upgrade), or null.
func get_tome(id: String) -> PickupItem:
	for t: PickupItem in tomes:
		if t != null and t.id == id:
			return t
	if shared_tomes.has(id):
		var set: PickupSet = PickupSet.get_default()
		return set.get_item(id) if set != null else null
	return null


## The 7 tome ids: the shared ones first, then the own ones.
func tome_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	out.append_array(shared_tomes)
	for t: PickupItem in tomes:
		if t != null and not out.has(t.id):
			out.append(t.id)
	return out


## The weapon upgrade entry of `stat` ({} when missing).
func weapon_upgrade(stat: String) -> Dictionary:
	for d: Dictionary in weapon_upgrades:
		if str(d.get("stat", "")) == stat:
			return d
	return {}
