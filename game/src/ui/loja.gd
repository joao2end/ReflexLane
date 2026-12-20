extends Control
## D-158 (phase 1): the shop (Loja), opened from the menu. Every piece of res://data/progressao.tres
## (the weapons and armors that are not default, the 2nd/3rd weapon slots and, D-158 phase 4, the
## Seletor under RECURSOS) as a card in one of
## three states: travada (disabled, with the mission that makes it available, or the number of
## missions for a slot), liberada (its price in Pearls; active only with enough Pearls) and comprada
## (disabled). Pressing a card buys it (ProgressStore.buy) and the balance/states change at once.
## Same visual language as the menu (D-145) and the montagem: the live clearing behind (D-122), a
## moss scrim and a moss column on the left (HudTheme, D-137). Contract:
## tests/CONTRATO_progressao_d158_f1.md, "Loja".
## D-162: every card shows the piece's pre-rendered thumbnail (Miniaturas) in a slot-coloured frame
## on its left; a locked piece's image is dimmed (still visible), any other state shows it bright.
## The shop leaves the 45% rule: equipment (3 columns) and slots/resources side by side, the passive
## items (5 columns) under both, "Voltar" on the title row; up to 96% of the width, no scrolling.
## Contract: tests/CONTRATO_imagens_loja_d162.md.

signal scene_requested(next: Node)

const BACKGROUND_SCENE: String = "res://src/ui/menu_fundo.tscn"
const ACTION_BACK: StringName = &"menu_back"
const KICKER: String = "ENTRE AS PARTIDAS"
const TITLE: String = "LOJA"
## D-162: the sections of each of the two panels (left, right).
const PANELS: Array = [
	[[ShopItemDef.KIND_WEAPON, "ARMAS"], [ShopItemDef.KIND_ARMOR, "ARMADURAS"]],
	[[ShopItemDef.KIND_SLOT, "ESPAÇOS DE ARMA"], [ShopItemDef.KIND_RESOURCE, "RECURSOS"]],
]
const BALANCE: String = "%d %s"
const STATE_OWNED: String = "Comprada"
const STATE_PRICE: String = "%d %s"
const STATE_MISSION: String = "Missão: %s"
const STATE_SLOT: String = "Libera com %d missões (%d/%d)"
const HINT_DEFAULT: String = "As missões liberam as peças; as %s das partidas compram."
const HINT_MISSION: String = "%s — %s (%d/%d)"
const HINT_SLOT: String = "Conclua %d missões para liberar (%d/%d)."
const HINT_BUY: String = "Liberada: compre por %d %s."
const HINT_SHORT: String = "Liberada por %d %s: faltam %d."
## D-164: armors are conquered by their mission (no price, no purchase).
const STATE_CONQUERED: String = "Conquistada"
const HINT_CONQUERED: String = "Conquistada: escolha na montagem."
const HINT_OWNED: String = "Já é sua: escolha na montagem."
## D-158 phase 3: the passive items locked at the start (a second panel on the right).
const ITEMS_SECTION: String = "ITENS DA PARTIDA"
const ITEM_RARITY: String = "%s · %s"
const HINT_ITEM_OWNED: String = "Já é seu: entra no sorteio dos baús e das quedas."
## D-168: the fixed "Detalhes" panel (name, kind/rarity, effect, how to get it) under the side cards.
const DETAIL_DEFAULT_NAME: String = "Como funciona"
const DETAIL_DEFAULT_EFFECT: String = "Passe o mouse (ou o foco) numa peça para ver o que ela faz e como conseguir."
const KIND_NAMES: Dictionary = {
	ShopItemDef.KIND_WEAPON: "Arma", ShopItemDef.KIND_SLOT: "Espaço de arma", ShopItemDef.KIND_RESOURCE: "Recurso",
}
const KIND_ARMOR: String = "Armadura"
const KIND_ITEM: String = "Item da partida · %s"

