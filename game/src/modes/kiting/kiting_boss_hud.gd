class_name KitingBossHud
extends CanvasLayer
## D-134: the boss HUD of the Kiting: a big life bar at the top center of the screen with the
## boss name ("BarraChefe": Label + ProgressBar) and the "Chefe!" warning ("AvisoChefe") shown
## for BANNER_SECONDS when a boss comes in. Built once with the mode (hidden), driven by the
## mode: show_boss / hide_boss / tick (no allocation per frame).

const NODE_NAME: String = "ChefeHud"
const BANNER_TEXT: String = "Chefe!"
const BANNER_SECONDS: float = 2.2
## Bar spans this horizontal fraction of the screen, centered, its top this fraction of the
## screen height down (under the mode's text HUD line).
const BAR_ANCHORS: Vector2 = Vector2(0.3, 0.7)
const BAR_TOP_FRACTION: float = 0.05
const BAR_HEIGHT: float = 22.0
const NAME_SIZE: int = 26
const BANNER_SIZE: int = 84
const BANNER_TOP_FRACTION: float = 0.24
const BANNER_OUTLINE: int = 10
const BAR_CORNER: int = 6
const LAYER: int = 5

var _bar: Control
var _name: Label
var _life: ProgressBar
var _banner: Label
var _banner_left: float = 0.0


static func attach(parent: Node) -> KitingBossHud:
	var hud: KitingBossHud = KitingBossHud.new()
	hud.name = NODE_NAME
	hud.layer = LAYER
	hud._build()
	parent.add_child(hud)
	return hud


func _build() -> void:
	_bar = VBoxContainer.new()
	_bar.name = "BarraChefe"
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.anchor_left = BAR_ANCHORS.x
	_bar.anchor_right = BAR_ANCHORS.y
	_bar.anchor_top = BAR_TOP_FRACTION
	_bar.anchor_bottom = BAR_TOP_FRACTION
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.add_theme_constant_override(&"separation", 4)
	_name = UiStyle.label("", NAME_SIZE, Palette.CRISTAL_BASE)
	_name.name = "Nome"
	_name.add_theme_color_override(&"font_outline_color", Palette.NEUTRO_ESCURO)
	_name.add_theme_constant_override(&"outline_size", 6)
	_bar.add_child(_name)
	_life = ProgressBar.new()
	_life.name = "Vida"
	_life.show_percentage = false
	_life.min_value = 0.0
	_life.max_value = 1.0
	_life.step = 0.0
	_life.value = 1.0
	_life.custom_minimum_size = Vector2(0.0, BAR_HEIGHT)
	_life.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back: StyleBoxFlat = UiStyle.box(UiStyle.with_alpha(Palette.NEUTRO_ESCURO, 0.85), Palette.CRISTAL_BASE)
	back.set_corner_radius_all(BAR_CORNER)
	back.content_margin_left = 0.0
	back.content_margin_right = 0.0
	back.content_margin_top = 0.0
	back.content_margin_bottom = 0.0
	var fill: StyleBoxFlat = UiStyle.box(Palette.DANO, Palette.DANO, 0)
	fill.set_corner_radius_all(BAR_CORNER)
	fill.content_margin_left = 0.0
	fill.content_margin_right = 0.0
	fill.content_margin_top = 0.0
	fill.content_margin_bottom = 0.0
	_life.add_theme_stylebox_override(&"background", back)
	_life.add_theme_stylebox_override(&"fill", fill)
	_bar.add_child(_life)
	_bar.visible = false
	add_child(_bar)
	_banner = UiStyle.label(BANNER_TEXT, BANNER_SIZE, Palette.CRISTAL_BASE)
	_banner.name = "AvisoChefe"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_color_override(&"font_outline_color", Palette.NEUTRO_ESCURO)
	_banner.add_theme_constant_override(&"outline_size", BANNER_OUTLINE)
	_banner.anchor_left = 0.0
	_banner.anchor_right = 1.0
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
	_banner.visible = true
	_banner_left = BANNER_SECONDS


## No boss on the field (dead, or the phase restarted): bar and warning go away.
func hide_boss() -> void:
	_bar.visible = false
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
