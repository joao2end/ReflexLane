extends Control
## D-116: the loadout screen (montagem) between the menu's "Jogar" and the Kiting match: 1 armor
## + up to 2 weapons, among those the missions unlocked (the locked ones show, disabled, with the
## mission that unlocks them). D-158: only pieces bought in the shop go in (one made available by
## its mission and not bought yet says it is in the Loja), and up to get_weapon_slots() weapons
## (1 to 3, slots bought in the shop). "Começar" saves the loadout and opens the match with the menu's
## choices; "Voltar" goes back to the menu. Same visual language as the menu (D-145) and the HUD
## (D-137): the live clearing behind (D-122) with the heroine holding weapon 1 (D-120) and wearing
## the armor's colour, a moss column on the left. Contract: tests/CONTRATO_arsenal_d116.md.
## D-158 phase 4: a "Seletor" button opens the Seletor screen (seletor.tscn) once it is bought in the
## Loja; before that it shows disabled, its tip pointing to the Loja.
## D-162: every armor/weapon card shows the piece's pre-rendered thumbnail (Miniaturas, the same
## texture as the Loja) in a slot frame on its left; a piece not bought (locked, or available in the
## Loja) has it dimmed. The column stays inside 45% of the width (D-145).
## Contract: tests/CONTRATO_imagens_loja_d162.md, "Montagem".

signal scene_requested(next: Node)

const BACKGROUND_SCENE: String = "res://src/ui/menu_fundo.tscn"
const ACTION_BACK: StringName = &"menu_back"
const KICKER: String = "ANTES DA PARTIDA"
const TITLE: String = "MONTAGEM"
const ARMOR_SECTION: String = "ARMADURA"
## D-158: the weapon section names the slots and their keys.
const WEAPON_SECTION: Array[String] = ["ARMA (1 ESPAÇO · TECLA 1)", "ARMAS (ATÉ 2 · TECLAS 1 E 2)",
	"ARMAS (ATÉ 3 · TECLAS 1, 2 E 3)"]
const IN_SHOP: String = "Liberada · compre na Loja"
const LOCKED_PREFIX: String = "Missão: %s"
const HINT_LOCKED: String = "%s — %s (%d/%d)"
const HINT_DEFAULT: String = "Escolha 1 armadura e as armas. As missões liberam peças na Loja."
const SELECTOR_SCENE: String = "res://src/ui/seletor.tscn"
const SELECTOR_TEXT: String = "Seletor"
const SELECTOR_TIP: String = "Tire armas e tomos do sorteio das cartas."
const SELECTOR_TIP_LOCKED: String = "Compre o Seletor na Loja (libera com %d missões) para tirar armas e tomos do sorteio."
const SLOT_LINE: String = "Q %s   ·   W %s   ·   E %s   ·   R %s\nPassiva: %s"

## --- layout (px at the 1920x1080 reference) ---
## D-162: 64 + 760 = 824 px, inside 45% of 1920 (864).
const MARGIN: Vector2 = Vector2(64.0, 32.0)
const COLUMN_W: float = 760.0
const PANEL_RADIUS: int = 20
const PANEL_PAD: Vector2 = Vector2(28.0, 20.0)
const PANEL_SEPARATION: int = 8
const GRID_GAP: int = 8
const CARD_RADIUS: int = 12
const CARD_PAD: Vector2 = Vector2(10.0, 4.0)
const ARMOR_H: float = 76.0
const WEAPON_H: float = 76.0
## D-162: the thumbnail (>= 64 logical px, D-121), its frame padding and the gap to the text.
const IMAGE_SIZE: float = 64.0
const IMAGE_FRAME_PAD: float = 2.0
const IMAGE_GAP: float = 12.0
const IMAGE_RADIUS: int = 8
## Not bought: neutral dark tint on the image (never hidden); bought: untinted.
const IMAGE_DIM_SHADE: float = 0.5
const IMAGE_DIM_ALPHA: float = 0.85
const PLAY_H: float = 72.0
const PLAY_RADIUS: int = 16
const GHOST_H: float = 56.0
const GHOST_RADIUS: int = 12
const SCRIM_ALPHA: float = 0.66
const SCRIM_END: float = 0.58
const SIZE_KICKER: int = 19
const SIZE_TITLE: int = 64
const SIZE_SUMMARY: int = 22
const SIZE_SECTION: int = 18
const SIZE_CARD: int = 22
const SIZE_CARD_SMALL: int = 18
const SIZE_DETAIL: int = 19
const SIZE_PLAY: int = 32
const SIZE_GHOST: int = 21
const TITLE_EMBOLDEN: float = 1.1
const BOLD_EMBOLDEN: float = 0.6
const CAPS_SPACING: int = 3