## --- layout (px at the 1920x1080 reference) ---
const MARGIN: Vector2 = Vector2(64.0, 32.0)
## D-162: the equipment panel (3 columns) and the slots/resources panel (2 columns) side by side, the
## items panel (5 columns) under both: 64 + 1080 + 24 + 660 = 1828 px, inside 96% of 1920 (1843).
const PANEL_W: float = 1080.0
const SIDE_PANEL_W: float = 660.0
const PANEL_COLUMNS: int = 3
const SIDE_COLUMNS: int = 2
const ITEM_COLUMNS: int = 5
const PANELS_GAP: int = 24
const PANEL_RADIUS: int = 20
const PANEL_PAD: Vector2 = Vector2(28.0, 20.0)
const PANEL_SEPARATION: int = 10
const GRID_GAP: int = 8
const CARD_RADIUS: int = 12
const CARD_PAD: Vector2 = Vector2(12.0, 6.0)
const CARD_H: float = 80.0
const DOT_SIZE: int = 18
## D-162: the thumbnail (>= 64 logical px, D-121), its frame padding and the gap to the text.
const IMAGE_SIZE: float = 64.0
const IMAGE_FRAME_PAD: float = 2.0
const IMAGE_GAP: float = 12.0
const IMAGE_RADIUS: int = 8
## Locked piece: neutral dark tint on the image (never hidden); otherwise untinted.
const IMAGE_DIM_SHADE: float = 0.5
const IMAGE_DIM_ALPHA: float = 0.85
const GHOST_H: float = 56.0
const GHOST_RADIUS: int = 12
const SCRIM_ALPHA: float = 0.66
const SCRIM_END: float = 0.58
const SIZE_KICKER: int = 19
const SIZE_TITLE: int = 64
const SIZE_BALANCE: int = 30
const SIZE_SECTION: int = 18
const SIZE_CARD: int = 19
const SIZE_DETAIL: int = 19
const SIZE_DETAIL_NAME: int = 24
const SIZE_DETAIL_SMALL: int = 18
## D-168: the details box keeps its height (lines reserved) so hovering never moves the screen.
const DETAIL_PAD: Vector2 = Vector2(16.0, 10.0)
const DETAIL_EFFECT_LINES: int = 2
const DETAIL_HOW_LINES: int = 2
const SIZE_GHOST: int = 21
const TITLE_EMBOLDEN: float = 1.1
const BOLD_EMBOLDEN: float = 0.6
const CAPS_SPACING: int = 3

var auto_navigate: bool = true

var _store: ProgressStore
var _prog: Progression
var _arsenal: Arsenal
var _loot: LootParams
var _buttons: Dictionary = {}
## D-162: piece id -> its TextureRect (inside the card's button).
var _images: Dictionary = {}
var _item_buttons: Dictionary = {}
var _balance: Label
## D-168: the "Detalhes" labels and the piece they show ("" = the default text).
var _detail_name: Label
var _detail_kind: Label
var _detail_effect: Label
var _detail_how: Label
var _detail_id: String = ""
var _back_button: Button
var _t: HudTheme
var _bold: FontVariation
var _title_font: FontVariation
var _caps_font: FontVariation


func _init() -> void:
	_prog = Progression.get_default()
	_arsenal = Arsenal.get_default()
	_loot = LootParams.get_default()


func _ready() -> void:
	UiStyle.full_rect(self)
	_store = ProgressStore.new()
	_build()
	_refresh()
	_back_button.grab_focus.call_deferred()


func get_pearls() -> int:
	return _store.pearls()


## "travada", "liberada" or "comprada" (ProgressStore.shop_state).
func item_state(id: String) -> String:
	return _store.shop_state(id)


## Buys `id` (available and with enough Pearls) and updates the screen; false when it cannot.
func buy(id: String) -> bool:
	var ok: bool = _store.buy(id)
	if ok:
		Sfx.play("pickup_weapon")
		Log.event("shop", "bought", {"id": id, "pearls": _store.pearls()})
	_refresh()
	return ok


## D-168: the effect text of piece `id`, straight from its data (weapon/armor, slot/resource, run item);
## "" for an unknown id.
func get_description(id: String) -> String:
	var w: WeaponDef = _arsenal.get_weapon(id)
	if w != null:
		return w.description
	var ar: ArmorDef = _arsenal.get_armor(id)
	if ar != null:
		return ar.description
	var it: ShopItemDef = _prog.get_item(id)
	if it != null:
		return it.description
	var pi: PassiveItemDef = _loot.get_item(id) if _loot != null else null
	return pi.description if pi != null else ""


## D-162: the image of piece `id`'s card (null for an unknown id).
func get_item_image(id: String) -> TextureRect:
	return _images.get(id, null) as TextureRect


