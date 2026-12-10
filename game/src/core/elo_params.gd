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
@export_group("Shooter")
## D-030: the Kiting shooter (KitingShooter). hp/damage/walk speed use enemy_*.
## Distance (m) it fires from.
@export var ranged_attack_range: float = 5.0
## Projectile speed (m/s): finite, the shot can be dodged.
@export var ranged_projectile_speed: float = 8.0
## Projectile hit radius (m).
@export var ranged_projectile_radius: float = 0.3
## Telegraph (s) between starting the attack and releasing the projectile.
@export var ranged_windup: float = 0.7
## Seconds between shots.
@export var ranged_attack_cooldown: float = 2.0
@export_group("Farm")
## D-055: Farm numbers per elo (D-007 progressive damage, D-027 waves stay fixed).
## Max hp of each lane minion.
@export var farm_minion_max_hp: float = 240.0
## Damage of each hit of an allied unit on the front minion.
@export var farm_ally_damage: float = 20.0
## Seconds between two hits of the same allied unit.
@export var farm_ally_attack_interval: float = 1.2
@export_group("UI")
## D-011: attack range markers visible in low elos, hidden in high elos.
@export var show_range_markers: bool = true
