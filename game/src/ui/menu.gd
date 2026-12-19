extends Control
## Main menu (D-047, D-010, D-077): the Kiting (D-114) with its submode (D-096), training length
## (D-094) and difficulty level (D-136; the last choices are remembered in the save), then "Jogar".
## Navigation contract in tests/CONTRATO_menu_resultado.md.
## D-122: live 3D background (menu_fundo.tscn) and "Sair" (closes the game after "Sair do jogo?";
## Esc cancels). Contract: tests/CONTRATO_menu_d122.md.
## D-145: same visual language as the D-137 HUD (HudTheme, data/hud_tema.tres): a ~640 px column
## on the left over the clearing, cream title, a translucent moss panel with segmented selectors,
## "Jogar" in leaf green, discreet secondary actions below and the heroine free on the right.
## Laid out at the 1920x1080 reference (canvas_items stretch scales it). Contract:
## tests/CONTRATO_menu_d145.md.

signal scene_requested(next: Node)

const DEFAULT_MODE: String = "kiting"
const CONTROLS_SCENE: String = "res://src/ui/controles.tscn"
const OPTIONS_SCENE: String = "res://src/ui/opcoes.tscn"
const BACKGROUND_SCENE: String = "res://src/ui/menu_fundo.tscn"
const ICONS_DATA: String = "res://data/icones_habilidades.tres"
const EMBLEM_ICON: String = "deslize"
const ACTION_BACK: StringName = &"menu_back"
const QUIT_TEXT: String = "Sair do jogo?"
const SHOP_SCENE: String = "res://src/ui/loja.tscn"
const QUIT_LAYER: int = 5
## Room (px) kept around the dialog when it has to shrink to fit.
const QUIT_FIT_MARGIN: Vector2 = Vector2(32.0, 32.0)
const QUIT_BUTTON_SIZE: Vector2 = Vector2(200.0, 64.0)
const QUIT_PANEL_ALPHA: float = 0.95
const QUIT_SEPARATION: int = 32
const DIM_ALPHA: float = 0.55
## "Sair" text: earth lightened toward cream.
const QUIT_TINT: float = 0.3
## D-094: Kiting training length options, in minutes.
const DURATIONS: Array[int] = [1, 2, 3, 5, 10]
const DEFAULT_DURATION: int = 5
## D-096: Kiting submodes (KitingRun.SUBMODES).
const SUBMODES: Array[String] = ["misto", "range", "melee", "survivor"]
const DEFAULT_SUBMODE: String = "misto"
## One line per submode (D-096).
const SUBMODE_DESC: Dictionary = {
	"misto": "Corpo a corpo e atiradores juntos, em 5 fases com chefe.",
	"range": "Só inimigos que atacam de longe, em 5 fases com chefe.",
	"melee": "Só inimigos corpo a corpo, em 5 fases com chefe.",
	"survivor": "Inimigos sem parar, cada vez mais fortes. Sobreviva.",
}
const HINTS: Array = [["Setas", "navegar"], ["Enter", "escolher"], ["Esc", "pausar na partida"]]

## --- layout (px at the 1920x1080 reference) ---
const MARGIN: Vector2 = Vector2(112.0, 52.0)
const MARGIN_BOTTOM: float = 40.0
const COLUMN_W: float = 640.0
const GAP_TITLE: float = 24.0
const GAP_SECONDARY: float = 18.0
const PANEL_RADIUS: int = 20
const PANEL_PAD: Vector2 = Vector2(30.0, 22.0)
const PANEL_SEPARATION: int = 18
const TRACK_RADIUS: int = 14
const TRACK_PAD: float = 5.0
const TRACK_ALPHA: float = 0.92
const SEG_RADIUS: int = 10
const SEG_GAP: int = 4
const SEG_TEXT_PAD: float = 6.0
## Every button >= 54 px tall and every text >= 18 at 1080 (36 px / 12 px at 1280x720).
const SEG_H: float = 54.0
const PLAY_H: float = 78.0
const PLAY_RADIUS: int = 16
const PLAY_GLYPH: float = 26.0
const GHOST_H: float = 56.0
const GHOST_RADIUS: int = 12
const GHOST_PAD: float = 22.0
const GHOST_ALPHA: float = 0.55
const FOCUS_GAP: float = 4.0
const EMBLEM_SIZE: Vector2 = Vector2(40.0, 40.0)
## Left scrim: dark at the edge, gone at this fraction of the width (the heroine stays clear).
const SCRIM_ALPHA: float = 0.62
const SCRIM_END: float = 0.52
const SCRIM_MID: float = 0.6
const SCRIM_MID_ALPHA: float = 0.7
const TITLE_SHADOW_ALPHA: float = 0.55
const BOLD_EMBOLDEN: float = 0.7
const TITLE_EMBOLDEN: float = 1.15
const TITLE_SPACING: int = 5
const CAPS_EMBOLDEN: float = 0.6
const CAPS_SPACING: int = 3