var auto_navigate: bool = true

var _arsenal: Arsenal
var _store: ProgressStore
var _setup: Dictionary = {}
var _armor: String = ""
var _weapons: Array = []
var _armor_buttons: Dictionary = {}
var _weapon_buttons: Dictionary = {}
## D-162: piece id -> its TextureRect (inside the card's button).
var _images: Dictionary = {}
var _detail: Label
var _hint: Label
var _start_button: Button
var _selector_button: Button
var _background: Node
var _held: HeldWeapon
## D-159: the outfit of the 4 armors on the heroine of the background (the same pool as in the match).
var _outfit: HeroOutfit
var _t: HudTheme
var _bold: FontVariation
var _title_font: FontVariation
var _caps_font: FontVariation
var _confirmed: bool = false
## The default weapon was let go: it is replaced by the next weapon picked.
var _placeholder: bool = false


## Menu choices: {"level" (or the legacy "elo"), "submode", "duration_s"} (no duration in the Survivor).
func setup(cfg: Dictionary) -> void:
	_setup = cfg.duplicate()


func _init() -> void:
	_arsenal = Arsenal.get_default()


func _ready() -> void:
	UiStyle.full_rect(self)
	_store = ProgressStore.new()
	var lo: Dictionary = _store.loadout()
	_armor = str(lo.get("armor", _arsenal.default_armor))
	_weapons = (lo.get("weapons", [_arsenal.default_weapon]) as Array).duplicate()
	_build()
	_refresh()
	_start_button.grab_focus.call_deferred()


func get_armor() -> String:
	return _armor


func get_weapons() -> Array:
	return _weapons.duplicate()


## D-162: the image of piece `id`'s card (null for an unknown id).
func get_item_image(id: String) -> TextureRect:
	return _images.get(id, null) as TextureRect


## D-158: weapon slots bought (1 to max_weapons).
func get_weapon_slots() -> int:
	return _store.weapon_slots()


## Wears armor `id`; false for a locked or unknown one.
func select_armor(id: String) -> bool:
	if _arsenal.get_armor(id) == null or not _store.is_unlocked(id):
		return false
	_armor = id
	_refresh()
	return true


## Takes `id` out (if another weapon stays) or puts it in (bought, fewer than the slots, D-158).
## The default weapon alone can be let go: it stays as a placeholder (still the loadout) until
## another weapon is picked, which takes its place.
func toggle_weapon(id: String) -> bool:
	if _weapons.has(id):
		if _weapons.size() <= 1:
			if id != _arsenal.default_weapon:
				return false
			_placeholder = not _placeholder
			_refresh()
			return true
		_weapons.erase(id)
		_refresh()
		return true
	if _arsenal.get_weapon(id) == null or not _store.is_unlocked(id):
		return false
	if _placeholder:
		_weapons.clear()
		_placeholder = false
	elif _weapons.size() >= get_weapon_slots():
		return false
	_weapons.append(id)
	_refresh()
	return true


## Saves the loadout and opens the Kiting match with it (emits scene_requested once).
func confirm() -> Node:
	if _confirmed:
		return null
	_confirmed = true
	_store.set_loadout(_armor, _weapons)
	var level: String = str(_setup.get("level", _setup.get("elo", Difficulty.DEFAULT_LEVEL)))
	var submode: String = str(_setup.get("submode", KitingRun.SUBMODE_MISTO))
	var extra: Dictionary = Flow.play_extra("kiting", float(_setup.get("duration_s", 0.0)), submode)
	extra.merge(Flow.loadout_extra(_armor, _weapons), true)
	var next: Node = Flow.build_mode("kiting", level, extra)
	_request(next)
	return next


