extends Control
## Match history screen (D-054, backlog #13): the last SHOWN matches of a mode and
## the rating evolution chart. D-077: tabs only for Flow.MODE_SCENES (Kiting, Reflexo);
## saved records of removed modes stay in the file but are never shown. Reads the default ProgressStore when it enters the tree.
## Contract: tests/CONTRATO_progressao_historico.md.

signal scene_requested(next: Node)

const SHOWN: int = 10
const DEFAULT_MODE: String = "kiting"
const PANEL_WIDTH: float = 1100.0
const CHART_HEIGHT: float = 220.0
const MODE_BUTTON_SIZE: Vector2 = Vector2(220.0, 56.0)
const MENU_BUTTON_SIZE: Vector2 = Vector2(320.0, 64.0)
const DATE_WIDTH: float = 230.0
const RATING_WIDTH: float = 240.0
const SECTION_GAP: int = 16
const ROW_GAP: int = 2
const ROW_PAD: float = 4.0
## "AAAA-MM-DD  HH:MM" from the ISO date (seconds dropped).
const DATE_SHOWN_LENGTH: int = 17

var auto_navigate: bool = true

var _mode: String = DEFAULT_MODE
var _store: ProgressStore
var _mode_buttons: Dictionary = {}
var _chart: EvolutionChart
var _list: VBoxContainer
var _empty_label: Label
## D-096: the Survivor record, on the Kiting tab.
var _best_label: Label
var _menu_button: Button


func _ready() -> void:
	UiStyle.full_rect(self)
	_store = ProgressStore.new()
	_build()
	_refresh()
	_menu_button.grab_focus.call_deferred()


func select_mode(mode: String) -> void:
	if not Flow.MODE_SCENES.has(mode):
		return
	_mode = mode
	if is_node_ready():
		_refresh()


func get_mode() -> String:
	return _mode


func get_entries() -> Array:
	return _get_store().recent(_mode, SHOWN)


func get_series() -> Array:
	return _get_store().rating_indices(_mode)


func go_to_menu() -> void:
	var next: Node = Flow.build_menu()
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


func _get_store() -> ProgressStore:
	if _store == null:
		_store = ProgressStore.new()
	return _store


func _build() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Palette.NEUTRO_ESCURO
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UiStyle.full_rect(bg)

	var center: CenterContainer = CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	col.add_theme_constant_override(&"separation", SECTION_GAP)
	center.add_child(col)

	var muted: Color = UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)
	col.add_child(UiStyle.label("Histórico", UiStyle.SIZE_HEADING, Palette.AGUA_BASE))
	var modes: HBoxContainer = HBoxContainer.new()
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	modes.add_theme_constant_override(&"separation", SECTION_GAP)
	var group: ButtonGroup = ButtonGroup.new()
	for mode: String in Flow.MODE_SCENES:
		var b: Button = UiStyle.button(Flow.mode_name(mode), UiStyle.SIZE_BODY, Palette.AGUA_BASE, true)
		b.button_group = group
		b.custom_minimum_size = MODE_BUTTON_SIZE
		b.pressed.connect(select_mode.bind(mode))
		modes.add_child(b)
		_mode_buttons[mode] = b
	col.add_child(modes)

	col.add_child(UiStyle.label("Evolução da nota", UiStyle.SIZE_SMALL, muted))
	var chart_panel: PanelContainer = PanelContainer.new()
	chart_panel.add_theme_stylebox_override(&"panel", UiStyle.box(Palette.ARENA_CHAO, Palette.ARENA_LINHA))
	_chart = EvolutionChart.new()
	_chart.custom_minimum_size = Vector2(0.0, CHART_HEIGHT)
	chart_panel.add_child(_chart)
	col.add_child(chart_panel)

	_best_label = UiStyle.label("", UiStyle.SIZE_BODY, Palette.CRISTAL_BASE)
	col.add_child(_best_label)
	col.add_child(UiStyle.label("Últimas partidas", UiStyle.SIZE_SMALL, muted))
	_empty_label = UiStyle.label("Nenhuma partida ainda", UiStyle.SIZE_BODY, muted)
	col.add_child(_empty_label)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", ROW_GAP)
	col.add_child(_list)

	_menu_button = UiStyle.button("Menu", UiStyle.SIZE_BODY, Palette.AGUA_BASE)
	_menu_button.custom_minimum_size = MENU_BUTTON_SIZE
	_menu_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_button.pressed.connect(go_to_menu)
	col.add_child(_menu_button)