const SIZE_TITLE: int = 92
const SIZE_KICKER: int = 19
const SIZE_TAGLINE: int = 23
const SIZE_SECTION: int = 18
const SIZE_SEG: int = 23
const SIZE_DESC: int = 19
const SIZE_PLAY: int = 36
const SIZE_GHOST: int = 21
const SIZE_HINT: int = 18
const SIZE_QUIT_TITLE: int = 30

var auto_navigate: bool = true

var _mode: String = DEFAULT_MODE
var _level: String = Difficulty.DEFAULT_LEVEL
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
var _desc: Label
var _summary: Label
var _quit_dialog: Control
var _quit_no: Button
var _quit_button: Button
var _confirming_quit: bool = false
var _quit_center: CenterContainer
var _quit_panel: PanelContainer
var _t: HudTheme
var _font: Font
var _bold: FontVariation
var _title_font: FontVariation
var _caps_font: FontVariation


func _ready() -> void:
	KeyBindings.new().apply()  # M6: saved controls apply from the main scene on
	GameCursor.reset_to_default()  # D-155: the game cursor from the first screen on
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


## Opens the match right away with the saved loadout (D-116; "Jogar" goes through the montagem).
func start() -> Node:
	var extra: Dictionary = Flow.play_extra(_mode, float(_duration) * 60.0,
		_submode if _mode == "kiting" else "")
	if _mode == "kiting":
		var lo: Dictionary = ProgressStore.new().loadout()
		extra.merge(Flow.loadout_extra(str(lo.get("armor", "")), lo.get("weapons", []) as Array), true)
	var next: Node = Flow.build_mode(_mode, _level, extra)
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)
	return next


## D-116: "Jogar" opens the montagem (armor + weapons) with the menu's choices.
func open_loadout() -> Node:
	var setup: Dictionary = {"level": _level, "submode": _submode}
	if _submode != KitingRun.SUBMODE_SURVIVOR:
		setup["duration_s"] = float(_duration) * 60.0
	var next: Node = Flow.build_loadout(setup)
	if next != null:
		next.set(&"auto_navigate", auto_navigate)  # navigates like the menu that opened it
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)
	return next


## Opens the match history screen (D-054).
func open_history() -> Node:
	return _open(Flow.HISTORY_SCENE)


## M6: opens the controls screen (remap keys).
func open_controls() -> Node:
	return _open(CONTROLS_SCENE)


## D-063: opens the options screen (graphics effects on/off).
func open_options() -> Node:
	return _open(OPTIONS_SCENE)


## D-158: opens the shop (Pearls buy the pieces the missions made available).
func open_shop() -> Node:
	return _open(SHOP_SCENE)


func _open(path: String) -> Node:
	var packed: PackedScene = load(path) as PackedScene
	var next: Node = packed.instantiate() if packed != null else null
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)
	return next


