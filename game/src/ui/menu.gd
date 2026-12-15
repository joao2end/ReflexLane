extends Control
## Main menu (D-047, D-010, D-077): choose the mode (Kiting, D-114) and the elo, then "Jogar".
## Navigation contract in tests/CONTRATO_menu_resultado.md.

signal scene_requested(next: Node)

const DEFAULT_MODE: String = "kiting"
const DEFAULT_ELO: String = "bronze"
const CONTROLS_SCENE: String = "res://src/ui/controles.tscn"
const OPTIONS_SCENE: String = "res://src/ui/opcoes.tscn"
const CONTROLS_BUTTON_SIZE: Vector2 = Vector2(320.0, 60.0)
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
const ELO_COLUMNS: int = 5
const MODE_BUTTON_SIZE: Vector2 = Vector2(296.0, 76.0)
const ELO_BUTTON_SIZE: Vector2 = Vector2(220.0, 60.0)
const PLAY_BUTTON_SIZE: Vector2 = Vector2(420.0, 84.0)
const SECTION_GAP: int = 16
const ROW_GAP: int = 16

var auto_navigate: bool = true

var _mode: String = DEFAULT_MODE
var _elo: String = DEFAULT_ELO
var _mode_buttons: Dictionary = {}
var _elo_buttons: Dictionary = {}
var _duration: int = DEFAULT_DURATION
var _duration_buttons: Dictionary = {}
var _duration_box: Control
var _submode: String = DEFAULT_SUBMODE
var _submode_buttons: Dictionary = {}
var _submode_box: Control
var _elo_box: Control
var _play_button: Button


func _ready() -> void:
	KeyBindings.new().apply()  # M6: saved controls apply from the main scene on
	MusicDirector.play_menu_track()  # D-124: the menu theme (crossfade from the match)
	UiStyle.full_rect(self)
	var store: ProgressStore = ProgressStore.new()
	_duration = store.kiting_minutes()
	_submode = store.kiting_submode()
	var highest: String = store.highest_elo()
	if highest != "":
		_elo = highest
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


func select_elo(elo: String) -> void:
	if not Rules.ELOS.has(elo):
		return
	_elo = elo
	_refresh()


func get_elo() -> String:
	return _elo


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
	var next: Node = Flow.build_mode(_mode, _elo, extra)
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
	var bg: ColorRect = ColorRect.new()
	bg.color = Palette.NEUTRO_ESCURO
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	UiStyle.full_rect(bg)

	var center: CenterContainer = CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", SECTION_GAP)
	center.add_child(col)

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

	_elo_box = VBoxContainer.new()
	_elo_box.add_theme_constant_override(&"separation", SECTION_GAP)
	_elo_box.add_child(UiStyle.label("Elo", UiStyle.SIZE_HEADING))
	var grid: GridContainer = GridContainer.new()
	grid.columns = ELO_COLUMNS
	grid.add_theme_constant_override(&"h_separation", ROW_GAP)
	grid.add_theme_constant_override(&"v_separation", ROW_GAP)
	var elo_group: ButtonGroup = ButtonGroup.new()
	for elo: String in Rules.ELOS:
		var b: Button = UiStyle.button(Flow.elo_name(elo), UiStyle.SIZE_BODY, Palette.CRISTAL_BASE, true)
		b.button_group = elo_group
		b.custom_minimum_size = ELO_BUTTON_SIZE
		b.pressed.connect(select_elo.bind(elo))
		grid.add_child(b)
		_elo_buttons[elo] = b
	_elo_box.add_child(grid)
	col.add_child(_elo_box)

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
	col.add_child(extras)

	col.add_child(UiStyle.label("Setas: navegar   ·   Enter: escolher   ·   Esc na partida: voltar ao menu",
		UiStyle.SIZE_SMALL, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))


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
	for elo: String in _elo_buttons:
		(_elo_buttons[elo] as Button).set_pressed_no_signal(elo == _elo)
	for minutes: int in _duration_buttons:
		(_duration_buttons[minutes] as Button).set_pressed_no_signal(minutes == _duration)
	for id: String in _submode_buttons:
		(_submode_buttons[id] as Button).set_pressed_no_signal(id == _submode)
	var kiting: bool = _mode == "kiting"
	# D-096: the Survivor has neither a duration nor an elo.
	var survivor: bool = kiting and _submode == KitingRun.SUBMODE_SURVIVOR
	_submode_box.visible = kiting
	_duration_box.visible = kiting and not survivor
	_elo_box.visible = not survivor
