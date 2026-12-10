class_name Augment
extends Resource
## D-060: one Reflexo augment (res://data/aprimoramentos.tres). Original name and
## text (D-013). Each effect is {"stat": String, "op": "add" | "mul", "value": float};
## `stat` is one of Player.AUGMENT_STATS. Player.apply_augment applies them once
## per pick; picking it again stacks (up to max_stacks).

const RARITY_COMMON: String = "comum"
const RARITY_RARE: String = "rara"
const RARITY_EPIC: String = "épica"
const OP_ADD: String = "add"
const OP_MUL: String = "mul"

@export var id: String = ""
@export var name: String = ""
@export_multiline var description: String = ""
@export var rarity: String = RARITY_COMMON
@export var effects: Array[Dictionary] = []
@export var max_stacks: int = 1