func _build() -> void:
	_t = HudTheme.get_default()
	_font = ThemeDB.fallback_font
	_bold = _variation(BOLD_EMBOLDEN, 0)
	_title_font = _variation(TITLE_EMBOLDEN, TITLE_SPACING)
	_caps_font = _variation(CAPS_EMBOLDEN, CAPS_SPACING)
	var packed_bg: PackedScene = load(BACKGROUND_SCENE) as PackedScene
	if packed_bg != null:
		_background = packed_bg.instantiate()
		add_child(_background)
	_build_scrim()

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", int(MARGIN.x))
	margin.add_theme_constant_override(&"margin_top", int(MARGIN.y))
	margin.add_theme_constant_override(&"margin_bottom", int(MARGIN_BOTTOM))
	add_child(margin)
	UiStyle.full_rect(margin)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size = Vector2(COLUMN_W, 0.0)
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override(&"separation", 0)
	margin.add_child(col)
	col.add_child(_title_block())
	col.add_child(_gap(GAP_TITLE))
	col.add_child(_choice_panel())
	col.add_child(_gap(GAP_SECONDARY))
	col.add_child(_secondary_row())
	var fill: Control = Control.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	col.add_child(_hints())
	_build_quit_dialog()


func _variation(embolden: float, spacing: int) -> FontVariation:
	var v: FontVariation = FontVariation.new()
	v.base_font = _font
	v.variation_embolden = embolden
	v.spacing_glyph = spacing
	return v


## D-145: soft moss gradient on the left only, so cream text reads over the bright sky; the
## right side (the heroine) stays clear.
func _build_scrim() -> void:
	var g: Gradient = Gradient.new()
	g.set_color(0, HudTheme.with_alpha(_t.painel, SCRIM_ALPHA))
	g.set_color(1, HudTheme.with_alpha(_t.painel, 0.0))
	g.add_point(SCRIM_END * SCRIM_MID, HudTheme.with_alpha(_t.painel, SCRIM_ALPHA * SCRIM_MID_ALPHA))
	g.set_offset(g.get_point_count() - 1, SCRIM_END)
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


## Emblem (the heroine's Deslize icon in her greens) + kicker + title + earth rule + tagline.
func _title_block() -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", 2)
	var kick_row: HBoxContainer = HBoxContainer.new()
	kick_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kick_row.add_theme_constant_override(&"separation", 12)
	var icons: AbilityIcons = load(ICONS_DATA) as AbilityIcons if ResourceLoader.exists(ICONS_DATA) else null
	var icon: Texture2D = icons.get_texture(EMBLEM_ICON) if icons != null else null
	if icon != null:
		var emblem: TextureRect = TextureRect.new()
		emblem.texture = _t.ramp_icon(icon)
		emblem.custom_minimum_size = EMBLEM_SIZE
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kick_row.add_child(emblem)
	var kicker: Label = _label("TREINO DE KITING", SIZE_KICKER, _t.destaque, _caps_font)
	_t.text_shadow(kicker)
	kicker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kick_row.add_child(kicker)
	box.add_child(kick_row)
	var title: Label = _label("REFLEX LANE", SIZE_TITLE, _t.texto, _title_font)
	_t.text_shadow(title, TITLE_SHADOW_ALPHA, 4, 10)
	box.add_child(title)
	box.add_child(_rule())
	box.add_child(_gap(10.0))
	var tag: Label = _label("Mova-se, ataque e não seja atingido.", SIZE_TAGLINE, _t.texto_suave, _font)
	_t.text_shadow(tag)
	box.add_child(tag)
	return box


## Earth hairline with a small leaf-green diamond at its start (the title's underline).
func _rule() -> Control:
	var c: Control = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(COLUMN_W, 14.0)
	var strong: Color = HudTheme.with_alpha(_t.contorno, 0.85)
	var faint: Color = HudTheme.with_alpha(_t.contorno, 0.3)
	var leaf: Color = _t.destaque
	c.draw.connect(func() -> void:
		var y: float = 7.0
		c.draw_line(Vector2(22.0, y), Vector2(360.0, y), strong, 2.0, true)
		c.draw_line(Vector2(360.0, y), Vector2(470.0, y), faint, 2.0, true)
		var d: float = 6.0
		c.draw_colored_polygon(PackedVector2Array([Vector2(8.0, y - d), Vector2(8.0 + d, y),
			Vector2(8.0, y + d), Vector2(8.0 - d, y)]), leaf))
	return c


