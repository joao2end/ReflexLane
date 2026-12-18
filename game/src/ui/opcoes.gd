extends Control
## D-063: graphics options screen. One CheckButton per option of GraphicsSettings
## (sun shadows, sky, depth of field, motion blur, D-076 glow and volumetric fog);
## toggling saves and applies at once
## to any open mode. "Voltar" / Esc go back to the menu (D-047).
## D-080: an audio column with music and effects volume sliders and a mute toggle
## (AudioSettings: applied to the buses and saved at once).
## Contracts in tests/CONTRATO_iluminacao_efeitos.md and tests/CONTRATO_musica.md.

signal scene_requested(next: Node)

const ACTION_MENU_BACK: StringName = &"menu_back"
const OPTION_NAMES: Dictionary = {
	GraphicsSettings.SUN_SHADOWS: "Sombras do sol",
	GraphicsSettings.SKY: "Céu",
	GraphicsSettings.DOF: "Desfoque de profundidade",
	GraphicsSettings.MOTION_BLUR: "Motion blur",
	GraphicsSettings.GLOW: "Brilho do neon (glow)",
	GraphicsSettings.VOLUMETRIC_FOG: "Névoa volumétrica",
	GraphicsSettings.VSYNC: "Sincronia vertical (VSync)",
	GraphicsSettings.CAMERA_SHAKE: "Tremor de câmera",
}
const OPTION_HINTS: Dictionary = {
	GraphicsSettings.SUN_SHADOWS: "Sombras suaves das unidades e do cenário",
	GraphicsSettings.SKY: "Céu procedural iluminando a cena",
	GraphicsSettings.DOF: "Borra só o fundo distante; a área de jogo fica nítida",
	GraphicsSettings.MOTION_BLUR: "Rastro leve no que se move rápido",
	GraphicsSettings.GLOW: "O neon do cenário brilha; o chão não",
	GraphicsSettings.VOLUMETRIC_FOG: "Névoa leve com raios de sol; a área de jogo fica visível",
	GraphicsSettings.VSYNC: "Sem rasgos na imagem e com limite de quadros",
	GraphicsSettings.CAMERA_SHAKE: "Tremor leve da câmera ao acertar um inimigo",
}
const VOLUME_NAMES: Dictionary = {
	AudioSettings.MUSIC: "Volume da música",
	AudioSettings.SFX: "Volume dos efeitos",
}
const MUTE_TEXT: String = "Sem som (mudo)"
## D-150: performance metrics file on the player's PC (on by default).
const METRICS_NAME: String = "Registrar métricas de desempenho"
const METRICS_HINT: String = "Grava FPS, CPU e GPU em arquivo para achar travadas"
## D-155: click marker on the ground (on by default).
const MARKER_NAME: String = "Marcador de clique no chão"
const MARKER_HINT: String = "Mostra no chão onde cada ordem do mouse foi dada"
const CREDITS_TEXT: String = "Créditos"
const CREDITS_DIM_ALPHA: float = 0.85
const CREDITS_MARGIN: float = 28.0
const SLIDER_MAX: float = 100.0
const SLIDER_SIZE: Vector2 = Vector2(480.0, 40.0)
const HINT: String = "Mudanças valem na hora e ficam salvas   ·   Esc: voltar ao menu"
const TOGGLE_SIZE: Vector2 = Vector2(560.0, 64.0)
const BACK_BUTTON_SIZE: Vector2 = Vector2(320.0, 72.0)
const SECTION_GAP: int = 28
const ROW_GAP: int = 14

var auto_navigate: bool = true

var _toggles: Dictionary = {}
var _sliders: Dictionary = {}
var _mute: Button
var _metrics_toggle: CheckButton
var _marker_toggle: CheckButton
var _back_button: Button
var _credits_button: Button
var _credits_panel: Control
var _credits_text: String = ""


func _ready() -> void:
	UiStyle.full_rect(self)
	_build()
	_back_button.grab_focus.call_deferred()


func get_toggle(key: String) -> CheckButton:
	return _toggles.get(key, null) as CheckButton


## D-080: the volume slider of AudioSettings.MUSIC or AudioSettings.SFX.
func get_volume_slider(key: String) -> Range:
	return _sliders.get(key, null) as Range


func get_mute_toggle() -> BaseButton:
	return _mute


