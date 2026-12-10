class_name UiStyle
extends RefCounted
## Shared look of the menu and result screen (palette only, D-013).

const CORNER_RADIUS: int = 10
const BORDER: int = 2
const FOCUS_BORDER: int = 4
const BUTTON_PAD: Vector2 = Vector2(24.0, 12.0)
const PANEL_PAD: float = 48.0
const OVERLAY_ALPHA: float = 0.82
const MUTED_ALPHA: float = 0.6

const SIZE_TITLE: int = 72
const SIZE_HEADING: int = 30
const SIZE_BODY: int = 24
const SIZE_SMALL: int = 20
const SIZE_BIG_VALUE: int = 56


static func box(bg: Color, border: Color, border_width: int = BORDER) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(CORNER_RADIUS)
	s.content_margin_left = BUTTON_PAD.x
	s.content_margin_right = BUTTON_PAD.x
	s.content_margin_top = BUTTON_PAD.y
	s.content_margin_bottom = BUTTON_PAD.y
	return s


static func with_alpha(c: Color, a: float) -> Color:
	var out: Color = c
	out.a = a
	return out


static func label(text: String, size: int, color: Color = Palette.NEUTRO_CLARO) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


## A button; `accent` colors its selected/pressed state. Toggle buttons show the choice.
static func button(text: String, size: int, accent: Color, toggle: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override(&"font_size", size)
	b.add_theme_color_override(&"font_color", Palette.NEUTRO_CLARO)
	b.add_theme_color_override(&"font_hover_color", Palette.AGUA_ACENTO)
	b.add_theme_color_override(&"font_focus_color", Palette.AGUA_ACENTO)
	b.add_theme_color_override(&"font_pressed_color", Palette.NEUTRO_ESCURO)
	b.add_theme_color_override(&"font_hover_pressed_color", Palette.NEUTRO_ESCURO)
	b.add_theme_stylebox_override(&"normal", box(Palette.ARENA_CHAO, Palette.ARENA_LINHA))
	b.add_theme_stylebox_override(&"hover", box(Palette.ARENA_LINHA, accent))
	b.add_theme_stylebox_override(&"pressed", box(accent, accent))
	b.add_theme_stylebox_override(&"hover_pressed", box(accent, Palette.AGUA_ACENTO))
	var focus: StyleBoxFlat = box(Palette.ARENA_CHAO, Palette.AGUA_ACENTO, FOCUS_BORDER)
	focus.draw_center = false
	b.add_theme_stylebox_override(&"focus", focus)
	b.pressed.connect(func() -> void: Sfx.play("ui_click"))  # D-058: one click per press
	return b


## D-060: accent color of an augment rarity (Augment.RARITY_*).
static func rarity_color(rarity: String) -> Color:
	match rarity:
		Augment.RARITY_RARE:
			return Palette.CRISTAL_ACENTO
		Augment.RARITY_EPIC:
			return Palette.CRISTAL_BASE
	return Palette.AGUA_BASE


static func full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
