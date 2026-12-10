class_name ReflexoAugments
extends Node
## D-060: augment offers of the Reflexo mode. Draws `offer_count` distinct augments
## (below max_stacks) from res://data/aprimoramentos.tres with a seeded RNG, shows
## them as cards over a dimmed screen and applies the chosen one to the player
## (keys 1/2/3, click or choose()). While an offer waits the player is frozen; the
## mode pauses itself by checking is_choosing() (never get_tree().paused).
## The card nodes are built once and reused; nothing runs per frame (D-002).
## Contract: tests/CONTRATO_aprimoramentos.md.

## An offer opened (the mode notes the frame to discount it from reaction times).
signal offer_opened
## A card was chosen and applied; the offer is closed.
signal augment_chosen(id: String, index: int)

const SETTING_AUTO: String = "auto"
const SETTING_MANUAL: String = "manual"
const SETTING_OFF: String = "off"
## augment/offered reasons (D-066).
const REASON_START: String = "start"
const REASON_TIME: String = "time"
const REASON_DODGES: String = "dodges"
const REASON_MANUAL: String = "manual"
const REASON_NONE: String = ""
const NODE_NAME: String = "Augments"
## Above the HUD, below the result overlay (Flow.RESULT_LAYER).
const LAYER: int = 5
## Keys 1/2/3 pick card 0/1/2 (fixed, like the card hints; not remappable).
const CARD_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]
const CARD_SIZE: Vector2 = Vector2(440.0, 420.0)
const CARD_GAP: int = 40
const CARD_PAD: int = 30
const CARD_ROW_GAP: int = 16
const CARD_BORDER: int = 3
const CARD_HOVER_BORDER: int = 5
const ACCENT_HEIGHT: float = 4.0
const KEY_BADGE_SIZE: Vector2 = Vector2(48.0, 48.0)
const SECTION_GAP: int = 28
const DIM_ALPHA: float = 0.78
const TITLE: String = "Escolha um aprimoramento"
const SUBTITLE: String = "Jogo pausado  ·  teclas 1, 2, 3 ou clique na carta"
## Offer/choice times compare with this slack (float accumulation of the clock).
const TIME_EPSILON: float = 0.0001

var setting: String = SETTING_AUTO

var _set: AugmentSet
var _player: Player
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _interval: float = 30.0
var _next_offer_at: float = 0.0
## D-066: dodges since the last offer opened and how many open the next one.
var _dodges_since_offer: int = 0
var _every_dodges: int = 10
var _choosing: bool = false
## Offer as indexes into _set.augments (reused).
var _offer: PackedInt32Array = PackedInt32Array()
var _pool: PackedInt32Array = PackedInt32Array()
var _stacks: PackedInt32Array = PackedInt32Array()
var _chosen: Array[String] = []

var _layer: CanvasLayer
var _hud: ReflexoAugmentHud
var _overlay: Control
var _cards: Array[Button] = []
var _rarity_labels: Array[Label] = []
var _name_labels: Array[Label] = []
var _desc_labels: Array[Label] = []
var _stack_labels: Array[Label] = []
var _accents: Array[ColorRect] = []


## `seed_value` < 0: random seed. `interval` <= 0: offer_interval_seconds of the data.
func setup(player: Player, mode_setting: String, seed_value: int, interval: float) -> void:
	_player = player
	setting = mode_setting
	_set = AugmentSet.load_default()
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_interval = interval if interval > 0.0 else _set.offer_interval_seconds
	_next_offer_at = _interval
	_every_dodges = _set.offer_every_dodges
	_dodges_since_offer = 0
	_stacks.resize(_set.augments.size())
	_stacks.fill(0)
	_offer.resize(0)
	_build_overlay()
	if _hud == null:
		_hud = ReflexoAugmentHud.build(self, player, self, _set)


## Active augments panel, shield icon and choice toast (bug: choice had no visible feedback).
func get_feedback_hud() -> ReflexoAugmentHud:
	return _hud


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


## D-066: a dodge resolved (counts toward the next offer; only in "auto").
func note_dodge() -> void:
	if setting == SETTING_AUTO and not _choosing:
		_dodges_since_offer += 1