## D-145: the moss panel with the three segmented choices and "Jogar" (get_content_panel()).
func _choice_panel() -> Control:
	_panel = PanelContainer.new()
	_panel.name = "Painel"
	var sb: StyleBoxFlat = _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), PANEL_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.4), 1, PANEL_PAD)
	sb.shadow_color = HudTheme.with_alpha(_t.sombra, 0.22)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0.0, 6.0)
	_panel.add_theme_stylebox_override(&"panel", sb)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", PANEL_SEPARATION)
	_panel.add_child(v)

	var sub_names: Array[String] = []
	for id: String in SUBMODES:
		sub_names.append(Flow.submode_name(id))
	_submode_box = _section("SUBMODO")
	var subs: Array[Button] = _segmented(_submode_box, sub_names)
	for i: int in SUBMODES.size():
		subs[i].pressed.connect(select_submode.bind(SUBMODES[i]))
		_submode_buttons[SUBMODES[i]] = subs[i]
	_desc = _label("", SIZE_DESC, _t.texto_suave, _font)
	_submode_box.add_child(_desc)
	v.add_child(_submode_box)

	var dur_names: Array[String] = []
	for minutes: int in DURATIONS:
		dur_names.append("%d min" % minutes)
	_duration_box = _section("DURAÇÃO")
	var durs: Array[Button] = _segmented(_duration_box, dur_names)
	for i: int in DURATIONS.size():
		durs[i].pressed.connect(select_duration.bind(DURATIONS[i]))
		_duration_buttons[DURATIONS[i]] = durs[i]
	v.add_child(_duration_box)

	var level_ids: Array = Difficulty.levels()
	var lv_names: Array[String] = []
	for id: String in level_ids:
		lv_names.append(Flow.level_name(id))
	_level_box = _section("DIFICULDADE")
	var lvls: Array[Button] = _segmented(_level_box, lv_names)
	for i: int in level_ids.size():
		lvls[i].pressed.connect(select_level.bind(str(level_ids[i])))
		_level_buttons[str(level_ids[i])] = lvls[i]
	v.add_child(_level_box)

	v.add_child(_hairline())
	v.add_child(_make_play_button())
	_summary = _label("", SIZE_DESC, _t.texto_suave, _font)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_summary)
	return _panel


func _section(title: String) -> VBoxContainer:
	var s: VBoxContainer = VBoxContainer.new()
	s.add_theme_constant_override(&"separation", 8)
	s.add_child(_label(title, SIZE_SECTION, _t.texto_suave, _caps_font))
	return s


## Segmented control: a deep-moss track with equal segments in one ButtonGroup; the chosen one is
## filled leaf green with dark text, keyboard focus is a cream ring (apart from the choice).
func _segmented(into: VBoxContainer, names: Array[String]) -> Array[Button]:
	var track: PanelContainer = PanelContainer.new()
	track.add_theme_stylebox_override(&"panel", _t.box(HudTheme.with_alpha(_t.slot, TRACK_ALPHA), TRACK_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.28), 1, Vector2(TRACK_PAD, TRACK_PAD)))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", SEG_GAP)
	track.add_child(row)
	into.add_child(track)
	var inner: float = COLUMN_W - PANEL_PAD.x * 2.0 - TRACK_PAD * 2.0
	var seg_w: float = floorf((inner - SEG_GAP * (names.size() - 1)) / names.size())
	var group: ButtonGroup = ButtonGroup.new()
	var pad: Vector2 = Vector2(SEG_TEXT_PAD, 6.0)
	var out: Array[Button] = []
	for n: String in names:
		var b: Button = _button(n, SIZE_SEG, _bold)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(seg_w, SEG_H)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		_colors(b, _t.texto_suave, _t.texto, _t.painel)
		b.add_theme_stylebox_override(&"normal", _t.box(HudTheme.with_alpha(_t.texto, 0.0), SEG_RADIUS, _t.texto, 0, pad))
		b.add_theme_stylebox_override(&"hover", _t.box(HudTheme.with_alpha(_t.texto, 0.08), SEG_RADIUS, _t.texto, 0, pad))
		b.add_theme_stylebox_override(&"pressed", _t.box(_t.destaque, SEG_RADIUS, _t.texto, 0, pad))
		b.add_theme_stylebox_override(&"hover_pressed", _t.box(_ramp(2), SEG_RADIUS, _t.texto, 0, pad))
		b.add_theme_stylebox_override(&"focus", _t.focus_ring(SEG_RADIUS))
		row.add_child(b)
		out.append(b)
	return out


