extends Control
## D-158 phase 4: the Seletor screen, opened from the montagem ("Seletor"). One section per category
## that has options (bought weapons, tomes and, from phase 3 on, items; res://data/seletor.tres), each
## option a toggle that takes it out of (or puts it back in) the level-up card draw. Pressing saves
## at once in the ProgressStore ("selector_off"); a category never goes below its minimum (the last
## ones on say so). Without the Seletor bought every option shows on and disabled, with a note
## pointing to the Loja. Same visual language as the Loja and the montagem (D-137/D-145): the live
## clearing behind, a moss scrim and a moss column on the left. Contract:
## tests/CONTRATO_progressao_d158_f4.md, "Tela do Seletor".

signal scene_requested(next: Node)

const BACKGROUND_SCENE: String = "res://src/ui/menu_fundo.tscn"
const ACTION_BACK: StringName = &"menu_back"
const KICKER: String = "ANTES DA PARTIDA"
const TITLE: String = "SELETOR"
const SUMMARY: String = "Tire do sorteio das cartas o que você não quer ver."
const MIN_LINE: String = "mínimo %d ligados"
const MIN_LINE_NONE: String = "pode desligar todos"
const STATE_ON: String = "Ligado"
const STATE_OFF: String = "Desligado"
const STATE_MIN: String = "Ligado · mínimo"
const TIP_ON: String = "Aparece no sorteio. Aperte para desligar."
const TIP_OFF: String = "Desligado: não aparece no sorteio. Aperte para ligar."
const TIP_MIN: String = "No mínimo: a categoria precisa de %d ligados."
const TIP_LOCKED: String = "Compre o Seletor na Loja para mudar."
const NOTE_LOCKED: String = "Compre o Seletor na Loja (libera com %d missões) para tirar opções do sorteio."
const NOTE_DEFAULT: String = "Vale para as próximas partidas. Cura e melhorias das armas do kit sempre aparecem."

## --- layout (px at the 1920x1080 reference) ---
const MARGIN: Vector2 = Vector2(96.0, 44.0)
const COLUMN_W: float = 800.0
const COLUMNS: int = 3
const PANEL_RADIUS: int = 20
const PANEL_PAD: Vector2 = Vector2(28.0, 20.0)
const PANEL_SEPARATION: int = 10
const GRID_GAP: int = 8
const CARD_RADIUS: int = 12
const CARD_PAD: Vector2 = Vector2(14.0, 4.0)
const CARD_H: float = 64.0
const DOT_SIZE: int = 16
const GHOST_H: float = 56.0
const GHOST_RADIUS: int = 12
const SCRIM_ALPHA: float = 0.66
const SCRIM_END: float = 0.58
const SIZE_KICKER: int = 19
const SIZE_TITLE: int = 64
const SIZE_SUMMARY: int = 22
const SIZE_SECTION: int = 18
const SIZE_CARD: int = 19
const SIZE_DETAIL: int = 19
const SIZE_GHOST: int = 21
const TITLE_EMBOLDEN: float = 1.1
const BOLD_EMBOLDEN: float = 0.6
const CAPS_SPACING: int = 3

var auto_navigate: bool = true

var _store: ProgressStore
var _sel: SelectorParams
var _setup: Dictionary = {}
## "category:id" -> its toggle button.
var _buttons: Dictionary = {}
var _back_button: Button
var _t: HudTheme
var _bold: FontVariation
var _title_font: FontVariation
var _caps_font: FontVariation


## Menu choices of the montagem that opened it (given back to it on "Voltar").
func setup(cfg: Dictionary) -> void:
	_setup = cfg.duplicate()


func _init() -> void:
	_sel = SelectorParams.get_default()


func _ready() -> void:
	UiStyle.full_rect(self)
	_store = ProgressStore.new()
	_build()
	_refresh()
	_back_button.grab_focus.call_deferred()


func is_unlocked() -> bool:
	return _store.selector_unlocked()


## Only the categories that have at least one option.
func category_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for cat: String in _sel.category_ids():
		if not _sel.option_ids(cat, _store).is_empty():
			out.append(cat)
	return out


func option_ids(cat: String) -> PackedStringArray:
	return _sel.option_ids(cat, _store)


func is_enabled(cat: String, id: String) -> bool:
	return _store.selector_enabled(cat, id)


## Flips an option (saved at once); false when refused (not bought, unknown, below the minimum).
func toggle(cat: String, id: String) -> bool:
	var ok: bool = _store.set_selector_enabled(cat, id, not _store.selector_enabled(cat, id))
	if ok:
		Log.event("selector", "toggled", {"key": _sel.key(cat, id), "on": _store.selector_enabled(cat, id)})
	_refresh()
	return ok


