extends Control
## Controls screen (M6 "remapear teclas", D-044, D-047): lists every action with its key;
## click a keyboard action and press the new key. Mouse actions are read only.
## Contract in tests/CONTRATO_controles_remap.md.

signal scene_requested(next: Node)

const ACTION_MENU_BACK: StringName = &"menu_back"
const ACTION_NAMES: Dictionary = {
	"move_command": "Mover / atacar",
	"select": "Selecionar",
	"attack_move": "Attack-move",
	"ability_q": "Habilidade Q (Deslize)",
	"ability_w": "Habilidade W (Correnteza)",
	"ability_e": "Habilidade E (Escudo da Maré)",
	"ability_r": "Habilidade R (Hora da Cheia)",
	"spell_d": "Feitiço D (Flash)",
	"spell_f": "Feitiço F (Curar)",
	"weapon_1": "Arma 1",
	"weapon_2": "Arma 2",
	"weapon_3": "Arma 3",
	"stop": "Parar",
	"center_camera": "Centralizar câmera (segurar)",
	"toggle_camera_lock": "Travar/soltar câmera",
	"camera_drag": "Mover câmera livre",
	"menu_back": "Voltar ao menu",
	"interact": "Interagir",
}
const MOUSE_TEXTS: Dictionary = {
	"move_command": "Clique direito",
	"select": "Clique esquerdo",
	"camera_drag": "Botão do meio (arrastar)",
}
const HINT_IDLE: String = "Clique numa ação e aperte a nova tecla   ·   Esc: voltar ao menu"
const HINT_WAITING: String = "Aperte a nova tecla para \"%s\"   ·   Esc: cancelar"
const HINT_FIXED: String = "Esc é fixo: volta ao menu (D-047)"
const GRID_COLUMNS: int = 4
const NAME_WIDTH: float = 400.0
const KEY_BUTTON_SIZE: Vector2 = Vector2(220.0, 56.0)
const BOTTOM_BUTTON_SIZE: Vector2 = Vector2(320.0, 72.0)
const SECTION_GAP: int = 28
const ROW_GAP: int = 14
const COLUMN_GAP: int = 24

var auto_navigate: bool = true

var _bindings: KeyBindings
var _buttons: Dictionary = {}
var _waiting: String = ""
## Release of the key just captured is swallowed too (Enter/Space must not click a button).
var _swallow_release: int = KEY_NONE
var _hint: Label
var _back_button: Button


func _init() -> void:
	_bindings = KeyBindings.new()


func _ready() -> void:
	UiStyle.full_rect(self)
	_build()
	_refresh()
	_back_button.grab_focus.call_deferred()


func get_actions() -> Array:
	var out: Array = []
	for a: String in Rules.MOUSE_ACTIONS:
		out.append(a)
	for a: String in Rules.KEY_ACTIONS:
		out.append(a)
	return out


func get_binding_text(action: String) -> String:
	if MOUSE_TEXTS.has(action):
		return str(MOUSE_TEXTS[action])
	if not Rules.KEY_ACTIONS.has(action):
		return ""
	return KeyBindings.key_label(_bindings.get_key(action))


func get_action_button(action: String) -> Button:
	return _buttons.get(action, null) as Button


func start_rebind(action: String) -> bool:
	if not KeyBindings.is_remappable(action):
		if action == String(ACTION_MENU_BACK) and _hint != null:
			_hint.text = HINT_FIXED
		return false
	_waiting = action
	_refresh()
	return true


func is_waiting() -> bool:
	return _waiting != ""


func get_waiting_action() -> String:
	return _waiting


func cancel_rebind() -> void:
	_waiting = ""
	_refresh()


func reset_defaults() -> void:
	_waiting = ""
	_bindings.reset()
	_bindings.apply()
	_bindings.save()
	_refresh()


func go_to_menu() -> void:
	var next: Node = Flow.build_menu()
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


