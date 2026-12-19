extends Control
## D-122: loading screen between the menu / montagem / "Jogar de novo" and a match. Holds the
## match mode OUT of the tree and calls its prepare_step() at most once per frame (the
## world generator runs on a worker thread, the rest in short steps), so no frame stalls;
## the bar shows the mode's real progress (get_prepare_progress), never a timer. When the
## mode is ready it emits scene_requested(mode) once and, with auto_navigate, hands over
## through Flow.go_to. Freed before that, it frees the mode too.
## D-160: once the world is generated (is_prepared), the mode enters the tree BEHIND this screen
## (a sibling below it; the screen draws on its own top CanvasLayer) so its _ready runs and its
## prewarm draws every effect until the pipelines stop compiling; the hand-over waits for
## is_prewarm_done(), so the first playable frame compiles nothing and shows no prewarm copy.
## Contract: tests/CONTRATO_menu_d122.md, tests/CONTRATO_engasgo_d160.md.

signal scene_requested(next: Node)

const TITLE: String = "REFLEX LANE"
const BAR_SIZE: Vector2 = Vector2(760.0, 26.0)
const BAR_RADIUS: int = 13
const COL_GAP: int = 22
const TIP_WIDTH: float = 900.0
const TIP_BOTTOM_MARGIN: float = 96.0
## Seconds between two frames of the "working" dots after the stage name.
const DOTS_PERIOD: float = 0.4
const DOTS_MAX: int = 3
## D-160: the screen draws above every CanvasLayer of the mode warming behind it.
const SCREEN_LAYER: int = 120
## Share of the bar filled by the world generation; the rest is the effects warm-up.
const WORLD_SHARE: float = 0.9
const WARM_STAGE: String = "Aquecendo efeitos"

var auto_navigate: bool = true

var _mode: Node
var _done: bool = false
var _bar: ProgressBar
var _percent: Label
var _stage: Label
var _tip: Label
var _tip_text: String = ""
var _stage_names: Array = []
var _stage_text: String = ""
var _dots_t: float = 0.0
var _dots: int = 0
var _layer: CanvasLayer
## D-160: the mode is in the tree behind the screen, warming its effects.
var _warming: bool = false


func _init() -> void:
	_build()


## Takes the match mode (outside the tree; it stays out until it is ready).
func setup(mode: Node) -> void:
	_mode = mode
	_stage_names = mode.call(&"get_prepare_stage_names") if mode != null and mode.has_method(&"get_prepare_stage_names") else []
	_refresh()


func get_target() -> Node:
	return _mode


func get_progress_bar() -> ProgressBar:
	return _bar


func get_progress() -> float:
	return _bar.value / 100.0


func is_done() -> bool:
	return _done


func get_tip_label() -> Label:
	return _tip


func get_tip_text() -> String:
	return _tip_text


func _ready() -> void:
	UiStyle.full_rect(self)


func _process(delta: float) -> void:
	if _done:
		return
	if _mode == null or not is_instance_valid(_mode):
		return
	if _warming:
		# D-160: one part of the match setup per frame, then the prewarm frames.
		if _mode.has_method(&"entry_step"):
			_mode.call(&"entry_step")
		_refresh()
		_tick_dots(delta)
		if _is_warm():
			_deliver()
		return
	var more: bool = bool(_mode.call(&"prepare_step"))
	_refresh()
	_tick_dots(delta)
	if not more:
		if _mode.has_method(&"is_prewarm_done") and get_parent() != null:
			_start_warming()
		else:
			_deliver()


## D-160: the generated mode enters the tree right behind the screen (its _ready builds the match
## and the prewarm); the screen covers it until is_prewarm_done().
func _start_warming() -> void:
	_warming = true
	if _mode.has_method(&"set_staged_entry"):
		_mode.call(&"set_staged_entry", true)
	var parent: Node = get_parent()
	parent.add_child(_mode)
	parent.move_child(_mode, get_index())
	_refresh()


func _is_warm() -> bool:
	return bool(_mode.call(&"is_prewarm_done"))


func _notification(what: int) -> void:
	# Freed before the hand-over: the mode we hold is ours to free (never leak it).
	if what == NOTIFICATION_PREDELETE and not _done and _mode != null and is_instance_valid(_mode) \
			and not _mode.is_inside_tree():
		_mode.free()
		_mode = null


