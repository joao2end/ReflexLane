extends Control
## D-063: graphics options screen. One CheckButton per option of GraphicsSettings
## (sun shadows, sky, depth of field, motion blur, D-076 glow and volumetric fog);
## toggling saves and applies at once
## to any open mode. "Voltar" / Esc go back to the menu (D-047).
## Contract in tests/CONTRATO_iluminacao_efeitos.md.

signal scene_requested(next: Node)

const ACTION_MENU_BACK: StringName = &"menu_back"
const OPTION_NAMES: Dictionary = {
	GraphicsSettings.SUN_SHADOWS: "Sombras do sol",
	GraphicsSettings.SKY: "Céu",
	GraphicsSettings.DOF: "Desfoque de profundidade",
	GraphicsSettings.MOTION_BLUR: "Motion blur",
	GraphicsSettings.GLOW: "Brilho do neon (glow)",
	GraphicsSettings.VOLUMETRIC_FOG: "Névoa volumétrica",
}
const OPTION_HINTS: Dictionary = {
	GraphicsSettings.SUN_SHADOWS: "Sombras suaves das unidades e do cenário",
	GraphicsSettings.SKY: "Céu procedural iluminando a cena",
	GraphicsSettings.DOF: "Borra só o fundo distante; a área de jogo fica nítida",
	GraphicsSettings.MOTION_BLUR: "Rastro leve no que se move rápido",
	GraphicsSettings.GLOW: "O neon do cenário brilha; o chão não",
	GraphicsSettings.VOLUMETRIC_FOG: "Névoa leve com raios de sol; a área de jogo fica visível",
}
const HINT: String = "Mudanças valem na hora e ficam salvas   ·   Esc: voltar ao menu"
const TOGGLE_SIZE: Vector2 = Vector2(560.0, 64.0)
const BACK_BUTTON_SIZE: Vector2 = Vector2(320.0, 72.0)
const SECTION_GAP: int = 28
const ROW_GAP: int = 14

var auto_navigate: bool = true

var _toggles: Dictionary = {}
var _back_button: Button


func _ready() -> void:
	UiStyle.full_rect(self)
	_build()
	_back_button.grab_focus.call_deferred()


func get_toggle(key: String) -> CheckButton:
	return _toggles.get(key, null) as CheckButton


func go_to_menu() -> void:
	var next: Node = Flow.build_menu()
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_MENU_BACK):
		get_viewport().set_input_as_handled()
		go_to_menu()


func _on_toggled(on: bool, key: String) -> void:
	var s: GraphicsSettings = GraphicsSettings.shared()
	s.set_enabled(key, on)
	s.save()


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

	col.add_child(UiStyle.label("Opções", UiStyle.SIZE_TITLE, Palette.AGUA_BASE))
	col.add_child(UiStyle.label("Gráficos", UiStyle.SIZE_HEADING))

	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override(&"separation", ROW_GAP)
	var s: GraphicsSettings = GraphicsSettings.shared()
	for key: String in GraphicsSettings.KEYS:
		var row: VBoxContainer = VBoxContainer.new()
		var b: CheckButton = _toggle(str(OPTION_NAMES[key]))
		b.set_pressed_no_signal(s.is_enabled(key))
		b.toggled.connect(_on_toggled.bind(key))
		row.add_child(b)
		var hint: Label = UiStyle.label(str(OPTION_HINTS[key]), UiStyle.SIZE_SMALL,
			UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(hint)
		list.add_child(row)
		_toggles[key] = b
	col.add_child(list)

	col.add_child(UiStyle.label(HINT, UiStyle.SIZE_SMALL, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))

	_back_button = UiStyle.button("Voltar", UiStyle.SIZE_HEADING, Palette.PLANTA_BASE)
	_back_button.custom_minimum_size = BACK_BUTTON_SIZE
	_back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back_button.pressed.connect(go_to_menu)
	col.add_child(_back_button)


## A CheckButton in the UiStyle look (same boxes and colors as UiStyle.button).
func _toggle(text: String) -> CheckButton:
	var b: CheckButton = CheckButton.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = TOGGLE_SIZE
	b.add_theme_font_size_override(&"font_size", UiStyle.SIZE_BODY)
	for c: StringName in [&"font_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(c, Palette.NEUTRO_CLARO)
	b.add_theme_color_override(&"font_hover_color", Palette.AGUA_ACENTO)
	b.add_theme_color_override(&"font_focus_color", Palette.AGUA_ACENTO)
	b.add_theme_stylebox_override(&"normal", UiStyle.box(Palette.ARENA_CHAO, Palette.ARENA_LINHA))
	b.add_theme_stylebox_override(&"pressed", UiStyle.box(Palette.ARENA_CHAO, Palette.AGUA_BASE))
	b.add_theme_stylebox_override(&"hover", UiStyle.box(Palette.ARENA_LINHA, Palette.AGUA_BASE))
	b.add_theme_stylebox_override(&"hover_pressed", UiStyle.box(Palette.ARENA_LINHA, Palette.AGUA_ACENTO))
	var focus: StyleBoxFlat = UiStyle.box(Palette.ARENA_CHAO, Palette.AGUA_ACENTO, UiStyle.FOCUS_BORDER)
	focus.draw_center = false
	b.add_theme_stylebox_override(&"focus", focus)
	b.pressed.connect(func() -> void: Sfx.play("ui_click"))  # D-058
	return b
