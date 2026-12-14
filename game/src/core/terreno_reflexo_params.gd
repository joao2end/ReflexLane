class_name TerrenoReflexoParams
extends Resource
## D-085: moving road of the Reflexo mode for one elo. Instances live in
## res://data/terreno_reflexo.tres. Contract: tests/CONTRATO_terreno_reflexo.md.

@export var elo: String = ""
## D-088: speed of the road in round 1 (m/s, always the same direction). Never slower at a
## higher elo.
@export var road_speed: float = 5.0
## D-088: the road speeds up by this much every round (m/s per round) up to road_speed_max.
@export var road_speed_step: float = 0.2
@export var road_speed_max: float = 6.0
## D-088/D-090: lanes of the road (3..5), each TerrenoReflexoTable.lane_width wide. D-112: 5 in
## every elo (a 22,5 m road); the elo difficulty comes from max_blocked_lanes.
@export var lane_count: int = 3
## D-112: most lanes blocked at the same time in this elo (1..4, never lower at a higher elo):
## caps the max_blocked of the wave steps (res://data/levas_reflexo.tres).
@export_range(1, 4) var max_blocked_lanes: int = 4
## D-088: least time between two rows arriving at the heroine in round 1 (s).
@export var spawn_interval: float = 2.0
## Types of the elo ("buraco", "molhado", "pegajoso", "barreira", "rampa"), in the order they
## are introduced (D-088: one new type at a time).
@export var types: PackedStringArray = PackedStringArray()
