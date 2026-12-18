extends Control
## Main menu (D-047, D-010, D-077): choose the mode (Kiting, D-114) and the difficulty level
## (D-136: Facil, Medio, Dificil, Expert; the last choice is remembered in the save), then "Jogar".
## Navigation contract in tests/CONTRATO_menu_resultado.md.
## D-122: live 3D background (menu_fundo.tscn) behind a translucent panel holding the title
## and the buttons, and "Sair" (closes the game after "Sair do jogo?"; Esc cancels).
## Contract: tests/CONTRATO_menu_d122.md.

signal scene_requested(next: Node)

const DEFAULT_MODE: String = "kiting"
const CONTROLS_SCENE: String = "res://src/ui/controles.tscn"
const OPTIONS_SCENE: String = "res://src/ui/opcoes.tscn"
const CONTROLS_BUTTON_SIZE: Vector2 = Vector2(250.0, 60.0)
const BACKGROUND_SCENE: String = "res://src/ui/menu_fundo.tscn"
const ACTION_BACK: StringName = &"menu_back"
## D-122: the panel over the live background (alpha keeps the text readable on any frame).
const PANEL_ALPHA: float = 0.88
const PANEL_PAD: Vector2 = Vector2(40.0, 26.0)
## The panel sits on the left; the clearing of the background shows on the right.
const PANEL_MARGIN_LEFT: int = 72
const DIM_ALPHA: float = 0.55
const QUIT_TEXT: String = "Sair do jogo?"
const QUIT_LAYER: int = 5
## Room (px) kept around the dialog when it has to shrink to fit.
const QUIT_FIT_MARGIN: Vector2 = Vector2(32.0, 32.0)
const QUIT_BUTTON_SIZE: Vector2 = Vector2(200.0, 64.0)
const MODE_DESCRIPTIONS: Dictionary = {
	"kiting": "Fuja e ataque sem ser atingido: 5 fases",
}
## D-094: Kiting training length options, in minutes.
const DURATIONS: Array[int] = [1, 2, 3, 5, 10]
const DEFAULT_DURATION: int = 5
const DURATION_BUTTON_SIZE: Vector2 = Vector2(150.0, 60.0)
## D-096: Kiting submodes (KitingRun.SUBMODES), shown only with the Kiting.
const SUBMODES: Array[String] = ["misto", "range", "melee", "survivor"]
const DEFAULT_SUBMODE: String = "misto"
const SUBMODE_BUTTON_SIZE: Vector2 = Vector2(190.0, 60.0)
const MODE_BUTTON_SIZE: Vector2 = Vector2(296.0, 76.0)
const LEVEL_BUTTON_SIZE: Vector2 = Vector2(190.0, 60.0)
const PLAY_BUTTON_SIZE: Vector2 = Vector2(420.0, 84.0)
const SECTION_GAP: int = 16
const ROW_GAP: int = 16

var auto_navigate: bool = true

var _mode: String = DEFAULT_MODE
var _level: String = Difficulty.DEFAULT_LEVEL
var _mode_buttons: Dictionary = {}
var _level_buttons: Dictionary = {}
var _duration: int = DEFAULT_DURATION
var _duration_buttons: Dictionary = {}
var _duration_box: Control
var _submode: String = DEFAULT_SUBMODE
var _submode_buttons: Dictionary = {}
var _submode_box: Control
var _level_box: Control
var _play_button: Button
var _background: Node
var _panel: PanelContainer
var _quit_dialog: Control
var _quit_no: Button
var _quit_button: Button
var _confirming_quit: bool = false
var _quit_center: CenterContainer
var _quit_panel: PanelContainer


func _ready() -> void:
	KeyBindings.new().apply()  # M6: saved controls apply from the main scene on
	MusicDirector.play_menu_track()  # D-124: the menu theme (crossfade from the match)
	UiStyle.full_rect(self)
	var store: ProgressStore = ProgressStore.new()
	_duration = store.kiting_minutes()
	_submode = store.kiting_submode()
	_level = store.kiting_level()
	_build()
	_refresh()
	_play_button.grab_focus.call_deferred()


func select_mode(mode: String) -> void:
	if not Flow.MODE_SCENES.has(mode):
		return
	_mode = mode
	_refresh()


func get_mode() -> String:
	return _mode


## D-136: picks the difficulty level and saves it right away (unknown ids are ignored).
func select_level(id: String) -> void:
	if not Difficulty.has_level(id):
		return
	_level = id
	ProgressStore.new().set_kiting_level(id)
	_refresh()


func get_level() -> String:
	return _level


