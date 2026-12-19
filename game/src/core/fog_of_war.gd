class_name FogOfWar
extends Node3D
## D-075 / D-078: fog of war (Kiting). Outside the heroine's sight the map
## sits in a penumbra (darkened and desaturated, never black, FogParams in
## res://data/nevoa.tres) reached through a wide gradual edge; in the Kiting, enemies /
## enemy projectiles there are not drawn (they keep moving and attacking: only `visible`
## changes). Contract: tests/CONTRATO_nevoa_guerra.md.
##
## Sight rule: a ground point is visible when it is within vision_radius (EloParams) of
## the heroine and the ground segment to it crosses no blocked TerrainMap cell (wall,
## obstacle, no floor). Platforms and ramps do not block.
##
## Drawing (D-002): one MeshInstance3D (a plane above the map, fog_of_war.gdshader) and a
## small L8 ImageTexture (<= 128 x 128, <= 1 m per texel) that the CPU rewrites at most
## UPDATE_HZ times a second, in place (Image, texture and buffers built once). Per update:
## RAYS rays over the cell grid give, per direction, how far the sight goes; only the
## texels inside the radius are computed, the rest stay dark.
## D-117: the sight runs in 3D over the relief: a point is visible when it is within the radius
## and the line from her eye (eye_height above the ground under her) to target_height above
## the ground at the point clears the ground and every cell that blocks the sight
## (TerrainMap.is_visible_from). The texture marches the relief along each ray (horizon).
## D-115: on a map larger than the texture (the open world) the texture covers a window
## (get_fog_window, MAX_TEXTURE texels of TEXEL_M) that follows the heroine: it moves (snapped
## to the texels) when her sight would leave it; outside the window everything is penumbra.

## Fog updates per second (texture and unit visibility).
const UPDATE_HZ: float = 15.0
## Wanted texel size (m); the texture side is capped at MAX_TEXTURE.
const TEXEL_M: float = 1.0
const MAX_TEXTURE: int = 128
## Sight directions cast per update.
const RAYS: int = 160
## D-078: the fog plane draws in the transparent pass at this priority.
const RENDER_PRIORITY: int = 100
## The first REACH m of a wall facing the heroine stay clear (its face reads), then the
## shadow behind it darkens over SHADOW_SOFT m.
const SHADOW_REACH: float = 0.6
const SHADOW_SOFT: float = 1.0
## Height (m) of the overlay plane (above every wall and unit) and the extra size (m) it
## reaches past the map on each side (the iso view sees it shifted).
const PLANE_HEIGHT: float = 8.0
const PLANE_PAD: float = 16.0
## The texture is not recomputed while the heroine moved less than this (m).
const MOVE_EPS: float = 0.02
## D-115: the window moves when her sight comes this close (m) to its edge.
const WINDOW_MARGIN: float = 6.0
const META_BLOCKED: StringName = &"fog_blocked"
## D-117: relief samples (m apart) along each ray for the texture.
const RELIEF_STEP: float = 1.5
## Relief marched on every RELIEF_RAY_STRIDE-th ray (the texture interpolates between them).
const RELIEF_RAY_STRIDE: int = 4
const SHADER: Shader = preload("res://src/core/fog_of_war.gdshader")

## Sight radius (m), EloParams.vision_radius of the match.
var vision_radius: float = 12.0
## Texture updates so far (automatic or refresh()).
var update_count: int = 0

var _look: FogParams
## Half width (m) of the edge ramp around the vision radius (FogParams.edge_width / 2).
var _edge: float = 3.5

var _player: Node3D
## Arrays of Node3D hidden outside the sight (shared with the mode, mutated in place).
var _lists: Array = []
var _bounds: Rect2 = Rect2()
var _cs: float = 2.0
## Blocked cells copied from the TerrainMap (grid covering the bounds plus one cell).
var _ci0: int = 0
var _cj0: int = 0
var _nci: int = 0
var _ncj: int = 0
var _blocked: PackedByteArray = PackedByteArray()
## D-117: the map (relief) and, per ray and relief sample, 1 = hidden by the relief.
var _map: TerrainMap
var _relief_n: int = 0
var _hidden: PackedByteArray = PackedByteArray()
## Sight distance per direction (angle -PI + k * TAU / RAYS).
var _rays: PackedFloat32Array = PackedFloat32Array()
var _ray_dir: PackedVector2Array = PackedVector2Array()
var _tw: int = 64
var _th: int = 64
var _texel: Vector2 = Vector2.ONE
## D-115: world rect (x, z) covered by the texture.
var _window: Rect2 = Rect2()
var _mat: ShaderMaterial
var _buffer: PackedByteArray = PackedByteArray()
var _image: Image
var _texture: ImageTexture
var _mesh: MeshInstance3D
var _hero: Vector2 = Vector2.ZERO
var _last_hero: Vector2 = Vector2.INF
var _acc: float = 0.0


