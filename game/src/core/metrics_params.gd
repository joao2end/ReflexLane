class_name MetricsParams
extends Resource
## D-150: numbers of the performance metrics recorder (autoload Metricas). Data:
## res://data/metricas.tres. Contract: tests/CONTRATO_metricas_d150.md.

const DEFAULT_PATH: String = "res://data/metricas.tres"

## Seconds of session time per aggregated `intervalo` line.
@export var interval_s: float = 1.0
## Seconds of session time between batched writes (>= interval_s).
@export var flush_interval_s: float = 5.0
## A hitch is a frame above max(hitch_min_ms, hitch_median_factor x median of the last interval).
@export var hitch_min_ms: float = 33.3
@export var hitch_median_factor: float = 2.5
## Frames counted in `acima_33` / `acima_50`.
@export var slow_frame_ms: float = 33.3
@export var severe_frame_ms: float = 50.0
## Frames kept per interval for the percentiles (beyond it: average/max/thresholds only).
@export var frame_capacity: int = 4096
@export var max_hitch_lines_per_interval: int = 20
@export var max_events_per_interval: int = 32
## Rotation: files kept (the new one included) and total bytes of the old ones.
@export var max_files: int = 30
@export var max_file_bytes: int = 8000000
@export var max_total_bytes: int = 100000000
@export var dir: String = "user://logs/metricas"


static func get_default() -> MetricsParams:
	var p: MetricsParams = load(DEFAULT_PATH) as MetricsParams
	return p if p != null else MetricsParams.new()
