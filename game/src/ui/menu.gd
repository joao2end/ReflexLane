extends Control
## Main menu (D-047, D-010): choose the mode and the elo, then "Jogar".
## Navigation contract in tests/CONTRATO_menu_resultado.md.

signal scene_requested(next: Node)

const DEFAULT_MODE: String = "kiting"
const DEFAULT_ELO: String = "bronze"
const CONTROLS_SCENE: String = "res://src/ui/controles.tscn"
const OPTIONS_SCENE: String = "res://src/ui/opcoes.tscn"
const CONTROLS_BUTTON_SIZE: Vector2 = Vector2(320.0, 60.0)
const MODE_DESCRIPTIONS: Dictionary = {
	"kiting": "Fuja e ataque sem ser atingido: 5 fases",
	"farm": "Dê o último golpe nos minions por 5 minutos",
	"wave": "Controle a wave entre as torres: um objetivo por partida",
	"combos": "Execute o combo dentro da janela de tempo",
	"reflexo": "Desvie das habilidades: mede desvios e tempo de reação",
}
const WAVE_MODE: String = "wave"
const MODE_COMBOS: String = "combos"
const EXERCISE_BUTTON_SIZE: Vector2 = Vector2(320.0, 60.0)
const ELO_COLUMNS: int = 5
const MODE_BUTTON_SIZE: Vector2 = Vector2(296.0, 76.0)
const ELO_BUTTON_SIZE: Vector2 = Vector2(220.0, 60.0)
const PLAY_BUTTON_SIZE: Vector2 = Vector2(420.0, 84.0)
const SECTION_GAP: int = 28
const ROW_GAP: int = 16

var auto_navigate: bool = true

var _mode: String = DEFAULT_MODE
var _elo: String = DEFAULT_ELO
var _mode_buttons: Dictionary = {}
var _elo_buttons: Dictionary = {}
var _play_button: Button
var _objective: String = WaveObjectives.DEFAULT_OBJECTIVE
var _objective_buttons: Dictionary = {}
## Objective row, shown only with the Wave Control mode selected.
var _objective_box: Control
## D-049: exercise of the Combos mode ("" = the default, first in combos.tres).
var _exercise: String = ""
var _exercise_buttons: Dictionary = {}
var _exercise_box: VBoxContainer


func _ready() -> void:
	KeyBindings.new().apply()  # M6: saved controls apply from the main scene on
	UiStyle.full_rect(self)
	var highest: String = ProgressStore.new().highest_elo()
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


func select_objective(objective: String) -> void:
	if not WaveObjectives.is_objective(objective):
		return
	_objective = objective
	_refresh()


func get_objective() -> String:
	return _objective


func select_exercise(id: String) -> void:
	_exercise = id
	_refresh()


func get_exercise() -> String:
	return _exercise


func start() -> Node:
	var extra: Dictionary = {}
	if _mode == WAVE_MODE:
		extra["objective"] = _objective
	if _mode == MODE_COMBOS and _exercise != "":
		extra["exercise"] = _exercise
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
	_build_objectives(col)
	_build_exercises(col)

	col.add_child(UiStyle.label("Elo", UiStyle.SIZE_HEADING))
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
	col.add_child(grid)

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


## Wave Control objectives (D-012): one per match, chosen here.
func _build_objectives(col: VBoxContainer) -> void:
	_objective_box = VBoxContainer.new()
	_objective_box.add_child(UiStyle.label("Objetivo", UiStyle.SIZE_HEADING))
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", ROW_GAP)
	var group: ButtonGroup = ButtonGroup.new()
	for obj: String in WaveObjectives.OBJECTIVES:
		var b: Button = UiStyle.button(WaveObjectives.display_name(obj), UiStyle.SIZE_BODY, Palette.CRISTAL_BASE, true)
		b.button_group = group
		b.custom_minimum_size = ELO_BUTTON_SIZE
		b.pressed.connect(select_objective.bind(obj))
		row.add_child(b)
		_objective_buttons[obj] = b
	_objective_box.add_child(row)
	col.add_child(_objective_box)


## D-049: one toggle per exercise of combos.tres, shown only with Combos selected.
func _build_exercises(col: VBoxContainer) -> void:
	var table: ComboTable = ComboTable.load_table()
	if table == null or table.exercises.is_empty():
		return
	_exercise = table.exercises[0].id
	_exercise_box = VBoxContainer.new()
	_exercise_box.add_child(UiStyle.label("Exercício", UiStyle.SIZE_HEADING))
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", ROW_GAP)
	var group: ButtonGroup = ButtonGroup.new()
	for ex: ComboExercise in table.exercises:
		var b: Button = UiStyle.button(ex.display_name, UiStyle.SIZE_BODY, Palette.VAZIO_BASE, true)
		b.button_group = group
		b.custom_minimum_size = EXERCISE_BUTTON_SIZE
		b.pressed.connect(select_exercise.bind(ex.id))
		row.add_child(b)
		_exercise_buttons[ex.id] = b
	_exercise_box.add_child(row)
	col.add_child(_exercise_box)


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
	for obj: String in _objective_buttons:
		(_objective_buttons[obj] as Button).set_pressed_no_signal(obj == _objective)
	if _objective_box != null:
		_objective_box.visible = _mode == WAVE_MODE
	for id: String in _exercise_buttons:
		(_exercise_buttons[id] as Button).set_pressed_no_signal(id == _exercise)
	if _exercise_box != null:
		_exercise_box.visible = _mode == MODE_COMBOS
