class_name AbilityHud
extends CanvasLayer
## D-044 / D-137: the dock at the bottom center of the screen ("HudDock", a translucent moss panel):
## the heroine's life ("VidaHeroina": bar + number) on top of the compact ability bar (Q, W, E, R |
## D, F, round slots). The controls hint ("ControlsHint") shows only in the first seconds of the
## match, above the dock (D-137: hints off the main screen); get_controls_hint() keeps the text.
## Nothing here takes the mouse and nothing allocates per frame (D-002).

const NODE_NAME: String = "AbilityHud"
const DOCK_NODE: String = "HudDock"
const HP_NODE: String = "VidaHeroina"
## Logical px at 1080 (the prévia x 1.5).
const SLOT_SPACING: int = 15
## Extra gap between the abilities (Q W E R) and the spells (D F), with a thin divider.
const SPELL_GAP: int = 33
const DIVIDER_SIZE: Vector2 = Vector2(1.0, 51.0)
const BOTTOM_MARGIN: float = 21.0
## Dock padding: sides/top, and the bottom (room for the key chips under the slots).
const DOCK_PAD: Vector2 = Vector2(21.0, 15.0)
const DOCK_PAD_BOTTOM: float = 30.0
const ROW_GAP: int = 12
const HP_BAR_HEIGHT: float = 15.0
const HP_FONT_SIZE: int = 18
const HP_TEXT_WIDTH: float = 66.0
const HP_GAP: int = 10
const HINT_GAP: float = 16.0
const HINT_FONT_SIZE: int = 20
const HINT_PAD: Vector2 = Vector2(18.0, 6.0)
## D-137: the controls hint leaves the screen after this many seconds of match.
const HINT_SECONDS: float = 6.0
const BAR_HEIGHT: float = AbilitySlot.SIZE.y
## Slot id -> [Input Map action, ability name (hidden label), ability id (icon, D-121)].
const SLOTS: Array[Array] = [
	["q", &"ability_q", "Deslize", "deslize"],
	["w", &"ability_w", "Correnteza", "correnteza"],
	["e", &"ability_e", "Escudo da Maré", "escudo_mare"],
	["r", &"ability_r", "Hora da Cheia", "hora_cheia"],
	["d", &"spell_d", "Flash", "flash"],
	["f", &"spell_f", "Curar", "curar"],
]
## Slots before the spells (Q W E R), after which the divider goes.
const ABILITY_COUNT: int = 4
const CONTROLS_HINT: String = "Clique direito: mover/atacar   |   A + clique: attack-move   |   S: parar   |   Espaço (segurar): centralizar câmera"
## D-086: extra hint of the Kiting camera (Y locks/frees it).
const CAMERA_LOCK_HINT: String = "Y: travar/soltar câmera"
const HINT_SEPARATOR: String = "   |   "

var _slots: Dictionary = {}
var _hint: Label
var _hint_left: float = HINT_SECONDS
var _player: Player
var _hp_bar: ProgressBar
var _hp_label: Label
var _shown_hp: int = -1


