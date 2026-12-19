class_name MissionDef
extends Resource
## D-116: one mission (res://data/arsenal.tres): reaching `target` on the counter `stat`
## unlocks `reward` (a weapon, an armor or an upgrade level of a weapon).
## D-158: a weapon/armor mission now only makes the piece available in the shop (bought with
## Pearls); kind "perolas" pays `reward_pearls` instead of a piece.

const KIND_WEAPON: String = "arma"
const KIND_ARMOR: String = "armadura"
const KIND_UPGRADE: String = "melhoria"
const KIND_PEARLS: String = "perolas"

@export var id: String = ""
@export var name: String = ""
@export var description: String = ""
@export var stat: String = ""
@export var target: float = 1.0
@export var reward: String = ""
@export var reward_kind: String = KIND_WEAPON
## D-158: abates, chefes, sem_dano, armadura, arma, dificuldade or submodos.
@export var category: String = ""
## D-158: Pearls credited once when the mission is completed by add_mission_stats.
@export var reward_pearls: int = 0