## "Jogar": the only filled leaf-green block of the screen, with a play triangle before the text.
func _make_play_button() -> Button:
	_play_button = _button("Jogar", SIZE_PLAY, _title_font)
	_play_button.custom_minimum_size = Vector2(0.0, PLAY_H)
	_colors(_play_button, _t.painel, _t.painel, _t.painel)
	var normal: StyleBoxFlat = _t.box(_t.destaque, PLAY_RADIUS)
	normal.shadow_color = HudTheme.with_alpha(_t.sombra, 0.3)
	normal.shadow_size = 10
	normal.shadow_offset = Vector2(0.0, 4.0)
	_play_button.add_theme_stylebox_override(&"normal", normal)
	_play_button.add_theme_stylebox_override(&"hover", _t.box(_ramp(2), PLAY_RADIUS))
	_play_button.add_theme_stylebox_override(&"pressed", _t.box(_ramp(1), PLAY_RADIUS))
	_play_button.add_theme_stylebox_override(&"hover_pressed", _t.box(_ramp(1), PLAY_RADIUS))
	_play_button.add_theme_stylebox_override(&"focus", _t.focus_ring(PLAY_RADIUS, 3, FOCUS_GAP + 2.0))
	_play_button.draw.connect(_draw_play_glyph)
	_play_button.pressed.connect(_on_play_pressed)
	return _play_button


func _draw_play_glyph() -> void:
	var tw: float = _title_font.get_string_size(_play_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE_PLAY).x
	var c: Vector2 = _play_button.size * 0.5
	var h: float = PLAY_GLYPH
	var x0: float = c.x - tw * 0.5 - 22.0 - h * 0.8
	var pts: PackedVector2Array = PackedVector2Array([Vector2(x0, c.y - h * 0.5),
		Vector2(x0 + h * 0.85, c.y), Vector2(x0, c.y + h * 0.5)])
	_play_button.draw_colored_polygon(pts, _t.painel)


## Discreet secondary actions: low moss chips, soft cream text; "Sair" set apart at the end.
func _secondary_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 10)
	var history_button: Button = _ghost("Histórico", _t.texto_suave)
	history_button.pressed.connect(_on_history_pressed)
	row.add_child(history_button)
	var controls: Button = _ghost("Controles", _t.texto_suave)
	controls.pressed.connect(_on_controls_pressed)
	row.add_child(controls)
	var options: Button = _ghost("Opções", _t.texto_suave)
	options.pressed.connect(_on_options_pressed)
	row.add_child(options)
	var shop: Button = _ghost("Loja", _t.texto_suave)  # D-158
	shop.pressed.connect(_on_shop_pressed)
	row.add_child(shop)
	var push: Control = Control.new()
	push.mouse_filter = Control.MOUSE_FILTER_IGNORE
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(push)
	_quit_button = _ghost("Sair", _t.contorno.lerp(_t.texto, QUIT_TINT))
	_quit_button.pressed.connect(press_quit)
	row.add_child(_quit_button)
	return row


func _ghost(text: String, color: Color) -> Button:
	var b: Button = _button(text, SIZE_GHOST, _bold)
	b.custom_minimum_size = Vector2(0.0, GHOST_H)
	_colors(b, color, _t.texto, _t.texto)
	var pad: Vector2 = Vector2(GHOST_PAD, 6.0)
	b.add_theme_stylebox_override(&"normal", _t.box(HudTheme.with_alpha(_t.painel, GHOST_ALPHA), GHOST_RADIUS, _t.texto, 0, pad))
	var h: StyleBoxFlat = _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), GHOST_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.5), 1, pad)
	b.add_theme_stylebox_override(&"hover", h)
	b.add_theme_stylebox_override(&"pressed", h)
	b.add_theme_stylebox_override(&"hover_pressed", h)
	b.add_theme_stylebox_override(&"focus", _t.focus_ring(GHOST_RADIUS))
	return b