## Rebuilds the list and the chart for the current mode (only on mode change).
func _refresh() -> void:
	for mode: String in _mode_buttons:
		(_mode_buttons[mode] as Button).set_pressed_no_signal(mode == _mode)
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var entries: Array = get_entries()
	_empty_label.visible = entries.is_empty()
	for rec: Variant in entries:
		_list.add_child(_row(rec as Dictionary))
	_chart.set_series(get_series())
	var best: Dictionary = _get_store().survivor_best()
	var best_s: float = float(best.get("seconds", 0.0))
	_best_label.visible = _mode == MatchResult.MODE_KITING and best_s > 0.0
	_best_label.text = "Recorde do Survivor: %s  ·  %d abates" % [_clock_text(best_s), int(best.get("kills", 0))]


func _row(rec: Dictionary) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = UiStyle.box(Palette.ARENA_CHAO, Palette.ARENA_CHAO)
	style.content_margin_top = ROW_PAD
	style.content_margin_bottom = ROW_PAD
	panel.add_theme_stylebox_override(&"panel", style)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", SECTION_GAP)
	panel.add_child(row)
	var muted: Color = UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)
	var date_text: String = str(rec.get("date", "")).replace("T", "  ").left(DATE_SHOWN_LENGTH)
	var date: Label = UiStyle.label(date_text, UiStyle.SIZE_SMALL, muted)
	date.custom_minimum_size = Vector2(DATE_WIDTH, 0.0)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(date)
	var stats: Variant = rec.get("stats", {})
	var survivor: bool = stats is Dictionary and MatchResult.is_survivor(stats as Dictionary)
	var rating_text: String = Flow.submode_name(MatchResult.SUBMODE_SURVIVOR) if survivor \
		else Flow.elo_name(str(rec.get("rating", "")))
	var rating: Label = UiStyle.label(rating_text, UiStyle.SIZE_BODY, Palette.CRISTAL_BASE)
	rating.custom_minimum_size = Vector2(RATING_WIDTH, 0.0)
	rating.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(rating)
	var played_text: String = _detail(stats).trim_prefix("  ·  ") if survivor \
		else "jogado em %s%s" % [Flow.elo_name(str(rec.get("elo_played", ""))), _detail(stats)]
	var played: Label = UiStyle.label(played_text, UiStyle.SIZE_SMALL)
	played.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	played.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(played)
	return panel


## Short per-mode summary of the stats ("  ·  5/5 fases").
static func _detail(stats: Variant) -> String:
	if not (stats is Dictionary):
		return ""
	var d: Dictionary = stats as Dictionary
	if MatchResult.is_survivor(d):
		return "  ·  %s  ·  %d abates" % [_clock_text(float(d.get("seconds", 0.0))), int(d.get("kills", 0))]
	if d.has("phases_cleared"):
		var minutes: int = roundi(float(d.get("duration_s", EloScore.KITING_BASE_SECONDS)) / 60.0)
		var sub: String = str(d.get("submode", MatchResult.SUBMODE_MISTO))
		var sub_text: String = "" if sub == MatchResult.SUBMODE_MISTO else "  ·  " + Flow.submode_name(sub)
		return "%s  ·  %d min  ·  %d/%d fases" % [sub_text, minutes, int(d["phases_cleared"]), Rules.KITING_MAX_ENEMIES]
	return ""


static func _clock_text(seconds: float) -> String:
	var s: int = maxi(roundi(seconds), 0)
	return "%d:%02d" % [s / 60, s % 60]