## _input (before the GUI): while waiting, Space/Enter must become keys, not clicks.
func _input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null:
		return
	var code: int = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	if not k.pressed:
		if code == _swallow_release and code != KEY_NONE:
			_swallow_release = KEY_NONE
			get_viewport().set_input_as_handled()
		return
	if k.echo:
		if is_waiting():
			get_viewport().set_input_as_handled()
		return
	if is_waiting():
		get_viewport().set_input_as_handled()
		_swallow_release = code
		_capture(code)
		return
	if event.is_action_pressed(ACTION_MENU_BACK):
		get_viewport().set_input_as_handled()
		go_to_menu()


func _capture(code: int) -> void:
	var action: String = _waiting
	_waiting = ""
	if code != KeyBindings.RESERVED_KEY and _bindings.rebind(action, code):
		_bindings.apply()
		_bindings.save()
	_refresh()
	var b: Button = get_action_button(action)
	if b != null and b.is_inside_tree():
		b.grab_focus()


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

	col.add_child(UiStyle.label("Controles", UiStyle.SIZE_TITLE, Palette.AGUA_BASE))

	var grid: GridContainer = GridContainer.new()
	grid.columns = GRID_COLUMNS
	grid.add_theme_constant_override(&"h_separation", COLUMN_GAP)
	grid.add_theme_constant_override(&"v_separation", ROW_GAP)
	for action: String in get_actions():
		var name_label: Label = UiStyle.label(str(ACTION_NAMES.get(action, action)), UiStyle.SIZE_BODY)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		name_label.custom_minimum_size = Vector2(NAME_WIDTH, 0.0)
		grid.add_child(name_label)
		var b: Button = UiStyle.button("", UiStyle.SIZE_BODY, Palette.AGUA_BASE)
		b.custom_minimum_size = KEY_BUTTON_SIZE
		if Rules.KEY_ACTIONS.has(action):
			b.pressed.connect(_on_action_pressed.bind(action))
		else:
			b.disabled = true
			b.focus_mode = Control.FOCUS_NONE
			b.tooltip_text = "O mouse não é remapeável"
			b.add_theme_stylebox_override(&"disabled", UiStyle.box(Palette.PEDRA_CHAO, Palette.PEDRA_CHAO))
			b.add_theme_color_override(&"font_disabled_color",
				UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
		grid.add_child(b)
		_buttons[action] = b
	col.add_child(grid)

	_hint = UiStyle.label(HINT_IDLE, UiStyle.SIZE_SMALL, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
	col.add_child(_hint)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", COLUMN_GAP)
	var restore: Button = UiStyle.button("Restaurar padrão", UiStyle.SIZE_HEADING, Palette.CRISTAL_BASE)
	restore.custom_minimum_size = BOTTOM_BUTTON_SIZE
	restore.pressed.connect(reset_defaults)
	row.add_child(restore)
	_back_button = UiStyle.button("Voltar", UiStyle.SIZE_HEADING, Palette.PLANTA_BASE)
	_back_button.custom_minimum_size = BOTTOM_BUTTON_SIZE
	_back_button.pressed.connect(go_to_menu)
	row.add_child(_back_button)
	col.add_child(row)


func _on_action_pressed(action: String) -> void:
	start_rebind(action)


## Button texts follow the current keys; the action waiting for a key is highlighted.
func _refresh() -> void:
	for action: String in _buttons:
		var b: Button = _buttons[action] as Button
		b.text = get_binding_text(action)
		if b.disabled:
			continue
		var waiting: bool = action == _waiting
		b.add_theme_stylebox_override(&"normal", UiStyle.box(
			Palette.PEDRA_BLOCO if waiting else Palette.PEDRA_CHAO,
			Palette.AGUA_ACENTO if waiting else Palette.PEDRA_BLOCO,
			UiStyle.FOCUS_BORDER if waiting else UiStyle.BORDER))
	if _hint != null:
		_hint.text = HINT_WAITING % str(ACTION_NAMES.get(_waiting, _waiting)) if is_waiting() else HINT_IDLE