func back() -> Node:
	var next: Node = Flow.build_menu()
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
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override(&"separation", 8)
	margin.add_child(col)
	var kicker: Label = _label(KICKER, SIZE_KICKER, _t.destaque, _caps_font)
	_t.text_shadow(kicker)
	col.add_child(kicker)
	var head: HBoxContainer = HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override(&"separation", 24)
	var title: Label = _label(TITLE, SIZE_TITLE, _t.texto, _title_font)
	_t.text_shadow(title, 0.55, 4, 10)
	head.add_child(title)
	head.add_child(_balance_chip())
	# D-162: "Voltar" sits on the title row so the three panels fit the height without scrolling.
	var back_row: Control = _actions()
	back_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(back_row)
	col.add_child(head)
	var panels: HBoxContainer = HBoxContainer.new()
	panels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panels.add_theme_constant_override(&"separation", PANELS_GAP)
	panels.add_child(_panel(PANELS[0] as Array, false, PANEL_W, PANEL_COLUMNS))
	panels.add_child(_panel(PANELS[1] as Array, true, SIDE_PANEL_W, SIDE_COLUMNS))
	col.add_child(panels)
	if _loot != null:
		col.add_child(_items_panel())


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


## The Pearls balance: a leaf pearl and "437 Pérolas" on a moss chip.
func _balance_chip() -> Control:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "Saldo"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override(&"panel", _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), GHOST_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.5), 1, Vector2(18.0, 6.0)))
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 10)
	var pearl: TextureRect = TextureRect.new()
	pearl.texture = HudTheme.disc(DOT_SIZE + 4)
	pearl.modulate = _t.texto
	pearl.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	pearl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pearl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pearl)
	_balance = _label("", SIZE_BALANCE, _t.texto, _bold)
	row.add_child(_balance)
	chip.add_child(row)
	return chip


## A moss panel with `sections` ([kind, title]); the side one also holds the details box (D-168).
func _panel(sections: Array, with_details: bool, width: float, columns: int) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "Painel"
	panel.custom_minimum_size = Vector2(width, 0.0)
	# D-168: both panels of the row share its height (the side one ends with the details box).
	panel.size_flags_vertical = Control.SIZE_FILL
	panel.add_theme_stylebox_override(&"panel", _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), PANEL_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.4), 1, PANEL_PAD))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", PANEL_SEPARATION)
	panel.add_child(v)
	for sec: Array in sections:
		v.add_child(_label(str(sec[1]), SIZE_SECTION, _t.texto_suave, _caps_font))
		var grid: GridContainer = GridContainer.new()
		grid.columns = columns
		grid.add_theme_constant_override(&"h_separation", GRID_GAP)
		grid.add_theme_constant_override(&"v_separation", GRID_GAP)
		var card_w: float = _card_width(width, columns)
		if str(sec[0]) == ShopItemDef.KIND_ARMOR:
			for ar: ArmorDef in _arsenal.armors:
				var ab: Button = _card(card_w)
				ab.name = "Peca_" + ar.id
				_images[ar.id] = _add_image(ab, ar.id)
				var ashow: Callable = func() -> void: _show_details(ar.id)
				ab.focus_entered.connect(ashow)
				ab.mouse_entered.connect(ashow)
				grid.add_child(ab)
				_buttons[ar.id] = ab
		for it: ShopItemDef in _items():
			if it == null or it.kind != str(sec[0]):
				continue
			var b: Button = _card(card_w)
			b.name = "Peca_" + it.id
			_images[it.id] = _add_image(b, it.id)
			b.pressed.connect(_on_card_pressed.bind(it.id))
			var show: Callable = func() -> void: _show_details(it.id)
			b.focus_entered.connect(show)
			b.mouse_entered.connect(show)
			grid.add_child(b)
			_buttons[it.id] = b
		v.add_child(grid)
	if with_details:
		# D-168: the details box sits at the bottom of the side panel.
		var spacer: Control = Control.new()
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(spacer)
		v.add_child(_details_box(width - PANEL_PAD.x * 2.0))
	return panel


