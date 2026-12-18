class_name DynamicLightKind
extends Resource
## D-144: one kind of effect light (an ability, a shot in flight, an impact). Lives in
## res://data/luz_dinamica.tres, read by DynamicLights.

@export var id: StringName = &""
@export var color: Color = Color.WHITE
## OmniLight3D energy at full strength.
@export_range(0.2, 4.0) var energy: float = 1.5
## Reach on the ground (m); the light is 0 at the edge.
@export_range(1.5, 8.0) var light_range: float = 4.0
## Seconds held at full strength (flashes only; a follow light holds until released).
@export var hold_seconds: float = 0.1
## Seconds to fade to nothing.
@export_range(0.05, 0.6) var fade_seconds: float = 0.2
## true = the light follows a node (shots in flight) and has no deadline.
@export var follow: bool = false