## D-094: picks the Kiting training length and saves it right away.
func select_duration(minutes: int) -> void:
	if not DURATIONS.has(minutes):
		return
	_duration = minutes
	ProgressStore.new().set_kiting_minutes(minutes)
	_refresh()


func get_duration() -> int:
	return _duration


## D-096: picks the Kiting submode and saves it right away (unknown ids are ignored).
func select_submode(id: String) -> void:
	if not SUBMODES.has(id):
		return
	_submode = id
	ProgressStore.new().set_kiting_submode(id)
	_refresh()


func get_submode() -> String:
	return _submode


func start() -> Node:
	var extra: Dictionary = Flow.play_extra(_mode, float(_duration) * 60.0,
		_submode if _mode == "kiting" else "")
	var next: Node = Flow.build_mode(_mode, _level, extra)
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)
	return next


## Opens the match history screen (D-054).
func open_history() -> Node:
	var packed: PackedScene = load(Flow.HISTORY_SCENE) as PackedScene
	var next: Node = packed.instantiate() if packed != null else null
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)
	return next


## M6: opens the controls screen (remap keys).
func open_controls() -> Node:
	var packed: PackedScene = load(CONTROLS_SCENE) as PackedScene
	var next: Node = packed.instantiate() if packed != null else null
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)
	return next


## D-063: opens the options screen (graphics effects on/off).
func open_options() -> Node:
	var packed: PackedScene = load(OPTIONS_SCENE) as PackedScene
	var next: Node = packed.instantiate() if packed != null else null
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)
	return next


