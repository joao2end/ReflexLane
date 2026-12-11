class_name TerrenoReflexoParams
extends Resource
## D-079: dynamic terrain of the Reflexo mode for one elo. Instances live in
## res://data/terreno_reflexo.tres. Contract: tests/CONTRATO_terreno_reflexo.md.

@export var elo: String = ""
## Terrain changes born at every round turn (D-068), 1..4.
@export var changes_per_turn: int = 1
## Seconds between the warning of a change and it taking effect (>= reaction, D-055).
@export var warn_seconds: float = 2.0
## Types that may come out of the bag ("rampa", "buraco", "molhado", "pegajoso").
@export var types: PackedStringArray = PackedStringArray()
