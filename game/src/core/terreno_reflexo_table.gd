class_name TerrenoReflexoTable
extends Resource
## D-085: res://data/terreno_reflexo.tres. One TerrenoReflexoParams per elo of Rules.ELOS
## plus the global numbers and materials of the moving road of the Reflexo mode.
## Along = the road direction (s), across = perpendicular (c). Contract:
## tests/CONTRATO_terreno_reflexo.md.

const DATA_PATH: String = "res://data/terreno_reflexo.tres"

@export var entries: Array[TerrenoReflexoParams] = []
@export_group("Schedule")
## Elements are born with their center this far up the road (s = -spawn_distance, m).
@export var spawn_distance: float = 30.0
## An element ends when its back edge passes s = despawn_distance (m).
@export var despawn_distance: float = 22.0
## First element of the "auto" road, after the match start (s).
@export var first_spawn_seconds: float = 1.5
## Interval (between arrivals) of round r = max(spawn_interval * factor ^ (r - 1), min_spawn_interval).
@export var turn_interval_factor: float = 0.95
@export var min_spawn_interval: float = 0.8
## Free corridor (m) always left for the player center across the live blockers.
@export var escape_gap_min: float = 3.0
@export_group("Lanes and speed (D-088)")
## Width of one lane (m); the road is lane_count x lane_width, centered (D-090).
@export var lane_width: float = 4.0
## Seconds to reach a new speed (round step, slowdown after a hit), linear.
@export var speed_ease_seconds: float = 0.6
## After a hit the road slows to this fraction of the round speed until hit_slow_seconds
## after the hit, then comes back in hit_recover_seconds.
@export var hit_slow_factor: float = 0.6
@export var hit_slow_seconds: float = 2.0
@export var hit_recover_seconds: float = 1.5
## Most free road (m) between the back (top) of a ramp and the front of its blocker. D-097: the
## "auto" puts the blocker this far behind the ramp; more than the body radius, so she takes
## off from the top (she is above the blocker by then, it never pushes her).
@export var ramp_follow_max: float = 0.1
## Along coordinate of the heroine line: obstacles arrive (front edge) there on the beat.
@export var hero_line: float = 0.0
## An automatic hazard never takes the lane of an obstacle arriving this close in time (s).
@export var no_stack_seconds: float = 0.5
@export_group("Sizes")
## Side of the square hole / wet floor / sticky floor (m).
@export var hole_size: float = 3.0
@export var wet_size: float = 5.0
@export var sticky_size: float = 4.0
## Barrier: across the road, along it, height (m).
@export var barrier_width: float = 5.0
@export var barrier_depth: float = 0.8
@export var barrier_height: float = 1.1
## Ramp: across, along (slope run) and top height (m); rises toward the back (s min).
@export var ramp_width: float = 4.0
@export var ramp_length: float = 2.0
@export var ramp_height: float = 1.7
@export_group("Jump")
## D-097: constant gravity of the jump off a ramp (m/s^2): the arc starts at the top with the
## climb speed of the ramp, so the time in the air and the apex come from the speed she went
## up at. jump_apex: lowest apex of a jump standing still at the start speed of any elo (m).
## air_control: fraction of the move speed kept in the air.
@export var jump_gravity: float = 4.4
@export var jump_apex: float = 2.1
## D-100: highest vertical speed (m/s) climbing a ramp and at the takeoff (walking up the ramp
## against the road is slowed to it) and highest apex it allows (m, <= 3.5).
@export var jump_vy_max: float = 3.9
@export var jump_apex_max: float = 3.45
@export var air_control: float = 0.5
@export_group("Rings (D-106)")
## Height (m) of the center of a floating ring, longest gap (s) between two rings in "auto"
## and the ring radius (m, visual).
@export var ring_height_min: float = 2.8
@export var ring_height_max: float = 3.4
@export var ring_interval_max: float = 6.0
@export var ring_radius: float = 0.6
@export_group("Floors")
## Fraction of the speed difference left after 1 s on wet floor (tau = -1 / ln).
@export var wet_inertia: float = 0.19
## Move speed multiplier on sticky floor.
@export var sticky_factor: float = 0.6
## D-109: stepping on sticky floor the speed drops to sticky_hold_factor at once and eases up to
## sticky_factor over sticky_release_seconds; leaving it, it eases back to full over the same time.
@export var sticky_hold_factor: float = 0.2
@export var sticky_release_seconds: float = 0.6
@export_group("Motion (D-109, road on)")
## Seconds from standing to full speed and from full speed to standing (no input delay).
@export var move_accel_seconds: float = 0.12
@export var move_decel_seconds: float = 0.08
## Most the body leans (degrees) in the direction it moves.
@export var lean_max_deg: float = 8.0
## Fraction of the ground acceleration left in the air (the ground speed carries on as momentum).
@export var air_steer: float = 0.3
@export_group("Obstacle reactions (D-109)")
## Walking into a barrier: pushed back this far (m) over barrier_stagger_seconds, order cancelled.
@export var barrier_knockback: float = 0.6
@export var barrier_stagger_seconds: float = 0.25
## Falling in a hole: she sinks hole_fall_depth (m) over hole_fall_seconds before the hit.
@export var hole_fall_seconds: float = 0.4
@export var hole_fall_depth: float = 1.2
@export_group("Look")
## Period of the scrolling road pattern (m).
@export var road_tile_length: float = 4.0
## D-091: vertical field of view (degrees) of the perspective camera with the road on (30..75).
@export_range(30.0, 75.0) var road_camera_fov: float = 65.0
## ShaderMaterial of the road with the uniform road_offset (m, mod road_tile_length).
@export var road_material: ShaderMaterial
@export var wet_material: BaseMaterial3D
@export var sticky_material: BaseMaterial3D
@export var hole_material: BaseMaterial3D
@export var hole_rim_material: BaseMaterial3D
@export var barrier_material: BaseMaterial3D
@export var ramp_material: BaseMaterial3D


static func load_table() -> TerrenoReflexoTable:
	return load(DATA_PATH) as TerrenoReflexoTable


## Entry of `elo` in `table`, or null.
static func params_in(table: TerrenoReflexoTable, elo: String) -> TerrenoReflexoParams:
	if table == null:
		return null
	for p: TerrenoReflexoParams in table.entries:
		if p.elo == elo:
			return p
	return null
