class_name KitParams
extends Resource
## Numbers of the playable character's kit (D-031, D-032). Instance lives in
## res://data/kit_jogavel.tres. Initial values are guesses; balancing comes
## from tests later (D-029). Distances in meters, times in seconds.
## Ability names are original (D-013): Q Slick Glide, W Current (active, D-069),
## E Tide Lance, R Flood Hour; D Flash, F Heal; innate passive Undertow.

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
@export_group("W - Current (active, D-069)")
## Extra move speed while W is active, as a fraction (0.4 = +40%); multiplies the final speed.
@export var w_speed_bonus: float = 0.4
@export var w_duration: float = 2.0
@export var w_cooldown: float = 10.0
@export_group("Undertow (innate passive, D-069)")
## Every w_hits_to_proc-th consecutive hit on the same target adds w_true_damage
## (names kept from the old passive W).
@export var w_hits_to_proc: int = 3
@export var w_true_damage: float = 40.0
@export_group("E - Tide Lance")
@export var e_range: float = 5.5
@export var e_knockback_distance: float = 3.5
@export var e_knockback_seconds: float = 0.2
@export var e_stun_seconds: float = 1.5
@export var e_cooldown: float = 8.0
## D-092: the E of the Reflexo is a dash toward the cursor (distance m, seconds, cooldown s).
## D-099: fast ease-out dash; a dodged hazard that grazes her refunds e_dash_graze_refund s of
## the cooldown when its area edge is within e_dash_graze_distance m of her body.
@export var e_dash_distance: float = 4.25
@export var e_dash_seconds: float = 0.18
@export var e_dash_cooldown: float = 4.0
@export var e_dash_graze_refund: float = 1.0
@export var e_dash_graze_distance: float = 1.0
## D-109 (road on): after the dash she keeps going forward e_dash_carry_distance (m) over
## e_dash_carry_seconds, slowing to a stop (the dash itself keeps its distance and time).
@export var e_dash_carry_distance: float = 0.35
@export var e_dash_carry_seconds: float = 0.15
@export_group("R - Flood Hour")
@export var r_duration: float = 6.0
@export var r_bonus_ad: float = 30.0
@export var r_stealth_seconds: float = 1.0
@export var r_cooldown: float = 40.0
@export_group("R - Hook (Reflexo with the road, D-106)")
## Reach (m, ground distance) to a ring, pull time, hang time and cooldown of the hook.
@export var r_hook_range: float = 8.0
@export var r_hook_pull_seconds: float = 0.25
@export var r_hook_hang_seconds: float = 1.5
@export var r_hook_cooldown: float = 6.0
## D-109: hanging she swings like a pendulum under the ring: amplitude (degrees from the
## vertical) and period (s); letting go she leaves with the swing's momentum.
@export var r_hook_swing_deg: float = 25.0
@export var r_hook_swing_period: float = 2.2
@export_group("Space - Jump (Reflexo with the road, D-106)")
## Apex (m) of the jump in place (physics of D-097: fixed jump_gravity) and its cooldown.
@export var space_jump_apex: float = 2.2
## Own strong gravity (m/s2) of the Space jump and of the fall after the R hook release (D-108).
@export var space_jump_gravity: float = 25.0
@export var space_jump_cooldown: float = 0.7
@export_group("D - Flash")
@export var flash_distance: float = 4.0
@export var flash_cooldown: float = 30.0
@export_group("F - Heal")
@export var heal_amount: float = 100.0
@export var heal_speed_bonus: float = 1.5
@export var heal_speed_seconds: float = 1.5
@export var heal_cooldown: float = 40.0
