class_name FogOfWar
extends Node3D
## D-075 / D-078: fog of war (Kiting and Reflexo). Outside the heroine's sight the map
## sits in a penumbra (darkened and desaturated, never black, FogParams in
## res://data/nevoa.tres) reached through a wide gradual edge; in the Kiting, enemies /
## enemy projectiles there are not drawn (they keep moving and attacking: only `visible`
## changes). In the Reflexo nothing is hidden and the hazard warnings draw above the fog
## (WARNING_RENDER_PRIORITY). Contract: tests/CONTRATO_nevoa_guerra.md.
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

## Fog updates per second (texture and unit visibility).
const UPDATE_HZ: float = 15.0
## Wanted texel size (m); the texture side is capped at MAX_TEXTURE.
const TEXEL_M: float = 1.0
const MAX_TEXTURE: int = 128
## Sight directions cast per update.
const RAYS: int = 160
## D-078: the fog plane draws in the transparent pass at this priority; the Reflexo hazard
## warnings use WARNING_RENDER_PRIORITY (higher: drawn after the fog, never dimmed).
const RENDER_PRIORITY: int = 100
const WARNING_RENDER_PRIORITY: int = 110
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
## Sight distance per direction (angle -PI + k * TAU / RAYS).
var _rays: PackedFloat32Array = PackedFloat32Array()
var _ray_dir: PackedVector2Array = PackedVector2Array()
var _tw: int = 64
var _th: int = 64
var _texel: Vector2 = Vector2.ONE
var _buffer: PackedByteArray = PackedByteArray()
var _image: Image
var _texture: ImageTexture
var _mesh: MeshInstance3D
var _hero: Vector2 = Vector2.ZERO
var _last_hero: Vector2 = Vector2.INF
var _acc: float = 0.0
## D-098 road horizon (Reflexo with the road on): the density depends only on where a point is
## on the road, not on the heroine's sight: clear up to `_road_clear` (along the road, the spawn
## line), then a gradual ramp `_road_ramp` m long to full penumbra; off the road sides the
## penumbra comes back over `_road_side_ramp` m past `_road_half` + `_road_side_clear`.
var _road: bool = false
var _road_dir: Vector2 = Vector2.UP
var _road_cross: Vector2 = Vector2.RIGHT
var _road_clear: float = 0.0
var _road_ramp: float = 1.0
var _road_half: float = 0.0
var _road_side_clear: float = 0.0
var _road_side_ramp: float = 1.0
## D-113: how far (m along the road) the road fog was moved after her (set_road_shift).
var _road_shift: float = 0.0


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


## D-098: switches to the road horizon fog (see _road). `dir`: road direction (elements come
## along it), `clear_s`: last clear point along it (negative = up the road), `ramp`: length
## (m) of the gradual rise past it; `half_road`, `side_clear`, `side_ramp`: across the road.
func set_road_horizon(dir: Vector3, clear_s: float, ramp: float, half_road: float, side_clear: float,
		side_ramp: float) -> void:
	_road = true
	_road_dir = Vector2(dir.x, dir.z).normalized()
	_road_cross = Vector2(-_road_dir.y, _road_dir.x)
	_road_clear = clear_s
	_road_ramp = maxf(ramp, 0.01)
	_road_half = half_road
	_road_side_clear = side_clear
	_road_side_ramp = maxf(side_ramp, 0.01)
	refresh()


## D-113: the road horizon fog follows the heroine down the built track: the whole fog (bounds,
## overlay plane, clear line) moves `ds` m along the road from where set_road_horizon put it. The
## road density depends only on the point relative to the clear line, so the texture is unchanged.
func set_road_shift(ds: float) -> void:
	if not _road or absf(ds - _road_shift) < 0.0001:
		return
	var d: float = ds - _road_shift
	_road_shift = ds
	_bounds.position += _road_dir * d
	_road_clear += d
	_mesh.position = Vector3(_bounds.get_center().x, PLANE_HEIGHT, _bounds.get_center().y)
	(_mesh.material_override as ShaderMaterial).set_shader_parameter(&"fog_rect",
		Vector4(_bounds.position.x, _bounds.position.y, _bounds.size.x, _bounds.size.y))


func get_fog_texture() -> Texture2D:
	return _texture


## Logical sight: (x, z) within the radius and not behind a blocked cell.
func is_point_visible(x: float, z: float) -> bool:
	var dx: float = x - _hero.x
	var dz: float = z - _hero.y
	var d: float = sqrt(dx * dx + dz * dz)
	if d > vision_radius:
		return false
	if d < 0.0001:
		return not _is_blocked(floori(x / _cs), floori(z / _cs))
	return _sight(_hero.x, _hero.y, dx / d, dz / d, d) >= d