## D-158 phase 4: opens the Seletor (only with it bought; else nothing). The menu choices go along so
## its "Voltar" comes back to this same montagem.
func open_selector() -> Node:
	if not _store.selector_unlocked():
		return null
	var packed: PackedScene = load(SELECTOR_SCENE) as PackedScene
	if packed == null:
		return null
	var next: Node = packed.instantiate()
	next.call(&"setup", _setup)
	_request(next)
	return next


func back() -> Node:
	var next: Node = Flow.build_menu()
	_request(next)
	return next


func _request(next: Node) -> void:
	scene_requested.emit(next)
	if auto_navigate:
		Flow.go_to(self, next)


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
		_background = packed_bg.instantiate()
		add_child(_background)
		_dress_hero()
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
	var summary: Label = _label(_summary_text(), SIZE_SUMMARY, _t.texto_suave, _bold)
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


func _summary_text() -> String:
	var submode: String = str(_setup.get("submode", KitingRun.SUBMODE_MISTO))
	var parts: Array[String] = [Flow.submode_name(submode)]
	if submode != KitingRun.SUBMODE_SURVIVOR:
		var secs: float = float(_setup.get("duration_s", 0.0))
		if secs > 0.0:
			parts.append("%d min" % roundi(secs / 60.0))
		parts.append(Flow.level_name(str(_setup.get("level", Difficulty.DEFAULT_LEVEL))))
	return "  ·  ".join(parts)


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
	var sb: StyleBoxFlat = _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), PANEL_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.4), 1, PANEL_PAD)
	panel.add_theme_stylebox_override(&"panel", sb)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", PANEL_SEPARATION)
	panel.add_child(v)
	v.add_child(_label(ARMOR_SECTION, SIZE_SECTION, _t.texto_suave, _caps_font))
	var armors: GridContainer = _grid()
	for a: ArmorDef in _arsenal.armors:
		var b: Button = _card(a.id, ARMOR_H)
		b.pressed.connect(_on_armor_pressed.bind(a.id))
		_hover_hint(b, a.id)
		armors.add_child(b)
		_armor_buttons[a.id] = b
	v.add_child(armors)
	_detail = _label("", SIZE_DETAIL, _t.texto_suave, ThemeDB.fallback_font)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size = Vector2(COLUMN_W - PANEL_PAD.x * 2.0, 0.0)
	v.add_child(_detail)
	v.add_child(_hairline())
	var slots: int = clampi(get_weapon_slots(), 1, WEAPON_SECTION.size())
	v.add_child(_label(WEAPON_SECTION[slots - 1], SIZE_SECTION, _t.texto_suave, _caps_font))
	var weapons: GridContainer = _grid()
	for w: WeaponDef in _arsenal.weapons:
		var b: Button = _card(w.id, WEAPON_H)
		b.pressed.connect(_on_weapon_pressed.bind(w.id))
		_hover_hint(b, w.id)
		weapons.add_child(b)
		_weapon_buttons[w.id] = b
	v.add_child(weapons)
	_hint = _label(HINT_DEFAULT, SIZE_DETAIL, _t.texto_suave, ThemeDB.fallback_font)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(COLUMN_W - PANEL_PAD.x * 2.0, 0.0)
	v.add_child(_hint)
	return panel


func _grid() -> GridContainer:
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override(&"h_separation", GRID_GAP)
	g.add_theme_constant_override(&"v_separation", GRID_GAP)
	return g