func back() -> Node:
	var next: Node = Flow.build_loadout(_setup)
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)
	return next


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_BACK):
		get_viewport().set_input_as_handled()
		back()


# --- build -----------------------------------------------------------------------------

func _build() -> void:
	_t = HudTheme.get_default()
	var font: Font = ThemeDB.fallback_font
	_bold = _variation(font, BOLD_EMBOLDEN, 0)
	_title_font = _variation(font, TITLE_EMBOLDEN, CAPS_SPACING)
	_caps_font = _variation(font, BOLD_EMBOLDEN, CAPS_SPACING)
	var packed_bg: PackedScene = load(BACKGROUND_SCENE) as PackedScene
	if packed_bg != null:
		add_child(packed_bg.instantiate())
	_build_scrim()
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", int(MARGIN.x))
	margin.add_theme_constant_override(&"margin_top", int(MARGIN.y))
	margin.add_theme_constant_override(&"margin_bottom", int(MARGIN.y))
	add_child(margin)
	UiStyle.full_rect(margin)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size = Vector2(COLUMN_W, 0.0)
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override(&"separation", 10)
	margin.add_child(col)
	var kicker: Label = _label(KICKER, SIZE_KICKER, _t.destaque, _caps_font)
	_t.text_shadow(kicker)
	col.add_child(kicker)
	var title: Label = _label(TITLE, SIZE_TITLE, _t.texto, _title_font)
	_t.text_shadow(title, 0.55, 4, 10)
	col.add_child(title)
	var summary: Label = _label(SUMMARY, SIZE_SUMMARY, _t.texto_suave, _bold)
	_t.text_shadow(summary)
	col.add_child(summary)
	col.add_child(_panel())
	col.add_child(_actions())


func _variation(font: Font, embolden: float, spacing: int) -> FontVariation:
	var v: FontVariation = FontVariation.new()
	v.base_font = font
	v.variation_embolden = embolden
	v.spacing_glyph = spacing
	return v


## Moss gradient on the left so the cream text reads over the bright clearing (as the menu).
func _build_scrim() -> void:
	var g: Gradient = Gradient.new()
	g.set_color(0, HudTheme.with_alpha(_t.painel, SCRIM_ALPHA))
	g.set_color(1, HudTheme.with_alpha(_t.painel, 0.0))
	g.set_offset(1, SCRIM_END)
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 4
	var r: TextureRect = TextureRect.new()
	r.name = "Escurecer"
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	UiStyle.full_rect(r)


func _panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "Painel"
	panel.add_theme_stylebox_override(&"panel", _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), PANEL_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.4), 1, PANEL_PAD))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", PANEL_SEPARATION)
	panel.add_child(v)
	var inner: float = COLUMN_W - PANEL_PAD.x * 2.0
	var card_w: float = floorf((inner - GRID_GAP * (COLUMNS - 1)) / float(COLUMNS))
	for cat: String in category_ids():
		var head: HBoxContainer = HBoxContainer.new()
		head.add_theme_constant_override(&"separation", 14)
		head.add_child(_label(_sel.category_name(cat), SIZE_SECTION, _t.texto_suave, _caps_font))
		var m: int = _sel.min_enabled(cat)
		var min_text: String = MIN_LINE % m if m > 0 else MIN_LINE_NONE
		head.add_child(_label("·  " + min_text, SIZE_SECTION, HudTheme.with_alpha(_t.texto_suave, 0.85), _bold))
		v.add_child(head)
		var grid: GridContainer = GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override(&"h_separation", GRID_GAP)
		grid.add_theme_constant_override(&"v_separation", GRID_GAP)
		for id: String in _sel.option_ids(cat, _store):
			var b: Button = _option(card_w)
			var k: String = _sel.key(cat, id)
			b.name = "Opcao_%s_%s" % [cat, id]
			b.set_meta(&"option_key", k)
			b.pressed.connect(_on_option_pressed.bind(cat, id))
			grid.add_child(b)
			_buttons[k] = b
		v.add_child(grid)
	var note: Label = _label("", SIZE_DETAIL, _t.texto_suave, ThemeDB.fallback_font)
	note.name = "Aviso"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(inner, 0.0)
	if _store.selector_unlocked():
		note.text = NOTE_DEFAULT
	else:
		var it: ShopItemDef = Progression.get_default().get_item(ProgressStore.SELECTOR_ID)
		note.text = NOTE_LOCKED % (it.missions_required if it != null else 0)
		note.add_theme_color_override(&"font_color", _t.destaque)
	v.add_child(note)
	return panel