## Auto offers (D-066): REASON_TIME when `offer_interval_seconds` of match clock passed
## since the last offer, REASON_DODGES when `offer_every_dodges` dodges did, else
## REASON_NONE. A due offer restarts both counts (even if nothing can be offered),
## so time and dodges due on the same frame give a single offer.
func offer_due(clock_elapsed: float) -> String:
	if setting != SETTING_AUTO or _choosing:
		return REASON_NONE
	var reason: String = REASON_NONE
	if clock_elapsed + TIME_EPSILON >= _next_offer_at:
		reason = REASON_TIME
	elif _every_dodges > 0 and _dodges_since_offer >= _every_dodges:
		reason = REASON_DODGES
	if reason != REASON_NONE:
		_restart_counts(clock_elapsed)
	return reason


func _restart_counts(clock_elapsed: float) -> void:
	_next_offer_at = clock_elapsed + _interval
	_dodges_since_offer = 0


## Opens an offer now; false if off, already open or nothing is available.
## Any offer that opens restarts the time and dodge counts (D-066).
func open(at_s: float, reason: String = REASON_MANUAL) -> bool:
	if setting == SETTING_OFF or _choosing or _set == null:
		return false
	_pool.resize(0)
	for i: int in _set.augments.size():
		if _stacks[i] < _set.augments[i].max_stacks:
			_pool.append(i)
	if _pool.is_empty():
		return false
	var n: int = mini(_set.offer_count, _pool.size())
	_offer.resize(n)
	# Partial Fisher-Yates: the first n of the pool, seeded.
	for k: int in n:
		var j: int = _rng.randi_range(k, _pool.size() - 1)
		var tmp: int = _pool[k]
		_pool[k] = _pool[j]
		_pool[j] = tmp
		_offer[k] = _pool[k]
	_restart_counts(at_s)
	_choosing = true
	_player.set_frozen(true)
	_show_cards()
	Log.event("augment", "offered", {"ids": get_offer(), "at_s": at_s, "reason": reason})
	offer_opened.emit()
	return true


## Picks card `index`: applies it, closes the offer, unfreezes the player.
func choose(index: int) -> bool:
	if not _choosing or index < 0 or index >= _offer.size():
		return false
	var i: int = _offer[index]
	var aug: Augment = _set.augments[i]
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
	head.add_child(UiStyle.label(TITLE, UiStyle.SIZE_HEADING + UiStyle.SIZE_SMALL / 2, Palette.AGUA_BASE))
	head.add_child(UiStyle.label(SUBTITLE, UiStyle.SIZE_SMALL,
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

	var accent: ColorRect = ColorRect.new()
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent.custom_minimum_size = Vector2(0.0, ACCENT_HEIGHT)
	v.add_child(accent)

	var title: Label = _card_label("", UiStyle.SIZE_HEADING + UiStyle.SIZE_SMALL / 4, Palette.AGUA_ACENTO)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	var desc: Label = _card_label("", UiStyle.SIZE_BODY, Palette.NEUTRO_CLARO)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc)
	var stacks: Label = _card_label("", UiStyle.SIZE_SMALL, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
	stacks.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(stacks)

	_cards.append(b)
	_rarity_labels.append(rarity)
	_name_labels.append(title)
	_desc_labels.append(desc)
	_stack_labels.append(stacks)
	_accents.append(accent)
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
		card.visible = true
		card.add_theme_stylebox_override(&"normal", UiStyle.box(Palette.ARENA_CHAO, tint, CARD_BORDER))
		card.add_theme_stylebox_override(&"hover", UiStyle.box(Palette.ARENA_LINHA, Palette.AGUA_ACENTO, CARD_HOVER_BORDER))
		card.add_theme_stylebox_override(&"pressed", UiStyle.box(Palette.ARENA_LINHA, tint, CARD_HOVER_BORDER))
		card.add_theme_stylebox_override(&"hover_pressed", UiStyle.box(Palette.ARENA_LINHA, tint, CARD_HOVER_BORDER))
		_rarity_labels[k].text = aug.rarity.to_upper()
		_rarity_labels[k].add_theme_color_override(&"font_color", tint)
		_accents[k].color = tint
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
