class_name EvolutionChart
extends Control
## Line chart of the rating evolution (index into Rules.ELOS per match, oldest
## first). Points are rebuilt only when the series or the size changes.

const PAD_LEFT: float = 150.0
const PAD_RIGHT: float = 24.0
const PAD_Y: float = 18.0
const LABEL_SIZE: int = 18
const LABEL_GAP: float = 12.0
const LABEL_BASELINE: float = 0.35
const LINE_WIDTH: float = 3.0
const DOT_RADIUS: float = 5.0
const GRID_WIDTH: float = 1.0
const GRID_ALPHA: float = 0.5

var _series: PackedInt32Array = PackedInt32Array()
var _points: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	resized.connect(_rebuild)


func set_series(series: Array) -> void:
	_series.resize(series.size())
	for i: int in series.size():
		_series[i] = clampi(int(series[i]), 0, Rules.ELOS.size() - 1)
	_rebuild()


func _rebuild() -> void:
	var n: int = _series.size()
	_points.resize(n)
	var plot: Rect2 = _plot_rect()
	for i: int in n:
		var t: float = 0.5 if n == 1 else float(i) / float(n - 1)
		_points[i] = Vector2(plot.position.x + t * plot.size.x, _row_y(plot, _series[i]))
	queue_redraw()


func _plot_rect() -> Rect2:
	return Rect2(PAD_LEFT, PAD_Y, maxf(size.x - PAD_LEFT - PAD_RIGHT, 1.0), maxf(size.y - 2.0 * PAD_Y, 1.0))


func _row_y(plot: Rect2, index: int) -> float:
	var top: int = Rules.ELOS.size() - 1
	return plot.position.y + plot.size.y * (1.0 - float(index) / float(top))


func _draw() -> void:
	var plot: Rect2 = _plot_rect()
	var font: Font = get_theme_default_font()
	var grid: Color = UiStyle.with_alpha(Palette.ARENA_LINHA, GRID_ALPHA)
	var muted: Color = UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)
	var label_w: float = PAD_LEFT - LABEL_GAP
	for i: int in Rules.ELOS.size():
		var y: float = _row_y(plot, i)
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), grid, GRID_WIDTH)
		draw_string(font, Vector2(0.0, y + LABEL_SIZE * LABEL_BASELINE), Flow.elo_name(Rules.ELOS[i]),
			HORIZONTAL_ALIGNMENT_RIGHT, label_w, LABEL_SIZE, muted)
	if _points.size() >= 2:
		draw_polyline(_points, Palette.AGUA_BASE, LINE_WIDTH, true)
	for p: Vector2 in _points:
		draw_circle(p, DOT_RADIUS, Palette.CRISTAL_BASE)
