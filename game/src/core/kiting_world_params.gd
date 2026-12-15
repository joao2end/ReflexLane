class_name KitingWorldParams
extends Resource
## D-115: how the Kiting uses the open world (res://data/kiting_mundo.tres). Enemies spawn
## around the heroine, outside her sight, in a ring of spawn_ring m past the vision radius,
## on a walkable point she can be reached from (path <= spawn_path_factor x straight line +
## 2 m), spread around her (the smallest arc holding them all, seen from her, is at least
## spawn_min_spread_deg; they come over an arc of spawn_arc_deg on one side of her). Read
## through load() (the cached object): a test may change a value before a match.
## Contract: tests/CONTRATO_mundo_aberto.md.

const PATH: String = "res://data/kiting_mundo.tres"

## Meters past the vision radius: [near, far] edge of the spawn ring.
@export var spawn_ring: Vector2 = Vector2(1.0, 4.0)
## Longest path (x straight distance, + 2 m) from a spawn point to the heroine.
@export var spawn_path_factor: float = 1.8
## Smallest arc (degrees) holding every enemy of a phase (2 or more), seen from her.
@export var spawn_min_spread_deg: float = 100.0
## Arc (degrees) the enemies of a phase are spread evenly over (360: all around her).
@export var spawn_arc_deg: float = 360.0
## Angles tried around the ideal one for each enemy, and the step between them (degrees).
@export var spawn_angle_tries: int = 9
@export var spawn_angle_step_deg: float = 6.0
## Distances tried across the ring for each angle.
@export var spawn_ring_tries: int = 4


static func get_default() -> KitingWorldParams:
	return load(PATH) as KitingWorldParams
