class_name HudTheme
extends Resource
## D-137: shared look of the style A interface (match HUD now, main menu of D-145 later):
## translucent moss panels with a thin earth outline and soft corners, cream text, round moss
## slots with a cream "ready" ring and the abilities' icons in the heroine's greens. The colors
## live only in res://data/hud_tema.tres (the lint forbids Color literals in game/src).
## Contract: tests/CONTRATO_hud_d137.md.

const PATH: String = "res://data/hud_tema.tres"

static var _cached: HudTheme
## Source texture instance id -> its green version (made once, D-002).
static var _ramp_cache: Dictionary = {}

## Panel background (dark moss) and its opacity.
@export var painel: Color = Color.BLACK
@export var painel_alpha: float = 0.7
## Background of a round ability slot (deeper moss, nearly opaque).
@export var slot: Color = Color.BLACK
@export var slot_alpha: float = 0.95
## Main text (cream) and secondary text / labels (soft cream).
@export var texto: Color = Color.WHITE
@export var texto_suave: Color = Color.WHITE
## Thin panel outline (earth) and its opacity.
@export var contorno: Color = Color.WHITE
@export var contorno_alpha: float = 0.55
## Accent (leaf green): the one strong color of a screen (main button, highlights).
@export var destaque: Color = Color.WHITE
## Shadows, text outlines and the cooldown sweep.
@export var sombra: Color = Color.BLACK
@export var sombra_alpha: float = 0.55
## Ring around a ready ability slot (cream).
@export var anel_pronto: Color = Color.WHITE
@export var anel_pronto_alpha: float = 0.85
## Icon ramp: shadow, base, light, highlight (the heroine's Ranger greens).
@export var icone_rampa: Array[Color] = []
## Panel corner radius (logical px at 1080).
@export var raio_canto: int = 21
## Text outline width (logical px).
@export var contorno_texto: int = 4


static func get_default() -> HudTheme:
	if _cached == null:
		_cached = load(PATH) as HudTheme if ResourceLoader.exists(PATH) else null
		if _cached == null:
			_cached = HudTheme.new()
	return _cached


static func with_alpha(c: Color, a: float) -> Color:
	var out: Color = c
	out.a = a
	return out


## Translucent moss panel with the earth outline; `radius` < 0 uses raio_canto.
func panel_box(radius: int = -1, pad: Vector2 = Vector2.ZERO) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = with_alpha(painel, painel_alpha)
	sb.border_color = with_alpha(contorno, contorno_alpha)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(raio_canto if radius < 0 else radius)
	sb.corner_detail = 10
	sb.anti_aliasing = true
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


## Flat rounded box of one color (bars, chips); no outline.
func flat_box(bg: Color, radius: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 8
	sb.anti_aliasing = true
	return sb


## Label in the theme: cream (or `color`), dark outline.
func label(text: String, size: int, color: Color = texto) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", sombra)
	l.add_theme_constant_override(&"outline_size", contorno_texto)
	return l


## D-145: rounded box of `bg` with an optional `border` of `border_w` px and the given padding.
func box(bg: Color, radius: int, border: Color = texto, border_w: int = 0,
		pad: Vector2 = Vector2(14.0, 6.0)) -> StyleBoxFlat:
	var sb: StyleBoxFlat = flat_box(bg, radius)
	sb.corner_detail = 10
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


## D-145: keyboard focus ring (cream outline, no fill) drawn `gap` px outside the control.
func focus_ring(radius: int, width: int = 3, gap: float = 4.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(with_alpha(texto, 0.0), radius + int(gap), texto, width)
	sb.draw_center = false
	sb.set_expand_margin_all(gap)
	return sb


## D-145: soft dark drop shadow under text that sits straight on the 3D scene.
func text_shadow(c: Control, alpha: float = 0.6, offset_y: int = 2, outline: int = 2) -> void:
	c.add_theme_color_override(&"font_shadow_color", with_alpha(sombra, alpha))
	c.add_theme_constant_override(&"shadow_offset_x", 0)
	c.add_theme_constant_override(&"shadow_offset_y", offset_y)
	c.add_theme_constant_override(&"shadow_outline_size", outline)


## 0..1 -> along the icon ramp (shadow .. highlight).
func ramp(t: float) -> Color:
	var n: int = icone_rampa.size() - 1
	if n < 1:
		return texto
	var f: float = clampf(t, 0.0, 1.0) * n
	var i: int = mini(int(f), n - 1)
	return icone_rampa[i].lerp(icone_rampa[i + 1], f - i)


## The icon `src` recolored in the ramp greens: a gradient map on its luminance, normalized per
## icon (every icon uses the whole ramp), alpha kept, so the silhouette and the inner details stay
## as drawn. Made once per source texture and cached (same instance on every call).
func ramp_icon(src: Texture2D) -> Texture2D:
	if src == null:
		return null
	var key: int = src.get_instance_id()
	var cached: Texture2D = _ramp_cache.get(key, null) as Texture2D
	if cached != null:
		return cached
	var raw: Image = src.get_image()
	if raw == null:
		return src
	var img: Image = raw.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var lo: float = 1.0
	var hi: float = 0.0
	for y: int in h:
		for x: int in w:
			var p: Color = img.get_pixel(x, y)
			if p.a > 0.5:
				var l: float = p.get_luminance()
				lo = minf(lo, l)
				hi = maxf(hi, l)
	var span: float = maxf(hi - lo, 0.001)
	for y: int in h:
		for x: int in w:
			var p: Color = img.get_pixel(x, y)
			if p.a <= 0.0:
				continue
			var c: Color = ramp((p.get_luminance() - lo) / span)
			c.a = p.a
			img.set_pixel(x, y, c)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_ramp_cache[key] = tex
	return tex


## A filled disc (white, alpha-antialiased edge) of `size` px, for radial sweeps; cached by size.
static var _discs: Dictionary = {}


static func disc(size: int, ring_width: float = 0.0) -> Texture2D:
	var key: Vector2i = Vector2i(size, roundi(ring_width * 10.0))
	var cached: Texture2D = _discs.get(key, null) as Texture2D
	if cached != null:
		return cached
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var r: float = size * 0.5
	var white: Color = Color.WHITE
	for y: int in size:
		for x: int in size:
			var d: float = Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var a: float = clampf(r - d, 0.0, 1.0)
			if ring_width > 0.0:
				a = minf(a, clampf(d - (r - ring_width), 0.0, 1.0))
			img.set_pixel(x, y, with_alpha(white, a))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_discs[key] = tex
	return tex
