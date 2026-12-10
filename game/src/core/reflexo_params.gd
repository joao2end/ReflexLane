class_name ReflexoParams
extends Resource
## Reflexo mode numbers for one elo (D-051, D-010, D-029). Instances live in
## res://data/reflexo.tres. Contract: tests/CONTRATO_modo_reflexo.md.

@export var elo: String = ""
## Seconds between skills in automatic launch.
@export var spawn_interval: float = 2.0
@export_group("Skillshot")
## Warning (telegraphed line) before the projectile leaves.
@export var skillshot_warn: float = 0.7
## m/s of the projectile.
@export var skillshot_speed: float = 14.0
## Line width (m).
@export var skillshot_width: float = 1.4
@export_group("Circle")
## Seconds between the circle warning and the detonation.
@export var circle_warn: float = 1.2
@export var circle_radius: float = 2.5
@export_group("Dash")
@export var dash_warn: float = 0.8
@export var dash_speed: float = 18.0
@export var dash_width: float = 1.6
@export_group("Match")
## Hits that end the match.
@export var max_hits: int = 8
