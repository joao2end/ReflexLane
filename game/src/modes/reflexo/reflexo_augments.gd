class_name ReflexoAugments
extends Node
## D-060/D-067: augment offers of the Reflexo mode. Draws `offer_count` distinct augments
## (below max_stacks) from res://data/aprimoramentos.tres with a seeded RNG, as many
## different categories as possible (velocidade, recarga, vida), shows them as cards over
## a dimmed screen and applies the chosen one to the player (keys 1/2/3, click or
## choose()). While an offer waits the player is frozen; the mode pauses itself by
## checking is_choosing() (never get_tree().paused). When offers open is up to the mode
## (D-068: end of every offer_every_rounds rounds). The card nodes are built once and
## reused; nothing runs per frame (D-002).
## Contract: tests/CONTRATO_aprimoramentos.md.

## An offer opened (the mode notes the frame to discount it from reaction times).
signal offer_opened
## A card is about to be applied (the HUD reads the "before" values here).
signal augment_applying(id: String)
## A card was chosen and applied; the offer is closed.
signal augment_chosen(id: String, index: int)

const SETTING_AUTO: String = "auto"
const SETTING_MANUAL: String = "manual"
const SETTING_OFF: String = "off"
## augment/offered reasons (D-068).
const REASON_ROUND: String = "round"
const REASON_MANUAL: String = "manual"
const NODE_NAME: String = "Augments"
## Above the HUD, below the result overlay (Flow.RESULT_LAYER).
const LAYER: int = 5
## Keys 1/2/3 pick card 0/1/2 (fixed, like the card hints; not remappable).
const CARD_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]
const CARD_SIZE: Vector2 = Vector2(440.0, 540.0)
const CARD_GAP: int = 40
const CARD_PAD: int = 28
const CARD_ROW_GAP: int = 12
const CARD_BORDER: int = 3
const CARD_HOVER_BORDER: int = 5
const KEY_BADGE_SIZE: Vector2 = Vector2(48.0, 48.0)
## Round "well" behind the category icon.
const ICON_SIZE: float = 92.0
const ICON_WELL_SIZE: Vector2 = Vector2(136.0, 136.0)
const ICON_WELL_RADIUS: int = 68
const ICON_WELL_ALPHA: float = 0.14
const ICON_RING_ALPHA: float = 0.7
const ICON_NODE: String = "Icone"
const SECTION_GAP: int = 28
const DIM_ALPHA: float = 0.8
const TITLE: String = "Escolha um aprimoramento"
const SUBTITLE: String = "Jogo pausado  ·  teclas 1, 2, 3 ou clique na carta"

var setting: String = SETTING_AUTO

var _set: AugmentSet
var _player: Player
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _choosing: bool = false
## Offer as indexes into _set.augments (reused).
var _offer: PackedInt32Array = PackedInt32Array()
var _stacks: PackedInt32Array = PackedInt32Array()
var _chosen: Array[String] = []
## Categories in data order (D-067).
var _categories: Array[String] = []

var _layer: CanvasLayer
var _hud: ReflexoAugmentHud
var _overlay: Control
var _cards: Array[Button] = []
var _rarity_labels: Array[Label] = []
var _category_labels: Array[Label] = []
var _name_labels: Array[Label] = []
var _desc_labels: Array[Label] = []
var _stack_labels: Array[Label] = []
var _icons: Array[TextureRect] = []
var _wells: Array[PanelContainer] = []


## `seed_value` < 0: random seed.
func setup(player: Player, mode_setting: String, seed_value: int, max_hits_of: Callable) -> void:
	_player = player
	setting = mode_setting
	_set = AugmentSet.load_default()
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_stacks.resize(_set.augments.size())
	_stacks.fill(0)
	_offer.resize(0)
	_categories.clear()
	for a: Augment in _set.augments:
		if not _categories.has(a.category):
			_categories.append(a.category)
		AugmentIcons.texture_of(a.category)  # built at load, not on the first offer
	_build_overlay()
	if _hud == null:
		_hud = ReflexoAugmentHud.build(self, player, self, _set, max_hits_of)


## Active augments panel and choice toast.
func get_feedback_hud() -> ReflexoAugmentHud:
	return _hud


func get_data() -> AugmentSet:
	return _set


func is_choosing() -> bool:
	return _choosing


func get_overlay() -> Control:
	return _overlay


## Ids of the open offer, in card order ([] without an offer).
func get_offer() -> Array:
	var out: Array = []
	for i: int in _offer:
		out.append(_set.augments[i].id)
	return out


func get_chosen() -> Array:
	return _chosen.duplicate()


func get_stacks(augment_id: String) -> int:
	for i: int in _set.augments.size():
		if _set.augments[i].id == augment_id:
			return _stacks[i]
	return 0