## D-168: the fixed "Detalhes" box: name, kind/rarity, effect (from the data) and how to get it.
func _details_box(width: float) -> Control:
	var box: PanelContainer = PanelContainer.new()
	box.name = "Detalhes"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override(&"panel", _t.box(HudTheme.with_alpha(_t.slot, 0.92), CARD_RADIUS,
		HudTheme.with_alpha(_t.destaque, 0.55), 1, DETAIL_PAD))
	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override(&"separation", 4)
	box.add_child(v)
	var inner: float = width - DETAIL_PAD.x * 2.0
	# Name on the left and kind/rarity on the right of the same row.
	var head: HBoxContainer = HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override(&"separation", 12)
	_detail_name = _label("", SIZE_DETAIL_NAME, _t.texto, _bold)
	_detail_name.name = "Nome"
	_detail_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_t.text_shadow(_detail_name)
	_detail_kind = _label("", SIZE_DETAIL_SMALL, _t.destaque, _bold)
	_detail_kind.name = "Raridade"
	_detail_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_detail_kind.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_detail_name)
	head.add_child(_detail_kind)
	v.add_child(head)
	_detail_effect = _detail_label("Efeito", SIZE_DETAIL, _t.texto, ThemeDB.fallback_font, inner, DETAIL_EFFECT_LINES)
	_detail_how = _detail_label("Obtencao", SIZE_DETAIL_SMALL, _t.texto_suave, ThemeDB.fallback_font, inner,
		DETAIL_HOW_LINES)
	v.add_child(_detail_effect)
	v.add_child(_detail_how)
	return box


## A wrapping label that reserves `lines` lines (so the box keeps its height from piece to piece).
func _detail_label(node_name: String, size: int, color: Color, font: Font, width: float, lines: int) -> Label:
	var l: Label = _label("", size, color, font)
	l.name = node_name
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, ceilf(font.get_height(size)) * float(lines))
	return l


