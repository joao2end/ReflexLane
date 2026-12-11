class_name ReflexoAugmentHud
extends CanvasLayer
## D-060/D-067 feedback (tests/CONTRATO_bug_aprimoramentos.md): what the player chose is
## visible during the match.
## - AugmentPanel (top right): one row per category already chosen, with its icon and the
##   accumulated total ("Velocidade +56%", "Recarga -51%", "Vida +3").
## - AugmentToast (top center): the value before -> after of the stat just changed
##   ("Velocidade 5,0 → 6,25 m/s"), for TOAST_SECONDS of game time.
## Everything is driven by signals (applying/chosen); only the toast timer ticks, and only
## while the toast is shown. Nothing here takes the mouse.

const NODE_NAME: String = "AugmentHud"
const PANEL_NAME: String = "AugmentPanel"
const TOAST_NAME: String = "AugmentToast"
const TEAM_RING_NODE: String = "TeamRing"
## Below the augment cards (ReflexoAugments.LAYER), above the ability bar.
const LAYER: int = 2
const MARGIN: float = 16.0
const PANEL_WIDTH: float = 296.0
const PANEL_GAP: int = 8
const PANEL_ALPHA: float = 0.85
const PANEL_PAD: float = 12.0
const ROW_GAP: int = 10
const ROW_ICON: float = 34.0
const ENTRY_FONT: int = 26
const HEADER_FONT: int = 20
const HEADER_TEXT: String = "Aprimoramentos"
const TOAST_SECONDS: float = 3.0
const TOAST_FADE_SECONDS: float = 0.5
const TOAST_TOP: float = 120.0
const TOAST_ICON: float = 64.0
const TOAST_GAP: int = 16
const TOAST_PAD: float = 18.0
const TOAST_FONT: int = 34
const TOAST_NAME_FONT: int = 22
const OUTLINE: int = 4
const ARROW: String = "→"
const PERCENT: float = 100.0
## Brief flash of the team ring right after a choice.
const FLASH_SECONDS: float = 0.35
const FLASH_SCALE: float = 1.6

var _player: Player
var _set: AugmentSet
var _max_hits_of: Callable
var _ids: Array[String] = []
var _stacks: Array[int] = []
## Per category (AugmentIcons order): accumulated mul of the speed/cooldown cards, add of life.
var _speed_mul: float = 1.0
var _cooldown_mul: float = 1.0
var _life_add: float = 0.0
var _rows: Dictionary = {}
var _row_labels: Dictionary = {}
var _totals: Dictionary = {}
## "Before" values read on augment_applying.
var _speed_before: float = 0.0
var _q_before: float = 0.0
var _hits_before: int = 0

var _panel: AugmentPanel
var _list: VBoxContainer
var _toast: AugmentToast
var _toast_icon: TextureRect
var _toast_name: Label
var _toast_label: Label
var _toast_left: float = 0.0
var _flash_left: float = 0.0
var _ring: Node3D


## Builds the HUD under `parent` for `player`, listening to `augments`. `max_hits_of`
## returns the current hit limit of the mode (life cards raise it).
static func build(parent: Node, player: Player, augments: ReflexoAugments, data: AugmentSet,
		max_hits_of: Callable) -> ReflexoAugmentHud:
	var hud: ReflexoAugmentHud = ReflexoAugmentHud.new()
	hud.name = NODE_NAME
	hud.layer = LAYER
	hud._player = player
	hud._set = data
	hud._max_hits_of = max_hits_of
	hud._build()
	parent.add_child(hud)
	augments.augment_applying.connect(hud._on_applying)
	augments.augment_chosen.connect(hud._on_chosen)
	hud._ring = player.get_node_or_null(TEAM_RING_NODE) as Node3D
	hud.set_physics_process(false)
	return hud


func get_panel() -> AugmentPanel:
	return _panel


# --- build --------------------------------------------------------------------

func _build() -> void:
	var root: Control = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	UiStyle.full_rect(root)

	_panel = AugmentPanel.new()
	_panel.name = PANEL_NAME
	_panel.hud = self
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = UiStyle.box(UiStyle.with_alpha(Palette.NEUTRO_ESCURO, PANEL_ALPHA),
		UiStyle.with_alpha(Palette.ARENA_LINHA, PANEL_ALPHA))
	box.set_content_margin_all(PANEL_PAD)
	_panel.add_theme_stylebox_override(&"panel", box)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -MARGIN
	_panel.offset_left = -MARGIN - PANEL_WIDTH
	_panel.offset_top = MARGIN
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	_panel.visible = false
	root.add_child(_panel)
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_constant_override(&"separation", PANEL_GAP)
	_panel.add_child(_list)
	_list.add_child(_label(HEADER_TEXT, HEADER_FONT, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA)))
	var cats: Array[String] = []
	if _set != null:
		for a: Augment in _set.augments:
			if not cats.has(a.category):
				cats.append(a.category)
	for c: String in cats:
		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", ROW_GAP)
		row.add_child(AugmentIcons.make(c, ROW_ICON))
		var l: Label = _label("", ENTRY_FONT, AugmentIcons.color_of(c))
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_FILL
		row.add_child(l)
		row.visible = false
		_list.add_child(row)
		_rows[c] = row
		_row_labels[c] = l

	_toast = AugmentToast.new()
	_toast.name = TOAST_NAME
	_toast.hud = self
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = TOAST_TOP
	var tbox: StyleBoxFlat = UiStyle.box(UiStyle.with_alpha(Palette.NEUTRO_ESCURO, PANEL_ALPHA), Palette.AGUA_BASE)
	tbox.set_content_margin_all(TOAST_PAD)
	_toast.add_theme_stylebox_override(&"panel", tbox)
	_toast.visible = false
	root.add_child(_toast)
	var trow: HBoxContainer = HBoxContainer.new()
	trow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trow.add_theme_constant_override(&"separation", TOAST_GAP)
	_toast.add_child(trow)
	_toast_icon = AugmentIcons.make(Augment.CATEGORY_SPEED, TOAST_ICON)
	trow.add_child(_toast_icon)
	var tcol: VBoxContainer = VBoxContainer.new()
	tcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tcol.alignment = BoxContainer.ALIGNMENT_CENTER
	trow.add_child(tcol)
	_toast_name = _label("", TOAST_NAME_FONT, UiStyle.with_alpha(Palette.NEUTRO_CLARO, UiStyle.MUTED_ALPHA))
	tcol.add_child(_toast_name)
	_toast_label = _label("", TOAST_FONT, Palette.AGUA_ACENTO)
	tcol.add_child(_toast_label)


