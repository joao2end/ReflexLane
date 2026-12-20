class_name PickupItem
extends Resource
## D-093: one collectible of the Kiting map (res://data/coletaveis_kiting.tres): a weapon
## (kind "arma", one at a time, replaces the current one) or an upgrade (kind "aprimoramento").
## D-157: each upgrade picked adds one permanent stack for the match; n stacks give
## min(stack_cap, stack_bonus * (1 - stack_decay^n) / (1 - stack_decay)) on buff_stat.
## Contracts: tests/CONTRATO_coletaveis_kiting.md, tests/CONTRATO_melhorias_d157.md.

const KIND_WEAPON: String = "arma"
const KIND_BUFF: String = "aprimoramento"
## Buff stats (buff_stat).
const STAT_MOVE_SPEED: String = "move_speed"
const STAT_COOLDOWN: String = "cooldown_mult"
const STAT_ATTACK_SPEED: String = "attack_speed"
## D-158 own tomes (kind "tomo"): damage, max hp, orb magnet reach, experience gain.
const KIND_TOME: String = "tomo"
const STAT_DAMAGE: String = "damage"
const STAT_MAX_HP: String = "max_hp"
const STAT_PICKUP_RADIUS: String = "pickup_radius"
const STAT_XP_GAIN: String = "xp_gain"
## Visual shapes of the floating piece (KitingPickups).
const SHAPE_CAPSULE: String = "capsule"
const SHAPE_PRISM: String = "prism"
const SHAPE_SPHERE: String = "sphere"
const SHAPE_CONE: String = "cone"
const SHAPE_TORUS: String = "torus"
const SHAPE_BOX: String = "box"

@export var id: String = ""
@export var kind: String = KIND_WEAPON
@export var name: String = ""
## D-168: short effect text for the player (shop details and tooltip), with the numbers of this resource.
@export_multiline var description: String = ""
## Short text shown as the HUD icon.
@export var icon: String = ""
@export var color: Color = Color.WHITE
## Sfx event (res://data/sons.tres) played when collected.
@export var sound: String = ""
@export var shape: String = SHAPE_SPHERE

@export_group("Arma")
## attack_range x range_mult.
@export var range_mult: float = 1.0
## Attack interval = attack_cooldown / attack_speed_mult.
@export var attack_speed_mult: float = 1.0
@export var damage_mult: float = 1.0
@export var projectile_speed_mult: float = 1.0
## > 0: every living enemy within this ground distance (m) of the target takes the same damage.
@export var aoe_radius: float = 0.0

@export_group("Aprimoramento")
@export var buff_stat: String = ""
## D-157: bonus (fraction) of the first stack, each next stack worth stack_decay x the one
## before, never above stack_cap.
@export var stack_bonus: float = 0.05
@export var stack_decay: float = 0.8
@export var stack_cap: float = 0.2


func is_weapon() -> bool:
	return kind == KIND_WEAPON


## D-157: bonus (fraction) of `stacks` stacks of this upgrade.
func bonus_for(stacks: int) -> float:
	if stacks <= 0:
		return 0.0
	var raw: float = stack_bonus * float(stacks)
	if absf(1.0 - stack_decay) > 1.0e-6:
		raw = stack_bonus * (1.0 - pow(stack_decay, float(stacks))) / (1.0 - stack_decay)
	return minf(stack_cap, raw)