func go_to_menu() -> void:
	var next: Node = Flow.build_menu()
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_MENU_BACK):
		get_viewport().set_input_as_handled()
		if _credits_panel != null and _credits_panel.visible:
			toggle_credits()  # D-124: Esc closes the credits first
			return
		go_to_menu()


func _on_toggled(on: bool, key: String) -> void:
	var s: GraphicsSettings = GraphicsSettings.shared()
	s.set_enabled(key, on)
	s.save()


func _on_volume_changed(value: float, key: String, r: Range) -> void:
	var a: AudioSettings = AudioSettings.shared()
	a.set_volume(key, (value - r.min_value) / (r.max_value - r.min_value))
	a.apply()
	a.save()


func _on_mute_toggled(on: bool) -> void:
	var a: AudioSettings = AudioSettings.shared()
	a.set_muted(on)
	a.apply()
	a.save()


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
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", SECTION_GAP * 2)
	col.add_child(columns)
	var gfx: VBoxContainer = VBoxContainer.new()
	gfx.add_theme_constant_override(&"separation", ROW_GAP)
	columns.add_child(gfx)
	gfx.add_child(UiStyle.label("Gráficos", UiStyle.SIZE_HEADING))
	columns.add_child(_build_audio())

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
	gfx.add_child(list)

	col.add_child(UiStyle.label(HINT, UiStyle.SIZE_SMALL, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))

	_back_button = UiStyle.button("Voltar", UiStyle.SIZE_HEADING, Palette.PLANTA_BASE)
	_back_button.custom_minimum_size = BACK_BUTTON_SIZE
	_back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back_button.pressed.connect(go_to_menu)
	col.add_child(_back_button)
	_build_credits()


## D-080: music/effects volume sliders and the mute toggle, starting at the saved values.
func _build_audio() -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override(&"separation", ROW_GAP)
	box.add_child(UiStyle.label("Áudio", UiStyle.SIZE_HEADING))
	var a: AudioSettings = AudioSettings.shared()
	for key: String in AudioSettings.KEYS:
		var name_label: Label = UiStyle.label(str(VOLUME_NAMES[key]), UiStyle.SIZE_BODY)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(name_label)
		var r: HSlider = HSlider.new()
		r.min_value = 0.0
		r.max_value = SLIDER_MAX
		r.step = 1.0
		r.focus_mode = Control.FOCUS_ALL
		r.custom_minimum_size = SLIDER_SIZE
		r.set_value_no_signal(a.get_volume(key) * SLIDER_MAX)
		r.value_changed.connect(_on_volume_changed.bind(key, r))
		box.add_child(r)
		_sliders[key] = r
	_mute = UiStyle.button(MUTE_TEXT, UiStyle.SIZE_BODY, Palette.AGUA_BASE, true)
	_mute.custom_minimum_size = TOGGLE_SIZE
	_mute.set_pressed_no_signal(a.is_muted())
	_mute.toggled.connect(_on_mute_toggled)
	box.add_child(_mute)
	box.add_child(_build_metrics())
	box.add_child(_build_marker())
	_credits_button = UiStyle.button(CREDITS_TEXT, UiStyle.SIZE_BODY, Palette.AGUA_BASE)
	_credits_button.custom_minimum_size = TOGGLE_SIZE
	_credits_button.pressed.connect(toggle_credits)
	box.add_child(_credits_button)
	return box


