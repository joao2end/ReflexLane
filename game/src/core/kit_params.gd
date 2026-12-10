class_name KitParams
extends Resource
## Numbers of the playable character's kit (D-031, D-032). Instance lives in
## res://data/kit_jogavel.tres. Initial values are guesses; balancing comes
## from tests later (D-029). Distances in meters, times in seconds.
## Ability names are original (D-013): Q Slick Glide, W Undertow (passive),
## E Tide Lance, R Flood Hour; D Flash, F Heal.

@export_group("Projectiles")
## Basic attack shot speed (m/s, homing; damage on arrival). Faster than she walks.
@export var attack_projectile_speed: float = 20.0
## E (Tide Lance) bolt speed (m/s); the knockback starts on arrival.
@export var e_projectile_speed: float = 18.0
@export_group("Q - Slick Glide")
@export var q_dash_distance: float = 2.5
@export var q_dash_seconds: float = 0.25
@export var q_bonus_damage: float = 25.0
## The empowered attack is lost if not used within this time.
@export var q_empower_seconds: float = 6.0
@export var q_cooldown: float = 3.0
@export_group("W - Undertow (passive)")
@export var w_hits_to_proc: int = 3
@export var w_true_damage: float = 40.0
@export_group("E - Tide Lance")
@export var e_range: float = 5.5
@export var e_knockback_distance: float = 3.5
@export var e_knockback_seconds: float = 0.2
@export var e_stun_seconds: float = 1.5
@export var e_cooldown: float = 8.0
@export_group("R - Flood Hour")
@export var r_duration: float = 6.0
@export var r_bonus_ad: float = 30.0
@export var r_stealth_seconds: float = 1.0
@export var r_cooldown: float = 40.0
@export_group("D - Flash")
@export var flash_distance: float = 4.0
@export var flash_cooldown: float = 30.0
@export_group("F - Heal")
@export var heal_amount: float = 100.0
@export var heal_speed_bonus: float = 1.5
@export var heal_speed_seconds: float = 1.5
@export var heal_cooldown: float = 40.0