## Adds the fog under `parent` (named FogOfWar). `hide_lists`: arrays of Node3D (enemies,
## enemy projectiles) drawn only inside the sight.
static func attach(parent: Node, map: TerrainMap, radius: float, player: Node3D, hide_lists: Array) -> FogOfWar:
	var f: FogOfWar = FogOfWar.new()
	f.name = "FogOfWar"
	f.vision_radius = radius
	f._player = player
	f._lists = hide_lists
	f._look = FogParams.get_default()
	f._edge = maxf(f._look.edge_width * 0.5, 0.01)
	f._build(map)
	parent.add_child(f)
	return f


func get_fog_texture() -> Texture2D:
	return _texture


## D-115: world rect (x, z) covered by the fog texture (the whole map when it fits).
func get_fog_window() -> Rect2:
	return _window


## Logical sight: (x, z) within the radius and not behind a blocked cell.
func is_point_visible(x: float, z: float) -> bool:
	var dx: float = x - _hero.x
	var dz: float = z - _hero.y
	var d: float = sqrt(dx * dx + dz * dz)
	if d > vision_radius:
		return false
	if _map != null:
		var eye: Vector3 = Vector3(_hero.x, _map.get_ground_height(_hero.x, _hero.y) + _look.eye_height, _hero.y)
		return _map.is_visible_from(eye, Vector3(x, _map.get_ground_height(x, z) + _look.target_height, z))
	if d < 0.0001:
		return not _is_blocked(floori(x / _cs), floori(z / _cs))
	return _sight(_hero.x, _hero.y, dx / d, dz / d, d) >= d


## Fog density at (x, z), read from the image sent to the texture (0 clear, 1 dark).
func get_density(x: float, z: float) -> float:
	var i: int = floori((x - _window.position.x) / _texel.x)
	var j: int = floori((z - _window.position.y) / _texel.y)
	if i < 0 or j < 0 or i >= _tw or j >= _th:
		if _bounds.size.x > _window.size.x + 0.001 or _bounds.size.y > _window.size.y + 0.001:
			return 1.0
		i = clampi(i, 0, _tw - 1)
		j = clampi(j, 0, _th - 1)
	return _image.get_pixel(i, j).r


## Updates now: texture and unit visibility, from where the heroine is.
func refresh() -> void:
	if _player != null:
		var p: Vector3 = _player.global_position
		_hero = Vector2(p.x, p.z)
	_follow_window()
	_cast_rays()
	_fill_density()
	_image.set_data(_tw, _th, false, Image.FORMAT_L8, _buffer)
	_texture.update(_image)
	_last_hero = _hero
	update_count += 1
	_apply_visibility()


## refresh() in the live game; nothing in a hand-stepped simulation (see _physics_process).
func sync() -> void:
	if can_process():
		refresh()


func _physics_process(delta: float) -> void:
	var period: float = 1.0 / UPDATE_HZ
	_acc += delta
	if _acc < period - 0.0001:
		return
	_acc = minf(_acc - period, period)
	# A simulation stepping a disabled mode by hand (BalanceRunner) draws nothing: the
	# fog (a purely visual layer, D-075) costs it nothing.
	if _player == null or not can_process():
		return
	var p: Vector3 = _player.global_position
	if Vector2(p.x, p.z).distance_squared_to(_last_hero) > MOVE_EPS * MOVE_EPS:
		refresh()
	else:
		_apply_visibility()


# --- build (once) -------------------------------------------------------------------

## D-160: the blocked-cell grid of `map` (pure, safe on a worker thread: the loading screen
## builds it before the match enters the tree and keeps it with keep_blocked_grid).
static func blocked_grid(map: TerrainMap) -> PackedByteArray:
	var b: Rect2 = map.bounds
	var cs: float = map.get_cell_size()
	var ci0: int = floori(b.position.x / cs) - 1
	var cj0: int = floori(b.position.y / cs) - 1
	var nci: int = ceili(b.end.x / cs) + 1 - ci0
	var ncj: int = ceili(b.end.y / cs) + 1 - cj0
	var out: PackedByteArray = PackedByteArray()
	out.resize(nci * ncj)
	for gi: int in nci:
		for gj: int in ncj:
			out[gi * ncj + gj] = 1 if map.is_cell_blocked(gi + ci0, gj + cj0) else 0
	return out


## Keeps a grid from blocked_grid() on the map (main thread), for the FogOfWar of the match.
static func keep_blocked_grid(map: TerrainMap, grid: PackedByteArray) -> void:
	if not map.has_meta(META_BLOCKED):
		map.set_meta(META_BLOCKED, grid)