## D-158 phase 3: one card per passive item locked at the start (the rarity colour on the dot).
func _items_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PainelItens"
	var width: float = PANEL_W + float(PANELS_GAP) + SIDE_PANEL_W
	panel.custom_minimum_size = Vector2(width, 0.0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override(&"panel", _t.box(HudTheme.with_alpha(_t.painel, _t.painel_alpha), PANEL_RADIUS,
		HudTheme.with_alpha(_t.contorno, 0.4), 1, PANEL_PAD))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override(&"separation", PANEL_SEPARATION)
	panel.add_child(v)
	v.add_child(_label(ITEMS_SECTION, SIZE_SECTION, _t.texto_suave, _caps_font))
	var grid: GridContainer = GridContainer.new()
	grid.columns = ITEM_COLUMNS
	grid.add_theme_constant_override(&"h_separation", GRID_GAP)
	grid.add_theme_constant_override(&"v_separation", GRID_GAP)
	for it: PassiveItemDef in _loot.items:
		if it == null or it.starts_unlocked:
			continue
		var b: Button = _card(_card_width(width, ITEM_COLUMNS))
		_images[it.id] = _add_image(b, it.id)
		b.name = "Item_" + it.id
		b.pressed.connect(_on_card_pressed.bind(it.id))
		var show: Callable = func() -> void: _show_details(it.id)
		b.focus_entered.connect(show)
		b.mouse_entered.connect(show)
		grid.add_child(b)
		_item_buttons[it.id] = b
	v.add_child(grid)
	return panel


## D-158 phase 4: the loadout pieces, then the extras (the Seletor).
func _items() -> Array[ShopItemDef]:
	var out: Array[ShopItemDef] = []
	out.append_array(_prog.shop)
	out.append_array(_prog.extras)
	return out


## Slots and resources are made available by the number of missions done (not by one mission).
static func _by_count(it: ShopItemDef) -> bool:
	return it.kind == ShopItemDef.KIND_SLOT or it.kind == ShopItemDef.KIND_RESOURCE


## A card: the piece's image on the left, its name and its state; available = leaf outline.
func _card(width: float) -> Button:
	var b: Button = Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(width, CARD_H)
	b.add_theme_font_override(&"font", _bold)
	b.add_theme_font_size_override(&"font_size", SIZE_CARD)
	for k: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
		b.add_theme_color_override(k, _t.texto)
	b.add_theme_color_override(&"font_disabled_color", HudTheme.with_alpha(_t.texto_suave, 0.8))
	b.add_theme_stylebox_override(&"hover", _card_box(HudTheme.with_alpha(_t.slot, 1.0), _t.destaque, 2))
	b.add_theme_stylebox_override(&"pressed", _card_box(HudTheme.with_alpha(_t.slot, 1.0), _t.texto, 2))
	b.add_theme_stylebox_override(&"disabled", _card_box(HudTheme.with_alpha(_t.painel, 0.5),
		HudTheme.with_alpha(_t.contorno, 0.2), 1))
	b.add_theme_stylebox_override(&"focus", _t.focus_ring(CARD_RADIUS))
	return b


## D-162: the dimmed tint of a piece that cannot be taken yet (grey, still visible).
static func _image_dim() -> Color:
	return HudTheme.with_alpha(Color.WHITE.darkened(IMAGE_DIM_SHADE), IMAGE_DIM_ALPHA)


## Width of a card in a panel `panel_w` wide with `columns` columns.
static func _card_width(panel_w: float, columns: int) -> float:
	return floorf((panel_w - PANEL_PAD.x * 2.0 - float(GRID_GAP * (columns - 1))) / float(columns))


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

func _on_card_pressed(id: String) -> void:
	buy(id)


func _name_of(it: ShopItemDef) -> String:
	var n: String = _arsenal.item_name(it.id)
	return n if n != "" else it.name


func _refresh() -> void:
	if _balance == null:
		return
	var pearls: int = _store.pearls()
	_balance.text = BALANCE % [pearls, _prog.currency_name]
	for ar: ArmorDef in _arsenal.armors:
		_refresh_armor(ar)
	var done: int = _store.completed_missions().size()
	if _loot != null:
		_refresh_items(pearls)
	for it: ShopItemDef in _items():
		var b: Button = _buttons.get(it.id, null) as Button
		if b == null:
			continue
		var state: String = _store.shop_state(it.id)
		var line: String = ""
		var affordable: bool = false
		match state:
			ProgressStore.SHOP_OWNED:
				line = STATE_OWNED
			ProgressStore.SHOP_AVAILABLE:
				line = STATE_PRICE % [it.price, _prog.currency_name]
				affordable = pearls >= it.price
			_:
				if _by_count(it):
					line = STATE_SLOT % [it.missions_required, mini(done, it.missions_required), it.missions_required]
				else:
					var m: MissionDef = _arsenal.mission_unlocking(it.id)
					line = STATE_MISSION % (m.name if m != null else "")
		b.text = _name_of(it) + "\n" + line
		b.tooltip_text = _tooltip(it.id)
		b.disabled = not affordable
		# Bought in leaf, available without Pearls in soft cream, locked dimmed (all disabled).
		var off: Color = HudTheme.with_alpha(_t.texto_suave, 0.8)
		if state == ProgressStore.SHOP_OWNED:
			off = _t.destaque
		elif state == ProgressStore.SHOP_AVAILABLE:
			off = _t.texto_suave
		b.add_theme_color_override(&"font_disabled_color", off)
		var normal_edge: Color = _t.destaque if affordable else HudTheme.with_alpha(_t.contorno, 0.35)
		b.add_theme_stylebox_override(&"normal", _card_box(HudTheme.with_alpha(_t.slot, 0.92), normal_edge,
			2 if affordable else 1))
		# D-162: only a locked piece dims its image (generic over the states of shop_state).
		var img: TextureRect = _images.get(it.id, null) as TextureRect
		if img != null:
			img.modulate = _image_dim() if state == ProgressStore.SHOP_LOCKED else Color.WHITE
	_show_details(_detail_id)


func _refresh_items(pearls: int) -> void:
	for id: Variant in _item_buttons:
		var it: PassiveItemDef = _loot.get_item(str(id))
		var b: Button = _item_buttons[id] as Button
		var state: String = _store.shop_state(it.id)
		var rarity: String = _loot.rarity_name(it.rarity)
		var line: String = ""
		var affordable: bool = false
		match state:
			ProgressStore.SHOP_OWNED:
				line = STATE_OWNED
			ProgressStore.SHOP_AVAILABLE:
				line = STATE_PRICE % [it.price, _prog.currency_name]
				affordable = pearls >= it.price
			_:
				var m: MissionDef = _arsenal.get_mission(it.unlock_mission)
				line = STATE_MISSION % (m.name if m != null else it.unlock_mission)
		b.text = it.name + "\n" + ITEM_RARITY % [rarity, line]
		b.tooltip_text = _tooltip(it.id)
		b.disabled = not affordable
		var off: Color = HudTheme.with_alpha(_t.texto_suave, 0.8)
		if state == ProgressStore.SHOP_OWNED:
			off = _t.destaque
		elif state == ProgressStore.SHOP_AVAILABLE:
			off = _t.texto_suave
		b.add_theme_color_override(&"font_disabled_color", off)
		var normal_edge: Color = _t.destaque if affordable else HudTheme.with_alpha(_t.contorno, 0.35)
		b.add_theme_stylebox_override(&"normal", _card_box(HudTheme.with_alpha(_t.slot, 0.92), normal_edge,
			2 if affordable else 1))
		# D-162: only a locked item dims its image.
		var img: TextureRect = _images.get(it.id, null) as TextureRect
		if img != null:
			img.modulate = _image_dim() if state == ProgressStore.SHOP_LOCKED else Color.WHITE


## D-164: an armor card has no price and no purchase: "Conquistada" or "Missão: <name>".
func _refresh_armor(ar: ArmorDef) -> void:
	var b: Button = _buttons.get(ar.id, null) as Button
	if b == null:
		return
	var won: bool = _store.shop_state(ar.id) == ProgressStore.SHOP_CONQUERED
	var line: String = STATE_CONQUERED
	if not won:
		var m: MissionDef = _arsenal.mission_unlocking(ar.id)
		line = STATE_MISSION % (m.name if m != null else "")
	b.text = ar.name + "\n" + line
	b.tooltip_text = _tooltip(ar.id)
	b.disabled = true
	b.add_theme_color_override(&"font_disabled_color", _t.destaque if won else HudTheme.with_alpha(_t.texto_suave, 0.8))
	b.add_theme_stylebox_override(&"normal", _card_box(HudTheme.with_alpha(_t.slot, 0.92),
		HudTheme.with_alpha(_t.contorno, 0.35), 1))
	b.add_theme_stylebox_override(&"disabled", _card_box(HudTheme.with_alpha(_t.slot, 0.92),
		HudTheme.with_alpha(_t.contorno, 0.35), 1))
	var img: TextureRect = _images.get(ar.id, null) as TextureRect
	if img != null:
		img.modulate = Color.WHITE if won else _image_dim()


## D-168: a card's tooltip: what the piece does, then how to get it.
func _tooltip(id: String) -> String:
	var how: String = _how_to_get(id)
	return get_description(id) + ("\n" + how if how != "" else "")


## How to get piece `id` now: its mission (name, task, progress), the missions count, the price, or
## that it is already hers.
func _how_to_get(id: String) -> String:
	var state: String = _store.shop_state(id)
	if _arsenal.get_armor(id) != null:
		if state == ProgressStore.SHOP_CONQUERED:
			return HINT_CONQUERED
		return _mission_hint(_arsenal.mission_unlocking(id))
	var shop_it: ShopItemDef = _prog.get_item(id)
	var item: PassiveItemDef = _loot.get_item(id) if _loot != null and shop_it == null else null
	if shop_it == null and item == null:
		return ""
	var price: int = shop_it.price if shop_it != null else item.price
	match state:
		ProgressStore.SHOP_OWNED:
			return HINT_OWNED if shop_it != null else HINT_ITEM_OWNED
		ProgressStore.SHOP_AVAILABLE:
			var pearls: int = _store.pearls()
			return HINT_BUY % [price, _prog.currency_name] if pearls >= price else \
				HINT_SHORT % [price, _prog.currency_name, price - pearls]
	if shop_it != null and _by_count(shop_it):
		var done: int = _store.completed_missions().size()
		return HINT_SLOT % [shop_it.missions_required, mini(done, shop_it.missions_required), shop_it.missions_required]
	if shop_it != null:
		return _mission_hint(_arsenal.mission_unlocking(id))
	return _mission_hint(_arsenal.get_mission(item.unlock_mission))


func _mission_hint(m: MissionDef) -> String:
	if m == null:
		return ""
	return HINT_MISSION % [m.name, m.description, int(_store.mission_progress(m.id)), int(m.target)]


## D-168: the name, kind (rarity for a run item), effect and how to get piece `id` in the details box;
## "" shows the default text.
func _show_details(id: String) -> void:
	if _detail_name == null:
		return
	_detail_id = id
	var piece_name: String = ""
	var kind: String = ""
	if _arsenal.get_armor(id) != null:
		piece_name = _arsenal.get_armor(id).name
		kind = KIND_ARMOR
	elif _prog.get_item(id) != null:
		var it: ShopItemDef = _prog.get_item(id)
		piece_name = _name_of(it)
		kind = str(KIND_NAMES.get(it.kind, ""))
	elif _loot != null and _loot.get_item(id) != null:
		var pi: PassiveItemDef = _loot.get_item(id)
		piece_name = pi.name
		kind = KIND_ITEM % _loot.rarity_name(pi.rarity)
	if piece_name == "":
		_detail_id = ""
		_detail_name.text = DETAIL_DEFAULT_NAME
		_detail_kind.text = ""
		_detail_effect.text = DETAIL_DEFAULT_EFFECT
		_detail_how.text = HINT_DEFAULT % _prog.currency_name
		return
	_detail_name.text = piece_name
	_detail_kind.text = kind
	_detail_effect.text = get_description(id)
	_detail_how.text = _how_to_get(id)
