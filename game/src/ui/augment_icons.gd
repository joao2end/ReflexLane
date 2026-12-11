class_name AugmentIcons
extends RefCounted
## D-067: icon and color of each augment category (velocidade, recarga, vida).
## The icons are small white textures drawn once from simple shapes (double chevron,
## circular arrow, heart) and tinted with the category color through self_modulate.
## One shared texture per category, built on first use and cached (D-002).

const ICON_PX: int = 80
## Supersampling per axis (anti-aliased edges).
const SUPERSAMPLE: int = 3
## Chevrons (velocidade), in [-1, 1] icon space.
const CHEVRON_HALF_HEIGHT: float = 0.62
const CHEVRON_DEPTH: float = 0.55
const CHEVRON_STEP: float = 0.6
const CHEVRON_LEFT: float = -0.8
const STROKE: float = 0.14
## Circular arrow (recarga).
const RING_RADIUS: float = 0.6
const RING_GAP_FROM_DEG: float = -95.0
const RING_GAP_TO_DEG: float = -25.0
const ARROW_LENGTH: float = 0.42
const ARROW_HALF_WIDTH: float = 0.3
## Clock hands inside the ring.
const HAND_LONG: float = 0.34
const HAND_SHORT: float = 0.24
const HAND_STROKE: float = 0.09
## Heart (vida): implicit curve scale and vertical offset.
const HEART_SCALE: float = 1.32
const HEART_OFFSET: float = 0.18

const COLORS: Dictionary = {
	Augment.CATEGORY_SPEED: Palette.ALCANCE,
	Augment.CATEGORY_COOLDOWN: Palette.CRISTAL_ACENTO,
	Augment.CATEGORY_LIFE: Palette.VIDA,
}
const LABELS: Dictionary = {
	Augment.CATEGORY_SPEED: "Velocidade",
	Augment.CATEGORY_COOLDOWN: "Recarga",
	Augment.CATEGORY_LIFE: "Vida",
}

static var _cache: Dictionary = {}


static func color_of(category: String) -> Color:
	return COLORS.get(category, Palette.NEUTRO_CLARO) as Color


static func label_of(category: String) -> String:
	return str(LABELS.get(category, category))


## Shared white icon texture of `category` (tint it with color_of).
static func texture_of(category: String) -> Texture2D:
	if _cache.has(category):
		return _cache[category] as Texture2D
	var img: Image = Image.create(ICON_PX, ICON_PX, false, Image.FORMAT_RGBA8)
	var samples: float = float(SUPERSAMPLE * SUPERSAMPLE)
	for py: int in ICON_PX:
		for px: int in ICON_PX:
			var hits: int = 0
			for sy: int in SUPERSAMPLE:
				for sx: int in SUPERSAMPLE:
					var u: float = ((px + (sx + 0.5) / SUPERSAMPLE) / ICON_PX) * 2.0 - 1.0
					var v: float = ((py + (sy + 0.5) / SUPERSAMPLE) / ICON_PX) * 2.0 - 1.0
					if _inside(category, Vector2(u, v)):
						hits += 1
			img.set_pixel(px, py, UiStyle.with_alpha(Color.WHITE, float(hits) / samples))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[category] = tex
	return tex


## A TextureRect showing the icon of `category`, tinted, `size` px square.
static func make(category: String, size: float) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.texture = texture_of(category)
	t.self_modulate = color_of(category)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func _inside(category: String, p: Vector2) -> bool:
	match category:
		Augment.CATEGORY_SPEED:
			return _chevrons(p)
		Augment.CATEGORY_COOLDOWN:
			return _circular_arrow(p)
		Augment.CATEGORY_LIFE:
			return _heart(p)
	return p.length() < RING_RADIUS


static func _chevrons(p: Vector2) -> bool:
	for k: int in 2:
		var x0: float = CHEVRON_LEFT + CHEVRON_STEP * k
		var top: Vector2 = Vector2(x0, -CHEVRON_HALF_HEIGHT)
		var tip: Vector2 = Vector2(x0 + CHEVRON_DEPTH, 0.0)
		var bottom: Vector2 = Vector2(x0, CHEVRON_HALF_HEIGHT)
		if _seg_dist(p, top, tip) <= STROKE or _seg_dist(p, tip, bottom) <= STROKE:
			return true
	return false


static func _circular_arrow(p: Vector2) -> bool:
	var a: float = rad_to_deg(atan2(p.y, p.x))
	var in_gap: bool = a > RING_GAP_FROM_DEG and a < RING_GAP_TO_DEG
	if not in_gap and absf(p.length() - RING_RADIUS) <= STROKE * 0.85:
		return true
	# Arrowhead at the end of the arc, pointing clockwise into the gap.
	var end: float = deg_to_rad(RING_GAP_FROM_DEG)
	var radial: Vector2 = Vector2(cos(end), sin(end))
	var tangent: Vector2 = Vector2(-sin(end), cos(end))
	var base: Vector2 = radial * RING_RADIUS
	if _in_triangle(p, base + tangent * ARROW_LENGTH, base + radial * ARROW_HALF_WIDTH,
			base - radial * ARROW_HALF_WIDTH):
		return true
	# Clock hands.
	return _seg_dist(p, Vector2.ZERO, Vector2(0.0, -HAND_LONG)) <= HAND_STROKE \
		or _seg_dist(p, Vector2.ZERO, Vector2(HAND_SHORT, 0.0)) <= HAND_STROKE


static func _heart(p: Vector2) -> bool:
	var x: float = p.x * HEART_SCALE
	var y: float = -p.y * HEART_SCALE + HEART_OFFSET
	var q: float = x * x + y * y - 1.0
	return q * q * q - x * x * y * y * y <= 0.0


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _in_triangle(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1: float = (p - b).cross(a - b)
	var d2: float = (p - c).cross(b - c)
	var d3: float = (p - a).cross(c - a)
	var neg: bool = d1 < 0.0 or d2 < 0.0 or d3 < 0.0
	var pos: bool = d1 > 0.0 or d2 > 0.0 or d3 > 0.0
	return not (neg and pos)
