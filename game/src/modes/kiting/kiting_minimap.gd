class_name KitingMinimap
extends Panel
## D-166: square minimap in the top-right corner of the Kiting HUD, in the D-137 green style.
## Shows the whole open world (D-115) as seen from the camera (same orientation as the screen:
## with the yaw-45 camera the square world is a diamond), with the relief simplified to walkable
## ground, water and blockers; the never-seen area stays dark (D-075 memory of what she saw).
## Markers: the heroine (arrow where she faces), visible enemies, the boss, the available map
## events (D-161, even unseen) and the known closed chests (D-158 phase 3), plus the camera frame.
## Cost (D-002): the terrain image is built once per match (on the loading worker when there is a
## loading screen), markers and the seen-memory are refreshed at update_hz, drawn in _draw (no
## nodes, no objects per update). Contract: tests/CONTRATO_minimapa_d166.md.

const NODE_NAME: String = "Minimapa"
const LAYER_NAME: String = "MinimapaHud"
const HUD_LAYER: int = 2
const BASE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const K_HERO: String = "heroina"
const K_ENEMY: String = "inimigo"
const K_BOSS: String = "chefe"
const K_EVENT: String = "evento"
const K_CHEST: String = "bau"
const EVENT_SHOWN: PackedStringArray = ["disponivel", "ativo"]
## Most markers kept (pool, never grows during the match).
const MAX_MARKERS: int = 96
## Fog density under which a cell counts as seen.
const SEEN_DENSITY: float = 0.5
## Water: surface this much above the ground (contract rule).
const WATER_EPS: float = 0.05
## Relief: height step (m) of the shading gradient and the rise that gives full shade.
const SHADE_STEP_M: float = 1.5
const SHADE_FULL_SLOPE: float = 0.6
## Deep water darkens up to this much.
const WATER_DEPTH_DARK: float = 0.25
const OUTLINE_W: float = 1.5
const CIRCLE_SIDES: int = 12

var _p: MinimapParams
var _map: TerrainMap
var _fog: FogOfWar
var _player: Node3D
var _cam: Camera3D
var _enemies: Array[Unit] = []
var _events: KitingEvents
var _loot: KitingLoot
var _root: Control

var _bounds: Rect2 = Rect2()
## World (x, z) -> minimap (local px) and back.
var _xf: Transform2D = Transform2D.IDENTITY
var _inv: Transform2D = Transform2D.IDENTITY
var _image: Image
var _texture: ImageTexture
var _build_count: int = 0
## Seen memory: one byte per cell, and the dark mask drawn over the terrain.
var _ex_n: int = 128
var _explored: PackedByteArray = PackedByteArray()
var _mask: Image
var _mask_tex: ImageTexture
var _mask_dirty: bool = false
var _update_count: int = 0
var _acc: float = 0.0
var _cam_rect: Rect2 = Rect2()
var _fit_size: Vector2 = Vector2.ZERO
## Markers: the heroine first (with "dir"), then the pool.
var _hero_mk: Dictionary = {"kind": K_HERO, "pos": Vector2.ZERO, "world": Vector3.ZERO, "dir": Vector2.UP}
var _pool: Array[Dictionary] = []
var _count: int = 0
## Scratch shapes (filled in place while drawing).
var _circle: PackedVector2Array = PackedVector2Array()
var _shape: PackedVector2Array = PackedVector2Array()
var _ring: PackedVector2Array = PackedVector2Array()
var _diamond: PackedVector2Array = PackedVector2Array()
var _cam_line: PackedVector2Array = PackedVector2Array()


## Builds the minimap in its own HUD layer under `parent`. `image`: the terrain image already
## built on the loading worker (build_terrain_image), or null to build it now.
static func attach(parent: Node, params: MinimapParams, map: TerrainMap, fog: FogOfWar, player: Node3D,
		cam: Camera3D, enemies: Array[Unit], events: KitingEvents, loot: KitingLoot, image: Image,
		revealed: bool) -> KitingMinimap:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = LAYER_NAME
	layer.layer = HUD_LAYER
	var root: Control = Control.new()
	root.name = "Raiz"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var mm: KitingMinimap = KitingMinimap.new()
	mm.name = NODE_NAME
	mm._p = params
	mm._map = map
	mm._fog = fog
	mm._player = player
	mm._cam = cam
	mm._enemies = enemies
	mm._events = events
	mm._loot = loot
	mm._root = root
	mm._setup(image, revealed)
	root.add_child(mm)
	parent.add_child(layer)
	return mm


