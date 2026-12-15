class_name FootstepParams
extends Resource
## D-118: tuning of the heroine's footsteps (Kiting). The instance lives in res://data/passos.tres;
## Footsteps reads it. Contract: tests/CONTRATO_som.md, section D-118.

const PATH: String = "res://data/passos.tres"

## Meters walked per step (cadence in steps/s = speed / stride_length, so W, Heal and slows
## change the rhythm by themselves).
@export_range(1.2, 3.0, 0.05) var stride_length: float = 2.0
## Terrain id (TerrainField.type_at) -> sound group ("stone" or "grass").
@export var ground_groups: Dictionary[String, String] = {}
## Group used for terrain ids that ground_groups does not list (never silence).
@export var fallback_group: String = "grass"
## Group -> events (`step_<group>_<n>`, each mapped in res://data/sons.tres); 3 or more per group.
@export var variants: Dictionary[String, PackedStringArray] = {}
