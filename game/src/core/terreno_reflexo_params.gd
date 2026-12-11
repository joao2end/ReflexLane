class_name TerrenoReflexoParams
extends Resource
## D-085: moving road of the Reflexo mode for one elo. Instances live in
## res://data/terreno_reflexo.tres. Contract: tests/CONTRATO_terreno_reflexo.md.

@export var elo: String = ""
## Speed of the road (m/s, always the same direction). Never slower at a higher elo.
@export var road_speed: float = 5.0
## Seconds between road elements in round 1 (the schedule speeds up per round).
@export var spawn_interval: float = 2.0
## Types that may come out of the bag ("buraco", "molhado", "pegajoso", "barreira", "rampa").
@export var types: PackedStringArray = PackedStringArray()