## Opens an offer now; false if off, already open or nothing is available.
## `round_number` goes to the log (the round that ended, or the current one).
func open(at_s: float, reason: String, round_number: int) -> bool:
	if setting == SETTING_OFF or _choosing or _set == null:
		return false
	_draw_offer()
	if _offer.is_empty():
		return false
	_choosing = true
	_player.set_frozen(true)
	_show_cards()
	Log.event("augment", "offered", {"ids": get_offer(), "at_s": at_s, "reason": reason, "round": round_number})
	offer_opened.emit()
	return true


## D-067: one card of each category that still has something available (shuffled,
## seeded), then any other available card; rarity weights pick inside a category.
func _draw_offer() -> void:
	_offer.resize(0)
	var available: int = 0
	var cats: Array[String] = []
	for i: int in _set.augments.size():
		if _available(i):
			available += 1
			if not cats.has(_set.augments[i].category):
				cats.append(_set.augments[i].category)
	var n: int = mini(_set.offer_count, available)
	for k: int in range(cats.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, k)
		var tmp: String = cats[k]
		cats[k] = cats[j]
		cats[j] = tmp
	for c: String in cats:
		if _offer.size() >= n:
			break
		_offer.append(_weighted_pick(c))
	while _offer.size() < n:
		var i: int = _weighted_pick("")
		if i < 0:
			break
		_offer.append(i)


func _available(i: int) -> bool:
	return _stacks[i] < _set.augments[i].max_stacks and not _offer.has(i)


## Weighted pick among available cards of `category` ("" = any); -1 if none.
func _weighted_pick(category: String) -> int:
	var total: float = 0.0
	for i: int in _set.augments.size():
		if _available(i) and (category == "" or _set.augments[i].category == category):
			total += _set.weight_of(_set.augments[i].rarity)
	if total <= 0.0:
		return -1
	var r: float = _rng.randf() * total
	var last: int = -1
	for i: int in _set.augments.size():
		if _available(i) and (category == "" or _set.augments[i].category == category):
			last = i
			r -= _set.weight_of(_set.augments[i].rarity)
			if r < 0.0:
				return i
	return last


## Picks card `index`: applies it, closes the offer, unfreezes the player.
func choose(index: int) -> bool:
	if not _choosing or index < 0 or index >= _offer.size():
		return false
	var i: int = _offer[index]
	var aug: Augment = _set.augments[i]
	augment_applying.emit(aug.id)
	_player.apply_augment(aug)
	_stacks[i] += 1
	_chosen.append(aug.id)
	_choosing = false
	_offer.resize(0)
	_overlay.visible = false
	_player.set_frozen(false)
	Log.event("augment", "chosen", {"id": aug.id, "index": index, "stacks": _stacks[i]})
	Sfx.play("ui_click")
	augment_chosen.emit(aug.id, index)
	return true


func _input(event: InputEvent) -> void:
	if not _choosing:
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	for k: int in CARD_KEYS.size():
		if key.physical_keycode == CARD_KEYS[k] or key.keycode == CARD_KEYS[k]:
			get_viewport().set_input_as_handled()
			choose(k)
			return


# --- cards UI -------------------------------------------------------------------

func _build_overlay() -> void:
	if _layer != null:
		return
	_layer = CanvasLayer.new()
	_layer.name = "AugmentLayer"
	_layer.layer = LAYER
	add_child(_layer)
	_overlay = Control.new()
	_overlay.name = "AugmentOverlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	_layer.add_child(_overlay)
	UiStyle.full_rect(_overlay)
	var dim: ColorRect = ColorRect.new()
	dim.color = UiStyle.with_alpha(Palette.NEUTRO_ESCURO, DIM_ALPHA)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)
	UiStyle.full_rect(dim)
	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	UiStyle.full_rect(center)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", SECTION_GAP)
	center.add_child(col)
	var head: VBoxContainer = VBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_card_label(TITLE, UiStyle.SIZE_HEADING + UiStyle.SIZE_SMALL / 2, Palette.AGUA_BASE))
	head.add_child(_card_label(SUBTITLE, UiStyle.SIZE_SMALL,
		UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))
	col.add_child(head)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", CARD_GAP)
	col.add_child(row)
	var count: int = _set.offer_count if _set != null else CARD_KEYS.size()
	for k: int in count:
		row.add_child(_build_card(k))