static func _label(text: String, size: int, color: Color) -> Label:
	var l: Label = UiStyle.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override(&"font_outline_color", Palette.NEUTRO_ESCURO)
	l.add_theme_constant_override(&"outline_size", OUTLINE)
	return l


# --- queries --------------------------------------------------------------------

func get_entries() -> Array:
	var out: Array = []
	for i: int in _ids.size():
		var aug: Augment = _set.find(_ids[i]) if _set != null else null
		out.append({"id": _ids[i], "name": aug.name if aug != null else _ids[i], "stacks": _stacks[i]})
	return out


## D-067: {category: total text} of the categories already chosen.
func get_totals() -> Dictionary:
	return _totals.duplicate()


func get_toast_text() -> String:
	return _toast_label.text


## Contract number format: decimal comma, two places, trailing zero of the second dropped.
static func format_number(x: float) -> String:
	var s: String = "%.2f" % x
	if s.ends_with("0"):
		s = s.left(s.length() - 1)
	return s.replace(".", ",")


# --- events -----------------------------------------------------------------------

func _hits_now() -> int:
	return int(_max_hits_of.call()) if _max_hits_of.is_valid() else 0


func _on_applying(_id: String) -> void:
	_speed_before = _player.get_stat("move_speed")
	_q_before = _player.cooldown_duration("q")
	_hits_before = _hits_now()


func _on_chosen(id: String, _index: int) -> void:
	var aug: Augment = _set.find(id) if _set != null else null
	if aug == null:
		return
	var i: int = _ids.find(id)
	if i < 0:
		_ids.append(id)
		_stacks.append(1)
	else:
		_stacks[i] += 1
	for e: Dictionary in aug.effects:
		var v: float = float(e.get("value", 0.0))
		match str(e.get("stat", "")):
			"move_speed":
				_speed_mul *= v
			"cooldown_mult":
				_cooldown_mul *= v
			"max_hits_bonus":
				_life_add += v
	var total: String = ""
	var line: String = ""
	match aug.category:
		Augment.CATEGORY_SPEED:
			total = "Velocidade +%d%%" % roundi((_speed_mul - 1.0) * PERCENT)
			line = "Velocidade %s %s %s m/s" % [format_number(_speed_before), ARROW,
				format_number(_player.get_stat("move_speed"))]
		Augment.CATEGORY_COOLDOWN:
			total = "Recarga -%d%%" % roundi((1.0 - _cooldown_mul) * PERCENT)
			line = "Recarga do Q %s %s %s s" % [format_number(_q_before), ARROW,
				format_number(_player.cooldown_duration("q"))]
		Augment.CATEGORY_LIFE:
			total = "Vida +%d" % roundi(_life_add)
			line = "Vida %d %s %d acertos" % [_hits_before, ARROW, _hits_now()]
	if total != "":
		_totals[aug.category] = total
		if _rows.has(aug.category):
			(_row_labels[aug.category] as Label).text = total
			(_rows[aug.category] as Control).visible = true
	_panel.visible = not _totals.is_empty()
	var color: Color = AugmentIcons.color_of(aug.category)
	_toast_icon.texture = AugmentIcons.texture_of(aug.category)
	_toast_icon.self_modulate = color
	_toast_name.text = aug.name
	_toast_label.text = line
	_toast_label.add_theme_color_override(&"font_color", color)
	_toast.modulate.a = 1.0
	_toast.visible = true
	_toast_left = TOAST_SECONDS
	_flash_left = FLASH_SECONDS
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.visible = false
		elif _toast_left < TOAST_FADE_SECONDS:
			_toast.modulate.a = _toast_left / TOAST_FADE_SECONDS
	if _flash_left > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
		if _ring != null:
			var k: float = 1.0 + (FLASH_SCALE - 1.0) * (_flash_left / FLASH_SECONDS)
			_ring.scale = Vector3(k, 1.0, k)
	if _toast_left <= 0.0 and _flash_left <= 0.0:
		set_physics_process(false)


## Contract nodes: thin Controls that answer the HUD queries.
class AugmentPanel extends PanelContainer:
	var hud: ReflexoAugmentHud

	## [{"id", "name", "stacks"}] in first-choice order.
	func get_entries() -> Array:
		return hud.get_entries()

	## D-067: {"velocidade": "Velocidade +P%", "recarga": "Recarga -P%", "vida": "Vida +B"}.
	func get_totals() -> Dictionary:
		return hud.get_totals()


class AugmentToast extends PanelContainer:
	var hud: ReflexoAugmentHud

	func get_text() -> String:
		return hud.get_toast_text()