## A card: a toggle button with the piece's image on the left; chosen = leaf fill and dark text.
func _card(id: String, h: float) -> Button:
	var b: Button = Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2((COLUMN_W - PANEL_PAD.x * 2.0 - GRID_GAP) * 0.5, h)
	b.add_theme_font_override(&"font", _bold)
	b.add_theme_font_size_override(&"font_size", SIZE_CARD)
	b.add_theme_color_override(&"font_color", _t.texto)
	b.add_theme_color_override(&"font_hover_color", _t.texto)
	b.add_theme_color_override(&"font_focus_color", _t.texto)
	b.add_theme_color_override(&"font_pressed_color", _t.painel)
	b.add_theme_color_override(&"font_hover_pressed_color", _t.painel)
	b.add_theme_color_override(&"font_disabled_color", HudTheme.with_alpha(_t.texto_suave, 0.7))
	var track: Color = HudTheme.with_alpha(_t.slot, 0.92)
	var edge: Color = HudTheme.with_alpha(_t.contorno, 0.35)
	b.add_theme_stylebox_override(&"normal", _card_box(track, edge, 1))
	b.add_theme_stylebox_override(&"hover", _card_box(HudTheme.with_alpha(_t.slot, 1.0),
		HudTheme.with_alpha(_t.contorno, 0.7), 1))
	b.add_theme_stylebox_override(&"pressed", _card_box(_t.destaque, _t.texto, 0))
	b.add_theme_stylebox_override(&"hover_pressed", _card_box(_ramp(2), _t.texto, 0))
	b.add_theme_stylebox_override(&"disabled", _card_box(HudTheme.with_alpha(_t.painel, 0.5),
		HudTheme.with_alpha(_t.contorno, 0.2), 1))
	b.add_theme_stylebox_override(&"focus", _t.focus_ring(CARD_RADIUS))
	b.pressed.connect(func() -> void: Sfx.play("ui_click"))
	_images[id] = _add_image(b, id)
	return b


## D-162: the dimmed tint of a piece that cannot be taken yet (grey, still visible).
static func _image_dim() -> Color:
	return HudTheme.with_alpha(Color.WHITE.darkened(IMAGE_DIM_SHADE), IMAGE_DIM_ALPHA)


## A card box whose text starts right of the image.
func _card_box(bg: Color, edge: Color, edge_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = _t.box(bg, CARD_RADIUS, edge, edge_w, CARD_PAD)
	sb.content_margin_left = CARD_PAD.x + IMAGE_SIZE + IMAGE_FRAME_PAD * 2.0 + IMAGE_GAP
	return sb


## D-162: the piece's thumbnail in a slot frame, pinned to the left of the card (vertically centred).
func _add_image(b: Button, id: String) -> TextureRect:
	var side: float = IMAGE_SIZE + IMAGE_FRAME_PAD * 2.0
	var frame: PanelContainer = PanelContainer.new()
	frame.name = "Moldura"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override(&"panel", _t.box(HudTheme.with_alpha(_t.slot, 1.0), IMAGE_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.45), 1, Vector2(IMAGE_FRAME_PAD, IMAGE_FRAME_PAD)))
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = CARD_PAD.x
	frame.offset_right = CARD_PAD.x + side
	frame.offset_top = -side * 0.5
	frame.offset_bottom = side * 0.5
	var img: TextureRect = TextureRect.new()
	img.name = "Imagem"
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.texture = Miniaturas.texture_for(id)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size = Vector2(IMAGE_SIZE, IMAGE_SIZE)
	frame.add_child(img)
	b.add_child(frame)
	return img


