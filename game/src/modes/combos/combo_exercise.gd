class_name ComboExercise
extends Resource
## One drill of the Combos mode (D-049). Instances live in res://data/combos.tres.

## "e_flash", "q_w" or "r_q_ataque" (ComboMode.EX_*).
@export var id: String = ""
@export var display_name: String = ""
## One line telling the player what to do (HUD).
@export var hint: String = ""
## Seconds from the first combo step to the step that completes it.
@export var window_seconds: float = 1.0
@export var player_pos: Vector3 = Vector3.ZERO
@export var target_pos: Vector3 = Vector3.ZERO
## Walls (physics layer 2) built by the mode; empty = none.
@export var wall_positions: PackedVector3Array = PackedVector3Array()
@export var wall_size: Vector3 = Vector3.ONE
