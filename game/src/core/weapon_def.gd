class_name WeaponDef
extends PickupItem
## D-116: one weapon of the arsenal (res://data/arsenal.tres). Same item the map pickups and
## Player.equip_weapon use (D-093 numbers: range/speed/damage/projectile/area), plus the basic
## attack behaviours of the new weapons: pierce + return (Disco Bumerangue), bounces (Orbe
## Ricochete) and slow on hit (Lanca de Geada). Neutral values = plain homing shot.
## Contract: tests/CONTRATO_arsenal_d116.md.

@export_group("Arsenal")
## The shot flies in a line through enemies (every one within pierce_width + body takes it).
@export var pierce: bool = false
## With pierce: the shot comes back to her, hitting again on the way back.
@export var returns: bool = false
## Half width (m) of the line that a piercing shot hits (plus the enemy's body).
@export var pierce_width: float = 0.0
## Extra jumps of the shot to the nearest living enemy not hit yet (0 = none).
@export var bounces: int = 0
## Max center-to-center distance (m) of a jump.
@export var bounce_radius: float = 0.0
## Jump k deals attack_damage x bounce_damage_mult^k.
@export var bounce_damage_mult: float = 1.0
## Extra jumps per upgrade level (mission 9).
@export var bounce_bonus_per_level: int = 0
## On hit the target walks at slow_factor x its speed for slow_seconds (1 = no slow).
@export var slow_factor: float = 1.0
@export var slow_seconds: float = 0.0
