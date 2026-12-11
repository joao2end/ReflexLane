class_name CameraKitingParams
extends Resource
## D-086: tuning of the LoL-style Kiting camera. The instance lives in
## res://data/camera_kiting.tres; CameraFollow reads it (through load(), the cached
## object) when the mode enters the tree. Contract: tests/CONTRATO_mapa_kiting.md,
## section "Camera (D-086)".

const PATH: String = "res://data/camera_kiting.tres"

## Free camera: speed (m/s, on the ground) of the edge pan.
@export var edge_pan_speed: float = 20.0
## Free camera: the mouse this close (px) to a screen edge pans toward that edge.
@export var edge_pan_margin_px: float = 12.0
## Ease rate (1/s) of the follow: the focus closes ~1 - e^(-rate * t) of the gap in t s.
@export var follow_rate: float = 7.0
## Middle-mouse drag: ground moved per screen pixel, as a multiple of the size of one
## pixel on screen (1 = the map moves as far as the pointer did).
@export var drag_sensitivity: float = 1.0


## The data file (defaults if missing). Not cached here: load() returns the shared
## cached instance, so edits to it are seen by the next mode.
static func load_default() -> CameraKitingParams:
	var p: CameraKitingParams = load(PATH) as CameraKitingParams
	return p if p != null else CameraKitingParams.new()
