class_name EloParams
extends Resource
## Balance numbers for one elo (D-010, D-011). Instances live in res://data/elos.tres.

@export var elo: String = ""
@export_group("Player")
@export var player_max_hp: float = 600.0
@export var player_attack_damage: float = 50.0
@export var player_attack_range: float = 5.0
@export var player_attack_cooldown: float = 1.0
@export var player_move_speed: float = 5.0
@export_group("Enemies")
@export var enemy_max_hp: float = 200.0
@export var enemy_attack_damage: float = 30.0
@export var enemy_move_speed: float = 3.0
@export var enemy_attack_cooldown: float = 1.4
@export_group("UI")
## D-011: attack range markers visible in low elos, hidden in high elos.
@export var show_range_markers: bool = true