func _deliver() -> void:
	_done = true
	_bar.value = _bar.max_value
	_percent.text = "100%"
	scene_requested.emit(_mode)
	if auto_navigate:
		Flow.go_to(self, _mode)


func _refresh() -> void:
	if _mode == null or not is_instance_valid(_mode):
		return
	var p: float = clampf(float(_mode.call(&"get_prepare_progress")), 0.0, 1.0)
	if _mode.has_method(&"is_prewarm_done"):
		# D-160: the bar reaches 100% only when the effects are warm too.
		p *= WORLD_SHARE
		if _warming:
			var w: float = float(_mode.call(&"get_prewarm_progress")) if _mode.has_method(&"get_prewarm_progress") else 0.0
			p = WORLD_SHARE + (1.0 - WORLD_SHARE) * clampf(w, 0.0, 0.99)
	_bar.value = maxf(_bar.value, p * 100.0)  # never goes back
	_percent.text = "%d%%" % int(floorf(_bar.value))
	var text: String = _current_stage()
	if text != _stage_text:
		_stage_text = text
		_dots = 0
		_dots_t = 0.0
		_stage.text = _stage_text


## Name of the stage running now (the mode's own when it tells, else from the progress).
func _current_stage() -> String:
	if _warming:
		return WARM_STAGE
	if _stage_names.is_empty():
		return ""
	var i: int = 0
	if _mode.has_method(&"get_prepare_stage"):
		i = int(_mode.call(&"get_prepare_stage"))
	else:
		i = int(floorf(_bar.value / 100.0 * float(_stage_names.size())))
	return str(_stage_names[clampi(i, 0, _stage_names.size() - 1)])


func _tick_dots(delta: float) -> void:
	if _stage_text == "":
		return
	_dots_t += delta
	if _dots_t < DOTS_PERIOD:
		return
	_dots_t = 0.0
	_dots = (_dots + 1) % (DOTS_MAX + 1)
	_stage.text = _stage_text + ".".repeat(_dots)


func _build() -> void:
	# D-160: everything on a top layer, so the mode warming behind (with its HUD layers) stays hidden.
	_layer = CanvasLayer.new()
	_layer.name = "Tela"
	_layer.layer = SCREEN_LAYER
	add_child(_layer)
	var bg: ColorRect = ColorRect.new()
	bg.name = "Fundo"
	bg.color = Palette.NEUTRO_ESCURO
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(bg)
	UiStyle.full_rect(bg)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(center)
	UiStyle.full_rect(center)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", COL_GAP)
	center.add_child(col)
	col.add_child(UiStyle.label(TITLE, UiStyle.SIZE_TITLE, Palette.AGUA_BASE))
	_stage = UiStyle.label("", UiStyle.SIZE_HEADING, Palette.NEUTRO_CLARO)
	col.add_child(_stage)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.step = 0.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = BAR_SIZE
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var back: StyleBoxFlat = _bar_box(Palette.PEDRA_CHAO, Palette.PEDRA_BLOCO)
	var fill: StyleBoxFlat = _bar_box(Palette.PLANTA_BASE, Palette.PLANTA_BASE)
	_bar.add_theme_stylebox_override(&"background", back)
	_bar.add_theme_stylebox_override(&"fill", fill)
	col.add_child(_bar)
	_percent = UiStyle.label("0%", UiStyle.SIZE_BODY, Palette.NEUTRO_CLARO)
	col.add_child(_percent)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	_tip_text = LoadingTips.pick(rng)
	var tip_box: VBoxContainer = VBoxContainer.new()
	tip_box.add_theme_constant_override(&"separation", 6)
	tip_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	tip_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tip_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tip_box.custom_minimum_size = Vector2(TIP_WIDTH, 0.0)
	tip_box.offset_left = -TIP_WIDTH * 0.5
	tip_box.offset_right = TIP_WIDTH * 0.5
	tip_box.offset_bottom = -TIP_BOTTOM_MARGIN
	tip_box.offset_top = -TIP_BOTTOM_MARGIN
	_layer.add_child(tip_box)
	tip_box.add_child(UiStyle.label("DICA", UiStyle.SIZE_SMALL, Palette.CRISTAL_BASE))
	_tip = UiStyle.label(_tip_text, UiStyle.SIZE_BODY, Palette.NEUTRO_CLARO)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(TIP_WIDTH, 0.0)
	tip_box.add_child(_tip)


func _bar_box(bg: Color, border: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(UiStyle.BORDER)
	s.set_corner_radius_all(BAR_RADIUS)
	return s