func _actions() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	_start_button = Button.new()
	_start_button.text = "Começar"
	_start_button.focus_mode = Control.FOCUS_ALL
	_start_button.custom_minimum_size = Vector2(0.0, PLAY_H)
	_start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_button.add_theme_font_override(&"font", _title_font)
	_start_button.add_theme_font_size_override(&"font_size", SIZE_PLAY)
	for k: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
		_start_button.add_theme_color_override(k, _t.painel)
	_start_button.add_theme_stylebox_override(&"normal", _t.box(_t.destaque, PLAY_RADIUS))
	_start_button.add_theme_stylebox_override(&"hover", _t.box(_ramp(2), PLAY_RADIUS))
	_start_button.add_theme_stylebox_override(&"pressed", _t.box(_ramp(1), PLAY_RADIUS))
	_start_button.add_theme_stylebox_override(&"focus", _t.focus_ring(PLAY_RADIUS, 3, 6.0))
	_start_button.pressed.connect(func() -> void:
		Sfx.play("ui_click")
		confirm())
	row.add_child(_start_button)
	_selector_button = _ghost_button(SELECTOR_TEXT)
	var unlocked: bool = _store.selector_unlocked()
	_selector_button.disabled = not unlocked
	var sel_item: ShopItemDef = Progression.get_default().get_item(ProgressStore.SELECTOR_ID)
	var need: int = sel_item.missions_required if sel_item != null else 0
	_selector_button.tooltip_text = SELECTOR_TIP if unlocked else SELECTOR_TIP_LOCKED % need
	_selector_button.pressed.connect(func() -> void:
		Sfx.play("ui_click")
		open_selector())
	row.add_child(_selector_button)
	var back_button: Button = Button.new()
	back_button.text = "Voltar"
	back_button.focus_mode = Control.FOCUS_ALL
	back_button.custom_minimum_size = Vector2(200.0, GHOST_H)
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.add_theme_font_override(&"font", _bold)
	back_button.add_theme_font_size_override(&"font_size", SIZE_GHOST)
	back_button.add_theme_color_override(&"font_color", _t.texto_suave)
	back_button.add_theme_color_override(&"font_hover_color", _t.texto)
	back_button.add_theme_color_override(&"font_focus_color", _t.texto)
	var pad: Vector2 = Vector2(22.0, 6.0)
	back_button.add_theme_stylebox_override(&"normal", _t.box(HudTheme.with_alpha(_t.painel, 0.55), GHOST_RADIUS,
		_t.texto, 0, pad))
	var h: StyleBoxFlat = _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), GHOST_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.5), 1, pad)
	back_button.add_theme_stylebox_override(&"hover", h)
	back_button.add_theme_stylebox_override(&"pressed", h)
	back_button.add_theme_stylebox_override(&"focus", _t.focus_ring(GHOST_RADIUS))
	back_button.pressed.connect(func() -> void:
		Sfx.play("ui_click")
		back())
	row.add_child(back_button)
	return row


## A quiet moss button like "Voltar" (cream text; dimmed when disabled).
func _ghost_button(text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(180.0, GHOST_H)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override(&"font", _bold)
	b.add_theme_font_size_override(&"font_size", SIZE_GHOST)
	b.add_theme_color_override(&"font_color", _t.texto_suave)
	b.add_theme_color_override(&"font_hover_color", _t.texto)
	b.add_theme_color_override(&"font_focus_color", _t.texto)
	b.add_theme_color_override(&"font_pressed_color", _t.texto)
	b.add_theme_color_override(&"font_disabled_color", HudTheme.with_alpha(_t.texto_suave, 0.5))
	var pad: Vector2 = Vector2(22.0, 6.0)
	b.add_theme_stylebox_override(&"normal", _t.box(HudTheme.with_alpha(_t.painel, 0.55), GHOST_RADIUS,
		_t.texto, 0, pad))
	b.add_theme_stylebox_override(&"disabled", _t.box(HudTheme.with_alpha(_t.painel, 0.35), GHOST_RADIUS,
		_t.texto, 0, pad))
	var h: StyleBoxFlat = _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), GHOST_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.5), 1, pad)
	b.add_theme_stylebox_override(&"hover", h)
	b.add_theme_stylebox_override(&"pressed", h)
	b.add_theme_stylebox_override(&"focus", _t.focus_ring(GHOST_RADIUS))
	return b


func _hairline() -> Control:
	var c: Control = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0.0, 2.0)
	var col: Color = HudTheme.with_alpha(_t.contorno, 0.3)
	c.draw.connect(func() -> void:
		c.draw_line(Vector2(0.0, 1.0), Vector2(c.size.x, 1.0), col, 1.0, true))
	return c


func _label(text: String, size: int, color: Color, font: Font) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


func _ramp(i: int) -> Color:
	return _t.icone_rampa[i] if i < _t.icone_rampa.size() else _t.destaque


# --- heroine in the background ------------------------------------------------------------

