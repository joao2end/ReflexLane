class_name PassiveItemDef
extends Resource
## D-158 phase 3: one passive item of the match (res://data/itens_partida.tres, LootParams). It
## lives in the match inventory, stacks up to max_stacks and changes the heroine at once: each
## stack adds `effects` (stat -> value per stack); the sum over every item is capped per stat
## (LootParams.stat_caps). Contract: tests/CONTRATO_progressao_d158_f3.md (§2).

@export var id: String = ""
@export var name: String = ""
@export_multiline var description: String = ""
## Short text badge (like the tomes).
@export var icon: String = ""
## comum, incomum, raro, lendario (LootParams.rarities).
@export var rarity: String = "comum"
## Stat (LootParams.STAT_*) -> value per stack.
@export var effects: Dictionary = {}
@export var max_stacks: int = 1
## One per match (never twice, not even on the floor).
@export var unique: bool = false
## Free from the start; the others are made available by unlock_mission and bought with Pearls.
@export var starts_unlocked: bool = true
@export var unlock_mission: String = ""
## Price in Pearls in the shop (0 for the ones free from the start).
@export var price: int = 0
