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
## Melee windup (s) before the swing lands. Not set in elos.tres (every elo = the default,
## KitingEnemy.ATTACK_WINDUP); D-096 tunes it per elo for the Melee submode only.
@export var enemy_attack_windup: float = 0.25
@export_group("Shooter")
## D-030: the Kiting shooter (KitingShooter). hp/damage/walk speed use enemy_*.
## Distance (m) it fires from.
@export var ranged_attack_range: float = 7.0
## Projectile speed (m/s): finite, the shot can be dodged.
@export var ranged_projectile_speed: float = 8.0
## Projectile hit radius (m).
@export var ranged_projectile_radius: float = 0.3
## Telegraph (s) between starting the attack and releasing the projectile.
@export var ranged_windup: float = 0.7
## Seconds between shots.
@export var ranged_attack_cooldown: float = 2.0
@export_group("Goo thrower")
## D-105: the Gosmento (KitingGooThrower). hp/damage/walk speed use enemy_*.
## Distance (m) it throws from; telegraph (s); release -> landing time (s, fixed, any distance);
## seconds between throws.
@export var goo_attack_range: float = 6.5
@export var goo_windup: float = 0.55
@export var goo_flight_seconds: float = 1.0
@export var goo_attack_cooldown: float = 3.6
## Puddle left where the goo lands: radius (m) and life (s).
@export var goo_puddle_radius: float = 1.25
## D-167: each goo draws its own size, x goo_puddle_scale_min..goo_puddle_scale_max of the radius
## (deterministic by the map seed); the hit area and the landing mark use that size.
@export var goo_puddle_scale_min: float = 0.7
@export var goo_puddle_scale_max: float = 1.4
@export var goo_puddle_seconds: float = 3.4
## Fraction taken off the heroine's speed while gooed (0.4 = -40%).
@export var goo_slow: float = 0.38
## Damage of one tick and seconds between ticks while gooed.
@export var goo_tick_damage: float = 16.0
@export var goo_tick_interval: float = 0.46
## The goo keeps working this long (s) after she leaves the puddle.
@export var goo_linger_seconds: float = 1.0
@export_group("Stunner")
## D-105: the Atordoador (KitingStunner): slow, well telegraphed projectile that stuns.
@export var stun_attack_range: float = 7.0
@export var stun_windup: float = 0.62
@export var stun_projectile_speed: float = 9.8
@export var stun_projectile_radius: float = 0.35
@export var stun_attack_cooldown: float = 4.2
@export var stun_seconds: float = 1.0
@export_group("UI")
## D-011: attack range markers visible in low elos, hidden in high elos.
@export var show_range_markers: bool = true
@export_group("Vision")
## D-075: Kiting fog of war, the heroine sees this far (m), walls and obstacles blocking.
@export var vision_radius: float = 12.0
@export_group("Boss")
## D-134: the boss at the end of each phase is a bigger version of the phase's main type:
## hp = enemy_max_hp x boss_hp_mult (~5x), walk = enemy_move_speed x boss_speed_mult (~1.25x)
## and its telegraph / swing windup x boss_windup_mult (a bit faster). Damage and range = the type's.
@export var boss_hp_mult: float = 5.0
@export var boss_speed_mult: float = 1.25
@export var boss_windup_mult: float = 0.85