func _build(map: TerrainMap) -> void:
	_map = map
	_bounds = map.bounds
	_cs = map.get_cell_size()
	_ci0 = floori(_bounds.position.x / _cs) - 1
	_cj0 = floori(_bounds.position.y / _cs) - 1
	_nci = ceili(_bounds.end.x / _cs) + 1 - _ci0
	_ncj = ceili(_bounds.end.y / _cs) + 1 - _cj0
	if map.has_meta(META_BLOCKED):
		# The same map in another match: the grid copied once (D-002).
		_blocked = map.get_meta(META_BLOCKED)
	else:
		_blocked = blocked_grid(map)
		map.set_meta(META_BLOCKED, _blocked)
	_rays.resize(RAYS)
	_ray_dir.resize(RAYS)
	_relief_n = ceili((vision_radius + _edge) / RELIEF_STEP) + 2
	_hidden.resize(RAYS * _relief_n)
	_hidden.fill(0)
	for k: int in RAYS:
		var a: float = -PI + TAU * float(k) / float(RAYS)
		_ray_dir[k] = Vector2(cos(a), sin(a))
	_tw = clampi(ceili(_bounds.size.x / TEXEL_M), 1, MAX_TEXTURE)
	_th = clampi(ceili(_bounds.size.y / TEXEL_M), 1, MAX_TEXTURE)
	if _bounds.size.x <= float(MAX_TEXTURE) * TEXEL_M and _bounds.size.y <= float(MAX_TEXTURE) * TEXEL_M:
		_texel = Vector2(_bounds.size.x / float(_tw), _bounds.size.y / float(_th))
		_window = _bounds
	else:
		# D-115: a window of MAX_TEXTURE texels of TEXEL_M following the heroine.
		_texel = Vector2(TEXEL_M, TEXEL_M)
		_window = Rect2(Vector2.ZERO, Vector2(float(_tw), float(_th)) * TEXEL_M)
		_place_window(_bounds.get_center())
	_buffer.resize(_tw * _th)
	_buffer.fill(255)
	_image = Image.create_from_data(_tw, _th, false, Image.FORMAT_L8, _buffer)
	_texture = ImageTexture.create_from_image(_image)
	_build_mesh()


func _build_mesh() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = _bounds.size + Vector2.ONE * PLANE_PAD * 2.0
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"fog_tex", _texture)
	mat.set_shader_parameter(&"fog_rect", Vector4(_window.position.x, _window.position.y, _window.size.x, _window.size.y))
	_mat = mat
	mat.set_shader_parameter(&"max_alpha", _look.max_opacity)
	mat.set_shader_parameter(&"blur_texels", _look.blur_texels)
	mat.set_shader_parameter(&"desaturation", _look.desaturation)
	mat.set_shader_parameter(&"fog_tint", _look.tint)
	# Drawn after the ordinary transparent things (VFX in the fog get fogged too).
	mat.render_priority = RENDER_PRIORITY
	_mesh = MeshInstance3D.new()
	_mesh.name = "FogOverlay"
	_mesh.mesh = plane
	_mesh.material_override = mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_mesh.position = Vector3(_bounds.get_center().x, PLANE_HEIGHT, _bounds.get_center().y)
	add_child(_mesh)


# --- per update (no allocation) ------------------------------------------------------

## D-115: moves the window (snapped to the texels) when the heroine's sight would leave it.
func _follow_window() -> void:
	if _window == _bounds:
		return
	var reach: float = vision_radius + _edge + WINDOW_MARGIN
	var need: Rect2 = Rect2(_hero - Vector2(reach, reach), Vector2(reach, reach) * 2.0)
	if _window.encloses(need):
		return
	_place_window(_hero)
	if _mat != null:
		_mat.set_shader_parameter(&"fog_rect", Vector4(_window.position.x, _window.position.y, _window.size.x, _window.size.y))


func _place_window(center: Vector2) -> void:
	var p: Vector2 = center - _window.size * 0.5
	_window.position = Vector2(snappedf(p.x, _texel.x), snappedf(p.y, _texel.y))


## Sight distance along every ray (capped just past the soft edge).
func _cast_rays() -> void:
	var reach: float = vision_radius + _edge
	for k: int in RAYS:
		var d: Vector2 = _ray_dir[k]
		_rays[k] = _sight(_hero.x, _hero.y, d.x, d.y, reach)
	if _map == null:
		return
	# D-117: horizon along each ray: a sample is hidden when the ground before it rises above
	# the line from her eye to it.
	var eye: float = _map.get_ground_height(_hero.x, _hero.y) + _look.eye_height
	for k: int in range(0, RAYS, RELIEF_RAY_STRIDE):
		var d: Vector2 = _ray_dir[k]
		var horizon: float = -INF
		var base: int = k * _relief_n
		_hidden[base] = 0
		for s: int in range(1, _relief_n):
			var dist: float = float(s) * RELIEF_STEP
			var g: float = _map.get_ground_height(_hero.x + d.x * dist, _hero.y + d.y * dist)
			_hidden[base + s] = 1 if (g + _look.target_height - eye) / dist < horizon else 0
			horizon = maxf(horizon, (g - eye) / dist)


