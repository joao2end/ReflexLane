class_name KitingBossHud
extends CanvasLayer
## D-134: the boss HUD of the Kiting: a big life bar at the top center of the screen with the
## boss name ("BarraChefe": Label + ProgressBar) and the "Chefe!" warning ("AvisoChefe") shown
## for BANNER_SECONDS when a boss comes in. Built once with the mode (hidden), driven by the
## mode: show_boss / hide_boss / tick (no allocation per frame). D-137: the bar sits inside the
## top panel of the HUD (KitingTopHud, "HudTopo"), in the style A look.

const NODE_NAME: String = "ChefeHud"
const BANNER_TEXT: String = "Chefe!"
const BANNER_SECONDS: float = 2.2
## D-137: the bar lives in the top panel ("HudTopo") and makes it grow down; its width (logical
## px at 1080, more than a quarter of the screen) and the life bar height.
const BAR_WIDTH: float = 570.0
const BAR_HEIGHT: float = 14.0
const NAME_SIZE: int = 21
const TAG_SIZE: int = 18
const TAG_TEXT: String = "CHEFE"
const NAME_GAP: int = 6
## Fallback placement when there is no top panel: anchors and top fraction of the screen.
const BAR_ANCHORS: Vector2 = Vector2(0.3, 0.7)
const BAR_TOP_FRACTION: float = 0.05
const BANNER_SIZE: int = 84
const BANNER_TOP_FRACTION: float = 0.24
## D-166: the warning spans only the center (clear of the minimap in the top-right corner).
const BANNER_ANCHORS: Vector2 = Vector2(0.3, 0.7)
const BANNER_OUTLINE: int = 10
const LAYER: int = 5

var _bar: Control
var _name: Label
var _life: ProgressBar
var _banner: Label
var _banner_left: float = 0.0
var _top: KitingTopHud


## `top` (optional): the bar goes into its panel (D-137); without it, at the top of this layer.
static func attach(parent: Node, top: KitingTopHud = null) -> KitingBossHud:
	var hud: KitingBossHud = KitingBossHud.new()
	hud.name = NODE_NAME
	hud.layer = LAYER
	hud._top = top
	hud._build()
	parent.add_child(hud)
	return hud


func _build() -> void:
	var t: HudTheme = HudTheme.get_default()
	_bar = VBoxContainer.new()
	_bar.name = "BarraChefe"
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size = Vector2(BAR_WIDTH, 0.0)
	_bar.add_theme_constant_override(&"separation", NAME_GAP)
	var line: HBoxContainer = HBoxContainer.new()
	line.name = "Linha"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", NAME_GAP * 2)
	_bar.add_child(line)
	var tag: Label = t.label(TAG_TEXT, TAG_SIZE, Palette.TIME_INIMIGO)
	tag.name = "Marca"
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(tag)
	_name = t.label("", NAME_SIZE, t.texto)
	_name.name = "Nome"
	line.add_child(_name)
	_life = ProgressBar.new()
	_life.name = "Vida"
	_life.show_percentage = false
	_life.min_value = 0.0
	_life.max_value = 1.0
	_life.step = 0.0
	_life.value = 1.0
	_life.custom_minimum_size = Vector2(0.0, BAR_HEIGHT)
	_life.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var radius: int = roundi(BAR_HEIGHT * 0.5)
	_life.add_theme_stylebox_override(&"background", t.flat_box(HudTheme.with_alpha(t.sombra, t.sombra_alpha), radius))
	_life.add_theme_stylebox_override(&"fill", t.flat_box(Palette.TIME_INIMIGO, radius))
	_bar.add_child(_life)
	_bar.visible = false
	if _top != null:
		_top.get_boss_holder().add_child(_bar)
	else:
		_bar.anchor_left = BAR_ANCHORS.x
		_bar.anchor_right = BAR_ANCHORS.y
		_bar.anchor_top = BAR_TOP_FRACTION
		_bar.anchor_bottom = BAR_TOP_FRACTION
		_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
		add_child(_bar)
	_banner = t.label(BANNER_TEXT, BANNER_SIZE, Palette.CRISTAL_BASE)
	_banner.name = "AvisoChefe"
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override(&"outline_size", BANNER_OUTLINE)
	_banner.anchor_left = BANNER_ANCHORS.x
	_banner.anchor_right = BANNER_ANCHORS.y
	_banner.anchor_top = BANNER_TOP_FRACTION
	_banner.anchor_bottom = BANNER_TOP_FRACTION
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.visible = false
	add_child(_banner)


func get_bar() -> Control:
	return _bar


func get_banner() -> Control:
	return _banner


## A boss named `boss_name` came in: full bar and the warning.
func show_boss(boss_name: String) -> void:
	_name.text = boss_name
	_life.value = 1.0
	_bar.visible = true
	if _top != null:
		_top.set_boss_visible(true)
	_banner.visible = true
	_banner_left = BANNER_SECONDS


## No boss on the field (dead, or the phase restarted): bar and warning go away.
func hide_boss() -> void:
	_bar.visible = false
	if _top != null:
		_top.set_boss_visible(false)
	_banner.visible = false
	_banner_left = 0.0


## Per physics step: the bar follows the boss hp, the warning times out.
func tick(delta: float, boss: Unit) -> void:
	if boss != null and _bar.visible:
		_life.value = boss.hp / boss.max_hp if boss.max_hp > 0.0 else 0.0
	if _banner_left > 0.0:
		_banner_left -= delta
		if _banner_left <= 0.0:
			_banner.visible = false
