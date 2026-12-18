class_name ClickFeedbackParams
extends Resource
## D-155: numbers and colors of the game cursor (GameCursor) and of the click marker on the
## ground (ClickFeedback). Data: res://data/cursor_clique.tres. Palette of the D-137 HUD
## (hud_tema.tres): creme outline, leaf green for moving, a warm red for attacking.
## Contract: tests/CONTRATO_cursor_d155.md.

const DEFAULT_PATH: String = "res://data/cursor_clique.tres"

## Cursor side (px) on a 1080 px tall window; scales with the window height.
@export var cursor_size_1080: int = 40
## Smallest cursor side (px), for short windows (720p).
@export var cursor_min_size: int = 28
## Outline of the cursor and of the markers (creme #f2ead3; real value in the data).
@export var cor_contorno: Color = Color.WHITE
## Dark drop shadow of the cursor.
@export var cor_sombra: Color = Color.BLACK
## Default cursor core and move marker (leaf green #9fd36b).
@export var cor_mover: Color = Color.GREEN
## Target cursor and attack marker (warm red).
@export var cor_ataque: Color = Color.RED
## Marker life (s), start radius (m), scale at the end, start opacity, lift over the ground (m).
@export var marker_duration_s: float = 0.4
@export var marker_radius_m: float = 0.55
@export var marker_end_scale: float = 0.45
@export var marker_alpha: float = 0.85
@export var marker_lift_m: float = 0.04


static func get_default() -> ClickFeedbackParams:
	var p: ClickFeedbackParams = load(DEFAULT_PATH) as ClickFeedbackParams
	return p if p != null else ClickFeedbackParams.new()