## Builds the HUD for `player` under `parent` and returns it.
## `extra_hint` (optional) is appended to the controls hint (mode-specific keys).
static func build(parent: Node, player: Player, extra_hint: String = "") -> AbilityHud:
	var t: HudTheme = HudTheme.get_default()
	var hud: AbilityHud = AbilityHud.new()
	hud.name = NODE_NAME
	hud._player = player
	var root: Control = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(root)
	var dock: PanelContainer = PanelContainer.new()
	dock.name = DOCK_NODE
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = t.panel_box(-1, DOCK_PAD)
	box.content_margin_bottom = DOCK_PAD_BOTTOM
	dock.add_theme_stylebox_override(&"panel", box)
	dock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	dock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dock.offset_bottom = -BOTTOM_MARGIN
	dock.offset_top = -BOTTOM_MARGIN
	root.add_child(dock)
	var col: VBoxContainer = VBoxContainer.new()
	col.name = "Coluna"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", ROW_GAP)
	dock.add_child(col)
	col.add_child(hud._build_hp(t))
	var bar: HBoxContainer = HBoxContainer.new()
	bar.name = "Bar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override(&"separation", SLOT_SPACING)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bar)
	var i: int = 0
	for entry: Array in SLOTS:
		if i == ABILITY_COUNT:
			bar.add_child(_divider(t))
		var id: String = entry[0]
		var s: AbilitySlot = AbilitySlot.create(player, id, entry[1], entry[2], entry[3])
		bar.add_child(s)
		hud._slots[id] = s
		i += 1
	hud._hint = t.label(CONTROLS_HINT if extra_hint == "" else CONTROLS_HINT + HINT_SEPARATOR + extra_hint,
			HINT_FONT_SIZE, t.texto_suave)
	hud._hint.name = "ControlsHint"
	# On a small moss pill, so it reads over the bright grass by day too.
	hud._hint.add_theme_stylebox_override(&"normal", t.panel_box(-1, HINT_PAD))
	hud._hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hud._hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud._hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(hud._hint)
	parent.add_child(hud)
	hud._place_hint.call_deferred(dock)
	hud._refresh_hp()
	return hud


## Life of the heroine: a rounded bar (life green over a dark track) and the hp number in cream.
func _build_hp(t: HudTheme) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = HP_NODE
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", HP_GAP)
	_hp_bar = ProgressBar.new()
	_hp_bar.name = "Barra"
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.show_percentage = false
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = 1.0
	_hp_bar.step = 0.0
	_hp_bar.value = 1.0
	_hp_bar.custom_minimum_size = Vector2(0.0, HP_BAR_HEIGHT)
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var radius: int = roundi(HP_BAR_HEIGHT * 0.5)
	_hp_bar.add_theme_stylebox_override(&"background", t.flat_box(HudTheme.with_alpha(t.sombra, t.sombra_alpha), radius))
	_hp_bar.add_theme_stylebox_override(&"fill", t.flat_box(Palette.VIDA, radius))
	row.add_child(_hp_bar)
	_hp_label = t.label("", HP_FONT_SIZE, t.texto)
	_hp_label.name = "Numero"
	_hp_label.custom_minimum_size = Vector2(HP_TEXT_WIDTH, 0.0)
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_hp_label)
	return row


static func _divider(t: HudTheme) -> Control:
	var wrap: CenterContainer = CenterContainer.new()
	wrap.name = "Divisor"
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.custom_minimum_size = Vector2(SPELL_GAP - SLOT_SPACING * 2, 0.0)
	var line: ColorRect = ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = HudTheme.with_alpha(t.contorno, t.contorno_alpha)
	line.custom_minimum_size = DIVIDER_SIZE
	wrap.add_child(line)
	return wrap


## The hint sits just above the dock (its height is only known once the dock is laid out).
func _place_hint(dock: Control) -> void:
	if _hint == null or not is_instance_valid(dock):
		return
	var h: float = dock.get_combined_minimum_size().y
	_hint.offset_bottom = -BOTTOM_MARGIN - h - HINT_GAP
	_hint.offset_top = _hint.offset_bottom


func _process(delta: float) -> void:
	_refresh_hp()
	if _hint_left > 0.0:
		_hint_left -= delta
		if _hint_left <= 0.0:
			_hint.visible = false


## The bar follows hp / max_hp; the number is rewritten only when the whole hp changes.
func _refresh_hp() -> void:
	if _player == null or _hp_bar == null:
		return
	var max_hp: float = maxf(_player.max_hp, 0.001)
	_hp_bar.value = clampf(_player.hp / max_hp, 0.0, 1.0)
	var shown: int = ceili(maxf(_player.hp, 0.0))
	if shown != _shown_hp:
		_shown_hp = shown
		_hp_label.text = str(shown)


## Slot "q", "w", "e", "r", "d" or "f", or null.
func get_slot(slot: String) -> AbilitySlot:
	return _slots.get(slot, null) as AbilitySlot


func get_controls_hint() -> String:
	return _hint.text if _hint != null else CONTROLS_HINT
