class_name FarmParams
extends WaveParams
## Balance numbers of the Farm lane (D-065, refines D-007/D-027). Instance:
## res://data/farm_mode.tres. Towers, waves and minions reuse the Wave Control
## fields (WaveParams); the elo scales the player and the opponent's poke (D-010,
## EloParams.opponent_harass_damage). Contract: tests/CONTRATO_farm_lane.md.

@export_group("Siege minion (cannon)")
## Every Nth wave of each team brings one siege minion (D-065: every 3rd).
@export var siege_every: int = 3
@export var siege_max_hp: float = 560.0
@export var siege_damage: float = 20.0
@export var siege_attack_range: float = 2.6
@export var siege_attack_interval: float = 1.6

@export_group("Opponent (enemy laner)")
@export var opponent_max_hp: float = 600.0
@export var opponent_speed: float = 3.4
## Melee last hit on our minions.
@export var opponent_farm_damage: float = 45.0
@export var opponent_farm_interval: float = 1.0
@export var opponent_farm_range: float = 1.4
## Poke on the player (damage comes from the elo).
@export var opponent_attack_range: float = 4.0
@export var opponent_harass_interval: float = 3.5
@export var opponent_projectile_speed: float = 12.0
## Below this fraction of max HP it walks back under its tower.
@export var opponent_retreat_hp_ratio: float = 0.35
## Healing per second while retreated under its tower; back to the lane at this ratio.
@export var opponent_regen_per_second: float = 40.0
@export var opponent_resume_hp_ratio: float = 0.9
## Seconds dead before it comes back at its tower.
@export var opponent_respawn_seconds: float = 8.0
## Distance from the player at which it walks over to poke (m).
@export var opponent_poke_aggro: float = 7.0

@export_group("Objectives")
## last_hit_sob_torre: last hits under the allied tower to meet it.
@export var tower_last_hits_target: int = 5