## Bottom-left key hints as small chips.
func _hints() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 22)
	for pair: Array in HINTS:
		var h: HBoxContainer = HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override(&"separation", 8)
		var chip: PanelContainer = PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override(&"panel", _t.box(HudTheme.with_alpha(_t.painel, 0.75), 7,
			HudTheme.with_alpha(_t.contorno, 0.55), 1, Vector2(9.0, 2.0)))
		chip.add_child(_label(str(pair[0]), SIZE_HINT, _t.texto, _bold))
		h.add_child(chip)
		var l: Label = _label(str(pair[1]), SIZE_HINT, _t.texto_suave, _font)
		_t.text_shadow(l)
		h.add_child(l)
		row.add_child(h)
	return row


func _hairline() -> Control:
	var c: Control = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0.0, 2.0)
	var col: Color = HudTheme.with_alpha(_t.contorno, 0.3)
	c.draw.connect(func() -> void:
		c.draw_line(Vector2(0.0, 1.0), Vector2(c.size.x, 1.0), col, 1.0, true))
	return c


func _gap(h: float) -> Control:
	var c: Control = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0.0, h)
	return c


func _label(text: String, size: int, color: Color, font: Font) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


## A focusable button that plays ui_click once per press (D-058).
func _button(text: String, size: int, font: Font) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override(&"font", font)
	b.add_theme_font_size_override(&"font_size", size)
	b.pressed.connect(func() -> void: Sfx.play("ui_click"))
	return b


## Every font color of a button explicit (the engine defaults are off-palette).
func _colors(b: Button, normal: Color, active: Color, pressed: Color) -> void:
	b.add_theme_color_override(&"font_color", normal)
	b.add_theme_color_override(&"font_hover_color", active)
	b.add_theme_color_override(&"font_focus_color", active)
	b.add_theme_color_override(&"font_pressed_color", pressed)
	b.add_theme_color_override(&"font_hover_pressed_color", pressed)
	b.add_theme_color_override(&"font_disabled_color", normal)


func _ramp(i: int) -> Color:
	return _t.icone_rampa[i] if i < _t.icone_rampa.size() else _t.destaque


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
	dim.color = HudTheme.with_alpha(_t.sombra, DIM_ALPHA)
	_quit_dialog.add_child(dim)
	UiStyle.full_rect(dim)
	var center: CenterContainer = CenterContainer.new()
	_quit_dialog.add_child(center)
	_quit_center = center
	_quit_panel = PanelContainer.new()
	_quit_panel.add_theme_stylebox_override(&"panel", _t.box(HudTheme.with_alpha(_t.painel, QUIT_PANEL_ALPHA),
		PANEL_RADIUS, HudTheme.with_alpha(_t.contorno, 0.55), 1, Vector2(UiStyle.PANEL_PAD, UiStyle.PANEL_PAD)))
	center.add_child(_quit_panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override(&"separation", QUIT_SEPARATION)
	_quit_panel.add_child(col)
	var title: Label = _label(QUIT_TEXT, SIZE_QUIT_TITLE, _t.texto, _title_font)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 16)
	col.add_child(buttons)
	_quit_no = _ghost("Não", _t.texto)
	_quit_no.custom_minimum_size = QUIT_BUTTON_SIZE
	_quit_no.pressed.connect(cancel_quit)
	buttons.add_child(_quit_no)
	var yes: Button = _ghost("Sim", _t.contorno.lerp(_t.texto, QUIT_TINT))
	yes.custom_minimum_size = QUIT_BUTTON_SIZE
	yes.pressed.connect(confirm_quit)
	buttons.add_child(yes)


## D-122: the live 3D background (instance of menu_fundo.tscn).
func get_background() -> Node:
	return _background


## D-145: the translucent moss panel with the choices and "Jogar".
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
	open_loadout()


func _on_history_pressed() -> void:
	open_history()


func _on_controls_pressed() -> void:
	open_controls()


func _on_options_pressed() -> void:
	open_options()


func _on_shop_pressed() -> void:
	open_shop()


## Shows the current choice on the segments, the submode line and the summary.
func _refresh() -> void:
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
	_desc.text = str(SUBMODE_DESC.get(_submode, ""))
	var parts: Array[String] = [Flow.submode_name(_submode)]
	if not survivor:
		parts.append("%d min" % _duration)
		parts.append(Flow.level_name(_level))
	_summary.text = "  ·  ".join(parts)
