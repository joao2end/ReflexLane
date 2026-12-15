class_name PlacementRule
extends Resource
## D-107: a semantic rule linking a terrain type to the assets that may grow on it.
## SemanticMapGenerator places the items of each rule with Poisson-like spacing inside the
## density, scale and yaw ranges, near its affinity and away from what it avoids.
## Contract: tests/CONTRATO_mapa_semantico.md.

## Reference to the walkable ground (TerrainMap.is_walkable) in affinity/avoid.
const WALKABLE: String = "andavel"

@export var id: String = ""
## Terrain type id where the items go (each item sits on a point of this type).
@export var terrain: String = ""
## Allowed asset ids (whitelist), picked at random.
@export var assets: PackedStringArray = PackedStringArray()
## Items per 100 m2 of the terrain type (ceiling).
@export var density: float = 1.0
## Minimum distance (m) between two items of this rule.
@export var min_spacing: float = 2.0
## Uniform scale [min, max].
@export var scale_range: Vector2 = Vector2.ONE
## Yaw (degrees) [min, max]; 360 wide = any.
@export var yaw_range: Vector2 = Vector2(0.0, 360.0)
## "", a terrain type id or "andavel": every item stays within affinity_distance of it.
@export var affinity: String = ""
@export var affinity_distance: float = 0.0
## "", a terrain type id or "andavel": every item stays at least avoid_distance from it.
@export var avoid: String = ""
@export var avoid_distance: float = 0.0
## Highest top (m, world) of an item of this rule (0 = no limit): low trees on the islands.
@export var max_top: float = 0.0

@export_group("Relevo")
## D-117: the item goes only where the ground slope (degrees) is in this range...
@export var slope_range: Vector2 = Vector2(0.0, 90.0)
## ... the ground height, normalized by the world relief (0 lowest, 1 highest), is in this one...
@export var height_range: Vector2 = Vector2(0.0, 1.0)
## ... and the distance (m) to the nearest water is in this one.
@export var water_distance: Vector2 = Vector2(0.0, 1000.0)
## Largest lean (degrees) of an item off the vertical (random, leaning down the slope).
@export var tilt_max_deg: float = 0.0
## Strength (0..1) of the density noise: 0 spreads the items evenly, 1 gathers them in clumps.
@export var cluster: float = 0.0
