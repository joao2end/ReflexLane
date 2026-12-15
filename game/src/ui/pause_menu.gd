class_name PauseMenu
extends Control
## D-102: pause menu of the Kiting (Continuar / Opcoes / Sair para o
## menu, the last one with a confirmation; D-122: Sair do jogo, also confirmed). The pause belongs to the mode (never
## get_tree().paused, D-060): `engage` freezes the mode's children by switching their
## process_mode to DISABLED and lowers the music; `release` undoes both.
## Contract: tests/CONTRATO_pausa_esc.md.

signal continue_requested
signal quit_confirmed

const OPTIONS_SCENE: String = "res://src/ui/opcoes.tscn"
const LAYER: int = 8
## How much the music loses while paused (dB).
const MUSIC_DUCK_DB: float = 8.0
const PANEL_SIZE: Vector2 = Vector2(560.0, 0.0)
const BUTTON_SIZE: Vector2 = Vector2(440.0, 72.0)
const COL_GAP: int = 18
const PANEL_ALPHA: float = 0.8
const DIM_ALPHA: float = 0.6
const TEXT_CONFIRM: String = "Sair para o menu?"
const TEXT_CONFIRM_BODY: String = "A partida será abandonada e não conta para o elo."
## D-122: closing the game from the pause.
const TEXT_EXIT_GAME: String = "Sair do jogo"
const TEXT_EXIT_CONFIRM: String = "Sair do jogo?"

var _frozen: Dictionary = {}
## Several menus can be paused at once (tests): the volume before the first duck is kept.
static var _duck_depth: int = 0
static var _duck_base: float = 0.0
var _ducked: bool = false
var _main: Control
var _confirm: Control
var _options: Node
var _continue_button: Button
var _cancel_button: Button
var _confirming: bool = false
var _exit_confirm: Control
var _exit_no_button: Button
var _confirming_exit: bool = false


## Builds a PauseMenu in its own CanvasLayer under `mode_root` (hidden until `engage`).
static func attach(mode_root: Node) -> PauseMenu:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "PauseLayer"
	layer.layer = LAYER
	var menu: PauseMenu = PauseMenu.new()
	menu.name = "PauseMenu"
	layer.add_child(menu)
	mode_root.add_child(layer)
	return menu


func _ready() -> void:
	UiStyle.full_rect(self)
	visible = false
	_build()


func is_confirming_quit() -> bool:
	return _confirming


func is_options_open() -> bool:
	return _options != null and is_instance_valid(_options)


func press_continue() -> void:
	continue_requested.emit()


func press_options() -> void:
	if is_options_open() or not visible:
		return
	var packed: PackedScene = load(OPTIONS_SCENE) as PackedScene
	if packed == null:
		return
	_options = packed.instantiate()
	_options.set(&"auto_navigate", false)
	_options.connect(&"scene_requested", _on_options_back)
	_main.visible = false
	add_child(_options)


func press_quit() -> void:
	if not visible or is_options_open():
		return
	_confirming = true
	_main.visible = false
	_confirm.visible = true
	_cancel_button.grab_focus.call_deferred()


func cancel_quit() -> void:
	if not _confirming:
		return
	_confirming = false
	_confirm.visible = false
	_main.visible = true
	_continue_button.grab_focus.call_deferred()


func confirm_quit() -> void:
	if not _confirming:
		return
	_confirming = false
	restore_music()
	quit_confirmed.emit()


## D-122: "Sair do jogo" asks "Sair do jogo?" (Sim / Nao); Sim goes through Flow.request_quit.
func is_confirming_exit_game() -> bool:
	return _confirming_exit


func press_exit_game() -> void:
	if not visible or is_options_open() or _confirming:
		return
	_confirming_exit = true
	_main.visible = false
	_exit_confirm.visible = true
	_exit_no_button.grab_focus.call_deferred()


func cancel_exit_game() -> void:
	if not _confirming_exit:
		return
	_confirming_exit = false
	_exit_confirm.visible = false
	_main.visible = true
	_continue_button.grab_focus.call_deferred()


func confirm_exit_game() -> void:
	if not _confirming_exit:
		return
	_confirming_exit = false
	Flow.request_quit(self)


## ESC inside the pause: closes the Opcoes, cancels a confirmation, or asks to continue.
func handle_back() -> void:
	if is_options_open():
		close_options()
	elif _confirming:
		cancel_quit()
	elif _confirming_exit:
		cancel_exit_game()
	else:
		continue_requested.emit()


func close_options() -> void:
	if not is_options_open():
		return
	_options.hide()
	_options.queue_free()
	_options = null
	_main.visible = true
	_continue_button.grab_focus.call_deferred()


