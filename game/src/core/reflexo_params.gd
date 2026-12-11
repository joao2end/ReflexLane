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
@export_group("Bolha")
## D-064 slow bubble: warning (still at `from`), drift speed (m/s), radius (m),
## move speed multiplier while slowed and slow duration (s).
@export var bolha_warn: float = 0.6
@export var bolha_speed: float = 3.5
@export var bolha_radius: float = 1.1
@export var bolha_slow_factor: float = 0.55
@export var bolha_slow_seconds: float = 1.8
@export_group("Leque")
## D-064 fan of bolts: warning (N lines on the ground), bolt speed (m/s), bolt width (m),
## number of bolts (3 to 5) and total opening (degrees). Thin and fast; the body fits
## between two bolts at SPAWN_DISTANCE (tests/CONTRATO_perigos_reflexo.md).
@export var leque_warn: float = 0.7
@export var leque_speed: float = 17.0
@export var leque_width: float = 0.55
@export var leque_count: int = 4
@export var leque_spread_deg: float = 42.0
@export_group("Orbe")
## D-064 heavy orb: warning (still at `from`, wide corridor on the ground), speed (m/s,
## slow), radius (m, wide) and how far a hit pushes the player along its travel (m;
## 0 = no push, used from diamante up where launches are dense).
@export var orbe_warn: float = 0.75
@export var orbe_speed: float = 4.6
@export var orbe_radius: float = 1.8
@export var orbe_knockback: float = 1.4
@export_group("Anel")
## D-064 expanding ring: warning (center and final-radius outline shown), final radius of
## the edge (m), seconds for the edge to grow from 0 to the final radius, and width of the
## band behind the front that hurts (m). Escape rule: tests/CONTRATO_perigos_reflexo.md.
@export var anel_warn: float = 0.75
@export var anel_max_radius: float = 4.2
@export var anel_expand_seconds: float = 1.2
@export var anel_width: float = 0.6
@export_group("Cone")
## D-064 cone sweep: warning until the strike (the wedge fill grows meanwhile), reach of the
## wedge from its vertex (m) and total opening (degrees, <= 120). Escape rule (from the axis
## at reflexo_mode.CONE_ORIGIN_DISTANCE): tests/CONTRATO_perigos_reflexo.md.
@export var cone_warn: float = 0.9
@export var cone_range: float = 5.2
@export var cone_angle_deg: float = 65.0
@export_group("Bumerangue")
## D-064 boomerang: warning (whole line shown, nothing moves), projectile speed (m/s, out and
## back), reach from `from` to the tip (m; `to` only gives the direction) and width (m).
## Escape rules (outward and return): tests/CONTRATO_perigos_reflexo.md.
@export var bumerangue_warn: float = 0.7
@export var bumerangue_speed: float = 12.5
@export var bumerangue_range: float = 16.0
@export var bumerangue_width: float = 1.0
@export_group("Match")
## Hits that end the match.
@export var max_hits: int = 8