## Terrain colors of `map` (pure: safe on a worker thread). Side image_px, world-aligned (x right,
## z down), with mipmaps (drawn smaller than its pixels).
static func build_terrain_image(map: TerrainMap, p: MinimapParams) -> Image:
	var n: int = clampi(p.image_px, 16, 1024)
	var b: Rect2 = map.bounds
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * n * 3)
	var sx: float = b.size.x / float(n)
	var sz: float = b.size.y / float(n)
	var k: int = 0
	for j: int in n:
		var z: float = b.position.y + (float(j) + 0.5) * sz
		for i: int in n:
			var x: float = b.position.x + (float(i) + 0.5) * sx
			var c: Color = terrain_color(map, p, x, z)
			data[k] = c.r8
			data[k + 1] = c.g8
			data[k + 2] = c.b8
			k += 3
	var img: Image = Image.create_from_data(n, n, false, Image.FORMAT_RGB8, data)
	img.generate_mipmaps()
	return img


## Ground class at (x, z): "agua", "andavel" or "bloqueio" (contract rule).
static func ground_class(map: TerrainMap, x: float, z: float) -> String:
	if map.get_water_level(x, z) > map.get_ground_height(x, z) + WATER_EPS:
		return "agua"
	return "andavel" if map.is_walkable(x, z) else "bloqueio"


## Color of the seen ground at (x, z): the class color, shaded by the relief (light from the
## top-left of the screen) and darker in deep water.
static func terrain_color(map: TerrainMap, p: MinimapParams, x: float, z: float) -> Color:
	var h: float = map.get_ground_height(x, z)
	var wl: float = map.get_water_level(x, z)
	if wl > h + WATER_EPS:
		return p.color_water.darkened(clampf((wl - h) * 0.25, 0.0, WATER_DEPTH_DARK))
	var base: Color = p.color_walkable if map.is_walkable(x, z) else p.color_blocked
	# Yaw-45 camera: the top-left of the screen is world -x.
	var slope: float = (map.get_ground_height(x - SHADE_STEP_M, z) - map.get_ground_height(x + SHADE_STEP_M, z)) \
			/ (2.0 * SHADE_STEP_M)
	var t: float = clampf(slope / SHADE_FULL_SLOPE, -1.0, 1.0) * p.relief_shade
	return base.lightened(t) if t >= 0.0 else base.darkened(-t)


