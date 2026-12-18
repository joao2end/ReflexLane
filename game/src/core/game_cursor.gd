class_name GameCursor
extends RefCounted
## D-155: the game's own mouse cursor, drawn by code from res://data/cursor_clique.tres in the
## D-137 palette (own art, D-013): "padrao" is a leaf-green dart with a creme outline and a dark
## drop shadow (hotspot on the tip); "alvo" is a warm red sight (ring, inner ticks and a center
## diamond, hotspot in the center) shown over an enemy the right click would attack and while
## attack-move is armed. Replaces the system arrow with Input.set_custom_mouse_cursor. Textures
## are built once per state and size (cache, D-002), never per frame.
## Contract: tests/CONTRATO_cursor_d155.md.

const STATE_DEFAULT: String = "padrao"
const STATE_TARGET: String = "alvo"
## Godot accepts up to 256 px; stay well below it.
const MAX_SIZE: int = 128
const REFERENCE_HEIGHT: float = 1080.0
## Dart pointer (unit square, tip at the origin), symmetric about the diagonal: tip, lower wing,
## inner notch, upper wing (an arrowhead pointing up-left).
const DART: PackedVector2Array = [
	Vector2(0.0, 0.0), Vector2(0.22, 0.86), Vector2(0.48, 0.48), Vector2(0.86, 0.22)]
## Sight: ring radius and half width, inner ticks (from, to) and the center diamond, x side.
const RING_RADIUS: float = 0.29
const RING_HALF_WIDTH: float = 0.055
const TICK_FROM: float = 0.11
const TICK_TO: float = 0.21
const TICK_HALF_WIDTH: float = 0.035
const DOT_RADIUS: float = 0.065
## Outline width (x side, at least OUTLINE_MIN_PX) and drop shadow (offset x side, opacity).
const OUTLINE_FRACTION: float = 0.045
const OUTLINE_MIN_PX: float = 1.2
const SHADOW_FRACTION: float = 0.04
const SHADOW_ALPHA: float = 0.45

static var _params: ClickFeedbackParams
static var _cache: Dictionary = {}
static var _applied_state: String = ""
static var _applied_size: int = 0
static var _applied_texture: Texture2D


static func params() -> ClickFeedbackParams:
	if _params == null:
		_params = ClickFeedbackParams.get_default()
	return _params


## Cursor side (px) for a window `h` px tall: grows with the window, never below the minimum.
static func size_for_height(h: int) -> int:
	var p: ClickFeedbackParams = params()
	var s: int = roundi(float(p.cursor_size_1080) * float(maxi(h, 0)) / REFERENCE_HEIGHT)
	return clampi(maxi(s, p.cursor_min_size), 1, MAX_SIZE)


## Square `size` x `size` texture of a state, from the cache (built on the first call).
static func get_texture(state: String, size: int) -> Texture2D:
	var key: String = "%s:%d" % [state, size]
	var tex: Texture2D = _cache.get(key) as Texture2D
	if tex != null:
		return tex
	var img: Image = _draw_target(size) if state == STATE_TARGET else _draw_default(size)
	tex = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_hotspot(state: String, size: int) -> Vector2:
	if state == STATE_TARGET:
		return Vector2(size * 0.5, size * 0.5)
	var pad: float = _pad(size)
	return Vector2(roundf(pad), roundf(pad))


## Sets the cursor of a state for a window `window_height` px tall (-1: the current window).
## Same state and size as the last call: nothing is redone.
static func apply(state: String, window_height: int = -1) -> void:
	var h: int = window_height if window_height > 0 else _current_height()
	var size: int = size_for_height(h)
	if state == _applied_state and size == _applied_size and _applied_texture != null:
		return
	var tex: Texture2D = get_texture(state, size)
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, get_hotspot(state, size))
	_applied_state = state
	_applied_size = size
	_applied_texture = tex


static func get_applied_state() -> String:
	return _applied_state


static func get_applied_size() -> int:
	return _applied_size


static func get_applied_texture() -> Texture2D:
	return _applied_texture


static func reset_to_default() -> void:
	apply(STATE_DEFAULT)


static func _current_height() -> int:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and tree.root.size.y > 0:
		return tree.root.size.y
	return DisplayServer.window_get_size().y


static func _outline(size: int) -> float:
	return maxf(OUTLINE_MIN_PX, size * OUTLINE_FRACTION)


static func _pad(size: int) -> float:
	return _outline(size) + 1.0


static func _draw_default(size: int) -> Image:
	var p: ClickFeedbackParams = params()
	var pad: float = _pad(size)
	var shadow: float = maxf(1.0, size * SHADOW_FRACTION)
	var span: float = size - 2.0 * pad - shadow
	var poly: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in DART:
		poly.append(Vector2(pad, pad) + v * span)
	return paint(size, _polygon_sdf.bind(poly), p.cor_mover, p.cor_contorno, _outline(size),
		p.cor_sombra, Vector2(shadow, shadow), SHADOW_ALPHA)


static func _draw_target(size: int) -> Image:
	var p: ClickFeedbackParams = params()
	var shadow: float = maxf(1.0, size * SHADOW_FRACTION)
	return paint(size, _sight_sdf.bind(Vector2(size, size) * 0.5, float(size)), p.cor_ataque,
		p.cor_contorno, _outline(size), p.cor_sombra, Vector2(shadow, shadow), SHADOW_ALPHA)


## Rasterizes a signed distance field (px, negative inside) with antialiasing: `fill` inside,
## an `outline` band `outline_px` wide around it and, below, a drop shadow offset by
## `shadow_offset` (none when shadow_alpha is 0). Also used for the ground markers.
static func paint(size: int, sdf: Callable, fill: Color, outline: Color, outline_px: float,
		shadow: Color = Color.TRANSPARENT, shadow_offset: Vector2 = Vector2.ZERO,
		shadow_alpha: float = 0.0) -> Image:
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		for x: int in size:
			var at: Vector2 = Vector2(x + 0.5, y + 0.5)
			var c: Color = Color.TRANSPARENT
			if shadow_alpha > 0.0:
				var ds: float = float(sdf.call(at - shadow_offset))
				var sh: Color = shadow
				sh.a = clampf(0.5 - (ds - outline_px), 0.0, 1.0) * shadow_alpha
				c = c.blend(sh)
			var d: float = float(sdf.call(at))
			var ol: Color = outline
			ol.a = clampf(0.5 - (d - outline_px), 0.0, 1.0)
			c = c.blend(ol)
			var fl: Color = fill
			fl.a = clampf(0.5 - d, 0.0, 1.0)
			c = c.blend(fl)
			img.set_pixel(x, y, c)
	return img


static func _polygon_sdf(at: Vector2, poly: PackedVector2Array) -> float:
	var d: float = INF
	for i: int in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		d = minf(d, at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)))
	return -d if Geometry2D.is_point_in_polygon(at, poly) else d


static func segment_sdf(at: Vector2, a: Vector2, b: Vector2, half_width: float) -> float:
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) - half_width


static func _sight_sdf(at: Vector2, center: Vector2, side: float) -> float:
	var q: Vector2 = at - center
	var d: float = absf(q.length() - RING_RADIUS * side) - RING_HALF_WIDTH * side
	d = minf(d, absf(q.x) + absf(q.y) - DOT_RADIUS * side)
	for dir: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		d = minf(d, segment_sdf(q, dir * TICK_FROM * side, dir * TICK_TO * side, TICK_HALF_WIDTH * side))
	return d