## An option: a toggle chip (pressed = on: slot fill and leaf edge; off: dim, no fill).
func _option(w: float) -> Button:
	var b: Button = Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(w, CARD_H)
	b.add_theme_font_override(&"font", _bold)
	b.add_theme_font_size_override(&"font_size", SIZE_CARD)
	b.icon = HudTheme.disc(DOT_SIZE)
	b.add_theme_constant_override(&"h_separation", 10)
	var dim: Color = HudTheme.with_alpha(_t.texto_suave, 0.35)
	for k: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_focus_color"]:
		b.add_theme_color_override(k, dim)
	for k: StringName in [&"icon_pressed_color", &"icon_hover_pressed_color", &"icon_disabled_color"]:
		b.add_theme_color_override(k, _t.destaque)
	b.add_theme_color_override(&"font_color", _t.texto_suave)
	b.add_theme_color_override(&"font_focus_color", _t.texto_suave)
	b.add_theme_color_override(&"font_hover_color", _t.texto)
	for k: StringName in [&"font_pressed_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(k, _t.texto)
	b.add_theme_color_override(&"font_disabled_color", HudTheme.with_alpha(_t.texto_suave, 0.8))
	var on: StyleBoxFlat = _t.box(HudTheme.with_alpha(_t.slot, 0.92), CARD_RADIUS, _t.destaque, 2, CARD_PAD)
	b.add_theme_stylebox_override(&"normal", _t.box(HudTheme.with_alpha(_t.painel, 0.35), CARD_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.35), 1, CARD_PAD))
	b.add_theme_stylebox_override(&"hover", _t.box(HudTheme.with_alpha(_t.slot, 0.6), CARD_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.6), 1, CARD_PAD))
	b.add_theme_stylebox_override(&"pressed", on)
	b.add_theme_stylebox_override(&"hover_pressed", _t.box(HudTheme.with_alpha(_t.slot, 1.0), CARD_RADIUS, _t.texto,
		2, CARD_PAD))
	b.add_theme_stylebox_override(&"disabled", _t.box(HudTheme.with_alpha(_t.slot, 0.5), CARD_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.25), 1, CARD_PAD))
	b.add_theme_stylebox_override(&"focus", _t.focus_ring(CARD_RADIUS))
	return b


func _actions() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	_back_button = Button.new()
	_back_button.text = "Voltar"
	_back_button.focus_mode = Control.FOCUS_ALL
	_back_button.custom_minimum_size = Vector2(200.0, GHOST_H)
	_back_button.add_theme_font_override(&"font", _bold)
	_back_button.add_theme_font_size_override(&"font_size", SIZE_GHOST)
	_back_button.add_theme_color_override(&"font_color", _t.texto_suave)
	_back_button.add_theme_color_override(&"font_hover_color", _t.texto)
	_back_button.add_theme_color_override(&"font_focus_color", _t.texto)
	_back_button.add_theme_color_override(&"font_disabled_color", _t.texto_suave)
	var pad: Vector2 = Vector2(22.0, 6.0)
	_back_button.add_theme_stylebox_override(&"normal", _t.box(HudTheme.with_alpha(_t.painel, 0.55), GHOST_RADIUS,
		_t.texto, 0, pad))
	var h: StyleBoxFlat = _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), GHOST_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.5), 1, pad)
	_back_button.add_theme_stylebox_override(&"hover", h)
	_back_button.add_theme_stylebox_override(&"pressed", h)
	_back_button.add_theme_stylebox_override(&"focus", _t.focus_ring(GHOST_RADIUS))
	_back_button.pressed.connect(func() -> void:
		Sfx.play("ui_click")
		back())
	row.add_child(_back_button)
	return row


func _label(text: String, size: int, color: Color, font: Font) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


# --- state -> screen ------------------------------------------------------------------------

func _on_option_pressed(cat: String, id: String) -> void:
	Sfx.play("ui_click")
	toggle(cat, id)


func _refresh() -> void:
	if _buttons.is_empty():
		return
	var unlocked: bool = _store.selector_unlocked()
	for cat: String in category_ids():
		var options: PackedStringArray = _sel.option_ids(cat, _store)
		var on_count: int = 0
		for id: String in options:
			if _store.selector_enabled(cat, id):
				on_count += 1
		var m: int = _sel.min_enabled(cat)
		for id: String in options:
			var b: Button = _buttons.get(_sel.key(cat, id), null) as Button
			if b == null:
				continue
			var on: bool = _store.selector_enabled(cat, id)
			var at_min: bool = unlocked and on and m > 0 and on_count <= m
			var line: String = STATE_ON
			var tip: String = TIP_ON
			if not unlocked:
				tip = TIP_LOCKED
			elif not on:
				line = STATE_OFF
				tip = TIP_OFF
			elif at_min:
				line = STATE_MIN
				tip = TIP_MIN % m
			b.set_pressed_no_signal(on)
			b.disabled = not unlocked
			b.text = _sel.option_name(cat, id) + "\n" + line
			b.tooltip_text = tip
