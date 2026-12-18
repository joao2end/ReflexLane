class_name MissionDef
extends Resource
## D-116: one mission (res://data/arsenal.tres): reaching `target` on the counter `stat`
## unlocks `reward` (a weapon, an armor or an upgrade level of a weapon).

const KIND_WEAPON: String = "arma"
const KIND_ARMOR: String = "armadura"
const KIND_UPGRADE: String = "melhoria"

@export var id: String = ""
@export var name: String = ""
@export var description: String = ""
@export var stat: String = ""
@export var target: float = 1.0
@export var reward: String = ""
@export var reward_kind: String = KIND_WEAPON
