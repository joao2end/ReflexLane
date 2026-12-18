class_name AbilitySlot
extends Panel
## One slot of the ability bar (D-044, D-137 look): a round moss slot with the ability icon in
## the heroine's greens (D-121/D-137), a cream "ready" ring, the cooldown as a dark radial sweep
## over the icon (with a cream arc of the progress) and the seconds left rounded up, and the key
## (read from the Input Map) on a small chip at the bottom. The ability name stays in a hidden
## Label (less text on screen, D-137). The label text only changes when the integer second
## changes and the ring only when the ready state flips (no per-frame objects, D-002).

## Logical px at 1080 (the prévia: 54 px at 720).
const SIZE: Vector2 = Vector2(81.0, 81.0)
const KEY_FONT_SIZE: int = 18
const SECONDS_FONT_SIZE: int = 30
const SECONDS_OUTLINE: int = 6
const NAME_FONT_SIZE: int = 18
## Ready ring width and the slot's corner radius (a circle).
const BORDER_WIDTH: int = 3
const CORNER_RADIUS: int = 41
## Key chip: top edge this far down the slot (it overlaps the ring at the bottom), padding, radius.
const KEY_TOP: float = 67.0
const KEY_PAD: Vector2 = Vector2(5.0, 0.0)
const KEY_CORNER: int = 6
## Full cooldown (shown by get_duration_text; hidden on screen, D-137).
const DURATION_NODE: String = "Duration"
const DURATION_FONT_SIZE: int = 18
## Below this the duration shows one decimal ("2.1s"); from it, whole seconds ("21s").
const DURATION_DECIMAL_LIMIT: float = 10.0
const DURATION_EPSILON: float = 0.0001
## Sweep darkness and the progress arc width.
const SWEEP_ALPHA: float = 0.6
const ARC_WIDTH: float = 4.0

## D-121: icon box (centered in the slot, clear of the key chip).
const ICON_SIZE: float = 50.0
const ICON_NODE: String = "Icone"
const OVERLAY_NODE: String = "Recarga"
const ARC_NODE: String = "AnelRecarga"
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
var _overlay: TextureProgressBar
var _arc: TextureProgressBar
var _box: StyleBoxFlat
var _shown_ready: bool = true
var _duration_label: Label
var _shown_duration: float = -1.0


## Builds the slot for `slot` of `player`; `action` names its Input Map action, `title` the ability.
static func create(player: Player, slot: String, action: StringName, title: String, ability_id: String = "") -> AbilitySlot:
	var t: HudTheme = HudTheme.get_default()
	var s: AbilitySlot = AbilitySlot.new()
	s._ability_id = ability_id
	s.name = "Slot_" + slot
	s.slot_id = slot
	s._player = player
	s._key_text = key_text(action, slot.to_upper())
	s.custom_minimum_size = SIZE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s._box = StyleBoxFlat.new()
	s._box.bg_color = HudTheme.with_alpha(t.slot, t.slot_alpha)
	s._box.set_border_width_all(BORDER_WIDTH)
	s._box.set_corner_radius_all(CORNER_RADIUS)
	s._box.corner_detail = 16
	s._box.anti_aliasing = true
	s.add_theme_stylebox_override(&"panel", s._box)
	s._show_ready(true)
	s._name_label = _label(title, NAME_FONT_SIZE, t.texto)
	s._name_label.visible = false
	s.add_child(s._name_label)
	s._icon = TextureRect.new()
	s._icon.name = ICON_NODE
	s._icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s._icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s._icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	s._icon.set_anchors_preset(Control.PRESET_CENTER)
	s._icon.offset_left = -ICON_SIZE * 0.5
	s._icon.offset_right = ICON_SIZE * 0.5
	s._icon.offset_top = -ICON_SIZE * 0.5
	s._icon.offset_bottom = ICON_SIZE * 0.5
	s.add_child(s._icon)
	s._apply_icon(null)
	s._overlay = _radial(OVERLAY_NODE, HudTheme.disc(int(SIZE.x)), HudTheme.with_alpha(t.sombra, SWEEP_ALPHA),
			TextureProgressBar.FILL_COUNTER_CLOCKWISE)
	s.add_child(s._overlay)
	s._arc = _radial(ARC_NODE, HudTheme.disc(int(SIZE.x), ARC_WIDTH), HudTheme.with_alpha(t.anel_pronto, t.anel_pronto_alpha),
			TextureProgressBar.FILL_CLOCKWISE)
	s.add_child(s._arc)
	s._key_label = _label(s._key_text, KEY_FONT_SIZE, t.texto)
	s._key_label.name = "Tecla"
	s._key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s._key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s._key_label.add_theme_constant_override(&"outline_size", 0)
	var chip: StyleBoxFlat = t.panel_box(KEY_CORNER, KEY_PAD)
	chip.bg_color = HudTheme.with_alpha(t.painel, t.slot_alpha)
	s._key_label.add_theme_stylebox_override(&"normal", chip)
	s._key_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	s._key_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	s._key_label.offset_top = KEY_TOP
	s._key_label.offset_bottom = KEY_TOP
	s.add_child(s._key_label)
	s._seconds_label = _label("", SECONDS_FONT_SIZE, t.texto)
	s._seconds_label.add_theme_constant_override(&"outline_size", SECONDS_OUTLINE)
	s._seconds_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s._seconds_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s._seconds_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s.add_child(s._seconds_label)
	s._duration_label = _label("", DURATION_FONT_SIZE, t.texto_suave)
	s._duration_label.name = DURATION_NODE
	s._duration_label.visible = false
	s.add_child(s._duration_label)
	s._refresh_duration()
	return s


## A radial TextureProgressBar over the whole slot (0..1), hidden while the ability is ready.
static func _radial(node_name: String, tex: Texture2D, tint: Color, mode: int) -> TextureProgressBar:
	var b: TextureProgressBar = TextureProgressBar.new()
	b.name = node_name
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.texture_progress = tex
	b.nine_patch_stretch = true
	b.tint_progress = tint
	b.fill_mode = mode
	b.min_value = 0.0
	b.max_value = 1.0
	b.step = 0.0
	b.value = 0.0
	b.visible = false
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return b


static func _label(text: String, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	var t: HudTheme = HudTheme.get_default()
	l.add_theme_color_override(&"font_outline_color", t.sombra)
	l.add_theme_constant_override(&"outline_size", t.contorno_texto)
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
		_icon.texture = HudTheme.get_default().ramp_icon(src.get_texture(_ability_id))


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


## Ready: the cream ring; recharging: the ring goes dark (the sweep and the arc show the rest).
func _show_ready(is_ok: bool) -> void:
	_shown_ready = is_ok
	var t: HudTheme = HudTheme.get_default()
	_box.border_color = HudTheme.with_alpha(t.anel_pronto, t.anel_pronto_alpha) if is_ok \
			else HudTheme.with_alpha(t.sombra, t.sombra_alpha)
	if _overlay != null:
		_overlay.visible = not is_ok
		_arc.visible = not is_ok


func _process(_delta: float) -> void:
	var ratio: float = get_cooldown_ratio()
	var is_ok: bool = ratio <= 0.0
	if is_ok != _shown_ready:
		_show_ready(is_ok)
	_overlay.value = ratio
	_arc.value = 1.0 - ratio
	_refresh_duration()
	var r: float = _remaining()
	var sec: int = int(ceil(r)) if r > 0.0 else 0
	if sec != _shown_second:
		_shown_second = sec
		_seconds_label.text = "" if sec <= 0 else str(sec)