## Fog density at (x, z), read from the image sent to the texture (0 clear, 1 dark).
func get_density(x: float, z: float) -> float:
	var i: int = clampi(floori((x - _bounds.position.x) / _texel.x), 0, _tw - 1)
	var j: int = clampi(floori((z - _bounds.position.y) / _texel.y), 0, _th - 1)
	return _image.get_pixel(i, j).r


## Updates now: texture and unit visibility, from where the heroine is.
func refresh() -> void:
	if _player != null:
		var p: Vector3 = _player.global_position
		_hero = Vector2(p.x, p.z)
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
	if _road:
		_apply_visibility()  # D-098: the road fog does not follow the heroine
	elif Vector2(p.x, p.z).distance_squared_to(_last_hero) > MOVE_EPS * MOVE_EPS:
		refresh()
	else:
		_apply_visibility()


# --- build (once) -------------------------------------------------------------------

func _build(map: TerrainMap) -> void:
	_bounds = map.bounds
	_cs = map.get_cell_size()
	_ci0 = floori(_bounds.position.x / _cs) - 1
	_cj0 = floori(_bounds.position.y / _cs) - 1
	_nci = ceili(_bounds.end.x / _cs) + 1 - _ci0
	_ncj = ceili(_bounds.end.y / _cs) + 1 - _cj0
	_blocked.resize(_nci * _ncj)
	for gi: int in _nci:
		for gj: int in _ncj:
			_blocked[gi * _ncj + gj] = 1 if map.is_cell_blocked(gi + _ci0, gj + _cj0) else 0
	_rays.resize(RAYS)
	_ray_dir.resize(RAYS)
	for k: int in RAYS:
		var a: float = -PI + TAU * float(k) / float(RAYS)
		_ray_dir[k] = Vector2(cos(a), sin(a))
	_tw = clampi(ceili(_bounds.size.x / TEXEL_M), 1, MAX_TEXTURE)
	_th = clampi(ceili(_bounds.size.y / TEXEL_M), 1, MAX_TEXTURE)
	_texel = Vector2(_bounds.size.x / float(_tw), _bounds.size.y / float(_th))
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
	mat.set_shader_parameter(&"fog_rect", Vector4(_bounds.position.x, _bounds.position.y, _bounds.size.x, _bounds.size.y))
	mat.set_shader_parameter(&"max_alpha", _look.max_opacity)
	mat.set_shader_parameter(&"blur_texels", _look.blur_texels)
	mat.set_shader_parameter(&"desaturation", _look.desaturation)
	mat.set_shader_parameter(&"fog_tint", _look.tint)
	# Drawn after the ordinary transparent things (VFX in the fog get fogged too) and
	# before the hazard warnings (WARNING_RENDER_PRIORITY).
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

## Sight distance along every ray (capped just past the soft edge).
func _cast_rays() -> void:
	var reach: float = vision_radius + _edge
	for k: int in RAYS:
		var d: Vector2 = _ray_dir[k]
		_rays[k] = _sight(_hero.x, _hero.y, d.x, d.y, reach)


## Density of the texels around the heroine (D-078: a smooth ramp edge_width m wide,
## centred on the radius); everything else full penumbra.
func _fill_density() -> void:
	if _road:
		_fill_road()
		return
	_buffer.fill(255)
	var reach: float = vision_radius + _edge
	var reach2: float = reach * reach
	var inner: float = vision_radius - _edge
	var ox: float = _bounds.position.x
	var oz: float = _bounds.position.y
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
				var block: float = lerpf(_rays[k0], _rays[(k0 + 1) % RAYS], t)
				dens = maxf(dens, smoothstep(block + SHADOW_REACH, block + SHADOW_REACH + SHADOW_SOFT, d))
			_buffer[row + i] = int(dens * 255.0 + 0.5)


## D-098: road horizon density of every texel (smooth ramps, no steps).
func _fill_road() -> void:
	var ox: float = _bounds.position.x
	var oz: float = _bounds.position.y
	for j: int in _th:
		var z: float = oz + (float(j) + 0.5) * _texel.y
		var row: int = j * _tw
		for i: int in _tw:
			var q: Vector2 = Vector2(ox + (float(i) + 0.5) * _texel.x, z)
			var a: float = clampf((_road_clear - q.dot(_road_dir)) / _road_ramp, 0.0, 1.0)
			var side: float = absf(q.dot(_road_cross)) - _road_half - _road_side_clear
			var b: float = clampf(side / _road_side_ramp, 0.0, 1.0)
			var dens: float = maxf(a * a * (3.0 - 2.0 * a), b * b * (3.0 - 2.0 * b))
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
