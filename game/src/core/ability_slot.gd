class_name AbilitySlot
extends Panel
## One slot of the ability bar (D-044): the key (read from the Input Map), a dark
## overlay proportional to the cooldown left and the seconds left, rounded up.
## The label text only changes when the integer second changes (no per-frame strings).

const SIZE: Vector2 = Vector2(148.0, 92.0)
const KEY_FONT_SIZE: int = 28
const SECONDS_FONT_SIZE: int = 36
const NAME_FONT_SIZE: int = 18
const BORDER_WIDTH: int = 2
const CORNER_RADIUS: int = 6
const KEY_MARGIN: Vector2 = Vector2(6.0, 2.0)
const NAME_MARGIN: float = 4.0
const OVERLAY_ALPHA: float = 0.72
## Full cooldown shown in the top-right corner (augments change it, D-060).
const DURATION_NODE: String = "Duration"
const DURATION_FONT_SIZE: int = 18
const DURATION_MARGIN: Vector2 = Vector2(6.0, 4.0)
## Below this the duration shows one decimal ("2.1s"); from it, whole seconds ("21s").
const DURATION_DECIMAL_LIMIT: float = 10.0
const DURATION_EPSILON: float = 0.0001

## D-121: icon box (inside the slot, clear of the key, name and duration labels).
const ICON_SIZE: float = 58.0
const ICON_TOP: float = 4.0
const ICON_NODE: String = "Icone"
const OVERLAY_NODE: String = "Recarga"
const ICONS_DATA: String = "res://data/icones_habilidades.tres"

static var _default_icons: AbilityIcons

var slot_id: String = ""
var _ability_id: String = ""
var _icon: TextureRect
var _player: Player
var _key_text: String = ""
var _shown_second: int = 0
var _key_label: Label
var _name_label: Label
var _seconds_label: Label
var _overlay: ColorRect
var _duration_label: Label
var _shown_duration: float = -1.0


## Builds the slot for `slot` of `player`; `action` names its Input Map action, `title` the ability.
static func create(player: Player, slot: String, action: StringName, title: String, ability_id: String = "") -> AbilitySlot:
	var s: AbilitySlot = AbilitySlot.new()
	s._ability_id = ability_id
	s.name = "Slot_" + slot
	s.slot_id = slot
	s._player = player
	s._key_text = key_text(action, slot.to_upper())
	s.custom_minimum_size = SIZE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Palette.PEDRA_CHAO
	box.border_color = Palette.TIME_ALIADO
	box.set_border_width_all(BORDER_WIDTH)
	box.set_corner_radius_all(CORNER_RADIUS)
	s.add_theme_stylebox_override(&"panel", box)
	s._name_label = _label(title, NAME_FONT_SIZE, Palette.NEUTRO_CLARO)
	s._name_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	s._name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s._name_label.offset_top = -NAME_FONT_SIZE - NAME_MARGIN * 2.0
	s._name_label.offset_bottom = -NAME_MARGIN
	s.add_child(s._name_label)
	s._icon = TextureRect.new()
	s._icon.name = ICON_NODE
	s._icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s._icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s._icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	s._icon.set_anchors_preset(Control.PRESET_CENTER_TOP)
	s._icon.offset_left = -ICON_SIZE * 0.5
	s._icon.offset_right = ICON_SIZE * 0.5
	s._icon.offset_top = ICON_TOP
	s._icon.offset_bottom = ICON_TOP + ICON_SIZE
	s.add_child(s._icon)
	s._apply_icon(null)
	s._overlay = ColorRect.new()
	s._overlay.name = OVERLAY_NODE
	s._overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dark: Color = Palette.NEUTRO_ESCURO
	dark.a = OVERLAY_ALPHA
	s._overlay.color = dark
	s._overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s._overlay.anchor_bottom = 0.0
	s.add_child(s._overlay)
	s._key_label = _label(s._key_text, KEY_FONT_SIZE, Palette.AGUA_ACENTO)
	s._key_label.position = KEY_MARGIN
	s.add_child(s._key_label)
	s._seconds_label = _label("", SECONDS_FONT_SIZE, Palette.CRISTAL_BASE)
	s._seconds_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s._seconds_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s._seconds_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s.add_child(s._seconds_label)
	s._duration_label = _label("", DURATION_FONT_SIZE, Palette.NEUTRO_CLARO)
	s._duration_label.name = DURATION_NODE
	s._duration_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	s._duration_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	s._duration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s._duration_label.offset_right = -DURATION_MARGIN.x
	s._duration_label.offset_top = DURATION_MARGIN.y
	s.add_child(s._duration_label)
	s._refresh_duration()
	return s