func _on_options_back(next: Node) -> void:
	if next != null:
		next.free()  # the Opcoes' "go to the menu" is only "close" here
	close_options()


## Freezes `mode`'s children (but this menu), ducks the music and shows the menu.
func engage(mode: Node) -> void:
	_frozen.clear()
	var own_layer: Node = get_parent()
	for child: Node in mode.get_children():
		if child == own_layer:
			continue
		_frozen[child] = child.process_mode
		child.process_mode = Node.PROCESS_MODE_DISABLED
	_confirming = false
	_confirm.visible = false
	_confirming_exit = false
	_exit_confirm.visible = false
	_main.visible = true
	visible = true
	var p: AudioStreamPlayer = MusicDirector.get_player()
	if p != null and not _ducked:
		if _duck_depth == 0:
			_duck_base = p.volume_db
			p.volume_db = _duck_base - MUSIC_DUCK_DB
		_duck_depth += 1
		_ducked = true
	_continue_button.grab_focus.call_deferred()


## Unfreezes the mode, brings the music back and hides the menu.
func release() -> void:
	close_options()
	for child: Variant in _frozen:
		if is_instance_valid(child):
			(child as Node).process_mode = _frozen[child] as Node.ProcessMode
	_frozen.clear()
	_confirming = false
	_confirming_exit = false
	_exit_confirm.visible = false
	visible = false
	restore_music()


func restore_music() -> void:
	if not _ducked:
		return
	_ducked = false
	_duck_depth -= 1
	var p: AudioStreamPlayer = MusicDirector.get_player()
	if p != null and _duck_depth == 0:
		p.volume_db = _duck_base


func _exit_tree() -> void:
	restore_music()


func _build() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = UiStyle.with_alpha(Palette.NEUTRO_ESCURO, DIM_ALPHA)
	add_child(dim)
	UiStyle.full_rect(dim)
	var center: CenterContainer = CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = UiStyle.box(UiStyle.with_alpha(Palette.PEDRA_CHAO, PANEL_ALPHA), Palette.AGUA_BASE)
	style.set_content_margin_all(UiStyle.PANEL_PAD)
	panel.add_theme_stylebox_override(&"panel", style)
	panel.custom_minimum_size = PANEL_SIZE
	center.add_child(panel)
	var holder: VBoxContainer = VBoxContainer.new()
	panel.add_child(holder)

	_main = _column()
	holder.add_child(_main)
	_main.add_child(UiStyle.label("Pausado", UiStyle.SIZE_TITLE, Palette.AGUA_BASE))
	_continue_button = _button("Continuar", Palette.PLANTA_BASE, press_continue)
	_main.add_child(_continue_button)
	_main.add_child(_button("Opções", Palette.AGUA_BASE, press_options))
	_main.add_child(_button("Sair para o menu", Palette.TIME_INIMIGO, press_quit))
	_main.add_child(_button(TEXT_EXIT_GAME, Palette.TIME_INIMIGO, press_exit_game))
	_main.add_child(UiStyle.label("Esc: continuar", UiStyle.SIZE_SMALL,
			UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))

	_confirm = _column()
	_confirm.visible = false
	holder.add_child(_confirm)
	_confirm.add_child(UiStyle.label(TEXT_CONFIRM, UiStyle.SIZE_HEADING, Palette.AGUA_BASE))
	var body: Label = UiStyle.label(TEXT_CONFIRM_BODY, UiStyle.SIZE_BODY)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(BUTTON_SIZE.x, 0.0)
	_confirm.add_child(body)
	_cancel_button = _button("Voltar", Palette.PLANTA_BASE, cancel_quit)
	_confirm.add_child(_cancel_button)
	_confirm.add_child(_button("Sim, sair", Palette.TIME_INIMIGO, confirm_quit))

	_exit_confirm = _column()
	_exit_confirm.visible = false
	holder.add_child(_exit_confirm)
	_exit_confirm.add_child(UiStyle.label(TEXT_EXIT_CONFIRM, UiStyle.SIZE_HEADING, Palette.AGUA_BASE))
	_exit_no_button = _button("Não", Palette.PLANTA_BASE, cancel_exit_game)
	_exit_confirm.add_child(_exit_no_button)
	_exit_confirm.add_child(_button("Sim", Palette.TIME_INIMIGO, confirm_exit_game))


func _column() -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", COL_GAP)
	return col


func _button(text: String, accent: Color, action: Callable) -> Button:
	var b: Button = UiStyle.button(text, UiStyle.SIZE_HEADING, accent)
	b.custom_minimum_size = BUTTON_SIZE
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	return b