## D-150: the metrics option (MetricsSettings, saved at once) with its hint.
func _build_metrics() -> VBoxContainer:
	var row: VBoxContainer = VBoxContainer.new()
	_metrics_toggle = _toggle(METRICS_NAME)
	_metrics_toggle.set_pressed_no_signal(MetricsSettings.shared().is_enabled())
	_metrics_toggle.toggled.connect(_on_metrics_toggled)
	# Not a graphics option: the CheckButton is an internal child of a slot of the same size
	# (the screen keeps one public CheckButton per GraphicsSettings key, D-063/D-139/D-143).
	var slot: Control = Control.new()
	slot.custom_minimum_size = TOGGLE_SIZE
	slot.add_child(_metrics_toggle, false, Node.INTERNAL_MODE_BACK)
	UiStyle.full_rect(_metrics_toggle)
	row.add_child(slot)
	var hint: Label = UiStyle.label(METRICS_HINT, UiStyle.SIZE_SMALL,
		UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(hint)
	return row


func get_metrics_toggle() -> CheckButton:
	return _metrics_toggle


## D-155: the click marker option (CursorSettings, saved at once), an internal child of a slot
## like the metrics toggle (not a graphics option).
func _build_marker() -> VBoxContainer:
	var row: VBoxContainer = VBoxContainer.new()
	_marker_toggle = _toggle(MARKER_NAME)
	_marker_toggle.set_pressed_no_signal(CursorSettings.is_marker_enabled())
	_marker_toggle.toggled.connect(_on_marker_toggled)
	var slot: Control = Control.new()
	slot.custom_minimum_size = TOGGLE_SIZE
	slot.add_child(_marker_toggle, false, Node.INTERNAL_MODE_BACK)
	UiStyle.full_rect(_marker_toggle)
	row.add_child(slot)
	var hint: Label = UiStyle.label(MARKER_HINT, UiStyle.SIZE_SMALL,
		UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(hint)
	return row


func get_marker_toggle() -> CheckButton:
	return _marker_toggle


func _on_marker_toggled(on: bool) -> void:
	CursorSettings.set_marker_enabled(on)
	CursorSettings.save()


func _on_metrics_toggled(on: bool) -> void:
	var m: MetricsSettings = MetricsSettings.shared()
	m.set_enabled(on)
	m.save()


## D-124: the music credits (CC-BY attribution), closed until the "Créditos" button.
func _build_credits() -> void:
	_credits_panel = Control.new()
	_credits_panel.visible = false
	add_child(_credits_panel)
	UiStyle.full_rect(_credits_panel)
	var dim: ColorRect = ColorRect.new()
	dim.color = UiStyle.with_alpha(Palette.NEUTRO_ESCURO, CREDITS_DIM_ALPHA)
	_credits_panel.add_child(dim)
	UiStyle.full_rect(dim)
	var center: CenterContainer = CenterContainer.new()
	_credits_panel.add_child(center)
	UiStyle.full_rect(center)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = UiStyle.box(Palette.NEUTRO_ESCURO, Palette.AGUA_BASE)
	style.set_content_margin_all(CREDITS_MARGIN)
	panel.add_theme_stylebox_override(&"panel", style)
	center.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", ROW_GAP)
	panel.add_child(col)
	col.add_child(UiStyle.label("Créditos da música", UiStyle.SIZE_HEADING, Palette.AGUA_BASE))
	var pl: Playlist = MusicDirector.get_playlist()
	_credits_text = pl.credits_text() if pl != null else ""
	var text: Label = UiStyle.label(_credits_text, UiStyle.SIZE_SMALL)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(text)
	var close: Button = UiStyle.button("Fechar", UiStyle.SIZE_BODY, Palette.PLANTA_BASE)
	close.custom_minimum_size = TOGGLE_SIZE
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(toggle_credits)
	col.add_child(close)


func toggle_credits() -> void:
	_credits_panel.visible = not _credits_panel.visible
	if not _credits_panel.visible:
		_credits_button.grab_focus.call_deferred()


func get_credits_button() -> BaseButton:
	return _credits_button


func get_credits_panel() -> Control:
	return _credits_panel


func get_credits_text() -> String:
	return _credits_text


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
	b.add_theme_stylebox_override(&"normal", UiStyle.box(Palette.PEDRA_CHAO, Palette.PEDRA_BLOCO))
	b.add_theme_stylebox_override(&"pressed", UiStyle.box(Palette.PEDRA_CHAO, Palette.AGUA_BASE))
	b.add_theme_stylebox_override(&"hover", UiStyle.box(Palette.PEDRA_BLOCO, Palette.AGUA_BASE))
	b.add_theme_stylebox_override(&"hover_pressed", UiStyle.box(Palette.PEDRA_BLOCO, Palette.AGUA_ACENTO))
	var focus: StyleBoxFlat = UiStyle.box(Palette.PEDRA_CHAO, Palette.AGUA_ACENTO, UiStyle.FOCUS_BORDER)
	focus.draw_center = false
	b.add_theme_stylebox_override(&"focus", focus)
	b.pressed.connect(func() -> void: Sfx.play("ui_click"))  # D-058
	return b
