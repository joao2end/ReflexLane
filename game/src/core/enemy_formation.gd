class_name EnemyFormation
extends Resource
## D-138: one enemy formation of a wave (cerco, barreira, cunha, pinca, escolta): the layout
## rules (where each enemy stands, seen from the heroine), the behavior numbers (pace, charge,
## dash, channel...) and how they scale with the difficulty level (D-136). Lives inside
## res://data/formacoes.tres (EnemyFormations). Contract: tests/CONTRATO_formacoes_d138.md.

## Formation id (no accents): cerco, barreira, cunha, pinca, escolta.
@export var id: String = ""
## 1 simple (cerco, pinca), 2 combined (barreira, cunha), 3 boss (escolta).
@export var tier: int = 1
## Kiting submodes that accept it (KitingRun.SUBMODE_*).
@export var submodes: PackedStringArray = PackedStringArray()
## Fewest enemies it forms with.
@export var min_units: int = 1
## Layout rules (all > 0): see the contract table (gap_deg, min_radius, spacing, rank_gap,
## wedge_angle_deg, flank_angle_deg, radius, escort_units...).
@export var layout: Dictionary = {}
## Behavior numbers at the base (x level_mult[level]): engage_range, pace_mult and the ones of
## each formation.
@export var behavior: Dictionary = {}
## level -> {behavior key: multiplier} for the 4 levels (a missing key = 1).
@export var level_mult: Dictionary = {}


## A layout number (0 when missing).
func lay(key: String) -> float:
	return float(layout.get(key, 0.0))