static func _label(text: String, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Palette.NEUTRO_ESCURO)
	l.add_theme_constant_override(&"outline_size", 4)
	return l


## Label of the first key bound to `action` in the Input Map (follows remapping, M6).
static func key_text(action: StringName, fallback: String) -> String:
	if not InputMap.has_action(action):
		return fallback
	for ev: InputEvent in InputMap.action_get_events(action):
		var k: InputEventKey = ev as InputEventKey
		if k == null:
			continue
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if code != KEY_NONE:
			return OS.get_keycode_string(code)
	return fallback


## D-092: a mode may rename the ability under the key.
func set_title(title: String) -> void:
	if _name_label != null:
		_name_label.text = title


## D-121: changes the ability under the key: id, name and icon. `icons` (optional) replaces
## the shared data for this slot only (armors, D-116). Unknown or empty id -> generic icon.
func set_ability(id: String, title: String, icons: AbilityIcons = null) -> void:
	_ability_id = id
	set_title(title)
	_apply_icon(icons)


func get_ability_id() -> String:
	return _ability_id


func _apply_icon(icons: AbilityIcons) -> void:
	if _icon == null:
		return
	var src: AbilityIcons = icons
	if src == null:
		if _default_icons == null:
			_default_icons = load(ICONS_DATA) as AbilityIcons
		src = _default_icons
	if src != null:
		_icon.texture = src.get_texture(_ability_id)


func get_key_label() -> String:
	return _key_text


func is_ready() -> bool:
	return _remaining() <= 0.0


## "" when ready; otherwise the seconds left rounded up.
func get_cooldown_text() -> String:
	var r: float = _remaining()
	return "" if r <= 0.0 else str(int(ceil(r)))


## 0 ready .. 1 just used.
func get_cooldown_ratio() -> float:
	if _player == null:
		return 0.0
	var total: float = _player.cooldown_duration(slot_id)
	if total <= 0.0:
		return 0.0
	return clampf(_remaining() / total, 0.0, 1.0)


## Full cooldown of the slot: "2.1s" below 10 s, "21s" from 10 s; "" without a cooldown (W).
func get_duration_text() -> String:
	_refresh_duration()
	return _duration_label.text if _duration_label != null else duration_text(_duration())


static func duration_text(seconds: float) -> String:
	if seconds <= 0.0:
		return ""
	if seconds < DURATION_DECIMAL_LIMIT:
		return "%.1fs" % seconds
	return "%ds" % roundi(seconds)


func _duration() -> float:
	return _player.cooldown_duration(slot_id) if _player != null else 0.0


## Rewrites the label only when the full cooldown changed (an augment was chosen).
func _refresh_duration() -> void:
	var d: float = _duration()
	if absf(d - _shown_duration) < DURATION_EPSILON:
		return
	_shown_duration = d
	if _duration_label != null:
		_duration_label.text = duration_text(d)


func _remaining() -> float:
	return _player.cooldown_remaining(slot_id) if _player != null else 0.0


func _process(_delta: float) -> void:
	_overlay.anchor_bottom = get_cooldown_ratio()
	_refresh_duration()
	var r: float = _remaining()
	var sec: int = int(ceil(r)) if r > 0.0 else 0
	if sec != _shown_second:
		_shown_second = sec
		_seconds_label.text = "" if sec <= 0 else str(sec)