## Density of the texels around the heroine (D-078: a smooth ramp edge_width m wide,
## centred on the radius); everything else full penumbra.
func _fill_density() -> void:
	_buffer.fill(255)
	var reach: float = vision_radius + _edge
	var reach2: float = reach * reach
	var inner: float = vision_radius - _edge
	var ox: float = _window.position.x
	var oz: float = _window.position.y
	var i0: int = maxi(floori((_hero.x - reach - ox) / _texel.x), 0)
	var i1: int = mini(floori((_hero.x + reach - ox) / _texel.x), _tw - 1)
	var j0: int = maxi(floori((_hero.y - reach - oz) / _texel.y), 0)
	var j1: int = mini(floori((_hero.y + reach - oz) / _texel.y), _th - 1)
	var ray_scale: float = float(RAYS) / TAU
	for j: int in range(j0, j1 + 1):
		var dz: float = oz + (float(j) + 0.5) * _texel.y - _hero.y
		var row: int = j * _tw
		for i: int in range(i0, i1 + 1):
			var dx: float = ox + (float(i) + 0.5) * _texel.x - _hero.x
			var d2: float = dx * dx + dz * dz
			if d2 >= reach2:
				continue
			var d: float = sqrt(d2)
			var dens: float = smoothstep(inner, reach, d)
			if dens < 1.0:
				var f: float = (atan2(dz, dx) + PI) * ray_scale
				var k0: int = floori(f)
				var t: float = f - float(k0)
				k0 = posmod(k0, RAYS)
				var k1: int = (k0 + 1) % RAYS
				var block: float = lerpf(_rays[k0], _rays[k1], t)
				dens = maxf(dens, smoothstep(block + SHADOW_REACH, block + SHADOW_REACH + SHADOW_SOFT, d))
				if _map != null:
					var si: int = mini(int(d / RELIEF_STEP + 0.5), _relief_n - 1)
					var r0: int = k0 - k0 % RELIEF_RAY_STRIDE
					var r1: int = (r0 + RELIEF_RAY_STRIDE) % RAYS
					var rt: float = (float(k0 - r0) + t) / float(RELIEF_RAY_STRIDE)
					dens = maxf(dens, lerpf(float(_hidden[r0 * _relief_n + si]), float(_hidden[r1 * _relief_n + si]), rt))
			_buffer[row + i] = int(dens * 255.0 + 0.5)


## Enemies and enemy projectiles: drawn only inside the sight.
func _apply_visibility() -> void:
	if _player != null:
		var p: Vector3 = _player.global_position
		_hero = Vector2(p.x, p.z)
	for list: Array in _lists:
		for n: Node3D in list:
			var q: Vector3 = n.global_position
			n.visible = is_point_visible(q.x, q.z)


## Distance (<= max_d) the ground segment from (ox, oz) along unit (dx, dz) goes before
## entering a blocked cell (grid traversal, Amanatides-Woo).
func _sight(ox: float, oz: float, dx: float, dz: float, max_d: float) -> float:
	var ci: int = floori(ox / _cs)
	var cj: int = floori(oz / _cs)
	if _is_blocked(ci, cj):
		return 0.0
	var si: int = 1 if dx > 0.0 else -1
	var sj: int = 1 if dz > 0.0 else -1
	var tmx: float = INF
	var tmz: float = INF
	var tdx: float = INF
	var tdz: float = INF
	if absf(dx) > 0.000001:
		tmx = (float(ci + (1 if si > 0 else 0)) * _cs - ox) / dx
		tdx = _cs / absf(dx)
	if absf(dz) > 0.000001:
		tmz = (float(cj + (1 if sj > 0 else 0)) * _cs - oz) / dz
		tdz = _cs / absf(dz)
	while true:
		var t: float = 0.0
		if tmx < tmz:
			t = tmx
			ci += si
			tmx += tdx
		else:
			t = tmz
			cj += sj
			tmz += tdz
		if t >= max_d:
			return max_d
		if _is_blocked(ci, cj):
			return t
	return max_d


func _is_blocked(ci: int, cj: int) -> bool:
	var gi: int = ci - _ci0
	var gj: int = cj - _cj0
	if gi < 0 or gj < 0 or gi >= _nci or gj >= _ncj:
		return true
	return _blocked[gi * _ncj + gj] != 0