func _build_card(k: int) -> Button:
	var b: Button = Button.new()
	b.name = "Card%d" % (k + 1)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = CARD_SIZE
	b.add_theme_font_size_override(&"font_size", UiStyle.SIZE_BODY)
	b.pressed.connect(_on_card_pressed.bind(k))
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, CARD_PAD)
	b.add_child(margin)
	UiStyle.full_rect(margin)
	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override(&"separation", CARD_ROW_GAP)
	margin.add_child(v)

	# Rarity on the left, key badge on the right.
	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var rarity: Label = _card_label("", UiStyle.SIZE_SMALL, Palette.AGUA_BASE)
	rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rarity.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rarity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rarity.size_flags_vertical = Control.SIZE_FILL
	top.add_child(rarity)
	var badge: PanelContainer = PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = KEY_BADGE_SIZE
	var badge_style: StyleBoxFlat = UiStyle.box(Palette.NEUTRO_ESCURO, Palette.AGUA_ACENTO)
	badge_style.set_content_margin_all(0.0)
	badge.add_theme_stylebox_override(&"panel", badge_style)
	var key_label: Label = _card_label(str(k + 1), UiStyle.SIZE_BODY, Palette.AGUA_ACENTO)
	key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(key_label)
	top.add_child(badge)

	# Category icon in a round well (D-067).
	var icon_row: CenterContainer = CenterContainer.new()
	icon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon_row)
	var well: PanelContainer = PanelContainer.new()
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.custom_minimum_size = ICON_WELL_SIZE
	icon_row.add_child(well)
	var icon: TextureRect = AugmentIcons.make(Augment.CATEGORY_SPEED, ICON_SIZE)
	icon.name = ICON_NODE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	well.add_child(icon)
	var category: Label = _card_label("", UiStyle.SIZE_SMALL, Palette.NEUTRO_CLARO)
	v.add_child(category)

	var title: Label = _card_label("", UiStyle.SIZE_HEADING + UiStyle.SIZE_SMALL / 4, Palette.AGUA_ACENTO)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	var desc: Label = _card_label("", UiStyle.SIZE_BODY, UiStyle.with_alpha(Palette.NEUTRO_CLARO, 0.85))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc)
	var stacks: Label = _card_label("", UiStyle.SIZE_SMALL, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
	v.add_child(stacks)

	_cards.append(b)
	_rarity_labels.append(rarity)
	_category_labels.append(category)
	_name_labels.append(title)
	_desc_labels.append(desc)
	_stack_labels.append(stacks)
	_icons.append(icon)
	_wells.append(well)
	return b


func _card_label(text: String, size: int, color: Color) -> Label:
	var l: Label = UiStyle.label(text, size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _show_cards() -> void:
	for k: int in _cards.size():
		var card: Button = _cards[k]
		if k >= _offer.size():
			card.visible = false
			continue
		var i: int = _offer[k]
		var aug: Augment = _set.augments[i]
		var tint: Color = UiStyle.rarity_color(aug.rarity)
		var cat_color: Color = AugmentIcons.color_of(aug.category)
		card.visible = true
		card.add_theme_stylebox_override(&"normal", UiStyle.box(Palette.ARENA_CHAO, tint, CARD_BORDER))
		card.add_theme_stylebox_override(&"hover", UiStyle.box(Palette.ARENA_LINHA, Palette.AGUA_ACENTO, CARD_HOVER_BORDER))
		card.add_theme_stylebox_override(&"pressed", UiStyle.box(Palette.ARENA_LINHA, tint, CARD_HOVER_BORDER))
		card.add_theme_stylebox_override(&"hover_pressed", UiStyle.box(Palette.ARENA_LINHA, tint, CARD_HOVER_BORDER))
		var well: StyleBoxFlat = UiStyle.box(UiStyle.with_alpha(cat_color, ICON_WELL_ALPHA),
			UiStyle.with_alpha(cat_color, ICON_RING_ALPHA), CARD_BORDER)
		well.set_corner_radius_all(ICON_WELL_RADIUS)
		well.set_content_margin_all(0.0)
		_wells[k].add_theme_stylebox_override(&"panel", well)
		_icons[k].texture = AugmentIcons.texture_of(aug.category)
		_icons[k].self_modulate = cat_color
		_rarity_labels[k].text = aug.rarity.to_upper()
		_rarity_labels[k].add_theme_color_override(&"font_color", tint)
		_category_labels[k].text = AugmentIcons.label_of(aug.category).to_upper()
		_category_labels[k].add_theme_color_override(&"font_color", cat_color)
		_name_labels[k].text = aug.name
		_desc_labels[k].text = aug.description
		_stack_labels[k].text = _stack_text(_stacks[i], aug.max_stacks)
	_overlay.visible = true


static func _stack_text(have: int, max_stacks: int) -> String:
	if max_stacks <= 1:
		return "Única"
	if have <= 0:
		return "Acumula até %dx" % max_stacks
	return "Acumula até %dx  ·  você tem %d" % [max_stacks, have]


func _on_card_pressed(k: int) -> void:
	choose(k)