## D-120/D-159: the heroine of the clearing holds weapon 1 (the same models as in the match) and
## wears the chosen armor (the same outfit pieces as in the match).
func _dress_hero() -> void:
	var hero: Node3D = _background.call(&"get_hero") as Node3D if _background.has_method(&"get_hero") else null
	if hero == null:
		# menu_fundo builds its heroine in _ready: dress her once it is in the tree.
		_background.ready.connect(_dress_hero, CONNECT_ONE_SHOT)
		return
	_held = HeldWeapon.attach(hero, _weapons[0] if not _weapons.is_empty() else _arsenal.default_weapon)
	_outfit = HeroOutfit.attach(hero, _armor)
	_refresh()


## D-159: the outfit worn by the heroine of the background (null until she is ready).
func get_outfit() -> HeroOutfit:
	return _outfit


# --- state -> screen ------------------------------------------------------------------------

func _on_armor_pressed(id: String) -> void:
	select_armor(id)
	_refresh()


func _on_weapon_pressed(id: String) -> void:
	toggle_weapon(id)
	_refresh()


func _hover_hint(b: Button, id: String) -> void:
	var show: Callable = func() -> void: _show_hint(id)
	b.focus_entered.connect(show)
	b.mouse_entered.connect(show)


## A locked item tells its mission and the progress; an unlocked one what it does.
func _show_hint(id: String) -> void:
	if _hint == null:
		return
	var m: MissionDef = _arsenal.mission_unlocking(id)
	if _store.shop_state(id) == ProgressStore.SHOP_AVAILABLE:
		_hint.text = IN_SHOP
	elif m != null and not _store.is_unlocked(id):
		_hint.text = HINT_LOCKED % [m.name, m.description, int(_store.mission_progress(m.id)), int(m.target)]
	else:
		_hint.text = HINT_DEFAULT


func _refresh() -> void:
	if _armor_buttons.is_empty():
		return
	for a: ArmorDef in _arsenal.armors:
		var b: Button = _armor_buttons[a.id] as Button
		_paint(b, a.id, a.name, a.id == _armor, "")
	for w: WeaponDef in _arsenal.weapons:
		var b: Button = _weapon_buttons[w.id] as Button
		var k: int = _weapons.find(w.id)
		var held: bool = k >= 0 and not _placeholder
		_paint(b, w.id, w.name, held, "%d · " % (k + 1) if held else "")
	var def: ArmorDef = _arsenal.get_armor(_armor)
	if def != null and _detail != null:
		_detail.text = SLOT_LINE % [def.slot_name("q"), def.slot_name("w"), def.slot_name("e"), def.slot_name("r"),
			def.slot_name("passive")]
	if _held != null and not _weapons.is_empty():
		_held.show_weapon(str(_weapons[0]))
	if _outfit != null:
		_outfit.show_armor(_armor)
		if def != null:
			_outfit.paint_emblem(def.color)


func _paint(b: Button, id: String, item_name: String, chosen: bool, prefix: String) -> void:
	var unlocked: bool = _store.is_unlocked(id)
	b.disabled = not unlocked
	var img: TextureRect = _images.get(id, null) as TextureRect
	if img != null:
		img.modulate = Color.WHITE if unlocked else _image_dim()
	b.set_pressed_no_signal(chosen and unlocked)
	var m: MissionDef = _arsenal.mission_unlocking(id)
	if unlocked:
		b.text = prefix + item_name
		b.tooltip_text = ""
		b.add_theme_font_size_override(&"font_size", SIZE_CARD)
	elif _store.shop_state(id) == ProgressStore.SHOP_AVAILABLE:
		b.text = item_name + "\n" + IN_SHOP
		b.tooltip_text = IN_SHOP
		b.add_theme_font_size_override(&"font_size", SIZE_CARD_SMALL)
	else:
		var mission: String = m.name if m != null else ""
		b.text = item_name + "\n" + LOCKED_PREFIX % mission
		b.tooltip_text = (m.description if m != null else "")
		b.add_theme_font_size_override(&"font_size", SIZE_CARD_SMALL)
