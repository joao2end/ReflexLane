class_name PickupItem
extends Resource
## D-093: one collectible of the Kiting map (res://data/coletaveis_kiting.tres): a weapon
## (kind "arma", one at a time, replaces the current one) or a buff (kind "aprimoramento",
## buff_seconds long, picking it again renews it). Contract: tests/CONTRATO_coletaveis_kiting.md.

const KIND_WEAPON: String = "arma"
const KIND_BUFF: String = "aprimoramento"
## Buff stats (buff_stat).
const STAT_MOVE_SPEED: String = "move_speed"
const STAT_COOLDOWN: String = "cooldown_mult"
const STAT_ATTACK_SPEED: String = "attack_speed"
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
@export var buff_mult: float = 1.0


func is_weapon() -> bool:
	return kind == KIND_WEAPON
