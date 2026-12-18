class_name KitingTopHud
extends CanvasLayer
## D-137: the top of the Kiting HUD, one small translucent moss pill at the top center
## ("HudTopo") with only the essentials: "Fase x/y · m:ss · <level>" (the Survivor: "Survivor ·
## m:ss · Abates n"), plus the end state when the match is over. When a boss is on the field the
## same panel grows with its name and life bar (D-134, the boss HUD puts its bar in
## get_boss_holder()): the boss block goes first, at the very top of the screen (the D-134 bar
## stays in the top fifth of any window), the line under it. Texts are rewritten only when they
## change (the clock once per second).

const NODE_NAME: String = "Hud"
const PANEL_NODE: String = "HudTopo"
## Gap above the panel, as a fraction of the screen height (18 px at 1080); sizes below are
## logical px at 1080 (the prévia x 1.5).
const TOP_MARGIN_FRACTION: float = 0.0167
const PAD: Vector2 = Vector2(27.0, 8.0)
const FONT_SIZE: int = 24
const ROW_GAP: int = 12
const SEPARATOR: String = "·"
const BLOCK_GAP: int = 8
const DIVIDER_HEIGHT: float = 1.0

var _phase: Label
var _time: Label
var _level: Label
var _state: Label
var _boss_holder: VBoxContainer
var _divider: ColorRect
var _shown_seconds: int = -1


static func attach(parent: Node) -> KitingTopHud:
	var hud: KitingTopHud = KitingTopHud.new()
	hud.name = NODE_NAME
	hud._build()
	parent.add_child(hud)
	return hud


func _build() -> void:
	var t: HudTheme = HudTheme.get_default()
	var root: Control = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = PANEL_NODE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", t.panel_box(-1, PAD))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.anchor_top = TOP_MARGIN_FRACTION
	panel.anchor_bottom = TOP_MARGIN_FRACTION
	panel.offset_top = 0.0
	panel.offset_bottom = 0.0
	root.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.name = "Coluna"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", BLOCK_GAP)
	panel.add_child(col)
	_divider = ColorRect.new()
	_divider.name = "Divisor"
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_divider.color = HudTheme.with_alpha(t.contorno, t.contorno_alpha)
	_divider.custom_minimum_size = Vector2(0.0, DIVIDER_HEIGHT)
	_divider.visible = false
	_boss_holder = VBoxContainer.new()
	_boss_holder.name = "Chefe"
	_boss_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_holder.visible = false
	col.add_child(_boss_holder)
	col.add_child(_divider)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Linha"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", ROW_GAP)
	col.add_child(row)
	_phase = t.label("", FONT_SIZE, t.texto)
	_phase.name = "Fase"
	row.add_child(_phase)
	row.add_child(_sep(t))
	_time = t.label("", FONT_SIZE, t.texto)
	_time.name = "Tempo"
	row.add_child(_time)
	var level_sep: Label = _sep(t)
	row.add_child(level_sep)
	_level = t.label("", FONT_SIZE, t.texto)
	_level.name = "Nivel"
	row.add_child(_level)
	_state = t.label("", FONT_SIZE, t.texto_suave)
	_state.name = "Estado"
	_state.visible = false
	row.add_child(_state)


func _sep(t: HudTheme) -> Label:
	var l: Label = t.label(SEPARATOR, FONT_SIZE, t.texto_suave)
	l.name = "Sep"
	return l


## Where the boss HUD puts its bar (inside the top panel, above the line).
func get_boss_holder() -> Container:
	return _boss_holder


## The boss block and its divider show only while a boss is on the field (called by the boss HUD).
func set_boss_visible(on: bool) -> void:
	_boss_holder.visible = on
	_divider.visible = on


## Main line: `first` ("Fase 2/5" or "Survivor") and `last` (the level, or the Survivor kills).
func set_line(first: String, last: String) -> void:
	if _phase.text != first:
		_phase.text = first
	if _level.text != last:
		_level.text = last


## End state of the match ("Venceu", "Tempo esgotado", "Derrota"); "" hides it.
func set_state(state: String) -> void:
	_state.visible = state != ""
	if _state.text != state:
		_state.text = state


## Clock in m:ss; rewritten only when the whole second changes.
func set_seconds(seconds: float) -> void:
	var s: int = maxi(int(seconds), 0)
	if s == _shown_seconds:
		return
	_shown_seconds = s
	_time.text = "%d:%02d" % [s / 60, s % 60]