func _setup(image: Image, revealed: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var t: HudTheme = HudTheme.get_default()
	var sb: StyleBoxFlat = t.box(HudTheme.with_alpha(t.painel, 0.88), _p.corner_radius, _p.color_frame, 1, Vector2.ZERO)
	add_theme_stylebox_override(&"panel", sb)
	var side: float = _p.size_px
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -(_p.margin_px + side)
	offset_right = -_p.margin_px
	offset_top = _p.margin_px
	offset_bottom = _p.margin_px + side
	size = Vector2(side, side)
	_bounds = _map.bounds
	_build_mapping(side)
	# Terrain: built once per match (the loading worker's image when there is one).
	_image = image if image != null else build_terrain_image(_map, _p)
	_build_count = 1
	_texture = ImageTexture.create_from_image(_image)
	# Seen memory and its dark mask.
	_ex_n = clampi(_p.explored_px, 16, 512)
	_explored.resize(_ex_n * _ex_n)
	_explored.fill(1 if revealed else 0)
	_mask = Image.create_empty(_ex_n, _ex_n, false, Image.FORMAT_RGBA8)
	var dark: Color = _p.color_unexplored
	dark.a = 0.0 if revealed else 1.0
	_mask.fill(dark)
	_mask_tex = ImageTexture.create_from_image(_mask)
	for i: int in MAX_MARKERS:
		_pool.append({"kind": "", "pos": Vector2.ZERO, "world": Vector3.ZERO})
	_circle.resize(CIRCLE_SIDES)
	for i: int in CIRCLE_SIDES:
		var a: float = TAU * float(i) / float(CIRCLE_SIDES)
		_circle[i] = Vector2(cos(a), sin(a))
	_shape.resize(CIRCLE_SIDES)
	_ring.resize(CIRCLE_SIDES + 1)
	_diamond.resize(5)
	var corners: Array[Vector2] = [_bounds.position, Vector2(_bounds.end.x, _bounds.position.y), _bounds.end,
		Vector2(_bounds.position.x, _bounds.end.y)]
	for i: int in 4:
		_diamond[i] = _xf * corners[i]
	_diamond[4] = _diamond[0]
	_cam_line.resize(5)


## Affine world (x, z) -> minimap with the camera's ground axes: screen right -> +x, screen up -> -y.
func _build_mapping(side: float) -> void:
	var right: Vector2 = Vector2(1.0, 0.0)
	var fwd: Vector2 = Vector2(0.0, -1.0)
	if _cam != null:
		var bx: Vector3 = _cam.global_basis.x
		var bz: Vector3 = _cam.global_basis.z
		var r: Vector2 = Vector2(bx.x, bx.z)
		var f: Vector2 = Vector2(-bz.x, -bz.z)
		if r.length() > 0.01 and f.length() > 0.01:
			right = r.normalized()
			fwd = f.normalized()
	var ax: Vector2 = Vector2(right.x, -fwd.x)  # where world +x goes
	var az: Vector2 = Vector2(right.y, -fwd.y)  # where world +z goes
	var h: Vector2 = _bounds.size
	var ext: Vector2 = Vector2(absf(ax.x) * h.x + absf(az.x) * h.y, absf(ax.y) * h.x + absf(az.y) * h.y)
	var s: float = (side - 2.0 * _p.inset_px) / maxf(maxf(ext.x, ext.y), 0.001)
	var m: Transform2D = Transform2D(ax * s, az * s, Vector2.ZERO)
	var c: Vector2 = _bounds.get_center()
	m.origin = Vector2(side, side) * 0.5 - m.basis_xform(c)
	_xf = m
	_inv = m.affine_inverse()


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()
	_update()


## Smaller windows than 1080p scale the layer down (like the rest of the HUD).
func _fit() -> void:
	if _root == null or not is_inside_tree():
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp == _fit_size or vp.x <= 0.0 or vp.y <= 0.0:
		return
	_fit_size = vp
	var s: float = minf(1.0, minf(vp.x / BASE_SIZE.x, vp.y / BASE_SIZE.y))
	(_root.get_parent() as CanvasLayer).scale = Vector2(s, s)
	_root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_root.position = Vector2.ZERO
	_root.size = vp / s


func _physics_process(delta: float) -> void:
	var period: float = 1.0 / clampf(_p.update_hz, 1.0, 10.0)
	_acc += delta
	if _acc < period - 0.0001:
		return
	_acc = minf(_acc - period, period)
	_update()


# --- API (contract) ----------------------------------------------------------------------------

func get_params() -> Resource:
	return _p


func world_to_minimap(pos: Vector3) -> Vector2:
	return _xf * Vector2(pos.x, pos.z)


func minimap_to_world(p: Vector2) -> Vector3:
	var w: Vector2 = _inv * p
	var y: float = _map.get_ground_height(w.x, w.y) if _map != null else 0.0
	return Vector3(w.x, y, w.y)


func get_terrain_texture() -> Texture2D:
	return _texture


func get_build_count() -> int:
	return _build_count


func get_marker_update_count() -> int:
	return _update_count


func is_explored(pos: Vector3) -> bool:
	var k: int = _cell(pos.x, pos.z)
	return k >= 0 and _explored[k] != 0


func get_ground_class(pos: Vector3) -> String:
	return ground_class(_map, pos.x, pos.z)


## The ground color drawn at `pos` (no markers).
func get_color_at(pos: Vector3) -> Color:
	if not is_explored(pos):
		return _p.color_unexplored
	var n: int = _image.get_width()
	var i: int = clampi(floori((pos.x - _bounds.position.x) / _bounds.size.x * float(n)), 0, n - 1)
	var j: int = clampi(floori((pos.z - _bounds.position.y) / _bounds.size.y * float(n)), 0, n - 1)
	return _image.get_pixel(i, j)


## Copies of the markers of the last update ({kind, pos, world} and the heroine's "dir").
func get_markers() -> Array:
	var out: Array = [_hero_mk.duplicate()]
	for i: int in _count:
		out.append(_pool[i].duplicate())
	return out


func get_camera_rect() -> Rect2:
	return _cam_rect


# --- update (update_hz, no allocation) ---------------------------------------------------------

func _cell(x: float, z: float) -> int:
	var i: int = floori((x - _bounds.position.x) / _bounds.size.x * float(_ex_n))
	var j: int = floori((z - _bounds.position.y) / _bounds.size.y * float(_ex_n))
	if i < 0 or j < 0 or i >= _ex_n or j >= _ex_n:
		return -1
	return j * _ex_n + i


func _update() -> void:
	if _map == null or _player == null:
		return
	_update_count += 1
	_fit()
	var hp: Vector3 = _player.global_position
	_mark_seen(hp)
	_hero_mk["world"] = hp
	_hero_mk["pos"] = world_to_minimap(hp)
	var facing: Vector3 = _player.call(&"get_facing") as Vector3 if _player.has_method(&"get_facing") else Vector3.FORWARD
	var d: Vector2 = _xf.basis_xform(Vector2(facing.x, facing.z))
	if d.length_squared() > 0.000001:
		_hero_mk["dir"] = d.normalized()
	_count = 0
	if _loot != null:
		for c: Dictionary in _loot.get_chests():
			if not bool(c["open"]) and is_explored(c["pos"] as Vector3):
				_add(K_CHEST, c["pos"] as Vector3)
	if _events != null:
		for i: int in _events.get_event_count():
			if EVENT_SHOWN.has(_events.get_event_state(i)):
				_add(K_EVENT, _events.get_event_pos(i))
	for e: Unit in _enemies:
		if not is_instance_valid(e) or e.is_dead() or not e.is_visible_in_tree():
			continue
		var boss: bool = e.has_meta(KitingEnemy.BOSS_META) and bool(e.get_meta(KitingEnemy.BOSS_META))
		_add(K_BOSS if boss else K_ENEMY, e.global_position)
	_update_camera_rect(hp.y)
	if _mask_dirty:
		_mask_dirty = false
		_mask_tex.update(_mask)
	queue_redraw()


func _add(kind: String, w: Vector3) -> void:
	if _count >= MAX_MARKERS:
		return
	var m: Dictionary = _pool[_count]
	m["kind"] = kind
	m["world"] = w
	m["pos"] = world_to_minimap(w)
	_count += 1


## D-075: the cells inside her sight (fog clear) are remembered as seen.
func _mark_seen(hp: Vector3) -> void:
	if _fog == null:
		return
	var r: float = _fog.vision_radius
	var cw: float = _bounds.size.x / float(_ex_n)
	var ch: float = _bounds.size.y / float(_ex_n)
	var i0: int = maxi(floori((hp.x - r - _bounds.position.x) / cw), 0)
	var i1: int = mini(floori((hp.x + r - _bounds.position.x) / cw), _ex_n - 1)
	var j0: int = maxi(floori((hp.z - r - _bounds.position.y) / ch), 0)
	var j1: int = mini(floori((hp.z + r - _bounds.position.y) / ch), _ex_n - 1)
	var r2: float = r * r
	var clear: Color = _p.color_unexplored
	clear.a = 0.0
	for j: int in range(j0, j1 + 1):
		var z: float = _bounds.position.y + (float(j) + 0.5) * ch
		for i: int in range(i0, i1 + 1):
			var k: int = j * _ex_n + i
			if _explored[k] != 0:
				continue
			var x: float = _bounds.position.x + (float(i) + 0.5) * cw
			if (x - hp.x) * (x - hp.x) + (z - hp.z) * (z - hp.z) > r2:
				continue
			if _fog.get_density(x, z) < SEEN_DENSITY:
				_explored[k] = 1
				_mask.set_pixel(i, j, clear)
				_mask_dirty = true


## The 4 screen corners on the ground (plane at her height), as an axis-aligned minimap rect.
func _update_camera_rect(y: float) -> void:
	if _cam == null or not _cam.is_inside_tree():
		return
	var vs: Vector2 = _cam.get_viewport().get_visible_rect().size
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for k: int in 4:
		var px: Vector2 = Vector2(vs.x if (k & 1) != 0 else 0.0, vs.y if (k & 2) != 0 else 0.0)
		var o: Vector3 = _cam.project_ray_origin(px)
		var d: Vector3 = _cam.project_ray_normal(px)
		var g: Vector3 = o
		if absf(d.y) > 0.00001:
			g = o + d * ((y - o.y) / d.y)
		var q: Vector2 = world_to_minimap(g)
		lo = lo.min(q)
		hi = hi.max(q)
	_cam_rect = Rect2(lo, hi - lo)


# --- draw --------------------------------------------------------------------------------------

func _draw() -> void:
	if _texture == null:
		return
	var wr: Rect2 = Rect2(_bounds.position, _bounds.size)
	draw_set_transform_matrix(_xf)
	draw_texture_rect(_texture, wr, false)
	draw_texture_rect(_mask_tex, wr, false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_polyline(_diamond, HudTheme.with_alpha(_p.color_frame, 0.6), 1.5, true)
	_draw_camera()
	for i: int in _count:
		var m: Dictionary = _pool[i]
		var kind: String = m["kind"]
		var at: Vector2 = m["pos"]
		if kind == K_CHEST:
			_draw_square(at, _p.chest_px, _p.color_chest)
	for i: int in _count:
		var m: Dictionary = _pool[i]
		if m["kind"] == K_EVENT:
			_draw_diamond(m["pos"], _p.event_px, _p.color_event)
	# She goes over the chests and events; the threats (small discs) over her.
	_draw_hero()
	for i: int in _count:
		var m: Dictionary = _pool[i]
		var kind: String = m["kind"]
		if kind == K_ENEMY:
			_draw_disc(m["pos"], _p.enemy_px, _p.color_enemy)
		elif kind == K_BOSS:
			_draw_disc(m["pos"], _p.boss_px, _p.color_boss)


func _draw_camera() -> void:
	if _cam_rect.size.x <= 0.0:
		return
	_cam_line[0] = _cam_rect.position
	_cam_line[1] = Vector2(_cam_rect.end.x, _cam_rect.position.y)
	_cam_line[2] = _cam_rect.end
	_cam_line[3] = Vector2(_cam_rect.position.x, _cam_rect.end.y)
	_cam_line[4] = _cam_rect.position
	draw_polyline(_cam_line, _p.color_camera, 1.5, true)


## Arrow pointing where she faces.
func _draw_hero() -> void:
	var at: Vector2 = _hero_mk["pos"]
	var d: Vector2 = _hero_mk["dir"]
	var n: Vector2 = Vector2(-d.y, d.x)
	var h: float = _p.hero_px
	_shape.resize(4)
	_shape[0] = at + d * (h * 0.6)
	_shape[1] = at - d * (h * 0.45) + n * (h * 0.45)
	_shape[2] = at - d * (h * 0.18)
	_shape[3] = at - d * (h * 0.45) - n * (h * 0.45)
	draw_colored_polygon(_shape, _p.color_hero)
	_outline(_shape, 4)
	_shape.resize(CIRCLE_SIDES)


func _draw_disc(at: Vector2, px: float, col: Color) -> void:
	var r: float = px * 0.5
	for i: int in CIRCLE_SIDES:
		_shape[i] = at + _circle[i] * r
	draw_colored_polygon(_shape, col)
	_outline(_shape, CIRCLE_SIDES)


func _draw_diamond(at: Vector2, px: float, col: Color) -> void:
	var r: float = px * 0.5
	_shape.resize(4)
	_shape[0] = at + Vector2(0.0, -r)
	_shape[1] = at + Vector2(r, 0.0)
	_shape[2] = at + Vector2(0.0, r)
	_shape[3] = at + Vector2(-r, 0.0)
	draw_colored_polygon(_shape, col)
	_outline(_shape, 4)
	_shape.resize(CIRCLE_SIDES)


func _draw_square(at: Vector2, px: float, col: Color) -> void:
	var r: float = px * 0.5
	_shape.resize(4)
	_shape[0] = at + Vector2(-r, -r)
	_shape[1] = at + Vector2(r, -r)
	_shape[2] = at + Vector2(r, r)
	_shape[3] = at + Vector2(-r, r)
	draw_colored_polygon(_shape, col)
	_outline(_shape, 4)
	_shape.resize(CIRCLE_SIDES)


## Dark closed outline of the first `n` points of a shape (readable on any ground).
func _outline(pts: PackedVector2Array, n: int) -> void:
	_ring.resize(n + 1)
	for i: int in n:
		_ring[i] = pts[i]
	_ring[n] = pts[0]
	draw_polyline(_ring, _p.color_outline, OUTLINE_W, true)
