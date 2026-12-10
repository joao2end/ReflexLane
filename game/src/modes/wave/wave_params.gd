class_name WaveParams
extends Resource
## Balance numbers of the Wave Control mode (D-012, D-027, D-048, D-050).
## Instance: res://data/wave_mode.tres. Contract: tests/CONTRATO_modo_wave.md.
## The elo scales only the player (D-010); minions, towers and the laner use these.

@export_group("Waves")
## D-027: 6 minions every 30 s (per team).
@export var wave_size: int = 6
@export var wave_interval: float = 30.0
@export var first_wave_delay: float = 2.0

@export_group("Towers")
@export var tower_range: float = 6.0
@export var tower_attack_interval: float = 1.0
@export var tower_damage_minion: float = 90.0
@export var tower_damage_player: float = 60.0
@export var tower_projectile_speed: float = 10.0

@export_group("Minions")
@export var minion_max_hp: float = 240.0
@export var minion_speed: float = 3.0
@export var minion_damage: float = 12.0
@export var minion_attack_interval: float = 1.2
@export var minion_attack_range: float = 1.3
## Minions lock on an enemy minion within this distance (m).
@export var minion_aggro_range: float = 4.0
## Minions stop this far from the enemy tower (inside its range: they hit the tower).
@export var minion_tower_stop: float = 2.5

@export_group("Enemy laner (deny)")
@export var laner_speed: float = 3.5
@export var laner_damage: float = 45.0
@export var laner_attack_interval: float = 1.0
@export var laner_attack_range: float = 1.6

@export_group("Objectives: hold time (s, D-050)")
@export var freeze_hold_seconds: float = 6.0
@export var fight_hold_seconds: float = 5.0
@export var protect_hold_seconds: float = 6.0
@export var deny_hold_seconds: float = 8.0
@export var recall_hold_seconds: float = 3.0

@export_group("Objectives: zones")
## freeze: the enemy front must stay this deep past the allied tower range (m).
@export var freeze_zone_depth: float = 3.0
## fight: minions within this distance of the lane middle count (m).
@export var fight_zone_half_width: float = 4.0
## fight: allies near the middle >= enemies near the middle + this.
@export var fight_min_advantage: int = 2
## protect: player within this distance of the nearest allied minion (m).
@export var protect_radius: float = 3.0
## deny: every allied minion farther than this from the enemy laner (m).
@export var deny_radius: float = 2.5
## recall: allied minions inside the enemy tower range.
@export var recall_min_minions: int = 4


func hold_seconds_for(objective: String) -> float:
	match objective:
		"freeze":
			return freeze_hold_seconds
		"fight":
			return fight_hold_seconds
		"protect":
			return protect_hold_seconds
		"deny":
			return deny_hold_seconds
		"recall":
			return recall_hold_seconds
	return freeze_hold_seconds