func _build() -> void:
	var packed_bg: PackedScene = load(BACKGROUND_SCENE) as PackedScene
	if packed_bg != null:
		_background = packed_bg.instantiate()
		add_child(_background)

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", PANEL_MARGIN_LEFT)
	add_child(margin)
	UiStyle.full_rect(margin)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	_panel = PanelContainer.new()
	_panel.name = "Painel"
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style: StyleBoxFlat = UiStyle.box(UiStyle.with_alpha(Palette.NEUTRO_ESCURO, PANEL_ALPHA), Palette.PEDRA_BLOCO)
	style.content_margin_left = PANEL_PAD.x
	style.content_margin_right = PANEL_PAD.x
	style.content_margin_top = PANEL_PAD.y
	style.content_margin_bottom = PANEL_PAD.y
	_panel.add_theme_stylebox_override(&"panel", style)
	row.add_child(_panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", SECTION_GAP)
	_panel.add_child(col)

	var head: VBoxContainer = VBoxContainer.new()
	head.add_child(UiStyle.label("REFLEX LANE", UiStyle.SIZE_TITLE, Palette.AGUA_BASE))
	head.add_child(UiStyle.label("Treino de mecânicas de MOBA", UiStyle.SIZE_BODY,
		UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))
	col.add_child(head)

	col.add_child(UiStyle.label("Modo", UiStyle.SIZE_HEADING))
	var modes: HBoxContainer = HBoxContainer.new()
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	modes.add_theme_constant_override(&"separation", ROW_GAP)
	var mode_group: ButtonGroup = ButtonGroup.new()
	for mode: String in Flow.MODE_SCENES:
		var box: VBoxContainer = VBoxContainer.new()
		var b: Button = UiStyle.button(Flow.mode_name(mode), UiStyle.SIZE_HEADING, Palette.AGUA_BASE, true)
		b.button_group = mode_group
		b.custom_minimum_size = MODE_BUTTON_SIZE
		b.pressed.connect(select_mode.bind(mode))
		box.add_child(b)
		var desc: Label = UiStyle.label(str(MODE_DESCRIPTIONS.get(mode, "")), UiStyle.SIZE_SMALL,
			UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(MODE_BUTTON_SIZE.x, 0.0)
		box.add_child(desc)
		modes.add_child(box)
		_mode_buttons[mode] = b
	col.add_child(modes)

	_submode_box = VBoxContainer.new()
	_submode_box.add_child(UiStyle.label("Submodo", UiStyle.SIZE_HEADING))
	var submodes: HBoxContainer = HBoxContainer.new()
	submodes.alignment = BoxContainer.ALIGNMENT_CENTER
	submodes.add_theme_constant_override(&"separation", ROW_GAP)
	var submode_group: ButtonGroup = ButtonGroup.new()
	for id: String in SUBMODES:
		var b: Button = UiStyle.button(Flow.submode_name(id), UiStyle.SIZE_BODY, Palette.CRISTAL_ACENTO, true)
		b.button_group = submode_group
		b.custom_minimum_size = SUBMODE_BUTTON_SIZE
		b.pressed.connect(select_submode.bind(id))
		submodes.add_child(b)
		_submode_buttons[id] = b
	_submode_box.add_child(submodes)
	col.add_child(_submode_box)

	_duration_box = VBoxContainer.new()
	_duration_box.add_child(UiStyle.label("Duração do treino", UiStyle.SIZE_HEADING))
	var durations: HBoxContainer = HBoxContainer.new()
	durations.alignment = BoxContainer.ALIGNMENT_CENTER
	durations.add_theme_constant_override(&"separation", ROW_GAP)
	var duration_group: ButtonGroup = ButtonGroup.new()
	for minutes: int in DURATIONS:
		var b: Button = UiStyle.button("%d min" % minutes, UiStyle.SIZE_BODY, Palette.PLANTA_BASE, true)
		b.button_group = duration_group
		b.custom_minimum_size = DURATION_BUTTON_SIZE
		b.pressed.connect(select_duration.bind(minutes))
		durations.add_child(b)
		_duration_buttons[minutes] = b
	_duration_box.add_child(durations)
	col.add_child(_duration_box)

	_level_box = VBoxContainer.new()
	_level_box.add_child(UiStyle.label("Dificuldade", UiStyle.SIZE_HEADING))
	var levels: HBoxContainer = HBoxContainer.new()
	levels.alignment = BoxContainer.ALIGNMENT_CENTER
	levels.add_theme_constant_override(&"separation", ROW_GAP)
	var level_group: ButtonGroup = ButtonGroup.new()
	for id: String in Difficulty.levels():
		var b: Button = UiStyle.button(Flow.level_name(id), UiStyle.SIZE_BODY, Palette.CRISTAL_BASE, true)
		b.button_group = level_group
		b.custom_minimum_size = LEVEL_BUTTON_SIZE
		b.pressed.connect(select_level.bind(id))
		levels.add_child(b)
		_level_buttons[id] = b
	_level_box.add_child(levels)
	col.add_child(_level_box)

	_play_button = UiStyle.button("Jogar", UiStyle.SIZE_HEADING, Palette.PLANTA_BASE)
	_play_button.custom_minimum_size = PLAY_BUTTON_SIZE
	_play_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play_button.add_theme_stylebox_override(&"normal", UiStyle.box(Palette.PLANTA_BASE, Palette.PLANTA_BASE))
	_play_button.add_theme_stylebox_override(&"hover", UiStyle.box(Palette.PLANTA_BASE, Palette.AGUA_ACENTO))
	for c: StringName in [&"font_color", &"font_hover_color", &"font_focus_color"]:
		_play_button.add_theme_color_override(c, Palette.NEUTRO_ESCURO)
	_play_button.pressed.connect(_on_play_pressed)
	col.add_child(_play_button)
	var extras: HBoxContainer = HBoxContainer.new()
	extras.alignment = BoxContainer.ALIGNMENT_CENTER
	extras.add_theme_constant_override(&"separation", ROW_GAP)
	var history_button: Button = UiStyle.button("Histórico", UiStyle.SIZE_BODY, Palette.AGUA_BASE)
	history_button.custom_minimum_size = CONTROLS_BUTTON_SIZE
	history_button.pressed.connect(_on_history_pressed)
	extras.add_child(history_button)
	var controls: Button = UiStyle.button("Controles", UiStyle.SIZE_BODY, Palette.AGUA_BASE)
	controls.custom_minimum_size = CONTROLS_BUTTON_SIZE
	controls.pressed.connect(_on_controls_pressed)
	extras.add_child(controls)
	var options: Button = UiStyle.button("Opções", UiStyle.SIZE_BODY, Palette.AGUA_BASE)
	options.custom_minimum_size = CONTROLS_BUTTON_SIZE
	options.pressed.connect(_on_options_pressed)
	extras.add_child(options)
	_quit_button = UiStyle.button("Sair", UiStyle.SIZE_BODY, Palette.TIME_INIMIGO)
	_quit_button.custom_minimum_size = CONTROLS_BUTTON_SIZE
	_quit_button.pressed.connect(press_quit)
	extras.add_child(_quit_button)
	col.add_child(extras)

	col.add_child(UiStyle.label("Setas: navegar   ·   Enter: escolher   ·   Esc na partida: pausar",
		UiStyle.SIZE_SMALL, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))
	_build_quit_dialog()


## D-122: "Sair do jogo?" with Nao (focused) and Sim, over a dimmed menu; hidden until "Sair".
func _build_quit_dialog() -> void:
	_quit_dialog = Control.new()
	_quit_dialog.name = "SairDialogo"
	_quit_dialog.visible = false
	# Own layer: anchored to the viewport, not to the menu (which may be taller than it).
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "SairCamada"
	layer.layer = QUIT_LAYER
	add_child(layer)
	layer.add_child(_quit_dialog)
	UiStyle.full_rect(_quit_dialog)
	var dim: ColorRect = ColorRect.new()
	dim.color = UiStyle.with_alpha(Palette.NEUTRO_ESCURO, DIM_ALPHA)
	_quit_dialog.add_child(dim)
	UiStyle.full_rect(dim)
	var center: CenterContainer = CenterContainer.new()
	_quit_dialog.add_child(center)
	_quit_center = center
	var panel: PanelContainer = PanelContainer.new()
	_quit_panel = panel
	var style: StyleBoxFlat = UiStyle.box(Palette.NEUTRO_ESCURO, Palette.AGUA_BASE)
	style.set_content_margin_all(UiStyle.PANEL_PAD)
	panel.add_theme_stylebox_override(&"panel", style)
	center.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", SECTION_GAP * 2)
	panel.add_child(col)
	col.add_child(UiStyle.label(QUIT_TEXT, UiStyle.SIZE_HEADING, Palette.AGUA_BASE))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", ROW_GAP)
	col.add_child(buttons)
	_quit_no = UiStyle.button("Não", UiStyle.SIZE_BODY, Palette.PLANTA_BASE)
	_quit_no.custom_minimum_size = QUIT_BUTTON_SIZE
	_quit_no.pressed.connect(cancel_quit)
	buttons.add_child(_quit_no)
	var yes: Button = UiStyle.button("Sim", UiStyle.SIZE_BODY, Palette.TIME_INIMIGO)
	yes.custom_minimum_size = QUIT_BUTTON_SIZE
	yes.pressed.connect(confirm_quit)
	buttons.add_child(yes)


## D-122: the live 3D background (instance of menu_fundo.tscn).
func get_background() -> Node:
	return _background


## D-122: the translucent panel behind the title and the buttons.
func get_content_panel() -> Control:
	return _panel


func get_quit_dialog() -> Control:
	return _quit_dialog


func is_confirming_quit() -> bool:
	return _confirming_quit


## "Sair": asks "Sair do jogo?" (nothing closes yet).
func press_quit() -> void:
	if _confirming_quit:
		return
	_confirming_quit = true
	_quit_dialog.visible = true
	_fit_quit_dialog()
	_quit_no.grab_focus.call_deferred()


func cancel_quit() -> void:
	if not _confirming_quit:
		return
	_confirming_quit = false
	_quit_dialog.visible = false
	_quit_button.grab_focus.call_deferred()


## "Sim": closes the game (Flow.request_quit; tests inject Flow.quit_hook).
func confirm_quit() -> void:
	if not _confirming_quit:
		return
	_confirming_quit = false
	_quit_dialog.visible = false
	Flow.request_quit(self)


## Scales the dialog down when the visible area is smaller than it (never up).
func _fit_quit_dialog() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var need: Vector2 = _quit_panel.get_combined_minimum_size() + QUIT_FIT_MARGIN
	var k: float = minf(1.0, minf(view.x / need.x, view.y / need.y))
	_quit_center.scale = Vector2(k, k)
	_quit_center.position = Vector2.ZERO
	_quit_center.size = view / k


func _input(event: InputEvent) -> void:
	if _confirming_quit and event.is_action_pressed(ACTION_BACK):
		get_viewport().set_input_as_handled()
		cancel_quit()


func _on_play_pressed() -> void:
	start()


func _on_history_pressed() -> void:
	open_history()


func _on_controls_pressed() -> void:
	open_controls()


func _on_options_pressed() -> void:
	open_options()


## Shows the current choice on the toggle buttons.
func _refresh() -> void:
	for mode: String in _mode_buttons:
		(_mode_buttons[mode] as Button).set_pressed_no_signal(mode == _mode)
	for id: String in _level_buttons:
		(_level_buttons[id] as Button).set_pressed_no_signal(id == _level)
	for minutes: int in _duration_buttons:
		(_duration_buttons[minutes] as Button).set_pressed_no_signal(minutes == _duration)
	for id: String in _submode_buttons:
		(_submode_buttons[id] as Button).set_pressed_no_signal(id == _submode)
	var kiting: bool = _mode == "kiting"
	# D-096: the Survivor has neither a duration nor a difficulty level.
	var survivor: bool = kiting and _submode == KitingRun.SUBMODE_SURVIVOR
	_submode_box.visible = kiting
	_duration_box.visible = kiting and not survivor
	_level_box.visible = not survivor
